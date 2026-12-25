#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-ci-selftest.sh — run.sh scenario slice: the PR's CI. The one-word value in the run block, the failing checks the
# build and the review session get, and what a failing check does to an approve. The run's own second-shift/review
# and second-shift/risk statuses are its verdict and its risk level, not the repo's CI, so every read leaves them out.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-ci-selftest] the PR's CI: the word, the build, the review session and the approve"

checks() { "$T/bin/gh" pr checks 7 --json name,state; }
ci_word() { # ci_word <case> <word>: the summary, the Outcome line, the table row and the log line all carry <word>
  local B="$FAKE_GH/pr-body.md"
  grep -q "· CI $2 · " "$B" && grep -q "^Outcome: .* CI: $2\. " "$B" && grep -q "^| .* | $2 |\$" "$B" && grep -q "ci: $2 (read once" <<<"$OUT" \
    && ok "($1) the run block and the log read CI $2" || bad "($1) CI word: $(grep -E 'CI|^\| ' "$B" | tr '\n' '|' | cut -c1-300) log: $(grep 'ci: ' <<<"$OUT")"
}

# (ci1) a needs-work run on a head whose only check is the failing status the run posted
fixture ci1; printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(ci1) needs-work, then the rounds are spent"
[ "$(checks | jq -c .)" = '[{"name":"second-shift/review","state":"FAILURE"}]' ] \
  && ok "(ci1) the head's only check is the run's own failing review status" || bad "(ci1) pr checks: $(checks)"
ci_word ci1 none

# (ci2) an approved run on a head whose only check is the passing status the run posted
fixture ci2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci2) an approved run"
[ "$(checks | jq -c .)" = '[{"name":"second-shift/review","state":"SUCCESS"}]' ] \
  && ok "(ci2) the head's only check is the run's own passing review status" || bad "(ci2) pr checks: $(checks)"
ci_word ci2 none

# (ci2r) the run's own risk status is no CI check either
fixture ci2r; printf 'build-pr\nreview-approve-risk-low\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci2r) an approved run with a risk level"
[ "$(checks | jq -c 'map(.name) | sort')" = '["second-shift/review","second-shift/risk"]' ] \
  && ok "(ci2r) the head's only checks are the run's own two statuses" || bad "(ci2r) pr checks: $(checks)"
ci_word ci2r none

detail() { grep "\[run\] terminal: $1 — " <<<"$OUT"; }
calls() { cat "$FAKE_GH/calls" 2>/dev/null; }
reruns() { cat "$FAKE_GH/rerun-asks" 2>/dev/null | tr '\n' ' '; }   # the run id of every restart asked for, in order
left_open() { # left_open <case> <check> <reason>: approved with no further session; the detail line and the run block both name the check and the reason
  local s="$2 ($3"
  [ "$RC" -eq 0 ] && [ "$(calls)" = 2 ] && grep -qF -- "$s" <<<"$(detail approved)" && grep -qF -- "$s" "$FAKE_GH/pr-body.md" \
    && ok "($1) the detail line and the run block name $2 and the reason" || bad "($1) rc=$RC calls=$(calls) detail: $(detail approved) block: $(grep '^CI was red' "$FAKE_GH/pr-body.md")"
}

# (ci3) a commit status of another context, here a failing deploy preview, is the repo's own check and still counts, but no
# job is behind it: the approve stands and nothing is waited for
fixture ci3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
echo 'deployer 0000000 -f state=failure -f context=deploy/preview -f description=the preview failed' > "$FAKE_GH/statuses"
run_case "$d"; expect approved "(ci3) an approve with a failing deploy status"
ci_word ci3 red
left_open ci3 deploy/preview 'it has no GitHub Actions job to restart'
! grep -qF 'waiting up to' <<<"$OUT" && [ -z "$(reruns)" ] && ok "(ci3) nothing is restarted or waited for" || bad "(ci3) reruns: $(reruns) log: $(grep 'ci: ' <<<"$OUT")"

