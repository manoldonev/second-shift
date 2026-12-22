# Plan: the join adds back each pass-1 finding that the verdict does not account for

## 1. The join

- [ ] 1.1 An approve that omits a pass-1 blocker is joined as a needs-work that lists it (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-1]
- [ ] 1.2 An omitted pass-1 note is listed, and a ticket-unavailable note is not (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-2]
- [ ] 1.3 A marker and an id on each exit line account for a finding, and a bare id, a blind id or a later mention do not (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-3]
- [ ] 1.4 A changed-line set does not leave out an omitted pass-1 finding (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-4]
- [ ] 1.5 The verdict format refuses a join with no readable pass-1 draft, and the report format joins without one (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-5]
- [ ] 1.6 A blind blocker beside an added-back pass-1 blocker merges into it (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-6]
- [ ] 1.7 Add the --pass1 option and the add-back before the blind join (plugins/dev-pipeline/tools/verdict-join.sh)

## 2. The lane

- [ ] 2.1 A round whose review omits the pass-1 blocker posts a needs-work that lists it, and the existing approve case drops its pass-1 blocker by id (plugins/dev-pipeline/skills/run/run-pass1-selftest.sh) [AC-7]
- [ ] 2.2 The spawned review prompt states the marker, the id on each exit line and the rule for a carried line (plugins/dev-pipeline/skills/run/run-pass1-selftest.sh) [AC-8]
- [ ] 2.3 Hand the round's pass-1 draft to the join (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.4 State the marker and the exit ids in the grounds, the later-round rules and the grammar, in both copies (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.5 Pass the pass-1 draft in the manual review's join command (plugins/dev-pipeline/skills/review/SKILL.md)
