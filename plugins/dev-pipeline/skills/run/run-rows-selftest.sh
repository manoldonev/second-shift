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
grep -qF 'ci: not read before the build — 2 open PRs on second-shift/42' <<<"$OUT" && ok "[B16] CI is not read before the build, and the log says why" || bad "[B16] log: $(grep 'ci:' <<<"$OUT" | tr '\n' '|')"

# C1 C2: an absent config means every default but the branch prefix; a present-but-unparseable one is a refusal
fixture rf; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; rm "$d/main/.claude/second-shift.config.json"
echo '{"tracker":{"branchPrefix":"second-shift/"}}' > "$d/main/.claude/second-shift.config.local.json"   # the prefix has no default
OUT="$( cd "$d/main" && env -u SECOND_SHIFT_CONFIG bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "[C1] no config file: github, ready-for-dev, docs/plans, with the prefix from the per-engineer file"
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

# E20: an untracked file the review left at close-out is unsaved work: the worktree and the file stay
kept_dirty() { # kept_dirty <label>
  [ "$RC" -eq 1 ] && [ -f "$d/wt/42/review-scratch.txt" ] && grep -q 'terminal: closeout-inflight — .*review-scratch\.txt' <<<"$OUT" \
    && ok "$1 exit 1, the detail names the file, and the worktree keeps it" || bad "$1 rc=$RC, worktree $([ -d "$d/wt/42" ] && echo kept || echo gone): $(grep 'terminal: closeout' <<<"$OUT")"
}
fixture rj; printf 'build-pr\nreview-approve-dirty\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect closeout-inflight "[E20] the review left an untracked file behind"
kept_dirty "[E20]"

# E20-rd: an old config that still names paths.runtimeData changes nothing at close-out: ignored files go with the worktree,
# and an untracked file under a named path keeps it like any other
OLD_RT='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans","runtimeData":[".claude/storage","review-scratch.txt"]}}'
FIXTURE_CONFIG="$OLD_RT" fixture rt1; printf 'build-pr\nreview-approve-runtime\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20-rd] ignored data under a path the old config names"
[ "$RC" -eq 0 ] && [ ! -d "$d/wt/42" ] && ! grep -qE 'runtimeData|runtime data|left in place' <<<"$OUT" && ok "[E20-rd] exit 0, the worktree is removed and the run says nothing about the key" || bad "[E20-rd] rc=$RC, worktree $([ -d "$d/wt/42" ] && echo kept || echo gone): $(grep 'worktree ' <<<"$OUT" | tail -n 1)"
FIXTURE_CONFIG="$OLD_RT" fixture rt4; printf 'build-pr\nreview-approve-dirty\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect closeout-inflight "[E20-rd] an untracked file under a path the old config names"
kept_dirty "[E20-rd]"
fixture rt3; printf 'build-pr\nreview-approve-runtime\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[E20-rd] no paths.runtimeData declared"
[ ! -d "$d/wt/42" ] && ok "[E20-rd] key absent: close-out removes as before" || bad "[E20-rd] key absent but the worktree was kept"

