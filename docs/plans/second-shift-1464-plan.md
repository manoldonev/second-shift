# Plan — review-lead handles four kinds of PR

## 1. Lane stays unchanged

- [ ] 1.1 Keep the lane's selftests green at the head, with no lane file changed (plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/tools/plain-review-selftest.sh) [AC-6]

## 2. review-lead prose

- [ ] 2.1 Add the OpenSpec change rules: detection, the documents read as the plan after the ticket, both checks beside a record, no read without a ticket (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.2 Add the ticket key rules: body reference with its verb, then title, then branch; the current branch with no PR; tracker patterns; two references in one body (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.3 Pass the found key to the scope seat and to the plain review (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.4 Put the no-ticket completeness entry on the `Not reviewed:` line of every PR with no ticket (plugins/review-toolkit/skills/review-lead/SKILL.md)
