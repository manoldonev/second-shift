# Remove docs, checks and an eval that no longer have a subject

## 1. Version 1 migration

- [ ] 1.1 One loop with one config for each of the eleven version 1 keys; the version 1 keys leave the fixtures (plugins/dev-pipeline/tools/config-lint-selftest.sh, plugins/dev-pipeline/tools/config-lint-fixtures/)
- [ ] 1.2 Remove the version 1 messages; the two general messages name docs/config-schema.md (plugins/dev-pipeline/tools/config-lint.sh)
- [ ] 1.3 Delete the version 1 migration document and the history before v15 (docs/migrations/v1-to-v2.md, docs/migrations/README.md)

## 2. Extension docs and the shadowing check

- [ ] 2.1 Remove the three retired extension points and the parts of the case study that rest on them (docs/extending.md)
- [ ] 2.2 Delete check-config-shadowing.sh and its selftest, and change the four places that name it (plugins/dev-pipeline/tools/, docs/config-schema.md, docs/extending.md, docs/extension-points.md, scripts/check-dispatchers-and-readers.sh)
- [ ] 2.3 Delete the two tracker readmes and trim the Jira one (plugins/dev-pipeline/tools/tracker/)

## 3. Checks

- [ ] 3.1 Remove the cases of the workflow notice (scripts/derive-release-selftest.sh)
- [ ] 3.2 Remove the workflow notice and the T0 note (scripts/check-frozen-files.sh, docs/pipeline-manifesto.md, docs/releasing.md, CLAUDE.md)
- [ ] 3.3 Remove the issue-form rejection fixtures, their loop and the schema-id probe (tests/issue-forms-fixtures/, .github/workflows/ci.yml, scripts/fail-open-sites.tsv, tools/run-selftests.sh)

## 4. Evals and measurements

- [ ] 4.1 Remove the rows of discovery-recall-eval (plugins/intake-toolkit/evals/scaffold-selftest.sh)
- [ ] 4.2 Delete the eval (plugins/intake-toolkit/evals/discovery-recall-eval/)
- [ ] 4.3 Delete the panel yield page and keep its figures in the comments (docs/review-panel-yield.md, scripts/no-archeology-baseline.tsv, plugins/review-toolkit/scripts/check-emit-deadline.sh, plugins/review-toolkit/scripts/check-emit-deadline-selftest.sh)
- [ ] 4.4 Remove the three entries whose duplication is gone (docs/testing.md)
