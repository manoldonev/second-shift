#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-ci-selftest.sh — run.sh scenario slice: the PR's CI. The one-word value in the run block, the failing checks the
# build and the review session get, and what a failing check does to an approve. The run's own second-shift/review
# status is its verdict, not the repo's CI, so every read leaves it out.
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

# (ci3) a commit status of another context, here a failing deploy preview, is the repo's own check and still counts
fixture ci3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
echo 'deployer 0000000 -f state=failure -f context=deploy/preview -f description=the preview failed' > "$FAKE_GH/statuses"
run_case "$d" --max-rounds 1; expect rounds-spent "(ci3) an approve with a failing deploy status, in the last round"
ci_word ci3 red
detail() { grep "\[run\] terminal: $1 — " <<<"$OUT"; }
grep -qF 'its CI is red: deploy/preview' <<<"$(detail rounds-spent)" && ok "(ci3) the rounds-spent message names the check" || bad "(ci3) detail: $(detail rounds-spent)"

MAC='selftests (macos, bash 3.2)'; MAC_URL='https://github.com/o/r/actions/runs/9/job/555'
check() { # check <name> <state> <bucket> <link>: one more check on the PR
  jq -cn --arg n "$1" --arg s "$2" --arg b "$3" --arg l "$4" '{name:$n,state:$s,bucket:$b,link:$l}' >> "$FAKE_GH/ci-checks"
}
mac_red() { check "$MAC" FAILURE fail "$MAC_URL"; { for i in $(seq 1 400); do echo "2026-12-21T10:00:00Z log line $i."; done; } > "$FAKE_GH/job-log-555"; }
p() { cat "$FAKE_GH/prompt-$1.txt" 2>/dev/null; }
ci_log_path() { sed -n 's/^The full logs are in \(.*\.log\), each one under.*/\1/p' <<<"$1"; }

# (ci4) a relaunch on an open PR: the first build prompt carries every failing check, with a log where one can be had
fixture ci4; printf 'build-pr\nreview-needs-work\nbuild-push-ci-green\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d" --max-rounds 1; expect rounds-spent "(ci4) the first launch leaves an open PR"
! grep -q '## Failing CI checks' <<<"$(p 1)" && ok "(ci4) with no PR open, nothing is read" || bad "(ci4) prompt-1 carries a CI section"
mac_red; check optional-lint TIMED_OUT fail 'https://github.com/o/r/actions/runs/9/job/556'; check CodeQL FAILURE fail 'https://github.com/o/r/runs/557'
run_case "$d" --resume; expect approved "(ci4) the relaunch goes on"
P="$(p 3)"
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
[ ! -e "$FAKE_GH/pr-body.md" ] && ok "(ci5) the early PR lookup writes no run block" || bad "(ci5) the PR body was rewritten"

# (ci6) an early PR lookup that fails, or finds two PRs, reads no CI and starts the build
fixture ci6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; touch "$FAKE_GH/pr-list-fail-once"; run_case "$d"; expect approved "(ci6) a failed early PR lookup does not stop the run"
grep -qF 'could not be listed' <<<"$OUT" && ok "(ci6) the failed lookup is logged" || bad "(ci6) log: $(grep 'ci: ' <<<"$OUT")"
fixture ci6b; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; printf '7\n8\n' > "$FAKE_GH/prs"; run_case "$d"; expect approved "(ci6b) two open PRs before the build do not stop it"
grep -qF '2 open PRs' <<<"$OUT" && ok "(ci6b) the second PR is logged" || bad "(ci6b) log: $(grep 'ci: ' <<<"$OUT")"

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
fixture ci9b; check slow-suite IN_PROGRESS pending ''; check old-run CANCELLED cancel ''; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ci9b) a pending and a cancelled check hold no approve back"
ci_word ci9b pending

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

# (ci12) the first round of a launch gets its review even when its build pushes nothing on a CI red
fixture ci12; printf 'build-pr\nreview-needs-work\nbuild-nothing\nreview-approve\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(ci12) the first launch leaves an open PR"
mac_red; run_case "$d" --resume; expect no-progress "(ci12) the relaunch stops after its first review"
[ "$(cat "$FAKE_GH/calls" 2>/dev/null)" = 5 ] && grep -qF '## CI on the PR' <<<"$(p 4)" && ok "(ci12) round 1 was reviewed before the stop" || bad "(ci12) calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"

# (ci13) a gh that does not know --allow-escape-sequences still gets the build the log, and its failed download logs the HTTP error
fixture ci13; touch "$FAKE_GH/gh-old"; mac_red; check optional-lint FAILURE fail 'https://github.com/o/r/actions/runs/9/job/556'
printf 'build-pr\nreview-needs-work\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect no-progress "(ci13) a CI-red head on an older gh"
P="$(p 3)"; L="$(ci_log_path "$P")"; FULL="$(tar -xOf "$(SD)/scratch.tar" "./${L##*/}" 2>/dev/null)"
grep -qF 'log line 400.' <<<"$P" && [ -n "$L" ] && grep -qF 'log line 1.' <<<"$FULL" \
  && ok "(ci13) the prompt carries the log's end and names the full log" || bad "(ci13) log: '$L' $(grep 'ci: ' <<<"$OUT")"
grep -qF 'ci: no log for optional-lint (job 556): gh: Not Found (HTTP 404)' <<<"$OUT" && ! grep -qF 'unknown flag' <<<"$OUT" \
  && ok "(ci13) a failed download logs the HTTP error, not the unknown flag" || bad "(ci13) download log: $(grep 'ci: ' <<<"$OUT")"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
