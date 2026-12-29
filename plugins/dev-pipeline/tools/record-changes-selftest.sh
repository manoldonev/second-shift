#!/usr/bin/env bash
# record-changes-selftest.sh — behavioral selftest for tools/record-changes.sh: two small records per case,
# the one at the first commit and the one at the head.
#
# Operator-safe: files only, no network, no git. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/record-changes.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/record-changes-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

record() { # record <file> <rows> [<bullets>]
  printf '# Record\n\n## Summary\n\n- D-1: Operator: "a line outside the ledger"\n\n## Decision Ledger\n\n| ID | Decision | Resolution | Provenance | Kind |\n| --- | --- | --- | --- | --- |\n%s\n\nOptions weighed:\n\n%s\n\n## Open Regions\n\nNo open regions.\n' "$2" "${3:-}" > "$1"
}
run() { OUT="$(bash "$TOOL" "$@" 2>"$T/err")"; RC=$?; ERR="$(cat "$T/err")"; }
reds() { grep -c '^record-changes: RED: ' <<< "$OUT"; }
# judge <want: pass or red> <title> <first rows> <head rows> [<first bullets> <head bullets>]
judge() {
  record "$T/first.md" "$3" "${5:-}"; record "$T/head.md" "$4" "${6:-}"
  run "$T/first.md" "$T/head.md"
  if [ "$1" = pass ]; then
    [ "$RC" -eq 0 ] && [ "$(reds)" -eq 0 ] && ok "$2" || bad "$2: rc=$RC out=$OUT err=$ERR"
  else
    [ "$RC" -eq 1 ] && [ "$(reds)" -eq 1 ] && grep -q '^record-changes: RED: D-1 ' <<< "$OUT" && ok "$2" || bad "$2: rc=$RC out=$OUT err=$ERR"
  fi
}

echo "== record-changes.sh =="

OLD='| D-1 | cache key | The user id. | user-delegated | intent |'
delegated() { printf '| D-1 | cache key | %s | user-delegated | intent |' "$1"; }
NONE='| D-9 | another row | x | user-delegated | intent |'

echo "-- a row that does not credit the operator"
judge red  "a changed row with no reason" "$OLD" "$(delegated 'The tenant id.')"
judge red  "an added row with no reason" "$NONE" "$NONE"$'\n'"$OLD"
judge pass "a changed row with a reason" "$OLD" "$(delegated 'The tenant id. Changed in build: the user id collides.')"
judge pass "an added row with a reason" "$NONE" "$NONE"$'\n'"$(delegated 'The tenant id. Added in build: no row covered it.')"
judge pass "a reason in other words" "$OLD" "$(delegated 'The tenant id. Changed after the second review: the user id collides.')"
judge pass "a reason at the start of the cell" "$OLD" "$(delegated 'Changed in build: the user id collides.')"
# shellcheck disable=SC2016  # markdown backticks
judge pass "a reason after a sentence that ends in a code span" "$OLD" "$(delegated 'Departs from the scope: `the user id.` Changed in build: it collides.')"
judge pass "a reason that holds an escaped pipe" "$OLD" "$(delegated 'The tenant id \| the user id. Changed in build: a \| b collides.')"
judge red  "the label with no reason after it" "$OLD" "$(delegated 'The tenant id. Changed in build: .')"
judge red  "the label inside another sentence" "$OLD" "$(delegated 'The tenant id, see Changed in build: it collides.')"
judge red  "a period before the colon" "$OLD" "$(delegated 'Changed the key. Reason: it collides.')"
judge red  "only the sentence of the first commit" "$(delegated 'The user id. Changed in build: it collides.')" "$(delegated 'The tenant id. Changed in build:  it collides')"
judge pass "a second reason beside the first" "$(delegated 'The user id. Changed in build: it collides.')" "$(delegated 'The tenant id. Changed in build: it collides. Changed in build: the tenant id is shorter.')"
judge red  "a relabeled provenance with no reason" "| D-1 | cache key | The user id. | user-answered | intent |" "$OLD"
judge red  "a deferred row with no reason" "$OLD" "| D-1 | cache key | Later. | deferred | open |"

