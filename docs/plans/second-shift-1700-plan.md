# Plan: the suites of intake-toolkit and the lane's tools keep only the cases that guard something

## 1. Small suites

- [ ] 1.1 One table suite in place of the four scaffold suites (plugins/intake-toolkit/evals/scaffold-selftest.sh) [AC-2]
- [ ] 1.2 Cut the repeated paths in the two grader suites (plugins/intake-toolkit/evals/discovery-recall-eval/clone-grader-selftest.sh, plugins/intake-toolkit/evals/implementability-probe-eval/grader-patterns-selftest.sh) [AC-2]
- [ ] 1.3 Cut the duplicate resolver cases (plugins/dev-pipeline/tools/branch-prefix-selftest.sh) [AC-2]
- [ ] 1.4 One log mode for each row, one row in all modes (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-2]
- [ ] 1.5 Cut the duplicate plan-lookup cases and the waits (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh) [AC-2]
- [ ] 1.6 Cut the duplicate, wording and impossible cases (plugins/intake-toolkit/skills/plan-interview/tools/dup-scan-selftest.sh) [AC-2]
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
| `exitplan-ledger-gate` | `t1e` | duplicate | `t1a`, on each runner with no TMPDIR, such as the ubuntu CI job |
| `exitplan-ledger-gate` | `t2d`, `t3b` | duplicate | `t2c`, which now also expects the text "no transcript_path" |
| `exitplan-ledger-gate` | `t2s` | duplicate | `t2e`: the same input with a bad plan file beside it |
| `exitplan-ledger-gate` | `t3j` | duplicate | `t3i`: the hook prints one of the two texts and exits |
| `exitplan-ledger-gate` | `t3k` | same launch | it is in the row of `t3g` |
| `dup-scan` | `ds-m` | duplicate | `ds-k`: one score, from the same two token lists |
| `dup-scan` | `ds-o` | duplicate | `ds-l` and `ds-p` (a score below the threshold), `ds-n` (the flag) |
| `dup-scan` | `ds-z` | impossible | none: the tool reads no clock and no random value, so two runs cannot differ |
| `dup-scan` | `ds-ac` | wording | none: it looks for one word in the text of the report |
| `dup-scan` | `ds-s2`, `ds-ab` | same launch | they read the output of `ds-q` and `ds-k` |
| `pre-commit-typecheck` | empty diff | duplicate | docs + shell only |
| `pre-commit-typecheck` | inert .claude .mjs only, inert .claude .cjs only, inert .mjs + docs + shell | duplicate | two inert .claude scripts |
| `pre-commit-typecheck` | package.json present | duplicate | .json under .claude present |
| `pre-commit-typecheck` | inert .cjs + package.json | duplicate | inert .mjs + real .ts |
| `pre-commit-typecheck` | two of the three log modes of each row but one | duplicate | "tool not installed", in all three modes |
| `pre-commit-typecheck` | the search for the carve-out pattern in the hook's text | copy | none: it compares the hook with a hand copy of its own pattern |
| `config-lint` | the two retired-key fixtures with another value (`lintAutofixes: true`, a filled `reviewers.default`) | duplicate | the rows of `invalid-removed-keys.json`, which hold `false` and `[]` |
| `config-lint` | `run` as `{}`, `"x"` and the full block; `paths.runtimeData` as `[]`, `"x"` and a list | duplicate | the rows `run` and `paths.runtimeData`, which hold `null` |
| `config-lint` | the `tracker.bot` matrix of two trackers and five values | duplicate | the row `tracker.bot`, which holds `null` |
| `config-lint` | each "does not also say unknown keys" on a retired key | duplicate | the check that the fixture gives as many violations as it has retired keys |
| `config-lint` | each separate check of the migration pointer on a retired key | duplicate | the rows that name the exact doc of each key that had such a check |
| `config-lint` | local `tracker.bot` as `{}` and `{"app":{}}` | duplicate | local `tracker.bot` as the full block and as `null` |
| `config-lint` | the inner run on the fabricated tree, after the schema block | duplicate | the outer run of the same checks; the inner exit code now comes from the schema check alone |
| `verdict-join` | `r5` | duplicate | `r44` (usage from the flags), `r43` (both verdicts) |
| `verdict-join` | `r11` | duplicate | `r45`: an empty `--plain-wall` |
| `verdict-join` | `r16` | duplicate | `r23` (the note is in its blind draft), `r45` (`--ticket`, and the exact keys) |
| `verdict-join` | `r22` | duplicate | `r43` (`--format report`), `r45` (`--format verdict`): the exact keys |
| `verdict-join` | `r24b` | duplicate | `r25`: the same draft |
| `verdict-join` | `r25` on two more drafts | duplicate | `r25`: the dismissal is in its draft now |
| `verdict-join` | `r46` on an empty file, and with no `--telemetry` | duplicate | `r46` on the bad file, which also lacks four keys; with no flag the tool reads the same empty object |
| `verdict-join` | `r9b`, `r24`, `r25` | same launch | they read the output of `r1`, `r43` and `r9` |
| `verdict-join` | `r27`: the usage line does not name the flag | wording | none: `r27` stays as the only case on an unknown flag |
| `verdict-join` | the fates of `r66` | duplicate | the printed notes of `r66`: one function finds an id to read it and to remove it |
| `ledger-lint` | `ll-n` | duplicate | `ll-m` (the cells are read with the quotes in them), `ll-e` (the refusal) |
| `ledger-lint` | `ll-aj` | duplicate | `ll-r`: the same empty form on the same row |
| `ledger-lint` | `ll-ev1`: a value-first row | duplicate | `ll-ev1`: 'Run:' in another case, which also starts with the value |
| `ledger-lint` | `ll-ev1`: an escaped pipe in the output | duplicate | `ll-ev1`: an escaped pipe in the command (one mask for the whole row) |
| `ledger-lint` | `ll-ev1`: 'cited (adr)', 'cited (kb)' | duplicate | `ll-ct`: a cited path with no line suffix (`adr`), a 'cited (kb)' pointer |
| `ledger-lint` | `ll-ev2`: an empty 'run:' command | duplicate | `ll-ev2`: a blank 'run:' command |
| `ledger-lint` | `ll-ev2`: the reasons `design-intent` and `external-doc` | duplicate | `ll-ev2`: the reason `knowledge-base` |
| `ledger-lint` | `ll-rv5`: 'Duplicate scan:' for 'Dup-scan:' | duplicate | `ll-rv3`: no 'Split:' line |
| `ledger-lint` | `ll-rv6`: skipped by the orchestrator | duplicate | `ll-rv6`: skipped by the session |
| `ledger-lint` | `ll-rv6`: skipped by the operator at the intake notice | duplicate | `ll-rv6`: 'Skipped — By The Operator's call' |
| `ledger-lint` | `ll-ks4`: 'Knowledge source: skipped' | duplicate | `ll-ks4`: a bare 'failed', and 'none' |
| `ledger-lint` | `ll-ks4`: prose in place of a form | duplicate | `ll-ks4`: an answer pasted unindented |
| `ledger-lint` | `ll-ks4`: a heading in the answer pasted unindented | duplicate | `ll-ck6c` (each heading closes a section), `ll-ks4`: a provider with no answer |
| `ledger-lint` | `ll-ti5`: prose in the section | duplicate | `ll-ti5`: a bulleted AC line |
| `ledger-lint` | `ll-ex3` on `holds` and `unchecked` | duplicate | `ll-ex3` on `exempt`, and `ll-ex1`, which cites an intent row on each form |
| `ledger-lint` | `ll-ex6`: one id in parentheses, at v7 | duplicate | `ll-ex6`: two ids, on each form |
| `ledger-lint` | `ll-ex6`: one id in parentheses, at v6, on `holds` and `unchecked` | duplicate | the same case on `exempt`: one line removes the ids for all three forms |
| `ledger-lint` | `ll-c`, `ll-p`, `ll-ck1`, `ll-ck3`, `ll-fo1`, `ll-rv1`, `ll-ks1`, `ll-ti1`, the last `ll-f5i` case | same launch | they read the output of `ll-a`, `ll-o` and `ll-r` |

