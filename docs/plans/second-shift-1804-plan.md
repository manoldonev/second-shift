# Plan: a safe proof that a test fails without the change

## 1. The prompts carry the rule

- [x] 1.1 Extend the shared-text suite: the new block stands once and whole in build prompts 1 and 3 and in the review prompts, and a damaged block refuses the launch (`plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh`)
- [x] 1.2 Add the shared block after `review-criterion-tests`, and add the sentence about a reading to that block (`plugins/dev-pipeline/skills/review/SKILL.md`)
- [x] 1.3 Read the block in `build_prompt` and `review_prompt`, and list it in `shared_texts_readable` (`plugins/dev-pipeline/skills/run/run.sh`)

## 2. The testing document

- [x] 2.1 Limit the "See each new guard fail once" rule, and add the rule for suites of deleting scripts (`docs/testing.md`)

- [x] 2.2 Narrow the rule to code that deletes, moves or sends, in the two shared blocks and in the testing document, and name no guard file (`plugins/dev-pipeline/skills/review/SKILL.md`, `docs/testing.md`)

## 3. Verification

- [x] 3.1 Run the shared-text and record suites at the head, and the static checks
- [x] 3.2 Give the proof that the new cases fail without the change as a reading, in the PR body
