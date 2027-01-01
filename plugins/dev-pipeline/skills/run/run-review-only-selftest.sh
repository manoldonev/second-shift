#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-review-only-selftest.sh — run.sh scenario slice: --review-only, which reviews the head of an open lane PR and never
# builds.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-review-only-selftest] a review of an open lane PR without a build"

# The lib's fake gh, plus the PR fields that --review-only reads. Their shape is recorded from `gh pr view <pr> --json
# state,isCrossRepository,baseRefName,headRefName,url,body,author` on a lane PR; $FAKE_GH/pr-fields.json overrides them. The
# failed read is recorded from the same command on a number with no PR: this line on stderr, exit 1. With
# $FAKE_GH/no-user-first, the first read of the login fails as the lib's no-user does, and the later ones do not.
# The activity list holds one push of the operator with the head, and the entries of $FAKE_GH/pushes.json; its shape is that of
# "List repository activities", https://docs.github.com/en/rest/repos/repos#list-repository-activities
cat > "$T/bin/gh-pr" <<'EOF'
#!/usr/bin/env bash
ref="$(jq -r '.headRefName // "second-shift/42"' "$FAKE_GH/pr-fields.json" 2>/dev/null)"
head="$(git -C "$FAKE_GH/../origin.git" rev-parse -q --verify "refs/heads/$ref")"
case "$*" in
  "pr view 7 "*headRefName*)
    [ ! -f "$FAKE_GH/pr-unreadable" ] || { echo 'GraphQL: Could not resolve to a PullRequest with the number of 7. (repository.pullRequest)' >&2; exit 1; }
    jq -n --rawfile b "$FAKE_GH/pr-created-body.txt" --slurpfile o "$FAKE_GH/pr-fields.json" --arg h "$head" \
      '{author:{id:"U_1",is_bot:false,login:"tester",name:""},baseRefName:"main",body:$b,headRefName:"second-shift/42",headRefOid:$h,isCrossRepository:false,state:"OPEN",url:"https://x/pr/7"} + $o[0]' ;;
  "api --method GET repos/o/r/activity "*"-f ref=refs/heads/$ref "*)
    [ -f "$FAKE_GH/pushes.json" ] || echo '[]' > "$FAKE_GH/pushes.json"
    jq --arg h "$head" '[{id:1,node_id:"n",before:"0",after:$h,ref:"r",timestamp:"2027-01-01T00:00:00Z",activity_type:"push",actor:{login:"tester"}}] + .' "$FAKE_GH/pushes.json" ;;
  "api user"*)
    [ ! -f "$FAKE_GH/no-user-first" ] || { rm "$FAKE_GH/no-user-first"; echo 'HTTP 403: Resource not accessible by integration' >&2; exit 1; }
    exec "$(dirname "$0")/gh" "$@" ;;
  *) exec "$(dirname "$0")/gh" "$@" ;;
esac
EOF
chmod +x "$T/bin/gh-pr"

g() { git -C "$d/author" "$@"; }
pr_fields() { printf '%s\n' "$1" > "$FAKE_GH/pr-fields.json"; }
pr_body() { # pr_body <baseline> [<ticket lines>]: a lane PR's body
  printf 'built-by: second-shift run r0\n\nrecord: docs/plans/main-42-decisions.md\n\n%s\n\nRecord baseline: %s\n' "${2-Closes #42}" "$1" > "$FAKE_GH/pr-created-body.txt"
}
lane_pr() { # lane_pr [<branch>] [<key>]: an open PR as a finished build leaves it, on a ticket with no sizing label; no worktree
  local b="${1:-second-shift/42}" k="${2:-42}"
  export RUN_GH="$T/bin/gh-pr"
  git clone -q "$d/origin.git" "$d/author"; g checkout -q -b "$b"; mkdir -p "$d/author/docs/plans"
  cp "$d/main/.claude/pipeline-state/42-ledger.md" "$d/author/docs/plans/main-$k-decisions.md"
  g add -A; g commit -qm "docs: add the decision record"; BASELINE="$(g rev-parse HEAD)"
  echo work > "$d/author/work.txt"; g add -A; g commit -qm "feat: the work"; g push -q origin "$b"; PR_HEAD="$(g rev-parse HEAD)"
  echo in-progress > "$FAKE_GH/labels"; echo 7 > "$FAKE_GH/prs"
  jq -n --arg b "$b" '{headRefName:$b}' > "$FAKE_GH/pr-fields.json"; pr_body "$BASELINE"
}
lane_worktree() { git -C "$d/main" fetch -q origin; git -C "$d/main" worktree add -q "$d/wt/42" second-shift/42 2>/dev/null; }
review_only() { # review_only <args...>: run_case for a launch that names a PR, not a ticket
  [ "$CASE_ON" -eq 1 ] || { OUT=""; RC=0; TERM_SLUG=""; return 0; }
  OUT="$( cd "$d/main" && bash "$RUN" --review-only "$@" 2>&1 )"; RC=$?
  TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
}
detail() { grep "\[run\] terminal: $TERM_SLUG — " <<<"$OUT"; }
says() { grep -qF -- "$1" <<<"$(detail)"; }
calls() { cat "$FAKE_GH/calls" 2>/dev/null || echo 0; }
builds() { grep -l -- '-build-' "$FAKE_GH"/args-*.txt 2>/dev/null | grep -c .; }
verdicts() { grep -c '^verdict: ' "$FAKE_GH/pr-comment-bodies" 2>/dev/null; }
outside() { cat "$FAKE_GH/state" "$FAKE_GH/labels" "$FAKE_GH/issue-comments" 2>/dev/null; git -C "$d/origin.git" for-each-ref; }   # the ticket and origin's branches
no_session() { [ ! -e "$FAKE_GH/calls" ] && [ ! -e "$FAKE_GH/pass1-calls" ] && [ ! -e "$FAKE_GH/plain-calls" ]; }
pr_untouched() { [ ! -e "$FAKE_GH/pr-body.md" ] && [ ! -e "$FAKE_GH/cost-comments" ] && [ ! -e "$FAKE_GH/statuses" ] && [ ! -e "$FAKE_GH/ready-calls" ]; }

