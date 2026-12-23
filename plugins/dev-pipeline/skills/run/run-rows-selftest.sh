#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-rows-selftest.sh — run.sh scenario slice: contract-inventory rows: tracker and git read
# failures, close-out, the review input.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-rows-selftest] contract-inventory rows"

# B13 J4: an unreadable tracker MID-RUN is staleness-unreadable, exit 1 (fail closed), never read as OPEN
fixture rd; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-state-dies" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue view" ] && [[ "\$*" == *state* ]]; then n=\$(cat "\$FAKE_GH/state-reads" 2>/dev/null || echo 0); n=\$((n+1)); echo \$n > "\$FAKE_GH/state-reads"; [ "\$n" -ge 3 ] && exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-state-dies"; RUN_GH="$T/bin/gh-state-dies" run_case "$d"; expect staleness-unreadable "[B13 J4] tracker unreadable before round 2"; [ "$RC" -eq 1 ] && ok "[B13] exit 1" || bad "[B13] exit $RC"

# B16: two open PRs on the head
fixture re; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-two-prs" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "pr list" ]; then printf '7\n8\n'; exit 0; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-two-prs"; RUN_GH="$T/bin/gh-two-prs" run_case "$d"; expect pr-ambiguous "[B16] more than one open PR on the head"; [ "$RC" -eq 1 ] && ok "[B16] exit 1" || bad "[B16] exit $RC"

# C1 C2: an absent config means every default; a present-but-unparseable one is a refusal
fixture rf; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; rm "$d/main/.claude/second-shift.config.json"
( cd "$d/main" && git push -q origin main:second-shift/41 ) 2>/dev/null   # C7's plurality scan needs one candidate: <prefix><numeric key>
OUT="$( cd "$d/main" && env -u SECOND_SHIFT_CONFIG bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "[C1] no config file: github, ready-for-dev, docs/plans, the scanned prefix"
fixture rg; echo '{not json' > "$d/main/.claude/second-shift.config.json"; run_case "$d"; expect env-config-unparseable "[C2] an unparseable config never falls back to defaults"; [ "$RC" -eq 2 ] && ok "[C2] exit 2" || bad "[C2] exit $RC"

# D3: a failed label swap leaves the queue label and stops
fixture rh; cat > "$T/bin/gh-edit-dies" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue edit" ]; then echo 'HTTP 401: Bad credentials (https://api.github.com/graphql)' >&2; exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-edit-dies"; RUN_GH="$T/bin/gh-edit-dies" run_case "$d"; expect env-claim-failed "[D3] the swap failed"
[[ "$OUT" == *'[run] terminal: env-claim-failed — could not swap ready-for-dev -> in-progress on #'*' (HTTP 401: Bad credentials (https://api.github.com/graphql)); the queue label is left in place'* ]] \
  && ok "[D3] the detail line names the failed swap's error" || bad "[D3] detail: $(grep 'terminal: env-claim-failed' <<<"$OUT")"
grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -f "$FAKE_GH/calls" ] && ok "[D3] queue label intact, nothing spawned" || bad "[D3] labels: $(tr '\n' ' ' < "$FAKE_GH/labels"), calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"

# E12: a PR whose body cannot be read is a tracker read failure — exit 2, never waved through and never blamed on the build
fixture ri; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-prview-dies" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "pr view" ] && [[ "\$*" == *body* ]]; then exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-prview-dies"; RUN_GH="$T/bin/gh-prview-dies" run_case "$d"; expect env-tracker-unreadable "[E12] unreadable PR body"; [ "$RC" -eq 2 ] && ok "[E12] exit 2" || bad "[E12] exit $RC"

# E20: an untracked file the review left at close-out is archived, and the approved worktree is removed
fixture rj; printf 'build-pr\nreview-approve-dirty\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20] the review left an untracked file behind"
toc="$(tar -tf "$(SD)/quarantine-closeout.tar" 2>&1)"
[ "$RC" -eq 0 ] && [ ! -d "$d/wt/42" ] && grep -qx review-scratch.txt <<<"$toc" && ok "[E20] exit 0, the file is in quarantine-closeout.tar and the worktree is removed" || bad "[E20] rc=$RC, worktree $([ -d "$d/wt/42" ] && echo kept || echo gone), archive: $(tr '\n' ' ' <<<"$toc")"

# E20-rd: an old config that still names paths.runtimeData changes nothing at close-out: ignored files go with the worktree,
# and an untracked file under a named path is archived like any other
OLD_RT='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans","runtimeData":[".claude/storage","review-scratch.txt"]}}'
FIXTURE_CONFIG="$OLD_RT" fixture rt1; printf 'build-pr\nreview-approve-runtime\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20-rd] ignored data under a path the old config names"
[ "$RC" -eq 0 ] && [ ! -d "$d/wt/42" ] && ! grep -qE 'runtimeData|runtime data|left in place' <<<"$OUT" && ok "[E20-rd] exit 0, the worktree is removed and the run says nothing about the key" || bad "[E20-rd] rc=$RC, worktree $([ -d "$d/wt/42" ] && echo kept || echo gone): $(grep 'worktree ' <<<"$OUT" | tail -n 1)"
FIXTURE_CONFIG="$OLD_RT" fixture rt4; printf 'build-pr\nreview-approve-dirty\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20-rd] an untracked file under a path the old config names"
toc="$(tar -tf "$(SD)/quarantine-closeout.tar" 2>&1)"
[ ! -d "$d/wt/42" ] && grep -qx review-scratch.txt <<<"$toc" && ok "[E20-rd] the file is archived and the worktree is removed" || bad "[E20-rd] worktree $([ -d "$d/wt/42" ] && echo kept || echo gone), archive: $(tr '\n' ' ' <<<"$toc")"
fixture rt3; printf 'build-pr\nreview-approve-runtime\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20-rd] no paths.runtimeData declared"
[ ! -d "$d/wt/42" ] && ok "[E20-rd] key absent: close-out removes as before" || bad "[E20-rd] key absent but the worktree was kept"

