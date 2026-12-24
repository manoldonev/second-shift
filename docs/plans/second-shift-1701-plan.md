# Plan

## 1. The lints in scripts/

- [ ] 1.1 Cut the cases of the archeology lint that the run on the real tree or a staying case repeats (scripts/check-no-archeology-selftest.sh) [AC-2]
- [ ] 1.2 Cut the repeats and the case on the suite itself; read the real groups from the run of case a (scripts/check-lockstep-pairs-selftest.sh) [AC-2]
- [ ] 1.3 Cut the repeats of the fail-open guard (scripts/check-fail-open-shapes-selftest.sh) [AC-2]
- [ ] 1.4 Cut the loop over exempt names and the prose case (scripts/check-eval-model-identity-selftest.sh) [AC-2]

## 2. review-toolkit

- [ ] 2.1 Cut the case on the suite's own skip, put the template checks in one loop and use one fixture builder (plugins/review-toolkit/scripts/check-review-context-sections-selftest.sh) [AC-2]
- [ ] 2.2 Cut the header table, one unknown-token case and the two repeats by command line (plugins/review-toolkit/scripts/check-model-tiers-selftest.sh) [AC-2]
- [ ] 2.3 Cut the header table (plugins/review-toolkit/scripts/check-reviewer-references-selftest.sh) [AC-2]
- [ ] 2.4 Cut the repeated refusal of a tracked output file and the help text case (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-2]
- [ ] 2.5 Cut the history from the comments, no case (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)

## 3. tools/ and tests/

- [ ] 3.1 Cut the elapsed-time group to one check and cut the repeated nesting case (tools/run-selftests-selftest.sh) [AC-2]
- [ ] 3.2 Cut the copy of the required values and the parse step (tests/issue-forms-selftest.sh)
- [ ] 3.3 Print the last 20 log lines of a failed suite and delete the detail suite (tools/install-topology-selftest.sh, tools/install-topology-detail-selftest.sh)
- [ ] 3.4 Change the text that names what went (docs/testing.md, .github/workflows/ci.yml)

## Cuts

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |

## Guards

| Production file | Broken line | Cuts that it proves | Case that failed |
| --- | --- | --- | --- |
