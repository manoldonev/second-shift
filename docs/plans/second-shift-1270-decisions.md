# Decision record — #1270 17 plugin selftests still carry ticket ids in their labels, mixed with fixture ids that are test data

Receipt: v6

## Summary

The labels and comments of 17 selftests lose their ticket ids, and their `debt` rows leave the baseline. Ids that are test data stay, each file on a `data` row. The archeology lint also reads an id in a trailing comment on a record row or plan task. The other 13 files wait for #1632.

Open regions: none.

Provenance legend: `user-answered` = the operator chose it. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the sweep is cut | Two builds. This one sweeps 17 files with 293 lines. #1632 sweeps the other 13 files with 367 lines. Departs from AC-1: the original covered every `debt` file under `plugins/`. Departs from the ticket's build notes: they split the files by plugin directory. | user-delegated | intent |
| D-2 | Which files this build edits | The 17 suites that the ticket lists, `scripts/check-no-archeology.sh`, `scripts/check-no-archeology-selftest.sh` and `scripts/no-archeology-baseline.tsv`. The lane adds its record and its plan. A label that another file matches on brings that file in too (AC-3). | user-delegated | intent |
| D-3 | How many rows and lines are left | 30 files and 660 lines once #1616 lands. run: `grep -c $'\tdebt\t' scripts/no-archeology-baseline.tsv` → 31 on main at `96361282`, 30 on the head of PR #1629 at `e27a1426` | codebase-derived | fact |
| D-4 | Whether the 17 suites meet PR #1629 | No. The PR edits six `debt` suites, and none of them is here. The baseline is the only shared file. Compared with the 17 paths. run: `gh pr view 1629 --json files` → no path of the 17 | codebase-derived | fact |
| D-5 | When this build starts | After PR #1629 merges, because both edit the baseline. After that it shares no file with the records of #1329, #1611, #1617, #995, #1019, #1202 and #1203, so it can run beside any of them. | user-delegated | intent |
| D-6 | The rows of the other 13 files | They keep their class and their count. This build changes no line of those files. It changes only the 17 baseline rows and, where needed, the row of the lint's selftest. A "lower it" note on another row stays. | user-delegated | intent |
| D-7 | What goes and what stays | An id of a ticket of this repo goes, in a comment and in a title. The sentence around it stays when it says why, and an origin story goes. An id of the suite's own fixture is test data and may stay, also in a title or a comment. Case labels stay as they are. | user-delegated | intent |
| D-8 | The row of a file that keeps ids | Class `data`, the remaining count, and a reason that says what the ids are. A file with no hit left loses its row, because the lint fails on a stale row. | user-delegated | intent |
| D-9 | How the build proves that each suite tests the same thing | Two comparisons per suite, base against head. First, print both versions as bash parses them, with `declare -f` around the whole file. That drops comments and keeps here-documents. Every line that differs may differ only in the text of a title or a printed heading. Second, run both versions: same exit code, same number of result lines, same order of passes. A throwaway script in the worktree does both, run as `bash <worktree>/<script>` and never staged. It exports the base commit with `git archive` into a temporary directory, because a suite finds its tool from its own place. The PR body has one line per suite with these results. | user-delegated | intent |
| D-10 | Whether that proof works | It does. A trial sweep of `check-review-context-sections-selftest.sh` changed only `ok` and `bad` text, and both versions passed with 29 lines of output. All 30 files parse this way under bash 5.3 and 3.2. Tried on edited copies of `plan-coverage-selftest.sh`. run: `diff <parsed base> <parsed copy>` → 0 lines when only comments went, 2 when one case went, 8 when a fixture heading changed | codebase-derived | fact |
| D-11 | The `monorepo-probe` LOCKSTEP block in `check-review-context-sections-selftest.sh` | Not edited. Its copy is in `config-lint-selftest.sh`, which this build does not touch. | user-delegated | intent |
| D-12 | The lint allowance for a record row | `decided (D-n)` and `contract (D-n)` are data only directly after a `\|` in a line that opens a record row. Anywhere else on that line they are a hit. | user-delegated | intent |
| D-13 | The lint allowance for a plan task | An `[AC-n]` tag is data from the task box to the end of the string that holds the task. That is the closing quote, the next literal `\n`, or the end of the line when the line itself is the task. After that it is a hit. | user-delegated | intent |
| D-14 | Whether the stricter lint finds new lines in today's tree | No. Tried with a prototype of D-12 and D-13 in a scratch copy of PR #1629's head. The two trailing-comment shapes became hits, and the lint's selftest passed. run: `bash scripts/check-no-archeology.sh --list` → the same lines as before | codebase-derived | fact |
| D-15 | The cases for AC-4 | New red cases in `check-no-archeology-selftest.sh`: one per trailing-comment shape, and one for a list in the middle of a line. The last one passes on today's lint too. The baseline row of the selftest may rise by the lines that the new cases add. The lint's own row does not rise, so its header states the new rule with `D-n` and `AC-n`. | user-delegated | intent |
| D-16 | Whether AC-1, AC-2 and AC-3 may go without a test of their own | "no test" (2026-12-23). The two commands under Checks prove AC-1 on each pushed head. The swept suites and the comparison of D-9 prove AC-2. The review reads the diff for AC-3. | user-answered | intent |
| D-17 | Commit verb and trailer | `test(dev-pipeline,intake-toolkit,review-toolkit,second-shift):` in the PR title and `Changelog: none`. Nothing that a consumer sees changes. | user-delegated | intent |

