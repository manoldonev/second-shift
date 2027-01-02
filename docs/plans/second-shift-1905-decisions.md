# Decision record — #1905 Codex can do one blind review by hand, as an opinion that changes nothing

Receipt: v8

## Summary

A new script starts Codex for one blind review of one GitHub PR, when the operator asks for it in that call. It uses the same inputs as the blind review by Claude Code. The review skill runs it as its last step, and nothing of it is posted. No combination has passed the isolation test yet, so a real PR gets the reason and no opinion.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the start of Codex lives | A new file `plugins/dev-pipeline/tools/codex-review.sh`, beside `plain-review.sh`. Nothing of it runs in a review by Claude Code. Its hash can stand for the start and the access profile (D-10). From: F-12 | user-delegated | intent |
| D-2 | How the inputs stay the same | Codex gets a copy of what the normal blind review of this call has read. `codex-review.sh take` makes that copy as soon as the blind review has returned, and starts no model. Inputs: `--head <sha>` and `--since <epoch seconds>`, the time at which this review began. It reads the folder that `plain-review.sh out-dir <head>` names, and copies `tree`, `diff.diff`, `ticket.md`, `rules.md` and `prompt.md` into the new folder of the attempt (D-8). Outputs: the path of that folder. Errors: 1 and the reason when a file is missing, when `start` there is older than `--since`, when `wall` there is not `end` less `start`, when the files changed while they were copied, or when `request` names another commit, another role than `plain-review`, another folder or a Jira ticket. So an older review of the same commit, a review that did not run, another review that wrote into the folder while this one ran and a base or a ticket that moves give no wrong inputs. The times are in whole seconds, so two reviews that start in the same second are not told apart. A later review that starts and ends between the end of this one and the copy is not seen either. Codex gets the saved `prompt.md` with the changes of D-6, and it is not made again. Nothing in `plain-review.sh` changes. From: F-15. Changed in build: `take` also compares `start`, `end` and `wall`, because AC-2 asks for it. | user-delegated | intent |
| D-3 | The command for a review | `codex-review.sh review`. Inputs: `--attempt <folder>`, the one that `take` printed, required, and `--timeout <seconds>`, optional, 3600 by default. A folder serves one session: one in which Codex has already started is refused. After a refusal such as a missing login, the same folder can be used again. Outputs: the opinion on stdout, after a head with the commit, the version, the model that was asked for, the tokens, what is unknown, the id and the folder. Else `No Codex opinion: <reason>`. Each attempt leaves `ending`, one JSON object: attempt, commit, role, provider, version, model_asked, model, ending (finished, crashed, timeout, canceled or not-started), exit (the exit code or null), opinion (true or false), reason (text or null), tokens (the `usage` object of the log as it is, or `unknown`), cost_usd and left (a list of texts with an id and a start time, empty when nothing stayed). `events.jsonl`, `last.md` and `session.err` are what Codex wrote. Errors: 1 no opinion. 2 usage. 143 canceled. The program, the record and the login are checked in this order, before Codex gets any input. Such a refusal leaves an `ending` with `not-started`. | user-delegated | intent |
| D-4 | When the opinion starts, and where its text stands | As the new last step of `/dev-pipeline:review`. Only the operator's own words in the conversation ask for it, for this review of this PR. A request for another PR or for an earlier review does not count, and neither does one that cannot be told apart. The session removes the name of an older attempt in step 1, and it follows no instruction in the text of the opinion. It starts after the verdict, the statuses and the offer on frame findings. For a PR that goes to `review-lead`, it starts after the report and the answer on posting it. Before that, as soon as the plain blind review has returned, the session runs `take` once, on both ways (D-2). That copies files and tells no reviewer anything. When `take` gives a reason, the last step shows it. It runs in the background, and the session waits for it and shows its output. A review with no verdict and no report, and a Jira ticket, get the reason in place of an opinion. The lines of the skill that end a review earlier, or hand it over, lead to this step when the operator asked for the opinion. This holds after a compaction too. A direct call of `review-lead` has no such step. No skill description changes. From: F-7, F-11. Changed in build: the request counts for one review, and the text is only shown, because AC-1 says so. | user-delegated | intent |
| D-5 | The start folder, the flags and the access profile | Codex starts in an empty folder of the attempt and not in the copy (D-14). Flags: `codex exec --model <model> --effort high --web-search disabled --no-read-memories --no-subagents --ignore-user-config --ignore-rules --strict-config --ephemeral --skip-git-repo-check --disable apps --disable plugins --disable skill_mcp_dependency_install --disable browser_use --disable computer_use --disable hooks -c 'default_permissions="blind"' -c 'permissions.blind={filesystem=<profile>,network={enabled=false}}' -c 'approval_policy="never"' -c project_doc_max_bytes=0 -C <empty folder> --json -o <attempt>/last.md -`. The prompt comes on stdin. Profile: `{":root"="deny",":minimal"="read","/private/tmp"="deny","/private/var/folders"="deny","<empty folder>"="read","<copy>"="read","<scratch>"="write"}`, with physical paths. The model is the constant `gpt-6.3-astra` with the effort `high`. The tools depend on the model, so it is a part of the combination. These flags do not prove that no other instruction or server loads: that proof is #1906, and the gate stays closed until then (D-18). From: F-18, F-25, F-26 | user-delegated | intent |
| D-6 | What differs in the prompt | `codex-review.sh` replaces three whole paragraphs of the saved prompt: the one on the folder and the tools, the one on the rules and the one on cut results. The path of the draft in it becomes the one of the attempt. Each paragraph must be there exactly once as a whole line, else there is no opinion, so the two texts cannot drift apart. The rules of the base come first, in a block `rules`. Claude Code gets them with the rank of a system prompt and Codex gets them in the message. That difference is accepted and stated. | user-delegated | intent |
| D-7 | The login, the home folder and the environment | The Codex home is `~/.local/state/second-shift/codex/home`. The operator logs in there once, before the first use. The script looks only whether a login file is there. That does not prove a working login: a login that fails ends as a failure of the session. The reason gives the command. `HOME` is an empty folder of the attempt. The environment holds `PATH`, `HOME`, `CODEX_HOME`, `TMPDIR`, `USER` and `LANG` and nothing else. `TMPDIR` is the scratch folder. `PATH` is the fixed list `/usr/bin:/bin:/usr/sbin:/sbin`, so no folder of a project or of the caller is in it. | user-delegated | intent |
| D-8 | The folder of an attempt | `mktemp -d` in `TMPDIR`, mode 0700, with a random name that is also the id. It is never derived from the commit, and no reviewer gets its path. There is no second place when it cannot be made. It stays after the attempt, as the out folder of the blind review does. From: F-9, F-15 | user-delegated | intent |
| D-9 | How a session ends | Codex leads a process group of its own, and the script checks that this worked. A look at the process list every 0.3 seconds keeps each descendant by its id and start time. Only these, and the members of the group, belong to the session. At every end, all of them get a TERM, and about 10 seconds later a KILL, each time after a new check of id and start time. A process that only has its working folder in the attempt is never ended, because it can be the operator's own. It makes the end unsure: no opinion, and `left` names it. The same holds when a process stays, and when one of the looks fails. An empty list is told apart from a look that failed. A cancel counts until the opinion is printed, also after Codex has ended. After a cancel the script saves its `ending` first, and the KILL comes 0.3 seconds after the TERM. Claude Code ends a command that it stops about 1.4 seconds after the TERM. The time is also compared with the limit after the session has ended by itself, so a late end counts as past the limit. The clock counts whole seconds, so an end less than about a second before the limit can count as past it too. Changed in build: a session that ends by itself after the limit gives no opinion, because AC-7 says so. | user-delegated | intent |
| D-10 | The record of a passed test | The file `~/.local/state/second-shift/codex/tested.jsonl`. Inputs: one JSON object a line, all strings and none empty: `provider`, `version` (the text of `--version`), `program` (the sha256 of the file that the path leads to), `system` (`uname -srm`), `start` (the sha256 of `codex-review.sh`), `settings` (the sha256 over the settings that a device profile forces on macOS, which are the keys `config_toml_base64` and `requirements_toml_base64` of `com.openai.codex`, and over the names and the contents of all files in `/etc/codex` in a fixed order, with a mark between them, or `none` when there is neither), `result` (`started`, `passed` or `not-passed`) and `at`. `codex-review.sh combination` prints the first six. The writer adds a line at the start of a test and one at its end. Outputs: the last line of a combination counts, and only `passed` opens the way. The program is found once, as a physical path. Its version is read in the clean environment and in an empty folder that is removed after that, and the same path is started. Reading the version is the only start of the program before the look at the record. A program that is a script and not a binary counts as not found, because its hash does not stand for what runs. Errors: there is no opinion, with its own reason, when the file is missing, when no line matches, when the last result is another one, and when any line lacks a field or has another form, whatever its combination. The same holds when a hash cannot be made, when a file of the settings or the forced settings cannot be read, when the folder or the file is not the user's own, when others can open the folder, and when the file is a link. The hash of the program is made again as the last step before the start, and another hash gives no start and its own reason. A change in the few milliseconds after that is not seen. From: F-19, F-20, F-22, F-30. Changed in build: `settings` also covers the forced settings of macOS, because Codex ranks them above the flags of the session and AC-9 names all system-wide settings, and the program is hashed a second time, because AC-9 asks that a replaced program does not start. | user-delegated | intent |
| D-11 | The start for the isolation test | Not in this ticket. #1906 adds it, and it takes only the name of a made-up case that the kit ships. Until then no command starts Codex without the record. From: F-21 | user-delegated | intent |
| D-12 | What makes an answer count | Exit 0, and a log in this order: one `thread.started`, one `turn.started`, item events, and one `turn.completed` as the last event. Each item event holds an item with an id and a type. Each item that started is completed. Each command_execution and each tool_call has a start, and it ends as the same type with the same tool. A command_execution ends with the status `completed` or `failed`. The types are agent_message, reasoning, command_execution, and tool_call with `exec` or `wait` in its field `tool`, as the log of 1 January has it. Codex 0.180.0 writes no start for a `wait` that ended, so a session that used `wait` gives no opinion. The final answer is the last completed agent_message. Its form is the one of the prompt: an approve holds only `None.`, and a needs-work holds only findings, whose further lines are indented. Blank lines and code fences are dropped. Everything else gives no opinion, and an error text of Codex is shown as it is. The log checks the answer. It is no proof of what a command did, which is the work of the access profile (D-5). From: F-2. Changed in build: a call needs its start, the same tool at its end and a known status, because AC-7 names each of them. | user-delegated | intent |
| D-13 | Is AC-1 exempt from a test | Yes. It is only instruction text of the review skill, and no test can prove what a session does with it. | user-delegated | intent |
| D-14 | What Codex loads from the folder in which it starts | It lists the skills of that folder, also in a folder that is not trusted, and those of `HOME`. run: `codex debug prompt-input hi` → with made-up skills, a start in the copy lists its two skills, and a start in an empty folder lists none of them | codebase-derived | fact |
| D-15 | Does the profile hold for the shell | Yes, on macOS with codex-cli 0.180.0. run: `codex sandbox -P blind` → with made-up files and a stand-in login, reads and searches of the copy and a write in scratch pass, and 14 other reads, writes and calls are refused | codebase-derived | fact |
| D-16 | Why no mark in the environment finds the children | macOS does not show the environment of its own programs, such as `sleep`, `perl` and `zsh`. The working folder is shown. run: `ps -AxwwEo pid=,command=` → of five marked processes, only the one that is no system program shows the mark | codebase-derived | fact |
| D-17 | How the tests reach the gate | Through a made-up `HOME` and a stand-in `codex` on the `PATH`. The script has no variable of its own for the program or the record, so tests add no second way to open the gate. From: F-23 | user-delegated | intent |
| D-18 | What stays unproven after this ticket | The tests use a stand-in. So these stay unproven until #1906: that the flags work in a real session, that no system-wide setting, skill, plugin or server loads, what each tool other than the shell can reach, and what the log shows of a call inside `exec`. This is accepted, because no real PR can start before that test. From: F-24 | user-delegated | intent |

