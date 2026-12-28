# Decision record — #1813 Reviews miss changes with the wrong structure

Receipt: v8

## Summary

Pass 1 also asks whether a new structure is a second copy, in the wrong place or heavier than needed. Each finding needs proof, gates, and asks the build to change the structure. When the ticket or the operator asked for the structure, one line names the simpler way and nothing is blocked. The next replay measures the effect.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which wrong structures the review reports | Three kinds: a second copy, a wrong place, and a heavier way than needed. Each finding cites the existing thing or the shared place, or shows that the simpler way loses nothing. From: F-6, F-7, F-15, F-30 | user-answered | intent |
| D-2 | A structure that the ticket or the operator asked for | No finding. The present `- decided:` line also names the simpler way and what it would lose. It does not block. From: F-2, F-26 | user-answered | intent |
| D-3 | What such a finding does when nobody asked for the structure | It gates, as each `[note]` does, and the build changes the structure. The review may ask to remove, move or merge a unit, or to use the existing one. From: F-11, F-27 | user-answered | intent |
| D-4 | Where the check goes | Into pass 1. The review session judges the finding. No new session and no new seat. From: F-13, F-14, F-17 | user-answered | intent |
| D-5 | Tests for the changed prompt text | None. It is instruction text, and CI runs no model. PM-1 checks the effect. | user-answered | intent |
| D-6 | Which text changes | `pass-1-review.md`, and in `review/SKILL.md` the shared blocks that judge a starting finding and that give the form of the verdict. The list of units of mechanism names a refactor, and review-lead holds that list word for word. So the list stays, and the block that judges the findings states the exception of AC-3. run: `grep -c "A unit of mechanism is a refactor" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1. From: F-8, F-10, F-11 | codebase-derived | fact |
| D-7 | The present rule that the notes hold no over-engineering remark | It gets an exception for the `- decided:` line of AC-2. Today the rule forbids such a remark there. run: `grep -c "carry no over-engineering observation" plugins/dev-pipeline/skills/review/SKILL.md` → 1. From: F-8 | codebase-derived | fact |
| D-8 | What the lane finds today | A layer with one user in 5 of 6 graded runs, a copy or a wrong place in 1 of 7, and a heavier way in none. One grading. The proof is a count over the stored grades. The records of the replay are private, so the command names no path. run: `python3 count.py` → 5 of 6, 1 of 7 and 0. From: F-1, F-6, F-17 | codebase-derived | fact |
| D-9 | When the effect is measured | In the next replay, PM-1, together with the other prompt changes. Nothing is run before the merge. From: F-23, F-24 | user-answered | intent |
| D-10 | What the replay counts today | On a healthy PR only blockers, so PM-1 counts the structure findings there from the grades by hand. Nobody checked that the structure of those PRs is right, so PM-1 asks how many of these findings are wrong. run: `grep -c "advisory += 1" plugins/review-toolkit/evals/review-replay-eval/replay.py` → 1, a count that no loss test reads. From: F-19, F-20, F-22, F-24, F-25, F-28, F-29 | codebase-derived | fact |

Options weighed:

- D-1: (a) three kinds, with proof — the third kind is partly a judgment and can bring false alarms; (b) only a copy and a wrong place — the heavier way stays unreported; (c) any better structure — opinions then cost build rounds. The operator (user-answered) chose (a) because it covers the known misses and still asks for proof.
- D-2: (a) one line that does not block — a line is easy to miss; (b) nothing more, as today — a heavy structure stays invisible; (c) a finding that blocks — the run argues with the decision and spends a round on it. The operator (user-answered) chose (a) because the decision stands and is not silent.
- D-3: (a) it blocks and the build changes it — a round for each finding, also for a false alarm; (b) it blocks but the operator chooses — costs a round and often changes nothing; (c) it does not block until measured — no structure gets fixed until then. The operator (user-answered) chose (a) because the finding then changes the code.
- D-4: (a) No new mechanism: the first review pass — more questions in one pass can take attention from bugs; (b) a review session of its own — one more session in every run, with a prompt that was never scored; (c) intake — 8 of the 13 misses were in no ticket and no record. The operator (user-answered) chose (a) because it adds no session and no cost.
- D-5: (a) no test — a later edit can drop a sentence without a red test; (b) a test of the words — shows only that they are there. The operator (user-answered) chose (a) because the repo has no tests of prose.
- D-9: (a) in the next replay — until then false alarms cost build rounds in real runs; (b) a small run before the merge — about $100, shows only a large effect, and the ticket waits for it. The operator (user-answered) chose (a) because prompt changes are measured together.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-2: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-3: exempt — the text of a prompt; no test can prove its effect (D-5)
AC-4: exempt — the text of a prompt; no test can prove its effect (D-5)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The findings of pass 1 | decided (D-1) |
| S-2 | The findings and `Fix:` lines of a lane verdict | decided (D-3) |
| S-3 | The `- decided:` lines of a lane verdict | decided (D-2) |
| S-4 | A review of a PR that the lane did not build, with review-lead | out-of-scope — its text stays |
| S-5 | The intake rules on size | out-of-scope — they are newer than the measured cases |
| S-6 | The counts of the replay kit | out-of-scope — PM-1 counts by hand |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: three blockers, closed by D-1 to D-4 and PM-1. The requirements became AC-1 to AC-4 and PM-1. The implementability probe ran on the finished record: seven guess-points, settled in the text of AC-1, AC-2 and AC-4 or by the present rules.

Split: not split. Two prompt files with one purpose.

Explore: done. Read the review prompts, the intake rules on size, and the stored verdicts and grades of the architecture cases.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 holds the replay. No AC needs the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: miss-autopsy opus 6 · finding-lifecycle-trace opus 6 · earliest-moment-map opus 6 · measurement-feasibility opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 1 (D-9)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | miss-autopsy | No review found a structure that the ticket or the record had asked for | new | became D-8 |
| F-2 | miss-autopsy | The reviews mention such a structure and never say that it is too heavy | new | became D-2 |
| F-3 | miss-autopsy | The lane turned a structural note into a decided line, but not for a known defect | already-had | already had — D-2 |
| F-4 | miss-autopsy | Eight lane runs and three plain runs have no grade | not material | not material — the counts already leave them out |
| F-5 | miss-autopsy | One miss is close to a hit in the same case | not material | not material — there is one grading, and D-8 says so |
| F-6 | miss-autopsy | The reviews find units with no or one caller, and no copy or wrong place | new | became D-1, D-8 |
| F-7 | finding-lifecycle-trace | A present caller counts as a need, so a wrong place gives no finding | new | became D-1 |
| F-8 | finding-lifecycle-trace | The prompts disagree on a structure that the ticket asked for | already-had | already had — D-2 |
| F-9 | finding-lifecycle-trace | The lane removed such a finding in the replay | already-had | already had — D-2 |
| F-10 | finding-lifecycle-trace | For a structure from the record, the provenance of the row decides | already-had | already had — D-2 |
| F-11 | finding-lifecycle-trace | The rules for the fix work against naming the better structure | already-had | already had — D-3 |
| F-12 | finding-lifecycle-trace | A new note on an unchanged line of a later round does not gate | not material | not material — the rule for later rounds stays |
| F-13 | earliest-moment-map | Four moments at intake judge the shape before code exists | new | became D-4 |
| F-14 | earliest-moment-map | No step between intake and review judges the plan of the build | new | became D-4 |
| F-15 | earliest-moment-map | After the code exists, each reader asks only whether something needs the unit | new | became D-1 |
| F-16 | earliest-moment-map | The shipped prompts disagree on a prescribed structure | already-had | already had — D-2 |
| F-17 | earliest-moment-map | Per case: three found by a review, five in front of intake | new | became D-4, D-8 |
| F-18 | earliest-moment-map | The rules of intake on size are newer than most cases | already-had | already had — D-4 |
| F-19 | measurement-feasibility | The kit does not see a false structural note on a healthy PR | already-had | already had — D-10 |
| F-20 | measurement-feasibility | Nobody checked that the structure of the healthy PRs is right | new | became D-10 |
| F-21 | measurement-feasibility | Each place for the check has an arm in the kit, with a gap | not material | not material — the lane arm runs a changed prompt as it is |
| F-22 | measurement-feasibility | The kit reports a gain only for tagged cases | new | became D-10 |
| F-23 | measurement-feasibility | The size of a gain that 3 runs a side can show | new | became D-9 |
| F-24 | measurement-feasibility | The defect score needs the main cases, not the architecture cases | new | became D-10 |
| F-25 | premortem | The false alarms are real and the measurement does not show them | already-had | already had — D-10 |
| F-26 | premortem | The review waves the prescribed structure through | already-had | already had — D-2 |
| F-27 | premortem | The review names the structure and nothing changes | already-had | already had — D-3 |
| F-28 | premortem | The score rises because the prompt was written from the cases | new | became D-10 |
| F-29 | premortem | The lane gets worse on defects and the read says no loss | already-had | already had — D-10 |
| F-30 | premortem | A stronger question on needless units still misses a wrong place | new | became D-1 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | What the review says about a structure that the ticket or an operator's answer prescribed | Open. Lean: one line in the notes that names the simpler shape and does not gate. |
    | Q-2 | Where the check lives | Open. Lean: pass 1 of the lane, no new step and no new seat. |
    | Q-3 | The bar for a structural finding | Open. Lean: the repo already has something that does the job, the unit sits in the wrong home, or a simpler shape loses nothing that a present caller or the ticket needs. |
    | Q-4 | Whether such a finding gates | Open. Lean: yes, as every note does today, with the bar of Q-3. |
    | Q-5 | Whether the build must change the structure, or the requester chooses | Open. |
    | Q-6 | Whether intake changes too | Open. Lean: no, its sizing rule is newer than the measured cases. |
    | Q-7 | The measurement | Open. Lean: the next replay, as a post-merge check. |

    Facts held:
    - The lane missed 13 of 16 known structures. 5 of them were prescribed by the ticket or the record, 8 were not.
    - pass-1-review.md asks for over-engineering only as a unit that nothing needs. A mechanism that the ticket prescribes is not a finding and gets a decided line.
    - The review session drops a finding on a mechanism that the ticket, a frame or an operator's answer prescribes.
    - plain-review.md and review-lead do not exempt a structure that the ticket prescribes.
    - A finding may not prescribe a refactor. It ends with a choice for the requester.
    - The kit counts blockers on healthy PRs. A rise of notes there does not show as a loss.
    - #1812 edits the same two prompts and is being built.

</details>
