# Plan: the selftest runner starts the longest suites first, and the slow-suite table is complete

## 1. The runner

- [ ] 1.1 Test --check-timings: a missing row at the limit, below twice the limit and at twice the limit, a suite with a row, and the two usage errors (tools/run-selftests-selftest.sh) [AC-1]
- [ ] 1.2 Test the start order at one job, the shard deal, the deal check, and a stale or malformed table under --full (tools/run-selftests-selftest.sh) [AC-2]
- [ ] 1.3 Order the hand-out and deal the shards by known seconds, and add --check-timings (tools/run-selftests.sh)
- [ ] 1.4 Write the rows of the table from the newest green CI run of main (tools/selftest-suite-timings.tsv)
- [ ] 1.5 Pass --check-timings in the ubuntu shards (.github/workflows/ci.yml)

## 2. Single cases on the record tree

- [ ] 2.1 Test that the committed config gives each run suite the cases runner, that the runner passes the selected case, and that testSupport names the library (scripts/committed-config-selftest.sh) [AC-3]
- [ ] 2.2 Add the testRunners entry and testSupport (.claude/second-shift.config.json)
- [ ] 2.3 Make the base port suite one case (plugins/dev-pipeline/skills/run/run-base-port-selftest.sh)

## 3. The two lints

- [ ] 3.1 Test that the committed lint command is red when either lint script is red (scripts/committed-config-selftest.sh) [AC-5]
- [ ] 3.2 Test that the fail-open lint does not read an ignored file (scripts/check-fail-open-shapes-selftest.sh) [AC-5]
- [ ] 3.3 Scan with git grep in a work tree (scripts/check-fail-open-shapes.sh)
- [ ] 3.4 Run both lints in the lint command and in the lint job (.claude/second-shift.config.json, .github/workflows/ci.yml)
- [ ] 3.5 Correct the comments that say CI has no such step (scripts/check-fail-open-shapes-selftest.sh, scripts/check-no-archeology-selftest.sh)

## 4. Docs

- [ ] 4.1 Describe the order, the deal and the timing check (docs/testing.md)
