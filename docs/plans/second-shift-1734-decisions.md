# Decision record — #1734 install-topology guard red @ b0b3b663217f

Receipt: v7

## Summary

When `run.sh` stops a session, a server or an overdue check, it waits up to 10 seconds and then sends KILL. A clock that steps forward, or one failed `ps`, ends that wait too early. A `ps` that always fails can make the wait endless. This ticket closes the three faults. The cause of the red CI run is not proven, and the operator chose to build without it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Build without a proven cause of the red run? | Yes. The build fixes the two weak points now. The PR body says that the cause of the red run is not proven. | user-answered | intent |
| D-2 | What a clock step does today | `group_stop` reads `$SECONDS`, which is wall-clock time. A step ends the 10 seconds at once, and KILL follows. run: `SELFTEST_CASES=st5 bash run-stop-selftest.sh` → with 30 seconds added to `SECONDS` after the first look, in a scratch copy: exactly the two CI failures, 6 of 6 times, on bash 5.3 and 3.2 | codebase-derived | fact |
| D-3 | What a failed `ps` does today | `group_alive` answers "gone", because `run.sh` sets `pipefail` and an empty list has no match. The next `ps` works, and KILL follows. run: `SELFTEST_CASES=st8 bash run-stop-selftest.sh` → a prototype case whose second `ps` call fails, on today's `run.sh`: "the run exited before its session ended", and the session's `perl` survives, on bash 5.3 and 3.2 | codebase-derived | fact |
| D-4 | How the 10 seconds are measured | By counting the waits of 0.2 seconds, 50 of them, as `bounded` does. No clock is read, whatever its source. The 10 seconds are a minimum. On a loaded machine the stop can take longer, because each look runs `ps`. | user-delegated | intent |
| D-5 | What a failed `ps` or `awk` means | It is no answer. `group_alive` then asks `kill -0` for the group. A list that was read keeps today's meaning, so a zombie still does not count as alive. Every caller of `group_alive` gets this, the servers included. | user-delegated | intent |
| D-6 | What happens today when every `ps` fails | With a session that ignores TERM, no KILL comes, and the run waits for the session to end. run: `SELFTEST_CASES=st9 bash run-stop-selftest.sh` → a prototype case on today's `run.sh`: "the run did not end within 40 s of INT". With D-4 and D-5: KILL after 10 seconds, exit 130, on bash 5.3 and 3.2 | codebase-derived | fact |
| D-7 | The wall-clock loops of `bounded_group` | Only the wait between TERM and KILL changes. It counts its waits, `FWC_GRACE` times 5. The time limit of the command before it stays on `$SECONDS`. | user-delegated | intent |
| D-8 | Which other waits and `ps` reads stay | The shared limit of the fails-without-the-change check, and the ready wait of a server, stay on `$SECONDS`. The `ps` reads of a starting server's state, of a port's owner and of a leader's identity stay. None of them sends an early KILL. | user-delegated | intent |
| D-9 | Which waits already count and read no `ps` | `bounded`, the watch call and the Jira check. run: `grep -c 't=$((t+1))' run.sh` → 4: one in `bounded`, one in the Jira check and two in the watch call. All four loops ask `kill -0`. | codebase-derived | fact |
| D-10 | Whether a KILL is logged | Yes. When `group_stop` sends KILL, it prints one line. The line names the process group, the seconds of waiting it counted and the seconds that passed by `$SECONDS`. A stop without KILL prints none. A check past its limit prints none, because its log already says that it timed out. | user-delegated | intent |
| D-11 | How the tests cause the events | A file named by `BASH_ENV` wraps `sleep`, so that each wait of the run also adds 30 to `SECONDS`. The `ps` stub of the suite fails at one chosen call, or at each call after the signal. No case waits for a real clock step. The cases run `run.sh` with `/bin/bash`, as st1 does. | user-delegated | intent |
| D-12 | Where the tests go | New cases in `run-stop-selftest.sh`: a clock step during a build session, a check past its limit with a clock step, a `ps` that always fails with a session that ignores TERM, and a `ps` that works only at its first and third call. In the last case the session ends on TERM, and no KILL line may come. The server's case is (sv6) of `run-servers-selftest.sh`, extended: each `ps -A` after the TERM fails. A single failed call could hit the stop of the build session instead, and the case would then pass on today's code. | user-delegated | intent |
| D-13 | What a failing stop case prints | A case of `run-stop-selftest.sh` that finds a surviving process also prints how long the stop took, and the KILL line of the run's log or that there is none. This is test output, so no criterion covers it. | user-delegated | intent |
| D-14 | What stays uncovered | A session that needs more than 10 seconds gets KILL. KILL to the run cannot be caught. A signal can come before the pid of a new session is stored. A `ps` that never returns still blocks. A `ps` that succeeds without listing a live group is believed. | user-delegated | intent |
| D-15 | Comments, timing row, PR title and trailer | The comment above the run's traps no longer says that an empty `ps` answer reads as gone. The comment at `bounded_group` on wall-clock deadlines names the time limit only. The two suites' rows in `tools/selftest-suite-timings.tsv` get the measured time when it changes. Title: `fix(dev-pipeline): a clock step or a failed ps no longer cuts a stop short`. The body has a `Changelog:` trailer with `Migration: none.` | user-delegated | intent |
| D-16 | A server whose leader's start time cannot be read at the stop | The run stops a server that it started, without the check of its identity. `started_group_ours` does not change. So a server whose start time could not be read at its start stays up, as today. A wrong group is hit only when `ps` is broken and the id was reused in the same run. | user-delegated | intent |