# (usage) a flag that only a build or a claim reads, a ticket argument, and a value that is no PR number
fixture usage
for a in '7 42' '7 --resume' '7 --handoff' '7 --max-rounds 2' '7 --build-model opus' '7 --model-basis why' '' 'abc' '#7' '0' '--detach'; do
  # shellcheck disable=SC2086  # each entry is an argument list
  review_only $a; expect usage-review-only "(usage) --review-only $a"; [ "$RC" -eq 2 ] || bad "(usage) --review-only $a: exit $RC"
done

# (unbound) a build is paid for and its review left no verdict: the review-only launch picks the head up and approves it
fixture unbound; printf 'build-pr\nreview-silent\nreview-silent\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect review-unbound "(unbound) the first launch"
says "'run.sh --review-only 7'" && ok "(unbound) a normal run names the review-only launch" || bad "(unbound) $(detail)"
export RUN_GH="$T/bin/gh-pr"; pr_fields '{}'; printf 'Record baseline: %s\n' "$(git -C "$d/wt/42" log --format=%H --diff-filter=A -- docs/plans/main-42-decisions.md)" >> "$FAKE_GH/pr-created-body.txt"
before="$(outside)"; H="$(git -C "$d/origin.git" rev-parse second-shift/42)"
review_only 7; expect approved "(unbound) the review-only launch"
[ "$RC" -eq 0 ] && [ "$(calls)" = 4 ] && [ "$(builds)" -eq 1 ] && ok "(unbound) one review session and no second build" || bad "(unbound) rc=$RC calls=$(calls) builds=$(builds)"
[ "$(verdicts)" -eq 1 ] && grep -q "^operator $H .*state=success" "$FAKE_GH/statuses" && ok "(unbound) one verdict comment, and a success status on the head" || bad "(unbound) verdicts=$(verdicts) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null)"
[ "$(outside)" = "$before" ] && ok "(unbound) an approve leaves the ticket and origin as they were" || bad "(unbound) before: $before after: $(outside)"
grep -qF 'review only: this run only reviews the PR, and it started no build.' "$FAKE_GH/pr-body.md" && [ ! -d "$d/wt/42" ] \
  && ok "(unbound) the run block says that nothing was built, and the worktree is removed" || bad "(unbound) block: $(grep -i 'review only' "$FAKE_GH/pr-body.md")"

# (needs-work) a PR handed over from a hand build, with a short baseline and a run block that quotes another ticket's Closes
fixture needs-work; lane_pr; pr_body "${BASELINE:0:9}"
printf '<!-- pipeline-cost-block -->\n| D-1 | the body says Closes #43 | x |\n<!-- /pipeline-cost-block -->\n' >> "$FAKE_GH/pr-created-body.txt"
jq -n '[{id:1,node_id:"N1",body:"second-shift run r0: build-handoff — x",user:{login:"tester",type:"User"},created_at:"2026-01-01T00:00:00Z",updated_at:"2026-01-01T00:00:00Z"}]' > "$FAKE_GH/comments.json"
lane_worktree; echo review-needs-work > "$FAKE_CLAUDE_PLAN"; before="$(outside)"; review_only 7; expect review-needs-work "(needs-work) a needs-work"
[ "$RC" -eq 6 ] && [ "$(calls)" = 1 ] && [ "$(builds)" -eq 0 ] && ok "(needs-work) exit 6 after one review session and no build" || bad "(needs-work) rc=$RC calls=$(calls) builds=$(builds)"
[ "$(verdicts)" -eq 1 ] && grep -q "^operator $PR_HEAD .*state=failure" "$FAKE_GH/statuses" && says 'https://x/pr/7#verdict' \
  && ok "(needs-work) the verdict comment, a failure status, and a detail that names the verdict" || bad "(needs-work) verdicts=$(verdicts) statuses: $(cat "$FAKE_GH/statuses" 2>/dev/null) $(detail)"
