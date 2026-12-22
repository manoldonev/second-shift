# Plan — intake reads the session's current checkout

## 1. Workflows

- [ ] 1.1 The fan-out grounding case asserts the working-directory line and the read-only line for the lens writer and every lens, with and without checkouts (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs) [AC-3]
- [ ] 1.2 Remove the read-surface case of the intake review (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)
- [ ] 1.3 Remove the parameter from the fan-out and always send both lines (plugins/review-toolkit/workflows/intake-fanout.mjs)
- [ ] 1.4 Remove the parameter and its preamble from the intake review (plugins/review-toolkit/workflows/intake-review.mjs)

## 2. Intake text

- [ ] 2.1 Say what the agents read and define probeDir (plugins/intake-toolkit/skills/intake/explore.md)
- [ ] 2.2 Say what the agents read (plugins/intake-toolkit/skills/intake/split.md)
