# Plan — a review runs the frame comparison itself and posts its pictures inline

The skill and doc criteria are exempt from tests (D-26). PM-1 checks a real round after the merge.

## 1. post-pending-review.sh: pictures

- [ ] 1.1 Selftest: with `--crops`, each named file is uploaded once and its link replaces the file name, inline and in the body; `--check` and a run without `--crops` upload nothing (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-6]
- [ ] 1.2 Selftest: a failed upload and an absent file leave the reason as text, the review is created, the counts are printed and the exit code is 0 (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-7]
- [ ] 1.3 `--crops <dir>`: the upload after every check, the link or the reason in place of each reference, the counts line (plugins/review-toolkit/scripts/post-pending-review.sh)

## 2. post-pending-review.sh: the manual review's report

- [ ] 2.1 Selftest: a report of `second-shift review` is posted under an attribution line that names that tool, and another tool's report is refused (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-8]
- [ ] 2.2 The `reviewed-by:` check accepts both tools (plugins/review-toolkit/scripts/post-pending-review.sh)

## 3. post-pending-review.sh: a pending review that is already there

- [ ] 3.1 Selftest: the in-hunk findings become new comments of that review, a review-lead report goes below its unchanged text, a manual review's report leaves the text alone, and nothing is created, submitted or deleted; (p8) and (p18) no longer expect a refusal (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-13]
- [ ] 3.2 Selftest: a refused comment and a PR that has moved on put the finding in the added text in full, or print it for a manual review's report; a text that cannot be added exits 1 and names what was added (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 3.3 Selftest: `--check` prints each pending comment with its path, line and text; a `--skip` finding is neither added nor uploaded for, and an unknown id is a usage error (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-14]
- [ ] 3.4 Add to the pending review, `--skip <ids>`, and the comment lines of `--check` (plugins/review-toolkit/scripts/post-pending-review.sh)
- [ ] 3.5 Selftest: for a manual review's report, `--check` names the findings that get no comment and says when a post adds nothing, and a post that added nothing says so (plugins/review-toolkit/scripts/post-pending-review-selftest.sh)
- [ ] 3.6 The same decision in the output of `--check` and of the post (plugins/review-toolkit/scripts/post-pending-review.sh)

## 4. Skills

- [ ] 4.1 The section "When a review loads this skill", and the texts that name the one poster and the one preflight order (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 4.2 The comparison step, its `Not reviewed:` entries, the Notes topic, the offer and the post with pictures (plugins/review-toolkit/skills/review-lead/SKILL.md)
- [ ] 4.3 Step 7 compares, step 8 finishes the comparison, and the last step asks the one question (plugins/dev-pipeline/skills/review/SKILL.md)

## 5. Docs

- [ ] 5.1 The sanctioned arrow, the upload after a yes, and the reviews that compare frames (docs/namespaces.md, docs/privacy.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, plugins/design-toolkit/agents/figma-faithful-reviewer.md)