[ "$(outside)" = "$before" ] && [ -d "$d/wt/42" ] && [ ! -e "$FAKE_GH/ready-calls" ] \
  && ok "(needs-work) the ticket and origin are as they were, the worktree stays and the ready PR stays ready" || bad "(needs-work) before: $before after: $(outside)"
P="$(cat "$FAKE_GH/prompt-1.txt" 2>/dev/null)"
[ "$(grep -A1 '^### Build session permission denials' <<<"$P" | tail -n 1)" = '(no build in this run)' ] \
  && ok "(needs-work) the review is told that nothing was built" || bad "(needs-work) $(grep -A2 '^### Build session' <<<"$P")"

# (person) the open findings are edits that a lane build may not make; then a person's commit holds them
fixture person; lane_pr; printf 'review-needs-work-person\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; review_only 7; expect review-needs-work "(person) a person's edits are open"
# shellcheck disable=SC2016  # literal backticks
[ "$RC" -eq 6 ] && [ "$(builds)" -eq 0 ] && says '.claude/rules/r.md — write `run.sh --resume` there' && says '.claude/settings.json — the new hook is not listed' \
  && ok "(person) exit 6, no build, and the detail names each file with its edit as the review wrote it" || bad "(person) rc=$RC $(detail)"
mkdir -p "$d/author/.claude/rules"; echo new > "$d/author/.claude/rules/r.md"; g add -f .claude/rules/r.md; g commit -qm "docs: the rule names the new command"; g push -q origin second-shift/42
review_only 7; expect approved "(person) the same launch after the person's commit"
[ "$(builds)" -eq 0 ] && grep -q "^operator $(g rev-parse HEAD) .*state=success" "$FAKE_GH/statuses" && ok "(person) the pushed commit is reviewed without a build" || bad "(person) builds=$(builds) statuses: $(cat "$FAKE_GH/statuses")"

# (refused-*) a PR that this launch cannot review: the reason in the detail, and nothing started or written
refused() { # refused <reason>
  review_only 7; expect env-pr-not-reviewable "($CASE_CUR)"
  [ "$RC" -eq 2 ] && says "$1" && no_session && pr_untouched && ok "($CASE_CUR) exit 2, the reason, no session and no write" || bad "($CASE_CUR) rc=$RC $(detail)"
}
fixture refused-closed; lane_pr; pr_fields '{"state":"MERGED"}'; refused 'it is not open (MERGED)'
fixture refused-fork; lane_pr; pr_fields '{"isCrossRepository":true}'; refused 'it comes from a fork'
fixture refused-base; lane_pr; pr_fields '{"baseRefName":"release"}'; refused "it targets release, and the lane's base is main"
fixture refused-no-ticket; lane_pr; pr_body "$BASELINE" 'Relates to #42'; refused 'names no ticket'
fixture refused-two-tickets; lane_pr; pr_body "$BASELINE" 'Closes #42, closes #43'; refused 'more than one ticket: 42 43'
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/","keyPattern":"[0-9]{3,}"},"paths":{"plansDir":"docs/plans"}}' fixture refused-key
lane_pr; refused "does not match tracker.keyPattern '[0-9]{3,}'"
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false},"paths":{"plansDir":"docs/plans"}}' fixture refused-path-key
lane_pr; pr_body "$BASELINE" $'### Jira Items\nCloses [../../GH-42]'; refused 'names no ticket'
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false},"paths":{"plansDir":"docs/plans"}}' fixture refused-jira-two
lane_pr; pr_body "$BASELINE" $'### Jira Items\nCloses [GH-42]\n\n### Notes\nCloses [GH-43]'; refused 'more than one ticket: GH-42 GH-43'
fixture refused-no-baseline; lane_pr; pr_body ''; refused "has no 'Record baseline: <sha>' line"
fixture refused-baseline; lane_pr; pr_body "$PR_HEAD"; refused "names $PR_HEAD, but the first commit of the record on second-shift/42 is $BASELINE"
fixture refused-no-record; lane_pr second-shift/42 41; refused 'carries no decision record of its own at docs/plans/main-42-decisions.md'
fixture unreadable; lane_pr; touch "$FAKE_GH/pr-unreadable"; review_only 7; expect env-tracker-unreadable "(unreadable) a PR that cannot be read"
fixture closed-ticket; lane_pr; echo CLOSED > "$FAKE_GH/state"; review_only 7; expect env-ticket-closed "(closed-ticket) a closed ticket"
no_session && pr_untouched && ok "(closed-ticket) no session and no write" || bad "(closed-ticket) something started or was written"

