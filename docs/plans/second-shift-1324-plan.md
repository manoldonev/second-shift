# Plan — the lane grants the claude.ai Figma and Atlassian connectors

## 1. Figma connector grant

- [ ] 1.1 Assert the exact `mcp__claude_ai_Figma` token in both allowlists under provider figma and under no provider; widen the claude-design and frames-less negatives to the connector name (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-1] [AC-2]
- [ ] 1.2 Add `mcp__claude_ai_Figma` to `design_grants` (plugins/dev-pipeline/skills/run/run.sh)

## 2. Atlassian connector name

- [ ] 2.1 Assert the anchored `mcp__claude_ai_Atlassian` server grant in both jira sessions, and its write tools in the strip (plugins/dev-pipeline/skills/run/run-queue-selftest.sh) [AC-3] [AC-4]
- [ ] 2.2 Assert the plain-review read list and the 56-tool write deny list under the new name (plugins/dev-pipeline/tools/plain-review-selftest.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh) [AC-3] [AC-4]
- [ ] 2.3 Assert the namespace lint rejects a scope reviewer or code-review.mjs that drops the new name (plugins/review-toolkit/scripts/check-scope-tracker-namespaces-selftest.sh) [AC-3]
- [ ] 2.4 Add `mcp__claude_ai_Atlassian` to run.sh `MCP_ALLOW`, plain-review.sh `JIRA_READ` and `atlassian_writes`, code-review.mjs, the scope reviewer, the namespace lint (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/plain-review.sh, plugins/review-toolkit/workflows/code-review.mjs, plugins/review-toolkit/agents/scope-completeness-reviewer.md, plugins/review-toolkit/scripts/check-scope-tracker-namespaces.sh)
- [ ] 2.5 Name the new Atlassian connector in the intake tracker delta and both tracker READMEs (plugins/intake-toolkit/skills/intake/SKILL.md, plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)

## 3. Prose

- [ ] 3.1 The three figma skills use Figma tools under any server prefix and stop only when none is reachable (plugins/design-toolkit/skills/figma-faithful/SKILL.md, plugins/design-toolkit/skills/figma-faithful-spec/SKILL.md, plugins/design-toolkit/skills/figma-iterate/SKILL.md)
- [ ] 3.2 README.md names the claude.ai Figma connector and its subscription-login limit (README.md)
