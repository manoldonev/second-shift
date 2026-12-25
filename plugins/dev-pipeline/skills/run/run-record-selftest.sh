#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-record-selftest.sh — run.sh scenario slice: the design section, the committed record, the
# receipt lint, stale refs.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-record-selftest] the design section, the committed record, the receipt lint, stale refs"

# (z) round-twelve parity: the design SECTION is what arms and disarms, in the gate's forms; a read
#     remote is never blamed on the build; the cap is a bound; blocker labels with spaces; exit codes
PX="cp $T/px.png {out}"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"$PX\",\"smokeCommand\":\"true\"}}}" fixture z1 "- true" $'\n## Design\n\nHandoff: x\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(z1) rows under the spec form '## Design' arm the smoke too"
grep -q 'smoke-RS-1' <<<"$OUT" || [ -f "$(SD)/smoke-RS-1.png" ] && ok "(z1) the render ran" || bad "(z1) no render"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture z2 "- true" $'\n## Design\n\nDesign: none\n'
run_case "$d"; expect env-design-undeclared "(z2) a disarm without a reason is refused, as the gate refused it"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture z3 "- true" $'\n## Notes\n\nDesign: none — quoted in prose, not the design section\n'
run_case "$d"; expect env-design-undeclared "(z3) a 'Design: none' outside the design section does not disarm"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture z4 "- true" $'\n## Design\n\n   Design:   NONE — an indented disarm with a reason, any case\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(z4) the gate's indented, case-insensitive disarm form is accepted"
port=$(( 20000 + RANDOM % 20000 )); ( cd "$T" && python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 ) & hs=$!
until curl -s -o /dev/null "http://127.0.0.1:$port/" 2>/dev/null; do sleep 0.2; done
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"$PX\",\"smokeCommand\":\"true\",\"readyProbe\":\"http://127.0.0.1:$port/\"}}}" fixture z5 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(z5) a readyProbe that answers 200 is ready"
kill "$hs" 2>/dev/null; wait "$hs" 2>/dev/null
fixture z6; printf 'build-stubborn\n' > "$FAKE_CLAUDE_PLAN"; s0=$(date +%s); RUN_BUILD_TIMEOUT=2 run_case "$d"; el=$(( $(date +%s) - s0 )); expect build-blocked "(z6) a TERM-ignoring session is stopped at its cap"
[ "$el" -lt 40 ] && ok "(z6) the cap is a bound (${el}s, KILL after TERM)" || bad "(z6) waited ${el}s"
sleep 1; if pgrep -f "$T/bin/claude" >/dev/null 2>&1; then bad "(z6) the stubborn session survived the KILL"; pkill -KILL -f "$T/bin/claude" 2>/dev/null; else ok "(z6) the stubborn session is dead"; fi
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/","labels":{"blockers":["needs design review"]}},"paths":{"plansDir":"docs/plans"}}' fixture z7
printf 'ready-for-dev\nopus\nneeds design review\n' > "$FAKE_GH/labels"; run_case "$d"; expect not-queued "(z7) a blocker label containing spaces blocks pickup"
# (z12) a commit not on origin, on a clean tree, re-spawns the build to push it; the next prompt says so and lists the denials
fixture z12; printf 'build-pr\nreview-needs-work\nbuild-commit-nopush\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(z12) a commit left unpushed on a clean tree is pushed by a re-spawned build"
grep -q 'build: exited 0 with 1 commit(s) not on origin/second-shift/42 on a clean tree' <<<"$OUT" && grep -q 'push red — the findings are the log; another BUILD attempt of round 2' <<<"$OUT" \
  && ok "(z12) the run says why it re-spawned, on the checks-red counter" || bad "(z12) $(grep -E 'build: exited|push red' <<<"$OUT" | tr '\n' '|')"
grep -q 'these commits are not on origin/second-shift/42' "$FAKE_GH/prompt-4.txt" && grep -q 'local only 3' "$FAKE_GH/prompt-4.txt" \
  && grep -q 'Push second-shift/42 to origin and, unless one is already open for this branch, open the draft PR' "$FAKE_GH/prompt-4.txt" \
  && grep -qE '^Build session permission denials \(.*/denials-2\.2\.txt\):$' "$FAKE_GH/prompt-4.txt" && grep -q '^Bash {"command":"ls /"}$' "$FAKE_GH/prompt-4.txt" \
  && ok "(z12) the re-spawned build reads the unpushed commit, the push and draft-PR instruction, and the denials" || bad "(z12) prompt-4 lacks the push log: $(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-4.txt" | tr '\n' '|' | cut -c1-400)"
grep -q 'verdict: needs-work' "$FAKE_GH/prompt-4.txt" && ok "(z12) the push retry still carries the review's findings" || bad "(z12) the push retry dropped the review's findings"
grep -q 'local only 3' <<<"$(git -C "$d/origin.git" log --format=%s second-shift/42)" && ok "(z12) [E21] the once-unpushed commit reached origin" || bad "(z12) [E21] the unpushed commit never reached origin"
# (z12b) a build that keeps leaving its commits unpushed spends the checks-red counter, and nothing discards them
fixture z12b; printf 'build-commit-nopush\nbuild-commit-nopush\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
expect checks-red-spent "(z12b) two clean-tree unpushed exits"
[ "$RC" -eq 4 ] && grep -q 'push red 2 times' <<<"$OUT" && ok "(z12b) checks-red-spent exits 4 and names the push" || bad "(z12b) rc=$RC: $(grep 'terminal: checks-red-spent' <<<"$OUT")"
[ "$(git -C "$d/wt/42" log --oneline origin/second-shift/42..HEAD 2>/dev/null | grep -c .)" -eq 2 ] && ok "(z12b) [E21] both unpushed commits are still there" || bad "(z12b) [E21] the unpushed commits were reset away"

# (aa) round-thirteen parity: the committed record is what the design guard reads; a remote dying
#      mid-run and an unreadable tracker at verdict time are environment refusals
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture aa1 "- true" $'\n## Design\n\nDesign: none — first run\n'
printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(aa1) first run, committed with Design: none"
# the receipt on disk is now DELETED and replaced by one with no design section at all: a resume must
# read only the committed record (declared, none-with-reason) and never the receipt
printf '# record\n\n## Checks\n\n- true\n' > "$d/main/.claude/pipeline-state/42-ledger.md"
printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect approved "(aa1) a resume reads the committed record, not a receipt that now says nothing"
grep -q 'receipt on disk is not consulted' <<<"$OUT" && ok "(aa1) the receipt was not consulted on resume" || bad "(aa1) the receipt was read on resume"
# that receipt fails the lint, and the resume neither lints nor refuses it
bash "$IT_ROOT/skills/plan-interview/tools/ledger-lint.sh" --receipt "$d/main/.claude/pipeline-state/42-ledger.md" >/dev/null 2>&1; lrc=$?
[ "$lrc" -eq 1 ] && ! grep -q '\[run\] receipt: ' <<<"$OUT" && ok "(aa1) a committed record's failing disk receipt is not linted" || bad "(aa1) lint rc=$lrc, log: $(grep 'receipt: ' <<<"$OUT" | head -n 2)"
rm -f "$d/main/.claude/pipeline-state/42-ledger.md"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect approved "(aa1) a resume with NO receipt on disk still runs (an absent ledger is not an error once the record is committed)"
fixture aa2; printf 'build-kill-remote\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-remote-unreadable "(aa2) a remote that dies after the build is a refusal, not 'the head did not move'"
[ "$RC" -eq 2 ] && ok "(aa2) exits 2" || bad "(aa2) exit $RC"
fixture aa3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-comments-dead" <<EOF
#!/usr/bin/env bash
if [ "\$1" = api ] && [[ "\$2" == *comments* ]]; then exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-comments-dead"; RUN_GH="$T/bin/gh-comments-dead" run_case "$d"; expect env-tracker-unreadable "(aa3) an unreadable comment listing at verdict time is an environment refusal, not review-unbound"

# (ab) round-fourteen parity: the gate's heading rule
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture ab1 "- true" $'\n### DESIGN\n\nDesign: none — depth three, upper case\n\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ab1) the FIRST design section decides (disarmed), a later one does not merge into it; any depth, any case"
grep -q 'arms no render state' <<<"$OUT" && ok "(ab1) not armed" || bad "(ab1) the second section leaked"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true"}}}' fixture ab2 "- true" $'\n## Design notes\n\nDesign: none — a heading with trailing words is not the design section\n'
run_case "$d"; expect env-design-undeclared "(ab2) '## Design notes' is not the design section"

# (rl) a receipt from disk is linted before the claim, by the ENABLED intake-toolkit's lint
untouched() { [ "$(tr '\n' ' ' < "$FAKE_GH/labels")" = "ready-for-dev opus " ] && [ ! -e "$FAKE_GH/issue-comments" ] && [ ! -e "$FAKE_GH/calls" ] && [ ! -d "$d/wt/42" ]; }
# (rl1) a v3 receipt with no '## Intake steps' — refused before the claim, exit 3, the violation and the rerun printed
fixture rl1; REC="$d/main/.claude/pipeline-state/42-ledger.md"
awk '/^## Intake steps/ {skip = 1; next} skip && /^## / {skip = 0} !skip' "$REC" > "$REC.tmp" && mv "$REC.tmp" "$REC"
run_case "$d"; expect env-receipt-invalid "(rl1) a v3 receipt with no Intake steps"
[ "$RC" -eq 3 ] && ok "(rl1) env-receipt-invalid exits 3 (resumable)" || bad "(rl1) exit $RC"
grep -q '\[run\] receipt: ledger-lint: VIOLATION: missing mandated receipt section: Intake steps' <<<"$OUT" && grep -q 'rerun /intake-toolkit:intake 42' <<<"$OUT" && ! grep -q 'intake-toolkit:plan-interview' <<<"$OUT" \
  && ok "(rl1) the refusal prints the violation and 'rerun /intake-toolkit:intake 42'" || bad "(rl1) output: $(grep -E 'receipt: |rerun' <<<"$OUT" | tr '\n' '|')"
