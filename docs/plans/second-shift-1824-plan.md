# Plan: a run stops on a part left for later

## 1. Scheduler stop

- [x] 1.1 Add the cases: a stop on `paused: partial` with no open region, and the same stop with no part named (`run-pause-selftest.sh`, `run-selftest-lib.sh`)
- [x] 1.2 Give `pause_detail` the second first line, with the parts and the way on (`run.sh`)
- [x] 1.3 Tell every build to check for a part left for later before its first edit, unattended and in a hand-off (`run.sh`)

## 2. Run skill

- [x] 2.1 Describe the second reason of `build-paused` (`plugins/dev-pipeline/skills/run/SKILL.md`)

## 3. Intake

- [x] 3.1 Add the Split trigger (`plugins/intake-toolkit/skills/intake/SKILL.md`)
- [x] 3.2 Hold the trigger for every ticket type, define "not split", and state what an unattended intake does (`split.md`)
- [x] 3.3 State that a receipt covers its whole ticket (`receipt.md`)
