# Task plan

## 1. The ticket text and who decides

- [ ] 1.1 Tests: outsider, deciding, own-account and hidden comments, and bodies that imitate a heading (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [ ] 1.2 `ticket-text` for GitHub and Jira (`plugins/dev-pipeline/tools/plain-review.sh`)
- [ ] 1.3 Tests: the build prompt and the review prompt hold the shared block (`plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh`)
- [ ] 1.4 The shared block in the review skill, `review-lead` and intake, printed by `run.sh` (`plugins/dev-pipeline/skills/review/SKILL.md`, `plugins/review-toolkit/skills/review-lead/SKILL.md`, `plugins/intake-toolkit/skills/intake/requirements.md`, `plugins/dev-pipeline/skills/run/run.sh`)

## 2. The blind sessions load nothing of the PR

- [ ] 2.1 Tests: the rules of the base branch, the flags, the settings and the plugins (`plain-review-selftest.sh`, `run-joined-selftest.sh`, `run-mcp-access-selftest.sh`)
- [ ] 2.2 The `rules` command, the flags, and the base's settings under Jira (`plain-review.sh`)
- [ ] 2.3 `run.sh` passes the rules and the base to each blind session (`run.sh`)
- [ ] 2.4 The three prompts (`plugins/dev-pipeline/skills/run/pass-1-review.md`, `plain-review.md`, `outsider-review.md`)

## 3. The copy and the diff

- [ ] 3.1 Tests: hidden text, export rules, letter case, the left-out line (`plain-review-selftest.sh`, `plugins/dev-pipeline/tools/changed-lines-selftest.sh`, a `run*-selftest.sh` case for the review input)
- [ ] 3.2 The copy from the files of the head, the base's attributes, the lists without letter case, the left-out line (`plain-review.sh`, `plugins/dev-pipeline/tools/changed-lines.sh`, `run.sh`)

## 4. The last review of another person's PR

- [ ] 4.1 Tests: another author, an unreadable author or login, the operator's own PR (`plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`, `run-selftest-lib.sh`)
- [ ] 4.2 Whose PR it is, and the flags, settings, servers and prompt of its last session (`run.sh`, `plain-review.sh`)

## 5. The review skills

- [ ] 5.1 Test: the record filter on a plain path, a link, a plain link, backticks and a hostile name (`plugins/dev-pipeline/tools/herdr-adapter-selftest.sh`)
- [ ] 5.2 The record filter, the quoting sentence, the hidden-text sentence and the quotes around placeholders (`review/SKILL.md`, `review-lead/SKILL.md`, `plugins/review-toolkit/skills/pr-preflight/SKILL.md`, `plugins/review-toolkit/skills/reviewer-baseline/SKILL.md`, `plugins/design-toolkit/skills/frame-compare/SKILL.md`)
- [ ] 5.3 The sentence beside `gh pr checkout` (`review-lead/SKILL.md`, `pr-preflight/SKILL.md`)

## 6. Close

- [ ] 6.1 Docs that describe these parts (`docs/`, `plugins/dev-pipeline/skills/run/SKILL.md`)
- [ ] 6.2 The checks that cover the change, and the record rows that the build changed
