# Plan — the review reads installed library source and sibling checkouts

## 1. Test

- [ ] 1.1 Scenario case: the review prompt the fake session recorded carries the dependency-read rule, its not-read line and no LOCKSTEP marker (plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh) [AC-1]

## 2. The rule

- [ ] 2.1 Add the `review-dependency-read` LOCKSTEP block to the lane review prompt (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Add the same block to the manual review, step 4 (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.3 Add the same block to review-lead's lead pass, under Grounding (plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md)
- [ ] 2.4 Run the lockstep check over the three copies (scripts/check-lockstep-pairs.sh)