# SW: a launch removes the worktrees that finished PRs of other tickets left, and says why each other one stays
sibling() { # sibling <folder> [<PR state>]: the worktree an ended run of that ticket left, two commits on its branch; the PR's head is the second
  local key; key="$(tr '[:upper:]' '[:lower:]' <<<"$1")"; mkdir -p "$d/wt" "$d/main/.claude/pipeline-state/run-$1/20260101T000000Z-99999999"
  git -C "$d/main" worktree add -q -b "second-shift/$key" "$d/wt/$1" origin/main
  git -C "$d/wt/$1" commit -q --allow-empty -m one; git -C "$d/wt/$1" commit -q --allow-empty -m two
  [ -z "${2:-}" ] || jq -n "[$(pr_json "$1" "$2" "9${1##*-}")]" > "$FAKE_GH/branch-prs-$key.json"
}
pr_json() { # pr_json <folder> <state> <number> [<fork>]
  printf '{"number":%s,"state":"%s","isCrossRepository":%s,"headRefOid":"%s","commits":[{"oid":"%s"},{"oid":"%s"}]}' "$3" "$2" "${4:-false}" \
    "$(git -C "$d/wt/$1" rev-parse HEAD)" "$(git -C "$d/wt/$1" rev-parse HEAD~1)" "$(git -C "$d/wt/$1" rev-parse HEAD)"
}
run_dir() { printf '%s' "$d/main/.claude/pipeline-state/run-$1/$2"; }
swept() { grep -E '\[run\] sweep: ' <<<"$OUT"; }
gone() { # gone <folder> <PR state> <label>
  [ ! -d "$d/wt/$1" ] && git -C "$d/main" rev-parse -q --verify "refs/heads/second-shift/$1" >/dev/null && swept | grep "/wt/$1 " | grep "#9$1 " | grep -q "$2" \
    && ok "[SW] $3: removed, the branch stays, and the log gives the path and the PR" || bad "[SW] $3: $(swept | grep "/wt/$1 ")"
}
stays() { # stays <folder> <reason> <label>
  [ -d "$d/wt/$1" ] && swept | grep "/wt/$1 stays" | grep -qE "$2" && ok "[SW] $3: it stays, and the log says why" || bad "[SW] $3: $(swept | grep "/wt/$1 ")"
}
left_count() { swept | sed -nE 's/.*sweep: ([0-9]+) pipeline worktree.*/\1/p'; }
fixture sw1
if [ "$CASE_ON" -eq 1 ]; then
  sibling 51 MERGED; mkdir -p "$d/wt/51/.claude"; echo cache > "$d/wt/51/.claude/ignored"
  sibling 52 CLOSED; git -C "$d/wt/52" reset -q --hard HEAD~1   # a person pushed the second commit from another place
  sibling 53 MERGED; echo edit >> "$d/wt/53/src/a.ts"
  sibling 54 MERGED; echo new > "$d/wt/54/new.txt"; git -C "$d/wt/54" config status.showUntrackedFiles no
  sibling 55 MERGED; git -C "$d/wt/55" commit -q --allow-empty -m local
  sibling 56
  sibling 57; jq -n "[$(pr_json 57 OPEN 97),$(pr_json 57 MERGED 98)]" > "$FAKE_GH/branch-prs-57.json"
  sibling 58; jq -n "[$(pr_json 58 MERGED 98 true)]" > "$FAKE_GH/branch-prs-58.json"
  sibling 59 MERGED; mkdir "$(run_dir 59 "20250101T000000Z-$$")"
  sibling 60 CLOSED; touch "$(run_dir 60 20260101T000000Z-99999999)/build-1.1.prompt"
  sibling 61 MERGED; touch "$(run_dir 61 20260101T000000Z-99999999)/build-1.1.prompt"
  sibling 62 MERGED; git -C "$d/wt/62" checkout -q --detach
  sibling 63 MERGED; rm -r "$d/main/.claude/pipeline-state/run-63"
  sibling 64 MERGED; git -C "$d/wt/64" checkout -q -b by-hand
  sibling 65 MERGED; git -C "$d/main" worktree lock "$d/wt/65"
  sibling 66 MERGED; echo "mkdir '$(run_dir 66 "20260102T000000Z-$$")'" > "$FAKE_GH/on-read-66"
  sibling GH-67 MERGED
  sibling 68 CLOSED; touch "$(run_dir 68 20260101T000000Z-99999999)"/build-1.1.{prompt,json}
  sibling 69 MERGED; rm "$(git -C "$d/wt/69" rev-parse --absolute-git-dir)/index"; mkdir "$(git -C "$d/wt/69" rev-parse --absolute-git-dir)/index"
  sibling 72 MERGED; git -C "$d/wt/72" rm -rq .; git -C "$d/wt/72" update-ref -d refs/heads/second-shift/72   # a clean status with no commit
  sibling 73 CLOSED; touch "$(run_dir 73 20260101T000000Z-99999999)/build-1.1.prompt"
  mkdir "$(run_dir 73 20260102T000000Z-99999999)"; touch "$(run_dir 73 20260102T000000Z-99999999)"/review-1.1.{prompt,json}
  sibling 74 CLOSED; touch "$(run_dir 74 20260101T000000Z-99999999)/build-1.1.prompt"
  mkdir "$(run_dir 74 20260102T000000Z-99999999)"; touch "$(run_dir 74 20260102T000000Z-99999999)"/build-1.1.{prompt,json}
fi
echo build-nothing > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect build-no-pr "[SW] a launch beside the worktrees of other tickets goes on to its build"
gone 51 merged "a merged PR, with a file that git ignores"; gone 52 closed "a closed PR that holds one more commit"; gone 61 merged "a hand-off whose PR is merged"
gone 68 closed "a closed PR whose newest run built it"; gone 74 closed "a hand-off that a later run took back and built"
[ ! -d "$d/wt/GH-67" ] && ok "[SW] a folder in uppercase with its branch in lowercase: removed" || bad "[SW] GH-67: $(swept | grep GH-67)"
stays 53 'src/a\.ts' "an uncommitted edit"; stays 54 'new\.txt' "an untracked file that the git config hides"; stays 55 'merged or closed PR' "a commit that the PR lacks"
stays 56 'no PR' "no PR"; stays 57 '#97 is open' "an open PR beside a merged one"; stays 58 'no PR' "a merged PR of a fork alone"
stays 59 "Z-$$" "a run that is alive"; stays 66 "Z-$$" "a run that starts while the PR is read"; stays 60 'handed' "a hand-off whose PR is closed"
stays 73 'handed' "a hand-off with a later review-only run, whose PR is closed"
stays 62 detached "a detached HEAD"; stays 65 'locked' "a removal that git refuses"; stays 69 'status could not be read' "a status that cannot be read"; stays 72 'HEAD could not be read' "a HEAD that cannot be read"
[ -d "$d/wt/63" ] && [ -d "$d/wt/64" ] && ! swept | grep -qE '/wt/6[34] ' && ok "[SW] a worktree with no state folder, or on another branch, is a person's: not touched and not named" || bad "[SW] $(swept | grep -E '/wt/6[34] ')"
! grep -qxE '5[34]' "$FAKE_GH/branch-reads" 2>/dev/null && ok "[SW] unsaved work costs no PR read" || bad "[SW] reads: $(tr '\n' ' ' < "$FAKE_GH/branch-reads")"
[ "$(left_count)" = 14 ] && ok "[SW] the log counts the 14 pipeline worktrees that are left" || bad "[SW] count: $(swept | tail -n 1)"
# the second launch starts inside one finished worktree with the script of another, and the ticket's own worktree exists by now
if [ "$CASE_ON" -eq 1 ]; then
  sibling 70 MERGED; sibling 71 MERGED; mkdir "$d/wt/71/.claude"; cp -R "$SCRIPT_DIR/../.." "$d/wt/71/.claude/dev-pipeline"
  OUT="$( cd "$d/wt/70/src" && bash "$d/wt/71/.claude/dev-pipeline/skills/run/run.sh" 42 --resume 2>&1 )"
fi
stays 70 'this launch' "the directory of the launch"; stays 71 'this launch' "the script of the launch"
[ "$(left_count)" = 17 ] && ! swept | grep -q '/wt/42 ' && ok "[SW] the ticket's own worktree is counted and not swept" || bad "[SW] own: $(swept | grep -E '/wt/42 |pipeline worktree')"

# a failed read: nothing more is removed or read, the sweep makes no other network call, and the run goes on
mkdir -p "$T/netlog"
cat > "$T/netlog/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" fetch "*|*" ls-remote "*|*" push "*|*" pull "*) echo "git \$*" >> "\$FAKE_GH/net" ;; esac; exec "$(command -v git)" "\$@"
EOF
cat > "$T/netlog/gh" <<EOF
#!/usr/bin/env bash
echo "gh \$*" >> "\$FAKE_GH/net"; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/netlog/git" "$T/netlog/gh"
net_run() { echo build-nothing > "$FAKE_CLAUDE_PLAN"; PATH="$T/netlog:$PATH" RUN_GH="$T/netlog/gh" run_case "$d"; }
fixture sw2
if [ "$CASE_ON" -eq 1 ]; then
  net_run; bare_net="$(grep -c . "$FAKE_GH/net")"
  fixture sw2-fail; case_begin sw2
  sibling 51 MERGED; sibling 52 CLOSED; sibling 53 MERGED; echo edit >> "$d/wt/53/src/a.ts"
  mkdir -p "$d/wt/51/.claude"; dd if=/dev/urandom of="$d/wt/51/.claude/big" bs=1024 count=3072 2>/dev/null
  echo 'HTTP 502: Bad Gateway (https://api.github.com/graphql)' > "$FAKE_GH/branch-prs-fail"; net_run
fi
expect build-no-pr "[SW] a failed PR read does not stop the run"
stays 51 'HTTP 502' "the PR read that failed"; stays 52 'not read' "a PR that was not read after the failure"; stays 53 'src/a\.ts' "unsaved work after the failure"
[ "$(cat "$FAKE_GH/branch-reads" 2>/dev/null)" = 51 ] && [ "$(grep -c . "$FAKE_GH/net")" -eq $((${bare_net:-0} + 1)) ] \
  && ok "[SW] one PR read, and no other network call on top of a launch with no leftover" || bad "[SW] bare: ${bare_net:-} net: $(cat "$FAKE_GH/net" 2>/dev/null)"
mb="$(swept | sed -nE 's/.*sweep: 3 pipeline worktrees.* ([0-9]+) MB.*/\1/p')"
[ -n "$mb" ] && [ "$mb" -ge 3 ] && [ "$mb" -le 20 ] && ok "[SW] the log gives the disk that the 3 worktrees hold, a file of 3 MB included" || bad "[SW] disk: $(swept | tail -n 1)"

# the approved ending removes its own worktree, and gives git's error when that fails
fixture sw3; [ "$CASE_ON" -eq 0 ] || sibling 51 MERGED; echo build-nothing > "$FAKE_CLAUDE_PLAN"; run_case "$d"; gone 51 merged "the only leftover"
swept | grep -q 'no pipeline worktree is left' && [ -z "$(left_count)" ] && ok "[SW] the log says that none is left" || bad "[SW] none left: $(swept | tail -n 1)"
[ "$CASE_ON" -eq 0 ] || { git -C "$d/main" worktree lock "$d/wt/42"; sibling 52 MERGED; : > "$FAKE_GH/branch-prs-52.json"; }
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; rm -f "$FAKE_GH/calls"; run_case "$d" --resume; expect approved "[SW] an approved ending on a locked worktree"
stays 52 'could not be read' "a PR read that gives no list"
[ "$RC" -eq 0 ] && [ -d "$d/wt/42" ] && grep 'left in place' <<<"$OUT" | grep -q 'cannot remove a locked working tree' && ok "[SW] exit 0, the worktree stays, and the log gives git's error" || bad "[SW] rc=$RC $(grep 'worktree ' <<<"$OUT" | tail -n 1)"

figma_read() { hook_allows "$FAKE_GH/args-$1.txt" mcp__acme_design__ get_design_context get_screenshot; }   # figma_read <session>: its hook allows the Figma reads
no_figma() { ! grep -qi 'mcp__[a-z_]*figma' "$FAKE_GH/args-$1.txt" && hook_allows_none "$FAKE_GH/args-$1.txt" mcp__acme_design__ get_design_context get_screenshot; }
# F7 F18 H13: the Figma reads, the figma-faithful sequence and the render-unavailable rule appear only on a frames ticket
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rk "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[F7] frames ticket"
figma_read 1 && figma_read 2 && ok "[F7] Figma reads allowed in both sessions on a frames ticket" || bad "[F7] Figma reads missing"
grep -q 'figma-faithful' "$FAKE_GH/prompt-1.txt" && grep -q 'three rounds per screen' "$FAKE_GH/prompt-1.txt" && ok "[F18] the build prompt carries the figma-faithful sequence" || bad "[F18] sequence missing"
grep -q 'render-unavailable' "$FAKE_GH/prompt-2.txt" && ok "[H13] the review prompt carries the render-unavailable rule" || bad "[H13] rule missing"
grep '^## ' "$FAKE_GH/prompt-2.txt" | tail -n 1 | grep -q '^## Scheduler input' \
  && ok "[H13] the review prompt of a real run ends with the scheduler input: no section of the replay kit follows it" || bad "[H13] last section: $(grep '^## ' "$FAKE_GH/prompt-2.txt" | tail -n 1)"
grep -qF "The record has RS-n rows, so dispatch one design-fidelity reviewer with the Agent tool: design-toolkit:figma-faithful-reviewer." "$FAKE_GH/prompt-2.txt" && grep -qF "It is 'figma' here." "$FAKE_GH/prompt-2.txt" \
  && grep -qF "post 'verdict: needs-work' with line 3 'reason: seat-unavailable'." "$FAKE_GH/prompt-2.txt" && grep -qx 'Dispatch no other reviewer.' "$FAKE_GH/prompt-2.txt" \
  && ok "[F7] a frames record has the review dispatch its one design-fidelity reviewer by design.provider, and stop on seat-unavailable" || bad "[F7] the design-fidelity dispatch is missing from the frames review prompt"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qx '2. Write the token and component plan.' "$FAKE_GH/prompt-1.txt" && ! grep -q 'design-faithful' "$FAKE_GH/prompt-1.txt" \
  && ok "provider figma: the build prompt names the figma-faithful sequence and no other" || bad "provider figma: build sequence: $(grep -n 'faithful' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
! grep -qi 'DesignSync\|mcp__[a-z_]*figma' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider figma: neither session is granted DesignSync or a Figma server by name" || bad "provider figma: grants: $(grep -hoi 'mcp__[a-z_]*figma[a-z_]*\|DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" | tr '\n' ' ')"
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
FRAME_SCOPE="$(sed -n '/<!-- SHARED-BEGIN frame-scope -->/,/<!-- SHARED-END frame-scope -->/p' "$SCRIPT_DIR/../review/SKILL.md" | sed -e '1d;$d' -e 's/^   //')"
frame_scope_present() { # frame_scope_present <label>: the build and the review prompt carry the review skill's frame-scope block whole
  local p why=""; [ -n "$FRAME_SCOPE" ] || why=" no block in the skill"
  for p in 1 2; do [[ "$(cat "$FAKE_GH/prompt-$p.txt" 2>/dev/null)" == *"$FRAME_SCOPE"* ]] || why="$why prompt-$p"; done
  [ -z "$why" ] && ok "$1: both prompts carry the frame-scope block" || bad "$1: the frame-scope block is missing:$why"
}
frame_scope_present "provider figma"
CLAUDE_DESIGN_FRAMES="$(tree_frames design/detail.html)"$'\n'
no_designsync() { [ -s "$FAKE_GH/prompt-2.txt" ] && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt"; }
FIXTURE_FILES=design/detail.html FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkc "- true" $'\n## Design frames\n\n'"$CLAUDE_DESIGN_FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider claude-design: frames ticket"
grep -qx 'This ticket has design frames. Follow the design-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -q 'three rounds per screen' "$FAKE_GH/prompt-1.txt" && ! grep -q 'figma' "$FAKE_GH/prompt-1.txt" \
  && ok "provider claude-design: the build prompt names the design-faithful sequence and nothing of figma" || bad "provider claude-design: build sequence: $(grep -n 'faithful\|figma' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
no_designsync && no_figma 1 && no_figma 2 \
  && ok "provider claude-design: neither session is granted or told of DesignSync, nor granted a Figma read" || bad "provider claude-design: $(grep -o 'mcp__[a-z_]*figma[a-z_]*\|DesignSync' "$FAKE_GH"/args-[12].txt "$FAKE_GH"/prompt-[12].txt | tr '\n' ' ')"
leak=""; for s in "$FC_URL" "$FC_BARE" "$FC_BUILD" "$FC_REVIEW"; do grep -qF "$s" "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" && leak="$leak [${s:0:40}]"; done
[ -z "$leak" ] && grep -qF 'with the Agent tool: design-toolkit:design-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && ok "provider claude-design: neither the build nor the review prompt carries the figma frame-cell rule or its frames-unlocatable stop" || bad "provider claude-design: leaked into a prompt:$leak"
frame_scope_present "provider claude-design"
fixture rkn "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-smoke-unconfigured "no provider: frames ticket"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && figma_read 1 && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" \
  && ok "no provider: a frames record builds on the figma sequence and grants" || bad "no provider: $(grep -n 'faithful' "$FAKE_GH/prompt-1.txt" | cut -c1-160 | tr '\n' '|')"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rku "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "no provider: frames ticket reviewed"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:figma-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && figma_read 1 && figma_read 2 && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "no provider: the review dispatches figma-faithful-reviewer, the family the build and both hooks follow" || bad "no provider: build and review disagree: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
frames_cell_rule_present "no provider"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkf "- true" $'\n## Design frames\n\nHandoff: https://claude.ai/design/p/abc123\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider figma, claude.ai/design handoff URL"
grep -qx 'This ticket has design frames. Follow the figma-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:figma-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && figma_read 2 && ! grep -q 'DesignSync' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" \
  && ok "provider figma with a claude.ai/design URL: build, grants and review all stay figma" || bad "provider figma, claude.ai URL: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
FIXTURE_FILES=design/detail.html FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"claude-design\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" fixture rkg "- true" $'\n## Design frames\n\nHandoff: https://www.figma.com/design/abc123/screen?node-id=1-2\n\n'"$CLAUDE_DESIGN_FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "provider claude-design, figma.com handoff URL"
grep -qx 'This ticket has design frames. Follow the design-faithful sequence:' "$FAKE_GH/prompt-1.txt" && grep -qF 'with the Agent tool: design-toolkit:design-faithful-reviewer.' "$FAKE_GH/prompt-2.txt" \
  && no_designsync && no_figma 1 && no_figma 2 \
  && ok "provider claude-design with a figma.com URL: build, grants and review all stay claude-design" || bad "provider claude-design, figma URL: $(grep -ho 'Follow the [a-z-]* sequence\|Agent tool: design-toolkit:[a-z-]*' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
# F20: the review session reviews the diff itself — no Skill, no Workflow, no staging or review-context lint; Agent stays
# for the design-fidelity reviewer, and the session runs in the foreground
fixture rpanel; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[F20] review tools"
[ -s "$FAKE_GH/prompt-1.txt" ] && [ -s "$FAKE_GH/prompt-2.txt" ] && ! grep -qxF "$(head -n 1 <<<"$FRAME_SCOPE")" "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt" \
  && ok "a ticket with no frames: neither prompt carries the frame-scope block" || bad "a ticket with no frames: the frame-scope block is in a prompt"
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

# C2: an unmigrated v2 config is refused before anything is written, never half-honored (the commands
# key is then the sole key or the main checkout's name)
FIXTURE_CONFIG='{"configVersion":2,"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":null,"typecheck":null,"test":"true"}},"topology":{"type":"standalone","repos":{"x":{"path":".","baseBranch":"main"}}},"stageParams":{"formatGlob":"*"},"grillWaivers":{}}' fixture rstale
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-config-stale "[C2] a v2 config"
[ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && printf '%s\n' "$OUT" | grep -q 'v2-to-v3.md' && ok "[C2] exit 2, nothing written, the migration doc named" || bad "[C2] rc=$RC, calls=$([ -f "$FAKE_GH/calls" ] && echo yes || echo no)"
stale="$(sed -n 's/^.*is not a configVersion 3 config (\([^)]*\)).*$/\1/p' <<<"$OUT" | head -n 1)"
for key in topology stageParams grillWaivers configVersion; do
  [[ "$stale" == *"$key"* ]] && ok "[C2] v2 config (\"$key\"): the refusal names the key" || bad "[C2] v2 config (\"$key\"): the refusal names '$stale'"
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
no_figma 1 && no_figma 2 && ! grep -q 'figma-faithful' "$FAKE_GH/prompt-1.txt" && ok "[F7 F18] neither on a ticket without frames" || bad "[F7 F18] leaked onto a frames-less ticket"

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
[ -s "$FAKE_GH/pass1-prompt-1.txt" ] && [ -s "$FAKE_GH/plain-prompt-1.txt" ] && ! grep -q 'Scheduler input' "$FAKE_GH/pass1-prompt-1.txt" "$FAKE_GH/plain-prompt-1.txt" \
  && ok "[I10] pass 1 and the plain review get no scheduler input" || bad "[I10] a blind prompt carries scheduler input, or none was written"

# I10: the PR's own .gitattributes hides no added skip, and the review session reads the base's attributes too
fixture rpattr; mkdir -p "$FAKE_GH/tree-1"; echo '*.spec.ts -diff' > "$FAKE_GH/tree-1/.gitattributes"
printf 'build-skip-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] a PR that marks its specs as binary"
grep -q 'it\.skip("x"' <<<"$(rsec 'Added skips')" && ok "[I10] the skip in a spec that the PR marks as binary is listed" || bad "[I10] skips section: $(rsec 'Added skips')"
[ "$(flag_of "$FAKE_GH/args-2.txt" --settings | jq -r '.env.GIT_ATTR_SOURCE')" = "$(git -C "$d/main" rev-parse origin/main)" ] \
  && ok "[I10] the review session's diffs take their attributes from the merge base" || bad "[I10] settings: $(flag_of "$FAKE_GH/args-2.txt" --settings)"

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
# a path with glob characters names its own file only, also when it matches another edited test as a pattern
for f in 'app/[id]' app/i; do mkdir -p "$d/main/$f" "$FAKE_GH/tree-1/$f"; printf 'expect("%s").toBe(1)\nkeep\n' "$f" > "$d/main/$f/page.test.ts"; echo keep > "$FAKE_GH/tree-1/$f/page.test.ts"; done
git -C "$d/main" add -A; git -C "$d/main" commit -qm "a dynamic route"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-edit-expectation\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] run"
glob_want="$(printf '%s/page.test.ts\n  -expect("%s").toBe(1)\n' 'app/[id]' 'app/[id]' app/i app/i)"
want="$(echo src/__snapshots__/price.snap; for i in $(seq 1 20); do echo "  -expect(v$i).toBe(1999)"; done; echo '  (… 2 more)'; echo src/b.test.ts; echo '  -expect(v1).toBe(1999)')"
s="$(rsec 'Existing test or snapshot expectations changed')"
[ "$(head -n 4 <<<"$s")" = "$glob_want" ] && ok "[I10] app/[id]/page.test.ts lists its own removed lines, not those of app/i/page.test.ts" || bad "[I10] glob path section: $(tr '\n' '|' <<<"$s")"
[ "$(tail -n +5 <<<"$s")" = "$want" ] && ok "[I10] the edited assertion and the regenerated snapshot are named with their old expectations; the additive and new specs are not" || bad "[I10] section: $(tr '\n' '|' <<<"$s")"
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

# I10: a non-ASCII path, a path with a space and this repo's own *-selftest.* reach every section and the when-glob.
# Names are NFC bytes (macOS git recomposes to NFC, Linux does not); quotePath=true is pinned through GIT_CONFIG_*, so a
# machine with a global quotePath=false cannot pass these without run.sh's own -c
cafe=$'caf\303\251'
FIXTURE_FILES="src/$cafe.spec.ts scripts/x-selftest.sh" FIXTURE_BODY=$'expect(a).toBe(1)\nexpect(b).toBe(2)' \
  FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"cafe","when":["src/'"$cafe"'.spec.ts"],"commands":["true cafe"]}]}}}' fixture rp4 ""
