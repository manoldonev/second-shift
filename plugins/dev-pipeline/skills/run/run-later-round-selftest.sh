#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); an expected line holds literal backticks
# run-later-round-selftest.sh — run.sh scenario slice: a later review. Once a launch has read a lane verdict on the PR,
# each review gets that verdict's reviewed sha and the lines changed since, in its prompt and in the join; the first
# review of the first launch gets neither.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-later-round-selftest] a later review gates only what changed since the last reviewed head"

posted() { awk -v k="$1" '$0 == "<!-- end of comment -->" { c++; next } c == k - 1' "$FAKE_GH/pr-comment-bodies" 2>/dev/null; }   # the k-th body the scheduler posted
devjson() { posted "$1" | sed -n 's/^<!-- plain-vs-lane: \(.*\) -->$/\1/p'; }   # the join's machine-readable line
above() { posted "$1" | sed '/^lane vs blind: /,$d'; }   # the k-th body without the join's lines
reviewed() { posted "$1" | sed -n '2s/^reviewed: //p'; }

# (lr2) round 1 gets needs-work and round 2's build pushes nothing: the run stops before the checks and a review run again
# on the head that verdict reviewed. A --resume is a new launch, and its first round is reviewed though its build pushes nothing.
fixture lr2; printf 'build-pr\nreview-needs-work-mixed\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect no-progress "(lr2) the round-2 build left the head at the sha round 1's verdict reviewed"
if [ "$CASE_ON" -eq 1 ]; then
  sd1="$(SD)"; s1="$(reviewed 1)"; tline="$(grep '\[run\] terminal: no-progress — ' <<<"$OUT")"
  [ "$RC" -eq 1 ] && [ "$(cat "$FAKE_GH/calls")" -eq 3 ] && [ "$(cat "$FAKE_GH/pass1-calls")" -eq 1 ] \
    && [ "$(cat "$FAKE_GH/plain-calls")" -eq 1 ] && [ "$(find "$sd1" -name 'checks-*.log' | wc -l | tr -d ' ')" -eq 1 ] && [ -n "$s1" ] \
    && ok "(lr2) exit 1, and round 2 runs no check, no pass 1, no plain session and no review" \
    || bad "(lr2) rc=$RC calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) plain=$(cat "$FAKE_GH/plain-calls" 2>/dev/null) checks=$(find "$sd1" -name 'checks-*.log' | tr '\n' ' ')"
  want="the verdict at https://x/pr/7#verdict reviewed $s1. Open findings: B1 src/a.ts:3 — mixed blocker; N1 src/a.ts:9 — mixed note. Edit the ticket or push a fix, then --resume, or run /dev-pipeline:review 7 to weigh a rebuttal."
  left="round 2's build left PR #""7 at $s1, and $want"
  grep -qF -- "$want" <<<"$tline" && grep -qF -- "no-progress: $left" "$FAKE_GH/pr-body.md" && grep -qF -- "no-progress — $left" "$FAKE_GH/issue-comments" \
    && ok "(lr2) the detail names the verdict, each open finding's id and first sentence, and the recovery, in the log, the run block and the closing comment" \
    || bad "(lr2) detail: $tline | block: $(grep 'no-progress' "$FAKE_GH/pr-body.md" 2>/dev/null | head -n 1)"
fi
printf 'build-nothing\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
export FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-approve\nplain-blocker-new\n' > "$FAKE_PLAIN_PLAN"
run_case "$d" --resume; expect approved "(lr2) the resumed launch's round 1 builds nothing and is reviewed"
unset FAKE_PLAIN_PLAN
[ "$CASE_ON" -eq 0 ] || { [ "$(cat "$FAKE_GH/calls")" -eq 2 ] && [ "$(cat "$FAKE_GH/pass1-calls")" -eq 2 ] && [ "$(reviewed 2)" = "$s1" ] \
  && ok "(lr2) the resumed round 1 reviews the head the earlier launch's verdict reviewed" \
  || bad "(lr2) resume: calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) reviewed=$(reviewed 2) s1=$s1"; }
