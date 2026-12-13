# Task plan — a frame-compare skill compares Figma frames with the code and the running page

Every AC is exempt: the change is skill prose, and PM-1 measures it after the merge (D-10).

## 1. The skill

- [ ] 1.1 Write the frame-compare skill: invocation, readiness, frame inventory, head check, three-way comparison, crop pairs, chat report (plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 2. Shakedown

- [ ] 2.1 Add the served-module head check beside the stale-server row (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 2.2 Move shakedown's preflight steps into a shared `pr-preflight` skill that shakedown and frame-compare load by name (plugins/review-toolkit/skills/pr-preflight/SKILL.md, plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 3. Docs that name readers

- [ ] 3.1 Name frame-compare as a reader of `qa-context.md` and `design-tokens/*.md` (docs/extension-points.md)
- [ ] 3.2 List frame-compare in the plugin description and the consumer template (plugins/design-toolkit/.claude-plugin/plugin.json, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
