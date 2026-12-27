# Task plan: shorter docs, and one page lists what second-shift installs

Each page is checked against the code it describes before it is written. No script, test file or check is added.

## 1. Doctor's message

- [x] 1.1 The present opt-out case expects `(see .claude/SECOND-SHIFT.md)` (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 1.2 Both opt-out messages drop the word "inventory" (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 2. What installs

- [x] 2.1 The page that lists skills, agents, hooks, a run's writes and the unclaim workflow (docs/inventory.md)
- [x] 2.2 The short consent file with a link to that page (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)
- [x] 2.3 Onboard fills in only the ref, and its CONTRIBUTING snippet reads the file and the page (plugins/second-shift/skills/onboard/SKILL.md)
- [x] 2.4 Texts that say the list is in the file send the reader to both (README.md, docs/team-rollout.md, docs/onboarding.md)

## 3. Extension page

- [x] 3.1 The one rule, the decision table and the value-or-prose lines at the top (docs/extension-points.md)
- [x] 3.2 Delete the page they came from (docs/extending.md)

## 4. Rules on testing

- [x] 4.1 A page of rules, with one line for each declined coupling (docs/testing.md)
- [x] 4.2 Keep the rules, drop what the docs hold (CLAUDE.md)

## 5. Migration, onboarding and privacy

- [x] 5.1 One table: removed, what to do (docs/migrations/v2-to-v3.md)
- [x] 5.2 The rule on the form of a migration page, and the note on the consent file (docs/migrations/README.md)
- [x] 5.3 A minimal config in place of the manual install (docs/onboarding.md)
- [x] 5.4 One line for each feature that reads or sends something (docs/privacy.md)

## 6. Archived pages

- [x] 6.1 Delete the three pages (docs/skill-bases.md, docs/context-model.md, docs/consumer-eval.md)
- [x] 6.2 Remove the pointers to them (docs/pipeline-manifesto.md, CLAUDE.md, docs/extension-points.md)

## 7. Proof

- [x] 7.1 Run the record's checks, the lint and the sweep
