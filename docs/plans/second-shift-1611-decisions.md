# Decision record — #1611 Stopping a run can leave a process of its session alive

Receipt: v6

## Summary

The scheduler starts each build, review and blind session as the leader of its own process group. On a signal or a time limit it stops the whole group with the present `group_stop`: TERM, a wait of up to 10 seconds, then KILL. The wait matters, because a real session runs its commands in other groups and ends them itself.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or from a probe, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which starts already lead their own group | The watch call, `bounded_group` (lanes, checks, prettier) and the servers do. The sessions that `bounded()` starts do not. run: `grep -n 'POSIX::setsid' plugins/dev-pipeline/skills/run/run.sh` → the detach wrapper, `bounded_group`, `servers_start` and `watch_once` | codebase-derived | fact |
| D-2 | What runs outside the session's group | Each Bash tool command and each hook leads its own group. A stdio MCP server is in the session's group. run: `ps -A -o pid,ppid,pgid,command` → during a session of `claude -p` 2.1.356: command 55478 in group 55478, MCP server 34232 in group 34066 of session 34066; in a second session, hook 44796 in group 44796 | codebase-derived | fact |
| D-3 | What a real session does on TERM | It ends its own commands, then exits with 143. run: `kill -TERM -- -<session>` → sent during a Bash command: gone after 0.68 to 0.90 s, no process left, also with a second TERM 0.1 s later. With a command that ignores TERM: gone after 2.16 s, none left | codebase-derived | fact |
| D-4 | What a fast KILL does | It leaves the session's command alive. So the 0.2 s of the group branch in `reap` is too short for a session. run: `kill -TERM -- -<session>; sleep 0.2; kill -KILL -- -<session>` → the command stayed alive in 2 of 5 trials | codebase-derived | fact |
| D-5 | How a session starts | `bounded()` starts its command through the same `perl` `setsid` line as `bounded_group`. `spawn` and `blind_start` are its only callers, so every session is covered. `perl` is already a condition of every launch (`env-perl`). | user-delegated | intent |
| D-6 | How a session is stopped | `reap` calls the present `group_stop` for `$CHILD`. When the group does not exist yet, it sends TERM to `$CHILD` itself first. Without that, `group_stop` would wait for a session that nobody signalled. The timeout path of `bounded()` uses `reap` and keeps no second loop. It still returns 124. | user-delegated | intent |
| D-7 | Time between TERM and KILL | Up to 10 seconds, for a signal and for a time limit. It is the value of `group_stop` and of today's time limit. A run stopped by a signal now ends 1 to 3 seconds later in the normal case. A process that ignores TERM can cost 10 seconds. The scheduler prints no new line about the wait. | user-delegated | intent |
| D-8 | The watch call and the check commands on a signal | They get the same stop and the same 10 seconds, in place of 0.2 seconds. Every child then leads a group, so the flag `CHILD_GROUP` goes. `lane-review.sh` of the replay kit stops setting it. The time limits of `bounded_group` and `watch_once` do not change. | user-delegated | intent |
| D-9 | Who stops a blind session | Its background subshell, which alone knows the session's pid. The subshell gets a trap for TERM, INT and HUP that calls `reap` and exits. The scheduler sends TERM to every subshell that runs, then waits for them, and clears `PLAIN_PID` and `PASS1_PID`. `reap` and `scratch_close` use one function for this. It is defined above `scratch_close`, because `terminal` can call that before the library is read. | user-delegated | intent |
| D-10 | Why the subshell needs the HUP trap | A HUP to the group of a detached run, or a closed terminal, reaches the subshell directly. Without the trap the subshell dies and its session goes on. run: `kill -HUP -- -<printed pid>` → sent during pass 1 to a prototype with a TERM trap only: the session's processes stayed alive. With the HUP trap: none | codebase-derived | fact |
| D-11 | Ctrl-C and a detached run | Ctrl-C no longer reaches the session itself. The trap of `run.sh` passes the stop on. The detach wrapper stays as it is, and so does `caffeinate`, which follows the run's pid. A signal can arrive twice, from the group and from the wrapper, and that is harmless (D-3). | user-delegated | intent |
| D-12 | A session that reads the terminal | Nothing changes. The input of every session is a file, and its Bash commands have no terminal today either. run: `grep -n 'BOUNDED_STDIN:-/dev/null' plugins/dev-pipeline/skills/run/run.sh` → the redirect in `bounded`; `ps` on a Bash command of a session → state `Ss`, a session of its own | codebase-derived | fact |
| D-13 | Bash 3.2 and Linux | The change uses only forms that `run.sh` already uses on both systems. run: `ZBASH=/bin/bash bash z-selftest.sh` → the prototype under bash 3.2.57 on macOS: 8 of 8 stops left nothing. The same under bash 5.3.9. Linux was not tried at intake. The CI of the PR runs the new suite there. | codebase-derived | fact |
| D-14 | What is not covered | Four cases stay as they are. (1) A command in another group, when its session did not end within 10 seconds. (2) KILL to the scheduler or to its group. The session then goes on alone, where a group KILL ends it today. (3) What a session leaves when it ends by itself. (4) A signal in the instant between the start of a child and the storing of its pid. | user-delegated | intent |
| D-15 | `plain-review.sh run` | Not touched. The interactive review skills use it, not `run.sh`. It has no trap, so a session in its own group would survive a stop of its caller. | user-delegated | intent |
| D-16 | The new tests | One new suite, `plugins/dev-pipeline/skills/run/run-stop-selftest.sh`. It holds its own fake session and sets `RUN_CLAUDE` to it after `fixture`. `run-selftest-lib.sh` does not change: the fails-without-the-change check copies only the tagged suite, not the library. (y2) stays as it is. (x1) and (x1b) keep every assertion, but send their signal when the build session runs, after a wait of at most 120 seconds, and fail when it never starts. Changed in build: both cases sent the signal a fixed 1.5 seconds after the round began, and on a loaded machine it came before the session, so the check was red. | user-delegated | intent |
| D-17 | The fake session | It has two children. The first is a shell whose own child loops over a `sleep`, so a new process starts when the present one ends. The second leads its own group, and the fake ends it 1 second after TERM, as a real session does. Each process carries the fixture's path, so the suite matches only its own. | user-delegated | intent |
| D-18 | The cases of the suite | INT during a build. A build past its limit. TERM during the review session. TERM to the run during pass 1. HUP to the group of a detached run during pass 1. Pass 1 past its limit. Each case waits with a bound, so that it fails on the old code and does not hang. | user-delegated | intent |
| D-19 | Proof that the tests see the gap | The old code fails, and so does a 0.2 second wait. run: `bash z-selftest.sh` → a prototype suite with a fake like D-17's, in a scratch copy. On today's `run.sh`: TERM, INT, HUP and the time limit of a build, and TERM and HUP of a detached run in pass 1, each left processes. With `group_stop` cut to 0.2 s: the four build cases failed. With the full change: none failed, and a build stop took 1 to 2 s | codebase-derived | fact |
| D-20 | Texts that become wrong | The comments that say `bounded()` reaps one level down (at `bounded_group` and at the watch call), and the comments at `reap` and at `blind_start`. `run/SKILL.md` step 3 gets one sentence: after an uncatchable kill, a session can still run, and it is not in the group that `pgrep -g` checks. | user-delegated | intent |
| D-21 | PR title and trailer | `fix(dev-pipeline): stopping a run leaves no process of its session's group`. The body has a `Changelog:` trailer. It names the wait of up to 10 seconds. Migration: none. | user-delegated | intent |
| D-23 | The replay kit | `lane-review.sh` runs the functions of `run.sh` and has no trap. Its session would now survive a Ctrl-C of the kit. It gets one line: a trap for INT, TERM and HUP that calls `reap` and exits. It gets no test of its own, because it is an operator's evaluation tool. | user-delegated | intent |
| D-24 | The list of slow suites | The new suite gets its row in `tools/selftest-suite-timings.tsv`, with the time the build measures, when that is 9 seconds or more. The sweep of the lane then skips it, so `## Checks` names it. | user-delegated | intent |
| D-22 | Order with other work | The build starts after #1607, #1613 and #1608 are merged. The open PRs #1570 and #1573 also edit `run.sh` and `run/SKILL.md`, but not the functions of this ticket. run: `gh pr diff 1570` and `gh pr diff 1573`, changed lines searched for `reap`, `CHILD`, `bounded`, `PLAIN_PID`, `PASS1_PID`, `group_stop` and `scratch_close` → no match | user-delegated | intent |

