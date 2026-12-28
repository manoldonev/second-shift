# Plan: a run stops on a part left for later

## 1. Scheduler stop

- [x] 1.1 Add the cases: a stop on `paused: partial` with no open region, and the same stop with no part named (`run-pause-selftest.sh`, `run-selftest-lib.sh`)
- [x] 1.2 Give `pause_detail` the second first line, with the parts and the way on (`run.sh`)
- [x] 1.3 Tell every build to check for a part left for later before its first edit, unattended and in a hand-off (`run.sh`)
- [x] 1.4 Check that a hand-off prompt also stops on a part that the operator leaves for later during the build (`run-pause-selftest.sh`)
- [x] 1.5 Apply the stop to such a steer (`run.sh`, `plugins/dev-pipeline/skills/build/SKILL.md`)
- [x] 1.6 Say how to take out a part that a comment asks for (`run.sh`)

## 2. Run skill

- [x] 2.1 Describe the second reason of `build-paused` (`plugins/dev-pipeline/skills/run/SKILL.md`)

## 3. Intake

- [x] 3.1 Add the Split trigger (`plugins/intake-toolkit/skills/intake/SKILL.md`)
- [x] 3.2 Hold the trigger for every ticket type, define "not split", and state what an unattended intake does (`split.md`)
- [x] 3.3 State that a receipt covers its whole ticket (`receipt.md`)
- [x] 3.4 Never merge parts that are built at different times, and give a deferred part its own ticket (`split.md`)