# F7 F18 H13: Figma servers, the figma-faithful sequence and the render-unavailable rule appear only on a frames ticket
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rk "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[F7] frames ticket"
grep -q 'mcp__figma' "$FAKE_GH/args-1.txt" && grep -q 'mcp__figma' "$FAKE_GH/args-2.txt" && ok "[F7] Figma servers allowed in both sessions on a frames ticket" || bad "[F7] Figma servers missing"
grep -q 'figma-faithful' "$FAKE_GH/prompt-1.txt" && grep -q 'three rounds per screen' "$FAKE_GH/prompt-1.txt" && ok "[F18] the build prompt carries the figma-faithful sequence" || bad "[F18] sequence missing"
grep -q 'render-unavailable' "$FAKE_GH/prompt-2.txt" && ok "[H13] the review prompt carries the render-unavailable rule" || bad "[H13] rule missing"
grep -qF "The record has RS-n rows, so dispatch one design-fidelity reviewer with the Agent tool: design-toolkit:figma-faithful-reviewer." "$FAKE_GH/prompt-2.txt" && grep -qF "It is 'figma' here." "$FAKE_GH/prompt-2.txt" \
  && grep -qF "post 'verdict: needs-work' with line 3 'reason: seat-unavailable'." "$FAKE_GH/prompt-2.txt" && grep -qx 'Dispatch no other reviewer.' "$FAKE_GH/prompt-2.txt" \
  && ok "[F7] a frames record has the review dispatch its one design-fidelity reviewer by design.provider, and stop on seat-unavailable" || bad "[F7] the design-fidelity dispatch is missing from the frames review prompt"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qx '2. Write the token and component plan.' "$FAKE_GH/prompt-1.txt" && ! grep -q 'design-faithful' "$FAKE_GH/prompt-1.txt" \
  && ok "provider figma: the build prompt names the figma-faithful sequence and no other" || bad "provider figma: build sequence: $(grep -n 'faithful' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-1.txt" && grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-2.txt" && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider figma: both sessions are granted both Figma server names and not DesignSync" || bad "provider figma: grants: $(grep -ho 'mcp__[a-z_]*figma[a-z_]*\|DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" | tr '\n' ' ')"
grep -qE ',mcp__claude_ai_Figma(,|$)' "$FAKE_GH/args-1.txt" && grep -qE ',mcp__claude_ai_Figma(,|$)' "$FAKE_GH/args-2.txt" \
  && ok "provider figma: both sessions are granted the claude.ai Figma connector" || bad "provider figma: connector grant: $(grep -hoi 'mcp__[a-z_]*figma[a-z_]*' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" | tr '\n' ' ')"
FC_URL="A row's frame cell holds the screen's figma.com node URL, or a bare node id. Open a URL with the Figma tools, by the Figma MCP server's URL rule. A branch URL's file is its branch."
FC_BARE="A bare id is a node of the one design file that the ticket or its comments link. The design files are the distinct file keys of figma.com/design/, /file/ and /proto/ links: node ids do not count, /board/, /make/ and /slides/ links are ignored, and a branch link is its own file."
FC_BUILD="With no such file, or more than one, skip only the rows you cannot resolve. Still compare every other row, and name the unresolved rows in the PR body."
FC_REVIEW="With no such file, or more than one, or a frame you cannot open (no access, a deleted node, or no Figma server), you cannot approve: post 'verdict: needs-work' with line 3 'reason: frames-unlocatable'."
frames_cell_rule_present() { # frames_cell_rule_present <label>: both prompts carry the frame-cell rule, the build its skip rule, the review its stop
  grep -qF "$FC_URL" "$FAKE_GH/prompt-1.txt" && grep -qF "$FC_BARE" "$FAKE_GH/prompt-1.txt" && grep -qF "$FC_BUILD" "$FAKE_GH/prompt-1.txt" && ! grep -qF "$FC_REVIEW" "$FAKE_GH/prompt-1.txt" \
    && grep -qF "$FC_URL" "$FAKE_GH/prompt-2.txt" && grep -qF "$FC_BARE" "$FAKE_GH/prompt-2.txt" && grep -qF "$FC_REVIEW" "$FAKE_GH/prompt-2.txt" && ! grep -qF "$FC_BUILD" "$FAKE_GH/prompt-2.txt" \
    && ok "$1: the build and the review open a frame cell by its URL or the ticket's one design file; the build skips and names what it cannot resolve, the review stops on frames-unlocatable" \
    || bad "$1: frame-cell rule: $(grep -c 'frame cell' "$FAKE_GH/prompt-1.txt") build, $(grep -c 'frame cell' "$FAKE_GH/prompt-2.txt") review line(s)"
}
frames_cell_rule_present "provider figma"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkc "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | detail | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider claude-design: frames ticket"
grep -qx 'This ticket has design frames. Follow the design-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -q 'three rounds per screen' "$FAKE_GH/prompt-1.txt" && ! grep -q 'figma' "$FAKE_GH/prompt-1.txt" \
  && ok "provider claude-design: the build prompt names the design-faithful sequence and nothing of figma" || bad "provider claude-design: build sequence: $(grep -n 'faithful\|figma' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