[ "$CASE_ON" -eq 0 ] || { P="$(cat "$FAKE_GH/prompt-1.txt")"; F="$(sed -n '/^## Review findings$/,$p' <<<"$P")"
  grep -qF -- '- [blocker] B1 src/a.ts:3 — mixed blocker' <<<"$F" && grep -qF -- '- [note] N1 src/a.ts:9 — mixed note' <<<"$F" && ! grep -q '^lane vs blind: ' <<<"$F" \
    && grep -qF "It reviewed the head $s1." <<<"$F" && ! grep -qF 'moved past that head' <<<"$F" \
    && ok "(lr2) the resumed launch's first build gets the stored findings without the join's lines, and the head they reviewed" || bad "(lr2) findings: $(head -n 20 <<<"$F" | tr '\n' '|')"
  grep -qF 'fix each finding, [blocker] or [note], or rebut it' <<<"$P" && grep -qF 'build: reply' <<<"$P" && ! grep -qF 'no-progress' <<<"$P" && grep -qF 'round 1 of ' <<<"$OUT" && ! grep -qF 'round 2 of ' <<<"$OUT" \
    && ok "(lr2) that build gets the review-reply instructions, no promise of a no-progress stop, and the round is still 1" || bad "(lr2) reply text: $(grep -c 'build: reply' <<<"$P") no-progress: $(grep -c 'no-progress' <<<"$P") $(grep 'round [0-9]* of' <<<"$OUT" | tr '\n' '|')"; }
# the earlier launch read round 1's lane verdict: the resumed launch's first review is a later review from the head that
# verdict reviewed, nothing changed since, and the join drops plain's blocker on an unchanged line
[ "$CASE_ON" -eq 0 ] || { set1="$(find "$(SD)" -name 'changed-lines-*' | head -n 1)"; [ "$(SD)" != "$sd1" ] && [ -f "$set1" ] && [ ! -s "$set1" ] \
  && grep -qF "review: a later review — the verdict launch ${sd1##*/} read reviewed $s1; 0 changed range(s) since" <<<"$OUT" \
  && grep -q '^## A later review$' "$FAKE_GH/prompt-2.txt" && grep -qF "The last verdict that a run.sh launch read reviewed the head $s1. " "$FAKE_GH/prompt-2.txt" \
  && [ "$(head -n 1 <<<"$(above 2)")" = 'verdict: approve' ] \
  && jq -e '.v == 6 and [.f[] | select(.src == "blind") | [.class, .fate]] == [["b","dropped-unchanged"]]' <<<"$(devjson 2)" >/dev/null \
  && ok "(lr2) the resumed launch's first review gets the earlier launch's reviewed head, an empty changed-line set and the later-review section; the join drops plain's unchanged-line blocker" \
  || bad "(lr2) resume: sets=$(find "$(SD)" -name 'changed-lines-*' | tr '\n' ' ') review line=$(grep 'review: a ' <<<"$OUT" | tr '\n' '|') dev=$(devjson 2)"; }

# (pe1) the review leaves only edits of files that a lane build may not write: the run ends there, although its rounds and
# its cost are spent too. A hand-off on that PR gets the findings without the unattended build's rule for them
EDITS='.claude/rules/r.md — write `run.sh --resume` there; a person commits it on the PR branch.; .claude/settings.json — the new hook is not listed'
PERSON_RULE='is an edit for a person'
fixture pe1; printf 'build-pr\nreview-needs-work-person\n' > "$FAKE_CLAUDE_PLAN"
FAKE_COST=30 RUN_COST_CEILING=60 run_case "$d" --max-rounds 1; expect manual-edit-open "(pe1) only a person's edits are open"
if [ "$CASE_ON" -eq 1 ]; then
  tline="$(grep '\[run\] terminal: manual-edit-open — ' <<<"$OUT")"
  [ "$RC" -eq 1 ] && [ "$(cat "$FAKE_GH/calls")" -eq 2 ] && [ "$(grep -c 'state=failure' "$FAKE_GH/statuses")" -eq 1 ] && ! grep -q 'state=success' "$FAKE_GH/statuses" && ! grep -q ' ready$' "$FAKE_GH/ready-calls" 2>/dev/null \
    && ok "(pe1) exit 1 after one build and one review, the status is failure and the PR is not marked ready" || bad "(pe1) rc=$RC calls=$(cat "$FAKE_GH/calls") statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
  grep -qF -- "$EDITS" <<<"$tline" && grep -qF -- "run.sh --review-only 7" <<<"$tline" && grep -F 'manual-edit-open: ' "$FAKE_GH/pr-body.md" | grep -qF -- "$EDITS" && grep -qF -- "$EDITS" "$FAKE_GH/issue-comments" \
    && ok "(pe1) the log, the run block and the closing comment name each file with its edit" || bad "(pe1) detail: $tline | block: $(grep 'manual-edit-open' "$FAKE_GH/pr-body.md" 2>/dev/null)"
fi
run_case "$d" --resume --handoff; expect build-handoff "(pe1) a hand-off after that run"
[ "$CASE_ON" -eq 0 ] || { P="$(cat "$(SD)/build-1.1.prompt" 2>/dev/null)"; grep -qF '.claude/rules/r.md:3' <<<"$P" && ! grep -qF "$PERSON_RULE" <<<"$P" \
  && ok "(pe1) the hand-off build gets the finding, and is not told to leave it alone" || bad "(pe1) hand-off prompt: $(grep -c "$PERSON_RULE" <<<"$P")"; }

