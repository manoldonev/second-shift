# Decision record — #1701 The selftests of review-toolkit and the repo's own scripts keep only the cases that guard something

Receipt: v7

## Summary

The suites of review-toolkit and of the repo's own scripts lose the cases that guard nothing, about 1,300 of 10,700 lines. Most of these suites stay as they are. One suite goes, and the nightly install test then prints the log of a suite that failed.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, with its proof. `user-answered` = the operator answered this question.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which case may go | A case goes only for one of the five reasons in the ticket. The ticket's list names candidates, and it is also the limit: a case that it does not name stays. The build reads the case and the production code before each cut. In doubt the case stays. | user-delegated | intent |
| D-2 | Near-copies that become a table | Each input and each expected result stays as a row, or it is a cut with a reason. A row that fails prints its own name. Several checks on one input use one launch. A case keeps its old name in its row, so the reviewer finds it. | user-delegated | intent |
| D-3 | The proof for the reviewer | The plan file holds the two tables that the ticket describes, Cuts and Guards. The build fills a row when it makes the cut, not at the end. | user-delegated | intent |
| D-4 | How the build tries a guard | It copies the production file to its scratch directory, breaks the guarded line, runs the case that stays, sees it fail, and copies the file back. When that case still passes, the cut does not happen. This is owed for each "duplicate" cut that touches a guard of AC-2, not for the guards that nobody touches. A line that refuses in a lint, a hook or a scan counts as such a guard, because a wrong pass there lets a run go on. One broken line proves all cuts on that line. | user-delegated | intent |
| D-5 | What the record's checks prove | Three things at each pushed head: no production file changed, no suite under "Not edited" changed, and each case name that the checks list is still in its suite. The other lines of "Must stay" have no name that a command can count. The reviewer finds them by the Cuts table. | user-delegated | intent |
| D-6 | A defect in production code that the build finds | It names the defect in the PR body and changes no production file. | user-delegated | intent |
| D-7 | The form of AC-1 and AC-2 | AC-1 is `exempt`: a deletion has no test that fails without it, and the Cuts table proves each deletion. AC-2 is `holds`: the cases that guard stay and still pass. The review checks the Cuts table and the Guards table. The operator answered "Yes" on 2026-12-24 to the question whether these tickets may use such a proof. | user-answered | intent |
| D-8 | PR title | `test(review-toolkit): the suites keep only the cases that guard something`, with the trailer `Changelog: none`. Nothing changes for a repo that uses the plugins. | user-delegated | intent |
| D-15 | Wording | A case is "wording" only when it checks the text of a message and nothing else. A case that proves that a message appears, or that it names the wrong input or the fix, stays. | user-delegated | intent |
| D-9 | What the build runs | Each suite that it changed, and each suite that D-4 needs. It runs no full sweep. The scheduler runs that. It changes no seconds in `tools/selftest-suite-timings.tsv`, because those come from a CI run of main. | user-delegated | intent |
| D-10 | The log of a failed suite in the install test | `install-topology-selftest.sh` prints the last 20 lines of the log of each failed suite, below its result line. Each line gets the prefix `log: `, because the nightly workflow copies every line that starts with `RED:` into an issue. The text of the result line and the exit code do not change. Only the two markers around that code and the comment on the deleted suite go. | user-delegated | intent |
| D-11 | `runtime-shim-selftest.mjs` | Only comments go. A comment stays when it gives a reason that the code cannot show. | user-delegated | intent |
| D-12 | The sentence on nesting in `docs/testing.md` | It cites a nesting case of `run-selftests-selftest.sh`. When that case goes, the sentence changes in the same diff. The case goes only when the sweep itself fails on the same leak. | user-delegated | intent |
| D-13 | The two tables of the lints | A row of `scripts/fail-open-sites.tsv` or `scripts/no-archeology-baseline.tsv` goes only when its lint calls it stale. | user-delegated | intent |
| D-14 | Who names the deleted suite | run: `grep -rl "install-topology-detail" docs tools scripts .github \| sort` → docs/testing.md, tools/install-topology-detail-selftest.sh, tools/install-topology-selftest.sh. The text in the docs and the comment in the install test change with it | codebase-derived | fact |

Options weighed:

