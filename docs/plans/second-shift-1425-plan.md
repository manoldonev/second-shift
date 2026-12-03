# Task plan: shakedown shows a test plan and waits for approval

## 1. The hook

- [ ] 1.1 Test that a change is blocked until the recorded yes and runs after it (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-1]
- [ ] 1.2 Test that each form of the fixed list is blocked after the yes, in a command, in a script file and in a browser script (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-3]
- [ ] 1.3 Write the hook script (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)
- [ ] 1.4 Register the hooks in the skill's frontmatter (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 2. The skill text

- [ ] 2.1 Replace the scenario list with the plain-language plan and the Start? dialog (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Add the rules that block a wipe, and change the permission and cleanup rules that they touch (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 3. The docs

- [ ] 3.1 Say what the hooks block and what they do not catch (docs/privacy.md)
- [ ] 3.2 Correct the cleanup action and the upstream permission (docs/extension-points.md)
- [ ] 3.3 List the hooks of the skill (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)
