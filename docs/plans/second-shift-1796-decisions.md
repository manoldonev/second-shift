# Decision record — #1796 A run spends its rounds on an edit that the build may not make, such as a file in .claude/rules

Receipt: v8

## Summary

The build may not edit some files in `.claude/` that sessions load. This record calls them the person's files. A missing edit of such a file stays an open finding, so the PR is not approved. When only such findings are open, the run ends after that review, and its result names each file and edit. Intake records such an edit as a step for a person.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The person's files | Three forms, from the root of the repo: any file in a subfolder of `.claude/`, `.claude/settings.json` and `.claude/settings.local.json`. The denial rule of the hook does not change. The run's own record and plan are no person's files, also when `paths.plansDir` is in `.claude/`. The hook allows the record and the plan by name, and any file directly in `.claude/` but the two settings files. run: `grep -c 'lane sessions never edit it' plugins/dev-pipeline/tools/lane-permission-hook.sh` → 2, one denial for the subfolders and one for the two settings files | codebase-derived | fact |
| D-2 | How the review reports a missing edit of a person's file | As a `[blocker]` in `## Findings`, one finding for each file. It is written when the ticket or a record row asks for the edit and the head does not hold it. The site of the finding is that file, never a line of the diff. A file that does not exist yet gets line 1. The `Fix:` line gives the exact edit and says that a person commits it on the PR branch. One `## Summary` action names each such file. A pass-1 finding on the same edit is held by its marker. A blind one gets a `- decided:` line that names its id and the `B<n>`. The verdict grammar, `verdict-check.sh` and `verdict-join.sh` do not change. | user-delegated | intent |
| D-3 | Who can declare an edit a person's step | Nobody by words. The review writes the finding, and the scheduler reads the path of its site. The review uses a person's file as the site only when the fix is an edit of that file. A record row, a build reply, the PR body or a denial never makes an edit of another file a person's step. The finding goes only when the head holds the edit, or when the ticket no longer asks for it. A build's reply or a row that the build wrote does not settle it. | user-delegated | intent |
| D-4 | Where the review rules stand | In one new shared text block of `review/SKILL.md`, with the name `review-person-edit`. It holds D-2 and D-3. It also says that a finding of an earlier lane verdict can be the reason for a person's edit, so the check of edited review-policy files accepts it. `review_prompt` prints the block in pass 2, and `shared_texts_readable` lists it. | user-delegated | intent |
| D-5 | How the scheduler recognizes the case | After it binds a needs-work verdict, `run.sh` reads each open finding of the joined verdict. It takes the path after the id and any `[…]` marker, less backticks and the line number. When the verdict has findings and each path is a person's file (D-1), only a person's edits are left. A finding with no path, or with another path, counts as work for the build. The denials file is not read for this. | user-delegated | intent |
| D-6 | How the run ends when only a person's edits are left | With a new slug `manual-edit-open`, right after that review and before the cost and round limits. The verdict stays `needs-work`, `second-shift/review` stays `failure`, and the PR stays a draft. The detail names each file with its `Fix:` line, or with the text of the finding when it has none. It says to commit the edits on the PR branch, then to launch `run.sh --review-only <pr>`. A run note puts the same text in the run block, as `no-progress` does. Inputs: none — no flag and no config key is added. Outputs: the last line `terminal: manual-edit-open`, with the files and edits in the detail line above it. Errors: exit 1 for `manual-edit-open`. A `--review-only` run keeps `review-needs-work` with exit 6, and its detail names the files and edits too. | user-delegated | intent |
| D-7 | Other work is still open | The next round runs, as today. That holds when another finding is open. It also holds when `ci_read` shows a failing CI check on the reviewed head. A `--review-only` run starts no build and ends as D-6 says. | user-delegated | intent |
| D-8 | What a later build is told | In an unattended run, the review text of `build_prompt` says: a finding whose site is a person's file is an edit for a person. Do not try it, do not rebut it, and change no record row for it. Name it in `## Before you merge` of the PR body. When only such findings are open, push nothing. A hand-off build does not get this text, because its operator can allow the edit. | user-delegated | intent |
| D-9 | How intake records the edit | With the present human setup row of `plan-interview`. The Resolution gives the file and the exact change. It says that a person commits it on the PR branch, due before the merge. `Verify:` gives a command that shows it. The build prompt already keeps such a row out of the tasks and names it in `## Before you merge`. A choice about the content of the edit is a row of its own. A new section in `intake/interview.md` says this and names the person's files. It also says: when a check of the repo is red without the edit, the row says so, and the edit is due as soon as the PR is open. | user-delegated | intent |
| D-10 | A ticket whose only change is in a person's files | Intake stops before the receipt. It gives the operator each file and exact change, and says that the ticket needs no run. It sets no label. A run that is launched all the same ends `manual-edit-open` after its first review. | user-delegated | intent |
| D-11 | A check at launch | None, and no new rule in `ledger-lint.sh`. The receipt has no list of files, and a row can name such a file with no edit. D-6 bounds the cost of a missed one to one round. | user-delegated | intent |
| D-12 | After the person's edit | No new code. `--review-only` moves the lane worktree to the pushed head and reviews it, with no build. `--resume` works too, and it first pays for one build. When the edit is still missing, both end as D-6 says. run: `grep -c 'NEED_BUILD=0; PR="$ONLY_PR"' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-13 | Tests and docs | Scenario cases in the present `run*-selftest.sh` suites, beside `(lr2)` and `(needs-work)`. (a) Only a person's files open: one build, one review, `manual-edit-open`, exit 1, status `failure`, and the detail and the run block name each file and edit. (b) One other finding too: a second build runs and its prompt has the text of D-8. When only the person's edit is left, the run ends after round 2. (c) A finding on a file directly in `.claude/`, or on the record in a `plansDir` under `.claude/`, still gets a next round. (d) A failing CI check gives a next round. (e) `--review-only` ends `review-needs-work` and names the file. After the edit is on the branch, it ends `approved`. `run-shared-text-selftest.sh` covers the new block. `run/SKILL.md` gets the slug in its exit table and its slug list. The text for sessions and people needs no test. | user-delegated | intent |

