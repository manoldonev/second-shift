#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-norows-selftest.sh — run.sh scenario slice: the lane review scores no record row. A verdict with no rows section
# binds and posts its status, and the review session starts with the blind review's draft in its prompt.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-norows-selftest] a verdict with no rows section, and a review that reads the blind draft"

fixture nr1; printf 'build-pr\nreview-body\n' > "$FAKE_CLAUDE_PLAN"
FAKE_REVIEW_BODY=$'verdict: approve\nreviewed: HEAD\nreviewed-by: second-shift run\n\n## Summary\n\nMergeable as it is.\nNothing to do.\n\n## Findings\n\nNone.\n\n## Notes\n\n- decided: src/a.ts:1 — the change sits in src/a.ts — the ticket: "Do the thing in src/a.ts"' run_case "$d"
expect approved "(nr1) an approve with no rows section binds"
grep -q 'state=success' "$FAKE_GH/statuses" 2>/dev/null && grep -q '^verdict: approve$' "$FAKE_GH/pr-comment-bodies" \
  && ! grep -q '^## Decision record rows' "$FAKE_GH/pr-comment-bodies" && grep -qF -- '- decided: src/a.ts:1 — ' "$FAKE_GH/pr-comment-bodies" \
  && ok "(nr1) the scheduler posts it with its decided line and no rows section, and posts success" \
  || bad "(nr1) statuses=$(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null) posted=$(tr '\n' '|' < "$FAKE_GH/pr-comment-bodies" 2>/dev/null)"

export FAKE_PLAIN_PLAN
fixture nr2; FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-blocker-new\nplain-approve\n' > "$FAKE_PLAIN_PLAN"
printf 'build-pr\nreview-approve\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(nr2) a blind blocker, then approve"
bl="$(sed -n "/^## The blind review's findings$/,/^## Pass 2/p" "$FAKE_GH/prompt-2.txt")"
grep -qx '<blind>' <<<"$bl" && grep -qF -- '- [blocker] B1 src/other.ts:20 — a defect only plain saw' <<<"$bl" && grep -qx '</blind>' <<<"$bl" \
  && [ "$(cat "$FAKE_GH/plain-seen-2.txt" 2>/dev/null)" = 1 ] \
  && ok "(nr2) the review prompt carries the blind draft, and the blind session returned before the review started" \
  || bad "(nr2) plain returned at the review's start=$(cat "$FAKE_GH/plain-seen-2.txt" 2>/dev/null) section=$(tr '\n' '|' <<<"$bl" | cut -c1-400)"

fixture nr3; FAKE_PLAIN_PLAN="$d/plain-plan"; printf 'plain-crash\n' > "$FAKE_PLAIN_PLAN"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(nr3) a blind session that crashes"
grep -q '^The blind review returned no findings: .*Review on pass 1 alone\.' "$FAKE_GH/prompt-2.txt" && ! grep -qx '<blind>' "$FAKE_GH/prompt-2.txt" \
  && ok "(nr3) the review prompt says why the blind draft is missing, and the review runs on pass 1 alone" \
  || bad "(nr3) prompt: $(sed -n "/^## The blind review's findings$/,/^## Pass 2/p" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
