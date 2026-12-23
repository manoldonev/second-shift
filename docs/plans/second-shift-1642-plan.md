# Task plan: a review reads a sibling repo at the branch that qa-context.md names

## 1. The review prompt

- [ ] 1.1 Case (dr1) expects the named branch, the default branch for a repo without one, the branch and sha in a quote, and both fallbacks (plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4]
- [ ] 1.2 Case (dq1) expects a dropped line to quote the sibling at its branch and sha (plugins/dev-pipeline/skills/run/run-drop-quote-selftest.sh) [AC-3] [AC-4]
- [ ] 1.3 Change both copies of the review-dependency-read block (plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md)

## 2. The other readers

- [ ] 2.1 State the same choice of branch for a reviewer seat, without a fetch (plugins/review-toolkit/skills/reviewer-baseline/SKILL.md)
- [ ] 2.2 Read prior art at the named branch, in its own run and inside a review (plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 3. Documentation

- [ ] 3.1 Document the (branch: name) form (docs/extension-points.md)
