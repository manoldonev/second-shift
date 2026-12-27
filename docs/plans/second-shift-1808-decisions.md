# Decision record — #1808 The rule against repo copies also forbids git worktrees, and the doctor's delete advice cannot be followed

Receipt: v8

## Summary

The rule against repo copies gets two clear texts. The general line names a git worktree as the only second tree that an agent makes, and says who removes it. The leaf agents keep a stricter text: no second tree and no install. The doctor compares the whole temp area of Claude Code with its limit, gives delete advice that a person can follow, and also reports the repo's other linked worktrees. It still deletes nothing.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Nobody answered a question in this intake. It ran unattended.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Text of the general line | This text, as one list item: "Agents work in the checkout or git worktree that they were given, and they can install dependencies there. They read another branch with `git show <ref>:<path>`. When they need a second tree, for example to run another branch, they make a git worktree outside the temp and scratch folders, never a copy or clone of the repo. Before they report, they remove each worktree that they made, or report its path when it holds work to keep. Copies that a shipped script or test makes are not covered." | user-delegated | intent |
| D-2 | Who removes a second tree | The agent that made the worktree, before it reports. It uses no force. When the worktree holds work to keep, the report gives its path. When the session ends early, the doctor's line of D-8 shows what is left. | user-delegated | intent |
| D-3 | Text of the leaf rule | This text, as one paragraph: "**Work in the checkout that you were given, a git worktree included.** Make no second tree: no copy or clone of the repo and no worktree. Do not run an install. Read another branch with `git show <ref>:<path>`. When a claim needs a run of another branch, do not run it, and say so in your report." | user-delegated | intent |
| D-4 | Which files hold the leaf rule | Six: the reviewer baseline, and the agents `intake-lens`, `intake-lens-writer`, `codebase-explorer`, `plan-reviewer` and `implementability-probe`. The six copies stand in one new `LOCKSTEP` block. Its name is the build's choice. In `intake-lens` the text leaves the bullet list, so that the copies are equal. `docs/testing.md` adds the block to its list of copies that stay marked, with the reason: a skill for one paragraph costs more than the copies. | user-delegated | intent |
| D-5 | Text of shakedown's hard rule 7 | "Work in the checkouts that preflight picked. Make no second tree: no copy or clone of a repo and no worktree. Do not run an install. Read another branch with `git show <ref>:<path>`. A check that needs a run of another branch goes under "Not run live"." It has no marker, because its first sentence and its last one differ from D-3. | user-delegated | intent |
| D-6 | Where the general line stands | In three places, all in the present `agent-copy-rule` block: `docs/onboarding.md`, the onboard skill, and the root `CLAUDE.md` of this repo. The block holds the code fence in each place, as today. In `CLAUDE.md` it is a short section of its own. | user-delegated | intent |
| D-7 | What the doctor measures and prints for the temp area | The total is the whole area that `scratch_area` finds. The three largest folders directly inside a `scratchpad` are listed, as today. At or below the limit, the `OK` line gives the size. Above it, the `WARN` line gives the path of the area and the size, and says: "Delete a folder in it by hand only when you know what it is, such as an old repo copy. A session that is open, or that you resume later, can still need its files." It names no command. With no folder to list, the line ends there. The limit stays 10 GB. The missing area stays a `note`. | user-delegated | intent |
| D-8 | What the doctor prints for other worktrees | One new line, "other worktrees of this repo", after the pipeline line. It covers each entry of `git worktree list` except the main checkout, those inside the pipeline's worktree folder, and those whose folder is gone. The limit is the same 10 GB, over their total size. At or below it: `OK` with the size and the three largest paths. With none: `OK` and "none". Above it: `WARN`, and `git worktree remove <path>` for the three largest, quoted as in the pipeline line. The warning says to use it for one that holds nothing you need. Outside a git repo there is no such line. | user-delegated | intent |
| D-9 | What happens to old text in other repos | One `Migration:` row in the `Changelog:` trailer tells a repo whose `CLAUDE.md` holds the old line to replace it with the line in `docs/onboarding.md`. No code or skill looks for the old line. | user-delegated | intent |
| D-10 | Which criteria have no test | AC-1, AC-2 and AC-7. They are only instruction text, docs text and a release note. The review reads them. `check-lockstep-pairs.sh` compares the marked copies. | user-delegated | intent |
| D-11 | Which docs name the disk report | `docs/onboarding.md`, section "Verify", and `plugins/second-shift/README.md`. Both name the temp area and the other worktrees. run: `git grep -liE 'scratch folders' origin/main -- '*.md' ':!docs/plans'` → `docs/onboarding.md` and `plugins/second-shift/README.md` | codebase-derived | fact |
| D-12 | Do the present suite cases hold? | Not all. `doctor-selftest.sh` puts a folder beside a scratchpad and expects that it does not count. That expectation turns around. Its stand-in `du` knows two call forms, so a new form needs an answer there. The cases on "deletes nothing" and on "no script and no rm" stay, and also cover the new line. run: `git grep -c 'Neither is directly inside a scratchpad' origin/main -- plugins/second-shift/skills/doctor/tools/doctor-selftest.sh` → 1 | codebase-derived | fact |
| D-13 | Does `git worktree remove` protect work? | Yes, without force. It refuses a worktree with changed or untracked files, and a locked one. It removes a worktree that holds only ignored files, such as an install. Checked in a new test repo. run: `git worktree remove <path>` → exit 128 with an untracked file, 128 with a lock, 0 with ignored files only | codebase-derived | fact |
| D-14 | Can one read of the disk give the total and the folders? | Yes. A folder directly inside a scratchpad is four levels below the area. Checked on macOS. run: `du -k -d 4 <area>` → the last line is the total, 8206968 KB, and the folders in scratchpads add up to 8104300 KB | codebase-derived | fact |

