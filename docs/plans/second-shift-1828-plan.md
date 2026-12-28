# Plan — a build no longer stops on a part left for later

## 1. Scheduler

- [ ] 1.1 Add a case for the first line `paused: partial` on a record with an open region, and for the build prompt of a run (plugins/dev-pipeline/skills/run/run-pause-selftest.sh)
- [ ] 1.2 In `pa8`, replace the two assertions on this stop with one that the hand-off prompt has no text on it (plugins/dev-pipeline/skills/run/run-pause-selftest.sh)
- [ ] 1.3 Remove `pa10`, `pa11` and the fake `build-pause-partial`; keep `LONG_PART` for `pa12` and correct the comments (plugins/dev-pipeline/skills/run/run-pause-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 1.4 Remove the prompt paragraph in both forms and the `paused: partial` branch of `pause_detail` (plugins/dev-pipeline/skills/run/run.sh)

## 2. Skill texts

- [ ] 2.1 Remove this reason from the exit table and the slug list (plugins/dev-pipeline/skills/run/SKILL.md)
- [ ] 2.2 Replace the paragraph on a postponed part with one sentence (plugins/dev-pipeline/skills/build/SKILL.md)
