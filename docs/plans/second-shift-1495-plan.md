# Plan — shakedown reports what a run left unchecked

All four ACs are exempt in the record's test intent, so no task carries a test tag.

## 1. Scenario list (section 3)

- [ ] 1.1 Add the PR discussion as source item 5, with text attachments read as data and binaries skipped (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 1.2 Add the runtime-criteria check after the row-count paragraph (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 1.3 Point the "Cover each of these" line at "Not covered" in section 7 (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 1.4 Append the frontend-gate against backend-check rule to Roles (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 1.5 Append the Escape and focus expected results to UI changes (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 2. Run (section 5)

- [ ] 2.1 Append the in-browser fake response to "A fake service" (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Append the plain-words migration line to the throwaway database paragraph (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.3 Add the bullet for a navigation to another host (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.4 Add the bullets for anything unusual and for reproduce-once (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 3. Report (section 7)

- [ ] 3.1 Add the origin of each finding and where each origin goes (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 3.2 Add "Not covered" to the chat report and to the comment template (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 4. Checks

- [ ] 4.1 Confirm the net growth is at most 15 lines, and that section 1, the guard and its selftest are unchanged (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 4.2 Run shellcheck and the selftest sweep (tools/run-selftests.sh)
