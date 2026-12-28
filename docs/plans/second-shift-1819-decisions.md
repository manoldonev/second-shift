# Decision record — #1819 A ticket with an open-ended set of cases needs many review rounds

Receipt: v8

## Summary

For work on input that it does not control, intake asks what happens to a form that nobody named. The answer goes into the acceptance criterion in the ticket, which every review reads. Other tickets get no extra question.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the ticket builds | Intake puts the limit into the acceptance criterion. It does not list all cases, and the review does not change. From: F-5, F-18, F-24, F-28, F-30. Departs from the ticket's Requirements: the ticket wanted the record to list the cases, and here only the forms that must work are named, in the ticket. | user-answered | intent |
| D-2 | Which tickets get the question | Work that decides by the form of input that it does not control. No question when the criterion itself already gives the answer. From: F-13, F-14, F-15, F-16, F-17 | user-answered | intent |
| D-3 | Tests for the changed instruction text | None. It is instruction text, and CI runs no model. | user-answered | intent |
| D-4 | Why the limit stands in the criterion | The two blind reviews read the ticket and never the record, and a limit in another section lost against the criterion. The proof is the text of #1718 and the verdicts of its PR. run: `gh issue view 1718 --json body` → "A rare form that a rule does not name is an accepted limit and not a defect", and PR 1742 got three needs-work verdicts. From: F-4, F-21, F-23, F-27 | codebase-derived | fact |
| D-5 | Why the options must be safe | A break of existing data, of an existing caller or of a security boundary stays a blocker, whatever the ticket says. run: `grep -c "whatever the ticket or a row says" plugins/dev-pipeline/skills/review/SKILL.md` → 1. From: F-26, F-29 | codebase-derived | fact |
| D-6 | Where the text goes | The question into `interview.md`, and the edit of the criterion into the step "Amend the ticket" of `receipt.md`, which edits only for a departure today. The shared interview rules change too (D-8). No receipt section and no lint rule is added. run: `grep -c "No departure → no edit" plugins/intake-toolkit/skills/intake/receipt.md` → 1. From: F-19, F-20 | codebase-derived | fact |
| D-7 | A delegated answer, and an intake with nobody to answer | The present rule 6 of the shared interview rules holds, with no exception. A limit that departs from the ticket is asked once more, or it is `deferred` under a `pause-and-ask` region. cited (convention): plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md:38 | codebase-derived | fact |
| D-8 | The shared interview rules | They get the matching exceptions, as they have for the question on architecture. Rule 5 says that a question that the ticket already answers is settled, and it lists its exceptions. The text on departures describes the edit of the ticket. run: `grep -c "Three exceptions" plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` → 1 | codebase-derived | fact |
| D-9 | The Explore stage, which named architecture as the one question that is asked although the code answers it | `explore.md` names the new question as a second exception. Added in build: without it, Explore tells the session to answer the new question from the code. | user-delegated | intent |

Options weighed:

- D-1: (a) the limit goes into the criterion — how many rounds it saves is not measured; (b) also a full list of cases — more work, and for most past tickets no list could be complete; (c) the review names all cases at once — another form still followed in 7 of 12 PRs; (d) No new mechanism: close the ticket — the operator keeps writing the limit by hand when a run gets stuck. The operator (user-answered) chose (a) because a criterion with its limit ended the series in #1676.
- D-2: (a) input that the work does not control — in a trial on 31 past tickets it named 7 of 11 slow ones and 5 of 20 quick ones; (b) only when a wrong match does damage — leaves out tickets such as the detection of build tools; (c) every ticket — one more question on each ordinary ticket. The operator (user-answered) chose (a) because it asks few ordinary tickets.
- D-3: (a) no test — a later edit can drop a sentence without a red test; (b) a test of the words — shows only that they are there. The operator (user-answered) chose (a) because the repo has no tests of prose.
- D-9: (a) name the second exception in `explore.md` — one more instruction file changes; (b) leave `explore.md` as it is — it contradicts rule 1 of the shared interview rules. The build (user-delegated) chose (a) because two instructions that disagree can drop the question.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — instruction text for a session; no test can prove its effect (D-3)
AC-2: exempt — instruction text for a session; no test can prove its effect (D-3)
AC-3: exempt — instruction text for a session; no test can prove its effect (D-3)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The question that the operator gets at intake | decided (D-2) |
| S-2 | The acceptance criterion in the ticket body | decided (D-1) |
| S-3 | An unattended intake | decided (D-7) |
| S-4 | The record and its lint | out-of-scope — no section and no rule is added |
| S-5 | The review prompts | out-of-scope — the operator chose the change at intake (D-1) |
| S-6 | An interview in plan mode | out-of-scope — the ticket is about intake |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: three blockers, closed by D-1, D-2 and AC-2. The requirements became AC-1 to AC-3. The implementability probe ran on the finished record: six guess-points, settled in AC-1 to AC-3, D-7 and D-8.

Split: not split. Three instruction files with one purpose.

