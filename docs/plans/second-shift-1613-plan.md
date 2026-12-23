# Plan — delete the bot tools

Every criterion is exempt from a test in the record. The commands under the record's `## Checks` prove them.

## 1. Tools

- [ ] 1.1 Drop the wrapper from case (p9) and keep its other proofs (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 1.2 Drop the tool name from the patterns of case (o1) (plugins/dev-pipeline/skills/run/run-operator-selftest.sh)
- [ ] 1.3 Drop the reference to the deleted suite from the header comment (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh)
- [ ] 1.4 Delete the four scripts and their three suites, and their baseline rows (plugins/dev-pipeline/tools, scripts/no-archeology-baseline.tsv)

## 2. Callers

- [ ] 2.1 Intake writes with plain gh, and prints the command when a write fails (plugins/intake-toolkit/skills/intake/split.md, plugins/intake-toolkit/skills/intake/receipt.md)
- [ ] 2.2 design-faithful commits with plain git commit, and says what a denied commit needs (plugins/design-toolkit/skills/design-faithful/SKILL.md, plugins/design-toolkit/agents/design-faithful.md)
- [ ] 2.3 Remove the words on the tool and keep the rules beside them (plugins/design-toolkit/skills/frame-compare/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md)

## 3. Hook texts

- [ ] 3.1 Name the second matcher by its form, git -c (plugins/dev-pipeline/hooks/hooks.json, plugins/review-toolkit/hooks/hooks.json)

## 4. Docs

- [ ] 4.1 Correct each mention of a deleted tool (docs/namespaces.md, docs/config-schema.md, schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/github/README.md, plugins/second-shift/templates/consumer/second-shift-unclaim.sh)
- [ ] 4.2 Correct the hook line and the tool list in both copies (.claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
- [ ] 4.3 Extend the tracker.bot section of the migration note (docs/migrations/v2-to-v3.md)
