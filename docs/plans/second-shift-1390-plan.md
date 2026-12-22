# Plan — the `junit-xml` format reads Gradle

## 1. Config contract

- [ ] 1.1 Accept the Gradle entries, name each missing word, and refuse `--tests`, `--fail-fast` and the foreign placeholders (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-1]
- [ ] 1.2 Add Gradle entries to the valid and invalid runner fixtures (plugins/dev-pipeline/tools/config-lint-fixtures/valid-reporting-runners.json, plugins/dev-pipeline/tools/config-lint-fixtures/invalid-bad-reporting-runners.json)
- [ ] 1.3 Tell Gradle from Maven by the command, in the lint and the schema text (plugins/dev-pipeline/tools/config-lint.sh, schema/second-shift.config.schema.json)

## 2. The call and the judge

- [ ] 2.1 A fake Gradle, one call with one `--tests` per class, and two modules judged from a call that exits 1, with a report left there before (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-2] [AC-3]
- [ ] 2.2 Method rows, exact rows, nested classes, encoded text and ambiguous rows (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-4] [AC-5]
- [ ] 2.3 A javac error makes the tests with no row pending, and a call with no report and no such error is one red (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-6] [AC-7]
- [ ] 2.4 Write the selector, read the Gradle report directory and judge its row names (plugins/dev-pipeline/skills/run/run.sh)

## 3. Prompt and docs

- [ ] 3.1 The build prompt names display-named and parameterized tests only with a Gradle runner (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-8]
- [ ] 3.2 State the Gradle rule in the build prompt (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.3 Document the Gradle entry, its names and its limits (docs/config-schema.md)
