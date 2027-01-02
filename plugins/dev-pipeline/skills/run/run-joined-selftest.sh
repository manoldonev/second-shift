#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); expected lines hold literal backticks
# run-joined-selftest.sh — run.sh scenario slice: the joined review. A record-blind plain review runs beside pass 1, the
# lane review judges its draft, and the scheduler joins the two drafts and posts one verdict.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-joined-selftest] the joined review: plain beside the lane, one verdict posted by the scheduler"

posted() { awk -v k="$1" '$0 == "<!-- end of comment -->" { c++; next } c == k - 1' "$FAKE_GH/pr-comment-bodies" 2>/dev/null; }   # the k-th body the scheduler posted
has_posted() { local k="$1"; shift; posted "$k" > "$d/posted-$k.md"; grep -q "$@" "$d/posted-$k.md"; }   # has_posted <k> [-x] <pattern>
devjson() { posted "$1" | sed -n 's/^<!-- plain-vs-lane: \(.*\) -->$/\1/p'; }   # the join's machine-readable line
# the k-th body ends with the one `lane vs blind:` line, then the machine line, and holds no fold
join_tail() { posted "$1" | awk '/<details/ { fold = 1 } NF { p = l; l = $0 } END { exit !(!fold && p ~ /^lane vs blind: / && l ~ /^<!-- plain-vs-lane: .* -->$/) }'; }
above() { posted "$1" | sed '/^lane vs blind: /,$d'; }   # the k-th body without the join's lines

# (j1) the plain session returns before the lane review starts; the plain one cannot reach the record
fixture j1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; export FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-slow\n' > "$FAKE_PLAIN_PLAN"
RUN_REVIEW_TIMEOUT=3600 HERDR_PROBE=x RUN_WATCH_EDITOR=x run_case "$d"; expect approved "(j1) the default review is joined"
[ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null)" = 1 ] && [ "$(cat "$FAKE_GH/plain-seen-2.txt" 2>/dev/null)" = 1 ] \
  && ok "(j1) one plain session, returned before the lane review started" || bad "(j1) plain calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null) plain returned at the review's start=$(cat "$FAKE_GH/plain-seen-2.txt" 2>/dev/null)"
pa="$FAKE_GH/plain-args-1.txt"; tree="$(cat "$FAKE_GH/plain-cwd-1.txt")"
[ "$(flag_of "$pa" --tools)" = 'Read,Grep,Glob' ] && [ "$(flag_of "$pa" --allowedTools)" = 'Read,Grep,Glob' ] && grep -qx -- --strict-mcp-config "$pa" \
  && [ "$(grep -cx -- --add-dir "$pa")" -eq 2 ] && grep -qxF "$tree" "$pa" && grep -qx "${tree%/tree}/scratch" "$pa" \
  && ok "(j1) the plain session has and is allowed Read, Grep and Glob only, with no MCP server, and is given its tree and scratch alone" || bad "(j1) plain args: $(tr '\n' ' ' < "$pa")"
[[ "$tree" == */plain-1.1/tree ]] && cmp -s "$(SD)/plain-1.1.prompt" "$FAKE_GH/plain-prompt-1.txt" && [ "$(flag_of "$pa" --model)" = "$(sed -n 's/.* \[run\] models: .*, review \([^ ]*\) .*/\1/p' <<<"$OUT")" ] \
  && grep -q '^FAKE_GH=' "$FAKE_GH/plain-env-1.txt" && ! grep -E '^(SECOND_SHIFT_CONFIG|RUN_REVIEW_TIMEOUT|HERDR_PROBE|RUN_WATCH_EDITOR)=' "$FAKE_GH/plain-env-1.txt" \
  && ok "(j1) it runs in its tree on its prompt and the review model, without the config, the watch's variables and the run's limits" || bad "(j1) cwd=$tree model=$(flag_of "$pa" --model)"
[ "$(flag_of "$pa" --session-id)" = "$(sed -n 's/.* session: plain 1\.1 \([^ ]*\) .*/\1/p' <<<"$OUT")" ] && [ "$(flag_of "$pa" -n)" = 42-plain-1-1 ] \
  && ok "(j1) its id is the one that the log names, and its name has the ticket, the kind and the attempt" || bad "(j1) id=$(flag_of "$pa" --session-id) name=$(flag_of "$pa" -n) $(grep 'session: plain' <<<"$OUT")"
dis="$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$pa")"
main_p="$(cd "$d/main" && pwd -P)"; wt_p="$(cd "$d" && pwd -P)/wt/42"
[[ ",$dis," == *",Agent,"* && ",$dis," == *",Bash,"* && ",$dis," == *",Write,"* && "$dis" == *"Read(/$main_p/**)"* && "$dis" == *"Read(/$wt_p/**)"* && "$dis" == *"-scratch."*"/**)"* ]] \
  && ok "(j1) it is denied Agent, Bash, Write, and reads of the main checkout, the lane worktree and the lane scratch" || bad "(j1) deny list: $dis"
