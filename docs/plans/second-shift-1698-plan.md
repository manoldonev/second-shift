# Plan: the `run.sh` suites keep only the cases that guard something

## 1. Hand over what only a deleted case checks

- [ ] 1.1 Move `nr1` into the verdict suite (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh)
- [ ] 1.2 Check the empty blind review sentence in `j4` and the full `<blind>` draft in `j2` (plugins/dev-pipeline/skills/run/run-joined-selftest.sh)
- [ ] 1.3 Check the exit codes and slugs of the cut cases on launches that stay (plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [ ] 1.4 Write a two-case example suite for the `cases` command (scripts/committed-config-selftest.sh)

## 2. Try the guards

- [ ] 2.1 Break each guarded line of a duplicate and see the case that stays fail; all pass on the real `run.sh` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::w1n, plugins/dev-pipeline/skills/run/run-claim-selftest.sh::w1d, plugins/dev-pipeline/skills/run/run-rows-selftest.sh::rh, plugins/dev-pipeline/skills/run/run-record-selftest.sh::ae2, plugins/dev-pipeline/skills/run/run-audit-selftest.sh::ar4, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::cs6, plugins/dev-pipeline/skills/run/run-selftest.sh::ho9, plugins/dev-pipeline/skills/run/run-joined-selftest.sh::j8v) [AC-2]

## 3. Make the cuts

- [ ] 3.1 Delete the four suites and the time row of one of them (plugins/dev-pipeline/skills/run/run-base-port-selftest.sh, plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh, plugins/dev-pipeline/skills/run/run-drop-quote-selftest.sh, plugins/dev-pipeline/skills/run/run-norows-selftest.sh, tools/selftest-suite-timings.tsv)
- [ ] 3.2 Cut and merge the listed cases, and fill the Cuts table with each one (plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/skills/run/run-audit-selftest.sh, plugins/dev-pipeline/skills/run/run-claim-selftest.sh, plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh, plugins/dev-pipeline/skills/run/run-judge-selftest.sh, plugins/dev-pipeline/skills/run/run-ci-selftest.sh)

## Cuts

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |

## Guards

| Broken line in `run.sh` | Cut it proves | Case that failed |
| --- | --- | --- |
