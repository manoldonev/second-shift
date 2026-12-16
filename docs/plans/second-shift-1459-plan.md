# Plan — the lane review stops grading record rows, and its review session judges the blind findings

## 1. The verdict checker

- [ ] 1.1 Test the one-argument form: a `## Notes` that `- decided:` lines take past 150 words passes, the same words as prose fail, a rows section fails, and three arguments are usage (plugins/dev-pipeline/tools/verdict-check-selftest.sh) [AC-3]
- [ ] 1.2 Delete the record mode and leave the `- departed:`, `- decided:` and `- dropped:` lines out of the Notes count (plugins/dev-pipeline/tools/verdict-check.sh)
- [ ] 1.3 Call the checker with the body alone, and update its cases (plugins/dev-pipeline/tools/post-review-status.sh, plugins/dev-pipeline/tools/post-review-status-selftest.sh)

## 2. The join

- [ ] 2.1 Test that a `- dropped:` or `- decided:` line keeps out only the blind finding it names as `blind <id>`, so an unjudged one beside a judged site still joins, that a blind blocker at a lane note tags it `[blind: blocker]`, and that the machine line is v6 (plugins/dev-pipeline/tools/verdict-join-selftest.sh)
- [ ] 2.2 Read the session's judgments, tag the split site, drop the quoted-Notes rule, write v6 (plugins/dev-pipeline/tools/verdict-join.sh)

## 3. run.sh

- [ ] 3.1 Test that run.sh binds and posts a verdict with no `## Decision record rows` section (plugins/dev-pipeline/skills/run/run-norows-selftest.sh) [AC-1]
- [ ] 3.2 Test that the review prompt carries the blind draft, collected before the review session starts (plugins/dev-pipeline/skills/run/run-norows-selftest.sh) [AC-4]
- [ ] 3.3 Move the shared fixtures and the affected suites to the grammar with no rows table and to the new round order (plugins/dev-pipeline/skills/run/run-selftest-lib.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh, plugins/dev-pipeline/skills/run/run-pause-selftest.sh, plugins/dev-pipeline/skills/run/run-block-selftest.sh)
- [ ] 3.4 Collect the blind run before the review session, give it the blind draft, rewrite pass 2, call the checker with the body alone, drop the build's row clause (plugins/dev-pipeline/skills/run/run.sh)

## 4. Prompts and docs

- [ ] 4.1 Mirror the review text in the manual review, and drop the build's row clause (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 4.2 Delete the ticket-accepts exemption, report decided behavior, and give post-merge checks no finding (plugins/dev-pipeline/skills/run/pass-1-review.md, plugins/review-toolkit/evals/code-review-bench-eval/arms/lane-review.md, plugins/dev-pipeline/skills/run/plain-review.md)
- [ ] 4.3 review-lead's lead judges the blind findings before the join, and the posted review drops the split tag (plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/scripts/post-pending-review.sh, plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 4.4 Name the lane review as what carries post-merge checks (plugins/intake-toolkit/skills/intake/receipt.md, plugins/intake-toolkit/skills/intake/requirements.md, plugins/intake-toolkit/skills/intake/split.md)

## 5. The replay kit

- [ ] 5.1 Take run.sh's round order, drop the fake reviewer's rows table, update the selftest (plugins/review-toolkit/evals/review-replay-eval/lane-review.sh, plugins/review-toolkit/evals/review-replay-eval/fixture/fake-claude.sh, plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh)
