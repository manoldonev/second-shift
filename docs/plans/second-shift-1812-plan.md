# Task plan

No test task: every acceptance criterion is exempt from a test, because each one is the text of a prompt.

## 1. Pass 1

- [x] 1.1 Report a completeness or correctness problem only when the change is incorrect as it stands (plugins/dev-pipeline/skills/run/pass-1-review.md) [AC-1]
- [x] 1.2 Report a missing test only when a criterion about new behavior has no test that would fail without it (plugins/dev-pipeline/skills/run/pass-1-review.md) [AC-2]

## 2. The review session

- [x] 2.1 Use the same rule on tests in the criterion block (plugins/dev-pipeline/skills/review/SKILL.md) [AC-2]
- [x] 2.2 Drop a starting finding that is too small, with a quote, and name what is never dropped (plugins/dev-pipeline/skills/review/SKILL.md) [AC-3, AC-4]
- [x] 2.3 Name a finding that is too small in the verdict grammar of the dropped line, and in the comment of the join (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/tools/verdict-join.sh) [AC-3]
- [x] 2.4 Do not raise a dropped finding again in a later review (plugins/dev-pipeline/skills/review/SKILL.md) [AC-5]

## 3. Checks

- [x] 3.1 Run the present suites that read the changed text (plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh, run-pass1-selftest.sh, run-record-selftest.sh, plugins/dev-pipeline/tools/verdict-join-selftest.sh)
