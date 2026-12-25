# Task plan: a build may run `gh pr list`

## 1. Build allowlist

- [ ] 1.1 The build's allowlist grants `gh pr list` alone and with `--head`, `--state` and `--json`, and grants neither `gh pr checks` nor `gh pr merge` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::v1) [AC-1]
- [ ] 1.2 Add the `gh pr list` rule to `build_allowlist` (plugins/dev-pipeline/skills/run/run.sh)
