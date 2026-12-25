#!/usr/bin/env bash
# Selftest for scope-reviewer-tool-guard.sh. Every case goes through the matcher and the command that hooks.json
# registers, so a broken registration fails here too. The input has the shape of code.claude.com/docs/en/hooks:
# `agent_type` is there only for a subagent's call, and a plugin's agent carries its plugin's prefix.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLUGIN="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS="$PLUGIN/hooks/hooks.json"
AGENT_FILE="$PLUGIN/agents/scope-completeness-reviewer.md"
fail=0
ok()  { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

ME=review-toolkit:scope-completeness-reviewer

wired() { # wired <tool>: each unconditional command registered for it. A matcher of plain names is exact, any other a regex
  jq -r --arg t "$1" '.hooks.PreToolUse[]
    | select(.matcher as $m | if $m | test("^[A-Za-z0-9_|]+$") then $m | split("|") | index($t) != null else $t | test($m) end)
    | .hooks[] | select(has("if") | not) | .command' "$HOOKS"
}
input() { # input <tool> <agent, or none> [<tool_input-json>]
  local i="${3:-}"; [ -n "$i" ] || i='{}'
  jq -cn --arg t "$1" --arg a "$2" --argjson i "$i" '{session_id:"s",transcript_path:"/x.jsonl",cwd:"/x",permission_mode:"default",hook_event_name:"PreToolUse",tool_name:$t,tool_input:$i,tool_use_id:"toolu_1"}
    + (if $a == "none" then {} else {agent_id:"a1",agent_type:$a} end)'
}
run() { # run <command> <raw input> [PATH] -> pass, "deny <stderr>" or "error <rc>"
  local rc out
  out="$(printf '%s' "$2" | CLAUDE_PLUGIN_ROOT="$PLUGIN" PATH="${3:-$PATH}" /bin/sh -c "$1" 2>"$TMP/err")"; rc=$?
  if [ "$rc" -eq 0 ] && [ -z "$out" ] && [ ! -s "$TMP/err" ]; then echo pass
  elif [ "$rc" -eq 2 ]; then echo "deny $(cat "$TMP/err")"
  else echo "error $rc $out $(cat "$TMP/err")"; fi
}
call() { # call <tool> <agent> [<tool_input-json>]: what the wired hook says, or unwired when none is registered for the tool
  local c; c="$(wired "$1")"
  if [ -z "$c" ]; then echo unwired; else run "$c" "$(input "$@")"; fi
}
want() { # want <pass|deny|unwired> <label> <result> [text the result must hold]
  if [[ "$3" == "$1"* && "$3" == *"${4:-}"* ]]; then ok "$2"; else bad "$2: want $1 ${4:-}, got: $3"; fi
}

SERVERS="mcp__acme-tracker_v2__ mcp__plugin_acme_tracker__ mcp__claude_ai_Acme_Tracker__"
READS="getJiraIssue getJiraIssueRemoteIssueLinks listJiraIssueRemoteIssueLinks getAccessibleAtlassianResources discover"
WRITES="addCommentToJiraIssue addWorklogToJiraIssue createIssueLink createJiraIssue editJiraIssue transitionJiraIssue createConfluencePage updateConfluencePage createConfluenceFooterComment createConfluenceInlineComment createCompassComponent createCompassComponentRelationship createCompassCustomFieldDefinition addTeamworkGraphContext"
GUARD="$(wired CronCreate)"

echo "[scope-reviewer-tool-guard-selftest]"
[ -n "$GUARD" ] || { bad "hooks.json registers no hook for the tools the matcher does not skip"; exit 1; }

for a in scope-completeness-reviewer "$ME"; do
  for s in $SERVERS; do
    for t in $READS; do want pass "$a reads $s$t" "$(call "$s$t" "$a")"; done
    for t in $WRITES executeWrite executeDestructive searchJiraIssuesUsingJql notgetJiraIssue; do want deny "$a is denied $s$t" "$(call "$s$t" "$a")" "$s$t"; done
    want pass "$a reads the remote links through ${s}executeRead" "$(call "${s}executeRead" "$a" '{"name":"listJiraIssueRemoteIssueLinks","cloudId":"c","inputs":{}}')"
    for i in '{}' '{"name":"listJiraIssueComments"}' '{"name":"editJiraIssue"}' '{"name":["listJiraIssueRemoteIssueLinks"]}' '{"inputs":{"name":"listJiraIssueRemoteIssueLinks"}}' '"listJiraIssueRemoteIssueLinks"'; do
      want deny "$a is denied ${s}executeRead with $i" "$(call "${s}executeRead" "$a" "$i")" "${s}executeRead"
    done
    want deny "$a is denied ${s}executeWrite with a read's name" "$(call "${s}executeWrite" "$a" '{"name":"listJiraIssueRemoteIssueLinks"}')" "${s}executeWrite"
  done
  for t in CronCreate SendMessage Monitor WebSearch RemoteTrigger ReadMcpResourceTool ToolOfALaterRelease getJiraIssue; do
    want deny "$a is denied $t" "$(call "$t" "$a")" "$t"
  done
done

for a in none review-toolkit:security-reviewer other:scope-completeness-reviewer my-scope-completeness-reviewer; do
  for t in CronCreate mcp__acme-tracker_v2__editJiraIssue; do want pass "caller $a may call $t" "$(call "$t" "$a")"; done
done
want pass "the main session may send this agent's name in a tool's own input" \
  "$(run "$GUARD" "$(jq -cn --arg a "$ME" '{tool_name:"mcp__x__send",tool_input:{agent_type:$a}}')")"

for t in Read Grep Glob Bash WebFetch ToolSearch StructuredOutput; do
  want unwired "no process starts for $t" "$(call "$t" "$ME")"
  want pass "the command itself allows $t" "$(run "$GUARD" "$(input "$t" "$ME")")"
done
fm="$(awk 'NR == 1 { next } /^---$/ { exit } 1' "$AGENT_FILE")"
for t in Edit Write NotebookEdit Agent Task Skill; do
  want unwired "no process starts for $t" "$(call "$t" "$ME")"
done
grep -q '^tools:' <<<"$fm" && bad "the reviewer's frontmatter holds a tools: list" || ok "the reviewer's frontmatter holds no tools: list"
grep -qx 'disallowedTools: Edit, Write, NotebookEdit, Agent, Skill' <<<"$fm" && ok "the frontmatter disallows the tools the matcher skips" || bad "disallowedTools: $(grep '^disallowedTools' <<<"$fm")"

mkdir "$TMP/bin"
for c in bash cat; do ln -s "$(command -v "$c")" "$TMP/bin/$c"; done
JIRA=mcp__acme-tracker_v2__getJiraIssue
for a in scope-completeness-reviewer "$ME"; do
  want deny "$a is denied on broken JSON" "$(run "$GUARD" "$(input "$JIRA" "$a")}")"
  want deny "$a is denied on cut JSON with an invalid byte" "$(run "$GUARD" "$(printf '{"x":"\377","agent_type": "%s","tool_name":"Read' "$a")")"
  want deny "$a is denied without jq" "$(run "$GUARD" "$(input "$JIRA" "$a")" "$TMP/bin")" jq
done
for a in none review-toolkit:security-reviewer; do
  want pass "caller $a passes on broken JSON" "$(run "$GUARD" "$(input CronCreate "$a")}")"
  want pass "caller $a passes without jq" "$(run "$GUARD" "$(input CronCreate "$a")" "$TMP/bin")"
done
exit "$fail"
