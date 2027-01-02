# Plan — a blind review by hand keeps its limits, ends when it is stopped, and says why it failed

## 1. The start and the end of the session

- [x] 1.1 Test AC-1: a `jq` that fails only for the flags starts no session (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [x] 1.2 `run` tests the exit code of `args` before it starts the session (`plugins/dev-pipeline/tools/plain-review.sh`)
- [x] 1.3 Test AC-2 and AC-3: TERM, HUP and INT to the script alone, for each ticket kind, and the MCP file is gone before the session (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [x] 1.4 Test AC-4: a cleanup of 4 seconds finishes at the time limit, and a session that ignores TERM is killed after about 10 seconds (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [x] 1.5 The traps on each path, and one stop function that removes the MCP file, sends TERM, waits and then sends KILL (`plugins/dev-pipeline/tools/plain-review.sh`)
- [x] 1.6 Test AC-2: a TERM after the session has started and before its process id is saved, for each ticket kind (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [x] 1.7 A signal at that moment is held until the id is saved, and the stop then runs (`plugins/dev-pipeline/tools/plain-review.sh`)

## 2. The reason of a session with no verdict

- [x] 2.1 Test AC-5: the line of `run` and of `reason` for each source of the text (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [x] 2.2 `plain-review.sh reason`, and its line on stderr of `run` (`plugins/dev-pipeline/tools/plain-review.sh`)
- [x] 2.3 Test AC-5: a run whose plain session crashes has the line in its log and not in the posted verdict (`plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [x] 2.4 `blind_collect` writes the line to the log (`plugins/dev-pipeline/skills/run/run.sh`)
- [x] 2.5 AC-7: both review skills say where the line goes (`plugins/dev-pipeline/skills/review/SKILL.md`, `plugins/review-toolkit/skills/review-lead/SKILL.md`)

## 3. The check of the agent files

- [x] 3.1 Test AC-6: an unreadable folder, then a changed path that needs no search (`plugins/review-toolkit/workflows/runtime-shim-selftest.mjs`)
- [x] 3.2 A `find` that fails ends the loop (`plugins/review-toolkit/skills/review-lead/SKILL.md`)
