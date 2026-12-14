# Plan — the pause-and-ask check covers every head provenance but deferred and user-answered

## 1. Lockstep checker

- [ ] 1.1 Selftest cases: a one-token subset literal passes, an absent one-token reds, and a copy of `ledger-lint.sh` with `verdict-check.sh` reds on the pause anchor when a pause token is renamed on either side (scripts/check-lockstep-pairs-selftest.sh) [AC-3]
- [ ] 1.2 Accept a one-token single-quoted literal on a `subset` site (scripts/check-lockstep-pairs.sh)

## 2. verdict-check.sh

- [ ] 2.1 Generate the 24-case pause matrix (five provenance values and a deleted row × approve and needs-work × violated and departed), assert each exit and pause rule line, and stop the old pause case from writing its body over its head record (plugins/dev-pipeline/tools/verdict-check-selftest.sh) [AC-1] [AC-2] [AC-4]
- [ ] 2.2 Score `violated` required for a pause row whose head provenance is neither `deferred` nor `user-answered`, deleted rows included; rename the failure line; read the pause tokens from subset lockstep literals (plugins/dev-pipeline/tools/verdict-check.sh)
- [ ] 2.3 Mark `PROVENANCE_ENUM` and `DISPOSITION_ENUM` as the superset sites and correct the single-sited comments (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)

## 3. Review rule and run scenario

- [ ] 3.1 A pa4 twin: the fake build deletes the parked D-2, the fake review approves, the run ends `review-unbound` with the renamed rule and no status; pa4 expects the renamed rule (plugins/dev-pipeline/skills/run/run-pause-selftest.sh) [AC-6]
- [ ] 3.2 Add the fake build step that deletes the parked row (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 3.3 Widen the `review-pause-and-ask` rule text in both copies (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
