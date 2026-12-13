#!/usr/bin/env bash
# claude-shim.sh — the session binary every replay session runs through. It replaces the value of --setting-sources
# with $REPLAY_SETTING_SOURCES (default project), so a run does not inherit the operator's user settings (their
# model, plugins, hooks), and it adds --strict-mcp-config with no claude.ai connectors, so no session reads the
# tracker's ticket as it reads today, which can state the later fix. $REPLAY_EFFORT, when set, is passed as --effort:
# replay.py sets it to the operator's user effortLevel, the one setting a replay keeps so it runs at the lane's effort.
# Everything else passes through to $REPLAY_CLAUDE (default claude).
set -uo pipefail
args=() sources="${REPLAY_SETTING_SOURCES:-project}" strict=0
while [ $# -gt 0 ]; do
  case "$1" in
    --setting-sources) args+=("$1" "$sources"); shift 2; continue ;;
    --strict-mcp-config) strict=1 ;;
  esac
  args+=("$1"); shift
done
[ "$strict" -eq 1 ] || args+=(--strict-mcp-config)
[ -z "${REPLAY_EFFORT:-}" ] || args+=(--effort "$REPLAY_EFFORT")
ENABLE_CLAUDEAI_MCP_SERVERS=false exec "${REPLAY_CLAUDE:-claude}" "${args[@]}"