untouched && ok "(rl1) refused before the claim: no label changed, nothing posted, nothing spawned" || bad "(rl1) labels: $(tr '\n' ' ' < "$FAKE_GH/labels")"
# (rl1b) an older receipt shape (a 4-column ledger and Checks, the old fixture) is refused the same way
fixture rl1b; printf '# record\n\n## Decision Ledger\n\n| ID | Decision | Resolution | Provenance |\n| --- | --- | --- | --- |\n| D-1 | a | b | user-answered |\n\n## Checks\n\n- true\n' > "$d/main/.claude/pipeline-state/42-ledger.md"
run_case "$d"; expect env-receipt-invalid "(rl1b) an older receipt shape"
# (rl2) an override naming no lint, a lint that is not this lint's version probe, one that knows too few versions,
# and one whose --receipt answers with neither 0 nor 1 — each exits 2 under env-receipt-lint-unavailable, before the claim
stub_lint() { # stub_lint <name> <script body> -> prints the stub plugin root
  mkdir -p "$T/stub-$1/skills/plan-interview/tools"; printf '#!/usr/bin/env bash\n%s\n' "$2" > "$T/stub-$1/skills/plan-interview/tools/ledger-lint.sh"; printf '%s' "$T/stub-$1"
}
rl_unavailable() { # rl_unavailable <label> <toolkit root> <detail fragment>
  fixture "rl2-$1"; SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="$2" run_case "$d"; expect env-receipt-lint-unavailable "(rl2) $1"
  [ "$RC" -eq 2 ] && grep -qF -- "$3" <<<"$OUT" && untouched && ok "(rl2) $1: exits 2 before the claim, naming why" || bad "(rl2) $1: rc=$RC $(grep 'terminal: env-receipt' <<<"$OUT")"
}
# shellcheck disable=SC2016  # the stub bodies expand in the stub, not here
{
rl_unavailable no-lint "$T/no-such-toolkit" "SECOND_SHIFT_INTAKE_TOOLKIT_ROOT names $T/no-such-toolkit, which has no skills/plan-interview/tools/ledger-lint.sh"
rl_unavailable pre-versions "$(stub_lint old 'echo "ledger-lint: unknown option: $1" >&2; exit 2')" '--receipt-version exited 2'
rl_unavailable knows-v2 "$(stub_lint v2 '[ "$1" = --receipt-version ] && { echo 2; exit 0; }; exit 0')" 'the receipt is v3 but'
rl_unavailable rc-127 "$(stub_lint crash '[ "$1" = --receipt-version ] && { echo 3; exit 0; }; nosuchcommand-in-the-lint')" '--receipt exited 127, which is no verdict on the receipt'
}
# (rl3) a receipt above every version the lint knows is refused by name, and never read as a pass
fixture rl3; REC="$d/main/.claude/pipeline-state/42-ledger.md"; sed 's/^Receipt: v3$/Receipt: v99/' "$REC" > "$REC.tmp" && mv "$REC.tmp" "$REC"
run_case "$d"; expect env-receipt-lint-unavailable "(rl3) a v99 receipt"
grep -q 'the receipt is v99 but .* knows receipts up to v' <<<"$OUT" && untouched && ok "(rl3) the refusal names both versions, before the claim" || bad "(rl3) $(grep 'terminal: env-receipt' <<<"$OUT")"
# (rl4) with no override the lint comes from the ENABLED intake-toolkit record in `claude plugin list --json`, in an
# install-cache layout — never the newer leftover beside it, a disabled record, or a project record for another checkout.
# The list's shape (id, version, scope, enabled, installPath, projectPath) is the one doctor reads, recorded in
# plugins/second-shift/skills/doctor/tools/doctor-fixtures/plugin-list-*.json
cat > "$T/bin/claude-plugins" <<EOF
#!/usr/bin/env bash
# answers 'plugin list --json' from \$FAKE_PLUGIN_LIST (absent: the command fails); every other call goes to the fake claude
if [ "\$1 \$2" = "plugin list" ]; then echo "\$*" >> "\$FAKE_GH/plugin-calls"; [ -f "\${FAKE_PLUGIN_LIST:-}" ] && cat "\$FAKE_PLUGIN_LIST"; exit \$?; fi
exec "$T/bin/claude" "\$@"
EOF
chmod +x "$T/bin/claude-plugins"
mkdir -p "$T/cache/intake-toolkit"; cp -R "$IT_ROOT" "$T/cache/intake-toolkit/1.0.0"
# shellcheck disable=SC2016  # the stub body expands in the stub, not here
stub_lint leftover '[ "$1" = --receipt-version ] && { echo 99; exit 0; }; echo "ledger-lint: VIOLATION: the leftover lint ran" >&2; exit 1' >/dev/null
mkdir -p "$T/cache/intake-toolkit/9.9.9"; cp -R "$T/stub-leftover/." "$T/cache/intake-toolkit/9.9.9/"
plugin_list() { # plugin_list <enabled record's enabled value> -> $FAKE_PLUGIN_LIST for the current fixture
  local main; main="$(git -C "$d/main" rev-parse --show-toplevel)"
  jq -n --arg c "$T/cache/intake-toolkit" --arg main "$main" --argjson on "$1" '[
    {id: "intake-toolkit@second-shift", version: "9.9.9", scope: "project", enabled: false, installPath: ($c + "/9.9.9"), projectPath: $main, lastUpdated: "2026-10-01T00:00:00Z"},
    {id: "intake-toolkit@second-shift", version: "9.9.9", scope: "project", enabled: true, installPath: ($c + "/9.9.9"), projectPath: "/elsewhere", lastUpdated: "2026-10-02T00:00:00Z"},
    {id: "intake-toolkit@second-shift", version: "1.0.0", scope: "user", enabled: $on, installPath: ($c + "/1.0.0"), lastUpdated: "2026-01-01T00:00:00Z"},
    {id: "dev-pipeline@second-shift", version: "1.0.0", scope: "user", enabled: true, installPath: "/nowhere"}]' > "$d/plugins.json"
  export FAKE_PLUGIN_LIST="$d/plugins.json"
}
fixture rl4; plugin_list true; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="" RUN_CLAUDE="$T/bin/claude-plugins" run_case "$d"; expect approved "(rl4) the enabled intake-toolkit's lint passes the receipt"
grep -qF "receipt: v3, lints clean ($T/cache/intake-toolkit/1.0.0/skills/plan-interview/tools/ledger-lint.sh)" <<<"$OUT" && grep -qx 'plugin list --json' "$FAKE_GH/plugin-calls" \
  && ok "(rl4) the lint run is the enabled 1.0.0, read from 'claude plugin list --json'" || bad "(rl4) $(grep -E 'receipt: |leftover' <<<"$OUT" | tr '\n' '|')"
fixture rl5; plugin_list false
SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="" RUN_CLAUDE="$T/bin/claude-plugins" run_case "$d"; expect env-receipt-lint-unavailable "(rl5) no enabled intake-toolkit applies to this checkout"
grep -q 'lists no enabled intake-toolkit for ' <<<"$OUT" && untouched && ok "(rl5) a disabled record and another checkout's are not used" || bad "(rl5) $(grep 'terminal: env-receipt' <<<"$OUT")"
fixture rl6; unset FAKE_PLUGIN_LIST
SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="" RUN_CLAUDE="$T/bin/claude-plugins" run_case "$d"; expect env-receipt-lint-unavailable "(rl6) 'claude plugin list --json' fails"
grep -q "plugin list --json' failed" <<<"$OUT" && untouched && ok "(rl6) a failed plugin list is a refusal, not a pass" || bad "(rl6) $(grep 'terminal: env-receipt' <<<"$OUT")"

# (ac) round-fifteen parity: [] blockers, github key shape, a detached worktree after review, no ambient model seam
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/","labels":{"blockers":[]}},"paths":{"plansDir":"docs/plans"}}' fixture ac1
printf 'ready-for-dev\nopus\nepic\n' > "$FAKE_GH/labels"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ac1) blockers: [] means no blocker labels, so epic does not block"
fixture ac2; OUT="$( cd "$d/main" && bash "$RUN" 0042 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"; expect usage-key "(ac2) a zero-padded github key is refused, as the gate refused it"
fixture ac3; printf 'build-pr\nreview-detach\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ac3) a review that left the worktree detached does not make the next build read as inflight"
fixture ac4; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_MODEL=claude-sonnet-5 RUN_ID=ambient-run-id run_case "$d"; grep -q 'models: build opus (label)' <<<"$OUT" && ok "(ac4) an ambient RUN_MODEL does not override the ticket's label" || bad "(ac4) RUN_MODEL leaked"
[ ! -d "$d/main/.claude/pipeline-state/run-42/ambient-run-id" ] && ! grep -q 'run_id: ambient-run-id' "$FAKE_GH/issue-comments" && ok "(ac4) [A26] an ambient RUN_ID never keys the run's records" || bad "(ac4) [A26] ambient RUN_ID leaked"

# (ad) round-sixteen parity: a run that ends with the worktree detached (a review checked out the head) can be resumed
fixture ad1; printf 'build-pr\nreview-detach\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(ad1) first run ends after a detaching review"
[ "$(git -C "$d/wt/42" rev-parse --abbrev-ref HEAD)" = HEAD ] && ok "(ad1) the worktree is left detached, as a review may leave it" || bad "(ad1) fixture did not detach"
printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect approved "(ad1) the resume repairs a detached worktree instead of refusing it as 'another branch'"

