# Plan — sweep 17 selftests, and scope the lint's two whole-line allowances

## 1. The lint reads a trailing comment

- [ ] 1.1 Red cases: `decided (D-n)`, `contract (D-n)` and `[AC-n]` after a fixture row or a plan task, and an `ACs:` list in the middle of a line; a green case for the same ids inside the row and the task (scripts/check-no-archeology-selftest.sh) [AC-4]
- [ ] 1.2 Allow `decided (D-n)` and `contract (D-n)` only at the start of a cell, and `[AC-n]` only inside the string that holds the task; state both in the header (scripts/check-no-archeology.sh)

## 2. The 17 suites

- [ ] 2.1 Remove the ticket ids from labels and comments, keep the reasons and the fixture ids (plugins/dev-pipeline/tools)
- [ ] 2.2 The same (plugins/intake-toolkit)
- [ ] 2.3 The same (plugins/review-toolkit)
- [ ] 2.4 The same (plugins/second-shift)
- [ ] 2.5 Delete the row of each clean file, and move each file that keeps fixture ids to a `data` row with its count and reason (scripts/no-archeology-baseline.tsv)

## 3. Proof

- [ ] 3.1 Compare each suite at base and head: the parsed form, the exit code, the number and order of result lines (a throwaway script, not committed)
