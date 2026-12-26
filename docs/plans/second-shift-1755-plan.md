# Task plan

## 1. A build run with no prefix stops

- [ ] 1.1 Extend case p4: two remote branches share a prefix, and the run still stops with exit 2 before the claim and names the key and both files (plugins/dev-pipeline/skills/run/run-queue-selftest.sh::p4) [AC-1]
- [ ] 1.2 Set the prefix of cases au6 and rf in the per-engineer file and push no extra branch (plugins/dev-pipeline/skills/run/run-audit-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [ ] 1.3 Refuse in the scheduler when no prefix is set, and delete the resolver and its suite (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/branch-prefix.sh, plugins/dev-pipeline/tools/branch-prefix-selftest.sh)
- [ ] 1.4 Point the shadowing check and its suite at the scheduler (plugins/dev-pipeline/tools/check-config-shadowing.sh, plugins/dev-pipeline/tools/check-config-shadowing-selftest.sh)

## 2. The session-start check

- [ ] 2.1 Check the text for a config that sets no prefix (plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh) [AC-2]
- [ ] 2.2 Change the text in the template and in this repo's copy (plugins/second-shift/templates/consumer/second-shift-doctor.sh, .claude/tools/second-shift-doctor.sh)

## 3. The three agents

- [ ] 3.1 Delete the agents and their exceptions (plugins/review-toolkit/agents/doc-updater.md, plugins/design-toolkit/agents/design-faithful.md, plugins/design-toolkit/agents/design-faithful-spec.md, scripts/check-dispatchers-and-readers.sh)
- [ ] 3.2 Write the output contracts of the two design skills as plain sentences (plugins/design-toolkit/skills/design-faithful/SKILL.md, plugins/design-toolkit/skills/design-faithful-spec/SKILL.md)
- [ ] 3.3 Remove the mentions of the agents and of the doc routing file (plugins/review-toolkit/.claude-plugin/plugin.json, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, docs/extension-points.md, docs/extending.md)

## 4. Docs

- [ ] 4.1 Say that a run without the key stops (README.md, docs/onboarding.md, docs/config-schema.md, schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)
- [ ] 4.2 Add the migration notes (docs/migrations/README.md)