# (pe2) a finding in the code is open too: the next round runs, and the run ends once only the person's edits are left
fixture pe2; printf 'build-pr\nreview-needs-work-person-mixed\nbuild-push-only\nreview-needs-work-person\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect manual-edit-open "(pe2) a person's edit and a finding in the code, then the edit alone"
[ "$CASE_ON" -eq 0 ] || { [ "$(cat "$FAKE_GH/calls")" -eq 4 ] && grep -qF "$PERSON_RULE" "$FAKE_GH/prompt-3.txt" && ! grep -qF "$PERSON_RULE" "$FAKE_GH/prompt-1.txt" && ! grep -qF 'src/a.ts' <<<"$(grep 'terminal: manual-edit-open — ' <<<"$OUT")" \
  && ok "(pe2) two rounds, and the second build is told to leave the person's edit" || bad "(pe2) calls=$(cat "$FAKE_GH/calls") rule in prompt 3: $(grep -c "$PERSON_RULE" "$FAKE_GH/prompt-3.txt")"; }

# (pe3-*) a site that is no person's file, or not that alone, is work for the build
next_round() { run_case "$d"; expect no-progress "($CASE_CUR) $1"; [ "$CASE_ON" -eq 0 ] || { [ "$(cat "$FAKE_GH/calls")" -eq 3 ] && ok "($CASE_CUR) a second build ran" || bad "($CASE_CUR) calls=$(cat "$FAKE_GH/calls")"; }; }
i=0; for site in '.claude/notes.md:1' '.claude/rules/r.md:1, src/a.ts:3' '.claude/rules/../../src/a.ts:3'; do
  i=$((i+1)); fixture "pe3-$i"; printf 'build-pr\nreview-needs-work-person\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; FAKE_SITE="$site" next_round "$site"
done
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":".claude/plans"}}' fixture pe3-record
printf '.claude/*\n!.claude/plans/\n' > "$d/main/.gitignore" && git -C "$d/main" commit -qam 'track .claude/plans' && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-needs-work-person\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; FAKE_SITE=.claude/plans/main-42-decisions.md:9 next_round "the run's own record under .claude/"

# (pe4) a failing CI check is work for the build too
fixture pe4; touch "$FAKE_GH/ci-red"; printf 'build-pr\nreview-needs-work-person\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; next_round "a person's edits on a CI-red head"
[ "$CASE_ON" -eq 0 ] || { grep -q '^## Failing CI checks$' "$FAKE_GH/prompt-3.txt" && ok "(pe4) that build gets the failing check" || bad "(pe4) prompt 3 has no CI section"; }

# (lr6) after the first launch reads round 1's verdict, seven newer run dirs hold no usable one: an empty verdict.tsv, a
# verdict on another PR, one whose line 3 is a reason: line, one that reviewed a sha the worktree does not hold, a
# handoff dir with no verdict.tsv, one whose line 1 is no verdict line, and one whose line 2 names an abbreviated sha.
# An older launch holds a usable verdict on main's head. The resumed launch's first review takes its baseline from the
# first launch, the newest usable one
fixture lr6; printf 'build-pr\nreview-needs-work-mixed\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect no-progress "(lr6) the first launch stops after it reads round 1's verdict"
if [ "$CASE_ON" -eq 1 ]; then
  s1="$(reviewed 1)"; runs="$d/main/.claude/pipeline-state/run-42"; base="$(git -C "$d/main" rev-parse main)"
  mv "$(SD)" "$runs/20000101T000000Z-1"
  tsv() { mkdir -p "$runs/$1"; printf 'needs-work\t%s\t%s\t9\n' "$(jq -rn --arg b "$3" '$b | @base64')" "$2" > "$runs/$1/verdict.tsv"; }   # tsv <run-id> <url> <body>, as verdict() writes it
  tsv 19991231T235959Z-0 'https://x/pr/7#verdict' "$(printf 'verdict: needs-work\nreviewed: %s\n\n## Findings' "$base")"
  mkdir -p "$runs/20000101T000001Z-2"; : > "$runs/20000101T000001Z-2/verdict.tsv"
  tsv 20000101T000002Z-3 'https://x/pr/8#verdict' "$(printf 'verdict: needs-work\nreviewed: %s\n\n## Findings' "$base")"
  tsv 20000101T000003Z-4 'https://x/pr/7#verdict' "$(printf 'verdict: needs-work\nreviewed: %s\nreason: render-unavailable\n\n## Findings' "$base")"
  tsv 20000101T000004Z-5 'https://x/pr/7#verdict' "$(printf 'verdict: needs-work\nreviewed: %s\n\n## Findings' aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa)"
  mkdir -p "$runs/20000101T000005Z-6"
  tsv 20000101T000006Z-7 'https://x/pr/7#verdict' "$(printf 'verdict: maybe\nreviewed: %s\n\n## Findings' "$base")"
  tsv 20000101T000007Z-8 'https://x/pr/7#verdict' "$(printf 'verdict: needs-work\nreviewed: %s\n\n## Findings' "${base:0:12}")"