MAC='selftests (macos, bash 3.2)'; MAC_URL='https://github.com/o/r/actions/runs/9/job/555'
check() { # check <name> <state> <bucket> <link>: one more check on the PR
  jq -cn --arg n "$1" --arg s "$2" --arg b "$3" --arg l "$4" '{name:$n,state:$s,bucket:$b,link:$l}' >> "$FAKE_GH/ci-checks"
}
mac_red() { check "$MAC" FAILURE fail "$MAC_URL"; { for i in $(seq 1 400); do echo "2026-12-21T10:00:00Z log line $i."; done; } > "$FAKE_GH/job-log-555"; }
p() { cat "$FAKE_GH/prompt-$1.txt" 2>/dev/null; }
ci_log_path() { sed -n 's/^The full logs are in \(.*\.log\), each one under.*/\1/p' <<<"$1"; }

# (ci4) a relaunch on an open PR: the first build prompt carries every failing check, with a log where one can be had
# although the base moved into the branch's file between the launches: the rebase pushes a head that has no CI result yet
FIXTURE_FILES=work.txt FIXTURE_BODY=$'a\nb\nc\nd\ne' fixture ci4; printf 'build-pr\nreview-needs-work-move-base\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d" --max-rounds 1; expect rounds-spent "(ci4) the first launch leaves an open PR"
! grep -q '## Failing CI checks' <<<"$(p 1)" && ok "(ci4) with no PR open, nothing is read" || bad "(ci4) prompt-1 carries a CI section"
mac_red; check optional-lint TIMED_OUT fail 'https://github.com/o/r/actions/runs/9/job/556'; check CodeQL FAILURE fail 'https://github.com/o/r/runs/557'
old="$(git -C "$d/origin.git" rev-parse second-shift/42 2>/dev/null)"
mkdir -p "$d/hooks"; printf '#!/usr/bin/env bash\nrm -f "%s"\n' "$FAKE_GH/ci-checks" > "$d/hooks/post-receive"; chmod +x "$d/hooks/post-receive"; git -C "$d/origin.git" config core.hooksPath "$d/hooks"
run_case "$d" --resume; expect approved "(ci4) the relaunch goes on"
P="$(p 3)"
grep -q 'staleness: .*rebased cleanly onto' <<<"$OUT" && grep -qF "These checks ran on the older head $old." <<<"$P" \
  && ok "(ci4) the prompt names the older head that the failing checks ran on" || bad "(ci4) older head $old: $(grep 'staleness' <<<"$OUT") $(grep 'older head' <<<"$P")"
grep -qF "It reviewed the head $old. The branch has moved past that head." <<<"$P" && grep -qF -- '- [blocker] B1 fake finding' <<<"$P" \
  && ok "(ci4) the findings name the reviewed head and say that the branch moved" || bad "(ci4) findings: $(grep -A3 '^## Review findings' <<<"$P")"
grep -qxF -- "- $MAC — $MAC_URL" <<<"$P" && grep -qxF -- '- optional-lint — https://github.com/o/r/actions/runs/9/job/556' <<<"$P" && grep -qxF -- '- CodeQL — https://github.com/o/r/runs/557' <<<"$P" \
  && ok "(ci4) the first build gets each failing check with its link" || bad "(ci4) prompt-3 CI section: $(grep -A8 '## Failing CI checks' <<<"$P")"
