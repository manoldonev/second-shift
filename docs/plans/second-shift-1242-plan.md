# Task plan: one rule for the code-review bench, and rows that name only a resolved model

## 1. Unresolved model in the bench

- [ ] 1.1 Drive the real bench with a fake CLI that reports no model usage: the family gate refuses, the row says unresolved under the override, and the judge verdict is not cached (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-3]
- [ ] 1.2 Record unresolved without model usage, and refuse in the family gate when one side has no resolved id (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)

- [ ] 1.3 Add the cases of an arm whose judge sessions are unresolved after a cached calibration, and of a review that ran on another model than the requested id (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-3]
- [ ] 1.4 Gate and record the judge sessions that scored the arm, and record only an id that the CLI reported (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)
- [ ] 1.5 Add the case of a review whose subagent has more uncached input tokens than the model that ran it (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-3]
- [ ] 1.6 Pick the reported id with the highest cost when the usage does not hold the requested one (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)
- [ ] 1.7 Add the cases that count the judge calls on an arm that the known ids already refuse (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-3]
- [ ] 1.8 Check the families before the arm is judged too, on the reviewer ids and the calibration's judge ids (plugins/review-toolkit/evals/code-review-bench-eval/bench.py, plugins/review-toolkit/evals/code-review-bench-eval/README.md)

## 2. Model-identity guard

- [ ] 2.1 Add the cases of an alias before a backtick, in the assignment form and in the flag form (scripts/check-eval-model-identity-selftest.sh) [AC-4]
- [ ] 2.2 Let a backtick end an alias in both forms (scripts/check-eval-model-identity.sh)
- [ ] 2.3 Name the reviewer for a decision row in words, and state what the row and the gate do with an unresolved model (plugins/review-toolkit/evals/code-review-bench-eval/README.md)

## 3. The rule in the documents

- [ ] 3.1 Let the lead of the rule name only the model default change, and the label of the release checklist line too (docs/releasing.md, scripts/derive-release.sh)
- [ ] 3.2 Point to that rule, and drop the sentences that ask a PR to run the bench (docs/testing.md, plugins/review-toolkit/evals/code-review-bench-eval/README.md)
