# Plan — one blind review by Codex, as an opinion

## 1. The inputs and the folder of an attempt

- [x] 1.1 Test AC-2: `take` after a real `plain-review.sh run` with a stand-in; a moved base, a second review of the same commit, and each refusal (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 1.2 Test AC-3: two folders of mode 0700, no temp folder, a used folder and one that is used again after a missing login (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 1.3 `take`: the checks, the copy and the changed prompt (plugins/dev-pipeline/tools/codex-review.sh)

## 2. The gate

- [x] 2.1 Test AC-9 and AC-10: no record, one made-up record, each changed field, later lines, broken lines, an open folder; no command starts the stand-in for anything but its version (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 2.2 `combination` and the check of the record (plugins/dev-pipeline/tools/codex-review.sh)
- [x] 2.3 Test AC-9: a forced setting of macOS that is new, changed, gone or cannot be read closes the way (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 2.4 The forced settings count in `settings` (plugins/dev-pipeline/tools/codex-review.sh)

## 3. The session

- [x] 3.1 Test AC-4 and AC-5: the start folder, the flags, the profile, the environment and the login (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 3.2 Test AC-6: a detached child, a child that ignores the TERM, a process of someone else, a failed look, a late cancel (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 3.3 `review`: the start, the watch and the stop (plugins/dev-pipeline/tools/codex-review.sh)

## 4. The result

- [x] 4.1 Test AC-7: each bad ending, log and answer has its own reason; an approve with `None.` counts (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 4.2 Test AC-8: the fields of the ending and the head of the opinion (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 4.3 The check of the log and the answer, `ending` and the output (plugins/dev-pipeline/tools/codex-review.sh)

## 5. The review skill and the suites

- [x] 5.1 The copy after the plain blind review, and the last step; AC-1 is exempt from a test (plugins/dev-pipeline/skills/review/SKILL.md)
- [x] 5.2 The new suite is a slow one (tools/slow-suites.txt)
- [x] 5.3 AC-11: run the suite of `plain-review.sh`, which has no change in the diff

## 6. The later criteria of the ticket

- [x] 6.1 Test AC-2: a second review of the commit at the same time, one that still runs and one that has ended (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 6.2 `take` compares `start`, `end` and `wall` (plugins/dev-pipeline/tools/codex-review.sh)
- [x] 6.3 Test AC-7: a call with no start, with another tool at its end or declined, and a session that ends by itself after its limit (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 6.4 The check of the calls and of the time after the end (plugins/dev-pipeline/tools/codex-review.sh)
- [x] 6.5 Test AC-9: a program that is replaced after its check (plugins/dev-pipeline/tools/codex-review-selftest.sh)
- [x] 6.6 The second hash of the program right before the start (plugins/dev-pipeline/tools/codex-review.sh)
- [x] 6.7 The request counts for one review, and the opinion is only shown; AC-1 is exempt from a test (plugins/dev-pipeline/skills/review/SKILL.md)
