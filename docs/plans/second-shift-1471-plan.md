# Plan — the posted review-lead review keeps the hidden machine line

## 1. Tests

- [ ] 1.1 Selftest: a joined report with an `@`-scoped path and an other-comments count posts its machine line last, after one blank line, without `by_author`, every other byte the report's, and with no `## Notes` heading that only join lines filled; (p3) and (p22) invert for the machine line (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-1]
- [ ] 1.2 Selftest: a report whose body plus machine line would pass 60,000 bytes posts without the line, and the output says the line was left out (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-4]
- [ ] 1.3 Selftest: (p10) keeps proving a report with no machine line posts the same body, and (p25) keeps proving the report file is unchanged after a post (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-2] [AC-3]
- [ ] 1.4 Selftest: a body that ends inside an open code fence posts without the machine line and says so (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)

## 2. Implementation

- [ ] 2.1 post-pending-review.sh keeps the report's machine line, less `by_author`, as the body's last line, outside `unmention()`, after the Notes cleanup; leaves it out above 60,000 bytes or inside an open fence, and prints why (plugins/review-toolkit/scripts/post-pending-review.sh)
- [ ] 2.2 The script header and review-lead SKILL.md say the post keeps the hidden line and leaves out the visible join lines (plugins/review-toolkit/scripts/post-pending-review.sh, plugins/review-toolkit/skills/review-lead/SKILL.md)
