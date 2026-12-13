# Plan — round-3 demotion of fix-line findings in markdown files

## 1. Review prompt

- [ ] 1.1 Case lr1 asserts that the round-3 review prompt carries the demotion block with its round number, and that the round-1 and round-2 prompts do not; case lr5 asserts that a round-2 review on the launch's third attempt does not carry it (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-2]
- [ ] 1.2 Case lr1 asserts that the round-3 block gives the marked note form with round 3 written in; the review session's behavior under the block is the operator's pre-merge replay of the four round-3 reviews of the motivating PR (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-1] [AC-3] [AC-4]
- [ ] 1.3 Emit the demotion block in review_prompt, inside the PRIOR_SHA branch after the review-later-round text, only when ROUND is 3 or more (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.4 Add the round-3 demotion clause to the later-review sentence (plugins/dev-pipeline/skills/run/SKILL.md)

## 2. Verdict check

- [ ] 2.1 Case (l2) adds a marked later-round note to an approve's Notes, and the approve still passes (plugins/dev-pipeline/tools/verdict-check-selftest.sh) [AC-6]
