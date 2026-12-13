#!/usr/bin/env bash
# check-scope-tracker-namespaces.sh — guard scope-completeness-reviewer against a
# regression to a hardcoded Atlassian MCP namespace.
#
# Why this exists
# ---------------
# scope-completeness-reviewer fetches the JIRA ticket through the Atlassian MCP,
# whose tool namespace depends on HOW the server was registered:
#   - top-level mcpServers entry   -> mcp__atlassian__*
#   - plugin-bundled server        -> mcp__plugin_atlassian_atlassian__*
#   - claude.ai Atlassian          -> mcp__claude_ai_Atlassian__*
#   - claude.ai Atlassian (Rovo)   -> mcp__claude_ai_Atlassian_Rovo__*
# A hardcoded `mcp__atlassian__*` prefix makes the Scope Completeness Gate
# permanently unsatisfiable for a consumer whose MCP arrives under any of the
# others — BLOCKED is treated as FAIL, so the run can never reach "Ready to
# merge". This repo's CI is model-free, so the live JIRA-under-plugin behavior
# cannot be exercised; this static check is the regression guard for it.
#
# Asserts:
#   (1) the agent's `tools:` frontmatter grants getJiraIssue under ALL FOUR
#       Atlassian namespaces;
#   (2) the agent body references ToolSearch (the deferred-tool discovery step);
#   (3) this plugin's workflows/code-review.mjs ATLASSIAN_MCP_TOOLSEARCH selects
#       getJiraIssue under all four namespaces too. The file ships in this plugin,
#       so a missing one is a broken install and an error.
#
# Root (env override wins, for hermetic selftests):
#   review-toolkit plugin root = $SECOND_SHIFT_PLUGIN_ROOT or $SCRIPT_DIR/..
#
# Standalone CLI: errors -> stderr, exit 1 on drift, exit 0 clean.

set -uo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)

PLUGIN_ROOT="${SECOND_SHIFT_PLUGIN_ROOT:-$SCRIPT_DIR/..}"
PLUGIN_ROOT=$(cd "$PLUGIN_ROOT" 2>/dev/null && pwd) || PLUGIN_ROOT=""
AGENT="$PLUGIN_ROOT/agents/scope-completeness-reviewer.md"

# The four real Atlassian MCP namespace prefixes. getJiraIssue is the load-bearing
# fetch; if it is granted under a namespace, the sibling tools are too (they are
# added/removed together). Matching getJiraIssue is bounded so it does not
# false-match the getJiraIssueRemoteIssueLinks token that shares its prefix.
NAMESPACES=(mcp__atlassian__ mcp__plugin_atlassian_atlassian__ mcp__claude_ai_Atlassian_Rovo__ mcp__claude_ai_Atlassian__)

errors=()

if [ -z "$PLUGIN_ROOT" ] || [ ! -f "$AGENT" ]; then
    printf 'UNLOCATABLE: scope-completeness-reviewer.md not found (PLUGIN_ROOT=%s). Set SECOND_SHIFT_PLUGIN_ROOT to the review-toolkit plugin root.\n' "${PLUGIN_ROOT:-<empty>}" >&2
    exit 1
fi

# (1) tools: frontmatter grants getJiraIssue under all four namespaces.
tools_line=$(grep -m1 '^tools:' "$AGENT" || true)
for ns in "${NAMESPACES[@]}"; do
    if ! grep -qE "${ns}getJiraIssue([, ]|$)" <<<"$tools_line"; then
        errors+=("MISSING-NAMESPACE: scope-completeness-reviewer 'tools:' does not grant ${ns}getJiraIssue")
    fi
done

# (2) agent body references ToolSearch (deferred-tool discovery mechanism).
if ! grep -q 'ToolSearch' "$AGENT"; then
    errors+=("MISSING-TOOLSEARCH: scope-completeness-reviewer has no ToolSearch discovery step for the deferred Atlassian tools")
fi

# (3) this plugin's code-review.mjs ATLASSIAN_MCP_TOOLSEARCH covers all four.
CR="$PLUGIN_ROOT/workflows/code-review.mjs"
if [ -f "$CR" ]; then
    for ns in "${NAMESPACES[@]}"; do
        if ! grep -qE "${ns}getJiraIssue," "$CR"; then
            errors+=("MISSING-NAMESPACE: code-review.mjs ATLASSIAN_MCP_TOOLSEARCH does not select ${ns}getJiraIssue")
        fi
    done
else
    errors+=("MISSING-TABLE: $CR not found")
fi

if [ ${#errors[@]} -gt 0 ]; then
    printf '%s\n' "${errors[@]}" >&2
    exit 1
fi

echo "check-scope-tracker-namespaces: OK (all four Atlassian namespaces covered)"
exit 0
