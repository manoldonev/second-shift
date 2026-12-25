# Task plan — the ledger lint refuses a delegated row that turns down the plain option

## 1. Tests of the lint

- [ ] 1.1 Cases for a delegated bullet with the words "No new mechanism", the two forms that pass, and a user-answered row (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-1]
- [ ] 1.2 Cases for a delegated departure, a fact row with options, and a ticket-sourced choice with no comment link (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-2] [AC-3] [AC-4]
- [ ] 1.3 Cases for a v7 receipt, a record at a pushed head, and a deferred row before and after its answer (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-5] [AC-6]

## 2. The lint

- [ ] 2.1 Add version v8 and the four refusals, with their header text (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)

## 3. The texts

- [ ] 3.1 State the rules in the baseline: rules 5 and 6, the provenance of a ticket comment, the options list, the version table, departures (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
- [ ] 3.2 State the rules in the receipt stage: version line, ticket amendment, unattended intake, a receipt that waits for an answer (plugins/intake-toolkit/skills/intake/receipt.md)
- [ ] 3.3 The probe reports a departure that only a delegated row records, and its eval plants a user-answered one (plugins/intake-toolkit/agents/implementability-probe.md, plugins/intake-toolkit/evals/implementability-probe-eval)
