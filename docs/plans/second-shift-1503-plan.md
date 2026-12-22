# Plan — the review blocks a pause-and-ask region that the build settles in any row or in the code

## 1. Where the answer goes

- [ ] 1.1 Test that a `build-paused` stop message sends the answer to the deferred row or to a new `user-answered` row that cites the region, sets the Kind cell to `intent` and asks for the row's `- D-n:` bullet (plugins/dev-pipeline/skills/run/run-pause-selftest.sh) [AC-9]
- [ ] 1.2 Say so in the stop message and in the pause text of the interactive build prompt (plugins/dev-pipeline/skills/run/run.sh)

## 2. The build prompt

- [ ] 2.1 Forbid the build to settle an unanswered region's question, with or without a row that cites it, and let a condition that did not occur pass (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Name each region that is still to decide in the `## Before you merge` rule (plugins/dev-pipeline/skills/run/run.sh)

## 3. The review rule

- [ ] 3.1 Key the rule on the region and cover added rows, edited rows and code, in both copies (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.2 Change the rule's short name in the round-3 rule and in both copies of the finding grammar (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
