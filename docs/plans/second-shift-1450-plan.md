# Plan — a posted review-lead review carries no run metadata and no paperwork findings

## 1. Posted review body and inline comments

- [ ] 1.1 Selftest: the posted body starts with the attribution line, has no head, reason, join or machine line, and keeps the B/N ids; an emptied Notes heading is dropped (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-1]
- [ ] 1.2 Selftest: `[lane+blind] [Security]`, `[blind]` and `[Scope completeness]` post as `[Security]`, no tag and `[Completeness]`, in the body and inline (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-3]
- [ ] 1.3 Selftest: report.md keeps its head lines, the lane vs blind line and the machine line after a post (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-4]
- [ ] 1.4 Build the posted body and inline comments without run metadata, with pillar tags (plugins/review-toolkit/scripts/post-pending-review.sh)

## 2. Review-lead wording and the paperwork rule

- [ ] 2.1 Find a committed record from the added `<plansDir>/*-decisions.md` files; on a PR with none, raise no paperwork finding (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.2 Write plain-words `Not reviewed:` entries and reason lines, dimension tags, and the understandable-finding rule (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 2.3 On a PR with no record, the ticket's own out-of-scope wording satisfies an item, and the Fix asks for no deferral form (plugins/review-toolkit/agents/scope-completeness-reviewer.md)

## 3. Decision record

- [ ] 3.1 Record the build's choice for the join-written Summary line (docs/plans/second-shift-1450-decisions.md)
