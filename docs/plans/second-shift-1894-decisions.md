# Decision record — #1894 A blind review by hand keeps its limits, ends when it is stopped, and says why it failed

Receipt: v8

## Summary

The ticket repairs the blind session that `plain-review.sh run` starts for a review by hand. The session does not start without its flags. A stop or the time limit ends it, with time for its own cleanup. A session that gives no verdict says why, to the operator alone. One check of agent files in `review-lead` no longer loses a failed read.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Flags that cannot be built | No session starts. `run` ends like its other setup failures: exit 1, status `setup`, and `why` with the words "the blind review's flags could not be written". The plain review may be missing, and the review goes on. Pass 1 and the outsider session keep their present rules for a failed session. Read the output of `args` first, and test its exit code before you use any of it. | user-answered | intent |
| D-2 | How a stop reaches the session | `run` sets the present traps for each ticket kind, and no longer only in `mcp_file`. Further stop signals are ignored during the stop, as `run.sh` does. The exit code is 143 for TERM, HUP and INT. A shell cannot trap an INT that is ignored when it starts, so a test for INT starts the script with the default INT. | user-delegated | intent |
| D-3 | A process group for the session | No group of its own. The session stays in the script's group, because a KILL of that group ends it today. | user-delegated | intent |
| D-4 | The end of the session | TERM first. Then look about 5 times a second, for up to 10 seconds, and go on as soon as the session has ended. After 10 seconds, KILL the session. The stop and the time limit use the same function. Remove the MCP server file before this wait. | user-delegated | intent |
| D-5 | Where the raw reason goes | One line on stderr of `run`, only when the session ended by itself with no verdict (status `no-verdict`), not at the time limit or a stop: `plain-review: the session ended with exit <code>: <text>`. `why` keeps its words, because the skills copy it into comments. Both review skills say: give the operator this line in the chat, and put it in no comment. | user-delegated | intent |
| D-6 | The shared reason command | `plain-review.sh reason`. Inputs: the exit code, the result file and the stderr file, all required. Outputs: one line, `the session ended with exit <code>: <text>`. The text is the first that exists: `result`, `errors` or `subtype` of a result that is an error (`is_error` is true, or `subtype` is not `success`), the last line of stderr that is not empty, or `it gave no error text`. Control characters become spaces, and the text is cut to 300 characters. Errors: exit 2 on another number of arguments. A file that is missing or unreadable counts as empty. In `run.sh`, `blind_collect` writes this line with `say` where it reports "returned no verdict". `BLIND_WHY` stays as it is. | user-delegated | intent |
| D-7 | The check of the agent files | A `find` that fails ends the loop, so the present `cannot be read` is printed. Lines that were printed before stay. When it prints a path and `cannot be read`, each of the two present report sentences is right. `git diff` and the other parts stay as they are. | user-delegated | intent |
| D-8 | The test of the skill text | AC-7 gets no test. It is only instruction text for the two review sessions. | user-delegated | intent |
| D-9 | How Claude Code stops a review that runs in the background | It sends TERM to each process of the task, also to one with its own group. It kills all of them about 1.4 seconds later. So the session ends today. The MCP server file stays, because the script waits 2 seconds first. run: `TaskStop on a background task with stand-ins that log signals` → TERM at 899.57 for all three, last sign of life at 900.9. run: `TaskStop on plain-review.sh run --jira-key with a stand-in session` → `plain-review-mcp.*/mcp.json` is left | codebase-derived | fact |
| D-10 | What a real blind session starts | The hook commands of its file reads, and under Jira the stdio MCP servers. It has no Bash tool. Claude Code stops these servers itself on a normal end: INT, TERM after 100 ms, KILL after 400 ms more. `SessionEnd` hooks get 1.5 seconds by default, and up to 60 when settings say so. So its children can stay only when the session itself has to be killed. run: `curl -sL https://code.claude.com/docs/en/mcp.md \| grep -A4 'How Claude Code stops a stdio server'` → the three signals and times. run: `grep -n 'files="Read,Grep,Glob"' plugins/dev-pipeline/tools/plain-review.sh` → the tool list of `args` | codebase-derived | fact |
| D-11 | A stop while the session starts | From just before the start of the session until its process id is saved, a TERM, HUP or INT only sets a local variable. Then `run` restores its stop traps and, when the variable is set, stops as D-2 says. The test sends a TERM from a `DEBUG` trap, just before the command that saves the id, for each ticket kind. Added in build: the ticket's AC-2 asks for this moment and no row covered it; the new unit is the variable, a flag. | user-delegated | intent |

Options weighed:

