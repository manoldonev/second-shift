# Decision record — #1398 The build adds mechanism the record did not have without putting the options to the requester

Receipt: v5

## Summary

The build prompt gains the intake size rule for any choice the build makes. A record row that the build adds or edits with a new unit of mechanism lists its options, including the "No new mechanism" one. The PR body's decisions table marks such a row. A hand-run steer that delegates is recorded as `user-delegated`. A review `Fix:` line no longer prescribes new mechanism: it offers "accept the gap" for the requester to choose, in the lane and in review-lead.

Open regions: OR-1, where the review accepts a gap rebuttal (default: the `review-later-round` block). OR-2, the replay heads (default: the operator supplies them). OR-3, the handoff gap-only round (default: a fresh review).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Split the ticket | Not split. All three proposal items ship in one PR. | user-answered | intent |
| D-2 | Which `verdict-style` copies change for item 3 | All three copies: `run.sh`, `dev-pipeline/skills/review/SKILL.md` and `review-toolkit/skills/review-lead/SKILL.md`. On a foreign PR, the PR author makes the "accept the gap" choice. `review-lead/SKILL.md` gains one sentence outside the block: "the requester" in a `Fix:` line means the PR author. | user-answered | intent |
| D-3 | How "accept the gap" passes through the lane loop | The build adds no mechanism. It replies on the PR and puts "accept the gap, or add <unit>" under `## Before you merge`. The next review accepts that reply as a valid rebuttal. A round whose only open finding is such a gap pushes nothing and ends `no-progress`. That stop hands the choice to the requester. run: `sed -n 2122,2127p plugins/dev-pipeline/skills/run/run.sh` → if [ "$after" = "$BOUND_SHA" ] ... terminal no-progress. From: F-4 | user-answered | intent |
| D-4 | Which copies of the fix-round instruction carry the D-3 path | Both copies: the lane fix round in `run.sh` and step 5 of `build/SKILL.md`, which the handoff build follows. run: `grep -n "fix each finding\|Fix each finding" plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/build/SKILL.md` → run.sh:1151, build/SKILL.md:70. From: F-9 | codebase-derived | fact |
| D-5 | Stop the run on a build-time mechanism addition, or continue | Continue. The row carries its options and the PR body's decisions table shows it. The requester judges it at merge. | user-answered | intent |
| D-6 | Which build-time rows must list their options | Every row the build adds or edits, in any round, fix rounds included, whose resolution adds a unit from the closed list in `plan-interview/SKILL.md`. | user-answered | intent |
| D-7 | Where the size rule sits in the build prompt | In the unconditional record-rules text of `build_prompt`, beside the `Added in build:` rule. Round 1, checks-red retries, fix rounds, `--resume` and the handoff session all get that text. run: `grep -n 'build_prompt() {\|if \[ "\$1" -eq 1 \]; then\|Added in build:' plugins/dev-pipeline/skills/run/run.sh` → 1112, 1137, 1162. From: F-7, F-8 | codebase-derived | fact |
| D-8 | How `## Decisions made for you` marks a build-time mechanism row | The Decision cell starts with `Added in build:` or `Changed in build:` and names the unit. The instruction sits in the unconditional record rules, so fix-round rows get it too. The table item at `run.sh:1146` is in the round-1 branch only (run: `grep -n 'if \[ "\$1" -eq 1 \]; then' plugins/dev-pipeline/skills/run/run.sh` → 1137). Departs from the ticket's Proposal item 2: "the scheduler's "Decisions made for you" table". From: F-20 | user-answered | intent |
| D-9 | The options form of a build-time row | The build prompt states it. The build appends a bullet under the record's `Options weighed:` list: lettered options, the "No new mechanism" option naming the existing thing at `path:line`, and "<decider> chose (x) because". The decider is the row's Provenance value: the build on a `user-delegated` row, the operator on a steer row that picked an option. cited (convention): plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md:75 | user-answered | intent |
| D-10 | The `Fix:` line when only new mechanism restores the outcome | One `Fix:` line states the outcome to restore. When only new mechanism restores it, the line reads `Fix: accept the gap, or add <unit> — the requester chooses.` The four-line note cap stays. From: F-2, F-29 | user-answered | intent |
| D-11 | The `run.sh` selftest rule for this change | Exempt. The change is prompt text only, and a prose-presence guard is forbidden. The PR names the exemption. From: F-19 | user-answered | intent |
| D-12 | The replay of item 3 | A pre-merge gate the operator runs. The PR's `## Before you merge` names it and its pass criteria. It covers the `verdict-style` prompt and `plain-review.md` (D-20). The heads fall under OR-2. Pass: no new-prompt `Fix:` line names a closed-list unit, and each mechanism-only finding offers "accept the gap". The blocker count that matches the old prompt does not drop. Harness: `plain-review.sh run --prompt`. From: F-23, F-24 | user-answered | intent |
| D-13 | Measurement for items 1 and 2 | PM-1: the operator reads the next 4 lane PRs where a build adds or edits a mechanism row. | user-answered | intent |
| D-14 | The ticket's acceptance criteria | Intake added AC-1 to AC-7 and PM-1 to the ticket body, built from these rows. | user-answered | intent |
| D-15 | Test exemptions for AC-1 to AC-6 | All six are exempt. Each is prompt text, and no model-free test proves it. | user-answered | intent |
| D-16 | The consumer doc `SECOND-SHIFT.md` | Unchanged. Line 17 states the principle, and the `Changelog:` trailer carries the new rules. From: F-11 | user-answered | intent |
| D-17 | The code-review bench after a review-lead change | The PR's `## Before you merge` names the Martian bench run, because D-2 edits review-lead. cited (convention): docs/testing.md:675 | codebase-derived | fact |
| D-18 | The foreign-PR poster | Unchanged. It copies a finding's continuation lines verbatim, so the new `Fix:` content passes through. run: `sed -n 15p plugins/review-toolkit/scripts/post-pending-review.sh` → inline comment: the defect and its continuation lines. From: F-6 | codebase-derived | fact |
| D-19 | Where the review states that it accepts a gap rebuttal | Parked under OR-1. | deferred | open |
| D-20 | Whether item 3 reaches the blind review | Yes. `plain-review.md` gains the same rule: a finding states the outcome, and when only new mechanism restores it, it offers "accept the gap, or add <unit>". `pass-1-review.md` is unchanged, because the lane pass 2 applies `verdict-style`. The PR's `## Before you merge` notes that the `plain-review.sh` default prompt changed. A comparison with earlier plain scores passes the old file with `--prompt`. The bench's plain arm is a separate file. run: `sed -n 20p plugins/dev-pipeline/tools/verdict-join.sh` → No session edits a [blind] note | user-answered | intent |
| D-21 | Which past heads the item-3 replay uses | Parked under OR-2. | deferred | open |
| D-22 | The handoff fix round after a gap-only round | Parked under OR-3. | deferred | open |
| D-23 | The provenance of a hand-run steer that delegates | `build/SKILL.md` step 3 records a steer that hands the choice to the build ("your call") as `user-delegated`. The size rule and the options bullet then apply. A steer that picks an option stays `user-answered`. Reason: a `user-answered` row removes the review's over-engineering note (`run.sh:1236`). | user-answered | intent |
| D-24 | Test exemption for AC-7 | Exempt. It is prompt text in `build/SKILL.md`, and no model-free test proves it. | user-answered | intent |

