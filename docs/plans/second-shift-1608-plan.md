# Plan: clear finished records, and build a second run from its own record

## 1. The release clears finished records

- [ ] 1.1 Cases: `apply` deletes the tracked decision and plan files and keeps every other file; the other modes and a run with nothing to release delete none; a file that cannot be deleted ends `apply` non-zero and is named (scripts/derive-release-selftest.sh) [AC-5]
- [ ] 1.2 `apply` deletes the records from the working tree (scripts/derive-release.sh)
- [ ] 1.3 Cases: the release-scope step's own text, run with a fake `gh`, for derivation files plus deleted records, an added record, an edited record, any other file, and a list of 300 files (scripts/check-workflows-selftest.sh) [AC-6]
- [ ] 1.4 The step accepts deleted records and sweeps on a list that may be cut short (.github/workflows/ci.yml)

## 2. A second run of a ticket builds from its own record

- [ ] 2.1 Cases: an earlier merged record still on the base and one deleted from it; the prompt holds the new receipt and the baseline is the branch's own commit; an earlier plan does not count as the build's plan (plugins/dev-pipeline/skills/run/run-second-run-selftest.sh) [AC-8]
- [ ] 2.2 Cases: a receipt equal to the record on the base is refused before the claim, and so is the receipt of an earlier run whose build edited the merged record (plugins/dev-pipeline/skills/run/run-second-run-selftest.sh) [AC-9]
- [ ] 2.3 The record commit is looked up in the branch's own range, the base is resolved first, the record commit removes an inherited plan, and an unchanged receipt is refused (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.4 The review skill computes the first commit over the same range (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.5 Cases: the branch of the merged earlier PR is still on origin, for a squash, a merge commit and a fast-forward, with a resume; the base cannot be merged into it; the branch was deleted (plugins/dev-pipeline/skills/run/run-second-run-selftest.sh) [AC-8]
- [ ] 2.6 The record commit of a merged branch is found by its subject, and the base is merged in when it already has the record (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.7 Cases: a squash message that names the ticket, and other changes on the base, are not judged as the build's work after the base is merged in (plugins/dev-pipeline/skills/run/run-second-run-selftest.sh) [AC-8]
- [ ] 2.8 The checks and the review input read only the branch's own changes (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 2.9 A record that a second run modifies is found by the ticket's number (plugins/review-toolkit/skills/review-lead/SKILL.md)

## 3. Comments and documentation

- [ ] 3.1 The row ids go from the comments of the scheduler (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.2 The guide to past records (docs/plans/README.md)
- [ ] 3.3 The new test rule, and no more text on contract rows (CLAUDE.md, docs/testing.md)
- [ ] 3.4 The release steps name the clearing, and the eval README points at the guide (docs/releasing.md, discovery-recall-eval/README.md)
