# Plan: the session sweep reports run logs, claims, repeats and answers without an operator

## 1. Run logs

- [x] 1.1 Cases for the launches that sessions name, the ones not found, and a folder that no session names (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-44]
- [x] 1.2 Cases for posted verdicts, the limit of three, the totals, the cost and a new verdict after a ruling (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-17]
- [x] 1.3 The launches, the detector, the candidate and the report (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 2. The text of a session

- [x] 2.1 Cases for the sentences that are claims, the ones that are not, and the calls that clear them (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-19]
- [x] 2.2 The claim detector (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 2.3 Cases for repeated requests, the messages that do not count, and the text that stays out of the key, the history and the report (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-20]
- [x] 2.4 The repeat detector (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 2.5 Cases for `user-answered` rows with no answer, and for copied, quoted and linked rows (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-21]
- [x] 2.6 The row detector (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 2.7 Cases for requests that differ only in a masked part, and for two requests with one masked text (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-20]
- [x] 2.8 Compare the typed words before masking, and group the problems by the masked words (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs, plugins/audit-toolkit/skills/sweep/SKILL.md)

## 3. All four detectors

- [x] 3.1 Cases for benchmark sessions, the examples, a new hit after each ruling and the masking, and a check that a case fails for each rule that is removed (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-24]
- [x] 3.2 The row of the suite in the table of slow suites (tools/selftest-suite-timings.tsv)

## 4. Skill and docs

- [x] 4.1 The steps for a ruling on each new kind (plugins/audit-toolkit/skills/sweep/SKILL.md)
- [x] 4.2 The privacy text and the header of the script (docs/privacy.md, plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
