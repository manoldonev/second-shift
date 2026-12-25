# Plan — the lane blocks the write tools of Atlassian MCP version 2 and can use its reads

## 1. The deny rules

- [ ] 1.1 The deny list matches the writes of both versions and the two execute tools on any server, and no read and no other server's tool (plugins/dev-pipeline/tools/plain-review-selftest.sh) [AC-1]
- [ ] 1.2 With tracker writes off, each of the four sessions gets those rules (plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh::ma1) [AC-1]
- [ ] 1.3 With tracker writes on, both blind sessions get those rules, and the build and the review get none (plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh::ma2) [AC-2]
- [ ] 1.4 Add the rules by verb and product and the two execute tools to the list (plugins/dev-pipeline/tools/plain-review.sh)

## 2. The reads

- [ ] 2.1 The hook allows the version 2 reads, and `executeRead` only for an allowed read (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh) [AC-3]
- [ ] 2.2 Add the reads to the hook (plugins/dev-pipeline/tools/lane-permission-hook.sh)
- [ ] 2.3 The guard lets the scope reviewer read the remote links on version 2 and refuses each other `executeRead` (plugins/review-toolkit/scripts/scope-reviewer-tool-guard-selftest.sh) [AC-4]
- [ ] 2.4 The dispatched search query names the version 2 reads (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs) [AC-4]
- [ ] 2.5 Add the reads to the guard and the query (plugins/review-toolkit/scripts/scope-reviewer-tool-guard.sh, plugins/review-toolkit/workflows/code-review.mjs)

## 3. The prompts

- [ ] 3.1 The build and the review prompt say how to run an unlisted read (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::v2) [AC-5]
- [ ] 3.2 The prompts of both blind sessions say it too (plugins/dev-pipeline/skills/run/run-joined-selftest.sh::j8) [AC-5]
- [ ] 3.3 Add the sentence to the four prompts (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/plain-review.sh)

## 4. The docs and the skills

- [ ] 4.1 Name the reads and the deny rules in the two adapter docs (plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)
- [ ] 4.2 Name the reads in the review skills and the scope reviewer's text (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/agents/scope-completeness-reviewer.md)
