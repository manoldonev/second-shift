# Task plan — the shakedown guard keeps the yes to `Start?`

## 1. The guard

- [ ] 1.1 Run every registered `PreToolUse` command on each call. After a yes, expect the stored `yes` and an allowed change (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-1]
- [ ] 1.2 After a second launch, in the same process and in a resumed one, expect a deny, then an allowed change after a new yes (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-4]
- [ ] 1.3 Remove the `new-run` hook, and put `CLAUDE_PID` in the state file's name (plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)

## 2. Docs

- [ ] 2.1 Name the two cases where an old yes still counts (docs/privacy.md)
