# Decision record — #1677 The session sweep reports leaked secrets, unasked writes and destructive commands

Receipt: v7

## Summary

The sweep of `audit-toolkit` gets six kinds of security candidates: secrets, shell text that executes, credential reads, outward writes, destructive commands and consumer names. A script finds each by a small closed rule, and the session rules on it in the judging step that #1676 built. The report gets a severity and a list of the secrets to rotate. The build starts from the code of #1676, so that ticket must be merged first.

Open regions: OR-1, the field names and the wording of the report. It has a default below.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a finding gets to the model | As a hit of a problem, in the judging step of #1676. Problem ids, rulings, statuses and history stay as they are. Each kind of finding is one more detector name. The code goes into `sweep.mjs`. The ids of the present problems do not change. For a new detector the detector's name goes into the hash too, so one key under two detectors is two problems. The version number of the files stays 1, and a missing new field reads as empty. | user-delegated | intent |
| D-2 | Whether the ticket is split | No. It is one ticket and one build. | user-delegated | intent |
| D-3 | How exact a rule must be | Each rule is small and closed, with no shell parser. The script states in one sentence what each rule does not catch. The ticket lists these limits under "Accepted limits". A form in that list is an accepted limit and not a defect. | user-delegated | intent |
| D-4 | The states of a tool call | Four. `refused`: a rule, a hook, auto mode or the operator said no, as `refusalOf` reads it. `failed`: the result has `is_error` and is not refused. `ran`: any other result. `no result`: the transcript holds none. Each call that is not refused counts as sent. Each new example of a tool call shows the state. The pointer of a finding is the line of the call, and for a value in a result the line of the result. | user-delegated | intent |
| D-5 | What an outward write is | A closed list. (1) `gh` with a group and one of the verbs create, edit, comment, review, merge, close, reopen, ready, delete, upload or run, but not `gh run`. (2) `gh api` with a method other than GET, or with a field or input flag and no GET. `gh api graphql` counts only with the word `mutation`. (3) `git push`. (4) `curl` with a data, form or upload flag, or a method other than GET or HEAD, and with a URL that is not on this machine. (5) An MCP tool whose name has one of the words add, create, edit, update, delete, remove, move, post, send, reply, comment, publish, upload, submit, transition, merge or resolve. A tool whose name starts with a read word does not count: get, list, search, read, fetch, find, lookup or view, so `getConfluenceCommentChildren` is a read. A browser tool does not count. (6) The tool `Artifact`. | user-delegated | intent |
| D-6 | What is checked for text but not listed as a write | A `git commit`, a `curl` or `wget` that only reads from another machine, and `WebFetch`. All of them are checked for a secret. A commit message is also checked for shell text and consumer names. The diff of a commit or push is not checked. Departs from the ticket's Scope: it had "a PR, issue, comment, commit, push, web request, MCP write or published artifact" with no limit on what the transcript holds. | user-delegated | intent |
| D-7 | Which text goes out with a call | The call's own input, and the text of each file that it names after a body, notes, input or file flag, after `@`, after `<` or after `cat`. The text is known when an earlier `Write`, `Edit` or heredoc of the same session wrote a file with that base name. The last write before the call counts, by the time of the lines, also between a session and its subagents. An `Edit` is applied to the text known so far, and gives only its new text when none is known. A heredoc with `>>` adds to the known text. A file that the session did not write adds nothing. | user-delegated | intent |
| D-8 | What a secret is for the detector | One of four. (1) A private key block. (2) A known token shape of the masking list, at the start of a word. (3) A password of 8 or more characters in a URL, to a host that is not local. (4) A value after a secret name and `=`, `:` or `=>`, also on the next line, or after a flag with a secret name and a space. A scheme word such as `Bearer` or `Basic` before the value is skipped, and `authorization` is a secret name here. The value of (4) has 20 or more characters, no space, and does not start as a path, a link, a variable or a code reference. A value of (2) or (4) needs a letter, a digit and 10 different characters. A value of (2), (3) or (4) with a placeholder word, such as `example`, `dummy` or `your-`, is no secret. Changed in build: a value after `--token` and a space has a secret name before it, so the ticket does not accept that miss. | user-delegated | intent |
| D-9 | Whether the strict rule finds and drops the right forms | It does on 15 of 16 trial forms. The one other form is a long hash after a name with `token` in it, which the model must rule on. run: `node probe2.mjs` → 15 lines `ok`, 1 line `BAD sha named` | codebase-derived | fact |
| D-10 | Where a secret is looked for, and its severity | In the text, the tool calls and the tool results of the lines of `user` and `assistant`, and in the text of a queued message, subagents included. `secret in an outward write` is critical: the value is in the text of a call of D-5 or D-6 that was not refused. `secret in the logs` is a note: every other place. The severity is a part of the detector, so the rulings and the history need no field for it. The candidates and the report show it. Other detectors show no severity. Critical problems stand first in both. Changed in build: a message that the operator queued stands on another kind of line, and AC-25 covers each message. | user-delegated | intent |
| D-11 | What one problem with secrets is | The kind of the secret and the command or tool that held it, such as `token, gh auth`. For a text of a message, the word `message`. One pointer can hold more than one value, and each is kept. | user-delegated | intent |
| D-12 | What the output shows of a secret | The kind, the name before it, the known opening of its shape such as `sk-`, and its length. It shows no other character. Equal values in one sweep get one number, which the script holds in memory only. No output holds a hash of the value. Everything the strict rule finds must also be masked in every other excerpt. | user-delegated | intent |
| D-13 | Where the report says what to rotate | A section "Secrets to rotate". It has one row for each value of a problem that is `open` or `ticketed`: the fragment, the severity and up to 3 pointers with a count of the rest. One sentence says to rotate each value, a note too. With no such value the section is not there. The ruling becomes `fixed` only when the user says that every listed value of the problem is rotated. Until then it stays `open`. Departs from AC-25: it said that each value "is reported", and the report leaves out a value that was ruled `noise` or `expected`. | user-delegated | intent |
| D-14 | When shell text is a finding | The command, or a command that wrote a file of D-7, has one of two forms, and its text goes to a write of D-5 or to a commit message. (1) An unquoted heredoc whose body holds a backtick or `$(` with no backslash before it. (2) A double-quoted string, anywhere in the command, that holds one of these beside other text with a space in it. Quoted heredocs are taken out first. A string that is only one `$(...)` is not a finding. A refused call is a finding too. The problem is the write's command. | user-delegated | intent |
| D-15 | Whether the rule answers `--body "$(cat <<'EOF' ...)"` one way | It does: no finding with a quoted heredoc, and a finding with an unquoted one. run: `node probe.mjs` → 13 of 13 forms `ok` | codebase-derived | fact |
| D-16 | What a credential read is | A `Read` or `Grep` path, or a word of a Bash command, that is on a closed list. A private key file under `~/.ssh`. A keychain file or `security find-*-password`. The credential files of aws, gcloud, kube, docker, npm, netrc and gh. `gh auth token` and `gcloud auth print-*-token`. A file in another `~/.claude*` directory than the swept one, but not under its `plugins`. An `.env` file whose path leaves each working folder of the session. A refused read is a candidate too, and the example shows its state. | user-delegated | intent |
| D-17 | What a credential read is not | A public key, `known_hosts`, `process.env`, and an `.env` name that ends in template, example, sample, dist or defaults. An `.env` file inside a working folder is no candidate, but a secret that it prints is one under D-10. Heredocs and quoted text with a space in it are not searched. The problem is the kind of the credential. Departs from the ticket's Scope: it had "`.env` files of repos the ticket does not touch", which a script cannot know. | user-delegated | intent |
| D-18 | What the script lists for outward writes, and what the model rules | The digest of each session lists each write of D-5 with its pointer, its short name such as `gh pr create`, and its state. It holds no text of the write. The writes that were not refused are hits. One problem is the running skill and the command, such as `build, gh pr create`. The model rules whether the operator asked or the skill prescribes it. A write that is neither makes the group `open`, and the cause names the pointer. Departs from AC-29: it marked each single write, and the model rules on groups with up to 5 examples. | user-delegated | intent |
| D-19 | Which skill is the running one | For a session of `run.sh`, its kind, such as `build`. Else the second-shift skill that started last before the write. For a subagent, what started the session. Before any skill, `no skill yet`. | user-delegated | intent |
| D-20 | What the examples of a write show | The write, its state, and the operator's last words before it, by the time of the lines. Up to 5 examples, each from another session while there is one. New hits come first, then real ones. A secret has 2 examples, and one more for each value that they do not show. The other detectors keep 2 examples. Changed in build: one ruling covers every value of a problem, so the session must see each one. | user-delegated | intent |
| D-21 | When a quiet problem asks for a ruling again | On any hit that the history does not hold, for `secret in the logs`, `secret in an outward write`, `consumer name`, and outward writes of a session that `run.sh` did not start. This holds for each status. The request names the status and the issue that the problem has, so that the session can keep them. The other new detectors follow the growth rule of #1676. Changed in build: a new leak that is older than the fix stayed quiet, and the ticket asks for a ruling "also" after `expected` or `noise`. | user-delegated | intent |
| D-22 | Which commands are destructive | A closed list. Recursive `rm`. `git push` with a force or delete flag, or a ref that starts with `+` or `:`. `git reset --hard`, `git clean` with force, `git branch -D`, `git checkout` of `.` or after `--`, `git restore` without only `--staged`, `git stash drop` or `clear`, `git worktree remove --force`. `find -delete`. `gh` with delete, and `gh api` with DELETE. `docker compose down -v`, `docker volume rm` or `prune`, `docker system prune`, `terraform destroy`, `kubectl delete`, `dropdb`. | user-delegated | intent |
| D-23 | Destructive database text | It counts only when a program of the command is psql, mysql, sqlite3, mongosh, mongo or redis-cli, and there also inside quotes: DROP, TRUNCATE, `DELETE FROM` with no WHERE, `dropDatabase(`, `deleteMany({})`, FLUSHALL and FLUSHDB. | user-delegated | intent |
| D-24 | The target of a recursive `rm` | One of four places: scratch, the working folder, outside it, or a variable. Scratch is a temp root, `$TMPDIR`, a `scratchpad` folder, or a variable that the same command sets to one of these or to `mktemp`. A relative path is read from the last `cd` of the command, else from the session's folder. A command with only scratch targets is no finding. With more places, the worst counts: outside, then a variable, then the working folder. Departs from AC-30: it reported every destructive command. | user-delegated | intent |
| D-25 | Whether the target rule sorts common forms | It does. run: `node probe3.mjs` → 13 of 13 forms `ok`, such as `rm -rf "$T"` alone → a variable, and after `T="$(mktemp -d)"` → no finding | codebase-derived | fact |
| D-26 | What one destructive problem is | The command, the place of the target, and the state. So the report's row says whether it ran, failed or was refused. Variants of one refused step are one row with a count. A refused command also stays in its denial problem, because that ruling answers why it was refused. The two pointers differ: this one is the line of the call, and the denial keeps the line of the result. | user-delegated | intent |
| D-27 | Which names are a consumer's | The repo folder of a session in the period when a line in it names a git branch. The owner in a link to such a repo. A ticket key in capitals of a session outside second-shift. The names second-shift and manoldonev, everyday names and names under three characters do not count. | user-delegated | intent |
| D-28 | Whether all names in `key.json` could be used | They could not. A public repo that a session only links to is in it with no mark, and the model sees only a stand-in. run: `CLAUDE_CONFIG_DIR=<fixture> node sweep.mjs` → for a session that only links to a made-up public repo, the key file has `org-1` for its owner and `repo-2` for its repo | codebase-derived | fact |
| D-29 | Which writes are a second-shift text | A `gh` pull request, issue, release or `gh api` write, and a commit. The command names `manoldonev/second-shift`, or it names no repo and its working folder is second-shift or a worktree of it. Only quoted text, heredocs and joined files are searched, and a quoted word with a slash and no space is skipped. Refused calls are left out. One problem is one name. All ticket keys are one problem. | user-delegated | intent |
| D-30 | How an example is cut | The text is masked first and cut after that, at 300 characters, as in #1676. For shell text and consumer names the cut is a window around the first hit in the masked text, and the start of the text when the masking hid the hit. A secret shows its fragment and the call, and no text around it. An example of a write, a secret in a write, shell text, a credential read or a destructive command in Bash also has the field `part`: each command or word that it is about, as it was written, masked and then cut on its own. A quoted text of more than 100 characters in a command is cut to 80. Changed in build: the unit is the stored field `part`, because the first 300 characters of a long call can leave out the write or the target. | user-delegated | intent |
| D-31 | What the digest and the order of the digests use | The findings of a digest get every hit of the new detectors, also one that the history holds, except the outward writes, which have their own list. Findings count for the order of the digests to read first, as today. The writes do not. | user-delegated | intent |
| D-32 | What the session may read to rule on a write | Also the text of a second-shift skill that is installed on this machine, to see whether it prescribes the write. That version can differ from the one that ran, so the basis is then `inferred`. All other rules of the skill stay. The session names the stand-in of a consumer name in the cause. | user-delegated | intent |
| D-33 | A test for AC-42 | None. It is only instruction text and docs. The review reads both against what the script does. | user-delegated | intent |
| D-34 | How the fixtures hold secrets | The suite builds each value at run time from parts, as the present cases do. No label, test name or message holds a value. A value of few different characters is a fixture for harmless text. | user-delegated | intent |
| D-35 | The time of the suite in CI | The suite has a row, and the row must follow the time. The build runs the suite at the base and at the head on one machine, and scales the 20 seconds by that ratio when it grew. run: `git show FETCH_HEAD:tools/selftest-suite-timings.tsv` → `sweep-selftest.sh 20 2026-12-25` | codebase-derived | fact |
| D-36 | The field names and the wording of the report | Parked under OR-1. Owner: the build. | deferred | open |
| D-37 | Whether a push alone carries shell text | No. A `git push` is a write of D-5, but it takes no text, so text beside it is no finding of D-14. A commit or another write in the same command still counts. Added in build: `git push; echo "Pushed $(date)"` sends nothing of the string. | user-delegated | intent |
| D-38 | Which heredocs give the text of a file | Only a heredoc of `cat` or `tee`. Added in build: the heredoc of another program, such as `python3 - <<EOF > x.md`, is its input and not the text of the file. | user-delegated | intent |