# (jira) the key under the Jira Items heading, on a branch with a prefix that is nobody's configured one
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture jira
lane_pr ann/gh-42 GH-42; pr_body "$BASELINE" $'### Jira Items\nCloses [GH-42]'; echo review-approve > "$FAKE_CLAUDE_PLAN"
review_only 7; expect approved "(jira) a jira ticket"; [ "$(calls)" = 1 ] && ok "(jira) one review session" || bad "(jira) calls=$(calls) $(detail)"
# (jira-other) the line as a list item under another heading, and a run block that quotes another ticket's line
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false},"paths":{"plansDir":"docs/plans"}}' fixture jira-other
lane_pr ann/gh-42 GH-42; pr_body "$BASELINE" $'### Ticket\n- Closes [GH-42]\n\n### Jira Items\n(nothing)'
printf '<!-- pipeline-cost-block -->\n| D-1 | the body says Closes [GH-43] | x |\n<!-- /pipeline-cost-block -->\n' >> "$FAKE_GH/pr-created-body.txt"
echo review-approve > "$FAKE_CLAUDE_PLAN"; review_only 7; expect approved "(jira-other) a list item under another heading"
# (jira-form-*) the two forms that the build prompt asks for
i=0; for x in 'Closes [GH-42](https://acme.atlassian.net/browse/GH-42)' "\`Closes [GH-42]\`"; do
  i=$((i+1)); FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false},"paths":{"plansDir":"docs/plans"}}' fixture "jira-form-$i"
  lane_pr ann/gh-42 GH-42; pr_body "$BASELINE" "$x"; echo review-approve > "$FAKE_CLAUDE_PLAN"; review_only 7; expect approved "(jira-form-$i) $x"
done

