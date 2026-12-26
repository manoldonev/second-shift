# Task plan: a design frame can be any committed file

## 1. The lint

- [ ] 1.1 Receipts with committed frames and older receipts lint clean, and v8 still refuses a malformed saved-file line and the two lines under figma (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-1] [AC-5]
- [ ] 1.2 Gate the line rules with a v8 row in the version table, and drop the source-line and frame-cell rules (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)

## 2. The scheduler

- [ ] 2.1 A run from committed frames reaches approved, and both prompts name the worktree (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-tree) [AC-2]
- [ ] 2.2 A frame that is not committed stops the run, and a committed record reads its own branch (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-uncommitted, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-unlisted, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-dir, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-pushed, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-tree-unopened) [AC-3]
- [ ] 2.3 A saved screen and a committed frame work in one record (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-mixed, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-mixed-missing) [AC-4]
- [ ] 2.4 An older receipt with no source line launches (plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [ ] 2.5 Tell the two kinds of frame apart in the launch check, the prompts and the stops (plugins/dev-pipeline/skills/run/run.sh)

## 3. Instruction text and docs

- [ ] 3.1 Intake writes rows for named committed files and asks nothing about the design (plugins/intake-toolkit/skills/intake/SKILL.md, plugins/intake-toolkit/skills/intake/requirements.md, plugins/intake-toolkit/skills/intake/receipt.md)
- [ ] 3.2 The manual review and the design-faithful skills name both kinds of frame (plugins/dev-pipeline/skills/review/SKILL.md, plugins/design-toolkit/skills/design-faithful/SKILL.md, plugins/design-toolkit/skills/design-faithful-spec/SKILL.md)
- [ ] 3.3 The docs name both kinds of frame (README.md, docs/live-render.md, docs/extending.md, docs/privacy.md)