grep -q ',DesignSync' "$FAKE_GH/args-1.txt" && grep -q ',DesignSync' "$FAKE_GH/args-2.txt" && ! grep -q 'mcp__figma\|mcp__plugin_figma\|mcp__claude_ai_Figma' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider claude-design: both sessions are granted DesignSync and no Figma server" || bad "provider claude-design: grants: $(grep -ho 'mcp__[a-z_]*figma[a-z_]*\|DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" | tr '\n' ' ')"
leak=""; for s in "$FC_URL" "$FC_BARE" "$FC_BUILD" "$FC_REVIEW"; do grep -qF "$s" "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" && leak="$leak [${s:0:40}]"; done
[ -z "$leak" ] && grep -qF 'with the Agent tool: design-toolkit:design-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && ok "provider claude-design: neither the build nor the review prompt carries the figma frame-cell rule or the frames-unlocatable stop" || bad "provider claude-design: leaked into a prompt:$leak"
fixture rkn "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-smoke-unconfigured "no provider: frames ticket"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-1.txt" && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" \
  && ok "no provider: a frames record builds on the figma sequence and grants" || bad "no provider: $(grep -n 'faithful' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rku "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "no provider: frames ticket reviewed"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:figma-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-1.txt" && grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-2.txt" && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && grep -qE ',mcp__claude_ai_Figma(,|$)' "$FAKE_GH/args-1.txt" && grep -qE ',mcp__claude_ai_Figma(,|$)' "$FAKE_GH/args-2.txt" \
  && ok "no provider: the review dispatches figma-faithful-reviewer, the family the build and both grants follow, the connector included" || bad "no provider: build and review disagree: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
frames_cell_rule_present "no provider"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkf "- true" $'\n## Design frames\n\nHandoff: https://claude.ai/design/p/abc123\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider figma, claude.ai/design handoff URL"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:figma-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && grep -q ',mcp__figma,mcp__plugin_figma_figma' "$FAKE_GH/args-2.txt" && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider figma with a claude.ai/design URL: build, grants and review all stay figma" || bad "provider figma, claude.ai URL: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkg "- true" $'\n## Design frames\n\nHandoff: https://www.figma.com/design/abc123/screen?node-id=1-2\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | detail | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider claude-design, figma.com handoff URL"
grep -qx 'This ticket has design frames. Follow the design-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:design-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && grep -q ',DesignSync' "$FAKE_GH/args-2.txt" && ! grep -q 'mcp__figma\|mcp__plugin_figma\|mcp__claude_ai_Figma' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider claude-design with a figma.com URL: build, grants and review all stay claude-design" || bad "provider claude-design, figma URL: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
# F20: the review session reviews the diff itself — no Skill, no Workflow, no staging or review-context lint; Agent stays
# for the design-fidelity reviewer, and the session runs in the foreground
fixture rpanel; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[F20] review tools"
ral=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-2.txt" | tail -n 1); bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1)
extra=""; for t in Skill Workflow 'Bash(find *)' 'Bash(cp *)' 'Bash(shasum *)' 'Bash(bash *check-review-context.sh*)'; do case ",$ral," in *",$t,"*) extra="$extra $t" ;; esac; done
[ -z "$extra" ] && ok "[F20] the review allowlist drops every grant the review-lead panel used" || bad "[F20] review allowlist still grants:$extra"
miss=""; for t in Read Grep Glob Agent 'Bash(git *)' 'Bash(gh issue view*)' 'Bash(bash *verdict-check.sh*)'; do case ",$ral," in *",$t,"*) ;; *) miss="$miss $t" ;; esac; done
[ -z "$miss" ] && ok "[F20] the review keeps its reads, the ticket read, the checker and Agent for the design-fidelity reviewer" || bad "[F20] review allowlist lacks:$miss"
grep -qx 'CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1' "$FAKE_GH/env-2.txt" && ! grep -q 'CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS' "$FAKE_GH/env-2.txt" \
  && ok "[F20] the review spawn turns background tasks off and sets no background wait" || bad "[F20] review env: $(tr '\n' ' ' < "$FAKE_GH/env-2.txt")"
case ",$bal," in *,Workflow,*) bad "[F20] the build session was given Workflow" ;; *) ok "[F20] the build allowlist is unchanged" ;; esac
sdir=$(grep -A1 -x -- '--add-dir' "$FAKE_GH/args-2.txt" | grep -- '-scratch\.' | head -n 1)
[ -n "$sdir" ] && grep -qF "Your scratch directory is $sdir (already added to this session)." "$FAKE_GH/prompt-2.txt" \
  && ok "[F20] the review is handed the run's scratch dir, and its prompt names it" || bad "[F20] scratch dir '${sdir:-none}' not added to the review, or not named in its prompt"
case ",$ral," in *",Bash(gh api"*) bad "[F20] the review session may call gh api (it can DELETE)" ;; *) ok "[F20] the review session gets no gh api" ;; esac

# a row that says where a rule applies is checked against every caller at the head
grep -qF "A \`user-answered\` or \`ticket-sourced\` row can say where or to what a rule applies. Look at every caller of the unit that holds the rule, in the repository at the head." "$FAKE_GH/prompt-2.txt" \
  && grep -qF 'A caller that only passes an opt-in along is followed up to the callers that decide it.' "$FAKE_GH/prompt-2.txt" \
  && grep -qF 'A caller that the row or the ticket itself names as outside the rule does not count.' "$FAKE_GH/prompt-2.txt" \
  && grep -qF "Any other caller left outside the rule is a \`[blocker]\` at that caller's file:line, with a concrete input" "$FAKE_GH/prompt-2.txt" \
  && ! grep -q 'LOCKSTEP-' "$FAKE_GH/prompt-2.txt" \
  && ok "[row-reach] the review prompt checks a where-the-rule-applies row against every caller" || bad "[row-reach] the reach clause is missing from the review prompt"

# B10: a verdict binds only from the account the scheduler writes with — on a public repo anyone can
# comment, and a needs-work body is pasted into the next BUILD prompt. The fake gh posts the verdict as FAKE_VERDICT_AUTHOR
fixture rauth; printf 'build-pr\nreview-approve\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_VERDICT_AUTHOR=stranger run_case "$d"
expect review-unbound "[B10] a verdict posted by a stranger's account"
[ ! -f "$FAKE_GH/prompt-4.txt" ] && ok "[B10] no BUILD spawned on a stranger's verdict" || bad "[B10] a stranger's verdict drove another round"

# H13: a review that could not render stops the run as env-not-ready; it does not spend a round
fixture rru; printf 'build-pr\nreview-render-unavailable\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect env-not-ready "[H13] verdict: needs-work with reason: render-unavailable"
[ ! -f "$FAKE_GH/prompt-3.txt" ] && ok "[H13] no second BUILD after render-unavailable" || bad "[H13] render-unavailable spent a round"