- D-1: (a) do not start, and say why — the review goes on without its blind part; (b) start without the flags, as today — the session has none of its limits, and its verdict counts. The operator (user-answered) chose (a) because a session without its limits must not run. Operator: "Yes, as recommended"
- D-2: (a) the present traps on every path — three lines move, and an INT that is ignored at the start stays ignored; (b) leave it, since Claude Code stops the session itself — a signal to the script alone leaves the session running for a GitHub ticket. The agent (user-delegated) chose (a) because the ticket asks for a stop on all three paths.
- D-3: (a) stay in the group of the script — a grandchild can stay behind after a KILL; (b) an own group, as in `run.sh` — a KILL of the script's group no longer reaches the session. The agent (user-delegated) chose (a) because a stop of the group must not get worse.
- D-4: (a) up to 10 seconds, then KILL the session — the children of a session that hangs stay; (b) also KILL its direct children — a new automatic cleanup with no observed case, which is the operator's decision; (c) keep 2 seconds — a cleanup of 4 seconds is cut, and the MCP file stays after a stop by Claude Code. The agent (user-delegated) chose (a) because a session that ends on TERM stops its own children.
- D-5: (a) stderr of `run` and one sentence in each skill — the session must pass the line on; (b) the raw text in `why` — the skills copy `why` into comments; (c) a new file in the out folder — one more name for other versions to know. The agent (user-delegated) chose (a) because no raw text may reach a comment unread.
- D-6: (a) one subcommand for both places — a new entry in the usage text; (b) only by hand — the log of a run keeps "returned no verdict" alone. The agent (user-delegated) chose (a) because the run needs one changed line for it.
- D-7: (a) end the loop at the first failure — the files after it are not checked, and the answer is already "cannot be read"; (b) keep the exit code of the last file, as today — a failed read is lost. The agent (user-delegated) chose (a) because the check then tells what it knows.
- D-8: (a) no test — wording of an instruction; (b) a test that looks for the sentence — the repo's test rules refuse a check that prose is present. The agent (user-delegated) chose (a) because such a test proves nothing.
- D-11: (a) a local flag that holds the signal until the id is saved — one variable and a second setting of the traps; (b) No new mechanism: `session_stop` reads `$!` when `SESSION` is empty (`plugins/dev-pipeline/tools/plain-review.sh:519`) — `$!` can name a helper process that bash started before the session, or a session that has already ended, so a stop can signal a wrong process; (c) ignore the signals during the start — the stop is lost and the session goes on. the build chose (a) because only it carries out the stop and signals no other process.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: with a `jq` that fails only for the flags, no session starts, the exit code is 1, the status is `setup` and `why` names the flags. Today the session starts and the status is `ok`
AC-2: after a TERM, a HUP or an INT to the script alone, the session is gone and the exit code is 143, with a GitHub ticket, with a Jira key and with no ticket. Today the session goes on for the first and the last
AC-3: with a session that needs 3 seconds after a TERM, the MCP server file is gone within about 1 second of the signal. Today it is there until the session has ended
AC-4: at the time limit, a session that needs 4 seconds to clean up finishes it. Today it is killed after 2 seconds. A session that ignores TERM is gone after about 10 seconds
AC-5: an error result with `result`, one with `errors` alone, a last line on stderr and an empty output each give one stderr line with the exit code and the text, or with the words for no text. `why` keeps its words. A run whose plain session crashes has the line in its log and not in the posted verdict
AC-6: with an unreadable folder under the agents folder, and a later changed path that needs no search, the check prints `cannot be read`. Today it does not. The present cases are H6 in `runtime-shim-selftest.mjs`
AC-7: exempt — only instruction text for the review sessions, and no test can prove what a session then does (D-8)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The end of `run` without flags | decided (D-1) |
| S-2 | The end of `run` after a stop | decided (D-2) |
| S-3 | The time limit of `run` | decided (D-4) |
| S-4 | The reason line on stderr of `run` | decided (D-5) |
| S-5 | `plain-review.sh reason`, called by `run.sh` | contract (D-6) |
| S-6 | The answer of the agent-file check in `review-lead` | decided (D-7) |
| S-7 | The joined verdict and its comment | out-of-scope — its words come from `why`, which does not change |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the caller's text, rewritten with seven criteria on the caller's word. spec-reviewer: one blocker and three warnings. All were settled in the text: D-1, D-4, D-5 and D-6. Plan questions: NONE, no points. Probe: would build without a question. 2 guess-points from the code, both settled: D-6 and D-7.

Split: not triggered. One deliverable, and the parent was split before.

Explore: done. Read `plain-review.sh`, the blind functions of `run.sh`, both review skills and their tests. Tried the stops, the time limit, the flags and the reasons with stand-ins, on one patched tool file. D-7 relies on a check that keeps an outsider's code out (running code), and the outsider questions were answered. AC-6 states the refusal.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: on the text of the parent ticket, before this ticket was cut from it.
Lenses: ending-forensics opus 6 · process-lifecycle opus 6 · reader-and-seam-census opus 6 · session-inputs-audit opus 6 · premortem opus 6
Tally: rows added 0 · snapshot claims overturned 0 · questions added 0

