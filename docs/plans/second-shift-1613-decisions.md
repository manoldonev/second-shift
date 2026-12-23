# Decision record — #1613 Delete the bot tools that the lane no longer uses

Receipt: v6

## Summary

The lane already writes as the operator. This ticket deletes the four bot scripts and their three suites. Intake then writes with plain `gh`, and `design-faithful` commits with plain `git commit`. Neither searches for dev-pipeline any more. No code of the lane changes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.


## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the tools go | Yes. The operator was asked about filing, building and merging this second part and answered "Yes, all of it". | user-answered | intent |
| D-2 | Which files go | From `plugins/dev-pipeline/tools/`: `gh-bot.sh`, `bot-commit.sh`, `install-gh-bot.sh`, `claim-issue.sh`, `gh-bot-selftest.sh`, `bot-commit-selftest.sh` and `claim-selftest.sh`. Their three rows in `scripts/no-archeology-baseline.tsv` go too. No other script is deleted. | user-delegated | intent |
| D-3 | How the build deletes them | With plain `rm <file>` for each named file, and then `git add <path>` for each path. The operator's settings deny `git rm`. The operator accepts this form for deletions that a ticket asks for. Do not stop on the denial. run: `jq '.permissions.deny' ~/.claude/settings.json` → holds `Bash(git rm*)`; `gh api repos/manoldonev/second-shift/pulls/1618/files --paginate --jq '.[] \| select(.status=="removed") \| .filename'` → 5 files that a lane build deleted | codebase-derived | fact |
| D-4 | What still calls the four scripts | Two instruction files: `split.md`, which `receipt.md` refers to, and the `design-faithful` skill, which its agent refers to. The scripts also call each other. No hook command, workflow, template or other script runs one. run: `git grep -lE '(^\|[^a-z-])(gh-bot\|bot-commit\|install-gh-bot\|claim-issue\|claim-selftest)\|GH_BOT_SH' -- . ':!docs/plans' ':!docs/migrations' ':!CHANGELOG.md' ':!CLAUDE.md' ':!.claude/second-shift' ':!*/corpus-live.json'` → 26 files: the 7 of D-2, those 4 files, and 15 that only name a tool | codebase-derived | fact |
| D-5 | Intake's tracker writes | Plain `gh`, with the same arguments, in `split.md` and `receipt.md`. The search for dev-pipeline and the status call go. The present fallback stays, for a `gh` write that fails: give gh's error, print the exact command for the operator, wait for pasted slice numbers after a failed slice creation, and go on. The sentence that the label names are the defaults of the config's `tracker.labels` stays. The jira delta stays. When a slice may be created does not change. | user-delegated | intent |
| D-6 | The commit of `design-faithful` | `git commit -m "<the same message>"`, run from inside the repo or worktree, without `git -C`. The search for dev-pipeline goes, in the skill and in the agent. The words "via bot identity" go from the skill's opening, where they wrap over two lines, and from the agent's `description`. When a hook denies the commit, fix what it names in your own change and commit again. When the fault is not in your change, return `"committed": false` with the reason in `summary`. No `Co-Authored-By` replacement: Claude Code tells its sessions to add their line. | user-delegated | intent |
| D-7 | What a consumer sees in those commits | The commit hooks now see them. The type-check runs in a repo that configures one, and a red type-check denies the commit. Before, the commit went through a script, which the hooks do not match. The type-check judges the checkout of the session's current directory, as it does for every commit today. run: `jq -r '.hooks.PreToolUse[].hooks[].if' plugins/dev-pipeline/hooks/hooks.json` → `Bash(git commit *)` and `Bash(git -c * commit *)` | codebase-derived | fact |
| D-8 | The commit hooks | Every `if`, `command` and `timeout` value in both `hooks.json` files stays. Only the `description` of dev-pipeline and the status messages that say "bot-identity commit" change. They name the form `git -c`. The hook line in both `SECOND-SHIFT.md` copies changes the same way. | user-delegated | intent |
| D-9 | The "never through `gh-bot.sh`" sentences | Only those words go, in `frame-compare` (two places) and `review-lead`. In the second place of `frame-compare` the clause ends "or a bot token", and it goes whole. The rules beside them stay: the operator's own login, never run it again, never post it another way. `review/SKILL.md` has no such words left and does not change. run: `grep -c 'gh-bot' plugins/dev-pipeline/skills/review/SKILL.md` → `0` | user-delegated | intent |
| D-10 | Test cases that change | (p9) in `post-pending-review-selftest.sh` runs with the fake `gh`, and its wrapper and its last clause go, in the header comment too. It still proves that gh's error is printed, that the exit is not zero and that there is one create. (o1) in `run-operator-selftest.sh` drops only the name `bot-commit` from its three patterns. The comment in `pre-commit-typecheck-selftest.sh` loses its reference to `claim-selftest.sh`. No other case changes. | user-delegated | intent |
| D-11 | Docs and comments that name a tool | `docs/namespaces.md` says that one file searches for dev-pipeline and loses the two other bullets. `docs/config-schema.md` and the schema's description of `tracker.labels` lose `claim-issue.sh`. The github tracker README loses its three tool rows and its words on bot-identity rules. The tracker README names plain `gh` for the status row and loses the section on why the tools live in `../`, with each pointer to it. `second-shift-unclaim.sh` names `run.sh` as the script that adds the label. The tool list in both `SECOND-SHIFT.md` copies loses the three names. | user-delegated | intent |
| D-12 | Files of the ticket's first list that do not change | `check-config-shadowing.sh` names no tool. In `doctor.sh`, its fixture and `config-diff-guard-selftest.sh` only the old config block appears. A consumer can still have that block, so these stay. run: `grep -cE 'gh-bot\|bot-commit\|claim-issue' plugins/dev-pipeline/tools/check-config-shadowing.sh plugins/second-shift/skills/doctor/tools/doctor.sh plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh` → `0` for each | codebase-derived | fact |
| D-13 | `CLAUDE.md` | Do not edit it here. #1608 deletes the paragraph on coverage and the list of exceptions, which hold every mention. The two builds then share no line. Until #1608 merges, the two paragraphs name files that are gone. The review does not hold this diff to them. Departs from the ticket's Scope: it listed `CLAUDE.md` among the files to update. | user-delegated | intent |
| D-14 | `.claude/second-shift/review-context.md` | Not in this PR. A lane build cannot edit that directory. The operator's session corrects its three lines on the bot and on `claim-issue.sh` by hand after the merge. The review does not hold this diff to those lines. run: `sed -n 17,21p plugins/dev-pipeline/tools/lane-permission-hook.sh` → files in a subdirectory of `.claude/` are denied, and `.claude/SECOND-SHIFT.md` is allowed | codebase-derived | fact |
| D-15 | The migration note | The present `tracker.bot` section of `docs/migrations/v2-to-v3.md` gets the names of the four scripts. A script or a permission rule of a consumer that calls one must use plain `gh`, or plain `git commit`. The section also says that intake and `design-faithful` now write as the operator, and it states D-7. No new section and no new file. | user-delegated | intent |
| D-16 | The wrapper that `install-gh-bot.sh` generated | It is a file in the engineer's home directory and needs no plugin. It keeps working until its owner deletes it. The note already says to delete it. Add no code for it. run: `sed -n '/WRAPPER_EOF$/,/^WRAPPER_EOF/p' plugins/dev-pipeline/tools/install-gh-bot.sh` → a script that calls only `openssl`, `curl`, `jq` and `gh` | codebase-derived | fact |
| D-17 | An older plugin beside a new dev-pipeline | No code. An older `design-faithful` finds no script and makes a plain `git commit`. An older intake prints each `gh` command for the operator. Both files say so today. run: `grep -c 'make a plain' plugins/design-toolkit/skills/design-faithful/SKILL.md` → `1`; `grep -c 'make no bot write' plugins/intake-toolkit/skills/intake/split.md` → `1` | codebase-derived | fact |
| D-18 | PR title and trailers | `refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator`. The body has a `BREAKING CHANGE:` line that names the four scripts, and a `Changelog:` trailer with a `Migration:` line that names the note and D-7. No version file and no `CHANGELOG.md` changes. | user-delegated | intent |
| D-19 | Tests for AC-2 and AC-3 | Both are exempt. They change only instruction text of a skill, an agent and two intake stage files. The operator said for this batch: "Delegate wording-only skips". The first and the fourth command under Checks show that no lookup is left. | user-delegated | intent |
| D-20 | Whether AC-1 needs a test | "No test". The first two commands under Checks search the tree for the deleted files and names on each pushed head, and the run is red when one is left. | user-answered | intent |
| D-21 | Whether AC-4 needs a test | "No test". The last two commands under Checks compare the hook patterns with today's on each pushed head. After this ticket nothing guards them. | user-answered | intent |