# C2: an unmigrated v2 config is refused before anything is written, never half-honored (the commands
# key is then the sole key or the main checkout's name, the rule the pre-commit hook applies)
si=0; for stale in '"topology":{"type":"standalone","repos":{"x":{"path":".","baseBranch":"main"}}}' '"stageParams":{"formatGlob":"*"}' '"grillWaivers":{}' '"configVersion":2'; do
  FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"commands\":{\"main\":{\"lint\":null,\"typecheck\":null,\"test\":\"true\"}},$stale}" fixture "rstale$si"; si=$((si + 1))
  printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-config-stale "[C2] v2 config (${stale%%:*})"
  [ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && printf '%s\n' "$OUT" | grep -q 'v2-to-v3.md' && ok "[C2] exit 2, nothing written, the migration doc named (${stale%%:*})" || bad "[C2] rc=$RC, calls=$([ -f "$FAKE_GH/calls" ] && echo yes || echo no) (${stale%%:*})"
done
FIXTURE_CONFIG='{"configVersion":3,"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":null,"typecheck":null,"test":"true"}}}' fixture rv3
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[C2] a v3 config runs"
FIXTURE_CONFIG='{"configVersion":4,"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":null,"typecheck":null,"test":"true"}}}' fixture rv4
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-config-stale "[C2] a configVersion 4 config"
[ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && printf '%s\n' "$OUT" | grep -q 'upgrade the marketplace pin' && ok "[C2] exit 2, nothing written, the pin upgrade named (configVersion 4)" || bad "[C2] rc=$RC, calls=$([ -f "$FAKE_GH/calls" ] && echo yes || echo no) (configVersion 4)"

# I14 I16: a session with no result JSON (killed at its bound) is reported unpriced, never as $0
fixture rcost; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"; RUN_BUILD_TIMEOUT=2 run_case "$d"; expect build-blocked "[I16] a build killed at its bound"
grep -q 'unpriced' "$FAKE_GH/issue-comments" && ok "[I16] the closing comment says the run is unpriced" || bad "[I16] a killed session was priced as \$0: $(grep cost_usd "$FAKE_GH/issue-comments" | tail -n 1)"
printf '%s\n' "$OUT" | grep -q 'unpriced' && ok "[I16] the operator is told a session is unpriced" || bad "[I16] nothing said about the unpriced session"
scr="$(sed -n 's/^.* \[run\] scratch: \(.*\) (both sessions.*$/\1/p' <<<"$OUT")"; toc="$(tar -tf "$(SD)/scratch.tar" 2>&1)"
[ -n "$scr" ] && [ ! -e "$scr" ] && grep -qx './probe-1.txt' <<<"$toc" \
  && ok "a blocked run's scratch dir is archived into \$STATE as evidence and removed" || bad "blocked run scratch '${scr:-none}'"
fixture rk2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
! grep -q 'mcp__figma\|mcp__claude_ai_Figma' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" && ! grep -q 'figma-faithful' "$FAKE_GH/prompt-1.txt" && ok "[F7 F18] neither on a ticket without frames" || bad "[F7 F18] leaked onto a frames-less ticket"

# H9: two states rendering pixel-identical is red
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rl "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n| RS-2 | a | empty | 1:3 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[H9] two states with identical pixels are red"
grep -qi 'identical' "$(SD)"/smoke-1.1.log 2>/dev/null && ok "[H9] the log names the identical render" || bad "[H9] log: $(head -3 "$(SD)"/smoke-1.1.log 2>/dev/null | tr '\n' '|')"

# H11: frames declared but no render/smoke command configured
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma"}}' fixture rm1 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-smoke-unconfigured "[H11] no liveRender.command"; [ "$RC" -eq 2 ] && ok "[H11] exit 2" || bad "[H11] exit $RC"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\"}}}" fixture rm2 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-smoke-unconfigured "[H11] a render command with no smokeCommand"

# I5: with several binding comments the LAST wins
fixture rn; printf 'build-pr\nreview-two-verdicts\n' > "$FAKE_CLAUDE_PLAN"; FAKE_ORDER=needs-work,approve run_case "$d"; expect approved "[I5] needs-work then approve: approve wins"
fixture rn2; printf 'build-pr\nreview-two-verdicts\n' > "$FAKE_CLAUDE_PLAN"; FAKE_ORDER=approve,needs-work run_case "$d" --max-rounds 1; expect rounds-spent "[I5] approve then needs-work: needs-work wins"

# I6 K12: a head that moved under the review unbinds its verdict; a dark review is re-spawned ONCE, no round spent
fixture ro; printf 'build-pr\nreview-approve-and-push\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I6 K12] the second review binds"
[ "$(cat "$FAKE_GH/calls")" = 3 ] && grep -q 'reviewed: ' "$FAKE_GH/prompt-3.txt" && ok "[I6] the approve for the pre-push head was rejected; one review re-spawned, no build" || bad "[I6] calls=$(cat "$FAKE_GH/calls")"
printf '%s\n' "$OUT" | grep -q '1 round' && ok "[K12] the retry spent no round" || bad "[K12] round count wrong"
[ -f "$(SD)/checks-1.1-retry1.log" ] && ok "[I6] the checks re-ran on the moved head before the re-spawn" || bad "[I6] no checks on the moved head: $(cd "$(SD)" && echo checks-*)"
# a head that moves during the checks (a push, or GitHub's 'Update branch' merge) is checked again before any review is
# spawned: a review would read and name the new head, and no verdict could bind to the head the checks passed
cat > "$T/bin/move-head-once" <<'EOF'
#!/usr/bin/env bash
[ -f "$1" ] && exit 0; touch "$1"
c="$(mktemp -d)"; git clone -q -b "$(git rev-parse --abbrev-ref HEAD)" "$(git remote get-url origin)" "$c" 2>/dev/null
echo merged >> "$c/work.txt"; git -C "$c" commit -qam "merge main into the branch"; git -C "$c" push -q origin HEAD 2>/dev/null; rm -rf "$c"
EOF
chmod +x "$T/bin/move-head-once"
fixture hm1 "- bash $T/bin/move-head-once $T/hm1-moved"; printf 'build-pr\nreview-approve-fetched\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I6] a head that moved during the checks is checked again, and the one review binds"
[ "$(cat "$FAKE_GH/calls")" = 2 ] && [ -f "$(SD)/checks-1.1-retry1.log" ] && [ ! -f "$(SD)/review-1.1.prompt" ] \
  && ok "[I6] no review was spawned on the head the checks had passed; the checks re-ran on the moved one" || bad "[I6] calls=$(cat "$FAKE_GH/calls"), state: $(cd "$(SD)" && echo checks-* review-*.prompt)"
# a review that names the head it found moved under it is a moved head, not a dark review: the checks run on that head first
fixture hm2; printf 'build-pr\nreview-push-approve-new\nreview-approve-fetched\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I6] a review that named the head it moved to: the checks re-run there, and the next review binds"
[ "$(cat "$FAKE_GH/calls")" = 3 ] && [ -f "$(SD)/checks-1.1-retry1.log" ] && ok "[I6] one review re-spawned, after the checks on the moved head" || bad "[I6] calls=$(cat "$FAKE_GH/calls"), checks: $(cd "$(SD)" && echo checks-*)"
fixture ro2; printf 'build-pr\nreview-silent\nreview-silent\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "[K12] two dark reviews"
[ "$(cat "$FAKE_GH/calls")" = 3 ] && [ "$RC" -eq 5 ] && ok "[K12] exactly one retry, then exit 5" || bad "[K12] calls=$(cat "$FAKE_GH/calls") rc=$RC"

# I10: added skips and an edited CI config reach the review input
fixture rp; printf 'build-skip-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] run"
grep -q 'it.skip' "$(SD)/review-1.1.prompt" && grep -q 'ci.yml' "$(SD)/review-1.1.prompt" && ok "[I10] the added skip and the CI edit are named in the review input" || bad "[I10] not surfaced"
rh="$(sed -n 's/.* is already checked out at the head \([0-9a-f]\{40\}\), .*/\1/p' "$(SD)/review-1.1.prompt" | head -n 1)"
[ -n "$rh" ] && [ "$rh" = "$(git -C "$d/origin.git" rev-parse refs/heads/second-shift/42)" ] \
  && ! grep -q 'Check out the PR head' "$(SD)/review-1.1.prompt" \
  && ok "[I10] the review prompt names the pushed head it is checked out at, and asks for no checkout" || bad "[I10] head in the prompt: [$rh]"
rsec() { awk -v h="### $1" 'index($0, h) == 1 {on=1; next} /^###/{on=0} on && NF' "$(SD)/review-input-1.1.md" 2>/dev/null; }
[ "$(rsec 'Deleted or renamed test files')" = "(none)" ] && [ "$(rsec 'Configured lanes not run')" = "(none)" ] && ok "[I10] the deleted-tests and skipped-lanes sections say (none) when empty" || bad "[I10] deleted=[$(rsec 'Deleted or renamed test files')] lanes=[$(rsec 'Configured lanes not run')]"
[ "$(rsec 'Existing test or snapshot expectations changed')" = "(none)" ] && ok "[I10] lines only added to an existing spec change no expectation: (none)" || bad "[I10] additive section: [$(rsec 'Existing test or snapshot expectations changed')]"
[ "$(rsec 'Review policy edited')" = "(none)" ] && ok "[I10] a diff that edits no review policy says (none)" || bad "[I10] policy section: [$(rsec 'Review policy edited')]"
[ "$(rsec 'Deleted or renamed paths still named at the head')" = "(none)" ] && ok "[I10] a diff that deletes nothing says (none) for the deleted paths" || bad "[I10] deleted paths: [$(rsec 'Deleted or renamed paths still named at the head')]"

# I10: head-side edits to the review policy reach the review input: both sides of a rename out of the policy dir,
# the config and context files, and the agent files the review session loads from its working tree
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"reviewers":{"add":[{"name":"orders-reviewer"},{"name":"pack:billing-reviewer"}]}}' fixture rpol
mkdir -p "$d/main/.claude/second-shift"; echo 'never raw SQL' > "$d/main/.claude/second-shift/security-rules.md"
git -C "$d/main" add -f .claude/second-shift/security-rules.md && git -C "$d/main" commit -qm policy && git -C "$d/main" push -q origin main
printf 'build-edit-policy\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] run"
s="$(rsec 'Review policy edited')"
grep -qxE $'R[0-9]+\t\\.claude/second-shift/security-rules\\.md\tdocs/security-rules\\.md' <<<"$s" && grep -qxF $'A\t.claude/second-shift/review-context.md' <<<"$s" \
  && grep -qxF $'A\t.claude/second-shift.config.json' <<<"$s" && [ "$(grep -cE '^A[[:space:]]+\.claude/agents/' <<<"$s")" -eq 3 ] && [ "$(grep -c '' <<<"$s")" -eq 6 ] \
  && ok "[I10] the rename out of the policy dir, the context and config files and the three agent files are listed" || bad "[I10] policy section: $(tr '\n\t' '| ' <<<"$s")"
grep -q '^### Review policy edited' "$(SD)/review-1.1.prompt" && grep -q "For every file under 'Review policy edited' in the scheduler input below, trace the edit" "$(SD)/review-1.1.prompt" \
  && ok "[I10] the section and its trace instruction reach the review prompt" || bad "[I10] not in the review prompt"

# I10: a modified existing spec and a snapshot outside the spec pattern are listed with their removed lines, capped at 20
FIXTURE_FILES="src/b.test.ts src/__snapshots__/price.snap" FIXTURE_BODY="$(for i in $(seq 1 22); do echo "expect(v$i).toBe(1999)"; done)" fixture rp3
printf 'build-edit-expectation\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] run"
want="$(echo src/__snapshots__/price.snap; for i in $(seq 1 20); do echo "  -expect(v$i).toBe(1999)"; done; echo '  (… 2 more)'; echo src/b.test.ts; echo '  -expect(v1).toBe(1999)')"
s="$(rsec 'Existing test or snapshot expectations changed')"; [ "$s" = "$want" ] && ok "[I10] the edited assertion and the regenerated snapshot are named with their old expectations; the additive and new specs are not" || bad "[I10] section: $(tr '\n' '|' <<<"$s")"
grep -q '^### Existing test or snapshot expectations changed' "$(SD)/review-1.1.prompt" && ok "[I10] the section reaches the review prompt" || bad "[I10] not in the review prompt"

# I10: the detectors are stack-neutral, and a when-skipped lane is named even when another lane ran
FIXTURE_FILES="tests/test_x.py src/__tests__/b.js pyproject.toml" FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"unit","when":["src/**"],"commands":["true"]},{"name":"docs-lint","when":["docs/**"],"commands":["true"]}]}}}' fixture rp2 ""
jvm="pom.xml build.gradle settings.gradle.kts gradle.properties gradle/libs.versions.toml .mvn/maven.config gradle/wrapper/gradle-wrapper.properties checkstyle.xml config/checkstyle/suppressions.xml
  backend/pom.xml backend/build.gradle.kts backend/settings.gradle backend/gradle.properties backend/gradle/libs.versions.toml backend/.mvn/wrapper/maven-wrapper.properties backend/gradle/wrapper/gradle-wrapper.properties backend/checkstyle-main.xml backend/config/checkstyle/header.txt"
