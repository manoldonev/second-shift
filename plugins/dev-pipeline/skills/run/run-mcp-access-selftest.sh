#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-mcp-access-selftest.sh — run.sh scenario slice: how the sessions reach Jira and Figma through MCP servers of any
# name: the launch check of a jira run, and the hook, the servers and the wait each session starts with.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-mcp-access-selftest] the launch check and each session's MCP access"

JIRA_READS="getJiraIssue listJiraIssueComments getJiraIssueRemoteIssueLinks listJiraIssueRemoteIssueLinks getAccessibleAtlassianResources getConfluencePage getConfluenceContent discover"
JIRA_OTHERS="searchJiraIssuesUsingJql editJiraIssue addCommentToJiraIssue createJiraIssue executeRead executeWrite"
FIGMA_READS="create_session get_design_context get_screenshot get_metadata get_variable_defs get_code_connect_map get_figjam whoami"
WRITES="addCommentToJiraIssue addWorklogToJiraIssue createIssueLink createJiraIssue editJiraIssue transitionJiraIssue createConfluencePage updateConfluencePage createConfluenceFooterComment createConfluenceInlineComment createCompassComponent createCompassComponentRelationship createCompassCustomFieldDefinition addTeamworkGraphContext"
WRITES_V2="addOrEditJiraIssueComment deleteJiraIssue createConfluenceContent updateConfluenceContent decideJsmRequestApproval executeWrite executeDestructive"
ANY="mcp__acme-tracker_v2__"
FRAMES=$'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
cfg_of() { # cfg_of <tracker> <writes> <design provider, unset for a design section that names none, or nothing>
  jq -cn --arg t "$1" --argjson w "$2" --arg p "$3" --arg png "$T/px.png" '{tracker: {type: $t, writes: $w, branchPrefix: "jdoe/", keyPattern: (if $t == "jira" then "[A-Z]+-[0-9]+" else "[0-9]+" end)}, paths: {plansDir: "docs/plans"}}
    + (if $p == "" then {} else {design: ({liveRender: {command: "cp \($png) {out}", smokeCommand: "true"}} + (if $p == "unset" then {} else {provider: $p} end))} end)'
}
export CLAUDE_CONFIG_DIR="$T/cfg"; mkdir -p "$CLAUDE_CONFIG_DIR"
jira_case() { # jira_case <args...>: run_case under the jira key GH-42
  [ "$CASE_ON" -eq 1 ] || { OUT=""; RC=0; TERM_SLUG=""; return 0; }
  mkdir -p "$d/tmp"; [ ! -f "$d/main/.claude/pipeline-state/42-ledger.md" ] || mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
  OUT="$( cd "$d/main" && TMPDIR="$d/tmp" bash "$RUN" GH-42 "$@" 2>&1 )"; RC=$?
  TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
}
SESSIONS="args-1 args-2 pass1-args-1 plain-args-1"   # the build, the review, the first pass and the plain review
waits() { flag_of "$FAKE_GH/$1.txt" --settings | jq -e '.env.MCP_CONNECTION_NONBLOCKING == "0" and .env.MCP_CONNECT_TIMEOUT_MS == "30000"' >/dev/null 2>&1; }
# shellcheck disable=SC2254  # a rule is matched as the pattern it is
denies() { # denies <session> <tool>: 0 when an MCP rule of the session's --disallowedTools matches it
  local r rules; IFS=, read -r -a rules <<<"$(flag_of "$FAKE_GH/$1.txt" --disallowedTools)"
  for r in ${rules[@]+"${rules[@]}"}; do case "$r" in mcp__*) case "$2" in $r) return 0 ;; esac ;; esac; done; return 1
}
no_wait() { flag_of "$FAKE_GH/$1.txt" --settings | jq -e '.env | has("MCP_CONNECTION_NONBLOCKING") or has("MCP_CONNECT_TIMEOUT_MS") | not' >/dev/null 2>&1; }
init() { # init <mcp_servers-json> <tools-json>
  jq -cn --argjson s "$1" --argjson t "$2" '{type:"system",subtype:"init",mcp_servers:$s,tools:$t}' > "$d/init"
}
connectors() { # connectors <session>: what its settings turn off, as <the key for all account connectors> <the denied names>
  flag_of "$FAKE_GH/$1.txt" --settings | jq -c '.disableClaudeAiConnectors, [.deniedMcpServers[]?.serverName]' | tr '\n' ' '
}
# the launch check's servers and tools. Claude Code 2.1.358 marks an account connector with the source claudeai
SERVERS='[{"name":"claude.ai Acme Tracker","status":"connected","source":"claudeai"},{"name":"claude.ai Mail","status":"connected","source":"claudeai"},
  {"name":"claude.ai Notes (my team)","status":"connected","source":"claudeai"},{"name":"claude.ai Waits","status":"needs-auth","source":"claudeai"},
  {"name":"claude.ai Slow","status":"pending","source":"claudeai"},{"name":"claude.ai Broken","status":"failed","source":"claudeai"},
  {"name":"own-srv","status":"connected","source":"user"}]'
