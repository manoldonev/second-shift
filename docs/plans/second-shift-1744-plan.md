# Task plan: checks that pass or fail for the wrong reason, and servers that a suite leaves running

## 1. The two reviewer checks

- [ ] 1.1 A cut-off, an empty and a list config end each command-line check with exit 1, one line with the file, and no other finding (plugins/review-toolkit/scripts/check-model-tiers-selftest.sh, plugins/review-toolkit/scripts/check-reviewer-references-selftest.sh) [AC-2]
- [ ] 1.2 The hook of each check lets the commit through with the same configs, and its systemMessage has the file and the check (plugins/review-toolkit/scripts/check-model-tiers-selftest.sh, plugins/review-toolkit/scripts/check-reviewer-references-selftest.sh) [AC-6]
- [ ] 1.3 Stop both checks at a config that is not a JSON object (plugins/review-toolkit/scripts/check-model-tiers.sh, plugins/review-toolkit/scripts/check-reviewer-references.sh)
- [ ] 1.4 Describe it for consumers (docs/extension-points.md)

## 2. The review bench

- [ ] 2.1 The fake CLI writes a transcript, and a switch leaves it out; a first scoring and three rescores without a transcript (plugins/review-toolkit/evals/code-review-bench-eval/bench-arms-selftest.sh) [AC-3]
- [ ] 2.2 Add the status no-transcript, and keep a void while its transcript is gone (plugins/review-toolkit/evals/code-review-bench-eval/bench.py)
- [ ] 2.3 Describe the status (plugins/review-toolkit/evals/code-review-bench-eval/README.md)

## 3. The limits of a run

- [ ] 3.1 A run launched with all five limits gives none to its check, build session or review session (plugins/dev-pipeline/skills/run/run-detach-selftest.sh::wa1) [AC-4]
- [ ] 3.2 A detached run keeps its limits (plugins/dev-pipeline/skills/run/run-detach-selftest.sh::rc2)
- [ ] 3.3 The fake session records the five variables (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 3.4 Remove the five limits from the environment of each check, server and session (plugins/dev-pipeline/skills/run/run.sh)

## 4. The server suite

- [ ] 4.1 With only sv3 selected the server suite starts no server and leaves no process (plugins/dev-pipeline/skills/run/servers-cleanup-selftest.sh) [AC-5]
- [ ] 4.2 A TERM while the server of sv7 runs leaves no process (plugins/dev-pipeline/skills/run/servers-cleanup-selftest.sh) [AC-7]
- [ ] 4.3 An unselected case starts nothing, and an exit trap stops what is left (plugins/dev-pipeline/skills/run/run-servers-selftest.sh)
- [ ] 4.4 Time the suites and update their rows (tools/selftest-suite-timings.tsv)
