# Plan — outsider questions at intake

## 1. The messages on a late answer (AC-14)

- [x] 1.1 Extend the pause case: the detail says that a link alone does not count for an answer that lets an outsider do something (`plugins/dev-pipeline/skills/run/run-pause-selftest.sh`)
- [x] 1.2 Extend case hl8: the refusal line says it too, and reaches the next build uncut (`plugins/dev-pipeline/skills/run/run-record-selftest.sh`)
- [x] 1.3 Reword both messages (`plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/tools/record-changes.sh`)

## 2. One definition in two plugins (D-10)

- [x] 2.1 Add the block `outsider-definition` to the list and the order of the suite (`plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh`)
- [x] 2.2 Split the block in the review skill and print both parts (`plugins/dev-pipeline/skills/review/SKILL.md`, `plugins/dev-pipeline/skills/run/run.sh`)

## 3. The intake rule (AC-7, AC-8, AC-10: exempt, instruction text)

- [x] 3.1 The new section with the second copy of the definition (`plugins/intake-toolkit/skills/intake/interview.md`)
- [x] 3.2 The third exception and the `Explore:` line (`plugins/intake-toolkit/skills/intake/explore.md`)
- [x] 3.3 The criterion, the receipt that waits for an answer and the hand-off (`plugins/intake-toolkit/skills/intake/receipt.md`)
- [x] 3.4 Rules 1, 3, 5 and 6, and the edit without a departure (`plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md`)
- [x] 3.5 The departure stands on the answer about the protection, never on the refusal (`plugins/intake-toolkit/skills/intake/receipt.md`, `plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md`)
