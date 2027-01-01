# Plan — blind reviews get only the built-in tools that they need

## 1. The blind sessions

- [x] 1.1 Test the value after `--tools` and after `--allowedTools` in pass 1, the plain review and the outsider session of a run (plugins/dev-pipeline/skills/run/run-pass1-selftest.sh, run-joined-selftest.sh, run-outsider-selftest.sh)
- [x] 1.2 Test the list with `ToolSearch` under Jira, in a run and with `--jira-key` (plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh, plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.3 Test the list of `plain-review.sh run` with a ticket file (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.4 Print `--tools` in `args()` (plugins/dev-pipeline/tools/plain-review.sh)

## 2. The build and the lead review

- [x] 2.1 Test the nine denied names and the absent `--tools` in both sessions (plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [x] 2.2 Add the nine names to `DISALLOWED` (plugins/dev-pipeline/skills/run/run.sh)
