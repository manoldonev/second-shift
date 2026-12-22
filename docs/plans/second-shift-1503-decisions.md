# Decision record — #1503 The review misses a pause-and-ask region that the build settles in another row or in the code

Receipt: v6

## Summary

The review rule for a `pause-and-ask` region covers a parked row whose provenance the build changes, or that it deletes. This ticket adds the case where a row the build adds or edits, or the code, settles the region's question. The build prompt and the stop message change to match. No script checks the review rule.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the ticket changes, because `verdict-check.sh` reads no record row any more | The `review-pause-and-ask` rule files a `[blocker]` when a row or the code settles the region's question. A row that only names the region gets none. No script checks the rule. Departs from the ticket's first paragraph, since replaced (D-9): `verdict-check.sh` never checks a row the build adds. | user-answered | intent |
| D-2 | Which row answers a region | Any `user-answered` row at the head that carries the requester's answer. An added row counts, also while the parked row stays `deferred`. | user-answered | intent |
| D-3 | A region that no record row cites | The new rule covers it. The rule starts from the region in the `## Open Regions` table, not from a row. | user-answered | intent |
| D-4 | How the text changes are tested | They get no selftest, because a model reads them. This holds for AC-1 to AC-8. `scripts/check-lockstep-pairs.sh` keeps the paired copies equal. | user-answered | intent |
| D-5 | The build prompt's ban for a region that no row cites | The ban in `run.sh` covers the region's question, with or without a row that cites it. | user-answered | intent |
| D-6 | The short name of the rule | "a pause-and-ask region the build decided" replaces "a pause-and-ask row the build decided". It changes in the round-3 rule and in both copies of the finding grammar. | user-answered | intent |
| D-7 | Where the answer goes when no parked row cites the region | In a new row that cites the region, with provenance `user-answered`. The stop message and the pause text of the interactive build prompt both say so. | user-answered | intent |
| D-8 | Rows that the build edits | The new rule covers a row that the build added or edited since the first commit. | user-answered | intent |
| D-9 | The ticket's title and body | Replaced on the operator's yes. The new body has a goal, a scope and AC-1 to AC-9. | user-answered | intent |
| D-10 | What settles a region's question | A row or the code that takes one of the answers. Leaving the part unbuilt settles nothing. Keeping today's behavior settles nothing. run: `sed -n 25p docs/plans/second-shift-982-decisions.md` → `Whether and when the offline effect test runs`. From: F-3, F-6, F-12 | user-answered | intent |
| D-11 | A region that states a condition | The reviewer checks whether the condition occurred. When it did not occur, there is no `[blocker]`, and the build does not stop. When it occurred, or the check cannot tell, the rule applies. run: `sed -n 22p docs/plans/second-shift-957-decisions.md` → `#956 is not merged when the build starts`. From: F-2, F-4, F-11, F-26 | user-answered | intent |
| D-12 | The old rule and the new one on one region | One `[blocker]` per region. It names every row and file:line that settles the question. It goes when all of them are fixed and the parked row is restored, or when the question is answered. cited (convention): plugins/dev-pipeline/skills/run/run.sh:1467. From: F-7, F-28 | user-answered | intent |
| D-13 | What the two texts say about the lint | For a parked row and for a new row, they say to set the Kind cell to `intent`. They also say to write the row's `- D-n:` bullet under `Options weighed:`. run: `ledger-lint.sh --receipt` on a parked row with only its provenance changed → `kind 'open' requires provenance 'deferred', got 'user-answered'`. From: F-14, F-15, F-20 | user-answered | intent |
| D-14 | Which `pause-and-ask` regions the PR body lists | The `## Before you merge` rule in the build prompt names each region that is still to decide, also when no `deferred` row cites it. It leaves out an answered region, also when its parked row is still `deferred`. It leaves out a region whose condition did not occur. run: `sed -n 1337p plugins/dev-pipeline/skills/run/run.sh` → `For each record row with provenance deferred, name its open region`. From: F-24, F-29 | user-answered | intent |
| D-15 | Which build prompt sentences contradict D-2 and D-5 | Two. One calls a parked row open by its own provenance. The other orders a `user-delegated` row for each uncovered decision, with no exception for a region. The prompt pastes the record from its first commit, so an answer shows only in the record at the head. run: `grep -c 'Such a row is open while its provenance' plugins/dev-pipeline/skills/run/run.sh` → 1. run: `grep -c 'A material decision that no row covers gets a new row with provenance user-delegated' plugins/dev-pipeline/skills/run/run.sh` → 1. From: F-9, F-17, F-19, F-21 | codebase-derived | fact |
| D-16 | A `user-answered` row that cites a region and holds no answer | Such a row exists, so a citation alone does not show that the region is answered. run: `sed -n 21p docs/plans/second-shift-1369-decisions.md` → `asks the operator under OR-1`, with provenance `user-answered`. From: F-4, F-10, F-25 | codebase-derived | fact |
| D-17 | What the pause suite pins in the stop message | One unbroken literal, from "with provenance user-answered." to "Then push, and --resume.". Text added inside that span changes the assertion too. run: `grep -c 'with provenance user-answered. When the answer departs' plugins/dev-pipeline/skills/run/run-pause-selftest.sh` → 1. From: F-23 | codebase-derived | fact |
| D-18 | The old rule and a condition that did not occur | No `[blocker]` for an edited or deleted parked row when the reviewer confirmed that the region's condition did not occur. The row still gets its `- departed:` line. | user-answered | intent |