SERVER_TOOLS='["Read","mcp__claude_ai_Acme_Tracker__getJiraIssue","mcp__claude_ai_Mail__send","mcp__claude_ai_Notes__my_team___create","mcp__own-srv__run"]'

# (ma1) a jira run with frames and tracker writes off; the main checkout has a local-scope server, a .mcp.json and a plugin
FIXTURE_CONFIG="$(cfg_of jira false figma)" fixture ma1 "- true" "$FRAMES"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
echo '{"mcpServers":{"file-srv":{"command":"./srv"}}}' > "$d/main/.mcp.json"
echo '{"enabledPlugins":{"tracker@acme":true}}' > "$d/main/.claude/settings.json"
git -C "$d/main" add -f .claude/settings.json; git -C "$d/main" commit -qm "the base's plugins"; git -C "$d/main" push -q origin main 2>/dev/null
# what the checkout has of its own: an edit as a checked-out PR leaves it, and the operator's untracked file
echo '{"enabledPlugins":{"tracker@acme":true,"theirs@acme":true}}' > "$d/main/.claude/settings.json"
echo '{"enabledPlugins":{"mine@acme":true}}' > "$d/main/.claude/settings.local.json"
jq -n --arg m "$(cd "$d/main" && pwd -P)" '{projects:{($m):{mcpServers:{"local-srv":{type:"http",url:"https://local.invalid"}}}}}' > "$CLAUDE_CONFIG_DIR/.claude.json"
init "$(jq -c '. + [{name:"claude.ai Acme Design",status:"connected",source:"claudeai"}]' <<<"$SERVERS")" "$(jq -c '. + ["mcp__claude_ai_Acme_Design__get_design_context"]' <<<"$SERVER_TOOLS")"
FAKE_INIT="$d/init" jira_case --build-model opus; expect approved "(ma1) a jira run with a connected server"
[ "$(cat "$FAKE_GH/checks" 2>/dev/null)" = check ] && [ "$(cat "$FAKE_GH/check-cwd.txt")" = "$(cd "$d/main" && pwd -P)" ] && ! session_sleep_alive && ! grep -qi 'getJiraIssue' <<<"$OUT" \
  && ok "(ma1) one check, in the main checkout, stopped after its init event; a connected server is passed in silence" || bad "(ma1) checks=$(cat "$FAKE_GH/checks" 2>/dev/null) $(grep -i 'getJiraIssue' <<<"$OUT")"
session_sleep_reap
for s in $SESSIONS; do
  f="$FAKE_GH/$s.txt"
  # shellcheck disable=SC2086  # the lists are words
  hook_allows "$f" "$ANY" $JIRA_READS && hook_allows_none "$f" "$ANY" $JIRA_OTHERS \
    && ok "(ma1) $s: the hook allows the ticket reads of both versions under a new server name and none of that server's other tools" || bad "(ma1) $s: settings $(flag_of "$f" --settings)"
  ! grep -qi 'atlassian' <<<"$(flag_of "$f" --allowedTools; flag_of "$f" --disallowedTools)" || bad "(ma1) $s names an Atlassian server"
  case "$s" in args-*) plugins='{"tracker@acme":true,"theirs@acme":true,"mine@acme":true}' ;; *) plugins='{"tracker@acme":true,"mine@acme":true}' ;; esac
  waits "$s" && flag_of "$f" --settings | jq -e --argjson p "$plugins" '.enabledPlugins == $p' >/dev/null || bad "(ma1) $s lacks the wait, or its plugins are not $plugins"