- D-1: (a) judge each case in the code — slower, and a guard is not lost by a wrong estimate; (b) delete the whole list — fast, but part of the list had only one reader. The agent (user-delegated) chose (a) because AC-2 is the point of the ticket.
- D-2: (a) keep every row or name its reason — the reviewer can compare the values; (b) keep one row for each group — fewer lines, but an edge value can go unseen. The agent (user-delegated) chose (a) because a table is a change of form, not a cut.
- D-3: (a) No new mechanism: two tables in the plan file, which each build writes — loses nothing, and the second pass reads it; (b) a tool that compares the case names before and after — a new tool for one ticket; (c) a list in the PR body — the lane writes that body. The agent (user-delegated) chose (a) because the reviewer can check a table row by row.
- D-4: (a) break the line and run the case — proves that the guard works; (b) read the code only — fast, but it is how the estimate was made. The agent (user-delegated) chose (a) because a guard that nobody has seen fail is not proven.
- D-5: (a) fixed commands in this record — the build cannot edit them, and they take a second; (b) the review alone — it can miss one name in a long diff. The agent (user-delegated) chose (a) because a script can prove these three facts.
- D-6: (a) name it — the diff stays a test diff; (b) fix it here — the reviewer must then read production code too. The agent (user-delegated) chose (a) because one kind of change is cheap to review.
- D-7: (a) the Cuts table for AC-1 and the staying cases for AC-2 — a reviewer can check both; (b) a test that fails without the change — a deletion has none, so the run stays red. The operator chose (a).
- D-8: (a) `test` — no version of a plugin gets more than a patch; (b) `refactor` — says less. The agent (user-delegated) chose (a) because only test files change.
- D-15: (a) keep the check that a message appears — a person acts on it; (b) cut each check of a message — a lost warning would go unseen. The agent (user-delegated) chose (a) because the operator excused only the wording.
- D-9: (a) the changed suites — the build sees its own red; (b) the full sweep — many minutes for suites that did not change. The agent (user-delegated) chose (a) because the scheduler runs the sweep at each pushed head.
- D-10: (a) print the log lines — a red night shows its cause, and the special case needs no test; (b) keep the suite — 227 lines that test one printed line. The agent (user-delegated) chose (a) because the log is deleted at the end of the run, so today only one line is left of it.
- D-11: (a) comments only — no case is at risk; (b) merge cases too — it runs the review workflow, so a merge can hide a lost guard. The agent (user-delegated) chose (a) because AC-2 covers the review.
- D-12: (a) change it with the case — the text stays true; (b) leave it — it names a case that is gone. The agent (user-delegated) chose (a) because a cut removes what it orphans.
- D-13: (a) when the lint is red — the tables stay as they are otherwise; (b) clean them now — more files in the diff. The agent (user-delegated) chose (a) because the lint names each stale row.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: exempt — a deletion has no test that fails without it; the Cuts table proves it (D-7)
AC-2: holds — the cases that guard against a wrong approve, a lost commit, a wrong git or tracker write, or a leaked permission still pass (D-7)

## Surface Inventory

No user-visible surface — this change renders nothing a user reads.

## Checks

- `test -z "$(git diff --name-only origin/main...HEAD -- plugins scripts tools schema | grep -vE 'selftest|fixture|fail-open-sites\.tsv|no-archeology-baseline\.tsv')"`
- `git diff --quiet origin/main...HEAD -- plugins/review-toolkit/scripts/post-pending-review-selftest.sh plugins/review-toolkit/scripts/scope-reviewer-tool-guard-selftest.sh plugins/review-toolkit/skills/shakedown plugins/review-toolkit/scripts/text-contract-selftest.sh plugins/review-toolkit/scripts/plain-review-tools-selftest.sh plugins/review-toolkit/scripts/check-review-context-selftest.sh plugins/review-toolkit/scripts/check-emit-deadline-selftest.sh plugins/review-toolkit/evals/code-review-bench-eval plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh plugins/review-toolkit/workflows/null-reviewer-selftest.mjs plugins/review-toolkit/workflows/workflows-mjs-selftest.sh plugins/design-toolkit scripts/derive-release-selftest.sh scripts/check-workflows-selftest.sh scripts/check-plugin-version-bumps-selftest.sh scripts/check-changelog-trailer-selftest.sh scripts/committed-config-selftest.sh`
- `test "$(grep -v '^ *#' scripts/check-fail-open-shapes-selftest.sh | grep -oE '"\((g0|g1|g2|g3|g4|g5|g6|g7|g8|g9|g10|g11|g12|g17|g18|g19|g20)\)' | sort -u | wc -l)" -eq 17`
- `test "$(grep -v '^ *#' scripts/check-lockstep-pairs-selftest.sh | grep -oE '"\((a|b|c|c2|c3|d|e|f|g|h|i|j|j2|k|l|l2|m|m2|n|o|p|s)\)' | sort -u | wc -l)" -eq 22`
- `test "$(grep -v '^ *#' scripts/check-no-archeology-selftest.sh | grep -oE '"\((r0|n0|n1|n5|n7|s1|s2|f1|f3|b1|b2|b3|b4|b5)\)' | sort -u | wc -l)" -eq 14`
- `test "$(grep -v '^ *#' tools/run-selftests-selftest.sh | grep -oE 'a failing suite exits non-zero|a stale --exclude is a hard error|an all-green sweep that ran fewer suites|agree on the verdict|the reserved exit 3|still exits 1|a tree with no suites reds|a deal that lost a suite is exit 2|configured command: a slow suite that changed runs' | sort -u | wc -l)" -eq 9`

## Intake steps

Requirements: the ticket body as written. spec-reviewer on #1681: needs revision, 1 blocker and 6 warnings. All are settled in #1681, in this ticket or in a sibling slice. implementability-probe: 3 guess-points. 2 are settled (D-10, D-12). The form of AC-1 and AC-2 is D-7, which the operator answered.

Split: split of #1681 into #1697 (the rule), #1698, #1699, #1700 and #1701 (one area of suites each). No two slices edit one file. This receipt is for #1701.

Explore: done. Read the suites of this area, their production files, `run.sh`, the lints that name suites, and the open pull requests that change them.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the Workflow tool is not available in this session

</details>