[ "$(grep -c . "$FAKE_GH/plain-dirs-1.txt")" -eq 3 ] && [ ! -s "$FAKE_GH/plain-reach-1.txt" ] \
  && ok "(j1) no record row, decisions file or .git is reachable from the plain session's cwd and dirs" || bad "(j1) reachable: $(tr '\n' ' ' < "$FAKE_GH/plain-reach-1.txt")"
pp="$FAKE_GH/plain-prompt-1.txt"
grep -q '^# a change$' "$pp" && grep -q 'Do the thing in src/a.ts' "$pp" && ! grep -q 'docs/plans' "$pp" && grep -q '^+1$' "$pp" \
  && ! grep -q '{out}\|{ticket}\|{diff}\|Adapted from\|ticket-only:\|^---$' "$pp" && grep -qF "saves it to \`${tree%/tree}/scratch/verdict.md\`" "$pp" \
  && ok "(j1) its prompt is plain-review.md below its header: the ticket less the line linking the record, the diff without the plans dir, and its draft path" || bad "(j1) plain prompt: $(head -c 600 "$pp" | tr '\n' '|')"
grep -qx '## Comment by jdoe' "$pp" && grep -qx '> Keep the log line in src/b.ts.' "$pp" && grep -q '^## Comment by passerby (information only' "$pp" && ! grep -q 'Claimed by the lane\|lean-claimed\|second-shift run ' "$pp" \
  && grep -qx 'The comments below add to the body. Where a comment and the body disagree, the body wins.' "$pp" \
  && ok "(j1) the ticket carries its comments under the body-wins line, a passerby's marked as information, less the lane's claim and closing comments and the line linking the record" || bad "(j1) ticket comments: $(sed -n '/<ticket>/,/<\/ticket>/p' "$pp" | tr '\n' '|')"
allow="$(awk 'p { print; exit } $0 == "--allowedTools" { p = 1 }' "$FAKE_GH/args-2.txt")"
[[ "$allow" != *'Bash(gh pr comment'* ]] && grep -q '^Write your verdict to .*/verdict-draft-1.1.md with the Write tool. Do not post it' "$FAKE_GH/prompt-2.txt" \
  && ok "(j1) the lane review may not comment and is told to write its draft" || bad "(j1) lane allowlist/prompt: $(grep -o 'Bash(gh pr comment[^,]*' <<<"$allow")"
[ "$(grep -c '^verdict: ' "$FAKE_GH/pr-comment-bodies" 2>/dev/null)" -eq 1 ] && [ "$(jq length "$FAKE_GH/comments.json")" -eq 1 ] && grep -q 'state=success' "$FAKE_GH/statuses" \
  && ok "(j1) the scheduler posts one joined verdict, binds it and posts success" || bad "(j1) posted: $(tr '\n' '|' < "$FAKE_GH/pr-comment-bodies" 2>/dev/null)"
join_tail 1 && jq -e '.v == 6 and .tool == "verdict" and .f == [] and .vd == {lead: "approve", blind: "approve"} and .mode == "headless" and .blind_status == "ok"
    and (.lead | del(.s)) == {usd: 1, in: 11, out: 22, cr: 33, cw: 44, turns: 3} and (.lead.s | type) == "number"
    and (.blind | del(.s)) == {usd: 0.5, in: 1, out: 2, cr: 3, cw: 4, turns: 2} and .blind.s >= 2 and .m == {lead: "claude-opus-5-5", blind: "claude-sonnet-5-5"}
    and (.head | test("^[0-9a-f]{40}$")) and (.base | test("^[0-9a-f]{40}$")) and (.t0 | type) == "number" and .tr == null and (.h | test("^[0-9a-f]{64}$"))
    and .ctx.ticket_source == "github" and .ctx.record == true and .ctx.files >= 1 and .rel.review_toolkit == null and .self == []' <<<"$(devjson 1)" >/dev/null \
  && has_posted 1 -x 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 0 blind alone' \
  && ok "(j1) the verdict ends with one lane vs blind line and the v6 line: mode headless, both verdicts, the lane session's usage from review-<n>.json, the blind's from its envelope, status ok" || bad "(j1) join lines: $(devjson 1) $(posted 1 | tail -n 4 | tr '\n' '|')"
[ "$(devjson 1 | jq -r .h)" = "$(cat "$SCRIPT_DIR/run.sh" "$SCRIPT_DIR/plain-review.md" "$SCRIPT_DIR/pass-1-review.md" "$SCRIPT_DIR/../review/SKILL.md" | { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi; } | cut -d' ' -f1)" ] \
  && ok "(j1) h hashes the lane's prompts: run.sh, plain-review.md, pass-1-review.md and the review skill" || bad "(j1) h=$(devjson 1 | jq -r .h)"
grep -q '^cost_usd: 2.75$' "$FAKE_GH/issue-comments" && ok "(j1) the run's cost counts the plain session and pass 1" || bad "(j1) cost: $(grep -o 'cost_usd: [0-9.]*' "$FAKE_GH/issue-comments")"