Options weighed:

- D-1: (a) build the two fixes now — two proven ways to lose a session's cleanup go away, but the red run may have had another cause; (b) wait for a second red run — no work now, and the next red log would again not name its cause. The operator (user-answered) chose (a) because the fixes stand on their own.
- D-4: (a) count the waits — no clock can cut them short, and a loaded machine waits a little longer; (b) keep `$SECONDS` and add a check for a jump — one more rule, and a small jump passes it; (c) No new mechanism: leave `$SECONDS` — the fault stays. The agent (user-delegated) chose (a) because `bounded` already counts, for the same reason.
- D-5: (a) ask `kill -0` when `ps` gives no answer — the stop ends as soon as the group is gone, also with a broken `ps`; (b) read a failed `ps` as "alive" — each stop then takes the full 10 seconds with a broken `ps`, and a gone server would be signalled; (c) No new mechanism: use only `kill -0`, as `bounded_group` does — a zombie that nobody collected counts as alive, which `group_alive` exists to avoid. The agent (user-delegated) chose (a) because each caller gets a true answer.
- D-7: (a) the wait between TERM and KILL only — a check can clean up, and the limit keeps its meaning; (b) the time limit of the command too — the comment at that line says that it reads the clock on purpose, because counted polls run long on a loaded machine; (c) neither — the same fault stays one function away. The agent (user-delegated) chose (a) because it is one line and closes the early KILL.
- D-8: (a) leave them — a clock step or a failed `ps` there ends a wait early or refuses the run, and no cleanup is lost; (b) change them too — more places with their own tests, and no failure was seen there. The agent (user-delegated) chose (a) because the fault of this ticket is the early KILL.
- D-10: (a) one line at KILL — a KILL can leave a command of the session alive, and the log then shows why; (b) a line at each stop — noise in each normal run; (c) No new mechanism: the test measures the time itself — it cannot tell a KILL from a crash. A fourth way, only the counted time in the line, always says 10 and hides a clock step. The agent (user-delegated) chose (a) because the red run could not be explained without it.
- D-11: (a) `BASH_ENV` with a wrapped `sleep` — it hits on each run and costs no time; (b) stop the processes for 11 seconds with SIGSTOP — a real event, but the session often wins the race after it, and the case is slower; (c) set the clock of the machine — not possible in a test. The agent (user-delegated) chose (a) because it failed on today's code on each try.
- D-12: (a) four cases in the stop suite and one extended server case — each behavior has a case that fails without the change; (b) extend st1 to st5 — each of them would then test two events at once. The agent (user-delegated) chose (a) because one event for each case makes a red case readable.
- D-13: (a) print both — the next red run shows if KILL came and when; (b) keep the present output — the next red run is as mute as this one. The agent (user-delegated) chose (a) because it costs one line of test code.
- D-14: (a) keep these limits — three were settled in #1611, and none was seen here; (b) close them too — it needs a new way to track sessions, and a time limit for `ps`. The agent (user-delegated) chose (a) because no failure shows a need.
- D-15: (a) correct the comment that becomes wrong and add none — the names carry the rest; (b) a comment at each changed line — the repo asks for none by default. The agent (user-delegated) chose (a) because of the repo's comment rule.
- D-16: (a) stop it — a broken `ps` leaves no server behind, and the risk needs two rare events at once; (b) leave it — AC-3 would not hold for servers, and the port stays taken for the next launch. The agent (user-delegated) chose (a) because the run started that group itself.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: with a clock that steps 30 seconds forward at each wait, a stopped session and a check past its time limit both finish a cleanup of 1 second, and no KILL comes first
AC-2: with a `ps` that fails between two calls that work, a stopped session finishes its cleanup and leaves no process, and a run that is stopped while each `ps -A` fails still stops its server
AC-3: with a `ps` that always fails and a session that ignores TERM, a signalled run sends KILL after 10 seconds and ends with the signal's exit code. With a session that ends on TERM and a `ps` that fails from then on, the run ends with no KILL
AC-4: the log of a run that sends KILL to a session holds one line with the process group, the counted seconds and the seconds by the clock, and the log of a stop without KILL holds no such line

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A stop during which the clock steps | decided (D-4) |
| S-2 | A stop during which one `ps` fails | decided (D-5) |
| S-3 | A stop on a machine whose `ps` never works | decided (D-5) |
| S-4 | A check that runs past its time limit | decided (D-7) |
| S-5 | The log line of a KILL | decided (D-10) |
| S-6 | The output of a failing stop case | decided (D-13) |
| S-7 | A server stopped while `ps` is broken | decided (D-16) |
| S-8 | Exit codes, claim label, scratch archive, last log line | out-of-scope — they do not change, and the present cases cover them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, rewritten from an automatic report. spec-reviewer: no blockers and 6 warnings, all settled (D-4, D-10, D-12, D-14, D-16). implementability-probe: 2 guess-points, neither blocking, both settled (D-12, D-16). All four criteria are covered.

Split: not split. One script and two suites change.

Explore: done. Read each stop and wait of `run.sh`, both suites and the CI log. Ran old and new prototypes on bash 5.3 and 3.2, and st5 on Ubuntu 26.04 in a container.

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
