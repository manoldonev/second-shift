# Task plan: shakedown tests a merged pull request

The record exempts each acceptance criterion from a test, because only instruction text changes.

## 1. The preflight

- [ ] 1.1 Define a merged PR, limit the rule to shakedown, and read the state and the merge commit (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 1.2 Use the file on disk when a merged PR changed it (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 1.3 Pick the checkout that contains the merge commit first (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 1.4 Add the pass, the stop and the later commits to step 4, and adapt the served-code check and the stub question (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 1.5 Make the served-code check tell the tested commit apart from older code (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 1.6 Name the merged-PR exception in the consumer documentation (docs/extension-points.md)

## 2. The run and its report

- [ ] 2.1 Say what the tested commit replaces, and report it with the later commits in the chat and in the PR comment (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Add the origin for a defect that a later commit caused (plugins/review-toolkit/skills/shakedown/SKILL.md)
