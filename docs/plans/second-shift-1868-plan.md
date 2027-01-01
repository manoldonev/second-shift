# Task plan

## 1. The ticket text and who decides

- [x] 1.1 Tests: outsider, deciding, own-account and hidden comments, and bodies that imitate a heading (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [x] 1.2 `ticket-text` for GitHub and Jira (`plugins/dev-pipeline/tools/plain-review.sh`)
- [x] 1.3 Tests: the build prompt and the review prompt hold the shared block (`plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh`)
- [x] 1.4 The shared block in the review skill, `review-lead` and intake, printed by `run.sh` (`plugins/dev-pipeline/skills/review/SKILL.md`, `plugins/review-toolkit/skills/review-lead/SKILL.md`, `plugins/intake-toolkit/skills/intake/requirements.md`, `plugins/dev-pipeline/skills/run/run.sh`)

## 2. The blind sessions load nothing of the PR

- [x] 2.1 Tests: the rules of the base branch, the flags, the settings and the plugins (`plain-review-selftest.sh`, `run-joined-selftest.sh`, `run-mcp-access-selftest.sh`)
- [x] 2.2 The `rules` command, the flags, and the base's settings under Jira (`plain-review.sh`)
- [x] 2.3 `run.sh` passes the rules and the base to each blind session (`run.sh`)
- [x] 2.4 The three prompts (`plugins/dev-pipeline/skills/run/pass-1-review.md`, `plain-review.md`, `outsider-review.md`)

## 3. The copy and the diff

- [x] 3.1 Tests: hidden text, export rules, letter case, the left-out line (`plain-review-selftest.sh`, `plugins/dev-pipeline/tools/changed-lines-selftest.sh`, a `run*-selftest.sh` case for the review input)
- [x] 3.2 The copy from the files of the head, the base's attributes, the lists without letter case, the left-out line (`plain-review.sh`, `plugins/dev-pipeline/tools/changed-lines.sh`, `run.sh`)

## 4. The last review of another person's PR

- [x] 4.1 Tests: another author, an unreadable author or login, the operator's own PR (`plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`, `run-selftest-lib.sh`)
- [x] 4.2 Whose PR it is, and the flags, settings, servers and prompt of its last session (`run.sh`, `plain-review.sh`)

## 5. The review skills

- [x] 5.1 Test: the record filter on a plain path, a link, a plain link, backticks and a hostile name (`plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh`)
- [x] 5.2 The record filter, the quoting sentence, the hidden-text sentence and the quotes around placeholders (`review/SKILL.md`, `review-lead/SKILL.md`, `plugins/review-toolkit/skills/pr-preflight/SKILL.md`, `plugins/review-toolkit/skills/reviewer-baseline/SKILL.md`, `plugins/design-toolkit/skills/frame-compare/SKILL.md`)
- [x] 5.3 The sentence beside `gh pr checkout` (`review-lead/SKILL.md`, `pr-preflight/SKILL.md`)

## 6. Close

- [x] 6.1 Docs that describe these parts (`docs/`, `plugins/dev-pipeline/skills/run/SKILL.md`)
- [x] 6.2 The checks that cover the change, and the record rows that the build changed

## 7. After the first review

- [x] 7.1 Tests: the diff command of each reviewer prompt, and a tracked local settings file in a folder of another letter case (`plugins/review-toolkit/workflows/runtime-shim-selftest.mjs`, `plain-review-selftest.sh`)
- [x] 7.2 Quotes in the other review commands (`plugins/review-toolkit/workflows/code-review.mjs`, `plugins/review-toolkit/agents/`, `mutation-review`, `shakedown`, the lead-pass checklist)
- [x] 7.3 The lookup of the tracked local settings (`plain-review.sh`), and the checkout texts without the other plugin's name (`review-lead/SKILL.md`, `pr-preflight/SKILL.md`)

## 8. After the second review

- [x] 8.1 Tests: the base's servers when a PR changes `.mcp.json`, and the files of a plans folder that are no plan (`plain-review-selftest.sh`, `run-review-only-selftest.sh`, `run-mcp-access-selftest.sh`)
- [x] 8.2 The project file of the base branch, and the last line of the diff (`plain-review.sh`, `run.sh`)

## 9. After the third review

- [x] 9.1 Tests: a base branch that the PR's author wrote, an untracked `settings.json`, and the prompt of the dispatched design reviewer (`plain-review-selftest.sh`, `run-review-only-selftest.sh`)
- [x] 9.2 The repo's own base branch for the servers, plugins and rules, and the operator's own `settings.json` (`plain-review.sh`, `review/SKILL.md`)
- [x] 9.3 The dispatched reviewer reads the files of `.claude/second-shift/` from the base (`run.sh`)

## 10. After the fourth review

- [x] 10.1 Tests: a main checkout on an older commit of the PR or on a PR that names its own base and plans folder, and files with the name of a record or a plan (`plain-review-selftest.sh`, `run-review-only-selftest.sh`)
- [x] 10.2 The servers, the base branch and the plans folder from the repo's own base branch (`plain-review.sh`, `run.sh`, `review/SKILL.md`)
- [x] 10.3 No file counts as a record or a plan by its name alone (`plain-review.sh`)
- [x] 10.4 The replay kit gives its config to the blind sessions in an untracked file (`replay.py`, `lane-review.sh`)

## 11. After the fifth review

- [x] 11.1 Tests: a config that only the configured base has, and a clone that does not track the default branch (`plain-review-selftest.sh`, `run-verdict-selftest.sh`)
- [x] 11.2 The operator's own PR takes the base of the run, and any other PR says which branch counts (`plain-review.sh`, `run.sh`, `review/SKILL.md`, `review-lead/SKILL.md`)

## 12. After the sixth review

- [x] 12.1 Tests: a tag with the name of the base branch, and a base branch and a plans folder whose names hold shell code (`plain-review-selftest.sh`, `run-review-only-selftest.sh`, `run-pass1-selftest.sh`)
- [x] 12.2 A base on origin is read by its full ref, whatever tags the clone holds (`plain-review.sh`, `run.sh`, `lane-review.sh`, `review/SKILL.md`, `review-lead/SKILL.md`, the lead-pass checklist)
- [x] 12.3 The commands of the last review's prompt name commits and objects, and no branch or folder (`run.sh`)

## 13. After the seventh review

- [x] 13.1 The frame comparison takes a frame or an accepted difference only from a comment that counts (`plugins/design-toolkit/skills/frame-compare/SKILL.md`). Instruction text, so no test
