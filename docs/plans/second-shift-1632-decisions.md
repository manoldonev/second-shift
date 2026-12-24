# Decision record — #1632 The last 13 selftests still carry ticket ids in their labels and comments

Receipt: v6

## Summary

The labels and comments of the last 13 selftests lose their ticket ids, and no `debt` row is left in the baseline. Ids that are test data stay, each file on a `data` row. Three checks that can fail at random read their text without a pipe.

Open regions: none.

Provenance legend: `user-answered` = the operator decided. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the CI logs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | One build or more | One. It sweeps all 13 files and repairs the three checks. | user-delegated | intent |
| D-2 | What the size is | 363 lines in 13 files, against 293 lines in 17 files for #1270. That build session took 37 minutes of its 7200 seconds. Read at `82a41027`. run: `bash scripts/check-no-archeology.sh --list` → 363 lines in the 13 files | codebase-derived | fact |
| D-3 | Which files this build edits | The 13 suites that the ticket lists, `scripts/check-no-archeology-selftest.sh` and `scripts/no-archeology-baseline.tsv`. The lane adds its record and its plan. A label that another file matches on brings that file in too (AC-3). | user-delegated | intent |
| D-4 | Whether another file matches on a label of the 13 suites | None found. Other files name these suites by path only. `run-cases-selftest.sh` reads the last `fixture` line of `run-claim-selftest.sh`, which is code and not a label. run: `grep -rlF -- <suite name> .` → for each of the 13, the timings table, the baseline, docs, and comments or fixture text of other suites | codebase-derived | fact |
| D-5 | When this build starts | After #1641 is merged, because it adds cases to `run-record-selftest.sh`. The build then counts the lines again. No other ticket that edits one of the files of D-3 runs beside it. | user-delegated | intent |
| D-6 | What goes and what stays | As in #1270. An id of a ticket of this repo goes, in a comment and in a title. So does an id from the record of such a ticket. The sentence around it stays when it says why, and an origin story goes. An id of the suite's own fixture is test data and may stay, also in a title or a comment. Case labels such as `[F7]` or `(ll-q)` stay as they are. | user-delegated | intent |
| D-7 | An id that has both roles in one title | Each occurrence is judged by itself. It is test data only when the fixture of that case holds the id and the sentence speaks of the fixture's own criterion or row. | user-delegated | intent |
| D-8 | The row of a file that keeps ids | Class `data`, the remaining count, and a reason that says what the ids are. A file with no hit left loses its row. The rows of all other files stay as they are, and the lint keeps its `debt` class. | user-delegated | intent |
| D-9 | How the build proves that each suite tests the same thing | The two comparisons of #1270, base against head, for the 13 suites and for `check-no-archeology-selftest.sh`. First, print both versions as bash parses them, with `declare -f` around the whole file. A line may differ only in the text of a title or a printed heading, or because it is one of the three checks of D-12. Second, run both versions: same exit code, same number of result lines, same order of passes. A throwaway script in the worktree does both and is never staged. It exports the base commit with `git archive` into a temporary directory. It runs the base side once, and it runs suites side by side, at most four at a time. The PR body has one line per suite with these results. | user-delegated | intent |
| D-10 | Whether that proof works for these files | Yes. All 14 files parse this way without an error. Tried under bash 3.2 and bash 5.3. run: `declare -f` → 28 of 28 printed, no error output | codebase-derived | fact |
| D-11 | Why the check fails at random | `grep -q` stops at the first match, and `printf` still writes. The write fails, and `pipefail` makes the whole check false. In the CI log the wanted text is in the output. A trial with a long text fails each time with the pipe and passes each time with a here-string, under bash 3.2 and 5.3. run: `gh run view 51428109700 --attempt 1 --log-failed` → `line 40: printf: write error: Broken pipe`, then `FAIL: (n11)` | codebase-derived | fact |
| D-12 | Which checks the repair covers | Three: `expect_red` and case (b3) in `check-no-archeology-selftest.sh`, and "(b) two rounds counted" in `run-selftest.sh`. Each becomes `grep -q` with a here-string and looks for the same text. The same shape in other files stays. Departs from AC-2: the original allowed no assertion change except for the text of a label. | user-delegated | intent |
| D-13 | Whether the 13 files hold more of them | No. Every other pipe into an early-exit reader stands in a failure message or in a command substitution whose exit code nobody reads. run: `grep -nE '[\|][^\|]*(grep -[a-zA-Z]*q\|head )' <the 14 files>` → only those three are checks | codebase-derived | fact |
| D-14 | Whether AC-1 and AC-3 may go without a test of their own | Yes. Both are only about the wording of labels and comments. The commands under Checks prove AC-1 on each pushed head. The review reads the diff for AC-3. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-15 | Whether AC-2 and AC-4 may go without a test of their own | Yes. For AC-2, the swept suites are the tests, and the build compares each one before and after (D-9). For AC-4, the third command under Checks finds the old form. The operator was asked: "May ticket #1632 (old ticket numbers in 13 test files, and the flaky test) be built without new tests of its own?" and answered yes (2026-12-24). | user-answered | intent |
| D-16 | Commit verb and trailer | `test(dev-pipeline,second-shift):` in the PR title and `Changelog: none`. Nothing that a consumer sees changes. | user-delegated | intent |

