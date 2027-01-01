# Task plan: a build session runs its test files at the same time

## 1. The test line of the build prompt

- [x] 1.1 Extend case cs8 for the prompt of an unattended build: one command for several files, the repo's own limit, the script for a one-file runner, the sentence on a refused call, which files to run (plugins/dev-pipeline/skills/run/run-audit-selftest.sh)
- [x] 1.2 Extend case cs9 for the prompt of a hand-off build: the same text without the script and the refused call (plugins/dev-pipeline/skills/run/run-audit-selftest.sh)
- [x] 1.3 Run the suite and see both cases fail
- [x] 1.4 Change the "Run each test file" line of `build_prompt` to the text of the record (plugins/dev-pipeline/skills/run/run.sh)

## 2. Checks

- [x] 2.1 Run the suite again, and the lint and trailer check