fi
printf 'build-nothing\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
run_case "$d" --resume; expect approved "(lr6) the resumed launch's round 1 builds nothing and is reviewed"
[ "$CASE_ON" -eq 0 ] || { grep -qF "review: a later review — the verdict launch 20000101T000000Z-1 read reviewed $s1; 0 changed range(s) since" <<<"$OUT" \
  && grep -q '^## A later review$' "$FAKE_GH/prompt-2.txt" && [ -n "$(find "$(SD)" -name 'changed-lines-*' | head -n 1)" ] \
  && ok "(lr6) the walk skips each newer run dir that holds no usable verdict and seeds the baseline from the newest one that does" \
  || bad "(lr6) review line=$(grep 'review: a ' <<<"$OUT" | tr '\n' '|') s1=$s1"; }

# (lr7) a resume that cannot read the PR's URL, then a resume after every earlier verdict.tsv is emptied while the PR's
# comments still hold both lane verdicts: each first review is a full review, and the log names why
fixture lr7; printf 'build-pr\nreview-needs-work-mixed\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect no-progress "(lr7) the first launch stops after it reads round 1's verdict"
printf 'build-nothing\nreview-needs-work-mixed\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
echo 'HTTP 502: Bad Gateway (https://api.github.com/graphql)' > "$FAKE_GH/pr-url-fail"
run_case "$d" --resume; expect no-progress "(lr7) the resume with no PR URL reviews round 1 and stops on round 2"
rm -f "$FAKE_GH/pr-url-fail"
[ "$CASE_ON" -eq 0 ] || { grep -qF 'review: a full review — no earlier launch read a usable verdict on PR #''7: the PR URL could not be read' <<<"$OUT" \
  && ! grep -q '^## A later review$' "$FAKE_GH/prompt-2.txt" && [ -z "$(find "$(SD)" -name 'changed-lines-*' | head -n 1)" ] \
  && ok "(lr7) with no PR URL the first review is a full review, and the log says the URL could not be read" \
  || bad "(lr7) no URL: review line=$(grep 'review: a ' <<<"$OUT" | tr '\n' '|') sets=$(find "$(SD)" -name 'changed-lines-*' | tr '\n' ' ')"; }
no_findings() { # no_findings <reason>: the first build's prompt has no findings, and the log names the reason
  local line; line="$(grep 'build: no findings of an earlier review for the first build — ' <<<"$OUT")"
  [ -s "$(SD)/build-1.1.prompt" ] && ! grep -q '^## Review findings$' "$(SD)/build-1.1.prompt" && [[ "$line" == *"$1"* ]]
}
no_findings 'the PR URL could not be read' && ok "(lr7) with no PR URL the first build gets no findings, and the log names the reason" || bad "(lr7) no URL: $(grep 'build: ' <<<"$OUT" | tr '\n' '|')"
if [ "$CASE_ON" -eq 1 ]; then
  nv="$(jq 'map(select(.body | startswith("verdict: "))) | length' "$FAKE_GH/comments.json")"
  for f in "$d/main/.claude/pipeline-state/run-42"/*/verdict.tsv; do : > "$f"; done
fi
printf 'build-nothing\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
run_case "$d" --resume; expect approved "(lr7) the resume after the verdict.tsv files are emptied is reviewed"
[ "$CASE_ON" -eq 0 ] || { line="$(grep 'review: a full review — no earlier launch read a usable verdict on PR #''7: ' <<<"$OUT")"
  [ "$nv" -eq 2 ] && [ "$(grep -o ': its verdict.tsv is empty' <<<"$line" | wc -l | tr -d ' ')" -eq 2 ] \
  && ! grep -q '^## A later review$' "$FAKE_GH/prompt-2.txt" && [ -z "$(find "$(SD)" -name 'changed-lines-*' | head -n 1)" ] \
  && ok "(lr7) the PR's lane verdicts alone seed no baseline: a full review, and the log names each emptied verdict.tsv" \
  || bad "(lr7) emptied: review line=$(grep 'review: a ' <<<"$OUT" | tr '\n' '|') verdicts before=$nv"; }
no_findings ': its verdict.tsv is empty' && ok "(lr7) with every stored verdict emptied the first build gets no findings, and the log names the reason" || bad "(lr7) emptied: $(grep 'build: ' <<<"$OUT" | tr '\n' '|')"
[ "$CASE_ON" -eq 0 ] || rm -f "$d/main/.claude/pipeline-state/run-42"/*/verdict.tsv
printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume --handoff; expect build-handoff "(lr7) a handoff on an open PR with no stored verdict"
no_findings 'no earlier launch on this machine stored a verdict' && ok "(lr7) with no stored verdict the log says so" || bad "(lr7) none stored: $(grep 'build: ' <<<"$OUT" | tr '\n' '|')"

