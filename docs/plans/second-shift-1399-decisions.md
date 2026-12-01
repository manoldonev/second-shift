# Decision record — #1399 The review trusts a changed-row list and a prior reviewed head that the build can write

Receipt: v5

## Summary

The scheduler writes the PR body's `## Decisions made for you` table itself, from the record at its first commit and at the head. The build no longer writes it. In a lane run, a later review takes its prior reviewed head from the verdict that the launch bound, never from PR comments. The first review round of every launch is a full review. The manual `/dev-pipeline:review` and the later-review prompt's read of earlier verdicts stay as they are; #1408 tracks them.

Open regions: OR-1, the table's layout and count-line wording, defaults to today's item-7 layout.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Split the ticket? | Not split. Both deliverables sit in plugins/dev-pipeline and share run.sh and its selftests. One lane run, one PR. | user-answered | intent |
| D-2 | Who writes the changed-row table? | The scheduler, derived from the record. The build prompt drops item 7 and the later-round instruction to extend the table. A late finding showed the build's table correct in 12 of 12 PRs here; the operator kept this answer. | user-answered | intent |
| D-3 | Source of the prior reviewed head in a lane run | BOUND_SHA, the verdict this launch bound. run.sh never reads PR comments for it. With no BOUND_SHA, as on the first round of every launch including --resume, the review is a full review with no --changed set. | user-answered | intent |
| D-4 | What the changed-row table holds | A line that counts the record's rows by provenance at the head. Every row that is user-delegated at the head. Every D-n row added, edited or deleted between FIRST and the head, with old and new resolution. The reason is the row's own build sentence. Rows the operator changed show with their head provenance. | user-answered | intent |
| D-5 | Where and when the table is written | Inside the run block, between the pipeline-cost-block markers, by write_run_block at the run's end. Mid-run the draft PR has no table. | user-answered | intent |
| D-6 | Is the manual /dev-pipeline:review in scope? | No. It keeps reading the prior head from PR comments through changed-lines.sh without --reviewed. #1408 tracks it. Departs from the ticket's Proposal 2: it said the prior head comes from scheduler state, not PR comments, for every path. | user-answered | intent |
| D-7 | The later-review prompt reads earlier verdicts from PR comments | Out of scope. The prompt's review-later-round block stays unchanged. #1408 tracks it. | user-answered | intent |
| D-8 | How a row counts as changed between FIRST and the head | Key unindented `\| D-n \|` lines by id. A row is edited when its whitespace-normalized text differs. A row is added or deleted when its id is on one side only. Non-D lines are ignored. A renumber shows as delete plus add. run: `diff -w a.md b.md \| grep -c '^> \| D-'` on a re-padded two-row table → 1, against 2 without -w. From: F-16, F-17, F-28 | user-answered | intent |
| D-9 | changed-lines.sh takes the prior head from run.sh | A new optional flag, --reviewed. run.sh passes BOUND_SHA through it. The manual call does not change. Inputs: --reviewed <40-hex sha> (optional); every other argument as today. Outputs: with the flag, no PR comment is read; stdout is `reviewed: <sha>`, the ranges are in <out-file>, and the exit is 0. Errors: exit 2 when the value is not a 40-hex sha; exit 3 (full review) when the sha or the head cannot be read or the diff fails, as the script's exit table does today. | user-answered | intent |
| D-10 | Does AC-4 need a test? | No. AC-4 is prompt prose, and the repo bans prose-presence guards. | user-answered | intent |
| D-11 | Add an AC block to the ticket? | Yes. AC-1 to AC-7 were added to the issue body after Proposal, drafted from D-2 to D-9. | user-answered | intent |
| D-12 | Does a rebase change the FIRST..head record diff? | No. rebase_onto_base stops the run unless the record blob at the new first commit equals the old one. run: `sed -n 1596,1600p plugins/dev-pipeline/skills/run/run.sh \| grep -c old_blob` → 1. From: F-18 | codebase-derived | fact |
| D-13 | The build-prompt sentence that the table's Decision cell starts 'Added in build:' or 'Changed in build:' and names the unit | It moves to the record row: the row's own 'Added in build:' or 'Changed in build:' sentence names the unit. The derived table copies that sentence. | user-answered | intent |
| D-14 | Does the scheduler cut long cells in the table? | No. It copies each resolution whole. It escapes every pipe and newline in the copied text. | user-answered | intent |
| D-15 | The table when the record cannot be read at the run's end | The section holds one line, 'Not derived — <reason>'. The rest of the run block is written as usual. | user-answered | intent |
| D-16 | Which checkout and commits the table reads | `$FIRST:$RECORD_REL` and the record at the branch's pushed head, through `git -C "$MAIN_ROOT"`, never `$WT`. `decisions_made` fetches `origin/$BRANCH` into `$MAIN_ROOT` when it writes the table and reads the record at that tip. When the fetch fails, the section holds the D-15 'Not derived' line. The approved close-out removes `$WT` before `terminal approved`, so record_at_first fails there. Changed in build: `$HEAD_SHA` is the last checked head, and a run that ends after a build pushed past it (build-blocked, cost-spent, build-paused, a red PR-conventions check) would list the rows of an older head; no new unit is added. | user-delegated | intent |
| D-17 | Who writes the changed-row table on the `--handoff` path | No one. The `--handoff` build prompt drops item 7 as the lane prompt does, and its last item does not say that the scheduler writes the table. A handoff ends with `terminal build-handoff` before a PR exists, so a handoff PR has no table until the lane resumes it with `--resume`. build/SKILL.md names the missing table in its list of steps the handoff path does not do. On a resumed run, `write_run_block` drops a build-written `## Decisions made for you` section above the markers and writes the derived table between them, so the body holds one table, the derived one. A lane PR built under the earlier prompt gets the same drop. Added in build: the review found that D-2 left a handoff PR with no table and that no row accepted it; no new unit is added. Changed in build: the review found that keeping item 7 on the handoff path departs from AC-4, which binds every build prompt; no AC asks for a table on a run that ends without a PR, so the handoff PR goes without one, and no new unit is added. | user-delegated | intent |

