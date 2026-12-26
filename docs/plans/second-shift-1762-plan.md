# Plan: drop the checks on our own bash and prose

## 1. Ticket-id check

- [ ] 1.1 Rewrite the suite for added lines, old ids, skipped paths and an unreadable base (scripts/check-no-archeology-selftest.sh)
- [ ] 1.2 Rewrite the check to read only the lines that a branch adds, and delete its baseline (scripts/check-no-archeology.sh, scripts/no-archeology-baseline.tsv)
- [ ] 1.3 Move its CI step from the lint job to the pr-gates job (.github/workflows/ci.yml)

## 2. Lockstep checker

- [ ] 2.1 Reduce the suite to the rules that stay (scripts/check-lockstep-pairs-selftest.sh)
- [ ] 2.2 Reduce the checker to a plain comparison (scripts/check-lockstep-pairs.sh)

## 3. Checks that go

- [ ] 3.1 Delete the fail-open lint, its suite, its table, its CI step and its place in the lint command (scripts/check-fail-open-shapes.sh, .github/workflows/ci.yml, .claude/second-shift.config.json)
- [ ] 3.2 Delete the check for model names in eval files, its suite and its CI step (scripts/check-eval-model-identity.sh, .github/workflows/ci.yml)
- [ ] 3.3 Remove the workflow permission rules and their samples (scripts/check-workflows-selftest.sh)
- [ ] 3.4 Remove the assertions about things that are gone (scripts/committed-config-selftest.sh)

## 4. Text

- [ ] 4.1 Correct each place that names a removed check (CLAUDE.md, docs/testing.md, docs/pipeline-manifesto.md)
- [ ] 4.2 Remove the script's name from the bench eval (plugins/review-toolkit/evals/code-review-bench-eval/README.md, plugins/review-toolkit/evals/code-review-bench-eval/check-data.sh)
