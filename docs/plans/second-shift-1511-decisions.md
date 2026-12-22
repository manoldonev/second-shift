# Decision record — #1511 A review session can drop pass-1 blockers, and the posted verdict shows nothing

Receipt: v6

## Summary

The join takes the pass-1 draft and adds back each pass-1 finding that the review session's verdict does not account for. An open finding that came from pass 1 carries a `[pass-1 <id>]` marker. Each pass-1 finding that leaves `## Findings` is named by its id on a `## Notes` line. The join refuses to run in the verdict format without a readable pass-1 draft.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | A pass-1 finding that the verdict does not account for | The join adds it back to `## Findings` with its own text, tagged `[pass-1]`, under the next free id. It gates. An approve becomes needs-work, by the rule for blind findings. No verdict is refused for it. Departs from the ticket's Expected point 2: it read "refuses a verdict that is missing one". | user-answered | intent |
| D-2 | How an open finding names its pass-1 source | A marker right after the finding's id: `- [blocker] B1 [pass-1 B2] path:line — <defect>`. A finding that merges several pass-1 findings carries one marker for each. Both lockstep copies of the verdict grammar state it. | user-answered | intent |
| D-3 | Which pass-1 findings are covered | Blockers and notes. D-12 states the one exception. | user-answered | intent |
| D-4 | Pass-1 findings that may leave `## Findings` | Each exit names `pass-1 <id>` on a `## Notes` line. A finding that an earlier verdict accepted, one whose rebuttal is accepted now, and one about a post-merge check each get a `- decided:` line that says where it was settled. A later-round note gains the id: `- later-round note: <file:line> pass-1 <id> — <defect>`. The join adds back an unaccounted pass-1 finding on an unchanged line too. | user-answered | intent |
| D-5 | The join's pass-1 input | A new option on `verdict-join.sh` that takes the pass-1 draft. The verdict format refuses to join without it. Inputs: `--pass1 <file>`, required with `--format verdict`, which is the default; optional with `--format report`. A finding is accounted for by a `[pass-1 <id>]` marker right after an open finding's id, or by `pass-1 <id>` before the first ` — ` of a dropped, decided or later-round line. A bare id or `blind <id>` does not count. A pass-1 finding with no id cannot be accounted for, so it is added back, as a blind one is today. Outputs: the joined verdict on stdout, with the added findings. A pass-1 draft whose section holds `None.` adds nothing. Errors: exit 2 with no verdict on stdout when the option is absent in the verdict format, or when the file cannot be read. run: `grep -c "pass1" plugins/dev-pipeline/tools/verdict-join.sh` → 0. From: F-23, F-28 | user-answered | intent |
| D-6 | An added-back pass-1 finding beside the blind findings | It counts as a lane finding. The join adds pass-1 findings first. The blind rule then runs over them unchanged: a blind blocker within 3 lines merges into it and keeps its text. The `lane vs blind` counts and the hidden machine line hold it on the lane side. The machine line's version does not change. run: `sed -n '61,62p' plugins/dev-pipeline/tools/verdict-join.sh` → src (lead or blind). From: F-6 | user-answered | intent |
| D-7 | The ticket text | Rewritten with AC-1 to AC-8, the incident kept, and what #1499 and #1552 shipped stated. Departs from the ticket's Expected point 3: it read "a verdict missing a pass-1 blocker is refused". | user-answered | intent |
| D-8 | The checker | `verdict-check.sh` does not change. It accepts the marker and the later-round id today. run: `bash plugins/dev-pipeline/tools/verdict-check.sh <a draft with both forms>` → no output, exit 0 | codebase-derived | fact |
| D-9 | The callers of the verdict format | Two callers: `run.sh` and the manual review. review-lead calls the join with `--format report`. The replay kit's lane arm runs `joined_post` from `run.sh`, so it inherits the change. run: `git grep -n 'verdict-join.sh" ' -- plugins` → run.sh:1715, review-lead/SKILL.md:518 with `--format report`; run: `grep -n joined_post plugins/review-toolkit/evals/review-replay-eval/lane-review.sh` → 69 | codebase-derived | fact |
| D-10 | The existing case that this change breaks | Case p1 of `run-pass1-selftest.sh` expects an approve after pass 1 raised a blocker that the review never mentions. That is the defect, so the build changes the case. run: `grep -n 'raised a blocker the fake review then approved' plugins/dev-pipeline/skills/run/run-pass1-selftest.sh` → 19 | codebase-derived | fact |
| D-11 | Whether a script checks the reason for a drop | No. #1531 settled it. run: `gh issue view 1531 --json body --jq .body` → "No checker or gate enforces the quote." | codebase-derived | fact |
| D-12 | Pass 1's `ticket-unavailable` note | The join never adds it back. It reuses the skip for the blind draft's note. run: `grep -n 'ticket-unavailable(' plugins/dev-pipeline/tools/verdict-join.sh` → 309 | user-answered | intent |
| D-13 | A pass-1 id on a line carried over from an earlier verdict | An id names only the current round's pass-1 finding. A carried line drops its old id. It gets a new one only when this round's pass 1 raised the same defect. Both lockstep copies of the later-round rules state it. | user-answered | intent |
| D-14 | The hidden line's `vd.lead` when only pass 1 flips the verdict | The session's own verdict, before the add-back. The text `blind flipped the verdict` appears only when a blind finding made the flip. run: `sed -n '57,58p' plugins/dev-pipeline/tools/verdict-join.sh` → vd (both verdicts before the join) | codebase-derived | fact |

