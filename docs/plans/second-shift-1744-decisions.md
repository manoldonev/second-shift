# Decision record — #1744 Three checks pass or fail for the wrong reason, and a test suite leaves servers running

Receipt: v7

## Summary

This ticket closes four small gaps in checks and tests. Two reviewer checks say when they cannot read the config. The review bench gives a run without a transcript its own status. A run keeps its limits from its checks and sessions. The server suite stops the servers that it started.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-7 | What a broken config does today | Both checks are silent, or give a false finding. run: `both scripts in a scratch repo with a cut-off config that registers foo-reviewer` → the agent file is missing: exit 0, no output. The agent file is there: `ORPHAN`, exit 1, and the hook denies the commit | codebase-derived | fact |
| D-8 | When a config counts as broken | The chosen config file exists, and jq cannot read it as a JSON object. A syntax error, an empty file and a file that holds a list all count. A missing config stays as today. | user-delegated | intent |
| D-9 | What the command line does with a broken config | It writes one line to stderr with the path of the file and the name of the check. It exits 1 and runs no further check, because each later finding could be false. | user-delegated | intent |
| D-10 | What the commit hook does with a broken config | It lets the commit through, with exit 0 and no decision. It prints a `systemMessage` that names the file and says that this check did not run for this commit. It writes the same line to stderr. No finding follows, so the false `ORPHAN` block goes away. | user-delegated | intent |
| D-11 | What the sibling hook does when it cannot run | The type-check hook lets the commit through and shows a `systemMessage`. run: `grep -n systemMessage plugins/dev-pipeline/hooks/pre-commit-typecheck.sh` → line 144: "The type-check did not run" | codebase-derived | fact |
| D-12 | The status of a bench run with no transcript | `no-transcript`. It applies when the session's own file `<session id>.jsonl` is not found and no other status rules the run out. The order is `modified-checkout`, `voided-blindness`, `no-output`, `no-transcript`, `ok`. The run is not judged, and the row counts it under `voided=`. | user-delegated | intent |
| D-13 | What a rescore does | It scans the runs with the status `ok`, `voided-blindness` and `no-transcript`. A voided run stays voided, with its stored hits, while a transcript file that those hits name is missing. In each other case the rescore decides again by D-12, as today. So a run can become `ok` later, where its transcript is. | user-delegated | intent |
| D-14 | How AC-3 is tested without a paid call | In `bench-arms-selftest.sh`, with its fake `claude`. The fake writes a transcript for its `--session-id` under the scratch home, and a switch leaves it out. The new cases score one arm and rescore one results file. | user-delegated | intent |
| D-15 | Whether a limit in the shell changes a suite | Yes. run: `RUN_CHECKS_RED_MAX=1 bash plugins/dev-pipeline/skills/run/run-queue-selftest.sh` → 69 passed, 2 failed, both in q7. Without it: 71 passed, 0 failed | codebase-derived | fact |
| D-16 | Where the limits are removed | In `run.sh`, not in the suite library. The five are `RUN_BUILD_TIMEOUT`, `RUN_REVIEW_TIMEOUT`, `RUN_LANE_TIMEOUT`, `RUN_COST_CEILING` and `RUN_CHECKS_RED_MAX`. They join the list of the watch variables that reach no check, server or session. The detached restart keeps them. Departs from AC-4: the ticket asked for suites that do not depend on any shell, and a suite started by hand in a shell with an exported limit is not covered. | user-delegated | intent |
| D-17 | Whether that list reaches both checks and sessions | Yes. run: `grep -n WATCH_UNSET plugins/dev-pipeline/skills/run/run.sh` → `SCRUB_ENV` for checks and servers, and the `env` of the three session starts | codebase-derived | fact |
| D-18 | What an unselected case of the server suite does | It starts no run and no server. This holds for sv6, sv7, sv8, sv10 and sv14, which start a run without `run_case`, and for the listeners of sv1, sv5 and sv6. These listeners start after `fixture`, which decides if the case is selected. | user-delegated | intent |
| D-19 | How the suite stops what is left | The server suite sets an exit trap of its own, which also does what the trap of the library does. The library does not change for this, because the lane puts a changed library on the old code. The trap lists the user's processes with `lsof` by working directory. It kills each one whose directory is in the suite's own temporary directory, the suite itself excepted. It repeats this until none is left, at most 5 times, and then deletes the directory. The listener of sv4 starts in that directory too, not in `/`. | user-delegated | intent |
| D-20 | Whether the exit trap runs at a TERM | Yes. run: `a small script with an EXIT trap, stopped with TERM during a command substitution` → the trap ran on bash 3.2.57 and 5.3.9, exit 143 | codebase-derived | fact |
| D-21 | How AC-5 and AC-7 are proved | A new suite `servers-cleanup-selftest.sh` beside the server suite. Only the new suite is tagged for the two criteria. It runs the server suite as a child with a private `TMPDIR`. It then lists only processes whose working directory is in that `TMPDIR`. A `python3` wrapper on the child's path logs each `http.server` start. The suite stops what it finds there, and nothing else. | user-delegated | intent |
| D-22 | Which runs of the server suite the new suite makes | Two. One selects sv3, which needs no server: no start is logged, and nothing is left. One selects sv7 and sends TERM to the child when the server is recorded: nothing is left. The full run is the ordinary run of the server suite. | user-delegated | intent |
| D-23 | One ticket or a split | One ticket. Each part is a few lines with one or two cases. If the build runs out of time, sections 1 and 2 and sections 3 and 4 are the two halves. | user-delegated | intent |
| D-24 | Whether the shakedown guard gets a rule for migration commands | No. The guard and the shakedown skill do not change. The question was: "Should I leave part 1 out of #1744 and build the other four parts?" Operator: "yes" | user-answered | intent |