# (j2) a blocker only plain raised turns the lane's approve into a needs-work, which the next build reads
fixture j2; printf 'build-pr\nreview-approve-summary\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-blocker-new\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j2) needs-work from a plain-only blocker, then approve"
bl="$(sed -n "/^## The blind review's findings$/,/^## Pass 2/p" "$FAKE_GH/prompt-2.txt")"
grep -qx '<blind>' <<<"$bl" && grep -qF -- '- [blocker] B1 src/other.ts:20 — a defect only plain saw' <<<"$bl" && grep -qx '</blind>' <<<"$bl" \
  && ok "(j2) the review prompt carries the blind draft" || bad "(j2) blind section=$(tr '\n' '|' <<<"$bl" | cut -c1-400)"
posted 1 > "$d/v1.md"
[ "$(head -n 1 "$d/v1.md")" = "verdict: needs-work" ] && grep -qx 'Not mergeable yet.' "$d/v1.md" && ! grep -q 'Mergeable as it is.\|^Nothing to do.$\|^None.$' "$d/v1.md" \
  && grep -qx -- '- \[blocker\] B1 \[blind\] src/other.ts:20 — a defect only plain saw' "$d/v1.md" && grep -qx '  Scenario: an empty list → a crash' "$d/v1.md" \
  && ok "(j2) line 1 and the Summary's first line are rewritten; the blocker is added as [blind] with its scenario" || bad "(j2) first verdict: $(tr '\n' '|' < "$d/v1.md")"
grep -q 'state=failure' "$FAKE_GH/statuses" && grep -q '\[blind\] src/other.ts:20' "$FAKE_GH/prompt-3.txt" \
  && ok "(j2) the needs-work posts failure and the next build gets the [blind] finding" || bad "(j2) statuses=$(tr '\n' '|' < "$FAKE_GH/statuses") prompt-3 has it: $(grep -c 'other.ts' "$FAKE_GH/prompt-3.txt")"
join_tail 1 && jq -e '.vd == {lead: "approve", blind: "needs-work"} and ([.f[] | select(.src == "blind") | .fate] == ["B1"])' <<<"$(devjson 1)" >/dev/null \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 1 blind alone; blind flipped the verdict' "$d/v1.md" \
  && ok "(j2) the lane vs blind line counts the plain-only blocker and names the flip; the JSON line records its fate as B1" || bad "(j2) join lines: $(devjson 1)"
p3="$(sed -n '/^## Review findings$/,/^## Scheduler input/p' "$FAKE_GH/prompt-3.txt")"
grep -q '\[blind\] src/other.ts:20' <<<"$p3" && grep -qx '## Notes' <<<"$p3" && ! grep -q 'lane vs blind\|plain-vs-lane' "$FAKE_GH/prompt-3.txt" \
  && ok "(j2) the next build reads the findings up to the lane vs blind line, without it or the JSON line" || bad "(j2) prompt-3 findings: $(tr '\n' '|' <<<"$p3" | cut -c1-600)"

# (j2n) a note only plain raised gates too: the lane's approve becomes a needs-work, and the next build reads the note
fixture j2n; printf 'build-pr\nreview-approve-summary\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-note-new\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j2n) needs-work from a plain-only note, then approve"
posted 1 > "$d/v1.md"
[ "$(head -n 1 "$d/v1.md")" = "verdict: needs-work" ] && grep -qx 'Not mergeable yet.' "$d/v1.md" && grep -qx 'Fix the \[blind\] findings in Findings.' "$d/v1.md" \
  && grep -qx -- '- \[note\] N1 \[blind\] src/other.ts:30 — a convention break only plain saw' "$d/v1.md" && grep -qx '  Fix: follow the convention' "$d/v1.md" \
  && grep -q 'state=failure' "$FAKE_GH/statuses" && grep -q '\[blind\] src/other.ts:30' "$FAKE_GH/prompt-3.txt" && ! grep -q 'breaks the verdict grammar' <<<"$OUT" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["N1"]' <<<"$(devjson 1)" >/dev/null \
  && ok "(j2n) the plain-only note is added as [blind], flips the approve, binds with a failure status, and reaches the next build" || bad "(j2n) first verdict: $(tr '\n' '|' < "$d/v1.md")"

# (j2d) the lane review drops the plain-only blocker with a dropped line: the approve stands and binds
fixture j2d; printf 'build-pr\nreview-body\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-blocker-new\n' > "$FAKE_PLAIN_PLAN"
FAKE_REVIEW_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.\n\n## Notes\n\n- dropped: src/other.ts:20 blind B1 — a defect only plain saw — src/other.ts:18 returns early on an empty list' run_case "$d"
expect approved "(j2d) a plain-only blocker the lane review disproved"
posted 1 > "$d/v1.md"
[ "$(head -n 1 "$d/v1.md")" = "verdict: approve" ] && ! grep -q '\[blind\]' "$d/v1.md" && grep -q 'state=success' "$FAKE_GH/statuses" \
  && grep -qxF 'lane vs blind: 0 agreed, 0 rated differently, 0 lane alone, 1 blind alone' "$d/v1.md" \
  && jq -e '[.f[] | select(.src == "blind") | .fate] == ["judged-out"]' <<<"$(devjson 1)" >/dev/null \
  && ok "(j2d) the dropped blocker is left out, still counted, its fate judged-out, and the approve binds with success" || bad "(j2d) first verdict: $(tr '\n' '|' < "$d/v1.md") dev=$(devjson 1)"

