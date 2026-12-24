# Decision record — #1698 The scheduler's selftests keep only the cases that guard something

Receipt: v7

## Summary

The suites of `run.sh` lose the cases that guard nothing, about 550 of 6,600 lines. Four small suites go. The build proves each lost guard case by a case that stays, and the checks of this record hold the names that must stay.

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
| D-8 | PR title | `test(dev-pipeline): the suites keep only the cases that guard something`, with the trailer `Changelog: none`. Nothing changes for a repo that uses the plugins. | user-delegated | intent |
| D-14 | Wording | A case is "wording" only when it checks the text of a message and nothing else. A case that proves that a message appears, or that it names the wrong input or the fix, stays. | user-delegated | intent |
| D-9 | What the build runs | Each suite that it changed, and each suite that D-4 needs. It runs no full sweep. The scheduler runs that. It changes no seconds in `tools/selftest-suite-timings.tsv`, because those come from a CI run of main. | user-delegated | intent |
| D-10 | The example suite of `committed-config` | It writes a small suite with two cases in its temporary directory and runs it through the configured `cases` command. The suite loads the real test library. Both present results stay: the picked case prints its line, and the other one prints nothing. | user-delegated | intent |
| D-11 | What a deleted suite hands over | `nr1` moves to `run-verdict`. The prompt sentence of `nr3` moves to case `j4` of `run-joined`. `p5`, `p6`, `p7` and `q1` go only after their exit code is checked on a launch that stays. | user-delegated | intent |
| D-12 | A stale row in the time table stops the sweep | run: `grep -c "run-norows-selftest.sh" tools/selftest-suite-timings.tsv` → 1, so that row goes with the suite. run: `grep -cE "run-(base-port\|dependency-read\|drop-quote)-selftest" tools/selftest-suite-timings.tsv` → 0 | codebase-derived | fact |
| D-13 | Which file launches a deleted suite | `scripts/committed-config-selftest.sh`, and no other. run: `grep -rlE "run-(base-port\|norows\|dependency-read\|drop-quote)-selftest" scripts tools .github` → scripts/committed-config-selftest.sh, tools/selftest-suite-timings.tsv | codebase-derived | fact |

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
- D-10: (a) a temporary suite on the real library — the check no longer depends on a real suite; (b) name another suite of `run/` — each one takes 10 seconds or more. The agent (user-delegated) chose (a) because `run-base-port` was chosen because it is fast.
- D-11: (a) move the two checks — no result is lost; (b) keep the files — two launches for two lines. The agent (user-delegated) chose (a) because the receiving cases launch the same path.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: exempt — a deletion has no test that fails without it; the Cuts table proves it (D-7)
AC-2: holds — the cases that guard against a wrong approve, a lost commit, a wrong git or tracker write, or a leaked permission still pass (D-7)

## Surface Inventory

No user-visible surface — this change renders nothing a user reads.

## Checks

- `test -z "$(git diff --name-only origin/main...HEAD -- plugins scripts tools schema | grep -vE 'selftest')"`
- `git diff --quiet origin/main...HEAD -- plugins/dev-pipeline/skills/run/run-stop-selftest.sh plugins/dev-pipeline/skills/run/run-block-selftest.sh plugins/dev-pipeline/skills/run/run-operator-selftest.sh plugins/dev-pipeline/skills/run/run-pass1-selftest.sh plugins/dev-pipeline/skills/run/run-second-run-selftest.sh plugins/dev-pipeline/skills/run/run-later-round-selftest.sh plugins/dev-pipeline/skills/run/run-detach-selftest.sh plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh plugins/dev-pipeline/skills/run/run-review-only-selftest.sh plugins/dev-pipeline/skills/run/run-servers-selftest.sh plugins/dev-pipeline/skills/run/run-storage-state-selftest.sh plugins/dev-pipeline/skills/run/run-pause-selftest.sh plugins/dev-pipeline/skills/run/run-design-selftest.sh plugins/dev-pipeline/skills/run/run-junit-selftest.sh plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh plugins/dev-pipeline/skills/run/run-cases-selftest.sh plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh plugins/dev-pipeline/skills/run/run-selftest-lib.sh plugins/dev-pipeline/skills/run/run.sh`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-selftest.sh | grep -oE '"\((a|e|f|g|i|ho|ho4|ho11|b2|d|dq|h|k|l1|l4)\)' | sort -u | wc -l)" -eq 15`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-claim-selftest.sh | grep -oE '"\((t1|t2|t3|u1|u3|u3r|u6u|v1|vg|ve|v9|zg|zh|zi|w1d|w1n|w2|w6|y2|fe3)\)' | sort -u | wc -l)" -eq 20`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-record-selftest.sh | grep -oE '"\((z6|z12|z12b|rl1|ae1|ae2|ae3|ae4|pc2|pc3|pc7|hl1|hl4|hl5|fw1|fw2|fw3|fw4|fw5|fw6|fw7|fw8|rr1|sg1|sg2|sg3)\)' | sort -u | wc -l)" -eq 26`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-rows-selftest.sh | grep -oE '"\[(B10|D3|E12|E20|F20|H13|I5|I6|I10|J13|K5)' | sort -u | wc -l)" -eq 11`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-audit-selftest.sh | grep -oE '"\[(A9|C20|E15|E18|E21|F16|G8|H8|H9|H14|I7|J5)' | sort -u | wc -l)" -eq 12`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-ci-selftest.sh | grep -oE '"\((ci4|ci7|ci8|ci8b|ci14|ci15|ci16|ci16b|ci17|ci18|ci21b|ci22|ci23)\)' | sort -u | wc -l)" -eq 13`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-queue-selftest.sh | grep -oE '"\((n1|n3|p2|q5|q6|q7c|r5|r6|s1)\)' | sort -u | wc -l)" -eq 9`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-joined-selftest.sh | grep -oE '"\((j1|j2|j2n|j2d|j3|j5|j6|j8|j10|j11|j12|j13|j14)\)' | sort -u | wc -l)" -eq 13`
- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-judge-selftest.sh | grep -oE '"\((j1|j2|j3|j4|cap-record|paths|poll-bound)\)' | sort -u | wc -l)" -eq 7`

## Intake steps

Requirements: the ticket body as written. spec-reviewer on #1681: needs revision, 1 blocker and 6 warnings. All are settled in #1681, in this ticket or in a sibling slice. implementability-probe: 2 guess-points. 1 is settled (D-10). The form of AC-1 and AC-2 is D-7, which the operator answered.

Split: split of #1681 into #1697 (the rule), #1698, #1699, #1700 and #1701 (one area of suites each). No two slices edit one file. This receipt is for #1698.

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
