# Task plan

## 1. The package

- [ ] 1.1 `package.json` and lockfile at the exact version, ignored `node_modules`, and the lint commands skip it (`package.json`, `package-lock.json`, `.gitignore`, `ci.yml`, `CLAUDE.md`, `.claude/second-shift.config.json`)

## 2. The sandbox around a run

- [ ] 2.1 A stand-in for the sandbox, and a fake session that says when it runs outside one (`fixture/fake-sandbox.sh`, `fixture/fake-claude.sh`)
- [ ] 2.2 Tests: each arm kind starts through the sandbox, also with `--lane-at`, and the record holds the version (`replay-selftest.sh`, `replay-arms-selftest.sh`, `replay-lead-selftest.sh`)
- [ ] 2.3 Tests with the real package: refused and served files, refused and allowed hosts, the local `gh` (`replay-sandbox-selftest.sh`)
- [ ] 2.4 The read, write and host rules of a run, and the start of each arm through the package (`replay.py`)
- [ ] 2.5 Tests: a missing package, another version, a sandbox that does not start, and one that lets a read or a host through (`replay-sandbox-selftest.sh`)
- [ ] 2.6 The check of the sandbox before the first session (`replay.py`)

## 3. Leftover processes

- [ ] 3.1 Tests: normal end, error, timeout, TERM and KILL of the kit, and a second kit on one output folder (`replay-sandbox-selftest.sh`)
- [ ] 3.2 The search by working folder, the end of what it finds, the signal handling and the lock (`replay.py`)

## 4. Outside reads

- [ ] 4.1 Tests: refused, returned, not clear, and allowed places (`replay-lead-selftest.sh`, `replay-selftest.sh`)
- [ ] 4.2 The scan reads the answer of each call, and the record holds three lists (`replay.py`)

## 5. Prompts and docs

- [ ] 5.1 Tests: the prompt of a lane, a review-lead and a `/code-review` run holds the lines, and one of an arm with no shell does not (the three suites)
- [ ] 5.2 The lines, in one file that both prompts read (`reach.md`, `lane-review.sh`, `replay.py`)
- [ ] 5.3 The README of the kit (`README.md`)

## 6. CI

- [ ] 6.1 The Linux job and the nightly macOS job install the package and require it (`ci.yml`, `nightly-guards.yml`)
