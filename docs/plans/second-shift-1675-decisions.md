# Decision record — #1675 audit-toolkit returns with a sweep of the machine's session transcripts

Receipt: v7

## Summary

The `audit-toolkit` plugin comes back with one skill, `/audit-toolkit:sweep`. A script reads the session transcripts of one Claude directory and writes masked digests and one local report. The session then reads the report and up to 10 digests, and explains them. Two detectors run: a decision record in a blind prompt, and permission denials. The return also reverses the plugin's retirement in the marketplace, doctor and the docs.

Open regions: OR-1, the script's flags, exit codes and digest field names. OR-2, which refusals are denials, what a command shape is, and which date counts. Each has a default below.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which plugin holds the sweep | `audit-toolkit` comes back. Its old hook and its two old skills do not return. | user-answered | intent |
| D-2 | Where the plugin's return is built | In this ticket, together with the first working sweep. No release ships the plugin empty. | user-answered | intent |
| D-3 | What the sweep promises about session text | The report and the digests stay on the machine as files. Masked text goes to Claude, as far as D-31 allows. One sweep reads one Claude directory, `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`. Departs from AC-13: it said that the sweep reads every transcript on the machine. | user-answered | intent |
| D-4 | Which sessions a sweep reads by default | The last 7 days. One argument sets another number of days. | user-answered | intent |
| D-5 | How the sweep knows which names to mask | It takes them from the sessions: the working folder, the git remote, the PR links and the ticket keys. Each name gets a stable stand-in such as repo-1. A local key file maps each stand-in to the name. A name that is only in free text is not caught. | user-answered | intent |
| D-6 | Where the output is kept | In `second-shift/sweeps` inside the Claude directory that is swept. The digests stay there beside each report. | user-answered | intent |
| D-7 | Who gets the plugin | People who ask for it. Onboarding and the README give the install command. The default setup and existing lockfiles do not change. | user-answered | intent |
| D-8 | Who writes the report | The script writes all of it. No model writes in the report file. | user-answered | intent |
| D-9 | The command name | `/audit-toolkit:sweep` | user-answered | intent |
| D-10 | Doctor's code for retired plugins | Remove it, with its tests. Doctor then treats `audit-toolkit` as any other plugin. | user-answered | intent |
| D-11 | The copied session-start check | Not in this PR. A PR by hand changes `.claude/tools/second-shift-doctor.sh` and the template together. It is due after this PR merges and before the next release. Verify: `grep -c "is retired" .claude/tools/second-shift-doctor.sh` prints 0. Departs from AC-2: it also covered the session-start check. | user-answered | intent |
| D-12 | A test for AC-3, the migration note | None. The review reads the note against AC-3. | user-answered | intent |
| D-13 | A test for AC-13, the privacy text | None. The review reads the text against what the script does. | user-answered | intent |
| D-14 | Benchmark and replay sessions | Included, and counted apart from real runs. A session in a normal folder, a `second-shift-<ticket>-…` temporary folder or a `plain-review-<sha>` folder is a real run. A session in another temporary folder, or with a name that starts with `bench-`, is a benchmark. | user-answered | intent |
| D-15 | How widely values are masked | Broadly: known token shapes, private keys, passwords in URLs, email addresses, and any value given to a name such as token, password or secret. | user-answered | intent |
| D-16 | The CI rule against naming `dev-pipeline:` | `audit-toolkit` stays off the `TOOLKITS` list in `ci.yml`. `docs/namespaces.md` says why in one sentence. | user-answered | intent |
| D-17 | The version of the returned plugin | 8.0.0, the major after the last released version. The PR sets it, because derivation takes a new plugin's committed version as it is. An equal or lower version keeps the old cached copy. run: `git show v19.17.0:plugins/audit-toolkit/.claude-plugin/plugin.json \| jq -r .version` → 7.0.2 | codebase-derived | fact |
| D-18 | The plugin's `release` stamp file | Not in the PR. The frozen-files check refuses any edit to a stamp. run: `sed -n 82,86p scripts/check-frozen-files.sh` → "is release-owned … Revert the edit" | codebase-derived | fact |
| D-19 | How to recognize a session that `run.sh` spawned | By its session name, `<ticket>-<kind>-<round>`. The kinds are build, review, plain and pass1. run: `sed -n '1865p;2933p' plugins/dev-pipeline/skills/run/run.sh` → `-n "$ISSUE-$k-…"` for the blind kinds and `name="$ISSUE-$1-…"` for build and review | codebase-derived | fact |
| D-20 | What marks a decision record in a blind prompt | A file header in the diff whose path ends in `-decisions.md` or `-plan.md`, in any directory. run: `python3 -I blind.py` → over 30 days of pass-1 prompts on one machine, 0 of 370 real runs and 103 of 210 benchmark runs match | codebase-derived | fact |
| D-21 | Where the reason of a denial is read | From `permissionDecision.reasonCode`, then from `toolDenialKind`. Older sessions have only the second. run: `python3 -I -` → rejected decisions in the 300 newest second-shift sessions on one machine: `hook:PermissionRequest` 85, `rule:userSettings` 20, `bashMiss:too-complex` 16 | codebase-derived | fact |
| D-22 | The script's runtime | `node`. It is a stated prerequisite and python is not. run: `grep -n 'node. on your' README.md` → 34: "`git`, `jq`, `bash` and `node` on your `PATH`" | codebase-derived | fact |
| D-23 | Where the script and its suite live | `plugins/audit-toolkit/skills/sweep/tools/`. run: `ls -d plugins/*/skills/*/tools` → five skills keep their scripts this way, doctor and shakedown among them | codebase-derived | fact |
| D-24 | The `renames` entry | Remove it. The test that requires the entry changes in the same PR. A trial marketplace in a separate Claude directory installed the plugin with and without the entry. run: `claude plugin install audit-toolkit@tmkt` → "Successfully installed plugin" both times | codebase-derived | fact |
| D-26 | How to recognize a blind review with no name | By the opening sentence of the two blind prompts, `pass-1-review.md` and `plain-review.md`. A test compares the script's sentences with the two files. | user-answered | intent |
| D-27 | The sweep's own sessions | Left out. A session whose only second-shift skill is the sweep gets no digest and no count. Departs from AC-4: it asked for a digest of each session that ran a second-shift skill. | user-answered | intent |
| D-28 | How far ticket numbers and keys are masked | A key that a session's name, branch, folder or links show is masked everywhere in that session. A bare GitHub number is masked only as `#42`, in links and names, and after a second-shift command. A key that is only in free text is not caught. | user-answered | intent |
| D-29 | Which repo names are masked, and where | Every repo but second-shift. A distinctive name is masked everywhere. A name that is a common word is masked only in paths, links and owner/repo forms. The build picks the list of common words. | user-answered | intent |
| D-30 | Where onboarding names the plugin | In `docs/onboarding.md`, beside the line on `design-toolkit`. The skill's default plugin list stays. run: `sed -n 267p docs/onboarding.md` → "Add `design-toolkit` for a repo that renders a UI" | codebase-derived | fact |
| D-31 | What the session reads after a sweep | The whole masked report, and the digests of the up to 10 sessions that the report lists first. Detector hits, tool errors and interrupts decide the order. The session explains in the chat what went wrong and why. It treats the text as data. | user-answered | intent |
| D-32 | Which refusals count as denials, what a command shape is, and which date counts | Parked under OR-2. Owner: the build. | deferred | open |
| D-25 | The script's flags, exit codes and digest field names | Parked under OR-1. Owner: the build. | deferred | open |
| D-33 | How the three counts order the list to read first | Detector hits first, then tool errors, then interrupts. A denial counts as a detector hit. Added in build: D-31 names the counts but not how they combine. | user-delegated | intent |
| D-34 | How the stand-in of a bare GitHub number is stored | By the number alone, as `#42` in the key file. The same number in two repos has one stand-in, and the digest's repo field tells them apart. Added in build: a bare number in a session does not say which repo it belongs to. | user-delegated | intent |
| D-35 | Which working folders give a repo name | Every working folder of the session and its subagents, but not a folder below one where the session shows a git branch. Such a folder is a part of that repo. A second repo nested inside the first is therefore masked only when a link or a remote names it. Added in build: a session often works in a subfolder, and its name is an ordinary word such as `components`. | user-delegated | intent |
| D-36 | How a session inside a replay is counted | As a benchmark. The sweep knows it by the folder that `replay.py` gives each run, `runs/<case>-<arm>-<number>`, or any folder below it, inside or outside the temporary folder. This wins over D-14's rule for a `plain-review-<sha>` folder. Every other `plain-review-<sha>` folder is a real run. Added in build: D-14 counts replays apart but also calls each `plain-review-<sha>` folder, and each session in a normal folder, a real run. | user-delegated | intent |
| D-37 | Where the value given to a secret's name ends | A quoted value ends at its closing quote, also when that quote is on a later line. With no closing quote, it ends with the text. When more text is joined to the closing quote, or the value is in code marks, the rest of that line is masked too. Any other value ends with the line. The separator is `is`, `=`, `:`, `=>`, `:=`, `==`, or `is` followed by one of the others. A flag such as `--db-password` takes one word or one quoted value, because a space is no separator of this rule. Changed in build: a quoted value over more lines was masked only on its first line. | user-delegated | intent |
| D-38 | Which ticket numbers and keys an argument reveals | Every bare number, and every key-shaped word in any case, in the argument of a second-shift slash command or Skill call. In a text, the argument is everything after the command up to the end of the line. The value of a flag is masked too, so a model name such as `opus-5` can read as a ticket in that session. A version, `AC-1`, `UTF-8` and the lane's own words such as `pass-1` stay. The argument of another command reveals a key in capitals only. Changed in build: a rule that looked for the ticket behind the flags missed one after another word. | user-delegated | intent |
| D-39 | How the name of a transcript folder is masked | As a whole, by the fixed text `[folder]`, after `projects/`, in the path of a session's scratch folder, and alone where the name shows a home folder. The name ends at the next slash, quote, space or end of line. It is not searched for repo names. Added in build: Claude Code writes a whole path as one name, so a repo that no session shows cannot be told apart in it. | user-delegated | intent |
| D-40 | Which addresses of a code host name a repo or an organization | In a web link, every part of the path up to `/-/`, one of the listed route words, or the end. A route word counts from the third part on, because a repo can be named `actions`. Other route words, such as `wiki` and `compare`, are common words under D-29. An address of raw files, of the API or of a Pages site gives only its owner, its groups and its repo. The hosts' documentation and GitHub's own pages, such as `github.com/pricing`, give none. A first word that GitHub keeps for its own pages counts as a page only on `github.com`. On another host, such as `gitlab.com/marketplace/…`, it is a name. Departs from the ticket's last comment: every part of the path is a name to mask, whatever the depth. Changed in build: GitHub's own page words were skipped on every host, and an API address gave a name only after `repos/`. | user-delegated | intent |