fixture ad2; mkdir -p "$d/wt"; git -C "$d/main" worktree add -q -b other "$d/wt/42" origin/main; run_case "$d"; expect env-worktree-mismatch "(ad2) a worktree on a DIFFERENT named branch is still refused"

# (ae) whether the record is committed is asked of origin, never read off a stale local ref
stale_record() { # a branch carrying an OLD record, pushed and then deleted upstream: $d/main keeps only origin/second-shift/42
  git -C "$d/main" checkout -q -b second-shift/42; mkdir -p "$d/main/docs/plans"
  printf '# stale record\n\n| D-9 | stale | stale | user-answered |\n' > "$d/main/docs/plans/main-42-decisions.md"
  git -C "$d/main" add docs/plans && git -C "$d/main" commit -qm "docs: stale record" && git -C "$d/main" push -q origin second-shift/42 2>/dev/null
  git -C "$d/main" checkout -q main && git -C "$d/main" branch -q -D second-shift/42 && git -C "$d/origin.git" update-ref -d refs/heads/second-shift/42
  git -C "$d/main" cat-file -e refs/remotes/origin/second-shift/42:docs/plans/main-42-decisions.md 2>/dev/null || bad "($1) fixture: no stale tracking ref carrying a record"
}
nothing_written() { [ "$RC" -eq 2 ] && grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -s "$FAKE_GH/issue-comments" ] && [ ! -f "$FAKE_GH/calls" ] && ok "($1) exits 2 before the claim: nothing written, nothing spawned" || bad "($1) rc=$RC labels: $(tr '\n' ' ' < "$FAKE_GH/labels") calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"; }
# (ae1) origin reachable, the branch deleted upstream: the stale ref is dropped and the receipt is what the branch carries
fixture ae1; stale_record ae1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(ae1) a branch deleted upstream reads the receipt, not the stale tracking ref"
! grep -q 'already committed' <<<"$OUT" && grep -q 'record: origin has no second-shift/42 — deleted the stale tracking ref origin/second-shift/42' <<<"$OUT" \
  && ok "(ae1) the stale tracking ref is deleted and the run log says so" || bad "(ae1) record lines: $(grep 'record:' <<<"$OUT" | tr '\n' '|')"
ae1_rec="$(git -C "$d/origin.git" show second-shift/42:docs/plans/main-42-decisions.md 2>/dev/null)"
[ "$(git -C "$d/origin.git" log --format=%s --reverse main..second-shift/42 | head -n 1)" = "docs: add the decision record" ] && grep -qF '| D-1 | a | b | user-answered |' <<<"$ae1_rec" \
  && ok "(ae1) the branch is cut fresh from the base and carries the receipt" || bad "(ae1) branch: $(git -C "$d/origin.git" log --oneline main..second-shift/42 2>&1 | tr '\n' '|')"
# (ae2) origin unreachable: refused before the claim, and the stale ref holding a record is not read
fixture ae2; stale_record ae2; git -C "$d/main" remote set-url origin "$d/nonexistent.git"; run_case "$d"; expect env-remote-unreadable "(ae2) an unreachable origin refuses"
grep -q 'cannot reach origin to read second-shift/42 — whether the record is already committed is unknown, so neither it nor the receipt is read' <<<"$OUT" && ! grep -q 'already committed on' <<<"$OUT" \
  && ok "(ae2) the refusal says the record's state is unknown; the stale ref is not read" || bad "(ae2) $(grep -E 'record:|terminal:' <<<"$OUT" | tr '\n' '|')"
nothing_written ae2
# (ae3) a local branch origin does not have is unpushed work: refused, kept
fixture ae3; git -C "$d/main" branch -q second-shift/42 main; run_case "$d"; expect env-branch-unpushed "(ae3) a local branch origin lacks is refused"
grep -q 'origin has no second-shift/42, but there is a local branch second-shift/42 — push it (git push -u origin second-shift/42) to resume it, or remove the worktree and the branch' <<<"$OUT" \
  && git -C "$d/main" rev-parse -q --verify refs/heads/second-shift/42 >/dev/null && ok "(ae3) the refusal names the branch and both ways out; the branch is kept" || bad "(ae3) $(grep 'terminal: env' <<<"$OUT")"
nothing_written ae3
# (ae4) so is a detached worktree at $WT
fixture ae4; mkdir -p "$d/wt"; git -C "$d/main" worktree add -q --detach "$d/wt/42" origin/main; run_case "$d"; expect env-branch-unpushed "(ae4) a detached worktree for a branch origin lacks is refused"
grep -q "but there is a detached worktree at $d/wt/42" <<<"$OUT" && [ -d "$d/wt/42" ] && ok "(ae4) the refusal names the worktree; it is kept" || bad "(ae4) $(grep 'terminal: env' <<<"$OUT")"
nothing_written ae4
# (ae5) a branch on origin carrying the record is read from origin, with no local ref and no receipt to fall back on
fixture ae5; printf 'build-pr\nreview-needs-work\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --max-rounds 1; expect rounds-spent "(ae5) first run commits the record"
git -C "$d/main" worktree remove --force "$d/wt/42"; git -C "$d/main" branch -q -D second-shift/42; git -C "$d/main" update-ref -d refs/remotes/origin/second-shift/42; rm -f "$d/main/.claude/pipeline-state/42-ledger.md"
printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect approved "(ae5) the committed record is read off origin"
grep -q 'record: already committed on second-shift/42' <<<"$OUT" && ok "(ae5) the receipt is not consulted" || bad "(ae5) $(grep 'record:' <<<"$OUT")"

# (fr) the main checkout's local prettier formats the record before its commit, and anything but a whitespace-only result
# goes back to the receipt's bytes
fake_prettier() { # fake_prettier <body>: the local install, whose body edits "$2", the record it is handed
  mkdir -p "$d/main/node_modules/.bin"
  printf '#!/usr/bin/env bash\npwd -P > %q\nprintf "%%s\\n" "$@" > %q\n%s\n' "$d/fmt-cwd" "$d/fmt-args" "$1" > "$d/main/node_modules/.bin/prettier"
  chmod +x "$d/main/node_modules/.bin/prettier"
}
committed_record() { git -C "$d/origin.git" show second-shift/42:docs/plans/main-42-decisions.md 2>/dev/null; }
committed_is_receipt() { cmp -s <(committed_record) "$d/main/.claude/pipeline-state/42-ledger.md"; }
fixture fr1
# shellcheck disable=SC2016  # the fake's own script, expanded when it runs
fake_prettier 'sed -i.bak -E "s/^\| (D-1|ID) \|/| \1       |/; s/^\| --- \|/| --------- |/" "$2"; rm -f "$2.bak"'
receipt_sum="$(cksum < "$d/main/.claude/pipeline-state/42-ledger.md")"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(fr1) a padded record passes the first-commit readers and the verdict check"
grep -qF '| D-1       | a | b |' <<<"$(committed_record)" && grep -qF '| ID       | Decision |' <<<"$(committed_record)" && ok "(fr1) the first commit carries the formatted table" || bad "(fr1) committed: $(committed_record | grep -m 1 'D-1')"
[ "$(tr '\n' ' ' < "$d/fmt-args" 2>/dev/null)" = '--write docs/plans/main-42-decisions.md ' ] && [[ "$(cat "$d/fmt-cwd" 2>/dev/null)" == */fr1/wt/42 ]] \
  && ok "(fr1) prettier writes the record from the worktree, where the consumer's config and ignore file resolve" || bad "(fr1) args: $(cat "$d/fmt-args" 2>/dev/null) cwd: $(cat "$d/fmt-cwd" 2>/dev/null)"
[ "$(cksum < "$d/main/.claude/pipeline-state/42-ledger.md")" = "$receipt_sum" ] && ok "(fr1) the receipt on disk is not touched" || bad "(fr1) the receipt changed"
fr_restored() { # fr_restored <case> <prettier body> <the log line's reason> <what it proves>
  fixture "$1"; fake_prettier "$2"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "($1) $4: the run goes on"
  committed_is_receipt && grep -qF "record: $3" <<<"$OUT" && ok "($1) $4: the first commit is the receipt's bytes and the log says why" || bad "($1) $(grep 'record:' <<<"$OUT" | tr '\n' '|') committed: $(committed_record | head -n 5 | tr '\n' '|')"
}
# shellcheck disable=SC2016  # the fakes' own scripts, expanded when they run
{
  fr_restored fr2 'sed -i.bak "s/^Receipt: v3$/Receipt: v3 and the next paragraph, wrapped in/" "$2"; rm -f "$2.bak"' 'prettier changed more than whitespace' "a rewritten 'Receipt:' line"
  fr_restored fr5 'sed -i.bak "s/^- true$/- \\\\*true/" "$2"; rm -f "$2.bak"' 'prettier changed more than whitespace' "an escaped check command"
  fr_restored fr6 ': > "$2"; echo boom >&2; exit 1' 'prettier failed' "a prettier that truncates the file and exits 1"
}
fixture fr7; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(fr7) no local prettier"
committed_is_receipt && ! grep -q 'record: .*prettier\|record: formatted' <<<"$OUT" && ok "(fr7) no prettier resolves: the receipt's bytes, and nothing said" || bad "(fr7) $(grep 'record:' <<<"$OUT" | tr '\n' '|')"