Options weighed:

- D-1: (a) the rule covers a row and the code — a small prompt edit, and a model can misjudge; (b) the rule covers added rows only — a question settled only in code still passes; (c) a script check — restores record reading and needs a marker in the row; (d) close the ticket — a settled question can be approved with only a departed line. No new mechanism: (a), (b) and (d) add none. The operator chose (a) because a build that decides in code with no row is the most silent case.
- D-2: (a) an added row clears the blocker — the parked row can stay `deferred` beside its answer; (b) the parked row must carry the answer — one more round to move an answer that exists. The operator chose (a) because only `user-answered` clears a region, and the requester did answer.
- D-3: (a) key on the region — the reviewer judges a region with no row; (b) only regions with a parked row — a build can settle a region with no row and get no blocker. The operator chose (a) because the Open Regions table is what tells the build to stop.
- D-4: (a) exempt — nothing proves that a model applies the rule; (b) replay a planted case — paid runs, against the decision to measure once at the end; (c) a selftest that greps the prompt — proves only that the words are there. The operator chose (a) because the repo forbids guards that check only that prose is present.
- D-5: (a) change the sentence — touches each build whose record has such a region; (b) review text only — a build can lose a round to a rule it never saw. The operator chose (a) because the review must not block on a rule the build cannot see.
- D-6: (a) change all three places — three one-word edits; (b) keep "row" — a region settled in code can lose its always-gates standing in a later round. The operator chose (a) because the new blocker must keep that standing.
- D-7: (a) say to add a row — two short text edits and one assertion; (b) leave both texts — the operator has to work out that a new row is needed. The operator chose (a) because this ticket creates the case.
- D-8: (a) added or edited rows — two more words; (b) added rows only — an edit that decides the question passes. The operator chose (a) because an edit settles the question as an added row does.
- D-9: (a) replace the title and the body — the old text stays in the edit history; (b) the body only — the title still names a check; (c) no edit — the review grades against outdated text. The operator chose (a) because the old text sends the build to a check that no longer exists.
- D-10: (a) taking an answer only — keeping today's behavior passes, also where that is an answer; (b) an omission counts too — more paused runs, and a blocker on parked work; (c) no definition — two reviewers can disagree on one diff. The operator chose (a) because the build prompt tells the build to leave open work out.
- D-11: (a) the reviewer checks it — one lookup per such region; (b) the build states it in the PR — more prompt text and a new PR line; (c) trust the build — the exception can swallow the rule. The operator chose (a) because the review of #957 already did this.
- D-12: (a) one finding with both conditions — the old rule's finding can carry more; (b) two findings — two entries for one defect. The operator chose (a) because the build sees the whole problem in one round.
- D-13: (a) name the Kind cell and the bullet — one more clause in two sentences; (b) file it separately — until then the message leads to a red lint. The operator chose (a) because following the message today gives a record that the lint refuses.
- D-14: (a) add the region — one clause in the build prompt; (b) leave it out — the human who merges learns of it only from the record. The operator chose (a) because otherwise the gap ships with nobody told. A second question set the list: (c) only the regions still to decide — the build judges the condition; (d) every region — the human is asked about settled ones. The operator chose (c) because the section asks only what is open.
- D-18: (a) no blocker at all — a wrong check also lets the row edit through; (b) the old rule still fires — a build that tidies the row loses a round. The operator chose (a) because no question is left to decide.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: exempt — the rule is text that a review model reads (D-4)
AC-2: exempt — the rule is text that a review model reads (D-4)
AC-3: exempt — the rule is text that a review model reads (D-4)
AC-4: exempt — the rule is text that a review model reads (D-4)
AC-5: exempt — the rule is text that a review model reads (D-4)
AC-6: exempt — the rule is text that a review model reads (D-4)
AC-7: exempt — the build prompt is text that a build model reads (D-4)
AC-8: exempt — the short name is text that a review model reads (D-4)
AC-9: a run that ends `build-paused` prints a stop message that says to add a `user-answered` row when no parked row cites the region, to set the Kind cell to `intent` and to write the row's `- D-n:` bullet

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `[blocker]` for a region the build settled | decided (D-1) |
| S-2 | The finding when both rules fire on one region | decided (D-12) |
| S-3 | The stop message of a paused run | decided (D-13) |
| S-4 | The stop message for a region with no parked row | decided (D-7) |
| S-5 | The interactive build prompt's pause text | decided (D-13) |
| S-6 | The PR body's `## Before you merge` section | decided (D-14) |
| S-7 | The rule's short name in a finding | decided (D-6) |
| S-8 | The pause file and the `build-paused` terminal | out-of-scope — their format does not change. |
| S-9 | The review-lead review of a lane PR | out-of-scope — it has no pause rule today, and the ticket changes the lane review. |

