# Plan — a change that runs code gets the outsider questions

## 1. The sign

- [x] 1.1 Test: each kind of AC-1 gives exit 0 and a `run <path>` line, and each case of AC-2 gives none (plugins/dev-pipeline/tools/outsider-signals-selftest.sh)
- [x] 1.2 The `run` sign, with the compare of the parsed `package.json` (plugins/dev-pipeline/tools/outsider-signals.sh)

## 2. The diff of the outsider session

- [x] 2.1 Test: `plain-review.sh run` with the outsider prompt shows the agent files in the diff alone, and hides records, plans and loose text documents; the plain review and pass 1 show none of them (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 2.2 Test: the same from `run.sh` (plugins/dev-pipeline/skills/run/run-outsider-selftest.sh)
- [x] 2.3 The prompt header asks for the agent files, and `diff` and `run` read it (plugins/dev-pipeline/tools/plain-review.sh, plugins/dev-pipeline/skills/run/outsider-review.md)
- [x] 2.4 `run.sh` gives the outsider session that diff (plugins/dev-pipeline/skills/run/run.sh)
- [x] 2.5 Correct the expectations of scenarios that now start an outsider session, D-17 (plugins/dev-pipeline/skills/run/run-*-selftest.sh)

## 3. The review texts

- [x] 3.1 The questions, the data rule and the blocker rule in the outsider prompt (plugins/dev-pipeline/skills/run/outsider-review.md)
- [x] 3.2 The seventh way in the three copies of `outsider-definition` (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md, plugins/intake-toolkit/skills/intake/interview.md)
- [x] 3.3 The blocker rule, the risk text and the two scope lines (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md, plugins/review-toolkit/agents/security-reviewer.md, plugins/review-toolkit/skills/reviewer-baseline/SKILL.md)
- [x] 3.4 The question before the checkout (plugins/dev-pipeline/skills/review/SKILL.md)

## 4. Intake and verify

- [x] 4.1 The three questions, the two operator questions and the acceptance row (plugins/intake-toolkit/skills/intake/interview.md, and the files that count or cite its questions)
- [x] 4.2 The red team part and the new heading of the code reader's map (plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/review-toolkit/agents/shakedown-code-reader.md)

## 5. Docs

- [x] 5.1 Name the new kinds where the outsider session is described (docs/inventory.md, README.md, plugins/dev-pipeline/skills/run/SKILL.md)

## 6. Review findings

- [x] 6.1 Test: a `.gitattributes` of the PR hides no change from the outsider prompt (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 6.2 The outsider's diff shows each text file as text, D-22 (plugins/dev-pipeline/tools/plain-review.sh, plugins/dev-pipeline/skills/run/outsider-review.md)
- [x] 6.3 The question before the checkout follows links and loaded files, D-21 (plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 6.4 The Receipt writes the safe option into the ticket, D-20 (plugins/intake-toolkit/skills/intake/receipt.md, and the texts that cite it)
- [x] 6.5 No text that the PR controls enters a shell command before the checkout question (plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 6.6 The red team part finds outsider findings in posted reviews, D-13 (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [x] 6.7 Test: a file that the base branch marks binary stays one line, and a renamed agent file is shown in full (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 6.8 The attributes of the merge base decide, and agent files are listed without renames, D-22 (plugins/dev-pipeline/tools/plain-review.sh, plugins/dev-pipeline/skills/run/outsider-review.md)
- [x] 6.9 The checkout question goes one step deep, as AC-8 now says, D-21 (plugins/dev-pipeline/skills/review/SKILL.md)
