# Plan: the review-lead bench arm says that it runs without the plain review

## 1. The arm turns the plain review off

- [ ] 1.1 Run the bench's own `main` with a fake `claude`: the real `plain-review-tools.sh` exits 1 in the review-lead arm's session and 0 in the plain arm's (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-1]
- [ ] 1.2 Declare `plain-review: off` in the arm, refuse any other value in `parse_arm`, and point `SECOND_SHIFT_DEV_PIPELINE_ROOT` at a missing path in `review_once` (plugins/review-toolkit/evals/code-review-bench-eval/arms/review-lead-standalone.md, plugins/review-toolkit/evals/code-review-bench-eval/bench.py)

## 2. The row records the form

- [ ] 2.1 Check the new row, the row rescored from a stored form and the row rescored from a file with none, for both arms (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-2]
- [ ] 2.2 Store the form with the arm's results and print it after `src=` (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)

## 3. The docs

- [ ] 3.1 Describe the header key, the row field and what the arm measures (plugins/review-toolkit/evals/code-review-bench-eval/README.md)
