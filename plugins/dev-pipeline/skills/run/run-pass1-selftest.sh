#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the backticks are verdict text
# run-pass1-selftest.sh — run.sh scenario slice: the review round's pass 1. A blind session, beside the plain one, in a
# copy of the head the record cannot be reached from; the review session starts only on its findings, which its prompt
# carries. A pass-1 finding the review's verdict does not account for is added back before the post. The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-pass1-selftest] pass 1: a blind session before the review session"

arg_after() { awk -v f="$2" 'p { print; exit } $0 == f { p = 1 }' "$1"; }   # arg_after <args file> <flag>

# (p1) a round with no run.joinedReview and no RUN_JOINED_REVIEW: pass 1 and the plain session run, both blind; the PR
# commits the Claude config the copy must leave out
APPROVE_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.'
fixture p1; printf 'build-pr-claude-files\nreview-body\n' > "$FAKE_CLAUDE_PLAN"
export FAKE_PASS1_PLAN="$d/pass1-plan" FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'pass1-blocker\n' > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
mkdir -p "$d/cfg/projects"; unset RUN_JOINED_REVIEW
FAKE_REVIEW_BODY="$APPROVE_BODY"$'\n\n## Notes\n\n- dropped: src/a.ts:2 pass-1 B1 — the pass-1 defect — src/a.ts:1 `y`' CLAUDE_CONFIG_DIR="$d/cfg" run_case "$d"
expect approved "(p1) a round whose pass 1 raised a blocker the fake review then dropped by its id"
[ "$(cat "$FAKE_GH/pass1-calls" 2>/dev/null)" = 1 ] && [ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null)" = 1 ] \
  && ok "(p1) one pass-1 session and one plain session in the round, with no switch set" || bad "(p1) pass1-calls=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) plain-calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null)"
pt="$FAKE_GH/pass1-tree-1.txt"
git -C "$d/origin.git" cat-file -e second-shift/42:docs/plans/main-42-decisions.md 2>/dev/null && git -C "$d/origin.git" cat-file -e second-shift/42:.claude/settings.json 2>/dev/null \
  && grep -qx './work.txt' "$pt" && ! grep -qE '^\./(\.git|docs/plans|\.claude|\.mcp\.json|CLAUDE\.local\.md)(/|$)' "$pt" && [ ! -s "$FAKE_GH/pass1-reach-1.txt" ] \
  && ok "(p1) the head carries the record and .claude/; the pass-1 copy has no .git, no plans dir, no .claude/, and no dir it is given reaches the record" \
  || bad "(p1) tree: $(tr '\n' ' ' < "$pt" 2>/dev/null) reach: $(tr '\n' ' ' < "$FAKE_GH/pass1-reach-1.txt" 2>/dev/null)"
pa="$FAKE_GH/pass1-args-1.txt"; dis="$(arg_after "$pa" --disallowedTools)"
main_p="$(cd "$d/main" && pwd -P)"; wt_p="$(cd "$d" && pwd -P)/wt/42"; cfg_p="$(cd "$d/cfg" && pwd -P)"
[[ ",$dis," == *",Bash,"* && ",$dis," == *",Agent,"* && ",$dis," == *",Write,"* && ",$dis," == *",WebFetch,"* \
   && "$dis" == *"Read(/$main_p/**)"* && "$dis" == *"Read(/$wt_p/**)"* && "$dis" == *"-scratch."*"/**)"* && "$dis" == *"Read(/$cfg_p/**)"* ]] \
  && [ "$(arg_after "$pa" --tools)" = 'Read,Grep,Glob' ] && [ "$(arg_after "$pa" --allowedTools)" = 'Read,Grep,Glob' ] && [ "$(cat "$FAKE_GH/pass1-cwd-1.txt")" != "$wt_p" ] \
  && ok "(p1) its flags give it Read, Grep and Glob alone, and deny Bash, Agent, Write, WebFetch and reads of the lane worktree, the main checkout, the lane scratch and the whole Claude dir" \
  || bad "(p1) tools=$(arg_after "$pa" --tools) allow=$(arg_after "$pa" --allowedTools) deny=$dis"