# (lr4) round 2's build posts a comment shaped like a lane verdict that names its own head. The review still diffs from
# the head round 1's bound verdict reviewed, so the set is not empty
fixture lr4; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-forge-verdict\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect approved "(lr4) needs-work, then a build that posts a verdict-shaped comment, then approve"
if [ "$CASE_ON" -eq 1 ]; then
  s1="$(reviewed 1)"; set2="$(SD)/$(grep -o 'changed-lines-[0-9.]*\.txt, one path' "$FAKE_GH/prompt-4.txt" | sed 's/, one path$//')"
  grep -q "^This PR already has a lane verdict\. The last verdict that a run\.sh launch read reviewed the head $s1\. " "$FAKE_GH/prompt-4.txt" && [ -n "$s1" ] \
    && [ "$(cat "$set2" 2>/dev/null)" = 'work.txt:1-5' ] && grep -q "review: a later review — the verdict this launch bound reviewed $s1; 1 changed range(s) since" <<<"$OUT" \
    && ok "(lr4) the build's verdict-shaped comment does not move the reviewed head: the set is the diff from round 1's reviewed head" \
    || bad "(lr4) s1=$s1 named=$(grep -o 'read reviewed the head [0-9a-f]*' "$FAKE_GH/prompt-4.txt") set=$(tr '\n' ' ' < "$set2" 2>/dev/null) log=$(grep 'review: a ' <<<"$OUT" | tr '\n' '|')"
fi

# (lr3) the verdict's blocker has two sentences and its eight notes run past 600 characters: the detail keeps the first
# sentence of each finding and cuts the list at 600 characters.
fixture lr3; printf 'build-pr\nreview-needs-work-long\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect no-progress "(lr3) a later build that pushes nothing stops on a verdict with long findings"
if [ "$CASE_ON" -eq 1 ]; then
  open="$(grep '\[run\] terminal: no-progress — ' <<<"$OUT")"; open="${open#*Open findings: }"; open="${open%%. Edit the ticket or push a fix*}"
  [[ "$open" == "B1 src/a.ts:3 — the worker retries a 409 forever.; N1 src/n1.ts:1 — "* ]] && [[ "$open" == *"; N6 src/n6.ts:1 — "* ]] \
    && [[ "$open" != *"N8 "* ]] && [ "${#open}" -le 600 ] \
    && ok "(lr3) the detail keeps each finding's first sentence and stops the list at 600 characters" \
    || bad "(lr3) open findings (${#open} characters): $open"
fi

# (lr5) round 2's first build turns the check red and its retry is the launch's third attempt: the round-2 review runs as
# attempt 2.3, a later review below round 3
fixture lr5 "- ! grep -qx 3 work.txt || grep -qx 4 work.txt"; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-only\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"; expect approved "(lr5) needs-work, a red retry in round 2, then approve"
if [ "$CASE_ON" -eq 1 ]; then
  [ -e "$(SD)/review-2.3.prompt" ] && grep -q '^## A later review$' "$FAKE_GH/prompt-5.txt" \
    && ! grep -q '^This is round [0-9]* of this launch\. From round 3, a new judgment finding' "$FAKE_GH/prompt-5.txt" \
    && ok "(lr5) a round-2 later review on the third attempt carries no fix-line demotion block" \
    || bad "(lr5) review prompts: $(find "$(SD)" -name 'review-*.prompt' | tr '\n' ' ') demotion=$(grep -c 'From round 3, a new judgment finding' "$FAKE_GH/prompt-5.txt")"
fi

