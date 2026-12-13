# Plan — run.sh starts the servers a render needs and stops only what it started

## 1. Servers in run.sh

- [ ] 1.1 Selftest: a run whose record has RS-n rows starts each configured server with `{port}` and `{envFile}` substituted, on the first free port of its range, copies `envTemplate` when `envFile` is missing, and names each server's URLs in the build and review prompts; with both env files missing it refuses before the claim (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-1]
- [ ] 1.2 Selftest: a listener on a server's port outside the group run.sh started ends the run `env-not-ready` before the smoke, and that listener is neither reused nor killed (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-2]
- [ ] 1.3 Selftest: a terminal exit and a TERM to the run each stop the started group while a listener outside it stays up; after the claim a recorded live group whose leader start time and command match is stopped, and a mismatched one is left running (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-3]
- [ ] 1.4 Selftest: a `--handoff` run ends `build-handoff` and starts no server, even with its env file missing (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-4]
- [ ] 1.5 run.sh: read `design.liveRender.servers`; the env-file check and template copy before the claim; `env-lsof`; the stale-group stop after the claim; start, readiness and ownership checks; the group record at `run-<issue>/servers`; the check before the smoke and before each review; the stop from `terminal()` and the HUP/INT/TERM traps; the server lines in the build and review prompts (plugins/dev-pipeline/skills/run/run.sh)

## 2. Config surfaces

- [ ] 2.1 Selftests: config-lint refuses a `servers` entry with no `{port}` in `start` or `readyUrl`, an invalid range, a duplicate name or an `envTemplate` without `envFile`; doctor reports a missing `envFile` with no `envTemplate`; the grill notes `readyProbe` with no `servers` (plugins/dev-pipeline/tools/config-lint-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh, plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-5]
- [ ] 2.2 The schema entry, config-lint, check-config-shadowing, doctor, the grill note and the schema-parity overrides (schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/config-lint.sh, plugins/dev-pipeline/tools/check-config-shadowing.sh, plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/second-shift/skills/onboard/tools/config-grill.sh, scripts/config-schema-parity-selftest.sh)
- [ ] 2.3 Docs: the `servers` key in docs/live-render.md and docs/config-schema.md (docs/live-render.md, docs/config-schema.md)
