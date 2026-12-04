# Task plan: shakedown compares changed files, and applies a temporary edit

## 1. Stale build and stale server

- [ ] 1.1 Compare only the files that the build reads and that differ from the code HEAD had then, deletions included (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 1.2 Use that comparison in the stale-build row, the stale-server row and the in-process boot (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 2. Temporary edits

- [ ] 2.1 Show the exact edit with the test plan, apply it after the yes, and undo it before a later question and at the end (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Name the session's edits and a sibling app's uncommitted edits in the report (plugins/review-toolkit/skills/shakedown/SKILL.md)
