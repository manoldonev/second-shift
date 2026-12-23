# Task plan: the type-check hook records why it allowed a commit

## 1. Reasons in the selftest

- [x] 1.1 Make every allowed case compare the whole log with its one reason, with `no-relevant-change` for "docs changes only" (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-3] [AC-4]
- [x] 1.2 Run a deny and every allow path with the variable unset, set, and naming a file that cannot be written; compare stdout, stderr, the exit code and the log (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-1] [AC-2]

## 2. Reasons in the hook

- [x] 2.1 Add `note` and `skip`, and give each allow path its reason (plugins/dev-pipeline/hooks/pre-commit-typecheck.sh)
