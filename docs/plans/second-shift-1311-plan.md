# Plan: the commit gates judge the checkout that holds the hook's working directory

## 1. The reviewer-reference gate

- [ ] 1.1 Add linked-worktree hook cases: an unregistered reviewer only in the worktree and only in the main checkout, the config order, and a registered name with no agent file (plugins/review-toolkit/scripts/check-reviewer-references-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4]
- [ ] 1.2 Read the agent files from the checkout of `cwd`, resolve the config with the checkout's own first, and print a notice for an unverified name (plugins/review-toolkit/scripts/check-reviewer-references.sh)

## 2. The model-tier gate

- [ ] 2.1 Add linked-worktree hook cases: an override and an agent file only in the worktree, an agent file only in the main checkout, and the config order (plugins/review-toolkit/scripts/check-model-tiers-selftest.sh) [AC-1] [AC-2] [AC-3]
- [ ] 2.2 Read the agent files from the checkout of `cwd` and resolve the config in the order of `bot-commit.sh` (plugins/review-toolkit/scripts/check-model-tiers.sh)

## 3. The type-check gate

- [ ] 3.1 Add linked-worktree cases with the config only in the main checkout, and with a `SECOND_SHIFT_CONFIG` that names a missing file (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-1] [AC-2] [AC-3]
- [ ] 3.2 Add a case for a subdirectory `cwd` with a type-check that passes only at the root (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-5]
- [ ] 3.3 Add cases for a missing tool and for uninstalled dependencies, in a worktree and in a main checkout, and for a failure with installed dependencies (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-6]
- [ ] 3.4 Resolve the config with the main checkout as the last candidate, run at the root, and tell the user when the type-check could not run (plugins/dev-pipeline/hooks/pre-commit-typecheck.sh)

## 4. The texts

- [ ] 4.1 State the judged checkout, the config order, the limit and the could-not-run behavior in both inventory copies (.claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
- [ ] 4.2 State the judged checkout, the config order and the limit in the two gate sections (docs/extension-points.md)
