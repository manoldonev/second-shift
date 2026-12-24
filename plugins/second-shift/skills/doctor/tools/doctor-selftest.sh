#!/usr/bin/env bash
# doctor-selftest.sh — hermetic selftest for doctor.sh (no claude binary, no network).
# All data sources are env-injected files; the install tree is a fake cache under mktemp.
set -euo pipefail
# Hermetic: both are overrides doctor's helpers honor, and a caller's value would clobber the fixtures.
unset SECOND_SHIFT_EXTENSION_MANIFEST SECOND_SHIFT_TIER_DOC
# Doctor reads the same variables as Claude Code, so a caller's own account settings would leak in.
unset CLAUDE_CONFIG_DIR CLAUDE_CODE_PLUGIN_CACHE_DIR DISABLE_UPDATES DISABLE_AUTOUPDATER \
      CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC FORCE_AUTOUPDATE_PLUGINS
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCTOR="$HERE/doctor.sh"; FIX="$HERE/doctor-fixtures"; FAILS=0
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }

# --- cross-plugin sibling resolution -------------------------------------------------------
# The --report context-coverage scenario reaches review-toolkit, another plugin, as a root. A fixed
# `$HERE/../../../../review-toolkit` hop holds only in the monorepo: installed, this file lives at
# <cache>/<marketplace>/second-shift/<version>/skills/doctor/tools, so the resolution runs two
# rungs — monorepo path, then the HIGHEST cache version carrying the marker (plugins are versioned
# independently, so the sibling is rarely at this plugin's version). There is no skip rung: a
# miss is a counted failure below.
#
# resolve_sibling_plugin_root <this-plugin-root> <name> <marker-subpath> — echoes the sibling root.
resolve_sibling_plugin_root() {
  local anchor="$1" name="$2" marker="$3" cand
  cand="$(cd "$anchor/../$name" 2>/dev/null && pwd)" || cand=""
  if [[ -n "$cand" && -d "$cand/$marker" ]]; then printf '%s\n' "$cand"; return 0; fi
  # Per-field numeric sort, ASCENDING + `tail -1`: glob order is lexical (9.0.0 above 10.0.0), and
  # BSD sort ignores a global `-r` once per-key modifiers are present.
  for cand in "$anchor"/../../"$name"/*/; do
    [[ -d "$cand/$marker" ]] || continue
    printf '%s\t%s\n' "$(basename "$cand")" "$(cd "$cand" && pwd)"
  done | sort -t. -k1,1n -k2,2n -k3,3n | tail -1 | cut -f2-
}
scenario() { # $1 label, $2 plugin-list fixture, $3 settings fixture, $4 marketplace fixture,
             # $5 expected exit code, $6 expected substring in output,
             # $7 (optional) lock fixture — default lock-v1.json
             # $8 (optional) config fixture — default config-valid.json
             # $9 (optional) SECOND_SHIFT_CONFIG_GRILL override. Empty is indistinguishable
             #    from unset — doctor reads it as `${SECOND_SHIFT_CONFIG_GRILL:-…}` — so every
             #    pre-existing call site keeps resolving the real checker unchanged.
             # USER_FIXTURE (env): the DOCTOR_USER_SETTINGS value; empty = doctor's own path.
  local root="$TMP/$1"; mkdir -p "$root/.claude"
  cp "$FIX/${7:-lock-v1.json}" "$root/.claude/second-shift.lock.json"
  cp "$FIX/${8:-config-valid.json}" "$root/.claude/second-shift.config.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/$3" > "$root/.claude/settings.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/$2" > "$TMP/$1-pluglist.json"
  local out rc=0
  out="$(DOCTOR_REPO_ROOT="$root" DOCTOR_PLUGIN_LIST_FILE="$TMP/$1-pluglist.json" \
         DOCTOR_MARKETPLACE_LIST_FILE="$FIX/$4" DOCTOR_USER_SETTINGS="${USER_FIXTURE-$TMP/empty-user-settings.json}" \
         SECOND_SHIFT_CONFIG_GRILL="${9:-}" \
         bash "$DOCTOR" 2>&1)" || rc=$?
  LAST_OUT="$out"
  if [[ "$rc" -eq "$5" ]] && grep -qF "$6" <<< "$out"; then check "$1" 0
  else check "$1 (rc=$rc want $5; grep '$6' failed)" 1; echo "$out" | sed 's/^/      /' | head -12; fi
}
report() { # $1 label, $2 config fixture, $3 extra-present (optional), $4 extra-present2 (optional), $5 must-be-absent (optional)
  local root="$TMP/$1"; mkdir -p "$root/.claude"
  cp "$FIX/lock-v1.json" "$root/.claude/second-shift.lock.json"
  cp "$FIX/$2" "$root/.claude/second-shift.config.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/settings-green.json" > "$root/.claude/settings.json"
  sed -e "s#__ROOT__#$root#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/plugin-list-green.json" > "$TMP/$1-pluglist.json"
  local out rc=0 ok=1 want
  out="$(DOCTOR_REPO_ROOT="$root" DOCTOR_PLUGIN_LIST_FILE="$TMP/$1-pluglist.json" \
         DOCTOR_MARKETPLACE_LIST_FILE="$FIX/marketplace-list-pinned.json" DOCTOR_USER_SETTINGS="$TMP/empty-user-settings.json" \
         bash "$DOCTOR" --report 2>&1)" || rc=$?
  [[ "$rc" -eq 0 ]] || ok=0                              # report mode always exits 0
  # Every bundle carries the five sections + the nested check run's summary line.
  for want in "### doctor output" "### claude plugin list --json" "### redacted config" "### context coverage (review-context sections)" "### pipeline-state excerpt" "[doctor] summary:"; do
    grep -qF "$want" <<< "$out" || ok=0
  done
  [[ -z "${3:-}" ]] || grep -qF "$3" <<< "$out" || ok=0
  [[ -z "${4:-}" ]] || grep -qF "$4" <<< "$out" || ok=0
  if [[ -n "${5:-}" ]] && grep -qF "$5" <<< "$out"; then ok=0; fi
  if [[ "$ok" -eq 1 ]]; then check "$1" 0; else check "$1 (rc=$rc)" 1; echo "$out" | sed 's/^/      /' | head -20; fi
}

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
echo '{}' > "$TMP/empty-user-settings.json"
# Hermetic: doctor's gh reads (is second-shift/review required? what is the newest release?) go to
# a fake. The default fake is offline; the scenarios that need an answer swap in one that has it.
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP/gh-offline"; chmod +x "$TMP/gh-offline"
export DOCTOR_GH="$TMP/gh-offline"
# The shape is a known_marketplaces.json that Claude Code wrote, which leaves autoUpdate out until
# the toggle sets it.
known_marketplaces() { # $1 file, $2 autoUpdate as JSON (empty = no key)
  mkdir -p "$(dirname "$1")"
  jq -n --argjson auto "${2:-null}" '{"second-shift": ({source: {source: "github", repo: "manoldonev/second-shift", ref: "stable"},
    installLocation: "/home/acme/.claude/plugins/marketplaces/second-shift", lastUpdated: "2026-12-22T17:17:56.183Z"}
    + if $auto == null then {} else {autoUpdate: $auto} end)}' > "$1"
}
known_marketplaces "$TMP/known-unset.json"
export DOCTOR_KNOWN_MARKETPLACES="$TMP/known-unset.json"
# Fake install tree mirroring the cache layout. Skill dir names are REAL plugin skill names —
# the shadow scan compares against these basenames.
INSTALL="$TMP/cache"
mkdir -p "$INSTALL/dev-pipeline/2.1.0/skills/run" "$INSTALL/dev-pipeline/2.1.0/tools" \
         "$INSTALL/review-toolkit/2.0.2/skills/review-lead" \
         "$INSTALL/intake-toolkit/2.0.0/skills/intake" \
         "$INSTALL/second-shift/1.0.0/skills/onboard" \
         "$INSTALL/second-shift/1.0.0/skills/doctor" \
         "$INSTALL/review-toolkit/2.0.2/workflows"
# A current review-toolkit carries what the other plugins read; without these every scenario
# would FAIL the upgrade-skew check. No other plugin reads workflows/code-review.mjs, so the
# green install leaves it out. The skew scenarios point at their own install dir.
: > "$INSTALL/review-toolkit/2.0.2/workflows/intake-fanout.mjs"
: > "$INSTALL/review-toolkit/2.0.2/workflows/intake-review.mjs"
: > "$INSTALL/review-toolkit/2.0.2/model-tiering.md"
# The stub echoes the tier doc it was handed, so a scenario can see what doctor passed.
# shellcheck disable=SC2016 # emitting a literal stub script — $1 must not expand here
printf '#!/usr/bin/env bash\necho "config-lint: OK ($1) tier-doc=${SECOND_SHIFT_TIER_DOC:-unset}"\n' > "$INSTALL/dev-pipeline/2.1.0/tools/config-lint.sh"
# An older dev-pipeline install still carries claims-lint.sh. Doctor no longer runs it, so a copy
# that fails must not move any scenario's exit code (every green scenario below reds if it does).
printf '#!/usr/bin/env bash\necho "claims-lint: expired claim"; exit 1\n' > "$INSTALL/dev-pipeline/2.1.0/tools/claims-lint.sh"

echo "doctor selftest:"
scenario green            plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "summary: 0 failed"
# config-lint reads the tier alphabet from the review-toolkit that is ENABLED, not whichever
# cached copy its own resolver would find.
scenario tier-doc         plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "tier-doc=$INSTALL/review-toolkit/2.0.2/model-tiering.md"
# --- extension file names ----------------------------------------------------------------
# No .claude/second-shift/ at all: the check says nothing, not even "clean".
if grep -qi "extension" <<< "$LAST_OUT"; then check "no .claude/second-shift/ adds no extension line" 1
else check "no .claude/second-shift/ adds no extension line" 0; fi
mkdir -p "$TMP/ext-typo/.claude/second-shift"
: > "$TMP/ext-typo/.claude/second-shift/blocker-mutants.md.md"
scenario ext-typo         plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 ".claude/second-shift/blocker-mutants.md.md matches no known extension name"
mkdir -p "$TMP/ext-allowed/.claude/second-shift/api-testing"
: > "$TMP/ext-allowed/.claude/second-shift/api-testing/orders.md"
printf 'api-testing/*.md\n' > "$TMP/ext-allowed/.claude/second-shift/.known-extensions"
scenario ext-allowed      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "summary: 0 failed"
if grep -qi "extension" <<< "$LAST_OUT"; then check "a clean extension check prints nothing" 1
else check "a clean extension check prints nothing" 0; fi
# A missing manifest is a broken install, never a clean pass.
mkdir -p "$TMP/ext-no-manifest/.claude/second-shift"
: > "$TMP/ext-no-manifest/.claude/second-shift/security-rules.md"
SECOND_SHIFT_EXTENSION_MANIFEST="$TMP/no-such-manifest.txt" \
scenario ext-no-manifest  plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 "extension lint cannot run: manifest not found: $TMP/no-such-manifest.txt"
# A check that dies before naming any file (here: an unreadable allowlist) is not a clean pass.
mkdir -p "$TMP/ext-crash/.claude/second-shift"
: > "$TMP/ext-crash/.claude/second-shift/blocker-mutants.md.md"
: > "$TMP/ext-crash/.claude/second-shift/.known-extensions"
chmod 000 "$TMP/ext-crash/.claude/second-shift/.known-extensions"
if [[ -r "$TMP/ext-crash/.claude/second-shift/.known-extensions" ]]; then
  echo "  SKIP ext-crash (running as root: chmod 000 does not bar reads)"
else
  scenario ext-crash      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 "extension check could not run (rc=1)"
fi
# --- a review-toolkit that predates the fan-out move -----------------------------------------
# Updating a plugin does not update the plugins it declares, so a new dev-pipeline or
# intake-toolkit can sit beside a review-toolkit that still lacks workflows/ and the alphabet.
mkdir -p "$INSTALL/predates/review-toolkit/2.0.2"
scenario rt-predates      plugin-list-rt-predates.json settings-green.json marketplace-list-pinned.json 1 "review-toolkit 2.0.2 predates the fan-out move — update all second-shift plugins together (/second-shift:local-dev-refresh)"
# ...and nothing reads that fan-out when dev-pipeline and intake-toolkit are both disabled.
scenario rt-predates-unused plugin-list-rt-predates-unused.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed"
# The same install dir, now carrying code-review.mjs, the tier alphabet and intake-review.mjs but
# not intake-fanout.mjs, which intake's Explore stage copies.
mkdir -p "$INSTALL/predates/review-toolkit/2.0.2/workflows"
: > "$INSTALL/predates/review-toolkit/2.0.2/workflows/code-review.mjs"
: > "$INSTALL/predates/review-toolkit/2.0.2/workflows/intake-review.mjs"
: > "$INSTALL/predates/review-toolkit/2.0.2/model-tiering.md"
scenario rt-no-fanout     plugin-list-rt-predates.json settings-green.json marketplace-list-pinned.json 1 "intake-toolkit reads workflows/intake-fanout.mjs"
if grep -qF "dev-pipeline reads" <<< "$LAST_OUT"; then check "rt-no-fanout blames only the reader whose file is missing" 1
else check "rt-no-fanout blames only the reader whose file is missing" 0; fi
# second-shift installs at user scope, so a plugin the settings still list gets a user-scope
# remedy too.
scenario missing-plugin   plugin-list-missing.json settings-green.json     marketplace-list-pinned.json  1 "claude plugin install dev-pipeline@second-shift --scope user"
if grep -qF "dev-pipeline@second-shift --scope project" <<< "$LAST_OUT"; then check "missing-plugin prints no project-scope remedy" 1
else check "missing-plugin prints no project-scope remedy" 0; fi
scenario missing-unlisted plugin-list-missing.json settings-unlisted.json  marketplace-list-pinned.json  1 "claude plugin install dev-pipeline@second-shift --scope user"
if grep -qF "dev-pipeline@second-shift --scope project" <<< "$LAST_OUT"; then check "missing-unlisted prints no project-scope remedy" 1
else check "missing-unlisted prints no project-scope remedy" 0; fi
# The two drift branches under a PROJECT-scope record. Both greps name the arm's own string
# rather than the "marketplace update" / "ahead of the lockfile" prefixes both arms share —
# those matched the user-scope arm too, so a swapped branch read as green. A project record moves
# to user scope, whether or not the settings list it.
scenario version-behind   plugin-list-behind.json  settings-green.json     marketplace-list-pinned.json  1 "claude plugin marketplace update second-shift && claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user"
scenario version-behind-unlisted plugin-list-behind.json settings-unlisted.json marketplace-list-pinned.json 1 "claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user"
if grep -qF "claude plugin install dev-pipeline@second-shift --scope project" <<< "$LAST_OUT"; then check "version-behind-unlisted prints no project-scope install" 1
else check "version-behind-unlisted prints no project-scope install" 0; fi
scenario version-ahead    plugin-list-ahead.json   settings-green.json     marketplace-list-pinned.json  1 "settings pin v9.9.0 resolves the older catalog) && claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user"
# ...and the same two branches under a USER-scope record, where the project-scope string is not
# a weaker fix but a NO-OP: `install` no-ops as "already installed" on the behind branch, and on
# the ahead branch there is no project pin behind the record for a reinstall to resolve against.
# second-shift@second-shift is the user-scope entry in every fixture here.
scenario user-behind      plugin-list-user-behind.json settings-green.json marketplace-list-pinned.json  1 "claude plugin update second-shift@second-shift"
scenario user-ahead       plugin-list-user-ahead.json  settings-green.json marketplace-list-pinned.json  1 "claude plugin marketplace add manoldonev/second-shift@v9.9.0"
scenario user-ahead-no-reinstall plugin-list-user-ahead.json settings-green.json marketplace-list-pinned.json 1 "Do not reinstall"
# A project record shadowed by a user record. The fixture's `lastUpdated` ordering is the whole
# point: the user record is the NEWER one, so the retired `sort_by(.lastUpdated) | last` resolver
# graded 2.1.0 and reported OK — the verdict must now describe the project record (2.0.1), which
# is what actually loads.
scenario shadowed-verdict plugin-list-shadowed.json settings-green.json    marketplace-list-pinned.json  1 "installed 2.0.1, lockfile wants 2.1.0"
scenario shadowed-warn    plugin-list-shadowed.json settings-green.json    marketplace-list-pinned.json  1 "the project-scope record (2.0.1) is redundant"
# The uninstall edits the committed settings, so the fix says what to do with that diff.
scenario shadowed-caveat  plugin-list-shadowed.json settings-green.json    marketplace-list-pinned.json  1 "commit that deletion, since second-shift installs at user scope"
# Severity, isolated. Both records at the wanted version, so there is no drift FAIL to hide
# behind: the redundancy WARN must still print AND the exit code must stay 0. A FAIL here would
# take every repo on a user-scope machine non-zero for a condition whose remediation edits a
# committed file.
scenario shadowed-warn-only plugin-list-shadowed-aligned.json settings-green.json marketplace-list-pinned.json 0 "the project-scope record (2.1.0) is redundant"
if grep -qF "restore it with git checkout" <<< "$LAST_OUT"; then check "the redundant-record fix keeps the plugin list deleted" 1
else check "the redundant-record fix keeps the plugin list deleted" 0; fi
# A following repo's missing registration names its ref and turns auto-update on.
scenario follow-mkt-missing plugin-list-behind.json settings-follow-stable.json marketplace-list-empty.json 0 "Fix: claude plugin marketplace add manoldonev/second-shift@stable, then turn on its auto-update" lock-follow-stable.json
# A second-shift copy from another marketplace (the plugin directory) is unpinned. Beside a served
# second-shift@second-shift it is a WARN naming the uninstall of that exact record, and exit 0.
scenario directory-beside plugin-list-directory-beside.json settings-green.json marketplace-list-pinned.json 0 \
  "WARN  second-shift: a copy from the claude-plugins-official marketplace is installed at user scope"
scenario directory-beside-fix plugin-list-directory-beside.json settings-green.json marketplace-list-pinned.json 0 \
  "Fix: claude plugin uninstall second-shift@claude-plugins-official --scope user"
# A disabled project-scope record still counts, and its uninstall edits the committed settings.
scenario directory-project plugin-list-directory-project.json settings-green.json marketplace-list-pinned.json 0 \
  "Fix: claude plugin uninstall second-shift@claude-plugins-official --scope project — CAUTION: that also edits the committed .claude/settings.json"
# With only the other copy installed, the not-installed FAIL orders the fix: the user-scope
# marketplace install first, then the uninstall. No separate WARN.
scenario directory-only   plugin-list-directory-only.json settings-green.json marketplace-list-pinned.json 1 \
  "Fix: claude plugin marketplace add manoldonev/second-shift@v9.9.0 && claude plugin install second-shift@second-shift, at user scope, then claude plugin uninstall second-shift@claude-plugins-official --scope user"
if grep -qF "WARN  second-shift:" <<< "$LAST_OUT"; then check "directory-only adds no WARN beside the FAIL" 1
else check "directory-only adds no WARN beside the FAIL" 0; fi
scenario ref-drift        plugin-list-green.json   settings-ref-drift.json marketplace-list-pinned.json  1 "settings ref (v9.8.0) and lockfile ref (v9.9.0) disagree"
scenario refless-shadow   plugin-list-green.json   settings-green.json     marketplace-list-refless.json 0 "ref-less"
# canary form: lockfile pins "latest" → presence-only; a DRIFTED install (behind fixture)
# must still be green — version comparison is skipped by definition.
scenario latest-lock      plugin-list-behind.json  settings-green.json     marketplace-list-pinned.json  0 "lockfile tracks latest" lock-latest.json
# A following install: auto-update on, no ref in settings or lockfile, versions "latest". A ref-less
# registration then matches the project instead of shadowing it. Without auto-update the same
# ref-less settings are still an unpinned install and FAIL.
scenario follow-default   plugin-list-behind.json  settings-follow-default.json marketplace-list-refless.json 0 "follow the marketplace's default branch, with auto-update" lock-follow-default.json
if grep -qF "shadows the project pin" <<< "$LAST_OUT"; then check "follow-default does not warn about a ref-less shadow" 1
else check "follow-default does not warn about a ref-less shadow" 0; fi
scenario refless-no-auto  plugin-list-green.json   settings-refless.json   marketplace-list-refless.json 1 "shadows the project pin" lock-follow-default.json
if grep -qF "follows the default branch, as the project does" <<< "$LAST_OUT"; then check "refless-no-auto does not call the registration aligned" 1
else check "refless-no-auto does not call the registration aligned" 0; fi
if grep -qF 'restore it to follow the default branch' <<< "$LAST_OUT" && ! grep -qF 'add \"ref\": \"\"' <<< "$LAST_OUT" && ! grep -qF '"ref": ""' <<< "$LAST_OUT"; then check "refless-no-auto names autoUpdate, never an empty ref" 0
else check "refless-no-auto names autoUpdate, never an empty ref" 1; fi
# The text fallback (no --json) judges a following repo the same way.
scenario follow-default-text plugin-list-behind.json settings-follow-default.json marketplace-list-refless.txt 0 "registration follows the default branch, as the project does" lock-follow-default.json
scenario follow-stable    plugin-list-behind.json  settings-follow-stable.json marketplace-list-stable.json 0 "marketplace registration follows stable, as the project does" lock-follow-stable.json
if grep -qF "is pinned to" <<< "$LAST_OUT"; then check "follow-stable adds no pin WARN" 1
else check "follow-stable adds no pin WARN" 0; fi
# A release pin without auto-update keeps exit 0 and recommends following stable.
# A following repo needs this machine's registration on the ref it follows: frozen on a tag,
# or ref-less while the repo follows stable, its plugins never update.
scenario follow-frozen-reg plugin-list-behind.json settings-follow-stable.json marketplace-list-pinned.json 1 "registration is on v9.9.0, but the repo follows stable" lock-follow-stable.json
scenario follow-frozen-fix plugin-list-behind.json settings-follow-stable.json marketplace-list-pinned.json 1 "Fix: claude plugin marketplace add manoldonev/second-shift@stable (in-place replace" lock-follow-stable.json
# A registration on another moving ref still updates (the maintainer's main), so it is a WARN.
scenario follow-refless-reg plugin-list-behind.json settings-follow-stable.json marketplace-list-refless.json 0 "registration follows the default branch, not stable" lock-follow-stable.json
scenario follow-main-reg  plugin-list-behind.json  settings-follow-stable.json marketplace-list-main.json 0 "registration follows main, not stable" lock-follow-stable.json
scenario follow-default-tagged-reg plugin-list-behind.json settings-follow-default.json marketplace-list-pinned.json 1 "registration is on v9.9.0, but the repo follows the default branch" lock-follow-default.json
scenario follow-frozen-text plugin-list-behind.json settings-follow-stable.json marketplace-list-pinned.txt 1 "registration is on v9.9.0, but the repo follows stable" lock-follow-stable.json
scenario pinned-reg-text  plugin-list-green.json   settings-green.json     marketplace-list-pinned.txt  0 "marketplace registration carries a ref (v9.9.0)"
scenario pinned-warn      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "WARN  this repo is pinned to v9.9.0"
# Auto-update on a release tag changes nothing: the tag never moves, so it is still a pin.
scenario tag-auto-warn    plugin-list-green.json   settings-tag-auto.json  marketplace-list-pinned.json  0 "WARN  this repo is pinned to v9.9.0"
# A committed plugin list creates project-scope records; settings that list none add no WARN.
scenario listed-warn      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "enables dev-pipeline@second-shift, review-toolkit@second-shift"
scenario unlisted-quiet   plugin-list-behind.json  settings-follow-stable.json marketplace-list-stable.json 0 "settings ref == lockfile ref (stable)" lock-follow-stable.json
if grep -qF "steers installs to project scope" <<< "$LAST_OUT"; then check "settings that list no plugin add no listed WARN" 1
else check "settings that list no plugin add no listed WARN" 0; fi
# WARN-only scenarios (exit stays 0): shadow skill + opt-out.
# Extra files are pre-created under $TMP/<label> BEFORE the scenario call
# (scenario's mkdir -p tolerates the existing tree). The shadow uses the REAL
# colliding name: dev-pipeline ships skills/run.
mkdir -p "$TMP/shadow-skill/.claude/skills/run"
scenario shadow-skill     plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "shadows plugin-shipped"
# An opt-out warns and exits 0 for every plugin, also for a toolkit that dev-pipeline needs.
mkdir -p "$TMP/opt-out/.claude"; cp "$FIX/settings-optout.local.json" "$TMP/opt-out/.claude/settings.local.json"
scenario opt-out          plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "intake-toolkit disabled in settings.local.json — you're opting out"
if grep -qF 'dev-pipeline needs intake-toolkit turned on. Fix: delete the "intake-toolkit@second-shift": false entry from that file, or turn dev-pipeline off too' <<< "$LAST_OUT" \
   && ! grep -qF "That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of intake-toolkit names dev-pipeline and the fix" 0
else check "opt-out of intake-toolkit names dev-pipeline and the fix" 1; fi
mkdir -p "$TMP/opt-out-review/.claude"
echo '{"enabledPlugins": {"review-toolkit@second-shift": false}}' > "$TMP/opt-out-review/.claude/settings.local.json"
scenario opt-out-review   plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 'dev-pipeline and intake-toolkit need review-toolkit turned on. Fix: delete the "review-toolkit@second-shift": false entry from that file, or turn dev-pipeline and intake-toolkit off too'
if grep -qF "That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of review-toolkit is not called sanctioned" 1
else check "opt-out of review-toolkit is not called sanctioned" 0; fi
# ...and the SAME flip in the COMMITTED settings.json — the file onboard writes and therefore
# where a hand edit actually lands; a scan of the local/user pair alone says nothing here.
scenario opt-out-committed plugin-list-green.json  settings-optout-committed.json marketplace-list-pinned.json 0 "intake-toolkit disabled in settings.json — you're opting out"
# An opted-out plugin need not be installed: the review-only downgrade installs one plugin.
scenario opt-out-missing  plugin-list-missing.json settings-optout-dev.json marketplace-list-pinned.json 0 "dev-pipeline: not installed, and turned off for this repo"
if grep -qF "dev-pipeline disabled in settings.json — you're opting out of its capabilities (see .claude/SECOND-SHIFT.md inventory). That's sanctioned" <<< "$LAST_OUT"; then check "opt-out of a plugin that no other one needs stays sanctioned" 0
else check "opt-out of a plugin that no other one needs stays sanctioned" 1; fi
# --- config grill ---------------------------------------------------------------------------
# A grill finding is ADVISORY: it prints as a WARN with its proposal and must NOT move the exit
# code — the config has no key to declare a deliberate opt-out in, so a FAIL would hold a repo
# non-zero forever. Vehicle: T4.design-liverender. The fixture config sets design.provider with
# no liveRender, over a fixture root that is not a git work tree — the check's "outside a
# readable work tree the finding stands" branch fires unconditionally there.
scenario grill-finding    plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "WARN  config grill [T4.design-liverender]" lock-v1.json config-grill-finding.json
# ...and the clean counterpart, so the WARN above is not a constant.
scenario grill-clean      plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "config grill: no findings"
# A notEvaluated entry is NOT a finding: no proposal. It renders as a note. The doctor fixture
# root is not a git work tree, so the trigger-2 check lands here by construction.
scenario grill-noteval    plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "config grill not evaluated [T2.webComponentGlobs]"
# The two DEGRADE branches. Neither can produce a wrong verdict — both are `warn`, so neither
# moves the exit code — and that is exactly why they need pinning: a broken integration reads
# as green, and the scenarios above all run the real checker successfully, so nothing else here
# would notice if either branch stopped saying anything at all.
printf '#!/usr/bin/env bash\nexit 9\n' > "$TMP/grill-broken.sh"
scenario grill-degraded-rc      plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "config grill could not run against" lock-v1.json config-valid.json "$TMP/grill-broken.sh"
scenario grill-degraded-missing plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "config-grill.sh not found next to doctor" lock-v1.json config-valid.json "$TMP/no-such-grill.sh"

# --- keys configVersion 3 removed ------------------------------------------------------------
# Each removed key is its own FAIL naming the key and the migration doc, independently of
# config-lint (which the stub above always passes, so every FAIL here is doctor's own). The
# fixture carries all seven plus configVersion 2: eight FAILs, one per edit.
for want in "configVersion is 2" "config: topology was removed in configVersion 3" \
            "config: gates was removed" "move webComponentGlobs to reviewers.webComponentGlobs" \
            "config: grillWaivers was removed" "config: design.liveRender.tolerancePx was removed" \
            "config: design.liveRender.cwd was removed" "config: commands.app.lintAutofixes was removed" \
            "docs/migrations/v2-to-v3.md"; do
  scenario "stale-key: $want" plugin-list-green.json settings-green.json marketplace-list-pinned.json 8 "$want" lock-v1.json config-v2-stale.json
done
scenario "removed-key: reviewers.default" plugin-list-green.json settings-green.json marketplace-list-pinned.json 1 \
  "config: reviewers.default was removed — nothing read it. Fix: delete it (docs/migrations/v2-to-v3.md)" lock-v1.json config-reviewers-default.json
scenario "removed-key: paths.pipelineStateDir" plugin-list-green.json settings-green.json marketplace-list-pinned.json 1 \
  "config: paths.pipelineStateDir was removed — the intake receipt and the run logs always live in .claude/pipeline-state. Fix: delete it (docs/migrations/v2-to-v3.md)" lock-v1.json config-pipeline-state-dir.json

# --- a server's env file ---------------------------------------------------------------------
# A missing envFile with no envTemplate on disk is a WARN that keeps the exit code; with the template present, the run
# copies it, so doctor says nothing.
scenario servers-env-missing plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "WARN  config: design.liveRender.servers \"api\": its envFile api/.env is missing on this machine, and there is no envTemplate at api/.env.example to copy" lock-v1.json config-servers-env.json
mkdir -p "$TMP/servers-env-template/api"; echo "PORT=3000" > "$TMP/servers-env-template/api/.env.example"
scenario servers-env-template plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "summary:" lock-v1.json config-servers-env.json
if grep -qF 'design.liveRender.servers' <<< "$LAST_OUT"; then check "an envTemplate on disk adds no env-file WARN" 1
else check "an envTemplate on disk adds no env-file WARN" 0; fi
# Run from a linked worktree, doctor reads the envFile in the main checkout, where run.sh reads it.
git init -q "$TMP/servers-env-main"
git -C "$TMP/servers-env-main" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m init
git -C "$TMP/servers-env-main" worktree add -q "$TMP/servers-env-linked" 2>/dev/null
mkdir -p "$TMP/servers-env-main/api"; echo "PORT=3000" > "$TMP/servers-env-main/api/.env"
scenario servers-env-linked plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "summary:" lock-v1.json config-servers-env.json
if grep -qF 'design.liveRender.servers' <<< "$LAST_OUT"; then check "from a linked worktree, the main checkout's envFile adds no env-file WARN" 1
else check "from a linked worktree, the main checkout's envFile adds no env-file WARN" 0; fi

# --- the review browser's storage-state file -------------------------------------------------
# A set key whose file is missing is a WARN that keeps the exit code: a relative path resolves against the main checkout,
# an absolute one is used as is; the file on disk silences it.
scenario storage-state-missing plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "WARN  config: design.liveRender.storageState: the file $TMP/storage-state-missing/e2e/.auth/admin.json is missing on this machine" lock-v1.json config-storage-state.json
scenario storage-state-absolute plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 \
  "WARN  config: design.liveRender.storageState: the file /nonexistent-second-shift-doctor/e2e/.auth/admin.json is missing on this machine" lock-v1.json config-storage-state-absolute.json
mkdir -p "$TMP/storage-state-present/e2e/.auth"; echo '{"cookies":[],"origins":[]}' > "$TMP/storage-state-present/e2e/.auth/admin.json"
scenario storage-state-present plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "summary:" lock-v1.json config-storage-state.json
if grep -qF 'design.liveRender.storageState' <<< "$LAST_OUT"; then check "a storage-state file on disk adds no WARN" 1
else check "a storage-state file on disk adds no WARN" 0; fi

# --- Java for a configured Maven or Gradle call ----------------------------------------------
# java-none has the output and exit code of macOS's /usr/bin/java on a machine with no JDK.
mkdir -p "$TMP/java-none" "$TMP/jdk/bin" "$TMP/fix-java"
printf '#!/bin/sh\necho "Unable to locate a Java Runtime." >&2\nexit 1\n' > "$TMP/java-none/java"
printf '#!/bin/sh\necho "openjdk version \\"21.0.2\\"" >&2\n' > "$TMP/jdk/bin/java"
chmod +x "$TMP/java-none/java" "$TMP/jdk/bin/java"
cp "$FIX"/* "$TMP/fix-java/"
# java_scenario <label> <java dir on the PATH> <JAVA_HOME> <commands as JSON> <expected substring>
java_scenario() {
  jq --argjson c "$4" '.commands = $c' "$FIX/config-valid.json" > "$TMP/fix-java/$1.json"
  JAVA_HOME="$3" PATH="$2:$PATH" FIX="$TMP/fix-java" \
    scenario "$1" plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "$5" lock-v1.json "$1.json"
}
no_java_line() { if grep -qF "Java" <<< "$LAST_OUT"; then check "$1" 1; else check "$1" 0; fi; }
NPM='{"app":{"lint":"npm run lint","test":"npm run test","lanes":[{"name":"i","commands":["npm ci"]}]}}'
GRADLE='{"app":{"lint":"npm run lint","typecheck":"./gradlew compileJava","test":"./gradlew test"}}'
java_scenario java-missing "$TMP/java-none" "" "$GRADLE" \
  "WARN  config: commands.app.typecheck (\"./gradlew compileJava\") calls Maven or Gradle, and no Java runtime was found: there is no JAVA_HOME, and \`java -version\` fails"
if [[ "$(grep -c "Java runtime" <<< "$LAST_OUT")" -eq 1 ]]; then check "two Gradle commands give one Java WARN" 0
else check "two Gradle commands give one Java WARN" 1; fi
java_scenario java-present "$TMP/jdk/bin" "" "$GRADLE" "summary: 0 failed"
no_java_line "a Java that runs adds no Java line"
java_scenario java-npm-only "$TMP/java-none" "" "$NPM" "summary: 0 failed"
no_java_line "only npm commands add no Java line"
# JAVA_HOME decides alone, in both directions, as it does for the wrappers.
java_scenario java-home-bad "$TMP/jdk/bin" "$TMP/no-jdk" "$GRADLE" "JAVA_HOME is $TMP/no-jdk, and $TMP/no-jdk/bin/java -version fails"
java_scenario java-home-good "$TMP/java-none" "$TMP/jdk" "$GRADLE" "summary: 0 failed"
no_java_line "a JAVA_HOME that runs adds no Java line"
java_scenario java-lanes "$TMP/java-none" "" '{"app":{"lint":null,"lanes":[{"name":"i","commands":["npm ci","mvn -B install"]}]}}' \
  'commands.app.lanes ("mvn -B install")'
java_scenario java-extra-lanes "$TMP/java-none" "" '{"app":{"extraLanes":[{"name":"b","commands":["(cd api && gradle build)"]}]}}' \
  'commands.app.extraLanes ("(cd api && gradle build)")'
java_scenario java-runners "$TMP/java-none" "" '{"app":{"test":"npm run test"},"api":{"testRunners":[{"when":["*"],"command":"\"my api/mvnw\" test"}]}}' \
  'commands.api.testRunners (""my api/mvnw" test")'
# The check does not see a command's own Java, so the warning says when to ignore it.
java_scenario java-inline "$TMP/java-none" "" '{"app":{"typecheck":"JAVA_HOME=/opt/jdk ./gradlew compileJava"}}' \
  "Ignore this when the command finds its own Java, for example by an inline JAVA_HOME"

# render_scenario <label> <liveRender as JSON> <expected substring>: only npm commands, and no Java.
render_scenario() {
  jq --argjson c "$NPM" --argjson r "$2" '.commands = $c | .design.liveRender = $r' "$FIX/config-valid.json" > "$TMP/fix-java/$1.json"
  JAVA_HOME="" PATH="$TMP/java-none:$PATH" FIX="$TMP/fix-java" \
    scenario "$1" plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "$3" lock-v1.json "$1.json"
}
render_scenario java-server '{"command":"npm run render","servers":[{"name":"web","start":"npm start"},{"name":"api","start":"cd ../backend && ./gradlew bootRun"}]}' \
  'WARN  config: design.liveRender.servers "api" start ("cd ../backend && ./gradlew bootRun") calls Maven or Gradle'
render_scenario java-render '{"command":"npm run render","smokeCommand":"./mvnw verify"}' 'design.liveRender.smokeCommand ("./mvnw verify")'

# --- consumer CI from the retired verdict-record lane ---------------------------------------
# An installed evidence workflow / delta guard reads a record the lane no longer writes: one FAIL
# for the set, naming every file. The unclaim pair is current and must stay silent.
mkdir -p "$TMP/stale-ci/.github/workflows" "$TMP/stale-ci/.claude/tools"
: > "$TMP/stale-ci/.github/workflows/second-shift-ci.yml"
: > "$TMP/stale-ci/.claude/tools/second-shift-delta-guard.sh"
scenario stale-ci         plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 ".github/workflows/second-shift-ci.yml .claude/tools/second-shift-delta-guard.sh"
# A LANE_VERDICT_SUFFIX reference in the consumer's OWN workflow is the same staleness under a
# name doctor cannot guess.
mkdir -p "$TMP/stale-suffix/.github/workflows"
printf 'env:\n  LANE_VERDICT_SUFFIX: -verdict.md\n' > "$TMP/stale-suffix/.github/workflows/ci.yml"
scenario stale-suffix     plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 "stale second-shift CI from the retired verdict-record lane: .github/workflows/ci.yml"
# A nested checkout under .claude/worktrees is another branch's tree, not this repo's install.
mkdir -p "$TMP/stale-nested/.claude/worktrees/x/.claude/tools"
printf 'LANE_VERDICT_SUFFIX=-verdict.md\n' > "$TMP/stale-nested/.claude/worktrees/x/.claude/tools/second-shift-delta-guard.sh"
scenario stale-nested     plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "summary: 0 failed"
mkdir -p "$TMP/unclaim-kept/.github/workflows"
: > "$TMP/unclaim-kept/.github/workflows/second-shift-unclaim.yml"
scenario unclaim-kept     plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "summary: 0 failed"

# A config that is not JSON is named as such, not left to degrade into silent 7.x reads.
scenario config-malformed plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  1 "is not valid JSON" lock-v1.json config-malformed.txt

# --report bundle: sections present (incl. the nested check run's summary) + exit 0.
report report-sections    config-valid.json
# --report redaction: secret-shaped keys masked, non-secret identifier preserved.
report report-redaction   config-with-secret.json  "***REDACTED***" "119943793" "SUPER_SECRET_VALUE"
# --report state excerpt. A detached run's log is preferred over a foreground run's directory —
# keyed on the CLASS, not on mtime: the log here is deliberately the OLDER entry, so selecting by
# mtime alone lists the directory and reds this case. The tail carries the terminal slug.
lroot="$TMP/report-run"; mkdir -p "$lroot/.claude/pipeline-state/run-77/20260101T000000Z-1"
cp "$FIX/lock-v1.json" "$lroot/.claude/second-shift.lock.json"
cp "$FIX/config-valid.json" "$lroot/.claude/second-shift.config.json"
sed -e "s#__ROOT__#$lroot#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/settings-green.json" > "$lroot/.claude/settings.json"
sed -e "s#__ROOT__#$lroot#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/plugin-list-green.json" > "$TMP/report-run-pluglist.json"
: > "$lroot/.claude/pipeline-state/run-77/20260101T000000Z-1/checks-1.1.log"
{ printf '2026-01-02T03:04:05Z [run] terminal: checks-red-spent — run-era-abort-reason
'
  printf 'terminal: checks-red-spent
'; } > "$lroot/.claude/pipeline-state/88-lean-run-20260102T030405Z-1.log"
touch -t 202001010000 "$lroot/.claude/pipeline-state/88-lean-run-20260102T030405Z-1.log"  # OLDER than the run dir
run_report() { DOCTOR_REPO_ROOT="$lroot" DOCTOR_PLUGIN_LIST_FILE="$TMP/report-run-pluglist.json" \
  DOCTOR_MARKETPLACE_LIST_FILE="$FIX/marketplace-list-pinned.json" DOCTOR_USER_SETTINGS="$TMP/empty-user-settings.json" \
  bash "$DOCTOR" --report 2>&1; }
lout="$(run_report)"
if grep -qF "run-era-abort-reason" <<< "$lout" \
   && grep -qF "88-lean-run-20260102T030405Z-1.log" <<< "$lout" \
   && ! grep -qF "checks-1.1.log" <<< "$lout" \
   && ! grep -qF "no pipeline runs recorded" <<< "$lout"; then check "report-state-excerpt-log-preferred" 0
else check "report-state-excerpt-log-preferred" 1; echo "$lout" | sed 's/^/      /' | head -20; fi

# ...and WITHIN the log class, newest wins. THE NEWER FILE MUST SORT BEFORE THE OLDER ONE: a
# flipped emptiness test in the -nt accumulator degenerates it into "take the LAST entry in glob
# order", which a newer file sorting last would satisfy by coincidence.
printf 'newer-run-marker
' > "$lroot/.claude/pipeline-state/11-lean-run-20260202T030405Z-1.log"
lout2="$(run_report)"
if grep -qF "newer-run-marker" <<< "$lout2" \
   && ! grep -qF "run-era-abort-reason" <<< "$lout2"; then check "report-state-excerpt-log-newest" 0
else check "report-state-excerpt-log-newest" 1; echo "$lout2" | sed 's/^/      /' | head -20; fi

# A foreground run leaves no log — only its run directory, whose listing is the excerpt.
rm -f "$lroot"/.claude/pipeline-state/*-lean-run-*.log
lout3="$(run_report)"
if grep -qF "run-77/20260101T000000Z-1" <<< "$lout3" \
   && grep -qF "checks-1.1.log" <<< "$lout3"; then check "report-state-excerpt-run-dir" 0
else check "report-state-excerpt-run-dir" 1; echo "$lout3" | sed 's/^/      /' | head -20; fi

# --report context-coverage section: resolved (real review-toolkit) emits a coverage line;
# unresolved (env empty + fake-cache pluglist install path has no script) emits the fallback.
RT_REAL="$(resolve_sibling_plugin_root "$HERE/../../.." review-toolkit scripts || true)"
# A miss here used to be invisible: the "resolved" scenario below simply degraded into the
# unresolved one and failed with a message about the fallback line, naming the symptom rather
# than the cause. Assert the resolution itself so the failure says what actually broke.
[[ -n "$RT_REAL" ]] && check "review-toolkit sibling root resolved" 0 \
  || check "review-toolkit sibling root resolved (looked under $HERE/../../../../ and ../../../../../<ver>/)" 1
ccroot="$TMP/cc"; mkdir -p "$ccroot/.claude/second-shift"
cp "$FIX/lock-v1.json" "$ccroot/.claude/second-shift.lock.json"
cp "$FIX/config-valid.json" "$ccroot/.claude/second-shift.config.json"
sed -e "s#__ROOT__#$ccroot#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/settings-green.json" > "$ccroot/.claude/settings.json"
sed -e "s#__ROOT__#$ccroot#g" -e "s#__INSTALL__#$INSTALL#g" "$FIX/plugin-list-green.json" > "$TMP/cc-pluglist.json"
printf '# Review context — cc\n\n## Stack\nNext.js + Postgres.\n' > "$ccroot/.claude/second-shift/review-context.md"
ccenv=(DOCTOR_REPO_ROOT="$ccroot" DOCTOR_PLUGIN_LIST_FILE="$TMP/cc-pluglist.json"
       DOCTOR_MARKETPLACE_LIST_FILE="$FIX/marketplace-list-pinned.json" DOCTOR_USER_SETTINGS="$TMP/empty-user-settings.json")
ccout="$(env "${ccenv[@]}" SECOND_SHIFT_REVIEW_TOOLKIT_ROOT="$RT_REAL" bash "$DOCTOR" --report 2>&1)" || true
grep -q "context-coverage:" <<< "$ccout" && check "context-coverage resolved -> coverage line" 0 \
  || { check "context-coverage resolved -> coverage line" 1; echo "$ccout" | grep -A2 'context coverage' | sed 's/^/      /'; }
ccout2="$(env "${ccenv[@]}" SECOND_SHIFT_REVIEW_TOOLKIT_ROOT="" bash "$DOCTOR" --report 2>&1)" || true
grep -q "review-toolkit not resolved" <<< "$ccout2" && check "context-coverage unresolved -> fallback line" 0 \
  || { check "context-coverage unresolved -> fallback line" 1; echo "$ccout2" | grep -A2 'context coverage' | sed 's/^/      /'; }

# --- sections inside the context files -------------------------------------------------------
# Warnings in a normal run, and exit 0. An extra heading is allowed in review-context.md and
# intake-context.md, so it stays silent there.
mkdir -p "$TMP/ctx-sections/.claude/second-shift"
printf '# Review context\n\n## Maturity calibration (MVP stage)\nPre-auth MVP.\n\n## House rules\nOurs.\n' > "$TMP/ctx-sections/.claude/second-shift/review-context.md"
printf '# Intake context\n\n## Knowledge source\n\n## Contacts\nOurs.\n' > "$TMP/ctx-sections/.claude/second-shift/intake-context.md"
printf '# QA context\n\n## Test Data\nOrganization: northwind-test\n' > "$TMP/ctx-sections/.claude/second-shift/qa-context.md"
for want in 'WARN  ALIAS: "## Maturity calibration (MVP stage)" in .claude/second-shift/review-context.md' \
            'WARN  EMPTY-SECTION: "## Knowledge source" in .claude/second-shift/intake-context.md' \
            'WARN  UNKNOWN-SECTION: "## Test Data" in .claude/second-shift/qa-context.md'; do
  SECOND_SHIFT_REVIEW_TOOLKIT_ROOT="$RT_REAL" \
  scenario ctx-sections   plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "$want"
done
if grep -qE 'House rules|Contacts' <<< "$LAST_OUT"; then check "an extra heading in the other two files stays silent" 1
else check "an extra heading in the other two files stays silent" 0; fi
# A lint that dies is named, and still does not fail doctor.
mkdir -p "$TMP/rt-broken/scripts"
printf '#!/usr/bin/env bash\necho "catalog not found" >&2; exit 2\n' > "$TMP/rt-broken/scripts/check-review-context-sections.sh"
SECOND_SHIFT_REVIEW_TOOLKIT_ROOT="$TMP/rt-broken" \
scenario ctx-lint-broken  plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "WARN  the section check of the context files could not run (rc=2): catalog not found"

# --- is the second-shift/review status required? — informational in every arm ---------
# The fake answers `repo view`, then the classic branch read and the rulesets read with whatever
# $GH_CLASSIC / $GH_RULES hold; a value of FAIL makes that read fail (no admin, offline mid-run).
cat > "$TMP/gh-protect" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "repo view") echo "o/r main" ;;
  "api repos/o/r/branches/main") [ "$GH_CLASSIC" = FAIL ] && exit 1; printf '%s\n' "$GH_CLASSIC" | grep . || true ;;
  "api repos/o/r/rules/branches/main") [ "$GH_RULES" = FAIL ] && exit 1; printf '%s\n' "$GH_RULES" | grep . || true ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$TMP/gh-protect"
scenario rs-offline       plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "whether the default branch requires the second-shift/review status is unknown: the GitHub repo could not be read"
DOCTOR_GH="$TMP/no-such-gh" \
scenario rs-no-gh         plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "second-shift/review status is unknown: gh is not installed"
DOCTOR_GH="$TMP/gh-protect" GH_CLASSIC="second-shift/review" GH_RULES="" \
scenario rs-classic       plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "OK    default branch main requires the second-shift/review status"
DOCTOR_GH="$TMP/gh-protect" GH_CLASSIC="ci" GH_RULES="second-shift/review" \
scenario rs-ruleset       plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "OK    default branch main requires the second-shift/review status"
# the retired context is not the new one: a stale requirement never reads as this one satisfied
DOCTOR_GH="$TMP/gh-protect" GH_CLASSIC="second-shift evidence" GH_RULES="" \
scenario rs-not-required  plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "note  default branch main does not require the second-shift/review status"
DOCTOR_GH="$TMP/gh-protect" GH_CLASSIC="second-shift/review" GH_RULES=FAIL \
scenario rs-unreadable    plugin-list-green.json   settings-green.json     marketplace-list-pinned.json  0 "status is unknown: the protection of main could not be read"

# --- auto-update and the newest release, in a repo that follows a moving ref -----------------
says()  { if grep -qF -- "$2" <<< "$LAST_OUT"; then check "$1" 0; else check "$1 (no '$2')" 1; grep -iE 'auto-update|release|latest' <<< "$LAST_OUT" | sed 's/^/      /'; fi; }
quiet() { if grep -qF -- "$2" <<< "$LAST_OUT"; then check "$1 (found '$2')" 1; else check "$1" 0; fi; }
local_settings() { # $1 scenario label, $2 the second-shift entry
  mkdir -p "$TMP/$1/.claude"
  printf '{"extraKnownMarketplaces":{"second-shift":%s}}\n' "$2" > "$TMP/$1/.claude/settings.local.json"
}
known_marketplaces "$TMP/known-on.json" true
known_marketplaces "$TMP/known-off.json" false
known_marketplaces "$TMP/known-string.json" '"true"'
printf 'not json\n' > "$TMP/known-malformed.json"
printf '{"scout-ahead":{"autoUpdate":true}}\n' > "$TMP/known-other.json"
AUTO_OFF="WARN  auto-update is off for the second-shift marketplace"
AUTO_ON="OK    auto-update is on for the second-shift marketplace"
AUTO_UNKNOWN="note  whether auto-update is on for the second-shift marketplace is unknown"
follows() { scenario "$1" plugin-list-behind.json settings-follow-stable.json marketplace-list-stable.json 0 "$2" lock-follow-stable.json; }
no_auto() { scenario "$1" plugin-list-behind.json settings-stable-no-auto.json marketplace-list-stable.json 0 "$2" lock-follow-stable.json; }

no_auto auto-unset "$AUTO_OFF on this machine: $TMP/known-unset.json decides"
says "auto-unset names the toggle" "Fix: /plugin → Marketplaces → second-shift → Enable auto-update; when that changes .claude/settings.json, commit it"

follows auto-project "$AUTO_ON: the project settings (.claude/settings.json) decides"
quiet "auto-project adds no off WARN" "auto-update is off"
local_settings auto-local-off '{"autoUpdate":false}'
follows auto-local-off "$AUTO_OFF on this machine: the local settings (.claude/settings.local.json) decides"
local_settings auto-local-hides '{"source":{"source":"github","repo":"manoldonev/second-shift","ref":"stable"}}'
follows auto-local-hides "$AUTO_OFF on this machine: $TMP/known-unset.json decides; the entry in the local settings (.claude/settings.local.json) does not set it"
# A local file with no second-shift entry decides nothing, and a non-boolean value counts as none.
mkdir -p "$TMP/auto-local-other/.claude"; echo '{"permissions":{}}' > "$TMP/auto-local-other/.claude/settings.local.json"
follows auto-local-other "$AUTO_ON: the project settings"
local_settings auto-local-string '{"autoUpdate":"true"}'
follows auto-local-string "$AUTO_OFF on this machine: $TMP/known-unset.json decides"
DOCTOR_KNOWN_MARKETPLACES="$TMP/known-on.json"  no_auto auto-known-on  "$AUTO_ON: $TMP/known-on.json decides"
DOCTOR_KNOWN_MARKETPLACES="$TMP/known-off.json" no_auto auto-known-off "$AUTO_OFF on this machine: $TMP/known-off.json decides"

DISABLE_UPDATES=1      follows auto-env-updates "WARN  auto-update is off for every marketplace on this machine: DISABLE_UPDATES is set in the environment. Fix: unset it, or set FORCE_AUTOUPDATE_PLUGINS=1"
quiet "an environment WARN does not name the hidden toggle" "Enable auto-update"
DISABLE_AUTOUPDATER=1  follows auto-env-updater "on this machine: DISABLE_AUTOUPDATER is set"
CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=0 follows auto-env-traffic "on this machine: CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC is set"
DISABLE_UPDATES=0 DISABLE_AUTOUPDATER=0 follows auto-env-zero "$AUTO_ON"
DISABLE_UPDATES=1 DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=0 FORCE_AUTOUPDATE_PLUGINS=1 \
  follows auto-env-forced "$AUTO_ON"
quiet "FORCE_AUTOUPDATE_PLUGINS=1 leaves no off WARN" "auto-update is off"

DOCTOR_KNOWN_MARKETPLACES="$TMP/no-such-known.json" no_auto auto-known-absent "$AUTO_UNKNOWN: $TMP/no-such-known.json does not exist"
quiet "an absent file adds no auto-update WARN" "auto-update is off"
DOCTOR_KNOWN_MARKETPLACES="$TMP/known-malformed.json" no_auto auto-known-malformed "$AUTO_UNKNOWN: $TMP/known-malformed.json is not valid JSON"
quiet "a malformed file adds no auto-update WARN" "auto-update is off"
DOCTOR_KNOWN_MARKETPLACES="$TMP/known-other.json" no_auto auto-known-other "$AUTO_UNKNOWN: $TMP/known-other.json has no second-shift entry"
quiet "a file with no second-shift entry adds no auto-update WARN" "auto-update is off"
DOCTOR_KNOWN_MARKETPLACES="$TMP/known-string.json" no_auto auto-known-string "$AUTO_UNKNOWN: autoUpdate of second-shift in $TMP/known-string.json is not true or false"
quiet "a string autoUpdate adds no auto-update WARN" "auto-update is off"

known_marketplaces "$TMP/plugins-root/known_marketplaces.json" true
known_marketplaces "$TMP/config-dir/plugins/known_marketplaces.json" false
known_marketplaces "$TMP/home/.claude/plugins/known_marketplaces.json" true
echo '{"enabledPlugins":{"intake-toolkit@second-shift":false}}' > "$TMP/config-dir/settings.json"
DOCTOR_KNOWN_MARKETPLACES="" CLAUDE_CODE_PLUGIN_CACHE_DIR="$TMP/plugins-root" CLAUDE_CONFIG_DIR="$TMP/config-dir" \
  no_auto known-in-plugins-root "$AUTO_ON: $TMP/plugins-root/known_marketplaces.json decides"
DOCTOR_KNOWN_MARKETPLACES="" CLAUDE_CONFIG_DIR="$TMP/config-dir" \
  no_auto known-in-config-dir "$AUTO_OFF on this machine: $TMP/config-dir/plugins/known_marketplaces.json decides"
DOCTOR_KNOWN_MARKETPLACES="" HOME="$TMP/home" \
  no_auto known-in-home "$AUTO_ON: $TMP/home/.claude/plugins/known_marketplaces.json decides"
USER_FIXTURE="" CLAUDE_CONFIG_DIR="$TMP/config-dir" \
  scenario user-settings-config-dir plugin-list-green.json settings-green.json marketplace-list-pinned.json 0 "intake-toolkit disabled in settings.json — you're opting out"

# The fake serves v9.10.0, where dev-pipeline and second-shift are newer than the behind fixture's
# installs, intake-toolkit is older and the rest are equal. It logs each call. A plugin named in
# $GH_UNREADABLE fails with exit 1, gh's documented code for a failed command
# (https://cli.github.com/manual/gh_help_exit-codes).
cat > "$TMP/gh-newer" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
case "$2" in
  repos/manoldonev/second-shift/releases/latest) echo "v9.10.0" ;;
  repos/manoldonev/second-shift/contents/plugins/*/.claude-plugin/plugin.json\?ref=v9.10.0)
    p="${2#*/contents/plugins/}"; p="${p%%/*}"
    [ "$p" = "${GH_UNREADABLE:-}" ] && exit 1
    case "$p" in
      dev-pipeline) v=2.1.0 ;; review-toolkit) v=2.0.2 ;; intake-toolkit) v=1.9.0 ;;
      second-shift) v=1.1.0 ;; *) exit 1 ;;
    esac
    printf '{ "version": "%s" }' "$v" | base64 | fold -w 20 ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$TMP/gh-newer"
