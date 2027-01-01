#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the backticks are verdict text
# run-outsider-selftest.sh — run.sh scenario slice: a PR whose diff shows that it can change what an outsider can do gets
# a third blind session. Its blocker stands first in the posted verdict and raises the risk level; a session that fails
# twice ends the run with nothing posted; a line about an old leak is posted on a private repo only. The fakes, the
# fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-outsider-selftest] the outsider session of a flagged PR"

flagged() { # flagged <case> <lane plan> [<outsider plan>]: a fixture whose first build adds a route
  fixture "$1"; printf '%b' "$2" > "$FAKE_CLAUDE_PLAN"; export FAKE_OUTSIDER_PLAN="$d/outsider-plan"; printf '%b' "${3:-}" > "$FAKE_OUTSIDER_PLAN"
  mkdir -p "$FAKE_GH/tree-1/src"; printf '@Controller("open")\n  @Get("members") list() {}\n' > "$FAKE_GH/tree-1/src/open.controller.ts"
}
count() { cat "$FAKE_GH/$1" 2>/dev/null || echo 0; }
verdict_n() { awk -v n="$1" 'BEGIN { k = 1 } $0 == "<!-- end of comment -->" { k++; next } k == n' "$FAKE_GH/pr-comment-bodies" 2>/dev/null; }   # the n-th posted comment
body() { # body <notes lines>: an approve with these lines in ## Notes
  printf 'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.\n\n## Notes\n\n%s' "$1"
}

