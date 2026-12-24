# Decision record — #1700 The selftests of intake-toolkit and the lane's tools keep only the cases that guard something

Receipt: v7

## Summary

The suites of intake-toolkit and of the lane's tools lose the cases that guard nothing, about 1,800 of 6,200 lines. A third of it is `ledger-lint`, where a table replaces near-copies. The suites on verdicts and permissions of a session stay as they are.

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
| D-8 | PR title | `test(intake-toolkit,dev-pipeline): the suites keep only the cases that guard something`, with the trailer `Changelog: none`. Nothing changes for a repo that uses the plugins. | user-delegated | intent |
| D-14 | Wording | A case is "wording" only when it checks the text of a message and nothing else. A case that proves that a message appears, or that it names the wrong input or the fix, stays. | user-delegated | intent |
| D-9 | What the build runs | Each suite that it changed, and each suite that D-4 needs. It runs no full sweep. The scheduler runs that. It changes no seconds in `tools/selftest-suite-timings.tsv`, because those come from a CI run of main. | user-delegated | intent |
| D-10 | The four `scaffold` suites | One suite at `plugins/intake-toolkit/evals/scaffold-selftest.sh` replaces them. It has one row for each eval and check, and each row prints the name of its eval. | user-delegated | intent |
| D-11 | Fixtures of `config-lint` | A valid fixture file stays, because the suite loops over all `valid-*.json` files and a deleted one loses its case silently. An invalid fixture goes only with its case. | user-delegated | intent |
| D-12 | Order in the build | `ledger-lint` last, `verdict-join` before it. A suite that the build did not reach is named in the PR body. | user-delegated | intent |
| D-13 | Each refusal form has its own call in the lint | Three calls, so one refusal of each form stays. run: `grep -c 'check_exemption_row "$id"' plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh` → 3 | codebase-derived | fact |

Options weighed:

- D-1: (a) judge each case in the code — slower, and a guard is not lost by a wrong estimate; (b) delete the whole list — fast, but part of the list had only one reader. The agent (user-delegated) chose (a) because AC-2 is the point of the ticket.
- D-2: (a) keep every row or name its reason — the reviewer can compare the values; (b) keep one row for each group — fewer lines, but an edge value can go unseen. The agent (user-delegated) chose (a) because a table is a change of form, not a cut.
- D-3: (a) No new mechanism: two tables in the plan file, which each build writes — loses nothing, and the second pass reads it; (b) a tool that compares the case names before and after — a new tool for one ticket; (c) a list in the PR body — the lane writes that body. The agent (user-delegated) chose (a) because the reviewer can check a table row by row.
- D-4: (a) break the line and run the case — proves that the guard works; (b) read the code only — fast, but it is how the estimate was made. The agent (user-delegated) chose (a) because a guard that nobody has seen fail is not proven.
- D-5: (a) fixed commands in this record — the build cannot edit them, and they take a second; (b) the review alone — it can miss one name in a long diff. The agent (user-delegated) chose (a) because a script can prove these three facts.
- D-6: (a) name it — the diff stays a test diff; (b) fix it here — the reviewer must then read production code too. The agent (user-delegated) chose (a) because one kind of change is cheap to review.
- D-7: (a) the Cuts table for AC-1 and the staying cases for AC-2 — a reviewer can check both; (b) a test that fails without the change — a deletion has none, so the run stays red. The operator chose (a).
- D-8: (a) `test` — no version of a plugin gets more than a patch; (b) `refactor` — says less. The agent (user-delegated) chose (a) because only test files change.
- D-14: (a) keep the check that a message appears — a person acts on it; (b) cut each check of a message — a lost warning would go unseen. The agent (user-delegated) chose (a) because the operator excused only the wording.
- D-9: (a) the changed suites — the build sees its own red; (b) the full sweep — many minutes for suites that did not change. The agent (user-delegated) chose (a) because the scheduler runs the sweep at each pushed head.
- D-10: (a) one suite with a table — the four scripts are near-copies; (b) leave four files — nothing is lost, 170 lines more. The agent (user-delegated) chose (a) because the rows keep each check.
- D-11: (a) keep the valid files — no silent loss; (b) merge them — fewer files, but each one holds another config shape. The agent (user-delegated) chose (a) because the loop gives no error for a file that is gone.
- D-12: (a) small suites first — each commit is complete; (b) the largest first — one hard suite can use the whole session. The agent (user-delegated) chose (a) because the size is a target and a smaller cut is a correct result.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: exempt — a deletion has no test that fails without it; the Cuts table proves it (D-7)
AC-2: holds — the cases that guard against a wrong approve, a lost commit, a wrong git or tracker write, or a leaked permission still pass (D-7)

