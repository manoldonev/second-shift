# Plan — the review gives each pull request a risk level

## 1. The script that writes the level

- [ ] 1.1 Test the status fields, the label, a label that a person set, and each exit code (plugins/dev-pipeline/tools/post-risk-level-selftest.sh) [AC-1] [AC-4]
- [ ] 1.2 Write the script (plugins/dev-pipeline/tools/post-risk-level.sh)

## 2. The lane

- [ ] 2.1 Give the fake gh the labels of a pull request and of the repo, and the fake review a risk line (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 2.2 Test that the draft's risk line reaches the status of the reviewed head and the label (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::rk1) [AC-6] [AC-7]
- [ ] 2.3 Test that a second review posts its own level on the new head and keeps the higher label (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::rk2) [AC-4] [AC-5]
- [ ] 2.4 Test that a missing or doubled risk line and an unreadable label list write nothing and leave the verdict alone (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh)
- [ ] 2.5 Test that the CI read leaves the risk status out (plugins/dev-pipeline/skills/run/run-ci-selftest.sh)
- [ ] 2.6 Read the line from the draft, call the script, drop the status from the CI read (plugins/dev-pipeline/skills/run/run.sh)

## 3. What the reviewer is told

- [ ] 3.1 Test that the risk block reaches the review prompt (plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh)
- [ ] 3.2 Test that the risk line is not in the Notes word count (plugins/dev-pipeline/tools/verdict-check-selftest.sh)
- [ ] 3.3 Add the risk block and the manual review's call (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.4 Leave the risk line out of the word count (plugins/dev-pipeline/tools/verdict-check.sh)

## 4. Docs

- [ ] 4.1 Name the status and the labels where the review status is described (docs/team-rollout.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md, plugins/dev-pipeline/skills/run/SKILL.md)