grep -qF 'log line 400.' <<<"$P" && ! grep -qF 'log line 200.' <<<"$P" && ok "(ci4) the prompt carries the end of the log only" || bad "(ci4) the log excerpt is wrong"
L="$(ci_log_path "$P")"; FULL="$(tar -xOf "$(SD)/scratch.tar" "./${L##*/}" 2>/dev/null)"
[ "${L%/*}" = "$(grep -- '-scratch\.' "$FAKE_GH/live-dirs-3.txt" 2>/dev/null)" ] && grep -qF 'log line 1.' <<<"$FULL" \
  && ok "(ci4) the prompt names the full log in the scratch directory" || bad "(ci4) full log: '$L'"
grep -qF 'ci: no log for optional-lint (job 556): gh: Not Found (HTTP 404)' <<<"$OUT" && ! grep -qF 'Not Found' <<<"$P" \
  && ok "(ci4) a failed download is logged, and gh's error body is not taken for the log" || bad "(ci4) download log: $(grep 'ci: ' <<<"$OUT")"

# (ci5) a hand-off has no scratch directory: the log is in the state directory, and the PR body stays as it was
fixture ci5; printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(ci5) the first launch leaves an open PR"
mac_red; rm -f "$FAKE_GH/pr-body.md"; run_case "$d" --resume --handoff; expect build-handoff "(ci5) a hand-off on an open PR"
P="$(cat "$(SD)/build-1.1.prompt" 2>/dev/null)"; L="$(ci_log_path "$P")"
grep -qxF -- "- $MAC — $MAC_URL" <<<"$P" && [ "$L" -ef "$(SD)/ci-1.1.log" ] && grep -qF 'log line 1.' "$L" \
  && ok "(ci5) the prompt names the check and a log that outlives the scheduler" || bad "(ci5) log: '$L' in $(SD)"
! grep -qF 'These checks ran on the older head' <<<"$P" && ok "(ci5) with no rebase the prompt names no older head" || bad "(ci5) $(grep 'older head' <<<"$P")"
grep -qF -- '- [blocker] B1 fake finding' <<<"$P" && grep -qF 'build: reply' <<<"$(sed '/^## Failing CI checks$/,$d' <<<"$P")" && grep -qF "It reviewed the head $(git -C "$d/origin.git" rev-parse second-shift/42 2>/dev/null)." <<<"$P" \
  && ok "(ci5) the hand-off gets the last review's findings, the reply instructions and the reviewed head" || bad "(ci5) findings: $(grep -A3 '^## Review findings' <<<"$P")"
[ ! -e "$FAKE_GH/pr-body.md" ] && ok "(ci5) the early PR lookup writes no run block" || bad "(ci5) the PR body was rewritten"

# (ci6) an early PR lookup that fails reads no CI and starts the build
fixture ci6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; touch "$FAKE_GH/pr-list-fail-once"; run_case "$d"; expect approved "(ci6) a failed early PR lookup does not stop the run"
grep -qF 'could not be listed' <<<"$OUT" && ok "(ci6) the failed lookup is logged" || bad "(ci6) log: $(grep 'ci: ' <<<"$OUT")"

# (ci7) a needs-work round on a CI-red head with green local checks: the review session and the next build both see the check
fixture ci7; mac_red; printf 'build-pr\nreview-needs-work\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci7) the check is fixed in round 2"
grep -qxF -- "- $MAC — $MAC_URL" <<<"$(p 3)" && grep -qF 'log line 400.' <<<"$(p 3)" && ok "(ci7) the next build prompt carries the check and its log" || bad "(ci7) prompt-3 lacks the check"
grep -qF 'just before this session: red.' <<<"$(p 2)" && grep -qxF -- "- $MAC — $MAC_URL" <<<"$(p 2)" && grep -qF 'A CI red is not a finding by itself' <<<"$(p 2)" \
  && ok "(ci7) the review session gets the check with its link" || bad "(ci7) prompt-2: $(grep -A4 '## CI on the PR' <<<"$(p 2)")"
grep -qF 'just before this session: none.' <<<"$(p 4)" && ok "(ci7) the next review gets a fresh read" || bad "(ci7) prompt-4: $(grep -A4 '## CI on the PR' <<<"$(p 4)")"
[ -s "$FAKE_GH/pass1-prompt-1.txt" ] && [ -s "$FAKE_GH/plain-prompt-1.txt" ] && ! grep -qF -e "$MAC" -e 'CI on the PR' "$FAKE_GH/pass1-prompt-1.txt" "$FAKE_GH/plain-prompt-1.txt" \
  && ok "(ci7) pass 1 and the plain review get no CI state" || bad "(ci7) a blind prompt carries the CI state, or is missing"

# (ci8) an approve on a CI-red head starts the next round, whose build gets the check
fixture ci8; mac_red; printf 'build-pr\nreview-approve\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci8) approved once CI is green"
[ "$(cat "$FAKE_GH/calls" 2>/dev/null)" = 4 ] && grep -qxF -- "- $MAC — $MAC_URL" <<<"$(p 3)" && grep -qF 'after 2 round(s)' <<<"$(detail approved)" \
  && ok "(ci8) the held approve costs one round and the build gets the check" || bad "(ci8) calls=$(cat "$FAKE_GH/calls" 2>/dev/null) $(detail approved)"
fixture ci8b; mac_red; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_COST=30 RUN_COST_CEILING=60 run_case "$d"; expect cost-spent "(ci8b) a held approve past the cost ceiling stops the run"
grep -qF "its CI is red: $MAC" <<<"$(detail cost-spent)" && ok "(ci8b) the message says the head is approved and names the check" || bad "(ci8b) detail: $(detail cost-spent)"

# (ci9) of a failing, a pending and a cancelled check and the run's own failing status, only the failing one reaches the build
fixture ci9; mac_red; check slow-suite IN_PROGRESS pending 'https://github.com/o/r/actions/runs/9/job/601'; check old-run CANCELLED cancel 'https://github.com/o/r/actions/runs/9/job/602'
printf 'build-pr\nreview-needs-work\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci9) a mixed head"
S="$(sed -n '/^## Failing CI checks/,$p' <<<"$(p 3)")"
[ "$(grep -c '^- ' <<<"$S")" -eq 1 ] && grep -qF -- "- $MAC" <<<"$S" && ! grep -qE 'slow-suite|old-run|second-shift/review' <<<"$S" \
  && ok "(ci9) only the failing check reaches the build" || bad "(ci9) section: $(head -n 8 <<<"$S")"

# (ci10) CI that cannot be read is logged with gh's error and is not red
fixture ci10; echo "no checks reported on the 'second-shift/42' branch" > "$FAKE_GH/ci-fail"; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci10) the run goes on when CI cannot be read"
grep -qF "ci: could not be read, so it does not count as red: no checks reported on the 'second-shift/42' branch" <<<"$OUT" && ! grep -q '## Failing CI checks' <<<"$(p 3)" \
  && ok "(ci10) gh's error is logged and the build gets no CI section" || bad "(ci10) log: $(grep 'ci: ' <<<"$OUT")"
