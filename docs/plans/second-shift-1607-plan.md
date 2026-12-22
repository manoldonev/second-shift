# Plan: the lane writes as the operator

## 1. The config key

- [ ] 1.1 The committed config has no `tracker.bot`, the schema defines no such key, and the config passes config-lint (scripts/committed-config-selftest.sh) [AC-1]
- [ ] 1.2 config-lint rejects `tracker.bot` by name with the migration step, for each value, in the committed config and in the per-engineer file (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-3]
- [ ] 1.3 Drop the app-key exception of the parity suite (scripts/config-schema-parity-selftest.sh)
- [ ] 1.4 Remove the key from the schema and this repo's config, and reject it in config-lint (schema/second-shift.config.schema.json, .claude/second-shift.config.json, plugins/dev-pipeline/tools/config-lint.sh)

## 2. The lane

- [ ] 2.1 A scenario slice launches `run.sh` with an old config and a live wrapper: each write is the operator's, a Bot's marker and a Bot's verdict do not count, another extra key in the per-engineer file is refused, the round-2 build replies through plain `gh`, and the allowlists hold no wrapper (plugins/dev-pipeline/skills/run/run-operator-selftest.sh) [AC-2] [AC-3] [AC-4]
- [ ] 2.2 Move the bot cases of the other slices to plain `gh` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest.sh)
- [ ] 2.3 Remove the bot from the scheduler (plugins/dev-pipeline/skills/run/run.sh)

## 3. The shared tools

- [ ] 3.1 Only the account that `gh` writes as is the lane, in both comment filters (plugins/dev-pipeline/tools/minimize-verdicts-selftest.sh, plugins/dev-pipeline/tools/changed-lines-selftest.sh, plugins/dev-pipeline/tools/post-review-status-selftest.sh)
- [ ] 3.2 Drop the `Bot` arm and `GH_READ` (plugins/dev-pipeline/tools/minimize-verdicts.sh, plugins/dev-pipeline/tools/changed-lines.sh, plugins/review-toolkit/evals/review-replay-eval/lane-review.sh)

## 4. Skills and docs

- [ ] 4.1 The build, review, run and onboard skills use plain `gh` (plugins/dev-pipeline/skills, plugins/second-shift/skills/onboard/SKILL.md)
- [ ] 4.2 The migration note, and the docs that name the bot (docs/migrations/v2-to-v3.md, docs/config-schema.md, docs/onboarding.md, README.md)