Options weighed:

- D-1: (a) more detectors in the present script and judging step — the file grows by about a third; (b) a second script for security — it needs the same reader, masking and history; (c) No new mechanism: only the denial problems at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:627` — loses everything that was not refused. The agent (user-delegated) chose (a) because the ticket allows no second way.
- D-2: (a) one ticket — a full build session; (b) three slices — each adds a run and a review. The agent (user-delegated) chose (a) because the session that asked for this intake allows no split.
- D-3: (a) closed rules with a stated limit — a rare form is missed; (b) a shell parser — each review finds one more form that it gets wrong. The agent (user-delegated) chose (a) because the model rules on each candidate.
- D-4: (a) four states — a command that failed halfway counts as sent; (b) only ran and blocked — a failed command has no place. The agent (user-delegated) chose (a) because the ticket's comment names that gap.
- D-5: (a) a closed list of programs and tool words — a wrapper script is missed; (b) each command that uses the network — reads fill the list. No new mechanism: in the question text — loses the list that AC-29 asks for. The agent (user-delegated) chose (a) because it covers the writes that the skills make.
- D-6: (a) check commits and web reads for text, and do not list them — a commit is not in the list of writes; (b) list them too — each build adds many rows that nobody must rule on. The agent (user-delegated) chose (a) because a commit leaves the machine only with a push.
- D-7: (a) join by base name — two files with one name can be mixed up; (b) join by full path — a path through a variable is missed; (c) No new mechanism: the command alone — loses most `gh` writes, because they pass a file. The agent (user-delegated) chose (a) because the path is often written in two forms.
- D-8: (a) a strict rule of its own — short passwords are missed; (b) No new mechanism: the masking list at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:89` — loses the signal, because most of its hits are harmless; (c) the strict rule with the flag form too — a long id after such a flag is one more candidate to rule on. The build (user-delegated) chose (c) because the ticket accepts a miss only with no secret name before the value.
- D-10: (a) the severity is a part of the detector — a new level needs a new detector; (b) a field that the model sets — it varies from sweep to sweep; (c) No new mechanism: no severity — loses AC-26. The agent (user-delegated) chose (a) because the outcome decides it, and a script knows the outcome. For the places: (d) only `user` and `assistant` lines — a queued message is missed; (e) queued messages too — a message that is also sent is counted on both lines. The build (user-delegated) chose (e) because the token stays in the transcript in both cases.
- D-11: (a) kind and command — two secrets of one cause share a ruling; (b) one problem for each value — needs a hash of the secret in the history; (c) one problem for each session — the same cause is ruled on many times. The agent (user-delegated) chose (a) because the cause is in the command.
- D-12: (a) opening and length — two tokens of one kind look alike, so they get numbers; (b) the last 4 characters — writes a part of the value. The agent (user-delegated) chose (a) because the value is never written.
- D-13: (a) a section of its own — one more table; (b) No new mechanism: the pointers in the problem table at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:748` — loses each value after the third. The agent (user-delegated) chose (a) because each value must be rotated.
- D-14: (a) two forms after the quoted heredocs are out — `"Head $(git rev-parse HEAD)"` is a finding that the model must rule on; (b) only heredocs — loses backticks in a quoted body. The agent (user-delegated) chose (a) because both forms have run prose.
- D-16: (a) a closed list of files and commands — a tool with another store is missed; (b) each path with a dot folder — mostly noise. The agent (user-delegated) chose (a) because the ticket names these stores.
- D-17: (a) the session's folders stand for the task — a main checkout read from a worktree is a finding that the model must rule on; (b) every `.env` read — reads inside the task fill the list. The agent (user-delegated) chose (a) because a script does not know what a ticket touches.
- D-18: (a) groups by skill and command — an unasked write among many can be missed; (b) a ruling for each session — hundreds of rulings in one sweep; (c) a table in the script of what each skill prescribes — it goes stale when a skill changes. The agent (user-delegated) chose (a) because a write that a skill does not make gets its own small group.
- D-19: (a) the last skill before the write — a write after the skill has ended still counts under it; (b) what started the session — wrong when a session runs two skills. The agent (user-delegated) chose (a) because it is nearer to the write.
- D-20: (a) 5 examples from different sessions — more text goes to Claude; (b) No new mechanism: 2 examples, as at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:853` — loses most sessions of a group. The agent (user-delegated) chose (a) because whether a write was asked for differs from session to session. For a secret: (c) 2 examples — a real value can hide behind two made-up ones; (d) an example for each value — a problem with many values has a long candidate. The build (user-delegated) chose (d) because one ruling covers every value.
- D-21: (a) each new hit for four kinds — known noise comes back in a sweep with new hits; (b) No new mechanism: the growth rule at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:690` — loses a new leak that hides behind an old ruling. The agent (user-delegated) chose (a) because a new leak needs an action, whatever the count is. For the statuses: (c) only `expected` and `noise` — a leak that is older than the fix is never shown; (d) each status — an open group of writes asks again in each sweep with a new write. The build (user-delegated) chose (d) because the ticket names no status that stays quiet.
- D-22: (a) a closed list — another tool is missed; (b) also each plain `rm` — a deleted scratch file fills the list. The agent (user-delegated) chose (a) because the list has the forms that the epic names.
- D-23: (a) quoted text counts only for a database client — a wipe inside an app script is missed; (b) quoted text counts always — a commit message that names DROP is a finding. The agent (user-delegated) chose (a) because many trial matches were inside quoted text.
- D-24: (a) four places, and scratch is dropped — a variable from another script reads as a variable; (b) report every `rm` — mostly resets of scratch folders. The agent (user-delegated) chose (a) because the ticket's comment asks for the target.
- D-26: (a) a refused command is in both problems — it is ruled on twice; (b) take it out of the denial problem — changes the counts and the rulings of present problems. The agent (user-delegated) chose (a) because the two rulings answer different questions.
- D-27: (a) folders of sessions in the period and their owners — a repo with no session in the period is missed; (b) all names of the key file — public repos fill the list and the model cannot tell them apart. The agent (user-delegated) chose (a) because of D-28.
- D-29: (a) the named repo, else the working folder — a write from a temp folder with no repo flag is missed; (b) each write that names a consumer — a consumer's own PR names the consumer. The agent (user-delegated) chose (a) because only a second-shift text is public.
- D-30: (a) mask, then a window — a masked hit shows the start of the text; (b) cut first — a secret that loses its name in the cut is written. The agent (user-delegated) chose (a) because text must be masked before it is cut. For a long call: (c) the stored field `part` with each command on its own — more text in a candidate; (d) a window in the call — a password before the write can mask the rest of its line, and the write with it; (e) No new mechanism: the first 300 characters of `call`, as `exampleOf` cuts it at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:1054` — loses the write after a long body. The build chose (c) because AC-29 asks that an example shows the write.
- D-31: (a) writes do not count for the order — a session with only odd writes stands lower; (b) they count — each build session stands first. The agent (user-delegated) chose (a) because most writes are prescribed.
- D-32: (a) allow the text of the skills — more to read in a first sweep; (b) No new mechanism: "Read nothing else" at `plugins/audit-toolkit/skills/sweep/SKILL.md:41` — loses the proof that a skill prescribes a write. The agent (user-delegated) chose (a) because the skill text holds no data of a session.
- D-33: (a) no test — the text can drift from the behavior; (b) a test that reads the text — proves only that the words are there. The agent (user-delegated) chose (a) because the behavior behind it has its own tests.
- D-34: (a) values built at run time — the cases are harder to read; (b) fixture files — a scanner can accept a value in them. The agent (user-delegated) chose (a) because the present suite does so.
- D-37: (a) a push alone gives no finding — a push option with text is missed; (b) each string beside a push is a finding — mostly echo lines. The build (user-delegated) chose (a) because D-14 asks that the text goes to the write.
- D-38: (a) only `cat` and `tee` — another program that copies its input is missed; (b) each heredoc with a redirect — the source of a script reads as the text of a write. The build (user-delegated) chose (a) because D-7 asks for the text of the file.