near="pom.xml.bak mypom.xml build.gradle.old mybuild.gradle my.mvn/maven.config mygradle/wrapper/a.properties myconfig/checkstyle/a.txt checkstyle/notes.xml"
ignores=$'@Ignore\n  @Ignore("reason")\n  @Ignore @Test'
java="$ignores"$'\nimport org.junit.Ignore;\n@org.junit.Ignore\n@IgnoreX\n@IgnoreIf({ true })\n@JsonIgnore\n@IgnoreExtraProperties'
printf 'build-polyglot\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_ADD="$jvm $near" FAKE_JAVA="$java" run_case "$d"; expect approved "[I10] polyglot run"
s="$(rsec 'Deleted or renamed test files')"; grep -qE '^D[[:space:]]+tests/test_x\.py$' <<<"$s" && grep -qE '^D[[:space:]]+src/__tests__/b\.js$' <<<"$s" && ok "[I10] a top-level tests/ and a __tests__/ deletion are listed" || bad "[I10] deleted section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Added skips')"; grep -q '@pytest.mark.skip' <<<"$s" && grep -q 't.Skip("later")' <<<"$s" && ok "[I10] a pytest skip and a Go t.Skip( are listed" || bad "[I10] skips section: $(tr '\n' '|' <<<"$s")"
[ "$(sed -n '/Ignore/s/^[0-9]*:+//p' <<<"$s")" = "$ignores" ] && ok "[I10] @Ignore is listed with and without a reason; a longer annotation, the import and the qualified name are not" || bad "[I10] @Ignore lines: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'CI or check configuration edited')"; grep -qx 'pyproject.toml' <<<"$s" && grep -qx 'eslint.config.mjs' <<<"$s" && ! grep -q 'test_y.py' <<<"$s" && ok "[I10] the pyproject.toml coverage edit and eslint.config.mjs are listed" || bad "[I10] config section: $(tr '\n' '|' <<<"$s")"
# shellcheck disable=SC2086 # one path per word
want="$(printf '%s\n' $jvm | LC_ALL=C sort)"
[ "$(grep -vxE 'pyproject\.toml|eslint\.config\.mjs' <<<"$s" | LC_ALL=C sort)" = "$want" ] && [ "$(git -C "$d/origin.git" ls-tree -r --name-only second-shift/42 | grep -cx 'pom.xml.bak')" -eq 1 ] \
  && ok "[I10] each JVM build file is listed at the root and in a module; a name that only contains one is not" || bad "[I10] JVM files: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Configured lanes not run')"; [ "$s" = "docs-lint" ] && grep -q 'ok: true' "$(SD)/checks-1.1.log" && ok "[I10] the when-skipped lane is named while the matched one ran" || bad "[I10] lanes section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Deleted or renamed paths still named at the head')"; [ "$s" = "(none)" ] && ok "[I10] deleted paths that no file names say (none)" || bad "[I10] deleted paths: $(tr '\n' '|' <<<"$s")"

