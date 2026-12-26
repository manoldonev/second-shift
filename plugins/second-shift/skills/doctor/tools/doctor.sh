#!/usr/bin/env bash
# doctor.sh — /second-shift:doctor: verify this repo's second-shift INSTALL/CONFIG state
# against the committed lockfile — "is the toolkit actually here, unshadowed, with a config the
# installed lane accepts?".
# Exit code = number of FAILs; WARNs are informational. Every FAIL prints its remediation.
# Env injection (selftest): DOCTOR_REPO_ROOT, DOCTOR_PLUGIN_LIST_FILE,
# DOCTOR_MARKETPLACE_LIST_FILE, DOCTOR_USER_SETTINGS, DOCTOR_GH.
set -uo pipefail

# --- arg parsing ----------------------------------------------------------
# Default (no args) = the install/config verification below; exit code = FAILs.
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      echo "usage: doctor.sh"
      echo "  (no args)  verify install/config state against the lockfile; exit code = number of FAILs"
      exit 0 ;;
    *) echo "[doctor] unknown argument: $1 (try --help)" >&2; exit 2 ;;
  esac
done

ROOT="${DOCTOR_REPO_ROOT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
LOCK="$ROOT/.claude/second-shift.lock.json"
SETTINGS="$ROOT/.claude/settings.json"
LOCAL_SETTINGS="$ROOT/.claude/settings.local.json"
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
USER_SETTINGS="${DOCTOR_USER_SETTINGS:-$CLAUDE_HOME/settings.json}"
MKT="second-shift"
FAILS=0
ok()   { echo "[doctor] OK    $1"; }
warn() { echo "[doctor] WARN  $1"; }
bad()  { echo "[doctor] FAIL  $1"; FAILS=$((FAILS+1)); }

