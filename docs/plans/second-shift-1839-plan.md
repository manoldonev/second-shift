# One command reviews any pull request

## 1. The stricter test for a lane PR

- [ ] 1.1 Add a case that runs the skill's own filter: a body with a record and no `Record baseline:` line gives no record path, and a full lane body gives the ticket, the baseline and the record (`plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh`)
- [ ] 1.2 Make the filter print the record's path only when the body also has the `Record baseline:` line (`plugins/dev-pipeline/skills/review/SKILL.md`)

## 2. The hand-over

- [ ] 2.1 Replace the refusal in step 1 with the hand-over: the one line, the checkout by branch, the two checks, the load of `review-lead` with the PR's base, and what no longer applies (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [ ] 2.2 Change the description, no longer than before, and the opening of the skill (`plugins/dev-pipeline/skills/review/SKILL.md`)

## 3. Docs

- [ ] 3.1 Say that the command takes any PR, and where each review comes from (`README.md`, `docs/onboarding.md`, `docs/inventory.md`, `plugins/dev-pipeline/.claude-plugin/plugin.json`)
- [ ] 3.2 Say that only a lane PR gets the `second-shift/review` status (`docs/team-rollout.md`)
