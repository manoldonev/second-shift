# Plan: the second-shift plugin's suites keep only the cases that guard something

`O` = `plugins/second-shift/skills/onboard/tools`, `D` = `plugins/second-shift/skills/doctor/tools`,
`C` = `plugins/second-shift/templates/consumer`.

## 1. The consumer templates

- [ ] 1.1 Cut the unclaim cases that another case proves, and keep each case on a label write (plugins/second-shift/templates/consumer/second-shift-unclaim-selftest.sh) [AC-2]
- [ ] 1.2 Cut the thin-check cases that another case proves (plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh) [AC-2]

## 2. The doctor suites

- [ ] 2.1 Cut the repeated extension cases, and keep each refusal (plugins/second-shift/skills/doctor/tools/check-extensions-selftest.sh) [AC-2]
- [ ] 2.2 Cut the repeated filter and root cases (plugins/second-shift/skills/doctor/tools/scope-shadows-selftest.sh) [AC-2]
- [ ] 2.3 Check one fixture with one launch, and keep each exit code and each FAIL line (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-2]

## 3. The onboard suites

- [ ] 3.1 Put the retired keys in one fixture and cut the repeated argument and stream cases (plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh) [AC-2]
- [ ] 3.2 Cut the detection variants that reach one branch (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-2]
- [ ] 3.3 Replace the config-grill near-copies with tables, last (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-2]

## 4. Cuts

A line number is the line of the production file at the record commit.

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |

## 5. Guards

Each broken line was in the worktree for one run of the suite and was then restored.

| Production file | Broken line | Case that stays and failed | Cuts it proves |
| --- | --- | --- | --- |
