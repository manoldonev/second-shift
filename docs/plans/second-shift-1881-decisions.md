# Decision record — #1881 Blind reviews get only the built-in tools that they need

Receipt: v8

## Summary

Each blind session starts with a list of the built-in tools that it gets: `Read`, `Grep` and `Glob`. Under Jira the list also has `ToolSearch`. The build and the lead review get no such list. They lose nine built-in tools that no run needs.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which built-in tools a blind session gets | `args()` in `plain-review.sh` prints `--tools Read,Grep,Glob`. Under Jira it prints `--tools Read,Grep,Glob,ToolSearch`. `--allowedTools` stays `Read,Grep,Glob`, and both flags take these three names from one value. The deny list, the read hook and the MCP flags stay. From: F-1, F-3, F-7, F-27 | user-delegated | intent |
| D-2 | Why Jira needs `ToolSearch` | `--tools` does not limit MCP tools. Without `ToolSearch` every MCP tool schema loads at the start, which costs about three times the tokens with many tools. With it, a session under the Jira flags found and called `getJiraIssue` with no denial. run: `claude -p <jira args> --tools Read,Grep,Glob,ToolSearch` → tools Glob, Grep, Read, ToolSearch and 2 MCP tools, ticket read, 0 denials. From: F-2, F-30 | codebase-derived | fact |
| D-3 | Where the blind list is set | In `args()` alone. A run and a review by hand both take their flags from it. run: `grep -nE 'plain-review.sh" args\|< <\(args' plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/tools/plain-review.sh` → run.sh:1338 and plain-review.sh:531. From: F-13 | codebase-derived | fact |
| D-4 | What the build and the lead review get | No `--tools` list. `DISALLOWED` in `run.sh` gets nine more names: `CronCreate`, `CronDelete`, `CronList`, `ListAgents`, `PushNotification`, `RemoteTrigger`, `SavePlugin`, `ScheduleWakeup` and `SendMessage`. The names follow `ExitWorktree`, so the value still starts with `AskUserQuestion`, where the replay kit reads it. In a run the nine names also reach the deny list of the blind sessions, which changes nothing there. A tool that Claude Code adds later still joins these two sessions. This is an accepted limit. From: F-6, F-11, F-20, F-21, F-25, F-26, F-28 | user-delegated | intent |
| D-5 | How much a run used the nine tools | Eight of them have no use in a run of today. `ScheduleWakeup` was called in 3 of 1138 reviews, all on Claude Code 2.1.296 to 2.1.300. `SendMessage` was called 8 times in 8 of 2181 sessions, 7 of them to ask a subagent that had finished a further question. A new subagent can take such a question. None of the 188 subagents of these sessions, 65 design reviewers among them, came back cut short. run: `python3 -I use.py <the session transcripts of this machine>` → 1043 builds, 1138 reviews, ScheduleWakeup 7, SendMessage 8, the other seven 0 | codebase-derived | fact |
| D-6 | A name that Claude Code no longer knows | The tests hold the exact names. No check runs at the start of a session. Claude Code 2.1.358 drops an unknown name in either list without a message, so a rename stays unseen. This is an accepted limit. From: F-4, F-29 | user-delegated | intent |
| D-7 | The `args` command of `plain-review.sh` | Inputs: as today, with the tracker as the sixth argument. Outputs: the session's flags as today, one on each line, plus `--tools` and its value on two lines. Errors: as today, exit 1 when the settings cannot be written. | user-delegated | intent |

Options weighed:

- D-1: (a) three names, and `ToolSearch` under Jira — no tool joins by itself, and the Jira start stays small; (b) three names everywhere — one list, but a Jira session loads every MCP schema; (c) add the unneeded tools to the deny list — each new tool joins again. The agent (user-delegated) chose (a) because the ticket asks for a list that does not grow by itself, at no extra cost.
- D-4: (a) nine more names in the present deny list — no tool that a run uses is lost, apart from rare calls of `SendMessage`; (b) a `--tools` list — new tools do not join, but it also limits each subagent, and a name that is left out is lost without a message; (c) as (a), but keep `SendMessage` — 7 of 2181 sessions used it, and a new subagent can take the same question. The agent (user-delegated) chose (a) because repos use their own skills and agents in these sessions, and no list can name them all.
- D-6: (a) exact names in the tests — no cost, and a typo in a later change turns a test red; (b) read the start event of each session and report a missing name — a new output format for every blind session; (c) stop the run on a missing name — a new stop, which only the operator decides. The agent (user-delegated) chose (a) because no rename of these names was observed.
- D-7: (a) `args` prints the list with the other flags — only viable option, because both launch paths take the flags from there. The agent (user-delegated) chose (a) because neither caller changes.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: the value after `--tools` is exactly `Read,Grep,Glob` in the saved arguments of pass 1, of the plain review and of the outsider session of a run. The value after `--allowedTools` is still exactly `Read,Grep,Glob`. The case `(j1)` looks for that line anywhere, so it must read the value after each flag
AC-2: under Jira the value after `--tools` is exactly `Read,Grep,Glob,ToolSearch`, and the hook still allows `getJiraIssue`, in a run and with `--jira-key`
AC-3: `plain-review.sh run` with a ticket file gives the fake session `--tools Read,Grep,Glob`
AC-4: the value after `--disallowedTools` holds each of the nine names in the build and in the lead review of a run, and neither session gets `--tools`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The flags that `plain-review.sh args` prints | contract (D-7) |
| S-2 | The start flags of the build and the lead review | decided (D-4) |
| S-3 | The verdict of a blind review | out-of-scope — its form and its prompt do not change |