Options weighed:

- D-40: (a) every part of a web link, and only the owner, groups and repo of the other addresses, with GitHub's page words skipped on `github.com` alone — a new kind of address of a code host needs its own rule, and a page word of another host is masked in links; (b) every part of every address — file names and words of the documentation are masked in all text; (c) two parts of every link — a repo in a nested group stays in clear. The build chose (a) because it masks each repo and organization, and the digests stay readable.
- D-39: (a) replace the whole name — the report does not say which repo's folder it was; (b) replace the known names in it — a repo that no session shows stays in clear. The build chose (a) because a miss writes a consumer's name to disk.
- D-38: (a) the rest of the line, in any case, for second-shift only — a harmless number or a word such as `node-20` there is masked too; (b) the flags and one word after them — a ticket after another word stays in clear; (c) the rest of the line for every command — a model name given to `/model` is masked as a ticket; (d) keys in capitals only — a key typed in lower case stays. The build chose (a) because it does not guess where the ticket is.
- D-37: (a) to the closing quote on any line, else to the end of the line — harmless text after the value is hidden, and after a quote that never closes, the rest of the text; (b) one word, with a list of known schemes — each new spelling leaves a secret in clear. The build chose (a) because a miss writes a secret to disk.
- D-36: (a) by the replay's run folder — a change to that layout must also change the rule, and a real repo in a folder with such a name counts as a benchmark; (b) by the folder of each kind of session in a run — a new kind counts as a real run; (c) a real run only directly in the temporary folder — a real review under a custom TMPDIR counts as a benchmark. The build chose (a) because one rule covers every session of a replay.
- D-35: (a) every folder but those inside a known repo — the name of a nested repo can stay; (b) every folder — ordinary folder names are replaced in all text of the sweep. The build chose (a) because the digests stay readable.
- D-33: (a) hits, then errors, then interrupts; (b) one sum of the three. The build chose (a) because tool errors are common and would hide a detector hit in a sum.
- D-34: (a) by the number alone; (b) by repo and number. The build chose (a) because the repo of a bare number would be a guess.
- D-1: (a) the second-shift plugin — no new install, but its purpose widens; (b) bring back audit-toolkit — the best fit by subject, and the retirement in v20.0.0 must be undone; (c) No new mechanism: run the probe's extractor by hand — loses consumer machines, fixed detectors, tests and masking; (d) close the ticket — loses the only check of what sessions really did. The operator (user-answered) chose (b) because audit-toolkit is the proper place. Operator: "isnt audit-toolkit the proper place?"
- D-2: (a) with the first slice — a larger PR, and no empty plugin; (b) its own slice first — easier to review, but a release could ship an empty plugin. The operator (user-answered) chose (a) because the returned plugin would hold nothing on its own.
- D-3: (a) mask and read one directory — two sweeps on a machine with two accounts; (b) mask and read every directory — company text can go out through a personal account; (c) keep the promise as written — no model can judge the hits. The operator (user-answered) chose (a) because the text then goes back to the account it came from.
- D-4: (a) the last 7 days — short runs that can be compared; (b) since the last sweep — must store when it last ran; (c) No new mechanism: always read everything — loses speed and focus. The operator (user-answered) chose (a) because a routine sweep stays short.
- D-5: (a) from the sessions, with a key file — a name in free text is not caught; (b) from the sessions, no key — the repo is found again only through the session; (c) the user's own list as well — one more file to keep current. The operator (user-answered) chose (a) because it needs no setup and the report stays usable.
- D-6: (a) the Claude directory, digests removed after the run — a closer look needs a new sweep; (b) the Claude directory, digests kept — more masked text stays on disk; (c) inside the current repo — text of other repos can be committed. The operator (user-answered) chose (b) because a finding can then be looked into later.
- D-7: (a) on request — fewer people find it; (b) by default, as before — every team gets an install request right after it was told to remove the plugin. The operator (user-answered) chose (a) because each person sweeps only their own machine.
- D-8: (a) the script — the same result every time, and all of it can be tested; (b) the model — explains patterns, but its text varies and has no test. The operator (user-answered) chose (a) because the file is then the same on every run.
- D-9: (a) /audit-toolkit:sweep — matches the ticket's wording; (b) /audit-toolkit:audit — the old name with a new meaning; (c) /audit-toolkit:session-sweep — clearer and longer. The operator (user-answered) chose (a) because a new name avoids confusion with the old command.
- D-10: (a) remove it — the next retirement needs it from git history; (b) No new mechanism: keep it with an empty list — loses simplicity, because nothing uses the code. The operator (user-answered) chose (a) because nothing would use it.
- D-11: (a) by hand after the merge — wrong only if a release goes out first; (b) by hand before the build — a lockfile that names the plugin asks for an install that does not exist yet. The operator (user-answered) chose (a) because the removal was done the same way.
- D-12: (a) no test — a later edit could drop the note; (b) a test that reads the note — breaks on rewording and goes against the repo's testing rule. The operator (user-answered) chose (a) because the note is only text.
- D-13: (a) no test — the text can drift from the behavior; (b) a test that reads the text — proves only that the words are there. The operator (user-answered) chose (a) because the behavior behind the text has its own tests.
- D-14: (a) include and count apart, by the folder's name — a new folder name must be added to the rule; (b) leave them out — a spoiled benchmark goes unnoticed; (c) mix them — benchmark runs outweigh real ones. The operator (user-answered) chose (a) because the blind-prompt detector found its real hits there.
- D-26: (a) by name or by the opening sentence — the script follows the prompt when it changes; (b) by name only — about one blind review in six is missed. The operator (user-answered) chose (a) because hand-run reviews can carry the same leak.
- D-27: (a) leave them out — one exception to AC-4; (b) read them — every report holds a half-finished digest of itself. The operator (user-answered) chose (a) because they say nothing about the tools being checked.
- D-28: (a) known keys and clear forms — a plain "ticket 42" stays; (b) everything that looks like one — AC-1 and UTF-8 are masked too. The operator (user-answered) chose (a) because the digests stay readable.
- D-29: (a) all but second-shift — a repo named with a common word can show in prose; (b) paths and links only — a repo name in a sentence stays; (c) every name, everywhere — command names are replaced too. The operator (user-answered) chose (a) because it masks the most and keeps the text readable.
- D-31: (a) the report and up to 10 digests — tokens on every sweep, and masked words of people go to Claude; (b) the report and every digest — needs several agents, and overlaps with #1678; (c) the whole report only — loses the reasons behind a finding; (d) counts and findings only — loses most of the insight. The operator (user-answered) chose (a) because it gives the most useful insight for its cost. Operator: "if we want maximum useful insights"
- D-15: (a) broadly — some harmless code reads as masked; (b) known tokens only — passwords and connection strings are written out; (c) a secret scanner — a new program for every user. The operator (user-answered) chose (a) because a miss writes a secret to disk again.
- D-16: (a) leave it off the list — CI no longer stops a dependency on dev-pipeline; (b) No new mechanism: put it on the list and build the name from two parts — loses clear code. The operator (user-answered) chose (a) because the plugin's job is to refer to the other plugins.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The script's flags, exit codes and digest field names | reversible-default-and-flag |
| OR-2 | Denial kinds, the command shape and the date of a session | reversible-default-and-flag |

