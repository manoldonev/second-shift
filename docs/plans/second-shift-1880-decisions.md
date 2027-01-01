# Decision record — #1880 Outsider review: an instruction file counts whatever its name is

Receipt: v8

## Summary

`outsider-signals.sh` decides by folder whether a changed file is one that sessions load as instructions. It uses the same function as `plain-review.sh`. The name of a file or of a folder below no longer matters. The instruction texts of a plugin count too. An edit of prose still starts no session.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which text documents count as instructions | Each one in a folder that `loaded()` in `plain-review.sh` names, a plugin's folders included, and in `.cursor/`, `.gemini/` and `.codex/`. This check comes before the rule on test folders, so a test or `fixtures` folder on the path changes nothing. The clause on `-decisions.md` goes. From: F-2, F-5, F-9, F-11, F-14 | user-delegated | intent |
| D-2 | How the two scripts share the folder rule | `plain-review.sh` gets a command `loaded <worktree> <commit>`. It reads NUL-ended paths on stdin and prints `claude`, `plugin` or `no` for each, in order, from its present function `loaded()`. `claude` is a file in one of the `.claude/` folders of D-1, and `plugin` is one that only a plugin folder makes an instruction file. `outsider-signals.sh` calls it once at the head with every changed path, deleted ones included, from `git diff -z`. It drops its own list of `.claude/` folders. A path that git prints in quotes gets the same result as any other. When the call fails, it ends with exit 2. `usage` of `plain-review.sh` prints a fixed range of lines, so a new line in the header moves that range. From: F-12, F-28. Changed in build: the command (the one unit of mechanism here) answers with the kind of folder and not with `yes`, because D-4 treats a script in a `.claude/` folder and one in a plugin folder differently, and the caller has no list of its own to tell them apart. | user-delegated | intent |
| D-3 | Files that count by their own name | Each of them counts in a test folder too. In `.claude/plans/` only `CLAUDE.md`, `CLAUDE.local.md` and `AGENTS.md` count. `plain-review.sh` names these three there, and it takes another document there as a plan. From: F-4, F-27 | user-delegated | intent |
| D-4 | Files that are no text document | In the `.claude/` folders of D-1, any change counts, also in a test folder. `.claude/plans/`, `.claude/pipeline-state/`, the lock file and a test folder elsewhere stay out. A plugin's scripts, its manifest and its `hooks/hooks.json` get no `run` sign, as today. From: F-16 | user-delegated | intent |
| D-5 | When an instruction text counts | When an added line runs or fetches something, by the present list. The lines that count only under `.claude/` today (`hooks:`, `mcpServers:`, `command:` and the exclamation mark before a backtick) also count in each file for which `loaded()` is true. They still count in every file below `.claude/`. An edit of prose gets no sign. From: F-29 | user-delegated | intent |
| D-6 | Who decided the present exceptions | Nobody gave a reason for the clause on `-decisions.md`. No row of #1866 names it for this script. The rule on test folders is D-1 and D-2 of #1866, both `user-delegated`. So no answer of the operator is changed. run: `git log --format=%h -S'-decisions\.md$/' -- plugins/dev-pipeline/tools/outsider-signals.sh` → only 2250c430. From: F-13 | codebase-derived | fact |
| D-7 | What the change adds | Over the last 300 merges of this repo, 15 get a new `run` line and 6 of them start a session that they did not start before. All 15 come from plugin texts. The name clause, the test folders and D-3 add none, and no line is lost. A prototype of D-1 to D-5 ran beside the present script. run: `git log -300 --first-parent --format=%H \| xargs -n1 bash <compare the two scripts>` → 15 commits with a new line, 6 from exit 1 to exit 0. A session took 62 to 167 seconds and $0.52 to $2.50. run: `jq .total_cost_usd outsider-*.json` → 18 sessions, 0.52 to 2.50. From: F-20, F-21 | codebase-derived | fact |

Options weighed:

