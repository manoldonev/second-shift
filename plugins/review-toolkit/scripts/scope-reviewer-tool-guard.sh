#!/usr/bin/env bash
# scope-reviewer-tool-guard.sh — PreToolUse hook: the only tools scope-completeness-reviewer may call.
#
# The agent has no `tools:` list, because frontmatter takes no wildcard for an MCP server and Jira's server can have
# any name. It reads untrusted ticket text, so this list is its limit, and a tool Claude Code adds later is denied.
#
# Exit 0 with no output for every other caller. Exit 2 with the reason on stderr denies the call. Input that cannot be
# read, or a missing jq, denies this agent only: it is recognized in the raw text before jq runs.
set -uo pipefail
# an invalid UTF-8 byte in the input would otherwise make the match below fail, and the call pass
export LC_ALL=C

deny() { echo "scope-completeness-reviewer may not call $1" >&2; exit 2; }

IN="$(cat)"
ours='"agent_type"[[:space:]]*:[[:space:]]*"(review-toolkit:)?scope-completeness-reviewer"'
[[ "$IN" =~ $ours ]] || exit 0

field() { jq -rs --arg k "$1" 'if length == 1 then .[0][$k] // "" else error("not one object") end' <<<"$IN" 2>/dev/null; }
AGENT="$(field agent_type)" || deny "a tool while its guard cannot read the call (is jq installed?)"
case "$AGENT" in scope-completeness-reviewer|review-toolkit:scope-completeness-reviewer) ;; *) exit 0 ;; esac
TOOL="$(field tool_name)" || deny "a tool while its guard cannot read the call"
case "$TOOL" in
  Read|Grep|Glob|Bash|WebFetch|ToolSearch|StructuredOutput) exit 0 ;;
  mcp__*__getJiraIssue|mcp__*__getJiraIssueRemoteIssueLinks|mcp__*__listJiraIssueRemoteIssueLinks|mcp__*__getAccessibleAtlassianResources|mcp__*__discover) exit 0 ;;
  mcp__*__executeRead)
    jq -e '.tool_input.name == "listJiraIssueRemoteIssueLinks"' <<<"$IN" >/dev/null 2>&1 && exit 0
    deny "$TOOL for any read but listJiraIssueRemoteIssueLinks" ;;
esac
deny "${TOOL:-a tool with no name}"
