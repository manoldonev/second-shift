# Decision record — #1800 disk: ship a sweep for session scratch folders and the plugin's own cache, with the rule that prevents the copies

Receipt: v8

## Summary

The `second-shift` plugin gets its first hook. At each session start it deletes folders in Claude's scratch area that nothing changed for 7 days. The first run on a machine only shows a message and lists what would go. A registered git worktree with uncommitted work stays. A stale clone goes, also with work in it. A log names each result. `/second-shift:doctor` reports the disk that scratch folders, pipeline worktrees and the old cache hold, and counts nameless Docker volumes. Three shipped briefs tell agents not to copy a repo, and onboard offers the same rule for a repo's `CLAUDE.md`.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Default window, and whether it can be changed | 7 days, and it stays configurable. The operator says both in https://github.com/manoldonev/second-shift/issues/1800#issuecomment-8126560287 . The ticket body now says 7 too. Departs from the ticket's Proposal: it said "default 2", and the operator corrected it to 7. | ticket-sourced | intent |
| D-2 | When the cleanup runs, and how | A `SessionStart` hook in the `second-shift` plugin, with no matcher. So it runs at each start, resume, clear and compaction, also in headless sessions. The hook starts a child process with its output redirected, and returns at once. The hook always exits 0. No lock and no once-a-day limit are added. Two cleanups at the same time are safe, because a folder that is already gone is skipped without a log line. When `git` does not run, nothing is deleted. The script clears `GIT_DIR` and the other variables that point git at another repo. | user-delegated | intent |
| D-3 | The child outlives a short session | A child process of a normal hook lives on after a `claude -p` session ends. So the hook does not use `"async": true`, because Claude Code kills an async hook when a headless session ends. The probe's child sleeps for 25 seconds. run: `claude -p --plugin-dir <probe plugin> 'Reply ok'` → the session ended after 3.5 seconds, and the child wrote its file at second 25 | codebase-derived | fact |
| D-4 | How the scratch area is found | From the environment, by the documented rule. `$CLAUDE_CODE_TMPDIR` when it is set, else `/private/tmp` on macOS, else `$TMPDIR` or `/tmp`. Then `claude-<uid>` is added. The script takes only a real folder that the user owns, not a link. Anything else, and Windows, means that nothing is deleted. One shell function gives the path to the hook and to the doctor. | user-delegated | intent |
| D-5 | Why the hook input cannot give the path | The documented input field `scratchpad_dir` can be absent. The probe's hook saves its input. run: `claude -p --plugin-dir <probe plugin> 'Reply ok'` → the keys are session_id, transcript_path, cwd, hook_event_name and source | codebase-derived | fact |
| D-6 | Which folders are candidates | Each folder directly inside a session's `scratchpad` folder: `<area>/*/*/scratchpad/<folder>`. This form covers the two layouts in use, `s/<id>/` and `<project>/<session>/`. It covers every session and every project of this user. Loose files and links beside those folders stay, and a link inside a folder is never followed. Nothing else in the area is touched. | user-delegated | intent |
| D-7 | What proves that a folder is unused | In the last 7 times 24 hours, no file in it was modified, and no folder in it (itself included) was created or gained or lost an entry. For files the test is the modification time. For folders it is the change time (`ctime`), which a copy cannot carry over. So a fresh copy with old file dates stays. File change times are not used, because a hard link made elsewhere moves them. There is no exception for a live or a resumed session. A folder that a session only reads goes too. To keep a folder for good, move it out of the scratch area. | user-delegated | intent |
| D-8 | A registered git worktree in a stale folder | Checkouts are looked for at every depth, outside `node_modules`. A registered worktree is one whose path `git worktree list` names. It goes through `git worktree remove` without force. It stays when it has an uncommitted edit or an untracked file, when git cannot read its status, or when git refuses the removal. Ignored files go with it, and its branch stays. A clone stays when a linked worktree of it still exists outside the folder, because its deletion would break a path outside the scratch area. One checkout that must stay keeps the whole folder: every check comes before the first deletion. A `.git` that git does not recognize counts as ordinary files. Git reads do not write (`GIT_OPTIONAL_LOCKS=0`) and start no file monitor of the repo. | user-delegated | intent |
| D-9 | A stale repo copy with uncommitted edits or commits that exist nowhere else | It is deleted with its folder, and the edits and commits are gone for good. Operator, asked on 2026-12-27: "Delete it all". So a clone, or a plain copy of a worktree, gets no check for work. A registered worktree with a detached commit of its own goes too, because the question named commits that exist nowhere else. The question did not name a registered worktree with uncommitted edits: it stays (D-8). | user-answered | intent |
| D-10 | Off switch and window | One option of the plugin, `scratch_cleanup_days`, under `userConfig` in its `plugin.json`: type number, default 7, minimum 0. `0` turns the cleanup off. It is on by default. Claude Code shows it in `/config` and stores it in the user's settings under `pluginConfigs`. The hook reads `CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS`. Unset means 7. A value that is not a whole number of 0 or more means that nothing is deleted. The ticket says "the config" and names no file. No key is added to `second-shift.config.json`. | user-delegated | intent |
| D-11 | The default of the option does not reach the hook | The script holds the default of 7 itself. The probe plugin declares `"default": 7`, and its hook saves its environment. run: `claude -p --plugin-dir <probe plugin> 'Reply ok'` → no `CLAUDE_PLUGIN_OPTION_*` variable. A saved value does reach it: with 0 under `pluginConfigs`, the variable was there with 0 | codebase-derived | fact |
| D-12 | How a person learns of a deletion | A log, `second-shift/scratch-cleanup.log` in the Claude directory (`$CLAUDE_CONFIG_DIR`, else `~/.claude`). It gets one line with date and path for each removed folder. A folder that stays because of D-8, or that could not be deleted, gets a line with the reason. That line is not repeated while the reason is the same. A folder that is still in use gets no line. After the message of D-19 no later run shows one. When the log cannot be written, nothing is deleted. | user-delegated | intent |
| D-19 | First run on a machine | Message first. The hook shows the user one message and deletes nothing. The message says which folders are deleted from the next session on, and after how many days. It says where the log is and how to turn the cleanup off. The log lists each folder that would go now. Deleting starts with the next session. Operator, asked on 2026-12-27: "Message first (Recommended)". Departs from AC-1: the ticket had the stale folders gone after any session start, the first one included. | user-answered | intent |
| D-20 | What marks the message as shown | The log file. The first run creates it, and its first line holds the session id. When the log exists, a run deletes, but not in that same session, for example after a compaction. A session that nobody watches does not count: with no log, it shows nothing, creates no log and deletes nothing. The sign is `CLAUDE_CODE_SESSION_ATTENDED` in the hook's environment: only the value `0` counts as not watched. A session with the variable unset, or with another value, counts as watched, so the cleanup still starts when a later version of Claude Code drops the variable. Once the log exists, such sessions delete too. With the option at 0 there is no message and no log. | user-delegated | intent |
| D-21 | The sign of a session that nobody watches | A headless session gives the hook 0. The variable is not in the public docs. Its value in the hook of an interactive session was not read. When a later version drops it, each session counts as watched (D-20): the first session shows the message, also when it is headless, and the next one deletes. run: `claude -p --plugin-dir <probe plugin> 'Reply ok'` → `CLAUDE_CODE_SESSION_ATTENDED=0` in the hook's environment; an interactive session of the same version has 1 in its shell commands | codebase-derived | fact |
| D-13 | The cache `~/.cache/second-shift` | No cleanup of it is built, because no tool writes there now. The doctor reports its size when the folder exists. run: `git grep -n '\.cache/second-shift' origin/main -- plugins scripts tools schema .github` → no output | codebase-derived | fact |
| D-14 | What the doctor reports | Four parts, also in a repo with no lockfile. (1) The scratch folders: the size of all candidate folders of D-6 together, the 3 largest of them, and the state of the cleanup: the path of its log, or that it has not started on this machine, or that it is off. (2) `~/.cache/second-shift`: its size, and that nothing uses it now. An absent folder is reported as absent. (3) The pipeline worktrees of this repo, in `$RUN_WORKTREE_ROOT`, else `<main checkout>-worktrees`, as in `run.sh`: their size and the 3 largest. (4) The number of nameless Docker volumes that no container uses. A name of 64 hex digits counts as nameless. Docker absent or not running gives one line that says so, and no WARN. The doctor deletes nothing, and a disk WARN does not change its exit code. | user-delegated | intent |
| D-15 | Doctor's thresholds and the cost of the reads | WARN above 10 GB for each of the three sizes, and above 100 volumes. The sizes come from plain `du`, with no time limit. The disk part is the last part of the report, and the volume count is the last line of it. Before the first `du`, one line says that the reads can take minutes. Each line is printed as soon as it is known. A folder that `du` cannot read in full counts with the size that `du` prints. | user-delegated | intent |
| D-16 | The command that frees each | Scratch: `rm -rf <path>` for each of the 3 folders, with the words that no session may still need it. For a folder that the cleanup would keep because of D-8, it names the reason and prints `git -C <checkout> status` instead. Cache: `rm -rf ~/.cache/second-shift`, with the words to move out first any result file that has no other copy. Worktrees: `git worktree remove <path>`, and the note that the next `/dev-pipeline:run` removes those of finished PRs. That note is true once #1799 is merged, and this ticket is built after it. Volumes: `docker volume ls -qf dangling=true`, filtered to names of 64 hex digits, and piped to `docker volume rm`. Never `docker volume prune`, because old Docker versions also remove named volumes with it. | user-delegated | intent |
| D-17 | Where the rule for agents stands | One or two sentences in three files: `reviewer-baseline` (the code reviewers, `spec-reviewer` and the design reviewers load it), `intake-lens` and the `shakedown` skill. They say: work in the checkout that you were given, do not copy or clone the repo, do not run an install. Read another branch with `git show`. Remove a trial copy before you report. Onboard offers a line for `CLAUDE.md` beside the line that it offers today, and does not offer it when the file already has it. The text of the line is in `docs/onboarding.md`, for repos that are onboarded already. | user-delegated | intent |
| D-18 | Docs, tests and trailer | `docs/inventory.md` and the plugin's README say that the plugin has a hook, what it deletes and how to turn it off. `docs/privacy.md` no longer says that all files stay until you delete them. A new suite beside the hook runs the real script on a fixture area, never on the real one. The change time of a folder cannot be set by a test, so the script takes the cutoff from a test-only variable. The doctor's cases go in `doctor-selftest.sh`. The verb is `feat:`. The docs say that a stale clone goes with its uncommitted work. The trailer has two migrations: how to turn the cleanup off, and the `CLAUDE.md` line for a repo that is onboarded already. | user-delegated | intent |

