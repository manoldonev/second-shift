# Plan — a check red only in CI reaches the build and the review

## 1. Fake gh

- [ ] 1.1 The fake gh serves `bucket` and `link`, only the fields asked for, pending and cancelled checks, a failed read, a failed PR list and a job log; the fake build can turn CI green (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. The build gets a red CI check

- [ ] 2.1 A relaunch on a branch with an open PR puts each failing check's name, link, log excerpt and full log path in the first build prompt, a check without a log keeps its name and link, and a hand-off names a log in the state directory (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-1]
- [ ] 2.2 A needs-work round on a CI-red head with green local checks puts the failing check in the next build prompt (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-3]
- [ ] 2.3 Pending, cancelled and own-status checks never reach the build or hold an approve, and a failed read is logged and the run goes on (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-5]
- [ ] 2.4 One CI read gives the word and the failing checks, and the build prompt gets a section with them and their logs (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.5 On a gh that does not know `--allow-escape-sequences`, the build prompt still carries the log excerpt and the full log path (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-1]
- [ ] 2.6 The log download falls back to the call without the flag when gh does not know it (plugins/dev-pipeline/skills/run/run.sh)

## 3. The review sees the CI state

- [ ] 3.1 The review prompt lists the failing check with its link, and the pass 1 and plain prompts do not (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-2]
- [ ] 3.2 The scheduler reads CI just before the review session and puts the state in its prompt (plugins/dev-pipeline/skills/run/run.sh)

## 4. The outcome of a CI red

- [ ] 4.1 An approve on a CI-red head starts the next round with the check in its build prompt, and ends `rounds-spent` with the check's name when no round is left (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-4]
- [ ] 4.2 A build that pushes nothing on a CI-red head after a verdict of this launch ends `no-progress` with the check's name, and the first round of a launch still gets its review (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-6]
- [ ] 4.3 Case x6 expects a CI-red approve not to end approved (plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [ ] 4.4 The round loop holds an approve on a failing check, and the two stop messages name the check (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 4.5 The run skill's exit table states the two stops (plugins/dev-pipeline/skills/run/SKILL.md)