# (lr8) a launch saves two verdicts, then a resumed launch reaches round 3. Its rule covers the lines changed since the
# first launch's first verdict, by round, attempt and retry, and since the last one. Three older launches hold bodies
# that review main's head and are each unusable. The same approve draft names three markdown findings of the plain
# review in rounds 2 and 3
fixture lr8; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-only\nreview-needs-work-mixed\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
mdtree() { mkdir -p "$FAKE_GH/tree-$1/docs"; printf '%s\n' "$3" > "$FAKE_GH/tree-$1/docs/$2.md"; }   # mdtree <call> <file> <text>: the call's build writes docs/<file>.md
for f in a b c r; do mdtree 1 "$f" "$f one"; done; mdtree 3 a 'a two'
run_case "$d"; expect no-progress "(lr8) the first launch reads two verdicts and stops"
if [ "$CASE_ON" -eq 1 ]; then
  s1="$(reviewed 1)"; s2="$(reviewed 2)"; runs="$d/main/.claude/pipeline-state/run-42"; base="$(git -C "$d/main" rev-parse main)"
  g="$runs/20000105T000000Z-5"; mv "$(SD)" "$g"
  body() { mkdir -p "$runs/$1"; printf 'verdict: needs-work\nreviewed: %s\n%s\n\n## Findings\n' "$3" "${4:-reviewed-by: second-shift run}" > "$runs/$1/verdict-body-$2.md"; : > "$runs/$1/verdict-check-$2.txt"; }   # body <run-id> <attempt> <sha> [<line 3>]
  mv "$g/verdict-body-1.1.md" "$g/verdict-body-1.9.md"; mv "$g/verdict-check-1.1.txt" "$g/verdict-check-1.9.txt"
  body 20000105T000000Z-5 1.9-retry1 "$s2"; body 20000105T000000Z-5 1.10 "$s2"
  body 20000101T000000Z-1 1.1 "$base"; sed 's|pr/7#|pr/8#|' "$g/verdict.tsv" > "$runs/20000101T000000Z-1/verdict.tsv"
  body 20000102T000000Z-2 1.1 "$base"; : > "$runs/20000102T000000Z-2/verdict.tsv"
  body 20000103T000000Z-3 1.1 "$base" 'reason: render-unavailable'; cp "$g/verdict.tsv" "$runs/20000103T000000Z-3/verdict.tsv"
  body 20000103T000000Z-3 2.2 "$base"; echo 'approve with a note: 1 [note] line(s)' > "$runs/20000103T000000Z-3/verdict-check-2.2.txt"
  body 20000103T000000Z-3 3.3 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
fi
rm -rf "$FAKE_GH"/tree-*; mdtree 3 b 'b two'; mdtree 3 c 'c two'; mdtree 3 r 'r two'; mdtree 5 c 'c three'; mdtree 5 r 'r one'
printf 'build-nothing\nreview-needs-work-mixed\nbuild-push-only\nreview-body\nbuild-push-only\nreview-body\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
export FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-approve\nplain-approve\nplain-approve\nplain-markdown\nplain-markdown\n' > "$FAKE_PLAIN_PLAN"
export FAKE_REVIEW_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nRead the 2 later-round notes in ## Notes.\n\n## Findings\n\nNone.\n\n## Notes\n\n- later-round note: docs/c.md:1 blind B1, blind N1 — the step names no owner (a [blocker] on fix line docs/c.md:1, demoted in round 3)\n- later-round note: docs/r.md:1 blind N2 — a word is repeated (a [note] on fix line docs/r.md:1, demoted in round 3)'
run_case "$d" --resume; expect approved "(lr8) the resumed launch reaches round 3 and approves"
unset FAKE_PLAIN_PLAN FAKE_REVIEW_BODY
if [ "$CASE_ON" -eq 1 ]; then
  fix="$(grep -o 'is in [^ ]*/fix-lines-[0-9.]*\.txt\. ' "$FAKE_GH/prompt-6.txt" | sed 's/^.*\///; s/\. $//')"
  [ -n "$fix" ] && [ "$(grep '^docs/' "$(SD)/$fix")" = "$(printf '%s\n' docs/a.md:1-4 docs/b.md:1-4 docs/c.md:1-4 docs/r.md:1-4)" ] \
    && [ "$(grep '^docs/' "$(SD)/${fix/fix-/changed-}")" = "$(printf '%s\n' docs/c.md:1-4 docs/r.md:1-4)" ] \
    && ! grep -q 'fix-lines-' "$FAKE_GH/prompt-2.txt" "$FAKE_GH/prompt-4.txt" && [ "$(find "$(SD)" -name 'fix-lines-*' | wc -l | tr -d ' ')" -eq 1 ] \
    && ok "(lr8) round 3's set holds the lines changed since the first verdict and a text restored since the last one; the join's set holds the lines changed since the last one alone; rounds 1 and 2 have no wider set" \
    || bad "(lr8) set=$fix: $(tr '\n' ' ' < "$(SD)/$fix" 2>/dev/null) changed=$(tr '\n' ' ' < "$(SD)/${fix/fix-/changed-}" 2>/dev/null) sets=$(find "$(SD)" -name 'fix-lines-*' | tr '\n' ' ')"
  [ -n "$s1" ] && [ "$s1" != "$s2" ] && grep -qF "the first (launch 20000105T000000Z-5, verdict-body-1.9.md) reviewed $s1; " <<<"$OUT" \
    && ok "(lr8) the first verdict is the first body of the oldest usable launch: another PR's launch, an emptied verdict.tsv, a reason: line, a rejected draft and an absent head are skipped" \
    || bad "(lr8) s1=$s1 s2=$s2 base=$base log=$(grep 'round-3 rule' <<<"$OUT")"
  b4="$(above 4)"; b5="$(above 5)"
  [ "$(head -n 1 <<<"$b4")" = 'verdict: needs-work' ] && jq -e '[.f[] | select(.src == "blind") | .fate] | sort == ["B1","N1","N2"]' <<<"$(devjson 4)" >/dev/null \
    && grep -qF 'docs/c.md:1 blind B1, blind N1 — ' <<<"$b4" \
    && ok "(lr8) round 2's join gets no --demoted: the named findings are added and flip the approve" || bad "(lr8) round 2: $(tr '\n' '|' <<<"$b4") dev=$(devjson 4)"
  [ "$(head -n 1 <<<"$b5")" = 'verdict: approve' ] && jq -e '[.f[] | select(.src == "blind") | .fate] == ["demoted","demoted","demoted"]' <<<"$(devjson 5)" >/dev/null \
    && grep -qxF -- '- later-round note: docs/c.md:1 — the step names no owner (a [blocker] on fix line docs/c.md:1, demoted in round 3)' <<<"$b5" && ! grep -q 'blind [BN]' <<<"$b5" \
    && ok "(lr8) round 3's join gets --demoted: the same draft stays an approve, the findings' fate is demoted and the posted notes carry no blind id" || bad "(lr8) round 3: $(tr '\n' '|' <<<"$b5") dev=$(devjson 5)"