export GH_LOG="$TMP/gh.log"
COMES_BACK="then /reload-plugins. If this WARN comes back, auto-update does not reach this machine"
no_lookup() { if grep -qF releases/latest "$GH_LOG" 2>/dev/null; then check "$1" 1; else check "$1" 0; fi; }

DOCTOR_GH="$TMP/gh-newer" follows newest-project "WARN  dev-pipeline: installed 2.0.1 is older than 2.1.0, its version at the newest release (v9.10.0). Fix: claude plugin marketplace update second-shift && claude plugin uninstall dev-pipeline@second-shift --scope project && claude plugin install dev-pipeline@second-shift --scope user, $COMES_BACK"
says  "a user record is updated in place" "WARN  second-shift: installed 1.0.0 is older than 1.1.0, its version at the newest release (v9.10.0). Fix: claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift, $COMES_BACK"
says  "an equal install keeps its OK line" "OK    review-toolkit @ 2.0.2 installed (lockfile tracks latest)"
says  "a newer install keeps its OK line" "OK    intake-toolkit @ 2.0.0 installed (lockfile tracks latest)"
quiet "an older install gets no OK line" "OK    dev-pipeline @"
quiet "the older-install WARN sets no restart note" "RESTART the session"
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-tag plugin-list-behind.json settings-stable-no-auto.json marketplace-list-pinned.json 0 \
  "Fix: claude plugin marketplace add manoldonev/second-shift@stable && claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift" lock-follow-stable.json
