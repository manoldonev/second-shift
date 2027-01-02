# Plan — private folders for a review by hand and for onboarding

## 1. The default folder of a review by hand

- [x] 1.1 Test AC-1: in a temp folder of mode 1777, calls at the same time, `run` and a `-pass-1` run agree on one folder of mode 0700 (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.2 Test AC-2: the same with a link, a wider folder or a folder of mode 0500 at the first name, also after that name is free again (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.3 Test AC-3: the path of today with a private temp folder, a link to one, one that cannot be made or written, and ten taken names; a missing temp folder is made (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [x] 1.4 `out-dir` finds or makes the private folder (plugins/dev-pipeline/tools/plain-review.sh)

## 2. The replay kit

- [x] 2.1 Run the present cases that read `<work>/tmp/plain-review-<head>`: they fail without 2.2 (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh, no edit)
- [x] 2.2 `start_boxed` makes `<work>/tmp` with mode 0700 (plugins/review-toolkit/evals/review-replay-eval/replay.py)

## 3. Onboarding

- [x] 3.1 One `mktemp -d` folder for the copy, the draft and the three fetched files; AC-4 is exempt from a test (plugins/second-shift/skills/onboard/SKILL.md)
