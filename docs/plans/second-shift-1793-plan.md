# Task plan — a build runs the repo command that its work needs

## 1. Build prompt

- [x] 1.1 Cases (cs8) and (cs9): the rule with the worktree path stands in an unattended prompt, and not in a hand-off (`plugins/dev-pipeline/skills/run/run-audit-selftest.sh`)
- [x] 1.2 The rule before the first call, and the line on a denied command (`plugins/dev-pipeline/skills/run/run.sh`)

## 2. Denial of a command that is not granted

- [x] 2.1 Case (h4d) and a new case for a `gh` command (`plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh`)
- [x] 2.2 The denial names the script form, and a `git` or `gh` command gets the skip text (`plugins/dev-pipeline/tools/lane-permission-hook.sh`)
- [x] 2.3 Cases (h4g), (h4h), (h4i) and (h7h): a write to a `.claude/` file that sessions load, and a shell edit of a source file (`plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh`)
- [x] 2.4 The denial offers no script for these two, and the prompt names them (`plugins/dev-pipeline/tools/lane-permission-hook.sh`, `plugins/dev-pipeline/skills/run/run.sh`)