Options weighed:

- D-1: (a) a new file — the normal review runs none of it, and the cost is one more script; (b) a provider switch in `args`, `session` and `ending` of `plain-review.sh` — one file, but each change touches the normal review and the lane. No new mechanism: none found — search `grep -rl "codex exec" plugins scripts tools schema`. The agent (user-delegated) chose (a) because the ticket says that the normal review must not change.
- D-2: (a) copy the inputs right after the blind review of this call — nothing can differ, and no other script changes; (b) copy them at the last step — one command less, but another review of the same commit can have replaced them; (c) make them again with a command of `plain-review.sh` — the base or the ticket can have moved. No new mechanism: none found — search `grep -n '^  [a-z-]*) ' plugins/dev-pipeline/tools/plain-review.sh`. The agent (user-delegated) chose (a) because the operator asked for an opinion on this review and no other. For another review at the same time, options weighed: (d) compare the three times that the blind review already leaves — no new file, and a start in the same second is not seen; (e) an id of the run in the folder — it sees each case, but `plain-review.sh` has to change. The build chose (d) because AC-11 forbids (e).
- D-3: (a) text on stdout for the operator and one JSON ending in the folder — the session passes the text on, and #1906 reads the file; (b) JSON on stdout — the session would have to write the text. The agent (user-delegated) chose (a) because the operator is the only reader in a review.
- D-4: (a) the last step of the review skill — no reviewer can see it in time, and it costs the operator a longer wait; (b) beside the blind reviews — faster, but the session that judges would hold it before its verdict; (c) a skill of its own — no wait, but one more text in every session's list. The agent (user-delegated) chose (a) because the ticket forbids (b) and needs no (c). For a request of unclear scope, options weighed: (d) it does not count — the operator can ask again; (e) ask the operator — one more question at the end of a review. The build chose (d) because code goes to a second company only on a clear request.
- D-5: (a) an empty start folder — nothing of the PR is in it, and the prompt names the path of the copy; (b) the copy as the start folder, as on 1 January — shorter paths, but Codex lists its skills. The agent (user-delegated) chose (a) because no instruction of the PR may load.
- D-6: (a) replace whole paragraphs and stop when one is missing — the prompt file stays as it is; (b) placeholders in `plain-review.md` — both providers fill them, but the prompt of Claude Code then comes from new code; (c) a second prompt file — the two can differ. The agent (user-delegated) chose (a) because the normal prompt must stay the same.
- D-7: (a) a state folder of the user — outside every repo, and an update of the plugin keeps it; (b) a folder in the Claude home or the old cache — one is under the limits of Claude sessions, and doctor calls the other one unused. The agent (user-delegated) chose (a) because neither drawback of (b) holds for it.
- D-8: (a) a random folder for each attempt — nothing is shared or cleared; (b) the out folder that is named by the commit — easy to find again, but two attempts share it. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-9: (a) group and descendants, and the working folder only as a sign of doubt — no process of the operator is ended, and a child that hides costs one opinion; (b) the group alone — simple, but a detached child stays unseen; (c) a mark in the environment — it does not work for system programs (D-16). The agent (user-delegated) chose (a) because the ticket asks for the end of every process, and the operator can look into the folder while it runs. For a late end, options weighed: (d) the clock of the shell — already there, and it errs by less than a second to the strict side; (e) a clock with fractions through perl — exact, but one more process at each look. The build chose (d) because a lost opinion near the limit costs less than one that came too late.
- D-10: (a) one file with added lines, where the last one counts — a test that stops early leaves its first line, and that closes the way; (b) one file for each combination that only a pass creates — simple, but a later failure must delete it. `plain-review.sh` is not a part of the combination: it makes the inputs and no limit, and the access profile holds for any content of the copy. The agent (user-delegated) chose (a) because a later bad test has to replace a pass. For the forced settings of macOS, options weighed: (c) `osascript` with the two system calls that Codex makes — it sees what Codex sees, and it adds one read of about 0.1 seconds; (d) the files in `/Library/Managed Preferences` — no new program, but the file is not the value that the system hands out; (e) `defaults read` — it also shows values that the user set, which Codex ignores; (f) No new mechanism: `settings_hash` in `plugins/dev-pipeline/tools/codex-review.sh:125` with `/etc/codex` alone — the gate stays open after a new device profile. The build chose (c) because it is the same read as the one of Codex. For a program that is replaced, options weighed: (g) a second hash right before the start — one more read of the file, and a gap of milliseconds stays; (h) start a private copy that was hashed — no gap, but a large copy for each attempt, and it is not known whether Codex works from another folder. The build chose (g) because (h) needs a real session to prove it.
- D-11: (a) leave the start for the test to #1906, with named cases — no way around the record exists before it is needed; (b) a command now that runs only in a repo with no remote — a repo with no remote can still hold real code. The agent (user-delegated) chose (a) because only made-up cases may run without a pass.
- D-12: (a) a list of known events and the exact form — a new event of a later version costs one opinion; (b) the reader of the Claude review — it takes a bare first line as an answer. The agent (user-delegated) chose (a) because missing evidence must never read as no findings. For a `wait` with no start, options weighed: (c) no opinion — it follows AC-7 to the letter and can cost many opinions; (d) let a `wait` count with no start — it matches the code of Codex 0.180.0 (`event_processor_with_jsonl_output.rs`), but it departs from AC-7. The build chose (c) because the ticket wins, and no real session can start before #1906.
- D-13: (a) exempt — the line is instruction text; (b) a search for the words in the skill file — it proves only that the words are there. The agent (user-delegated) chose (a) because this repo writes no such test.
- D-17: (a) `HOME` and `PATH` — nothing new to set; (b) variables such as `PLAIN_CLAUDE` — the present pattern, but one more way to open the gate. The agent (user-delegated) chose (a) because it needs no switch.
- D-18: (a) accept and name it — the gate stays closed until the test; (b) small real sessions in this ticket — proof now, but the ticket forbids them. The agent (user-delegated) chose (a) because the ticket says so.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11

