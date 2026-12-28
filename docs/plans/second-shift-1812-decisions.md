# Decision record — #1812 The lane review blocks on findings that are true but too small to block

Receipt: v8

## Summary

Pass 1 gets the blocker definition of the plain review, and a narrower rule for missing tests. The review session drops a finding that is true but too small. A later review does not raise it again. The next replay measures the effect.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What happens to a finding that is true but too small | It does not count, and the review can approve. Pass 1 does not report it. When one still arrives, the review session writes it on a `- dropped:` line in `## Notes`, with the reason and a quote. The session never drops what AC-4 names. A later review does not raise a dropped one again, unless its code changed or AC-4 protects it. From: F-13, F-26, F-27, F-30 | user-answered | intent |
| D-2 | When a missing test is a finding | Only when a criterion about new behavior has no test that would fail without it, also when the criterion itself asks for a test. Such a finding is a `[blocker]`, as today. A missing test is never a `[note]` for another reason. From: F-9, F-11, F-15, F-16 | user-answered | intent |
| D-3 | What makes a finding a blocker | The definition of `plain-review.md`, now also in pass 1: existing code or tests will break, the change has a bug that must be fixed before merge, or it does not meet a requirement the ticket states. A bug with a trigger but a trivial effect is too small. From: F-7, F-8 | user-answered | intent |
| D-4 | The proof that the lane finds no fewer real defects | The next replay, as PM-1. Nothing is measured before the merge. From: F-19, F-20, F-24, F-29. Departs from the ticket's requirement 3, as first written: it wanted a replay before the change ships. Here the replay comes after the merge. | user-answered | intent |
| D-5 | Tests for the changed prompt text | None. It is instruction text, and CI runs no model. PM-1 checks the effect. | user-answered | intent |
| D-6 | Which prompts change | `pass-1-review.md`, and in `review/SKILL.md` the shared blocks that judge a starting finding, name the test of a criterion, and guide a later review. `plain-review.md` stays. The proof is a count over the verdicts of the healthy PRs. run: `python3 origin.py` → 57 of 63 blockers came from pass 1, 4 from the plain review and 2 from the review session. From: F-1, F-4, F-10, F-25 | codebase-derived | fact |
| D-7 | What the review session does with a small finding today | It keeps it. No replayed review dropped a finding. run: `jq -r .text records/lane-new/*.json \| grep -c "^- dropped:"` → 0 in 218 reviews. From: F-2, F-3, F-14, F-22 | codebase-derived | fact |
| D-8 | Whether the join of the verdicts must change | No. The proof is a draft that names a pass-1 blocker on a dropped line with "too small". run: `bash plugins/dev-pipeline/tools/verdict-join.sh lane2.md plain.md --pass1 p1.md` → `verdict: approve`. Without that line the join adds the finding back. From: F-18, F-27 | codebase-derived | fact |
| D-9 | Who reads the changed text | `run.sh` copies the shared blocks into its review prompt, and its selftest checks the copy. The sweep finds a pass-1 session by the first sentence of the prompt, so that sentence stays. run: `grep -n "first sentence of pass-1" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → line 47 | codebase-derived | fact |
| D-10 | Other sentences that say that a dropped finding is a disproved one | Two. In the grammar of the verdict, the text about the `- dropped:` line also names a finding that is too small; its form stays. The other one is in the block on dependencies, which review-lead shares word for word. It stays, and the block that judges the findings states the exception. run: `grep -c "A starting finding that no read disproves stays" plugins/dev-pipeline/skills/review/SKILL.md` → 1 | codebase-derived | fact |
| D-11 | How a later review names a small finding that pass 1 or the plain review raises again | With the present `- decided:` line, its marked id, and the verdict that dropped it. Without a line the join adds it back. run: `grep -c "where it was settled" plugins/dev-pipeline/skills/review/SKILL.md` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) No new mechanism: pass 1 leaves it out, and the review session drops one that still arrives, on the present `- dropped:` line — a real defect that is judged small gets through, but stays visible in the notes; (b) it becomes a `[note]` — a note asks for another round too, so the cost stays; (c) notes stop blocking — real maintainability and over-engineering notes get through too, in every lane review. The operator (user-answered) chose (a) because small findings then cost no round.
- D-2: (a) only when no test would fail without the new behavior — a later change can break an unchecked part unseen; (b) never on its own — a criterion can then have no test at all; (c) as it is today — weak tests keep blocking correct code. The operator (user-answered) chose (a) because each criterion still needs a proof.
- D-3: (a) No new mechanism: the definition that exists today — about 27 of the 41 small blockers go, and 1 of 43 known defects no longer blocks; (b) only a wrong result that a real input gives today — about 31 go, and 5 of 43 no longer block; (c) only a serious result — about 36 go, and 10 of 43 no longer block. The operator (user-answered) chose (a) because it loses the fewest real defects. One agent applied the rules by hand, and each has close calls.
- D-4: (a) No new mechanism: the next replay — a loss is seen only then; (b) a small replay first — about 80 runs and $326, and it finds only a clear loss; (c) a full replay first — about $900 for the new side, and days of waiting. The operator (user-answered) chose (a) because prompt changes ship as built and are measured together.
- D-5: (a) no test — a later edit can drop a sentence without a red test; (b) a test of the words — shows only that they are there. The operator (user-answered) chose (a) because the repo has no tests of prose.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-2: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-3: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-4: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-5: exempt — the text of a prompt; no test can prove its effect (D-5)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The findings of pass 1 | decided (D-3) |
| S-2 | The findings and notes of a lane verdict | decided (D-1) |
| S-3 | The criterion lines of a verdict | decided (D-2) |
| S-4 | A later review of the same PR | decided (D-1) |
| S-5 | A review of a PR that the lane did not build, with review-lead | out-of-scope — it reads `plain-review.md`, which stays |
| S-6 | The form of the verdict and its scripts | out-of-scope — the present `- dropped:` line is enough (D-8) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: three blockers, closed by D-1, D-4 and D-6. The requirements became AC-1 to AC-5 and PM-1. The implementability probe ran on the finished record: six guess-points, settled in D-1, D-2, D-3, D-10 and D-11.

Split: not split. Two prompt files with one purpose.

Explore: done. Read the three prompts, the join and the stored verdicts of the last replay.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 holds the replay, on the operator's word. No AC needs the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: blocker-origin-trace opus 6 · rule-separability opus 6 · literal-executor opus 6 · replay-proof opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 1 (D-3)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | blocker-origin-trace | Pass 1 raised 57 of the 63 blockers on healthy PRs | already-had | already had — D-6 |
| F-2 | blocker-origin-trace | The review session changed no tag and dropped nothing on those PRs | new | became D-7 |
| F-3 | blocker-origin-trace | In all 218 replayed reviews it lowered no blocker and dropped nothing | new | became D-7 |
| F-4 | blocker-origin-trace | Pass 1 has its own, wider rule for a blocker (`pass-1-review.md:26`) | already-had | already had — D-6 |
| F-5 | blocker-origin-trace | The plain review raised almost only real blockers there | not material | not material — supports that `plain-review.md` stays |
| F-6 | blocker-origin-trace | Pass 1 tags the same defect differently in different runs | not material | not material — the records cannot show why |
| F-7 | rule-separability | The definition of today removes 8 of the 14 small findings and keeps both real ones | new | became D-3 |
| F-8 | rule-separability | Two stricter rules remove more, and lose 5 and 10 of 43 known defects | new | became D-3 |
| F-9 | rule-separability | Three known defects are about a test, so a ban on test findings loses them | new | became D-2 |
| F-10 | rule-separability | The two prompts give opposite rules on missing tests | already-had | already had — D-2 |
| F-11 | rule-separability | Whether the ticket asks for a test does not separate the small ones | new | became D-2 |
| F-12 | rule-separability | The size of test findings on defect PRs is not known | not material | not material — PM-1 measures it |
| F-13 | literal-executor | No instruction lets the review session leave out a small finding | already-had | already had — D-1 |
| F-14 | literal-executor | The session wrote no dropped line in the replay | new | became D-7 |
| F-15 | literal-executor | Pass 1 reports a missing test as a note when relevant, and never says when it is | new | became D-2 |
| F-16 | literal-executor | A criterion that is met but untested is a blocker under one prompt only | new | became D-2 |
| F-17 | literal-executor | In a later review a new note on an unchanged line does not gate | not material | not material — unchanged |
| F-18 | literal-executor | The scripts accept a drop with no quote | new | became D-8 |
| F-19 | replay-proof | The replay score hides most of a loss of severity | new | became D-4 |
| F-20 | replay-proof | One run for each case shows only a loss of about 12% | new | became D-4 |
| F-21 | replay-proof | The gain on healthy PRs needs far fewer runs | not material | not material — for the session that runs PM-1 |
| F-22 | replay-proof | The severity is set in pass 1 | new | became D-7 |
| F-23 | replay-proof | The judging step can be replayed alone, but the kit has no command for it | not material | not material — nothing is measured before the merge |
| F-24 | replay-proof | A replay of pass 1 alone does not show what the session then does | new | became D-4 |
| F-25 | premortem | The fix lands in the wrong prompt | already-had | already had — D-6 |
| F-26 | premortem | Small findings become notes, and the builds loop as before | already-had | already had — D-1 |
| F-27 | premortem | The join adds back a small finding that is only left out | already-had | already had — D-1 |
| F-28 | premortem | A real defect is dropped with an opinion and no evidence | new | not material — AC-3 asks for the quote, AC-4 names what never goes, and PM-1 counts the drops |
| F-29 | premortem | The replay passes although real defects moved into the notes | new | became D-4 |
| F-30 | premortem | A finding dropped in round 1 comes back in round 2 | new | became D-1 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | What happens to a finding that is true but too small | Open. Lean: it is not reported, and the review can approve. |
    | Q-2 | When a missing test is a finding | Open. Lean: only when a criterion about new behavior has no test at all. |
    | Q-3 | Which prompt changes | Open. Lean: pass 1, the source of most small blockers, and the judging step. The plain prompt stays. |
    | Q-4 | How the judging step checks a severity | Open. Lean: a blocker needs an input or state that a present caller can produce, and the wrong result. |
    | Q-5 | The replay that the ticket wants before it ships | Open. Lean: no replay before the merge, one read in the next replay, as a check after the merge. |

    Facts held:
    - In the stored reviews of the healthy PRs, most blockers come from pass 1: 43 of 49 in my count, 4 from the plain review, 2 from the review session.
    - pass-1-review.md calls each completeness or correctness problem a blocker. plain-review.md calls a change that is incorrect as it stands a blocker.
    - A note gates like a blocker, so a change of the tag alone changes no verdict.
    - The judging step drops a finding only with a quote that disproves it. The scheduler adds back a pass-1 finding that no line accounts for.
    - pass-1-review.md and the criterion block of the review both make a criterion with no test a finding.
    - The replay README says that a prompt change ships with no replay read of its own.
    - Two of the 18 different findings on healthy PRs were real blockers, so those two PRs are not healthy.

</details>