Options weighed:

- D-8: (a) not a JSON object — an empty file counts, as in `run.sh`; (b) only what `jq empty` refuses — an empty file passes in silence. The agent (user-delegated) chose (a) because the empty file is the same mistake.
- D-9: (a) stop at the broken file — one clear cause; (b) go on with an empty config — false `ORPHAN` findings follow. The agent (user-delegated) chose (a) because the later findings cannot be trusted.
- D-10: (a) allow and tell the user — a broken file of a colleague or of the main checkout blocks nobody's commit; (b) deny — the commit stops for a file that it does not touch, also in each linked worktree; (c) No new mechanism: stderr only, as the present notices — I believe that the user does not see it. The agent (user-delegated) chose (a) because the type-check hook does the same, and `run.sh` and doctor refuse such a config.
- D-12: (a) a status of its own — the row shows how many runs were not checked; (b) `voided-blindness` — it claims a read that nobody saw; (c) `ok` with a warning — the run still counts. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-13: (a) keep the void while its proof is gone, else decide again — a corrected scan rule can still clear a run; (b) keep each void for ever — a rescore after a corrected rule has no use. The agent (user-delegated) chose (a) because that is the purpose of `--rescore`.
- D-14: (a) the fake `claude` of the present suite — no cost, and it runs the real `bench.py`; (b) a unit test of `blindness_violations` — it does not show the status in the results. The agent (user-delegated) chose (a) because the status is what counts.
- D-16: (a) `run.sh` — it covers the sweep, and the suite that a build session runs, and a test can fail without the change; (b) the suite library — it also covers a suite started by hand, but the lane puts the new library on the old code too, so no test of it can fail there; (c) both — two places for one rule. The agent (user-delegated) chose (a) because the run is what hands its limits on, and it has a list for this.
- D-18: (a) start nothing — less time, and nothing to clean; (b) only the exit trap — each unselected case still starts servers for some seconds. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-19: (a) by working directory — it finds servers, waiting starts and a run that still lives, and it cannot hit another suite; (b) a list of recorded process ids — a start that is not recorded yet is missed, and an id can be reused; (c) No new mechanism: the stops at the end of each case — a suite that is stopped in the middle skips them. The agent (user-delegated) chose (a) because the temporary directory is unique for each run of the suite.
- D-21: (a) a new suite that runs the present suite as a child — it fails on the old suite, and it costs one suite; (b) a case inside the server suite — it would run itself. The agent (user-delegated) chose (a) because the lane proves a test against the old code.
- D-22: (a) two runs — each way to leave a server has a proof; (b) one run for each of the cases — many minutes, and each guard has the same form. The agent (user-delegated) chose (a) because of the time.
- D-23: (a) one ticket — one build and one review; (b) two tickets by plugin — a second run for a few lines. The agent (user-delegated) chose (a) because the parts are small and share no file.
- D-24: (a) leave the rule out — a migration command after the yes is stopped only by the text of the skill; (b) add a second list beside the present one — it reverses the decision that the list is complete, and it blocks harmless commands such as `npx jest migrations`. The operator (user-answered) chose (a) because the guard's list is complete by decision.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-2: with a config that is cut off, and with an empty one, each of the two checks run from the command line exits 1, names the file on stderr and reports no other finding
AC-3: with the fake CLI, a run that leaves no transcript is stored as `no-transcript` and is not judged. A rescore of an `ok` run with no transcript gives `no-transcript`. A rescore of a voided run whose transcript is gone gives `voided-blindness`
AC-4: a run launched with all five limits set runs a check, a build session and a review session, and none of them sees one of the five variables
AC-5: a run of the server suite with only sv3 selected starts no `http.server`, and leaves no process whose working directory is in its temporary directory
AC-6: with a config that is not a JSON object, the hook input of a `git commit` gets exit 0 and no deny from each of the two checks, and a `systemMessage` with the path of the file and the name of the check. This holds also when the config registers a reviewer whose agent file exists
AC-7: a TERM to the server suite, while the server of its selected case sv7 runs, leaves no process whose working directory is in its temporary directory

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-3 | The command-line output on a broken config | decided (D-9) |
| S-4 | The message at a commit with a broken config | decided (D-10) |
| S-5 | The status of a bench run and its printed line | decided (D-12) |
| S-6 | A rescored results file | decided (D-13) |
| S-7 | The environment of a check or session of a run | decided (D-16) |
| S-8 | Processes left after the server suite | decided (D-19) |
| S-9 | Other scripts that read a broken config in silence | out-of-scope — the ticket names two checks |
| S-10 | Servers that older runs left behind | out-of-scope — nothing here stops a process that this suite did not start |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, checked again at 908aa30d. spec-reviewer: needs revision, with 2 blockers and 7 warnings. The blockers were in a part on the shakedown guard, which the operator then took out (D-24). The rest is settled (D-8, D-10, D-13, D-14, D-18, D-19, D-22). implementability-probe: 3 guess-points, none blocking, settled (D-19, D-21) or gone with that part. All six criteria are covered.

Split: not split. The parts are small, share no file and fit one build (D-23).

Explore: done. Read both checks, the hooks beside them, the bench, `run.sh`, the suite library and the server suite. Tried prototypes in a scratch clone.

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
