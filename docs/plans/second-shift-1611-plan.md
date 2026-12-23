# Plan: stopping a run leaves no process of its session's group

## 1. The stop of a session

- [ ] 1.1 Add the suite with its own fake session: INT, TERM and HUP to a run, and the time limits of a build and of pass 1 (plugins/dev-pipeline/skills/run/run-stop-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4]
- [ ] 1.5 Send the signal of (x1) and (x1b) when the build session runs (plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [ ] 1.2 Start each session of `bounded()` as the leader of its own process group (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.3 Stop `$CHILD` with `group_stop` in `reap`, use `reap` for the time limit, and remove `CHILD_GROUP` (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.4 Give the blind subshells a trap, and stop them with one function in `reap` and `scratch_close` (plugins/dev-pipeline/skills/run/run.sh)

## 2. The texts and the tools around it

- [ ] 2.1 Correct the comments that the change makes wrong (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Say in step 3 that a session can outlive an uncatchable kill (plugins/dev-pipeline/skills/run/SKILL.md)
- [ ] 2.3 Add the trap to the replay kit and remove its `CHILD_GROUP` (plugins/review-toolkit/evals/review-replay-eval/lane-review.sh)
- [ ] 2.4 Add the measured row of the new suite (tools/selftest-suite-timings.tsv)