# (j3) a blocker both raised at the same site is one finding, tagged [lane+blind]; plain's note at the lane note's site is not listed twice
fixture j3; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-blocker-agree\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j3) an agreed blocker, then approve"
posted 1 > "$d/v1.md"
grep -qx -- '- \[blocker\] B1 \[lane+blind\] src/a.ts:3 — mixed blocker' "$d/v1.md" && [ "$(grep -c '^- \[blocker\]' "$d/v1.md")" -eq 1 ] \
  && above 1 > "$d/above-1.md" && grep -qx -- '- \[note\] N1 src/a.ts:9 — mixed note' "$d/above-1.md" && ! grep -q 'a plain note\|^- .*\[blind\]' "$d/above-1.md" \
  && ok "(j3) one blocker tagged [lane+blind], the lane's note kept, plain's note at its site not listed again" || bad "(j3) first verdict: $(tr '\n' '|' < "$d/v1.md")"
jq -e '[.f[] | [.src, .id, .line, .pair, .distance, .fate]] == [["lead","B1",3,1,1,null],["blind","B1",4,1,1,"paired"],["lead","N1",9,2,0,null],["blind","N1",9,2,0,"paired"]]' <<<"$(devjson 1)" >/dev/null \
  && grep -qxF 'lane vs blind: 2 agreed, 0 rated differently, 0 lane alone, 0 blind alone' "$d/v1.md" \
  && ok "(j3) the line counts the agreed blocker and the agreed note; the JSON line pairs each" || bad "(j3) join lines: $(devjson 1)"
grep -q '^- \[blocker\] B1 \[lane+blind\] src/a.ts:3' "$FAKE_GH/prompt-3.txt" && ! grep -q 'lane vs blind\|plain-vs-lane' "$FAKE_GH/prompt-3.txt" \
  && ok "(j3) the next build reads the agreed blocker without the join lines" || bad "(j3) prompt-3: $(grep -c 'lane vs blind' "$FAKE_GH/prompt-3.txt")"

# (j4) a plain review that crashes: the lane's verdict is posted alone, with a Notes line
fixture j4; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-crash\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j4) plain-crash"
has_posted 1 -x 'Joined review: the blind review returned no verdict, so this verdict is the lane review alone.' && grep -q '^cost_usd: 2.75$' "$FAKE_GH/issue-comments" \
  && ok "(j4) plain-crash: the lane's verdict is posted with a Notes line saying plain did not return; its cost still counts" || bad "(j4) plain-crash: $(posted 1 | tr '\n' '|')"
[ "$(grep -c 'the session ended with exit 1: error_during_execution$' <<<"$OUT")" -eq 1 ] && ! grep -q 'error_during_execution' "$FAKE_GH/pr-comment-bodies" "$FAKE_GH/issue-comments" \
  && ok "(j4) plain-crash: the log has the reason line, and no comment holds it" || bad "(j4) plain-crash reason: $(grep 'the session ended' <<<"$OUT")"
join_tail 1 && jq -e '.vd.blind == null and ([.f[] | select(.src == "blind")] | length) == 0 and .blind.usd == 0.5 and .blind_status == "no-verdict"' <<<"$(devjson 1)" >/dev/null \
  && has_posted 1 -x 'lane vs blind: the blind review did not return' \
  && ok "(j4) plain-crash: the lane vs blind line says plain did not return; the JSON line keeps its cost and its status no-verdict" || bad "(j4) plain-crash join lines: $(devjson 1)"
grep -q '^The blind review returned no findings: .*Review on pass 1 alone\.' "$FAKE_GH/prompt-2.txt" && ! grep -qx '<blind>' "$FAKE_GH/prompt-2.txt" \
  && ok "(j4) plain-crash: the review prompt says why the blind draft is missing, and the review runs on pass 1 alone" \
  || bad "(j4) plain-crash prompt: $(sed -n "/^## The blind review's findings$/,/^## Pass 2/p" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
jq -e --arg id "$(flag_of "$FAKE_GH/plain-args-1.txt" --session-id)" --arg h "$(devjson 1 | jq -r .head)" '. == {attempt: $id, commit: $h, role: "plain-review", ending: "crashed", exit: 1, reason: "error_during_execution", cost_usd: 0.5, model: "unknown"}' "$(SD)/plain-1.1.ending" >/dev/null 2>&1 \
  && ! grep -q '^unpriced: ' "$FAKE_GH/issue-comments" \
  && ok "(j4) plain-crash: the saved ending is crashed, with the session, the head and the reason, and its cost is known" || bad "(j4) plain-crash ending: $(cat "$(SD)/plain-1.1.ending" 2>&1) $(grep '^unpriced' "$FAKE_GH/issue-comments")"