quiet "a registration on a tag gets no auto-update line" "auto-update is o"
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-none plugin-list-behind.json settings-follow-stable.json marketplace-list-empty.json 0 \
  "Fix: claude plugin marketplace add manoldonev/second-shift@stable && claude plugin marketplace update second-shift && claude plugin update second-shift@second-shift" lock-follow-stable.json
quiet "no registration gets no auto-update line" "auto-update is o"
DOCTOR_GH="$TMP/gh-newer" scenario newest-reg-main plugin-list-behind.json settings-follow-stable.json marketplace-list-main.json 0 "registration follows main, not stable" lock-follow-stable.json
says "a registration on main still gets the older-install WARN" "second-shift: installed 1.0.0 is older than 1.1.0"
says "a registration on main still gets the auto-update line" "$AUTO_ON"

UNREAD="note  the newest release could not be read, so no installed version is compared with it — check gh auth status and the network"
follows newest-offline "$UNREAD"
says  "a failed lookup keeps the OK lines" "OK    dev-pipeline @ 2.0.1 installed (lockfile tracks latest)"
DOCTOR_GH="$TMP/gh-newer" GH_UNREADABLE=intake-toolkit follows newest-one-unreadable "$UNREAD"
quiet "one unreadable plugin compares no version" "is older than"
if [[ "$(grep -cF "could not be read, so no installed" <<< "$LAST_OUT")" -eq 1 ]]; then check "a failed lookup is one note" 0
else check "a failed lookup is one note" 1; fi

