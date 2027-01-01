# Plan — more spellings of a file name count, and a changed repo reviewer does not start

## 1. The question before a checkout

- [x] 1.1 Test the command of the review skill on a saved list: each of the eleven characters, other names outside ASCII, a list with none (plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh)
- [x] 1.2 Add the command and the sentence on the plain reading to step 1 (plugins/dev-pipeline/skills/review/SKILL.md)

## 2. The look that a skill prints

- [x] 2.1 Print the list with `core.quotePath=true` and name the numbers to look for (plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/pr-preflight/SKILL.md)

## 3. A changed `qa-context.md`

- [x] 3.1 Add the sentence on the plain reading to both preflights (plugins/review-toolkit/skills/pr-preflight/SKILL.md, plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 4. A reviewer of `reviewers.add`

- [x] 4.1 Test the command of `review-lead` in throwaway repos: a changed definition, a linked folder, other files, a commit that is not there (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)
- [x] 4.2 Add the rule, the command and the `Not reviewed:` case (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [x] 4.3 Say it in the row on `reviewers.add` (docs/extension-points.md)
