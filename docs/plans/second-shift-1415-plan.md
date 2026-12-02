# Plan — the CI word leaves out the run's own review status

## 1. Fake gh

- [ ] 1.1 The fake gh's `pr checks` arm also returns each posted commit status, the latest post per context, named by its context with an upper-case state (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. The CI word

- [ ] 2.1 A needs-work run and an approved run whose only check is their own `second-shift/review` status write `CI none` in the run block, and a failing status of another context still reads red (plugins/dev-pipeline/skills/run/run-ci-selftest.sh) [AC-1] [AC-2]
- [ ] 2.2 `ci_status` drops the entries named `$STATUS_CONTEXT` before it classifies the rest (plugins/dev-pipeline/skills/run/run.sh)