Options weighed:

- D-1: (a) add it back — reuses the join's rule for blind findings, a forgotten line costs a build round, departs from "refuses"; (b) refuse the verdict — a new gate in verdict-check.sh, a second failure in the lane ends the run review-unbound; (c) No new mechanism: close the ticket on the `- dropped:` and `- decided:` prompt rule (review/SKILL.md:110) — loses the guarantee. user-answered chose (a) because nothing can vanish and no review session runs again.
- D-2: (a) a marker on the finding — exact, changes the grammar in two lockstep copies, a forgotten marker lists the finding twice; (b) No new mechanism: the same place in the code, with pass 1's text repeated — loses exactness, a finding that moved is listed twice; (c) the same place, no repeated text — a drop beside another finding still vanishes. user-answered chose (a) because it is exact and its failure is a duplicate, not a loss.
- D-3: (a) blockers and notes — a forgotten note can also cost a build round; (b) blockers only — a note can still vanish. user-answered chose (a) because the ticket says every finding.
- D-4: (a) each exit names its id — changes prompt text, a forgotten line flips an approve; (b) No new mechanism: skip unchanged lines, as `--changed` does for blind findings — loses the ticket's own round-3 case. user-answered chose (a) because that exit is what hid B3.
- D-5: (a) refuse to join — about 60 selftest calls need the input; (b) No new mechanism: an optional flag, like `--changed` — loses the protection when a manual session leaves it out. user-answered chose (a) because both lane callers always hold the draft.
- D-6: (a) No new mechanism: treat it as a lane finding under the existing blind rule (verdict-join.sh:12-16) — loses nothing in the verdict, the counts credit the lane; (b) keep them separate — one defect can be listed twice, the machine line gets a new version. user-answered chose (a) because pass 1 is part of the lane review.
- D-7: (a) rewrite with AC ids — changes the public issue, each criterion needs a test; (b) fix the three points only — no per-criterion test check, the outdated premise stays. user-answered chose (a) because every criterion becomes testable.
- D-12: (a) No new mechanism: skip it, by the rule at verdict-join.sh:309 — loses the sign that pass 1 had no ticket; (b) add it back — a failed Jira read costs a build round with nothing to fix. user-answered chose (a) because the note reports a tool failure.
- D-13: (a) only this round's ids — one sentence in both prompt copies, a session that ignores it can hide a finding; (b) put the round in the id — a script enforces it, the manual review has no trusted round count. user-answered chose (a) because an id only means something within its round.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: a join whose lane draft is an approve that does not account for a pass-1 blocker prints a needs-work that lists the blocker, with its text, tagged `[pass-1]`, under a free id
AC-2: the same join with an unaccounted pass-1 note prints a needs-work that lists the note, and an unaccounted `ticket-unavailable` note leaves the approve as it is
AC-3: a marker on an open finding, and an id on a dropped, a decided and a later-round line, each keep the finding from being added; a bare id, `blind <id>` and a mention after the first dash do not
AC-4: with `--changed` naming no line of the finding's file, an unaccounted pass-1 finding is still added
AC-5: a verdict-format join exits 2 with no verdict on stdout when the pass-1 draft is absent or unreadable, and a report-format join without one still prints its report
AC-6: a blind blocker within 3 lines of an added-back pass-1 blocker leaves one finding in the joined verdict
AC-7: a run.sh round whose fake review approves without the pass-1 blocker posts a needs-work that lists it (a run-pass1-selftest case)
AC-8: the review prompt that run.sh spawns states the marker on an open finding and the id on each exit line, the accepted-earlier, post-merge and later-round exits included, and says that a carried line drops its old id

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | An added-back finding in the posted verdict | decided (D-1) |
| S-2 | The marker on an open finding | decided (D-2) |
| S-3 | The notes lines for findings that leave | decided (D-4) |
| S-4 | One defect found by pass 1 and the blind review | decided (D-6) |
| S-5 | `verdict-join.sh`, called by run.sh and the manual review | contract (D-5) |
| S-6 | The hidden machine line, read by scripts | decided (D-6) |
| S-7 | `verdict-check.sh` | out-of-scope — its rules and arguments do not change. |
| S-8 | The review-lead report | out-of-scope — review-lead has no pass 1. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`

## Intake steps

Requirements: the ticket body as written, then rewritten on the operator's yes. spec-reviewer: needs revision. The code settled the outdated premise. The interview settled the matching rule and the exits. The implementability probe found 3 gaps. The operator settled two (D-12, D-13), and the code settled one (D-14).

Split: not split. The work is one deliverable and fits one PR.

Explore: done. Read the join, the checker, the review skill, run.sh's review round, the replay kit and the stored lane runs.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12. The corpus was empty.

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: finding-fate-ledger opus 6 · incident-replay opus 6 · caller-and-input-map opus 6 · corpus-measurement opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 2 (D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | finding-fate-ledger | Kept, renumbered, merged, later-round and resolved findings carry no pass-1 id (review/SKILL.md:299-302). | already-had | already had — D-2 |
| F-2 | finding-fate-ledger | Dropped and decided lines carry the pass-1 id, and three other exits need no id (review/SKILL.md:110). | already-had | already had — D-4 |
| F-3 | finding-fate-ledger | No script receives the pass-1 draft for comparison (verdict-join.sh:4-7, run.sh:1964). | already-had | already had — D-5 |
| F-4 | finding-fate-ledger | Bare ids are ambiguous: in run-1549 the posted B2 is pass-1 B3. | already-had | already had — D-2 |
| F-5 | finding-fate-ledger | In run-1459 round 2, an approve never mentions the pass-1 blocker at verdict-check.sh:41. | already-had | already had — D-1 |
| F-6 | finding-fate-ledger | The join restores a silent blind finding, and the machine line has no pass-1 source (verdict-join.sh:61-65). | new | became D-6 |
| F-7 | incident-replay | The format has had a place for a drop since 9390d5f4, 58 minutes after the filing. | already-had | already had — D-7 |
| F-8 | incident-replay | Nothing refuses an approve that omits every pass-1 blocker (verdict-check.sh:42). | already-had | already had — D-1 |
| F-9 | incident-replay | A recorded drop survives the join, and no script checks its grounds (verdict-check.sh:98). | already-had | already had — D-11 |
| F-10 | incident-replay | Blind findings have the safety net that pass-1 findings lack (verdict-join.sh:342-358). | already-had | already had — D-1 |
| F-11 | incident-replay | Neither reason the session gave is a stated ground for a drop (review/SKILL.md:110, :279). | not material | not material — the reason for a drop is out of scope |
| F-12 | incident-replay | Which exits must carry a pass-1 id (review/SKILL.md:110, :299-302). | already-had | already had — D-4 |
| F-13 | caller-and-input-map | Neither script reads a pass-1 draft, and a made-up pass-1 id passes the checker (verdict-check.sh:42). | already-had | already had — D-5 |
| F-14 | caller-and-input-map | The sentence the ticket quotes is gone from the skill since #1499 (review/SKILL.md:110). | already-had | already had — D-7 |
| F-15 | caller-and-input-map | run.sh holds the pass-1 draft at the join, and a miss runs a new pass 1 (run.sh:1952-1975). | already-had | already had — D-9 |
| F-16 | caller-and-input-map | In the manual review the session itself runs the join and the checker (review/SKILL.md:344-380). | already-had | already had — D-9 |
| F-17 | caller-and-input-map | Three checker callers have no pass-1 draft to pass (review-lead/SKILL.md:601). | already-had | already had — D-8 |
| F-18 | caller-and-input-map | A pass 1 with no findings section is already a miss, and `None.` passes (run.sh:1668). | not material | not material — the handling stays as it is |
| F-19 | corpus-measurement | Of 160 stored pass-1 findings, 117 are open, 40 have a notes line and 3 have no line. | already-had | already had — D-1 |
| F-20 | corpus-measurement | Three pass-1 blockers have no line, and all three verdicts are approves (run-1459, run-1397, run-1466). | already-had | already had — D-1 |
| F-21 | corpus-measurement | None of the 18 findings since the marked-id rule vanished. | already-had | already had — D-1 |
| F-22 | corpus-measurement | An id in both drafts can name two different findings (run-1549, run-1398). | already-had | already had — D-2 |
| F-23 | corpus-measurement | One stored pass-1 finding of 160 has no id (run-1450, pass1-verdict-2.2.md:5). | new | became D-5 |
| F-24 | corpus-measurement | The stored runs hardly cover manual reviews. | already-had | already had — D-1 |
| F-25 | premortem | A check on bare ids refuses a kept finding and passes a dropped one (verdict-join.sh:25-26). | already-had | already had — D-2 |
| F-26 | premortem | Exits other than dropped and decided stay unmarked, and the round-3 drop recurs (review/SKILL.md:279-280). | already-had | already had — D-4 |
| F-27 | premortem | A blocker became a round-3 later-round note and the lane approved (run-1464, lane-verdict-3.3.md). | not material | not material — the round-3 demotion rule allows it, and D-4 names the id |
| F-28 | premortem | With an optional input, a manual session can leave it out (review/SKILL.md:354). | new | became D-5 |
| F-29 | premortem | A refusal after the session ends costs a review round (run.sh:325). | already-had | already had — D-1 |
| F-30 | premortem | Resolved and rebutted states would collide with the shipped lines (review/SKILL.md:301-302). | already-had | already had — D-7 |

### Snapshot

    # Snapshot #1511 (before the pool was read)

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | What happens to a pass-1 finding the verdict does not account for | open: to ask. Join adds it back as a gating finding, a check refuses the verdict, or no new mechanism |
    | Q-2 | How a pass-1 finding counts as accounted for | open: to ask. Site match within 3 lines, or a required `pass-1 <id>` marker |
    | Q-3 | Notes too, or blockers only | open: to ask |
    | Q-4 | Exits with no line today: post-merge-check items, findings an earlier verdict accepted, later-round notes (no id) | open: to ask |
    | Q-5 | Presence only, or validity of the drop reason too | open: to ask. #1531 decided that no checker enforces the quote |
    | Q-6 | A selftest case, and a run.sh case if run.sh changes | CLAUDE.md requires the run.sh case |

    Facts held:

    - The `- dropped:` and `- decided:` lines with `pass-1 <id>` shipped in #1499 and #1552, after the ticket was filed.
    - verdict-join.sh takes the lane and plain drafts only. It never receives the pass-1 draft. It reads only `blind <id>` markers.
    - The join adds back an unnamed blind finding. In a later review it leaves out one on an unchanged line.
    - verdict-check.sh takes one argument, the body. post-review-status.sh, review-lead and post-pending-review.sh call it too.
    - A refusal in run.sh re-spawns the review once, then ends review-unbound. The re-spawn runs pass 1 and the plain review again.
    - The review session runs verdict-check.sh on its own draft before it ends. The join runs after it ends.
    - Kept findings carry the verdict's own ids, not pass 1's.
    - Saved lane runs since #1499: 19 pass-1 findings, 7 named by id, 10 within 3 lines of a finding, 2 as later-round notes, 0 with no match. Before #1499: 109 blockers, 8 with no match, 10 with only a same-file finding.
    - The incident was a manual /dev-pipeline:review session in round 3.
    - Epic #1448 states that the overhaul adds no gate, verdict rule, checker or enforcement script. #1511 is not listed as its slice.
    - #1565 compares the old lane with main at launch.
    - The replay kit's lane-review.sh runs the same round from run.sh's functions.

</details>
