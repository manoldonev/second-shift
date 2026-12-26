# Plan — fewer receipt rules, one text of the contract, no workflow for a single agent

## 1. The receipt lint

- [x] 1.1 Reduce the cases to the kept refusals, delete the v5 fixture (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh)
- [x] 1.2 Remove the tally, link, tag, cell and step-order checks and the v5 form row (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)
- [x] 1.3 Cut the header to about 13 lines (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh)

## 2. One text of the contract

- [x] 2.1 Say what the lint checks and does not check, drop the pre-v5 paragraph and the v5 row, take over rules only the old header states (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md)
- [x] 2.2 Remove the grammar that the baseline also holds (plugins/intake-toolkit/skills/intake/receipt.md)

## 3. The plan-mode hook

- [x] 3.1 Remove the search cases, expect the warning on a payload with no plan (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh)
- [x] 3.2 Remove the search (plugins/intake-toolkit/hooks/exitplan-ledger-gate.sh)

## 4. No workflow for a single agent

- [x] 4.1 Remove the script's cases and fixtures (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs, plugins/review-toolkit/scripts/text-contract-selftest.sh, scripts/check-model-tiers-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 4.2 Delete the script and its readers (plugins/review-toolkit/workflows/intake-review.mjs, plugins/review-toolkit/workflows/code-review.mjs, scripts/check-model-tiers.sh, plugins/second-shift/skills/doctor/tools/doctor.sh)
- [x] 4.3 Dispatch both agents with the Task tool (plugins/intake-toolkit/skills/intake/requirements.md, plugins/intake-toolkit/skills/intake/split.md)
- [x] 4.4 Correct the texts that name the script (docs/namespaces.md, docs/testing.md, plugins/review-toolkit/model-tiering.md, plugins/review-toolkit/skills/reviewer-baseline/SKILL.md, plugins/review-toolkit/agents/spec-reviewer.md, plugins/review-toolkit/agents/codebase-explorer.md, scripts/check-emit-deadline.sh, plugins/review-toolkit/workflows/intake-fanout.mjs)

## 5. The brief of the Split stage

- [x] 5.1 Replace Step 1 with two sentences and remove every reader (plugins/intake-toolkit/skills/intake/split.md, plugins/intake-toolkit/skills/intake/SKILL.md, plugins/intake-toolkit/skills/intake/explore.md, plugins/intake-toolkit/skills/intake/interview.md, plugins/intake-toolkit/skills/intake/requirements.md, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md, plugins/intake-toolkit/skills/plan-interview/SKILL.md, plugins/review-toolkit/agents/plan-reviewer.md)

## 6. Release text

- [x] 6.1 Add the migration bullet for the model settings (docs/migrations/README.md)
