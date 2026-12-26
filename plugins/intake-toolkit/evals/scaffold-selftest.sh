#!/usr/bin/env bash
# Selftest for the scaffold.sh of each eval. It builds its own git repo, because a shipped suite
# also runs from an install cache with no git repository above it.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

REPO="$TMP/repo"
for f in README.md .claude/settings.json plugins/intake-toolkit/skills/SKILL.md \
  plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/.claude/keep.md; do
  mkdir -p "$REPO/$(dirname "$f")"
  echo "$f" > "$REPO/$f"
done
g() { git -C "$REPO" -c user.email=selftest@local -c user.name=selftest "$@"; }
g init -q
g add -A
g commit -q -m snapshot
REF="$(g rev-parse HEAD)"
echo later > "$REPO/later.txt"
g add -A
g commit -q -m later
mkdir "$TMP/plain"

scaffold() { # scaffold <eval> <workspace> <repo> <ref>
  mkdir -p "$2"
  (cd "$2" && SNAPSHOT_REPO="$3" SNAPSHOT_REF="$4" bash "$HERE/$1/scaffold.sh") >/dev/null 2>"$TMP/err"
}

check() { # check <eval> <kind> <workspace path> [fixture]
  local ws="$TMP/$1" label="$1: $2 $3${4:+ $4}" good=1
  case "$2" in
    same)  [ -s "$HERE/$1/$4" ] && cmp -s "$ws/$3" "$HERE/$1/$4" || good=0 ;;
    has)   [ -f "$ws/$3" ] || good=0 ;;
    lacks) [ ! -e "$ws/$3" ] || good=0 ;;
    *) good=0 ;;
  esac
  if [ "$good" -eq 1 ]; then ok "$label"; else bad "$label"; fi
}

eval=decision-questions-eval
RC=0; scaffold "$eval" "$TMP/$eval" "$REPO" "$REF" || RC=$?
if [ "$RC" -eq 0 ]; then ok "$eval: exits 0 on a repo that holds the commit"
else bad "$eval: exit $RC on a repo that holds the commit: $(cat "$TMP/err")"; fi
check "$eval" has README.md
check "$eval" lacks later.txt
check "$eval" lacks .git
check "$eval" lacks .claude

# A shallow clone does not hold the commit.
for src in "a missing commit|$REPO|0123456789abcdef0123456789abcdef01234567" "a non-repo|$TMP/plain|$REF"; do
  IFS='|' read -r what repo ref <<<"$src"
  WS="$TMP/$eval ${what##* }"
  RC=0; scaffold "$eval" "$WS" "$repo" "$ref" || RC=$?
  if [ "$RC" -ne 0 ] && [ "$(grep -c . "$TMP/err")" -eq 1 ] && grep -q '^scaffold: ' "$TMP/err" \
    && [ -z "$(ls -A "$WS")" ]; then
    ok "$eval: $what exits non-zero with one stderr line and writes nothing"
  else
    bad "$eval: $what: exit $RC, stderr '$(cat "$TMP/err")', workspace '$(ls -A "$WS")'"
  fi
done

while read -r eval kind path arg; do
  check "$eval" "$kind" "$path" "$arg"
done <<'EOF'
decision-questions-eval same TICKET.md fixture/TICKET.md
decision-questions-eval has plugins/dev-pipeline/skills/run/run.sh
decision-questions-eval has plugins/dev-pipeline/.claude/keep.md
decision-questions-eval lacks plugins/intake-toolkit
EOF

echo ""
if [ "$FAILS" -eq 0 ]; then echo "scaffold-selftest: ALL PASS"; else
  echo "scaffold-selftest: $FAILS FAILURE(S)"; exit 1; fi