done
waits check-args && ok "(ma1) the check and every session wait for the servers; the build and the review enable the main checkout's plugins, the record-blind sessions the base's and the operator's; no rule names an Atlassian server" || bad "(ma1) the check does not wait for the servers"
# shellcheck disable=SC2086
hook_allows "$FAKE_GH/args-1.txt" mcp__acme_design__ $FIGMA_READS && hook_allows "$FAKE_GH/args-2.txt" mcp__acme_design__ $FIGMA_READS \
  && hook_allows_none "$FAKE_GH/args-1.txt" mcp__acme_design__ use_figma && hook_allows_none "$FAKE_GH/args-2.txt" mcp__acme_design__ use_figma \
  && ok "(ma1) with frames the build and the review may call the eight Figma tools under any server name, and not use_figma" || bad "(ma1) Figma reads in the build or the review"
# shellcheck disable=SC2086
hook_allows_none "$FAKE_GH/pass1-args-1.txt" mcp__acme_design__ $FIGMA_READS && hook_allows_none "$FAKE_GH/plain-args-1.txt" mcp__acme_design__ $FIGMA_READS \
  && ok "(ma1) the first pass and the plain review may call none of them" || bad "(ma1) a record-blind session may call a Figma tool"
wrong=""; for s in $SESSIONS; do
  case "$s" in args-*) want='null ["claude.ai Mail","claude.ai Notes (my team)"] ' ;; *) want='null ["claude.ai Mail","claude.ai Notes (my team)","claude.ai Acme Design"] ' ;; esac
  [ "$(connectors "$s")" = "$want" ] || wrong="$wrong $s: $(connectors "$s")"
done
[ -z "$wrong" ] && ok "(ma1) the connector with the Figma reads stays in the build and the review alone" || bad "(ma1) connectors:$wrong"
wrong=""; for s in $SESSIONS; do
  for t in $WRITES $WRITES_V2; do denies "$s" "$ANY$t" || wrong="$wrong $s:$t"; done
  for t in $JIRA_READS executeRead createNote; do ! denies "$s" "$ANY$t" || wrong="$wrong $s:denied:$t"; done
done
[ -z "$wrong" ] && ok "(ma1) writes off: every session is denied the write tools of both versions on any server, and no read" || bad "(ma1) deny rules:$wrong"
same=1; n=0; for f in "$FAKE_GH"/servers-*.1.json; do n=$((n+1)); cmp -s "$f" "$FAKE_GH/servers-check.1.json" || same=0; done
at="$(head -n 1 "$FAKE_GH/servers-check.1.at" 2>/dev/null)"
[ "$n" -eq 5 ] && [ "$same" -eq 1 ] && jq -e '(.mcpServers | keys) == ["file-srv","local-srv"]' "$FAKE_GH/servers-check.1.json" >/dev/null 2>&1 \
  && ok "(ma1) the check and the four sessions get the same servers, the main checkout's own" || bad "(ma1) $n configs, same=$same: $(cat "$FAKE_GH/servers-check.1.json" 2>/dev/null)"
dirs="$(grep -hA1 -x -- --add-dir "$FAKE_GH"/*args-*.txt)"
[ "$(tail -n 1 "$FAKE_GH/servers-check.1.at" 2>/dev/null)" = "-rw-------" ] && [ -n "$at" ] && [ ! -e "$at" ] && [ -z "$(ls -A "$d/tmp")" ] \
  && [ -n "$dirs" ] && ! grep -qxF "${at%/*}" <<<"$dirs" && ! grep -q 'local.invalid' <<<"$OUT" \
  && ok "(ma1) their file has mode 0600, sits in a directory no session is given, is gone after the run and is not in the log" || bad "(ma1) file ${at:-none}, left: $(ls -A "$d/tmp")"

