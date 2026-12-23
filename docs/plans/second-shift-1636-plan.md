# Task plan: a shakedown with no yes ends without a question

## 1. The guard

- [ ] 1.1 The end command turns the hooks off after a new shakedown, after a stop and after a dialog that closed by itself (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-1] [AC-5]
- [ ] 1.2 A change beside the end command is blocked and ends nothing, and the block message names section 7 (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-2] [AC-5]
- [ ] 1.3 After a yes the end command is blocked, also after a new shakedown and under another process id, until the operator confirms the end (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-3] [AC-5]
- [ ] 1.4 After a run that the end command ended, a new shakedown and a new `Start?` need their own yes (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-4] [AC-5]
- [ ] 1.5 Read the end command, keep the yes of the session in a second file, and change the block message (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)

## 2. The texts

- [ ] 2.1 Section 7 holds the rule, and sections 1, 2 and 4 point to it (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 State when the hooks go off (docs/privacy.md, .claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