## Checks

- bash plugins/dev-pipeline/skills/run/run-pause-selftest.sh

## Intake steps

Requirements: a thin ticket, interviewed (feature). The ticket's premise was out of date. spec-reviewer: no blockers, five gaps, all closed. On the operator's yes, the title and the body were replaced. The implementability probe covered every AC and raised four guess-points. They are settled in D-12, D-14 and D-18.

Split: not triggered at first. One deliverable and no epic label. The register then passed 10 decisions and the ticket came back. Not split, because it is one rule fix in two files.

Explore: done. Read the review rule in both copies, the build prompt, the stop message, the pause suite and the committed records with a region.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: real-record-replay opus 6 · state-table-walk opus 6 · answer-path-dry-run opus 6 · neighboring-instructions opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 0 · questions added 5 (D-10, D-11, D-12, D-13, D-14)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | real-record-replay | Three committed records have a `pause-and-ask` region, and none has a build that settled it (`docs/plans/second-shift-957-decisions.md:22`) | already-had | already had — D-1 |
| F-2 | real-record-replay | The #957 region is a condition, and the ticket does not say who shows that it did not occur (`docs/plans/second-shift-957-decisions.md:22`) | new | became D-11 |
| F-3 | real-record-replay | Two readers disagree on whether leaving the #982 test out settles its region (`docs/plans/second-shift-982-decisions.md:25`) | new | became D-10 |
| F-4 | real-record-replay | The #1369 condition rests on a judgment, and a row that cites the region holds no answer (`docs/plans/second-shift-1369-decisions.md:21`) | new | became D-11, D-16 |
| F-5 | real-record-replay | In #585 the operator answered in a comment and no row carried the answer (retired record format) | not material | not material — the answer goes into a row, as D-2 says |
| F-6 | real-record-replay | In #566 the build kept today's behavior, and readers disagree on whether that settles the region (retired record format) | new | became D-10 |
| F-7 | state-table-walk | The old rule and the new one can both fire on one region with different exits (`plugins/dev-pipeline/skills/run/run.sh:1467`) | new | became D-12 |
| F-8 | state-table-walk | Several parked rows can cite one region, and the finding count is then unclear (`ledger-lint.sh:646`) | not material | not material — one finding per region (D-12); no committed record has this shape |
| F-9 | state-table-walk | The build prompt calls a parked row open by its own provenance, also when another row answers it (`run.sh:1360`) | new | became D-15 |
| F-10 | state-table-walk | A `user-answered` row can cite the region without an answer (`docs/plans/second-shift-1369-decisions.md:21`) | new | became D-16 |
| F-11 | state-table-walk | The exemption for a condition that did not occur has no evidence rule (`docs/plans/second-shift-957-decisions.md:15`) | new | became D-11 |
| F-12 | state-table-walk | The ticket never defines "settles", so an omission can read as a decision (`docs/plans/second-shift-982-decisions.md:25`) | new | became D-10 |
| F-13 | answer-path-dry-run | The stop message points at a row that does not exist for a region with no row (`run.sh:530`) | already-had | already had — D-7 |
| F-14 | answer-path-dry-run | A parked row edited as the stop message says fails the record lint on its Kind cell (`run.sh:530`) | new | became D-13 |
| F-15 | answer-path-dry-run | An answer row also needs a `- D-n:` bullet, which the stop message does not say (`run.sh:530`) | new | became D-13 |
| F-16 | answer-path-dry-run | An answer pushed from another clone does not reach a worktree with uncommitted work (`run.sh:1788`) | not material | not material — existing resume behavior, outside this ticket |
| F-17 | answer-path-dry-run | The resumed build prompt pastes the record from its first commit, without the answer (`run.sh:509`) | new | became D-15 |
| F-18 | answer-path-dry-run | The review rule has no sentence for a region that no row cited (`run.sh:1467`) | already-had | already had — D-3 |
| F-19 | neighboring-instructions | The uncovered-decision rule orders a `user-delegated` row and names no exception for a region (`run.sh:1356`) | new | became D-15 |
| F-20 | neighboring-instructions | A new answer row with Kind `open` or without a bullet fails the record lint (`run.sh:2529`) | new | became D-13 |
| F-21 | neighboring-instructions | A resumed build can stop again on a question that an added row answers (`run.sh:1360`) | new | became D-15 |
| F-22 | neighboring-instructions | A rebuttal or the ticket text gives the blocker other exits (`run.sh:1499`) | not material | not material — general review rules that hold for every finding |
| F-23 | neighboring-instructions | A selftest matches the stop message as one unbroken literal (`run-pause-selftest.sh:22`) | new | became D-17 |
| F-24 | neighboring-instructions | The PR body rule finds open regions only through `deferred` rows (`run.sh:1337`) | new | became D-14 |
| F-25 | premortem | The build settles a region whose only citing row is `user-answered` and holds no answer (`docs/plans/second-shift-1369-decisions.md:21`) | new | became D-16 |
| F-26 | premortem | The build claims that the condition did not occur, and nobody checks it (`docs/plans/second-shift-1369-decisions.md:65`) | new | became D-11 |
| F-27 | premortem | A "your call" answer to a pause becomes `user-delegated` and gets the blocker (`plugins/dev-pipeline/skills/build/SKILL.md:52`) | not material | not material — the baseline already says only `user-answered` clears a region |
| F-28 | premortem | The build fixes the row and then gets a second blocker for the code (`run.sh:1467`) | new | became D-12 |
| F-29 | premortem | A region with no `deferred` row never reaches the PR body (`run.sh:1337`) | new | became D-14 |
| F-30 | premortem | No signal shows whether the new wording works (`run.sh:1360`) | already-had | already had — D-4 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | What the ticket changes now that verdict-check.sh reads no record | The review rule covers a region settled in a row or in code. Operator |
    | D-2 | An added row with provenance user-answered | It clears the blocker. Operator |
    | D-3 | A region that no row cites | Covered; the rule keys on the region. Operator |
    | D-4 | How the rule text is tested | Exempt; check-lockstep-pairs.sh holds the copies equal. Operator |
    | D-5 | Build prompt ban for a rowless region | The sentence at run.sh:1360 widens to the region's question. Operator |
    | D-6 | Short rule name | "region" in place of "row" at run.sh:1514, run.sh:1530 and SKILL.md:300. Operator |
    | D-7 | Where the answer goes for a rowless region | A new user-answered row; run.sh:530 and run.sh:1364 say so. Operator |
    | D-8 | Rows the build edits | Covered beside added rows. Operator |
    | D-9 | A conditional region whose condition did not occur | No blocker and no stop. Operator, by the ticket edit |

    Facts held: verdict-check.sh has no pause logic. The review rule is a lockstep pair at run.sh:1467 and SKILL.md:208. The short name has three sites. run-pause-selftest.sh asserts on the stop message and on the handoff prompt. Three records in docs/plans have a pause-and-ask region, and one of them has no parked row. No record shows a build that settled a region in an added row.

</details>
