# Plan — a resumed lane launch reviews from the verdict an earlier launch read

## 1. Tests

- [ ] 1.1 (lr2): the resumed launch's first review gets a changed-line set, the later-review block, the seeded log line and the join's `--changed` (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-1]
- [ ] 1.2 (lr6): newer run dirs with an empty `verdict.tsv`, a verdict on another PR, a `reason:` line, an unreadable sha, a line 1 that is no verdict line or an abbreviated line-2 sha are skipped for the next older launch, and an older usable launch loses to the newest usable one (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-2]
- [ ] 1.3 (lr7): an empty PR URL, then emptied `verdict.tsv` files with lane verdicts still in the PR comments, give a full review with the reason in the log (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-2] [AC-3]
- [ ] 1.4 (lr1), (lr2), (lr4): the later-review block names the head the last verdict a `run.sh` launch read reviewed (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-5]
- [ ] 1.5 (lr2): a resumed launch whose first build pushes nothing is still reviewed (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-4]
- [ ] 1.6 The fake gh fails `pr view --json url` on request, with gh's documented exit code (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. run.sh

- [ ] 2.1 `earlier_verdict()` walks the earlier run dirs newest first and returns the first usable reviewed sha, or the reason (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 `later_review()` seeds its baseline from `earlier_verdict()` when this launch has bound no verdict, and logs the seeded or fallback line (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.3 The later-review block names its baseline as the head the last verdict a `run.sh` launch read reviewed (plugins/dev-pipeline/skills/run/run.sh)

## 3. Comments and record

- [ ] 3.1 The `changed-lines.sh` header states the current gating rule and the new `--reviewed` source (plugins/dev-pipeline/tools/changed-lines.sh)
- [ ] 3.2 The `run.sh` header and the comment of `later_review()` name the new baseline source; D-16 lists the third comment (plugins/dev-pipeline/skills/run/run.sh, docs/plans/second-shift-1478-decisions.md)