The caller's notes already held the pool's findings. So the snapshot was written after the pool was read, and the tags say little about what the pool added.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | ending-forensics | All 745 saved blind results are clean ends, so no saved file shows a failure (`run-*/*/plain-*.json`) | already-had | already had — D-5. No saved failure exists to copy |
| F-2 | ending-forensics | A usage limit was seen in two older build sessions with text output (`777-lean-spawn-*-build.log`) | not material | not material — an older text-output session. D-5 prints any text |
| F-3 | ending-forensics | The docs say how a rate limit, a failed sign-in and a turn limit look in the JSON result (agent SDK docs) | already-had | already had — D-5 |
| F-4 | ending-forensics | A time limit and a cancel leave the same empty output | already-had | already had — D-5. An empty output gets its own words |
| F-5 | ending-forensics | Every failure reads "returned no verdict", by hand and in a run (`plain-review.sh`, `draft`) | already-had | already had — D-5. The verdict rule stays as it is |
| F-6 | ending-forensics | By hand, the session starts when its flags cannot be built (`plain-review.sh:549`) | already-had | already had — D-1. The status list stays closed |
| F-7 | process-lifecycle | At the time limit by hand, the children stay and 2 seconds cut a longer cleanup (`plain-review.sh:504`) | already-had | already had — D-4 |
| F-8 | process-lifecycle | The traps are set only for a Jira ticket (`plain-review.sh:507`) | already-had | already had — D-2 |
| F-9 | process-lifecycle | After a clean end, a child that still runs is stopped by nobody (`run.sh:449`) | not material | not material — no clean end with a live child was observed |
| F-10 | process-lifecycle | In a run, a signal to one blind session stops that one alone (`run.sh:1365`) | not material | not material — the run already stops each session alone |
| F-11 | process-lifecycle | A start command that ends in exec keeps the process id at both places (`plain-review.sh:561`) | not material | not material — belongs to the adapter ticket #1891 |
| F-12 | process-lifecycle | A process group for the session alone would make a group stop worse (`plain-review.sh:561`) | already-had | already had — D-3 |
| F-13 | reader-and-seam-census | The replay kit needs the names of the blind functions of `run.sh` (`replay.py:60`) | not material | not material — belongs to the adapter ticket #1891 |
| F-14 | reader-and-seam-census | `verdict-join.sh` turns an unknown status into null (`verdict-join.sh:195`) | already-had | already had — D-5. No new status word |
| F-15 | reader-and-seam-census | The audit sweep finds blind sessions by name and by file pattern (`sweep.mjs:724`) | not material | not material — belongs to the adapter ticket #1891 |
| F-16 | reader-and-seam-census | The replay shim reads its setup from the environment (`claude-shim.sh:16`) | not material | not material — belongs to the later step with a second provider |
| F-17 | reader-and-seam-census | Another version of `review-lead` can call `run` and read its files (`plain-review-tools.sh:36`) | already-had | already had — D-6 |
| F-18 | reader-and-seam-census | A map of the parent ticket: each item, its place and its tests | already-had | already had — D-1 |
| F-19 | session-inputs-audit | The two starts pass on different environments (`run.sh:461`) | not material | not material — belongs to the later step with a second provider |
| F-20 | session-inputs-audit | The login on macOS needs the variable USER | not material | not material — belongs to the later step with a second provider |
| F-21 | session-inputs-audit | Which readers need which variable (`lane-permission-hook.sh`) | not material | not material — belongs to the later step with a second provider |
| F-22 | session-inputs-audit | The two starts add different flags (`run.sh:1368`) | not material | not material — belongs to the adapter ticket #1891 |
| F-23 | session-inputs-audit | The result file holds no list of tools or servers | not material | not material — belongs to the later step with a second provider |
| F-24 | session-inputs-audit | For GitHub the list of tools is fixed, for Jira it is not | not material | not material — belongs to the later step with a second provider |
| F-25 | premortem | A KILL of the group would no longer reach a session with its own group (`plain-review.sh`, `run`) | already-had | already had — D-3 |
| F-26 | premortem | An event stream in the result file would break two readers (`verdict-join.sh:157`) | not material | not material — belongs to the later step with a second provider |
| F-27 | premortem | A new ending word would vanish in the join (`verdict-join.sh:195`) | not material | not material — belongs to the adapter ticket #1891 |
| F-28 | premortem | An allowlist can drop a variable that a Jira server needs (`plain-review.sh:195`) | not material | not material — belongs to the later step with a second provider |
| F-29 | premortem | An allowlist can drop the settings of the replay shim (`claude-shim.sh`) | not material | not material — belongs to the later step with a second provider |
| F-30 | premortem | Typed endings would rest on guesses, because no failed sample exists | not material | not material — belongs to the adapter ticket #1891 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Flags that cannot be built | No start, status setup (the operator) |
    | D-2 | How a stop reaches the session | The present traps on every path |
    | D-3 | A process group for the session | None, unless a reason is found |
    | D-4 | The end of the session | A longer wait than 2 seconds |
    | D-5 | Where the raw reason goes | The session of the reviewer, never a comment |
    | D-6 | The same reason in a run | Only with the same helper and a few lines |
    | D-7 | The check of the agent files | A failed find ends the loop |

</details>