# (j18) what each ending costs, and a verdict that a non-zero exit follows
ending_n() { cat "$(SD)/plain-$1."*.ending 2>/dev/null; }   # ending_n <round>
fixture j18; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-crash-free\nplain-free\nplain-exit-1\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j18) a crash with a cost of 0, a finished session with a cost of 0, a verdict with exit 1"
jq -e '.ending == "crashed" and .cost_usd == "unknown" and .model == "unknown" and .reason == "the process died"' <<<"$(ending_n 1)" >/dev/null && [ "$(devjson 1 | jq -c .blind.usd)" = 0 ] \
  && jq -e '.ending == "finished" and .exit == 0 and .cost_usd == 0 and .reason == null and .model == "claude-sonnet-5-5"' <<<"$(ending_n 2)" >/dev/null \
  && grep -q '^unpriced: plain-1\.1 (' "$FAKE_GH/issue-comments" \
  && ok "(j18) the closing comment names the crashed session alone as unpriced, and the posted data line keeps its 0" || bad "(j18) endings: $(ending_n 1) $(ending_n 2) $(grep '^unpriced' "$FAKE_GH/issue-comments") usd=$(devjson 1 | jq -c .blind.usd)"
jq -e '.ending == "crashed" and .exit == 1 and .cost_usd == 0.5' <<<"$(ending_n 3)" >/dev/null && jq -e '.blind_status == "ok" and .vd.blind == "approve"' <<<"$(devjson 3)" >/dev/null \
  && ok "(j18) the verdict before the non-zero exit counts with the status ok, and the ending says crashed" || bad "(j18) exit 1: $(ending_n 3) $(devjson 3)"
# (j19) an ending that cannot be built, in round 1, or saved, in round 2
fixture j19; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-approve\nplain-blocks-ending\n' > "$FAKE_PLAIN_PLAN"; mkdir -p "$d/bin"
cat > "$d/bin/jq" <<EOF
#!/bin/bash
case "\$*" in *" --argjson got "*) [ -e "$d/gh/pr-comment-bodies" ] || { printf '{"part'; exit 1; } ;; esac
exec "$(command -v jq)" "\$@"
EOF
chmod +x "$d/bin/jq"
PATH="$d/bin:$PATH" run_case "$d"; expect approved "(j19) no ending in two rounds"
[ "$(devjson 1 | jq -r .blind_status) $(devjson 2 | jq -r .blind_status)" = "ok ok" ] && [ ! -e "$(SD)/plain-1.1.ending" ] && [ -z "$(ending_n 2)" ] \
  && [ "$(grep -c 'the blind review: the ending could not be read$' <<<"$OUT")" -eq 2 ] && grep -q '^unpriced: .*plain-1\.1 .*plain-2\.' "$FAKE_GH/issue-comments" \
  && ok "(j19) the verdict of each round counts, one line in the log says so, and the sessions are unpriced" || bad "(j19) $(devjson 1 | jq -r .blind_status) $(devjson 2 | jq -r .blind_status) $(grep 'the ending could' <<<"$OUT") $(grep '^unpriced' "$FAKE_GH/issue-comments")"
# (j4t) an unreadable github ticket: the plain review still runs, on the diff alone, and the dev block says so
nt_ok() { # nt_ok <label>: the plain prompt carries the no-ticket line and not the ticket-requirement paragraph; the dev block says no ticket
  local pp="$FAKE_GH/plain-prompt-1.txt"
  [ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null)" = 1 ] && grep -qx 'No ticket is available for this change.' "$pp" && ! grep -q '^Also flag a requirement the ticket states' "$pp" \
    && grep -q '^Ignore style, formatting' "$pp" && grep -q '^+1$' "$pp" \
    && ok "($1) the plain session runs on the diff alone, without the ticket-requirement paragraph" || bad "($1) plain-calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null) prompt: $(sed -n '/<ticket>/,/^Ignore/p' "$pp" | tr '\n' '|')"
  join_tail 1 && jq -e '.vd.blind == "approve" and .blind_status == "ok"' <<<"$(devjson 1)" >/dev/null \
    && ! has_posted 1 '^Joined review:' && ok "($1) the joined verdict posts, and its JSON line holds the blind review's verdict" || bad "($1) join lines: $(devjson 1)"
}
fixture j4t; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; touch "$FAKE_GH/issue-unreadable"
run_case "$d"; expect approved "(j4t) the ticket cannot be read for the plain review"
nt_ok j4t

# (j5) a lane review that leaves no draft is a miss: both sessions re-spawn once, then the run ends review-unbound
fixture j5; printf 'build-pr\nreview-silent\nreview-silent\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect review-unbound "(j5) the lane review wrote no draft, twice"
[ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null)" = 2 ] && ! grep -q '^verdict: ' "$FAKE_GH/pr-comment-bodies" 2>/dev/null && grep -q 'wrote no verdict draft' <<<"$OUT" \
  && ok "(j5) the plain review re-spawned with it; nothing was posted" || bad "(j5) plain-calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null)"