# (ma2) tracker writes on: the build and the review are denied no write tool, the record-blind sessions all of them; the
#       lane allows none; a PR that adds a .mcp.json takes no server of the operator's own from a record-blind session
FIXTURE_CONFIG="$(cfg_of jira true "")" fixture ma2; printf 'build-pr-claude-files\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
echo '{"mcpServers":{"file-srv":{"command":"./srv"}}}' > "$d/main/.mcp.json"
jq -n --arg m "$(cd "$d/main" && pwd -P)" '{projects:{($m):{mcpServers:{"local-srv":{type:"http",url:"https://local.invalid"}},disabledMcpServers:["mine-off"]}}}' > "$CLAUDE_CONFIG_DIR/.claude.json"
init "$SERVERS" "$SERVER_TOOLS"; FAKE_INIT="$d/init" jira_case --build-model opus; expect approved "(ma2) a jira run with tracker writes on"
wrong=""; for s in $SESSIONS outsider-args-1; do [ "$(connectors "$s")" = 'null ["mine-off","claude.ai Mail","claude.ai Notes (my team)"] ' ] || wrong="$wrong $s: $(connectors "$s")"; done
[ -z "$wrong" ] && ok "(ma2) every session denies the connected connectors with no listed read and the operator's disabled server, and no other server" || bad "(ma2) connectors:$wrong"
[ "$(connectors check-args)" = 'null ["mine-off"] ' ] && ok "(ma2) the launch check sees every connector" || bad "(ma2) the launch check: $(connectors check-args)"
wrong=""
for t in $WRITES $WRITES_V2; do
  for s in args-1 args-2; do ! denies "$s" "$ANY$t" && hook_allows_none "$FAKE_GH/$s.txt" "$ANY" "$t" || wrong="$wrong $s:$t"; done
  for s in pass1-args-1 plain-args-1; do denies "$s" "$ANY$t" || wrong="$wrong $s:$t"; done
done
[ -z "$wrong" ] && ok "(ma2) the build and the review are neither denied nor allowed a write; the record-blind sessions are denied the writes of both versions" || bad "(ma2) $wrong"
wrong=""; for s in pass1-args-1 plain-args-1 outsider-args-1; do f="$FAKE_GH/$s.txt"
  [ "$(flag_of "$f" --tools)" = 'Read,Grep,Glob,ToolSearch' ] && [ "$(flag_of "$f" --allowedTools)" = 'Read,Grep,Glob' ] && hook_allows "$f" "$ANY" getJiraIssue || wrong="$wrong $s:$(flag_of "$f" --tools)"
done
[ -z "$wrong" ] && ok "(ma2) each record-blind session has Read, Grep, Glob and ToolSearch alone, and may read the ticket" || bad "(ma2) tools:$wrong"
# shellcheck disable=SC2086
hook_allows_none "$FAKE_GH/args-1.txt" mcp__acme_design__ $FIGMA_READS && hook_allows_none "$FAKE_GH/args-2.txt" mcp__acme_design__ $FIGMA_READS \
  && ok "(ma2) without frames neither the build nor the review may call a Figma tool" || bad "(ma2) a Figma tool is allowed without frames"
keys() { jq -c '.mcpServers | keys' "$FAKE_GH"/servers-GH-42-"$1"-*.1.json 2>/dev/null; }
[ "$(keys pass1)" = '["file-srv","local-srv"]' ] && [ "$(keys plain)" = '["file-srv","local-srv"]' ] && [ "$(keys review)" = '["file-srv","local-srv"]' ] \
  && ok "(ma2) the PR adds a .mcp.json: every session keeps the local-scope servers and those of the operator's untracked file" || bad "(ma2) pass1 $(keys pass1) plain $(keys plain) review $(keys review)"

