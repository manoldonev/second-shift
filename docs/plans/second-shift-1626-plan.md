# Task plan: remove the ignored permission setting from shipped agents

## 1. The rule in the frontmatter check

- [x] 1.1 Add a planted agent with the field, which fails with the file and the reason, and the same text in an agent's body, which passes (scripts/check-frontmatter-selftest.sh) [AC-2]
- [x] 1.2 Refuse `permissionMode` with any value in an agent's frontmatter, and list the rule in the header (scripts/check-frontmatter.sh)

## 2. The shipped agents

- [x] 2.1 Keep the case "the real tree passes", which runs the new rule on every shipped agent (scripts/check-frontmatter-selftest.sh) [AC-1]
- [x] 2.2 Remove the `permissionMode` line from the 20 agents (plugins/review-toolkit/agents, plugins/design-toolkit/agents, plugins/intake-toolkit/agents)
