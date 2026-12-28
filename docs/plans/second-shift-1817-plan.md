# Task plan — #1817

## 1. The outside reason (AC-1, AC-2, AC-5)

- [ ] 1.1 Add hook cases: a path with brackets (quoted, escaped), `awk` and `sed` patterns, and each form of a real outside path (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh)
- [ ] 1.2 Read the command's absolute paths by shell word and quote, and drop a path whose first folder does not exist (plugins/dev-pipeline/tools/lane-permission-hook.sh)

## 2. The `rm` allow (AC-4)

- [ ] 2.1 Add hook cases: the allowed forms, each excluded place, an option, and the reason of a refusal (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh)
- [ ] 2.2 Allow a plain `rm` of files inside the worktree (plugins/dev-pipeline/tools/lane-permission-hook.sh)

## 3. The delete order in the build prompt (AC-3)

- [ ] 3.1 Check both forms of the build prompt for the order (plugins/dev-pipeline/skills/run/run-selftest.sh)
- [ ] 3.2 Add the order to the build prompt (plugins/dev-pipeline/skills/run/run.sh)