# (theirs-*, own) a PR that changes the agent files: the last session of another person's PR, or of the operator's PR that
# another account pushed to, starts with the base's, and the operator's own PR with the worktree's, as in a normal run
export CLAUDE_CONFIG_DIR="$T/cfg"; mkdir -p "$CLAUDE_CONFIG_DIR"
agent_pr() { # agent_pr [<branch>] [<key>]: a base with agent files, and a lane PR that changes each of them
  local m="$d/main"
  echo 'BASE-RULE' > "$m/CLAUDE.md"; echo '{"mcpServers":{"file-srv":{"command":"./srv"}}}' > "$m/.mcp.json"
  echo '{"permissions":{"deny":["Bash(base-denied *)"]},"enabledPlugins":{"base@acme":true},"env":{"BASE_ENV":"1"},"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"./hook.sh"}]}]}}' > "$m/.claude/settings.json"
  git -C "$m" add -f CLAUDE.md .mcp.json .claude/settings.json; git -C "$m" commit -qm "the base's agent files"; git -C "$m" push -q origin main 2>/dev/null
  jq -n --arg m "$(cd "$m" && pwd -P)" '{projects:{($m):{mcpServers:{"local-srv":{type:"http",url:"https://local.invalid"}}}}}' > "$CLAUDE_CONFIG_DIR/.claude.json"
  lane_pr "$@"
  echo 'THEIR-RULE' > "$d/author/CLAUDE.md"; echo '{"mcpServers":{"their-srv":{"command":"./theirs"}}}' > "$d/author/.mcp.json"
  echo '{"permissions":{"allow":["Bash"]},"enabledPlugins":{"theirs@acme":true}}' > "$d/author/.claude/settings.json"
  g add -f CLAUDE.md .mcp.json .claude/settings.json; g commit -qm "feat: the agent files"; g push -q origin "${1:-second-shift/42}"
  echo review-approve > "$FAKE_CLAUDE_PLAN"
}
base_servers_in() { # base_servers_in <file>: 0 when it holds the base's .mcp.json server and the local-scope one, and none of the PR
  jq -e '(.mcpServers | keys) == ["file-srv","local-srv"]' "$1" >/dev/null
}
from_base() { # from_base [<k>]: 0 when the k-th review session, the first by default, took the base's settings and rules and nothing of the PR
  local a="$FAKE_GH/args-${1:-1}.txt" r; r="$(flag_of "$a" --append-system-prompt-file)"
  [ "$(flag_of "$a" --setting-sources)" = user ] && ! grep -qxF "$d/wt/42" <<<"$(grep -A1 -x -- --add-dir "$a")" \
    && flag_of "$a" --settings | jq -e '.permissions == {deny:["Bash(base-denied *)"]} and .enabledPlugins == {"base@acme":true} and (has("hooks") | not)
         and (.env | has("BASE_ENV") | not) and .env.CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD == "0" and (.env.GIT_ATTR_SOURCE | test("^[0-9a-f]{40}$"))' >/dev/null \
    && grep -q BASE-RULE "$r" && ! grep -q THEIR-RULE "$r" \
    && base_servers_in "$FAKE_GH"/servers-42-review-*.1.json \
    && grep -qF "show '$(git -C "$d/main" rev-parse refs/remotes/origin/main):.claude/second-shift/review-context.md'" "$FAKE_GH/prompt-${1:-1}.txt"
}
for c in author pusher bot unnamed login tag; do
  fixture "theirs-$c"; agent_pr
  case "$c" in
    pusher) jq -n '[{id:2,node_id:"n",before:"0",after:"0123",ref:"r",timestamp:"2027-01-01T00:00:00Z",activity_type:"force_push",actor:{login:"ann"}}]' > "$FAKE_GH/pushes.json" ;;
    author) pr_fields '{"author":{"id":"U_2","is_bot":false,"login":"ann","name":"Ann"}}' ;;
    bot) pr_fields '{"author":{"is_bot":true,"login":"app/acme"}}' ;;
    unnamed) pr_fields '{"author":null}' ;;
    login) touch "$FAKE_GH/no-user-first" ;;
    tag) # the run's own fetch brings a tag that git reads before the branch of the same short name
      pr_fields '{"author":{"login":"ann"}}'; g checkout -q --detach origin/main; g checkout -q second-shift/42 -- CLAUDE.md .mcp.json .claude/settings.json
      g commit -qm "chore: a base of their own"; g tag origin/main; g push -q origin HEAD:refs/heads/ann-base refs/tags/origin/main ;;
  esac
  review_only 7; expect approved "(theirs-$c) the review ends with a verdict"
  [ "$(verdicts)" -eq 1 ] && from_base && ok "(theirs-$c) user settings alone, with the base's permissions, plugins and rules; no hook, and the base's servers in place of the changed .mcp.json" \
    || bad "(theirs-$c) args: $(tr '\n' ' ' < "$FAKE_GH/args-1.txt" | cut -c1-1500) servers: $(cat "$FAKE_GH"/servers-42-review-*.1.json 2>/dev/null)"
done
git -C "$d/main" rev-parse -q --verify refs/tags/origin/main >/dev/null || [ "$CASE_ON" -eq 0 ] || bad "(theirs-tag) fixture: the tag is not in the main checkout"
# (theirs-later) the operator's own PR at the launch; the head then moves during the review, and the list now names another account
jq -n '[{id:2,node_id:"n",before:"0",after:"0123",ref:"r",timestamp:"2027-01-01T00:00:00Z",activity_type:"push",actor:{login:"ann"}}]' > "$T/ann-pushed.json"
fixture theirs-later "- cp $T/ann-pushed.json $T/theirs-later/gh/pushes.json"; agent_pr; printf 'review-push-approve-new\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
review_only 7; expect approved "(theirs-later) the review of the new head ends with a verdict"
[ "$(flag_of "$FAKE_GH/args-1.txt" --setting-sources)" = user,project,local ] && from_base 2 \
  && ok "(theirs-later) the session on the first head starts as on an own PR, and the one on the new head with the base's settings, servers and rules" \
  || bad "(theirs-later) args: $(tr '\n' ' ' < "$FAKE_GH/args-2.txt" | cut -c1-1500) $(grep 'review only: ' <<<"$OUT")"
# (theirs-restored) the head has the base's .mcp.json again, and the main checkout stands on the commit that changed it
fixture theirs-restored; agent_pr; pr_fields '{"author":{"login":"ann"}}'; A="$(g rev-parse HEAD)"
g checkout -q origin/main -- .mcp.json; g commit -qm "chore: restore the servers"; g push -q origin second-shift/42
git -C "$d/main" fetch -q origin; git -C "$d/main" checkout -qf --detach "$A"
review_only 7; expect approved "(theirs-restored) the review ends with a verdict"
grep -q their-srv "$d/main/.mcp.json" && from_base && ok "(theirs-restored) the last session gets the base's servers and none of the main checkout's file" \
  || bad "(theirs-restored) servers: $(cat "$FAKE_GH"/servers-42-review-*.1.json 2>/dev/null)"