DOCTOR_GH="$TMP/gh-newer" no_auto both-warns "second-shift: installed 1.0.0 is older than 1.1.0"
says "both-warns also reports auto-update off" "$AUTO_OFF"
: > "$GH_LOG"
DOCTOR_GH="$TMP/gh-newer" scenario pinned-no-lines plugin-list-behind.json settings-green.json marketplace-list-pinned.json 0 "OK    dev-pipeline @ 2.0.1 installed (lockfile tracks latest)" lock-latest.json
quiet "a pinned repo gets no older-install WARN" "is older than"
quiet "a pinned repo gets no auto-update line" "auto-update is o"
DOCTOR_GH="$TMP/gh-newer" scenario main-no-lines plugin-list-behind.json settings-main-no-auto.json marketplace-list-main.json 0 "OK    dev-pipeline @ 2.0.1 installed (lockfile tracks latest)" lock-main.json
quiet "a repo on main gets no older-install WARN" "is older than"
quiet "a repo on main gets no auto-update line" "auto-update is o"
DOCTOR_GH="$TMP/gh-newer" scenario refless-no-lines plugin-list-behind.json settings-refless.json marketplace-list-refless.json 1 "settings and lockfile carry no ref" lock-follow-default.json
quiet "a repo with no ref and no autoUpdate gets no auto-update line" "auto-update is o"
no_lookup "none of the three looks up the newest release"

