# Task plan: the lane review applies the calibration-claim expiry

## 1. The rule in both lane review prompts

- [ ] 1.1 Fixture `(a)` finds the whole expiry rule as one line in the prompt of the review session (plugins/dev-pipeline/skills/run/run-selftest.sh) [AC-1]
- [ ] 1.2 Print the rule after the `review-context.md` line of the review prompt, from the `review-claim-expiry` block (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.3 Add the same `review-claim-expiry` block at the end of step 3 (plugins/dev-pipeline/skills/review/SKILL.md)