Options weighed:

- D-2: (a) each session start, with no limit — the ticket's text, and a stale folder is scanned in full only once, because it then goes; (b) once a day by a stamp — fewer scans of folders that stay, but a start inside the day leaves stale folders; (c) when a session ends — such hooks share 1.5 seconds, and a session that lives for weeks never gets there. The agent (user-delegated) chose (a) because the first criterion says "after a session start", and D-19 changes only the first one.
- D-4: (a) the documented environment rule — it works in headless sessions and in the doctor; (b) the hook input `scratchpad_dir` — exact, but absent in a headless session. The agent (user-delegated) chose (a) because one rule serves both readers.
- D-6: (a) every folder — it is what the operator was told, 7 days without a file change; (b) only folders with a checkout or an install — notes and evidence stay, but a large data folder stays too; (c) only sessions that ended — safer for a reader, but the 81 GB came from three sessions that were still open. The agent (user-delegated) chose (a) because it keeps the ticket's text and covers the seen case.
- D-7: (a) file modification and folder change times — a fresh copy is safe, and other installs do not reset the age; (b) modification times only — a copy that keeps old dates can go in the minute it is made; (c) add the read time of files — a reader is safe on some systems only, because macOS does not update it on each read. The agent (user-delegated) chose (a) because it has no false "old" and works the same on both systems.
- D-8: (a) every depth, and one checkout keeps the folder — most checkouts in the measured area are nested; (b) only a checkout at the top of the folder — simpler, but a nested worktree is deleted as a plain folder, which the ticket forbids. The agent (user-delegated) chose (a) because the ticket never deletes a registered worktree as a folder.
- D-9: (a) delete only the files that git ignores, and leave edits and commits — most of the disk should come free, but an ignored `.env` or data file is lost, and the clone stays; (b) keep the copy whole — nothing is lost, but 16 of the 19 copies on the measured machine had edits, at about 1.5 GB each, so the disk fills again; (c) delete it all — it frees the most space, but the edits and commits are gone for good. The operator (user-answered) chose (c) and gave no reason. The agent had recommended (a). Operator: "Delete it all"
- D-10: the operator's comment asks for a configurable window, so the open question is only where the setting lives. (a) one option of the plugin, in the user's settings — one switch for the machine, as wide as the cleanup, and a cloned repo cannot set it; (b) a key in `second-shift.config.json` — it is per repo, so another repo's session would still clean the whole area, and a repo that never uses second-shift has no such file; (c) an environment variable — no manifest entry, but a person must edit a settings file by hand to set it. The agent (user-delegated) chose (a) because the cleanup covers the whole machine.
- D-12: (a) a log, and no message after the first one — a person reads the log or the doctor; (b) a message after each cleanup that removed something — nobody misses it, but it is noise in every project. The agent (user-delegated) chose (a) because the first message names the log.
- D-19: (a) message first: the first session only shows what will be deleted, where the log is and how to turn it off — nobody loses a folder before they heard of the cleanup, but a full disk waits for one more session; (b) delete at once — the disk is freed at the first start, but a user of another machine loses folders with no word before. The operator (user-answered) chose (a), the recommended option, and gave no other reason. Operator: "Message first (Recommended)"
- D-20: (a) the log file marks it, and a session that is known to be headless does not write it — one file, a scheduler's session cannot use up the message, and an unknown sign errs toward starting the cleanup; (b) the log file marks it in any session — simpler, but a headless first session shows the message to nobody; (c) a marker file of its own — the log can then be deleted freely, but it is a second file with the same meaning. The agent (user-delegated) chose (a) because the operator wants the message heard before the first deletion.
- D-14: (a) the four parts, read when the doctor is called — as the ticket asks; (b) leave out the cache, because nothing writes there — one read less, but a machine that still holds an old cache does not hear of it. The agent (user-delegated) chose (a) because the old cache held 53 GB on the measured machine.
- D-15: (a) No new mechanism: plain `du`, at the end of the report — the figures are exact and nothing before them waits, but a very full area takes minutes; (b) a limit of 30 seconds with an "at least" figure — quick, but it needs a timer, because macOS has no `timeout` command, and the figure is partial when the disk is full. The agent (user-delegated) chose (a) because the ticket asks for the sizes, and a long command goes on in the background of the session.
- D-16: (a) list the nameless volumes and remove those — the same on each Docker version; (b) `docker volume prune` — shorter, but on old versions it removes named volumes. The agent (user-delegated) chose (a) because a named volume can be the only copy of real data.
- D-17: (a) three shipped briefs and the onboard line — as the ticket asks; (b) a line that the hook puts in every session — it also reaches agents that a session briefs itself, but it speaks in repos that never use second-shift; (c) the onboard line only — one place, but the shipped briefs that the ticket names say nothing. The agent (user-delegated) chose (a) because it keeps the ticket's text.
- D-18: (a) a new suite for the hook and new cases for the doctor — each beside its script; (b) all cases in the doctor's suite — one file, but the hook is not the doctor. The agent (user-delegated) chose (a) because the repo keeps a suite beside its tool.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: on a fixture area with no log, a watched session gives the message and a log that lists the stale folders, and nothing is deleted. A second start of that same session deletes nothing. A session that nobody watches gives no message, no log and no deletion. The next session deletes the stale folders of both layouts, and the log names them. A stale clone with an uncommitted edit or a commit of its own goes too. A folder with a file changed inside the window stays, and so does a fresh copy whose files have old dates. The hook returns before the deletion ends.
AC-2: a stale folder that is, or holds at any depth, a registered worktree with uncommitted changes stays whole, and the log gives the reason. A clean registered worktree goes, and `git worktree list` no longer names it.
AC-3: the doctor prints the three sizes and the volume count. It warns above each threshold with the command that frees it, and does not warn below. Every other check of the doctor is printed before the disk part.
AC-4: with the option at 0 the hook deletes nothing and shows no message. A clone with a linked worktree outside the scratch area stays. The option also changes the window. Loose files, links, the target of a link and every path outside the session scratch folders stay.
AC-5: the doctor counts only nameless volumes that no container uses, names no command that can remove a named volume, and removes none itself.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Message on the first run | decided (D-19) |
| S-12 | First session that nobody watches | decided (D-20) |
| S-2 | Log line of a removed folder | decided (D-12) |
| S-3 | Log line of a folder that stays | decided (D-12) |
| S-4 | Option in `/config` | decided (D-10) |
| S-5 | Doctor's lines for scratch, cache and worktrees | decided (D-14) |
| S-6 | Doctor's line for Docker volumes, Docker absent included | decided (D-14) |
| S-7 | Doctor's line before the slow reads | decided (D-15) |
| S-8 | Doctor's command for each WARN | decided (D-16) |
| S-9 | Line that onboard offers for `CLAUDE.md` | decided (D-17) |
| S-10 | Inventory, privacy and README text | decided (D-18) |
| S-11 | Sweep of pipeline worktrees at a launch | out-of-scope — the sibling ticket of the run script owns it |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, with the window corrected to 7 days from the operator's comment. The five criteria have no ids, so AC-1 to AC-5 number them in order. spec-reviewer: three blockers, on the cache, on nested checkouts and clones, and on the home of the switch. D-8, D-9, D-10 and D-13 settle them. The probe gave seven guess-points. D-8, D-9, D-14, D-16 and D-17 settle them. The operator answered D-9 and D-19 after the probe, and the first criterion of the ticket was amended for D-19. It also read the setting of D-10 as a departure from "in the config". The record does not, because the ticket names no file.

Split: not split. The parts share one path rule, one release note and one set of docs. The doctor's part and the rule are each too thin for a run of their own. codebase-explorer was not started, because the 12 files were known.

Explore: done. Read the plugin's files, the doctor, the onboard skill, the agent files, the docs, the release checks and the record of #1799. Read the Claude Code docs on hooks, plugin options and the scratch folder. Ran a probe plugin in headless sessions, and counted the checkouts in a real scratch area without changing it.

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
