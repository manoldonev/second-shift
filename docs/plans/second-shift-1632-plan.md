# Plan: the last 13 selftests lose their ticket ids

Every AC is exempt from a test of its own (D-14, D-15), so no task carries an AC id.

## 1. Sweep

- [ ] 1.1 Remove the ticket ids from the run-suite labels and comments (plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh, run-audit-selftest.sh, run-cases-selftest.sh, run-claim-selftest.sh, run-detach-selftest.sh, run-judge-selftest.sh, run-record-selftest.sh, run-selftest.sh, run-verdict-selftest.sh)
- [ ] 1.2 Remove the ticket ids from the tool suites (plugins/dev-pipeline/tools/config-lint-selftest.sh, lane-permission-hook-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh, plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh)

## 2. Random failures

- [ ] 2.1 Give grep the captured text as a here-string in the three checks (scripts/check-no-archeology-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest.sh)

## 3. Baseline and proof

- [ ] 3.1 Delete each debt row, or make it a data row with the remaining count and what the ids are (scripts/no-archeology-baseline.tsv)
- [ ] 3.2 Compare each suite with the record commit: the parsed form, the exit code, the number of result lines and the order of passes (throwaway script, never staged)
