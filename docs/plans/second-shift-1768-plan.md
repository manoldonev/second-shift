# Task plan: remove lane code that never fired

## 1. CI after an approve

- [x] 1.1 Change the red-CI cases to a held approve and drop the restart cases (plugins/dev-pipeline/skills/run/run-ci-selftest.sh, plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)
- [x] 1.2 Read CI once after an approve, with no restart and no wait (plugins/dev-pipeline/skills/run/run.sh)

## 2. Receipt and second run

- [x] 2.1 Move the case of a fresh intake over the base's record, add the receipt move, and delete the second-run suite (plugins/dev-pipeline/skills/run/run-record-selftest.sh, plugins/dev-pipeline/skills/run/run-second-run-selftest.sh, tools/slow-suites.txt)
- [x] 2.2 Move the receipt into the run folder after the push, and remove the recognition of an earlier run (plugins/dev-pipeline/skills/run/run.sh)

## 3. Check and render scripts

- [x] 3.1 Cover the check scripts, the render script and the smaller permission lists (plugins/dev-pipeline/skills/run/run-claim-selftest.sh, plugins/dev-pipeline/skills/run/run-servers-selftest.sh)
- [x] 3.2 Write the scripts before each session, and remove the command parser (plugins/dev-pipeline/skills/run/run.sh)

## 4. Unsaved work, repeated checks and the deleted-path scan

- [x] 4.1 Change the untracked-file and mode-bit cases to a stop, and drop the cases of the removed parts (plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-audit-selftest.sh, plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [x] 4.2 Count untracked files as unsaved work, and remove the archive, the mode-bit repair, the copied check results and the scan (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/lane-permission-hook.sh)

## 5. Flags, help and old formats

- [x] 5.1 Cover the unknown flags, the fixed help and the smaller scrub list (plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-detach-selftest.sh, plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh)
- [x] 5.2 Print a fixed help text, shorten the header, and remove the old flags and the old end mark (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/herdr-adapter.sh)

## 6. Texts

- [x] 6.1 Bring the skills in line with the scheduler (plugins/dev-pipeline/skills/run/SKILL.md, plugins/dev-pipeline/skills/review/SKILL.md, plugins/intake-toolkit/skills/intake/split.md)
- [x] 6.2 Remove the default blocker label and the old severity table (schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/second-shift.config.schema.json, docs/onboarding.md, plugins/second-shift/skills/onboard/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/workflows/code-review.mjs)
- [x] 6.3 Correct the docs (docs/config-schema.md, docs/live-render.md, docs/testing.md, docs/migrations/v2-to-v3.md)