pp="$FAKE_GH/pass1-prompt-1.txt"
grep -q '^Review the diff for completeness\.' "$pp" && grep -q '^Review the diff for correctness\.' "$pp" && grep -q '^End with the notes pass\.' "$pp" \
  && grep -q '^# a change$' "$pp" && grep -q 'Do the thing in src/a.ts' "$pp" && grep -q '^+1$' "$pp" \
  && ! grep -q 'docs/plans\|decisions\.md\|plan\.md\|PR description\|{diff}\|{ticket}\|^---$' "$pp" \
  && ! grep -q '^diff --git a/\(\.claude/\|\.mcp\.json\)' "$pp" \
  && ok "(p1) the pass-1 prompt carries its rules, the stripped ticket and the diff without the paths the copy leaves out, and names no record path and no PR description" \
  || bad "(p1) pass-1 prompt: $(head -c 600 "$pp" | tr '\n' '|')"
rp="$FAKE_GH/prompt-2.txt"
[ "$(cat "$FAKE_GH/pass1-seen-2.txt" 2>/dev/null)" = 1 ] && grep -qx '<pass-1>' "$rp" && grep -qF -- '- [blocker] B1 src/a.ts:2 — the pass-1 defect' "$rp" \
  && ! grep -q '^## Pass 1: the ticket and the code\|^Review the diff for completeness\.\|^Review the diff for correctness\.' "$rp" \
  && first="$(git -C "$d/origin.git" log --format=%H --diff-filter=A second-shift/42 -- docs/plans/main-42-decisions.md | tail -n 1)" \
  && grep -qF "First read it as it stood at commit $first (git -C $d/wt/42 show $(git -C "$d/origin.git" rev-parse "$first:docs/plans/main-42-decisions.md"))" "$rp" && grep -qF 'Then read it as it stands at the head.' "$rp" \
  && ok "(p1) the review session starts after pass 1 returned; its prompt carries the pass-1 findings, no pass-1 review section, and the record at its first commit and at the head" \
  || bad "(p1) pass-1 seen=$(cat "$FAKE_GH/pass1-seen-2.txt" 2>/dev/null) review prompt: $(sed -n '/Pass 1/,/Pass 2/p' "$rp" | head -n 12 | tr '\n' '|')"
grep -q '^cost_usd: 2.88$' "$FAKE_GH/issue-comments" \
  && ok "(p1) the run's cost counts pass 1 with the build, the plain session, the outsider session that its agent settings start, and the review session" || bad "(p1) cost: $(grep -o 'cost_usd: [0-9.]*' "$FAKE_GH/issue-comments")"

# (p2) a second round: pass 1 reads no earlier verdict, and a None. pass 1 is a valid one that starts the review session
fixture p2; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(p2) needs-work, then approve, each on a None. pass 1"
pp="$FAKE_GH/pass1-prompt-2.txt"
[ "$(cat "$FAKE_GH/pass1-calls" 2>/dev/null)" = 2 ] && grep -qF 'fake finding' "$FAKE_GH/pr-comment-bodies" && [ -s "$pp" ] \
  && ! grep -q 'fake finding\|^reviewed: \|^## Decision record rows' "$pp" \
  && ok "(p2) the round-2 pass-1 prompt carries no text of the round-1 verdict" || bad "(p2) pass1-calls=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) prompt: $(grep -n 'fake finding\|^reviewed:\|^## Decision' "$pp" | head -n 3)"
grep -qx 'None.' <(sed -n '/^<pass-1>$/,/^<\/pass-1>$/p' "$FAKE_GH/prompt-2.txt") && [ "$(cat "$FAKE_GH/calls")" = 4 ] \
  && ok "(p2) a pass 1 whose findings are None. starts the review session" || bad "(p2) calls=$(cat "$FAKE_GH/calls")"

# (p3) a pass 1 with no findings block is a review miss: no review session, one retry of the whole attempt, no round spent
fixture p3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'pass1-no-findings\npass1-none\n' > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(p3) a pass 1 with no findings block, then one with None."
[ "$(cat "$FAKE_GH/calls")" = 2 ] && [ "$(cat "$FAKE_GH/pass1-calls")" = 2 ] && [ "$(cat "$FAKE_GH/plain-calls")" = 2 ] \
  && grep -q 'pass 1 returned no findings block — re-spawning REVIEW (1 of 1)' <<<"$OUT" && ! grep -q 'round 2 of' <<<"$OUT" \
  && grep -q '^cost_usd: 3.50$' "$FAKE_GH/issue-comments" \
  && ok "(p3) no review session on the first attempt; pass 1 and plain run again, the discarded plain is priced, and no round is spent" \
  || bad "(p3) calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls") plain=$(cat "$FAKE_GH/plain-calls") cost=$(grep -o 'cost_usd: [0-9.]*' "$FAKE_GH/issue-comments")"

