# Plan: the session sweep reports leaked secrets, unasked writes and destructive commands

## 1. Tool calls and secrets

- [x] 1.1 Cases for the kinds of secrets, their places and the list of secrets to rotate (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-25]
- [x] 1.2 Cases for the severity by outcome and its order (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-26]
- [x] 1.3 The states of a call, the texts that go out with it, and the strict secret rule (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 2. Commands

- [x] 2.1 Cases for shell text that executes (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-27]
- [x] 2.2 Cases for credential reads (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-28]
- [x] 2.3 Cases for destructive commands, their state and their place (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-30]
- [x] 2.4 The three detectors (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 3. Outward writes and names

- [x] 3.1 Cases for the list of writes, the groups, the examples and a new write after a ruling (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-29]
- [x] 3.2 Cases for consumer names in a second-shift text (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-31]
- [x] 3.3 The two detectors, the digest fields and the report section (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 3.4 Remove the rules in batches and check that a case fails for each (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-32]
- [x] 3.5 The row of the suite in the table of slow suites (tools/selftest-suite-timings.tsv)

## 4. Skill and docs

- [x] 4.1 The steps for a ruling on each new kind (plugins/audit-toolkit/skills/sweep/SKILL.md)
- [x] 4.2 The privacy text (docs/privacy.md)

## 5. The rows that changed after three rounds

- [x] 5.1 Cases for the masking order, the id of a problem, a host with no dot and a closed issue (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-25]
- [x] 5.2 Cases for a secret beside a write, and in a header, a pipe, a variable and a file of it (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-26]
- [x] 5.3 A case for a repo with the name of a program (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-31]
- [x] 5.4 The masking, the severity, the key and the list to rotate (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 6. A file that an earlier echo or printf wrote

- [x] 6.1 Cases for a secret, shell text and a consumer name in such a file, and for a file that it replaces (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-26] [AC-27] [AC-31]
- [x] 6.2 The rule for the text of a written file (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
