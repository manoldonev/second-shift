# Task plan: three defects in the evaluation tools

## 1. The replay kit's run-functions

- [ ] 1.1 The help and the usage text say that the argument is the file to write and that run.sh is the source (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-1]
- [ ] 1.2 In a throwaway repository, a tracked output or a tracked .flags file is refused by name with exit 2 and nothing is written (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-2]
- [ ] 1.3 In the same repository, an existing untracked file is overwritten and its .flags file is written (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-3]
- [ ] 1.4 Refuse a tracked output in write_functions, and name the argument out-file (plugins/review-toolkit/evals/review-replay-eval/replay.py)

## 2. The bench

- [ ] 2.1 A read of the answer key in a Workflow agent's transcript voids the run, and the bench names the transcript (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-4]
- [ ] 2.2 A rescore of the file written before the judge ran shows the source that the arm had, with and without --installed (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-5]
- [ ] 2.3 A rescore of a file with no stored source says src=unrecorded (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-6]
- [ ] 2.4 Scan the transcripts at every depth, and store the source in the first write (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)
- [ ] 2.5 Update the text on the scan and on a rescored row (plugins/review-toolkit/evals/code-review-bench-eval/README.md)