fi

# (lr1) round 1 is a full review. Round 2's build rewrites src/a.ts, so plain's findings there are on changed lines and
# gate. Round 3's build touches work.txt alone, so plain's blocker in src/other.ts is on an unchanged line and does not
# gate.
fixture lr1; printf 'build-pr\nreview-needs-work-mixed\nbuild-push-only\nreview-approve\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
export FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-approve\nplain-blocker-agree\nplain-blocker-new\n' > "$FAKE_PLAIN_PLAN"
mkdir -p "$FAKE_GH/tree-3/src"; printf 'a1\na2\na3\na4\na5\na6\n' > "$FAKE_GH/tree-3/src/a.ts"
run_case "$d"; expect approved "(lr1) needs-work, needs-work on changed lines, then approve"
[ "$CASE_ON" -eq 1 ] || { echo "[self-test] $PASS passed, $FAIL failed"; exit 0; }

! grep -q '^## A later review$' "$FAKE_GH/prompt-2.txt" && [ ! -e "$(SD)/changed-lines-1.1.txt" ] \
  && jq -e '.v == 6 and ([.f[] | select(.fate == "dropped-unchanged")] | length) == 0' <<<"$(devjson 1)" >/dev/null && grep -q 'review: a full review — this launch has bound no verdict yet' <<<"$OUT" \
  && ok "(lr1) the first review is a full review: no later-review section, no changed-line set, no row dropped as unchanged in the machine line" \
  || bad "(lr1) round 1: later section=$(grep -c '^## A later review$' "$FAKE_GH/prompt-2.txt") dev=$(devjson 1)"

s1="$(reviewed 1)"; s2="$(reviewed 2)"
setof() { grep -o 'changed-lines-[0-9.]*\.txt, one path' "$FAKE_GH/prompt-$1.txt" | sed 's/, one path$//'; }   # the set the k-th prompt names, in the run's state dir
lead="$(grep '^This PR already has a lane verdict\.' "$FAKE_GH/prompt-4.txt")"; set2="$(SD)/$(setof 4)"; set3="$(SD)/$(setof 6)"
[[ "$lead" == "This PR already has a lane verdict. The last verdict that a run.sh launch read reviewed the head $s1. The lines changed since then are listed in "*"-scratch."*"/changed-lines-"*".txt, one path:first-last range per line: each line of the head within 3 lines of a hunk of 'git -C "*" diff $s1 HEAD'. An empty list means that nothing changed." ]] \
  && grep -q '^In a later review, read the PR.s earlier lane verdicts last' "$FAKE_GH/prompt-4.txt" \
  && [ -n "$s1" ] && grep -qx 'src/a.ts:1-9' "$set2" && grep -qx 'work.txt:1-5' "$set2" && [ "$(grep -c . "$set2")" -eq 2 ] \
  && ok "(lr1) round 2's review is told the sha round 1 reviewed and where the lines changed since are; the set covers the rewritten src/a.ts" \
  || bad "(lr1) round 2: s1=$s1 prompt=$(sed -n '/^## A later review$/,+1p' "$FAKE_GH/prompt-4.txt" | tr '\n' '|') set=$(tr '\n' ' ' < "$set2" 2>/dev/null)"

