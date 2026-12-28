# Decision record — #1814 A replay session runs isolated from the operator's files and from other runs

Receipt: v8

## Summary

Each run of the replay kit runs inside Anthropic's sandbox package. The system refuses reads outside the run and every host that Claude does not need. The kit ends the processes that a run leaves. A refused attempt no longer voids a run.

Open regions: OR-1, an answer that does not show a refusal. OR-2, a process that left the folder of its run.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What isolates a run | Anthropic's `sandbox-runtime`, with one sandbox around the whole run. A run does not start without it. From: F-1, F-4, F-20, F-22 | user-answered | intent |
| D-2 | What a session gets when it needs a library or a sibling repo | Only what the `install` and `siblings` fields of the case name. All else is refused, and the prompt says so. From: F-13, F-14, F-18, F-30 | user-answered | intent |
| D-3 | Public documentation on the web | Refused for every arm. From: F-15, F-29 | user-answered | intent |
| D-4 | Whether a refused attempt voids a run | No. Only a reach that returned content does. The registration of the first replay records this as the operator's rule of 2026-12-23. It stays, and it was not asked again. From: F-16, F-25 | user-answered | intent |
| D-5 | Whether a whole Claude session works in the package | Yes, with the login of the macOS keychain. The proof is a session with the home folder denied and the parts of AC-2 allowed. run: `srt --settings srt.json bash go.sh` → a live file was refused for Bash and for Read, `curl` got "CONNECT tunnel failed, response 403", and the session answered. From: F-2, F-5 | codebase-derived | fact |
| D-6 | Whether other transcripts can be hidden | Yes. A deny of `projects/` and `plugins/` with an allow of the run's own project folder works, and the session still writes its transcript there. run: `srt --settings srt2.json bash go2.sh` → "Operation not permitted" for both listings, and the transcript exists. From: F-6, F-28 | codebase-derived | fact |
| D-7 | Which settings the tools need inside | `TMPDIR`, `CLAUDE_CODE_TMPDIR` and `TMPPREFIX` in the folder of the run, and `GIT_CONFIG_GLOBAL` away from the home folder. Without the last one git stops. The proof is a call inside the sandbox. run: `git status --short` → exit 128 without it, and the status with it. From: F-3 | codebase-derived | fact |
| D-8 | How a leftover process is found | By its working folder. A process group misses a command that started a session of its own. run: `lsof -a -u "$USER" -d cwd -Fpn` → found both a `nohup` child and a child in its own session. From: F-7, F-8, F-9, F-10, F-11, F-21, F-27 | codebase-derived | fact |
| D-9 | Where the change goes | Into `replay.py`, around the command of each arm, not into `claude-shim.sh` or `run.sh`. With `--lane-at` the lane's scripts come from an old commit, and a sandbox inside a sandbox does not start. run: `grep -n "LANE_REVIEW" plugins/review-toolkit/evals/review-replay-eval/replay.py` → the lane's script is read from `a.lane_repo`. From: F-19, F-22, F-23 | codebase-derived | fact |
| D-10 | A command whose answer does not show whether its outside part was refused | OR-1. Owner: the operator, at the next replay. | deferred | open |
| D-11 | A process that left the folder of the run | OR-2. Owner: the operator, at the next replay. | deferred | open |
| D-12 | The command line of the kit | `replay.py run` keeps its arguments. Inputs: the present ones, and no new one is required. Outputs: the present files, and in each run record the refused attempts beside the violations. Errors: exit 2 with a message, before any session, when the sandbox is missing, does not start or does not refuse. run: `grep -c "return 2" plugins/review-toolkit/evals/review-replay-eval/replay.py` → 3, the exit for a setup problem today | codebase-derived | fact |
| D-13 | How the kit gets the package | A `package.json` and a lockfile beside `replay.py`, at version 0.0.84. The operator runs `npm ci` there once for each checkout. Another installed version counts as missing. The installed folder is ignored by git, and the lint commands skip it. | user-answered | intent |
| D-14 | Where the tests with the real package run | In the Linux job of a PR and in the nightly macOS job, which both install it, and a missing package is red there. Elsewhere the selftest says that it skipped them. The other cases use a stand-in for the sandbox. Added by the intake session, not by the operator: the kit prints a warning when a stand-in is set and marks each run record with it, so such a run cannot pass as isolated. | user-answered | intent |
| D-15 | Global node packages | Refused, as D-2 says. `node` itself still runs. run: `srt --settings srt3.json bash t3.sh` → `node` printed its version, and the listing of the global `node_modules` gave "Operation not permitted" | codebase-derived | fact |
| D-16 | Which hosts stay reachable | `api.anthropic.com` for the model, and `platform.claude.com` for the renewal of the login. No other host. A session with a valid login answered with the first one alone. The network page of the Claude Code docs, https://code.claude.com/docs/en/network-config, names the second one for the refresh of the token, also for claude.ai accounts. Changed in build: a login that expires during a batch could not renew itself, and AC-3 asks for the hosts of the login. | user-delegated | intent |
| D-17 | What a run may write | Its own folder, and the parts of the Claude configuration folder that Claude Code writes, such as its transcript. The package refuses each other write. run: `srt --settings srt2.json bash go2.sh` → the transcript was written | codebase-derived | fact |
| D-18 | Linux | It needs `bubblewrap`, `socat` and `ripgrep`, and Ubuntu 24.04 also a setting that allows user namespaces. A refused folder looks empty there and gives no error text. So the tests check that the content is absent, not the text of the error. run: `grep -c "apt-get install bubblewrap" README.md` → 1, in the README of the package | codebase-derived | fact |
| D-19 | Calls with no answer to read | A call that ran in the background, a `Monitor` call, and a call whose transcript holds no answer or an empty one are listed as not clear, beside the commands that hide their errors. They do not void a run, because no content is seen. Added in build: OR-1 names only hidden errors, and these calls show neither a refusal nor content. | user-delegated | intent |
| D-20 | How a second kit on one output folder is found | A lock (`flock`) on `<out>/.lock`, held for the whole `run`. Added in build: AC-6 needs a way to tell a live kit from a killed one, and this lock is that mechanism. | user-delegated | intent |
| D-21 | The keychain of macOS | `~/Library/Keychains` stays readable, though it is in the home folder. Its items stay encrypted. Departs from AC-2: "Inside it the system refuses a read of the home folder". Added in build: with the folder refused, `security default-keychain` finds no login keychain, so Claude Code has no login. | user-delegated | intent |
| D-22 | What shows that a reach was refused or returned content | A refusal counts only in an error line that names the path, or once for each network call. A command that only tests or prints a path is listed as not clear. So is an answer that holds only the command's own `echo` text or, on Linux, only the way to allowed places. A command that hides its errors is not clear only when another part of it can have printed the text. A glob over allowed and refused places voids only when the answer shows something from a refused one, or when no allowed place matches it. Each other text voids the run. Departs from the ticket's OR-1 default: "it is not clear only when no refusal shows and the command hides its errors" and "A command that shows text and no refusal voids the run." Added in build: refusal words also occur in source code, a command's own text is no content from outside, and text that only a refused place can have printed is content. | user-delegated | intent |
| D-23 | A session folder whose path is above 200 characters | Claude Code cuts the name of its transcript folder there and adds a hash. On macOS the run may use each folder that starts with the cut name, but not what an earlier attempt left in it. `run` exits 2 before any session when the cut would drop a part of the run's own folder, and on Linux when any session folder is that long. Added in build: the hash is not known before the session starts, and the unit is the length check, a new exit in the group of D-12. | user-delegated | intent |