echo "-- a row that credits the operator"
answered() { printf '| D-1 | cache key | %s | user-answered | intent |' "$1"; }
WAS="$(answered 'The user id.')"
judge red  "a changed answer with no pointer" "$WAS" "$(answered 'The tenant id.')"
judge red  "a reason alone is no pointer" "$WAS" "$(answered 'The tenant id. Changed in build: it collides.')"
judge red  "an agent's row relabeled as the operator's" "$OLD" "$(answered 'The user id.')"
judge red  "an added answer with no pointer" "$NONE" "$NONE"$'\n'"$WAS"
judge pass "a quote in the bullet" "$WAS" "$(answered 'The tenant id.')" '' '- D-1: (a) x; (b) y. Operator: "1 yes"'
judge pass "a quote in the Resolution" "$WAS" "$(answered 'The tenant id. Operator: "take the tenant"')"
judge pass "a curly quote" "$WAS" "$(answered 'The tenant id. Operator: “take the tenant”')"
judge pass "a quote in another script" "$WAS" "$(answered 'The tenant id. Operator: "да"')"
judge pass "a link" "$WAS" "$(answered 'The tenant id, as https://github.com/o/r/issues/1#issuecomment-2 says.')"
judge red  "a quote with no word" "$WAS" "$(answered 'The tenant id. Operator: "…"')"
judge red  "a link with no address" "$WAS" "$(answered 'The tenant id, as https:// says.')"
judge red  "an http link" "$WAS" "$(answered 'The tenant id, as http://x.test/a says.')"
judge red  "the old quote, wrapped another way" "$(answered 'The user id. Operator: "keep it short"')" "$(answered 'The tenant id. Operator: “keep  it short”')"
judge red  "the old quote, moved from the bullet to the Resolution" "$WAS" "$(answered 'The tenant id. Operator: "keep it"')" '- D-1: (a) x; (b) y. Operator: "keep it"'
judge red  "the old link with a period after it" "$(answered 'The user id, https://x.test/a')" "$(answered 'The tenant id, https://x.test/a.')"
judge pass "a new quote beside the old one" "$(answered 'The user id. Operator: "keep it"')" "$(answered 'The tenant id. Operator: "keep it" Operator: "no, the tenant"')"
judge red  "a quote in the bullet of another row" "$WAS" "$(answered 'The tenant id.')" '' '- D-9: (a) x; (b) y. Operator: "1 yes"'
judge red  "a quote in a second bullet of the row" "$WAS" "$(answered 'The tenant id.')" '' $'- D-1: (a) x; (b) y.\n- D-1: Operator: "1 yes"'

echo "-- rows that owe nothing"
judge pass "an unchanged answer with no pointer" "$WAS" "$WAS"
judge pass "a row that only got other spacing" "$WAS" '| D-1   | cache  key |  The user id.   | user-answered   | intent |'
judge pass "a changed bullet alone" "$WAS" "$WAS" '- D-1: (a) x; (b) y.' '- D-1: (a) x; (b) z.'
judge pass "a ticket-sourced row, which the lint judges" "$WAS" '| D-1 | cache key | The tenant id. | ticket-sourced | intent |'
judge pass "an indented row is not a row" "$WAS" "$WAS"$'\n    | D-2 | quoted | x | user-delegated | intent |'
judge pass "the first copy of an id counts" "$WAS" "$WAS"$'\n'"$OLD"

echo "-- a deleted row, and more than one refusal"
judge red "a deleted row" "$OLD"$'\n'"$NONE" "$NONE"
record "$T/first.md" "$OLD"$'\n| D-2 | b | x | user-answered | intent |\n| D-3 | c | x | user-delegated | intent |\n| D-4 | d | x | user-delegated | intent |'
record "$T/head.md" "$(delegated 'New.')"$'\n| D-2 | b | y | user-answered | intent |\n| D-4 | d | y. Changed in build: z. | user-delegated | intent |'
run "$T/first.md" "$T/head.md"
[ "$RC" -eq 1 ] && [ "$(sed -n 's/^record-changes: RED: \(D-[0-9]*\) .*/\1/p' <<< "$OUT" | tr '\n' ' ')" = "D-1 D-2 D-3 " ] \
  && ok "each refused row gets its own line, and the row with a reason gets none" || bad "refused rows: rc=$RC out=$OUT"
