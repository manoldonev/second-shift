# Task plan: share repeated instructions inside a plugin

## 1. The prompts of run.sh

- [ ] 1.1 A run from a cached copy sends the edited blocks of its own skills, and refuses a damaged block (plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh) [AC-1] [AC-2] [AC-5]
- [ ] 1.2 The review and build skills mark their blocks, and `build-reply` is one line (plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 1.3 `shared_text` replaces the eleven here-documents, with `env-shared-text` before the claim and at each prompt (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.4 The prompt hash covers the review skill (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh)
- [ ] 1.5 The replay kit stops on an unreadable block (plugins/review-toolkit/evals/review-replay-eval/lane-review.sh, plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh)

## 2. The design reviewers

- [ ] 2.1 The frontmatter check refuses an agent skill that cannot be preloaded (scripts/check-frontmatter-selftest.sh) [AC-3]
- [ ] 2.2 The rule itself (scripts/check-frontmatter.sh)
- [ ] 2.3 The new skill holds the shared text of the two plan reviewers (plugins/design-toolkit/skills/translation-plan-review/SKILL.md, plugins/design-toolkit/agents/design-faithful-plan-reviewer.md, plugins/design-toolkit/agents/figma-faithful-plan-reviewer.md)
- [ ] 2.4 `library-conformance` holds the shared severity rule (plugins/design-toolkit/skills/library-conformance/SKILL.md, plugins/design-toolkit/agents/design-faithful-reviewer.md, plugins/design-toolkit/agents/figma-faithful-reviewer.md)

## 3. The remaining copies

- [ ] 3.1 In a copy of the real tree run.sh is no site, and a changed copy of `verdict-style` is caught (scripts/check-lockstep-pairs-selftest.sh) [AC-4]
- [ ] 3.2 The reasons for the groups that stay (docs/testing.md)
- [ ] 3.3 The lists that name the design skills (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, plugins/design-toolkit/.claude-plugin/plugin.json)