OR-1 default: the skill passes the number of days to the script. A value that is not a positive whole number stops the sweep with a usage message, a non-zero exit code and no output files. A sweep that finds no transcript directory stops the same way and names the directory. A sweep that matches no session exits 0 and says so. A digest is one JSON file per session. The intake session chose this default. A change costs little, because only the skill calls the script and the next slice is not built yet.

OR-2 default: a refusal by a rule, a hook or auto mode is a denial. The operator's own no, a cancel and an interrupt count as interrupts. The command shape is the program and its subcommand, such as `git push`. A compound command takes the shape of its first command and is marked compound. Another tool is grouped by its name. A session is in the period when its last activity is. The intake session chose these defaults. A change costs one rule in the script.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-33 AC-34 AC-35

AC-1: the marketplace lists audit-toolkit, and its renames map does not name it
AC-2: a repo whose lockfile names audit-toolkit, with the plugin not installed, gets doctor's ordinary missing-install finding and no line that says retired
AC-3: exempt — the migration note is prose, and no test can prove it (D-12)
AC-4: a fixture session of each start kind (slash command, Skill call, spawned by name) gives a digest with every listed field. Queued messages and dialog answers count as the operator's words. A missing field reads unknown. A session that ran only the sweep gives no digest
AC-5: a planted value of each listed kind is absent from the digest and the report, and a masked form is there
AC-6: planted repo, organization and ticket names, a GitHub number and a Jira key among them, are absent from the digest and the report. The text /second-shift:doctor and the word AC-1 stay as they are. A repo named app is masked in a path and not as a plain word. A second sweep gives each name the same stand-in. A pointer holds a session id, an agent id for a subagent, and a line, and no path
AC-7: a blind session, by name or by its opening sentence, whose diff has a -decisions.md or -plan.md file outside docs/plans is reported, and one whose prompt only says "decision record" is not
AC-8: denials with the same reason and command shape form one group. A session with only toolDenialKind is still counted. A file-not-found result in a blind tree and a plain shell error are not reported
AC-9: the report gives the scanned, matched and unreadable counts, and a period with no matching session says that none matched
AC-10: a session with one broken line gives a digest from its other lines, and the report counts the broken line
AC-11: after a sweep the only new or changed files are inside second-shift/sweeps of the swept directory, and the digests are still there
AC-12: each detector and each masking kind has its own case, which fails when that rule gives no output
AC-13: exempt — the privacy text is prose, and no test can prove it (D-13)
AC-33: with no argument a session from 6 days ago is read and one from 8 days ago is not. With an argument of 10 days both are read
AC-34: a session in a second-shift temporary folder and one in a plain-review folder count as real runs, and one in another temporary folder and one named bench- count as benchmarks
AC-35: of 11 matching sessions the report lists 10 to read first, and the one with the most detector hits, tool errors and interrupts is at the top

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `/audit-toolkit:sweep` command and its days argument | decided (D-9) |
| S-2 | What the session says after a sweep | decided (D-31) |
| S-3 | The local report file | decided (D-6) |
| S-4 | The digest files, which the next slice reads | decided (D-25) |
| S-5 | The key file that maps stand-ins to names | decided (D-5) |
| S-6 | A wrong argument, or no transcript directory | decided (D-25) |
| S-7 | A sweep that matches no session | decided (D-25) |
| S-8 | Doctor's output for a repo that names audit-toolkit | decided (D-10) |
| S-9 | The onboarding text and the README plugin table | decided (D-7) |
| S-10 | The migration note | decided (D-12) |
| S-11 | The privacy doc | decided (D-13) |
| S-12 | The copied session-start check's message | out-of-scope — a PR by hand changes it, because a lane build cannot edit the copy (D-11). |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: the ticket body of #1513 as written. spec-reviewer: blocked, on the plugin that was gone and on detectors called deterministic. The operator settled both in the session. The implementability probe found no missing criterion and 11 guess-points. The operator settled 6, the code settled 2, and OR-2 holds 3.

Split: split of #1513 into #1675, #1676, #1677 (sequential). #1678 is a follow-up. This receipt is for #1675. The interviews of #1676 and #1677 wait for a real sweep, on the operator's word.

Explore: done. Read doctor, the session-start check, the marketplace, the CI rule, the spawn code in run.sh and real transcripts. The fan-out returned no pool, but four lenses had finished. Their output was read from the run's journal, and each claim used here was checked again by command.

Fan-out: failed — the run passed its 30-minute limit and returned no pool

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the run passed its 30-minute limit and returned no pool

</details>