- D-1: (a) the folders of `loaded()`, whatever a name says — 15 of 300 merges get a line and 6 start one more session; (b) only remove the clause on `-decisions.md` — no more sessions, but the names of folders and the texts of a plugin still decide, against the ticket's "whatever its name is"; (c) as (a), but `fixtures` folders stay out — the same count, and one name keeps an exception that `plain-review.sh` does not have. The agent (user-delegated) chose (a) because the ticket says by its folder.
- D-2: (a) No new mechanism: the present function at `plugins/dev-pipeline/tools/plain-review.sh:310`, reached through a command that answers `yes` or `no` — one list, and about 0.2 seconds for a usual PR and 17 for 1000 files, but a script in a test folder of a plugin below `.claude/` then gets a `run` sign that it does not get today; (b) a marked copy of the function in both scripts — two copies to change together; (c) the plugin folders as a pattern in the awk program — another list, and it cannot see a `.claude-plugin/`; (d) as (a), and the command answers `claude`, `plugin` or `no` — the same list and cost, and the two kinds stay apart; the build chose (d) because AC-3 gives a plugin's script no sign, as today.
- D-3: (a) count them in a test folder, and the three in `.claude/plans/` — no merge of the 300 changes; (c) count all of them in `.claude/plans/` — the session then starts for a file that its diff does not name; (b) keep the two exceptions — a file that sessions load then depends on the folder's name. The agent (user-delegated) chose (a) because it costs only the order of the lines.
- D-4: (a) the `.claude/` folders alone — a script there counts today, and only the exception for test folders goes; (b) also each script of a plugin — most merges of a plugin repo would start a session; (c) leave test folders out for scripts — one file type keeps a name exception. The agent (user-delegated) chose (a) because it is the same rule for both file types at no measured cost.
- D-5: (a) the present list, the `.claude/` lines for a plugin included — one more session in 300 merges, and prose starts nothing; (c) the `.claude/` lines stay with `.claude/` — one text then counts in one instruction folder and not in another; (b) every change of an instruction file — #1866 counted 167 more of 927 merges for it. The agent (user-delegated) chose (a) because new kinds of signs are out of scope.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: in `outsider-signals-selftest.sh`, an added line `npx tool` gives a `run` line for `.claude/skills/x/repo-1-decisions.md` and `.claude/skills/x/fixtures/a.md` (both are `no_run` cases today and turn around), for a rule and a skill in a folder named `tests` or `spec`, for a `-decisions.md` file in `.cursor/rules/`, and for a skill and an agent of a plugin whose folder holds `.claude-plugin/`. The lines `command: x` and an exclamation mark before a backtick give it for a plugin's skill too. A rule whose name holds a quote or a backslash gets its `run` line, in git's form of the name
AC-2: the same line gives a `run` line for `tests/CLAUDE.md` and `.claude/plans/CLAUDE.md`, and none for `.claude/plans/GEMINI.md`
AC-3: a changed `.claude/skills/x/fixtures/a.sh` (a `no_run` case today), and a changed and a deleted script in `.claude/hooks/tests/`, give a `run` line, and a script in a plugin's skill and the plugin's `hooks/hooks.json` give none
AC-4: the line `npx tool` gives no `run` line for `docs/plans/repo-1-decisions.md`, `.claude/plans/repo-1-decisions.md`, `tests/a.md` and a `skills/` folder with no `.claude-plugin/` above it, and prose in a plugin's skill gives none
AC-5: a copy of `outsider-signals.sh` in a folder without `plain-review.sh` ends with exit 2, a line on stderr and no output on a diff that it can read

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The set of files with a `run` line | decided (D-1) |
| S-2 | The `run` line of a script under `.claude/` | decided (D-4) |
| S-3 | The command `loaded` of `plain-review.sh` | decided (D-2) |
| S-4 | Arguments, output form and exit codes of `outsider-signals.sh` | out-of-scope — they do not change |
| S-5 | The diff and the tree of the blind reviews | out-of-scope — `loaded()` itself does not change |

## Checks

- `bash plugins/dev-pipeline/tools/plain-review-selftest.sh`

## Intake steps

Requirements: unattended. The ticket had no criteria, so this intake wrote AC-1 to AC-5 into it. 2 blockers, both on the wording. Both are settled, in D-1 and D-5. It advised to leave test and plugin folders out, and D-1 says why they are in. Plan questions: 2 points. Changed: 2 (D-5 with D-7, and D-3). implementability-probe: complete, 5 criteria covered. 3 guess-points, all settled from the code in D-2 and D-5.

Split: not triggered. One rule in two scripts of one folder.

