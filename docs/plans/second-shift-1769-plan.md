# Task plan: a run no longer starts servers or loads a saved login

## 1. The scheduler

- [x] 1.1 Set both keys beside a dead probe and beside a live one (plugins/dev-pipeline/skills/run/run-claim-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [x] 1.2 Delete the three suites and the port helper that only the servers used (plugins/dev-pipeline/skills/run/run-servers-selftest.sh, plugins/dev-pipeline/skills/run/run-storage-state-selftest.sh, plugins/dev-pipeline/skills/run/servers-cleanup-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh, tools/slow-suites.txt)
- [x] 1.3 Remove the servers, the stored login and the review's browser, and name the two ignored keys (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/SKILL.md)

## 2. The config lint and doctor

- [x] 2.1 One lint row for each key with an odd value, without the rows of the servers rules (plugins/dev-pipeline/tools/config-lint-selftest.sh)
- [x] 2.2 Keep both keys with no shape, and name each set key on the OK line (schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/second-shift.config.schema.json, plugins/dev-pipeline/tools/config-lint.sh)
- [x] 2.3 Delete doctor's cases and fixtures for the env files, the stored login and a server's Java (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 2.4 Delete those checks (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 3. Skills and docs

- [x] 3.1 Remove the caller's facts from frame-compare, and move the page that does not show the app to section 4 (plugins/design-toolkit/skills/frame-compare/SKILL.md, plugins/design-toolkit/.claude-plugin/plugin.json, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
- [x] 3.2 Replace the two onboarding questions with one sentence (plugins/second-shift/skills/onboard/SKILL.md)
- [x] 3.3 Correct the docs and add the migration note (docs/live-render.md, docs/privacy.md, docs/config-schema.md, docs/migrations/README.md)
