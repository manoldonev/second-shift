#!/usr/bin/env bash
# check-no-archeology-selftest.sh — behavioral coverage for scripts/check-no-archeology.sh, run in
# fixture repos under mktemp. bash-3.2-safe, no gh, no network.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINT="$HERE/check-no-archeology.sh"
PASS=0
FAILS=0
ok()  { PASS=$((PASS + 1)); echo "  ok: $1"; }
bad() { FAILS=$((FAILS + 1)); echo "  FAIL: $1" >&2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/no-archeology-selftest.XXXXXX")" || exit 1
trap 'rm -rf "$WORK"' EXIT
REPO="$WORK/repo"
g() { git -C "$REPO" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }

# The base holds an old id in a script and in a doc.
mkdir -p "$REPO/tools" "$REPO/docs"
git init -q "$REPO" || exit 1
printf '#!/usr/bin/env bash\n# old (#412)\necho clean\n' > "$REPO/tools/probe.sh"
printf '# Guide\n\nChosen in D-3.\n' > "$REPO/docs/guide.md"
g add -A && g commit -qm base && g branch base || exit 1

# expect <label> <exit code> <exact hit lines, or empty> [base ref] — grades the branch, then drops it.
expect() {
  local out rc
  g add -A && g commit -qm change --allow-empty
  out="$(cd "$REPO" && bash "$LINT" "${4:-base}" 2>/dev/null)"; rc=$?
  out="$(grep -v '^\[no-archeology\]' <<<"$out")"
  if [[ $rc -eq $2 && "$out" == "$3" ]]; then ok "$1"; else bad "$1 (rc=$rc, wanted $2):
$out"; fi
  g reset -q --hard base
}

echo '# guard the retry (#7)' >> "$REPO/tools/probe.sh"
expect "an id added to a script is red, and the old id in the same file is not named" 1 "tools/probe.sh:4: # guard the retry (#7)"

printf '\nSee AC-2.\n' >> "$REPO/docs/guide.md"
expect "an id added to a doc is red" 1 "docs/guide.md:5: See AC-2."

printf '++ D-9\n' >> "$REPO/tools/probe.sh"
expect "an added line that looks like a diff header is read" 1 "tools/probe.sh:4: ++ D-9"

echo 'echo more' >> "$REPO/tools/probe.sh"
expect "old ids in a changed file and in another file are green" 0 ""

for f in tools/probe-selftest.sh tools/flow-selftest.mjs tools/run-selftest-lib.sh tests/a.sh plugins/kit/evals/run.sh \
         plugins/kit/examples/a.md plugins/kit/fixtures/a.sh plugins/kit/plan-fixtures/a.md; do
  mkdir -p "$REPO/$(dirname "$f")"; echo '# moved here (#7)' > "$REPO/$f"
done
expect "an id added to a selftest, a test, an eval, an example or a fixture is green" 0 ""

expect "a branch that adds no line is green" 0 ""
expect "a base that cannot be read exits 2" 2 "" no-such-ref

echo "check-no-archeology-selftest: $PASS passed, $FAILS failed"
[[ $FAILS -eq 0 ]]
