#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the backticks are prompt text
# run-dependency-read-selftest.sh — run.sh scenario slice: the review session reads the source of a dependency the repo
# does not own, and names what it could not read. The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-dependency-read-selftest] the review reads installed and sibling source"

fixture dr1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(dr1) a reviewed round"
rp="$FAKE_GH/prompt-2.txt"
pass2="$(sed -n '/^## Pass 2: judge the findings/,/^## The build'"'"'s account/p' "$rp")"
grep -qF "Read the dependency's source for each diff line that adds or changes a call into it." <<<"$pass2" \
  && grep -qF 'Resolve a package by its path, such as `node_modules/<package>/package.json`, because Grep and Glob skip the gitignored `node_modules`.' <<<"$pass2" \
  && grep -qF 'When the head'"'"'s lockfile names another version, read the installed copy.' <<<"$pass2" \
  && grep -qF 'Find its default branch with `git ls-remote --symref <matching remote> HEAD`.' <<<"$pass2" \
  && grep -qF 'Its `- dropped:` line quotes the installed `path:line`, or the sibling `path:line` at its sha, then that line copied exactly in backticks.' <<<"$pass2" \
  && grep -qF '`Not read: <dependency or repo> (<why>); <next> (<why>).`' <<<"$pass2" \
  && ! grep -q 'LOCKSTEP-' "$rp" \
  && ok "(dr1) pass 2 of the review prompt reads dependency source by path, at the installed version, siblings at their default branch, and names what it could not read" \
  || bad "(dr1) the dependency-read rule is missing from pass 2 of the review prompt: $(grep -c 'dependency' "$rp") line(s) name a dependency"
! grep -qF 'Not read: <dependency or repo>' "$FAKE_GH/prompt-1.txt" \
  && ok "(dr1) the build prompt does not carry the review's dependency-read rule" || bad "(dr1) the dependency-read rule leaked into the build prompt"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