Options weighed:

- D-1: (a) delete them — only viable option. The operator had already decided it.
- D-2: (a) the four scripts with their suites — nothing uses them after this change; (b) keep `claim-issue.sh` for consumers — no doc tells a consumer to call it, and it reads the removed key. The agent chose (a) because AC-1 asks for it.
- D-5: (a) No new mechanism: plain `gh`, with the present print-the-command fallback when a write fails — the lane already writes this way; (b) always print the commands — more steps for the same author; (c) stop on a failed write — an intake then loses work that it did already. The agent chose (a) because AC-2 asks for it and the fallback is there today.
- D-6: (a) `git commit` from inside the worktree — the commit hooks see it, and they judge the checkout of the current directory; (b) `git -C <dir> commit` — safe from a wrong directory, but no hook pattern has this form. For a denied commit: (c) return `committed: false` with the reason — the caller sees it; (d) say nothing — the present contract only knows `true`, so a denied commit could be reported as made. The agent chose (a) and (c) because AC-3 and AC-4 then agree, and no failure is hidden.
- D-8: (a) change only the texts — the behavior cannot move; (b) drop the second pattern — a session can still type that form. The agent chose (a) because AC-4 asks for it.
- D-9: (a) remove only the words on the tool — the rules stay; (b) remove the whole sentences — the ban on a second try goes with them. The agent chose (a) because the ban is about double posts, not about the bot.
- D-10: (a) keep each case with its other proofs — no cover is lost; (b) delete the cases — the proof of one create goes. The agent chose (a) because the ticket asks to keep that proof.
- D-11: (a) correct each mention — a search then finds none; (b) leave the comments — a reader looks for a file that is gone. The agent chose (a) because AC-1 asks for it.
- D-13: (a) #1608 owns `CLAUDE.md` — both builds can run at the same time; (b) edit two clauses here — #1608 deletes the same lines, so the second merge conflicts; (c) build one after the other — slower, with no gain. The agent chose (a) because #1608 removes every mention anyway.
- D-15: (a) extend the present section — config-lint already sends people there; (b) a new section — the same change told twice. The agent chose (a) because it is one removal in two steps.
- D-18: (a) `refactor` with the breaking mark — a consumer script that calls a tool breaks, and nothing new is added; (b) `feat` with the mark — the same version step, but it claims a new capability; (c) no mark — a patch that deletes files which the old setup guide told people to run. The agent chose (a) because the repo asks for the honest verb. The first part waits in the open release PR for v20.0.0. When this ticket merges before that release, both go out in one major version. Otherwise this one makes the next.
- D-19: (a) exempt — honest, and the review reads the text; (b) a selftest that greps the prose — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-20: (a) no test, with the commands under Checks as the proof — nothing guards against a return later; (b) a new suite that fails when a file or name comes back — it runs on every later change. The operator chose (a), as recommended.
- D-21: (a) no test, with the commands under Checks as the proof — nothing guards the patterns later; (b) a new suite that reads both hook files — it cannot prove that Claude Code fires the hook. The operator chose (a), as recommended.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — a deletion, proven by the first two commands under Checks (D-20)
AC-2: exempt — instruction text only (D-19)
AC-3: exempt — instruction text only (D-19)
AC-4: exempt — no pattern changes, proven by the last two commands under Checks (D-21)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The command lines of the four scripts | decided (D-2) |
| S-2 | Tracker writes that intake makes | decided (D-5) |
| S-3 | The commit that `design-faithful` makes | decided (D-6) |
| S-4 | Status messages of the commit hooks | decided (D-8) |
| S-5 | The migration note | decided (D-15) |
| S-6 | `SECOND-SHIFT.md`, which onboard copies into a repo | decided (D-11) |
| S-7 | The unclaim script, which onboard copies into a repo | decided (D-11) |
| S-8 | Copies of those two files that consumers already have | out-of-scope — only a comment and one inventory line there go stale, and nothing runs them. |
| S-9 | The release workflows and their App | out-of-scope — a release PR needs them. |

