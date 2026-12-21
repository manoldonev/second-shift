# Plan — review arms are files, and one registered read at the end judges the changes

All paths are under `plugins/review-toolkit/evals/review-replay-eval/`.

## 1. Arm files

- [ ] 1.1 Test that a `spawn: claude` file runs on the header-arm spawn with its `allow` list and the ticket's path, and that a `ticket-only:` prompt file still runs through `plain-review.sh` (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-1]
- [ ] 1.2 Test that a file named like a built-in arm, and two arms of one name, exit 2 with no run record (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-2]
- [ ] 1.3 Test that a run record holds the arm file's path, its sha256 and the upstream sha (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-3]
- [ ] 1.4 Test that a plugin checkout at another sha is refused before any session, and a matching one runs with `--plugin-dir` and Skill allowed (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-4]
- [ ] 1.5 Test that the verdict file at `{out}` is graded, and that no file or no `verdict:` line records `no-verdict` (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-5]
- [ ] 1.6 Test that the shipped code-review arm types `/code-review` at the run's effort, and that its run record holds the level and the CLI version (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-6]
- [ ] 1.7 Test that `run` with no effort set exits 2 (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-13]
- [ ] 1.8 Load arm files, refuse bad names and pins, spawn header arms, record each arm's source (replay.py, arms/code-review.md, fixture/fake-claude.sh)

## 2. The lane at a sha

- [ ] 2.1 Test that `--lane-at` runs an older commit's step order, run.sh, prompts and tools with today's installs and siblings, and refuses a sha the kit cannot run (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-10]
- [ ] 2.2 Run the lane from a worktree at the sha, allow its tools in the void scan, record the sha as `run_sh` (replay.py)

## 3. Removal counts

- [ ] 3.1 Test that `removed` leaves the item's class and score as they are, and that another value is a grade problem (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-7]
- [ ] 3.2 Test that `score` and `score --tag` report the removed items and the dropped and decided lines per arm (plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh) [AC-8]
- [ ] 3.3 Add the grader field, its check, the line counts and the score columns (grader.md, replay.py, fixture/fake-claude.sh)

## 4. Compare

- [ ] 4.1 Test that compare prints the removal counts per graded review and keeps its exit code (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-9]
- [ ] 4.2 Test that `--old-arm` and `--new-arm` read their own arm from their own out (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-11]
- [ ] 4.3 Test that a tagged gain with a whole-batch loss exits 1 with no SEAT, and one with no loss prints SEAT (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-12]
- [ ] 4.4 Test that a different or missing effort or reviewer model exits 2, and that different resolved ids only warn (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-13]
- [ ] 4.5 Test that compare appends one anonymized row, and none under `--no-record` or on exit 2 (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-14]
- [ ] 4.6 Add the arm pair, the parity check, the whole-batch test under `--tag`, the seat line and the changelog row (replay.py, changelog.md)

## 5. Docs

- [ ] 5.1 State the end-read policy, the `--lane-at` recipe, the seat rule, the no-loss wording and the operator rules (README.md)