# I10: a non-ASCII path, a path with a space and this repo's own *-selftest.* reach every section and the when-glob.
# Names are NFC bytes (macOS git recomposes to NFC, Linux does not); quotePath=true is pinned through GIT_CONFIG_*, so a
# machine with a global quotePath=false cannot pass these without run.sh's own -c
cafe=$'caf\303\251'
FIXTURE_FILES="src/$cafe.spec.ts scripts/x-selftest.sh" FIXTURE_BODY=$'expect(a).toBe(1)\nexpect(b).toBe(2)' \
  FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"cafe","when":["src/'"$cafe"'.spec.ts"],"commands":["true cafe"]}]}}}' fixture rp4 ""
mkdir -p "$d/main/src/old dir" "$d/main/lib"; echo x > "$d/main/src/old dir/y.spec.ts"; echo x > "$d/main/lib/$cafe.sh"; echo x > "$d/main/lib/say\"hi\".sh"
printf '%s\n' "run: lib/$cafe.sh" 'see src/old dir/y.spec.ts' 'run: lib/say"hi".sh' > "$d/main/paths.txt"; git -C "$d/main" add -A; git -C "$d/main" commit -qm "spaced spec"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-path-names\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.quotePath GIT_CONFIG_VALUE_0=true run_case "$d"; expect approved "[I10] run"
want="$(printf 'scripts/x-selftest.sh\n  -expect(a).toBe(1)\nsrc/%s.spec.ts\n  -expect(a).toBe(1)' "$cafe")"
s="$(rsec 'Existing test or snapshot expectations changed')"; [ "$s" = "$want" ] && ok "[I10] a non-ASCII spec and a *-selftest.sh are named with their removed expectations" || bad "[I10] expectations section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Deleted or renamed test files')"; [ "$s" = $'D\tsrc/old dir/y.spec.ts' ] && ok "[I10] a deleted spec whose path holds a space is listed whole" || bad "[I10] deleted section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'CI or check configuration edited')"; [ "$s" = ".github/workflows/$cafe.yml" ] && ok "[I10] a non-ASCII CI config is listed unquoted" || bad "[I10] config section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Configured lanes not run')"; [ "$s" = "(none)" ] && grep -qx 'ok: true cafe' "$(SD)/checks-1.1.log" && ok "[I10] a when-glob naming the non-ASCII path runs its lane" || bad "[I10] lanes section: $(tr '\n' '|' <<<"$s"); log: $(tr '\n' '|' < "$(SD)/checks-1.1.log")"
want="$(printf 'lib/%s.sh\n  paths.txt:1:run: lib/%s.sh\nlib/say"hi".sh\n  paths.txt:3:run: lib/say"hi".sh\nsrc/old dir/y.spec.ts\n  paths.txt:2:see src/old dir/y.spec.ts' "$cafe" "$cafe")"
s="$(rsec 'Deleted or renamed paths still named at the head')"; [ "$s" = "$want" ] && ok "[I10] a deleted path that is non-ASCII, holds a quote or holds a space is grepped and listed as written" || bad "[I10] deleted paths: $(tr '\n' '|' <<<"$s")"

