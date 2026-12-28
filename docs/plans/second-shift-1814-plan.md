# Task plan

## 1. The package

- [x] 1.1 `package.json` and lockfile at the exact version, ignored `node_modules`, and the lint commands skip it (`package.json`, `package-lock.json`, `.gitignore`, `ci.yml`, `CLAUDE.md`, `.claude/second-shift.config.json`)

## 2. The sandbox around a run

- [x] 2.1 A stand-in for the sandbox, and a fake session that says when it runs outside one (`fixture/fake-sandbox.sh`, `fixture/fake-claude.sh`)
- [x] 2.2 Tests: each arm kind starts through the sandbox, also with `--lane-at`, and the record holds the version (`replay-selftest.sh`, `replay-arms-selftest.sh`, `replay-lead-selftest.sh`)
- [x] 2.3 Tests with the real package: refused and served files, refused and allowed hosts, the local `gh` (`replay-sandbox-selftest.sh`)
- [x] 2.4 The read, write and host rules of a run, and the start of each arm through the package (`replay.py`)
- [x] 2.5 Tests: a missing package, another version, a sandbox that does not start, and one that lets a read or a host through (`replay-sandbox-selftest.sh`)
- [x] 2.6 The check of the sandbox before the first session (`replay.py`)

## 3. Leftover processes

- [x] 3.1 Tests: normal end, error, timeout, TERM and KILL of the kit, and a second kit on one output folder (`replay-sandbox-selftest.sh`)
- [x] 3.2 The search by working folder, the end of what it finds, the signal handling and the lock (`replay.py`)

## 4. Outside reads

- [x] 4.1 Tests: refused, returned, not clear, and allowed places (`replay-lead-selftest.sh`, `replay-selftest.sh`)
- [x] 4.2 The scan reads the answer of each call, and the record holds three lists (`replay.py`)

## 5. Prompts and docs

- [x] 5.1 Tests: the prompt of a lane, a review-lead and a `/code-review` run holds the lines, and one of an arm with no shell does not (the three suites)
- [x] 5.2 The lines, in one file that both prompts read (`reach.md`, `lane-review.sh`, `replay.py`)
- [x] 5.3 The README of the kit (`README.md`)

## 6. CI

- [x] 6.1 The Linux job and the nightly macOS job install the package and require it (`ci.yml`, `nightly-guards.yml`)

## 7. Review round 1

- [x] 7.1 Tests: refusal words in returned content, a command's own text, plain `http://` and `wget` refusals (`replay-selftest.sh`)
- [x] 7.2 The scan judges each path by the error lines that name it (`replay.py`, `README.md`)
- [x] 7.3 Tests: a cut transcript folder, a path that is too long, and TERM while the kit waits after an error (`replay-sandbox-selftest.sh`, `fixture/fake-claude.sh`)
- [x] 7.4 The rules for a cut transcript folder, the length check, and the wait that a signal ends (`replay.py`, `README.md`)

## 8. Review round 2

- [x] 8.1 Tests: the login host, hidden errors with one source, commands that only name `curl`, and globs over allowed and refused places (`replay-sandbox-selftest.sh`, `replay-selftest.sh`)
- [x] 8.2 The login host, the search for network calls by program, the search for another source, and the outcome of a glob (`replay.py`, `README.md`)
- [x] 8.3 The case of TERM while the kit waits does not depend on which run starts first (`replay-sandbox-selftest.sh`)

## 9. Review round 3

- [x] 9.1 Tests: a sandbox that lists a refused folder, a test that fails at a later run, a package that goes away, the keychain folder, sessions without web tools, and a stored record with violations (the four suites, `fixture/`)
- [x] 9.2 The test of the sandbox before each run (`replay.py`)
- [x] 9.3 The scan of the transcripts, its lists, and the tests and fixture switches that only it used are removed (`replay.py`, the suites, `fixture/fake-claude.sh`)
- [x] 9.4 No session has web search or web fetch (`claude-shim.sh`)
- [x] 9.5 The README of the kit (`README.md`)
