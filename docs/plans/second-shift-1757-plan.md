# Task plan — a design frame is always a file in the repo

## 1. Scheduler

- [ ] 1.1 The stop on a cell with an old path, the leftover lines, the handoff and the frame-scope block in both prompts, as cases (plugins/dev-pipeline/skills/run/run-design-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-servers-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [ ] 1.2 Remove the reading, checking and handing over of saved files, and print the frame-scope block (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.3 Remove both helpers and the fake session's design directory (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 1.4 The frame-scope block, the record grounds and step 7 of the manual review (plugins/dev-pipeline/skills/review/SKILL.md)

## 2. Lint and receipt contract

- [ ] 2.1 A receipt with leftover and malformed lines passes under both providers (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh)
- [ ] 2.2 Remove the two checks, their helpers and the version row (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)

## 3. Intake

- [ ] 3.1 One question for a Claude Design link with no committed file, and the rule on elements that only the frame has (plugins/intake-toolkit/skills/intake/SKILL.md, plugins/intake-toolkit/skills/intake/requirements.md, plugins/intake-toolkit/skills/intake/receipt.md)

## 4. Design skills and reviewers

- [ ] 4.1 The export procedure, and inventories that hold the parts that the ticket builds (plugins/design-toolkit/skills)
- [ ] 4.2 The copy check of the two design reviewers (plugins/design-toolkit/agents)

## 5. Docs

- [ ] 5.1 README, live-render, privacy, extending, the schema text, the plugin description and the migration entry (README.md, docs, schema/second-shift.config.schema.json, plugins/design-toolkit/.claude-plugin/plugin.json)
