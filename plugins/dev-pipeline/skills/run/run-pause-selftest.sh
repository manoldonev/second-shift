#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-pause-selftest.sh — run.sh scenario slice: a pause-and-ask region is the requester's to decide. The build stops on it,
# and the run ends there for a human.
# A check that no build can pass ends the run too, once the scheduler has seen it red.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-pause-selftest] the build stops on a pause-and-ask region"

park_d2() { # the fixture receipt with D-2 parked under a pause-and-ask OR-1, beside a reversible OR-2
  local r="$d/main/.claude/pipeline-state/42-ledger.md"
  awk '{ print }
    /^\| D-1 \|/ { print "| D-2 | backfill order | parked under OR-1 | deferred | open |" }' "$r" \
    | awk '/^No open regions/ { print "| ID | Region | Disposition |"; print "| --- | --- | --- |"; print "| OR-1 | Ordering of the backfill | pause-and-ask |"; print "| OR-2 | Retention window | reversible-default-and-flag |"; print ""; print "OR-2 default: 90 days, chosen by the operator; one config line to reverse."; next } { print }' > "$r.tmp" && mv "$r.tmp" "$r"
}
fixture pa; park_d2; printf 'build-pause\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect build-paused "[pause] the build stopped on the region"
[ "$RC" -eq 1 ] && [ "$(cat "$FAKE_GH/calls")" -eq 1 ] && ok "[pause] exit 1, and no review is spawned" || bad "[pause] rc=$RC calls=$(cat "$FAKE_GH/calls")"
grep -qF "terminal: build-paused — the build stopped on OR-1 — Ordering of the backfill." <<<"$OUT" && grep -qF "The build's question: Oldest first, or newest first? —" <<<"$OUT" && ! grep -qF 'OR-2' <<<"$OUT" \
  && ok "[pause] the detail names the region and carries the build's question" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
grep -qF "write the answer into the deferred row that cites OR-1 in docs/plans/main-42-decisions.md on second-shift/42. When no deferred row cites OR-1, add a new five-cell row that cites it and carries the answer. In both cases, set the row's provenance to user-answered and its Kind cell to intent, and write its '- D-n:' bullet under 'Options weighed:'. The bullet names two lettered options, as '(a) …; (b) …', or it starts with 'fact question — <answer>'. When the answer departs" <<<"$OUT" \
  && ok "[pause] the detail sends the answer to the deferred row or to a new row, with the Kind cell and the bullet the record lint asks for" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
grep -qF "'fact question — <answer>'. When the answer departs from the ticket text, also rewrite that text in the ticket body in place: keep its id and its position, and change nothing else. When that text is a comment's, never edit the comment: add one sentence at the end of the body that names the comment's author and states the chosen behavior. Then push, and --resume." <<<"$OUT" \
  && ok "[pause] the detail tells the operator to amend the ticket when the answer departs from it, a comment's text by a body sentence" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
grep -q 'Operator: "[^"]*".* https:// link .* lets an outsider do something.* link alone does not count' <<<"$OUT" \
  && ok "[pause] the detail takes the words or a link, and says that a link alone does not count for an answer that lets an outsider do something" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
grep -qF 'build-paused — the build stopped on OR-1' "$FAKE_GH/issue-comments" 2>/dev/null && ok "[pause] the closing comment on the ticket names the region" || bad "[pause] closing comment: $(tail -n 2 "$FAKE_GH/issue-comments" 2>/dev/null)"
[ -d "$d/wt" ] && grep -qx half "$(find "$d/wt" -name work.txt | head -n 1)" && ok "[pause] the worktree and its uncommitted work are left in place" || bad "[pause] worktree: $(ls "$d/wt" 2>/dev/null)"
regions_kept() { # regions_kept <build prompt>: it says to name the open regions in the PR body and to take out an answered one
  grep -F "Name there each region above whose question is open at the head" "$1" 2>/dev/null | grep -qF "Remove the line of a region whose question is answered"
}
fixture pa2; park_d2; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[pause] a build that never needed the parked decision goes on to an approve"
regions_kept "$FAKE_GH/prompt-1.txt" && regions_kept "$FAKE_GH/prompt-3.txt" && grep -q 'keep every other line of it.*except the line of a pause-and-ask region' "$FAKE_GH/prompt-3.txt" \
  && ok "[pause] the first and the later build keep the open regions in the PR body, and the later one may take out the line of an answered region" || bad "[pause] later prompt: $(grep -n 'Before you merge' "$FAKE_GH/prompt-3.txt" 2>/dev/null | cut -c1-200)"
fixture pa16; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[pause] a record with no pause-and-ask region, two rounds"
! grep -qE 'Name there each region above|except the line of a pause-and-ask region' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-3.txt" \
  && ok "[pause] ...and neither build prompt speaks of the regions in the PR body" || bad "[pause] a prompt with no region names them: $(grep -lE 'Name there each region above|except the line of a pause-and-ask region' "$FAKE_GH"/prompt-*.txt | tr '\n' ' ')"
