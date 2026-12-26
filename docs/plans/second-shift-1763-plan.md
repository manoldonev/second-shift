# Task plan

## 1. The review benchmark

- [ ] 1.1 Keep the result-row helper as a line of `result_row` and drop the load by path (plugins/review-toolkit/evals/review-replay-eval/replay.py)
- [ ] 1.2 Delete the benchmark and the helper kit (plugins/review-toolkit/evals/code-review-bench-eval, plugins/review-toolkit/evals/agent-eval-kit)
- [ ] 1.3 Drop the marker pattern from the prompt check (plugins/dev-pipeline/skills/run/run-pass1-selftest.sh)
- [ ] 1.4 Drop the two markers and the code that strips them (plugins/dev-pipeline/skills/run/pass-1-review.md, plugins/dev-pipeline/tools/plain-review.sh)
- [ ] 1.5 Drop the release checklist item, the docs and the other mentions (scripts/derive-release.sh, docs/releasing.md, docs/testing.md, tools/slow-suites.txt, plugins/dev-pipeline/tools/verdict-join-selftest.sh)

## 2. The two intake evals

- [ ] 2.1 Drop their rows, check kinds and test repo files (plugins/intake-toolkit/evals/scaffold-selftest.sh)
- [ ] 2.2 Delete the evals (plugins/intake-toolkit/evals/implementability-probe-eval, plugins/intake-toolkit/evals/receipt-provenance-eval)

## 3. The issue forms and the doctor report

- [ ] 3.1 Delete the forms, their selftest and their CI step (.github/ISSUE_TEMPLATE, tests/issue-forms-selftest.sh, .github/workflows/ci.yml)
- [ ] 3.2 Drop the report cases and their fixture (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-fixtures/config-with-secret.json)
- [ ] 3.3 Drop the report mode (plugins/second-shift/skills/doctor/tools/doctor.sh)
- [ ] 3.4 Drop the texts on the report (plugins/second-shift/skills/doctor/SKILL.md, plugins/second-shift/README.md, docs/privacy.md, docs/extension-points.md, plugins/review-toolkit/scripts/check-review-context-sections.sh)
