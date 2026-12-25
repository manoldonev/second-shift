# Decision record — #1676 The session sweep judges its leads and remembers known problems

Receipt: v7

## Summary

The sweep of `audit-toolkit` gets a judging step and a memory. The script groups its hits into problems and writes them as candidates. The session rules on each one, and a second run of the script writes the report. A local history says which problems are new, seen before, or back. The ticket also fixes what the first sweeps on real sessions got wrong. The detectors that read run logs or free text are in #1718 and #1719.

Open regions: OR-1, the layout of the files that only the script reads. It has a default below.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `ticket-sourced` = the operator decided in a linked ticket comment.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who finds and who rules | A script finds the candidates, and a model rules on each one. The report stays on the machine. The sweep files nothing. | user-answered | intent |
| D-2 | Where the memory is kept | Each machine keeps a local history of known problems. A sweep reads one Claude directory, so each directory has its own history. | user-answered | intent |
| D-3 | How the ticket is split | #1676 keeps the judging step, the history, the tracker check and the defects. #1718 gets AC-17 and AC-18. #1719 gets AC-19, AC-20 and AC-21. AC-24 holds in each. Departs from the ticket's Scope: it had "More detectors: reviews that do not converge, findings dropped from a verdict, false completion claims, repeated operator corrections, and decisions that the record does not carry" in this ticket. | user-delegated | intent |
| D-4 | How a ruling gets into the report | The script runs twice. The first run writes the digests and `candidates.json`. The session writes its rulings to `rulings.json`. The second run checks them and writes `report.md` and the history. No model writes in the report file. When no problem needs a ruling, the first run also writes the report. | user-delegated | intent |
| D-5 | The script's command line | `sweep.mjs [days]` sweeps. `sweep.mjs report <sweep folder>` writes the report. Inputs: days (optional, 7 by default), or the word `report` and the folder of the newest sweep (both required). Outputs: the first form prints the report's path when it wrote one, else the path of `candidates.json`, and then up to 10 digest paths. The second form prints the report's path. Errors: 0 on success, 1 when a needed file cannot be read, parsed or written, 2 on a wrong argument or a folder that is not the newest sweep, 3 with no transcript directory, 4 when a ruling is missing or not valid. On 2, 3 and 4 no report and no history is written. On 4 it names each problem and the reason. | user-delegated | intent |
| D-6 | The shape of `rulings.json` | One JSON array in the sweep folder, one object for each ruling. Inputs: problem (id, required), status (`open`, `expected`, `noise`, `ticketed` or `fixed`, required), basis (`measured` or `inferred`, required), cause (text, required), issue (a number, required with `ticketed`, else optional). Outputs: each ruling goes to the report and the history. Errors: exit 4 for an id that is neither in this sweep nor in the history, two rulings for one id, a value outside these lists, an empty cause, or a problem that needs a ruling and has none. A file that does not exist counts as an empty list. | user-delegated | intent |
| D-7 | What one problem is | A group of hits with one key, made by the script. A denial's key is its reason and its command shape, with no mark for a compound command. A blind-prompt key is the review kind, `pass1` or `plain`. The id is `p-` and the first 8 hex digits of the SHA-256 of the key before its names are masked. Secrets and paths in the key are replaced before that. Hits with one id are one problem. Real and benchmark hits are in one problem and are counted apart. Changed in build: the id was made from the masked key, and it changed when a later sweep learned a name such as `npm`. | user-delegated | intent |
| D-8 | What a candidate shows the model | Its id, key, mark, counts, and up to 2 examples. An example has the pointer, the tool call, its result and the session's next text or call. Each part is masked first and then cut at 300 characters. For a blind prompt, the example shows the file headers of the record or plan files. | user-delegated | intent |
| D-9 | Which problems need a ruling in a sweep | One with no ruling yet, one that is back, and one with status `expected` or `noise` that has grown. Every other problem keeps its last ruling, and the report shows that ruling and its date. So each sweep asks only for what changed. | user-delegated | intent |
| D-10 | What the statuses mean, and who sets them | `open` is a real problem. `expected` works as designed. `noise` means that the detector was wrong. The session sets these three by its own judgment. It sets `ticketed` or `fixed` only when the user says so. The user can change a status later in the chat, also of a problem with no hit in this sweep. The session then edits `rulings.json` of the newest sweep and runs the report again. | user-delegated | intent |
| D-11 | When a problem has grown | When this sweep finds more hits than the sweep that last ruled on it, and at least one of them is not in the history. When the sweep of the ruling had no hit of the problem, the last sweep before it that had one gives the old number. When this period is longer, the old number is first multiplied by the ratio of the two periods. A shorter period does not lower the old number. Changed in build: a ruling in a sweep with no hit, or with few, did not hold for the old hits that a longer period finds again. | user-delegated | intent |
| D-12 | When a problem is back | When its status is `fixed` and at least one hit is later than the fix. The fix date is the closing date of its issue, else the time when the status first became `fixed`. Older hits of a fixed problem are only counted. A `ticketed` problem becomes `fixed` when its issue is closed as completed. An issue closed as not planned changes nothing. | user-delegated | intent |
| D-13 | How hits are counted over sweeps | By pointer: session id, agent id and line. The history keeps each pointer with its time, and a pointer counts once, whatever the periods are. For each sweep it keeps the hits found and the hits that were new. A second report of the same sweep replaces its numbers. A problem is seen before when an earlier sweep has it in the history. | user-delegated | intent |
| D-14 | Where the history is, and what it holds | `second-shift/sweeps/history.json`, with mode 600, beside `key.json`. It holds detector names, keys, statuses, causes, issue numbers, counts, dates and pointers, and no excerpt. In a key, a stand-in becomes `[name]`. The key is only for the reader, because the id tells problems apart (D-7), and each sweep writes it again with the names known by then. The first word of a command stays readable when it is one of the tools whose subcommand is in the shape, such as `npm` or `docker`. A history that does not parse stops the sweep with exit 1. Changed in build: a name that a later sweep learned changed the key, and `npm test` and `pnpm test` then read the same. | user-delegated | intent |
| D-15 | How a path or a name stays out of the history | The script masks each key and each cause as it masks a digest, with every name of `key.json`. Then each word that holds a slash or a backslash becomes `[path]`. A second-shift command such as `/dev-pipeline:run` stays. The promise ends where the masking of the digests ends. A file name with no slash is not a path here. Departs from AC-23: it said "The history holds no secret, no consumer name and no file path" with no limit. | user-delegated | intent |
| D-16 | Which tracker references are checked | The issue number of each problem that the report lists. It is always an issue of `manoldonev/second-shift`. The script runs `gh issue view` with a limit of 10 seconds for each number, and only reads. The report says open, closed, closed as not planned, or "state not read". The sweep does not know the repo of a `ticket-N` stand-in, so the report prints `[ticket]` in its place. Every reference in the report then has a state. | user-delegated | intent |
| D-17 | What does not count as the operator's words | A queued message that starts with `<agent-message`, `<cross-session-message` or `[Cross-session`. A line whose `promptSource` is `sdk` or `system`. A line whose `origin` is not human, as today. Text that an agent sends in another form still counts. Only the list of the operator's words changes. The first prompt of a session is still read when a script sent it, because the check for a decision record in a blind prompt reads it. | user-delegated | intent |
| D-18 | Whether a queued message says who sent it | No. Its line has no `origin`, so its opening words must tell. run: `python3 -I origin.py` → 171 queued messages of other agents or sessions on one machine, 0 with an `origin` field | codebase-derived | fact |
| D-19 | How a prompt of a script is known | By `promptSource: "sdk"`, which `claude -p` writes. run: `python3 -I raw2.py` → 477 lines with `sdk`, all of them from the entrypoint `sdk-cli` | codebase-derived | fact |
| D-20 | Which everyday words are never masked as names | The eight that the operator named: `use`, `read`, `src`, `plugins`, `skills`, `text`, `set` and `node_modules`. The rule is where a name is registered, so an old entry in `key.json` has no effect. A repo or an organization with one of these names stays readable, also in a path. | user-delegated | intent |
| D-21 | When `PASS` is not a password | When `PASS` in capitals starts a line and a colon follows. Spaces before it are allowed. Every other form, such as `pass:`, `Pass:` and `SMTP_PASS=`, is masked as today. The operator gave this form in https://github.com/manoldonev/second-shift/issues/1676#issuecomment-8065184452 | ticket-sourced | intent |
| D-22 | A nested repo name after `-R` or `--repo` | Each part of the path is a name to mask, as in a web link. The last part is the repo and the parts before it are organizations. This holds after `--repo`, and after `-R` only in a call of `gh` or `glab`. After `-R` in any other command, such as `cp -R src/a/b`, the words are file paths and register no name. No other masking rule is added. Changed after the second review: the rule read the file path after `cp -R` as a repo. | user-delegated | intent |
| D-23 | Whether a denial names the part that was refused | It does not. The result names the rule's source and repeats the whole command. run: `python3 -I raw.py` → the fields of `permissionDecision` are `decision`, `reasonCode`, `reasonType`, `ruleSource` and `source`, with no field for the part | codebase-derived | fact |
| D-24 | The command shape of a refused command with more than one part | One small closed rule, and no shell parser. The script blanks here-documents and quoted text, and splits the rest at `;`, `&`, a pipe, `(`, `)`, a backquote and a new line. From the start of each piece it removes shell keywords and assignments. A piece counts when its next word looks like a program: letters, digits, `.`, `_`, `-` and `/`, with a letter, `.` or `/` first, and not on a short closed list of words that do no work, such as `cd` and `echo`. For a reason that starts with `rule:`, the group is the first piece that is `rm`, or `git` with `merge`, `reset`, `rebase`, `clean`, `branch`, `stash`, `checkout`, `restore` or `push`. Else it is the first piece that counts. Else it is `other`. A form that this rule does not name can get another group. That is an accepted limit and not a defect: the group only sorts, and the example shows the whole command. The script states the limit in one sentence. Changed after the second review: two reviews in a row found a shell form that the parser grouped wrongly, and each fix made it longer. | user-delegated | intent |
| D-25 | The list to read first | Up to 5 real sessions that `run.sh` started, and up to 5 other real sessions, each in its own table. Hits, tool errors and interrupts order each table, as today. A free place goes to the other table, and then to benchmark sessions. The command prints the digests in the report's order. | user-delegated | intent |
| D-26 | What the session reads and writes | It reads `candidates.json`, the printed digests and then the report. It writes only `rulings.json`. It rules in its own context, with no other agent. The other rules of the skill stay: it opens no transcript, no `key.json` and no `history.json`, and it files nothing. | user-delegated | intent |
| D-27 | What the report lists | A table of the problems with a hit in this sweep, and of those that `rulings.json` names. It gives the id, mark, status, basis, cause, counts, issue state and up to 3 pointers. A problem that is `expected` or `noise` and has not grown, or `fixed` with only older hits, is not in the table. One line gives the number of such problems for each status. Another line gives the number of `open` and `ticketed` problems with no hit in this sweep. The coverage and the sessions by start stay. | user-delegated | intent |
| D-28 | A test for AC-41, the privacy text | None. It is only docs. The review reads the text against what the script does. | user-delegated | intent |
| D-29 | The layout of the files that only the script reads | Parked under OR-1. Owner: the build. | deferred | open |
| D-30 | The one interrupt that a sweep seemed to miss | It missed none, so nothing changes in how interrupts are counted. The second hit of the raw count is a line of type `api-request-blob`, a stored copy of a request that repeats the interrupt. run: `node ps.mjs` → that line has the fields `type`, `sessionId`, `hash` and `message`, and no time and no `uuid` | codebase-derived | fact |
| D-31 | The fix date of a problem that came back and is ruled `fixed` again with no closed issue | The time of the new ruling. A second report of the same sweep does not move it, unless the ruling no longer names the issue that the last ruling named (D-33). With an issue that is closed as completed, its closing date stays the fix date, so the problem stays back until the ruling names another issue or none (D-33). Added in build: D-12 gives only the time when the status first became `fixed`, and with that time a second fix has no effect. | user-delegated | intent |
| D-32 | Whether a command inside `$( )`, backquotes or `( )` is a part of its own | It gets no rule of its own. D-24 splits at brackets and backquotes, and does not look into quoted text. So `OUT="$(gh pr list)"` alone is in the group `other`. Changed after the second review: the special cases for these forms were most of the parser. | user-delegated | intent |
| D-33 | The issue of a problem when a new ruling does not name one | The problem keeps its recorded issue, in the history and in the report. A ruling with `issue: null` removes it, for an issue that was wrong. The closing date of an issue is the fix date only when the last ruling named that issue. When a `fixed` ruling stops naming it, also in the same sweep, the fix date is the time of that ruling, or the closing date of the issue that it names instead. The earlier cause is replaced, as D-6 says, and stays in the earlier report. Added in build: a problem that came back lost the number of the issue whose fix did not hold. This adds one stored field in the history, `issueNamed`, and the meaning of `null`. | user-delegated | intent |

