# Plan: a lane session may run what its prompt tells it to run, and a relaunched build gets the last review

## 1. What a session may run

- [ ] 1.1 The build prompt lets a listed check run as written, gives the way back to the worktree, and leaves a refused check to the scheduler, unattended and in a handoff (plugins/dev-pipeline/skills/run/run-selftest.sh::sc, plugins/dev-pipeline/skills/run/run-selftest.sh::ho6) [AC-1]
- [ ] 1.2 A build is granted `bash` on a scratch script and no `node`, its prompt gives that form, and a review gets neither (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::zh) [AC-2]
- [ ] 1.3 The review prompt names the search tools and the single quotes (plugins/dev-pipeline/skills/run/run-selftest.sh::sc) [AC-3]
- [ ] 1.4 The two prompts and the build's grant (plugins/dev-pipeline/skills/run/run.sh)

## 2. The hook and the review skill

- [ ] 2.1 The refusal for the session's own saved output, for another session's, and for a call that names both (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh) [AC-4]
- [ ] 2.2 The refusal text and the folder it applies to (plugins/dev-pipeline/tools/lane-permission-hook.sh)
- [ ] 2.3 Which record file the two status calls take (plugins/dev-pipeline/skills/review/SKILL.md)

## 3. The brief of a build

- [ ] 3.1 A resume after a needs-work gives its first build the findings, a verdict that cannot be used is logged, and a handoff gets the same (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh::lr2, plugins/dev-pipeline/skills/run/run-later-round-selftest.sh::lr7, plugins/dev-pipeline/skills/run/run-ci-selftest.sh::ci5) [AC-6]
- [ ] 3.2 A check that was red before the scheduler rebased the branch reaches the first build (plugins/dev-pipeline/skills/run/run-ci-selftest.sh::ci4) [AC-6]
- [ ] 3.3 A relaunch after an approve gets no findings, also with an older needs-work (plugins/dev-pipeline/skills/run/run-ci-selftest.sh)
- [ ] 3.4 The next build after a changed row gets the old and the new text (plugins/dev-pipeline/skills/run/run-record-selftest.sh::hl2) [AC-7]
- [ ] 3.5 The fake build that changes a row (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 3.6 The findings, the earlier CI read and the record changes (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.7 One clause on the record changes in the build prompt (docs/pipeline-manifesto.md)
