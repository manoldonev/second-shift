# Decision record — #1746 install-topology guard red @ db0e2e88f078

Receipt: v7

## Summary

Two test suites fail by chance. The sweep suite failed twice in the install-topology guard. Four of its fixture sessions get the same age in whole seconds, and two cases expect them in the order of their names. When a new second starts between two of them, the order changes and the cases fail. The build gives the sessions different ages. The page-facts suite failed in the nightly macOS sweep (#1749), because one case waits 20 ms for simulated timers. The build makes it wait for these timers. It also makes the guard print the whole output of a red suite and quote a failing case marked `✗`.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What makes the suite fail | A new second that starts between the fixtures `f-2` and `f-3` of `dir p-flow`. run: `bash sweep-selftest.sh` → in a scratch copy that waits for the next second before `f-3`: exactly two failures, "exit 4 for a session with no object" and "a quote counts with other spaces and marks". Before `f-4`: only the first. Before `f-2`: none | codebase-derived | fact |
| D-2 | How often it happens without a forced wait | Often enough to explain the red runs. run: `bash sweep-selftest.sh` → from a staged install cache, 9 runs, three at a time: 2 failed, both with the two cases of D-1. One `talk` session takes 0.1 seconds to write | codebase-derived | fact |
| D-3 | Whether the two CI runs had this cause | Not proven, because their logs name no failing case. The count and the green last 20 lines fit. run: `gh run view 51841182034 --log-failed \| grep -c "2 FAILURE(S)"` → 1. The PR body says that it is not proven. | codebase-derived | fact |
| D-4 | Whether `sweep.mjs` changes | No. It lists the session with the latest activity first, and that is right for real sessions. run: `grep -c "ended(b) - ended(a)" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → 1, in `pickSessions`. Sessions with the same time keep the order of their file names. | codebase-derived | fact |
| D-5 | How the four sessions get a fixed order | Each gets its own age: `talk "f-$i" "1.$i"` in the loop of `dir p-flow`. `f-1` is then the newest, as the cases expect. No expected result changes. No time limit of the suite changes. | user-delegated | intent |
| D-6 | Whether other fixtures have the same fault | None was found. run: `bash sweep-selftest.sh` → in a scratch copy where a new second starts before each fixture time: one failure, the quotes case of `p-flow`. The same copy with D-5: all 1160 lines green, exit 0. A second that starts at only one other place was not tried. | codebase-derived | fact |
| D-7 | How the two suite fixes are proven | No test can fail on the old tree, because each fault is in a test. So they are no criteria. For the sweep suite, a scratch copy waits for the next full second before `f-3`. For the page-facts suite, a scratch copy has fake timers of 30 ms. The build runs each copy with the old and with the new code. The PR body gives the results: failures, then none. | user-delegated | intent |
| D-8 | How much of a red suite's output the guard prints | All of it, each line with the prefix `log: `, as the last 20 lines have today. The prefix keeps a suite's own `RED:` line out of the filed issue. | user-delegated | intent |
| D-9 | Which line the `RED:` line quotes | `✗` joins the marks that count at the start of a line: `FAIL`, `FATAL`, `RED` and `ERROR`. The first marked line is quoted, as today. The search for a loose "error" stays for a suite that prints no mark. run: `find plugins -name "*-selftest.*" -exec grep -l "✗" {} + \| wc -l` → 19 | user-delegated | intent |
| D-10 | Where the guard's test goes | A case in `scripts/check-workflows-selftest.sh`, beside the install-topology report cases. It copies the guard into a scratch tree with one small plugin. The plugin's suite prints a passing line with the word "error", then two `✗` lines, then more than 20 passing lines, and exits 1. | user-delegated | intent |
| D-11 | What the case costs | Little. run: `bash tools/install-topology-selftest.sh` → on such a scratch tree: 0.2 seconds, exit 1, and today's `RED:` line quotes "✓ tool errors, the subagent's too". With D-8 and D-9 it quotes the `✗` line, also on bash 3.2 and with `LC_ALL=C` | codebase-derived | fact |
| D-13 | What makes the page-facts suite fail | Its case for two hovered controls waits 20 ms of real time while the fake window's timers still run. run: `bash page-facts-selftest.sh` → in a scratch copy whose fake timers take 30 ms each: 5 of 5 runs failed, only that case, with the output of the nightly run | codebase-derived | fact |
| D-14 | Whether `page-facts.js` changes | No. It reads a control after a paint, and says "the pointer left the control" when the pointer is gone by then. That is right on a real page. run: `grep -c "setTimeout(done, 20)" plugins/design-toolkit/skills/frame-compare/page-facts-selftest.sh` → 1, the only real wait of the suite | codebase-derived | fact |
| D-15 | What the page-facts case waits for | The fake window counts its open timers, those of `setTimeout` and of `requestAnimationFrame`. A new `idle()` of the fake window returns when none is open. The case calls it in place of the 20 ms. The case does not call `hovered()` twice. | user-delegated | intent |
| D-16 | How the pull request closes both tickets | The body has the line `Closes #1746`, and on its own line `Fixes #1749`. It has no second line with "Closes". run: `grep -n "names more than one ticket" plugins/dev-pipeline/skills/run/run.sh` → 1 line: a review of a PR by its number refuses two "closes" keys, and does not read "Fixes" | user-delegated | intent |
| D-12 | Docs, PR title and trailer | The bullet "A red must name what failed" in `docs/testing.md` says that the whole log follows and names `✗`. Title: `test(audit-toolkit,design-toolkit): two suites no longer fail by chance, and a red suite in the install-topology check shows its whole log`. The body has `Changelog: none`. | user-delegated | intent |

Options weighed:

- D-5: (a) a different age for each of the four sessions — one small edit, and the order no longer depends on the clock; (b) one fixed time for the whole suite — cases with a time a few minutes ahead then depend on how long the suite runs, and macOS runners are slow; (c) results that accept each order — the cases check less; (d) No new mechanism: run the job again on a red — each release stays a matter of luck. The agent (user-delegated) chose (a) because `talk` already takes an age.
- D-7: (a) scratch copies and their results in the PR body — a reader sees the fault and the fix, and the suites get no extra code; (b) the forced fault inside the suites on each run — it proves nothing more once the faults are gone, and it costs time; (c) a criterion for each suite — the scheduler wants a test that fails on the old tree, and there is none. The agent (user-delegated) chose (a) because each fault is only in a test.
- D-8: (a) the whole output — it holds each failing case, whatever mark a suite uses, and about 1200 lines for this suite; (b) only the lines with a known mark — a suite with another mark stays mute; (c) No new mechanism: more than 20 last lines — a failure can always stand earlier. The agent (user-delegated) chose (a) because `tools/run-selftests.sh` prints whole logs too.
- D-9: (a) add `✗` to the marks — the 19 suites that use it are quoted right; (b) No new mechanism: leave the line, because the log now has all — the filed issue still names a passing case. The agent (user-delegated) chose (a) because the issue text is what a person reads first.
- D-10: (a) a case beside the report cases — that suite already runs the text which the `RED:` line ends up in, and it runs on each PR; (b) a new suite for the guard — one more file for one case; (c) No new mechanism: no test — a later change could make the red mute again. The agent (user-delegated) chose (a) because it extends a present group.
- D-15: (a) wait until the fake window has no open timer — it holds on each machine; (b) a longer fixed wait — a slower machine still fails; (c) No new mechanism: call `hovered()` first and wait for it — that call records the control itself, so the case would pass without the pointer event. The agent (user-delegated) chose (a) because it keeps what the case proves.
- D-16: (a) `Closes` for one and `Fixes` for the other — GitHub closes both, and a later review by the PR number still works; (b) `Closes` for both — that review is refused; (c) No new mechanism: close #1749 by hand — one more step to forget. The agent (user-delegated) chose (a) because both tools read it right.
- D-12: (a) `test` as the verb — nothing that ships to a consumer behaves differently; (b) `fix` — the release notes would look for a fault in the product. The agent (user-delegated) chose (a) because only test tools change.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: when a suite fails, the guard's output holds the whole output of that suite, also a failing case that stands before the last 20 lines
AC-2: when a suite prints a passing line with the word "error" and then a line that starts with `✗`, the `RED:` line quotes the first `✗` line

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The guard's output for a red suite | decided (D-8) |
| S-2 | The `RED:` line, in the log and in the filed issue | decided (D-9) |
| S-3 | The sweep suite's result when a second starts | decided (D-5) |
| S-6 | The page-facts suite's result on a slow machine | decided (D-15) |
| S-4 | The guard's output for a green or a skipped suite | out-of-scope — it does not change |
| S-5 | A suite that prints without end until its time limit | out-of-scope — its log is long today in the normal sweep too, and none was seen |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, rewritten from two automatic reports (bug mode, so no spec-reviewer). It now covers #1749 too, on the operator's yes. implementability-probe: no guess-point, both criteria covered.

Split: not split. Two small test fixes, one tool, one test case and one paragraph change. The operator added #1749 to this build.

Explore: done. Read the suite, `sweep.mjs`, the guard, its workflow and the results of 43 install-topology jobs and 10 ubuntu shards. Read the page-facts suite and script. Ran both suites as they are and with the fault forced.

Fan-out: failed, see Fan-out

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
