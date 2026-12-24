# Plan — run.sh reviews an open lane PR without a build

## 1. The launch

- [ ] 1.1 Every flag and value that does not fit ends usage-review-only (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-10]
- [ ] 1.2 Each kind of PR that cannot be reviewed this way is refused with its own reason, with no session and no write to the PR (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-5]
- [ ] 1.3 Parse --review-only, and take the ticket, the branch and the baseline from the PR (plugins/dev-pipeline/skills/run/run.sh)

## 2. The worktree

- [ ] 2.1 An uncommitted change and an unpushed commit stop the run and are still there (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-9]
- [ ] 2.2 Check the lane worktree, archive its untracked files and move it to the pushed head, with no claim and no record commit (plugins/dev-pipeline/skills/run/run.sh)

## 3. The review

- [ ] 3.1 After a review-unbound run, a review-only run starts no build and an approve ends approved (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-1]
- [ ] 3.2 A needs-work ends review-needs-work and starts no build (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-4]
- [ ] 3.3 Two reviews with no verdict end review-unbound, and the detail names the flag, in a normal run too (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-6]
- [ ] 3.4 A red check at the head, and a CI check that fails again, end checks-red-spent (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-7]
- [ ] 3.5 The ticket and the branch on origin are the same after an approve and after a needs-work (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-8]
- [ ] 3.6 A stop that advises --resume in a run says to launch the same command again (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh) [AC-11]
- [ ] 3.7 Start the round at the checks, end it at the first red or verdict, and write the run block's line (plugins/dev-pipeline/skills/run/run.sh)

## 4. The texts

- [ ] 4.1 Name the command in the script header, the three skills and the README (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/SKILL.md, plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/build/SKILL.md, README.md)
- [ ] 4.2 Give the new suite its timing row (tools/selftest-suite-timings.tsv)