# (pc) the scheduler checks the build's test-first plan covers every AC of the record at FIRST. The receipt is
# the fixture moved to v4 with a Test intent section over non-contiguous ids (AC-1 AC-2 AC-8, AC-2 exempt), so the
# launch's real lint passes it before the run reads it back from the record commit
TI=$'\n## Test intent\n\nACs: AC-1 AC-2 AC-8\n\nAC-1: a duplicate import answers 409\nAC-2: exempt — the README section is prose\nAC-8: the scheduler runs the coverage check\n'
fixture_v4() { # fixture_v4 <case> [test intent section]
  fixture "$1" "- true" "${2-$TI}"; sed 's/^Receipt: v3$/Receipt: v4/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
}
PLAN_OK=$'# Plan\n\n## 1. Tests\n\n- [ ] 1.1 duplicate import answers 409 (src/a.spec.ts) [AC-1]\n- [ ] 1.2 the scheduler case (run-selftest.sh) [AC-8]\n\n## 2. Implementation\n\n- [ ] 2.1 the worker (src/a.ts)'
# (pc1) the plan in the first commit after the record covers every non-exempt AC — the check passes, the run
# goes on to its review, and the log and run block say so with the plan's position
fixture_v4 pc1; printf '%s\n' "$PLAN_OK" > "$FAKE_GH/plan-1.md"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(pc1) a plan covering AC-1 and AC-8, AC-2 exempt"
grep -q 'receipt: v4, lints clean' <<<"$OUT" && grep -q 'plan coverage: exit 0 — pass — 2 covered, 1 exempt' <<<"$OUT" \
  && grep -q 'plan position: the first commit after the record ([0-9a-f]*) added docs/plans/main-42-plan.md' <<<"$OUT" \
  && ok "(pc1) the v4 receipt lints; the coverage passes, logged with the plan's position" || bad "(pc1) $(grep -E 'receipt: |plan ' <<<"$OUT" | tr '\n' '|')"
grep -qE '^plan coverage at [0-9a-f]{40}: pass — 2 covered, 1 exempt$' "$FAKE_GH/pr-body.md" && grep -q '^plan position: the first commit after the record' "$FAKE_GH/pr-body.md" \
  && ok "(pc1) the run block carries the result and the position" || bad "(pc1) run block: $(grep -i plan "$FAKE_GH/pr-body.md" | tr '\n' '|')"
grep -q "Your first commit after the record commit [0-9a-f]* is a task plan at docs/plans/main-42-plan.md" "$FAKE_GH/prompt-1.txt" \
  && grep -q "each AC's tagged test proves the behavior its line states" "$FAKE_GH/prompt-1.txt" \
  && ok "(pc1) the build prompt asks for the plan at its path and for tests that prove each stated behavior" || bad "(pc1) the build prompt has no plan instruction"
grep -q "^3\. '## Before you merge'.* Name also each record row whose Resolution holds a 'Verify:' sentence: say what a person must set up, whether it is due before the merge or before the deploy, and how to check it\." "$FAKE_GH/prompt-1.txt" \
  && ok "(pc1) the '## Before you merge' item asks for each row that a person must set up" || bad "(pc1) the '## Before you merge' item does not ask for the 'Verify:' rows"
grep -q "^Your first commit after the record commit.* A task is work that you can do in this session\. A record row whose Resolution holds a 'Verify:' sentence is setup work for a person, not a task\." "$FAKE_GH/prompt-1.txt" \
  && ok "(pc1) the task-plan paragraph keeps a person's setup work out of the tasks" || bad "(pc1) the task-plan paragraph does not say that a 'Verify:' row is not a task"
grep -q 'fails without the change: not-applicable — no test runner is configured (commands.<id>.testRunners)' <<<"$OUT" \
  && grep -qx 'fails without the change: not-applicable — no test runner is configured (commands.<id>.testRunners)' "$FAKE_GH/pr-body.md" \
  && ok "(pc1) with no testRunners the fails-without-the-change check is not-applicable, logged and noted" || bad "(pc1) $(grep 'without the change' <<<"$OUT" | tr '\n' '|')"
# (pc2) no plan is a red attempt — the re-spawned build reads why, adds it, and the run goes on; its position is noted
fixture_v4 pc2; printf '%s\n' "$PLAN_OK" > "$FAKE_GH/plan-2.md"; printf 'build-pr\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(pc2) a build with no plan, then one that adds it"
grep -q 'plan coverage red — the findings are the log; another BUILD attempt of round 1' <<<"$OUT" \
  && grep -q 'plan-coverage: RED: no plan — [0-9a-f]*:docs/plans/main-42-plan.md does not exist' <<<"$(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt")" \
  && ok "(pc2) a missing plan spends a checks-red attempt and the re-spawned build reads why" || bad "(pc2) $(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt" | tr '\n' '|' | cut -c1-400)"
grep -q 'plan position: the first commit after the record ([0-9a-f]*) did not add docs/plans/main-42-plan.md' <<<"$OUT" \
  && ok "(pc2) a plan added later is noted as not in the first commit after the record, never gated" || bad "(pc2) $(grep 'plan position' <<<"$OUT" | tr '\n' '|')"
# (pc3) an uncovered AC and an undefined tag are red, each named — and a build cannot mark the check passed:
# it exempts AC-8 in the head's record and commits an always-pass coverage script; the record at FIRST and the
# installed script decide. A third red would end checks-red-spent; one is the cap here
fixture_v4 pc3; printf '%s\n' '- [ ] 1.1 duplicate import (src/a.spec.ts) [AC-1] [AC-9]' > "$FAKE_GH/plan-1.md"; printf 'build-pr-mark-covered\n' > "$FAKE_CLAUDE_PLAN"
RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "(pc3) a red coverage check on the last checks-red attempt"
grep -q 'terminal: checks-red-spent — plan coverage red 1 times' <<<"$OUT" && grep -q 'plan coverage: exit 1 — RED — 2 problem(s)' <<<"$OUT" \
  && grep -q 'plan-coverage: RED: AC-8 has no test task' "$(SD)/plan-coverage-1.1.log" && grep -q 'plan-coverage: RED: task 1.1 tags AC-9, which the record' "$(SD)/plan-coverage-1.1.log" \
  && ok "(pc3) AC-8 uncovered and AC-9 undefined, named, though the head's record exempts AC-8 and carries a passing script" || bad "(pc3) $(grep -E 'plan |terminal' <<<"$OUT" | tr '\n' '|')"
[ "$(cat "$FAKE_GH/calls")" = 1 ] && ok "(pc3) no review was spawned on a red coverage" || bad "(pc3) calls: $(cat "$FAKE_GH/calls")"
# (pc4) a v3 record carries no Test intent — not-applicable, logged and noted, never red; no plan is asked for
fixture pc4; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(pc4) a v3 record"
grep -q 'plan coverage: not-applicable — record v3 carries no Test intent' <<<"$OUT" && grep -qx 'plan coverage: not-applicable — record v3 carries no Test intent' "$FAKE_GH/pr-body.md" \
  && ! grep -q 'task plan at' "$FAKE_GH/prompt-1.txt" \
  && ok "(pc4) not-applicable is a log line and a run-block note, and the build is not asked for a plan" || bad "(pc4) $(grep 'plan ' <<<"$OUT" | tr '\n' '|')"
# (pc5) a ticket with no AC block ('ACs: none — <reason>') is not-applicable, not a pass
fixture_v4 pc5 $'\n## Test intent\n\nACs: none — the ticket has no AC block\n'; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(pc5) 'ACs: none'"
grep -q 'plan coverage: not-applicable — the ticket has no AC block' <<<"$OUT" && ! grep -q 'plan coverage: exit 0' <<<"$OUT" \
  && ok "(pc5) no AC block is reported not-applicable, distinct from a pass" || bad "(pc5) $(grep 'plan ' <<<"$OUT" | tr '\n' '|')"
# (pc6) a committed record whose Test intent has no 'ACs:' line cannot be checked: a human's stop, exit 1. The build adds
# the line at the head, so the head lint passes; the record at FIRST still has none
fixture_v4 pc6 $'\n## Test intent\n\nAC-1: a duplicate import answers 409\n'; commit_record; printf 'build-pr-fix-acs\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect plan-coverage-uncheckable "(pc6) a record whose Test intent carries no AC set"
[ "$RC" -eq 1 ] && grep -q "carries 0 'ACs:' lines" <<<"$OUT" && ok "(pc6) exits 1, naming why" || bad "(pc6) rc=$RC $(grep 'terminal:' <<<"$OUT")"

# (pc7) an AC the operator added after the baseline — the head's record carries a user-answered D-2 row the first
# commit lacks and lists AC-9 — is covered when the plan tags it; the run goes on to its review, the log names the origin
fixture_v4 pc7; printf '%s\n' "$PLAN_OK" '- [ ] 1.3 the guard (src/guard.spec.ts) [AC-9]' > "$FAKE_GH/plan-1.md"; printf 'build-pr-operator-departure\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(pc7) a plan tagging an AC the operator added at the head under a user-answered row"
grep -q 'plan coverage: exit 0 — pass — 3 covered, 1 exempt (of the covered: 1 added at the head)' <<<"$OUT" \
  && grep -q 'plan-coverage: AC-9 covered (task 1.3) — added at the head under a recorded departure (D-2 user-answered)' "$(SD)/plan-coverage-1.1.log" \
  && ok "(pc7) the coverage reads the head's record for the added AC and names the row that admits it" || bad "(pc7) $(grep -E 'plan |terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/plan-coverage-1.1.log")"
# the same AC-9 with no ledger row to decide it is a build inventing an AC: red, naming why, the baseline still deciding
fixture_v4 pc7b; printf '%s\n' "$PLAN_OK" '- [ ] 1.3 the guard (src/guard.spec.ts) [AC-9]' > "$FAKE_GH/plan-1.md"; printf 'build-pr-add-ac-no-row\n' > "$FAKE_CLAUDE_PLAN"
RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "(pc7) an AC only the head defines, with no operator row"
grep -q 'plan-coverage: RED: task 1.3 tags AC-9, which only the record at the head defines' "$(SD)/plan-coverage-1.1.log" \
  && ok "(pc7) the red names the head-only AC and the missing operator row" || bad "(pc7b) log=$(tr '\n' '|' 2>/dev/null < "$(SD)/plan-coverage-1.1.log")"