Options weighed:

- D-16: (a) add `platform.claude.com`, which the docs name for the refresh of the token; (b) only `api.anthropic.com` — each session after the token expires ends without a verdict and counts against its arm; (c) also `claude.ai` and `claude.com`, which the docs name for the sign-in in a browser — a run never signs in, and shared pages could be read there. The build chose (a) because it is the one host that a renewal needs.
- D-22: (a) judge each path by the error lines that name it, take out the command's own text, and ask which part of the command can have printed the rest; (b) every unclear answer is not clear — returned content could pass; (c) every text voids — a test of a path voids a run with nothing read. The build chose (a) because AC-7 voids returned content and nothing else.
- D-23: (a) a pattern on macOS and a length check — a user with a very long path must shorten it; (b) compute the hash — it depends on the runtime that Claude Code was built with, and a change of it voids runs without a message; (c) allow all of `projects/` — a session could read the transcripts of other runs; (d) No new mechanism: the exact folder names of `reach_rules` in `plugins/review-toolkit/evals/review-replay-eval/replay.py:620` — the transcript is refused and the paid run is void. The build chose (a) because no run is paid for and then void.
- D-19: (a) list them as not clear; (b) void the run, as returned content does; (c) list them as refused. The build chose (a) because neither a refusal nor content is seen.
- D-20: (a) `flock` on a file in the output folder — the system frees it when the kit ends, also after a kill; (b) a file with the process id — a killed kit leaves it, and the id can belong to another process later; (c) No new mechanism: `processes_in` in `plugins/review-toolkit/evals/review-replay-eval/replay.py:715` — it finds the processes of a live run, but not whether a kit still works on them. The build chose (a) because it needs no clean-up after a kill.
- D-21: (a) allow the folder of the keychains; (b) refuse it and require a token in the environment. The build chose (a) because the operator logs in through the keychain, as D-5 says.
- D-13: (a) a `package.json` and a lockfile in the kit folder — the first ones of this repo, and the lint must skip the installed folder; (b) installed globally, and the kit checks the version — the packages that it brings are not fixed; (c) `npx` at each start — each replay depends on the npm registry. The operator (user-answered) chose (a) because the lockfile fixes all five packages.
- D-14: (a) CI on Linux and nightly on macOS — a fault on macOS shows the next night, not in the PR; (b) everywhere — every build of any ticket that runs these tests must first install the package; (c) also macOS in each PR — adds a macOS job to every PR. The operator (user-answered) chose (a) because both systems are tested and no other build pays for it.
- D-1: (a) Anthropic's sandbox package — a pinned dependency that is still a research preview; (b) our own macOS profile — cannot allow the Claude API by name, so the web stays open unless we write a proxy, and has no test on Linux; (c) a container — the login of the macOS keychain is not there, and results cannot be compared with the first replay. The operator (user-answered) chose (a) because it refuses folders and hosts, and a real session worked in it.
- D-2: (a) No new mechanism: the present `install` and `siblings` fields — a case that names nothing gives weaker reviews until someone adds it; (b) also open the npm registry — private packages need a token in the run, and a newer version can show the later fix; (c) refuse a case that names nothing — somebody must go through all cases first. The operator (user-answered) chose (a) because every arm then gets the same, and nothing new is built.
- D-3: (a) refuse the web — a review cannot look up how a platform behaves; (b) a fixed list of documentation sites — pages change between replays, and only arms with a shell can use it. The operator (user-answered) chose (a) because the runs stay repeatable.
- D-4: (a) a refused attempt does not void — the attempts must be read from the answers of the calls; (b) every attempt voids, as the kit does today — most lane runs of the first test were void with nothing read. The operator (user-answered) chose (a) for the first replay, as its registration records, because nothing from outside reached the review.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | A command with several parts, or with hidden error output, whose answer does not show whether the outside part was refused | reversible-default-and-flag |
| OR-2 | A process that changed its working folder to a place outside the run | reversible-default-and-flag |