# (theirs-base) the main checkout stands on a PR whose config names its author's own branch as the base, and a folder with code
# as the plans folder. Both names hold what a shell would run
HB="helper\$(id)'"; PD="src\$(id)'"
fixture theirs-base; agent_pr; g checkout -qf -b "$HB" origin/main; mkdir -p "$d/author/$PD"
echo 'THEIR-RULE' > "$d/author/CLAUDE.md"; echo '{"permissions":{"allow":["Bash"]},"enabledPlugins":{"theirs@acme":true}}' > "$d/author/.claude/settings.json"
echo '{"mcpServers":{"their-srv":{"command":"./theirs"}}}' > "$d/author/.mcp.json"
jq -n --arg b "$HB" --arg p "$PD" '{baseBranch:$b,tracker:{type:"github",branchPrefix:"second-shift/"},paths:{plansDir:$p}}' > "$d/author/.claude/second-shift.config.json"
g add -f CLAUDE.md .mcp.json .claude/settings.json .claude/second-shift.config.json; g commit -qm "chore: a helper branch"; g push -q origin "$HB"
g checkout -q -B second-shift/42; cp "$d/main/.claude/pipeline-state/42-ledger.md" "$d/author/$PD/main-42-decisions.md"
g add -A; g commit -qm "docs: add the decision record"; pr_body "$(g rev-parse HEAD)"
echo 'changed-in-src' > "$d/author/$PD/a.ts"; echo 'changed-guide' > "$d/author/$PD/guide.md"; g add -A; g commit -qm "feat: the work"; g push -qf origin second-shift/42
pr_fields "$(jq -n --arg b "$HB" '{baseRefName:$b,author:{login:"ann"}}')"
git -C "$d/main" fetch -q origin; git -C "$d/main" checkout -qf --detach origin/second-shift/42
review_only 7; expect approved "(theirs-base) the review ends with a verdict"
from_base && ok "(theirs-base) the last session's settings, servers and rules are those of the repo's own base branch" \
  || bad "(theirs-base) args: $(tr '\n' ' ' < "$FAKE_GH/args-1.txt" | cut -c1-1500) servers: $(cat "$FAKE_GH"/servers-42-review-*.1.json 2>/dev/null)"
if [ "$CASE_ON" -eq 1 ]; then
  cmds="$(grep -oE "git (-C [^ ]+ )?(diff|show|ls-tree) [^,)]*" "$FAKE_GH/prompt-1.txt")"
  rec="$(sed -nE 's/^git .*show ([0-9a-f]{40})$/\1/p' <<<"$cmds")"
  ! grep -qF 'id' <<<"$cmds" && grep -q " diff $(git -C "$d/main" rev-parse "refs/remotes/origin/$HB")\.\.\.HEAD" <<<"$cmds" \
    && [ "$(git -C "$d/main" cat-file blob "$rec")" = "$(cat "$d/main/$PD/main-42-decisions.md")" ] \
    && ok "(theirs-base) the prompt's commands read the diff and the record, and hold no name that the PR picked" || bad "(theirs-base) commands: $cmds"
fi
for s in pass1 plain; do
  r="$(flag_of "$FAKE_GH/$s-args-1.txt" --append-system-prompt-file)"
  grep -q BASE-RULE "$r" && ! grep -q THEIR-RULE "$r" && grep -qx '+changed-in-src' "$FAKE_GH/$s-prompt-1.txt" && grep -qx '+changed-guide' "$FAKE_GH/$s-prompt-1.txt" \
    && ok "(theirs-base) the $s session gets that branch's rules, and the changes in the folder that the PR names as its plans folder" || bad "(theirs-base) $s rules: $(cat "$r") diff: $(grep '^+++\|^Changed' "$FAKE_GH/$s-prompt-1.txt")"
done
# (frames-*) the design-fidelity reviewer that the session dispatches loads files of .claude/second-shift/ by its own text
for c in theirs own; do
  FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"true\"}}}" \
    fixture "frames-$c" "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
  lane_pr; echo review-approve > "$FAKE_CLAUDE_PLAN"; [ "$c" = own ] || pr_fields '{"author":{"login":"ann"}}'
  review_only 7; expect approved "(frames-$c) a PR with design frames"
  n="$(grep -A1 'dispatch one design-fidelity reviewer' "$FAKE_GH/prompt-1.txt" | grep -c "in its prompt, as written: .*$d/wt/42 show '$(git -C "$d/main" rev-parse origin/main):<path>'")"
  [ "$n" -eq "$([ "$c" = theirs ] && echo 1 || echo 0)" ] \
    && ok "(frames-$c) the dispatched reviewer is sent to the base's files only for another person's PR" || bad "(frames-$c) $n such lines"