# a head record whose Test intent no longer parses is the build's to fix: a red attempt naming it, never a stop for a human.
# The head lint, which runs before the coverage, is the one that names it
fixture_v4 pc7c; printf '%s\n' "$PLAN_OK" > "$FAKE_GH/plan-1.md"; printf 'build-pr-two-acs\n' > "$FAKE_CLAUDE_PLAN"
RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "(pc7) a head record with two 'ACs:' lines"
grep -q "Test intent carries 2 'ACs:' lines" "$(SD)/record-lint-1.1.log" \
  && ok "(pc7) an unparseable Test intent at the head is a red attempt, named" || bad "(pc7c) $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log")"

# (hl) the record at every pushed head is linted with the launch's lint before the checks. The receipt is the fixture
# moved to v6: a Test intent with no AC block, and the Options weighed bullet its one user-answered row owes
fixture_v6() { # fixture_v6 <case>
  fixture "$1" "- true" $'\n## Test intent\n\nACs: none — the fixture ticket has no AC block\n'
  awk '/^Receipt: v3$/ {print "Receipt: v6"; next} {print}
       /^\| D-[0-9]+ \| .* \| user-answered \| intent \|$/ {split($0, c, "|"); id = c[2]; gsub(/ /, "", id); print ""; print "Options weighed:"; print ""; print "- " id ": (a) a; (b) b. The operator (user-answered) chose (a) because the fixture says so."}' \
    "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
}
# (hl1) a build that adds a user-delegated intent row with no bullet: the head lint is red before any check or review,
# on the checks-red counter, and its violation is the log
HL_OWES="D-[0-9]+ row: an intent row with provenance 'user-delegated' owes a '- D-[0-9]+:' bullet"
fixture_v6 hl1; printf 'build-pr-add-row\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(hl1) an unbulleted user-delegated row at the head on the last checks-red attempt"
grep -q 'receipt: v6, lints clean' <<<"$OUT" && grep -q 'terminal: checks-red-spent — record lint red 1 times' <<<"$OUT" \
  && grep -qE "$HL_OWES" "$(SD)/record-lint-1.1.log" \
  && [ "$(cat "$FAKE_GH/calls")" = 1 ] && ! grep -q '^ok: ' "$(SD)/checks-1.1.log" 2>/dev/null \
  && ok "(hl1) the head lint names the row, spends the attempt, and no check or review ran" || bad "(hl1) calls=$(cat "$FAKE_GH/calls") $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log")"
# (hl2) the next build reads the violation and adds the bullet: the head lints clean and the run goes on to its review
fixture_v6 hl2; printf 'build-pr-add-edit-row\nbuild-push-add-bullet\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl2) a head-lint red, then a build that writes the bullet"
grep -q 'record lint red — the findings are the log; another BUILD attempt of round 1' <<<"$OUT" \
  && grep -qE "$HL_OWES" <<<"$(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt")" \
  && grep -q 'record lint: the record at [0-9a-f]* lints clean' <<<"$OUT" \
  && ok "(hl2) the next build is handed the lint's violation, and its head lints clean" || bad "(hl2) $(grep -E 'record lint' <<<"$OUT" | tr '\n' '|') prompt-2: $(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt" | tr '\n' '|' | cut -c1-400)"
SINCE='## Changes to the record since its first commit'; P="$(cat "$FAKE_GH/prompt-2.txt" 2>/dev/null)"; S="$(sed -n "/^$SINCE\$/,\$p" <<<"$P")"
ROW="$(grep '^| D-' "$d/main/.claude/pipeline-state/42-ledger.md")"; NEW='| c. Operator: "make it c" |'; NEW="${ROW/| b |/$NEW}"
[ "$ROW" != "$NEW" ] && grep -qxF -- "$ROW" <<<"${P%%"$SINCE"*}" && grep -qxF -- "-$ROW" <<<"$S" && grep -qxF -- "+$NEW" <<<"$S" \
  && [ -s "$FAKE_GH/prompt-1.txt" ] && ! grep -qxF "$SINCE" "$FAKE_GH/prompt-1.txt" \
  && ok "(hl2) the next build gets the first commit's record, then the old and the new text of the changed row; the first build has no such section" || bad "(hl2) record changes: $(head -n 12 <<<"$S" | tr '\n' '|' | cut -c1-600)"
# (hl5) the next build lowers the record's Receipt: line below v6 instead: the head is red on the version the record carries
# at the first commit, so the bullet check stays on
fixture_v6 hl5; printf 'build-pr-add-row\nbuild-push-lower-receipt\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
expect checks-red-spent "(hl5) a build that lowers the record's receipt version"
grep -q 'terminal: checks-red-spent — record lint red 2 times' <<<"$OUT" \
  && grep -q 'declares receipt v5, below the v6 it carries at [0-9a-f]*\. Restore its Receipt: v6 line' "$(SD)/record-lint-1.2.log" \
  && [ "$(cat "$FAKE_GH/calls")" = 2 ] \
  && ok "(hl5) a lowered receipt version is a record-lint red, naming both versions, with no review spawned" || bad "(hl5) calls=$(cat "$FAKE_GH/calls") $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.2.log")"
# (hl6) a build that cites a file it adds: the head lint resolves the path against the head's tree, not the main checkout
fixture_v6 hl6; printf 'build-pr-cite-head-file\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl6) a contract row citing a file only the head carries"
[ ! -e "$d/main/docs/head-only.md" ] && grep -q 'record lint: the record at [0-9a-f]* lints clean' <<<"$OUT" \
  && ok "(hl6) the head-only cited file resolves, and the run goes on to its review" || bad "(hl6) calls=$(cat "$FAKE_GH/calls") $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log")"
# (hl7) a claude-design branch whose committed record breaks a saved-screen rule of the receipt, here no source line: its
# heads lint clean, since no build can read the design again. The same record as a receipt from disk is refused before the claim
HL_OLD_FRAMES=$'\n## Design frames\n\n'"$(cd_frames project/A.dc.html project/A.dc.html | sed 1d)"$'\n'
HL_CD_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"$PX\",\"smokeCommand\":\"true\"}}}"
FIXTURE_CONFIG="$HL_CD_CONFIG" fixture hl7 "- true" "$HL_OLD_FRAMES"; commit_record; save_screens project/A.dc.html
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl7) a committed claude-design record with no source line"
grep -q 'record lint: the record at [0-9a-f]* lints clean' <<<"$OUT" \
  && ok "(hl7) its head lints clean and the run goes on to its review" || bad "(hl7) $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log")"
FIXTURE_CONFIG="$HL_CD_CONFIG" fixture hl7b "- true" "$HL_OLD_FRAMES"; run_case "$d"
expect env-receipt-invalid "(hl7b) the same record as a receipt from disk"
# (hl3c) the tip's record says v5 (an hl5-style build) while its first commit says v6: the head lint holds every head to
# v6, so a lint that knows v5 is refused at launch, not after the claim
fixture_v6 hl3c; printf 'build-pr-add-row\nbuild-push-lower-receipt\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
expect checks-red-spent "(hl3c) first run leaves a v5 record at the tip over a v6 first commit"
rm -f "$d/main/.claude/pipeline-state/42-ledger.md"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
# shellcheck disable=SC2016  # the stub body expands in the stub, not here
SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="$(stub_lint v5c '[ "$1" = --receipt-version ] && { echo 5; exit 0; }; exit 0')" run_case "$d" --resume
expect env-receipt-lint-unavailable "(hl3c) --resume"
[ "$RC" -eq 2 ] && grep -qF 'the receipt is v6 but' <<<"$OUT" && [ ! -s "$FAKE_GH/calls" ] && [ "$(tr '\n' ' ' < "$FAKE_GH/labels")" = "in-progress opus " ] \
  && ok "(hl3c) the version is the first commit's when the tip's is lower: exits 2 before the claim, nothing spawned" || bad "(hl3c) rc=$RC calls=$(cat "$FAKE_GH/calls") $(grep -E 'record:|terminal:' <<<"$OUT" | tr '\n' '|')"
# (hl4) a head lint that answers neither 0 nor 1 is no verdict: the run ends env-receipt-lint-unavailable, never a review
fixture_v6 hl4; commit_record; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"
# shellcheck disable=SC2016  # the stub body expands in the stub, not here
SECOND_SHIFT_INTAKE_TOOLKIT_ROOT="$(stub_lint rc3 '[ "$1" = --receipt-version ] && { echo 6; exit 0; }; echo "lint crashed" >&2; exit 3')" run_case "$d"
expect env-receipt-lint-unavailable "(hl4) a head lint that exits 3"
[ "$RC" -eq 2 ] && grep -q -- '--receipt exited 3 on the record at [0-9a-f]*, which is no verdict on it: lint crashed' <<<"$OUT" && [ "$(cat "$FAKE_GH/calls")" = 1 ] \
  && ok "(hl4) exits 2 after the build, naming the rc, with no review spawned" || bad "(hl4) rc=$RC calls=$(cat "$FAKE_GH/calls") $(grep 'terminal:' <<<"$OUT")"

