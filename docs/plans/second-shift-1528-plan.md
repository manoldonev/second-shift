# Plan — frame-compare's result labels need evidence, and its widths and overflow check are fixed

## 1. Verdict word count

- [ ] 1.1 Add a case: a `## Notes` that `- held back: ` lines take past 150 words passes, and the same words without the prefix fail with `Notes of 150 words or more` (plugins/dev-pipeline/tools/verdict-check-selftest.sh) [AC-2]
- [ ] 1.2 Leave `- held back: ` lines out of the Notes word count (plugins/dev-pipeline/tools/verdict-check.sh)
- [ ] 1.3 Add `- held back: ` lines to the not-counted list of the three `verdict-style` copies (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/run/run.sh, plugins/review-toolkit/skills/review-lead/SKILL.md)

## 2. frame-compare rules

- [ ] 2.1 Held-back lines and the widths line in the review's `### Design frames` topic (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.2 Prior art excludes the element the PR changes; `follows default` never holds back a token-bound value; `accepted` and `brand theme` need evidence (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.3 Widths quote their source; edge widths; one overflow script run on both paths; the call order; per-width overflow lines (plugins/design-toolkit/skills/frame-compare/SKILL.md)
