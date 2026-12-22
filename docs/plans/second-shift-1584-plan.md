# Task plan — checks state only what they read

## 1. The config grill

- [ ] 1.1 Test that `yarn run` and `bun run` calls, calls with an option, an unsplit command and a lane with its own `cwd` give a note and no finding, and that a plain missing script still gives the finding (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-1]
- [ ] 1.2 Test the root check on every part of a chain, the ids and texts of its findings, and the note that quotes the unread parts (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-2]
- [ ] 1.3 Run the root check on each part, and give the notes and their reasons (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 2. The claim suite under bash 3.2

- [ ] 2.1 Test that the claim suite runs its last case alone under `/bin/bash` (plugins/dev-pipeline/skills/run/run-cases-selftest.sh) [AC-3]
- [ ] 2.2 Guard the empty array in `granted()` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh)

## 3. The review

- [ ] 3.1 Test that two edited test files, one with glob characters in its path, each list their own removed lines (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-6]
- [ ] 3.2 Read each file name as a literal pathspec (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.3 Recognize a handoff PR by the missing run block, and say what was read (plugins/dev-pipeline/skills/review/SKILL.md)

## 4. The lane sweep under bash 3.2

- [ ] 4.1 Test the configured command on a fixture tree, a stub `bash` on the PATH, the changed slow suites, a nested runner and the errors (tools/run-selftests-selftest.sh) [AC-7]
- [ ] 4.2 Read `SELFTEST_BASH` and `SELFTEST_CHANGED_FROM` in the runner (tools/run-selftests.sh)
- [ ] 4.3 Set both variables in this repo's test command (.claude/second-shift.config.json)
- [ ] 4.4 Describe the variables, the lane's caller row and the limit (docs/testing.md)
