# Task plan

All paths are in `plugins/review-toolkit/evals/review-replay-eval/`.

## 1. The configuration folder

- [ ] 1.1 Cases with the real package: a read of the file history, a plan, the prompt history and a folder that is not on the list is refused, and a write there leaves no file. The listed settings, the session's transcript and an arm's plugin folder in the configuration folder stay readable (`replay-sandbox-selftest.sh`)
- [ ] 1.2 A fixed list in `reach_rules`: names that a session reads and writes, and names that it only reads (`replay.py`)

## 2. The folder beside the output folder

- [ ] 2.1 Cases: a file beside `<out>` is refused and the settings of the run refuse the parent. With a program in the parent, also one behind a link to a folder, the settings do not refuse it and the program starts (`replay-sandbox-selftest.sh`)
- [ ] 2.2 `reach_rules` refuses the parent of `<out>`, apart from the two exceptions (`replay.py`)

## 3. Text

- [ ] 3.1 "What a session can reach" (`README.md`)