# (ma3) a github run: no check, no jira family, no wait; frames from Figma give the build and the review the Figma reads, and
#       the account connectors stay only there. A design section that names no provider means Figma
for c in ma3 ma3c ma3u ma3f; do
  want='null [] '
  case "$c" in
    ma3) p=""; x=""; want='true [] ' ;;
    ma3c) p=claude-design; x=$'\n## Design frames\n\n'"$(tree_frames design/a.html)"$'\n'; want='true [] ' ;;
    ma3u) p="unset"; x="$FRAMES" ;;
    ma3f) p=figma; x="$FRAMES" ;;
  esac
  FIXTURE_FILES=design/a.html FIXTURE_CONFIG="$(cfg_of github true "$p")" fixture "$c" "- true" "$x"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
  run_case "$d"; expect approved "($c) a github run"
  leak=""; for s in $SESSIONS; do hook_allows_none "$FAKE_GH/$s.txt" "$ANY" getJiraIssue || leak="$leak $s"; done
  [ ! -e "$FAKE_GH/checks" ] && [ -z "$leak" ] && ! ls "$FAKE_GH"/servers-* >/dev/null 2>&1 && grep -qx -- --strict-mcp-config "$FAKE_GH/pass1-args-1.txt" && grep -qx -- --strict-mcp-config "$FAKE_GH/plain-args-1.txt" \
    && ok "($c) no check, no ticket read, no servers file, and the record-blind sessions load no server" || bad "($c) checks=$(cat "$FAKE_GH/checks" 2>/dev/null) jira in:$leak"
  [ "$(connectors args-1)" = "$want" ] && [ "$(connectors args-2)" = "$want" ] \
    && ok "($c) the build and the review start with the account connectors $([ "$want" = 'null [] ' ] && echo on || echo off)" || bad "($c) build: $(connectors args-1) review: $(connectors args-2)"
done
# shellcheck disable=SC2086
hook_allows "$FAKE_GH/args-1.txt" mcp__acme_design__ $FIGMA_READS && hook_allows "$FAKE_GH/args-2.txt" mcp__acme_design__ $FIGMA_READS && waits args-1 && waits args-2 && no_wait pass1-args-1 && no_wait plain-args-1 \
  && ok "(ma3f) frames: the build and the review get the Figma reads and the wait, the record-blind sessions neither" || bad "(ma3f) Figma access of a github run"
FAKE_GH="$T/ma3/gh"; waited=""; for s in $SESSIONS; do no_wait "$s" || waited="$waited $s"; done
! flag_of "$FAKE_GH/args-2.txt" --settings | jq -e 'has("hooks")' >/dev/null && [ -z "$waited" ] \
  && ok "(ma3) without frames the review has no hook and no session waits for servers" || bad "(ma3) waits:$waited"

# (ma4) the check stops the run before the claim, each cause with its own text
refused() { # refused <label> <text>...: exit 2 with the slug, no session and nothing claimed, and the line says each text
  local l="$1" line t miss=""; shift
  expect env-jira-access "$l"
  line="$(grep 'terminal: env-jira-access — ' <<<"$OUT")"
  for t in "$@"; do [[ "$line" == *"$t"* ]] || miss="$miss | $t"; done
  [ "$RC" -eq 2 ] && [ -z "$miss" ] && [ ! -e "$FAKE_GH/calls" ] && [ ! -d "$d/wt/GH-42" ] && [ -z "$(ls -A "$d/tmp")" ] && ! session_sleep_alive \
    && ok "$l: exit 2, no session, no worktree, and the line says what to do" || bad "$l: rc=$RC missing:$miss line: $line"
  session_sleep_reap
}
JCFG="$(cfg_of jira false "")"
FIXTURE_CONFIG="$JCFG" fixture ma4a; init '[{"name":"zeta","status":"failed"},{"name":"mail","status":"connected"},{"name":"claude.ai Atlassian","status":"needs-auth"},{"name":"work-JIRA","status":"failed"}]' '["Read"]'
FAKE_INIT="$d/init" jira_case --build-model opus
refused "(ma4) servers that need a sign-in or failed" "claude.ai Atlassian (needs-auth), work-JIRA (failed), zeta (failed)" "sign in with /mcp in an interactive session"
FIXTURE_CONFIG="$JCFG" fixture ma4b; init '[{"name":"mail","status":"connected"}]' '["Read","mcp__mail__send","mcp__x__NotgetJiraIssue"]'
FAKE_INIT="$d/init" jira_case --build-model opus --resume
refused "(ma4) no server offers the tool, under --resume" "no Atlassian MCP is configured" "sign in with /mcp"
FIXTURE_CONFIG="$JCFG" fixture ma4c; : > "$d/init"; FAKE_INIT="$d/init" jira_case --build-model opus
refused "(ma4) a session that ends with no init event" "the list of MCP servers could not be read"
# sleep returns at once, so the wait passes in moments; the fake session's own sleep is perl's
mkdir -p "$T/fast"; printf '#!/bin/sh\nexit 0\n' > "$T/fast/sleep"; chmod +x "$T/fast/sleep"
FIXTURE_CONFIG="$JCFG" fixture ma4d; echo '{"type":"system","subtype":"status"}' > "$d/init"; PATH="$T/fast:$PATH" FAKE_INIT="$d/init" jira_case --build-model opus
refused "(ma4) a session that never gives one" "the list of MCP servers could not be read"

