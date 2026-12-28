# Task plan: the names, the false secrets and the dates of the session sweep

`sweep.mjs` and `sweep-selftest.sh` are in `plugins/audit-toolkit/skills/sweep/tools/`.

## 1. The name of a refusal

- [ ] 1.1 Test: quotes inside a quoted substitution, a comment, a pattern and a quoted text give no wrong name (`sweep-selftest.sh`)
- [ ] 1.2 Test: often-denied commands behind a first command, a wrapper and a quoted substitution are one problem for each command, `git merge-base` included, and the first one in the call counts (`sweep-selftest.sh`)
- [ ] 1.3 Read the commands of a call in the order of its text, and name the refusal by them (`sweep.mjs`)

## 2. Values that are no secret

- [ ] 2.1 Test: forms of a date and time, the step name, a longer name, capitals and a known token shape (`sweep-selftest.sh`)
- [ ] 2.2 Leave out a whole date and time, and a value after the exact step name (`sweep.mjs`)

## 3. Dates and plugin versions of a problem

- [ ] 3.1 Test: both dates and each kind of version in a candidate and in a report row, over two sweeps (`sweep-selftest.sh`)
- [ ] 3.2 Test: a stored sweep without the new fields still gives a report (`sweep-selftest.sh`)
- [ ] 3.3 Add the fields to the candidates and the columns to the report (`sweep.mjs`)
- [ ] 3.4 Explain the fields in the skill (`plugins/audit-toolkit/skills/sweep/SKILL.md`)

## 4. Record

- [ ] 4.1 Add the build's own decision to the record (`docs/plans/second-shift-1820-decisions.md`)