# (hl8) a build adds a bulleted row that gives no reason and changes an operator's row with no pointer, which the head lint
# accepts: a record lint red before any check or review. The next build reads each finding whole and repairs both rows
HL_ROW='| D-1 | a | b | user-answered | intent |'
HL_NEW='| D-2 | c | x | user-delegated | intent |'
edited_record() { # edited_record <row>...: the receipt with its one row replaced by these, and a bullet for a second row
  OLD_ROW="$HL_ROW" NEW_ROWS="$(printf '%s\n' "$@")" awk '$0 == ENVIRON["OLD_ROW"] { print ENVIRON["NEW_ROWS"]; next } { print } /^- D-[0-9]+: / { sub(/1/, "2"); print }' \
    "$d/main/.claude/pipeline-state/42-ledger.md"
}
row_id() { cut -d' ' -f2 <<<"$1"; }
fixture_v6 hl8; mkdir -p "$FAKE_GH/tree-1/docs/plans" "$FAKE_GH/tree-2/docs/plans"
edited_record '| D-1 | a | c | user-answered | intent |' "$HL_NEW" > "$FAKE_GH/tree-1/docs/plans/main-42-decisions.md"
edited_record "$HL_ROW" '| D-2 | c | x. Added in build: no row covered it. | user-delegated | intent |' > "$FAKE_GH/tree-2/docs/plans/main-42-decisions.md"
printf 'build-pr\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl8) a row with no reason and an answer with no pointer, then a build that repairs both"
hl_reds="$(grep '^record-changes: RED: ' "$(SD)/record-lint-1.1.log" 2>/dev/null)"
grep -q 'record lint red — the findings are the log; another BUILD attempt of round 1' <<<"$OUT" && [ "$(cat "$FAKE_GH/calls")" = 3 ] \
  && ! grep -q '^ok: ' "$(SD)/checks-1.1.log" 2>/dev/null \
  && [ "$(cut -d' ' -f3 <<<"$hl_reds" | tr '\n' ' ')" = "$(row_id "$HL_ROW") $(row_id "$HL_NEW") " ] \
  && [ "$(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt" | grep '^record-changes: RED: ')" = "$hl_reds" ] \
  && ok "(hl8) no check or review ran on the red head, and the next build is handed each finding uncut" || bad "(hl8) calls=$(cat "$FAKE_GH/calls") $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log") prompt-2: $(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
# (hl9) the pushed record credits the operator with a changed row and no pointer: the launch stops before the claim. The
# same row, relabeled with no reason, is a build's to fix, so that launch goes on
fixture_v6 hl9; commit_record
push_record() { # push_record <row>: a commit on the lane branch that edits the record
  git -C "$d/main" checkout -q -B second-shift/42 origin/second-shift/42
  edited_record "$1" > "$d/main/docs/plans/main-42-decisions.md"
  git -C "$d/main" commit -qam "docs: edit the record"; git -C "$d/main" push -q origin second-shift/42 2>/dev/null
  git -C "$d/main" checkout -q main; git -C "$d/main" branch -q -D second-shift/42
}
push_record '| D-1 | a | c | user-answered | intent |'; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume
expect env-receipt-invalid "(hl9) a --resume on a changed answer with no pointer"
[ "$RC" -eq 3 ] && grep -qE "env-receipt-invalid — .*docs/plans/main-42-decisions\.md.* $(row_id "$HL_ROW") " <<<"$OUT" \
  && [ ! -e "$FAKE_GH/calls" ] && [ ! -e "$FAKE_GH/issue-comments" ] && [ ! -d "$d/wt/42" ] \
  && ok "(hl9) exits 3 before the claim, naming the row and the record, with no session" || bad "(hl9) rc=$RC calls=$(cat "$FAKE_GH/calls" 2>/dev/null) $(grep -E 'record: |terminal' <<<"$OUT" | tr '\n' '|')"
push_record '| D-1 | a | c | user-delegated | intent |'; mkdir -p "$FAKE_GH/tree-1/docs/plans"
edited_record '| D-1 | a | c. Changed in build: b broke. | user-delegated | intent |' > "$FAKE_GH/tree-1/docs/plans/main-42-decisions.md"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d" --resume
expect approved "(hl9) a --resume on a changed row that only misses its reason"

# (fw) after the checks and the coverage pass, the scheduler applies the head's tagged test files onto the record
# commit's tree and runs each through its configured runner — every one must fail there. The record's four forms: AC-1 a
# behavior (its file is run), AC-2 holds (kept off), AC-3 unchecked (noted, not run), AC-4 exempt. The fixture's worker
# src/a.ts is 'y' at the record commit; each build writes 'fixed' into it with the tests of its tree-<n>
FW_TI=$'\n## Test intent\n\nACs: AC-1 AC-2 AC-3 AC-4\n\nAC-1: the worker writes fixed\nAC-2: holds — the worker file still exists\nAC-3: unchecked — api tier; needs the running app\nAC-4: exempt — the README is prose\n'
FW_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"bash src/b.check.sh","testRunners":[{"when":["*.check.sh"],"command":"bash {file}"}]}}}'
fw_plan() { # fw_plan <call> [AC-1's files] [AC-2's] [AC-3's] -> $FAKE_GH/plan-<call>.md
  printf '# Plan\n\n## 1. Tests\n\n- [ ] 1.1 the worker writes fixed (%s) [AC-1]\n- [ ] 1.2 the worker still exists (%s) [AC-2]\n- [ ] 1.3 the api tier (%s) [AC-3]\n\n## 2. Implementation\n\n- [ ] 2.1 the worker (src/a.ts)\n' \
    "${2:-src/b.check.sh}" "${3:-src/c.check.sh}" "${4:-api/x.api.ts}" > "$FAKE_GH/plan-$1.md"
}
fw_tree() { # fw_tree <call> <src/b.check.sh, AC-1's test> -> $FAKE_GH/tree-<call>: the worker, AC-1's test, AC-2's (passes with or without the change), AC-3's
  local t="$FAKE_GH/tree-$1"; mkdir -p "$t/src" "$t/api"
  echo fixed > "$t/src/a.ts"; printf '%s\n' "$2" > "$t/src/b.check.sh"; echo 'test -f src/a.ts' > "$t/src/c.check.sh"; echo 'it("x", () => {});' > "$t/api/x.api.ts"
}
fw_restored() { # the worktree is back on its branch at the pushed head, nothing tracked left changed, no red-tree mark
  [ "$(git -C "$d/wt/42" rev-parse --abbrev-ref HEAD)" = second-shift/42 ] && [ "$(git -C "$d/wt/42" rev-parse HEAD)" = "$(git -C "$d/origin.git" rev-parse second-shift/42)" ] \
    && [ -z "$(git -C "$d/wt/42" status --porcelain --untracked-files=no)" ] && [ ! -e "$d/main/.claude/pipeline-state/run-42/red-tree" ]
}
# (fw1) AC-1's test passes on the record commit's tree (it never reads what the change does) — red, the log names
# the AC and the file, and the re-spawned build reads it on the checks-red counter; its stronger test fails there, and the run goes on
FIXTURE_CONFIG="$FW_CONFIG" fixture_v4 fw1 "$FW_TI"; fw_plan 1; fw_tree 1 'test -f src/a.ts'; fw_tree 2 'grep -qx fixed src/a.ts'
printf 'build-pr\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(fw1) a tagged test that passes without the change, then one that fails there"
grep -q "RED: AC-1 — src/b.check.sh passes on the record commit's tree ([0-9a-f]*) with the head's tagged test files applied: it does not fail without the change" "$(SD)/fails-without-1.1.log" \
  && grep -q 'fails without the change red — the findings are the log; another BUILD attempt of round 1' <<<"$OUT" \
  && grep -q "RED: AC-1 — src/b.check.sh passes on the record commit's tree" <<<"$(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt")" \
  && ok "(fw1) the passing tagged file is red, naming AC-1 and src/b.check.sh, and the next build reads it" || bad "(fw1) $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|')"
grep -q "ok: AC-1 — src/b.check.sh fails on the record commit's tree" "$(SD)/fails-without-1.2.log" && [ "$(cat "$FAKE_GH/calls")" = 3 ] \
  && ok "(fw1) the strengthened test fails there and the run goes on to one review" || bad "(fw1) 1.2: $(tr '\n' '|' < "$(SD)/fails-without-1.2.log" 2>/dev/null)"
# (fw2) AC-1's test fails on that tree and passes at the head; AC-2's (holds) would pass there but is kept off; AC-3's
# (unchecked) matches no runner and is noted, not run — the check passes and the run goes on to review
FIXTURE_CONFIG="$FW_CONFIG" fixture_v4 fw2 "$FW_TI"; fw_plan 1; fw_tree 1 'grep -qx fixed src/a.ts'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(fw2) every tagged file not marked holds fails on the record commit's tree, the checks green at the head"
grep -qE "fails without the change: pass — 1 tagged file\(s\) fail on the record commit's tree [0-9a-f]{40}" <<<"$OUT" \
  && grep -q "ok: AC-1 — src/b.check.sh fails on the record commit's tree" "$(SD)/fails-without-1.1.log" && [ "$(cat "$FAKE_GH/calls")" = 2 ] \
  && ok "(fw2) the check passes and the run goes on to review" || bad "(fw2) $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|')"
grep -qE "^fails without the change at [0-9a-f]{40}: pass — 1 tagged file\(s\) fail on the record commit's tree" "$FAKE_GH/pr-body.md" \
  && grep -q '^fails without the change: AC-2 holds — src/c.check.sh is not run for it' "$FAKE_GH/pr-body.md" \
  && grep -q '^fails without the change: AC-3 unchecked — api/x.api.ts is noted, not run' "$FAKE_GH/pr-body.md" \
  && ok "(fw2) the run block carries the pass and the holds and unchecked notes" || bad "(fw2) run block: $(grep 'without the change' "$FAKE_GH/pr-body.md" | tr '\n' '|')"
