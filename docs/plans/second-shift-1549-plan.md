# Plan — the replay kit serves installed-source and sibling-checkout reads, and tags cases

## 1. Case fields and check

- [ ] 1.1 Test that `check` refuses a sibling sha missing from its store, a slug that is not an exact owner/repo token of the head's `## Sources` (a substring), and accepts the HTTPS and SSH forms with or without `.git` (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-4]
- [ ] 1.2 Test that `check` refuses a tag outside `library` and `cross-repo`, and an unknown top-level key (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-5]
- [ ] 1.3 Validate `install`, `siblings` and `tags`, the documented key set, the sibling sha in its store and the slug in `## Sources` (replay.py)

## 2. Install and siblings in the lane arm

- [ ] 2.1 Test that the lane checkout holds `node_modules` when its review session starts and the plain and blind checkouts hold none, and that a failing install records `install-failed` that `score` counts void (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-1] [AC-2]
- [ ] 2.2 Test that the served sibling clone's `ls-remote --symref origin HEAD` names the default branch and `fetch origin <default>` sets FETCH_HEAD to the pinned sha with only the file protocol allowed (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-3]
- [ ] 2.3 Run the case's install in the lane checkout, serve each sibling as a bare copy plus a clone beside the checkout, count `install-failed` as void (replay.py, fixture/fake-claude.sh)
- [ ] 2.4 Test that the lane review session's git reads each served URL form from the bare copy from the lane checkout, with only the file protocol allowed, and that `check` refuses a sibling whose clone name collides with a work-dir entry or another sibling (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-3]
- [ ] 2.5 Pass the served insteadOf to the lane sessions as git's environment config, and refuse a colliding sibling clone name in `check` (replay.py, fixture/fake-claude.sh, README.md)

## 3. The void scan

- [ ] 3.1 Test that a path field, a Bash token, a word-initial `~`, `$HOME`, a symlink and a subagent's read outside the allowed roots void, and that `/dev/null`, the session's own dir and `HEAD~1` do not (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-9]
- [ ] 3.2 Test that a run whose session wrote no transcript under `CLAUDE_CONFIG_DIR` is void (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-10]
- [ ] 3.3 Test that a lane run that reads `node_modules`, the served sibling clone and `verdict-check.sh`, and names the served sibling's github URL in a git command, is not void (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-11]
- [ ] 3.4 Scan path fields, Bash tokens and subagent transcripts against the allowed roots, honor `CLAUDE_CONFIG_DIR`, void a missing transcript (replay.py, fixture/fake-claude.sh)

## 4. Tags in score and compare

- [ ] 4.1 Test that `score --tag` and `compare --tag` write only the tag-suffixed files, `score.json` carries tags, and `compare --tag` exits 2 on a pre-tag `score.json` or a tag no case carries (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-6]
- [ ] 4.2 Test that `compare --tag` reports a gain past the fixed 5% upper tail under any `--alpha`, with exit 0 (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-7]
- [ ] 4.3 Test that fewer than 2 tagged cases graded twice in both batches exits 2 and names them, while a tagged case thin only in new with 2 runs not void exits 1 (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-8]
- [ ] 4.4 Add `--tag` to `score` and `compare`, the tags in `score.json`, the gain test and the tagged thin refusal (replay.py)

## 5. Docs

- [ ] 5.1 Document `install`, `siblings`, `tags` and `--tag`, and reword item 4, the coverage comment and the Void line (README.md, replay.py)
