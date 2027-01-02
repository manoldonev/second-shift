# Decision record — #1891 One start, a neutral request and a typed ending for the blind review sessions

Receipt: v8

## Summary

The blind sessions of a run and of a review by hand go through three commands of `plain-review.sh`. `args` turns a neutral request into the flags, `session` becomes the session, and `ending` reads how it ended. The caller keeps the time limit, the stop and the meaning of a verdict. The operator can see one change: a failed session that reports a cost of 0 is named as unpriced.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the three commands live | Subcommands of `plain-review.sh`: `args`, `session` and `ending`. No new file. `deny` and `draft` stay as functions and go as commands. `reason` and the old form of `args` go. | user-delegated | intent |
| D-2 | The command `session` | `session <program> <request> <args-file>`. Inputs: the three, all required. The paths are absolute. Outputs: those of the program, because the call goes to the folder `tree`, opens the file `prompt` as its input and ends in `exec`. It prints nothing itself. It unsets `SECOND_SHIFT_CONFIG` and no other variable. A run still unsets its own variables before the call. Errors: 2 on another number of arguments. 1 when a file or the folder cannot be read or the flag file is empty, and then no session starts. `args` has checked the same things just before, so this code is the last guard and not the normal way to report them. Else the code of the program. From: F-1, F-2, F-27, F-40, F-45, F-48 | user-delegated | intent |
| D-3 | The command `args` and the request | `args <request>`. Inputs: a file with one JSON object. Strings: `commit`, `role`, `tree`, `scratch`, `prompt`, `rules` and `limit` in seconds. `args` uses the limit only for the time settings that it writes today. Optional strings: `attempt`, `name`, `model`. `hidden` is the list of folders that the session must not read. For a Jira ticket also `checkout`, `servers`, `base` and, when there is one, `init`. Outputs: all flags, one on each line, `--session-id`, `-n` and `--model` included. Errors: 2 on another number of arguments. 1, and no flags printed, when the flags cannot be built. This is the case when the file is not exactly one JSON object, when a required string is missing, empty or not a string, when a value holds a line break, when `limit` is not a whole number (0 is one, and by hand `--timeout 0` ends at once as `timeout`, as today), when `hidden` is not a list of strings with at least one entry, when only a part of `checkout`, `servers` and `base` is there, when `tree` is no folder or `prompt` cannot be read, and when a step that builds the flags fails after it printed something. The caller also takes an empty flag file as a failure. The request is an internal format of the two callers and no public schema. Only the translation into flags makes `attempt` a session id of Claude Code. `role` is the name of the prompt file without `.md`. In a run `attempt` is the present session id. By hand there is no `attempt` and no `name`. The caller saves the flags before the start, and a failure gives the status `setup`. From: F-9, F-18, F-23, F-28, F-47, F-51 | user-delegated | intent |
| D-4 | The command `ending` | `ending <request> <exit code or timeout> <result> <stderr> <draft>`. Inputs: the five, all required. A missing file counts as empty. Outputs: the verdict in `<draft>`, by the present rules, and one JSON object: `attempt`, `commit`, `role`, `ending`, `exit`, `reason`, `cost_usd`, `model`. `finished` needs exit 0, the subtype `success` and no true `is_error`, with or without a verdict. `timeout` is the word of the caller, also in `exit`, and then no verdict is read. All else is `crashed`. `reason` is the text after the colon in the line of the present `reason`, so a silent crash gives `it gave no error text`. The caller puts the words with the exit code before it. It is null at the time limit, and when the session finished with a verdict. `model` is what the session reports, with a comma between several. A cost or a model that is not there is `unknown`. Errors: 2 on another number of arguments, 1 without a verdict, 0 with one. The caller takes the output and the exit code first, and saves the file after that, so a file that cannot be written does not lose the verdict. When the JSON object cannot be built or saved, one line says `the ending could not be read` on stderr, and no partial or old file stays. The exit code still speaks of the verdict alone, so a valid verdict counts as today, and the session is unpriced. With no verdict, the line with the reason then holds this text. A stop writes no ending, as today. From: F-13, F-14, F-19, F-30, F-31, F-32, F-33, F-56, F-59 | user-delegated | intent |
| D-5 | A cost of 0 | In `ending`, a cost of 0 counts only when the session finished. Else it is `unknown`, and `add_cost` names the session as unpriced with its present words. `add_cost` reads `cost_usd`, or `total_cost_usd` for the build and the lead review. The docs say that a crash can report a cost of 0 that is not true. `verdict-join.sh` stays as it is, and its data line keeps the raw value. From: F-26, F-34 | user-delegated | intent |
| D-6 | What the caller keeps | The time limit, the stop, the cleanup, the retry and the meaning of a verdict. In a run, exit 124 of `bounded` is the time limit, as today. A valid verdict that is followed by a non-zero exit counts. That is present behavior and no rule of the new form, and the operator decides it apart. From: F-14, F-21, F-25 | user-delegated | intent |
| D-7 | The names of the denied tools | `deny` holds the short list that a review by hand uses today. The denials of the Atlassian writes stay. A run no longer passes its longer list to its blind sessions. Nothing changes for them, because `--tools` already leaves only Read, Grep and Glob, and ToolSearch under Jira. The build and the lead review keep the longer list. From: F-45, F-53 | user-delegated | intent |
| D-8 | What the other readers need | The raw result file, the `.args` file and the status words keep name and form. The new files of a run are `<kind>-<n>.request` and `<kind>-<n>.ending`, without `.json`, because the sweep counts `.json` files as sessions. By hand they are `request`, `args` and `ending` in the out folder, and `run` clears them first. `blind_start`, `blind_collect` and `blind_inputs` keep their names, and `run.sh` gets no new computed global. run: `python3 -B -c 'import replay; print(replay.lane_source("v21.7.0")[0][:8])'` → d82fcd54. run: `bash replay-arms-selftest.sh` on a draft → 54 ok. From: F-7, F-8, F-11, F-42, F-55 | codebase-derived | fact |
| D-9 | Commits and the proof of the first one | The first code commit holds only `session`, in the form `session <program> <args-file>`, and both places use it. `args` keeps its old form there, and the caller still gives the folder and the input. The case of `(p35)` that sends a signal before the process id is saved stays green at each commit. At the first one run the suites `plain-review`, `run-stop`, `run-pass1`, `run-outsider` and `run-joined`. The PR body gives the commit, the results, and the net lines with the tests apart. Later commits bring the request and the ending. | user-delegated | intent |
| D-10 | The wait in case `(p35)` | `at-start.sh` in `plain-review-selftest.sh` waits for the session without a limit. Give that wait a limit, so that a session that ends early fails the case and does not hang the suite. | user-delegated | intent |
| D-11 | Which request and flags start a session by hand | `run` of `plain-review.sh` writes both in the private temp folder that a Jira review already had for its MCP file, and `session` reads them there. Each ticket kind now gets this folder, and the stop and the end of `run` remove it. The out folder gets a copy of both before the start, for the people and tools that read them later. A stop at the time limit removes the folder before `ending` runs. So `run` keeps the text of the request and gives it to `ending`, which never reads the copy. A folder that cannot be made gives the status `setup`. Changed in build: the ticket now asks that a changed copy does not change the ending, another account can own the out folder, and the one unit is still the second writer of `request` and `args`, the copy. | user-delegated | intent |

