# Decision record — #1674 Stopping a detached run can leave a process of its review session alive

Receipt: v7

## Summary

A second stop signal can end the wait for a session too early. The scheduler then kills the session, and a command of that session stays alive. The signal handlers of `run.sh` now ignore further stop signals while they stop the sessions. The present stop suite sends its second signal at the exact moment of the defect.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the cause is | `group_alive` asks `ps` for the session's group. A signal to the run's group kills that `ps`, and the empty answer reads as "gone". `group_stop` then sends KILL at once. run: `SELFTEST_CASES=st5 /bin/bash run-stop-selftest.sh` → with a `ps` stub that signals the group at its first call, in a scratch copy on bash 3.2.57: "the run exited before its session ended", and only the `perl … sleep 600` survives, as in the CI logs | codebase-derived | fact |
| D-2 | Whether the `wait` in `blind_stop` is a cause | No. run: `kill -HUP <pid>; sleep 0.4; kill -HUP <pid>` → sent to a stand-in script that waits inside its trap, on bash 3.2.57 and 5.3.9: the `wait` ended after 2 s with the child gone, never early. With a loop around the `wait` of `blind_stop`, st5 still failed on 3.2.57 | codebase-derived | fact |
| D-3 | Which bash has the defect | Bash 3.2. Bash 5.3 runs the handler again for the second signal, and that pass waits in full. run: `SELFTEST_CASES=st5 bash run-stop-selftest.sh` → the prototype case on today's code: it fails on 3.2.57 and passes on 5.3.9. Bash 5 on Linux was not tried at intake | codebase-derived | fact |
| D-4 | How the defect is closed | A handler first ignores HUP, INT and TERM with `trap ""`, then stops the sessions. Its child processes inherit that, so `ps` survives a second signal. No loop is added around the `wait` of `blind_stop`. | user-delegated | intent |
| D-5 | Which handlers change | Four in `run.sh`: the HUP, INT and TERM traps of the run, and the trap of the subshell in `blind_start`. The run's traps cover a build session, a review session and the dev servers. Departs from AC-1: the original text named only a detached run during pass 1. | user-delegated | intent |
| D-6 | Proof that all four are needed | run: `SELFTEST_CASES="st1 st3 st4 st5" /bin/bash run-stop-selftest.sh` → the prototype suite on 3.2.57. Only the subshell's trap changed: st1 and st3 fail. Only the run's traps changed: st4 and st5 fail. All four changed: 28 passed, 0 failed | codebase-derived | fact |
| D-7 | A repeated Ctrl-C during the stop | It no longer has an effect. The stop keeps its present bound: up to 10 seconds for each process group, then KILL. KILL to the run still works. No line is printed about it. | user-delegated | intent |
| D-8 | The signal handling outside a handler | It does not change. The time limit in `bounded` calls `reap` without the ignore, so a signal can still stop the run at that point. | user-delegated | intent |
| D-9 | How the test sends the second signal | A `ps` stub on PATH sends it to the run's process group, at the first `ps` call after the first signal. It then runs the real `ps`. The suite has no fixed sleep between the two signals. The `sleep 0.4` of st5 goes. | user-delegated | intent |
| D-10 | Which cases send it | st1, st3, st4 and st5. No case is added, so the suite takes the same time. A foreground case starts the run in a process group of its own, so that the signal cannot reach the suite. The stub signals only the group id that the case wrote. Each case also checks that the second signal was sent. | user-delegated | intent |
| D-11 | Which bash runs `run.sh` in these cases | `/bin/bash`, through a link named `bash` that is first on PATH. The detach wrapper takes `bash` from PATH too. On macOS the cases then fail without the change under any suite shell. Where `/bin/bash` is bash 5, the cases only have to pass. Departs from AC-2: the original text named no bash and asked for a failure everywhere. | user-delegated | intent |
| D-12 | What stays uncovered | Three limits of #1611 stay. A session that needs more than 10 seconds gets KILL, and its command in another group can survive. KILL to the run cannot be caught. A signal can arrive between the start of a session and the storing of its pid. Departs from AC-1: the original text named no limit. | user-delegated | intent |
| D-13 | The replay kit | `lane-review.sh` has one trap of the same form. It is not changed here. It is an operator's evaluation tool, and its change would release a second plugin. The PR body names it. | user-delegated | intent |
| D-14 | Comments, PR title and trailer | One comment at the run's traps says why a second signal is ignored. The comment at st5 is corrected. Title: `fix(dev-pipeline): a second stop signal leaves no process of a session alive`. The body has a `Changelog:` trailer with `Migration: none.` | user-delegated | intent |
| D-15 | Order with other work | The build starts after PR #1695 is merged. That PR changes other functions of `run.sh`. run: `gh pr diff 1695` → no changed line holds `reap`, `trap`, `group_alive`, `group_stop` or `blind_start`, and `run-stop-selftest.sh` is not in it | codebase-derived | fact |

