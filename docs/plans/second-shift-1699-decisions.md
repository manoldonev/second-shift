# Decision record — #1699 The second-shift plugin's selftests keep only the cases that guard something

Receipt: v7

## Summary

The suites of the second-shift plugin lose the cases that guard nothing, about 1,900 of 4,600 lines. Half of it is `config-grill`, where tables replace near-copies. Its suite for Java builds stays as it is.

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
| D-8 | PR title | `test(second-shift): the suites keep only the cases that guard something`, with the trailer `Changelog: none`. Nothing changes for a repo that uses the plugins. | user-delegated | intent |
| D-13 | Wording | A case is "wording" only when it checks the text of a message and nothing else. A case that proves that a message appears, or that it names the wrong input or the fix, stays. | user-delegated | intent |
| D-9 | What the build runs | Each suite that it changed, and each suite that D-4 needs. It runs no full sweep. The scheduler runs that. It changes no seconds in `tools/selftest-suite-timings.tsv`, because those come from a CI run of main. | user-delegated | intent |
| D-10 | The Java cases | The Java cases in `doctor-selftest.sh` and all of `config-grill-jvm-selftest.sh` stay. They came after the estimate. | user-delegated | intent |
| D-11 | Order in the build | `config-grill` last. The other seven suites are independent of it, so a build that runs out of time has whole suites done. A suite that the build did not reach is named in the PR body. | user-delegated | intent |
| D-12 | The fixtures that three suites share | `detect-fixtures/` stays. run: `grep -rl "detect-fixtures" plugins/second-shift \| wc -l` → 3 | codebase-derived | fact |

Options weighed:

- D-1: (a) judge each case in the code — slower, and a guard is not lost by a wrong estimate; (b) delete the whole list — fast, but part of the list had only one reader. The agent (user-delegated) chose (a) because AC-2 is the point of the ticket.
- D-2: (a) keep every row or name its reason — the reviewer can compare the values; (b) keep one row for each group — fewer lines, but an edge value can go unseen. The agent (user-delegated) chose (a) because a table is a change of form, not a cut.
- D-3: (a) No new mechanism: two tables in the plan file, which each build writes — loses nothing, and the second pass reads it; (b) a tool that compares the case names before and after — a new tool for one ticket; (c) a list in the PR body — the lane writes that body. The agent (user-delegated) chose (a) because the reviewer can check a table row by row.
- D-4: (a) break the line and run the case — proves that the guard works; (b) read the code only — fast, but it is how the estimate was made. The agent (user-delegated) chose (a) because a guard that nobody has seen fail is not proven.
- D-5: (a) fixed commands in this record — the build cannot edit them, and they take a second; (b) the review alone — it can miss one name in a long diff. The agent (user-delegated) chose (a) because a script can prove these three facts.
- D-6: (a) name it — the diff stays a test diff; (b) fix it here — the reviewer must then read production code too. The agent (user-delegated) chose (a) because one kind of change is cheap to review.
- D-7: (a) the Cuts table for AC-1 and the staying cases for AC-2 — a reviewer can check both; (b) a test that fails without the change — a deletion has none, so the run stays red. The operator chose (a).
- D-8: (a) `test` — no version of a plugin gets more than a patch; (b) `refactor` — says less. The agent (user-delegated) chose (a) because only test files change.
- D-13: (a) keep the check that a message appears — a person acts on it; (b) cut each check of a message — a lost warning would go unseen. The agent (user-delegated) chose (a) because the operator excused only the wording.
- D-9: (a) the changed suites — the build sees its own red; (b) the full sweep — many minutes for suites that did not change. The agent (user-delegated) chose (a) because the scheduler runs the sweep at each pushed head.
- D-10: (a) leave them — nobody has read them for cuts; (b) judge them too — more work, and they are new. The agent (user-delegated) chose (a) because the estimate does not cover them.
- D-11: (a) small suites first — each commit is complete; (b) the largest first — one hard suite can use the whole session. The agent (user-delegated) chose (a) because the size is a target and a smaller cut is a correct result.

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
- `git diff --quiet origin/main...HEAD -- plugins/second-shift/skills/onboard/tools/config-grill-jvm-selftest.sh plugins/second-shift/skills/onboard/tools/pin-resolve-selftest.sh plugins/second-shift/skills/onboard/tools/scaffold-review-context-selftest.sh plugins/second-shift/skills/onboard/tools/detect-fixtures`
- `test "$(grep -v '^ *#' plugins/second-shift/templates/consumer/second-shift-unclaim-selftest.sh | grep -oE '"C(1|2|3|4|5|6|7|8|11|12|13|15|16|18) ' | sort -u | wc -l)" -eq 14`
- `test "$(grep -v '^ *#' plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh | grep -oE 'a surviving sibling of a retired key is still protected|beside the retired paths.runtimeData is still protected|a tracker key beside the retired block is still protected|an unacked sibling stays blocking|a prefix is not a wildcard|a moved key the draft drops is a delta' | sort -u | wc -l)" -eq 6`

## Intake steps

Requirements: the ticket body as written. spec-reviewer on #1681: needs revision, 1 blocker and 6 warnings. All are settled in #1681, in this ticket or in a sibling slice. implementability-probe: 5 guess-points. 4 are settled (D-1, D-2, D-4 and the row on wording). The form of AC-1 and AC-2 is D-7, which the operator answered.

Split: split of #1681 into #1697 (the rule), #1698, #1699, #1700 and #1701 (one area of suites each). No two slices edit one file. This receipt is for #1699.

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
