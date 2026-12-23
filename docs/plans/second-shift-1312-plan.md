# Task plan: git ignores the audit ledger

## 1. The hook writes the ignore file

- [ ] 1.1 The fixture repo has no ignore rule, and git ignores the ledger after one hook call: directory made by the hook, directory without a `.gitignore`, call from a linked worktree (plugins/audit-toolkit/scripts/audit-selftest.sh) [AC-1] [AC-3]
- [ ] 1.2 A `.gitignore` with other content is byte-identical after a hook call (plugins/audit-toolkit/scripts/audit-selftest.sh) [AC-4]
- [ ] 1.3 With a dangling link at `.gitignore`, the row is written, nothing is printed and the exit is 0 (plugins/audit-toolkit/scripts/audit-selftest.sh) [AC-5]
- [ ] 1.4 Write `.gitignore` create-only when it is missing, before the row (plugins/audit-toolkit/hooks/audit-tool-calls.sh)

## 2. Documentation

- [ ] 2.1 Say what a ledger row records and how git ignores it (.claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, docs/privacy.md)
- [ ] 2.2 Say how the ignore works, how to verify it, and how to untrack a committed ledger (plugins/audit-toolkit/skills/audit/SETUP.md)