## Checks

- `! git grep -nE '(^|[^a-z-])(gh-bot|bot-commit|install-gh-bot|claim-issue|claim-selftest)|GH_BOT_SH' -- . ':!docs/plans' ':!docs/migrations' ':!CHANGELOG.md' ':!CLAUDE.md' ':!.claude/second-shift' ':!*/corpus-live.json'`
- `! git ls-files | grep -E '^plugins/dev-pipeline/tools/((gh-bot|bot-commit)(-selftest)?|install-gh-bot|claim-issue|claim-selftest)[.]sh$'`
- `! git grep -niE 'bot[- ]identity' -- . ':!docs/plans' ':!docs/migrations' ':!CHANGELOG.md' ':!.claude/second-shift' ':!*/corpus-live.json'`
- `! grep -rnE 'claude plugin list|installPath|DEV_PIPELINE_ROOT' plugins/intake-toolkit/skills/intake plugins/design-toolkit/skills/design-faithful plugins/design-toolkit/agents`
- `bash scripts/check-no-archeology.sh`
- `jq -e '[.hooks.PreToolUse[].hooks[].if] == ["Bash(git commit *)","Bash(git -c * commit *)"]' plugins/dev-pipeline/hooks/hooks.json`
- `jq -e '[.hooks.PreToolUse[].hooks[].if] == ["Bash(git commit *)","Bash(git -c * commit *)","Bash(git commit *)","Bash(git -c * commit *)"]' plugins/review-toolkit/hooks/hooks.json`

## Intake steps

Requirements: a written ticket, with four criteria. Its list of files was corrected against today's main. spec-reviewer: a small revision, no blocker. D-5, D-6, D-7 and D-9 take in its warnings on a failed write, a denied commit and the rules beside the removed words. implementability-probe: every criterion covered. It would stop only on OR-1 and OR-2. D-6 and D-9 take in its two other guess-points.

Split: not split. One deliverable. The edits are small and most are one line.

Explore: done. Searched the whole tree for the four scripts, the wrapper variable and the words on the bot identity. Read the four scripts, both hook files and their scripts, the intake and design files, the migration note and the lane's permission hook. Searched the consumer repos on this machine for a caller. Compared the files with those of #1608 and of the two open PRs.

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
