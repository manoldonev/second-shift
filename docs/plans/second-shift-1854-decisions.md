# Decision record — #1854 A replay session can read the operator's Claude file history, plans and prompts

Receipt: v8

## Summary

A run of the replay kit can open only what a session needs in the operator's Claude configuration folder. The system refuses the rest of that folder, for reads and for writes. It also refuses what stands beside the output folder of the run, with the exceptions of D-4 and D-11. The change is a shorter list in `reach_rules`, one more refused folder, test cases and the README.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What a run can open in the Claude configuration folder | Only a fixed list of what a session needs. All else is refused, also a folder that a later Claude Code adds. When a later version needs a new folder, runs can fail until it is on the list. From: F-2, F-3, F-6, F-8, F-19, F-23, F-28 | user-answered | intent |
| D-2 | The names on the list | Read and write: `backups`, `cache`, `session-env`, `sessions`, `shell-snapshots`, `statsig`, `stats-cache.json`, `telemetry` and `.credentials.json`. Read only: `settings.json`, `remote-settings.json`, `policy-limits.json` and `policy-limits.json.stamp.json`. A listed name that is a link keeps its target readable, as today. A link that is not on the list is refused by its name only. The kit does not look for its target, which can be readable by its own path when it is outside the home folder. The state file `.claude.json` with its copies, the run's own transcript folders and the keychains stay as they are. From: F-9, F-11 | user-delegated | intent |
| D-3 | Writes to the refused places | Refused too. `debug`, `file-history`, `history.jsonl`, `paste-cache`, `plans`, `tasks` and `todos` leave `CLAUDE_WRITES`. On macOS a run can rename a writable folder into its own folder and read it there. On Linux the package makes each writable path readable. From: F-14 | user-delegated | intent |
| D-4 | What stands beside the output folder | Refused, in this ticket: `reach_rules` also refuses the parent of the real path of `<out>`. Two parents are not refused: `/`, and a folder that holds a program of the run at any depth, because the sessions could not start it. The programs are all paths that `program_files` looks up, with each link on the way. Its return value is not enough, because it leaves out each program outside the places that are refused today. What the kit refuses today stays refused in both cases. | user-answered | intent |
| D-5 | A proof with a real login | One real session on a small model after the merge, before the next replay. No scored run. The coordinating session starts it, and the build does not. PM-1 of the ticket says what it does and when it passed. | user-answered | intent |
| D-6 | The criteria of the ticket | AC-1 to AC-4 and PM-1, as the ticket body has them. The ticket had no criteria. | user-delegated | intent |
| D-7 | Where the test cases go | Into the cases with the real package in `replay-sandbox-selftest.sh`, beside the present list of refused reads. The suite skips these cases when the package is missing. So the build first runs `npm ci --ignore-scripts --prefix plugins/review-toolkit/evals/review-replay-eval` in its worktree. A lane build has no direct grant for `npm`, so it runs the command from a script in its worktree and removes that script before the commit. From: F-18, F-29 | user-delegated | intent |
| D-8 | Whether a session works when it cannot write its file history | Yes, and the kit sets no variable that turns file checkpoints off. The test was Claude Code 2.1.358 in the real package on macOS, with the list of D-2 and a local stand-in for the model. Bash, Write, Read and Edit worked. A task tool can fail there, and that is accepted, because no replay session made a task folder. run: `python3 live.py` → exit 0, the transcript was written, and the text of the refused files was not in it. From: F-10 | codebase-derived | fact |
| D-9 | Why the test of AC-3 needs more than a refused read | The suite makes its folders in the temp folder, and the sandbox refuses that folder already. A read beside the output folder is refused there without the change too. So the case must also look in `sandbox/settings.json` of the run for the parent of `<out>` in `denyRead`. run: `grep -n 'replay-box.XXXXXX' plugins/review-toolkit/evals/review-replay-eval/replay-sandbox-selftest.sh` → 19: the suite folder is made in `${TMPDIR:-/tmp}` | codebase-derived | fact |
| D-10 | Whether one more refused folder is enough for AC-3 | Yes. The test had two output folders side by side, outside every folder that is refused today. run: `python3 side.py side` → with the present rules the text of the other side was read. With the parent refused: "Operation not permitted" for the read and the listing, and the run still read and wrote its own files. The exception of D-4 was tested too. run: `python3 parent3.py` → with the parent of the only `node` refused, `check_sandbox` passed and a session got "node: command not found". run: `python3 parent2.py` → with the exception, `claude`, `node`, `git`, `jq` and `python3` started | codebase-derived | fact |
| D-11 | The folders that an arm itself runs from | They stay readable, as today, in the configuration folder and beside the output folder. An arm cannot load its plugin without them, so they are part of what a session needs (D-1). The README of the kit already says that an arm with `plugin-dir` may read that folder. `reach_rules` has them on its read list as `served`. AC-1 and AC-3 of the ticket now name them. | user-delegated | intent |
| D-12 | Which files count as a program of the run | Two additions to what `program_files` looks up. On macOS it also looks up the real `git` and `python3` of the developer tools, which the kit puts on the `PATH` of a run. A program that is in the configuration folder stays readable, also when that folder is outside the home folder. Without them a run there loses a program that it can start today. Added in build: the closed configuration folder and the refused parent can each hide such a program. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: the present list in `reach_rules`, made shorter — a later Claude Code that needs a new folder can make runs fail until it is added; (b) close only the folders that are known to hold content — a folder that a later version adds is open; (c) an empty configuration folder for each run — it has no login, so it needs a token that lasts a year, and the inner session of review-lead does not get that token; (d) only list such reads in the run record — this brings back the scan of the transcripts that was removed on 28 December. The question text also named closing the ticket. The operator (user-answered) chose (a) because a session needs nothing else.
- D-2: (a) the names that Claude Code uses while it runs, and its settings — what these files hold stays readable; (b) also the names that hold content — the leak stays; (c) no names but the login — the shell snapshots of the Bash tool are refused. The agent chose (a) because a session completed its work with this list.
- D-3: (a) refuse reads and writes — Claude Code cannot save its file history in a run; (b) refuse only the reads — a run can still get the content on both systems. The agent chose (a) because only (a) closes the places.
- D-4: (a) in this ticket — two or three lines and a test; (b) one line in the README — whoever starts a comparison must keep the two folders apart; (c) a ticket of its own — a second small change to the same rules. The operator (user-answered) chose (a) because both close a place that can hold the answer. The plan check then proved that a refused parent can hide a program of the run, and the operator got a second question: (d) leave such a folder open — a run there can read what lies beside its results, as today; (e) keep it closed and test the programs before each run — a new stop with a message; (f) change nothing — a batch on another machine can end without verdicts. The operator (user-answered) chose (d) because it needs an unusual output folder, so it is unlikely by accident.
- D-5: (a) one small session after the merge — a few cents by estimate, and it shows the real login; (b) one real lane review — $1.26 to $7.20, by the runs of the control check; (c) none — the first replay run is then the proof. The operator (user-answered) chose (a) because the login cannot be tested without a model.
- D-6: (a) four criteria and one check after the merge — the review grades the change against them; (b) no criteria — the review has only the text of the bug. The coordinating session chose (a) because each criterion follows from an answer of the operator.
- D-7: (a) the cases with the real package — the build must install it first; (b) cases with the stand-in for the sandbox — they show the list and not a refusal. The agent chose (a) because AC-4 asks for the real package.
- D-11: (a) keep them readable, and name them in AC-1 and AC-3 — a run can read the folder that its arm names; (b) refuse them there — an arm whose plugin is in such a folder cannot run. The coordinating session chose (a) because an arm cannot load its plugin without its folder. It corrected its own text of the criteria (D-6). The operator was not asked.
- D-12: (a) count both — the present lookup reads a longer `PATH`, and one more folder is compared; (b) only what `program_files` finds today — a run with `<out>` in `/Applications` or `/Library/Developer` can lose `git`, and one with `claude` in a configuration folder outside the home folder cannot start. No new mechanism in either: `program_files` in `replay.py` stays the one lookup. the build chose (a) because the change must not take a program from a run that has it today.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: inside the sandbox a read of the file history, a plan, the prompt history and a file in a folder that is not on the list is refused, and the settings, the session's own transcript and the folder that the arm runs from are readable
AC-2: after a run that tried to write into a refused folder, that folder has no new file outside the sandbox, and the transcripts of the run exist and the kit finds them
AC-3: inside the sandbox a read of a file beside the output folder is refused, and the settings of the run refuse the parent of the output folder. When that parent holds a program of the run, the settings do not refuse it, and the program starts in the sandbox
AC-4: the cases of AC-1 to AC-3 run with the real package and no model call, and a missing package is a failure under the setting of the CI jobs

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | What a session gets from a refused place | decided (D-1) |
| S-2 | README, "What a session can reach" | decided (D-1) |
| S-3 | The arguments, exit codes, messages and record of `replay.py run` | out-of-scope — they stay as they are. |
| S-4 | `grade`, `score`, `calibrate` and `compare` | out-of-scope — they run outside the sandbox and do not use this list. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written bug with no criteria. AC-1 to AC-4 and PM-1 were drafted at intake, and D-6 says who chose them. spec-reviewer: not run, because the ticket had no criteria to review. One sentence of the ticket on later versions of the code was corrected, because the search found none. Plan questions: 1 point. Changed: 1 (D-4). The implementability probe ran on the finished record: 4 guess-points, settled in D-2, D-4, D-7 and D-11. AC-1 and AC-3 were corrected for D-11.