Explore: done. Read the intake stages, the review prompts and the verdicts of 39 PRs that took three or more reviews.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: severity-counterfactual opus 6 · round-archaeology opus 6 · recognizer-trial opus 6 · case-list-reader-trace opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 1 (D-2)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | severity-counterfactual | By its text #1812 removes 2 of 64 blockers on six slow PRs | already-had | already had — D-1 |
| F-2 | severity-counterfactual | One of 29 needs-work rounds would then have ended the run | not material | not material — it confirms the small overlap with #1812 |
| F-3 | severity-counterfactual | The PR of #1812 has the same effect as its ticket text | not material | not material — it confirms the small overlap with #1812 |
| F-4 | severity-counterfactual | Two tickets had a rule for unlisted forms from the start and still got 20 blockers | already-had | already had — D-4 |
| F-5 | severity-counterfactual | A closed criterion ended the series, and one more listed case did not | new | became D-1 |
| F-6 | severity-counterfactual | These PRs are not the sample of the sweep | not material | not material — the count over 39 PRs stands on its own |
| F-7 | round-archaeology | 29 of 35 late blockers were in the first reviewed head | already-had | already had — D-1 |
| F-8 | round-archaeology | In two PRs the lines behind the late blockers never changed | not material | not material — the review does not change here |
| F-9 | round-archaeology | In one PR five late blockers came from rules that were added on the way | not material | not material — another cause |
| F-10 | round-archaeology | In one PR three states of one function came one per round | not material | not material — the review does not change here |
| F-11 | round-archaeology | For 19 of 35 late blockers another case of the same rule was reported before | not material | not material — the review does not change here |
| F-12 | round-archaeology | No review rule asks for the other cases of a reported defect | not material | not material — the operator did not choose that way |
| F-13 | recognizer-trial | A rule on the subject finds 7 of 10 slow tickets with one false alarm | new | became D-2 |
| F-14 | recognizer-trial | On 12 older tickets the same rule gives four false alarms and no hit | new | became D-2 |
| F-15 | recognizer-trial | The slow tickets that the rule missed were slow for other causes | new | became D-2 |
| F-16 | recognizer-trial | Four of five false alarms already answer the question in their text | new | became D-2 |
| F-17 | recognizer-trial | Two slow tickets had a general default in another place and were still slow | new | became D-2 |
| F-18 | recognizer-trial | Two tickets listed their cases before the build and were still slow | new | became D-1 |
| F-19 | case-list-reader-trace | No intake step asks for the forms of an input | already-had | already had — D-6 |
| F-20 | case-list-reader-trace | The build may settle an unlisted case with a row of its own | new | became D-6 |
| F-21 | case-list-reader-trace | The first review pass sees a case list only in the ticket | already-had | already had — D-4 |
| F-22 | case-list-reader-trace | In #1676 the first rule had a fallback and no accepted limit | not material | not material — F-24 holds the outcome |
| F-23 | case-list-reader-trace | In #1677 the reviews compared each case with the wording of the limits | new | became D-4 |
| F-24 | case-list-reader-trace | In one PR the rule with a limit in the criterion got no more blockers, and the rule without one did | new | became D-1 |
| F-25 | premortem | A list and a default in delegated rows did not help in #1670 | already-had | already had — D-4 |
| F-26 | premortem | The review ignores a limit in a delegated row by design | new | became D-5 |
| F-27 | premortem | The limit stands only in the record and the criterion stays broad | already-had | already had — D-4 |
| F-28 | premortem | A closing rule that is itself open still gets a blocker | new | became D-1 |
| F-29 | premortem | #1812 keeps the main blocker types | new | became D-5 |
| F-30 | premortem | A longer case list costs more when the mechanism should have been cut | new | became D-1 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | Whether to build this at all, and as what | Open. Lean: one rule in the interview on how a criterion over an open set is written. Not a full list of cases. |
    | Q-2 | Where the limit stands | Open. Lean: in the acceptance criterion itself, on the operator's yes. |
    | Q-3 | What the limit says | Open. Lean: what happens to a form that is not listed, a safe outcome, for a miss and for a false hit. |
    | Q-4 | Which tickets the rule is for | Open. Lean: work that decides by the form of an input that it does not control, and where a wrong match changes or loses something. |
    | Q-5 | Whether the review names all cases of one kind in one finding | Open. Lean: no, it did not end the series in most PRs. |

    Facts held:
    - 39 PRs with three or more reviews had 202 distinct findings. 117 were cases that nobody had listed, 68 of them in round 2 or later. One agent sorted them, 51 are close calls.
    - For 67 of those 68 the faulty code was there in an earlier round.
    - #1812 removes about 6 of the 117.
    - In most of the PRs with many such findings the set is open, so intake cannot list it.
    - #1677 and #1718 said from the start that a rare form is an accepted limit and not a defect. They still had 4 and 3 needs-work rounds. Their criteria promised every form.
    - In #1711 the operator wrote during the run that a further form is a note. One more needs-work round followed, then it was approved.
    - Pass 1 and the blind review read the ticket and never the record.
    - A break of existing data, a caller or a security boundary stays a blocker, whatever the ticket says.
    - Several cases in one finding: another form followed in 7 of 12 PRs.
    - No intake step asks for the forms of an input today.

</details>
