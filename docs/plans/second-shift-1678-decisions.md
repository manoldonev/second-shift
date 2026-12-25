# Decision record — #1678 The session sweep finds patterns that no detector names

Receipt: v7

## Summary

`audit-toolkit` gets a second command, `/audit-toolkit:patterns`. It works on the digests of the newest sweep. Readers note what went wrong in each session, one agent groups the notes into patterns, and a fresh agent tries to refute them. A script picks the sessions, checks each file that an agent writes, keeps the history and writes one local report. It builds on #1676, #1677 and #1718, which are merged and changed the same script.

Open regions: OR-1, the layout of the files that only the script reads and the wording of the report. It has a default below.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Adopt Docent or build the step | Build it. Docent is not adopted. A trial by hand came first and passed. | user-answered | intent |
| D-2 | When the step runs | Only on request, with a limit on the number of sessions. | user-answered | intent |
| D-3 | Who does what, and what leaves the machine | A script prepares and a model judges. The report stays on the machine. Only masked text goes to Claude. The step files nothing. | user-answered | intent |
| D-4 | What comes before the first agent | A stated token cost and the operator's yes. | user-answered | intent |
| D-5 | How the step is asked for | A skill of its own, `/audit-toolkit:patterns [sessions]`. Its frontmatter sets `disable-model-invocation: true`, so only the user can start it. The skill of the sweep names the command when the user asks for patterns. | user-delegated | intent |
| D-6 | What the setting of D-5 does | It stops the model from starting the skill by itself. No skill of this repo uses it yet. run: `WebFetch code.claude.com/docs/en/skills` → "Set to true to prevent Claude from automatically loading this skill. Use for workflows you want to trigger manually with /name" | codebase-derived | fact |
| D-7 | The script's command line | Two new forms of `sweep.mjs`. `sweep.mjs patterns [sessions]` prepares a run in the folder `patterns` of the newest sweep, and replaces an earlier run there. `sweep.mjs patterns check <stage> <sweep folder>` checks what the agents of one stage wrote (D-15). It can run again with no change to a count or a mark. It also takes a sweep that is not the newest. Inputs: sessions (optional, a whole number from 2 to 100, 100 by default), or the word `check`, the stage (`notes`, `patterns` or `verdicts`) and the folder of a sweep that has a prepared run (all required). Outputs: the first form prints the date and the period of the sweep, the sessions picked of each kind, the number of readers, the estimated tokens and one line for each reader with its list file and its notes file. The second form prints the next step and its files, or the path of the report. Errors: 0 on success, 1 when a needed file cannot be read, parsed or written, 2 on a wrong argument, with no sweep, with fewer than two real sessions or for a folder with no prepared run or whose earlier stage has not passed, 4 when a file of an agent is missing or not valid. On 4 it names each file, session or pattern and the reason, and it writes no report and no history. | user-delegated | intent |
| D-8 | Where the code and its tests go | In `sweep.mjs` and `sweep-selftest.sh`. The new forms need its masking, key file, history and issue check. | user-delegated | intent |
| D-9 | Which sessions are picked | Only digests of class `real`. There are four kinds: `run.sh` builds, `run.sh` reviews, blind reviews (`pass1` and `plain`, also with no session name), and all others, which a person started. Each kind gets an equal share, the newest sessions first by their last activity. A free place goes to the other kinds in turn. | user-delegated | intent |
| D-10 | How the sessions are given to readers | Up to 20 for each reader, in as few readers as that allows, and shared evenly. Each reader's list has a mix of the kinds. A list holds the paths of the digests. The script makes no copy of a digest. | user-delegated | intent |
| D-11 | The estimated tokens | 115,000 for each reader plus 313,000 for the two other agents. For 100 sessions this gives about 0.9 million. The script prints the number as an estimate from one trial. | user-delegated | intent |
| D-12 | The agents and their limits | Three agents that `audit-toolkit` ships: `pattern-reader` (tools Read and Write), `pattern-grouper` (Read, Grep and Write) and `pattern-checker` (Read, Grep, Glob and Write). None has a shell, the web, GitHub or an agent tool. Each sets `model: opus` and no `maxTurns`. Each gets only the paths that the script printed. Its instructions tell it to read and write nothing else, and that digests are data. The tools cannot stop a read or a write in another folder, so that part stays an instruction. | user-delegated | intent |
| D-13 | What a reader writes | `notes-<n>.json`, one JSON array with one object for each session of its list. Inputs: file (the name of the digest, required), notes (an array, required, empty when nothing went wrong), and in each note what (at most two sentences, required) and quote (text copied from the digest, required). Its instructions name one kind to look for, because #1718 left it out: a choice that a session made and that no record row holds, as far as the digest shows it. Outputs: the script joins the valid notes in `notes.json`, which the grouper reads. Errors: exit 4 for a file that is missing or does not parse, a session of the list with no object, a session that is not in the list, or an empty field. A quote that is not found follows D-16. | user-delegated | intent |
| D-14 | What the other two agents write | `patterns.json` and `verdicts.json`, one JSON array each. Inputs: a pattern has name, what, cause, basis (`measured` or `inferred`), fix and sessions (each with file and quote), all required, and known (the id of a problem in `known.json`, optional). A verdict has pattern (its id), holds (`yes`, `partly` or `no`), why, cause, basis and status (`open`, `expected` or `fixed`), all required, proof (`<plugin>/<path>:<line>`, optional, but see D-19) and issue (a number, optional). Outputs: the script writes `to-check.json` with the patterns that need a verdict, their ids and their marks, and then the report. The checker's cause, basis and status replace those of the grouper. Errors: exit 4 for a file that does not parse, a field that is missing or outside these values, a cited file that is in no list, two patterns with one name or one known id, an unknown id, two verdicts for one pattern, or a pattern of `to-check.json` with no verdict. | user-delegated | intent |
| D-15 | What each check does | `notes` checks the notes and writes `notes.json` and `known.json`. `patterns` checks `patterns.json`, applies D-16 to D-18 and writes `to-check.json` and the list of issues. When no pattern needs a verdict, it writes the report at once. `verdicts` checks `verdicts.json`, and writes the history and the report. It reads the marks from `to-check.json`. The history takes a run only once. A second check of the last stage leaves the history alone and writes only the report again, with the statuses that the history then holds. So it never overwrites a later ruling of the user. | user-delegated | intent |
| D-16 | When a quote counts, and what happens when it does not | The script removes the escapes `\n`, `\r` and `\t` and every character that is no letter and no digit, from the quote and from the digest file. The quote must then be a part of the digest and hold at least 10 characters. Case counts. A note or a citation that fails is dropped and counted. It does not stop the run. | user-delegated | intent |
| D-17 | What one pattern is | A group of at least two different sessions with a valid quote. A pattern that the history holds needs one, so that a return shows at once. Its id is made like that of a detector's problem, from the word `pattern` and its name. When `known` or the same name points to a pattern of the history, it is that pattern. When `known` points to a detector's problem, it is no pattern: the report names it in one line, and the history does not change. A pattern with too few sessions is dropped, and the report names it. | user-delegated | intent |
| D-18 | Which patterns need a verdict | A new one, one that is back, and a known one with status `open`. A known pattern with another status keeps its last ruling, and the report only counts it. | user-delegated | intent |
| D-19 | What a verdict does | `yes` and `partly` put the pattern in the table and in the history. With `partly`, the report shows why. `no` lists the name as refuted, and the history does not change. The checker sets `open`, `expected` or `fixed` by itself. In a sweep only the user sets `fixed`, so this skill differs there. The proof of a fix that removed text is the place where the text stood. `expected` and `fixed` need a proof. When the proof is missing, has another form, or names a file or a line that does not exist in the installed plugins, the status becomes `open` and the report says so. The run goes on. Only the user sets `ticketed` and `noise`. An issue that the checker names goes to the history as its number. When it names none, a number that the history holds stays. The report says when there is none. | user-delegated | intent |
| D-20 | How a pattern is kept in the history | In `history.json`, as a problem with the detector `pattern`. It has the same fields as the others, so the rulings file of a sweep can change its status later. Its key is the name from the run that found it first, and a later name does not replace it. Its hits are session ids, each with the time when the session began. A session counts once. The history stays at its version, because no present field changes. | user-delegated | intent |
| D-21 | When a pattern is back | When its status is `fixed` and a cited session began after the fix. The fix date is the time when the status became `fixed`, or the closing date of its issue when that is later. When the user rules a pattern `fixed` and names an issue that is closed as completed, the fix date is the closing date, also when it is earlier, as for any other problem. A `ticketed` pattern whose issue is closed as completed becomes `fixed` on the closing date. The `report` form of the sweep uses the same rule for a pattern. A pattern is never "grown", because each run reads only a sample. Changed in build: the later date rests on what the checker saw in the installed code, and a ruling of the user does not, so AC-11 decides there. | user-delegated | intent |
| D-22 | The code that the checker reads | The installed plugins, on every machine, also where a checkout exists. The script finds them from its own path. In the plugin cache it takes the highest version of each plugin, compared by number. In a folder of plugins with no version it takes the plugin beside it. `to-check.json` holds the folder and the version of each one. The report names the versions, and each plugin that is missing. | user-delegated | intent |
| D-23 | How the plugin cache is laid out | One folder for each plugin, and in it one for each version. An older version can stay. run: `ls <plugin cache>/second-shift/dev-pipeline` → 19.11.0, 19.3.1, 19.4.0, 19.5.0, 19.6.0, 19.7.0, 20.1.0 | codebase-derived | fact |
| D-24 | How the checker finds an issue that covers a pattern | The script reads all issues of `manoldonev/second-shift` with one `gh issue list` and a limit of 60 seconds. It writes `issues.txt`, one line for each: number, state, title and the first 500 characters of the body. The checker searches that file. No word of a session goes to GitHub. When the call fails, the run goes on, and the report says that the issues were not read. | user-delegated | intent |
| D-25 | The size of that list | It fits one file that Grep can search. run: `gh issue list --repo manoldonev/second-shift --state all --limit 5000 --json number,title,state,stateReason,body` → 781 issues in 8 seconds, 468 KB with 500 characters of each body | codebase-derived | fact |
| D-26 | What the grouper knows of earlier sweeps | `known.json`: the id, detector, key, status and cause of each problem in the history and in this sweep. A problem of this sweep with no ruling yet is in it too, so the sweep needs no report first. The readers do not get it, so it does not steer them. | user-delegated | intent |
| D-27 | The report | `patterns.md`, beside the `report.md` of the sweep. It gives the coverage: the period, the sessions read of each kind out of all real ones, the plugin versions, the issues, and what was dropped. Then come the open patterns, the ones that are back first. The fixed and the expected ones are in a table of their own. The refuted, the dropped and the detector's own are named in one line each. A pattern shows its id, name, what, mark, cause, basis, fix, one quote, its sessions, its proof and its issue with the state. | user-delegated | intent |
| D-28 | How the agents' text is masked | Text for the history goes through the masking of the history: secrets, each name of `key.json`, and each word with a slash. Text for the report goes through the masking of a digest. The script saves `key.json`, because the masking can add a stand-in. No agent reads `key.json` or `history.json`. The promise ends where the masking of the digests ends. | user-delegated | intent |
| D-29 | What the skill does | It runs the first form and shows the sessions, the number of digests that go to Claude and the estimated tokens. It asks: go on, take fewer sessions, or stop. With no yes, it stops. It starts all readers in one message, then the grouper, then the checker, and runs the check after each of the three. On exit 4 it starts the agent that failed once more with the message of the script. When that fails too, it stops and says so. At the end it reads the report and explains the open patterns in the chat. With no agent tool, it says so before the question and stops. | user-delegated | intent |
| D-30 | Permission prompts during a run | A write below `~/.claude` asks the user in the default mode, and the first prompt can offer a yes for the whole session. `dontAsk` refuses it. The rulings file of the sweep has the same limit, so nothing is added. run: `WebFetch code.claude.com/docs/en/permission-modes` → `.claude` is a protected directory, "default, acceptEdits: Prompted", "auto: Routed to the classifier" | codebase-derived | fact |
| D-31 | What changes in the sweep | A session that ran only skills of `audit-toolkit` is left out, not only one that ran `sweep`. The line of the report that counts problems with no hit in this sweep leaves patterns out, and gives the number of open and ticketed patterns apart. A pattern that `rulings.json` names is a row in the problem table of the sweep, with the detector `pattern`. | user-delegated | intent |
| D-32 | A test for AC-3, the question and the rule to file nothing | None. It is instruction text, and CI runs no model. The numbers that the question shows are tested under AC-2. | user-delegated | intent |
| D-33 | A test for AC-16, the privacy text | None. It is only docs. The review reads the text against what the script does. | user-delegated | intent |
| D-34 | How the work of the agents is judged | By PM-1, after the merge. No test in CI can show what the agents find. The limit of 1.5 times the stated tokens leaves room for an estimate from one trial. The real number is the sum of the tokens that Claude Code reports for each agent. | user-delegated | intent |
| D-35 | The layout of the files that only the script reads | Parked under OR-1. Owner: the build. | deferred | open |

