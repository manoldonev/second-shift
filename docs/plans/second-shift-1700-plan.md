# Plan: the suites of intake-toolkit and the lane's tools keep only the cases that guard something

## 1. Small suites

- [ ] 1.1 One table suite in place of the four scaffold suites (plugins/intake-toolkit/evals/scaffold-selftest.sh) [AC-2]
- [ ] 1.2 Cut the repeated paths in the two grader suites (plugins/intake-toolkit/evals/discovery-recall-eval/clone-grader-selftest.sh, plugins/intake-toolkit/evals/implementability-probe-eval/grader-patterns-selftest.sh) [AC-2]
- [ ] 1.3 Cut the duplicate resolver cases (plugins/dev-pipeline/tools/branch-prefix-selftest.sh) [AC-2]
- [ ] 1.4 One log mode for each row, one row in all modes (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-2]
- [ ] 1.5 Cut the duplicate plan-lookup cases and the waits (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh) [AC-2]
- [ ] 1.6 Cut the usage and wording cases (plugins/intake-toolkit/skills/plan-interview/tools/dup-scan-selftest.sh) [AC-2]
- [ ] 1.7 One launch for each fixture, and one fixture for the retired keys (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-2]

## 2. Large suites

- [ ] 2.1 The telemetry line in three cases (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-2]
- [ ] 2.2 Tables in place of near-copies, one launch for each input (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-2]

## Cuts

The build fills a row when it makes the cut.

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |

## Guards

The build breaks the line in the worktree, runs the case that stays, and restores the line.

| Suite | Broken line | Case that failed |
| --- | --- | --- |