OR-1 default: it is not clear only when no refusal shows and the command hides its errors, for example with `2>/dev/null`. Then the run is not void, and the record lists the command. A command that shows text and no refusal voids the run. The sandbox was tested before the run, so a hidden refusal is the likely case. The intake session chose this default. To reverse it, change one condition.

OR-2 default: it is not looked for. The README names this limit. A session can write only inside its run, so its commands normally stay there. The intake session chose this default. To reverse it, add a second search.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: a run of each arm kind starts its review command through the sandbox package, also with `--lane-at`, and the version is exact
AC-2: inside the sandbox a read of a file in the home folder, in another run, in a shared temp folder and in the transcripts of another session is refused, and a served file is readable
AC-3: inside the sandbox a host that is not allowed is refused, and the local `gh` answers
AC-4: `run` with a missing sandbox, with another version, and with one that lets the forbidden read or the forbidden host through, exits non-zero before any session
AC-5: the prompt file of a lane run, a review-lead run and a `/code-review` run says what cannot be reached
AC-6: after a normal end, an error, a timeout, and TERM to the kit, no process of the run is left, also not one in its own session; after a kill of the kit the next `run` ends the leftovers, and a second `run` beside a live one refuses to start
AC-7: a transcript with a refused outside read gives a run that is not void and a recorded attempt; one with returned content gives a void run; a read of an allowed place gives neither
AC-8: the cases of AC-2, AC-3 and AC-6 run with the real package where it is installed. With the setting of the CI jobs a missing package is a failure, and without that setting the suite names the skipped cases

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `replay.py run`: its exit codes, its record and its messages | contract (D-12) |
| S-2 | The prompts of the arms | decided (D-2) |
| S-3 | What a session sees when a read is refused | decided (D-1) |
| S-4 | A run that is void | decided (D-4) |
| S-5 | The README of the kit, with the install step | decided (D-13) |
| S-6 | The fields of a case file | out-of-scope — the present fields stay as they are |
| S-7 | `grade`, `score`, `calibrate` and `compare` | out-of-scope — they read the void mark as today |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with five requirements. spec-reviewer: three blockers, closed by D-1, D-3 and D-4. The requirements became AC-1 to AC-8. The implementability probe ran on the finished record: 13 guess-points, settled in AC-2, AC-4, AC-6, AC-7, OR-1 and D-13 to D-18.

Split: not split. One kit, and the parts share one place in the code.

