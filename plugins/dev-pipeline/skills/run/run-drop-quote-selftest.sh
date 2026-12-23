#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the backticks are prompt text
# run-drop-quote-selftest.sh — run.sh scenario slice: each `- dropped:` line the review writes quotes the code line or
# the command output that disproves the finding. The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-drop-quote-selftest] a dropped finding quotes its evidence"

fixture dq1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(dq1) a reviewed round"
rp="$FAKE_GH/prompt-2.txt"
pass2="$(sed -n '/^## Pass 2: judge the findings/,/^## The build'"'"'s account/p' "$rp")"
grep -qF 'write `- dropped: <file:line> <marked id> — <the finding> — <the quote>` in `## Notes`.' <<<"$pass2" \
  && grep -qF 'The quote is the evidence, copied exactly from the file at the reviewed head or from the command output, never paraphrased.' <<<"$pass2" \
  && grep -qF 'When the disproof is an absence, it is the command and `→ no output`' <<<"$pass2" \
  && grep -qF 'A drop with no quote does not happen, and the finding stays.' <<<"$pass2" \
  && grep -qF 'Its `- dropped:` line quotes the installed `path:line`, or the sibling `path:line` at its branch and sha, then that line copied exactly in backticks.' <<<"$pass2" \
  && ok "(dq1) pass 2 of the review prompt asks each dropped line to quote the code line or the command output, dependency source included" \
  || bad "(dq1) pass 2 of the review prompt does not ask for the quote: $(grep -c 'dropped:' <<<"$pass2") line(s) name a dropped line"
grep -qF '`- dropped: <file:line> <marked id> — <the finding> — <the quote>` for each pass-1 or blind finding the review disproved.' "$rp" \
  && ! grep -qF '<what disproved it>' "$rp" \
  && ok "(dq1) the verdict grammar's dropped line ends with the quote" \
  || bad "(dq1) the verdict grammar's dropped line does not end with the quote"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