# (o1) the review approves and never mentions the hole; the next round has none
flagged o1 'build-pr\nreview-approve-risk-low\nbuild-push-only\nreview-approve-risk-low\n' 'outsider-blocker\noutsider-none\n'
run_case "$d"; expect approved "(o1) an approve that omits the outsider blocker, then an approve on a head with none"
v="$(verdict_n 1)"
[ "$(head -n 1 <<<"$v")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [outsider B1] src/open.controller.ts:2 — any caller gets the member list' <<<"$v" \
  && grep -qF '[outsider B1]' "$FAKE_GH/prompt-3.txt" \
  && ok "(o1) the posted verdict is a needs-work that lists it, and the next build reads it" || bad "(o1) first verdict: $(tr '\n' '|' <<<"$v")"
risk="$(grep 'context=second-shift/risk' "$FAKE_GH/statuses" 2>/dev/null)"
grep -q 'description=critical — review: any caller gets the member list$' <<<"$(sed -n 1p <<<"$risk")" && grep -q 'description=low — ' <<<"$(sed -n 2p <<<"$risk")" \
  && [ "$(cat "$FAKE_GH/pr-labels" 2>/dev/null)" = risk:critical ] \
  && ok "(o1) the level comes from the joined verdict, and the later low review leaves the critical label" || bad "(o1) risk: $risk labels: $(tr '\n' ' ' < "$FAKE_GH/pr-labels" 2>/dev/null)"
[ "$(count outsider-calls)" = 2 ] && [ "$(count pass1-calls)" = 2 ] && [ "$(count plain-calls)" = 2 ] && [ "$(head -n 1 "$FAKE_GH/outsider-names")" = '42-outsider-1-1 outsider-1.1' ] \
  && grep -q '^+@Controller("open")$' "$FAKE_GH/outsider-prompt-1.txt" && grep -q 'Do the thing in src/a.ts' "$FAKE_GH/outsider-prompt-1.txt" \
  && ! grep -qE '^\./(\.git|docs/plans)(/|$)' "$FAKE_GH/outsider-tree-1.txt" && ! grep -q '{diff}\|{ticket}\|decisions\.md' "$FAKE_GH/outsider-prompt-1.txt" \
  && ok "(o1) one outsider session in each round, blind to the record, with the ticket and the diff" || bad "(o1) outsider=$(count outsider-calls) names=$(tr '\n' '|' < "$FAKE_GH/outsider-names")"
oa="$FAKE_GH/outsider-args-1.txt"
[ "$(flag_of "$oa" --tools)" = 'Read,Grep,Glob' ] && [ "$(flag_of "$oa" --allowedTools)" = 'Read,Grep,Glob' ] \
  && ok "(o1) the outsider session has and is allowed Read, Grep and Glob only" || bad "(o1) tools=$(flag_of "$oa" --tools) allow=$(flag_of "$oa" --allowedTools)"
sed -n '/^<outsider>$/,/^<\/outsider>$/p' "$FAKE_GH/prompt-2.txt" | grep -q '^- src/open.controller.ts:2, the route — anyone$' \
  && ok "(o1) the review session reads the findings and the answers" || bad "(o1) the review prompt has no outsider draft"
grep -q '^cost_usd: 5.75$' "$FAKE_GH/issue-comments" && ok "(o1) the run's cost counts the outsider sessions" || bad "(o1) $(grep -o 'cost_usd: [0-9.]*' "$FAKE_GH/issue-comments")"

# (o2) no sign in the diff: the sessions of a round are pass 1, the plain review and the review
flagged o2 'build-pr\nreview-body\n'; rm -r "$FAKE_GH/tree-1"
FAKE_REVIEW_BODY="$(body '- risk: normal — one file' | sed -e 's/^verdict: approve/verdict: needs-work/' -e 's/^Mergeable as it is\./Not mergeable yet./' -e 's/^None\.$/- [blocker] B1 src\/a.ts:1 — a missing test\n- [blocker] B2 [outsider] src\/a.ts:9 — any caller gets the list/')" \
  run_case "$d" --max-rounds 1; expect rounds-spent "(o2) a PR that is not flagged, with a hole that the review found itself"
[ "$(count outsider-calls)" = 0 ] && ! grep -q '^<outsider>$' "$FAKE_GH/prompt-2.txt" && [ "$(count visibility-reads)" = 0 ] \
  && ok "(o2) no outsider session starts" || bad "(o2) outsider=$(count outsider-calls)"
[ "$(verdict_n 1 | grep -m 1 '^- \[')" = '- [blocker] B2 [outsider] src/a.ts:9 — any caller gets the list' ] && [ "$(cat "$FAKE_GH/pr-labels" 2>/dev/null)" = risk:critical ] \
  && ok "(o2) that hole still goes first and raises the level" || bad "(o2) $(verdict_n 1 | tr '\n' '|')"

# (o9) agent files alone: they are in the prompt of the outsider session, and in no tree and no other blind prompt
fixture o9; printf 'build-pr-claude-files\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; export FAKE_OUTSIDER_PLAN="$d/outsider-plan"; printf 'outsider-silent\noutsider-none\n' > "$FAKE_OUTSIDER_PLAN"
run_case "$d"; expect approved "(o9) a PR that adds agent settings and MCP servers"
seen=""; for k in 1 2; do
  for w in '+{"hooks":{}}' '+{"mcpServers":{}}' '+local'; do grep -qxF -- "$w" "$FAKE_GH/outsider-prompt-$k.txt" || seen="$seen missing-$k:$w"; done
done
for f in pass1 plain; do ! grep -qxF -e '+{"hooks":{}}' -e '+{"mcpServers":{}}' -e '+local' "$FAKE_GH/$f-prompt-1.txt" || seen="$seen in-$f"; done
[ -z "$seen" ] && [ "$(count outsider-calls)" = 2 ] && ! grep -q 'decisions\.md' "$FAKE_GH/outsider-prompt-1.txt" \
  && ! grep -qE '^\./(\.claude|\.mcp\.json|CLAUDE\.local\.md)(/|$)' "$FAKE_GH/outsider-tree-1.txt" \
  && ok "(o9) each try of the outsider session gets them as text in its diff alone" || bad "(o9) outsider=$(count outsider-calls)$seen"

# (o3) one failure costs one more outsider session, and nothing else runs again
for f in outsider-silent outsider-no-findings; do
  flagged "o3-$f" 'build-pr\nreview-approve\n' "$f\noutsider-none\n"
  run_case "$d"; expect approved "(o3) $f, then a good draft"
  [ "$(count calls)" = 2 ] && [ "$(count outsider-calls)" = 2 ] && [ "$(count pass1-calls)" = 1 ] && [ "$(count plain-calls)" = 1 ] \
    && [ "$(sed -n 2p "$FAKE_GH/outsider-names")" = '42-outsider-1-1-try2 outsider-1.1-try2' ] \
    && ok "(o3) only the outsider session runs again, under a name of its own" || bad "(o3) outsider=$(count outsider-calls) pass1=$(count pass1-calls) $(tr '\n' '|' < "$FAKE_GH/outsider-names")"
done

# (o4) twice no findings: the run stops, and the head gets nothing
flagged o4 'build-pr\n' 'outsider-silent\noutsider-no-findings\n'
run_case "$d"; expect outsider-unbound "(o4) the outsider session failed twice"
[ "$RC" -eq 5 ] && [ "$(count calls)" = 1 ] && [ "$(count outsider-calls)" = 2 ] && ! grep -q '^verdict: ' "$FAKE_GH/pr-comment-bodies" 2>/dev/null && [ ! -s "$FAKE_GH/statuses" ] && [ ! -s "$FAKE_GH/pr-labels" ] \
  && grep -q "the outsider session returned no findings block. This happened twice.*run.sh --review-only 7'" <<<"$OUT" \
  && ok "(o4) exit 5: no review session, no verdict, no status and no label, and the stop names the way on" || bad "(o4) rc=$RC calls=$(count calls) outsider=$(count outsider-calls) statuses=$(cat "$FAKE_GH/statuses" 2>/dev/null)"

# (o5) the second try waits for the cost ceiling
flagged o5 'build-pr\n' 'outsider-silent\n'
RUN_COST_CEILING=1.5 run_case "$d"; expect cost-spent "(o5) the outsider session failed past the cost ceiling"
[ "$(count outsider-calls)" = 1 ] && ok "(o5) no second outsider session" || bad "(o5) outsider=$(count outsider-calls)"

# (o6) pass 1 fails and the round runs again on the same head: the good outsider draft is used again
flagged o6 'build-pr\nreview-approve\n' 'outsider-blocker\n'; export FAKE_PASS1_PLAN="$d/pass1-plan"; printf 'pass1-silent\n' > "$FAKE_PASS1_PLAN"
run_case "$d" --max-rounds 1; expect rounds-spent "(o6) a failed pass 1 beside a good outsider session"
[ "$(count pass1-calls)" = 2 ] && [ "$(count outsider-calls)" = 1 ] && verdict_n 1 | grep -q '^- \[blocker\] B1 \[outsider B1\] ' \
  && ok "(o6) one outsider session, and its blocker is in the verdict" || bad "(o6) pass1=$(count pass1-calls) outsider=$(count outsider-calls)"
unset FAKE_PASS1_PLAN

# (o7) the operator's own row ends the finding; a row that the build added does not
row_line() { body "- decided: src/open.controller.ts:2 outsider B1 — the list is open — $1"; }
flagged o7 'build-pr-add-row\nreview-body\n' 'outsider-blocker\n'
FAKE_REVIEW_BODY="$(row_line D-1)" run_case "$d"; expect approved "(o7) a decided line that ends with the operator's row"
flagged o7b 'build-pr-add-row\nreview-body\n' 'outsider-blocker\n'
FAKE_REVIEW_BODY="$(row_line D-2)" run_case "$d" --max-rounds 1; expect rounds-spent "(o7b) a decided line that ends with a row of the build"
verdict_n 1 | grep -q '^- \[blocker\] B1 \[outsider B1\] ' && ok "(o7b) the blocker is added back" || bad "(o7b) $(verdict_n 1 | tr '\n' '|')"

# (o8) an old leak holds no PR. Its line is posted on a private repo only
LEAK='- old leak: src/old.ts:3 — anyone reads the ids'
for vis in PRIVATE PUBLIC INTERNAL ''; do
  flagged "o8-${vis:-unreadable}" 'build-pr\nreview-body\n'; [ -z "$vis" ] || echo "$vis" > "$FAKE_GH/visibility"
  FAKE_REVIEW_BODY="$(body "$LEAK")" run_case "$d"; expect approved "(o8) an old leak, visibility ${vis:-unreadable}"
  log="$(grep -cF "withheld from the PR: $LEAK" <<<"$OUT")"; near="$(grep -B 1 '\[run\] terminal: ' <<<"$OUT" | head -n 1)"
  if [ "$vis" = PRIVATE ]; then
    verdict_n 1 | grep -qxF -- "$LEAK" && [ "$log" -eq 0 ] && ok "(o8) $vis: the verdict holds the line" || bad "(o8) $vis: log=$log $(verdict_n 1 | tr '\n' '|')"
  else
    ! grep -rqF 'src/old.ts' "$FAKE_GH/pr-comment-bodies" "$FAKE_GH/issue-comments" "$FAKE_GH/statuses" "$FAKE_GH/pr-body.md" && [ "$log" -eq 1 ] && grep -qF -- "$LEAK" <<<"$near" \
      && ok "(o8) ${vis:-unreadable}: the line is in the local log alone, just before the terminal" || bad "(o8) ${vis:-unreadable}: log=$log near=$near"
  fi
done

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