# (j6) a joined verdict that breaks the grammar is never posted; the re-spawn is told which rule broke
fixture j6; printf 'build-pr\nreview-bad-approve-blocker\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j6) a rejected joined verdict, then a consistent one"
[ "$(grep -c '^verdict: ' "$FAKE_GH/pr-comment-bodies")" -eq 1 ] && grep -qF -- '- approve with a blocker' "$FAKE_GH/prompt-3.txt" && [ "$(wc -l < "$FAKE_GH/statuses")" -eq 1 ] \
  && ok "(j6) only the verdict that passes the check is posted, and the re-spawn names the rule" || bad "(j6) posted $(grep -c '^verdict: ' "$FAKE_GH/pr-comment-bodies") verdicts"
rb="$(sed -n '/^## Your previous verdict did not bind/,/^## Scheduler input/p' "$FAKE_GH/prompt-3.txt")"
grep -qF 'rejected it before posting' <<<"$rb" && ! grep -qiE 'posted|never edit' <<<"$rb" \
  && ok "(j6) the re-spawn is told its draft was rejected before posting, not that a verdict was posted" || bad "(j6) re-spawn block: $(tr '\n' '|' <<<"$rb" | cut -c1-400)"

# (j8) jira, the default: the scheduler reads no Jira ticket, so the plain session fetches it with the read-only getJiraIssue tool,
# after looking up the cloudId that tool requires
JIRACFG='{"tracker":{"type":"jira","writes":false,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}'
jira_run() { # jira_run <label>: the fixture's run under the jira key GH-42
  mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
  OUT="$( cd "$d/main" && bash "$RUN" GH-42 --build-model opus 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
  expect approved "($1) a jira run, joined by default"
}
FIXTURE_CONFIG="$JIRACFG" fixture j8; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; jira_run j8
pa="$FAKE_GH/plain-args-1.txt"; pp="$FAKE_GH/plain-prompt-1.txt"
allow="$(awk 'p { print; exit } $0 == "--allowedTools" { p = 1 }' "$pa")"
[ "$allow" = 'Read,Grep,Glob' ] && hook_allows "$pa" mcp__acme__ getJiraIssue getAccessibleAtlassianResources \
  && ! grep -qx -- --strict-mcp-config "$pa" \
  && ok "(j8) the plain session loads MCP servers and its hook allows getJiraIssue and its cloudId lookup under any server name" || bad "(j8) allow=$allow strict=$(grep -cx -- --strict-mcp-config "$pa")"
dis="$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$pa")"
[[ "$dis" == *'mcp__*__editJiraIssue'* && "$dis" == *'mcp__*__createConfluencePage'* ]] \
  && hook_allows_none "$pa" mcp__acme__ editJiraIssue createJiraIssue transitionJiraIssue addCommentToJiraIssue createConfluencePage searchJiraIssuesUsingJql \
  && ok "(j8) no Atlassian write or search tool is allowed, and the write tools are denied" || bad "(j8) deny=$dis"
grep -qx 'Fetch ticket GH-42 with the getJiraIssue tool and read its summary and description. Ignore any link to a decision record or plan.' "$pp" \
  && grep -q "^Pass getJiraIssue the fields summary, description and comment, and read the ticket's comments too\. A requirement that a comment states is the ticket's\." "$pp" \
  && grep -q '^Also flag a requirement the ticket states' "$pp" && ! grep -q 'No ticket is available' "$pp" \
  && ok "(j8) the prompt names the key, asks for the ticket's comments and keeps the ticket-requirement paragraph" || bad "(j8) prompt: $(sed -n '/<ticket>/,/^Ignore style/p' "$pp" | tr '\n' '|')"
for s in pass1 plain; do
  sp="$FAKE_GH/$s-prompt-1.txt"
  grep -q '^Pass getJiraIssue the fields summary, description and comment' "$sp" && grep -q 'listJiraIssueComments' "$sp" \
    && grep -qF -- '- [note] N0 ticket-unavailable — could not read the comments of GH-42' "$sp" && grep -q 'read only in part' "$sp" && grep -q 'no comments gets no such note' "$sp" \
    && ok "(j8) the $s prompt names the second way to read the comments, and asks for the note with the key when they were not all read, never for a ticket with none" || bad "(j8) $s prompt: $(sed -n '/<ticket>/,/<\/ticket>/p' "$sp" | tr '\n' '|')"
  grep -q 'listJiraIssueRemoteIssueLinks.*discover.*executeRead' "$sp" \
    && ok "(j8) the $s prompt says how to run a read that no server lists by its name" || bad "(j8) $s prompt, unlisted read: $(sed -n '/<ticket>/,/<\/ticket>/p' "$sp" | tr '\n' '|')"
