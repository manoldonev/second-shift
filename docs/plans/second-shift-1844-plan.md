# Task plan

## 1. The join

- [ ] 1.1 Cases: a report with an outsider draft, the two exits, the ticket quote, the Summary line, the withheld lines, the unreadable files, a report with none of the flags (plugins/dev-pipeline/tools/verdict-join-selftest.sh)
- [ ] 1.2 `--format report` takes the outsider flags and `--ticket-text`, writes the Summary line, and skips the tag when it reads the dimension (plugins/dev-pipeline/tools/verdict-join.sh)

## 2. The posted review

- [ ] 2.1 Case: a joined report with an outsider blocker posts without the tag (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 2.2 The posting script drops the tag (plugins/review-toolkit/scripts/post-pending-review.sh)

## 3. The rule on existing patterns

- [ ] 3.1 The one rule, and a pointer at each statement (plugins/review-toolkit/skills/reviewer-baseline/SKILL.md, plugins/review-toolkit/agents/security-reviewer.md, plugins/review-toolkit/agents/db-reviewer.md)
- [ ] 3.2 The definition, the lead's copy of the rule, and a pointer at each statement (plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md)
- [ ] 3.3 The criteria of the plain review (plugins/dev-pipeline/skills/run/plain-review.md)

## 4. The lane review

- [ ] 4.1 Copied code, nearby code and the search for similar cases (plugins/dev-pipeline/skills/review/SKILL.md)

## 5. review-lead

- [ ] 5.1 The outsider session, its retry and its failure, the exits, the search, the join, the visibility, the report lines and the pointers (plugins/review-toolkit/skills/review-lead/SKILL.md)

## 6. Docs

- [ ] 6.1 The maturity note, and review-lead without dev-pipeline (docs/extension-points.md, docs/namespaces.md)
