# Plan: the type-check commit gate judges every change in the working tree

## 1. The gate

- [ ] 1.1 Parse the hook's whole stdout as one JSON deny, and add cases for an unstaged `a.ts` with a type-check that prints and fails (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-1]
- [ ] 1.2 Add cases for deleted, renamed, untracked, ignored, docs-only, clean, no-commit and unreadable-index trees (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-4]
- [ ] 1.3 Read the changes with one `git status`, send the type-check's output to stderr, and name the command and the scope in the deny reason (plugins/dev-pipeline/hooks/pre-commit-typecheck.sh)
- [ ] 1.4 Remove the row of the `grep -q` sites that the selftest no longer has (scripts/fail-open-sites.tsv)

## 2. The texts

- [ ] 2.1 State the timeout behavior in the hook description (plugins/dev-pipeline/hooks/hooks.json)
- [ ] 2.2 State what the hook checks, the deny and the timeout in both inventory copies (.claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
