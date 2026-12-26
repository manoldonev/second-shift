# Task plan

## 1. The schema

- [ ] 1.1 Rows for the non-empty strings and the optional `failureClass` (plugins/dev-pipeline/tools/config-lint-selftest.sh)
- [ ] 1.2 Add `minLength` where the old lint refuses an empty string, and take `failureClass` out of `required` (schema/second-shift.config.schema.json)
- [ ] 1.3 A byte comparison of the two schema files (scripts/committed-config-selftest.sh)
- [ ] 1.4 The copy beside the lint (plugins/dev-pipeline/tools/second-shift.config.schema.json)

## 2. The lint

- [ ] 2.1 One table: an edit of a small valid config, and the exact lines or a pass (plugins/dev-pipeline/tools/config-lint-selftest.sh)
- [ ] 2.2 The generic checker, then the rules that a schema cannot state (plugins/dev-pipeline/tools/config-lint.sh)
- [ ] 2.3 Compare the old and the new lint on the old fixtures and on the configs that the parity suite derives
- [ ] 2.4 Delete the parity suite and all fixtures but two (scripts/config-schema-parity-selftest.sh, plugins/dev-pipeline/tools/config-lint-fixtures)
- [ ] 2.5 Update the list of slow suites (tools/slow-suites.txt)

## 3. The callers and the texts

- [ ] 3.1 The case that a schema copy is not a reader (scripts/check-dispatchers-and-readers-selftest.sh)
- [ ] 3.2 Exclude the copy, and give `failureClass` its new reason (scripts/check-dispatchers-and-readers.sh)
- [ ] 3.3 Onboard fetches the schema with the lint and drafts no `failureClass` (plugins/second-shift/skills/onboard/SKILL.md)
- [ ] 3.4 Correct the texts that become false (docs/config-schema.md, docs/extending.md, docs/testing.md, docs/migrations/README.md, docs/migrations/v2-to-v3.md)
