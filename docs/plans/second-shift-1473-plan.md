# Plan — the v5 plain-vs-lane line

## 1. The join writes v5

- [ ] 1.1 Rewrite the join's v4 key checks to v5 and add v5 cases: v 5 from a lane draft and a report, telemetry keys and nulls, ctx, rel, h, tj and blind usage from a fixture repo and envelope, usage per session with the old flags, f rows with the cap and cut, vd and the dropped keys (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-4] [AC-5] [AC-6]
- [ ] 1.2 verdict-join.sh reads --telemetry, computes ctx, rel, h, tj and per-session usage from the envelopes, writes f rows with category, distance and fate, and drops the v4 writer and --other-comments (plugins/dev-pipeline/tools/verdict-join.sh)

## 2. The blind status token

- [ ] 2.1 Cases for <out>/status: ok on a draft, and the token of each failure site, cleared between runs (plugins/dev-pipeline/tools/plain-review-selftest.sh) [AC-7]
- [ ] 2.2 plain-review.sh run writes <out>/status at each failure site and ok on a draft (plugins/dev-pipeline/tools/plain-review.sh)

## 3. The lane writes v5

- [ ] 3.1 Rewrite the joined-review cases to v5: mode headless, the lane session's usage from review-<n>.json, blind_status ok, no-verdict and setup in the posted line, not-started in the state file, and t0 at the round's start; drop the other-comments cases (plugins/dev-pipeline/skills/run/run-joined-selftest.sh) [AC-7] [AC-9]
- [ ] 3.2 run.sh writes the plain session's status token, passes --telemetry from joined_post and removes other_comments(); the fake envelope carries usage and modelUsage, the fake gh drops the other-comments reads, and the later-round suite reads v5 keys (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh, plugins/dev-pipeline/skills/run/run-later-round-selftest.sh)

## 4. The compact line on a review-lead post

- [ ] 4.1 Case: a posted review-lead review's line has f rows without path and line, and every other key and row field as the report has it (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-11]
- [ ] 4.2 post-pending-review.sh drops path and line from each f row of the posted line and loses the by_author strip (plugins/review-toolkit/scripts/post-pending-review.sh)

## 5. The skills and the removed writer

- [ ] 5.1 review-lead records t0 at step 1, writes lead-report.md and tr before it waits, and passes a gated --telemetry; its other-comments step goes (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 5.2 /dev-pipeline:review records t0 and passes --telemetry; its other-comments call goes (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 5.3 Delete other-comments.sh and its selftest (plugins/dev-pipeline/tools/other-comments.sh, plugins/dev-pipeline/tools/other-comments-selftest.sh)