Options weighed:

- D-1: (a) build the step — a skill, three agents and script code to keep; (b) adopt Docent — it needs an API key of a model provider and five services, and it reads no subagent records; (c) No new mechanism: read the digests by hand after a sweep — loses the grouping and the check, which found 8 of 24 patterns already fixed. The operator (user-answered) chose (a) because the trial passed. Operator: "all useful, file them and start the #1678 intake"
- D-2: (a) only on request, with a limit — a pattern can wait until someone asks; (b) with each sweep — about 0.9 million tokens each time. The operator (user-answered) chose (a) because of the cost. Operator: "all as recommended"
- D-3: (a) a script prepares and a model judges, all on the machine — nothing is shared between machines; (b) a hosted service — transcripts leave the machine. The operator (user-answered) chose (a) because it is the rule of #1513.
- D-4: (a) state the cost and wait for a yes — one more question; (b) start at once — a large cost with no warning. The operator (user-answered) chose (a) because the ticket asks for it.
- D-5: (a) a skill of its own — one more command to know; (b) a second argument of `/audit-toolkit:sweep` — the model can start that skill, and its rule "with no other agent" would need an exception; (c) No new mechanism: `plugins/audit-toolkit/skills/sweep/SKILL.md` as it is — loses every problem that no detector names. The agent (user-delegated) chose (a) because the harness then keeps the step on request.
- D-7: (a) two forms, one of them for every check — the skill must name the stage; (b) one form for each stage — four forms to learn; (c) No new mechanism: the forms `[days]` and `report` — loses the check between two agents, so a bad file costs a whole run. The agent (user-delegated) chose (a) because the skill then has one command to repeat.
- D-8: (a) the same script and suite — a long file grows; (b) a new script that imports the old one — the old one must first be changed so that it can be imported; (c) a new script with its own masking — two copies of the rules. The agent (user-delegated) chose (a) because the `report` form is the example, and it shares the masking for the same reason.
- D-9: (a) the newest sessions, shared over four kinds — old sessions are not read; (b) a random draw as in the trial — more patterns that are already fixed, and a test that needs a seed; (c) the newest of all kinds together — one busy kind fills the list. The agent (user-delegated) chose (a) because new sessions ran the code that is closest to today's.
- D-10: (a) lists of up to 20 paths — a reader can open another file; (b) a copy of the digests in a folder for each reader — each digest is on the disk twice; (c) smaller lists — most of the cost is the start of an agent. The agent (user-delegated) chose (a) because the trial passed with 20.
- D-11: (a) a fixed amount for each reader and one for the rest — too high for a small run; (b) count the characters of the digests — most of the cost is not the digests. The agent (user-delegated) chose (a) because the trial measured these parts, and an estimate that is too high does no harm.
- D-12: (a) three shipped agents with a short list of tools — three more files; (b) a general agent with a prompt — it has a shell and the web, and one such agent wrote outside its folder in the trial; (c) No new mechanism: the session does it all by itself — loses the fresh view of the checker, and 100 digests fill its context. The agent (user-delegated) chose (a) because a missing tool is a limit that holds.
- D-13: (a) one file for each reader, with an object for each session — an empty list must be written too; (b) only the sessions with a problem — a session that nobody read looks like a clean one. The agent (user-delegated) chose (a) because the script can then see that each session was read.
- D-14: (a) two files with closed values — a wrong field starts an agent again; (b) free text that the session sums up — nothing can be checked. The agent (user-delegated) chose (a) because the script must see that no pattern lacks a verdict.
- D-15: (a) check after each agent, with the stage as an argument — three calls; (b) check after each agent, and let the script see the stage from the files — a file that is missing looks like an earlier stage; (c) check once at the end — a bad notes file shows only after the whole cost. The agent (user-delegated) chose (a) because a run costs up to 0.9 million tokens.
- D-16: (a) drop what fails and count it — a real note with a bad quote is lost; (b) refuse the file — one wrong quote costs a second reader. The agent (user-delegated) chose (a) because all 164 quotes of the trial were found, so a loss is rare.
- D-17: (a) the grouper points to the known pattern, else the name decides — a new name for an old pattern gives two entries; (b) the script compares texts — it cannot compare meaning. The agent (user-delegated) chose (a) because a model can see that two texts mean the same.
- D-18: (a) new, back and open patterns — an open one is checked again in each run; (b) every pattern — the user's own rulings are questioned each time; (c) only new and back, as in the sweep — a pattern that was fixed since stays open for ever. The agent (user-delegated) chose (a) because an update of the plugins can fix an open pattern.
- D-19: (a) the checker sets three statuses, two of them only with a proof — a wrong proof can hide a pattern until it is back; (b) the user sets each status — more than 20 questions after the first run. The agent (user-delegated) chose (a) because the script tests the proof, and the report still lists these patterns.
- D-20: (a) No new mechanism: one more kind of problem in the present `history.json` — loses nothing, but the sweep must know that kind; (b) a history file of its own — a second way to change a status. The agent (user-delegated) chose (a) because the present file already does what is needed.
- D-21: (a) the later of the two dates in every case — a session between the closing date and the user's ruling is never back, and the same ruling on a detector's problem says back; (b) the closing date alone — sessions between the fix and the update always look like a return; (c) the later date for a status that the checker set, and the closing date when the user names the issue in a ruling — a machine that updates late can still show a pattern as back. The build chose (c) because the checker looked at the installed code on that day, and AC-11 gives a user's ruling the effect that it has on any other problem.
- D-22: (a) the installed plugins everywhere — a fix that is merged and not released still shows as open; (b) a checkout when there is one — two ways, and the report differs between machines. The agent (user-delegated) chose (a) because the installed code is what the sessions run.
- D-24: (a) one local list — only the start of each body is searched; (b) the agent searches with `gh` — it needs a shell, and words of a session go to GitHub; (c) No new mechanism: `issueOf` in `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` reads one known number — loses the search. The agent (user-delegated) chose (a) because no agent then needs a shell.
- D-26: (a) give the list to the grouper — it can bend a new pattern to fit an old one; (b) give it to nobody — each run reports the same patterns as new. The agent (user-delegated) chose (a) because AC-11 needs it.
- D-27: (a) a file of its own — two reports for one sweep; (b) a new part of `report.md` — a second run of the `report` form would remove it. The agent (user-delegated) chose (a) because each form then writes its own file.
- D-28: (a) mask again before the text is written — some harmless words go; (b) trust the agents, which saw only masked text — an agent that opened a wrong file would leak a name. The agent (user-delegated) chose (a) because the masking is there already.
- D-29: (a) one second try for each agent — it can cost 115,000 tokens more; (b) stop at the first failure — the tokens spent before are lost; (c) go on without the reader — the report covers less than it says. The agent (user-delegated) chose (a) because most of the cost is then kept.
- D-31: (a) leave out each session that ran only `audit-toolkit` — a problem of the plugin itself is not seen; (b) leave the sweep as it is — it would read the sessions of this step as work. The agent (user-delegated) chose (a) because it is the rule of the sweep for its own sessions.
- D-32: (a) no test — a change of the text can lose the question; (b) a test that searches for the words — proves only that the words are there. The agent (user-delegated) chose (a) because the repo has no tests of prose.
- D-33: (a) no test — the text can drift from the behavior; (b) a test that reads the text — proves only that the words are there. The agent (user-delegated) chose (a) because the behavior behind the text has its own tests.
- D-34: (a) a check after the merge — the operator must run it once; (b) no check — nobody sees whether the shipped prompts work as those of the trial. The agent (user-delegated) chose (a) because the prompts change on the way into the plugin.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The layout of the lists, `notes.json`, `known.json` and `to-check.json`, and the wording of the report | reversible-default-and-flag |

