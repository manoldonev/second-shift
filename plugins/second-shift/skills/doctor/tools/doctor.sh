#!/usr/bin/env bash
# doctor.sh — /second-shift:doctor: verify this repo's second-shift INSTALL/CONFIG state
# against the committed lockfile — "is the toolkit actually here, at the pinned versions,
# unshadowed, with a config the installed lane accepts?".
# Exit code = number of FAILs; WARNs are informational. Every FAIL prints its remediation.
# Env injection (selftest): DOCTOR_REPO_ROOT, DOCTOR_PLUGIN_LIST_FILE,
# DOCTOR_MARKETPLACE_LIST_FILE, DOCTOR_USER_SETTINGS, DOCTOR_KNOWN_MARKETPLACES, DOCTOR_GH.
set -uo pipefail

# --- arg parsing ----------------------------------------------------------
# Default (no args) = the install/config verification below; exit code = FAILs.
# --report = assemble a paste-ready feedback bundle (see emit_report); exit 0.
REPORT_MODE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --report) REPORT_MODE=1; shift ;;
    -h|--help)
      echo "usage: doctor.sh [--report]"
      echo "  (no args)  verify install/config state against the lockfile; exit code = number of FAILs"
      echo "  --report   assemble a paste-ready feedback bundle (doctor output + claude plugin list --json"
      echo "             + redacted config + newest run log excerpt) for a feedback issue; exit 0"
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
# Despite its name, CLAUDE_CODE_PLUGIN_CACHE_DIR is the plugins root, not the cache/ under it.
KNOWN_MARKETPLACES="${DOCTOR_KNOWN_MARKETPLACES:-${CLAUDE_CODE_PLUGIN_CACHE_DIR:-$CLAUDE_HOME/plugins}/known_marketplaces.json}"
MKT="second-shift"
FAILS=0
ok()   { echo "[doctor] OK    $1"; }
warn() { echo "[doctor] WARN  $1"; }
bad()  { echo "[doctor] FAIL  $1"; FAILS=$((FAILS+1)); }

# --- report mode (--report): assemble a paste-ready feedback bundle -----------
# For a zero-telemetry project, structured issues ARE the analytics. This mode
# gathers the evidence the feedback issue forms ask for in one command, so a filer
# never hand-assembles (and never pastes an UNredacted config). It never gates:
# it captures the normal check run's output but always exits 0.

# Redact secret-SHAPED keys (best-effort, defensive — the config carries no true
# secret today). Matches on the KEY name, so non-secret identifiers (clientId,
# appName, installationId) are preserved while a future token/secret/password is
# masked. jq `walk` handles nested objects (e.g. tracker.bot.app).
redact_config() { # $1 = config path
  jq 'walk(
        if type == "object" then
          with_entries(
            if (.key | ascii_downcase
                 | test("secret|token|password|passwd|passphrase|privatekey|apikey|accesskey|signingkey|authorization|bearer|pem|credential"))
            then .value = "***REDACTED***" else . end)
        else . end)' "$1" 2>/dev/null || echo "(config unreadable or invalid JSON)"
}

# Newest run → the abort-relevant lines. A detached /dev-pipeline:run writes its whole log to
# `<pipeline-state>/<issue>-lean-run-<stamp>.log`, whose tail carries the `terminal: <slug>` line
# and the reason before it, so that tail is what the feedback forms ask for. A run in the
# foreground leaves only its per-run directory `run-<issue>/<run-id>/` (check, smoke and
# session files); its listing says which run it was and how far it got. Each glob is guarded
# against literal-pattern expansion when the dir is empty/absent (a fresh clone has no runs).
#
# The tail is deliberately UNREDACTED, unlike the config section beside it in the same
# paste-ready bundle: the log is the scheduler's own lines plus the check commands' names, and
# the bundle header tells the reader to review before posting.
state_excerpt() {
  local dir="$ROOT/.claude/pipeline-state" newest="" f
  if [[ -d "$dir" ]]; then
    for f in "$dir"/*-lean-run-*.log; do
      [[ -e "$f" ]] || continue                       # no-match glob → skip
      [[ -z "$newest" || "$f" -nt "$newest" ]] && newest="$f"
    done
    if [[ -n "$newest" ]]; then
      echo "// $(basename "$newest") (tail)"
      tail -n 40 "$newest"
      return 0
    fi
    for f in "$dir"/run-*/*/; do
      [[ -d "$f" ]] || continue                       # no-match glob → skip
      [[ -z "$newest" || "$f" -nt "$newest" ]] && newest="$f"
    done
  fi
  if [[ -n "$newest" ]]; then
    echo "// ${newest#"$dir"/} (foreground run — no log file; its files:)"
    ls -1 "$newest"
  else
    echo "no pipeline runs recorded (.claude/pipeline-state/ is empty or absent)"
  fi
}

