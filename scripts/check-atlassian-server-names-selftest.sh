#!/usr/bin/env bash
# Selftest for check-atlassian-server-names.sh: a planted server name reds with its path and line, the exempt and the
# server-free forms stay green, an empty scan is rc 2, and the real tree passes.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHECK="$SCRIPT_DIR/check-atlassian-server-names.sh"
fail=0
ok()  { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

tree() { # tree <case> <file under plugins/p> <text> -> a root whose file holds the text on line 2, beside a clean file
  local r="$TMP/$1"; mkdir -p "$r/plugins/p/skills"
  printf 'clean\n' > "$r/plugins/p/clean.md"
  printf 'first line\n%s\n' "$3" > "$r/plugins/p/$2"
  printf '%s' "$r"
}
expect() { # expect <rc> <label> <root> [line the output must hold]
  local out rc; out="$(bash "$CHECK" "$3" 2>&1)"; rc=$?
  if [ "$rc" -eq "$1" ] && { [ -z "${4:-}" ] || grep -qxF "$4" <<<"$out"; }; then ok "$2"; else bad "$2 (rc=$rc: $out)"; fi
}

echo "[check-atlassian-server-names-selftest]"
expect 1 "a manual server's tool reds"    "$(tree manual skills/a.md 'call mcp__atlassian__getJiraIssue')" plugins/p/skills/a.md:2
expect 1 "a plugin server's tool reds"    "$(tree plugin a.mjs 'mcp__plugin_atlassian_atlassian__getJiraIssue')" plugins/p/a.mjs:2
expect 1 "a whole server name reds"       "$(tree whole a.sh 'allow="mcp__claude_ai_Atlassian_Rovo"')" plugins/p/a.sh:2
expect 1 "a spelling nobody listed reds"  "$(tree other a.json '"mcp__my-ATLASSIAN2__getJiraIssue"')" plugins/p/a.json:2
expect 0 "a shell selftest is exempt"     "$(tree shtest a-selftest.sh 'mcp__atlassian__getJiraIssue')"
expect 0 "an mjs selftest is exempt"      "$(tree mjstest a-selftest.mjs 'mcp__claude_ai_Atlassian_Rovo')"
expect 0 "the word in the tool's part is green" "$(tree tool a.md 'mcp__acme__getAccessibleAtlassianResources')"
expect 0 "a wildcard server is green"     "$(tree glob a.md 'mcp__*__getAccessibleAtlassianResources')"
mkdir -p "$TMP/empty/plugins"; expect 2 "an empty scan is rc 2" "$TMP/empty"
expect 2 "a missing root is rc 2" "$TMP/nowhere"
expect 0 "the real tree passes" "$(cd "$SCRIPT_DIR/.." && pwd)"
exit "$fail"
