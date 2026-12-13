# Plan — deleted or renamed paths still named at the head

## 1. The review-input section

- [ ] 1.1 Add a fake-session build step that deletes and renames the paths a case names (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 1.2 Scenario case: a deletion and a rename list each boundary hit with its file:line, skip the plans dir, a basename and a longer path, and cap one path at 20 lines (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4] [AC-5] [AC-13]
- [ ] 1.3 Scenario assertions: a PR that deletes nothing, and one whose deleted paths no file names, give the section the single line (none) (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-6]
- [ ] 1.4 Scenario case: more than 200 hit lines stop at 200 with the total line, and a long hit line is cut at 200 characters (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-12]
- [ ] 1.5 Scenario cases: a failed git grep stops the run with env-worktree, and a failed fetch of the base stops it with env-remote-unreadable, with no review spawned (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-7] [AC-14]
- [ ] 1.6 Scenario case: a file that a merge from the base deleted, after a head move during the checks, is not listed (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-11]
- [ ] 1.7 Scenario assertion: the pass-1 and plain prompts carry no scheduler input (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-10]
- [ ] 1.8 Scenario assertion: a deleted path that is non-ASCII, holds a double quote or holds a space is grepped and listed as written (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-1]
- [ ] 1.9 Fetch the base, list the PR's own deleted and renamed-away paths, grep the head for all of them in one pass with the boundary rule, write the bounded section, and stop on a failed fetch or grep (plugins/dev-pipeline/skills/run/run.sh)

## 2. The review prompts

- [ ] 2.1 Name the section in the pass-2 scheduler-input heading, and add the hit rule as a lockstep block (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Add the grep bullet and the locked hit-rule bullet to review step 5 (plugins/dev-pipeline/skills/review/SKILL.md)