Options weighed:

- D-1: (a) Not split — one run and one PR of about 6 files, both fixes share run.sh; (b) Sequential split — two runs, the second waits on the first's merge; (c) Parallel split — two runs, the second PR needs a rebase and likely a conflict fix. The operator chose (a) because the fixes share a module and a file, and fewer slices cost fewer runs.
- D-2: (a) Keep: scheduler writes — removes a build obligation and any drift, a small derivation plus a selftest case; (b) Downsize to a check — the build keeps writing, each miss costs a build round; (c) Drop it from this ticket — smallest change, the consumer case stays possible. The operator chose (a) because the build was wrong once in a consumer and derivation costs about what a check costs.
- D-3: (a) Launch memory, else full — closes the hole on every machine, a resumed PR loses later-round mode once; (b) Local file per PR — survives a same-machine resume, adds a state file with its lifecycle; (c) Durable store (git ref or PR body) — the build can write it too; (d) Comments as fallback — keeps later-round mode, leaves the hole on every resumed launch. The operator chose (a) because it fails toward a full review.
- D-4: (a) Today's content, derived — the reader loses nothing; (b) Changed rows only — the reader loses the count line and the unchanged delegated rows. The operator chose (a) because it keeps what the merger reads today.
- D-5: (a) In the run block, at the end — reuses the one scheduler region and its read-before-replace guard; (b) Own markers, every push — fresh mid-run, a body write per round and a second region to guard. The operator chose (a) because the PR is a draft until the run ends.
- D-6: (a) Out of scope, file it — the manual path keeps the hole, a follow-up tracks it; (b) Manual always full — closes the hole, every manual later review loses later-round rules; (c) In scope, other source — no source exists that the build cannot write. The operator chose (a) because the ticket names the lane.
- D-7: (a) Name BOUND_URL — closes the same forgery class for this reader, one prompt line plus a case; (b) Out of scope — a forged verdict can still feed false acceptances, filed as a follow-up. The operator chose (b), against the recommendation, to keep the ticket to the changed-line set.
- D-8: (a) By D-n id, whitespace-blind — prettier re-pads do not count; (b) Raw line diff — simplest, re-pads list unchanged rows as edited. The operator chose (a) because a raw diff repeats the overcount the ticket reports.
- D-9: (a) Add --reviewed <sha> — one diff code path, the manual call unchanged; (b) run.sh diffs itself — two copies of the proximity rule can drift. The operator chose (a) because it keeps one implementation of the rule.
- D-10: (a) Exempt — the review checks it by reading the diff; (b) Require a test — it would be a prose-presence grep that the repo forbids. The operator chose (a) because no allowed test can prove it.
- D-11: (a) Yes, add them — the scope gate and Test intent share the ids; (b) No, keep the body — the review grades against the Proposal's prose. The operator chose (a) so that the scope gate scores named criteria.
- D-13: (a) Move it to the record row — the merger still sees the unit, one sentence edit; (b) Delete it — smallest edit, the merger can lose the unit name. The operator chose (a) because it keeps a recently shipped behavior.
- D-14: (a) Full text — nothing is cut, the table is longer inside the collapsed fold; (b) Truncate to 40 words — a short table, a cut can drop a condition. The operator chose (a) because a cut copy hides conditions.
- D-15: (a) A not-derived line — the merger sees an explained gap; (b) Leave the section out — the merger cannot tell a failure from a run that writes none. The operator chose (a) because a silent gap breaks the no-silent-decisions rule.
- D-16: (a) No new mechanism: `decisions_made` (`plugins/dev-pipeline/skills/run/run.sh`) fetches `origin/$BRANCH` into `$MAIN_ROOT` and reads the record at that tip — the table matches the PR's head on every terminal, at the cost of one fetch per run end; (b) Keep `$HEAD_SHA` — no fetch, and a run that ends after a build pushed lists an older head's rows under "at the head"; (c) Call `sync_to_remote` before the run block — it fast-forwards `$WT`, which the approved close-out has removed, and it ends the run on a failed fetch from inside `terminal`. The build chose (a) because the table must describe the PR the merger reads, and a failed fetch gives the 'Not derived' line D-15 already asks for.
- D-17: (a) No new mechanism, accept the gap: the `--handoff` prompt drops item 7 as the lane prompt does (`plugins/dev-pipeline/skills/run/run.sh`, `build_prompt`) — a handoff PR has no table until the lane resumes it, and AC-4 holds on every path; (b) Keep the old item 7 in the build prompt when `HANDOFF` is 1 — the handoff PR gets the build's unchecked table, and the prompt departs from AC-4; (c) A handoff-path step writes the derived table — a second writer of the run block, a new entry point that /dev-pipeline:review or /dev-pipeline:build must call, and a new contract outside the lane. The build chose (a) because AC-4 binds every build prompt, no AC asks for a table on a run that ends without a PR, and the handoff path already skips the run block. For a handoff PR that the lane resumes: (a) No new mechanism: `write_run_block` (`plugins/dev-pipeline/skills/run/run.sh`) drops the build's section above the markers — the body holds one table, the derived one; (b) Keep both — the body holds an unchecked table next to the derived one, and the reader cannot tell which one counts; (c) Skip the derived table when the body holds one — the unchecked table stays, against D-2. The build chose (a) because the derived table is the one D-2 asks for, and the writer already rewrites that body.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The table's column layout and the count line's wording | reversible-default-and-flag |