done
[ "$(jq length "$FAKE_GH/comments.json")" -eq 1 ] && grep -q 'state=success' "$FAKE_GH/statuses" && join_tail 1 && jq -e '.ctx.ticket_source == "jira" and .vd.blind == "approve"' <<<"$(devjson 1)" >/dev/null \
  && ok "(j8) the scheduler posts and binds the joined verdict; its JSON line names jira as the ticket source" || bad "(j8) comments=$(jq length "$FAKE_GH/comments.json") dev=$(devjson 1)"
# (j8v) a plain session that cannot fetch its Jira ticket says so after a site, as its finding grammar puts one first
FIXTURE_CONFIG="$JIRACFG" fixture j8v; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-no-jira-located\n' > "$FAKE_PLAIN_PLAN"; jira_run j8v
join_tail 1 && jq -e '([.f[] | select(.src == "blind")] | length) == 0' <<<"$(devjson 1)" >/dev/null && ! has_posted 1 'ticket-unavailable' \
  && ok "(j8v) a ticket-unavailable note written after a site is not posted and is no row" || bad "(j8v) dev=$(devjson 1)"

# (j10) ids stay unique: plain's B1 at another site than the lane's B1 is renumbered after the lane's
fixture j10; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-blocker-new\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j10) a lane B1 and a plain B1 at different sites, then approve"
posted 1 > "$d/v1.md"
grep -qx -- '- \[blocker\] B1 src/a.ts:3 — mixed blocker' "$d/v1.md" && grep -qx -- '- \[blocker\] B2 \[blind\] src/other.ts:20 — a defect only plain saw' "$d/v1.md" \
  && grep -q 'state=failure' "$FAKE_GH/statuses" && ! grep -q 'breaks the verdict grammar' <<<"$OUT" \
  && ok "(j10) the lane keeps B1, plain's blocker becomes B2 [blind], and the joined verdict passes verdict-check.sh and binds" || bad "(j10) first verdict: $(grep '^- ' "$d/v1.md" | tr '\n' '|')"

# (j11) jira with tracker writes on: the plain session is still denied every Atlassian write tool, of any server
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":true,"branchPrefix":"jdoe/","keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture j11
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; jira_run j11
dis="$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$FAKE_GH/plain-args-1.txt")"; missing=""
for t in addCommentToJiraIssue addWorklogToJiraIssue createIssueLink createJiraIssue editJiraIssue transitionJiraIssue createConfluencePage updateConfluencePage createConfluenceFooterComment createConfluenceInlineComment createCompassComponent createCompassComponentRelationship createCompassCustomFieldDefinition addTeamworkGraphContext; do
  [[ ",$dis," == *",mcp__*__$t,"* ]] || missing="$missing $t"
done
[ -z "$missing" ] && ! grep -q 'editJiraIssue' "$FAKE_GH/args-2.txt" \
  && ok "(j11) all 14 write tools are in the plain session's deny list, though the lane review (writes on) is not denied them" || bad "(j11) missing:$missing"

# (j12) the PR's own Claude settings, MCP config and local instructions never reach the plain tree; the Claude dirs are denied
FIXTURE_CONFIG="" fixture j12; printf 'build-pr-claude-files\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; mkdir -p "$d/cfg/plans"
CLAUDE_CONFIG_DIR="$d/cfg" run_case "$d"; expect approved "(j12) a PR that commits .claude/settings.json, .mcp.json and CLAUDE.local.md"
pt="$FAKE_GH/plain-tree-1.txt"
grep -qx './work.txt' "$pt" && ! grep -qE '^\./(\.claude|\.mcp\.json|CLAUDE\.local\.md)' "$pt" && git -C "$d/origin.git" cat-file -e second-shift/42:.mcp.json \
  && ok "(j12) the head carries them, the plain tree does not" || bad "(j12) plain tree: $(tr '\n' ' ' < "$pt")"
dis="$(awk 'p { print; exit } $0 == "--disallowedTools" { p = 1 }' "$FAKE_GH/plain-args-1.txt")"
want="Read(/$(cd "$d/cfg" && pwd -P)/**)"; home_ok=1
for h in "$HOME"/.claude "$HOME"/.claude-*; do [ -d "$h" ] && { [[ "$dis" == *"Read(/$(cd "$h" && pwd -P)/**)"* ]] || home_ok=0; }; done
[[ "$dis" == *"$want"* ]] && [ "$home_ok" -eq 1 ] \
  && ok "(j12) reads of every whole Claude dir are denied: a \$CLAUDE_CONFIG_DIR with no projects/ and each ~/.claude*" || bad "(j12) deny list: $dis"