ci_word ci10 unavailable

# (ci11) a red the build cannot fix: it pushes nothing, and the run stops with the check's name, after either verdict
for v in needs-work approve; do
  fixture "ci11-$v"; mac_red; printf 'build-pr\nreview-%s\nbuild-nothing\n' "$v" > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect no-progress "(ci11-$v) a build that pushes nothing on a CI-red head"
  grep -qF "Failing CI checks: $MAC." <<<"$(detail no-progress)" && ok "(ci11-$v) the message names the check" || bad "(ci11-$v) detail: $(detail no-progress)"
  grep -qF "for a cause outside this repo's code" <<<"$(p 3)" && grep -qF 'push nothing' <<<"$(p 3)" && ok "(ci11-$v) the build is told when to push nothing" || bad "(ci11-$v) prompt-3 lacks the rule"
done
grep -qF 'Open findings: none, the verdict approves.' <<<"$(detail no-progress)" && grep -q 'state=success' "$FAKE_GH/statuses" 2>/dev/null \
  && ok "(ci11-approve) the approve stays on the PR" || bad "(ci11-approve) detail: $(detail no-progress)"

# (ci13) a gh that does not know --allow-escape-sequences still gets the build the log, and its failed download logs the HTTP error
fixture ci13; touch "$FAKE_GH/gh-old"; mac_red; check optional-lint FAILURE fail 'https://github.com/o/r/actions/runs/9/job/556'
printf 'build-pr\nreview-needs-work\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect no-progress "(ci13) a CI-red head on an older gh"
P="$(p 3)"; L="$(ci_log_path "$P")"; FULL="$(tar -xOf "$(SD)/scratch.tar" "./${L##*/}" 2>/dev/null)"
grep -qF 'log line 400.' <<<"$P" && [ -n "$L" ] && grep -qF 'log line 1.' <<<"$FULL" \
  && ok "(ci13) the prompt carries the log's end and names the full log" || bad "(ci13) log: '$L' $(grep 'ci: ' <<<"$OUT")"
grep -qF 'ci: no log for optional-lint (job 556): gh: Not Found (HTTP 404)' <<<"$OUT" && ! grep -qF 'unknown flag' <<<"$OUT" \
  && ok "(ci13) a failed download logs the HTTP error, not the unknown flag" || bad "(ci13) download log: $(grep 'ci: ' <<<"$OUT")"

# -- a held approve: the failed jobs are restarted once, and the result decides --
MAC_NEW='https://github.com/o/r/actions/runs/9/job/777'   # a restart gives every job of the run a new id
after_rerun() { # after_rerun <name> <state> <bucket> <link>...: the PR's checks once a restart is accepted
  : > "$FAKE_GH/ci-after"
  while [ $# -gt 0 ]; do jq -cn --arg n "$1" --arg s "$2" --arg b "$3" --arg l "$4" '{name:$n,state:$s,bucket:$b,link:$l}' >> "$FAKE_GH/ci-after"; shift 4; done
  echo "cp '$FAKE_GH/ci-after' '$FAKE_GH/ci-checks'" > "$FAKE_GH/on-rerun"
}
block_has() { grep -qF -- "$1" "$FAKE_GH/pr-body.md"; }
reads() { grep -c . "$FAKE_GH/run-reads" 2>/dev/null; }

# (ci14) a flaky check: the run is still going at first, one restart covers both failed jobs, and green ends the run
fixture ci14; mac_red; check summary FAILURE fail 'https://github.com/o/r/actions/runs/9/job/556'; echo '1 in_progress' > "$FAKE_GH/run-next-9"
after_rerun "$MAC" SUCCESS pass "$MAC_NEW" summary SUCCESS pass 'https://github.com/o/r/actions/runs/9/job/778'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci14) a red check that a restart turns green"
[ "$(calls)" = 2 ] && [ "$(reruns)" = '9 ' ] && ok "(ci14) one build, one review session and one restart" || bad "(ci14) calls=$(calls) reruns: $(reruns)"
block_has "CI: $MAC failed once on " && block_has 'and passed after a restart.' && ! grep -qF 'CI was red' <<<"$(detail approved)" \
  && ok "(ci14) the run block says that the check passed after a restart" || bad "(ci14) block: $(grep '^CI' "$FAKE_GH/pr-body.md") $(detail approved)"
grep -qF "ci: red on the approved head — $MAC; summary; waiting up to 1800s" <<<"$OUT" && ok "(ci14) the log names the checks and the limit" || bad "(ci14) log: $(grep 'ci: ' <<<"$OUT")"

# (ci15) the restart fails again: the next build gets the check with the new job's link and log, and every other red one
fixture ci15; mac_red; { for i in $(seq 1 400); do echo "second attempt line $i."; done; } > "$FAKE_GH/job-log-777"
after_rerun "$MAC" FAILURE fail "$MAC_NEW" CodeQL FAILURE fail 'https://github.com/o/r/runs/557'
printf 'build-pr\nreview-approve\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci15) a check that fails again is fixed in round 2"
[ "$(reruns)" = '9 ' ] && [ "$(calls)" = 4 ] && ok "(ci15) one restart, then one more round" || bad "(ci15) calls=$(calls) reruns: $(reruns)"
grep -qxF -- "- $MAC — $MAC_NEW" <<<"$(p 3)" && grep -qF 'second attempt line 400.' <<<"$(p 3)" && grep -qF -- '- CodeQL — ' <<<"$(p 3)" \
  && ok "(ci15) the build gets every red check of the last read, with the new log" || bad "(ci15) prompt-3: $(grep -A6 '## Failing CI checks' <<<"$(p 3)")"

# (ci16) no result to act on: the restart is refused, or it does not finish in time
fixture ci16; mac_red; echo 'gh: Resource not accessible by personal access token (HTTP 403)' > "$FAKE_GH/rerun-fail"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci16) a refused restart"
left_open ci16 "$MAC" 'the restart was refused: gh: Resource not accessible by personal access token (HTTP 403)'
[ "$(reruns)" = '9 ' ] && ok "(ci16) a refusal is not retried" || bad "(ci16) reruns: $(reruns)"
fixture ci16b; mac_red; echo in_progress > "$FAKE_GH/rerun-status-9"; after_rerun "$MAC" IN_PROGRESS pending "$MAC_NEW"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_LANE_TIMEOUT=3 run_case "$d"; expect approved "(ci16b) a restart past the limit"
left_open ci16b "$MAC" 'its workflow run did not finish within 3s (RUN_LANE_TIMEOUT)'