# RESOLVE_RECORD — the install record that actually loads for `$id` at `$root`. A PROJECT-scope
# record here wins when one exists: docs/team-rollout.md gives the project level precedence in
# this harness, so the verdict then describes what is served. `sort_by(.lastUpdated) | last`
# alone decided it by which record was touched most recently, which on a machine carrying both
# is reliably the freshly-minted stale project one — so doctor could FAIL "behind" against a
# record while grading the wrong artifact. Used for the version verdict AND for every installPath
# lookup, --report's included, so the shadow scan and config-lint read the same record the
# verdict describes.
# shellcheck disable=SC2016 # a jq program — $id/$root are jq's --arg bindings, not shell vars
RESOLVE_RECORD='[.[] | select(.id==$id and ((.projectPath // "") == $root or .scope=="user" or .scope=="local"))]
  | ((map(select(.scope=="project" and ((.projectPath // "") == $root))) | sort_by(.lastUpdated // "") | last)
     // (sort_by(.lastUpdated // "") | last))
  // empty'
emit_report() {
  # Re-entry guard. This function re-invokes THIS script below for its nested check run,
  # so reaching it from that nested run is not a wrong report — it is unbounded recursion,
  # forking until the machine dies. Guarded HERE, at the dangerous operation itself,
  # rather than at the dispatch that calls it: the dispatch is a comparison, and a
  # comparison is one operator flip away from being satisfied by the nested run, which is
  # exactly how the nightly mutation sweep took a CI runner down twice. A guard on the
  # operation holds no matter how control arrived at it.
  if [[ -n "${DOCTOR_REPORT_NESTED:-}" ]]; then
    echo "[doctor] refusing a nested report run (re-entry guard)" >&2
    return 0
  fi
  local conf="$ROOT/.claude/second-shift.config.json" pluglist
  if [[ -n "${DOCTOR_PLUGIN_LIST_FILE:-}" ]]; then pluglist="$(cat "$DOCTOR_PLUGIN_LIST_FILE")"
  else pluglist="$(claude plugin list --json 2>/dev/null)" || pluglist="[]"; fi

  echo "## second-shift feedback report"
  echo
  echo "Paste this whole block into your feedback issue. Sensitive-shaped config values are auto-redacted — review before posting."
  echo
  echo "### doctor output"
  echo '```'
  # Nested no-arg run: the normal checks (inherits DOCTOR_* injections). The marker is
  # load-bearing — it is what the re-entry guard at the top of this function reads.
  DOCTOR_REPORT_NESTED=1 bash "$0" 2>&1 || true
  echo '```'
  echo
  echo "### claude plugin list --json"
  echo '```json'
  echo "$pluglist"
  echo '```'
  echo
  echo "### redacted config (.claude/second-shift.config.json)"
  echo '```json'
  if [[ -f "$conf" ]]; then redact_config "$conf"; else echo "(no config found at $conf)"; fi
  echo '```'
  echo
  echo "### context coverage (review-context sections)"
  echo '```'
  # One informational line from the review-toolkit section lint (which reviewers run
  # degraded). Resolve review-toolkit cross-plugin: env override -> pluglist installPath.
  # Never affects doctor's exit code (this is --report mode, which always exits 0).
  local rt_root="${SECOND_SHIFT_REVIEW_TOOLKIT_ROOT:-}"
  if [[ -z "$rt_root" ]] && command -v jq >/dev/null 2>&1; then
    rt_root="$(jq -r --arg id "review-toolkit@$MKT" --arg root "$ROOT" "$RESOLVE_RECORD | .installPath // empty" <<< "$pluglist" 2>/dev/null || true)"
  fi
  if [[ -n "$rt_root" && -x "$rt_root/scripts/check-review-context-sections.sh" ]]; then
    bash "$rt_root/scripts/check-review-context-sections.sh" --report "$ROOT" 2>&1 || true
  else
    echo "(review-toolkit not resolved — section coverage unavailable)"
  fi
  echo '```'
  echo
  echo "### pipeline-state excerpt (newest run)"
  echo '```'
  state_excerpt
  echo '```'
}

if [[ "$REPORT_MODE" -eq 1 ]]; then emit_report; exit 0; fi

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
# One snapshot, shared with scope-shadows.sh below: doctor has already asked for the plugin list,
# and the helper reads the same DOCTOR_PLUGIN_LIST_FILE override the selftest injects — so handing
# it this run's bytes costs one temp file and removes both a second `claude` call and any chance
# the two grade different snapshots.
if [[ -z "${DOCTOR_PLUGIN_LIST_FILE:-}" ]] && PLUGLIST_FILE="$(mktemp 2>/dev/null)"; then
  trap 'rm -f "$PLUGLIST_FILE"' EXIT
  printf '%s\n' "$PLUGLIST" > "$PLUGLIST_FILE"
  export DOCTOR_PLUGIN_LIST_FILE="$PLUGLIST_FILE"
fi

# --- 1. lockfile + settings presence ---------------------------------------
[[ -f "$LOCK" ]] && jq empty "$LOCK" 2>/dev/null \
  && ok "lockfile present + parses" \
  || { bad "no valid $LOCK — run /second-shift:onboard (it writes the lockfile)"; echo "[doctor] summary: $FAILS failed check(s)"; exit "$FAILS"; }
SETTINGS_OK=0
if [[ -f "$SETTINGS" ]]; then SETTINGS_OK=1; ok "project settings present"
else bad "no $SETTINGS — run /second-shift:onboard"; fi

LOCK_REF="$(jq -r '.marketplace.ref // ""' "$LOCK")"
# Read here rather than at §4's first use: §3's user-scope rollback remediation names the
# marketplace registration as its lever, and that string needs the repo.
LOCK_REPO="$(jq -r '.marketplace.repo' "$LOCK")"
SET_REF=""
SET_AUTO="false"
if [[ "$SETTINGS_OK" -eq 1 ]]; then
  SET_REF="$(jq -r --arg m "$MKT" '.extraKnownMarketplaces[$m].source.ref // ""' "$SETTINGS" 2>/dev/null)"
  SET_AUTO="$(jq -r --arg m "$MKT" '.extraKnownMarketplaces[$m].autoUpdate == true' "$SETTINGS" 2>/dev/null)"
fi

# --- 1.5 plugins the marketplace no longer ships -----------------------------------
# Every other check skips these names, so this WARN is the only line about one of them.
RETIRED_PLUGINS="audit-toolkit"
is_retired() { [[ " $RETIRED_PLUGINS " == *" $1 "* ]]; }
for p in $RETIRED_PLUGINS; do
  steps=""
  while IFS= read -r s; do
    [[ -z "$s" ]] || steps+="; claude plugin uninstall $p@$MKT --scope $s"
  done < <(jq -r --arg id "$p@$MKT" --arg root "$ROOT" \
    '[.[] | select(.id == $id and (.projectPath // $root) == $root) | .scope // empty] | unique[]' <<< "$PLUGLIST" 2>/dev/null)
  if jq -e --arg p "$p" '.plugins | has($p)' "$LOCK" >/dev/null 2>&1; then steps+="; delete the \"$p\" line from $LOCK"; fi
  for f in "$SETTINGS" "$LOCAL_SETTINGS" "$USER_SETTINGS"; do
    if [[ -f "$f" ]] && jq -e --arg k "$p@$MKT" '.enabledPlugins | has($k)' "$f" >/dev/null 2>&1; then steps+="; delete \"$p@$MKT\" from enabledPlugins in $f"; fi
  done
  [[ -z "$steps" ]] || warn "$p is retired: this marketplace no longer ships it. Fix: ${steps#; } (docs/migrations/v2-to-v3.md)"
done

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
if [[ "$SETTINGS_OK" -eq 1 ]] && { [[ "$FROZEN_REF" -eq 1 ]] || { [[ "$SET_AUTO" != "true" ]] && jq -e --arg retired "$RETIRED_PLUGINS" '[.plugins | del(.[$retired | split(" ")[]]) | .[] | select(. != "latest")] | length > 0' "$LOCK" >/dev/null 2>&1; }; }; then
  warn "this repo is pinned to ${LOCK_REF:-a release}: teammates stay on it until someone opens an upgrade PR, and with user-scope installs it holds per machine, not per repo. Recommended: follow stable with auto-update — re-run /second-shift:onboard and choose it"
elif [[ "$SETTINGS_OK" -eq 1 ]] && [[ "$SET_AUTO" == "true" || ( -n "$SET_REF" && "$SET_REF" != "main" ) ]]; then
  MOVING_REPO=1
fi
LISTED="$([[ "$SETTINGS_OK" -eq 1 ]] && jq -r --arg m "@$MKT" --arg retired "$RETIRED_PLUGINS" '(.enabledPlugins // {}) | del(.[($retired | split(" ")[]) + $m]) | to_entries[] | select(.value == true and (.key | endswith($m))) | .key' "$SETTINGS" 2>/dev/null | paste -sd, - | sed 's/,/, /g')"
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
# Redundant-record classification, computed once for every plugin (the helper groups by id
# itself). Its rows drive the WARNs after this loop; its scope answer is what makes the two
# drift remediations below adaptive.
DOCTOR_TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCOPE_SHADOWS="${SECOND_SHIFT_SCOPE_SHADOWS:-$DOCTOR_TOOLS/scope-shadows.sh}"
SHADOW_ROWS=""
[[ -f "$SCOPE_SHADOWS" ]] && SHADOW_ROWS="$(bash "$SCOPE_SHADOWS" --root "$ROOT" --marketplace "$MKT" 2>/dev/null)"
other_mkt_uninstall() { # $1 marketplace, $2 scope
  local line="claude plugin uninstall second-shift@$1 --scope $2"
  if [[ "$2" == "project" ]]; then
    line+=" — CAUTION: that also edits the committed .claude/settings.json; review it with git diff -- .claude/settings.json before you commit"
  fi
  printf '%s' "$line"
}
OTHER_MKT_UNINSTALLS=""
while IFS=$'\t' read -r kind _ om os; do
  [[ "$kind" == "other-marketplace" ]] || continue
  OTHER_MKT_UNINSTALLS="${OTHER_MKT_UNINSTALLS:+$OTHER_MKT_UNINSTALLS, then }$(other_mkt_uninstall "$om" "$os")"
done <<< "$SHADOW_ROWS"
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
  is_retired "$p" && continue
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
    # A copy from another marketplace cannot serve the pin. User scope matches the README's hand
    # setup, so the marketplace copy serves every repo the other copy served before its uninstall.
    if [[ "$p" == "second-shift" && -n "$OTHER_MKT_UNINSTALLS" ]]; then
      fix="$MKT_ADD && claude plugin install $p@$MKT, at user scope, then $OTHER_MKT_UNINSTALLS (a copy from another marketplace is unpinned, so it cannot serve the lockfile entry)"
    fi
    if [[ "$enabled_in_settings" == "true" ]]; then
      bad "$p: enabled in project settings but NOT installed (fresh clone / skipped trust prompt — the most common state). Fix: $fix"
    else
      bad "$p: in the lockfile but neither installed nor enabled here. Fix: $fix"
    fi
    NEED_RESTART=1; continue
  fi
  have="$(jq -r '.version' <<< "$entry")"
  scope="$(jq -r '.scope // ""' <<< "$entry")"
  # "latest" is presence-only, except in a repo that follows a moving ref: §4.2 grades those
  # installs, because the fix depends on the registration §4 reads.
  if [[ "$want" == "latest" ]]; then
    if [[ "$MOVING_REPO" -eq 1 ]]; then LATEST_ROWS+="$p"$'\t'"$have"$'\t'"$scope"$'\n'
    else ok "$p @ $have installed (lockfile tracks latest)"; fi
    continue
  fi
  # Both drift branches name the scope of the record they just graded. On a USER-scope record the
  # ahead branch has no project pin behind it for a reinstall to resolve against, so a reinstall
  # re-serves the same newer version — a no-op that reads as a fix.
  if [[ "$have" == "$want" ]]; then ok "$p @ $want installed"
  elif semver_lt "$have" "$want"; then
    if [[ "$scope" == "user" ]]; then
      bad "$p: installed $have, lockfile wants $want. Fix: claude plugin marketplace update $MKT && claude plugin update $p@$MKT (the record is USER-scope; 'update' is the upgrade verb, 'install' would no-op)"
    else
      bad "$p: installed $have, lockfile wants $want. Fix: claude plugin marketplace update $MKT && $(reinstall_fix "$p" "$scope")"
    fi
    NEED_RESTART=1
  else
    if [[ "$scope" == "user" ]]; then
      bad "$p: installed $have is ahead of the lockfile ($want) — rollback case, and the record is USER-scope, so what it serves is decided by the marketplace registration ref, not by this repo's pin. Fix: re-point the registration (claude plugin marketplace add $LOCK_REPO@${LOCK_REF:-<ref>} — in-place replace, no uninstalls), then claude plugin update $p@$MKT. Do not reinstall: with no project pin behind the record it re-serves the same version. The registration line below reports the same lever."
    else
      bad "$p: installed $have is ahead of the lockfile ($want) — rollback case. Fix: claude plugin marketplace update $MKT (settings pin ${SET_REF:-$LOCK_REF} resolves the older catalog) && $(reinstall_fix "$p" "$scope")"
    fi
    NEED_RESTART=1
  fi
done

# Redundant project-scope records (WARN, never FAIL). Reported ALONGSIDE the version verdict
# above and never folded into it: that verdict grades the record that loads, this one grades
# whether the record should exist at all. The severity matches §4's ref-less-registration shadow,
# the directly analogous "this machine shadows the pin" condition — doctor's exit code is a count
# of FAILs, and a FAIL here would take every repo on a user-scope machine non-zero for a
# condition whose own remediation edits a committed file.
while IFS=$'\t' read -r kind sp spv suv; do
  [[ "$kind" == "shadowed" ]] && ! is_retired "$sp" || continue
  warn "$sp: the project-scope record ($spv) is redundant — a user-scope record ($suv) already serves this plugin, and only the CURRENT repo is ever realigned, so the project one rots behind it. Fix: claude plugin uninstall $sp@$MKT --scope project — that also deletes \"$sp@$MKT\" from the committed .claude/settings.json enabledPlugins; commit that deletion, since second-shift installs at user scope"
done <<< "$SHADOW_ROWS"
# While second-shift@second-shift is not served, the not-installed FAIL above carries this uninstall.
if [[ -n "$(jq -c --arg id "second-shift@$MKT" --arg root "$ROOT" "$RESOLVE_RECORD" <<< "$PLUGLIST")" ]]; then
  while IFS=$'\t' read -r kind _ om os; do
    [[ "$kind" == "other-marketplace" ]] || continue
    warn "second-shift: a copy from the $om marketplace is installed at $os scope beside second-shift@$MKT — the lockfile pins the $MKT marketplace copy, and the other copy updates outside that pin. Fix: $(other_mkt_uninstall "$om" "$os")"
  done <<< "$SHADOW_ROWS"
fi

# --- 3.5 upgrade skew: a review-toolkit older than the plugins that read it ----------------
# review-toolkit ships the intake Workflow scripts intake-toolkit copies and the tier alphabet
# dev-pipeline's config-lint reads. Plugins update one at a time and none declares a dependency,
# so a machine mid-upgrade can serve a new reader beside a review-toolkit that lacks them. There
# is no fallback search: the fix is to update the set together.
rt_rec="$(jq -c --arg id "review-toolkit@$MKT" --arg root "$ROOT" "$RESOLVE_RECORD" <<< "$PLUGLIST")"
rt_path="$(jq -r '.installPath // empty' <<< "${rt_rec:-null}")"
if [[ -n "$rt_path" && -d "$rt_path" && "$(jq -r '.enabled != false' <<< "$rt_rec")" == "true" ]]; then
  lacks=""
  for p in dev-pipeline intake-toolkit; do
    [[ "$(jq -r --arg id "$p@$MKT" --arg root "$ROOT" "$RESOLVE_RECORD | .enabled != false" <<< "$PLUGLIST")" == "true" ]] || continue
    case "$p" in
      dev-pipeline)   needs="model-tiering.md" ;;
      intake-toolkit) needs="workflows/intake-fanout.mjs workflows/intake-review.mjs" ;;
    esac
    for f in $needs; do
      [[ -f "$rt_path/$f" ]] || lacks="${lacks:+$lacks, }$p reads $f"
    done
  done
  if [[ -n "$lacks" ]]; then
    bad "review-toolkit $(jq -r '.version' <<< "$rt_rec") predates the fan-out move — update all second-shift plugins together (/second-shift:local-dev-refresh). This install lacks what they read: $lacks ($rt_path)"
    NEED_RESTART=1
  fi
fi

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

# --- 4.1 is auto-update on for this marketplace on this machine? ---------------
# Claude Code's order: the highest-precedence settings file with an entry decides whole, so its
# missing autoUpdate hides a lower file's; only then known_marketplaces.json; then off. The user
# settings come after the project ones, and a MOVING_REPO always has a project entry, so the user
# file can never decide here and is not read.
if [[ "$MOVING_REPO" -eq 1 && "$REG_MOVES" -eq 1 ]]; then
  auto_env=""
  if [[ "${FORCE_AUTOUPDATE_PLUGINS:-}" != "1" ]]; then
    [[ "${DISABLE_UPDATES:-}" == "1" ]] && auto_env="DISABLE_UPDATES"
    [[ "${DISABLE_AUTOUPDATER:-}" == "1" ]] && auto_env="${auto_env:+$auto_env, }DISABLE_AUTOUPDATER"
    # Any non-empty value counts for this one, 0 and false included.
    [[ -n "${CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-}" ]] && auto_env="${auto_env:+$auto_env, }CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"
  fi
  auto=""; auto_from=""; auto_hidden=""; auto_why=""
  for f in "$LOCAL_SETTINGS" "$SETTINGS"; do
    [[ -f "$f" ]] || continue
    auto_entry="$(jq -c --arg m "$MKT" '.extraKnownMarketplaces[$m] | objects' "$f" 2>/dev/null)"
    [[ -n "$auto_entry" ]] || continue
    auto_from="the project settings (.claude/settings.json)"
    [[ "$f" == "$LOCAL_SETTINGS" ]] && auto_from="the local settings (.claude/settings.local.json)"
    auto="$(jq -r '.autoUpdate | booleans' <<< "$auto_entry")"
    break
  done
  if [[ -z "$auto" ]]; then
    auto_hidden="; the entry in $auto_from does not set it"
    auto_from="$KNOWN_MARKETPLACES"
    if [[ ! -f "$KNOWN_MARKETPLACES" ]]; then auto_why="$KNOWN_MARKETPLACES does not exist"
    else
      auto="$(jq -r --arg m "$MKT" '(objects | .[$m] | objects) // null
        | if . == null then "no-entry" elif has("autoUpdate") | not then "false"
          elif (.autoUpdate | type) == "boolean" then .autoUpdate else "not-boolean" end' "$KNOWN_MARKETPLACES" 2>/dev/null)" || auto=""
      case "$auto" in
        true|false)  : ;;
        no-entry)    auto_why="$KNOWN_MARKETPLACES has no $MKT entry" ;;
        not-boolean) auto_why="autoUpdate of $MKT in $KNOWN_MARKETPLACES is not true or false" ;;
        *)           auto_why="$KNOWN_MARKETPLACES is not valid JSON" ;;
      esac
    fi
  fi
  if [[ -n "$auto_env" ]]; then
    warn "auto-update is off for every marketplace on this machine: $auto_env is set in the environment. Fix: unset it, or set FORCE_AUTOUPDATE_PLUGINS=1"
  elif [[ -n "$auto_why" ]]; then
    echo "[doctor] note  whether auto-update is on for the $MKT marketplace is unknown: $auto_why$auto_hidden"
  elif [[ "$auto" == "true" ]]; then
    ok "auto-update is on for the $MKT marketplace: $auto_from decides"
  else
    warn "auto-update is off for the $MKT marketplace on this machine: $auto_from decides$auto_hidden. Fix: /plugin → Marketplaces → $MKT → Enable auto-update; when that changes .claude/settings.json, commit it"
  fi
