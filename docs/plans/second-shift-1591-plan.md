# Plan — the replay kit runs review-lead as an arm

All other paths are under `plugins/review-toolkit/evals/review-replay-eval/`.

## 1. The arm and what it is served

- [ ] 1.1 Teach the fake session binary a review-lead session that drives the pinned checkout's own scripts, the session id it is given, and the ways a lead or a blind review can fail (fixture/fake-claude.sh)
- [ ] 1.2 Test that the arm runs from this checkout and from an older commit, that each record holds the sha, that compare accepts the two outs, and that an arm file named like it is refused (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-1]
- [ ] 1.3 Test that a run drives the pinned plain review, join and checker to an ok run with three true steps (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-5]
- [ ] 1.4 Test the ticket, the config, the installs, the siblings, the record's directory and the missing stub record, and that a finding on a record-accepted decision counts against the arm (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-6]
- [ ] 1.5 Test the blind review's model and setting sources, a blind directory for each run, and the lead's background setting (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-9]
- [ ] 1.6 Add the arm, its prompt, its env, the served checkout for each header arm, and the shim's model and session id (replay.py, claude-shim.sh, arms/review-lead.md)

## 2. Steps, cost and reach

- [ ] 2.1 Test that a skipped blind review, join or format check records its step false and the status incomplete, is not graded, and lowers the share graded (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-2]
- [ ] 2.2 Test the cost sum, a reach by a Workflow seat and by the blind review, a killed blind review, and a lead and a blind review that die at launch (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-3]
- [ ] 2.3 Test that text and search patterns do not void a run, and that a network command, a web tool and a real outside path do, one that a glob or a brace list names included (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-7]
- [ ] 2.4 Record the steps, seats and unpriced sessions, scan transcripts at each depth, narrow the network and path rules, and stop a late session with SIGTERM first (replay.py)

## 3. Tags and the served key

- [ ] 3.1 Test that the three new tags pass check and that score and compare read them (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-4]
- [ ] 3.2 Test what a header arm's session starts with, its served key on an ok and a void run, compare's refusal of a mix, and that its finding on a record-only decision stays apart (plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh) [AC-10]
- [ ] 3.3 Add the tags, the served key and compare's refusal (replay.py)

## 4. Docs

- [ ] 4.1 Describe the arm, what a header arm is served, and how to write a naming, layout or comment item (README.md)