mkdir -p "$d/main/src/old dir"; echo x > "$d/main/src/old dir/y.spec.ts"; git -C "$d/main" add -A; git -C "$d/main" commit -qm "spaced spec"; git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-path-names\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.quotePath GIT_CONFIG_VALUE_0=true run_case "$d"; expect approved "[I10] run"
want="$(printf 'scripts/x-selftest.sh\n  -expect(a).toBe(1)\nsrc/%s.spec.ts\n  -expect(a).toBe(1)' "$cafe")"
s="$(rsec 'Existing test or snapshot expectations changed')"; [ "$s" = "$want" ] && ok "[I10] a non-ASCII spec and a *-selftest.sh are named with their removed expectations" || bad "[I10] expectations section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Deleted or renamed test files')"; [ "$s" = $'D\tsrc/old dir/y.spec.ts' ] && ok "[I10] a deleted spec whose path holds a space is listed whole" || bad "[I10] deleted section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'CI or check configuration edited')"; [ "$s" = ".github/workflows/$cafe.yml" ] && ok "[I10] a non-ASCII CI config is listed unquoted" || bad "[I10] config section: $(tr '\n' '|' <<<"$s")"
s="$(rsec 'Configured lanes not run')"; [ "$s" = "(none)" ] && grep -qx 'ok: true cafe' "$(SD)/checks-1.1.log" && ok "[I10] a when-glob naming the non-ASCII path runs its lane" || bad "[I10] lanes section: $(tr '\n' '|' <<<"$s"); log: $(tr '\n' '|' < "$(SD)/checks-1.1.log")"