Options weighed:

- D-1: (a) Two parallel slices — items 1–2 build now, item 3 waits on its blockers and replay, two runs; (b) No split, one PR — items 1–2 wait on item 3's replay and touch review-toolkit; (c) Narrow to items 1–2 — item 3 leaves the ticket unowned. user-answered chose (b) because the operator wants one PR.
- D-2: (a) All three copies, "No new mechanism" — the existing lockstep changes in place, touches review-toolkit and triggers the bench; (b) Lane copies only — restructures the lockstep, lane and foreign reviews diverge. user-answered chose (a) because one rule stays in one block.
- D-3: (a) Rebuttal and `## Before you merge`, "No new mechanism" — no new grammar, an approve can carry an open choice; (b) Pause the run — new pause grammar without an OR-n, a round per case; (c) Keep today's loop — the build adds the mechanism, as in the lock case. user-answered chose (a) because it leaves the choice with the requester. Re-asked once with F-4: (a) Keep it, the stop is the ask, "No new mechanism" — the terminal line hides the gap text; (b) The build commits a row — the build records a choice that is not its own; (c) Scheduler exemption — new scheduler logic. user-answered chose (a) again.
- D-2, second question: (a) Define it outside the block — one review-lead sentence, the comment text unchanged; (b) Neutral word in the block — AC-5's literal text changes; (c) Change nothing more — the author must guess who is meant. user-answered chose (a) because it keeps the lockstep.
- D-5: (a) Continue and surface, "No new mechanism" — a heavy choice can reach review, with the over-engineering note as backstop; (b) Pause and ask — new pause grammar, a round per case. user-answered chose (a) because a stop costs a round.
- D-6: (a) New, edited and fix-round rows — covers both motivating cases; (b) New rows only — misses the cache case, an edit. user-answered chose (a) because both cases fall outside new rows.
- D-8: (a) Decision-cell prefix — one prompt sentence, no mechanical check; (b) "No new mechanism", the table as it is — loses: an added row reads like an intake-delegated one; (c) Scheduler computes it — new scheduler logic with a selftest anchor. user-answered chose (a) because it is the smallest change that tells the rows apart.
- D-9: (a) The build prompt states it — dev-pipeline only, two copies of the form can drift; (b) Amend `interviewing-baseline` — one source, touches intake-toolkit mirrors; (c) "No new mechanism", no bullet — loses: the options weighed are not shown. user-answered chose (a) because the change stays in dev-pipeline.
- D-10: (a) Same `Fix:` line with new content, "No new mechanism" — fits the cap, no reader changes; (b) Separate `Gap:` line — a new token against the four-line cap. user-answered chose (a) because a new line risks the cap.
- D-11: (a) Record an exemption, "No new mechanism" — loses: nothing stops the unit list from drifting; (b) LOCKSTEP the unit list — a real drift guard across two plugins. user-answered chose (a) because a lockstep forces verbatim text across plugins.
- D-12: (a) Pre-merge gate — the PR waits on the replay; (b) Post-merge check — a failed replay needs a revert; (c) No replay — departs from the operator's standing rule. user-answered chose (a) because a failed replay never reaches main.
- D-13: (a) PM-n read of the next 4 PRs — a read of records the lane already writes; (b) No measurement — nothing shows the rule bites. user-answered chose (a) because it matches the trial of the earlier intake rule.
- D-14: (a) Add an AC block — one tracker write, numbered criteria for review; (b) No ACs — scope review grades by position. user-answered chose (a) because review grades numbered criteria.
- D-15: (a) Exempt all six — proof comes from the replay and PM-1; (b) Exempt all but AC-5 — a lockstep test that passes without the change. user-answered chose (a) for the reason of D-11.
- D-20: (a) Extend to `plain-review.md` — a fourth prompt, which the replay covers; (b) Lane copies only — blind findings can still prescribe mechanism. user-answered chose (a) because a blind finding gates the round as a lane finding does. Re-asked once, because `plain-review.sh` defaults to this prompt: (a) Keep it and pin with `--prompt`, "No new mechanism" — a replay that forgets the flag mixes prompts; (b) Separate lane copy — two prompts that can drift; (c) Revert — blind findings can still prescribe mechanism. user-answered chose (a) again.
- D-23: (a) Fix in this ticket — one sentence in a file this PR edits; (b) File a follow-up — the path stays open until it ships; (c) Leave it — the cache-case path stays open. user-answered chose (a) because it closes the motivating case.
- D-24: (a) Exempt AC-7 — PM-1 is the only evidence; (b) Needs a test — only a forbidden prose-presence guard exists. user-answered chose (a) for the reason of D-15.
- D-16: (a) Leave it — consumers learn the rules from the changelog; (b) Add one sentence — one more file, synced into consumer repos. user-answered chose (a) because line 17 states the principle.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Where the review prompt states that it accepts a gap rebuttal (D-19) | reversible-default-and-flag |
| OR-2 | Which past heads the item-3 replay uses (D-21) | reversible-default-and-flag |
| OR-3 | The handoff fix round after a gap-only round (D-22) | reversible-default-and-flag |

