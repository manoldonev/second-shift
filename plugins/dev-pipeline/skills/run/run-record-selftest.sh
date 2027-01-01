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
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"$PX\",\"smokeCommand\":\"true\",\"readyProbe\":\"http://127.0.0.1:$port/\",\"servers\":[{\"name\":\"api\",\"start\":\"true\",\"port\":3999,\"readyUrl\":\"http://127.0.0.1:{port}/\"}],\"storageState\":\"state.json\"}}}" fixture z5 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(z5) a readyProbe that answers 200 is ready"
grep -q -- '--allowedTools' "$FAKE_GH/args-2.txt" && ! grep -qE -- '--mcp-config|Skill\(|frame-compare' "$FAKE_GH/args-2.txt" \
  && ok "(z5) with servers and storageState set, the review gets no browser server and no skill grant" || bad "(z5) review args: $(tr '\n' ' ' < "$FAKE_GH/args-2.txt" | cut -c1-600)"
grep -q 'Compare each screen with its frame, for the parts that the ticket asks for\.' "$FAKE_GH/prompt-2.txt" && ! grep -q 'frame-compare' "$FAKE_GH/prompt-2.txt" \
  && ok "(z5) the review prompt asks for a comparison of each render with its frame, without frame-compare" || bad "(z5) review prompt: $(grep -n 'design frames' "$FAKE_GH/prompt-2.txt" | cut -c1-400)"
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
grep -q 'origin has no second-shift/42, but there is a local branch second-shift/42 — push it (git push -u origin refs/heads/second-shift/42) to resume it, or remove the worktree and the branch' <<<"$OUT" \
  && git -C "$d/main" rev-parse -q --verify refs/heads/second-shift/42 >/dev/null && ok "(ae3) the refusal names the branch and both ways out; the branch is kept" || bad "(ae3) $(grep 'terminal: env' <<<"$OUT")"
nothing_written ae3
# (ae3-odd*) the commands of this refusal and of a tracking ref that cannot be deleted, as pasted, with a name that a shell
# or git would read as more than a name
i=0; for x in "-o'" "a\$(>ran)"; do
  i=$((i+1)); FIXTURE_CONFIG="$(jq -n --arg p "$x/" '{tracker:{type:"github",branchPrefix:$p},paths:{plansDir:"docs/plans"}}')" fixture "ae3-odd$i"
  git -C "$d/main" update-ref "refs/heads/$x/42" main; run_case "$d"; expect env-branch-unpushed "(ae3-odd$i) a local branch $x/42"
  (cd "$d/main" && bash -c "$(sed -n 's/.*push it (\(git push .*\)) to resume it, .*/\1/p' <<<"$OUT")" >/dev/null 2>&1)
  git -C "$d/origin.git" rev-parse -q --verify "refs/heads/$x/42" >/dev/null && [ ! -e "$d/main/ran" ] && ok "(ae3-odd$i) the push command pushes the branch" || bad "(ae3-odd$i) $(grep 'terminal: env' <<<"$OUT")"
  git -C "$d/origin.git" update-ref -d "refs/heads/$x/42"; git -C "$d/main" update-ref -d "refs/heads/$x/42"
  git -C "$d/main" update-ref "refs/remotes/origin/$x/42" main; lock="$d/main/.git/refs/remotes/origin/$x/42.lock"; : > "$lock"
  run_case "$d"; expect env-branch-unpushed "(ae3-odd$i) a stale tracking ref that git cannot delete"; rm -f "$lock"
  (cd "$d/main" && bash -c "$(sed -n 's/.*delete it (\(git update-ref .*\)) and re-launch.*/\1/p' <<<"$OUT")" >/dev/null 2>&1)
  ! git -C "$d/main" rev-parse -q --verify "refs/remotes/origin/$x/42" >/dev/null && [ ! -e "$d/main/ran" ] && ok "(ae3-odd$i) the update-ref command deletes the ref" || bad "(ae3-odd$i) $(grep 'terminal: env' <<<"$OUT")"