Options weighed:

- D-5: (a) the `setsid` line in `bounded()` — one line covers every session; (b) No new mechanism: keep the present start and walk the process tree at the stop — the walk races with new processes, which is the defect itself. The agent chose (a) because a group signal has no such gap.
- D-6: (a) No new mechanism: call `group_stop` — it already does TERM, wait and KILL; (b) set `CHILD_GROUP=1` for a session and keep the group branch of `reap` — the smallest diff, but D-4 shows that it orphans commands. The agent chose (a) because (b) is worse than today for a real session.
- D-7: (a) 10 seconds for both — one value, four times the slowest end that was measured; (b) 3 seconds on a signal — a faster stop, but little room on a loaded machine; (c) no KILL on a signal, as today — a stuck session lives on. The agent chose (a) because the wait ends as soon as the group is gone.
- D-8: (a) one stop for every child — the flag and a second code path go; (b) keep 0.2 seconds for the checks and the watch call — a stop stays fast there, but the flag stays too. The agent chose (a) because only a process that ignores TERM pays for it.
- D-9: (a) the subshell stops its own session — it holds the pid; (b) the scheduler finds the pid with `pgrep -P` — it works from outside, but it races with the start of the session. The agent chose (a) because no lookup is needed.
- D-11: (a) rely on the trap — only viable option. A session in its own group cannot get the terminal's Ctrl-C.
- D-14: (a) leave the four cases and name them — no new mechanism; (b) record each command's group while the session runs — a poller for a case nobody has seen. The agent chose (a) because the observed failure does not need (b).
- D-15: (a) leave it — it works as its callers expect; (b) give it a group and traps too — more scope, in another flow. The agent chose (a) because the ticket is about stopping a run.
- D-16: (a) a new suite with its own fake — short, and the red run proves the right thing; (b) new cases in `run-claim-selftest.sh` and a new plan in the shared library — the old tree lacks the plan, the suite takes 5 minutes, and two open PRs edit both files. The agent chose (a) because (b) can fail for the wrong reason. For the signal of (x1) and (x1b): (a) wait for the session with the present `session_sleep_alive`, with a bound — the signal always finds a session; (b) a longer fixed sleep — slower on every run, and a slower machine still beats it; (c) No new mechanism: keep the 1.5 seconds at `plugins/dev-pipeline/skills/run/run-claim-selftest.sh:314` — the check stays red under load. The build chose (a) because it does not depend on the machine's speed.
- D-17: (a) a loop two levels down plus a command in its own group — fails on every run without the fix; (b) a session that starts its next command after the present one — the ticket's own script, which missed the gap in some trials; (c) a session that starts a process from its TERM trap — certain too, but the new process ends only at the KILL, 10 seconds later. The agent chose (a) because it is certain and fast.
- D-18: (a) six cases — each session kind, each way to stop it, about a minute in all; (b) every signal for every session kind — twelve cases for the same code path. The agent chose (a) because the three traps differ only in the exit code.
- D-20: (a) correct them here — the change makes them wrong; (b) leave them — a reader is told that a session is reaped one level down. The agent chose (a) because the repo asks for it.
- D-21: (a) `fix` — it is a defect; (b) `feat` — no new capability. The agent chose (a) because it is the honest verb.
- D-22: (a) after the three — no conflict in `run.sh`; (b) now — shared files conflict. The agent chose (a) because the calling session set that order.
- D-23: (a) one trap line in the kit — a stop keeps working there; (b) leave it — a stopped replay leaves a paid session running. The agent chose (a) because the change itself causes the gap.
- D-24: (a) the row and a check line — the suite runs once per head; (b) no row — each plain sweep takes about a minute longer. The agent chose (a) because the table asks for every suite of 9 seconds or more.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: after a signal to the run, and after a session's time limit, no process of the fake session is alive; that includes the command in its own group, which the fake ends 1 second after TERM
AC-2: the same holds for a build session, a review session and a blind session, and when HUP goes to the whole process group of a detached run during pass 1
AC-3: in the stopped cases the run exits with the code of its signal, keeps the claim label, has archived and removed its scratch folder, and ends its log with the line that says that the claim is left in place; a stop at the time limit still ends the build case `build-blocked`
AC-4: the suite's cases use a session whose process two levels down starts a new process when the present one ends, and they fail on the code without the change

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | How long a stopped run takes to end | decided (D-7) |
| S-2 | Ctrl-C in a foreground run | decided (D-11) |
| S-3 | A signal to a detached run | decided (D-9) |
| S-4 | The watch loop in `run/SKILL.md` after an uncatchable kill | decided (D-20) |
| S-5 | Exit codes, terminal slugs and log lines | out-of-scope — AC-3 keeps them as they are. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-stop-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-detach-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-record-selftest.sh`

## Intake steps

Requirements: a written ticket. The body now has AC ids, the measured behavior of a real session and the limits of the guarantee. spec-reviewer: one blocker, the commands in other groups, which D-2 to D-7 settle. Its six gaps are in D-6, D-7, D-9, D-14, D-17 and D-18. implementability-probe: no blocker. Its two guess-points are D-23 and D-24, and D-9 takes in its notes.

Split: not triggered. One deliverable in one function group, about 40 changed lines and one new suite.

Explore: done. Read every start and stop of a process in `run.sh`, `plain-review.sh` and `lane-review.sh`. Ran 15 short sessions of the real CLI against six ways to stop them. Built the change in a scratch copy and ran it on two bash versions, with two weakened variants.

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
