# Plan — one folder rule for the files that sessions load as instructions

## 1. The folder rule as a command

- [x] 1.1 Test the command `loaded`: the answers in order, and exit 1 for a commit that cannot be read (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.2 Add the command `loaded` on top of the present function, and move the range of `usage` (plugins/dev-pipeline/tools/plain-review.sh)

## 2. The signs

- [x] 2.1 Turn around the two `no_run` cases of AC-1 and the one of AC-3, and add the cases of AC-1 to AC-5 (plugins/dev-pipeline/tools/outsider-signals-selftest.sh)
- [x] 2.2 Take the folder rule from `plain-review.sh`, and order the rules on names, plans folders and test folders after it (plugins/dev-pipeline/tools/outsider-signals.sh)

## 3. The record

- [x] 3.1 Update each row that the build changes (docs/plans/second-shift-1880-decisions.md)