done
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
committed_is_receipt() { cmp -s <(committed_record) "$(SD)/receipt.md"; }
fixture fr1
# shellcheck disable=SC2016  # the fake's own script, expanded when it runs
fake_prettier 'sed -i.bak -E "s/^\| (D-1|ID) \|/| \1       |/; s/^\| --- \|/| --------- |/" "$2"; rm -f "$2.bak"'
receipt_sum="$(cksum < "$d/main/.claude/pipeline-state/42-ledger.md")"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(fr1) a padded record passes the first-commit readers and the verdict check"
grep -qF '| D-1       | a | b |' <<<"$(committed_record)" && grep -qF '| ID       | Decision |' <<<"$(committed_record)" && ok "(fr1) the first commit carries the formatted table" || bad "(fr1) committed: $(committed_record | grep -m 1 'D-1')"
[ "$(tr '\n' ' ' < "$d/fmt-args" 2>/dev/null)" = '--write docs/plans/main-42-decisions.md ' ] && [[ "$(cat "$d/fmt-cwd" 2>/dev/null)" == */fr1/wt/42 ]] \
  && ok "(fr1) prettier writes the record from the worktree, where the consumer's config and ignore file resolve" || bad "(fr1) args: $(cat "$d/fmt-args" 2>/dev/null) cwd: $(cat "$d/fmt-cwd" 2>/dev/null)"
[ ! -e "$d/main/.claude/pipeline-state/42-ledger.md" ] && [ "$(cksum < "$(SD)/receipt.md")" = "$receipt_sum" ] && [ "$(grep -c "record: the receipt moved from .*/42-ledger\.md to .*/run-42/.*/receipt\.md" <<<"$OUT")" = 1 ] \
  && ok "(fr1) the receipt moves to the run folder unformatted, and one log line names both places" || bad "(fr1) $(grep 'record:' <<<"$OUT" | tr '\n' '|')"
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

# (mv) the receipt moves only after the record commit is on origin, and a move that fails does not stop the run
receipt_kept() { [ -f "$d/main/.claude/pipeline-state/42-ledger.md" ] && [ ! -e "$(SD)/receipt.md" ] && ! grep -q 'the receipt moved' <<<"$OUT"; }
fixture mv-push; printf '#!/bin/sh\nexit 1\n' > "$d/origin.git/hooks/pre-receive"; chmod +x "$d/origin.git/hooks/pre-receive"
run_case "$d"; expect env-push "(mv-push) origin refuses the record commit"
receipt_kept && ok "(mv-push) the receipt stays at its place" || bad "(mv-push) $(grep 'record:' <<<"$OUT" | tr '\n' '|')"
fixture mv-fail; mkdir -p "$T/mvdead"; printf '#!/usr/bin/env bash\ncase "$*" in *receipt.md) echo "mv: Permission denied" >&2; exit 1 ;; esac; exec %s "$@"\n' "$(command -v mv)" > "$T/mvdead/mv"; chmod +x "$T/mvdead/mv"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; PATH="$T/mvdead:$PATH" run_case "$d"; expect approved "(mv-fail) a receipt that cannot be moved"
receipt_kept && grep -q 'record: the receipt could not be moved from .*/42-ledger\.md .*(mv: Permission denied); the run goes on' <<<"$OUT" \
  && ok "(mv-fail) the log gives the reason" || bad "(mv-fail) $(grep 'record:' <<<"$OUT" | tr '\n' '|')"
fixture mv-committed; commit_record; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(mv-committed) a branch that already has its record"
receipt_kept && ok "(mv-committed) the receipt is neither read nor moved" || bad "(mv-committed) $(grep 'record:' <<<"$OUT" | tr '\n' '|')"

# (sr-kept) an earlier run's record and plan are on the base: the new receipt replaces the record, and the old plan goes
fixture sr-kept; mkdir -p "$d/main/docs/plans"; SR_REC=docs/plans/main-42-decisions.md; SR_PLAN=docs/plans/main-42-plan.md
sed 's/^| D-1 | a | b |/| D-1 | a | from the earlier run |/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/main/$SR_REC"
printf -- '# Plan\n\n- [x] 1.1 the earlier work (src/a.spec.ts) [AC-1]\n' > "$d/main/$SR_PLAN"
git -C "$d/main" add docs/plans; git -C "$d/main" commit -qm "feat: the earlier run"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sr-kept) an earlier record is on the base"
sr_first="$(git -C "$d/origin.git" log --format=%H --reverse main..second-shift/42 | head -n 1)"
sr_files="$(git -C "$d/origin.git" show --no-renames --format= --name-status "$sr_first" | tr '\t\n' ' |')"
grep -q "record baseline: $sr_first" <<<"$OUT" && [ "$sr_files" = "M $SR_REC|D $SR_PLAN|" ] \
  && ok "(sr-kept) the record commit rewrites the record, removes the earlier plan and is the baseline" || bad "(sr-kept) $sr_files $(grep 'record baseline' <<<"$OUT")"
grep -qF '| D-1 | a | b |' "$FAKE_GH/prompt-1.txt" && ! grep -qF 'from the earlier run' "$FAKE_GH/prompt-1.txt" \
  && ok "(sr-kept) the build gets the new receipt" || bad "(sr-kept) the build's row: $(grep -F '| D-1 |' "$FAKE_GH/prompt-1.txt" | tr '\n' '|')"

