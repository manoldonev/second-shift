# Task plan: frame-compare reads the page facts in one call per width

## 1. The page script

- [ ] 1.1 Write the suite that runs the real script with a small fake window: the table of one `read` call, each comparison result, the width cases, an overflow row, the focus rows and the collected hover values (plugins/design-toolkit/skills/frame-compare/page-facts-selftest.sh) [AC-1] [AC-3]
- [ ] 1.2 Write the page script with `load`, `read`, `aim` and `hovered`, and move `overflowCheck` into it with its logic unchanged (plugins/design-toolkit/skills/frame-compare/page-facts.js)

## 2. The skill text

- [ ] 2.1 Add the frame facts table, the paste and the calls, and the meaning of each result; remove the rules that the script carries out (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.2 Align the crop steps, the report and the held-back rules with the script's results (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.3 Say that a token difference with its proof is a held-back line and does not block (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md)