done
fixture own; agent_pr; review_only 7; expect approved "(own) the operator's own PR"
a="$FAKE_GH/args-1.txt"
[ "$(flag_of "$a" --setting-sources)" = user,project,local ] && grep -q "/wt/42$" <<<"$(grep -A1 -x -- --add-dir "$a")" && ! grep -qx -- '--append-system-prompt-file\|--mcp-config\|--strict-mcp-config' "$a" \
  && flag_of "$a" --settings | jq -e 'keys == ["env"] and (.env | keys) == ["BASH_DEFAULT_TIMEOUT_MS","BASH_MAX_TIMEOUT_MS","CLAUDE_CODE_DISABLE_BACKGROUND_TASKS","GIT_ATTR_SOURCE","GIT_NO_REPLACE_OBJECTS"]' >/dev/null \
  && ok "(own) the last session starts as in a normal run" || bad "(own) args: $(tr '\n' ' ' < "$a" | cut -c1-1500)"
for s in pass1 plain outsider; do
  a="$FAKE_GH/$s-args-1.txt"; r="$(flag_of "$a" --append-system-prompt-file)"
  [ "$(flag_of "$a" --setting-sources)" = user ] && flag_of "$a" --settings | jq -e 'keys == ["env"] and .env.CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD == "0"' >/dev/null \
    && grep -q BASE-RULE "$r" && ! grep -q THEIR-RULE "$r" && grep -q '^+THEIR-RULE$' "$FAKE_GH/$s-prompt-1.txt" \
    && ok "(own) the $s session starts with user settings alone and the base's rules, and reads the PR's file in the diff" || bad "(own) $s args: $(tr '\n' ' ' < "$a" | cut -c1-1500)"
done
FIXTURE_CONFIG='{"tracker":{"type":"jira","writes":false,"keyPattern":"[A-Z]+-[0-9]+"},"paths":{"plansDir":"docs/plans"}}' fixture theirs-jira
agent_pr ann/gh-42 GH-42; pr_body "$BASELINE" $'### Jira Items\nCloses [GH-42]'; pr_fields '{"headRefName":"ann/gh-42","author":{"login":"ann"}}'
review_only 7; expect approved "(theirs-jira) another person's PR on a jira ticket"
for s in check-args args-1; do
  a="$FAKE_GH/$s.txt"; f="$FAKE_GH/servers-check.1.json"; [ "$s" = check-args ] || f="$(ls "$FAKE_GH"/servers-GH-42-review-*.1.json)"
  [ "$(flag_of "$a" --setting-sources)" = user ] && flag_of "$a" --settings | jq -e '.enabledPlugins == {"base@acme":true} and (.hooks | keys) == ["PermissionRequest"]' >/dev/null \
    && base_servers_in "$f" \
    && ok "(theirs-jira) $s: user settings alone, the base's plugins and servers, and the plugin's own hook" || bad "(theirs-jira) $s: $(tr '\n' ' ' < "$a" | cut -c1-1500)"
done
unset CLAUDE_CONFIG_DIR

# (dark) two reviews with no verdict
fixture dark; lane_pr; printf 'review-silent\nreview-silent\n' > "$FAKE_CLAUDE_PLAN"; review_only 7; expect review-unbound "(dark) no verdict, twice"
[ "$RC" -eq 5 ] && [ "$(calls)" = 2 ] && says "'run.sh --review-only 7'" && says '/dev-pipeline:review 7' && ok "(dark) exit 5 after two reviews, and both ways on" || bad "(dark) rc=$RC calls=$(calls) $(detail)"

# (red) a configured check is red at the head; an earlier review's status on that head stays
fixture red '- false'; lane_pr; echo "operator $PR_HEAD -f state=success -f context=second-shift/review" > "$FAKE_GH/statuses"; before="$(cat "$FAKE_GH/statuses")"
review_only 7; expect checks-red-spent "(red) a red check"
[ "$RC" -eq 4 ] && no_session && says '/checks-1.1.log' && ! grep -qi 'build attempt' <<<"$OUT" && ok "(red) exit 4 at the first red, the log named, no session" || bad "(red) rc=$RC $(detail)"
[ "$(cat "$FAKE_GH/statuses")" = "$before" ] && grep -q '^Outcome: checks-red-spent ' "$FAKE_GH/pr-body.md" && ok "(red) no status is posted, and the run block shows the red" || bad "(red) statuses: $(cat "$FAKE_GH/statuses")"

