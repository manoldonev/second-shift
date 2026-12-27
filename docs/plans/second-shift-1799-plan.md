# Task plan — sweep the worktrees of merged or closed PRs

## 1. Fixture

- [x] 1.1 The fake `gh` answers `pr list --state all --json` for a branch, in the recorded shape of real `gh`, and can fail it (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [x] 1.2 A helper that leaves a sibling pipeline worktree: branch, commit, state folder and PR (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)

## 2. The sweep

- [x] 2.1 Test AC-1: the clean worktree of a merged PR and of a closed PR goes, and each branch stays (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 2.2 Test AC-2: an edit, an untracked file and a commit that no finished PR holds each keep a worktree, and the log names it and the reason. The same for each other keep reason of D-2, D-3 and D-5 (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 2.3 Test AC-3: a failed PR read removes nothing, a tree with unsaved work is still named, the run goes on, and the sweep adds no other network call (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 2.4 Test AC-4: the log names each removed path, the number of worktrees left and their disk (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 2.5 Add the sweep and call it after the claim, before the ticket's own worktree is attached (plugins/dev-pipeline/skills/run/run.sh)

## 3. The approved ending

- [x] 3.1 Test D-11: a locked worktree at the approved ending stays, the log gives git's error, and the run ends approved (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 3.2 Print git's first error line (plugins/dev-pipeline/skills/run/run.sh)

## 4. Docs

- [x] 4.1 Say who cleans up, what keeps a worktree and what goes with it (plugins/dev-pipeline/skills/run/SKILL.md, docs/inventory.md)

## 5. A hand-off with a later review

- [x] 5.1 Test AC-2: a review-only run after a hand-off keeps the worktree of a closed PR, and a later build ends the hand-off (plugins/dev-pipeline/skills/run/run-rows-selftest.sh)
- [x] 5.2 Read the last build prompt of all the ticket's runs (plugins/dev-pipeline/skills/run/run.sh)
