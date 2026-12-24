# Task plan: Jira under any Atlassian server name in the interactive surfaces

## 1. Code review prompt

- [x] 1.1 Add the shim case beside H2: the query holds the three bare names and the prompt names no server (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs) [AC-11]
- [x] 1.2 Replace the list of servers with a bare-name query (plugins/review-toolkit/workflows/code-review.mjs)

## 2. Scope reviewer

- [x] 2.1 Drive the wired hook with three server names, the write tools, other callers and broken input, and check the frontmatter (plugins/review-toolkit/scripts/scope-reviewer-tool-guard-selftest.sh) [AC-12]
- [x] 2.2 Write the guard and wire it (plugins/review-toolkit/scripts/scope-reviewer-tool-guard.sh, plugins/review-toolkit/hooks/hooks.json)
- [x] 2.3 Replace the tool list with the deny list and rewrite the fetch step and the BLOCKED reason (plugins/review-toolkit/agents/scope-completeness-reviewer.md)
- [x] 2.4 Name the new hook in the consent doc and its template (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)

## 3. Intake and docs

- [x] 3.1 Drop the four example names from the tracker delta (plugins/intake-toolkit/skills/intake/SKILL.md)
- [x] 3.2 Rewrite rule 4 (docs/namespaces.md)

## 4. Repo guard

- [x] 4.1 Plant server names and check the failure, the exemption and the real tree (scripts/check-atlassian-server-names-selftest.sh) [AC-14]
- [x] 4.2 Write the guard and run it in CI (scripts/check-atlassian-server-names.sh, .github/workflows/ci.yml)
- [x] 4.3 Delete the old guard and its selftest (plugins/review-toolkit/scripts/check-scope-tracker-namespaces.sh, plugins/review-toolkit/scripts/check-scope-tracker-namespaces-selftest.sh)