# I10: a path with glob characters names its own file only, also when it matches another edited test as a pattern
fixture rp5; for f in 'app/[id]' app/i; do mkdir -p "$d/main/$f" "$FAKE_GH/tree-1/$f"; printf 'expect("%s").toBe(1)\nkeep\n' "$f" > "$d/main/$f/page.test.ts"; echo keep > "$FAKE_GH/tree-1/$f/page.test.ts"; done
git -C "$d/main" add -A; git -C "$d/main" commit -qm "a dynamic route"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] run"
want="$(printf '%s/page.test.ts\n  -expect("%s").toBe(1)\n' 'app/[id]' 'app/[id]' app/i app/i)"
s="$(rsec 'Existing test or snapshot expectations changed')"; [ "$s" = "$want" ] && ok "[I10] app/[id]/page.test.ts lists its own removed lines, not those of app/i/page.test.ts" || bad "[I10] glob path section: $(tr '\n' '|' <<<"$s")"

# I10: each path the PR deletes or renames away is grepped at the head in full, with a path boundary on both sides,
# outside the plans dir; only pass 2 is given the hits
psec() { awk -v h="### Deleted or renamed paths still named at the head" 'index($0, h) == 1 {on=1; next} /^###/{on=0} on && NF' "$(SD)/review-input-$1.md" 2>/dev/null; }
fixture dp1; mkdir -p "$d/main/lib" "$d/main/old" "$d/main/docs/plans"
for f in lib/a.sh lib/unnamed.sh old/name.sh src/foo.ts src/many.ts; do echo x > "$d/main/$f"; done
printf '%s\n' 'source lib/a.sh' 'see plugins/x/lib/a.sh' 'import src/foo.tsx' 'just a.sh here' 'run: ./src/foo.ts' 'see src/foo.ts.' 'see src/foo.ts. Then' 'cd ../lib/a.sh' 'bin=old/name.sh' 'x src/foo.ts.bak' > "$d/main/refs.txt"
echo 'lib/a.sh was removed' > "$d/main/docs/plans/notes.md"
for i in $(seq 1 22); do echo "use src/many.ts $i"; done > "$d/main/many.txt"
git -C "$d/main" add -A && git -C "$d/main" commit -qm "named paths" && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-delete-paths\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_DELETE="lib/a.sh lib/unnamed.sh src/foo.ts src/many.ts" FAKE_RENAME="old/name.sh new/name.sh" run_case "$d"; expect approved "[I10] deleted paths run"
want="$(printf '%s\n' lib/a.sh '  refs.txt:1:source lib/a.sh' old/name.sh '  refs.txt:9:bin=old/name.sh' src/foo.ts '  refs.txt:5:run: ./src/foo.ts' '  refs.txt:6:see src/foo.ts.' '  refs.txt:7:see src/foo.ts. Then' src/many.ts
  for i in $(seq 1 20); do echo "  many.txt:$i:use src/many.ts $i"; done; echo '  (… 2 more)')"
s="$(psec 1.1)"; [ "$s" = "$want" ] \
  && ok "[I10] a deletion and a rename's old path list each bounded full-path hit, ./ and a sentence-end . included; a basename, a longer path, ../ and the plans dir are not; one path stops at 20" \
  || bad "[I10] deleted paths: $(tr '\n' '|' <<<"$s")"
grep -qx '  refs.txt:1:source lib/a.sh' "$(SD)/review-1.1.prompt" && ok "[I10] the hits reach the pass-2 prompt" || bad "[I10] the hits are not in the pass-2 prompt"
[ -s "$FAKE_GH/pass1-prompt-1.txt" ] && [ -s "$FAKE_GH/plain-prompt-1.txt" ] \
  && ! grep -qE 'Scheduler input|Deleted or renamed paths still named|refs\.txt:1:' "$FAKE_GH/pass1-prompt-1.txt" "$FAKE_GH/plain-prompt-1.txt" \
  && ok "[I10] pass 1 and the plain review get no scheduler input" || bad "[I10] a blind prompt carries scheduler input, or none was written"

# I10: more than 200 hit lines stop at 200 with one line for the rest, and a hit line's text is cut at 200 characters
fixture dp2; mkdir -p "$d/main/lib"; del=""
for i in 01 02 03 04 05 06 07 08 09 10 11; do echo x > "$d/main/lib/d$i.sh"; del="$del lib/d$i.sh"; for j in $(seq 1 21); do echo "use lib/d$i.sh $j"; done; done > "$d/main/big.txt"
echo "use lib/d01.sh $(printf 'y%.0s' $(seq 1 250))" > "$d/main/a-long.txt"
git -C "$d/main" add -A && git -C "$d/main" commit -qm "named paths" && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-delete-paths\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_DELETE="$del" run_case "$d"; expect approved "[I10] many hits run"
s="$(psec 1.1)"; l="$(grep '^  a-long\.txt:1:' <<<"$s")"; t="${l#  a-long.txt:1:}"
[ "$(grep -cE '^  (a-long|big)\.txt:' <<<"$s")" -eq 200 ] && [ "$(tail -n 1 <<<"$s")" = "(… 32 more hits in 11 paths)" ] && ! grep -qx 'lib/d11.sh' <<<"$s" \
  && [ "$(grep -cxE '  \(… [12] more\)' <<<"$s")" -eq 10 ] \
  && ok "[I10] 200 hit lines, then the rest counted across 11 paths; the path the total cap cuts gets no line" || bad "[I10] capped section: $(grep -vE '^  (a-long|big)\.txt:' <<<"$s" | tr '\n' '|') hits=$(grep -cE '^  (a-long|big)\.txt:' <<<"$s")"
[ "${#t}" -eq 200 ] && [ "${t:0:15}" = "use lib/d01.sh " ] && ok "[I10] a long hit line's text is cut at 200 characters" || bad "[I10] long hit text is ${#t} characters"

