# Task plan

## 1. Posted review

- [ ] 1.1 Case: a posted review holds no dropped line and no line that continues one, the empty heading goes, the decided and old-leak lines stay, the report file is unchanged (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 1.2 Leave these lines out of the post (plugins/review-toolkit/scripts/post-pending-review.sh)
- [ ] 1.3 Say so in the text on posting (plugins/review-toolkit/skills/review-lead/SKILL.md)

## 2. Build prompt and pause message

- [ ] 2.1 Cases: the prompt of a later round and of a build by hand keep the open regions in the PR body, and a record with no such region gets no such text (plugins/dev-pipeline/skills/run/run-pause-selftest.sh)
- [ ] 2.2 The text in the pause-and-ask part, and the exception in the later prompt (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.3 Update the cases that quote the message of a paused build (plugins/dev-pipeline/skills/run/run-pause-selftest.sh)
- [ ] 2.4 Name the two forms of the bullet in that message (plugins/dev-pipeline/skills/run/run.sh)

## 3. Review texts

- [ ] 3.1 One line for the old leaks of one cause, in the lane review (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.2 The same in review-lead and its checklist (plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md)
- [ ] 3.3 The same-defect line, in both reviews (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md)