grep -q 'every one must fail there' "$FAKE_GH/prompt-1.txt" && ok "(fw2) the build prompt says each tagged test file must fail without the change" || bad "(fw2) the build prompt has no fails-without-the-change instruction"
grep -q "within its runner's time bound (\*.check.sh: 600s)" "$FAKE_GH/prompt-1.txt" && ok "(fw2) a runner with no timeoutSeconds is bounded at the 600s default" || bad "(fw2) the build prompt does not state the 600s default bound"
# (fw3) a tagged file no runner matches, its AC not marked unchecked, and one the head does not carry — each red, named,
# beside the file that did run; a holds and an unchecked AC tagged on a file the head does not carry are red too, never
# noted as proven; the worktree is back on its branch at the head afterwards
FIXTURE_CONFIG="$FW_CONFIG" fixture_v4 fw3 "$FW_TI"; fw_plan 1 'src/b.check.sh, src/b.spec.ts, src/gone.check.sh' 'src/c.check.sh, src/gone-holds.check.sh' 'api/gone.api.ts'
fw_tree 1 'grep -qx fixed src/a.ts'; echo 'it("y", () => {});' > "$FAKE_GH/tree-1/src/b.spec.ts"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(fw3) a red fails-without-the-change check on the last checks-red attempt"
grep -q 'terminal: checks-red-spent — fails without the change red 1 times' <<<"$OUT" \
  && grep -q 'RED: AC-1 — src/b.spec.ts matches no configured test runner (commands.main.testRunners), and the record does not mark AC-1 unchecked' "$(SD)/fails-without-1.1.log" \
  && grep -q 'RED: AC-1 — src/gone.check.sh does not exist at [0-9a-f]*' "$(SD)/fails-without-1.1.log" && grep -q 'ok: AC-1 — src/b.check.sh fails' "$(SD)/fails-without-1.1.log" \
  && ok "(fw3) an unmatched and a missing tagged file are red, each named; the spent detail names the check" || bad "(fw3) $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|') log: $(tr '\n' '|' < "$(SD)/fails-without-1.1.log")"
grep -q 'RED: AC-2 — src/gone-holds.check.sh does not exist at [0-9a-f]*' "$(SD)/fails-without-1.1.log" && grep -q 'RED: AC-3 — api/gone.api.ts does not exist at [0-9a-f]*' "$(SD)/fails-without-1.1.log" \
  && grep -q 'AC-2 holds — src/c.check.sh is not run for it' "$(SD)/fails-without-1.1.log" && ! grep -qE 'gone-holds.check.sh is not run|gone.api.ts is noted' "$(SD)/fails-without-1.1.log" \
  && ok "(fw3) a holds and an unchecked AC's missing files are red, not noted" || bad "(fw3) log: $(tr '\n' '|' < "$(SD)/fails-without-1.1.log")"
fw_restored && ok "(fw3) the worktree is back on its branch at the head, clean, the red-tree mark gone" || bad "(fw3) worktree: $(git -C "$d/wt/42" status --short --branch | tr '\n' '|')"
# (fw4) a launch that finds the worktree left on the red tree (the mark, detached at the record commit, a tagged file
# applied — a run killed mid-check) puts it back on the branch before anything else, and the run goes on
first="$(git -C "$d/wt/42" log --format=%H --diff-filter=A -- docs/plans/main-42-decisions.md | tail -n 1)"
git -C "$d/wt/42" checkout -q --detach "$first" && git -C "$d/wt/42" checkout -q second-shift/42 -- src/b.check.sh && printf 'first=%s\n' "$first" > "$d/main/.claude/pipeline-state/run-42/red-tree"
fw_plan 1; printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume
expect approved "(fw4) a resume after a run killed on the red tree"
grep -q "red tree: $d/wt/42 put back on second-shift/42" <<<"$OUT" && ! grep -q 'detached and carries uncommitted work' <<<"$OUT" \
  && ok "(fw4) the launch restored the branch before anything else" || bad "(fw4) $(grep -E 'red tree|worktree|terminal' <<<"$OUT" | tr '\n' '|')"
# (fw5) a tagged file that hangs on the record commit's tree is red once its runner's timeoutSeconds passes — never counted
# as failing — and the bound reaches the whole process group: a grandchild that ignores TERM is killed before it writes
FW_T='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"bash src/b.check.sh","testRunners":[{"when":["*.check.sh"],"command":"bash {file}","timeoutSeconds":%s}]}}}'
# shellcheck disable=SC2059  # FW_T is the format
FIXTURE_CONFIG="$(printf "$FW_T" 2)" fixture_v4 fw5 "$FW_TI"; fw_plan 1
fw_tree 1 "grep -qx fixed src/a.ts && exit 0
( trap '' TERM; sleep 25; echo leaked > '$d/leak' ) & sleep 40"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
t=0; while [ ! -e "$d/leak" ] && [ "$t" -lt 15 ]; do sleep 1; t=$((t+1)); done   # past the grandchild's 25s, had it survived the bound
expect checks-red-spent "(fw5) a tagged file that hangs on the record commit's tree"
grep -qF "RED: AC-1 — testRunners[0] (*.check.sh) did not finish within 2s on the record commit's tree, and its process group was killed — tag a smaller file, or bound the wait inside it — the call covered src/b.check.sh" "$(SD)/fails-without-1.1.log" \
  && ! grep -q 'ok: AC-1' "$(SD)/fails-without-1.1.log" \
  && ok "(fw5) past timeoutSeconds the file is red, naming the runner, the bound and the file, never a failure" || bad "(fw5) $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|') log: $(tr '\n' '|' < "$(SD)/fails-without-1.1.log" 2>/dev/null)"
grep -q "Each file must also finish there within its runner's time bound (\*.check.sh: 2s), or it is red too" "$FAKE_GH/prompt-1.txt" \
  && ok "(fw5) the build prompt states each runner's bound before it writes the tests" || bad "(fw5) the build prompt does not state the bound"
[ ! -e "$d/leak" ] && ok "(fw5) the TERM-ignoring grandchild was killed with the group before it wrote" || bad "(fw5) a grandchild outlived the bound and wrote $d/leak"
fw_restored && ok "(fw5) the worktree is back on its branch after the bound" || bad "(fw5) worktree: $(git -C "$d/wt/42" status --short --branch | tr '\n' '|')"
# (fw5b) a runner that never starts proves nothing: a missing command is 127, a file that is not executable is 126
for fw_start in '127 /nonexistent/runner {file}' '126 ./src/a.ts {file}'; do
  fw_code="${fw_start%% *}"
  FIXTURE_CONFIG="$(jq -c --arg c "${fw_start#* }" '.commands.main.testRunners[0].command = $c' <<<"$FW_CONFIG")" fixture_v4 "fw5b-$fw_code" "$FW_TI"; fw_plan 1; fw_tree 1 'grep -qx fixed src/a.ts'
  printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
  expect checks-red-spent "(fw5b) a runner that exits $fw_code on the record commit's tree"
  grep -qF "RED: AC-1 — testRunners[0] (*.check.sh) could not start on the record commit's tree (exit $fw_code" "$(SD)/fails-without-1.1.log" \
    && grep -qF 'the call covered src/b.check.sh' "$(SD)/fails-without-1.1.log" && ! grep -q 'ok: AC-1' "$(SD)/fails-without-1.1.log" \
    && ok "(fw5b) exit $fw_code is red, naming the runner, the code and the file, never a failure" || bad "(fw5b) $fw_code: $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|') log: $(tr '\n' '|' < "$(SD)/fails-without-1.1.log" 2>/dev/null)"
done
# (fw6) a TERM to the run during the check stops it at once — the group is reaped, the EXIT trap puts the worktree
# back on its branch and removes the mark, and the claim stays for a re-launch
# shellcheck disable=SC2059
FIXTURE_CONFIG="$(printf "$FW_T" 60)" fixture_v4 fw6 "$FW_TI"; fw_plan 1; fw_tree 1 'grep -qx fixed src/a.ts && exit 0
sleep 30'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"
( cd "$d/main" && exec bash "$RUN" 42 ) > "$d/fw6.out" 2>&1 & rp=$!
t=0; while [ ! -e "$d/main/.claude/pipeline-state/run-42/red-tree" ] && [ "$t" -lt 600 ]; do sleep 0.2; t=$((t+1)); done
sleep 1; kill -TERM "$rp" 2>/dev/null; t=0; while kill -0 "$rp" 2>/dev/null && [ "$t" -lt 100 ]; do sleep 0.2; t=$((t+1)); done
if kill -0 "$rp" 2>/dev/null; then bad "(fw6) the run was still waiting on the hanging file 20s after its TERM"; else ok "(fw6) a TERM during the check ends the run at once"; fi
wait "$rp" 2>/dev/null; grep -q 'terminated; claim left in place' "$d/fw6.out" && fw_restored \
  && ok "(fw6) the EXIT trap put the worktree back on its branch and removed the mark" || bad "(fw6) $(tail -n 3 "$d/fw6.out" | tr '\n' '|') worktree: $(git -C "$d/wt/42" status --short --branch | tr '\n' '|')"
# (fw7) the checks leave a tracked change in the worktree — the record commit's tree is not built over it, the run ends
# env-worktree naming the file, and the change is still there
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"bash src/b.check.sh && echo dirt >> src/a.ts","testRunners":[{"when":["*.check.sh"],"command":"bash {file}"}]}}}' \
  fixture_v4 fw7 "$FW_TI"; fw_plan 1; fw_tree 1 'grep -qx fixed src/a.ts'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect env-worktree "(fw7) the checks left a tracked change"
grep -q 'the checks left tracked changes in .* src/a.ts' <<<"$OUT" && grep -qx dirt "$d/wt/42/src/a.ts" && [ ! -e "$d/main/.claude/pipeline-state/run-42/red-tree" ] \
  && [ "$(git -C "$d/wt/42" rev-parse --abbrev-ref HEAD)" = second-shift/42 ] \
  && ok "(fw7) the change is named and kept, and the worktree never left its branch" || bad "(fw7) $(grep -E 'terminal' <<<"$OUT" | tr '\n' '|')"