Split: not split. One change in one function, with its tests and its README text.

Explore: done. Read the kit, its sandbox selftest, its README and the record of the sandbox change. Ran the real package on harmless files. Read which places the sessions of the control check named: none outside their own files.

Fan-out: complete — ran, 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1, on the operator's yes (D-5). No criterion had to move.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: answer-hunter opus 6 · session-needs opus 6 · sandbox-semantics opus 6 · readers-and-record opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 1 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | answer-hunter | Most entries of the folder are open, and the ticket names a small part (`replay.py:568-576`) | already-had | already had — D-1 |
| F-2 | answer-hunter | One file-history snapshot holds the known defects of 5 of the 13 cases word for word (`replay.py:568`) | new | became D-1 |
| F-3 | answer-hunter | Identifiers of 9 cases stand in 13 files of the file history, and some in the prompt history (`replay.py:568`) | new | became D-1 |
| F-4 | answer-hunter | No later version of a reviewed file was found in the open entries | new | corrected one sentence of the ticket, no row |
| F-5 | answer-hunter | Other open entries that the ticket does not name hold prompts or working files | already-had | already had — D-1 |
| F-6 | answer-hunter | Nothing puts these files before a session, so it must open a subfolder by name (`claude-shim.sh:13-31`) | new | became D-1 |
| F-7 | session-needs | The login is tied to the configuration folder (Claude Code docs, authentication) | already-had | already had — D-1 |
| F-8 | session-needs | A login token in the environment does not reach a session that is started from the Bash tool (Claude Code docs, environment variables) | new | became D-1 |
| F-9 | session-needs | Apart from the login, a session needs nothing in the folder beforehand (measured) | new | became D-2 |
| F-10 | session-needs | A session completes when the content folders are refused (measured) | overturned (snapshot: "Else each write or edit of a session tries to write a refused folder", so checkpoints off) | became D-8 |
| F-11 | session-needs | A closed folder costs a session only its transcript, and only when `projects` is closed (measured) | new | became D-2 |
| F-12 | session-needs | The list of the ticket is not complete (`replay.py:568`) | already-had | already had — D-1 |
| F-13 | sandbox-semantics | Under the present rules a run can read, extend and move out this content (`replay.py:568-576`) | already-had | already had — D-1 |
| F-14 | sandbox-semantics | With reads refused and writes kept, a run on macOS can rename a folder into its own and read it | new | became D-3 |
| F-15 | sandbox-semantics | On Linux a path on the write list is bound back and is readable (`linux-sandbox-utils.js` of the package) | already-had | already had — D-3 |
| F-16 | sandbox-semantics | A refusal of the present files in an open folder leaves gaps | not material | not material — D-1 refuses whole folders |
| F-17 | sandbox-semantics | An own configuration folder works only in some places | not material | not material — option (c) of D-1 was not chosen |
| F-18 | sandbox-semantics | Neither the test before a run nor the selftest looks at these places (`replay.py:631-653`) | new | became D-7 |
| F-19 | readers-and-record | With an own folder the kit does not find the transcripts, and review-lead runs become `incomplete` (`replay.py:806-881`) | new | became D-1 |
| F-20 | readers-and-record | An empty configuration folder has no login (measured) | already-had | already had — D-1 |
| F-21 | readers-and-record | Effort, grader and cost do not depend on the rules of a run (`replay.py:1080-1091`) | not material | not material — nothing changes there |
| F-22 | readers-and-record | `compare` does not show that two batches ran under different rules (`replay.py:1629-1659`) | not material | not material — the README already forbids a stored batch |
| F-23 | readers-and-record | The removed scan covered these places, and the operator removed it (https://github.com/manoldonev/second-shift/issues/1814#issuecomment-8156772987) | new | became D-1 |
| F-24 | readers-and-record | The change belongs in the read list of `reach_rules` (`replay.py:572`) | already-had | already had — D-1 |
| F-25 | premortem | An empty folder for each run gives sessions with no login | already-had | already had — D-1 |
| F-26 | premortem | A fix that closes only the five named places leaves the others open | already-had | already had — D-1 |
| F-27 | premortem | A folder that is writable and not readable breaks a session that reads its file back | already-had | already had — D-3 |
| F-28 | premortem | With an own folder, review-lead runs are recorded as `incomplete` (`replay.py:806-818`) | new | became D-1 |
| F-29 | premortem | The test before a run lists folders only, so a wrong rule for `history.jsonl` stays unseen (`replay.py:637`) | new | became D-7 |
| F-30 | premortem | Batches under open and closed rules can be compared without a message | not material | not material — the README already forbids a stored batch |

### Snapshot

    # Snapshot — #1854, before the fan-out pool was read

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | Which part of the configuration folder a run can read | Open, for the operator. Lean: only a named list of what a session needs. All else is refused, also a folder that Claude Code adds later. |
    | Q-2 | The writes of a session | Lean: the same list. The folders that hold content leave the write list too, because on Linux a writable folder is readable. |
    | Q-3 | File checkpoints | Lean: off in each session, with the documented variable. Else each write or edit of a session tries to write a refused folder. |
    | Q-4 | The output folder of the other side, when it is outside the home folder | Open, for the operator. Lean: refuse the folder above the output folder too. |
    | Q-5 | Proof with a real session | Open, for the operator. Lean: one cheap session before the next replay, as a post-merge check. |

    Facts held:

    - `reach_rules` serves each entry of the configuration folder but `plugins` and `projects`. A hand test with harmless files read the file history, a plan, the prompt history, a paste, a task, a job and a file in a folder that no list names.
    - With the named list the same test refused all of these. The snapshots of the shell, the settings, the state file and the run's own transcript stayed readable.
    - With a folder that is writable and not readable, a copy into it fails on macOS (EPERM). A plain write works.
    - On Linux the package binds each writable path back, so it is readable.
    - 40 real lane runs ran in the merged sandbox today. All ended ok. 132 sessions left 132 transcripts and 40 file-history folders, and no task folder. None named another part of the configuration folder than its own transcripts.
    - 749 sessions of the first replay named none of the open places either.
    - The plain, blind and outsider sessions already get a deny rule for the whole configuration folder (`plain-review.sh deny`).
    - The macOS keychain entry is tied to the configuration folder (Claude Code docs, authentication page). An empty folder of its own has no login.
    - The places outside the configuration folder (home folder, temp folders, this checkout) are refused. A folder outside the home folder is not.

</details>
