#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-ci-selftest.sh — run.sh scenario slice: the one-word CI value in the run block. The run's own
# second-shift/review status is its verdict, not the repo's CI, so the word leaves it out.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-ci-selftest] the CI word in the run block"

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
run_case "$d"; expect approved "(ci3) an approved run with a failing deploy status"
ci_word ci3 red

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
