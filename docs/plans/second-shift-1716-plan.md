# Plan — the sessions of a Jira run can read the ticket's comments, and say when they could not

## 1. The grant

- [ ] 1.1 The hook allows the added read with the jira family alone, under three server names, with and without a worktree (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh) [AC-1]
- [ ] 1.2 The hook of the build, the review, pass 1 and the blind review allows the added read in a jira run (plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh::ma1) [AC-2]
- [ ] 1.3 Add the read to the jira list of the hook (plugins/dev-pipeline/tools/lane-permission-hook.sh)

## 2. The prompts

- [ ] 2.1 The build and the review prompt name the second way to read the comments, and the review prompt has the two rules for comments that were not read (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::v2) [AC-3] [AC-5]
- [ ] 2.2 The prompts of pass 1 and the blind review name the second way to read the comments, and ask for the note with the ticket's key (plugins/dev-pipeline/skills/run/run-joined-selftest.sh::j8) [AC-3] [AC-4]
- [ ] 2.3 Extend the ticket text of the blind sessions (plugins/dev-pipeline/tools/plain-review.sh)
- [ ] 2.4 Extend the build and the review prompt (plugins/dev-pipeline/skills/run/run.sh)

## 3. The docs and the skills

- [ ] 3.1 Name the read in the two adapter docs (plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)
- [ ] 3.2 Name the read and add the two rules in the interactive review skill (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.3 Name the read in the review-lead skill (plugins/review-toolkit/skills/review-lead/SKILL.md)