# --- a plugin the marketplace no longer ships --------------------------------------------------
# The lockfile, a settings file and an installed record each earn the one WARN on their own. Its
# steps are only those that apply, and no other line names the plugin.
OLD=audit-toolkit; OLD_KEY="$OLD@second-shift"
RFIX="$TMP/retired-fixtures"; cp -R "$FIX" "$RFIX"
for l in lock-follow-stable lock-v1; do
  jq --arg p "$OLD" '.plugins[$p] = "2.0.0"' "$FIX/$l.json" > "$RFIX/$l-old.json"
done
for s in settings-follow-stable settings-stable-no-auto settings-green; do
  jq --arg k "$OLD_KEY" '.enabledPlugins[$k] = true' "$FIX/$s.json" > "$RFIX/$s-old.json"
done
old_list() { # $1 base list, $2 out, $3... scopes of the retired plugin's records
  local base="$1" out="$2"; shift 2
  jq --arg k "$OLD_KEY" 'map(select(.id != $k)) + [$ARGS.positional[] | {id: $k, version: "1.0.0", scope: ., enabled: true, installPath: "__INSTALL__/old-plugin"}
    | if .scope == "user" then . else .projectPath = "__ROOT__" end]' --args "$@" < "$FIX/$base" > "$RFIX/$out"
}
old_list plugin-list-behind.json list-old-both.json project user
old_list plugin-list-behind.json list-old-none.json
old_list plugin-list-green.json  list-old-user.json user
old_list plugin-list-green.json  list-green-none.json
mkdir -p "$INSTALL/old-plugin/skills/audit"
old_settings() { mkdir -p "$(dirname "$1")"; printf '{"enabledPlugins":{"%s":%s}}\n' "$OLD_KEY" "$2" > "$1"; }
retired() { FIX="$RFIX" scenario "$@"; }
one_line() { # $1 label, $2 the whole Fix text
  local lines; lines="$(grep -F "$OLD" <<< "$LAST_OUT" || true)"
  if [[ "$lines" == "[doctor] WARN  $OLD is retired: this marketplace no longer ships it. Fix: $2 (docs/migrations/v2-to-v3.md)" ]]; then check "$1" 0
  else check "$1" 1; printf '%s\n' "${lines:-(no line)}" | sed 's/^/      /'; fi
}