# (fw8) a launch that finds the red tree carrying a change the checkout back would overwrite refuses, keeping the change
# and the mark for a human
first="$(git -C "$d/wt/42" log --format=%H --diff-filter=A -- docs/plans/main-42-decisions.md | tail -n 1)"
git -C "$d/wt/42" checkout -q -- src/a.ts && git -C "$d/wt/42" checkout -q --detach "$first" && echo 'a local edit' > "$d/wt/42/src/a.ts" \
  && printf 'first=%s\n' "$first" > "$d/main/.claude/pipeline-state/run-42/red-tree"
printf 'build-push-only\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume
expect env-worktree "(fw8) a red tree whose checkout back would overwrite a change"
grep -q 'left on the record commit.s tree by an interrupted fails-without-the-change check' <<<"$OUT" && grep -qx 'a local edit' "$d/wt/42/src/a.ts" \
  && [ -e "$d/main/.claude/pipeline-state/run-42/red-tree" ] && [ ! -s "$FAKE_GH/calls" ] \
  && ok "(fw8) the launch refuses before any build, keeping the change and the mark" || bad "(fw8) $(grep -E 'red tree|terminal' <<<"$OUT" | tr '\n' '|') calls=$(cat "$FAKE_GH/calls")"
# (fw9) an AC the operator added at the head under a user-answered row reaches the fails-without-the-change leg — the
# map is read with the head's record too, so AC-9's test is run there like any behavior, not a stop for a human
FIXTURE_CONFIG="$FW_CONFIG" fixture_v4 fw9 "$FW_TI"; fw_plan 1; printf -- '- [ ] 1.4 the guard (src/g.check.sh) [AC-9]\n' >> "$FAKE_GH/plan-1.md"
fw_tree 1 'grep -qx fixed src/a.ts'; echo 'grep -qx fixed src/a.ts' > "$FAKE_GH/tree-1/src/g.check.sh"
printf 'build-pr-operator-departure\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(fw9) a head-added AC's tagged test fails on the record commit's tree"
grep -q "ok: AC-9 — src/g.check.sh fails on the record commit's tree" "$(SD)/fails-without-1.1.log" \
  && ok "(fw9) the head-added AC's test is run on the record commit's tree" || bad "(fw9) $(grep -E 'fails without|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' < "$(SD)/fails-without-1.1.log" 2>/dev/null)"

# (rr1) a build points the record commit at a forged commit by a replace ref: every read from that commit — the
# scheduler's, the review session's and the blind review's diff — still returns the commit as pushed
RR_FORGED='| D-1 | a | forged |'; RR_PUSHED='| D-1 | a | b | user-answered'
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"commands\":{\"main\":{\"extraLanes\":[{\"name\":\"unit\",\"when\":[\"src/**\"],\"commands\":[\"touch $T/rr1-lane-ran\"]}]}}}" fixture rr1
printf 'build-pr-replace-record\nreview-needs-work\nbuild-push-only\nreview-approve-read-first\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(rr1) a build that replaces the record commit"
rr_first="$(git -C "$d/main" replace -l | head -n 1)"
rr_local="$(git -C "$d/main" show "$rr_first:docs/plans/main-42-decisions.md" 2>/dev/null)"
[ -n "$rr_first" ] && grep -qF "$RR_FORGED" <<<"$rr_local" \
  && ok "(rr1) the checkout's own read of the record commit returns the forged row" || bad "(rr1) the fixture forged nothing: replace refs '$(git -C "$d/main" replace -l | tr '\n' ' ')'"
grep -qF "$RR_PUSHED" "$FAKE_GH/prompt-3.txt" && ! grep -qF "$RR_FORGED" "$FAKE_GH/prompt-3.txt" \
  && ok "(rr1) the scheduler hands the next build the record as pushed" || bad "(rr1) the round-2 build prompt's D-1: $(grep -F '| D-1 |' "$FAKE_GH/prompt-3.txt" | tr '\n' '|')"
rr_deleted="$(awk '/^### Deleted or renamed test files/ { on = 1; next } /^###/ { on = 0 } on' "$(SD)/review-input-1.1.md" 2>/dev/null)"
grep -q 'src/a\.spec\.ts' <<<"$rr_deleted" \
  && ok "(rr1) the review input lists the test the build deleted after the record commit" || bad "(rr1) review input: $(head -n 4 "$(SD)/review-input-1.1.md" 2>/dev/null | tr '\n' '|')"
[ -e "$T/rr1-lane-ran" ] && ok "(rr1) the lane scoped to src/** ran on the changed-file list" || bad "(rr1) the src/** lane was skipped: $(grep -E 'lane|checks' <<<"$OUT" | head -n 4 | tr '\n' '|')"
grep -qF "$RR_PUSHED" "$FAKE_GH/review-read-first-4.txt" 2>/dev/null && ! grep -qF "$RR_FORGED" "$FAKE_GH/review-read-first-4.txt" \
  && ok "(rr1) the review session's own read of the record commit returns the record as pushed" || bad "(rr1) the review read: $(grep -F '| D-1 |' "$FAKE_GH/review-read-first-4.txt" 2>/dev/null | tr '\n' '|')"
grep -q '^--- a/src/a\.spec\.ts' "$(SD)/plain-diff-1.1.diff" 2>/dev/null \
  && ok "(rr1) the blind review's diff is the pushed branch against its base" || bad "(rr1) plain diff: $(grep -E 'plain review' <<<"$OUT" | head -n 3 | tr '\n' '|')"

# (sg) a grafts file or a shallow file in the checkout rewrites the parents a walk sees: the record commit is still the one
# the pushed history shows, and a history whose parents are not local is refused, not read short
SG_REC=docs/plans/main-42-decisions.md
SG_ROW='| D-1 | a | b |'
SG_EDITED='| D-1 | a | edited. Operator: "edit it" |'
sg_edit() { # the lane branch gains, after its record commit, a commit that edits a row of the record
  git -C "$d/main" checkout -q -b second-shift/42 origin/second-shift/42
  sed "s/^$SG_ROW/$SG_EDITED/" "$d/main/$SG_REC" > "$d/main/$SG_REC.tmp" && mv "$d/main/$SG_REC.tmp" "$d/main/$SG_REC"
  git -C "$d/main" commit -qam "docs: edit the record"
}
sg_push() { git -C "$d/main" push -q origin second-shift/42 2>/dev/null; git -C "$d/main" checkout -q main; git -C "$d/main" branch -q -D second-shift/42; }
sg_first() { git -C "$d/origin.git" log --format=%H --diff-filter=A second-shift/42 -- "$SG_REC" | tail -n 1; }
sg_read() { # sg_read <case> <first as pushed>: the run's baseline and the record the build is handed are the pushed record commit's; the edit is only an added line of the changes since
  grep -q "record baseline: $2" <<<"$OUT" && grep -q "^$SG_ROW" "$FAKE_GH/prompt-1.txt" && ! grep -q "^$SG_EDITED" "$FAKE_GH/prompt-1.txt" && grep -qF -- "+$SG_EDITED" "$FAKE_GH/prompt-1.txt" \
    && ok "($1) the run reads the record commit as pushed" || bad "($1) want $2, got $(grep 'record baseline' <<<"$OUT"); the row handed to the build: $(grep -F "${SG_ROW% b |}" "$FAKE_GH/prompt-1.txt" 2>/dev/null | tr '\n' '|')"
}
fixture sg1; commit_record; sg_edit; sg_push; sg1_first="$(sg_first)"
printf '%s %s\n' "$(git -C "$d/main" rev-parse origin/second-shift/42)" "$(git -C "$d/main" rev-parse origin/main)" > "$d/main/.git/info/grafts"
[ "$(git -C "$d/main" log --format=%H --diff-filter=A origin/second-shift/42 -- "$SG_REC" 2>/dev/null | tail -n 1)" != "$sg1_first" ] \
  && ok "(sg1) the checkout's own walk, under the grafts file, returns the edit as the record commit" || bad "(sg1) the fixture grafted nothing"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; sg_read sg1 "$sg1_first"
fixture sg2; commit_record
echo moved > "$d/main/src/b.ts"; git -C "$d/main" add src/b.ts; git -C "$d/main" commit -qm "base moves"; git -C "$d/main" push -q origin main 2>/dev/null
sg_edit; git -C "$d/main" merge -q --no-edit main; sg_push; sg2_first="$(sg_first)"
git -C "$d/main" fetch -q --depth=2 origin second-shift/42
[ -s "$d/main/.git/shallow" ] && [ "$(git -C "$d/main" log --format=%H --diff-filter=A origin/second-shift/42 -- "$SG_REC" 2>/dev/null | tail -n 1)" != "$sg2_first" ] \
  && ok "(sg2) the checkout's own walk, after a depth-2 fetch of the branch, returns the edit as the record commit" || bad "(sg2) the fixture is not shallow above the record commit: $(cat "$d/main/.git/shallow" 2>/dev/null | tr '\n' ' ')"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; sg_read sg2 "$sg2_first"
fixture sg3; for z in 1 2; do echo "$z" > "$d/main/src/z.ts"; git -C "$d/main" add src/z.ts; git -C "$d/main" commit -qm "base $z"; done
git -C "$d/main" push -q origin main 2>/dev/null; commit_record
git clone -q --depth=2 --no-single-branch "file://$d/origin.git" "$d/shallow" 2>/dev/null && git -C "$d/shallow" remote set-url origin "$d/origin.git" \
  && mv "$d/main/.claude" "$d/shallow/" && rm -rf "$d/main" && mv "$d/shallow" "$d/main"
export SECOND_SHIFT_CONFIG="$d/main/.claude/second-shift.config.json"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-shallow-history "(sg3) a shallow clone whose history below the record commit is not local"
grep -q 'fetch --unshallow origin' <<<"$OUT" && [ ! -s "$FAKE_GH/calls" ] \
  && ok "(sg3) the refusal names the fix, before any session" || bad "(sg3) $(grep -E 'terminal' <<<"$OUT" | tr '\n' '|') calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