Options weighed:

- D-1: (a) subcommands of the present file — review-toolkit finds them in each install that has the file; (b) a new script — a clearer border, but the check of review-toolkit does not notice when it is missing. The agent (user-delegated) chose (a) because both places call this file already.
- D-2: (a) `session` takes the folder and the input from the request — the caller needs no setting for them, and `BOUNDED_CWD` goes; (b) the caller sets both, as today — the request names a prompt that nothing reads. The agent (user-delegated) chose (a) because the request then says all that the session gets.
- D-3: (a) one JSON file and a step of its own before the start — the file shows later what the session got, and the `.args` file and the status `setup` stay; (b) named arguments for each command — no file, but the same values go three times; (c) the flags are built inside `session` — one step less, but a failure comes after the start and reads as "no verdict". The agent (user-delegated) chose (a) because #1894 asks that no session starts without its flags.
- D-4: (a) three kinds and the raw reason — each one has a proof today; (b) also quota, refused and turn limit — known from the docs alone, never saved from a real blind session; (c) also canceled — nobody reads it, because a stop ends the caller too. The agent (user-delegated) chose (a) because a wrong name is worse than `crashed` with the raw text.
- D-5: (a) unknown when the session did not finish — a refused sign-in that really cost 0 is unpriced too; (b) keep each 0 — a run can show a total that is too low, with no mark. The agent (user-delegated) chose (a) because the ticket says that an unknown cost is never 0.
- D-6: (a) the caller keeps them — no stop changes; (b) the command waits and stops — 21 or more lines net, and one more process that a stop must pass. The agent (user-delegated) chose (a) because the ticket says so.
- D-7: (a) the short list at both places — the saved flags of a run get shorter; (b) the long list at both places — the same names then stand in two files; (c) the caller passes the list — the request then holds tool names of Claude Code. The agent (user-delegated) chose (a) because the names have no effect beside `--tools`.
- D-9: (a) a commit of its own in the same PR — its proof needs a run at that commit; (b) a PR of its own — one more review for 4 lines net. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-10: (a) a limit on the wait — one changed line of a test; (b) leave it — a broken `session` can hang the suite. The agent (user-delegated) chose (a) because this change touches what the case tests.
- D-11: (a) the private folder for each ticket kind, with a copy in the out folder that nothing in `run` reads — one temp folder more in a review with no Jira key, and the saved copy can differ from what the session got when another account changes it; (b) refuse an out folder of another owner — a new stop, and a folder of the own account that is open to all still lets others in; (c) No new mechanism: the files stay in the out folder alone, as `plugins/dev-pipeline/tools/plain-review.sh:624` had it — another account can start commands as the reviewer. the build chose (a) because it closes the gap with the folder that is already there and refuses no review.

