#!/usr/bin/env bash
# derive-release-selftest.sh — proves scripts/derive-release.sh + the two PR-time gates.
#
# Builds a throwaway git repo fixture (three plugins, a v1.0.0 tag, a curated commit series)
# and asserts: changed-plugin derivation from paths, the release level from conventional
# commit types incl. BREAKING, one version for every plugin, the entries in the release notes,
# grep-anywhere trailer extraction incl. mid-body blocks and 'Changelog: none', release-commit
# exclusion, apply-mode idempotency, the What-breaks assembly incl. "Nothing breaks.", and
# both PR gates in pass and fail directions.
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
versions() { # versions -> each plugin's version, then the marketplace's
  printf '%s ' "$(jq -r .version plugins/*/.claude-plugin/plugin.json | tr '\n' ' ')$(jq -r .metadata.version .claude-plugin/marketplace.json)"
}
NOTES="$WORK/notes.md"
what_breaks() { # what_breaks <out> -> the part of the notes above the upgrade recipe
  awk '/^## Upgrade recipe/ { exit } { print }' "$NOTES" > "$1"
}
plugin_section() { # plugin_section <plugin> <out> -> that plugin's heading and entries in the notes
  awk -v h="### \`$1\`" '/^## Changes$/ { c = 1; next } c && index($0, h) == 1 { on = 1; print; next } on && /^##/ { exit } on { print }' "$NOTES" > "$2"
}

# --- baseline at v1.0.0: the plugins have different versions, none above the marketplace ---
mkplugin alpha 0.9.0
mkplugin beta 1.0.0
mkplugin gamma 0.3.0
mkdir -p .claude-plugin docs
printf '{\n  "name": "fixture",\n  "metadata": { "version": "1.0.0" }\n}\n' > .claude-plugin/marketplace.json
printf '{ "source": { "ref": "v1.0.0" } }\n' > docs/onboarding.md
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

# C4b: the PUNCTUATED no-op form, the one contributors actually type. A fixture with only the bare
# "none" would pass an exact comparison that renders literal "  none." bullets.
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

# C6: root-only change — no plugin, no bullet, also with a trailer.
echo f >> docs/onboarding.md.bak
git add -A
git commit -qm "docs: root-only change (#15)" -m "Changelog: the root page moved."

echo "== manifest derivation =="
MANIFEST="$WORK/manifest.json"
bash "$DERIVE" manifest > "$MANIFEST" || bad "manifest mode exited nonzero"

check_jq() { # check_jq <label> <jq-expr expected to be true>
  if [[ "$(jq -r "$1" "$MANIFEST")" == "true" ]]; then ok "$2"; else bad "$2 — jq: $1 => $(jq -r "$1" "$MANIFEST")"; fi
}
check_jq '.previousTag == "v1.0.0"' "previous tag"
check_jq '.previousVersion == "1.0.0"' "previous marketplace version"
check_jq '.plugins == ["alpha","beta"]' "changed plugins from paths"
check_jq '[.prs[] | select(.prNumber == 12) | .level] == ["major"]' "BREAKING CHANGE body -> major"
check_jq '.releaseVersion == "2.0.0"' "release version = previous + max level (major)"
check_jq '[.prs[].subject] | any(startswith("release:")) | not' "release: commits excluded"
check_jq '[.prs[] | select(.prNumber == 10) | .changelog[0]] | .[0] | startswith("flux capacitor")' "mid-body trailer extracted grep-anywhere"
check_jq '[.prs[] | select(.prNumber == 13) | .noTrailer] | .[0] == true' "no-trailer commit flagged"
check_jq '[.prs[] | select(.prNumber == 11) | .noTrailer] | .[0] == false' "Changelog: none counts as trailer-present"

echo "== apply mode =="
PR_BODY="$WORK/pr-body.md"
bash "$DERIVE" apply > "$PR_BODY" || bad "apply mode exited nonzero"

[[ "$(versions)" == "2.0.0 2.0.0 2.0.0 2.0.0 " ]] && ok "every plugin gets the release version, also one that did not change" || bad "versions: $(versions)"
assert_contains "pinned-ref example updated" '"ref": "v2.0.0"' docs/onboarding.md
assert_contains "PR body: from, to and level" '1.0.0 → **2.0.0** (major)' "$PR_BODY"
assert_contains "PR body: the What-breaks preview" 'lanes[] entries must be objects' "$PR_BODY"
assert_contains "PR body: subject-only flag section" 'Subject-only entries' "$PR_BODY"
assert_contains "PR body: human checklist" 'Plugin renames' "$PR_BODY"
assert_not_contains "PR body: no entries" 'none of the exported helpers changed shape' "$PR_BODY"