# I10: a fetch of the base that fails before the review input stops the run; the fetch before the build still passes
fixture dp4; printf 'build-delete-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitbasefetchdead"
cat > "$T/gitbasefetchdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" fetch -q origin refs/heads/main "*) [ -s "\$FAKE_GH/prs" ] && { echo "fatal: unable to access origin" >&2; exit 128; } ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitbasefetchdead/git"; PATH="$T/gitbasefetchdead:$PATH" run_case "$d"; expect env-remote-unreadable "[I10] a base fetch that fails before the review input"
[ "$RC" -eq 2 ] && [ "$(cat "$FAKE_GH/calls")" = 1 ] && [ ! -f "$FAKE_GH/pass1-calls" ] && [ ! -f "$FAKE_GH/plain-calls" ] \
  && ok "[I10] exit 2, and no review session spawned" || bad "[I10] rc=$RC calls=$(cat "$FAKE_GH/calls") pass1=$(cat "$FAKE_GH/pass1-calls" 2>/dev/null) plain=$(cat "$FAKE_GH/plain-calls" 2>/dev/null)"

# I10: a merge from the base that lands during the checks moves the head: the checks run again and the review binds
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
  && ok "[I10] the merged head is the one checked and reviewed" || bad "[I10] after the merge: $(cd "$(SD)" && echo checks-*)"