mkdir -p "$TMP/retired-all/.claude/skills/audit"
old_settings "$TMP/retired-all/.claude/settings.local.json" false
old_settings "$TMP/old-user-settings.json" true
DOCTOR_GH="$TMP/gh-newer" USER_FIXTURE="$TMP/old-user-settings.json" \
  retired retired-all list-old-both.json settings-follow-stable-old.json marketplace-list-stable.json 0 "dev-pipeline: installed 2.0.1 is older than 2.1.0" lock-follow-stable-old.json
D="$TMP/retired-all/.claude"
one_line "named everywhere: one WARN with every step" "claude plugin uninstall $OLD_KEY --scope project; claude plugin uninstall $OLD_KEY --scope user; delete the \"$OLD\" line from $D/second-shift.lock.json; delete \"$OLD_KEY\" from enabledPlugins in $D/settings.json; delete \"$OLD_KEY\" from enabledPlugins in $D/settings.local.json; delete \"$OLD_KEY\" from enabledPlugins in $TMP/old-user-settings.json"
quiet "a retired plugin alone does not make the settings list plugins" "steers installs to project scope"
quiet "a retired plugin is no shadowed skill" "shadows plugin-shipped"

retired retired-lock list-green-none.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed" lock-v1-old.json
one_line "only the lockfile, plugin not installed" "delete the \"$OLD\" line from $TMP/retired-lock/.claude/second-shift.lock.json"
retired retired-settings list-green-none.json settings-green-old.json marketplace-list-pinned.json 0 "summary: 0 failed"
one_line "only the committed settings" "delete \"$OLD_KEY\" from enabledPlugins in $TMP/retired-settings/.claude/settings.json"
old_settings "$TMP/retired-local/.claude/settings.local.json" false
retired retired-local list-green-none.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed"
one_line "only the local settings, turned off" "delete \"$OLD_KEY\" from enabledPlugins in $TMP/retired-local/.claude/settings.local.json"
USER_FIXTURE="$TMP/old-user-settings.json" \
  retired retired-user list-green-none.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed"
one_line "only the user settings" "delete \"$OLD_KEY\" from enabledPlugins in $TMP/old-user-settings.json"
retired retired-record list-old-user.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed"
one_line "only an installed record" "claude plugin uninstall $OLD_KEY --scope user"

retired retired-old-pin list-old-none.json settings-stable-no-auto.json marketplace-list-stable.json 0 "is retired" lock-follow-stable-old.json
quiet "a retired plugin's old version pins nothing" "this repo is pinned to"
retired retired-none list-green-none.json settings-green.json marketplace-list-pinned.json 0 "summary: 0 failed"
quiet "a repo that never names it gets no retired line" "is retired"

if [[ "$FAILS" -gt 0 ]]; then echo "doctor selftest: $FAILS FAILURE(S)"; exit 1; fi

echo "doctor selftest: all green"
