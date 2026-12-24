# Plan: intake saves the screens of a design artifact

AC-1, AC-3, AC-4, AC-5, AC-7 and AC-8 are exempt from a test (D-19), so no task carries their ids.

## 1. The receipt lint

- [ ] 1.1 Test the design section under figma and with no provider: a source line and a saved-file line (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-2]
- [ ] 1.2 Test the design section under claude-design: one complete section and one receipt for each refused case (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-6]
- [ ] 1.3 Check the source line, the saved-file lines and the frame cells by provider (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)
- [ ] 1.4 Give the claude-design fixtures of the run suites the new record lines (plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-servers-selftest.sh)

## 2. The design skills

- [ ] 2.1 Write the read-and-save procedure and the list-of-screens input (plugins/design-toolkit/skills/design-faithful-spec/SKILL.md, plugins/design-toolkit/skills/design-faithful-spec/references/fe-spec-template.md)
- [ ] 2.2 Build from the saved copy, check against the saved HTML, and name /design-sync (plugins/design-toolkit/skills/design-faithful/SKILL.md)
- [ ] 2.3 Give the agents the saved copy as input, and drop the closed tool from the reviewers and the manifest (plugins/design-toolkit/agents, plugins/design-toolkit/.claude-plugin/plugin.json)
- [ ] 2.4 Delete the contract library, its fixtures, its tools, the push runbook and the worked example (plugins/design-toolkit/skills/design-faithful, plugins/design-toolkit/skills/design-faithful-spec/examples)
- [ ] 2.5 Drop the deleted files from the baseline and the test docs (scripts/no-archeology-baseline.tsv, tools/run-selftests.sh, docs/testing.md)

## 3. Intake

- [ ] 3.1 State the provider rule, which link is a design, and what a design that cannot be read does (plugins/intake-toolkit/skills/intake/SKILL.md, plugins/intake-toolkit/skills/intake/requirements.md)
- [ ] 3.2 Copy the saved screens at the Receipt and write their record lines (plugins/intake-toolkit/skills/intake/receipt.md, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