# RESOLVE_RECORD — the install record that actually loads for `$id` at `$root`. A PROJECT-scope
# record here wins when one exists: docs/team-rollout.md gives the project level precedence in
# this harness, so the verdict then describes what is served. `sort_by(.lastUpdated) | last`
# alone decided it by which record was touched most recently, which on a machine carrying both
# is reliably the freshly-minted stale project one — so doctor could grade the wrong artifact.
# Used for the version verdict AND for every installPath lookup, so the shadow scan and
# config-lint read the same record the verdict describes.
# shellcheck disable=SC2016 # a jq program — $id/$root are jq's --arg bindings, not shell vars
RESOLVE_RECORD='[.[] | select(.id==$id and ((.projectPath // "") == $root or .scope=="user" or .scope=="local"))]
  | ((map(select(.scope=="project" and ((.projectPath // "") == $root))) | sort_by(.lastUpdated // "") | last)
     // (sort_by(.lastUpdated // "") | last))
  // empty'

# --- 0. prerequisites -----------------------------------------------------
for dep in jq git; do
  command -v "$dep" >/dev/null 2>&1 && ok "$dep present" || bad "$dep missing — install it first"
done
# `claude` is only a hard dep when we must ASK it for data; with injected data
# files (selftest/CI — no claude binary on runners) its absence is not a failure.
if command -v claude >/dev/null 2>&1; then ok "claude present"
elif [[ -n "${DOCTOR_PLUGIN_LIST_FILE:-}" ]]; then ok "claude not needed (injected data)"
else bad "claude missing — doctor needs 'claude plugin list --json'"; fi
command -v gh >/dev/null 2>&1 && ok "gh present" || warn "gh missing — fine for doctor, required by onboard/pipeline"

# --- data sources ----------------------------------------------------------
if [[ -n "${DOCTOR_PLUGIN_LIST_FILE:-}" ]]; then PLUGLIST="$(cat "$DOCTOR_PLUGIN_LIST_FILE")"
else PLUGLIST="$(claude plugin list --json 2>/dev/null)" || PLUGLIST="[]"; fi
# Marketplace registrations: JSON is the primary source (claude plugin marketplace
# list --json → [{name, source, repo, ref?, installLocation}]; ref omitted when
# ref-less). Text output is kept ONLY as a runtime fallback if --json errors.
if [[ -n "${DOCTOR_MARKETPLACE_LIST_FILE:-}" ]]; then MKTLIST="$(cat "$DOCTOR_MARKETPLACE_LIST_FILE")"
else MKTLIST="$(claude plugin marketplace list --json 2>/dev/null)" \
  || MKTLIST="$(claude plugin marketplace list 2>/dev/null)" || MKTLIST=""; fi

# --- 0.5 headings of qa-context.md (informational, never a FAIL) ---------------------------
# Shakedown ignores what stands under a heading it does not know. This runs before the lockfile
# check exits, because onboard writes this file in a repo without a lockfile too.
QA_CTX="$ROOT/.claude/second-shift/qa-context.md"
if [[ -f "$QA_CTX" ]]; then
  while IFS= read -r heading; do
    case "$heading" in ""|Sources|Targets|"Domain coverage"|"Run channels"|Read-back|"Test data") continue ;; esac
    warn "\"## $heading\" in .claude/second-shift/qa-context.md is not a section that /review-toolkit:shakedown reads, so it ignores the content. Fix: rename the heading to one of: Sources, Targets, Domain coverage, Run channels, Read-back, Test data"
  done < <(awk '
    /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
    !fence && /^##[[:space:]]/ { sub(/^##[[:space:]]+/, ""); sub(/[[:space:]]+$/, ""); print }' "$QA_CTX")
fi

# --- 1. lockfile + settings presence ---------------------------------------
[[ -f "$LOCK" ]] && jq empty "$LOCK" 2>/dev/null \
  && ok "lockfile present + parses" \
  || { bad "no valid $LOCK — run /second-shift:onboard (it writes the lockfile)"; echo "[doctor] summary: $FAILS failed check(s)"; exit "$FAILS"; }
SETTINGS_OK=0
if [[ -f "$SETTINGS" ]]; then SETTINGS_OK=1; ok "project settings present"
else bad "no $SETTINGS — run /second-shift:onboard"; fi

LOCK_REF="$(jq -r '.marketplace.ref // ""' "$LOCK")"
LOCK_REPO="$(jq -r '.marketplace.repo' "$LOCK")"
SET_REF=""
SET_AUTO="false"
if [[ "$SETTINGS_OK" -eq 1 ]]; then
  SET_REF="$(jq -r --arg m "$MKT" '.extraKnownMarketplaces[$m].source.ref // ""' "$SETTINGS" 2>/dev/null)"
  SET_AUTO="$(jq -r --arg m "$MKT" '.extraKnownMarketplaces[$m].autoUpdate == true' "$SETTINGS" 2>/dev/null)"
fi

# --- 2. settings ref ↔ lockfile ref lockstep (skip when settings missing:
#        one root cause, one FAIL — the exit code is a count of distinct problems) ---
if [[ "$SETTINGS_OK" -eq 1 ]]; then
  if [[ -n "$SET_REF" && "$SET_REF" == "$LOCK_REF" ]]; then ok "settings ref == lockfile ref ($LOCK_REF)"
  elif [[ -z "$SET_REF" && -z "$LOCK_REF" && "$SET_AUTO" == "true" ]]; then ok "settings and lockfile follow the marketplace's default branch, with auto-update"
  elif [[ -z "$SET_REF" && -z "$LOCK_REF" ]]; then bad "settings and lockfile carry no ref, and the settings entry has no \"autoUpdate\": true — restore it to follow the default branch, or re-run /second-shift:onboard to follow stable"
  elif [[ -z "$SET_REF" ]]; then bad "settings has no marketplace ref pin — re-run /second-shift:onboard (or add \"ref\": \"$LOCK_REF\")"
  else bad "settings ref ($SET_REF) and lockfile ref (${LOCK_REF:-none}) disagree — a half-done upgrade; make one PR carry both (fix: align settings + lockfile, then claude plugin marketplace update $MKT)"
  fi
fi
# A release tag or a commit sha never moves, so auto-update cannot lift a repo off it.
FROZEN_REF=0
[[ "$SET_REF" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ || "$SET_REF" =~ ^[0-9a-f]{40}$ ]] && FROZEN_REF=1
# Wider than §4's FOLLOW: a repo on stable that never turned auto-update on still means to follow it.
# Without auto-update, a repo on main updates by hand, and a repo with no ref already FAILs above.
MOVING_REPO=0
if [[ "$SETTINGS_OK" -eq 1 ]] && { [[ "$FROZEN_REF" -eq 1 ]] || { [[ "$SET_AUTO" != "true" ]] && jq -e '[.plugins[] | select(. != "latest")] | length > 0' "$LOCK" >/dev/null 2>&1; }; }; then
  warn "this repo is pinned to ${LOCK_REF:-a release}: teammates stay on it until someone opens an upgrade PR, and with user-scope installs it holds per machine, not per repo. Recommended: follow stable with auto-update — re-run /second-shift:onboard and choose it"
elif [[ "$SETTINGS_OK" -eq 1 ]] && [[ "$SET_AUTO" == "true" || ( -n "$SET_REF" && "$SET_REF" != "main" ) ]]; then
  MOVING_REPO=1
fi
LISTED="$([[ "$SETTINGS_OK" -eq 1 ]] && jq -r --arg m "@$MKT" '(.enabledPlugins // {}) | to_entries[] | select(.value == true and (.key | endswith($m))) | .key' "$SETTINGS" 2>/dev/null | paste -sd, - | sed 's/,/, /g')"
if [[ -n "$LISTED" ]]; then
  warn "the committed $SETTINGS enables $LISTED, which steers installs to project scope. second-shift installs at user scope — re-run /second-shift:onboard, which removes those entries"
fi

# --- 3. per-plugin install state vs lockfile ---------------------------------
NEED_RESTART=0
semver_lt() { # $1 < $2 ?
  [[ "$1" == "$2" ]] && return 1
  local first; first="$(printf '%s\n%s\n' "${1#v}" "${2#v}" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)"
  [[ "$first" == "${1#v}" ]]
}
DOCTOR_TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# second-shift installs at user scope only, so every remedy installs there; a local record stays
# local. `install` no-ops on an installed plugin, so a non-user record is moved by uninstall then
# install.
# A marketplace the CLI registers carries no autoUpdate, so a following repo's fix turns it on.
MKT_ADD="claude plugin marketplace add $LOCK_REPO${LOCK_REF:+@$LOCK_REF}"
[[ "$SET_AUTO" == "true" ]] && MKT_ADD="$MKT_ADD, then turn on its auto-update (/plugin → Marketplaces → $MKT)"
reinstall_fix() { # $1 plugin, $2 record scope
  local to="user"
  [[ "$2" == "local" ]] && to="local"
  printf 'claude plugin uninstall %s@%s --scope %s && claude plugin install %s@%s --scope %s' "$1" "$MKT" "$2" "$1" "$MKT" "$to"
}
LATEST_ROWS=""
for p in $(jq -r '.plugins | keys[]' "$LOCK"); do
  want="$(jq -r --arg p "$p" '.plugins[$p]' "$LOCK")"
  entry="$(jq -c --arg id "$p@$MKT" --arg root "$ROOT" "$RESOLVE_RECORD" <<< "$PLUGLIST")"
  enabled_in_settings=false
  [[ "$SETTINGS_OK" -eq 1 ]] && enabled_in_settings="$(jq -r --arg k "$p@$MKT" '.enabledPlugins[$k] // false' "$SETTINGS" 2>/dev/null)"
  if [[ -z "$entry" ]]; then
    opted_out=0
    for f in "$SETTINGS" "$LOCAL_SETTINGS" "$USER_SETTINGS"; do
      [[ -f "$f" ]] && [[ "$(jq -r --arg k "$p@$MKT" '.enabledPlugins[$k] | tostring' "$f" 2>/dev/null)" == "false" ]] && opted_out=1
    done
    if [[ "$opted_out" -eq 1 ]]; then ok "$p: not installed, and turned off for this repo (the opt-out below)"; continue; fi
    fix="claude plugin install $p@$MKT --scope user"
    if [[ "$enabled_in_settings" == "true" ]]; then
      bad "$p: enabled in project settings but NOT installed (fresh clone / skipped trust prompt — the most common state). Fix: $fix"
    else
      bad "$p: in the lockfile but neither installed nor enabled here. Fix: $fix"
    fi
    NEED_RESTART=1; continue
  fi
  have="$(jq -r '.version' <<< "$entry")"
  scope="$(jq -r '.scope // ""' <<< "$entry")"
  # In a repo that follows a moving ref, §4.2 grades the installs, because the fix depends on the
  # registration §4 reads. Everywhere else an install is only looked for.
  if [[ "$want" == "latest" && "$MOVING_REPO" -eq 1 ]]; then LATEST_ROWS+="$p"$'\t'"$have"$'\t'"$scope"$'\n'
  else ok "$p @ $have installed"; fi
done

# --- 4. this machine's marketplace registration ----------------------------
# A following repo needs the registration on its own ref: one frozen on a release tag never
# updates, and a "latest" lockfile hides that from the per-plugin check above.
FOLLOW=0
[[ "$SETTINGS_OK" -eq 1 && "$SET_AUTO" == "true" && "$FROZEN_REF" -eq 0 ]] && FOLLOW=1
mkt_found=0; mkt_ref=""
if jq -e 'type == "array"' <<< "$MKTLIST" >/dev/null 2>&1; then
  mkt_entry="$(jq -c --arg m "$MKT" '[.[] | select(.name==$m)] | last // empty' <<< "$MKTLIST")"
  [[ -n "$mkt_entry" ]] && { mkt_found=1; mkt_ref="$(jq -r '.ref // empty' <<< "$mkt_entry")"; }
else
  # text fallback (--json unavailable at runtime)
  if grep -q "($LOCK_REPO@" <<< "$MKTLIST"; then
    mkt_found=1; mkt_ref="$(grep -o "($LOCK_REPO@[^)]*)" <<< "$MKTLIST" | head -1 | sed "s#^($LOCK_REPO@##; s#)\$##")"
  elif grep -q "($LOCK_REPO)" <<< "$MKTLIST"; then mkt_found=1
  fi
fi
if [[ "$mkt_found" -eq 0 ]]; then
  warn "marketplace '$MKT' not found in claude plugin marketplace list — trust prompt skipped? Fix: $MKT_ADD"
elif [[ "$FOLLOW" -eq 1 && "$mkt_ref" == "$SET_REF" ]]; then
  ok "marketplace registration follows ${SET_REF:-the default branch}, as the project does"
elif [[ "$FOLLOW" -eq 1 && ! "$mkt_ref" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ && ! "$mkt_ref" =~ ^[0-9a-f]{40}$ ]]; then
  warn "this machine's marketplace registration follows ${mkt_ref:-the default branch}, not ${SET_REF:-the default branch}: the plugins here update from it instead (ahead of the repo when it is main, as on the maintainer's machine). To follow the repo: claude plugin marketplace add $LOCK_REPO${SET_REF:+@$SET_REF} (in-place replace, no uninstalls)"
elif [[ "$FOLLOW" -eq 1 ]]; then
  bad "this machine's marketplace registration is on ${mkt_ref:-the default branch}, but the repo follows ${SET_REF:-the default branch} — the plugins here will not follow it. Fix: claude plugin marketplace add $LOCK_REPO${SET_REF:+@$SET_REF} (in-place replace, no uninstalls), then turn on its auto-update (/plugin → Marketplaces → $MKT), then claude plugin marketplace update $MKT"
elif [[ -n "$mkt_ref" ]]; then ok "marketplace registration carries a ref ($mkt_ref)"
else warn "a ref-less registration of '$MKT' shadows the project pin ON THIS MACHINE (typical on the maintainer's machine). Teammates are protected by the project ref. To align: claude plugin marketplace remove $MKT && claude plugin marketplace add $LOCK_REPO — CAUTION: removing a marketplace from its last scope uninstalls ALL its plugins; reinstall right after"
fi
REG_MOVES=0
[[ "$mkt_found" -eq 1 && ! "$mkt_ref" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ && ! "$mkt_ref" =~ ^[0-9a-f]{40}$ ]] && REG_MOVES=1

# --- 4.2 installed plugins against the newest release --------------------------
if [[ -n "$LATEST_ROWS" ]]; then
  newest=""
  # shellcheck disable=SC2046 # plugin names are one word each, and each is its own argument
  newest="$(PIN_RESOLVE_GH="${DOCTOR_GH:-gh}" bash "$DOCTOR_TOOLS/../../onboard/tools/pin-resolve.sh" \
    "$LOCK_REPO" $(cut -f1 <<< "$LATEST_ROWS") 2>/dev/null)" || newest=""
  [[ -n "$newest" ]] || echo "[doctor] note  the newest release could not be read, so no installed version is compared with it — check gh auth status and the network"
  repoint=""
  [[ "$REG_MOVES" -eq 1 ]] || repoint="claude plugin marketplace add $LOCK_REPO${SET_REF:+@$SET_REF} && "
  while IFS=$'\t' read -r p have scope; do
    [[ -n "$p" ]] || continue
    want=""
    [[ -z "$newest" ]] || want="$(jq -r --arg p "$p" '.plugins[$p]' <<< "$newest")"
    if [[ -n "$want" ]] && semver_lt "$have" "$want"; then
      if [[ "$scope" == "user" ]]; then fix="claude plugin update $p@$MKT"
      else fix="$(reinstall_fix "$p" "$scope")"; fi
      warn "$p: installed $have is older than $want, its version at the newest release ($(jq -r '.ref' <<< "$newest")). Fix: ${repoint}claude plugin marketplace update $MKT && $fix, then /reload-plugins. If this WARN comes back, auto-update does not reach this machine"
    else ok "$p @ $have installed"; fi
  done <<< "$LATEST_ROWS"
fi

# --- 5. shadow scan: repo-local names colliding with plugin-shipped names ------
for p in $(jq -r '.plugins | keys[]' "$LOCK"); do
  entry_path="$(jq -r --arg id "$p@$MKT" --arg root "$ROOT" \
    "$RESOLVE_RECORD | .installPath // empty" <<< "$PLUGLIST")"
  [[ -z "$entry_path" || ! -d "$entry_path" ]] && continue
  for sk in "$entry_path"/skills/*/; do
    [[ -d "$sk" ]] || continue
    name="$(basename "$sk")"
    if [[ -d "$ROOT/.claude/skills/$name" ]]; then
      warn "repo-local .claude/skills/$name shadows plugin-shipped $p:$name — deleting it MID-SESSION invalidates the skill registry; delete, commit, then START A FRESH SESSION (docs/namespaces.md)"
    fi
  done
  for ag in "$entry_path"/agents/*.md; do
    [[ -f "$ag" ]] || continue
    name="$(basename "$ag")"
    [[ -f "$ROOT/.claude/agents/$name" ]] && warn "repo-local .claude/agents/$name shadows plugin-shipped $p agent — same collision rules as skills"
  done
done
ok "shadow scan complete"

# --- 6. opt-out scan (informational, once, never shaming) ----------------------
# Every plugin's opt-out is a warn, never a FAIL: turning a plugin off is the owner's choice. For a
# toolkit that another plugin declares, the line names that plugin and the way out, whether or not
# that plugin is on.
# $SETTINGS (the committed file onboard writes, where a hand edit lands) is read alongside the
# local/user pair, and any `false` is reported wherever it sits.
for f in "$SETTINGS" "$LOCAL_SETTINGS" "$USER_SETTINGS"; do
  [[ -f "$f" ]] || continue
  opted="$(jq -r --arg m "@$MKT" '(.enabledPlugins // {}) | to_entries[] | select(.value==false and (.key | endswith($m))) | .key' "$f" 2>/dev/null)"
  for k in $opted; do
    case "${k%@*}" in
      review-toolkit) needed_by="dev-pipeline and intake-toolkit"; verb="need" ;;
      intake-toolkit) needed_by="dev-pipeline"; verb="needs" ;;
      *) needed_by="" ;;
    esac
    if [[ -n "$needed_by" ]]; then
      warn "${k%@*} disabled in $(basename "$f") — you're opting out of its capabilities (see .claude/SECOND-SHIFT.md inventory). $needed_by $verb ${k%@*} turned on. Fix: delete the \"$k\": false entry from that file, or turn $needed_by off too"
    else
      warn "${k%@*} disabled in $(basename "$f") — you're opting out of its capabilities (see .claude/SECOND-SHIFT.md inventory). That's sanctioned; doctor won't mention it again this run."
    fi
  done
done

# --- 7. config-lint -------------------------------------------------------------
CONF="$ROOT/.claude/second-shift.config.json"
if [[ ! -f "$CONF" ]]; then
  bad "no $CONF — run /second-shift:onboard"
elif ! jq empty "$CONF" 2>/dev/null; then
  bad "$CONF is not valid JSON — fix it, then re-run doctor"
else
  # --- 7.15 an agent file for each added reviewer ------------------------------------
  while IFS= read -r reviewer; do
    [[ -n "$reviewer" && ! -f "$ROOT/.claude/agents/$reviewer.md" ]] || continue
    bad "config: reviewers.add names \"$reviewer\", and .claude/agents/$reviewer.md does not exist — this reviewer can never start. Fix: add that file, or delete the entry (a reviewer is a file of this repo, named without a plugin prefix)"
  done < <(jq -r '.reviewers.add[]?.name? // empty' "$CONF" 2>/dev/null)
  # --- 7.2 the servers' env files on this machine ------------------------------------
  # A WARN: only a ticket with design frames starts the servers, and the run copies a missing envFile from its envTemplate.
  # Both paths resolve against the main checkout, as run.sh resolves them, also when doctor runs in a linked worktree
  MAIN_ROOT="$ROOT"
  if common="$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null)"; then
    case "$common" in /*) : ;; *) common="$ROOT/$common" ;; esac
    MAIN_ROOT="$(cd "$common/.." 2>/dev/null && pwd)" || MAIN_ROOT="$ROOT"
  fi
  while IFS=$'\t' read -r sname ef et; do
    [[ -n "$ef" && ! -f "$MAIN_ROOT/$ef" ]] || continue
    [[ -n "$et" && -f "$MAIN_ROOT/$et" ]] && continue
    warn "config: design.liveRender.servers \"$sname\": its envFile $ef is missing on this machine, and there is no envTemplate${et:+ at $et} to copy — /dev-pipeline:run refuses a ticket with design frames as env-not-ready until it exists. Fix: create $MAIN_ROOT/$ef"
  done < <(jq -r '.design.liveRender.servers[]? | objects | [(.name // "" | tostring), (.envFile // "" | tostring), (.envTemplate // "" | tostring)] | @tsv' "$CONF" 2>/dev/null)
  ss="$(jq -r '.design.liveRender.storageState? // "" | strings' "$CONF" 2>/dev/null)"
  case "$ss" in ""|/*) ss_path="$ss" ;; *) ss_path="$MAIN_ROOT/$ss" ;; esac
  if [[ -n "$ss" && ! -f "$ss_path" ]]; then
    warn "config: design.liveRender.storageState: the file $ss_path is missing on this machine — the review's headless browser runs without a stored login until it exists. Fix: let the render harness write its storage-state file there"
  fi

  # --- 7.3 Java for the commands that call Maven or Gradle ---------------------------
  JVM_CALL_RE="(^|[[:space:]/\"'\`(;&|])(mvnw?|gradlew?)([[:space:]\"'\`);&|]|\$)"
  # The wrappers look for Java in the same two places. A `java` that is only present proves
  # nothing: macOS ships one that prints an error.
  java_runs() {
    if [[ -n "${JAVA_HOME:-}" ]]; then "$JAVA_HOME/bin/java" -version; else java -version; fi >/dev/null 2>&1
  }
  jvm_cmd="$(java_runs || jq -r --arg re "$JVM_CALL_RE" 'first(
    ((.commands | objects | to_entries[]) as {$key, $value} | ($value | objects)
      | (("lint", "typecheck", "test", "format") as $k | [$k, .[$k]]),
        (("lanes", "extraLanes") as $k | .[$k] | arrays | .[] | objects | .commands | arrays | .[] | [$k, .]),
        (.testRunners | arrays | .[] | objects | ["testRunners", .command])
      | .[0] |= "commands.\($key).\(.)"),
    (.design | objects | .liveRender | objects
      | (("command", "smokeCommand") as $k | [$k, .[$k]]),
        (.servers | arrays | .[] | objects | ["servers \"\(.name // "")\" start", .start])
      | .[0] |= "design.liveRender.\(.)")
    | select(.[1] | strings | test($re)))
    | "\(.[0]) (\"\(.[1] | gsub("\n"; "\\n"))\")"' "$CONF" 2>/dev/null)"
  if [[ -n "$jvm_cmd" ]]; then
    java_why="there is no JAVA_HOME, and \`java -version\` fails"
    [[ -z "${JAVA_HOME:-}" ]] || java_why="JAVA_HOME is $JAVA_HOME, and $JAVA_HOME/bin/java -version fails"
    warn "config: $jvm_cmd calls Maven or Gradle, and no Java runtime was found: $java_why — the command fails on this machine without Java. Fix: install a JDK, or set JAVA_HOME to one. Ignore this when the command finds its own Java, for example by an inline JAVA_HOME, a launcher or a ~/.mavenrc"
  fi

  DP_PATH="$(jq -r --arg id "dev-pipeline@$MKT" --arg root "$ROOT" \
    "$RESOLVE_RECORD | .installPath // empty" <<< "$PLUGLIST")"
  LINT="$DP_PATH/tools/config-lint.sh"
  # The tier alphabet ships in review-toolkit: hand config-lint the ENABLED copy, which its own
  # sibling resolver (newest cached version) may not be.
  RT_PATH="$(jq -r --arg id "review-toolkit@$MKT" --arg root "$ROOT" \
    "$RESOLVE_RECORD | .installPath // empty" <<< "$PLUGLIST")"
  if [[ -n "$DP_PATH" && -f "$LINT" ]]; then
    if out="$(SECOND_SHIFT_TIER_DOC="${RT_PATH:+$RT_PATH/model-tiering.md}" bash "$LINT" "$CONF" 2>&1)"; then ok "config-lint: $(tail -1 <<< "$out")"
    else
      bad "config-lint violations — fix the file each block names (the committed config, or your .local.json beside it):"
      # while-read (not sed<<<) — SC2001-clean under the CI shellcheck flags
      n=0; while IFS= read -r line; do echo "[doctor]        $line"; n=$((n+1)); [[ "$n" -ge 10 ]] && break; done <<< "$out"
    fi
  else
    warn "dev-pipeline not installed — config-lint skipped (install it, then re-run doctor)"
  fi
  # --- 7.9 config grill: capability that is detectably OFF -------------------------
  # config-lint above is STRUCTURAL — absence is legal for every optional key, so it is
  # incapable of noticing that a capability is off, and no later stage notices either: a
  # capability that is off simply never runs and the run still reports green. The grill is
  # the other half. It ships in THIS plugin (skills/onboard/tools/), so the reach is a
  # sibling skill dir — strictly shorter than the cross-PLUGIN reach section 7 just made
  # for config-lint, and it does not depend on dev-pipeline being installed.
  #
  # A finding is a WARN with its proposal: the config has no key to declare a deliberate
  # opt-out in, so a FAIL here would hold a repo non-zero for a gap its owner weighed and
  # declined. A `notEvaluated` entry is not a finding — it carries no proposal — so it is a
  # note.
  GRILL="${SECOND_SHIFT_CONFIG_GRILL:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../onboard/tools" 2>/dev/null && pwd)/config-grill.sh}"
  if [[ -f "$GRILL" ]]; then
    if gout="$(bash "$GRILL" "$ROOT" "$CONF" 2>/dev/null)"; then
      gcount="$(jq -r '.findings | length' <<< "$gout" 2>/dev/null || echo 0)"
      if [[ "$gcount" == "0" ]]; then ok "config grill: no findings"
      else
        while IFS= read -r line; do
          [[ -n "$line" ]] && warn "$line"
        done < <(jq -r '.findings[] | "config grill [\(.id)] \(.evidence) Fix: \(.proposal)"' <<< "$gout")
      fi
      n=0; while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        echo "[doctor] note  $line"; n=$((n+1)); [[ "$n" -ge 10 ]] && break
      done < <(jq -r '.notEvaluated[] | "config grill not evaluated [\(.id)]: \(.reason)"' <<< "$gout")
    else
      warn "config grill could not run against $CONF — skipped (it never gates on its own failure)"
    fi
  else
    warn "config-grill.sh not found next to doctor (expected at $GRILL) — capability grill skipped"
  fi
fi

# --- 8. verdict ------------------------------------------------------------------
[[ "$NEED_RESTART" -eq 1 ]] && echo "[doctor] note  after installing/updating plugins, RESTART the session — component registration happens at session start"
echo "[doctor] summary: $FAILS failed check(s)"
exit "$FAILS"
