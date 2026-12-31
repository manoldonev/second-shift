# Plan — a change that runs code gets the outsider questions

## 1. The sign

- [ ] 1.1 Test: each kind of AC-1 gives exit 0 and a `run <path>` line, and each case of AC-2 gives none (plugins/dev-pipeline/tools/outsider-signals-selftest.sh)
- [ ] 1.2 The `run` sign, with the compare of the parsed `package.json` (plugins/dev-pipeline/tools/outsider-signals.sh)

## 2. The diff of the outsider session

- [ ] 2.1 Test: `plain-review.sh run` with the outsider prompt shows the agent files in the diff alone, and hides records, plans and loose text documents; the plain review and pass 1 show none of them (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [ ] 2.2 Test: the same from `run.sh` (plugins/dev-pipeline/skills/run/run-outsider-selftest.sh)
- [ ] 2.3 The prompt header asks for the agent files, and `diff` and `run` read it (plugins/dev-pipeline/tools/plain-review.sh, plugins/dev-pipeline/skills/run/outsider-review.md)
- [ ] 2.4 `run.sh` gives the outsider session that diff (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.5 Correct the expectations of scenarios that now start an outsider session, D-17 (plugins/dev-pipeline/skills/run/run-*-selftest.sh)

## 3. The review texts

- [ ] 3.1 The questions, the data rule and the blocker rule in the outsider prompt (plugins/dev-pipeline/skills/run/outsider-review.md)
- [ ] 3.2 The seventh way in the three copies of `outsider-definition` (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md, plugins/intake-toolkit/skills/intake/interview.md)
- [ ] 3.3 The blocker rule, the risk text and the two scope lines (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md, plugins/review-toolkit/agents/security-reviewer.md, plugins/review-toolkit/skills/reviewer-baseline/SKILL.md)
- [ ] 3.4 The question before the checkout (plugins/dev-pipeline/skills/review/SKILL.md)

## 4. Intake and verify

- [ ] 4.1 The three questions, the two operator questions and the acceptance row (plugins/intake-toolkit/skills/intake/interview.md, and the files that count or cite its questions)
- [ ] 4.2 The red team part and the new heading of the code reader's map (plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/review-toolkit/agents/shakedown-code-reader.md)

## 5. Docs

- [ ] 5.1 Name the new kinds where the outsider session is described (docs/inventory.md, README.md, plugins/dev-pipeline/skills/run/SKILL.md)