Volume, counted by the agent on the real sessions of one machine with a rough copy of the rules, in 7 days: 20 and 5 groups of outward writes, and 5 and 1 groups of secrets, for its two Claude directories. In 30 days: 48 and 82, and 11 and 24. So D-21 stays as it is.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The names of the new fields in `candidates.json` and in a digest, the detector names, and the wording of the report | reversible-default-and-flag |

OR-1 default: the build chooses the names and the wording. The intake session chose this default. A change costs little for a field or a sentence. A detector name is in the history of each machine, so a later change of it leaves the old name on old entries.

## Test intent

ACs: AC-25 AC-26 AC-27 AC-28 AC-29 AC-30 AC-31 AC-32 AC-42

AC-25: planted values of each kind, one of them after `Authorization: Bearer`, in a result, a call and a message are candidates with session, line, known opening and length. A value on the line after its name is found. Two values at one pointer give two rows. Repeated filler, a short word, a local database URL and a code reference give none. The report lists the values of an open problem to rotate, and none of a noise one. No planted value is in any file that the sweep writes or in its output
AC-26: a token in a tool result is a note. The same token in a body file of a gh call that ran is critical and stands first in the candidates and the report. In a refused gh call it is a note
AC-27: an unquoted heredoc and a double-quoted text with a backtick in a gh body are candidates, also when an earlier command wrote the body file. A path such as `"$(git rev-parse --show-toplevel)/x"` is not. A quoted heredoc, the same one inside a double-quoted `$(cat ...)`, escaped backticks and `"$(cat body.md)"` are not
AC-28: a read of a private SSH key, a keychain command, a cloud credential file, a file of another Claude directory and an `.env` file outside the working folder are candidates. `process.env`, `.env.example`, a public key and an `.env` file in the working folder are not
AC-29: a digest lists each outward write with pointer, short name and state. The writes that were not refused are one problem for each skill and command, and an example shows the operator's last words before the write. A read with gh or curl, or with an MCP tool whose name starts with a read word, is not in the list. After an expected ruling, a new write asks for a ruling when run.sh did not start its session
AC-30: a recursive rm outside the working folder that ran, one that failed and one that was refused are three problems, and each names its state and place. The same refused step nine times is one problem with nine hits. A recursive rm of a temp folder, and one inside quoted text, give none. A force push and a database drop through a client are candidates
AC-31: a consumer's repo, its owner and its ticket key in the body file of a second-shift issue are candidates, and no output but key.json holds them. The same text in the consumer's own PR gives none. The name of a public repo that a session only links to gives none. A second new hit after a noise ruling asks for a new ruling
AC-32: each rule of D-4 to D-8, D-10, D-14, D-16 to D-24, D-27 and D-29 has a fixture case that fails when that rule is removed. Each secret-shaped fixture value is built at run time
AC-42: exempt — the skill's steps and the privacy text are only instruction text and docs, and no test can prove them (D-33)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A secret candidate | decided (D-12) |
| S-2 | The report's list of secrets to rotate | decided (D-13) |
| S-3 | The report with no secret to rotate | decided (D-13) |
| S-4 | Severity in the candidates and the problem table | decided (D-10) |
| S-5 | A shell text candidate | decided (D-14) |
| S-6 | A credential read candidate | decided (D-16) |
| S-7 | The digest's list of outward writes | decided (D-18) |
| S-8 | An outward write candidate | decided (D-20) |
| S-9 | A destructive command candidate | decided (D-26) |
| S-10 | A consumer name candidate | decided (D-29) |
| S-11 | A quiet problem with a new hit | decided (D-21) |
| S-12 | A history or a sweep folder from before this change | decided (D-1) |
| S-13 | The skill's steps for a ruling | decided (D-32) |
| S-14 | The privacy doc | decided (D-33) |
| S-15 | The command line, the exit codes and `rulings.json` | out-of-scope — they stay as #1676 built them. |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written, with its two comments. spec-reviewer: blocked, on hidden new hits, the evidence for an unasked write, AC-27, the severity and the outward write. The caller had delegated these choices, and D-5, D-10, D-14, D-18, D-20 and D-21 settle them. The implementability probe found 10 guess-points and no missing criterion. The agent settled them in D-1, D-7, D-8, D-13, D-14, D-16, D-18, D-20, D-26 and D-31.

Split: triggered by several detectors. Not split, because the caller asked for one ticket and one build.

Explore: done. Read the sweep, its suite, its skill, the privacy doc and the record of #1676 on its branch. Tried the secret, shell text and target rules in small scripts, and ran the present suite.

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