Candidates that stay, because no other case fails on their regression:

- `clone-grader`, `grader-patterns`: each other line reaches its own part of the pattern.
- `branch-prefix` `e2`: `e1` and `e2b` pass when the tool ignores the configured key pattern.
- `branch-prefix` `g`, `dup-scan` `ds-f2`: each one is the only case that runs `--help` of its tool. It proves exit 0 and that the output is the header with no code after it.
- `exitplan-ledger-gate` `t3f`: the only case with two fresh plans.
- `exitplan-ledger-gate` `t3l` to `t3o`: each one is a step of the order. They are rows now.
- `dup-scan` `ds-b2`, `ds-d`, `ds-e`, `ds-f`: each one is a refusal line of its own.
- `dup-scan` `ds-p`, `ds-s2`, `ds-s3`, `ds-y`: each one is the only case on its flag or on its half of the score.
- `dup-scan` `ds-ab`: it proves that the instruction to the reader appears.
- `pre-commit-typecheck`: the list of Java file names. Each name is an alternative of its own in the pattern.
- `config-lint`: each retired key as a row. Each one has its own message, and one fixture holds them all.
- `config-lint`: the two retired `commands` tiers and `commands.<repo>.build`. No key in the merged fixture reaches their messages.
- `verdict-join` `r47`: each of its three files is refused by its own part of the test.
- `verdict-join` `r66`, `r69`: each form of an id is a row now, in the one draft of `r64` and `r65`.
- `ledger-lint` `ll-ck6a` to `ll-ck6d`: each one is a rule of its own for the heading. They are rows now.
- `ledger-lint` `ll-fo10`: each of its rows reaches a refusal line of its own.
- `ledger-lint` `ll-ow8`: the only case that fails when the example in the baseline skill stops passing the lint.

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
| `pre-commit-typecheck` | the test for an empty list of relevant files removed (empty diff) | docs + shell only |
| `pre-commit-typecheck` | `mjs` removed from the pattern of the inert files (the single inert cases) | two inert .claude scripts |
| `pre-commit-typecheck` | `json` removed from the pattern of the source files (package.json present) | .json under .claude present |
| `pre-commit-typecheck` | `grep -qvE` as `! grep -qE` (inert .cjs + package.json) | inert .mjs + real .ts |
| `pre-commit-typecheck` | `2>/dev/null` removed from the log write (the log modes) | tool not installed |
| `config-lint` | `has("run")`, `has("runtimeData")` and `has("bot")` as `!= null` | the rows `run`, `paths.runtimeData`, `tracker.bot` |
| `config-lint` | `has("lintAutofixes")` as `== true` | the row `commands.app.lintAutofixes` |
| `config-lint` | `has("default")` as "is not empty" | the row `reviewers.default` |
| `config-lint` | `grillWaivers` and `lintAutofixes` removed from the lists of known keys (the "does not also say" checks) | the count of violations, the count of migration pointers |
| `config-lint` | `$v3doc` names `v1-to-v2.md` (the separate pointer checks) | the rows "points at v2-to-v3.md" |
| `config-lint` | the per-engineer filter skips only the path `tracker.bot` itself (`{"app":{}}`) | local `tracker.bot` as the full block |
| `verdict-join` | the skip of a ticket-unavailable note in the blind draft removed (`r16`, `r25`) | `r23` |
| `verdict-join` | `--lane-cost` read but not kept (`r5`) | `r44` |
| `verdict-join` | an empty cost or wall as 0 (`r11`) | `r45` |
| `verdict-join` | one more key in the machine line (`r22`, `r16`) | `r43`, `r45` |
| `verdict-join` | with no blind draft, a dismissal gets no row (`r25` on the lane draft) | `r25` |
| `verdict-join` | an id after `(` is not found (the fates of `r66`) | `r66` in parentheses |
| `verdict-join` | only the first id of a later-round note is read | `r64`, so the rows that share its draft do not hide it |
| `ledger-lint` | the test of the provenance list removed (`ll-n`) | `ll-e` |
| `ledger-lint` | `trim` returns nothing for a cell with a double quote (`ll-n`) | `ll-m` |
| `ledger-lint` | the surface empty form refused (`ll-aj`) | `ll-r` |
| `ledger-lint` | 'run:' read only at the start of the cell (value-first) | 'Run:' in another case |
| `ledger-lint` | the mask of an escaped pipe removed (pipe in the output) | an escaped pipe in the command |
| `ledger-lint` | `adr` and `kb` removed from the list of reasons (the two green rows) | `ll-ct`: no line suffix, a 'cited (kb)' pointer |
| `ledger-lint` | a blank code span accepted (empty command) | a blank 'run:' command |
| `ledger-lint` | each cited reason accepted (`design-intent`, `external-doc`) | the reason `knowledge-base` |
| `ledger-lint` | the refusal of a missing step removed ('Duplicate scan:') | no 'Split:' line |
| `ledger-lint` | the test of who skipped, on the step line, removed (the orchestrator) | by the session, operatorless |
| `ledger-lint` | the operator's skip accepted only with nothing after it (the intake notice) | 'Skipped — By The Operator's call' |
| `ledger-lint` | the refusal "is neither" removed ('Knowledge source: skipped') | a bare 'failed', 'none' |
| `ledger-lint` | the refusal "is not indented four spaces" removed (prose) | an answer pasted unindented |
| `ledger-lint` | the refusal "carries no answer" removed (the heading) | a provider with no answer |
| `ledger-lint` | a heading does not close a section (the heading) | `ll-ck6c` |
| `ledger-lint` | the refusal "Test intent line is neither" removed (prose) | a bulleted AC line |
| `ledger-lint` | only `user-answered` counts, and only the first cited row (`ll-ex3`) | `ll-ex3` on `exempt` |
| `ledger-lint` | the ids stay in the reason at v7 (`ll-ex6`) | `ll-ex6`: two ids, on each form |
| `ledger-lint` | the ids are removed below v7 too (`ll-ex6`) | `ll-ex6` at v6 on `exempt` |