# (p4) twice no verdict from pass 1: the run ends review-unbound and no review session ever started
fixture p4; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; printf 'pass1-silent\npass1-silent\n' > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect review-unbound "(p4) pass 1 returned no verdict, twice"
[ "$(cat "$FAKE_GH/calls")" = 1 ] && grep -q 'pass 1 returned no verdict. This happened twice' <<<"$OUT" && ! grep -q '^verdict: ' "$FAKE_GH/pr-comment-bodies" 2>/dev/null \
  && ok "(p4) the build was the only lane session, and nothing was posted" || bad "(p4) calls=$(cat "$FAKE_GH/calls") $(grep 'pass 1' <<<"$OUT" | tail -n 2)"

# (p5) pass 1 runs under the review time limit: past it, it is stopped, and the attempt is a review miss
fixture p5; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'pass1-slow\npass1-none\n' > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
RUN_REVIEW_TIMEOUT=3 run_case "$d"; expect approved "(p5) a pass 1 past the review time limit, then one in time"
[ "$(cat "$FAKE_GH/calls")" = 2 ] && grep -q 'pass 1 ran past 3s — re-spawning REVIEW (1 of 1)' <<<"$OUT" && [ "$(cat "$FAKE_GH/pass1-calls")" = 2 ] \
  && ok "(p5) the slow pass 1 is stopped at RUN_REVIEW_TIMEOUT and no review session starts on it" \
  || bad "(p5) calls=$(cat "$FAKE_GH/calls") $(grep 'pass 1' <<<"$OUT" | tail -n 2)"

jq -e '.ending == "timeout" and .exit == "timeout" and .reason == null and .cost_usd == "unknown" and .role == "pass-1-review" and (.commit | test("^[0-9a-f]{40}$"))' "$(SD)/pass1-1.1.ending" >/dev/null 2>&1 && grep -q '^unpriced: pass1-1\.1 (' "$FAKE_GH/issue-comments" \
  && ok "(p5) its saved ending is timeout, and the closing comment names it as unpriced" || bad "(p5) ending: $(cat "$(SD)/pass1-1.1.ending" 2>&1) $(grep '^unpriced' "$FAKE_GH/issue-comments")"

# (p6) the review approves and never mentions the pass-1 blocker: the posted verdict is a needs-work that lists it, and the
# next build reads it. Round 2 is a later review, so its prompt carries every rule on a pass-1 id
fixture p6; printf 'build-pr\nreview-approve\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'pass1-blocker\npass1-none\n' > "$FAKE_PASS1_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(p6) an approve that omits the pass-1 blocker, then an approve on a None. pass 1"
awk '$0 == "<!-- end of comment -->" { exit } { print }' "$FAKE_GH/pr-comment-bodies" > "$d/v1.md"
[ "$(head -n 1 "$d/v1.md")" = 'verdict: needs-work' ] && grep -qxF -- '- [blocker] B1 [pass-1] src/a.ts:2 — the pass-1 defect' "$d/v1.md" \
  && grep -qxF '  Scenario: an empty list → a crash' "$d/v1.md" && grep -q 'state=failure' "$FAKE_GH/statuses" && grep -qF '[pass-1] src/a.ts:2' "$FAKE_GH/prompt-3.txt" \
  && ok "(p6) the posted verdict is a needs-work that lists the pass-1 blocker, its status is failure, and the next build reads the finding" || bad "(p6) first verdict: $(tr '\n' '|' < "$d/v1.md")"
rp="$FAKE_GH/prompt-4.txt"; missing=""
while IFS= read -r want; do grep -qF -- "$want" "$rp" || missing="$missing [$want]"; done <<'RULES'
- [blocker] B1 [pass-1 B2] path:line — <defect>
one marker for each pass-1 finding it holds
- dropped: <file:line> <marked id> — <the finding> — <the quote>
- decided: <file:line> <marked id> — <the behavior> — <where it was decided>
When pass 1 raised a finding that an earlier verdict accepted, or one whose rebuttal you accept now, write `- decided: <file:line> pass-1 <id> — <the finding> — <where it was settled>`
When pass 1 raised it, write `- decided: <file:line> pass-1 <id> — <the item> — the ticket's post-merge checks`
- later-round note: <file:line> pass-1 <id> — <defect>
A line carried over from an earlier verdict drops its old id.
RULES
[ -z "$missing" ] && ok "(p6) the review prompt states the marker on an open finding, the id on each exit line, and that a carried line drops its old id" || bad "(p6) the review prompt lacks:$missing"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