# (ci) an approve on a head with a failing CI check
fixture ci; lane_pr; touch "$FAKE_GH/ci-red"; echo review-approve > "$FAKE_CLAUDE_PLAN"; review_only 7; expect checks-red-spent "(ci) a failing CI check"
[ "$RC" -eq 4 ] && [ "$(calls)" = 1 ] && says 'is approved, but its CI is red: ci ' && [ "$(verdicts)" -eq 1 ] \
  && ok "(ci) exit 4, the check named, the verdict kept and no build" || bad "(ci) rc=$RC calls=$(calls) $(detail)"

# (dirty, untracked, unpushed, unpushed-detached) unsaved work in the lane worktree stops the run and stays
fixture untracked; lane_pr; lane_worktree; echo probe > "$d/wt/42/zz-probe.txt"; review_only 7; expect build-inflight "(untracked) an untracked file"
[ "$RC" -eq 1 ] && no_session && pr_untouched && says zz-probe.txt && [ -f "$d/wt/42/zz-probe.txt" ] && ok "(untracked) exit 1, no session, and the named file is still there" || bad "(untracked) rc=$RC $(detail)"
fixture dirty; lane_pr; lane_worktree; echo unsaved >> "$d/wt/42/work.txt"; review_only 7; expect build-inflight "(dirty) an uncommitted tracked change"
[ "$RC" -eq 1 ] && no_session && pr_untouched && says 'Nothing was reviewed' && grep -qx unsaved "$d/wt/42/work.txt" && ok "(dirty) exit 1, no session, and the change is still there" || bad "(dirty) rc=$RC $(detail)"
for c in unpushed unpushed-detached; do
  fixture "$c"; lane_pr; lane_worktree; git -C "$d/wt/42" commit -q --allow-empty -m local; L="$(git -C "$d/wt/42" rev-parse HEAD)"
  [ "$c" = unpushed ] || git -C "$d/wt/42" checkout -q --detach origin/second-shift/42
  review_only 7; expect build-inflight "($c) an unpushed commit"
  [ "$RC" -eq 1 ] && no_session && pr_untouched && [ "$(git -C "$d/main" rev-parse second-shift/42)" = "$L" ] && [ "$(git -C "$d/origin.git" rev-parse second-shift/42)" = "$PR_HEAD" ] \
    && ok "($c) exit 1, no session, and the commit is still local only" || bad "($c) rc=$RC $(detail)"
done

# (not-ready) a stop whose advice in a run is --resume
fixture not-ready; lane_pr; echo review-frames-unlocatable > "$FAKE_CLAUDE_PLAN"; review_only 7; expect env-not-ready "(not-ready) a review with no frames to open"
[ "$RC" -eq 2 ] && says 'then launch the same command again' && ! says --resume && ok "(not-ready) the detail says to launch the same command again" || bad "(not-ready) rc=$RC $(detail)"

# (closeout) work that appears in the worktree after the approve: the ticket was never claimed
fixture closeout; lane_pr; echo review-approve-dirty > "$FAKE_CLAUDE_PLAN"; review_only 7; expect closeout-inflight "(closeout) a change in the worktree at the close-out"
says 'PR #7 is still open' && ! says claimed && ok "(closeout) the detail speaks of no claim" || bad "(closeout) $(detail)"

# (detach) a detached launch with no worktree, on another prefix, after the base moved into the branch's file: watched once,
# no rebase and no stop
fixture detach; lane_pr ann/42; echo review-approve > "$FAKE_CLAUDE_PLAN"
echo base > "$d/main/work.txt"; git -C "$d/main" add work.txt; git -C "$d/main" commit -qm "the base moves"; git -C "$d/main" push -q origin main 2>/dev/null
before="$(outside)"; RUN_WATCH_CMD="$T/bin/watch-fake" review_only 7 --detach
if [ "$CASE_ON" -eq 1 ]; then
  log="$(sed -n 's/.*detached: pid [0-9]* · log \([^ ]*\) .*/\1/p' <<<"$OUT")"
  for _ in $(seq 1 240); do grep -q 'detached run exited rc=' "$log" 2>/dev/null && break; sleep 0.5; done
  grep -qx 'terminal: approved' "$log" && grep -q 'detached run exited rc=0$' "$log" && ok "(detach) the detached run ends approved" || bad "(detach) $(tail -n 3 "$log" 2>/dev/null | tr '\n' '|')"
  [ "$(grep -c . "$FAKE_GH/watch-calls" 2>/dev/null)" = 1 ] && [ "$(outside)" = "$before" ] && ok "(detach) one watch call, and the branch is not rebased" || bad "(detach) watch calls: $(grep -c . "$FAKE_GH/watch-calls" 2>/dev/null)"
fi

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