# J7: origin/<base> that no longer resolves mid-run is staleness-unreadable, never 'nothing moved'
fixture rq; printf 'build-pr\nreview-needs-work-drop-base\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect staleness-unreadable "[J7] the base ref vanished before round 2"; [ "$RC" -eq 1 ] && ok "[J7] exit 1" || bad "[J7] exit $RC"

# J11: an unresolvable merge-base (an orphan branch) is env-base-unreadable
fixture rr; mkdir -p "$d/wt"; ( cd "$d/main" && git worktree add -q --detach "$d/wt/42" && cd "$d/wt/42" && git checkout -q --orphan second-shift/42 && git commit -qm orphan --allow-empty && git push -q origin second-shift/42 ) 2>/dev/null
printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; run_case "$d" --resume; expect env-base-unreadable "[J11] no merge-base with the base branch"; [ "$RC" -eq 2 ] && ok "[J11] exit 2" || bad "[J11] exit $RC"

# the policy list covers what the review session itself loads from the head, and nothing else under .claude/
fixture rpol2; printf 'build-edit-session-files\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[I10] session files run"
s="$(rsec 'Review policy edited')"; want="$(printf 'A\t%s\n' .claude/agents/a.md .claude/commands/c.md .claude/hooks/h.sh .claude/output-styles/o.md .claude/rules/r.md .claude/settings.json .claude/settings.local.json .claude/skills/s/SKILL.md .mcp.json AGENTS.md CLAUDE.md lib/agents.md src/CLAUDE.local.md)"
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
