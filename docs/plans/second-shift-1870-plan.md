# Task plan

## 1. Whose PR it is

- [ ] 1.1 Tests: the operator alone, another pusher, a bot, a fork, another author, unreadable and empty answers, wrong arguments (`plugins/dev-pipeline/tools/pr-own-selftest.sh`)
- [ ] 1.2 The script that reads the PR, the login and the branch's activity list (`plugins/dev-pipeline/tools/pr-own.sh`)
- [ ] 1.3 Tests: `--review-only` on the operator's own PR, with a push of another account and without one (`plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`, `run-selftest-lib.sh`)
- [ ] 1.4 `--review-only` picks its mode with the script, and its prompts say `wrote or changed` (`plugins/dev-pipeline/skills/run/run.sh`)

## 2. The ticket text of the launch

- [ ] 2.1 The fake `gh` answers the ticket query and the read of the comments alone (`plugins/dev-pipeline/skills/run/run-selftest-lib.sh`)
- [ ] 2.2 Tests: an edit of the author, an edit of another account, failed reads, `--resume`, `--handoff`, a first read that fails, and an author who decides (`plugins/dev-pipeline/skills/run/run-ticket-text-selftest.sh`)
- [ ] 2.3 The read before the claim, the read before each session, and the text in the prompts and the ticket block (`plugins/dev-pipeline/skills/run/run.sh`)
- [ ] 2.4 The ticket amendment of a handoff build (`plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/skills/build/SKILL.md`)

## 3. The review skills. Instruction text, so no test

- [ ] 3.1 Whose PR it is, the file list and the checkout by the commit, a PR that moves, one ticket read, the instruction files (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [ ] 3.2 Whose PR it is, and the instruction files (`plugins/review-toolkit/skills/review-lead/SKILL.md`)
- [ ] 3.3 A claim in a changed instruction file is no proof (`plugins/review-toolkit/agents/scope-completeness-reviewer.md`)
- [ ] 3.4 A live hole stays out of the PR comment (`plugins/review-toolkit/skills/shakedown/SKILL.md`)

## 4. Close

- [ ] 4.1 Docs that describe these parts (`plugins/dev-pipeline/skills/run/SKILL.md`, `docs/`)
- [ ] 4.2 The checks that cover the change, and the record rows that the build changed