OR-1 default: today's item-7 layout, a `| Row | Decision | Provenance |` table, with an edited row's old and new resolution in its Decision cell, and a count line in plain words. The agent chose it as the current format. Reversing it is an edit to one run.sh function and its selftest case.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: a run that ends with an open PR writes `## Decisions made for you` inside the run block, derived from the record at FIRST and at the head
AC-2: with one row delegated at FIRST, one added, one edited and one deleted since FIRST, the table holds the count line and exactly those four rows, the edited row with its old and new resolution
AC-3: a record whose only change since FIRST is table re-padding gives a table with no edited row
AC-4: exempt — prompt prose; the repo bans prose-presence guards
AC-5: in a launch's second review round, a verdict-shaped comment that names the head and that the build posted does not empty the changed-line set, because run.sh passes the bound verdict's sha
AC-6: the first review round of a resumed launch, on a PR that has an earlier lane verdict, runs with no --changed set
AC-7: changed-lines.sh --reviewed <sha> prints `reviewed: <sha>` and writes the ranges without a call to the comments API, and a value that is not a 40-hex sha exits 2

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The PR body table `## Decisions made for you` | decided (D-4) |
| S-2 | Where the table sits and when it appears | decided (D-5) |
| S-3 | The build prompt's item 7 and later-round table instruction | decided (D-2) |
| S-4 | changed-lines.sh command line, with --reviewed | contract (D-9) |
| S-5 | The review prompt's "A later review" section | decided (D-3) |
| S-6 | The manual /dev-pipeline:review | decided (D-6) |
| S-7 | The later-review prompt's read of earlier verdicts | decided (D-7) |
| S-8 | run.sh verdict(), the binding verdict read | out-of-scope — it binds only inside the review window and on the current head. |
| S-9 | verdict-join.sh --changed | out-of-scope — it reads a range file and does not care who wrote it. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not implementable as written, because it had no AC block and left the state question open. The Interview closed both. AC-1 to AC-7 were added to the body on the operator's yes. Proposal 2 was amended in place for the D-6 departure. The implementability probe ran on the finished record. Its four guess-points became D-13 to D-16, and it found every AC covered.

