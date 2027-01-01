# Task plan: the replay kit installs zod 4.6.6

## 1. Lift zod

No new test: `npm ci` refuses two files that disagree, and `replay-sandbox-selftest.sh` runs the sandbox with the real package.

- [x] 1.1 Add the `overrides` entry (`plugins/review-toolkit/evals/review-replay-eval/package.json`)
- [x] 1.2 Move the `zod` entry to 4.6.6, and no other line (`plugins/review-toolkit/evals/review-replay-eval/package-lock.json`)

## 2. Prove it

- [x] 2.1 AC-1: `npm ci` succeeds and installs one `zod`, 4.6.6
- [x] 2.2 AC-2: `replay-sandbox-selftest.sh` passes on macOS with the real package after that install