# (ci17) nothing is restarted before an approve, a head is restarted once, and a relaunch counts the earlier restart
fixture ci17; mac_red; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\nbuild-nothing\nreview-approve\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d" --max-rounds 1; expect rounds-spent "(ci17) needs-work on a red head"
[ -z "$(reruns)" ] && ok "(ci17) needs-work restarts nothing" || bad "(ci17) reruns: $(reruns)"
run_case "$d" --resume --max-rounds 1; expect rounds-spent "(ci17) an approve on a red head, in the last round"
[ "$(reruns)" = '9 ' ] && grep -qF "its CI is red: $MAC" <<<"$(detail rounds-spent)" && ok "(ci17) the approve restarts the run once" || bad "(ci17) reruns: $(reruns) $(detail rounds-spent)"
run_case "$d" --resume; expect approved "(ci17) a relaunch that approves the same head"
[ "$(reruns)" = '9 ' ] && [ "$(calls)" = 8 ] && grep -qxF -- "- $MAC — $MAC_URL" <<<"$(p 7)" \
  && ok "(ci17) the relaunch restarts nothing and the next build gets the check" || bad "(ci17) calls=$(calls) reruns: $(reruns)"
[ -n "$(p 5)" ] && ! grep -q '^## Review findings$' <<<"$(p 5)" && grep -qxF -- "- $MAC — $MAC_URL" <<<"$(p 5)" \
  && ok "(ci17) after an approve the relaunch's first build gets the check and no findings, although an older launch read a needs-work" || bad "(ci17) prompt-5: $(grep -A3 -E '^## (Review findings|Failing CI)' <<<"$(p 5)")"