## Surface Inventory

No user-visible surface — this change renders nothing a user reads.

## Checks

- `test -z "$(git diff --name-only origin/main...HEAD -- plugins scripts tools schema | grep -vE 'selftest|fixture')"`
- `git diff --quiet origin/main...HEAD -- plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh plugins/dev-pipeline/tools/changed-lines-selftest.sh plugins/dev-pipeline/tools/minimize-verdicts-selftest.sh plugins/dev-pipeline/tools/post-review-status-selftest.sh plugins/dev-pipeline/tools/verdict-check-selftest.sh plugins/dev-pipeline/tools/plain-review-selftest.sh plugins/dev-pipeline/tools/plan-coverage-selftest.sh plugins/dev-pipeline/tools/check-config-shadowing-selftest.sh`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/tools/verdict-join-selftest.sh | grep -oE '\((r1|r2|r3|r4|r6|r7|r9|r10|r12|r13|r14|r17|r19|r19b|r23|r26|r28|r29|r30|r31|r32|r33|r33b|r34|r35|r36|r37|r38|r39|r40|r41|r42|r48|r49|r50|r51|r52|r53|r54|r55|r55b|r56|r56b|r57|r58|r59|r60|r61|r62|r63|r64|r65|r67|r68|r70)\)' | sort -u | wc -l)" -eq 55`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/tools/branch-prefix-selftest.sh | grep -oE '\((a|b1|b3|c1|d1|d2|e1|e2b|e3)\)' | sort -u | wc -l)" -eq 9`
- `test "$(grep -v '^ *#' plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh | grep -oE '\(ll-(m|q|r|s|t|u|v|w|x|y1|y2|aa|ab|ck2|ck4|ck5|df2|df3|df6|df9|df10|fo3b|rv7|ow1|ti1|ex|ex1)\)' | sort -u | wc -l)" -eq 27`
- `test "$(grep -v '^ *#' plugins/intake-toolkit/skills/plan-interview/tools/dup-scan-selftest.sh | grep -oE '\(ds-(a|b|c|g|h|i|j|k|l|q|r|s|u|v|w|x0|x|aa)\)' | sort -u | wc -l)" -eq 18`
- `test "$(grep -v '^ *#' plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh | grep -oE '"\((t1a|t1b|t1c|t1d|t2a|t2b|t2p|t2r|t2e|t3a|t3c|t3d|t3e|t3h|t3i|t3p|e1|e2)\)' | sort -u | wc -l)" -eq 18`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/tools/config-lint-selftest.sh | grep -oE 'testRunners.[0-9i$]+..command: [^:]+' | sort -u | wc -l)" -ge 38`

## Intake steps

Requirements: the ticket body as written. spec-reviewer on #1681: needs revision, 1 blocker and 6 warnings. All are settled in #1681, in this ticket or in a sibling slice. implementability-probe: 6 guess-points. 5 are settled (D-1, D-2, D-4, D-9 and the ticket). The form of AC-1 and AC-2 is D-7, which the operator answered.

Split: split of #1681 into #1697 (the rule), #1698, #1699, #1700 and #1701 (one area of suites each). No two slices edit one file. This receipt is for #1700.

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