fixture pa3; park_d2; printf 'build-pause\n' > "$FAKE_CLAUDE_PLAN"; FAKE_PAUSE=OR-2 run_case "$d"; expect build-paused "[pause] a pause that names a region the record does not mark pause-and-ask still stops"
grep -qF "names no pause-and-ask region of the record ('paused: OR-2')" <<<"$OUT" && ok "[pause] ...and the detail says so" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
fixture pa5; park_d2; printf 'build-pause\n' > "$FAKE_CLAUDE_PLAN"; FAKE_PAUSE_RAW=$'I could not decide OR-1\nso I stopped\n' run_case "$d"; expect build-paused "[pause] a pause file with no 'paused:' first line still stops"
grep -qF "names no pause-and-ask region of the record ('I could not decide OR-1'). What it wrote: so I stopped —" <<<"$OUT" && [ "$RC" -eq 1 ] && ok "[pause] ...and the detail quotes its first line instead of naming a region" || bad "[pause] rc=$RC detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
fixture pa6; park_d2; printf 'build-pause\n' > "$FAKE_CLAUDE_PLAN"; FAKE_PAUSE_RAW='' run_case "$d"; expect build-paused "[pause] an empty pause file still stops"
grep -qF "names no pause-and-ask region of the record (''). What it wrote: (nothing) —" <<<"$OUT" && [ "$RC" -eq 1 ] && ok "[pause] ...and the detail says nothing was written" || bad "[pause] rc=$RC detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
fixture pa7; park_d2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/awkdead"
cat > "$T/awkdead/awk" <<EOF
#!/usr/bin/env bash
case " \$* " in *'"pause-and-ask"'*) exit 2 ;; esac; exec "$(command -v awk)" "\$@"
EOF
chmod +x "$T/awkdead/awk"; OUT="$( cd "$d/main" && PATH="$T/awkdead:$PATH" bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect env-worktree "[pause] regions that cannot be read refuse the build"; [ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && ok "[pause] ...exit 2, and no session is spawned" || bad "[pause] rc=$RC calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"

fixture pa15; park_d2; printf 'build-pause\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_PAUSE_RAW=$'paused: partial\n- the export\n' run_case "$d"; expect build-paused "[pause] a pause file on a part left for later stops like any unknown first line"
grep -qF "names no pause-and-ask region of the record ('paused: partial'). What it wrote: - the export —" <<<"$OUT" && [ "$RC" -eq 1 ] && [ "$(cat "$FAKE_GH/calls")" -eq 1 ] \
  && ok "[pause] ...exit 1, no review, and the detail quotes its first line" || bad "[pause] rc=$RC calls=$(cat "$FAKE_GH/calls") detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
grep -qF "'paused: OR-n'" "$FAKE_GH/prompt-1.txt" && ! grep -qE 'paused: partial|left for later' "$FAKE_GH/prompt-1.txt" \
  && ok "[pause] ...and the build prompt asks for no stop on such a part" || bad "[pause] build prompt: $(grep -E 'paused: partial|left for later' "$FAKE_GH/prompt-1.txt" 2>/dev/null | head -n 1)"

