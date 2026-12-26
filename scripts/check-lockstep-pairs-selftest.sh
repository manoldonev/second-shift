#!/usr/bin/env bash
# check-lockstep-pairs-selftest.sh — check-lockstep-pairs.sh on the real tree and on fixture repos.
#
# The checker reads this file too, so a marker is never written out here: it is built from $MARK.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKER="$HERE/check-lockstep-pairs.sh"
MARK="LOCKSTEP"
PASS=0
FAIL=0
ok()  { echo "  PASS: $1"; PASS=$((PASS + 1)); }
bad() { echo "  FAIL: $1" >&2; FAIL=$((FAIL + 1)); }

TMP=$(mktemp -d -t lockstep-selftest.XXXXXX) || exit 1
trap 'rm -rf "$TMP"' EXIT INT TERM

# tree <name> — a new fixture repo in $d with two sites of one block that differ in layout only.
tree() {
  d="$TMP/$1"
  git init -q "$d" || exit 1
  block "$d/a.sh" demo "  VALUE='x|y'   TAIL=1"
  printf '<!-- %s-BEGIN demo -->\nVALUE=%s\nTAIL=1\n<!-- %s-END demo -->\n' "$MARK" "'x|y'" "$MARK" > "$d/b.md"
}
block() { # block <file> <name> <body>
  mkdir -p "$(dirname "$1")"
  printf '# %s-BEGIN %s\n%s\n# %s-END %s\n' "$MARK" "$2" "$3" "$MARK" "$2" > "$1"
}
expect() { # expect <label> <exit code> <text the output must carry>
  local out rc
  out="$(bash "$CHECKER" "$d" 2>&1)"; rc=$?
  if [[ $rc -eq $2 ]] && grep -qF -- "$3" <<<"$out"; then ok "$1"; else bad "$1 (rc=$rc, wanted $2 and '$3'):
$out"; fi
}

out="$(bash "$CHECKER" 2>&1)"; rc=$?
if [[ $rc -eq 0 ]]; then ok "the real tree is green"; else bad "the real tree is red (rc=$rc):
$out"; fi

tree same
expect "two sites that differ only in whitespace are green" 0 "1 name(s) checked"

tree drift; block "$d/a.sh" demo "VALUE='x|z' TAIL=1"
expect "two different blocks under one name are red" 1 "a.sh:1 and b.md:1 differ"

tree third; block "$d/c.sh" demo "VALUE='x|WRONG' TAIL=1"
expect "a third site is compared" 1 "c.sh:1 differ"

tree lonely; block "$d/c.sh" alone "X=1"
expect "a name with one site is red" 1 "alone: only one site, c.sh:1"

tree unclosed; printf '# %s-BEGIN demo\nX=1\n' "$MARK" > "$d/c.sh"
expect "a BEGIN without its END is red" 1 "c.sh:1"

tree unopened; printf 'X=1\n# %s-END demo\n' "$MARK" > "$d/c.sh"
expect "an END without its BEGIN is red" 1 "c.sh:2"

tree none; rm "$d/a.sh" "$d/b.md"
expect "a tree with no marker is red" 1 "no marker"

tree plans; block "$d/docs/plans/old.md" demo "VALUE=old"
expect "a copy in docs/plans/ is not read" 0 "1 name(s) checked"

tree ignored; printf 'wt/\n' > "$d/.gitignore"; block "$d/wt/a.sh" demo "VALUE=old"
expect "an ignored copy is not read" 0 "1 name(s) checked"

echo "[lockstep-selftest] $PASS passed, $FAIL failed"
exit $FAIL
