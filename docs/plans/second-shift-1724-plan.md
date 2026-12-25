# Plan: a changed decision row names its reason or the operator's words

## 1. The rules

- [ ] 1.1 Rules suite: reasons, pointers, deletions, spacing, `--answers-only`, exit codes (plugins/dev-pipeline/tools/record-changes-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4]
- [ ] 1.2 The script that compares the record at its first commit with the record at the head (plugins/dev-pipeline/tools/record-changes.sh)

## 2. The scheduler

- [ ] 2.1 A pushed head with a row that gives no reason and an answer with no pointer is a record lint red, and the next build reads each finding uncut (plugins/dev-pipeline/skills/run/run-record-selftest.sh::hl8) [AC-1]
- [ ] 2.2 A launch stops on an operator answer with no pointer, and goes on with only a missing reason (plugins/dev-pipeline/skills/run/run-record-selftest.sh::hl9) [AC-5]
- [ ] 2.3 Give the present fixtures a reason or a pointer, and move the deleted row of b4 to b7 (plugins/dev-pipeline/skills/run/run-selftest-lib.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh, plugins/dev-pipeline/skills/run/run-block-selftest.sh)
- [ ] 2.4 Call the script after the head lint and before the claim (plugins/dev-pipeline/skills/run/run.sh)

## 3. The texts

- [ ] 3.1 The interactive pause text, the `build-paused` detail and the header (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.2 The steer step and the check before the handoff (plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 3.3 The `env-receipt-invalid` row of the exit table (plugins/dev-pipeline/skills/run/SKILL.md)
- [ ] 3.4 One sentence on the pointer that a build edit owes (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
