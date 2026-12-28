# Decision record — #1815 The session sweep reports false credential reads, masks ordinary words and names the wrong skill

Receipt: v8

## Summary

Three detectors of `/audit-toolkit:sweep` become easier to rule on. Ordinary folders of another Claude directory give no credential read. Fewer ordinary words become stand-ins, and the names of the period stay masked. A write after a new message of the operator is listed under `after <skill>`.

Open regions: OR-1, the layout of the saved list of names. It has a default below.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which paths in another Claude directory count as a credential read | Every path except those below `plugins/`, `plans/`, `skills/`, `commands/`, `agents/` and `rules/`, and the file `CLAUDE.md`. The bare folder is exempt too. Departs from the ticket's defect 1: it wanted only files that can hold a credential to count. Here each path that is not exempt counts. | user-answered | intent |
| D-2 | An old ruling on the old kind | The kind gets the new name `file in another Claude directory`. So it is a new problem with no ruling. The old problem keeps its ruling in the history. run: `grep -c 'EACH_HIT = new Set(\[LOGGED, SENT, CONSUMER, WRITE, CLAIM, UNANSWERED, ROUNDS\])' sweep.mjs` → 1, so a new credential hit alone asks for no ruling. From: F-17, F-19 | user-answered | intent |
| D-3 | Which parts of a GitHub link are names | Only the owner and the repo, the first two parts. A link that starts with a page of github.com gives none, also with more parts. The pages are those of `NOT_OWNERS` and `GITHUB_PAGES`. A GitLab link stays as it is, because groups nest there. From: F-7 | user-answered | intent |
| D-4 | A name that only the key file knows | It is masked in a link, an `owner/repo` form and a path, and not in a sentence. It keeps its stand-in. A name counts as known only from the key file when nothing in the period registers it: no link, no repo option, no working folder. | user-answered | intent |
| D-5 | A common word in a local path | It is masked there only when a session of the period worked in a folder with that name. That holds for the folder itself and for a worktree folder of it. In a link and an `owner/repo` form it is always masked. D-15 says what an `owner/repo` form is. Any other part of a path is a local path. Departs from the ticket's defect 2: it wanted a well-known folder name to stay readable in a local path. Here it is masked when a session worked in such a folder. | user-answered | intent |
| D-6 | Everyday words that a link of the period names | `COMMON` gets `accounts`, `components`, `credentials`, `error`, `group`, `issues`, `ledger` and `subgroup`. Departs from the ticket's defect 2: it wanted every ordinary English word to stay readable in a sentence. Here a word that is not in the list can still be masked. | user-answered | intent |
| D-7 | The leak check for these words | Accepted: the `consumer name` detector does not look for a common word, so it does not look for these eight either. run: `sed -n 1024p sweep.mjs` → `filter((k) => !isCommon(k) && !PUBLIC.has(k)`. From: F-22 | user-answered | intent |
| D-8 | How the report and the patterns steps know the names of the period | The sweep saves the stand-ins that it saw in `candidates.json`, and which of them are working folders. It saves no real name. Both steps mask with this list. With no list, every name of the key file is masked everywhere, as today. A cause that an earlier report stored stays as it is until its next ruling. run: `sed -n 1963p sweep.mjs` → the report builds its names from `key.json` alone. From: F-16, F-21 | user-answered | intent |
| D-9 | When a write stops counting under a skill | After the operator types or queues a message, later writes of the main session are listed under `after <skill>`. A command that is not one of second-shift counts as a message. A dialog answer does not. A second-shift skill that starts, by command or by Skill call, is listed under its own name again. `no skill yet` stays. Departs from the ticket's defect 3: it wanted a skill that goes on after an answer to count as running. Here that holds for a dialog answer only, not for a typed one. | user-answered | intent |
| D-10 | What the masking does to known problems | Nothing. The id is made before the names are masked. Only D-9 and D-2 change ids. run: `sed -n 1367,1368p sweep.mjs` → "the id is made before they are masked" | codebase-derived | fact |
| D-11 | Which writes D-9 can change | Only those of sessions that no script started. A session of `run.sh` and a blind review keep their kind. run: `sed -n 995p sweep.mjs` → `s.started.how === 'spawned' \|\| s.started.how === 'blind prompt' ? s.started.what : call.skill` | codebase-derived | fact |
| D-12 | A write of a subagent | A subagent with its own skill keeps that skill, because the operator does not type to it. Another one takes the state of the main session at that time, with `after` when it applies. That is the present rule, extended by D-9. run: `sed -n 494,495p sweep.mjs` → "A subagent that started no skill works for the one that the main file ran at that time." | codebase-derived | fact |
| D-13 | A present test that changes | The suite expects `dev-pipeline:run` for a write after the typed text `open the PR`. It becomes `after dev-pipeline:run`. In the same case, the write of the subagent after the typed `too late` becomes `after dev-pipeline:review`. Both are intended. run: `grep -n 'typed "open the PR"' sweep-selftest.sh` → the case `groups` | codebase-derived | fact |
| D-14 | The layout of the saved list | Parked under OR-1. Owner: the build. | deferred | open |
| D-15 | What counts as an `owner/repo` form | A registered owner directly before a registered repo, also inside a longer path such as `acme/app/pull/5`. Also the two parts after `repos/`, a git remote such as `git@github.com:acme/app.git`, and the value of a repo option. | user-answered | intent |
| D-16 | A common word that only the key file knows | The rule for common words wins: it is readable in a local path when no session worked in such a folder. run: `gh issue view 1815 --json body` → "A common word is masked in a local path only when a session of the period worked in a folder with that name" | codebase-derived | fact |
| D-17 | A key-file name inside a longer path part | It is masked there too, such as in `~/lib/name.log`, `~/lib/name-api/x` and `https://ci.test/deploy-name/3`. A path or a link is a word that holds a slash. A file name with no folder counts as a part of the sentence, so the name is readable in it. A common word is still masked only as a whole part. Changed in build: masking only whole parts left a real name readable in a path and a link, which AC-4 does not allow. | user-delegated | intent |
| D-18 | Which folder a session worked in | The names that `repoOf` gives. A folder below one with a git branch is a part of that repo. run: `sed -n 602p sweep.mjs` → "A folder below one with a git branch is a part of that repo, and its name is an ordinary word" | codebase-derived | fact |
| D-19 | Text that the operator types with a refusal of a tool call | It is no new message. run: `sed -n 560p sweep.mjs` → `if (no?.byOperator) { s.interrupts.push({ at, text }); afterNo = true; }`, and not `say` | codebase-derived | fact |
| D-20 | Common words when no list is saved | They keep the rule of today: masked only in paths, links and `owner/repo` forms. The eight new words follow it too. run: `sed -n 62p sweep.mjs` → "is masked only in a path, a link or an owner/repo form" | codebase-derived | fact |
| D-21 | What the saved list says of a stand-in besides that the sweep saw it | Whether the period showed it as an owner, a repo or a working folder. One name can be more than one of them. Added in build: a stored field per stand-in, because D-15 needs the owner and the repo of a form, and the prefix of a stand-in keeps only the first of the two. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: exempt more folders in the present rule at `sweep.mjs:875` — a new harmless folder gives noise until somebody adds it; (b) a closed list of the files that count — a credential file that is not on the list is missed; (c) remove the kind — a read of the other account's login or transcripts is never reported. The operator (user-answered) chose (a) because a real read is then not missed.
- D-2: (a) No new mechanism: rename the kind once — one more ruling on each account, and a later noise ruling has the same limit; (b) every new credential hit asks again — a ruling in each sweep, also for an expected read; (c) leave it — the next real read stays behind the noise ruling. The operator (user-answered) chose (a) because it is one small change.
- D-3: (a) No new mechanism: only owner and repo, with the lists that exist — no real name is lost; (b) leave it — each other page word becomes a stand-in again. The operator (user-answered) chose (a) because a GitHub repo path never has more than two parts.
- D-4: (a) mask it only in links and paths — an old real name that stands only in a sentence is readable; (b) No new mechanism: delete `key.json` once — old stand-ins cannot be looked up, and each later correction needs it again; (c) keep masking it everywhere — the words of older rules stay unreadable. The operator (user-answered) chose (a) because old mistakes then end by themselves.
- D-5: (a) only when a session worked in that folder — a repo with an everyday name that is known only from a link is readable in a local path; (b) No new mechanism: add cache, a and b to `PUBLIC` — the next such word gives the same noise; (c) leave it — plugin paths and git diffs stay hard to read. The operator (user-answered) chose (a) because such a word says little.
- D-6: (a) No new mechanism: add the measured words to `COMMON` — an unseen word can still be masked; (b) a dictionary — a shipped word list, and each real name that is a word is readable; (c) leave them masked — some sentences stay hard to read. The operator (user-answered) chose (a) because it is small and predictable.
- D-7: (a) No new mechanism: accept it — a consumer repo with such a name is not reported in a public text; (b) keep the check for these words — a second list, and false reports for the ordinary word. The operator (user-answered) chose (a) because the same holds today for the other common words.
- D-8: (a) save which stand-ins the sweep saw — one more stored field; (b) No new mechanism: mask all names of `key.json` there — a cause can still read "filed both repo-4". The operator (user-answered) chose (a) because the ticket wants causes readable and real names masked.
- D-9: (a) group it as `after <skill>` — a typed answer to a skill also reads `after`, and known write problems count as new once; (b) No new mechanism: show the number of messages in the example only — the group still names the wrong skill; (c) end the skill at a new request — the script must guess what is an answer; (d) end it at every typed message — a skill that talks in plain text loses its name. The operator (user-answered) chose (a) because it needs no guess.
- D-15: (a) mask it in these forms too — a few more patterns, and a local folder that looks like owner/repo stays masked; (b) No new mechanism: only links, a repo option and two names that stand alone — the everyday repo name is readable in such commands. The operator (user-answered) chose (a) because real names must stay masked.
- D-17: (a) mask it as a piece of each word that holds a slash — an old ordinary word in such a word is masked too; (b) mask only a whole path part — a real name with an extension or a suffix is readable; (c) mask it in a file name with no folder too — nothing tells such a name from a word of a sentence, such as `name-api`; the build chose (a) because AC-4 wants the name masked in a path and a link.
- D-21: (a) save it for each stand-in — one more value per name in a file that only this script reads; (b) No new mechanism: take it from the prefix `org-` or `repo-` that `StandIns.get` gives (`plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:315`) — a name that is an owner and a repo is masked in the digest and readable in the report; the build chose (a) because the report must mask as the sweep did.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The name and the shape of the field that holds the saved list | reversible-default-and-flag |

