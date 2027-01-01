# Plan — an interactive review of another person's PR reads its context from the base branch

## 1. The check of the reviewer files at a commit

- [x] 1.1 Test `--at`: a wrong name only on disk, a wrong name only in the commit, no folder, and a commit that cannot be read (plugins/review-toolkit/scripts/check-review-context-selftest.sh)
- [x] 1.2 Add the option `--at <commit>` (plugins/review-toolkit/scripts/check-review-context.sh)

## 2. What the reviewers are told

- [x] 2.1 Test the prompt of each kind of reviewer with a sha, with `none` and without the argument (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)
- [x] 2.2 Add the argument `contextBase` (plugins/review-toolkit/workflows/code-review.mjs)

## 3. What the review sessions read

- [x] 3.1 Name the commit, the config and the sentence, and use them in each place that reads the config or the context (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [x] 3.2 Do the same for a lane PR, and put the sentence in the prompt of the design-fidelity reviewer (plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 3.3 Count the files of `.claude/second-shift/` of such a PR as text under review (both skills)

## 4. The look before a checkout

- [x] 4.1 Take the list from the default branch for a PR on another base, and count each setting that starts a program (plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 4.2 Print checkout commands that take one sha, and quote each branch name (plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/pr-preflight/SKILL.md, plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 4.3 Test and allow the two read-only scripts of preflight before the yes to the test plan (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh, plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)

## 5. The docs

- [x] 5.1 Say from which commit each review reads the files of `.claude/second-shift/` (docs/extension-points.md)

## 6. The first review

- [x] 6.1 Run the check for a tracked file that each reviewer is given, on a folder in another letter case and on a linked folder (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)
- [x] 6.2 Find a tracked file in any letter case of its folders and its name (plugins/review-toolkit/workflows/code-review.mjs, both skills)
- [x] 6.3 Take the config of a lane PR from `plain-review.sh config` (plugins/dev-pipeline/skills/review/SKILL.md, docs/extension-points.md)

## 7. The second review

- [x] 7.1 Test a file that git tracks under a name that only the disk folds (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs, plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 7.2 Compare the files and not their names (plugins/review-toolkit/workflows/code-review.mjs, plugins/dev-pipeline/tools/plain-review.sh, both skills)