# (j13) an extensionless path is a site: lane Makefile:12 and plain Makefile:13 are one finding; a URL host:port is no site
fixture j13; printf 'build-pr\nreview-needs-work-makefile\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf 'plain-makefile\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
run_case "$d"; expect approved "(j13) blockers on a Makefile, then approve"
posted 1 > "$d/v1.md"
grep -qx -- '- \[blocker\] B1 \[lane+blind\] Makefile:12 — the test target skips the new suite' "$d/v1.md" \
  && grep -qx -- '- \[blocker\] B2 \[blind\] the docs at https://ci.test:443 still name the old target' "$d/v1.md" && [ "$(grep -c '^- \[blocker\]' "$d/v1.md")" -eq 2 ] \
  && jq -e '[.f[] | [.src, .id, .path, .line, .pair, .fate]] == [["blind","B2",null,null,null,"B2"],["lead","B1","Makefile",12,1,null],["blind","B1","Makefile",13,1,"paired"]]' <<<"$(devjson 1)" >/dev/null \
  && ok "(j13) Makefile:12 and Makefile:13 merge into one [lane+blind] finding; the URL blocker has no site and is added as [blind]" || bad "(j13) first verdict: $(grep '^- ' "$d/v1.md" | tr '\n' '|')"

# (j14) the plain session cannot start: its status, setup, is in the posted line. new_uuid reads od, called once per
# session in launch order (build, pass 1, plain, review), so an od that fails on its third call fails the plain session's id
fail_od() { # fail_od <k>: an od on the case's PATH that fails on its k-th call and runs the real one otherwise
  mkdir -p "$d/bin"
  printf '%s\n' '#!/usr/bin/env bash' 'n=$(( $(cat "$0.calls" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$0.calls"' \
    "[ \"\$n\" -ne $1 ] || exit 1" 'exec /usr/bin/od "$@"' > "$d/bin/od"
  chmod +x "$d/bin/od"
}
fixture j14; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; fail_od 3
PATH="$d/bin:$PATH" run_case "$d"; expect approved "(j14) the plain session gets no session id"
has_posted 1 -x 'Joined review: no session id for the blind review, so this verdict is the lane review alone.' && [ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null || echo 0)" = 0 ] \
  && join_tail 1 && jq -e '.blind_status == "setup" and .blind == null and .vd.blind == null' <<<"$(devjson 1)" >/dev/null \
  && ok "(j14) a plain session that cannot start posts the lane's verdict alone, and the line's blind_status is setup" || bad "(j14) plain-calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null) dev=$(devjson 1)"
# (j17) the plain session's flags cannot be built: args fails after some output in round 1, and ends well with none in round 2
fixture j17; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; mkdir -p "$d/bin"
cat > "$d/bin/bash" <<'EOF'
#!/bin/bash
case "$*" in */"plain-review.sh args "*/plain-1.1.request) echo --permission-mode; exit 1 ;; */"plain-review.sh args "*/plain-2.*.request) exit 0 ;; esac
exec /bin/bash "$@"
EOF
chmod +x "$d/bin/bash"
PATH="$d/bin:$PATH" run_case "$d"; expect approved "(j17) two rounds without the flags of the plain session"
[ "$(cat "$FAKE_GH/plain-calls" 2>/dev/null || echo 0)" = 0 ] && [ "$(devjson 1 | jq -r .blind_status) $(devjson 2 | jq -r .blind_status)" = "setup setup" ] \
  && has_posted 2 "^Joined review: the blind review's flags could not be written" \
  && ok "(j17) flags that are cut short or empty start no plain session, and its status is setup" || bad "(j17) plain-calls=$(cat "$FAKE_GH/plain-calls" 2>/dev/null) $(devjson 1) $(devjson 2)"
# (j15) pass 1 cannot start, so the plain session never launches: its status is not-started. The round is a miss and
# posts nothing, so the token is read from the run's state; the re-spawned round posts with status ok
fixture j15; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; fail_od 2
PATH="$d/bin:$PATH" run_case "$d"; expect approved "(j15) pass 1 gets no session id, then the round is re-spawned"
[ "$(cat "$(SD)/plain-1.1.status" 2>/dev/null)" = not-started ] && grep -q 'pass 1 did not start' <<<"$OUT" \
  && join_tail 1 && jq -e '.blind_status == "ok"' <<<"$(devjson 1)" >/dev/null \
  && ok "(j15) a plain session that never launched is not-started, and the re-spawned round's line says ok" || bad "(j15) status=$(cat "$(SD)/plain-1.1.status" 2>/dev/null) dev=$(devjson 1)"
# (j16) t0 is the round's start, not the review session's: a pass 1 that takes 2s leaves t0 at or before pass 1's own start
fixture j16; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_PLAIN_PLAN"; printf 'pass1-wait\n' > "$d/pass1-plan"
FAKE_PASS1_PLAN="$d/pass1-plan" run_case "$d"; expect approved "(j16) a slow pass 1"
p1s="$(cat "$(SD)/pass1-1.1.start" 2>/dev/null)"; rvs="$(cat "$(SD)/review-1.1.start" 2>/dev/null)"
[ -n "$p1s" ] && [ $((rvs - p1s)) -ge 2 ] && jq -e --argjson p "$p1s" '.t0 <= $p' <<<"$(devjson 1)" >/dev/null \
  && ok "(j16) the line's t0 is taken at the round's start, before pass 1 ran" || bad "(j16) t0=$(devjson 1 | jq -r .t0) pass1-start=$p1s review-start=$rvs"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
