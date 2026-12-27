# Decision record — #1805 Remove the scratch-folder hook and delete command; keep the doctor's disk report and the no-copy rule

Receipt: v8

## Summary

The `second-shift` plugin loses its session-start hook, the script that deletes scratch folders, their tests and the option `scratch_cleanup_days`. `/second-shift:doctor` keeps its disk part. It finds the scratch folders itself, reports their size and the three largest, and warns above 10 GB. It deletes nothing and names no command for them. The rule against repo copies stays as it is. The removed scripts can delete real folders, so D-6 says which files nobody runs.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The four files in `plugins/second-shift/hooks/` go. The whole `userConfig` block in the plugin's `plugin.json` goes, and `version` is not touched. The line of the hook's suite in `tools/slow-suites.txt` goes. The disk part of the doctor stays. The rule against repo copies stays unchanged in the reviewer, intake and shakedown texts, in the onboard skill and in `docs/onboarding.md`. | user-answered | intent |
| D-2 | Did a release ship the hook or the option? | No. So nobody has to migrate. The PR title has no `!`, and no commit has a `BREAKING CHANGE:` footer. Only one option exists, `scratch_cleanup_days`. The ticket's "two options" means this one. run: `git show v21.1.0:plugins/second-shift/.claude-plugin/plugin.json \| jq -c .userConfig` → null. run: `git ls-tree v21.1.0 plugins/second-shift/` → no `hooks` entry | codebase-derived | fact |
| D-3 | How the doctor finds the scratch folders | The path rule and the folder rule of today move into `doctor.sh`, with the same result. The base is `$CLAUDE_CODE_TMPDIR` when it is set, else `/private/tmp` on macOS, else `$TMPDIR` or `/tmp`. Windows shells have no base. The area is `claude-<uid>` in that base. It counts only when it is an absolute path to a real folder of this user and no link. The folders are those directly inside a session's `scratchpad`. No other code of the script moves. | user-delegated | intent |
| D-4 | What the doctor prints about scratch folders | One `OK` line with the size, or one `WARN` line above 10 GB. Then the three largest folders with their sizes, as today. The warning says to delete by hand the folders that no session needs. It names no command. With no scratch area it prints one `note` line that says so. The notes on the window and on the option go. The list of folders that would go and its count go too. The option in the user settings is no longer read. | user-delegated | intent |
| D-5 | Which cases of `doctor-selftest.sh` change | These go: the guard and each use of `GUARD_BIN`, the moved clock, both option fixtures, and the cases on the window, the dry-run counts, the 20-line list, the printed command, `--approved`, the hook that is off and the guard's own check. All other disk cases stay, also the one that nothing is deleted. The suite keeps its own `HOME`, `TMPDIR` and `CLAUDE_CODE_TMPDIR`, which hold it in its fixture. The warning case also checks that the scratch warning names no script and no `rm`. Keep one small third folder in that fixture: the two large ones are exactly at the limit and give no warning. | user-delegated | intent |
| D-6 | What nobody runs, and how a proof is given | This binds the build, the review and every agent that they start. Never run or source `scratch-cleanup.sh` or `scratch-cleanup-selftest.sh`, in any checkout or copy, with any flag. Never run `doctor.sh` or `doctor-selftest.sh` in a tree where `plugins/second-shift/hooks/` exists or `doctor.sh` still names the script. Never make a proof on a copy with code removed or on the old code. A reading is the proof, also where `docs/testing.md` asks to see a guard fail once. One commit deletes the hook folder, removes its line in `tools/slow-suites.txt` and changes both doctor files. Run no suite before that commit's edits are complete. | user-delegated | intent |
| D-7 | Which docs change | `docs/inventory.md`: the hooks cell of `second-shift` says `none`, and the "Old scratch folders" bullet goes. The plugin's `README.md`: the "Old scratch folders" section goes, and the sentence says that it has no hooks and no agents. The doctor's `SKILL.md`: the paragraph on deleting old scratch folders goes. The rule there to run no cleanup command without the user's yes stays. `docs/privacy.md`, `docs/onboarding.md` and the onboard skill say nothing about the hook, so they stay. run: `git grep -nE 'scratch[-_]cleanup\|Old scratch folders\|one hook' origin/main -- '*.md' ':!docs/plans'` → hits only in `docs/inventory.md`, the plugin's `README.md` and the doctor's `SKILL.md` | codebase-derived | fact |
| D-8 | Does a manifest, a lint or another test need a change? | No. `plugin.json` names no hook file, and no lint, schema, catalog entry or install test names the hook, the guard or `userConfig`. run: `git grep -lE 'scratch[-_]cleanup\|selftest-guard\|GUARD_BIN\|userConfig' origin/main -- . ':!docs/plans' ':!plugins/second-shift'` → only `docs/inventory.md` and `tools/slow-suites.txt` | codebase-derived | fact |
| D-9 | What the release page says | The first sentence of the `Changelog:` entry says two things. The doctor now reports disk, and the hook, the command and the option for old scratch folders are gone before any release had them. The entry ends with `Migration: none`. The merged commit that added the hook still puts two false texts on the page: "first hook", and the advice to set `scratch_cleanup_days`. A person corrects both in the GitHub release right after it is published, and keeps that commit's other row, on the rule against repo copies. The PR body names this under "Before you merge". | user-delegated | intent |
| D-10 | Which criteria have no test | AC-4 and AC-5. AC-4 is only docs text. AC-5 is only the text of a release note. The review reads both. | user-delegated | intent |