fi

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
    else ok "$p @ $have installed (lockfile tracks latest)"; fi
  done <<< "$LATEST_ROWS"
fi

# --- 5. shadow scan: repo-local names colliding with plugin-shipped names ------
for p in $(jq -r '.plugins | keys[]' "$LOCK"); do
  is_retired "$p" && continue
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
# Every plugin's opt-out is a warn, never a FAIL: the lane runs with any one of them off.
# $SETTINGS (the committed file onboard writes, where a hand edit lands) is read alongside the
# local/user pair, and any `false` is reported wherever it sits.
for f in "$SETTINGS" "$LOCAL_SETTINGS" "$USER_SETTINGS"; do
  [[ -f "$f" ]] || continue
  opted="$(jq -r --arg m "@$MKT" '(.enabledPlugins // {}) | to_entries[] | select(.value==false and (.key | endswith($m))) | .key' "$f" 2>/dev/null)"
  for k in $opted; do
    is_retired "${k%@*}" && continue
    warn "${k%@*} disabled in $(basename "$f") — you're opting out of its capabilities (see .claude/SECOND-SHIFT.md inventory). That's sanctioned; doctor won't mention it again this run."
  done
done

# --- 6.5 stale consumer CI from the retired verdict-record lane -------------------
# The merge-boundary evidence check and the delta guard read a committed verdict record the lane
# no longer writes, so an installed copy reds (or silently skips) every pipeline PR. Onboard no
# longer emits them; a consumer that accepted them earlier removes them by hand. One FAIL for
# the set: it is one removal PR.
stale_ci=()
for f in .github/workflows/second-shift-ci.yml .claude/tools/second-shift-ci-check.sh \
         .github/workflows/second-shift-delta-guard.yml .claude/tools/second-shift-delta-guard.sh; do
  [[ -e "$ROOT/$f" ]] && stale_ci+=("$f")
