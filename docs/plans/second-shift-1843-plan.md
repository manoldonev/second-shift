# Task plan

## 1. Risk level

- [ ] 1.1 Cases: `critical` is written, stays on the PR and outranks `high` (plugins/dev-pipeline/tools/post-risk-level-selftest.sh)
- [ ] 1.2 Add `critical` to the risk writer (plugins/dev-pipeline/tools/post-risk-level.sh)

## 2. Signs of a change that an outsider can use

- [ ] 2.1 Cases: the six ways, a removed guard, a moved route, a renamed route file, a new field in a present controller, a harmless diff, docs, tests and lock files, a hostile git config, exit 2 (plugins/dev-pipeline/tools/outsider-signals-selftest.sh)
- [ ] 2.2 The script (plugins/dev-pipeline/tools/outsider-signals.sh)

## 3. Join

- [ ] 3.1 Cases: first place, own entry, add-back, the two exits, a useless protection, the level, the withheld lines, exit 2 (plugins/dev-pipeline/tools/verdict-join-selftest.sh)
- [ ] 3.2 The four flags (plugins/dev-pipeline/tools/verdict-join.sh)
- [ ] 3.3 Case: an old-leak line is outside the word limit (plugins/dev-pipeline/tools/verdict-check-selftest.sh)
- [ ] 3.4 Leave the line out of the count (plugins/dev-pipeline/tools/verdict-check.sh)

## 4. Scheduler

- [ ] 4.1 Cases: a flagged and an unflagged PR, the second try, `outsider-unbound`, the level from the joined verdict, old leaks on a private and on a public repo (plugins/dev-pipeline/skills/run/run-outsider-selftest.sh, run-selftest-lib.sh)
- [ ] 4.2 The third blind session, its retry and its stop, the joined level and the local lines (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 4.3 The session's prompt (plugins/dev-pipeline/skills/run/outsider-review.md)

## 5. Rules and docs

- [ ] 5.1 The definition, the blocking rules and the manual path (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 5.2 An old-leak line is no work for the build (plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 5.3 The sessions, the slug and the labels (plugins/dev-pipeline/skills/run/SKILL.md, README.md, docs/inventory.md, docs/team-rollout.md, docs/config-schema.md)