# (ci18) an approve on a head with no failing check waits for nothing, in the same run as one that does
fixture ci18; mac_red
{ jq -cn '{name:"lint",state:"SUCCESS",bucket:"pass",link:"https://github.com/o/r/actions/runs/12/job/1"}'
  jq -cn '{name:"slow-suite",state:"IN_PROGRESS",bucket:"pending",link:"https://github.com/o/r/actions/runs/12/job/2"}'
  jq -cn '{name:"old-run",state:"CANCELLED",bucket:"cancel",link:"https://github.com/o/r/actions/runs/12/job/3"}'; } > "$FAKE_GH/ci-checks-next"
printf 'build-pr\nreview-approve\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci18) the second head has no failing check"
[ "$(reruns)" = '9 ' ] && ! grep -qx 12 "$FAKE_GH/run-reads" && [ "$(reads)" = 2 ] && [ "$(grep -cF 'waiting up to' <<<"$OUT")" = 1 ] \
  && ok "(ci18) only the first head's approve restarts, reads a run and waits" || bad "(ci18) reruns: $(reruns) reads: $(reads) log: $(grep 'ci: ' <<<"$OUT")"
ci_word ci18 pending

# (ci19) mixed results: a cancelled restart, and a green one beside a red commit status
fixture ci19; mac_red; after_rerun "$MAC" CANCELLED cancel "$MAC_NEW"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci19) a restarted job that is cancelled"
left_open ci19 "$MAC" 'its restarted job was cancelled'
fixture ci19b; mac_red; check deploy/preview FAILURE fail 'https://preview.test/1'; after_rerun "$MAC" SUCCESS pass "$MAC_NEW" deploy/preview FAILURE fail 'https://preview.test/1'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci19b) only a check with no job stays red"
left_open ci19b deploy/preview 'it has no GitHub Actions job to restart'
! grep -qF "$MAC" <<<"$(detail approved)" && block_has "CI: $MAC failed once on " && ok "(ci19b) the check that turned green is not named as red" || bad "(ci19b) detail: $(detail approved)"