echo "== apply idempotency =="
git diff > "$WORK/apply-1"
bash "$DERIVE" apply > /dev/null || bad "second apply exited nonzero"
git diff > "$WORK/apply-2"
[[ -s "$WORK/apply-1" ]] && cmp -s "$WORK/apply-1" "$WORK/apply-2" && ok "second apply is byte-identical (idempotent)" || bad "second apply: $(diff "$WORK/apply-1" "$WORK/apply-2" | head -20)"

echo "== release-notes mode =="
bash "$DERIVE" release-notes > "$NOTES" || bad "release-notes exited nonzero"
what_breaks "$WORK/breaks"
assert_contains "What-breaks carries BREAKING prose" 'lanes[] entries must be objects' "$WORK/breaks"
assert_contains "What-breaks carries Migration trailer prose" 'Migration: rewrite' "$WORK/breaks"
assert_contains "upgrade recipe present" 'claude plugin marketplace update second-shift' "$NOTES"
assert_contains "a repo that follows stable needs no upgrade PR" '**A repo that follows `stable` with auto-update** needs no upgrade PR.' "$NOTES"
assert_contains "the ref and lockfile bump is for a pinned repo" '**A repo pinned to a release** takes one PR: bump the settings `ref` AND `.claude/second-shift.lock.json` together to `v2.0.0`' "$NOTES"
[[ "$(grep '^## ' "$NOTES" | tr '\n' '|')" == '## What breaks / what to do|## Upgrade recipe|## Changes|' ]] && ok "the entries come after what breaks and the recipe" || bad "order: $(grep '^## ' "$NOTES" | tr '\n' '|')"
[[ "$(grep '^### ' "$NOTES" | tr '\n' '|')" == '### `alpha`|### `beta`|' ]] && ok "one heading for each changed plugin, without a version" || bad "headings: $(grep '^### ' "$NOTES" | tr '\n' '|')"
plugin_section alpha "$WORK/sec-alpha"
plugin_section beta "$WORK/sec-beta"
[[ "$(grep -oE '^- .*\(#[0-9]+\)$' "$WORK/sec-alpha" | grep -oE '#[0-9]+' | tr '\n' ' ')" == "#10 #11 #13 #14 " ]] && ok "alpha has one entry for each commit that touched it" || bad "alpha entries: $(grep '^- ' "$WORK/sec-alpha")"
[[ "$(grep -oE '^- .*\(#[0-9]+\)$' "$WORK/sec-beta" | grep -oE '#[0-9]+' | tr '\n' ' ')" == "#11 #12 #19 " ]] && ok "beta has one entry for each commit that touched it" || bad "beta entries: $(grep '^- ' "$WORK/sec-beta")"
assert_contains "an entry carries its trailer prose" '  flux capacitor no longer explodes.' "$WORK/sec-alpha"
assert_contains "an entry carries its migration note" 'Migration: rewrite ["npm ci"]' "$WORK/sec-beta"
assert_contains "no-op lookalike still renders in full" 'none of the exported helpers changed shape' "$WORK/sec-beta"
assert_not_contains "a commit that touches no plugin gives no entry, also with a trailer" 'root page moved' "$NOTES"
# Exact-line, not substring: the lookalike bullet above legitimately BEGINS with "  none",
# so a grep -F "  none" would false-fail on it. Only a line that is nothing but the no-op
# word is the defect.
if grep -qxE '[[:space:]]*[Nn]one\.?[[:space:]]*' "$NOTES"; then
  bad "no-op trailer rendered as a literal bullet line ($(grep -nxE '[[:space:]]*[Nn]one\.?[[:space:]]*' "$NOTES" | head -1))"
else
  ok "no-op trailers ('none' and 'none.') render no literal bullet line"
fi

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

touch_plugins() { for p in "$@"; do echo "$RANDOM" >> "plugins/$p/touch.txt"; done; git add -A; }

echo "== the commit type gives the level of the one version =="
level_case() { # level_case <label> <version> <subject> [body] ; the commit touches alpha and beta
  git checkout -q -f v2.0.0
  touch_plugins alpha beta
  git commit -qm "$3" -m "${4:-Changelog: none}"
  echo "$RANDOM" >> docs/ci.txt; git add -A
  git commit -qm "feat(ci)!: a change outside the plugins (#29)" -m "BREAKING CHANGE: only CI moved."
  bash "$DERIVE" apply > /dev/null || bad "apply ($1) exited nonzero"
  [[ "$(versions)" == "$2 $2 $2 $2 " ]] && ok "$1" || bad "$1 — versions: $(versions)"
}
level_case "a fix gives a patch, also beside a breaking commit that touches no plugin" 2.0.1 "fix(alpha): a fix (#30)"
level_case "a feat gives a minor" 2.1.0 "feat(alpha): a feature (#31)"
level_case "a ! gives a major" 3.0.0 "fix(alpha)!: rename the entry point (#32)"
level_case "a verbless commit with a footer and no PR number gives a major" 3.0.0 "Rework the shared surface" "Changelog: the shared surface moved.
  Migration: rename shared.x to shared.y.

