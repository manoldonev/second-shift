# Task plan

## 1. Lane arm of the replay kit

- [ ] 1.1 The route patch, and the outsider session of the fake claude (plugins/review-toolkit/evals/review-replay-eval/fixture/route.patch, fixture/fake-claude.sh)
- [ ] 1.2 Cases: a flagged and an unflagged case, one failed try, two failed tries, a try past its bound, an old leak in the verdict, the sandbox rules of both tries, an older commit, a renamed function (replay-arms-selftest.sh, replay-selftest.sh)
- [ ] 1.3 The outsider session, its retry and its stop (lane-review.sh)
- [ ] 1.4 The visibility of the repo (gh)
- [ ] 1.5 The functions that a commit needs, the folders of the session and the sessions with no price (replay.py)

## 2. review-lead arm of the replay kit

- [ ] 2.1 Cases: the tag with and without the session, no tag, two failed tries, a retry's cost, a commit without the step, the sandbox rules (replay-lead-selftest.sh)
- [ ] 2.2 The tag, the step and the folder (replay.py)

## 3. The real sandbox

- [ ] 3.1 Cases: what the outsider session of each arm reads and writes in the real package (replay-sandbox-selftest.sh)

## 4. Audit

- [ ] 4.1 Cases: the name, the opening, the folders, the cost files, the count and the kind of the session (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh)
- [ ] 4.2 The kind `outsider` beside `pass1` and `plain` (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 5. Docs

- [ ] 5.1 The session, its retry and stop, the tag, the step, `unpriced` and the commits with no outsider session (plugins/review-toolkit/evals/review-replay-eval/README.md)