# (ci20) failed reads: the first one of a run is a refusal, a later one is tried again, and CI unreadable after the wait starts no build
fixture ci20; mac_red; echo fail > "$FAKE_GH/run-next-9"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci20) a run that cannot be read"
left_open ci20 "$MAC" 'no restart, its workflow run could not be read: gh: Server Error (HTTP 502)'
fixture ci20b; mac_red; printf '1 in_progress\nfail\n' > "$FAKE_GH/run-next-9"; after_rerun "$MAC" SUCCESS pass "$MAC_NEW"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci20b) a later failed read"
[ "$(reruns)" = '9 ' ] && block_has 'and passed after a restart.' && ok "(ci20b) the read is tried again and the restart goes on" || bad "(ci20b) reruns: $(reruns) $(detail approved)"
fixture ci20c; mac_red; echo "echo 'HTTP 502: Bad Gateway' > '$FAKE_GH/ci-fail'" > "$FAKE_GH/on-rerun"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci20c) CI that cannot be read after the wait"
left_open ci20c "$MAC" 'CI could not be read after the restart'

# (ci21) a head that moves during the wait starts no build. Moved before the restart, it is not restarted either: that could
# cancel the new head's CI
push_head() { echo "git clone -q -b second-shift/42 '$d/origin.git' '$d/other' 2>/dev/null; git -C '$d/other' commit -q --allow-empty -m moved; git -C '$d/other' push -q origin second-shift/42 2>/dev/null"; }
fixture ci21; mac_red; push_head > "$FAKE_GH/on-rerun"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci21) a head that moves after the restart"
left_open ci21 "$MAC" 'the head moved from '
fixture ci21b; mac_red; echo '1 in_progress' > "$FAKE_GH/run-next-9"
cat > "$T/bin/gh-moves" <<'EOF'
#!/usr/bin/env bash
# the lib's fake gh; the head moves at the first read of a workflow run
case "${2:-}" in */actions/runs/9) [ -f "$FAKE_GH/moved" ] || { touch "$FAKE_GH/moved"; bash "$FAKE_GH/push-head" >/dev/null 2>&1; } ;; esac
exec "$(dirname "$0")/gh" "$@"
EOF
chmod +x "$T/bin/gh-moves"; push_head > "$FAKE_GH/push-head"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_GH="$T/bin/gh-moves" run_case "$d"; expect approved "(ci21b) a head that moves before the restart"
left_open ci21b "$MAC" 'the head moved from '
[ -z "$(reruns)" ] && ok "(ci21b) the old head's run is not restarted" || bad "(ci21b) reruns: $(reruns)"

# (ci22) a check of another workflow run that turns red during the wait is restarted too
fixture ci22; mac_red; LATE='https://github.com/o/r/actions/runs/10/job/600'
after_rerun "$MAC" SUCCESS pass "$MAC_NEW" late FAILURE fail "$LATE"; cp "$FAKE_GH/ci-after" "$FAKE_GH/ci-after-9"
after_rerun "$MAC" SUCCESS pass "$MAC_NEW" late SUCCESS pass 'https://github.com/o/r/actions/runs/10/job/601'; mv "$FAKE_GH/ci-after" "$FAKE_GH/ci-after-10"
echo "cp '$FAKE_GH/ci-after-'\$1 '$FAKE_GH/ci-checks'" > "$FAKE_GH/on-rerun"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci22) a second check turns red during the wait"
[ "$(reruns)" = '9 10 ' ] && [ "$(calls)" = 2 ] && block_has 'CI: late failed once on ' && ok "(ci22) each run is restarted once" || bad "(ci22) calls=$(calls) reruns: $(reruns)"

# (ci23) a stop signal during the wait ends the run at once: it lands in the pause of 8 seconds between the fourth look and the fifth
fixture ci23; mac_red; echo in_progress > "$FAKE_GH/rerun-status-9"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
if [ "$CASE_ON" -eq 1 ]; then
  ( cd "$d/main" && exec bash "$RUN" 42 > "$d/run.log" 2>&1 ) & rp=$!
  for _ in $(seq 1 600); do { [ "$(reads)" = 4 ] || ! kill -0 "$rp" 2>/dev/null; } && break; sleep 0.1; done
  kill -TERM "$rp" 2>/dev/null; t0=$SECONDS; wait "$rp" 2>/dev/null; rc=$?
  [ "$rc" -eq 143 ] && [ $((SECONDS-t0)) -le 5 ] && [ "$(reads)" = 4 ] && ok "(ci23) TERM during the wait exits 143 at once" || bad "(ci23) rc=$rc after $((SECONDS-t0))s, reads=$(reads): $(tail -n 3 "$d/run.log" | tr '\n' '|')"
fi

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
