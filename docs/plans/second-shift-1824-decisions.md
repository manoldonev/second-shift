# Decision record — #1824 A PR that builds only a part of its ticket still closes the ticket on merge

Receipt: v8

## Summary

A lane PR holds its whole ticket, so its `Closes` line is always true. Intake gives each part that is built apart its own ticket and writes no record for a part of a ticket. When a build still meets a part that is left for later, it stops before it writes code, and the run names the parts. No second link form is added.

The evidence is wider than the ticket says. Six tickets of a consumer repo had such a PR within two days. In each one, intake had planned the parts, and the `Closes` line was taken out of the PR body after the build (D-1).

**The build of #1823 must check three things again:**

- `pause_detail` in `run.sh` has a second form of the first line. A new stop of #1823 must not break it.
- The build prompt has a new paragraph about a part left for later, near the text on `pause-and-ask` regions.
- The text of the `build-paused` exit in the run skill covers two reasons. This record does not decide whether #1823 uses the same file or slug.

Open regions: none.

Provenance legend: `user-answered` = the operator made the choice. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

The intake ran unattended, under the standing order to take the option that a ticket recommends. The operator then answered one question, on D-2.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Is the ticket's cause true? | Yes, for both trackers: no PR of a run passes its check without a `Closes` line. But the build did not choose the part. The intake record of each of the six tickets named it. run: `git grep -n "PR body must carry 'Closes" origin/main -- plugins/dev-pipeline/skills/run/run.sh` → lines 1530 and 1532, one for each tracker | codebase-derived | fact |
| D-2 | Is a partial PR allowed? | No. A lane PR holds the whole ticket and keeps its `Closes` line. So requirements 2 and 4 of the ticket have no partial PR to cover, as its section "Open for intake" says. A part is left for later when the ticket still asks for it, and the ticket or the record gives it to a later build. These are not such parts: an edit that only a person may make, a post-merge check, a part that a row drops for good, and an open `pause-and-ask` region. | user-answered | intent |
| D-3 | What does intake do with a ticket that is built in parts? | It splits the ticket. This is a new trigger of Split, and it holds for every ticket type, a bug included. "Not split" never means a first part now and the rest later. A receipt covers its whole ticket. Without a yes to the slices, intake writes no receipt. An unattended intake then reports the slice list. The change is in `SKILL.md`, `split.md` and `receipt.md` of the intake skill. Split never merges two parts that are built at different times, however thin one of them is. A part that Split defers to a follow-up gets its own ticket, not only a note. Changed after the intake fan-out ran late: the rule in `split.md` that merges a thin slice, and its coverage note for a deferred part, could fold the parts back into one ticket. | user-delegated | intent |
| D-4 | How does a run stop on such a ticket? | With the present pause file and the present slug. Inputs: the pause file `pause-and-ask.md` (required). Its first line is exactly `paused: partial`. Each part left for later follows (required). The build prompt asks for this check before the first edit, in every round, with or without open regions. A part that is only large or hard is no reason to stop. In a hand-off the build tells the operator instead. There the same stop also holds during the build, for a part that a steer of the operator leaves for later: the build stops before it opens the PR or pushes to it, and writes no row and no ticket text that gives the part to a later build. It goes on only when the part has its own ticket and this ticket no longer asks for it. Outputs: `terminal: build-paused`, exit 1, no new build and no review. Pushed work stays on the branch. The detail line names the parts and the way on. Move each part to its own ticket, edit this ticket so that it asks only for the rest, then `--resume`. Or split the ticket with `/intake-toolkit:intake`. The line also says not to merge an open PR of this ticket before that, because it still closes the ticket. Errors: with no part named, the run still stops, and the detail says that none was written. Any other first line keeps today's answer. The run skill describes the second reason. Changed in build: a check only before the first edit missed a part that the operator postpones during a hand-off build, so the PR could still close a ticket with that part unbuilt. The detail line also says that a part asked for in a comment is taken out by a sentence added to the ticket body, and that nobody edits the comment. Changed after the intake fan-out ran late: one of the tickets in the evidence asked for its later part in a comment, so an edit of the body alone leaves the part in the ticket. | user-delegated | intent |
| D-5 | Can a run stop on a file with no open region? | Yes, today. Only the message is wrong: it says that the first line names no region. `pause_detail` was run alone on a file that starts with `paused: partial`. run: `git grep -c "terminal build-paused" origin/main -- plugins/dev-pipeline/skills/run/run.sh` → 1, a line that tests only that the file exists | codebase-derived | fact |
| D-6 | What stops a launch on the parent of a split? | The `epic` label, which Split sets, unless the config names other blocker labels. Under jira no label is read, and the operator launches the slices. The label stops a launch only once the claimed label is off the ticket, which Split takes off and a split by hand may leave on. Changed after the intake fan-out ran late: a ticket that still has the claimed label re-enters before the blocker check. run: `git grep -c "carries blocker label" origin/main -- plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-7 | Which tests prove this? | New cases in `run-pause-selftest.sh`, with a fake build that takes the file path from the prompt. One: a record with no open region, a stop on `paused: partial`, exit 1, no review, and the part's name in the detail line and in the closing comment. Two: the same stop with no part named. The region cases stay as they are. For a whole ticket, the present cases on the `Closes` line stay green for both trackers. The intake text and the run skill text have no test, because they are only instruction text. | user-delegated | intent |

Options weighed:

- D-2: (a) No new mechanism: a PR holds its whole ticket, and Split gives each part its own ticket — reviews grade each PR against a ticket that it can meet, and `Closes` stays the one link, but a ticket in three parts becomes more tickets; (b) allow a partial PR with a line such as `Part of #<n>` — fewer tickets, but the PR check, `--review-only`, the review skill and the herdr adapter each need a second form for two trackers, and the first review pass still reports each unbuilt part as a blocker; (c) change nothing, and the person who merges edits the line — no work now, but one missed edit closes a ticket with open work. The operator (user-answered) chose (a), which the ticket recommends, after the question named the six tickets and the earlier plan of later builds. Operator: "Own ticket per part (Recommended)"
- D-3: (a) a trigger in Split and a rule in the Receipt — it stops the case where all six began, and it is only text; (b) the run's stop alone — no change to intake, but each such ticket costs a claim, a worktree and a build session first. The agent (user-delegated) chose (a) because the parts are known at intake.
- D-4: (a) No new mechanism: the present pause file with a second first line — one branch in `pause_detail`, but the ticket is claimed before the run stops; (b) a new file and a new slug — a script can tell the two reasons apart, but it adds a slug to every list of exits; (c) compare the ids of the ticket's criteria with the record before the claim — it stops earlier, but it misses two of the six tickets, whose later parts have no ids in the ticket body. The agent (user-delegated) chose (a) because it is the smallest one and it covers all six. For a steer during a hand-off build: (d) the same stop, as text in the prompt and in step 3 of the build skill — no new mechanism, but only the session applies it; (e) leave it to the review — no change, but the amended ticket gives the part to a later build, so the review can approve. The build chose (a) with (d) because the operator is present and can move the part at once.
- D-7: (a) scenario cases for the run, none for the instruction text — each new case fails without the change; (b) also a search for the new words in the intake files — it proves only that the files hold words. The agent (user-delegated) chose (a) because this repo's test rules refuse (b).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has numbered requirements and no AC block. D-7 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The pause file and the `build-paused` detail line | contract (D-4) |
| S-2 | The build prompt, unattended and hand-off | decided (D-4) |
| S-3 | The closing comment on the ticket after the stop | decided (D-4) |
| S-4 | Intake of a ticket that is built in parts | decided (D-3) |
| S-5 | The exit table and slug list in the run skill | decided (D-4) |
| S-6 | The `Closes` line of a PR, github and jira | decided (D-2) |
| S-7 | How the reviews and the herdr adapter find the ticket | out-of-scope — every lane PR keeps its `Closes` line, so nothing changes |
| S-8 | A review of a PR whose build missed the new stop | out-of-scope — pass 1 already reports an unbuilt part, and a change of the review rules needs a replay first |
| S-9 | Partial PRs that are open before this change | out-of-scope — the person who merges edits their line, as today |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: three blockers. D-1 and D-3 settle the origin, and D-2 settles the void requirements and what counts as a part. No probe ran, because the ticket has no AC block.

Split: not split. One rule in the intake text and one branch in the scheduler, in one build session.

Explore: done. Read `run.sh` (the build prompt, the pause handling, the PR check, `--review-only`), the review, build and run skills, the intake stage files and the pause suite. Read also the three sessions that the ticket names, and the records and PR body edits of the six consumer tickets.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12. #1823 changes the same script and comes after this ticket.

Post-merge scan: no post-merge requirement

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
