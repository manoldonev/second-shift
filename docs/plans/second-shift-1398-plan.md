# Plan — the build sizes its own mechanism choices, and a review Fix line offers "accept the gap"

Every acceptance criterion is exempt from a test (the record's `## Test intent`, D-15, D-24). The
lockstep check keeps the three `verdict-style` copies and the two `review-later-round` copies equal.

## 1. Build prompt

- [ ] 1.1 State the size rule, the closed unit list, the options bullet form and the Decision-cell prefix in the unconditional record rules of `build_prompt` (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.2 Let the lane fix round answer a mechanism-only finding with a `build: reply` and a `## Before you merge` line (plugins/dev-pipeline/skills/run/run.sh)

## 2. Handoff build

- [ ] 2.1 Record a delegating steer as `user-delegated` in step 3, and a picking steer as `user-answered` (plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 2.2 Carry the same gap path into the step 5 fix round, then a fresh review (plugins/dev-pipeline/skills/build/SKILL.md)

## 3. Review

- [ ] 3.1 Change the `Fix:` line rule in the three `verdict-style` copies (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 3.2 Say who "the requester" is on a foreign PR, outside the block (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 3.3 Accept a gap reply as a valid rebuttal in both `review-later-round` copies (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.4 Give the blind review the same outcome-or-gap rule (plugins/dev-pipeline/skills/run/plain-review.md)
