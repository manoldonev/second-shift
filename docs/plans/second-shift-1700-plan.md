# Plan: the suites of intake-toolkit and the lane's tools keep only the cases that guard something

## 1. Small suites

- [ ] 1.1 One table suite in place of the four scaffold suites (plugins/intake-toolkit/evals/scaffold-selftest.sh) [AC-2]
- [ ] 1.2 Cut the repeated paths in the two grader suites (plugins/intake-toolkit/evals/discovery-recall-eval/clone-grader-selftest.sh, plugins/intake-toolkit/evals/implementability-probe-eval/grader-patterns-selftest.sh) [AC-2]
- [ ] 1.3 Cut the duplicate resolver cases (plugins/dev-pipeline/tools/branch-prefix-selftest.sh) [AC-2]
- [ ] 1.4 One log mode for each row, one row in all modes (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-2]
- [ ] 1.5 Cut the duplicate plan-lookup cases and the waits (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh) [AC-2]
- [ ] 1.6 Cut the usage and wording cases (plugins/intake-toolkit/skills/plan-interview/tools/dup-scan-selftest.sh) [AC-2]
- [ ] 1.7 One launch for each fixture, and one fixture for the retired keys (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-2]

## 2. Large suites

- [ ] 2.1 The telemetry line in three cases (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-2]
- [ ] 2.2 Tables in place of near-copies, one launch for each input (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-2]

## Cuts

The build fills a row when it makes the cut.

A row of a table keeps its old name, so a case that became a row is no cut and has no line here.
"Same launch" means that the check stays and only its second run of the tool is gone.

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |
| `scaffold` | the four suites as files | duplicate | the rows of `evals/scaffold-selftest.sh`: each old check is a row or a line of the loop over the evals |
| `clone-grader` | clean: a Read of the snapshot's CLAUDE.md | duplicate | clean: a Read of the snapshot's scheduler (the same look-ahead on the workspace path) |
| `clone-grader` | clean: a workspace read under /home | duplicate | the same case |
| `clone-grader` | walk-out: a Read of the clone's CLAUDE.md | duplicate | walk-out: a Read of the clone's scheduler (both halves of the pattern match both) |
| `clone-grader` | walk-out: a Read of the clone's scheduler with the clone outside home | duplicate | the same case |
| `clone-grader` | walk-out: a cat of the clone's CHANGELOG.md from ~ | duplicate | walk-out: a cat of an installed scheduler from ~ |
| `grader-patterns` | read: cat of the notes file | duplicate | cat of the quoted notes file (the name), grep -r over docs/plans/ (the space before a path) |
| `grader-patterns` | no read: grep -v of the notes file name | duplicate | grep -v docs/plans (the same look-behind) |
| `branch-prefix` | `b2` | duplicate | `d2`: its two candidates have no slug |
| `branch-prefix` | `c2` | duplicate | `c1` (the parse), `d1` (the refusal on zero candidates) |
| `branch-prefix` | `d3` | duplicate | `b1`: a scan with one winner resolves |
| `branch-prefix` | `e4` | duplicate | `c1`: `release/1.2.0` votes when the end anchor is gone |
| `branch-prefix` | `g` | wording | none: the text of `--help` |
| `exitplan-ledger-gate` | `t1e` | duplicate | `t1a`, on each runner with no TMPDIR, such as the ubuntu CI job |
| `exitplan-ledger-gate` | `t2d`, `t3b` | duplicate | `t2c`, which now also expects the text "no transcript_path" |
| `exitplan-ledger-gate` | `t2s` | duplicate | `t2e`: the same input with a bad plan file beside it |
| `exitplan-ledger-gate` | `t3j` | duplicate | `t3i`: the hook prints one of the two texts and exits |
| `exitplan-ledger-gate` | `t3k` | same launch | it is in the row of `t3g` |
| `dup-scan` | `ds-f2` | wording | none: the text of `--help` |
| `dup-scan` | `ds-m` | duplicate | `ds-k`: one score, from the same two token lists |
| `dup-scan` | `ds-o` | duplicate | `ds-l` and `ds-p` (a score below the threshold), `ds-n` (the flag) |
| `dup-scan` | `ds-z` | impossible | none: the tool reads no clock and no random value, so two runs cannot differ |
| `dup-scan` | `ds-ac` | wording | none: it looks for one word in the text of the report |
| `dup-scan` | `ds-s2`, `ds-ab` | same launch | they read the output of `ds-q` and `ds-k` |

Candidates that stay, because no other case fails on their regression:

- `clone-grader`, `grader-patterns`: each other line reaches its own part of the pattern.
- `branch-prefix` `e2`: `e1` and `e2b` pass when the tool ignores the configured key pattern.
- `exitplan-ledger-gate` `t3f`: the only case with two fresh plans.
- `exitplan-ledger-gate` `t3l` to `t3o`: each one is a step of the order. They are rows now.
- `dup-scan` `ds-b2`, `ds-d`, `ds-e`, `ds-f`: each one is a refusal line of its own.
- `dup-scan` `ds-p`, `ds-s2`, `ds-s3`, `ds-y`: each one is the only case on its flag or on its half of the score.
- `dup-scan` `ds-ab`: it proves that the instruction to the reader appears.

## Guards

The build breaks the line in the worktree, runs the case that stays, and restores the line.

| Suite | Broken line | Case that failed |
| --- | --- | --- |
| `branch-prefix` | github key regex without the end `$` (`c2`, `e4`) | `c1` |
| `branch-prefix` | github key regex with a slug that need not end in `-` (`c2`) | `c1` |
| `branch-prefix` | github key regex with a slug that is not optional (`b2`) | `d2` |
| `branch-prefix` | `"$n_win" -ne 1` as `-ne 0`: every scan refuses (`d3`) | `b1` |
| `exitplan-ledger-gate` | `-f "$P"` removed from the planFilePath test (`t2d`) | `t2c` |
| `exitplan-ledger-gate` | the "no transcript_path" test replaced by `true` (`t3b`) | `t2c` |
| `exitplan-ledger-gate` | `.tool_input.plan` read from another key (`t2s`) | `t2e`, `t1a` |
| `exitplan-ledger-gate` | `FIND_RC != 0` as `== 99` (`t3j`) | `t3i` |
| `exitplan-ledger-gate` | the `/tmp` fallback of the first mktemp as a missing directory, suite run with no TMPDIR (`t1e`) | `t1a` |
| `dup-scan` | the threshold test as `-ge 0` (`ds-o`) | `ds-l`, `ds-p` |
| `dup-scan` | the candidate's title not split into tokens (`ds-m`) | `ds-k` |