# I10: a grep that fails is an environment stop, never an empty section. git's die() exits 128 (git usage.c);
# git grep exits 1 only on no match (git-grep(1), EXIT STATUS)
fixture dp3; printf 'build-delete-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitgrepdead"
cat > "$T/gitgrepdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" grep "*) echo "fatal: unable to read tree" >&2; exit 128 ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitgrepdead/git"; PATH="$T/gitgrepdead:$PATH" run_case "$d"; expect env-worktree "[I10] a git grep that fails"
[ "$RC" -eq 2 ] && printf '%s\n' "$OUT" | grep -q 'git grep for the deleted paths at HEAD failed' && [ "$(cat "$FAKE_GH/calls")" = 1 ] && [ ! -f "$FAKE_GH/pass1-calls" ] && [ ! -f "$FAKE_GH/plain-calls" ] \
  && ok "[I10] exit 2, the grep named, and no review session spawned" || bad "[I10] rc=$RC calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) plain=$(cat "$FAKE_GH/plain-calls" 2>/dev/null)"

# I10: a fetch of the base that fails before the review input stops the run; the fetch before the build still passes
fixture dp4; printf 'build-delete-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitbasefetchdead"
cat > "$T/gitbasefetchdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" fetch -q origin main "*) [ -s "\$FAKE_GH/prs" ] && { echo "fatal: unable to access origin" >&2; exit 128; } ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitbasefetchdead/git"; PATH="$T/gitbasefetchdead:$PATH" run_case "$d"; expect env-remote-unreadable "[I10] a base fetch that fails before the review input"
[ "$RC" -eq 2 ] && [ "$(cat "$FAKE_GH/calls")" = 1 ] && [ ! -f "$FAKE_GH/pass1-calls" ] && [ ! -f "$FAKE_GH/plain-calls" ] \
  && ok "[I10] exit 2, and no review session spawned" || bad "[I10] rc=$RC calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) plain=$(cat "$FAKE_GH/plain-calls" 2>/dev/null)"

# I10: a file that a merge from the base deleted is not the PR's deletion, after the head moved during the checks
cat > "$T/bin/merge-base-deletion-once" <<'EOF'
#!/usr/bin/env bash
[ -f "$1" ] && exit 0; touch "$1"
b="$(git rev-parse --abbrev-ref HEAD)"; c="$(mktemp -d)"; git clone -q "$(git remote get-url origin)" "$c" 2>/dev/null
git -C "$c" rm -q lib/old.sh && git -C "$c" commit -qm "the base deletes lib/old.sh" && git -C "$c" push -q origin main 2>/dev/null
git -C "$c" checkout -q "$b" && git -C "$c" merge -q --no-edit main && git -C "$c" push -q origin "$b" 2>/dev/null; rm -rf "$c"
EOF
chmod +x "$T/bin/merge-base-deletion-once"
fixture dp5 "- bash $T/bin/merge-base-deletion-once $T/dp5-merged"; mkdir -p "$d/main/lib"; echo x > "$d/main/lib/old.sh"; echo 'paths: [lib/old.sh]' > "$d/main/ci.txt"
git -C "$d/main" add -A && git -C "$d/main" commit -qm "a named path" && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\nreview-approve-fetched\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] a merge from the base during the checks"
git -C "$d/origin.git" cat-file -e second-shift/42:ci.txt 2>/dev/null && ! git -C "$d/origin.git" cat-file -e second-shift/42:lib/old.sh 2>/dev/null && [ -f "$(SD)/checks-1.1-retry1.log" ] \
  && [ "$(psec 1.1-retry1)" = "(none)" ] && ok "[I10] the base's own deletion, still named at the head, is not listed" || bad "[I10] after the merge: $(psec 1.1-retry1 | tr '\n' '|')"

# J7: origin/<base> that no longer resolves mid-run is staleness-unreadable, never 'nothing moved'
fixture rq; printf 'build-pr\nreview-needs-work-drop-base\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect staleness-unreadable "[J7] the base ref vanished before round 2"; [ "$RC" -eq 1 ] && ok "[J7] exit 1" || bad "[J7] exit $RC"

# J11: an unresolvable merge-base (an orphan branch) is env-base-unreadable
fixture rr; mkdir -p "$d/wt"; ( cd "$d/main" && git worktree add -q --detach "$d/wt/42" && cd "$d/wt/42" && git checkout -q --orphan second-shift/42 && git commit -qm orphan --allow-empty && git push -q origin second-shift/42 ) 2>/dev/null
printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect env-base-unreadable "[J11] no merge-base with the base branch"; [ "$RC" -eq 2 ] && ok "[J11] exit 2" || bad "[J11] exit $RC"

# the policy list covers what the review session itself loads from the head, and nothing else under .claude/
fixture rpol2; printf 'build-edit-session-files\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] session files run"
s="$(rsec 'Review policy edited')"; want="$(printf 'A\t%s\n' .claude/agents/a.md .claude/commands/c.md .claude/hooks/h.sh .claude/output-styles/o.md .claude/rules/r.md .claude/settings.json .claude/settings.local.json .claude/skills/s/SKILL.md .mcp.json CLAUDE.md src/CLAUDE.local.md)"
[ "$s" = "$want" ] && ok "[I10] every file the review session loads from the head is listed; a plan under .claude/ and a look-alike name are not" || bad "[I10] session files: $(tr '\n\t' '| ' <<<"$s")"

# J13: a diff against the first commit that cannot be read stops the run
fixture rs; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitdiffdead"
cat > "$T/gitdiffdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" diff --name-status "*) exit 128 ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitdiffdead/git"; OUT="$( cd "$d/main" && PATH="$T/gitdiffdead:$PATH" bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
[ "$RC" -eq 2 ] && [ "$TERM_SLUG" != approved ] && ok "[J13] an unreadable diff is an environment stop ($TERM_SLUG)" || bad "[J13] rc=$RC $TERM_SLUG"

# K5: re-entry is decided by the tracker alone — a local run-id cache admits nothing
fixture rt; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; echo "run-x" > "$d/main/.claude/pipeline-state/42-run-id"; run_case "$d"; expect claimed-elsewhere "[K5] a claimed label with no marker is not re-entered on the strength of a local cache"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
