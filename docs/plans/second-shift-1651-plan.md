# Plan — a held approve restarts its failed CI jobs once

## 1. The harness

- [ ] 1.1 Teach the fake gh the workflow run object and the restart; by default a run is complete at attempt 1 and a restart fails again (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. The held approve

- [ ] 2.1 A restart that turns green ends the run approved, also when the run is first still going, and the run block says so (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-1]
- [ ] 2.2 A restart that fails again gives the next build the check with its new link and log (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-2]
- [ ] 2.3 A refused restart, a commit status and a restart past the limit each end approved with the check and the reason named (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-3]
- [ ] 2.4 No restart before an approve, one restart for a head, none on a relaunch (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-4]
- [ ] 2.5 An approve on a head with no failing check reads no run object and waits for nothing (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-5]
- [ ] 2.6 Mixed results, failed reads, a moved head, a check that turns red during the wait and a stop signal (plugins/dev-pipeline/skills/run/run-ci-selftest.sh)
- [ ] 2.7 Restart, wait and decide at the approve (plugins/dev-pipeline/skills/run/run.sh)

## 3. The texts

- [ ] 3.1 The scheduler's header, the skill's exit table and write list, the entry of RUN_LANE_TIMEOUT (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/SKILL.md, docs/config-schema.md)
