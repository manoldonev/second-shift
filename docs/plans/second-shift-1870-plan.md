# Task plan

## 1. Whose PR it is

- [x] 1.1 Tests: the operator alone, another pusher, a bot, a fork, another author, unreadable and empty answers, wrong arguments (`plugins/dev-pipeline/tools/pr-own-selftest.sh`)
- [x] 1.2 The script that reads the PR, the login and the branch's activity list (`plugins/dev-pipeline/tools/pr-own.sh`)
- [x] 1.3 Tests: `--review-only` on the operator's own PR, with a push of another account and without one (`plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`)
- [x] 1.4 `--review-only` picks its mode with the script, and its prompts say `wrote or changed` (`plugins/dev-pipeline/skills/run/run.sh`)

## 2. The ticket text of the launch

- [x] 2.1 The fake `gh` answers the ticket query and the read of the comments alone (`plugins/dev-pipeline/skills/run/run-selftest-lib.sh`)
- [x] 2.2 Tests: an edit of the author, an edit of another account, failed reads, `--resume`, `--handoff`, a first read that fails, and an author who decides (`plugins/dev-pipeline/skills/run/run-ticket-text-selftest.sh`, `tools/slow-suites.txt`)
- [x] 2.3 The read before the claim, the read before each session, and the text in the prompts and the ticket block (`plugins/dev-pipeline/skills/run/run.sh`)
- [x] 2.4 The ticket amendment of a handoff build (`plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/skills/build/SKILL.md`)

## 3. The review skills. Instruction text, so no test

- [x] 3.1 Whose PR it is, the file list and the checkout by the commit, a PR that moves, one ticket read, the instruction files (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [x] 3.2 Whose PR it is, and the instruction files (`plugins/review-toolkit/skills/review-lead/SKILL.md`)
- [x] 3.3 A claim in a changed instruction file is no proof (`plugins/review-toolkit/agents/scope-completeness-reviewer.md`)
- [x] 3.4 A live hole stays out of the PR comment (`plugins/review-toolkit/skills/shakedown/SKILL.md`)

## 4. Close

- [x] 4.1 The manual of the run (`plugins/dev-pipeline/skills/run/SKILL.md`). No page of `docs/` describes these parts
- [x] 4.2 The checks that cover the change

## 5. The first review

- [x] 5.1 Tests: an edit while the blind sessions run, and before a second outsider session (`plugins/dev-pipeline/skills/run/run-ticket-text-selftest.sh`)
- [x] 5.2 The read just before those sessions (`plugins/dev-pipeline/skills/run/run.sh`)
- [x] 5.3 Tests: a push of another account after the launch of `--review-only`, and the answer for a given commit (`plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`, `plugins/dev-pipeline/tools/pr-own-selftest.sh`)
- [x] 5.4 Whose PR it is, asked for each head that is taken (`plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/tools/pr-own.sh`, `plugins/review-toolkit/skills/review-lead/SKILL.md`)
- [x] 5.5 A second amendment in one handoff build keeps the first (`plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/skills/build/SKILL.md`)
- [x] 5.6 A cut file list, and the checkout of the operator's own PR by the judged commit (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [x] 5.7 The changed record rows: D-4, D-6, D-8, D-10, D-11 and D-22 (`docs/plans/second-shift-1870-decisions.md`)

## 6. The second review. Instruction text, so no test

- [x] 6.1 The operator's own PR when another worktree holds its branch, and no frame result from another commit (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [x] 6.2 The changed record rows: D-11 and D-12 (`docs/plans/second-shift-1870-decisions.md`)