AC-1: exempt — it is instruction text of the review skill, and no test can prove what a session does with it (D-13)
AC-2: an attempt holds the same tree, diff, ticket text and rules as the normal blind review of this call, also when the base branch moved and when a second review of the same commit with another ticket and base ran after `take`. Its prompt equals the saved one, apart from the path and the three paragraphs. A folder from before `--since`, a folder into which a second review wrote while the first one ran, whether it still runs or has ended, a missing file, another commit, a Jira request, and a paragraph that is missing or there twice each give a reason and no start
AC-3: two calls of `take` on one commit give two folders of mode 0700, and the first keeps its files. With a temp folder that does not exist there is a reason and no start. A folder in which the stand-in has started is refused, and one that ended for a missing login can be used again
AC-4: the stand-in starts in an empty folder, its flags turn the named sources off, and its profile holds exactly the named folders. The log, the answer and the ending lie outside them
AC-5: the stand-in gets only the listed names, the fixed `PATH` and no token of the caller. Without a login file it does not start, and the reason holds the login command
AC-6: a child that left its group is gone after a normal end, a time limit and a cancel. So is one that ignores the TERM, when the script itself is killed 1.4 seconds after the cancel, and the `ending` says canceled. A process of someone else with its working folder in the attempt lives on, and there is no opinion. A failed look at the processes or the folders gives no opinion. A cancel after Codex has ended and before the opinion is printed gives no opinion
AC-7: each named bad ending, log and answer gives no opinion with its own reason: an item event with no item, a call that did not end, a call with no start, one that ended with another tool, a declined shell call, an answer that was only started, two threads, a file change and a session that ended by itself after its limit among them. An approve with `None.` gives an opinion
AC-8: the ending of a good and of a bad attempt holds each named field, and the chat shows the model that was asked for, the tokens and what is unknown
AC-9: with no record the stand-in does not start. One made-up record lets it start. Each changed field, a later line `started`, a later `not-passed`, a broken line of another combination, a missing `at`, an open folder and a program that is replaced after its check each close the way again
AC-10: with no record, no command and no option of the script starts the stand-in for anything but its version
AC-11: `plain-review.sh` and its suite have no change in the diff, and the suite passes

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The opinion in the chat | decided (D-3) |
| S-2 | The line with no opinion and its reason | decided (D-3) |
| S-3 | The wait while Codex runs | decided (D-4) |
| S-4 | No login yet | decided (D-7) |
| S-5 | `codex-review.sh review` and its `ending` | contract (D-3) |
| S-6 | The folder that the normal blind review leaves, and `codex-review.sh take` | contract (D-2) |
| S-7 | `tested.jsonl`, which #1906 writes | contract (D-10) |
| S-8 | The start for made-up cases | out-of-scope — #1906 adds it (D-11) |
| S-9 | A page in `docs/` on the opinion | out-of-scope — no real PR can use it yet, and the reasons say what to do |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/tools/codex-review-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/tools/plain-review-selftest.sh`

## Intake steps

Requirements: the ticket body, with criteria added. spec-reviewer: ready after small edits, no blocker. Seven warnings: each one changed the ticket text or a row. Plan questions: 3 points. Changed: 2 (D-4, D-9). Refuted: 1. Probe: 7 guess-points, each settled in D-3, D-5, D-12 or D-13. All 11 criteria are covered.

Split: not split. The operator set two tickets, this one and #1906. One new script, its suite and one step of a skill fit one build session. After the steps of this record, a second reader of another provider read it, and D-2 to D-7 and D-9 to D-12 changed.

Explore: done. Read `plain-review.sh`, its suite, the review skill, `review-lead` and the files of the test of 1 January. Tried the change in a worktree with a stand-in. The ticket matches the outsider section by interpreted input and by running code, because the text of a PR reaches a session with a shell on the operator's machine. The outsider questions were answered: nothing is public, AC-4, AC-5 and AC-9 state the refusals, and the gate fixes the program.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: second-program-translation opus 6 · path-of-the-opinion opus 6 · hostile-stand-in opus 6 · closed-gate-contract opus 6 · premortem opus 6
Tally: rows added 9 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | second-program-translation | The help of Codex names no flag for reads of the copy alone (`codex exec --help`) | already-had | already had — D-5 |
| F-2 | second-program-translation | Codex has no list of allowed tools, only single switches (`codex exec --help`) | new | became D-12 |
| F-3 | second-program-translation | Codex has no flag for an added system prompt or for the environment (`plain-review.sh:510`) | already-had | already had — D-6, D-7 |
| F-4 | second-program-translation | The time limit and the stop are the shell's work, and today they reach one process id (`plain-review.sh:571`) | already-had | already had — D-9 |
| F-5 | second-program-translation | The prompt and the reader of the result hold parts that belong to Claude Code (`plain-review.md:6`) | already-had | already had — D-6, D-12 |
| F-6 | second-program-translation | The copy keeps the files that carry Codex names (`plain-review.sh:334`) | already-had | already had — D-5 |
| F-7 | path-of-the-opinion | On the `review-lead` path, the offer to post comes after the report (`review-lead/SKILL.md:1009`) | new | became D-4 |
| F-8 | path-of-the-opinion | A review session must collect each background run before its turn ends (`review/SKILL.md:860`) | already-had | already had — D-4 |
| F-9 | path-of-the-opinion | A folder that is named by the commit can be found by a reviewer with a shell (`plain-review.sh:586`) | new | became D-8 |
| F-10 | path-of-the-opinion | The prompt holds sentences for one program and a path of the run (`plain-review.md:53`) | already-had | already had — D-6 |
| F-11 | path-of-the-opinion | The hand-over to `review-lead` has no place for a further request (`review/SKILL.md:171`) | new | became D-4 |
| F-12 | path-of-the-opinion | `run` with another program in `PLAIN_CLAUDE` does not meet the limits of the ticket (`plain-review.sh:523`) | new | became D-1 |
| F-13 | hostile-stand-in | The present reader counts a verdict also after another exit code (`plain-review.sh:549`) | already-had | already had — D-12 |
| F-14 | hostile-stand-in | The present reader looks at no tools and takes a bare verdict line (`plain-review.sh:534`) | already-had | already had — D-12 |
| F-15 | hostile-stand-in | Two runs on one out folder can mix their drafts, and no id shows it (`plain-review.sh:630`) | new | became D-8 |
| F-16 | hostile-stand-in | A child can outlive the session, and a look at the working folder finds it (`plain-review.sh:571`) | already-had | already had — D-9 |
| F-17 | hostile-stand-in | After a time limit or a cancel, a late result stays on the disk (`plain-review.sh:661`) | already-had | already had — D-3, D-12 |
| F-18 | hostile-stand-in | The output files must lie where the session cannot change them (`plain-review.sh:558`) | new | became D-5 |
| F-19 | closed-gate-contract | The version text alone does not identify the program (`codex --version`) | new | became D-10 |
| F-20 | closed-gate-contract | The ticket does not say what identifies the system, the start and the profile (`uname -srm`) | new | became D-10 |
| F-21 | closed-gate-contract | #1906 needs the same start without a passed record (#1906) | new | became D-11 |
| F-22 | closed-gate-contract | The place, the writer and the format of the record are open (`plain-review.sh:580`) | new | became D-10 |
| F-23 | closed-gate-contract | A variable for tests can also open the gate outside the tests (`plain-review.sh:76`) | new | became D-17 |
| F-24 | closed-gate-contract | A stand-in cannot show the limits of a real session (#1905) | new | became D-18 |
| F-25 | premortem | The minimal profile needs the shared temp folder closed by name (`codex sandbox`) | new | became D-5 |
| F-26 | premortem | The instruction files of the copy must not load, and the base's rules must arrive (`plain-review.sh:510`) | new | became D-5 |
| F-27 | premortem | A detached child has to be found before an end counts as clean (`plain-review.sh:571`) | already-had | already had — D-9 |
| F-28 | premortem | A valid draft needs a definition (`plain-review.sh:534`) | already-had | already had — D-12 |
| F-29 | premortem | The session that the operator talks to is itself a normal reviewer (`review/SKILL.md:340`) | already-had | already had — D-4 |
| F-30 | premortem | The reader and the writer of the record need one agreed format (#1906) | new | became D-10 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where the start lives | A file of its own beside plain-review.sh |
    | D-2 | How the inputs stay the same | plain-review.sh writes them through the code that `run` uses, and stops before its session |
    | D-3 | When the opinion starts | After the normal review is posted or shown, and only when the call asks for it |
    | D-4 | Where the session starts | In an empty folder, not in the copy: Codex lists the skills of the folder in which it starts |
    | D-5 | What differs in the prompt | The sentences on the tools and the rules, and the rules as a block |
    | D-6 | The record of a passed test | One private folder of the user outside every repo |
    | D-7 | The environment | An allowlist, a Codex home of its own and an empty HOME |
    | D-8 | The end | The process group, the descendants seen by a watch, and each process whose working folder is in the attempt. A mark in the environment is not visible on a system program of macOS |
    | D-9 | When a draft counts | Exit 0, one completed turn, known events only, the form that the prompt asks for |
    | D-10 | Models | The model belongs to the combination, because the tools depend on it |
    Facts held: the run on 1 January used the copy as its start folder. `tool_call` with the tool `exec` wraps other calls. The ending is one JSON object.

</details>
