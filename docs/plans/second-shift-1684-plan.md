# Plan

## 1. The scheduler does not repeat a suite

- [ ] 1.1 The runner prints one result line per suite with a verdict, after all replayed output (tools/run-selftests-selftest.sh) [AC-4]
- [ ] 1.2 A record check with a result line runs no second time, a failed line keeps the round red, and other checks run (plugins/dev-pipeline/skills/run/run-cases-selftest.sh::cs6, plugins/dev-pipeline/skills/run/run-cases-selftest.sh::cs7) [AC-4]
- [ ] 1.3 Print the result lines (tools/run-selftests.sh)
- [ ] 1.4 Read the result lines and copy the result into the check log (plugins/dev-pipeline/skills/run/run.sh)

## 2. The build runs one test file

- [ ] 2.1 The build prompt lists the globs and commands, the session is granted them, a red file is reproduced with its command, and a handoff prompt has only the list (plugins/dev-pipeline/skills/run/run-cases-selftest.sh::cs8, plugins/dev-pipeline/skills/run/run-cases-selftest.sh::cs9) [AC-7]
- [ ] 2.2 Without an exit or cases entry the prompt and the grants stay as they are (plugins/dev-pipeline/skills/run/run-cases-selftest.sh)
- [ ] 2.3 Write the prompt text and the grants (plugins/dev-pipeline/skills/run/run.sh)

## 3. Docs

- [ ] 3.1 State the result line and the granted commands (docs/testing.md, docs/config-schema.md)
- [ ] 3.2 Correct the Verification section (CLAUDE.md)