BREAKING CHANGE: shared.x is gone."
bash "$DERIVE" release-notes > "$NOTES" || bad "release-notes (footer) exited nonzero"
plugin_section alpha "$WORK/sec-alpha"
plugin_section beta "$WORK/sec-beta"
assert_contains "the BREAKING line renders under alpha" '**BREAKING:** shared.x is gone.' "$WORK/sec-alpha"
assert_contains "the BREAKING line renders under beta" '**BREAKING:** shared.x is gone.' "$WORK/sec-beta"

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
BREAKS="$WORK/breaks"
what_breaks "$BREAKS"
assert_not_contains "a bare 'Migration: none' gives no What-breaks entry" 'bare none' "$BREAKS"
assert_not_contains "a punctuated 'Migration: None.' gives no What-breaks entry" 'punctuated none' "$BREAKS"
assert_not_contains "a mid-line 'Migration: none.' gives no What-breaks entry" 'mid-line none' "$BREAKS"
assert_not_contains "two no-op blocks give no What-breaks entry" 'two none blocks' "$BREAKS"
assert_contains "'none' followed by prose is a real migration" '- **fix(alpha): none with prose** (#44):' "$BREAKS"
assert_contains "the real migration's block renders whole" 'renamed a knob.' "$BREAKS"
assert_contains "the real migration's prose renders" 'rename KNOB_A to KNOB_B' "$BREAKS"
assert_contains "a commit with one real migration keeps its entry" 'mixed blocks' "$BREAKS"
assert_contains "its real block renders" 'Migration: rerun setup.' "$BREAKS"
assert_not_contains "its no-op block does not render" 'the first mixed change' "$BREAKS"
assert_contains "a breaking commit keeps its entry and BREAKING prose" '- **fix(beta)!: move the beta api** (#46) — the beta api moved.' "$BREAKS"
assert_not_contains "a breaking commit renders no no-op block" 'moved the beta entry point' "$BREAKS"

echo "== one PR number per generated line =="
PR_BODY="$WORK/pr-body-migrations.md"
bash "$DERIVE" apply > "$PR_BODY" || bad "apply (migrations) exited nonzero"
if grep -qxF -- '- **fix(alpha): none with prose** (#44)' "$NOTES"; then ok "an entry of the notes carries its PR number once"
else bad "an entry of the notes carries its PR number once — $(grep -F 'none with prose' "$NOTES")"; fi
if grep -qxF -- '- fix(alpha): bare subject (#47)' "$PR_BODY"; then ok "the subject-only line carries its PR number once"
else bad "the subject-only line carries its PR number once — $(grep -F 'bare subject' "$PR_BODY")"; fi
assert_contains "the What-breaks preview carries its PR number once" '- **fix(alpha): none with prose** (#44):' "$PR_BODY"
for f in "$PR_BODY" "$NOTES"; do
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
check_jq '[.prs[].plugins] == [["gamma"],["alpha","gamma"]]' "prs[] still names the removed plugin"
check_jq '.releaseVersion == "3.0.0"' "the commits of the removal count for the release level"
derive apply "$WORK/pr-body-removed.md" "plugin removed"
[[ ! -e plugins/gamma ]] && ok "apply writes no file for the removed plugin" || bad "apply wrote $(find plugins/gamma -type f | tr '\n' ' ')"
derive release-notes "$NOTES" "plugin removed"
plugin_section gamma "$WORK/sec-gamma"
[[ "$(head -1 "$WORK/sec-gamma")" == '### `gamma` removed' ]] && ok "the notes head the section with the removal" || bad "gamma heading: $(head -1 "$WORK/sec-gamma")"
assert_contains "the section keeps the plugin's last fix" 'the last gamma fix' "$WORK/sec-gamma"
assert_contains "the section carries the removal commit" 'Migration: uninstall gamma.' "$WORK/sec-gamma"
what_breaks "$BREAKS"
assert_contains "What-breaks names the removal" 'the gamma plugin is removed.' "$BREAKS"