Options weighed:

- D-4: (a) the handler ignores further stop signals — four one-line changes, and every child process of the handler is safe; (b) `group_alive` reads a failed `ps` as "alive" — the exit codes of a killed `ps` and of `awk` must be told apart, and a missing `ps` costs 10 seconds; (c) a loop around the `wait` of `blind_stop`, as the ticket suggests — it does not help (D-2); (d) No new mechanism: `kill -0` on the group, which `bounded_group` uses — a dead process that nobody collected counts as alive, and `group_alive` was written to exclude it. The agent (user-delegated) chose (a) because it removes the cause and needs no text parsing.
- D-5: (a) all four handlers — the same defect is closed for each session; (b) only the subshell of `blind_start` — AC-1 as first written is met, and a build or review session keeps the defect. The agent (user-delegated) chose (a) because the prototype shows the defect in both places.
- D-7: (a) ignore it — the stop ends in full, and it has a bound; (b) a second Ctrl-C ends the run at once — the session's command stays alive, which is this defect. The agent (user-delegated) chose (a) because the ticket asks for a stop that leaves nothing.
- D-8: (a) no change — the prototype passes without it; (b) ignore signals in `reap` itself — the run could then no longer be stopped after a time limit. The agent (user-delegated) chose (a) because the run must stay stoppable.
- D-9: (a) a `ps` stub that sends the signal — it hits the defect on every run and adds no wait; (b) many signals in a loop — it hits by chance and takes longer; (c) the present `sleep 0.4` — it failed once in 8 repeats. The agent (user-delegated) chose (a) because the case then ends on a condition.
- D-10: (a) the four present cases — the suite takes no more time; (b) new cases beside them — about 6 seconds more for each. The agent (user-delegated) chose (a) because each present case then proves more.
- D-11: (a) `/bin/bash` first on PATH — the case fails without the change on macOS under any suite shell; (b) the bash that runs the suite — the scheduler's check uses the PATH bash, and with bash 5 the case passes without the change and turns the round red. The agent (user-delegated) chose (a) because the scheduler must see the case fail.
- D-12: (a) keep the limits — they were settled in #1611 and no run has shown them; (b) close them too — it needs a new way to track sessions. The agent (user-delegated) chose (a) because the observed failure does not need it.
- D-13: (a) leave it and name it — the kit keeps the defect on a double Ctrl-C; (b) change it too — one line, and a release of review-toolkit. The agent (user-delegated) chose (a) because only the operator runs the kit.
- D-14: (a) one comment that gives the reason — the ignore looks odd without it; (b) no comment — a later edit can remove the ignore as useless. The agent (user-delegated) chose (a) because the code cannot show the reason.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: after a first signal and a second one to the whole group, during pass 1 of a detached run, during a build and during a review, the run ends only after its session has ended, and no process of the session is alive
AC-2: the second signal lands while the run waits for a session that needs 1 second to stop, and the case fails without the change under `/bin/bash` 3.2

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A run that gets a second stop signal | decided (D-4) |
| S-2 | A second Ctrl-C in the terminal of a run | decided (D-7) |
| S-3 | The last log lines, exit codes, claim label and scratch archive | out-of-scope — they do not change, and the present checks of the four cases cover them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended. Its likely cause did not hold, and a reproduction replaced it. spec-reviewer: no blockers and 3 warnings, all settled (D-5, D-9, D-11). implementability-probe: no guess-points, both criteria covered.

Split: not split. One script and one suite change.

Explore: done. Read the stop path of `run.sh`, the stop suite, three CI logs, #1611 and PR #1695. Five variants of the code ran in a scratch copy.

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
