# Task plan: a session adds the row of a slow test suite itself

Both acceptance criteria are exempt from a test, so no task carries an AC id.

## 1. Instruction

- [x] 1.1 Tell a session that adds or changes a suite to time it and to add its row (CLAUDE.md)

## 2. Reference texts

- [x] 2.1 Say that a row can hold the seconds of the machine that built the change, and correct the sentence on ubuntu seconds (docs/testing.md)
- [x] 2.2 Say the same in the header of the table (tools/selftest-suite-timings.tsv)

## 3. Checks

- [x] 3.1 Run the lint check and the suite that reads the table (tools/run-selftests-selftest.sh)