Options weighed:

- D-1: (a) one build — one run, and the 13 files fit the session by the numbers of D-2; (b) two builds, the `run/` suites and the rest — the second has 21 lines, so it saves nothing. The agent chose (a) because the operator wants slices that are not too granular.
- D-3: (a) the 13 suites, the lint's selftest and the baseline — what the ticket names; (b) also the shared library `run-selftest-lib.sh` — it already has a `data` row, and every run suite depends on it. The agent chose (a) because the ticket does not ask for more.
- D-5: (a) after #1641 — no shared file; (b) beside it — both edit `run-record-selftest.sh`, and the second one must merge. The agent chose (a) because the calling session set that order.
- D-6: (a) the rule of #1270 — both sweeps read the same; (b) delete each whole comment — loses reasons. The agent chose (a) because CLAUDE.md keeps a comment that says why.
- D-7: (a) judge each occurrence — a reader still learns which fixture row the case is about; (b) remove every id from a title — some titles then no longer say what they check. The agent chose (a) because it follows from D-6.
- D-8: (a) keep the class `debt` — No new mechanism: a later rule change can park files again; (b) remove the class from the lint — a guard against new debt, and changes to the lint and to about ten of its cases. The agent chose (a) because the ticket does not ask for more.
- D-9: (a) parsed form and output, side by side — catches a removed case, a changed assertion and a changed fixture; (b) the output alone — misses a changed assertion that still passes; (c) one suite after another — the six slow suites alone take about 47 minutes for both sides. The agent chose (a) because #1270 proved it.
- D-12: (a) the three checks — the seen failure and its like in the files that this build edits anyway; (b) only the two in the lint's selftest — the third stays random; (c) all such checks in the tree — about ten more files, two of them shipped scripts. The agent chose (a) because it is the size of the observed failure.
- D-14: (a) no test — the lint and the review already prove both; (b) a new test — it can only repeat the lint, and it has no use after the merge. The agent chose (a) because the operator delegated this kind.
- D-15: (a) no test of their own — the suites are the tests, and the comparison and the check command prove both; (b) a new test — the scheduler wants it to fail on the old tree, and a test of the test files cannot do that usefully. The operator chose (a). No reason was given.
- D-16: (a) `test` with `Changelog: none` — a patch, and true; (b) `fix` with a changelog line — promises a change that no consumer sees. The agent chose (a) because only test files and a baseline change.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — wording of labels and comments, proven by the commands under Checks (D-14)
AC-2: exempt — the swept suites are the tests, and D-9 compares them (D-15)
AC-3: exempt — wording of labels, and the review reads the diff (D-14)
AC-4: exempt — a repair inside a test file, proven by the third command under Checks (D-15)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Printed titles of the 13 suites | decided (D-6) |
| S-2 | Rows of `no-archeology-baseline.tsv` | decided (D-8) |
| S-3 | Case ids that `SELFTEST_CASES` selects | out-of-scope — they come from the fixture names, which do not change. |

## Checks

- `bash scripts/check-no-archeology.sh`
- `awk -F'\t' '$3 == "debt" { print; bad = 1 } END { exit bad }' scripts/no-archeology-baseline.tsv`
- `! grep -nE 'printf .*[|] *grep -[a-zA-Z]*q' scripts/check-no-archeology-selftest.sh plugins/dev-pipeline/skills/run/run-selftest.sh`

## Intake steps

Requirements: a written ticket, amended. Its counts and its order were corrected against main at `82a41027`. AC-4 is new, and AC-2 allows its three lines. spec-reviewer: one blocker, the clash of AC-2 with AC-4, now resolved. Its warnings are in D-7, D-9 and D-12. implementability-probe: one round, all four criteria covered. Its two guess-points are both the question that D-15 settles.

Split: not split. D-1 gives the reason.

Explore: done. Read the baseline, the lint and its suite, every hit line, the record and the PR of #1270, the record of #1641, the open PRs and the CI log of the random failure. Parsed the 14 files, tried the repair on a long text, and ran single suites in a scratch copy.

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