Explore: done. Read both scripts, their suites, the callers and the records of #1866, #1868 and #1876. Built a prototype outside the repo and ran it on 300 merges and on a small test repo.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: classifier-differential opus 6 · loader-ground-truth opus 6 · exemption-provenance opus 6 · flag-cost-and-callers opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | classifier-differential | The two scripts differ on the name clause inside the `.claude/` folders (`outsider-signals.sh:56`) | already-had | already had — D-1 |
| F-2 | classifier-differential | They also differ on plugin folders and on `fixtures` folders (`plain-review.sh:313`) | new | became D-1 |
| F-3 | classifier-differential | `outsider-signals.sh` counts `.cursor`, `.gemini` and `.codex`, and `loaded()` does not | already-had | already had — D-1 |
| F-4 | classifier-differential | They differ on `CLAUDE.md` in `.claude/plans/` (`outsider-signals.sh:56`) | new | became D-3 |
| F-5 | classifier-differential | Which line moves decides the result, and no order of lines covers plugin and fixture folders | new | became D-1 |
| F-6 | classifier-differential | A present case expects no sign for a `-decisions.md` file in a skill (`outsider-signals-selftest.sh:213`) | already-had | already had — D-1, Test intent |
| F-7 | loader-ground-truth | Claude Code loads rules, agents, commands and output styles by folder (its public docs) | already-had | already had — D-1 |
| F-8 | loader-ground-truth | The name clause stands before the lines for instruction files | already-had | already had — D-1 |
| F-9 | loader-ground-truth | Without the clause, records in the plans folders still give no sign | new | became D-1 |
| F-10 | loader-ground-truth | A supporting file of a skill loads only when the skill points to it | not material | not material — `loaded()` counts it too |
| F-11 | loader-ground-truth | The rule on test folders stands before the instruction folders (`outsider-signals.sh:55`) | new | became D-1 |
| F-12 | loader-ground-truth | The two folder lists differ in both directions | new | became D-2 |
| F-13 | exemption-provenance | The name clause has no recorded reason (commit 2250c430) | new | became D-6 |
| F-14 | exemption-provenance | The clause changes the result only inside instruction folders | new | became D-1 |
| F-15 | exemption-provenance | No case covers a record in a plans folder | new | not a row — Test intent of AC-4 |
| F-16 | exemption-provenance | The other exceptions come from delegated rows of #1866 and win over instruction folders | new | became D-4 |
| F-17 | exemption-provenance | `plain-review.sh` decides by folder since two delegated rows of #1868 and #1876 | already-had | already had — D-1 |
| F-18 | exemption-provenance | The script cannot know a configured plans folder (`second-shift.config.schema.json:154`) | not material | not material — only one inside an instruction folder is affected |
| F-19 | flag-cost-and-callers | Of 300 merges, 149 are flagged today | not material | not material — the base of D-7 |
| F-20 | flag-cost-and-callers | Plugin folders add a line on 14 merges and start 5 more sessions | new | became D-7, which counts one more line form |
| F-21 | flag-cost-and-callers | One session takes 62 to 167 seconds and $0.52 to $2.50 | new | became D-7 |
| F-22 | flag-cost-and-callers | A session that fails twice ends the run (`run.sh:2653`) | not material | not material — present behavior, all 18 recorded sessions ended well |
| F-23 | flag-cost-and-callers | The outsider session gets the text of a newly flagged file in its diff, or its name | not material | not material — no gap follows for this ticket |
| F-24 | flag-cost-and-callers | Two present cases cover a `fixtures` folder in a skill | already-had | already had — D-1 |
| F-25 | premortem | A change of two lines leaves the plugin folders out | new | became D-1 |
| F-26 | premortem | A change of two lines leaves the test folders as they are | new | became D-1 |
| F-27 | premortem | `CLAUDE.md` in `.claude/plans/` gives no sign, and in `docs/plans/` it does | new | became D-3 |
| F-28 | premortem | To replace the awk rule by `loaded()` alone would lose `.cursor`, `.gemini` and `.codex` | new | became D-2 |
| F-29 | premortem | The title can be read as a sign on every edit | new | became D-5 |
| F-30 | premortem | A build can drop the present case in place of turning it around | new | not a row — Test intent of AC-1 |

### Snapshot

    The brief of this intake named the fan-out pool and a list of recommendations, so the session read them first. This snapshot therefore holds only what the ticket, the two scripts and their suites show without the pool.

    Register:

    - Which files count: the files that `loaded()` in `plain-review.sh` names by folder. The name clause of `outsider-signals.sh` goes.
    - One rule or two: open. Either a shared function or a change of the order of two lines.
    - When a file counts: as today, when an added line runs or fetches something.

    Facts:

    - `outsider-signals.sh` has a name clause before its lines for instruction files, and the suite has a case for it.
    - `outsider-signals.sh` takes no plans folder.
    - A record in a plans folder is a text document outside the instruction folders.

</details>