- OR-1 default: one sentence in the `review-later-round` lockstep block, in both copies (`run.sh` and `dev-pipeline/skills/review/SKILL.md`). The intake agent chose it. Reversing it moves one sentence.
- OR-2 default: the `## Before you merge` line names the harness and the criteria, and the operator supplies the heads. The heads sit on consumer repos, which the PR must not name. The intake agent chose it. Reversing it adds a list to the PR body.
- OR-3 default: `build/SKILL.md` step 5 tells the operator to run a fresh review, which accepts the rebuttal under OR-1. The intake agent chose it. Reversing it changes one sentence.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: exempt — prompt text in the build prompt; no model-free test proves it (D-15)
AC-2: exempt — prompt text in the build prompt; no model-free test proves it (D-15)
AC-3: exempt — prompt text in the build prompt; no model-free test proves it (D-15)
AC-4: exempt — no code path changes; the run continues as it does today (D-15)
AC-5: exempt — prompt text in three lockstep copies; check-lockstep-pairs.sh keeps them equal (D-15)
AC-6: exempt — prompt text in the fix-round instructions; no model-free test proves it (D-15)
AC-7: exempt — prompt text in build/SKILL.md step 3; no model-free test proves it (D-24)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Build prompt record rules in `build_prompt` | decided (D-7) |
| S-2 | `Options weighed:` bullet on a build-time row | decided (D-9) |
| S-3 | PR body `## Decisions made for you` table | decided (D-8) |
| S-4 | Verdict `Fix:` lines, lane and manual review | decided (D-10) |
| S-5 | Foreign-PR inline comments from review-lead | decided (D-2) |
| S-6 | Fix-round build instruction, lane and handoff | decided (D-4) |
| S-7 | PR body `## Before you merge` gap line | decided (D-3) |
| S-8 | `no-progress` terminal detail line | out-of-scope — the line is unchanged; the stop itself is the requester's prompt (D-3). |
| S-9 | Consumer doc `SECOND-SHIFT.md` | decided (D-16) |
| S-10 | `verdict-check.sh` four-line note cap | decided (D-10) |
| S-11 | Pause-and-ask stop file | decided (D-5) |
| S-12 | Blind-review findings joined as [blind] | decided (D-20) |
| S-13 | Handoff step 5 after a gap-only round | decided (D-22) |
| S-14 | Provenance of a hand-run delegating steer | decided (D-23) |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with two blockers on item 3 and seven gaps; the interview closed them. The probe ran once. Two guess-points were asked (D-2, D-20), two were resolved from the code (D-8, D-9), and two were parked as OR-2 and OR-3.

