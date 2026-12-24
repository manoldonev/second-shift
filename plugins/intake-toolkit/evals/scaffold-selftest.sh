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
IT=plugins/intake-toolkit
for f in README.md .claude/settings.json docs/plans/old-decisions.md docs/guide/keep.md \
  $IT/skills/SKILL.md $IT/skills/intake/receipt.md $IT/skills/plan-interview/tools/ledger-lint.sh \
  $IT/agents/implementability-probe.md $IT/agents/other.md \
  $IT/evals/some-eval/fixtures/planted-defects.md $IT/evals/discovery-recall-eval/case.yaml \
  plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/.claude/keep.md plugins/other/evals/keep.md; do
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

check() { # check <eval> <kind> <workspace path> [fixture or count]
  local ws="$TMP/$1" label="$1: $2 $3${4:+ $4}" good=1
  case "$2" in
    same)  [ -s "$HERE/$1/$4" ] && cmp -s "$ws/$3" "$HERE/$1/$4" || good=0 ;;
    has)   [ -f "$ws/$3" ] || good=0 ;;
    lacks) [ ! -e "$ws/$3" ] || good=0 ;;
    files) [ "$(find "$ws/$3" -type f | wc -l | tr -d ' ')" = "$4" ] || good=0 ;;
    lacks-name) [ -z "$(find "$ws" -name "$3")" ] || good=0 ;;
    *) good=0 ;;
  esac
  if [ "$good" -eq 1 ]; then ok "$label"; else bad "$label"; fi
}

for eval in decision-questions-eval discovery-recall-eval implementability-probe-eval receipt-provenance-eval; do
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
done

while read -r eval kind path arg; do
  check "$eval" "$kind" "$path" "$arg"
done <<'EOF'
decision-questions-eval same TICKET.md fixture/TICKET.md
decision-questions-eval has plugins/dev-pipeline/skills/run/run.sh
decision-questions-eval has plugins/dev-pipeline/.claude/keep.md
decision-questions-eval lacks plugins/intake-toolkit
discovery-recall-eval same TICKET.md fixture/TICKET.md
discovery-recall-eval has plugins/dev-pipeline/skills/run/run.sh
discovery-recall-eval has plugins/dev-pipeline/.claude/keep.md
discovery-recall-eval lacks plugins/intake-toolkit
receipt-provenance-eval same INTERVIEW.md fixture/INTERVIEW.md
receipt-provenance-eval same TICKET.md ../decision-questions-eval/fixture/TICKET.md
receipt-provenance-eval has plugins/dev-pipeline/skills/run/run.sh
receipt-provenance-eval lacks plugins/intake-toolkit
implementability-probe-eval same docs/plans/ledger-lint-json-ticket.md fixtures/underspecified-spec.md
implementability-probe-eval same docs/plans/ledger-lint-json-decisions.md fixtures/planted-record.md
implementability-probe-eval same docs/plans/ledger-lint-json-interview-notes.md fixtures/interview-notes.md
implementability-probe-eval files docs/plans 3
implementability-probe-eval lacks-name planted-defects.md
implementability-probe-eval lacks-name seeded-gaps.md
implementability-probe-eval has plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh
implementability-probe-eval lacks plugins/intake-toolkit/evals
implementability-probe-eval lacks plugins/intake-toolkit/skills/intake
implementability-probe-eval lacks plugins/intake-toolkit/agents/implementability-probe.md
implementability-probe-eval has plugins/intake-toolkit/agents/other.md
implementability-probe-eval has plugins/other/evals/keep.md
implementability-probe-eval has docs/guide/keep.md
EOF

echo ""
if [ "$FAILS" -eq 0 ]; then echo "scaffold-selftest: ALL PASS"; else
  echo "scaffold-selftest: $FAILS FAILURE(S)"; exit 1; fi
