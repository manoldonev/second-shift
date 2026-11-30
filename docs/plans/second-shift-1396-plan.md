# Plan — the Options weighed lint and the head lint

## 1. Ledger lint

- [ ] 1.1 Add a v6 receipt fixture with Options weighed bullets and a ticket-sourced intent row (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-fixtures/valid-receipt-v6.md)
- [ ] 1.2 Cases: an unbulleted user-answered intent row fails, naming the row (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-1]
- [ ] 1.3 Cases: a one-letter bullet fails; two letters plus an unlettered clause pass (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-2]
- [ ] 1.4 Cases: the fact-question form and the only-viable-option form pass (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-3] [AC-4]
- [ ] 1.5 Cases: --receipt-version prints 6; the fixture passes with unbulleted ticket-sourced, fact and open rows; a v5 receipt is not checked (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-5]
- [ ] 1.6 The Options weighed check from v6 (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)
- [ ] 1.7 The v6 row in both version tables, the baseline Options weighed paragraph, both Receipt template lines (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md, plugins/intake-toolkit/skills/intake/receipt.md)

## 2. Head lint

- [ ] 2.1 Case: a build that pushes an unbulleted user-delegated row at the head goes back to the build with the violations, one checks-red attempt, no review; a head that lowers its Receipt: version below the first commit's is red the same way (plugins/dev-pipeline/skills/run/run-record-selftest.sh) [AC-7]
- [ ] 2.2 Cases: a resume of a committed record with no lint, or a lint that knows fewer versions, ends env-receipt-lint-unavailable (plugins/dev-pipeline/skills/run/run-record-selftest.sh) [AC-8]
- [ ] 2.3 Cases: LEDGER_LINT_REPO_ROOT names the tree contract citations resolve against; a head that cites a file only it carries lints clean (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [ ] 2.4 Resolve the lint on both record paths at launch; lint the record at the pushed head before the checks, with contract citations resolved against the head's worktree (plugins/dev-pipeline/skills/run/run.sh, plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)
- [ ] 2.5 Fake builds that edit the head record write rows the head lint accepts (plugins/dev-pipeline/skills/run/run-selftest-lib.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [ ] 2.6 The build writes or replaces a bullet for each row it adds or changes, and sets Kind intent on it (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/build/SKILL.md, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
