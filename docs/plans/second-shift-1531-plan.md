# Plan — each dropped finding quotes its evidence

## 1. Lane prompt (run.sh)

- [ ] 1.1 Add a spawned-prompt case that asserts pass 2 and the Notes grammar carry the quote template, and update dr1 to the new dependency sentence (plugins/dev-pipeline/skills/run/run-drop-quote-selftest.sh, plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh)
- [ ] 1.2 Change the drop template in the review-record-grounds, review-dependency-read and verdict-grammar blocks (plugins/dev-pipeline/skills/run/run.sh)

## 2. Lockstep copies and other sites

- [ ] 2.1 Change the same three blocks byte for byte (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.2 Change the dependency-read block (plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md)
- [ ] 2.3 Change the drop template in Process step 17 (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.4 Change the template the header names (plugins/dev-pipeline/tools/verdict-join.sh)
