# Plan — a total cap, CI mode and literal paths for the fails-without-the-change leg

## 1. The total cap

- [ ] 1.1 Past the cap no further call starts: the second of two tagged files on the record commit's tree, a pending test and a selected case at the head. Each is red with the cap named, the next build reads it, and the worktree is back on its branch (plugins/dev-pipeline/skills/run/run-judge-selftest.sh) [AC-2]
- [ ] 1.2 One deadline for both legs, started at the first call and read before each call (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.3 Name the cap in the build prompt, the header of the scheduler, the schema and the guide (plugins/dev-pipeline/skills/run/run.sh, schema/second-shift.config.schema.json, docs/config-schema.md)

## 2. CI mode

- [ ] 2.1 A tagged test writes a snapshot that the change adds, unless CI is set: the run ends approved, both legs see CI=1 with CI unset and with CI=false exported, the configured check does not, and the report prints the PR's CI status (plugins/dev-pipeline/skills/run/run-judge-selftest.sh) [AC-3]
- [ ] 2.2 Run every call of the leg with CI=1 (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.3 Document the value, its override and the snapshots of testSupport (docs/config-schema.md, schema/second-shift.config.schema.json)

## 3. Literal paths

- [ ] 3.1 A tagged path and a testSupport path with glob characters, one that starts with pathspec magic and one with a space each bring only the named file (plugins/dev-pipeline/skills/run/run-judge-selftest.sh) [AC-4]
- [ ] 3.2 Read the paths literally in the one checkout that takes them (plugins/dev-pipeline/skills/run/run.sh)

## 4. The poll

- [ ] 4.1 A run whose sessions end at once sleeps 0.2 and never 1, and a session past its bound is stopped only after the bound's worth of waits (plugins/dev-pipeline/skills/run/run-judge-selftest.sh) [AC-6]
- [ ] 4.2 Poll every 0.2 s for the first 5 s, then once a second (plugins/dev-pipeline/skills/run/run.sh)