# (ig) a config that still sets the ignored test keys: one log line, no runner call, and a build with no task plan and no
# test for its criterion reaches a review that is asked for the test
fixture_v4() { # fixture_v4 <case> <test intent section>
  fixture "$1" "- true" "$2"; sed 's/^Receipt: v3$/Receipt: v4/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
}
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"commands\":{\"main\":{\"test\":\"true\",\"testRunners\":[{\"when\":[\"*\"],\"command\":\"touch $T/ig-runner-ran {file}\"}],\"testSupport\":[\"src/*\"]}}}" \
  fixture_v4 ig $'\n## Test intent\n\nACs: AC-1\n\nAC-1: a duplicate import answers 409\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(ig) a build with no task plan and no test for its criterion"
[ "$(grep 'config: ignored' <<<"$OUT" | sed 's/.*config: /config: /')" = 'config: ignored, and can be deleted: commands.main.testRunners, commands.main.testSupport' ] \
  && [ ! -e "$T/ig-runner-ran" ] \
  && ok "(ig) one line names the ignored keys, and the runner command never runs" || bad "(ig) $(grep 'config:' <<<"$OUT" | tr '\n' '|')"
ig_block="$(sed -n '/SHARED-BEGIN review-criterion-tests/,/SHARED-END review-criterion-tests/p' "$SCRIPT_DIR/../review/SKILL.md" | sed -e '1d;$d' -e 's/^   //')"
[ -n "$ig_block" ] && grep -qxF -- "$ig_block" "$FAKE_GH/prompt-2.txt" \
  && ok "(ig) the review is asked for the test that proves each criterion" || bad "(ig) the review prompt has no such text"
grep -q "Your first commit after the record commit [0-9a-f]* is a task plan at docs/plans/main-42-plan.md" "$FAKE_GH/prompt-1.txt" \
  && ok "(ig) the build prompt asks for the plan at its path" || bad "(ig) the build prompt has no plan instruction"
grep -q "^3\. '## Before you merge'.* Name also each record row whose Resolution holds a 'Verify:' sentence: say what a person must set up, whether it is due before the merge or before the deploy, and how to check it\." "$FAKE_GH/prompt-1.txt" \
  && ok "(ig) the '## Before you merge' item asks for each row that a person must set up" || bad "(ig) the '## Before you merge' item does not ask for the 'Verify:' rows"
grep -q "^Your first commit after the record commit.* A task is work that you can do in this session\. A record row whose Resolution holds a 'Verify:' sentence is setup work for a person, not a task\." "$FAKE_GH/prompt-1.txt" \
  && ok "(ig) the task-plan paragraph keeps a person's setup work out of the tasks" || bad "(ig) the task-plan paragraph does not say that a 'Verify:' row is not a task"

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
ROW="$(grep '^| D-' "$(SD)/receipt.md")"; NEW='| c. Operator: "make it c" |'; NEW="${ROW/| b |/$NEW}"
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
# (hl7) an older claude-design record with leftover design lines and a committed frame runs, on a branch and as a receipt from disk
HL_OLD_FRAMES=$'\n## Design frames\n\n'"$(tree_frames design/a.html)"$'\n\n'"$OLD_DESIGN_LINES"$'\n'
HL_CD_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"$PX\",\"smokeCommand\":\"true\"}}}"
FIXTURE_FILES=design/a.html FIXTURE_CONFIG="$HL_CD_CONFIG" fixture hl7 "- true" "$HL_OLD_FRAMES"; commit_record
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl7) a committed claude-design record with leftover design lines"
grep -q 'record lint: the record at [0-9a-f]* lints clean' <<<"$OUT" \
  && ok "(hl7) its head lints clean and the run goes on to its review" || bad "(hl7) $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log")"
FIXTURE_FILES=design/a.html FIXTURE_CONFIG="$HL_CD_CONFIG" fixture hl7b "- true" "$HL_OLD_FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(hl7b) the same record as a receipt from disk"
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
  && grep -q 'lets an outsider do something.* link alone does not count' <<<"$hl_reds" \
  && ok "(hl8) no check or review ran on the red head, and the next build is handed each finding uncut, with the limit on a link" || bad "(hl8) calls=$(cat "$FAKE_GH/calls") $(grep -E 'record lint|terminal' <<<"$OUT" | tr '\n' '|') log=$(tr '\n' '|' 2>/dev/null < "$(SD)/record-lint-1.1.log") prompt-2: $(sed -n '/^## Red check output/,$p' "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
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
