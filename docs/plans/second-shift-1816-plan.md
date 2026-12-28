# Task plan

## 1. Deny the whole Claude directory to blind sessions

- [ ] 1.1 Change the three present tests to expect the whole directory, and add a `projects/` link to a place outside (plugins/dev-pipeline/tools/plain-review-selftest.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh, plugins/dev-pipeline/skills/run/run-pass1-selftest.sh)
- [ ] 1.2 Print a deny rule for each Claude directory that has a `projects/` folder, and for a linked `projects/` outside it (plugins/dev-pipeline/tools/plain-review.sh)

## 2. Blind prompts

- [ ] 2.1 Say what to do with a result that was cut (plugins/dev-pipeline/skills/run/pass-1-review.md, plugins/dev-pipeline/skills/run/plain-review.md)

## 3. Replay kit

- [ ] 3.1 Give the fixture record a design frame row, and check that the review session starts and that its prompt ends with the kit's lines (plugins/review-toolkit/evals/review-replay-eval/fixture/record.md, plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh)
- [ ] 3.2 Check that the review prompt of a real run keeps the render rule and gets no lines after the scheduler input (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [ ] 3.3 Read `FRAMES_CELL_RULE` out of `run.sh` (plugins/review-toolkit/evals/review-replay-eval/replay.py)
- [ ] 3.4 Add the kit's lines at the end of the review prompt, and name them in the README (plugins/review-toolkit/evals/review-replay-eval/lane-review.sh, plugins/review-toolkit/evals/review-replay-eval/README.md)

## 4. Staging the workflow script

- [ ] 4.1 Stage the script with `cat` and written-out paths (plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/intake-toolkit/skills/intake/explore.md)
