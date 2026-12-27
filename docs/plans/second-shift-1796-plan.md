# Task plan: a run ends when only a person's edits are left

## 1. The scheduler

- [ ] 1.1 Fake reviews with findings on a person's file, alone and beside another finding (`run-selftest-lib.sh`)
- [ ] 1.2 Cases: only a person's files open, another finding open too, a file directly in `.claude/`, the record in a `plansDir` under `.claude/`, a failing CI check, the hand-off prompt (`run-later-round-selftest.sh`)
- [ ] 1.3 Case: `--review-only` before and after the person's edit (`run-review-only-selftest.sh`)
- [ ] 1.4 Read the paths of the open findings, end with `manual-edit-open`, name the edits in the `--review-only` detail (`run.sh`)
- [ ] 1.5 The unattended build leaves such a finding for a person (`run.sh`)

## 2. The review

- [ ] 2.1 The new block reaches the review prompt, and a damaged copy is refused (`run-shared-text-selftest.sh`)
- [ ] 2.2 The shared text block `review-person-edit` (`review/SKILL.md`), printed in pass 2 (`run.sh`)

## 3. The texts

- [ ] 3.1 The exit table and the slug list (`run/SKILL.md`)
- [ ] 3.2 Intake records the edit as a person's step (`intake/interview.md`)
