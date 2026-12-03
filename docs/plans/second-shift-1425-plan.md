# Task plan: shakedown shows a plain-language test plan and waits for approval

## 1. Hook

- [ ] 1.1 Test that a change is blocked until the operator answers yes to Start?, and that the same call passes after the yes (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-1]
- [ ] 1.2 Test that a wipe command, and a command that runs a script whose content wipes data, are blocked after the yes too (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-3]
- [ ] 1.3 Write the hook script (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)
- [ ] 1.4 Register the hook in the skill's frontmatter (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 2. Skill

- [ ] 2.1 Replace the scenario list with the plain-language plan and the Start? dialog (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Add the rules that block a wipe, and align the permission, cleanup and stub rules with them (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 3. Docs

- [ ] 3.1 Say what the hooks block and what they do not catch (docs/privacy.md)
- [ ] 3.2 Correct the cleanup verb and the upstream permission (docs/extension-points.md)
- [ ] 3.3 List the new hook (.claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