## Checks

- `bash plugins/dev-pipeline/tools/plain-review-selftest.sh`
- `bash plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh`

## Intake steps

Requirements: unattended. The ticket had no criteria, so this intake wrote AC-1 to AC-4 into it. spec-reviewer: 3 blockers, on the missing criteria, the Jira list and the lead review and build. All are settled, in the criteria, D-1 and D-4. Plan questions: 2 points. Changed: 1 (D-5, with the bullet of D-4). Refuted: 1 (D-6). implementability-probe: complete, 4 criteria covered, no guess-point.

Split: not triggered. Two lists of flags in one plugin.

Explore: done. Read `args()`, `deny()`, `spawn()`, the allow lists, the replay kit's use of them and the cases that read the flags. Ran small live sessions and counted the tool calls in the transcripts.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: cli-live-probe opus 6 · transcript-census opus 6 · launch-path-trace opus 6 · wide-session-needs opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | cli-live-probe | `--tools Read,Grep,Glob` leaves exactly three of 18 built-in tools, and the read hook still runs (`plain-review.sh:464`) | new | became D-1 |
| F-2 | cli-live-probe | `--tools` does not remove MCP tools | new | became D-2 |
| F-3 | cli-live-probe | Without `ToolSearch` all MCP schemas load at the start | new | became D-1 |
| F-4 | cli-live-probe | An unknown name in `--tools` is dropped without a message | new | became D-6 |
| F-5 | cli-live-probe | `--disallowedTools` wins over `--tools` | new | not a row — both flags stay and name different tools |
| F-6 | cli-live-probe | The list of a session also limits its subagents | new | became D-4 |
| F-7 | transcript-census | 49195 of 49273 calls in blind sessions were Read, Grep or Glob | new | became D-1 |
| F-8 | transcript-census | Each of the 78 other calls was followed by a verdict | not material | not material — no other tool is needed |
| F-9 | transcript-census | The set of offered tools changed once between versions | not material | not material — the ticket states it |
| F-10 | transcript-census | No blind session here read a ticket through MCP | not material | not material — D-2 has a live check |
| F-11 | transcript-census | The lead review and the build use 12 to 14 built-in tools | new | became D-4 |
| F-12 | transcript-census | Builds looked for a design tool that is no longer offered | not material | not material — another subject |
| F-13 | launch-path-trace | Every blind session gets its flags from `args()` (`plain-review.sh:455`) | new | became D-3 |
| F-14 | launch-path-trace | The list works with the real flags, with and without an MCP server | already-had | already had — D-1, the same as F-1 |
| F-15 | launch-path-trace | `plain-review.sh run` does not check the exit code of `args()` (`plain-review.sh:531`) | not material | not material — broken settings files do not make it fail |
| F-16 | launch-path-trace | The installed dev-pipeline decides the flags for `review-lead` too (`plain-review-tools.sh:14`) | not material | not material — no change is needed there |
| F-17 | launch-path-trace | The replay kit passes `--tools` on without a change (`claude-shim.sh:14`) | not material | not material — no change is needed there |
| F-18 | launch-path-trace | No present case reads the set of tools | new | not a row — Test intent of AC-1 |
| F-19 | wide-session-needs | The tools that a build uses, with the line that needs each | already-had | already had — D-4, the same as F-11 |
| F-20 | wide-session-needs | The lead review needs `Write`, which its allow list does not name (`run.sh:1234`) | new | became D-4 |
| F-21 | wide-session-needs | 13 tools have no prompt line and no call in 2087 sessions | new | became D-4, for the nine that no run needs |
| F-22 | wide-session-needs | Some of these tools work without an allow rule | not material | not material — D-4 removes them |
| F-23 | wide-session-needs | The agent that reads web pages needs `WebFetch` in the list | not material | not material — these sessions get no list |
| F-24 | wide-session-needs | `--tools` leaves the MCP tools of a subagent | not material | not material — MCP servers are out of scope |
| F-25 | premortem | A list from the allow rules takes `Write` from the lead review | new | became D-4 |
| F-26 | premortem | A list from the allow rules takes the repo's skills from the build | new | became D-4 |
| F-27 | premortem | Blind reviews under Jira cost more without `ToolSearch` | new | became D-1 |
| F-28 | premortem | A list without `Bash` takes it from the design reviewers | new | became D-4 |
| F-29 | premortem | A name that stops matching leaves fewer tools without a message | new | became D-6 |
| F-30 | premortem | The ticket read still works under the list | new | became D-2 |

### Snapshot

    The brief of this intake named the fan-out pool, so the session read both before its own exploration. This snapshot therefore holds only what the ticket states.

    Register:

    - Which built-in tools a blind session gets: Read, Grep and Glob, by `claude --tools`.
    - Whether the list fits a session that reads the ticket through an MCP server: open.
    - What the lead review and the build get: open. A list, or single tools left out.

</details>
