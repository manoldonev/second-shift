# Task plan: the CI word when every check was skipped

## 1. The CI word

- [x] 1.1 Add approved one-round cases for all-skipped, all-neutral and mixed checks: the run block, the log and the review prompt say `skipped`. Add a case with one success, one skipped and one neutral check that says `green` (plugins/dev-pipeline/skills/run/run-ci-selftest.sh)
- [x] 1.2 Give `ci_read` the word `skipped` when checks exist and each one is skipped or neutral (plugins/dev-pipeline/skills/run/run.sh)