OR-1 default: one field in the part `forReport` of `candidates.json`, with stand-ins only, such as `repo-1`. The version of the file stays 1, because no present field changes. The agent chose it. Only this script reads the field, so a later change costs one edit.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11

AC-1: a read of a file below each exempt folder of another Claude directory, and of its `CLAUDE.md`, gives no credential read
AC-2: a read of `.credentials.json` and of `history.jsonl` there gives the kind `file in another Claude directory`, and it needs a ruling although the history holds a noise ruling on the old kind
AC-3: a link with parts after the repo registers only the owner and the repo, and `github.com/issues/assigned` leaves `issues` and `assigned` readable
AC-4: a name that only the key file holds, and that is no common word, is readable in a sentence, and is masked with its old stand-in in a link, an `owner/repo` form and a path
AC-5: a common word that a link names is readable in a local path, and is masked there when a session worked in a folder with that name, and is masked in the link, in `repos/<owner>/<repo>/pulls` and in a git remote in both cases
AC-6: each new common word that a link of the period names is readable in a sentence of the digest
AC-7: a name of the period that is no common word is masked in a sentence, a path, a link and an `owner/repo` form
AC-8: a cause keeps an old key-file word readable and masks a name of the period, in the report and in the patterns step, and a stored sweep with no list masks every key-file name
AC-9: a write after a typed or a queued message is listed under `after <skill>`, one after a dialog answer under the skill, and one after the next second-shift skill under that skill
AC-10: a subagent's write is listed under its own skill, and that of a subagent with none as `after <skill>` when the operator typed a message before it
AC-11: the part `Not covered` of the report names both limits

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The kind of a credential read in candidates and report | decided (D-2) |
| S-2 | Text of digests and examples | decided (D-4) |
| S-3 | Local paths in digests and examples | decided (D-5) |
| S-4 | The cause in `report.md` and `history.json` | decided (D-8) |
| S-5 | The group name of an outward write | decided (D-9) |
| S-6 | The saved list in `candidates.json` | decided (D-14) |
| S-7 | The command line and the exit codes of `sweep.mjs` | out-of-scope — the ticket changes neither |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a bug report with no acceptance criteria. The operator's answers became AC-1 to AC-11 in the ticket. No spec-reviewer pass, because it is a bug report. The implementability probe ran on the finished record: 7 guess-points, none blocking, all settled in D-13 and D-15 to D-20.