b2="$(above 2)"; b3="$(above 3)"
[ "$(head -n 1 <<<"$b2")" = 'verdict: needs-work' ] && grep -qx -- '- \[blocker\] B1 \[blind\] src/a.ts:4 — the defect the lane saw' <<<"$b2" \
  && grep -qx -- '- \[note\] N1 \[blind\] src/a.ts:9 — a plain note' <<<"$b2" \
  && jq -e '.vd.lead == "approve" and [.f[] | select(.src == "blind") | .fate] == ["B1","N1"]' <<<"$(devjson 2)" >/dev/null \
  && ok "(lr1) round 2's join gets the set: plain's blocker and note on changed lines are added and flip the approve" || bad "(lr1) round 2 verdict: $(above 2 | grep '^- ' | tr '\n' '|') dev=$(devjson 2)"

grep -q "The last verdict that a run\.sh launch read reviewed the head $s2\. " "$FAKE_GH/prompt-6.txt" && [ -n "$s2" ] && [ "$s2" != "$s1" ] \
  && [ "$(cat "$set3")" = 'work.txt:1-6' ] \
  && ok "(lr1) round 3 narrows against round 2's reviewed sha, the latest verdict, and only work.txt changed since" \
  || bad "(lr1) round 3: s2=$s2 named=$(grep -o 'read reviewed the head [0-9a-f]*' "$FAKE_GH/prompt-6.txt") set=$(tr '\n' ' ' < "$set3" 2>/dev/null)"

demote='^This is round [0-9]* of this launch\. From round 3, a new judgment finding'
[ "$(grep -c "$demote" "$FAKE_GH/prompt-6.txt")" -eq 1 ] && grep -q '^This is round 3 of this launch\. ' "$FAKE_GH/prompt-6.txt" \
  && grep -qF "(a [blocker] on fix line <path:line>, demoted in round 3)" "$FAKE_GH/prompt-6.txt" \
  && [ "$(sed -n '/^This is round 3 of this launch\. /,$p' "$FAKE_GH/prompt-6.txt" | grep -c '^In a later review, read the PR.s earlier lane verdicts last')" -eq 0 ] \
  && ! grep -q "$demote" "$FAKE_GH/prompt-2.txt" && ! grep -q "$demote" "$FAKE_GH/prompt-4.txt" \
  && ok "(lr1) round 3's review prompt carries the fix-line demotion block after the later-review rules, with round 3 in its note form; rounds 1 and 2 do not" \
  || bad "(lr1) demotion block: round3=$(grep -c "$demote" "$FAKE_GH/prompt-6.txt") round1=$(grep -c "$demote" "$FAKE_GH/prompt-2.txt") round2=$(grep -c "$demote" "$FAKE_GH/prompt-4.txt")"

fixset() { grep -o 'is in [^ ]*/fix-lines-[0-9.]*\.txt\. ' "$FAKE_GH/prompt-$1.txt" | sed 's/^.*\///; s/\. $//'; }   # the wider set the k-th prompt names
fix3="$(SD)/$(fixset 6)"
[ "$(cat "$fix3" 2>/dev/null)" = "$(printf '%s\n' src/a.ts:1-9 work.txt:1-6)" ] \
  && grep -qF "the first (launch $(basename "$(SD)"), verdict-body-1.1.md) reviewed $s1; " <<<"$OUT" \
  && ok "(lr1) round 3's demotion block names the lines changed since round 1's verdict, this launch's first; the join's set stays the lines changed since round 2's" \
  || bad "(lr1) wider set $fix3: $(tr '\n' ' ' < "$fix3" 2>/dev/null) log=$(grep 'round-3 rule' <<<"$OUT")"

[ "$(head -n 1 <<<"$b3")" = 'verdict: approve' ] && ! grep -q 'src/other.ts\|\[blind\]' <<<"$b3" \
  && jq -e '[.f[] | select(.src == "blind") | [.class, .fate]] == [["b","dropped-unchanged"]]' <<<"$(devjson 3)" >/dev/null \
  && [ "$(tail -n 1 "$FAKE_GH/statuses" | grep -c 'state=success')" -eq 1 ] \
  && ok "(lr1) round 3's join leaves out plain's blocker on an unchanged line, its fate dropped-unchanged; the approve binds with a success status" \
  || bad "(lr1) round 3 verdict: $(above 3 | tr '\n' '|' | cut -c1-400) dev=$(devjson 3)"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