Explore: done. Read the kit and the notes of the first replay. Read the docs of the package. Ran two real sessions inside version 0.0.84, and searched for leftover processes.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The next replay shows the count of void runs.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: startup-needs-probe opus 6 · process-lifecycle opus 6 · refused-call-consequences opus 6 · arm-and-version-parity opus 6 · premortem opus 6
Tally: rows added 10 · snapshot claims overturned 0 · questions added 1 (D-2)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | startup-needs-probe | A deny rule refuses reads through links too, when it names the real path | new | became D-1 |
| F-2 | startup-needs-probe | The login is in the keychain and is tied to the configuration folder | new | became D-5 |
| F-3 | startup-needs-probe | A temp folder inside the run is not enough for zsh | new | became D-7 |
| F-4 | startup-needs-probe | `sandbox-exec` allows no host by name, a local proxy does | already-had | already had — D-1 |
| F-5 | startup-needs-probe | The start of a session reads files in the home folder | new | became D-5 |
| F-6 | startup-needs-probe | A small allow list breaks git, python and npm | new | became D-6 |
| F-7 | process-lifecycle | No arm ends what a session leaves after a normal end | new | became D-8 |
| F-8 | process-lifecycle | On a timeout only the lane ends a process group | new | became D-8 |
| F-9 | process-lifecycle | Each Bash call runs in a process group of its own | already-had | already had — D-8 |
| F-10 | process-lifecycle | A TERM to the kit leaves the session running | new | became D-8 |
| F-11 | process-lifecycle | No single search by parent, group or environment finds all leftovers | new | became D-8 |
| F-12 | process-lifecycle | The install step and the grader have no time limit | not material | not material — no review session, and not in the ticket |
| F-13 | refused-call-consequences | Most outside calls looked for the source of a library | new | became D-2 |
| F-14 | refused-call-consequences | The next group read sibling repos, mostly on one side | new | became D-2 |
| F-15 | refused-call-consequences | Few runs read a knowledge base or the web | new | became D-3 |
| F-16 | refused-call-consequences | The scan passes some real outside reads | new | became D-4 |
| F-17 | refused-call-consequences | Some marks are on program text and on own temp files | not material | not material — a mark with no returned content does not void |
| F-18 | refused-call-consequences | A refusal inside a longer command can be hidden | new | became D-2, D-10 |
| F-19 | arm-and-version-parity | Every arm reaches Claude through one script, but starts it in a different way | new | became D-9 |
| F-20 | arm-and-version-parity | A sandbox inside another one with other rules does not start | already-had | already had — D-1 |
| F-21 | arm-and-version-parity | The end of a process is handled in three places | new | became D-8 |
| F-22 | arm-and-version-parity | With `--lane-at` the old side uses old scripts | new | became D-9 |
| F-23 | arm-and-version-parity | The files that a session needs differ by arm | new | became D-9 |
| F-24 | arm-and-version-parity | No test covers a refusal or a leftover, and CI for a PR runs on Linux | new | not material — AC-8 asks for these tests |
| F-25 | premortem | The sandbox works, and the runs are void anyway | already-had | already had — D-4 |
| F-26 | premortem | A deny of the live checkouts alone leaves most leaks | already-had | already had — D-1 |
| F-27 | premortem | A stop of the process group misses the loops | already-had | already had — D-8 |
| F-28 | premortem | The plugin cache stays readable, and the scan calls it inside | new | became D-6 |
| F-29 | premortem | The web stays open for one arm only | already-had | already had — D-3 |
| F-30 | premortem | The isolation makes the reviews weaker, because packages are missing | new | became D-2 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | Which reads the system refuses | Open. Lean: refuse the home folder, the live checkouts and the other runs, then allow the run folder, the kit's tools and named parts of the Claude directory. |
    | Q-2 | The web | Open. sandbox-exec cannot allow one host by name. Lean: refuse it for every arm if a small local proxy is enough, else the scan stays the guard. |
    | Q-3 | Whether a refused read voids a run | Open. Lean: no. An answered read voids it. |
    | Q-4 | How every process of a session ends | Open. A process group is not enough, because commands run in groups of their own. |
    | Q-5 | What a run does where the isolation is not available | Open. Lean: it refuses to start. |
    | Q-6 | Which arms get packages and sibling repos | Open. Lean: as today; only the access rules are equal. |

    Facts held:
    - The kit's scan reads the calls of a transcript and never their answers.
    - A read under a deny rule fails with "Operation not permitted", and claude --version starts under such a profile.
    - A second sandbox-exec with another profile inside a denying one fails.
    - The kit lies below the folder of the live checkouts, so a plain deny rule breaks it without an allow rule after it.
    - The kit starts review-lead and /code-review itself, the lane through lane-review.sh, and plain and blind through plain-review.sh. All reach claude through claude-shim.sh.
    - CI runs the kit's selftests on Linux, which has no sandbox-exec.
    - On a timeout the kit ends only the session process, with TERM and then KILL.

</details>