done
while IFS= read -r f; do
  [[ -n "$f" ]] || continue
  f="${f#"$ROOT"/}"
  case " ${stale_ci[*]-} " in *" $f "*) continue ;; esac
  stale_ci+=("$f")
done < <(for d in .github .claude; do   # .claude/worktrees: other branches' checkouts, not this one
           # find prunes, grep only reads files: grep's own -r/--exclude-dir differ across BSD releases
           [[ -d "$ROOT/$d" ]] && find "$ROOT/$d" -type d \( -name pipeline-state -o -name audit -o -name worktrees \) -prune \
             -o -type f -exec grep -lF LANE_VERDICT_SUFFIX {} + 2>/dev/null
         done)
if [[ "${#stale_ci[@]}" -gt 0 ]]; then
  bad "stale second-shift CI from the retired verdict-record lane: ${stale_ci[*]} — these read a committed verdict record /dev-pipeline:run no longer writes. Fix: delete them (and any needs:/if: lines wiring second-shift-delta-guard into your own workflows, and the \"second-shift evidence\" required status check in branch protection). Keep second-shift-unclaim.* — it is current (docs/migrations/v2-to-v3.md)"
fi

# --- 6.6 extension file names ------------------------------------------------------------
# Every file under .claude/second-shift/ must match a name the installed plugins read, or the
# consumer's .known-extensions allowlist: a typo'd name is otherwise silently never consulted.
# One FAIL per unknown file; a missing manifest is a broken install, never a clean pass. Silent
# when the check is clean, including when .claude/second-shift/ does not exist.
ext_rc=0
ext_err="$(bash "$DOCTOR_TOOLS/check-extensions.sh" "$ROOT" 2>&1 >/dev/null)" || ext_rc=$?
case "$ext_rc" in
  0) : ;;
  1) ext_unknown=0
     while IFS= read -r line; do
       [[ "$line" == UNKNOWN-EXTENSION:* ]] || continue
       ext_unknown=$((ext_unknown + 1))
       bad "${line#UNKNOWN-EXTENSION: }. Fix: rename it to a known name (see the manifest beside doctor), or list it in .claude/second-shift/.known-extensions"
     done <<< "$ext_err"
     # set -e in the check also exits 1: no file named means it died, not that it passed
     [[ "$ext_unknown" -gt 0 ]] || bad "extension check could not run (rc=1): $(tail -1 <<< "$ext_err")" ;;
  2) bad "extension lint cannot run: $(sed -n 's/^check-extensions: //p' <<< "$ext_err" | head -n 1) — reinstall second-shift (claude plugin update second-shift@$MKT)" ;;
  *) bad "extension check could not run (rc=$ext_rc): $(tail -1 <<< "$ext_err")" ;;