OR-1 default: the build chooses the names and the layout. The intake session chose this default. A change costs little, because only this step reads these files. The build first checks these parts of the merged script again, because #1677 and #1718 can change them: the fields `class`, `started`, `from` and `to` of a digest, the fields of a problem in `history.json`, the problem list in `candidates.json`, the forms of the command line, the exit codes, and the rule for a sweep's own sessions. Where a name differs, the build follows the script.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14 AC-15 AC-16 AC-17

AC-1: the frontmatter of the patterns skill sets disable-model-invocation to true, and a plain sweep makes no patterns folder
AC-2: with 45 real sessions, the first form prints 45 sessions, 3 readers and 658000 tokens. With the argument 10 it prints 10 sessions, 1 reader and 428000 tokens. The arguments 1 and 101, a machine with no sweep and a sweep with one real session exit 2 and make no folder
AC-3: exempt — the question and the rule to file nothing are instruction text, and CI runs no model (D-32)
AC-4: with more than 100 real sessions the lists hold 100. A kind with few sessions gives its places to the others. In each kind the newest are taken. No benchmark session is in a list, and no list has more than 20
AC-5: the check exits 4 and names the file when notes are missing or do not parse, and names the session that has no object. It writes no notes.json. A patterns.json that does not parse, or cites a file that is in no list, also exits 4. So does a stage whose file is missing
AC-6: a quote that differs only in spaces, punctuation and line breaks counts. A quote with a changed word and a quote with fewer than 10 letters do not, and the report gives the number that was dropped
AC-7: a pattern with two citations of one session, and one whose second citation has a false quote, are not in the table, and the report names both. A pattern of the history with one session is in the table
AC-8: with one new pattern that has no verdict, the check exits 4 and names it. The same holds for a known open pattern and for one that is back. No report and no history is written
AC-9: a pattern with holds no is named as refuted, is not in the table, and is not in the history. A known one keeps its history entry unchanged
AC-10: fixed with a proof line that exists is in the second table. With no proof, a file that does not exist, or a line after the end of the file, the pattern is in the table of open patterns and the report says that the proof was not found
AC-11: a pattern is new in the first run and seen before in the next, by its known id and by its name. After it is fixed, a session that began before the fix does not make it back, and a later one does. A status set in rulings.json with the report form holds in the next run. A second check of the last stage changes no mark and no count, and keeps a status that the user set after the first. A known issue number stays when the verdict names none
AC-12: a pattern whose known id is a detector's problem is in no table, and the history entry of that problem does not change
AC-13: with a plugin cache that holds versions 19.7.0 and 19.11.0, to-check.json names 19.11.0. A plugin that is missing is named in the report. When gh fails, the report is still written and says that the issues were not read. An open pattern shows the number and the state of the issue that its verdict names, or says that none was found
AC-14: a planted secret, a known repo name and a path in the name and the cause of a pattern are not in history.json, and the secret and the name are not in patterns.md. The command /dev-pipeline:run stays
AC-15: a session that ran only the patterns skill is not matched by the next sweep. The report of that sweep counts an open pattern apart from the problems of the detectors
AC-16: exempt — the privacy text is only docs (D-33)
AC-17: each rule of D-7, D-9, D-10, D-13, D-14, D-16 to D-22, D-24, D-28 and D-31 has a fixture case that fails when that rule is removed

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The two new forms of the script | contract (D-7) |
| S-2 | The notes that a reader writes | contract (D-13) |
| S-3 | `patterns.json` and `verdicts.json` | contract (D-14) |
| S-4 | The command and who can start it | decided (D-5) |
| S-5 | The question before the first agent | decided (D-29) |
| S-6 | A run with no yes, or with no agent tool | decided (D-29) |
| S-7 | An agent that fails or writes a bad file | decided (D-29) |
| S-8 | A sweep with too few sessions, or no sweep | decided (D-7) |
| S-9 | The report of the patterns | decided (D-27) |
| S-10 | A run that finds no pattern | decided (D-15) |
| S-11 | A pattern in the history, and its status later | decided (D-20) |
| S-12 | A machine with no checkout, or with a plugin missing | decided (D-22) |
| S-13 | GitHub cannot be read | decided (D-24) |
| S-14 | The report of a plain sweep | decided (D-31) |
| S-15 | The privacy doc | decided (D-33) |
| S-16 | The README, `docs/namespaces.md` and the plugin's descriptions | decided (D-5) |
| S-17 | New detectors for what the step finds | out-of-scope — each gets its own ticket. |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/committed-config-selftest.sh`

## Intake steps

Requirements: the operator's answers and the trial, written into the ticket as 17 criteria and one post-merge check. spec-reviewer: no blocker, ten warnings. The ticket and D-14, D-17, D-19, D-26, D-31 and D-34 settle them. The implementability probe found 8 guess-points and one criterion that was covered only in part. The agent settled them in D-7, D-14, D-15, D-19, D-20, D-21 and D-28. It asked whether AC-3 may be exempt. AC-3 is instruction text, so D-32 stays.

Split: not split. The operator wants one ticket, and one script, one skill and three short agents fit one build session. No part is of use without the others.

Explore: done. Read the sweep, its skill, its suite and its record as they were in the change for #1676, the ticket of #1718, the trial's instructions, the privacy doc, the plugin cache layout, the frontmatter and dispatcher checks, and the Claude Code docs on skills, agents and permissions.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: one post-merge check, PM-1, written with the criteria (D-34)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
