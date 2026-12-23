#!/usr/bin/env bash
# derive-release-selftest.sh — proves scripts/derive-release.sh + the two PR-time gates.
#
# Builds a throwaway git repo fixture (two plugins, a v1.0.0 tag, a curated commit series)
# and asserts: changed-plugin derivation from paths, bump levels from conventional
# commit types incl. BREAKING, CHANGELOG rendering shape, grep-anywhere
# trailer extraction incl. mid-body blocks and 'Changelog: none', release-commit
# exclusion, the cutover max rule + in-progress-section absorption without double-counting,
# apply-mode idempotency, version-field shape for consumers, the What-breaks
# assembly incl. "Nothing breaks.", and both PR gates in pass and fail directions.
# bash-3.2-safe; runs in CI via the '*-selftest.sh' discovery loop.
#
# shellcheck disable=SC2016  # single-quoted needles carry literal markdown backticks
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
DERIVE="$HERE/derive-release.sh"
FROZEN="$HERE/check-frozen-files.sh"
TRAILER="$HERE/check-changelog-trailer.sh"

PASS=0
FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ok: $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  FAIL: $1" >&2; }
assert_contains() { # assert_contains <label> <needle> <file>
  if grep -qF -- "$2" "$3"; then ok "$1"; else bad "$1 — missing: $2"; fi
}
assert_not_contains() {
  if grep -qF -- "$2" "$3"; then bad "$1 — unexpectedly present: $2"; else ok "$1"; fi
}

WORK="$(mktemp -d -t derive-release-selftest.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT
REPO="$WORK/repo"
mkdir -p "$REPO"
cd "$REPO" || exit 2
git init -q
git config user.name selftest
git config user.email selftest@example.invalid
git config commit.gpgsign false

mkplugin() { # mkplugin <name> <version>
  mkdir -p "plugins/$1/.claude-plugin"
  printf '{\n  "name": "%s",\n  "version": "%s"\n}\n' "$1" "$2" > "plugins/$1/.claude-plugin/plugin.json"
}

# --- baseline at v1.0.0 ---
mkplugin alpha 1.2.0
mkplugin beta 2.0.1
mkplugin gamma 0.3.0
mkdir -p .claude-plugin docs
printf '{\n  "name": "fixture",\n  "metadata": { "version": "1.0.0" }\n}\n' > .claude-plugin/marketplace.json
printf '{ "source": { "ref": "v1.0.0" } }\n' > docs/onboarding.md
cat > CHANGELOG.md <<'EOF'
# Changelog

Fixture preamble line.

## v1.0.0

### `alpha` 1.1.0 → 1.2.0