esac

# --- 6.65 sections inside the context files (informational, never a FAIL) ------------------
ctx_lint="${SECOND_SHIFT_REVIEW_TOOLKIT_ROOT:-$rt_path}/scripts/check-review-context-sections.sh"
if [[ -f "$ctx_lint" ]]; then
  ctx_rc=0
  ctx_err="$(bash "$ctx_lint" "$ROOT" 2>&1 >/dev/null)" || ctx_rc=$?
  if [[ "$ctx_rc" -ne 0 ]]; then
    warn "the section check of the context files could not run (rc=$ctx_rc): $(tail -1 <<< "$ctx_err")"
  else
    while IFS= read -r line; do
      [[ -n "$line" ]] && warn "${line#check-review-context-sections: WARN — }"
    done <<< "$ctx_err"
  fi
fi

# --- 6.7 is the review status required? (informational, never a FAIL) ----------------------
# /dev-pipeline:run posts its bound verdict as the `second-shift/review` commit status. Requiring
# it is the consumer's branch-protection choice (onboard writes no protection), so doctor only
# says which it is. Classic protection and rulesets are both read, with plain read access; any
# read that fails (no gh, no auth, offline, no GitHub remote) is "unknown", never a finding.
REVIEW_STATUS="second-shift/review"
DGH="${DOCTOR_GH:-gh}"
rs_why=""
if ! command -v "$DGH" >/dev/null 2>&1; then rs_why="gh is not installed"
elif ! rs_repo="$(cd "$ROOT" && "$DGH" repo view --json nameWithOwner,defaultBranchRef --jq '.nameWithOwner + " " + .defaultBranchRef.name' 2>/dev/null)" \
     || [[ "$rs_repo" != */*" "?* ]]; then rs_why="the GitHub repo could not be read (gh not authenticated, offline, or no GitHub remote)"
else
  rs_slug="${rs_repo% *}"; rs_branch="${rs_repo#* }"
  if ! rs_classic="$("$DGH" api "repos/$rs_slug/branches/$rs_branch" --jq '[.protection.required_status_checks.contexts[]?, .protection.required_status_checks.checks[]?.context] | .[]' 2>/dev/null)" \
     || ! rs_rules="$("$DGH" api "repos/$rs_slug/rules/branches/$rs_branch" --jq '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context' 2>/dev/null)"; then
    rs_why="the protection of $rs_branch could not be read"
  elif grep -qxF "$REVIEW_STATUS" <<< "$rs_classic"$'\n'"$rs_rules"; then
    ok "default branch $rs_branch requires the $REVIEW_STATUS status — a head pushed after its review cannot merge without a new one"
  else
    echo "[doctor] note  default branch $rs_branch does not require the $REVIEW_STATUS status — /dev-pipeline:run posts it on every reviewed head; requiring it is your branch-protection choice (docs/team-rollout.md, \"What is a gate here\")"
  fi
fi
[[ -z "$rs_why" ]] || echo "[doctor] note  whether the default branch requires the $REVIEW_STATUS status is unknown: $rs_why"

# --- 7. config-lint -------------------------------------------------------------
CONF="$ROOT/.claude/second-shift.config.json"
if [[ ! -f "$CONF" ]]; then
  bad "no $CONF — run /second-shift:onboard"
elif ! jq empty "$CONF" 2>/dev/null; then
  bad "$CONF is not valid JSON — fix it, then re-run doctor"
else
  # --- 7.1 removed keys --------------------------------------------------------------
  # Named here, independently of config-lint below, so a repo whose dev-pipeline is not installed
  # yet still learns what to delete. One FAIL per key: each is its own edit.
  cv="$(jq -r '.configVersion // empty' "$CONF")"
  case "$cv" in
    ''|*[!0-9]*) : ;;   # config-lint names a missing or non-numeric version
    *) [[ "$cv" -lt 3 ]] && bad "config: configVersion is $cv — this toolkit reads configVersion 3. Fix: set \"configVersion\": 3 and apply docs/migrations/v2-to-v3.md" ;;
  esac
  while IFS=$'\t' read -r key hint; do
    [[ -n "$key" ]] && bad "config: $key was removed in configVersion 3 — $hint Fix: delete it (docs/migrations/v2-to-v3.md)"
  done < <(jq -r '
    def lr: if (.design | type) == "object" and (.design.liveRender | type) == "object" then .design.liveRender else {} end;
    [ (if has("topology") then ["topology", "nothing reads it: the base branch is the top-level baseBranch (unset: the remote default branch), and commands is keyed by this checkout\u0027s directory name (or a sole key)."] else empty end),
      (if has("gates") then ["gates", "nothing reads it."] else empty end),
      (if has("stageParams") then ["stageParams", (if (.stageParams | type) == "object" and (.stageParams | has("webComponentGlobs")) then "move webComponentGlobs to reviewers.webComponentGlobs first; nothing reads the rest." else "nothing reads it." end)] else empty end),
      (if has("grillWaivers") then ["grillWaivers", "config grill findings are advisory warnings now, so there is nothing to waive."] else empty end),
      ((.commands // {}) | if type == "object" then (to_entries[] | select((.value | type) == "object" and (.value | has("lintAutofixes")))
        | ["commands.\(.key).lintAutofixes", "the scheduler runs lint as a blocking check in the worktree; give lint its non-mutating command."]) else empty end),
      (if lr | has("tolerancePx") then ["design.liveRender.tolerancePx", "the pixel compare is replaced by the route smoke; set design.liveRender.smokeCommand."] else empty end),
      (if lr | has("cwd") then ["design.liveRender.cwd", "the render command runs in the ticket worktree; put any cd into the command itself. If it named another repo, that repo owns design: move the whole design block into its own config."] else empty end)
    ] | .[] | @tsv' "$CONF" 2>/dev/null)
  if jq -e '(.reviewers | type) == "object" and (.reviewers | has("default"))' "$CONF" >/dev/null 2>&1; then
    bad "config: reviewers.default was removed — nothing read it. Fix: delete it (docs/migrations/v2-to-v3.md)"
  fi
  if jq -e '(.paths | type) == "object" and (.paths | has("pipelineStateDir"))' "$CONF" >/dev/null 2>&1; then
    bad "config: paths.pipelineStateDir was removed — the intake receipt and the run logs always live in .claude/pipeline-state. Fix: delete it (docs/migrations/v2-to-v3.md)"
  fi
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
  # LOCKSTEP-BEGIN jvm-call-pattern
  JVM_CALL_RE="(^|[[:space:]/\"'\`(;&|])(mvnw?|gradlew?)([[:space:]\"'\`);&|]|\$)"
  # LOCKSTEP-END jvm-call-pattern
  # The wrappers look for Java in the same two places. A `java` that is only present proves
  # nothing: macOS ships one that prints an error.
  java_runs() {
    if [[ -n "${JAVA_HOME:-}" ]]; then "$JAVA_HOME/bin/java" -version; else java -version; fi >/dev/null 2>&1
  }
  ASSIGN_RE="[A-Za-z_][A-Za-z0-9_]*=(\"[^\"]*\"|'[^']*'|\\\$\\([^)]*\\)|[^[:space:]])*"
  JVM_NAME_RE="(mvnw?|gradlew?)"
  JVM_LAUNCH_RE="^((env[[:space:]]+)?(${ASSIGN_RE}[[:space:]]+)*(\"([^\"]*/)?$JVM_NAME_RE\"|'([^']*/)?$JVM_NAME_RE'|([^[:space:]\"']*/)?$JVM_NAME_RE))([[:space:])]|\$)"
  JVM_SETUP_RE="^((cd|export)[[:space:]].*|${ASSIGN_RE}[[:space:]]*)\$"
  # A command can bring its own Java: an inline JAVA_HOME, or a launcher or a ~/.mavenrc that sets
  # one. So run its launcher with --version, after only the cd, export and assignment parts before it.
  launcher_finds_java() { # $1 command
    local part setup=""
    while IFS= read -r part; do
      part="${part#"${part%%[![:space:](]*}"}"
      if [[ "$part" =~ $JVM_LAUNCH_RE ]]; then
        (cd "$ROOT" && bash -c "$setup${BASH_REMATCH[1]} --version") </dev/null >/dev/null 2>&1
        return
      elif [[ "$part" =~ $JVM_SETUP_RE ]]; then setup+="$part && "
      elif [[ "$part" == *")"* ]]; then setup=""   # the subshell that held the cd is closed
      fi
    done < <(awk '{ gsub(/&&|\|\||;/, "\n") } 1' <<< "$1")
    return 1
  }
  jvm_cmd=""
  while IFS=$'\t' read -r jvm_key jvm_text; do
    [[ -n "$jvm_text" ]] || continue
    launcher_finds_java "$jvm_text" && continue
    jvm_cmd="$jvm_key (\"$jvm_text\")"
    break
  done < <(java_runs || jq -r --arg re "$JVM_CALL_RE" '
    ((.commands | objects | to_entries[]) as {$key, $value} | ($value | objects)
      | (("lint", "typecheck", "test", "format") as $k | [$k, .[$k]]),
        (("lanes", "extraLanes") as $k | .[$k] | arrays | .[] | objects | .commands | arrays | .[] | [$k, .]),
        (.testRunners | arrays | .[] | objects | ["testRunners", .command])
      | .[0] |= "commands.\($key).\(.)"),
    (.design | objects | .liveRender | objects
      | (("command", "smokeCommand") as $k | [$k, .[$k]]),
        (.servers | arrays | .[] | objects | ["servers \"\(.name // "")\" start", .start])
      | .[0] |= "design.liveRender.\(.)")
    | select(.[1] | strings | test($re)) | @tsv' "$CONF" 2>/dev/null)
  if [[ -n "$jvm_cmd" ]]; then
    java_why="there is no JAVA_HOME, and \`java -version\` fails"
    [[ -z "${JAVA_HOME:-}" ]] || java_why="JAVA_HOME is $JAVA_HOME, and $JAVA_HOME/bin/java -version fails"
    warn "config: $jvm_cmd calls Maven or Gradle, and no Java runtime was found: $java_why — the command fails on this machine without Java. Fix: install a JDK, or set JAVA_HOME to one"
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