Options weighed:

- D-1: (a) cut the hook, the command, the option and their tests, and keep the rule and the doctor's disk part — macOS already removes unused files there, and the only code that deletes folders outside a repo goes; (b) keep all of it — it helps mostly on Linux, and its suite stays a risk for the machine that runs it. The operator (user-answered) chose (a) because Linux does not justify the code. Operator: "File the cleanup, we dont care linux that much"
- D-3: (a) move today's two rules into `doctor.sh` unchanged — the report stays the same on every system, and about 15 lines move; (b) move them without the Linux and Windows branches — three lines fewer, but a doctor on Linux then finds no folders unless `CLAUDE_CODE_TMPDIR` is set; (c) measure the whole `claude-<uid>` folder — the simplest code, but the size then holds files that are no scratch folders. The agent (user-delegated) chose (a) because the ticket keeps the report, and an unchanged rule is the easiest to review.
- D-4: (a) a warning that says to delete by hand, with the three largest folders below it — a person sees what to look at first; (b) a warning with an `rm` command for each of the three — quicker, but a session that is still open can use such a folder. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-5: (a) remove the guard and the cases of the removed code, and keep the other disk cases — the suite then tests what the doctor does; (b) keep the guard and move its file — it guards against a script that no longer exists. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-6: (a) a reading is the proof, and no old code runs — no run can reach a real folder; (b) a run on a copy with stand-in commands — it shows the red case, but such a run deleted real folders of a machine before. The agent (user-delegated) chose (a) because the ticket forbids (b).
- D-9: (a) No new mechanism: a person corrects the published page, as `docs/releasing.md` says — it costs one edit, and the page is wrong until then; (b) teach `scripts/derive-release.sh` to drop the text of an earlier commit — the page is right at once, but it is new release code for one case. The agent (user-delegated) chose (a) because the repo already has this step.
- D-10: (a) both exempt — a test could only look for words; (b) a grep of the docs as a test — the repo's test rules forbid a test that only proves words. The agent (user-delegated) chose (a) because no behavior is left to prove.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: `plugins/second-shift/hooks/` does not exist, `plugin.json` has no `userConfig`, and a search for `scratch-cleanup` and `scratch_cleanup` finds nothing outside `docs/plans`. The commands under Checks prove this. No new suite is needed, and the doctor's suite must not hold these words.
AC-2: the doctor prints the total size of the scratch folders and names the largest. At 10 GB it prints OK, and above it prints WARN. The warning names no script and no `rm`. The folders are all still there after the run. With no scratch area it prints a note, and the exit code does not change.
AC-3: the present cases on the old cache, the pipeline worktrees and the Docker volumes pass with their expected values unchanged.
AC-4: exempt — the docs stop describing the hook, and that is only text (D-10)
AC-5: exempt — what the release note says is only text (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The daily message at session start | decided (D-1) |
| S-2 | The option `scratch_cleanup_days` in `/config` | decided (D-1) |
| S-3 | The command line of `scratch-cleanup.sh` | decided (D-1) |
| S-4 | Doctor: scratch size at or below the limit | decided (D-4) |
| S-5 | Doctor: scratch size above the limit | decided (D-4) |
| S-6 | Doctor: no scratch area, or an empty one | decided (D-4) |
| S-7 | Doctor: old cache, worktrees and Docker volumes | out-of-scope — the ticket keeps these lines unchanged. |
| S-8 | Doctor: arguments and exit code | out-of-scope — the disk part never changes them, and this stays. |
| S-9 | The doctor skill, when a user asks for a deletion | decided (D-7) |
| S-10 | `docs/inventory.md` and the plugin's `README.md` | decided (D-7) |
| S-11 | The release page of the next release | decided (D-9) |
| S-12 | The log and preview files of the script in the Claude directory | out-of-scope — no release wrote them, and a person can delete them. |

## Checks

- test ! -e plugins/second-shift/hooks
- jq -e 'has("userConfig") | not' plugins/second-shift/.claude-plugin/plugin.json
- test -z "$(git grep -lE 'scratch[-_]cleanup|selftest-guard|GUARD_BIN' -- . ':!docs/plans')"
- bash scripts/check-frozen-files.sh origin/main

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable, no blockers. Its seven gaps are settled in D-2 to D-9 from the code. The probe found one guess-point on the release note, and D-9 now names the option.

Split: not split. The work is one removal and one rewrite of a doctor function, and it fits one PR.

Explore: done. Read the hook's script and guard, the doctor and its suite, the docs, the lints, the release scripts and the test runner. No removed script was run.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. AC-5 is met by the commit text. The correction of the published page is in D-9.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
