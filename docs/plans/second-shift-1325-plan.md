# Plan — Design frames rows name their Figma file

## 1. The frames-unlocatable reason

- [ ] 1.1 verdict-check passes a needs-work with line 3 `reason: frames-unlocatable` and fails an approve that carries it (plugins/dev-pipeline/tools/verdict-check-selftest.sh) [AC-8]
- [ ] 1.2 verdict-check accepts the new line-3 reason (plugins/dev-pipeline/tools/verdict-check.sh)
- [ ] 1.3 a review that posts `reason: frames-unlocatable` ends the run env-not-ready with no new build, and the stop message names both causes, the link or access fix and --resume (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh) [AC-7]
- [ ] 1.4 the scheduler's reason case stops on the new reason, and the fake review can post it (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. The figma-family prompts

- [ ] 2.1 on a figma and an unset-provider record with RS rows, the build prompt carries the frame-cell rule and the skip-and-name rule, and the review prompt carries the frame-cell rule and the frames-unlocatable stop; on a claude-design record neither prompt carries them (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-4] [AC-5] [AC-6]
- [ ] 2.2 the figma build sequence line and a figma-gated review line state the rule (plugins/dev-pipeline/skills/run/run.sh)

## 3. The lint accepts a URL cell

- [ ] 3.1 ledger-lint --receipt accepts Design frames rows with a figma.com node URL and a branch URL in the frame cell; the bare-id fixture still passes (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-11]

## 4. The prose readers

- [ ] 4.1 the schema example and text, the receipt guidance and live-render.md state the URL form (plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md, plugins/intake-toolkit/skills/intake/receipt.md, docs/live-render.md)
- [ ] 4.2 the manual review's step 7 carries the frame-cell rule and the stop, and both verdict-grammar copies list the new reason (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/run/run.sh)
- [ ] 4.3 figma-faithful step 1 takes the frame from the record row first and asks only as the fallback (plugins/design-toolkit/skills/figma-faithful/SKILL.md)
