# Plan — a small test runner, macOS tests at night only, no install-topology check

## 1. The runner

- [ ] 1.1 Rewrite the runner's suite as a short set of cases on fixture trees (tools/run-selftests-selftest.sh)
- [ ] 1.2 Rewrite the runner as one short script with an inline worker (tools/run-selftests.sh)
- [ ] 1.3 Replace the timing table with a plain list of slow suites (tools/slow-suites.txt, tools/selftest-suite-timings.tsv)

## 2. The workflows

- [ ] 2.1 Remove the cases of the macOS aggregate, of the install-topology report and of its guard (scripts/check-workflows-selftest.sh)
- [ ] 2.2 Remove the macOS jobs, the exclusion and the timing check from CI (.github/workflows/ci.yml)
- [ ] 2.3 Remove the exclusion, the lockstep markers and the release sentence from the nightly sweep (.github/workflows/nightly-guards.yml)
- [ ] 2.4 Delete the install-topology check and its workflow (tools/install-topology-selftest.sh, .github/workflows/install-topology.yml)

## 3. Config, comments and docs

- [ ] 3.1 Remove the exclusion from the configured test command and the recipe (.claude/second-shift.config.json, CLAUDE.md)
- [ ] 3.2 Remove the sentences that name the deleted check (plugins/dev-pipeline/tools/config-lint-selftest.sh, plugins/review-toolkit/scripts/check-emit-deadline-selftest.sh, plugins/review-toolkit/scripts/check-emit-deadline.sh, plugins/review-toolkit/scripts/check-review-context-sections-selftest.sh)
- [ ] 3.3 Shorten the sweep docs and remove the macOS step of a release (docs/testing.md, docs/releasing.md)
