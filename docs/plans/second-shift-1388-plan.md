# Plan — the `junit-xml` test runner format

## 1. Config contract

- [ ] 1.1 Accept the documented entry, name each missing flag, the skip-after-failure flag and each foreign placeholder, and refuse `{classes}` under the other formats (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-1]
- [ ] 1.2 Add the format to the valid and invalid runner fixtures (plugins/dev-pipeline/tools/config-lint-fixtures/valid-reporting-runners.json, plugins/dev-pipeline/tools/config-lint-fixtures/invalid-bad-reporting-runners.json)
- [ ] 1.3 Add the format and its rules to the lint and the schema (plugins/dev-pipeline/tools/config-lint.sh, schema/second-shift.config.schema.json)

## 2. The judge

- [ ] 2.1 A fake Maven that writes Surefire-shaped XML, and one call per leg with the class names as one word; a file with no class name is red and not run (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-2]
- [ ] 2.2 Failed, errored, passed, skipped and missing rows, nested classes, folded invocations and overloads, and `testcase` text in captured output (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-3] [AC-4] [AC-5] [AC-7]
- [ ] 2.3 Two modules from one call that exits 0 with failed rows, and a stale report in a module (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-6]
- [ ] 2.4 Map a file to its class and module, make the call, copy the reports and judge the rows (plugins/dev-pipeline/skills/run/run.sh)

## 3. A test source set that does not compile

- [ ] 3.1 A compiler error for a tagged file or a testSupport file makes the runner's tests pending; no such error, a warning, a timeout or an exit 0 does not (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-8] [AC-9]
- [ ] 3.2 Read the compiler error from the output and send the tests to the head leg (plugins/dev-pipeline/skills/run/run.sh)

## 4. Prompt and docs

- [ ] 4.1 The build prompt shows the plain and the `@Nested` form of a JUnit case (plugins/dev-pipeline/skills/run/run-junit-selftest.sh) [AC-10]
- [ ] 4.2 State the format in the build prompt (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 4.3 Document the format, its limits and the Maven example (docs/config-schema.md, plugins/dev-pipeline/skills/build/SKILL.md, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