- **old released entry** (#1)
EOF
git add -A
git commit -qm "release: v1.0.0"
git tag v1.0.0
# The moving `stable` tag shares the release commit; tag discovery must still name v1.0.0.
git tag stable

# --- commit series since the tag ---

# C1: fix on alpha, mid-body trailer with indented continuation, NOT the final paragraph.
echo a >> "plugins/alpha/f.txt"
git add -A
git commit -qm "fix(alpha): guard the flux capacitor (#10)" -m "Changelog: flux capacitor no longer explodes.
  Migration: rerun setup once.

docs(pipeline): plan for #10 — trailing squash noise paragraph"

# C2: feat touching BOTH plugins in one commit (path derivation, no scope parsing).
echo b >> "plugins/alpha/g.txt"
echo b >> "plugins/beta/g.txt"
git add -A
git commit -qm "feat: shared surface across alpha and beta (#11)" -m "Changelog: none"

# C3: breaking on beta via BREAKING CHANGE body (major + note).
echo c >> "plugins/beta/h.txt"
git add -A
git commit -qm "feat(beta): rework config lanes (#12)" -m "BREAKING CHANGE: lanes[] entries must be objects now.

Changelog: lanes[] string shorthand removed.
  Migration: rewrite [\"npm ci\"] as [{\"name\":\"install\",\"commands\":[\"npm ci\"]}]."

# C4: no trailer at all on alpha (bare bullet + flagged).
echo d >> "plugins/alpha/i.txt"
git add -A
git commit -qm "chore(alpha): tidy internals (#13)"

# C4b: the PUNCTUATED no-op form. Every fixture above writes the bare "none", which is why
# an exact `$0 != "none"` comparison passed this selftest for months while shipping literal
# "  none." bullets into the real CHANGELOG.md (12 commits' worth). "none." is the form
# contributors actually type.
echo d2 >> "plugins/alpha/i2.txt"
git add -A
git commit -qm "chore(alpha): punctuated no-op trailer (#14)" -m "Changelog: none."

# C4c: a real entry that merely STARTS with the no-op word must still render — the drop is
# whole-block, not a prefix match.
echo d3 >> "plugins/beta/i3.txt"
git add -A
git commit -qm "fix(beta): narrow no-op lookalike (#19)" -m "Changelog: none of the exported helpers changed shape."

# C5: a release: commit that must be EXCLUDED from derivation.
echo e >> "plugins/alpha/j.txt"
git add -A
git commit -qm "release: v9.9.9 — decoy that must not be counted"

# C6: root-only change — no plugin, no bullet.
echo f >> docs/onboarding.md.bak
git add -A
git commit -qm "docs: root-only change (#14)"

# Cutover state: alpha already hand-bumped AHEAD (1.4.0 > tag 1.2.0), plus an
# unreleased in-progress section referencing #10 (its bullet must not double-count).
python3 - <<'PYEOF' 2>/dev/null || sed -i.bak 's/"version": "1.2.0"/"version": "1.4.0"/' plugins/alpha/.claude-plugin/plugin.json
import json
p = "plugins/alpha/.claude-plugin/plugin.json"
d = json.load(open(p))
d["version"] = "1.4.0"
json.dump(d, open(p, "w"), indent=2)
PYEOF
rm -f plugins/alpha/.claude-plugin/plugin.json.bak
cat > CHANGELOG.md <<'EOF'
# Changelog

Fixture preamble line.

## v1.1.0 (in progress)

### `alpha` 1.2.0 → 1.4.0

- **hand-written rich entry for the flux fix (#10).** Kept prose with migration detail
  that must survive absorption verbatim.

## v1.0.0

### `alpha` 1.1.0 → 1.2.0

- **old released entry** (#1)
EOF
git add -A
git commit -qm "chore(alpha): cutover fixture state (#15)" -m "Changelog: none"

echo "== manifest derivation =="
MANIFEST="$WORK/manifest.json"
bash "$DERIVE" manifest > "$MANIFEST" || bad "manifest mode exited nonzero"

check_jq() { # check_jq <label> <jq-expr expected to be true>
  if [[ "$(jq -r "$1" "$MANIFEST")" == "true" ]]; then ok "$2"; else bad "$2 — jq: $1 => $(jq -r "$1" "$MANIFEST")"; fi
}
check_jq '.previousTag == "v1.0.0"' "previous tag"
check_jq '.previousVersion == "1.0.0"' "previous marketplace version"
check_jq '.plugins | keys == ["alpha","beta"]' "changed plugins from paths"
check_jq '.plugins.beta.level == "major"' "BREAKING CHANGE body -> major"
check_jq '.plugins.beta.new == "3.0.0"' "beta 2.0.1 major -> 3.0.0"
check_jq '.plugins.alpha.new == "1.4.0"' "alpha max rule: hand-bumped 1.4.0 beats derived 1.3.0 (cutover)"
check_jq '.releaseVersion == "2.0.0"' "release version = previous + max level (major)"
check_jq '[.prs[].subject] | any(startswith("release:")) | not' "release: commits excluded"
check_jq '[.prs[] | select(.prNumber == 10) | .changelog[0]] | .[0] | startswith("flux capacitor")' "mid-body trailer extracted grep-anywhere"
check_jq '[.prs[] | select(.prNumber == 13) | .noTrailer] | .[0] == true' "no-trailer commit flagged"
check_jq '[.prs[] | select(.prNumber == 11) | .noTrailer] | .[0] == false' "Changelog: none counts as trailer-present"

echo "== apply mode =="
PR_BODY="$WORK/pr-body.md"
bash "$DERIVE" apply > "$PR_BODY" || bad "apply mode exited nonzero"

V_ALPHA="$(jq -r .version plugins/alpha/.claude-plugin/plugin.json)"
V_BETA="$(jq -r .version plugins/beta/.claude-plugin/plugin.json)"
V_MARKET="$(jq -r .metadata.version .claude-plugin/marketplace.json)"
[[ "$V_ALPHA" == "1.4.0" ]] && ok "alpha version written (max rule)" || bad "alpha version: $V_ALPHA"
[[ "$V_BETA" == "3.0.0" ]] && ok "beta version written (same field shape)" || bad "beta version: $V_BETA"
[[ "$V_MARKET" == "2.0.0" ]] && ok "marketplace lockstep version written" || bad "marketplace: $V_MARKET"
[[ "$(cat plugins/alpha/.claude-plugin/release 2>/dev/null)" == "2.0.0" && "$(cat plugins/beta/.claude-plugin/release 2>/dev/null)" == "2.0.0" ]] \
  && ok "each bumped plugin is stamped with the release version" || bad "release stamp: alpha=$(cat plugins/alpha/.claude-plugin/release 2>/dev/null) beta=$(cat plugins/beta/.claude-plugin/release 2>/dev/null)"
[[ ! -e plugins/gamma/.claude-plugin/release ]] && ok "an unbumped plugin gets no release stamp" || bad "gamma was stamped: $(cat plugins/gamma/.claude-plugin/release)"
assert_contains "pinned-ref example updated" '"ref": "v2.0.0"' docs/onboarding.md

assert_contains "generated release heading" '## v2.0.0' CHANGELOG.md
assert_not_contains "in-progress heading absorbed" '(in progress)' CHANGELOG.md
assert_contains "per-plugin heading with old -> new" '### `beta` 2.0.1 → 3.0.0' CHANGELOG.md
assert_contains "hand-written prose preserved verbatim (cutover)" 'hand-written rich entry for the flux fix' CHANGELOG.md
assert_contains "trailer prose rendered as migration note" 'Migration: rewrite ["npm ci"]' CHANGELOG.md
assert_contains "no-trailer commit still gets a bullet" 'tidy internals' CHANGELOG.md
assert_contains "punctuated no-op commit still gets its bullet" 'punctuated no-op trailer' CHANGELOG.md
assert_contains "no-op lookalike still renders in full" 'none of the exported helpers changed shape' CHANGELOG.md
# Exact-line, not substring: the lookalike bullet above legitimately BEGINS with "  none",
# so a grep -F "  none" would false-fail on it. Only a line that is nothing but the no-op
# word is the defect.
if grep -qxE '[[:space:]]*[Nn]one\.?[[:space:]]*' CHANGELOG.md; then
  bad "no-op trailer rendered as a literal bullet line ($(grep -nxE '[[:space:]]*[Nn]one\.?[[:space:]]*' CHANGELOG.md | head -1))"
else
  ok "no-op trailers ('none' and 'none.') render no literal bullet line"
fi
assert_contains "released section untouched" '- **old released entry** (#1)' CHANGELOG.md
COUNT_FLUX="$(grep -c 'flux' CHANGELOG.md || true)"
[[ "$COUNT_FLUX" == "1" ]] && ok "covered PR #10 not double-counted" || bad "PR #10 rendered $COUNT_FLUX times"
assert_contains "PR body: bump table" '| `beta` | 2.0.1 | **3.0.0** | major |' "$PR_BODY"
assert_contains "PR body: subject-only flag section" 'Subject-only entries' "$PR_BODY"
assert_contains "PR body: human checklist" 'Section catalog' "$PR_BODY"

echo "== apply idempotency =="
CHG1="$WORK/changelog-run1"
cp CHANGELOG.md "$CHG1"
bash "$DERIVE" apply > /dev/null || bad "second apply exited nonzero"
if diff -q "$CHG1" CHANGELOG.md > /dev/null; then ok "second apply is byte-identical (idempotent)"; else bad "second apply changed CHANGELOG"; diff "$CHG1" CHANGELOG.md | head -20; fi

echo "== release-notes mode =="
NOTES="$WORK/notes.md"
bash "$DERIVE" release-notes > "$NOTES" || bad "release-notes exited nonzero"
assert_contains "What-breaks carries BREAKING prose" 'lanes[] entries must be objects' "$NOTES"
assert_contains "What-breaks carries Migration trailer prose" 'Migration: rewrite' "$NOTES"
assert_contains "upgrade recipe present" 'claude plugin marketplace update second-shift' "$NOTES"
assert_contains "a repo that follows stable needs no upgrade PR" '**A repo that follows `stable` with auto-update** needs no upgrade PR.' "$NOTES"
assert_contains "the ref and lockfile bump is for a pinned repo" '**A repo pinned to a release** takes one PR: bump the settings `ref` AND `.claude/second-shift.lock.json` together to `v2.0.0`' "$NOTES"

echo "== release-notes: Nothing breaks. =="
# A tag right here makes the remaining range empty -> the explicit no-breaks line.
git add -A >/dev/null 2>&1 || true
git commit -qam "release: v2.0.0" >/dev/null 2>&1 || true
git tag v2.0.0
echo x >> "plugins/alpha/k.txt"
git add -A
git commit -qm "fix(alpha): quiet fix (#16)" -m "Changelog: none"
bash "$DERIVE" release-notes > "$NOTES" || bad "release-notes (clean range) exited nonzero"
assert_contains "explicit Nothing breaks." 'Nothing breaks.' "$NOTES"

plugin_section() { # plugin_section <plugin> <out> -> that plugin's lines of the newest CHANGELOG section
  awk -v h="### \`$1\`" 'index($0, h) == 1 { on = 1; print; next } on && /^##/ { exit } on { print }' CHANGELOG.md > "$2"
}
touch_plugins() { for p in "$@"; do echo "$RANDOM" >> "plugins/$p/touch.txt"; done; git add -A; }

echo "== breaking commits major the plugins their scope names =="
git checkout -qb named-scope v2.0.0
touch_plugins alpha beta
git commit -qm "feat(alpha, gamma)!: drop the old flag (#30)" -m "BREAKING CHANGE: the old alpha flag is gone.

Changelog: the old alpha flag is removed.
  Migration: drop --old from your scripts."
bash "$DERIVE" manifest > "$MANIFEST" || bad "manifest (named scope) exited nonzero"
check_jq '.plugins.alpha.level == "major" and .plugins.alpha.new == "2.0.0"' "a breaking commit majors the touched plugin its scope names"
check_jq '.plugins.beta.level == "minor" and .plugins.beta.new == "3.1.0"' "a touched plugin the scope does not name takes its type's level without the !"
check_jq '.plugins | has("gamma") | not' "a named plugin the commit does not touch is not added"
check_jq '.prs[0].majorPlugins == ["alpha"]' "the manifest names the plugins that take the major"
check_jq '.releaseVersion == "3.0.0"' "the release still takes the major"
bash "$DERIVE" apply > /dev/null || bad "apply (named scope) exited nonzero"
plugin_section alpha "$WORK/sec-alpha"
plugin_section beta "$WORK/sec-beta"
assert_contains "the BREAKING line renders under the majored plugin" '**BREAKING:** the old alpha flag is gone.' "$WORK/sec-alpha"
assert_contains "the unnamed plugin keeps the commit's bullet" 'drop the old flag' "$WORK/sec-beta"
assert_not_contains "the unnamed plugin's section has no BREAKING line" '**BREAKING:**' "$WORK/sec-beta"

git checkout -q -f v2.0.0
git checkout -qb footer-only
touch_plugins alpha beta
git commit -qm "Rework the shared surface (#31)" -m "Changelog: the shared surface moved.
  Migration: rename shared.x to shared.y.

BREAKING CHANGE: shared.x is gone."
bash "$DERIVE" manifest > "$MANIFEST" || bad "manifest (footer only) exited nonzero"
check_jq '.plugins.alpha.level == "major" and .plugins.beta.level == "major"' "a verbless footer-only breaking commit majors every plugin it touches"
bash "$DERIVE" apply > /dev/null || bad "apply (footer only) exited nonzero"
plugin_section alpha "$WORK/sec-alpha"
plugin_section beta "$WORK/sec-beta"
assert_contains "the fallback renders the BREAKING line under alpha" '**BREAKING:** shared.x is gone.' "$WORK/sec-alpha"
assert_contains "the fallback renders the BREAKING line under beta" '**BREAKING:** shared.x is gone.' "$WORK/sec-beta"

git checkout -q -f v2.0.0
git checkout -qb untouched-scope
touch_plugins alpha beta
git commit -qm "fix(gamma,alph)!: rename the entry point (#32)" -m "Changelog: none."
bash "$DERIVE" manifest > "$MANIFEST" || bad "manifest (untouched scope) exited nonzero"
check_jq '.plugins.alpha.level == "major" and .plugins.beta.level == "major"' "a scope naming only untouched or near-miss plugins falls back to every touched plugin"
check_jq '.plugins | has("gamma") | not' "the fallback never adds the untouched named plugin"

echo "== Migration: none is a no-op under What breaks =="
git checkout -q -f v2.0.0
git checkout -qb migrations
touch_plugins alpha
git commit -qm "fix(alpha): bare none (#40)" -m "Changelog: dropped a dead flag.
  Migration: none"
touch_plugins alpha
git commit -qm "fix(alpha): punctuated none (#41)" -m "Changelog: tidied a message.
  Migration: None."
touch_plugins alpha
git commit -qm "fix(alpha): mid-line none (#42)" -m "Changelog: tidied the parser. Migration: none."
touch_plugins alpha
git commit -qm "fix(alpha): two none blocks (#43)" -m "Changelog: first quiet change.
  Migration: none.

Changelog: second quiet change.
  Migration: none."
touch_plugins alpha
git commit -qm "fix(alpha): none with prose (#44)" -m "Changelog: renamed a knob.
  Migration: none of the defaults moved, but rename KNOB_A to KNOB_B."
touch_plugins alpha
git commit -qm "fix(alpha): mixed blocks (#45)" -m "Changelog: the first mixed change.
  Migration: none.

Changelog: the second mixed change.
  Migration: rerun setup."
touch_plugins beta
git commit -qm "fix(beta)!: move the beta api (#46)" -m "BREAKING CHANGE: the beta api moved.

Changelog: moved the beta entry point.
  Migration: none."
touch_plugins alpha
git commit -qm "fix(alpha): bare subject (#47)"
bash "$DERIVE" release-notes > "$NOTES" || bad "release-notes (migrations) exited nonzero"
assert_not_contains "a bare 'Migration: none' gives no What-breaks entry" 'bare none' "$NOTES"
assert_not_contains "a punctuated 'Migration: None.' gives no What-breaks entry" 'punctuated none' "$NOTES"
assert_not_contains "a mid-line 'Migration: none.' gives no What-breaks entry" 'mid-line none' "$NOTES"
assert_not_contains "two no-op blocks give no What-breaks entry" 'two none blocks' "$NOTES"
assert_contains "'none' followed by prose is a real migration" '- **fix(alpha): none with prose** (#44):' "$NOTES"
assert_contains "the real migration's block renders whole" 'renamed a knob.' "$NOTES"
assert_contains "the real migration's prose renders" 'rename KNOB_A to KNOB_B' "$NOTES"
assert_contains "a commit with one real migration keeps its entry" 'mixed blocks' "$NOTES"
assert_contains "its real block renders" 'Migration: rerun setup.' "$NOTES"
assert_not_contains "its no-op block does not render" 'the first mixed change' "$NOTES"
assert_contains "a breaking commit keeps its entry and BREAKING prose" '- **fix(beta)!: move the beta api** (#46) — the beta api moved.' "$NOTES"
assert_not_contains "a breaking commit renders no no-op block" 'moved the beta entry point' "$NOTES"

echo "== one PR number per generated line =="
PR_BODY="$WORK/pr-body-migrations.md"
bash "$DERIVE" apply > "$PR_BODY" || bad "apply (migrations) exited nonzero"
assert_contains "the CHANGELOG bullet carries its PR number once" '- **fix(alpha): none with prose** (#44)' CHANGELOG.md
if grep -qxF -- '- fix(alpha): bare subject (#47)' "$PR_BODY"; then ok "the subject-only line carries its PR number once"
else bad "the subject-only line carries its PR number once — $(grep -F 'bare subject' "$PR_BODY")"; fi
assert_contains "the What-breaks preview carries its PR number once" '- **fix(alpha): none with prose** (#44):' "$PR_BODY"
for f in CHANGELOG.md "$PR_BODY" "$NOTES"; do
  if grep -nE '\(#([0-9]+)\)\*{0,2} \(#\1\)' "$f" > "$WORK/doubled.txt"; then
    bad "$(basename "$f") repeats a PR number: $(head -1 "$WORK/doubled.txt")"
  else
    ok "$(basename "$f") never repeats a PR number"
  fi
done
git checkout -q -f v2.0.0

echo "== apply clears the finished records =="
git checkout -qb records
mkdir -p docs/plans/archive
KEPT="docs/plans/README.md docs/plans/7-notes.md docs/plans/archive/7-decisions.md docs/plans/archive/7-plan.md docs/7-plan.md"
for f in $KEPT docs/plans/app-7-decisions.md docs/plans/app-7-plan.md "docs/plans/app 8-decisions.md"; do echo record > "$f"; done
git add -A
git commit -qm "docs: records of finished tickets"
echo untracked > docs/plans/app-9-decisions.md
present() { for f in "$@"; do [[ -f "$f" ]] || return 1; done; }
all_present() { # shellcheck disable=SC2086 # KEPT is a list of names without spaces
  present $KEPT docs/plans/app-7-decisions.md docs/plans/app-7-plan.md "docs/plans/app 8-decisions.md" docs/plans/app-9-decisions.md; }
RECORDS_OUT="$(bash "$DERIVE" apply)" || bad "apply (nothing to release) exited nonzero"
[[ "$RECORDS_OUT" == NOTHING_TO_RELEASE ]] && all_present && ok "with nothing to release, apply deletes no record" || bad "nothing to release: '$RECORDS_OUT', $(printf '%s ' docs/plans/*)"
touch_plugins alpha
git reset -q docs/plans/app-9-decisions.md
pr=51; git commit -qm "fix(alpha): a change to release (#$pr)" -m "Changelog: none"
bash "$DERIVE" manifest > /dev/null || bad "manifest (records) exited nonzero"
bash "$DERIVE" release-notes > /dev/null || bad "release-notes (records) exited nonzero"
all_present && ok "manifest and release-notes delete no record" || bad "manifest or release-notes deleted a file: $(printf '%s ' docs/plans/*)"

rm docs/plans/app-7-plan.md && mkdir -p docs/plans/app-7-plan.md/held   # rm -f refuses a directory for every user, root included
if bash "$DERIVE" apply > /dev/null 2> "$WORK/undeletable.txt"; then bad "apply passed over a record it could not delete"; else ok "a record that cannot be deleted ends apply non-zero"; fi
assert_contains "the error names the record" 'cannot delete docs/plans/app-7-plan.md' "$WORK/undeletable.txt"
rm -r docs/plans/app-7-plan.md
git checkout -q -f -- .

bash "$DERIVE" apply > "$WORK/pr-body-records.md" || bad "apply (records) exited nonzero"
[[ ! -e docs/plans/app-7-decisions.md && ! -e docs/plans/app-7-plan.md && ! -e "docs/plans/app 8-decisions.md" ]] \
  && ok "apply deletes the tracked decision and plan files" || bad "records left: $(printf '%s ' docs/plans/*)"
# shellcheck disable=SC2086 # KEPT is a list of names without spaces
present $KEPT docs/plans/app-9-decisions.md && ok "apply keeps the README, other files, files in other folders and untracked files" || bad "apply deleted too much: $(git status --porcelain | tr '\n' ' ')"
assert_not_contains "the release body does not list the records" 'docs/plans' "$WORK/pr-body-records.md"
git status --porcelain > "$WORK/status-1"
bash "$DERIVE" apply > /dev/null || bad "second apply (records) exited nonzero"
git status --porcelain > "$WORK/status-2"
cmp -s "$WORK/status-1" "$WORK/status-2" && ok "a second apply changes nothing more" || bad "second apply: $(diff "$WORK/status-1" "$WORK/status-2" | tr '\n' ' ')"
rm docs/plans/app-9-decisions.md
git checkout -q -f v2.0.0

echo "== a removed plugin =="
derive() { # derive <mode> <out> <label>
  bash "$DERIVE" "$1" > "$2" 2> "$WORK/derive.err" || bad "$1 ($3) exited nonzero"
  [[ ! -s "$WORK/derive.err" ]] && ok "$1 ($3) prints no error" || bad "$1 ($3) printed: $(head -2 "$WORK/derive.err")"
}
git checkout -qb plugin-removed v2.0.0
touch_plugins gamma; pr=60; git commit -qm "fix(gamma): the last gamma fix (#$pr)" -m "Changelog: none"
rm -r plugins/gamma
touch_plugins alpha
pr=61; git commit -qm "feat(alpha)!: gamma is gone (#$pr)" -m "BREAKING CHANGE: the gamma plugin is removed.

Changelog: the gamma plugin is removed.
  Migration: uninstall gamma."
derive manifest "$MANIFEST" "plugin removed"
check_jq '.plugins | keys == ["alpha"]' "the manifest gives a removed plugin no version"
check_jq '[.prs[].plugins] == [["gamma"],["alpha","gamma"]]' "prs[] still names the removed plugin"
check_jq '.releaseVersion == "3.0.0"' "the commits of the removal count for the release level"
derive apply "$WORK/pr-body-removed.md" "plugin removed"
plugin_section gamma "$WORK/sec-gamma"
[[ "$(head -1 "$WORK/sec-gamma")" == '### `gamma` removed' ]] && ok "the changelog heads the section with the removal" || bad "gamma heading: $(head -1 "$WORK/sec-gamma")"
assert_contains "the section keeps the plugin's last fix" 'the last gamma fix' "$WORK/sec-gamma"
assert_contains "the section carries the removal commit" 'Migration: uninstall gamma.' "$WORK/sec-gamma"
assert_not_contains "the version table has no row for the removed plugin" '| `gamma` |' "$WORK/pr-body-removed.md"
[[ ! -e plugins/gamma ]] && ok "apply writes no file for the removed plugin" || bad "apply wrote $(find plugins/gamma -type f | tr '\n' ' ')"
cp CHANGELOG.md "$WORK/changelog-removed"
derive apply "$WORK/pr-body-removed-2.md" "plugin removed, second run"
cmp -s CHANGELOG.md "$WORK/changelog-removed" && ok "a second apply keeps the removed section as it is" || bad "second apply: $(diff "$WORK/changelog-removed" CHANGELOG.md | head -5)"
derive release-notes "$NOTES" "plugin removed"
assert_contains "What-breaks names the removal" 'the gamma plugin is removed.' "$NOTES"

git checkout -q -f v2.0.0
git checkout -qb only-removal
rm -r plugins/gamma
git add -A
pr=62; git commit -qm "chore(gamma): remove the plugin (#$pr)" -m "Changelog: none"
derive manifest "$MANIFEST" "only a removal"
check_jq '.plugins == {} and .releaseVersion == "2.0.1"' "a removal alone is a release with no plugin version"
derive apply "$WORK/pr-body-removed.md" "only a removal"
assert_contains "a removal alone gets its changelog section" '### `gamma` removed' CHANGELOG.md
[[ "$(jq -r .metadata.version .claude-plugin/marketplace.json)" == 2.0.1 ]] && ok "a removal alone bumps the marketplace version" || bad "marketplace: $(jq -r .metadata.version .claude-plugin/marketplace.json)"

git checkout -q -f v2.0.0
git checkout -qb added-and-removed
mkplugin delta 0.1.0; git add -A; pr=63; git commit -qm "feat(delta)!: a new plugin (#$pr)" -m "Changelog: none"
rm -r plugins/delta; git add -A; pr=64; git commit -qm "chore(delta): drop it again (#$pr)" -m "Changelog: none"
derive manifest "$MANIFEST" "added and removed"
check_jq '.plugins == {} and .releaseVersion == null and .prs == []' "a plugin added and removed since the tag is no change"
derive apply "$WORK/pr-body-removed.md" "added and removed"
grep -qx NOTHING_TO_RELEASE "$WORK/pr-body-removed.md" && git diff --quiet && ok "with nothing else changed there is nothing to release" || bad "added and removed: $(head -1 "$WORK/pr-body-removed.md"), $(git status --porcelain | tr '\n' ' ')"
derive release-notes "$NOTES" "added and removed"
touch_plugins alpha; pr=65; git commit -qm "fix(alpha): a fix beside it (#$pr)" -m "Changelog: none"
derive manifest "$MANIFEST" "added and removed beside a fix"
check_jq '(.plugins | keys) == ["alpha"] and .releaseVersion == "2.0.1"' "its commits do not raise the level of a release"
git checkout -q -f v2.0.0

echo "== PR gates =="
# Branch simulating a feature PR that (wrongly) bumps a version + touches CHANGELOG.
git checkout -qb bad-pr v2.0.0
python3 - <<'PYEOF' 2>/dev/null || sed -i.bak 's/"version": "1.4.0"/"version": "1.5.0"/' plugins/alpha/.claude-plugin/plugin.json
import json
p = "plugins/alpha/.claude-plugin/plugin.json"
d = json.load(open(p))
d["version"] = "1.5.0"
json.dump(d, open(p, "w"), indent=2)
PYEOF
rm -f plugins/alpha/.claude-plugin/plugin.json.bak
echo "manual entry" >> CHANGELOG.md
git add -A
git commit -qm "feat(alpha): sneaky manual bump (#17)"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then bad "frozen-files gate passed a version bump + CHANGELOG edit"; else ok "frozen-files gate rejects version bump + CHANGELOG edit"; fi
if bash "$TRAILER" v2.0.0 > /dev/null 2>&1; then bad "trailer gate passed a plugins/** PR with no trailer"; else ok "trailer gate rejects missing trailer"; fi

# Clean feature PR: plugins change, no frozen files, trailer present.
git checkout -q v2.0.0
git checkout -qb good-pr
echo y >> "plugins/beta/l.txt"
git add -A
git commit -qm "fix(beta): honest fix (#18)" -m "Changelog: none"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then ok "frozen-files gate passes a clean PR"; else bad "frozen-files gate rejected a clean PR"; fi
if bash "$TRAILER" v2.0.0 > /dev/null 2>&1; then ok "trailer gate passes with Changelog: none"; else bad "trailer gate rejected Changelog: none"; fi

git checkout -q v2.0.0
git checkout -qb stamp-pr
echo 9.9.9 > plugins/beta/.claude-plugin/release
git add -A
git commit -qm "fix(beta): hand-written release stamp" -m "Changelog: none"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then bad "frozen-files gate passed a hand-edited release stamp"; else ok "frozen-files gate rejects a hand-edited release stamp"; fi

removal_gate() { # removal_gate <branch> <pass|refuse> <label> <path to delete>
  git checkout -q -f v2.0.0
  git checkout -qb "$1"
  rm -r "$4"
  git add -A
  git commit -qm "chore(beta): delete files" -m "Changelog: none"
  local got=refuse
  bash "$FROZEN" v2.0.0 > /dev/null 2>&1 && got=pass
  [[ "$got" == "$2" ]] && ok "$3" || bad "$3 — the gate said $got"
}
present plugins/beta/.claude-plugin/release plugins/beta/.claude-plugin/plugin.json || bad "the beta fixture lacks a stamp or a manifest"
removal_gate whole-plugin-pr  pass   "frozen-files gate passes the deletion of a whole plugin" plugins/beta
removal_gate manifest-only-pr refuse "frozen-files gate rejects the deletion of only the manifest" plugins/beta/.claude-plugin/plugin.json
removal_gate stamp-only-pr    refuse "frozen-files gate rejects the deletion of only the stamp" plugins/beta/.claude-plugin/release
removal_gate both-files-pr    refuse "frozen-files gate rejects the deletion of both while other files stay" plugins/beta/.claude-plugin

git checkout -q v2.0.0
git checkout -qb marketplace-version-pr
jq '.metadata.version = "9.0.0"' .claude-plugin/marketplace.json > "$WORK/marketplace.json"
cat "$WORK/marketplace.json" > .claude-plugin/marketplace.json
git add -A
git commit -qm "chore: hand-bumped marketplace version" -m "Changelog: none"
FROZEN_OUT="$WORK/frozen-marketplace.log"
if bash "$FROZEN" v2.0.0 > "$FROZEN_OUT" 2>&1; then bad "frozen-files gate passed a marketplace metadata.version edit"
else ok "frozen-files gate rejects a marketplace metadata.version edit"; fi
assert_contains "the rejection names the marketplace version" 'metadata.version 2.0.0 → 9.0.0' "$FROZEN_OUT"

git checkout -q v2.0.0
git checkout -qb marketplace-description-pr
jq '.description = "a fixture marketplace"' .claude-plugin/marketplace.json > "$WORK/marketplace.json"
cat "$WORK/marketplace.json" > .claude-plugin/marketplace.json
git add -A
git commit -qm "docs: describe the marketplace" -m "Changelog: none"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then ok "frozen-files gate passes a marketplace edit that keeps the version"
else bad "frozen-files gate rejected a marketplace edit that keeps the version"; fi

# Non-plugins PR: trailer not required.
git checkout -q v2.0.0
git checkout -qb docs-pr
echo z >> docs/onboarding.md
git add -A
git commit -qm "docs: no plugin surface (#19)"
if bash "$TRAILER" v2.0.0 > /dev/null 2>&1; then ok "trailer gate skips non-plugins PR"; else bad "trailer gate demanded a trailer on a non-plugins PR"; fi

# --- frozen-files ADVISORY tier: .github/workflows/** warns, never fails ---
# The advisory row exists because this script runs as a step inside the very workflow it would
# freeze; the intended enforcer is a server-side push ruleset. A hard row would red-line every
# sanctioned workflow change with no escape. These two cases pin BOTH halves of that contract:
# the row is loud, and it is powerless to fail a run on its own.
git checkout -q v2.0.0
git checkout -qb workflow-pr
mkdir -p .github/workflows
printf 'name: fixture\non: push\n' > .github/workflows/fixture.yml
git add -A
git commit -qm "chore: touch a workflow file (#20)"
FROZEN_OUT="$WORK/frozen-advisory.log"
bash "$FROZEN" v2.0.0 > "$FROZEN_OUT" 2>&1
rc=$?
if [[ $rc -eq 0 ]]; then ok "frozen-files: a workflow-only PR still exits 0 — the row is advisory"
else bad "frozen-files: workflow edit failed the gate (rc=$rc) — the row must be warn-only"; fi
assert_contains "frozen-files: the workflow edit is announced as an advisory" "advisory: this PR edits .github/workflows/**" "$FROZEN_OUT"
assert_contains "frozen-files: the workflow file is named in the advisory" ".github/workflows/fixture.yml" "$FROZEN_OUT"
assert_contains "frozen-files: the summary distinguishes clean-with-advisories from clean" "advisory notice(s) above" "$FROZEN_OUT"

# The advisory row must not MASK a real violation: a workflow edit plus a frozen-file edit
# still exits 1. Without this case, "warn-only" could silently have been implemented as
# "short-circuit before the hard rows".
git checkout -q v2.0.0
git checkout -qb workflow-plus-violation
mkdir -p .github/workflows
printf 'name: fixture2\non: push\n' > .github/workflows/fixture2.yml
echo "manual entry" >> CHANGELOG.md
git add -A
git commit -qm "chore: workflow edit alongside a frozen-file edit (#21)"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then bad "frozen-files: advisory row masked a real CHANGELOG violation"
else ok "frozen-files: the advisory row does not mask a hard violation"; fi

echo "== configVersion migration-doc gate =="
CFGGATE="$HERE/check-configversion-migration-doc.sh"
git checkout -q v2.0.0
git checkout -qb cfgver
mkdir -p schema docs/migrations
printf '{ "properties": { "configVersion": { "const": 1 } } }\n' > schema/second-shift.config.schema.json
git add -A
git commit -qm "chore: schema fixture (#20)" -m "Changelog: none"
git tag v3.0.0
if bash "$CFGGATE" v3.0.0 > /dev/null 2>&1; then ok "configVersion unchanged -> pass"; else bad "configVersion unchanged should pass"; fi

printf '{ "properties": { "configVersion": { "const": 2 } } }\n' > schema/second-shift.config.schema.json
git add -A
git commit -qm "feat!: schema v2 (#21)" -m "Changelog: none"
if bash "$CFGGATE" v3.0.0 > /dev/null 2>&1; then bad "configVersion 1->2 without migration doc should FAIL"; else ok "configVersion bump without migration doc -> fail"; fi

printf 'migration notes\n' > docs/migrations/v1-to-v2.md
git add -A
git commit -qm "docs: migration doc (#22)" -m "Changelog: none"
if bash "$CFGGATE" v3.0.0 > /dev/null 2>&1; then ok "configVersion bump WITH migration doc -> pass"; else bad "configVersion bump with doc present should pass"; fi

echo
echo "derive-release-selftest: $PASS ok, $FAIL failed"
exit "$FAIL"