Options weighed:

- D-1: (a) a general ban on copies that names the git worktree as the one second tree — a session has a route to run another branch, and it owes a removal; (b) a ban by place only, no copy in a temp folder — short, but a copy can go to a sibling folder; (c) no second tree at all for any session — no disk use, but it forbids what Claude Code documents and leaves a real need without a route. The agent (user-delegated) chose (a) because it keeps the disk goal and does not contradict the docs of Claude Code.
- D-2: (a) the agent that made it — each tree has an owner, but a session that dies leaves one; (b) only worktrees that Claude Code makes and sweeps — no duty for the agent, but the sweep waits for `cleanupPeriodDays`, and `-p` runs are not cleaned; (c) the pipeline's sweep — it removes only the worktrees of its own tickets, so new deleting code is needed. The agent (user-delegated) chose (a) because it needs no code.
- D-3: (a) stricter than the general line — a leaf agent reports the need and the session that started it decides; (b) the general line for all — one text, but each of many parallel reviewers may then make a worktree and an install. The agent (user-delegated) chose (a) because the ticket allows it and a leaf agent only reads and reports.
- D-4: (a) all four agents that have Bash and do not load the baseline — each gets one paragraph; (b) none, because a subagent also loads the repo's `CLAUDE.md` — fewer copies, but a repo without the line leaves them with no rule. The agent (user-delegated) chose (a) because they run in every repo, also in one without the line.
- D-5: (a) its own sentence — it keeps "the checkouts that preflight picked" and sends the check to a section that the report has; (b) the text of D-3 word for word — one more equal copy, but shakedown works in more than one checkout. The agent (user-delegated) chose (a) because the text must fit what shakedown does.
- D-6: (a) add the line to this repo's `CLAUDE.md` in the compared block — main sessions here get the rule, and the line loads in each session; (b) leave it out — no new text, but the sessions that work here most have no rule. The agent (user-delegated) chose (a) because the ticket asks for it and one revert undoes it.
- D-7: (a) the whole area for the total, and the advice of the row — a layout change can no longer give an OK line with 0 MB, but the total holds some files that are no scratch folders; (b) keep the present total — an earlier record chose it because its line said "scratch folders", and it misses loose files; (c) an age rule in the advice — simple to follow, but an old folder can belong to a session that is resumed. The agent (user-delegated) chose (a) because about 1 percent of extra files does no harm, and a false OK does.
- D-8: (a) every linked worktree that git knows — it finds each tree that the rule allows, in any folder; (b) measure `.claude/worktrees` only — one more folder, but a worktree made beside the repo stays unseen; (c) report no other worktree — no code, but the new rule then moves the disk use out of sight. The agent (user-delegated) chose (a) because the rule sends agents to worktrees in any folder outside temp.
- D-9: (a) one migration row — a person replaces one line; (b) the doctor or the onboard skill finds the old line — it also reaches a person who does not read the release page, but it is code for a text that few repos hold. The agent (user-delegated) chose (a) because the line is one release old.
- D-10: (a) exempt — the review reads the texts; (b) a search for the words in the files — it proves only that the files hold words. The agent (user-delegated) chose (a) because this repo's test rules refuse (b).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: exempt — the general line is only instruction text, and no test can prove what it says (D-10)
AC-2: exempt — the leaf rule and shakedown's rule are only instruction text, and no test can prove what they say (D-10)
AC-3: files of the temp area that are in no scratchpad folder count toward the limit. With an area above the limit and no scratchpad folder at the known depth, the doctor warns and does not print an OK line. The three largest scratchpad folders are listed.
AC-4: above the limit, the scratch warning gives the path of the area and its size, and prints no command and no script name. At the limit there is no warning.
AC-5: a linked worktree outside the pipeline's folder is in the new line with its size. The main checkout, a worktree in the pipeline's folder and one whose folder is gone are not. Above the limit, the line warns and prints `git worktree remove` with the path of the largest one.
AC-6: after a run with every disk line above its limit, each fixture folder and each worktree is still there, and the exit code is the count of FAIL lines.
AC-7: exempt — two docs sentences and one release note are only text (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The general line, three copies | decided (D-1, D-6) |
| S-2 | The leaf rule, six copies | decided (D-3, D-4) |
| S-3 | Shakedown's hard rule 7 | decided (D-5) |
| S-4 | Doctor: temp area at or below the limit | decided (D-7) |
| S-5 | Doctor: temp area above the limit | decided (D-7) |
| S-6 | Doctor: no temp area | decided (D-7) |
| S-7 | Doctor: other worktrees, none or some | decided (D-8) |
| S-8 | Doctor: other worktrees above the limit | decided (D-8) |
| S-9 | Doctor: run outside a git repo | decided (D-8) |
| S-10 | Doctor's exit code | out-of-scope — the disk part never changes it, and AC-6 holds that |
| S-11 | Docs that describe the disk report | decided (D-11) |
| S-12 | The release page of the next release | decided (D-9) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket had no criteria, so intake wrote AC-1 to AC-7 into its body from the settled rows. It also corrected the body on background sessions, on the sweep of worktrees and on the two present rule texts. spec-reviewer: two blockers and eight gaps. D-1 to D-9 settle them. Two points are named as out of scope in the ticket. The probe found no guess-point and all seven criteria covered.

Split: not split. The new rule sends agents to worktrees, and the doctor's new line shows them. The work is about ten text edits, one script and its suite, and fits one build session.

Explore: done. Read the five rule texts, all agent definitions with Bash, `doctor.sh` and its suite, the lockstep check, `docs/testing.md`, `plain-review.sh`, the worktree sweep in `run.sh`, the record of the last doctor change, the macOS temp cleaner, the systemd defaults and five pages of the Claude Code docs.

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