Options weighed:

- D-1: (a) a script finds and a model rules — costs tokens for each sweep; (b) every detector decides by rule — several questions have no rule that a script can apply. The operator (user-answered) chose (a) because several detectors are not deterministic.
- D-2: (a) a local history on each machine — nothing is shared between machines; (b) No new mechanism: compare two reports by hand — loses what is new and what came back. The operator (user-answered) chose (a) because a sweep must say what is new and what came back.
- D-3: (a) three slices, the base first, then the run logs, then the free text — two more runs; (b) one ticket — a judging step, a history, five detectors, a log reader and five defects do not fit one session of 90 minutes; (c) the defects as their own slice — a thin slice, and the judge reads poor digests until it lands. The agent (user-delegated) chose (a) because each slice works on its own and both later ones need the first.
- D-4: (a) two runs of one script with a rulings file between them — a session that stops early leaves no report; (b) the model edits the report — its text varies and has no test; (c) No new mechanism: `plugins/audit-toolkit/skills/sweep/SKILL.md:19` lets the session explain in the chat, run: `grep -c 'Explain in the chat' plugins/audit-toolkit/skills/sweep/SKILL.md` → 1 — loses the ruling after the chat ends. The agent (user-delegated) chose (a) because the script can then refuse a candidate with no ruling.
- D-5: (a) a second form of the same script — one more argument to check; (b) a second script — it needs the same masking and key code. No new mechanism: in the question text — loses the check of the rulings. The agent (user-delegated) chose (a) because both forms share the masking.
- D-6: (a) refuse the whole file when one ruling is missing — the session must finish the list; (b) write the report and count the unruled ones — a candidate can stay without a ruling for ever. The agent (user-delegated) chose (a) because AC-14 allows no candidate without a ruling.
- D-7: (a) an id from the key before its names are masked — the history holds a short hash that a name went into, and a guessed name can be checked against it; (b) an id from the masked key — it changes when a sweep learns a name; (c) an id from a key where each unknown program is `[name]` — unrelated commands share one ruling; (d) a name that the model gives — it changes between sweeps, so AC-15 fails at random. The build chose (a) because the same hit must get the same problem in each sweep, and the real names already stand in `key.json` beside the history.
- D-8: (a) 2 examples of at most 900 characters — a rare case in a large group is not shown; (b) every hit — hundreds of excerpts go to Claude; (c) No new mechanism: only the digest at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:497` — loses the command, because a digest holds only the refusal text of a denial. The agent (user-delegated) chose (a) because it shows the cause at a small cost.
- D-9: (a) only new, back and grown problems — an old cause can go stale; (b) every problem in every sweep — the same rulings are paid for again. The agent (user-delegated) chose (a) because a later sweep then costs little.
- D-10: (a) the session sets three statuses and the user two — the script cannot check who decided; (b) the user sets every status — dozens of questions after the first sweep; (c) a third command to set a status — one more form to test. The agent (user-delegated) chose (a) because the report still counts the quiet problems, and the user can change a status.
- D-11: (a) more hits than at the last ruling, scaled to the period, with at least one new hit — a small rise is reported once, and the new ruling raises the number; (b) the same without the new hit — old hits that a longer period finds again ask for a ruling; (c) more hits than the history holds in all — a problem that was seen for months can never grow; (d) more than double — hides a slow rise; (e) any new hit — steady noise comes back in each sweep. The build chose (a) because it is what AC-15 says, and old hits are no growth.
- D-12: (a) compare the time of a hit with the fix — a machine that has not updated yet can show a problem as back; (b) absent from one sweep means fixed — a quiet week looks like a fix. The agent (user-delegated) chose (a) because an old hit in a longer period is not a return.
- D-13: (a) keep the pointer of each hit — the file grows with each new hit; (b) keep only totals — two periods that overlap count a hit twice. The agent (user-delegated) chose (a) because it covers both the same window and an overlap.
- D-14: (a) one JSON file beside the key file — a lost file starts the memory again; (b) the statuses inside `key.json` — the session may not read that file, and it holds real names. No new mechanism: none found — search `grep -n history plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` finds no store. The agent (user-delegated) chose (a) because it follows how the key file is kept. For the key in it: (a) write it again in each sweep — a key can lose a word that was readable; (b) keep the first one — a consumer name that a later sweep learns stays in the history. The build chose (a) because AC-23 allows no consumer name.
- D-15: (a) mask, then replace each word with a slash — harmless words such as `and/or` go too; (b) a pattern for each kind of path — it has no end. The agent (user-delegated) chose (a) because it is one closed rule.
- D-16: (a) issues of second-shift only — a ticket in another repo cannot be linked; (b) any repo or tracker — a consumer name must be stored, and Jira cannot be read by a script; (c) No new mechanism: show the number alone — loses open or closed. The agent (user-delegated) chose (a) because a problem of a second-shift skill is filed in second-shift.
- D-17: (a) three opening words and the `promptSource` field — a new form needs a new entry; (b) drop each queued message — the operator's own queued words are lost. The agent (user-delegated) chose (a) because the lines hold these marks today.
- D-20: (a) exactly the eight named words — another everyday word can still be masked; (b) a dictionary — a repo with an ordinary name is readable everywhere; (c) No new mechanism: the list of common words at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:40` — loses the folder names in paths, where they are masked now. The agent (user-delegated) chose (a) because the list is closed.
- D-22: (a) `-R` only in a call of `gh` or `glab` — another tool with a repo after `-R` is missed; (b) `-R` in every command — `cp -R src/a/b` masks everyday words in each later digest. The agent (user-delegated) chose (a) because these two tools take a repo there.
- D-24: (a) a closed rule with a stated limit — a rare form gets another group; (b) a parser for shell syntax — each review finds one more form that it gets wrong; (c) No new mechanism: the first word of the command, as today — most compound commands then read `cd`. The agent (user-delegated) chose (a) because the example shows the whole command, so a wrong group costs one odd row.
- D-25: (a) two tables of 5 — a list holds fewer of each kind; (b) one list with a higher weight for runs — the weight is a guess; (c) two lists of 10 — twice the digests go to Claude. The agent (user-delegated) chose (a) because the limit of 10 digests stays.
- D-26: (a) the session rules by itself — a long first list fills its context; (b) one agent for each group — more tokens, and each agent needs the rules. The agent (user-delegated) chose (a) because only the first sweep has a long list.
- D-27: (a) a table of this sweep's problems, and a count of the quiet ones — the ids of quiet problems are only in the history; (b) one line for each quiet problem — a known noise is then reported each time, against AC-15; (c) every problem of the history — the report and the calls to GitHub grow for ever. The agent (user-delegated) chose (a) because it is what AC-15 says and the count stays visible.
- D-28: (a) no test — the text can drift from the behavior; (b) a test that reads the text — proves only that the words are there. The agent (user-delegated) chose (a) because the behavior behind the text has its own tests.
- D-31: (a) the time of the new ruling — a hit between the real fix and the ruling is not shown as back; (b) keep the first time — each later sweep with the old hits asks for the same ruling again. The build (user-delegated) chose (a) because the user's second fix must count.
- D-32: (a) no rule of its own — a command in double quotes reads `other`; (b) a part of its own, last when it is in double quotes — needs a parser that tracks nested quotes. The agent (user-delegated) chose (a) because D-24 accepts the limit.
- D-33: (a) keep the issue, and store whether the last ruling named it — one more field in the history; (b) keep the issue with no new field — its old closing date then undoes a later `fixed` ruling, and the problem is back in each sweep; (c) show the issue in the candidate and let the session repeat it — a session that forgets it still loses the number; (d) No new mechanism: the `issue` field at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:735` is removed when a ruling names none — loses which fix did not hold. For a wrong issue: (a) `null` removes it — a session that writes `null` by habit loses the number; (b) no way to remove it — a wrong number stays for ever. The build chose (a) because the sweep must remember the issue, and a second fix must still count.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The field names in `candidates.json` and `history.json`, and the wording of the report | reversible-default-and-flag |

OR-1 default: the build chooses the names and the layout. Each file starts with a version number. `candidates.json` also holds what the second run needs for the coverage and the lists of the report. The intake session chose this default. A change costs little, because only the script writes these files, and the two later slices are not built yet.

## Test intent

ACs: AC-14 AC-15 AC-16 AC-22 AC-23 AC-24 AC-36 AC-37 AC-38 AC-39 AC-40 AC-41

AC-14: a sweep with a denial writes candidates.json with its session, line and masked example, and no report. The report run exits 4 and names the problem when its ruling is missing or its basis is neither measured nor inferred. With a full rulings file, the report shows the problem with its ruling and its basis
AC-15: a problem is new in the first sweep and seen before in the next. After status fixed, a later hit makes it back and an older hit does not. A problem ruled noise needs no new ruling with the same number of hits, and needs one with more. Until then the report counts it and does not list it. A period twice as long with twice the hits is not growth
AC-16: two sweeps of the same window, and two sweeps of windows that overlap, give each hit one count in the history. A second report run of one sweep changes no count
AC-22: with a fake gh, the report shows open for an open issue and closed for a closed one. A ticketed problem whose issue is closed as completed becomes fixed. When gh fails, the report says that the state was not read, and the report is still written. A ticket stand-in in a cause reads [ticket] in the report
AC-23: a cause and a command shape that hold a planted secret, a known repo name and a path leave none of them in history.json, and the command /dev-pipeline:run stays
AC-24: each rule of D-7, D-11, D-12, D-14, D-15, D-16, D-17, D-20, D-21, D-22, D-24 and D-25 has its own fixture case, which fails when that rule is removed
AC-36: a queued agent message, a queued message of another session and a prompt with promptSource sdk are not in the operator's words of the digest, and a message that the operator typed or queued is. A blind prompt with promptSource sdk that holds the diff of a decision record is still a candidate
AC-37: src, plugins, skills and node_modules in a link or a folder name stay readable, also when key.json already holds them. A line that starts with PASS: stays, and a value after pass: is masked
AC-38: after gh -R group/subgroup/repo, glab -R with the same path, and --repo with the same path, none of the three names is in the digest or the candidates. After cp -R src/components/error the three words stay readable
AC-39: a refused `cd x && rm -rf y` under a deny rule is in the group rm. A refused `X=1; cd y; jq .` is in the group jq. A rm after do in a loop is in the group rm. A quoted rm is not a part
AC-40: with 6 real sessions started by run.sh, 9 other real ones and a benchmark, the report lists 5 and 5 in two tables. With only 2 started by run.sh, the other table has 8 of the 9. The benchmark is listed only when a place is free
AC-41: exempt — the privacy text is only docs, and no test can prove it (D-28)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The script's command line and exit codes | contract (D-5) |
| S-2 | `rulings.json`, which the session writes | contract (D-6) |
| S-3 | `candidates.json`, which the session reads | decided (D-8) |
| S-4 | `history.json` | decided (D-14) |
| S-5 | The report's problem table and quiet counts | decided (D-27) |
| S-6 | The report's lists to read first | decided (D-25) |
| S-7 | A sweep where nothing needs a ruling | decided (D-4) |
| S-8 | A sweep that matches no session | decided (D-4) |
| S-9 | GitHub cannot be read | decided (D-16) |
| S-10 | A history file that does not parse | decided (D-14) |
| S-11 | The skill's steps and rules | decided (D-26) |
| S-12 | A user who changes a status after the sweep | decided (D-10) |
| S-13 | The privacy doc | decided (D-28) |
| S-14 | The plugin's descriptions in the manifest, marketplace and README | decided (D-26) |
| S-15 | The two detectors of the run logs | out-of-scope — #1718 builds them. |
| S-16 | The three detectors of free text | out-of-scope — #1718 builds them. |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/committed-config-selftest.sh`

## Intake steps

Requirements: the ticket body as written, with its three comments. spec-reviewer: blocked, on the path of a ruling, the identity of a problem, the run logs and the defects that no criterion named. The operator had delegated these choices, and this record and AC-36 to AC-41 settle them. The implementability probe found 4 guess-points and no missing criterion. The agent settled the 4 in D-6, D-7, D-24 and D-27.

Split: split of #1676 into #1676, #1718 and #1719 (sequential). This receipt is for #1676. The other two get their own intake after this one is built. #1677 needs only #1676.

Explore: done. Read the sweep, its suite, the run logs, `run.sh`, `verdict-join.sh`, the privacy doc and one real sweep. Ran a changed copy of the script and counting scripts on the transcripts of one machine.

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
