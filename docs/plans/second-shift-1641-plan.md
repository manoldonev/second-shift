# Task plan: intake settles unrunnable tests and human setup, and quotes the operator's conditions

## 1. Build prompt

- [ ] 1.1 Check beside case (pc1) that the first build prompt asks for the `Verify:` rows under "Before you merge", and that its task-plan paragraph keeps them out of the tasks (plugins/dev-pipeline/skills/run/run-record-selftest.sh) [AC-4] [AC-7]
- [ ] 1.2 Add the two prompt additions (plugins/dev-pipeline/skills/run/run.sh)

## 2. The operator's words

- [ ] 2.1 Lint a receipt whose user-answered bullet is the baseline's own example of a quoted answer (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-5]
- [ ] 2.2 Add the quote rule and its one example to "Options weighed" (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)

## 3. Instruction text

- [ ] 3.1 Add the test-runner step to "Test intent" (plugins/intake-toolkit/skills/intake/receipt.md)
- [ ] 3.2 Add the human-setup bullet to "How it is built" (plugins/intake-toolkit/skills/plan-interview/SKILL.md)