# (ma5) a pending server lets the run start with one line; --resume starts in silence with a connected one; a handoff
#       starts no session, so it runs no check
FIXTURE_CONFIG="$JCFG" fixture ma5; printf 'build-nothing\nbuild-nothing\n' > "$FAKE_CLAUDE_PLAN"
init '[{"name":"slow-tracker","status":"pending"},{"name":"zeta","status":"failed"}]' '["Read"]'
FAKE_INIT="$d/init" jira_case --build-model opus; expect build-no-pr "(ma5) a pending server"
[ "$(grep -c 'getJiraIssue' <<<"$OUT")" -eq 1 ] && grep -q 'still connecting: slow-tracker$' <<<"$OUT" \
  && ok "(ma5) one line names the pending server, and the build starts" || bad "(ma5) $(grep 'getJiraIssue' <<<"$OUT")"
jira_case --build-model opus --resume; expect build-no-pr "(ma5) --resume with a connected server"
[ "$(grep -c . "$FAKE_GH/checks" 2>/dev/null)" = 2 ] && ! grep -q 'getJiraIssue' <<<"$OUT" && ok "(ma5) --resume runs the check too, in silence" || bad "(ma5) checks=$(grep -c . "$FAKE_GH/checks" 2>/dev/null)"
FIXTURE_CONFIG="$JCFG" fixture ma5h; : > "$d/init"; FAKE_INIT="$d/init" jira_case --handoff; expect build-handoff "(ma5) a handoff"
[ ! -e "$FAKE_GH/checks" ] && ok "(ma5) a handoff runs no check" || bad "(ma5) a handoff ran the check"

# (ma6) a TERM during the build: the sessions' MCP file goes with the run
FIXTURE_CONFIG="$JCFG" fixture ma6; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$d/tmp"
if [ "$CASE_ON" -eq 1 ]; then
  mv "$d/main/.claude/pipeline-state/42-ledger.md" "$d/main/.claude/pipeline-state/GH-42-ledger.md"
  ( cd "$d/main" && TMPDIR="$d/tmp" exec bash "$RUN" GH-42 --build-model opus ) > "$d/out" 2>&1 & rp=$!
  for _ in $(seq 1 100); do [ -s "$FAKE_GH/args-1.txt" ] && break; sleep 0.2; done
  at="$(flag_of "$FAKE_GH/args-1.txt" --mcp-config)"; was=gone; [ ! -f "$at" ] || was=there
  kill -TERM "$rp"; wait "$rp"; RC=$?
  [ "$RC" -eq 143 ] && [ "$was" = there ] && [ ! -e "$at" ] && [ -z "$(find "$d/tmp" -name '*.json')" ] \
    && ok "(ma6) a TERM removes the MCP file" || bad "(ma6) rc=$RC file '${at:-none}' was $was before the TERM, left: $(ls -A "$d/tmp")"
  session_sleep_reap
fi

echo "[run-mcp-access-selftest] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