The form against the needs of a second provider. These lines bind nothing, and nothing is built for them:

- Case 1, two reviewers on one head: yes for the sessions that a run starts. Each has its own request, attempt, tree, scratch folder and files, and a retry has new files, so a late answer does not reach it. By hand, the default out folder depends on the head alone and is cleared at the start, as today. Two reviews of one head by hand at the same time need their own `--out` folders. Reviewers side by side need a folder for each attempt before they come.
- Case 2, a provider id after the start: yes. `attempt` is the id of the caller. A failure in `args` starts nothing. The log line of a run that names the transcript file would have to change.
- Case 3, another output format: partly. Only `ending` reads the verdict. `verdict-join.sh`, the sweep and the replay kit still read the raw file for cost and model.
- Case 4, a refused tool or a refused session: a tool refusal before a clean end is `finished`. All other failures are `crashed` with the raw text, never a guess at a quota.
- Case 5, a time limit or a non-zero exit: the time limit wins over late output. A verdict with a non-zero exit counts as today, and the ending now says `crashed` beside it.
- Case 6, no price and no model: yes. Both are `unknown`, and a run names the session as unpriced.
- Case 7, the check of the tool list: step 3 of #1882.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: the present cases `(st4)`, `(st6)`, `(p10)` and `(p35)` stay green. `(p35)` fails when a process stands between the caller and the session by hand. A blind session of a run and one by hand report their folder, their input, the model and no `SECOND_SHIFT_CONFIG`. In a run no variable of the watch or of the limits reaches it
AC-2: `args` with a request file alone prints the flags for GitHub and for Jira, with the present settings, hook and denied folders. A run gives its session the id that its log names and its present name. A review by hand gives neither
AC-3: flags that cannot be built give the status `setup` and start no session, by hand for both ticket kinds and in a run for the plain review. `args` exits 1 and prints nothing for a request that is missing, is not JSON, holds two objects, lacks a required string, has a wrong `limit`, has no `hidden` list, or has a part of the Jira values alone. A step that fails after it printed something, and an empty output with exit 0, give `setup` and no session at both places
AC-4: a finished session, a failed one and one at the time limit leave the kinds `finished`, `crashed` and `timeout` with the commit and the role. A session without cost and model leaves `unknown` for both. A run leaves the same object beside the result of a session
AC-5: a session that fails with a cost of 0 leaves `unknown`, and the closing comment of the run names it as unpriced. One that fails with a cost of 0.5 adds 0.5. One that finishes with a cost of 0 is not unpriced
AC-6: a valid verdict with exit 1 counts at both places, its status is `ok` and its ending is `crashed`. A session that finishes without a verdict has the status `no-verdict`, and the line with its reason is the present one. By hand, `--timeout 0` still ends as `timeout`. When the ending cannot be built, and when its file cannot be written, a valid verdict still counts, the session is unpriced, and the text on stderr says so

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `plain-review.sh session`, called by `run.sh` | contract (D-2) |
| S-2 | `plain-review.sh args` and the request file | contract (D-3) |
| S-3 | `plain-review.sh ending` and the saved ending | contract (D-4) |
| S-4 | The unpriced line in the closing comment of a run | decided (D-5) |
| S-5 | Status words, `why` and the line with the reason | decided (D-6, D-8) |
| S-6 | The files that the sweep, the join and the replay kit read | decided (D-8) |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID bash plugins/dev-pipeline/tools/plain-review-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID bash plugins/dev-pipeline/skills/run/run-stop-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID bash plugins/dev-pipeline/skills/run/run-joined-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID bash plugins/review-toolkit/evals/review-replay-eval/replay-arms-selftest.sh`

## Intake steps

Requirements: unattended. This intake rewrote the ticket text, which the orchestrating session had written, and added AC-1 to AC-6. spec-reviewer: 2 blockers, the line between `finished` and `crashed` and the meaning of `attempt`. Both are now in the ticket text. Plan questions: NONE. implementability-probe: complete, 6 criteria covered, 1 small guess-point on the text of `reason`, settled in D-4.

Split: not split. The three parts change the same lines of two scripts, and the operator asked for one ticket after #1894.

Explore: done. Read both start places, the readers of their files and the suites at 1400d729. A draft in a worktree adds 77 and removes 62 lines of code. Its tests add 24 and remove 9. The first commit alone adds 16 and removes 12. With stand-in sessions, the names of the variables were the same before and after at both places, and by hand also the folder and the input. The flags differed only in order and in the names of D-7.

Fan-out: ran — 59 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: two runs, started by the orchestrating session, because this intake has no Workflow tool. The first read the text of item 1. The second read items 1 to 3 together with the part that became #1894. F-1 to F-29 are the first run. Both read the code before #1894 was merged
Lenses: stop-lab opus 6 · seam-readers opus 6 · endings-table opus 5 · smallest-contract opus 6 · premortem opus 6 · ending-forensics opus 6 · process-lifecycle opus 6 · reader-and-seam-census opus 6 · session-inputs-audit opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | stop-lab | An extra bash process between `plain-review.sh run` and the session breaks the stop by hand (`plain-review.sh` `session_stop`) | new | became D-2 |
| F-2 | stop-lab | Under `bounded`, an extra bash process changes no outcome in a run. Above `bounded` it does (`run.sh` `blind_start`) | new | became D-2 |
| F-3 | stop-lab | `plain-review.sh run` has a stop trap only with `--jira-key` (`mcp_file`) | not material | shipped with #1894: the trap is set for each ticket kind |
| F-4 | stop-lab | A run stops the process group with up to 10 s. By hand one process gets 2 s (`group_stop`, `session_stop`) | not material | shipped with #1894: up to 10 seconds by hand too |
| F-5 | stop-lab | Neither place stops a child that leads its own process group (`reap`) | not material | not material — the same at both places, and it stays |
| F-6 | stop-lab | A run stops one of three blind sessions alone, and all three in parallel on a signal (`blind_stop`) | already-had | already had — D-6 |
| F-7 | seam-readers | The replay kit cuts `blind_start`, `blind_collect` and `blind_inputs` out of `run.sh` by name, and copies no computed global (`replay.py` `RUN_NEEDS`) | new | became D-8 |
| F-8 | seam-readers | One more name in `RUN_NEEDS` makes the kit refuse each older commit (`replay.py` `lane_source`) | new | became D-8 |
| F-9 | seam-readers | The kit's shim records a session id only when the call by hand passes none (`claude-shim.sh`) | new | became D-3 |
| F-10 | seam-readers | `verdict-join.sh` reads the raw result file and a closed list of status words | already-had | already had — D-8 |
| F-11 | seam-readers | The audit sweep and the kit find sessions by file and session names (`sweep.mjs` `SPAWNED`) | new | became D-8 |
| F-12 | seam-readers | review-toolkit takes the newest dev-pipeline, and its check does not notice a new missing file (`plain-review-tools.sh`) | already-had | already had — D-1 |
| F-13 | endings-table | By hand, 16 stand-in results give three endings: ok, no-verdict and timeout (`plain-review.sh` `run`) | new | became D-4 |
| F-14 | endings-table | A run gives the same endings, except exit 124 and a missing findings section (`blind_collect`) | new | became D-4, D-6 |
| F-15 | endings-table | The retries sit in the callers and differ by kind (`outsider_draft`) | already-had | already had — D-6 |
| F-16 | endings-table | A stop by hand without Jira leaves the session alive, and a time limit leaves a child alive (`session_stop`) | not material | shipped with #1894 for the session. Its children stay as they are |
| F-17 | endings-table | The suites have no case for a non-zero exit with a valid verdict, and some other endings | new | not a row — checks in Test intent, AC-4 and AC-6 |
| F-18 | smallest-contract | The ticket's request list misses seven inputs of today (`plain_args`, `blind_start`, `run`) | new | became D-3 |
| F-19 | smallest-contract | No caller of today reads a canceled or a crashed ending (`blind_collect`, `run`) | new | became D-4 |
| F-20 | smallest-contract | The stop differs in what survives and in how long it takes (`session_stop`, `bounded`) | not material | not material — the caller keeps the stop |
| F-21 | smallest-contract | Each drafted command that waits and stops adds 21 or 31 lines net | new | became D-6 |
| F-22 | smallest-contract | `bounded`, `reap` and `group_stop` cannot leave `run.sh`, because the build and the lead review use them | already-had | already had — D-6 |
| F-23 | smallest-contract | Codex has no session id flag, no dollars and another way to limit reads (`codex exec --help`) | new | became D-3 |
| F-24 | premortem | A command that puts the session in its own group leaves it alive after a stop by hand (`plain-review.sh` `run`) | not material | shipped with #1894: the session stays in the group of the script |
| F-25 | premortem | A `crashed` for each non-zero exit throws valid verdicts away (`blind_collect`) | new | became D-6 |
| F-26 | premortem | A result that prices only finished sessions changes the cost of a run (`add_cost`) | new | became D-5 |
| F-27 | premortem | The two places start sessions with different environments, and no suite sees the one of a blind session (`WATCH_UNSET`) | new | became D-2 |
| F-28 | premortem | A session id in the result and unchanged flags by hand cannot both hold (`run`) | new | became D-3 |
| F-29 | premortem | The time limit with a live child differs, and no case by hand looks at the child (`session_stop`) | not material | shipped with #1894: by hand the session gets time for its own cleanup |
| F-30 | ending-forensics | Of the saved blind results none is a failed one, and no exit code is saved (`run.sh` `blind_collect`) | new | became D-4 |
| F-31 | ending-forensics | A quota ending was seen in two build sessions of September, with text output only (run states of 777 and 783) | new | became D-4 |
| F-32 | ending-forensics | Quota, refusal and turn limit in JSON output are known from the documentation alone | new | became D-4 |
| F-33 | ending-forensics | A time limit and a cancel leave the same empty output. Only the caller can tell them apart (`plain-review.sh` `run`) | new | became D-4 |
| F-34 | ending-forensics | Both places turn eight kinds of failure into `no-verdict`. A failed session with a cost of 0 counts as a real 0 (`add_cost`) | new | became D-5 |
| F-35 | ending-forensics | By hand a session starts without its flags. In a run a missing findings section leaves no status (`blind_collect`) | not material | the flags: shipped with #1894. The status stays as it is |
| F-36 | process-lifecycle | At the time limit by hand, the children outlive the session, and the wait is 2 seconds (`session_stop`) | not material | shipped with #1894 |
| F-37 | process-lifecycle | A stop by hand without a Jira key leaves the session running (`mcp_file`) | not material | shipped with #1894 |
| F-38 | process-lifecycle | After a clean exit neither place stops a child that still runs (`bounded`) | not material | not material — a new cleanup is the decision of the operator |
| F-39 | process-lifecycle | In a run a stop of one blind session leaves the other one running (`blind_stop`) | already-had | already had — D-6 |
| F-40 | process-lifecycle | A start that ends in `exec` keeps the process id, the folder and the streams. A line that it prints breaks the result | new | became D-2 |
| F-41 | process-lifecycle | A process group of its own by hand makes a stop worse (`plain-review.sh` `run`) | not material | shipped with #1894: no group of its own |
| F-42 | reader-and-seam-census | The replay kit needs the function names and drops a new computed global without an error (`replay.py` `run_functions`) | new | became D-8 |
| F-43 | reader-and-seam-census | `verdict-join.sh` knows nine status words and reads a result of exactly one JSON object | already-had | already had — D-8 |
| F-44 | reader-and-seam-census | The sweep counts each `(plain\|pass1\|outsider)-<n>*.json` in a run state as a session (`sweep.mjs`) | already-had | already had — D-8 |
| F-45 | reader-and-seam-census | The replay shim takes its settings from `REPLAY_*` and finds two flags by name (`claude-shim.sh`) | new | became D-2, D-7 |
| F-46 | reader-and-seam-census | review-toolkit compares no versions, and reads the files of `run` in its out folder (`plain-review-tools.sh`) | already-had | already had — D-1, D-8 |
| F-47 | reader-and-seam-census | A map of seven items and their places. `args` has no reader outside the two callers | new | became D-3 |
| F-48 | session-inputs-audit | The two places unset different variables (`WATCH_UNSET`) | new | became D-2 |
| F-49 | session-inputs-audit | On macOS the login of Claude Code needs the variable `USER` | not material | not material — the allowlist for the environment is step 3 of #1882 |
| F-50 | session-inputs-audit | Which variables the hook, the shim and git read (`lane-permission-hook.sh`) | not material | not material — the allowlist is step 3 of #1882 |
| F-51 | session-inputs-audit | The two places add different flags, and Jira opens the server set (`args`) | new | became D-3 |
| F-52 | session-inputs-audit | The result file holds neither the tools nor the servers of the session | not material | not material — the event log is step 3 of #1882 |
| F-53 | session-inputs-audit | `--tools` gives a GitHub session exactly Read, Grep and Glob. Jira has no fixed full list | new | became D-7 |
| F-54 | premortem | A stop that does not reach the session leaves it running (`session_stop`) | not material | shipped with #1894 |
| F-55 | premortem | An event stream in the result file loses cost and model at two readers (`replay.py` `result_in`) | new | became D-8 |
| F-56 | premortem | A new status word is lost in the posted comment (`verdict-join.sh`) | new | became D-4 |
| F-57 | premortem | An allowlist can drop a variable that an MCP server needs (`mcp_config`) | not material | not material — the allowlist is step 3 of #1882 |
| F-58 | premortem | An allowlist can drop the settings of the replay kit (`claude-shim.sh`) | not material | not material — the allowlist is step 3 of #1882 |
| F-59 | premortem | An ending that is built on a guess is wrong at its first real case (`draft`) | new | became D-4 |

### Snapshot

    Written after both pools were read, from the ticket, the brief and the code at 1400d729. So "already-had" means: the code or the brief alone showed it.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where the commands live | subcommands of plain-review.sh, no new file |
    | D-2 | What starts the session | one command that ends in exec |
    | D-3 | The form of the request | open: one JSON object, or named arguments |
    | D-4 | The kinds of ending | open: only what has a proof |
    | D-6 | Who waits, limits and stops | the caller |
    | D-8 | The raw result file and the status words | they stay |

    Facts held: run.sh and plain-review.sh share args, draft and reason. Only run.sh, plain-review.sh and their suites call these. The build and the lead review use bounded, reap and add_cost too.

</details>