[ "$(tail -n 1 <<< "$OUT")" = "record-changes: RED — 3 row(s) refused, 3 row(s) changed or added since the first commit" ] \
  && ok "the red summary line is readable and counts the refused and the changed rows" || bad "red summary: out=$OUT"
run --answers-only "$T/first.md" "$T/head.md"
[ "$RC" -eq 1 ] && [ "$(sed -n 's/^record-changes: RED: \(D-[0-9]*\) .*/\1/p' <<< "$OUT" | tr '\n' ' ')" = "D-2 " ] \
  && ok "--answers-only refuses only the answer with no pointer" || bad "--answers-only: rc=$RC out=$OUT"
record "$T/head.md" "$(delegated 'New.')"$'\n| D-2 | b | x | user-answered | intent |'
run --answers-only "$T/first.md" "$T/head.md"
[ "$RC" -eq 0 ] && ok "--answers-only passes a missing reason and a deleted row" || bad "--answers-only pass: rc=$RC out=$OUT"

echo "-- --operator-rows"
row() { printf '| %s | a | %s | %s | %s |\n' "$@"; }
record "$T/rows-first.md" "$(row D-1 x user-answered intent; row D-2 x ticket-sourced intent; row D-3 x user-delegated intent; row D-4 x user-answered fact
  row D-5 x user-answered intent; row D-6 'x Operator: "old words"' user-answered intent; row D-7 x user-delegated intent; row D-8 x ticket-sourced intent)"
record "$T/rows-head.md" "$(row D-1 x user-answered intent; row D-2 x ticket-sourced intent; row D-3 x user-delegated intent; row D-4 x user-answered fact
  row D-5 'y https://x.test/a' user-answered intent; row D-6 'y Operator: "old words"' user-answered intent; row D-7 'y Operator: "yes, open it"' user-answered intent
  row D-8 'y Operator: "yes"' ticket-sourced intent; row D-9 y user-answered intent; row D-10 y user-answered intent)" '- D-10: (a) x; (b) y. Operator: "1 yes"'
run --operator-rows "$T/rows-first.md" "$T/rows-head.md"
[ "$RC" -eq 0 ] && [ "$(tr '\n' ' ' <<< "$OUT")" = "D-1 D-2 D-7 D-10 " ] \
  && ok "--operator-rows prints an unchanged answer or ticket row, and a later answer with new words; a fact, a delegated row, a link and old words are left out" \
  || bad "--operator-rows: rc=$RC out=$OUT err=$ERR"

echo "-- the contract"
record "$T/head.md" "$(delegated 'New. Changed in build: z.')"$'\n| D-2 | b | x | user-answered | intent |\n| D-3 | c | x | user-delegated | intent |\n| D-4 | d | y. Changed in build: z. | user-delegated | intent |'
OUT="$(bash "$TOOL" <(cat "$T/first.md") <(cat "$T/head.md") 2>&1)"; RC=$?
[ "$RC" -eq 0 ] && [ "$OUT" = "record-changes: pass, 2 row(s) changed or added since the first commit" ] \
  && ok "two process substitutions pass, and the summary counts the changed rows" || bad "process substitution: rc=$RC out=$OUT"
refused() { # refused <title> <args...>: no verdict, exit 2
  local t="$1"; shift; run "$@"
  [ "$RC" -eq 2 ] && [ -z "$OUT" ] && [ -n "$ERR" ] && ok "$t is exit 2" || bad "$t: rc=$RC out=$OUT err=$ERR"
}
: > "$T/empty.md"
refused "a missing file" "$T/first.md" "$T/none.md"
refused "a directory" "$T/first.md" "$T"
refused "an empty record at the head" "$T/first.md" "$T/empty.md"
refused "an empty record at the first commit" "$T/empty.md" "$T/head.md"
refused "one file" "$T/first.md"
refused "an unknown option" --answers "$T/first.md" "$T/head.md"
refused "an unknown option in place of a file" --answers "$T/head.md"

echo "[self-test] $PASS passed, $FAIL failed"
exit "$FAIL"
