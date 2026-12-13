# Plan — the build is granted only the bot-wrapper reply

## 1. Tests

- [ ] 1.1 In the bot case `(v1)`, check that the build's `--allowedTools` grants `<wrapper> pr comment 12 --body-file f.md` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-1]
- [ ] 1.2 In the bot case `(v1)`, check that the build's `--allowedTools` grants none of `<wrapper> api -X DELETE x`, `<wrapper> pr merge 12` and `<wrapper> issue edit 3 --add-label x` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-2]
- [ ] 1.3 Check that the build's `--disallowedTools` value holds the literal `gh` edit-last and delete-last rules in the bot-off case `(t2)`, and those plus the wrapper's in `(v1)` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-3]

## 2. Scheduler

- [ ] 2.1 Replace `Bash($GH *)` with `Bash($GH pr comment * --body-file *)` in `build_allowlist` (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Append the `gh pr comment` edit-last and delete-last deny rules to `$DISALLOWED`, and the `$GH` pair when `$GH` is not `gh` (plugins/dev-pipeline/skills/run/run.sh)
