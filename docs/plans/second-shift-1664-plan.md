# Plan: a claude-design run builds and reviews from the screens that intake saved

AC-14 is exempt from a test (D-14), so no task carries its id.

## 1. The scheduler

- [ ] 1.1 Teach the fake session to keep the design directory it was given, and the fixture to save a screen (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 1.2 Test the stop on a missing file, on other bytes and on a row with no saved-file line, on a fresh run and on a committed record, and the new start after a second intake (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-again, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-missing, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-differs, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-committed, plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-unlisted) [AC-9]
- [ ] 1.3 Test that each session finds a fresh copy where its prompt says, also after the build changed its own copy (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-copy) [AC-10]
- [ ] 1.4 Test that no argument and no prompt holds the closed tool (plugins/dev-pipeline/skills/run/run-rows-selftest.sh::rkc, plugins/dev-pipeline/skills/run/run-rows-selftest.sh::rkg) [AC-11]
- [ ] 1.5 Test the review rule for a screen that cannot be opened, and the stop after it (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-unopened) [AC-12]
- [ ] 1.6 Test the handoff prompt (plugins/dev-pipeline/skills/run/run-design-selftest.sh::ds-handoff) [AC-13]
- [ ] 1.7 Give the other claude-design fixtures saved files (plugins/dev-pipeline/skills/run/run-servers-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh)
- [ ] 1.8 Check the saved copy, copy it before each spawn, and state it in the prompts and the stops (plugins/dev-pipeline/skills/run/run.sh)

## 2. The review skill and the docs

- [ ] 2.1 Say where a review by hand gets the saved screens (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.2 Describe the saved copy and the new stop (README.md, docs/live-render.md, docs/extending.md, docs/privacy.md, schema/second-shift.config.schema.json)
