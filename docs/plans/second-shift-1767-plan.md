# Plan: a run no longer proves that a test fails without the change

## 1. The run

- [ ] 1.1 Add the case of a config with both ignored keys, move `cs6` and `cs7`, delete the cases of the removed checks (run-record-selftest.sh, run-audit-selftest.sh, run-selftest-lib.sh)
- [ ] 1.2 Delete the suites of the removed checks (run-cases-selftest.sh, run-judge-selftest.sh, run-junit-selftest.sh, plan-coverage-selftest.sh, slow-suites.txt)
- [ ] 1.3 Remove both checks, their prompt text and their slug, and log the ignored keys (run.sh, plan-coverage.sh)
- [ ] 1.4 Add the shared block on the test of each criterion, and drop the texts on the removed checks (build/SKILL.md, review/SKILL.md, run/SKILL.md)

## 2. The commit status

- [ ] 2.1 Delete the coverage cases (post-review-status-selftest.sh)
- [ ] 2.2 Drop the two record arguments (post-review-status.sh)

## 3. The config keys

- [ ] 3.1 Give both keys a value of a wrong shape, and check the `OK` line (config-lint-selftest.sh)
- [ ] 3.2 Accept any value of both keys and name them as ignored (config-lint.sh, both copies of second-shift.config.schema.json)
- [ ] 3.3 Remove both keys and the assertions on them (.claude/second-shift.config.json, committed-config-selftest.sh)

## 4. Onboarding and doctor

- [ ] 4.1 Delete the cases of the runner proposal (config-grill-selftest.sh, config-grill-jvm-selftest.sh, detect-selftest.sh, doctor-selftest.sh)
- [ ] 4.2 Remove the runner proposal and what only it reads (config-grill.sh, detect.sh, doctor.sh, onboard/SKILL.md)

## 5. Intake and docs

- [ ] 5.1 Drop the two line forms that only the removed checks read (receipt.md, interviewing-baseline/SKILL.md, implementability-probe.md, ledger-lint.sh)
- [ ] 5.2 Update the guides and the migration note (config-schema.md, onboarding.md, extending.md, testing.md, migrations/README.md, CLAUDE.md)