Options weighed:

- D-2: (a) an ordinary finding whose site is the file — the status stays `failure`, a later review already tracks it, and no parser changes; (b) a new line in `## Notes` — it separates the person's step from the build's work, but the grammar, the checker and the join each need a new form; (c) a new `reason:` line — short, but a later launch skips a verdict with such a line, and a blind finding can stand beside it. The agent (user-delegated) chose (a) because it is the smallest change that keeps the PR unapproved.
- D-3: (a) the path decides — the build cannot write there, so it cannot use the path to hide its own work; (b) a row of the first record commit decides — it covers any file, but an edit that intake missed still costs the rounds; (c) a build row or reply decides — simple, but the build could then excuse its own gap. The agent (user-delegated) chose (a) because no session can declare anything.
- D-4: (a) one new shared block — both forms of the review read the same text; (b) more sentences in the block on record grounds — no new name, but that block is already very long. The agent (user-delegated) chose (a) because one block is easy to change or remove.
- D-5: (a) the paths of the open findings — it covers an edit that no build tried; (b) the denials file — it holds the tool and the path, but only for an edit that this launch tried, and `--review-only` has none; (c) both — more cases, and (a) already covers them. The agent (user-delegated) chose (a) because one rule covers each case.
- D-6: (a) an own slug with exit 1 and a needs-work verdict — the PR cannot look ready, and a wrapper can see the cause; (b) `approved` with an open step — the status would be `success`, and a repo that requires only that status could merge; (c) the present `no-progress` — no new slug, but it says that a build pushed nothing, which is false here. The agent (user-delegated) chose (a) because the PR must not look ready.
- D-7: (a) a failing CI check counts as open work — the build can fix it, as after an approve; (b) end the run and name the check — cheaper when the missing edit is the cause, but a failure that the build can fix then waits for a person. The agent (user-delegated) chose (a) because the ticket ends the run only when such edits are all that is left.
- D-8: (a) tell the unattended build to leave the finding alone — it does not try a denied edit or change a row again; (b) remove the finding from the build's text — the build then cannot name it in the PR body. The agent (user-delegated) chose (a) because the merger needs that line.
- D-9: (a) the present human setup row — the build prompt already handles it; (b) a new marker or section in the receipt — a script could read it, but it needs a new receipt version, a lint rule and a reader. The agent (user-delegated) chose (a) because it adds no form.
- D-10: (a) intake stops and hands the edit over — no run is paid for; (b) write a receipt all the same — one path for each ticket, but the build then opens a PR with nothing to review. The agent (user-delegated) chose (a) because nothing is left to build.
- D-11: (a) no check — a missed edit costs at most one round; (b) search the receipt for such paths — it refuses rows that only name a file. The agent (user-delegated) chose (a) because the wrong refusals cost more than the round.
- D-13: (a) extend the present suites — they drive the real `run.sh` to its end; (b) a new suite — a second set of the same fixtures. The agent (user-delegated) chose (a) because the repo's rule is to extend a present case.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has no AC block. D-13 names the cases.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Finding on a person's file in the verdict comment | decided (D-2) |
| S-2 | Result of `run.sh` when only such findings are open | contract (D-6) |
| S-3 | Run block and closing comment of that run | decided (D-6) |
| S-4 | Round with other findings or a red CI check | decided (D-7) |
| S-5 | Build prompt of a later round | decided (D-8) |
| S-6 | `--review-only` before and after the person's edit | decided (D-6) |
| S-7 | Intake row and report for such an edit | decided (D-9) |
| S-8 | Intake of a ticket with only such edits | decided (D-10) |
| S-9 | Configured check that is red without the edit | out-of-scope — the scheduler cannot tell the cause of a red check, and D-9 has intake say it |
| S-10 | Other files that a build is refused, such as `.mcp.json` | out-of-scope — the ticket names only files in `.claude/` |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: no blockers, eight gaps. D-1 to D-7, D-9, D-12, S-9 and S-10 settle seven. The eighth asks for an AC block. The three Wanted points stand as the criteria. The ticket got two lines under Not in scope. No probe, because the ticket has no AC block.

Split: not split. The work is one rule with its texts and cases.

Explore: done. Read the hook, the round loop, both prompts, the verdict checker, the join, the review and build skills, the intake texts and the selftests. Ran the hook on eight paths.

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