# The build names a check that no build can pass. The scheduler's own checks pass confirms the red, or the run goes on.
# The claim is longer than the 400 characters that a region's question is cut to, because it must reach the operator whole.
LONG_PART="$(printf 'x%.0s' $(seq 1 420))"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"test ! -f src/a.ts"}}}' fixture pa12 $'- true\n- test ! -f src/a.spec.ts'
printf 'build-pause-check\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
FAKE_CLAIM=$'- test ! -f src/a.ts\n- test ! -f src/a.spec.ts\n\nThe ticket keeps both files '"$LONG_PART"$'\nand the body says so in its first line.\n' run_case "$d"; expect build-paused "[pause] the build named each red check, one configured and one of the record"
[ "$RC" -eq 1 ] && [ "$(cat "$FAKE_GH/calls")" -eq 1 ] && ok "[pause] ...exit 1, no new build and no review" || bad "[pause] rc=$RC calls=$(cat "$FAKE_GH/calls")"
claim_told() { grep -F 'build-paused' "$1" 2>/dev/null | grep -F -- '- test ! -f src/a.ts - test ! -f src/a.spec.ts' | grep -qF 'and the body says so in its first line.'; }
[ "$CASE_ON" -eq 0 ] || printf '%s\n' "$OUT" > "$d/out"
claim_told "$d/out" && ok "[pause] ...the detail names both sides, not cut" || bad "[pause] detail: $(grep 'terminal: ' <<<"$OUT" | head -n 1)"
claim_told "$FAKE_GH/issue-comments" && ok "[pause] ...and so does the closing comment on the ticket" || bad "[pause] closing comment: $(tail -n 2 "$FAKE_GH/issue-comments" 2>/dev/null)"
claim_told "$FAKE_GH/pr-body.md" && ok "[pause] ...and the run block on the PR" || bad "[pause] run block: $(grep -F 'build-paused' "$FAKE_GH/pr-body.md" 2>/dev/null)"
fixture pa13; printf 'build-pause-check\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_CLAIM=$'- true\n\nIt is hard to pass.\n' run_case "$d"; expect approved "[pause] a named check that is green does not end the run"
[ "$(cat "$FAKE_GH/calls")" = 2 ] && grep -qF 'every check is green' <<<"$OUT" && ok "[pause] ...the review follows, and the log says that the check is green" || bad "[pause] calls=$(cat "$FAKE_GH/calls")"
# Build 1 leaves one red check unnamed. Build 2 turns that one green and a named one red, and it writes no file: the file of
# build 1 names each check that is red then, so it would end the run if it still counted.
fixture pa14 $'- false\n- test -f src/a.spec.ts\n- test ! -f src/a.spec.ts'; printf 'build-pause-check\nbuild-delete-test\n' > "$FAKE_CLAUDE_PLAN"
FAKE_CLAIM=$'- false\n- test -f src/a.spec.ts\n\nThe ticket asks for it.\n' RUN_CHECKS_RED_MAX=2 run_case "$d"; expect checks-red-spent "[pause] a red check that the build did not name is a red attempt, and an old file does not count for the next build"
[ "$(cat "$FAKE_GH/calls")" = 2 ] && grep -qx 'RED: test ! -f src/a.spec.ts' "$FAKE_GH/prompt-2.txt" && ok "[pause] ...the new build gets the red log" || bad "[pause] calls=$(cat "$FAKE_GH/calls")"

# Under github, writes: false withholds only the Atlassian write tools, so a handoff build still amends the ticket with gh.
# Under jira, writes: false withholds every ticket write, and the edit becomes a request in the PR body.
FIXTURE_CONFIG='{"tracker":{"type":"github","writes":false,"branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"}}' fixture pa8; park_d2
printf 'ready-for-dev\n' > "$FAKE_GH/labels"; run_case "$d" --handoff; expect build-handoff "[pause] a github handoff with writes false"
hp="$(sed -n 's/^prompt: //p' <<<"$OUT")"
[ "$CASE_ON" -eq 0 ] || { [ -n "$hp" ] && grep -qF "write it with 'gh issue edit 42 --body-file" "$hp" && ! grep -qF 'make no ticket write' "$hp" \
  && grep -qF "When that text is a comment's, never edit the comment: add one sentence at the end of the body that names the comment's author" "$hp" \
  && ok "[pause] ...its pause answer still amends the ticket with gh issue edit, a comment's text by a body sentence" || bad "[pause] github handoff: $(grep -F 'departs from the ticket text' "$hp" 2>/dev/null | tail -n 1)"; }
[ "$CASE_ON" -eq 0 ] || { [ -n "$hp" ] && regions_kept "$hp" \
  && ok "[pause] ...and it keeps the open regions in the PR body" || bad "[pause] github handoff: $(grep -n 'Before you merge' "$hp" 2>/dev/null | cut -c1-200)"; }
[ "$CASE_ON" -eq 0 ] || { [ -n "$hp" ] && [ -s "$hp" ] && ! grep -qE 'left for later|leave a part for later' "$hp" \
  && ok "[pause] ...and it asks for no stop on a part left for later" || bad "[pause] github handoff: $(grep -E 'left for later|leave a part for later' "$hp" 2>/dev/null | head -n 1)"; }
[ "$CASE_ON" -eq 0 ] || { [ -n "$hp" ] && grep -qF "Then tell the operator each such check" "$hp" && ! grep -qF 'paused: check' "$hp" \
  && ok "[pause] ...and its stop on a check that no build can pass tells the operator, and names no pause file" || bad "[pause] github handoff: $(grep -F 'no build can make green' "$hp" 2>/dev/null | tail -n 1)"; }
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture pa9; park_d2
mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
[ "$CASE_ON" -eq 0 ] || { OUT="$( cd "$d/main" && bash "$RUN" GH-42 --handoff 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"; }
expect build-handoff "[pause] a jira handoff with writes false"
hp="$(sed -n 's/^prompt: //p' <<<"$OUT")"
[ "$CASE_ON" -eq 0 ] || { [ -n "$hp" ] && grep -qF "make no ticket write: tracker.writes is false. Add the ticket edit as a request to the PR body's '## Before you merge' section." "$hp" \
  && ! grep -qF 'gh issue edit' "$hp" && ! grep -qF "rewrite that text in the ticket's description" "$hp" \
  && ok "[pause] ...its pause answer makes no ticket write and asks for the edit in the PR body" || bad "[pause] jira handoff: $(grep -F 'departs from the ticket text' "$hp" 2>/dev/null | tail -n 1)"; }

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