Options weighed:

- D-1: (a) two builds, the free files now — each fits one session and the first waits only for #1616; (b) one build after all others — 30 files and 660 lines do not fit one session; (c) six builds by plugin directory — four runs more for the same rows. The agent chose (a) because the requester asked for at most two builds.
- D-2: (a) the free suites and the lint — no overlap with a waiting ticket; (b) the suites alone — the lint comment on the ticket stays open. The agent chose (a) because the comment asks for the lint change in this sweep.
- D-5: (a) after PR #1629 — no shared file at all; (b) beside it — the two edit different baseline rows, but nobody tried the merge. The agent chose (a) because that PR merges soon.
- D-6: (a) leave them — each belongs to a file that another ticket edits; (b) lower counts on the way — a waiting build that adds a line then goes red. The agent chose (a) because the ticket does not ask for more.
- D-7: (a) remove the id and keep the reason — a reader keeps what the code cannot show; (b) delete each whole comment — loses reasons. The agent chose (a) because CLAUDE.md keeps a comment that says why.
- D-8: (a) `data` with a reason — the lint still caps the count; (b) rewrite the fixtures without ids — the tool under test then reads other input. The agent chose (a) because the cases must not change.
- D-9: (a) parsed form and output — catches a removed case, a changed assertion and a changed fixture; (b) compare the output alone — misses a changed assertion that still passes; (c) a new committed script — a tool for one use. The agent chose (a) because it needs no new file.
- D-11: (a) leave the block — the copies stay equal; (b) edit both copies — touches a file of the other build. The agent chose (a) because the block holds no id.
- D-12: (a) only in a cell — a trailing comment is read; (b) keep the whole line — the gap stays. The agent chose (a) because the ticket comment asks for the matched span.
- D-13: (a) end at the string that holds the task — exact for the three forms; (b) end at the first quote of any kind — an apostrophe in a task text makes a false hit. The agent chose (a) because plan text can hold an apostrophe.
- D-15: (a) cases in the lint's own suite — the place for its red cases; (b) a new suite — one more file for three cases. The agent chose (a) because the ticket comment asks for red cases there.
- D-16: (a) no new test — the lint, the swept suites and the comparison already prove the three criteria; (b) a new test — it can only repeat the lint, and it has no use after the merge. The operator chose (a).
- D-17: (a) `test` with `Changelog: none` — a patch, and true; (b) `fix` with a changelog line — promises a change that no consumer sees. The agent chose (a) because only test files and a repo lint change.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — wording of labels and comments, proven by the commands under Checks (D-16)
AC-2: exempt — the swept suites are the tests, and D-9 compares them (D-16)
AC-3: exempt — the review reads the diff (D-16)
AC-4: the lint reports `decided (D-n)`, `contract (D-n)` and `[AC-n]` in a trailing comment after a fixture row or a plan task, and an `ACs:` list in the middle of a line, and it still passes the same ids inside the row and the task

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | What `check-no-archeology.sh` counts as a hit | decided (D-12) |
| S-2 | Which `[AC-n]` tags the lint counts | decided (D-13) |
| S-3 | Rows of `no-archeology-baseline.tsv` | decided (D-8) |
| S-4 | Printed titles of the 17 suites | decided (D-7) |

## Checks

- `bash scripts/check-no-archeology.sh`
- `awk -F'\t' '$3 == "debt" && $1 !~ /skills\/run\/|(config-lint|lane-permission-hook|doctor|config-diff-guard)-selftest/ { print; bad = 1 } END { exit bad }' scripts/no-archeology-baseline.tsv`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: a written ticket. Its counts and its file list were corrected against today's main and PR #1629, and its criteria now cover 17 files. spec-reviewer: no blocker. Its five warnings are in the ticket's build notes, in AC-2 and in AC-4. implementability-probe: one round, all four criteria covered. It named one open question, which the operator then answered (D-16). Its one guess-point, how a lane build runs the proof, is in D-9.

Split: two builds, decided in this session. This receipt is for the first. The second is #1632.

Explore: done. Read the baseline, the lint and its suite, every hit line, the file lists of PRs #1629, #1573 and #1570, and the records that D-5 names. Built the lint change, one swept suite and the comparison of D-9 in a scratch copy.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