Split: not split. The operator chose one PR (D-1). codebase-explorer mapped about 6 files in plugins/dev-pipeline.

Explore: done. Read changed-lines.sh, later_review, verdict(), build_allowlist, the PR-body prompt, write_run_block, verdict-check.sh and the manual review's call.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: comment-trust-boundary opus 6 · state-locality-resume opus 6 · record-diff-semantics opus 6 · both-review-paths-parity opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 1 (D-8)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | comment-trust-boundary | The changed-lines.sh filter also accepts any other Bot and the bot-off build (`changed-lines.sh:48`) | already-had | already had — D-6 |
| F-2 | comment-trust-boundary | The build can post comments in both modes; only a prompt sentence forbids a verdict (`run.sh:1162`) | already-had | already had — D-3 |
| F-3 | comment-trust-boundary | A forged verdict naming the head gives an empty set, and the join drops sited blind findings (`verdict-join.sh:238`) | already-had | already had — D-3 |
| F-4 | comment-trust-boundary | The record that added changed-lines.sh accepted this risk in its D-24 (`docs/plans/second-shift-1374-decisions.md:42`) | already-had | already had — D-3 |
| F-5 | comment-trust-boundary | Other verdict readers (verdict(), minimize-verdicts.sh, post-review-status.sh) keep reading comments (`run.sh:1662`) | not material | not material — bound to the review window, or gate nothing |
| F-6 | comment-trust-boundary | The manual review runs changed-lines.sh with no scheduler state (`review/SKILL.md:56`) | already-had | already had — D-6 |
| F-7 | state-locality-resume | STATE is per launch and per machine, so nothing survives a resume (`run.sh:318`) | already-had | already had — D-3 |
| F-8 | state-locality-resume | Re-entry checks read only remote state, never STATE (`run.sh:463-474`) | already-had | already had — D-3 |
| F-9 | state-locality-resume | A probe shows a same-account comment naming the head returns rc 0 and an empty set (`changed-lines.sh:46-57`) | already-had | already had — D-3 |
| F-10 | state-locality-resume | Every cross-machine store (comments, status, body, git refs) is writable by the build (`run.sh:1362`) | already-had | already had — D-3 |
| F-11 | state-locality-resume | The commit-status post is non-fatal and can be absent (`run.sh:1710-1731`) | not material | not material — no status store was chosen |
| F-12 | state-locality-resume | changed-lines.sh has a second caller with no scheduler state (`changed-lines.sh:2-3`) | already-had | already had — D-6 |
| F-13 | record-diff-semantics | Item 7 never names deleted rows, while the review scores them (`run.sh:1146`) | already-had | already had — D-4 |
| F-14 | record-diff-semantics | In 12 of 12 lane PRs here the body's table equals the item-7 set (`gh pr view 1368`) | already-had | already had — D-2, asked again, answer kept |
| F-15 | record-diff-semantics | A diff-only table misses rows delegated at FIRST (PRs 1368, 1358) | already-had | already had — D-4 |
| F-16 | record-diff-semantics | Text and row-level diffs disagree on padding, moves and renumbers (probe r1, r2) | new | became D-8 |
| F-17 | record-diff-semantics | Real cells hold escaped pipes, so a naive split misreads rows (`second-shift-1342-decisions.md` D-10) | new | became D-8 |
| F-18 | record-diff-semantics | A rebase keeps the record blob, so the FIRST..head diff is stable (`run.sh:1596-1600`) | new | became D-12 |
| F-19 | both-review-paths-parity | Only the lane has scheduler state, and only in memory (`run.sh:151`) | already-had | already had — D-6 |
| F-20 | both-review-paths-parity | The author filter cannot tell a build comment from a scheduler comment (`changed-lines.sh:43-55`) | already-had | already had — D-3 |
| F-21 | both-review-paths-parity | The fixtures that fake verdict comments live in three selftests (`run-selftest-lib.sh:79`) | new | not a row — informs Checks |
| F-22 | both-review-paths-parity | No script reads the table; item 7 and the later-round line both mention it (`run.sh:1146,1151`) | already-had | already had — D-2 |
| F-23 | both-review-paths-parity | The run block is written only at a terminal (`run.sh:165`) | already-had | already had — D-5 |
| F-24 | both-review-paths-parity | The second-shift/review commit status could carry the prior head (`run.sh:1724`) | not material | not material — a bot-mode build can post it too |
| F-25 | premortem | A 'build: reply' third line does not disqualify a forged verdict (`changed-lines.sh:46-53`) | already-had | already had — D-3 |
| F-26 | premortem | Every resumed launch's first review becomes a full review (`run.sh:2155`) | already-had | already had — D-3 |
| F-27 | premortem | The manual path stays forgeable and can name a different prior head (`review/SKILL.md:52-63`) | already-had | already had — D-6 |
| F-28 | premortem | Prettier re-pads every row, so a raw diff overcounts (probe: 4 raw, 1 under -w) | new | became D-8 |
| F-29 | premortem | Operator answers on the branch appear in a FIRST..head diff (`run.sh:511`) | already-had | already had — D-4 |
| F-30 | premortem | The study's 17-vs-6 count may include re-pads or operator answers (`run.sh:1146`) | already-had | already had — D-2 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | R-1 | How the changed-row list stops being build-trusted | open: scheduler writes it (ticket) vs a pr_conventions check vs both |
    | R-2 | What the scheduler-written table holds | open: changed D-n rows since FIRST (added, edited, deleted); delegated rows; operator-edited rows |
    | R-3 | Where and when the table is written | open: inside the scheduler's run block at terminal, or after each push |
    | R-4 | Source of the prior reviewed head, and the fallback with no state | open: launch memory (BOUND_SHA) + full review; local file per PR; durable tracker/git store; comments fallback |
    | R-5 | Is the manual /dev-pipeline:review in scope | open |
    | R-6 | The review session reads "the latest lane verdict" from comments for later-round rules: same forgery class | open: name the bound verdict URL vs out of scope |
    | R-7 | The ticket has no AC block | open: amend the ticket with AC lines from the rows |
    | F-a | changed-lines.sh has no time window; filter is Bot or $GH login, line 1 verdict:, line 2 reviewed: | fact: changed-lines.sh:46-55 |
    | F-b | With the bot on, the build posts replies through $GH and holds Bash($GH *) | fact: run.sh build_allowlist, reply instruction |
    | F-c | verdict() binds only inside the review window and on the current head | fact: run.sh verdict() |
    | F-d | BOUND_SHA/BOUND_URL hold the latest verdict this launch bound; empty through its first round | fact: run.sh:152,2266 |
    | F-e | STATE is per RUN_ID; nothing on disk survives --resume | fact: run.sh:149,318 |
    | F-f | verdict-check scores every D-n of both record versions; the review does not read the build's list for coverage | fact: verdict-check.sh header |
    | F-g | Nothing in the scheduler reads "Decisions made for you"; the build writes it (item 7) | fact: grep -rln → run.sh only |
    | F-h | The run block is written once, at terminal(), between the cost-block markers | fact: run.sh:165 |
    | F-i | Manual review runs changed-lines.sh with no scheduler state | fact: review/SKILL.md:56 |
    | F-j | The build prompt already bans comments starting 'verdict:' (prose; run-selftest.sh:20 guards the prose) | fact: run.sh:1162 |

</details>
