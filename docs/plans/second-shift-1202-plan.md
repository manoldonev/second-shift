# Task plan

## 1. The permission hook

- [ ] 1.1 Cases for `--mcp`: the listed reads under a manual, a plugin and a connector server name, the same servers' other tools, and silence without a worktree argument (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh) [AC-1]
- [ ] 1.2 The leading `--mcp <families>` option and its two lists (plugins/dev-pipeline/tools/lane-permission-hook.sh)

## 2. The record-blind session

- [ ] 2.1 Cases for `mcp-config` and for `run --jira-key`: the servers, the disabled ones, a changed `.mcp.json`, the file's mode, place and removal, a relative path, the plugins, a signal and the write deny (plugins/dev-pipeline/tools/plain-review-selftest.sh) [AC-10]
- [ ] 2.2 `mcp-config`, `mcp-settings`, the glob deny and the session's hook (plugins/dev-pipeline/tools/plain-review.sh)

## 3. The scheduler

- [ ] 3.1 The fake `claude` answers the launch check, and a helper asks a session's hook (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 3.2 Cases for the launch check and for the start of every session of a jira run and of a github run (plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh) [AC-3] [AC-4] [AC-5] [AC-6] [AC-7] [AC-16] [AC-17]
- [ ] 3.3 Move the cases that pin a server name (plugins/dev-pipeline/skills/run/run-joined-selftest.sh, plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-servers-selftest.sh)
- [ ] 3.4 The launch check, the hook, the config file and the settings of each session (plugins/dev-pipeline/skills/run/run.sh)

## 4. Text

- [ ] 4.1 The skills, the tracker READMEs, the config schema and the docs (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/run/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md, schema/second-shift.config.schema.json, docs/config-schema.md, docs/live-render.md)
