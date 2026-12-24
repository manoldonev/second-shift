#!/usr/bin/env bash
# check-atlassian-server-names.sh — no shipped file names an Atlassian MCP server.
#
# The operator chooses the server's name, so a file that names one works only for some installs. The
# word counts only in the server's part of a tool name: `mcp__acme__getAccessibleAtlassianResources` is clean.
# Selftests are exempt.
#
# Usage: check-atlassian-server-names.sh [root]   exit 1 on a match, 2 when nothing was scanned or a file is unreadable
set -uo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${1:-$(cd "$SCRIPT_DIR/.." && pwd)}"
PATTERN='mcp__([A-Za-z0-9-]+_)*[A-Za-z0-9-]*atlassian'

cd "$ROOT" 2>/dev/null || { echo "check-atlassian-server-names: no directory $ROOT"; exit 2; }
n="$(find plugins -type f ! -name '*-selftest.sh' ! -name '*-selftest.mjs' 2>/dev/null | wc -l | tr -d ' ')"
[ "$n" -gt 0 ] || { echo "check-atlassian-server-names: no files under $ROOT/plugins — wrong root?"; exit 2; }

hits="$(grep -rnIiE --exclude='*-selftest.sh' --exclude='*-selftest.mjs' "$PATTERN" plugins)"; rc=$?
case "$rc" in
  0) printf '%s\n' "$hits" | cut -d: -f1,2
     echo "check-atlassian-server-names: find the tool by its bare name with ToolSearch (docs/namespaces.md rule 4)"
     exit 1 ;;
  1) echo "check-atlassian-server-names: $n files ok" ;;
  *) echo "check-atlassian-server-names: the scan failed (grep exit $rc)"; exit 2 ;;
esac
