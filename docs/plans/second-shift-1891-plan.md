# Plan — one start, a neutral request and a typed ending for the blind review sessions

## 1. One start, as a commit of its own

- [ ] 1.1 Test AC-1: a blind session of a run and one by hand report their folder, input, model and environment (`plugins/dev-pipeline/skills/run/run-selftest-lib.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`, `plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [ ] 1.2 A limit on the wait of `at-start.sh` in case `(p35)` (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [ ] 1.3 `session <program> <args-file>`, used by `run` and by `blind_start` (`plugins/dev-pipeline/tools/plain-review.sh`, `plugins/dev-pipeline/skills/run/run.sh`)
- [ ] 1.4 The suites `plain-review`, `run-stop`, `run-pass1`, `run-outsider` and `run-joined` at that commit

## 2. The neutral request

- [ ] 2.1 Test AC-2: `args` with a request alone, for GitHub and Jira, with and without a model, a name and an attempt (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [ ] 2.2 Test AC-3: a wrong request prints no flags, and flags that cannot be built start no session at both places (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [ ] 2.3 `args <request>` and `session <program> <request> <args-file>`, and the two callers write the request (`plugins/dev-pipeline/tools/plain-review.sh`, `plugins/dev-pipeline/skills/run/run.sh`)

## 3. The typed ending

- [ ] 3.1 Test AC-4: the saved ending of a finished session, a failed one and one at the time limit, at both places (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`, `plugins/dev-pipeline/skills/run/run-pass1-selftest.sh`)
- [ ] 3.2 Test AC-5: a failed session with a cost of 0 is unpriced, one with a cost of 0.5 is not, and a finished one with a cost of 0 is not (`plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [ ] 3.3 Test AC-6: a valid verdict counts after a non-zero exit, and when the ending cannot be built or saved (`plugins/dev-pipeline/tools/plain-review-selftest.sh`, `plugins/dev-pipeline/skills/run/run-joined-selftest.sh`)
- [ ] 3.4 `ending`, the two callers save its answer, and `add_cost` reads it (`plugins/dev-pipeline/tools/plain-review.sh`, `plugins/dev-pipeline/skills/run/run.sh`)

## 4. What goes

- [ ] 4.1 `deny`, `draft` and `reason` as commands, the old form of `args`, `plain_disallowed`, `plain_args`, `plain_draft` and `BOUNDED_CWD`, with the cases moved to the new commands (`plugins/dev-pipeline/tools/plain-review.sh`, `plugins/dev-pipeline/skills/run/run.sh`, `plugins/dev-pipeline/tools/plain-review-selftest.sh`)
