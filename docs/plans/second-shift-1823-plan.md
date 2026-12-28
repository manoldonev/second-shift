# Task plan

## 1. Tests

- [x] 1.1 A fake build that takes the file path and the first line from the prompt, pushes, opens the PR and names checks (`run-selftest-lib.sh`)
- [x] 1.2 The named checks are red: `build-paused`, exit 1, one session, both sides in the detail line and in the closing comment (`run-pause-selftest.sh`)
- [x] 1.3 The named check is green: the run goes on to the review (`run-pause-selftest.sh`)
- [x] 1.4 One red check is not named: a new build gets the red log, and the old file does not count for it (`run-pause-selftest.sh`)
- [x] 1.5 The build prompt holds the rule on which side wins, and a hand-off tells the operator (`run-selftest.sh`, `run-pause-selftest.sh`)

## 2. Scheduler

- [x] 2.1 The checks pass records each red command, and `paused: check` passes the pause line and is read after the checks (`run.sh`)
- [x] 2.2 The detail of the stop, with the ways on (`run.sh`)
- [x] 2.3 The file is removed before each build (`run.sh`)

## 3. Build prompt

- [x] 3.1 The stop, for a run and for a hand-off (`run.sh`)
- [x] 3.2 The ticket wins over a `user-delegated` row that does not state its departure (`run.sh`)

## 4. Instruction text

- [x] 4.1 The Checks rule of the receipt and one sentence of the probe (`receipt.md`, `implementability-probe.md`)
- [x] 4.2 The third reason of `build-paused`, and the PR step of a hand-off build (`run/SKILL.md`, `build/SKILL.md`)
