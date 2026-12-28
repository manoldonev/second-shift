#!/usr/bin/env bash
# claude-shim.sh — the session binary every replay session runs through. It replaces the value of --setting-sources
# with $REPLAY_SETTING_SOURCES (default project), so a run does not inherit the operator's user settings (their
# model, plugins, hooks), and it adds --strict-mcp-config with no claude.ai connectors, so no session reads the
# tracker's ticket as it reads today, which can state the later fix. It denies web search and web fetch, which can run
# on Anthropic's side, where the sandbox does not see them. $REPLAY_EFFORT, when set, is passed as --effort:
# replay.py sets it to the operator's user effortLevel, the one setting a replay keeps so it runs at the lane's effort.
# A review-lead run's session starts a session of its own, which names no model and whose id the kit cannot know: with
# $REPLAY_MODEL set, a call that names no model gets that one, and with $REPLAY_SESSIONS set, a call with no session id
# gets a new one, appended to that file, so a session killed before its result file is still found.
# Everything else passes through to $REPLAY_CLAUDE (default claude).
set -uo pipefail
args=() sources="${REPLAY_SETTING_SOURCES:-project}" strict=0 model=0 id=0 web="WebFetch,WebSearch" denied=0
while [ $# -gt 0 ]; do
  case "$1" in
    --disallowedTools) args+=("$1" "$2,$web"); denied=1; shift 2; continue ;;
    --setting-sources) args+=("$1" "$sources"); shift 2; continue ;;
    --strict-mcp-config) strict=1 ;;
    --model|--model=*) model=1 ;;
    --session-id|--session-id=*) id=1 ;;
  esac
  args+=("$1"); shift
done
[ "$model" -eq 1 ] || [ -z "${REPLAY_MODEL:-}" ] || args+=(--model "$REPLAY_MODEL")
if [ "$id" -eq 0 ] && [ -n "${REPLAY_SESSIONS:-}" ]; then
  sid="$(uuidgen | tr '[:upper:]' '[:lower:]')" && echo "$sid" >> "$REPLAY_SESSIONS" || exit 1
  args+=(--session-id "$sid")
fi
[ "$denied" -eq 1 ] || args+=(--disallowedTools "$web")
[ "$strict" -eq 1 ] || args+=(--strict-mcp-config)
[ -z "${REPLAY_EFFORT:-}" ] || args+=(--effort "$REPLAY_EFFORT")
ENABLE_CLAUDEAI_MCP_SERVERS=false exec "${REPLAY_CLAUDE:-claude}" "${args[@]}"