Split: not split. Two deliverables triggered it; the operator chose one PR (D-1).

Explore: done. Read `build_prompt`, the review prompt, the `verdict-style` copies, `build/SKILL.md`, `verdict-check.sh` and the poster.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC block at intake; the measurement became PM-1 (D-13)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: review-grammar-consumers opus 6 · build-prompt-round-parity opus 6 · existing-mechanism-inventory opus 6 · verification-path opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 0 · questions added 2 (D-10, D-16)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | review-grammar-consumers | The `Fix:` rule has three byte-equal `verdict-style` copies (`run.sh:1314`) | already-had | already had — D-2 |
| F-2 | review-grammar-consumers | `verdict-check.sh` fails a note over four lines, Fix line included (`verdict-check.sh:108`) | new | became D-10 |
| F-3 | review-grammar-consumers | The fix round allows only fix or rebut (`run.sh:1151`) | already-had | already had — D-3 |
| F-4 | review-grammar-consumers | A rebuttal-only round ends `no-progress` (`run.sh:2121`) | already-had | became D-3 |
| F-5 | review-grammar-consumers | A user-delegated row never accepts a break (`run.sh:1236`) | already-had | already had — D-3 |
| F-6 | review-grammar-consumers | The foreign-PR poster copies Fix lines verbatim (`post-pending-review.sh:15`) | new | became D-18 |
| F-7 | build-prompt-round-parity | Record rules at `run.sh:1162` reach every build spawn | new | became D-7 |
| F-8 | build-prompt-round-parity | Resume and checks-red retries get the round-1 text (`run.sh:2077`) | new | became D-7 |
| F-9 | build-prompt-round-parity | The handoff fix round follows `build/SKILL.md` step 5 (`build/SKILL.md:70`) | new | became D-4 |
| F-10 | build-prompt-round-parity | The intake rule has three parts the build lacks (`plan-interview/SKILL.md:48`) | already-had | already had — D-9 |
| F-11 | build-prompt-round-parity | `SECOND-SHIFT.md` also states the build-row rule (`SECOND-SHIFT.md:17`) | new | became D-16 |
| F-12 | build-prompt-round-parity | Item 3 sits in `review_prompt`, not `build_prompt` (`run.sh:1217`) | already-had | already had — D-3 |
| F-13 | existing-mechanism-inventory | The build writes the decisions table, not the scheduler (`run.sh:1146`) | already-had | already had — D-8 |
| F-14 | existing-mechanism-inventory | The table already lists every added or edited row (`run.sh:1162`) | already-had | already had — D-8 |
| F-15 | existing-mechanism-inventory | The size rule exists only in intake-toolkit (`plan-interview/SKILL.md:48`) | already-had | already had — D-9 |
| F-16 | existing-mechanism-inventory | Pass 1 already flags over-engineering as a note (`pass-1-review.md:26`) | not material | not material — pass 1 is unchanged and stays the backstop |
| F-17 | existing-mechanism-inventory | Pause covers only declared regions (`run.sh:499`) | already-had | already had — D-5 |
| F-18 | existing-mechanism-inventory | The Fix line appears in three files (`review-lead/SKILL.md:737`) | already-had | already had — D-2 |
| F-19 | verification-path | A LOCKSTEP pair is the only model-free guard for item 1 (`writing-tests/SKILL.md:13`) | new | became D-11 |
| F-20 | verification-path | Only a scheduler-computed mark is model-free testable (`run.sh:1585`) | new | became D-8 |
| F-21 | verification-path | Item 3 cannot stay in the lane (`scripts/check-lockstep-pairs.sh`) | already-had | already had — D-2 |
| F-22 | verification-path | No replay rule is written in the tree (`CLAUDE.md:157`) | already-had | already had — D-12 |
| F-23 | verification-path | `plain-review.sh run --prompt` is the replay harness (`plain-review.sh:18`) | new | became D-12 |
| F-24 | verification-path | Pass criteria for the replay, with a harm check (`plan-interview/SKILL.md:48`) | new | became D-12 |
| F-25 | premortem | A run.sh-only edit turns the lockstep check red (`run.sh:1314`) | already-had | already had — D-2 |
| F-26 | premortem | The reply round has no route for "accept the gap" (`run.sh:1151`) | already-had | already had — D-3 |
| F-27 | premortem | The table mark would be prompt text only (`run.sh:1146`) | already-had | already had — D-8 |
| F-28 | premortem | A lane build cannot run the replay (`run.sh:1359`) | already-had | already had — D-12 |
| F-29 | premortem | An "accept the gap" alternative lengthens notes past the cap (`verdict-check.sh:108`) | new | became D-10 |
| F-30 | premortem | The ticket-amend path in handoff stays untouched (`run.sh:1176`) | not material | not material — the amend records the requester's own departure |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Split | No split; all three items in one PR (operator answered) |
    | D-2 | Which verdict-style copies item 3 changes | open — three byte-equal copies: run.sh:1314-1343, dev-pipeline review/SKILL.md:267-296, review-toolkit review-lead/SKILL.md:718-747; review-lead serves foreign PRs with no requester |
    | D-3 | How "accept the gap" travels through the review loop | open — any finding makes needs-work (run.sh:1300); a finding resolves only fixed, rebutted with an accepted rebuttal, or turned into a ticket edit (run.sh:1270-1271); user-delegated never accepts a break (run.sh:1236) |
    | D-4 | Pause-and-ask or continue on a build-time mechanism addition | open — recommend continue; pause needs `paused: OR-n` (run.sh:1166-1168) |
    | D-5 | Item 2 trigger: new rows only, or edited and fix-round rows too | open — the cache case was an edited row; the lock row came in a fix round (run.sh:1151) |
    | D-6 | Table marker for a build-added mechanism row | open — the build, not the scheduler, writes the table (run.sh:1146); it already lists every row added or edited after $FIRST |
    | D-7 | Options-weighed form for a build-time row | open — interviewing-baseline:77 assumes a question put to the user |
    | D-8 | Selftest for a prompt-only run.sh change | open — writing-tests forbids prose-presence guards; precedent second-shift-1342 D-11 |
    | D-9 | Item 3 replay | open — operator's standing rule, not CLAUDE.md; the lane cannot run it; CI is model-free |
    | D-10 | AC block | open — the ticket has none |

    Facts held: item 1 targets build_prompt in run.sh; the handoff build reads the same prompt file (build/SKILL.md:42). The rule to mirror is plan-interview/SKILL.md:48 and interviewing-baseline/SKILL.md:25,77. "over-engineering" appears only at run.sh:1236 and :1297. The Fix: line sits in verdict-style at run.sh:1333; verdict-check.sh does not parse Fix:. A review-lead change triggers the bench run (docs/testing.md:675). Knowledge source: none declared.

</details>