Split: not split. One script, its suite and one paragraph of its skill, in one PR.

Explore: done. Read the masking, the key file, the credential rule, the write grouping, the report step and the suite. Ran the sweep in a scratch folder with a new key file.

Fan-out: ran — 24 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: credential-file-census opus 6 · masking-two-sided-probe opus 6 · skill-span-timeline failed · state-across-versions opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 1 · questions added 4 (D-2, D-3, D-7, D-8)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | credential-file-census | `.credentials.json` is the one file that holds credentials by design (Claude Code docs, authentication) | already-had | already had — D-1 |
| F-2 | credential-file-census | `.claude.json`, its backups and settings files can hold a credential that a user put there | already-had | already had — D-1 |
| F-3 | credential-file-census | Transcripts, history and `*.key` files can hold a credential too | already-had | already had — D-1 |
| F-4 | credential-file-census | The rule gives one kind to every entry outside `plugins/` (`sweep.mjs:875`) | already-had | already had — D-1 |
| F-5 | credential-file-census | The rule misses a bare directory, a Glob, a `cd` first and `~/.claude.json` | not material | not material — known limits, stated above `CREDENTIALS` |
| F-6 | credential-file-census | A path is compared as text, so a symlinked folder counts by its name | not material | not material — the folders seen are exempt now |
| F-7 | masking-two-sided-probe | Parts of a GitHub link after the repo, and pages of github.com, become names (`sweep.mjs:220`) | overturned (Q-2: only an older rule registered `issues`) | became D-3 |
| F-8 | masking-two-sided-probe | `repos/x/y`, `--repo x/y` and parent folders also register names with weak evidence | not material | not material — few cases, and D-5 and D-6 soften them |
| F-9 | masking-two-sided-probe | A real name and an ordinary word that are equal cannot be told apart | already-had | already had — D-6 |
| F-10 | masking-two-sided-probe | The two fixed lists already leave some real names readable | already-had | already had — D-6 |
| F-11 | masking-two-sided-probe | A link to a public repo masks a folder of that name, and a test pins it for `app` | already-had | already had — D-5 |
| F-12 | masking-two-sided-probe | The key file keeps a word masked in later sweeps (`sweep.mjs:299`) | already-had | already had — D-4 |
| F-13 | state-across-versions | The skill is part of the id of an outward write | already-had | already had — D-9 |
| F-14 | state-across-versions | A masking change does not change the id of a write | already-had | already had — D-10 |
| F-15 | state-across-versions | A fix of the collection alone does not heal a key file | already-had | already had — D-4 |
| F-16 | state-across-versions | A stored cause stays damaged until its next ruling | new | became D-8 |
| F-17 | state-across-versions | An old noise ruling hides a later real credential read | new | became D-2 |
| F-18 | state-across-versions | The skill text and the patterns step read the key and the stand-ins | not material | not material — the ticket names the skill text |
| F-19 | premortem | The narrowing makes the hit count fall, so no new ruling is asked (`sweep.mjs:1424`) | new | became D-2 |
| F-20 | premortem | A list of credential files by name drops real reads | already-had | already had — D-1 |
| F-21 | premortem | A word in the key file and a stored cause stay damaged after the fix | new | became D-8 |
| F-22 | premortem | A longer common list also blinds the consumer name detector (`sweep.mjs:1024`) | new | became D-7 |
| F-23 | premortem | Clearing the skill on a typed message is wrong for typed answers and for subagents | already-had | already had — D-9 |
| F-24 | premortem | Old problems under a wrong skill stay open with no hit | already-had | already had — D-9 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | Which paths in another Claude directory count as a credential read | Open. Lean: keep the rule and exempt more folders than `plugins`: plans, skills, commands, agents, rules and CLAUDE.md. The suite tests on purpose that `history.jsonl` of another directory counts. In the measured session 96 calls named `plans`, 44 `plugins`, 2 `projects`, 2 `second-shift`, 1 `settings.json`, 1 `.seat-org`. |
    | Q-2 | A name that only the key file knows | Open. Lean: mask it only in a link, an owner/repo form or a path. Fact: a sweep with a new key file does not mask the word `issues`, and the real one does. So the key file keeps words that an older rule registered. Stand-ins for repos and organizations in the digests: 741 with the old key file, 352 with a new one. |
    | Q-3 | A common word in a local path | Open. Lean: mask it there only when a session worked in a folder with that name. Fact: `a/` and `b/` of a git diff are masked 116 times each, because an example text names a repo `a/b`. `cache` comes from a link to a public repo. |
    | Q-4 | Everyday words that a link of the period names | Open. Lean: add the measured words to `COMMON`. Fact: 33 of 269 registered names are dictionary words, and 19 of these are not in `COMMON`. |
    | Q-5 | When a write stops counting under a skill | Open. Lean: after the operator types a new message, the group reads `after <skill>`. Fact: 47 of 49 writes under the sweep skill came after two or more typed messages, the last one 6.7 hours after the start. |
    | F-A | The id of a problem and the masking | The id is made before the names are masked, so Q-2 to Q-4 change no id. Q-5 changes the ids of outward writes. The ticket says otherwise for the masking. |
    | F-B | Who uses the skill of a call | Only the detector `outward write` in the hits, for sessions that no script started. |

</details>