git checkout -q -f v2.0.0
git checkout -qb only-removal
rm -r plugins/gamma
git add -A
pr=62; git commit -qm "chore(gamma): remove the plugin (#$pr)" -m "Changelog: none"
derive apply "$WORK/pr-body-removed.md" "only a removal"
[[ "$(versions)" == "2.0.1 2.0.1 2.0.1 " ]] && ok "a removal alone is a release, and the plugins left get its version" || bad "versions: $(versions)"
derive release-notes "$NOTES" "only a removal"
assert_contains "a removal alone gets its section in the notes" '### `gamma` removed' "$NOTES"

git checkout -q -f v2.0.0
git checkout -qb added-and-removed
mkplugin delta 0.1.0; git add -A; pr=63; git commit -qm "feat(delta)!: a new plugin (#$pr)" -m "Changelog: none"
rm -r plugins/delta; git add -A; pr=64; git commit -qm "chore(delta): drop it again (#$pr)" -m "Changelog: none"
derive manifest "$MANIFEST" "added and removed"
check_jq '.plugins == [] and .releaseVersion == null and .prs == []' "a plugin added and removed since the tag is no change"
derive apply "$WORK/pr-body-removed.md" "added and removed"
grep -qx NOTHING_TO_RELEASE "$WORK/pr-body-removed.md" && git diff --quiet && ok "with nothing else changed there is nothing to release" || bad "added and removed: $(head -1 "$WORK/pr-body-removed.md"), $(git status --porcelain | tr '\n' ' ')"
derive release-notes "$NOTES" "added and removed"
touch_plugins alpha; pr=65; git commit -qm "fix(alpha): a fix beside it (#$pr)" -m "Changelog: none"
derive manifest "$MANIFEST" "added and removed beside a fix"
check_jq '.plugins == ["alpha"] and .releaseVersion == "2.0.1"' "its commits do not raise the level of a release"
git checkout -q -f v2.0.0

echo "== PR gates =="
bump_alpha() {
  jq '.version = "2.5.0"' plugins/alpha/.claude-plugin/plugin.json > "$WORK/plugin.json"
  cat "$WORK/plugin.json" > plugins/alpha/.claude-plugin/plugin.json
}
git checkout -qb bad-pr v2.0.0
bump_alpha
git add -A
git commit -qm "feat(alpha): sneaky manual bump (#17)"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then bad "frozen-files gate passed a version bump"; else ok "frozen-files gate rejects a version bump"; fi
if bash "$TRAILER" v2.0.0 > /dev/null 2>&1; then bad "trailer gate passed a plugins/** PR with no trailer"; else ok "trailer gate rejects missing trailer"; fi

git checkout -qb bad-workflow-pr v2.0.0
bump_alpha
mkdir -p .github/workflows; echo 'name: ci' > .github/workflows/ci.yml
git add -A
git commit -qm "feat(alpha): a manual bump beside a workflow edit (#17)"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then bad "frozen-files gate passed a version bump beside a workflow edit"; else ok "frozen-files gate rejects a version bump beside a workflow edit"; fi

# Clean feature PR: plugins change, no frozen files, trailer present.
git checkout -q v2.0.0
git checkout -qb good-pr
echo y >> "plugins/beta/l.txt"
git add -A
git commit -qm "fix(beta): honest fix (#18)" -m "Changelog: none"
if bash "$FROZEN" v2.0.0 > /dev/null 2>&1; then ok "frozen-files gate passes a clean PR"; else bad "frozen-files gate rejected a clean PR"; fi
if bash "$TRAILER" v2.0.0 > /dev/null 2>&1; then ok "trailer gate passes with Changelog: none"; else bad "trailer gate rejected Changelog: none"; fi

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
removal_gate whole-plugin-pr  pass   "frozen-files gate passes the deletion of a whole plugin" plugins/beta
removal_gate manifest-only-pr refuse "frozen-files gate rejects the deletion of only the manifest" plugins/beta/.claude-plugin/plugin.json

git checkout -q -f v2.0.0
git checkout -qb nested-manifest-base
mkdir -p plugins/beta/scripts/fixtures
cp -R plugins/beta/.claude-plugin plugins/beta/scripts/fixtures/
git add -A
git commit -qm "test(beta): a fixture plugin" -m "Changelog: none"
git checkout -qb nested-manifest-pr
rm -r plugins/beta/scripts/fixtures
git add -A
git commit -qm "test(beta): drop the fixture plugin" -m "Changelog: none"
if bash "$FROZEN" nested-manifest-base > /dev/null 2>&1; then ok "frozen-files gate passes the deletion of a fixture's manifest"; else bad "frozen-files gate rejected the deletion of a fixture's manifest"; fi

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

echo
echo "derive-release-selftest: $PASS ok, $FAIL failed"
exit "$FAIL"
