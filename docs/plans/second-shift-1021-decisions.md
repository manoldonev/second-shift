# Decision record — #1021 intake-toolkit: recommendations follow the repo's own precedent

Receipt: v6

## Summary

Intake must look for the repo's nearest existing example before it recommends a write path, error semantics, a data shape or where code lives. The recommendation follows the example, or one sentence says why it differs. The change is one short paragraph in loop rule 3 of `interviewing-baseline/SKILL.md`. Today's rules already ask for grounded recommendations, but none asks for this search or this reason.

Open regions: none.

Provenance legend: `user-answered` = the operator decided. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the rule sits | One paragraph inside loop rule 3 of `interviewing-baseline/SKILL.md`, beside "The option that adds no mechanism". At most 110 words. No other skill file changes. The fan-out lenses do not change. run: `git grep -lF "Recommend only what" origin/main -- plugins` → only `interviewing-baseline/SKILL.md` | user-delegated | intent |
| D-2 | Which choices need an example | Four kinds, as a closed list: a write path, error semantics, a data shape, and where code lives. | user-delegated | intent |
| D-3 | What the question and the row carry | Both name the nearest existing example of the same kind of change, at `path:line` with `run:` evidence. With none, both say "no example" with the search command and its output. The recommendation follows the example. When it differs, both say why in one sentence. Departs from AC-1: it asked for the citation in the Resolution only; the row adds the question, because the operator decides there. | user-delegated | intent |
| D-4 | Order against the neighbor rules | A stated repo convention or an ADR ranks above an example. "Size the mechanism to the need" still decides whether a new unit of mechanism is added. The paragraph says both in at most two sentences. | user-delegated | intent |
| D-5 | Which decisions need no example | A decision about what the user gets. The new text does not use the word "intent" for it. Departs from AC-3: it said "Intent rows are NOT required to cite an analog"; the row names the subject, because Kind `intent` covers each choice that a human settled. | user-delegated | intent |
| D-6 | Does an example settle the question | No. It grounds the recommendation, and the decision is still asked. The paragraph says so in one sentence, because loop rule 1 could be read the other way. The two-example rule for the placement of a new file stays as it is. | user-delegated | intent |
| D-7 | A new eval case or grader | None in this ticket. The build runs no eval and no replay. | user-delegated | intent |
| D-8 | Test intent for AC-1, AC-2, AC-3 and AC-5 | All four are exempt, because they are instruction text only. The operator delegated wording-only exemptions for this batch of tickets. | user-delegated | intent |
| D-9 | When the change is measured (AC-4) | After the merge, together with the later intake replay that #1610 names. The build and the merge wait for no replay and no run of `decision-questions-eval`. The operator was asked: "may I move the scored comparison from before the merge to your later intake replay?" and answered yes (2026-12-24). Departs from AC-4: it asked for the replay before the merge; it becomes the post-merge check PM-1. | user-answered | intent |
| D-10 | Do today's rules cover the ticket | Only in part. No intake skill or agent names a precedent or an analog. run: `git grep -niE "precedent\|analog" origin/main -- 'plugins/intake-toolkit/skills/*.md' 'plugins/intake-toolkit/agents'` → no output | codebase-derived | fact |
| D-11 | Tests that pin the edited rule | None. run: `git grep -lE "Two to four viable\|Recommend only what" origin/main -- '*.sh' '*.mjs' '*.yaml'` → no output | codebase-derived | fact |

Options weighed:

- D-1: (a) one paragraph in loop rule 3 — each interview reads it, and one file changes; (b) a paragraph in `plan-interview/SKILL.md` — `/intake` follows only the parts that `interview.md` names, so two files change. No new mechanism: in the question text — today's grounding sentence stays alone, which loses the search and the reason. The agent (user-delegated) chose (a) because it is the smallest edit that reaches intake.
- D-2: (a) the ticket's four kinds as a closed list — a reader can check it, and other choices are not covered; (b) each choice of how the work is built — wider, and every interview gets longer. The agent (user-delegated) chose (a) because the ticket names these four.
- D-3: (a) the question and the row — the operator sees the example while deciding; (b) the row only — the ticket's text, but the row is written after the answer. The agent (user-delegated) chose (a) because the harm is an accepted recommendation.
- D-4: (a) state the order — two more sentences; (b) say nothing — a large example could justify a new layer or repeat code that breaks a convention. The agent (user-delegated) chose (a) because the rules can disagree on the ticket's own case.
- D-5: (a) name the subject, what the user gets — clear beside the Kind column; (b) keep "intent rows" — it exempts the rows that the rule is for. The agent (user-delegated) chose (a) because AC-3 would otherwise cancel AC-1.
- D-6: (a) an example only grounds the recommendation — the count of questions stays the same; (b) one example settles the row — fewer questions, and a poor example is copied unseen. The agent (user-delegated) chose (a) because the ticket keeps the count of questions out of scope.
- D-7: (a) no eval change — the text ships without its own eval case; (b) a new grader — more fixture work and scored runs that the operator pays for. The agent (user-delegated) chose (a) because no session starts a scored run.
- D-8: (a) exempt — no test proves the text; (b) a grep for the new sentence — the repo's test rules forbid it. The agent (user-delegated) chose (a) because CI runs no model.
- D-9: (a) after the merge, with the later intake replay — costs nothing now, and until then nobody knows whether the rule turns right recommendations wrong; (b) after the merge, in a replay of its own — two earlier checks of that form have no result; (c) before the merge — the PR waits for a run by the operator; (d) no measurement — the criterion is dropped. The operator chose (a). No reason was given.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-5

AC-1: exempt — instruction text in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule (D-8)
AC-2: exempt — instruction text in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule (D-8)
AC-3: exempt — instruction text in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule (D-8)
AC-5: exempt — instruction text in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule (D-8)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Decision question that recommends how the work is built | decided (D-3) |
| S-2 | The same question when no example exists | decided (D-3) |
| S-3 | Ledger row of such a decision | decided (D-3) |
| S-4 | Questions in plan mode and in `grill-me` | decided (D-1) |
| S-5 | Question about what the user gets | decided (D-5) |
| S-6 | `ledger-lint.sh` output | out-of-scope — the ticket defers a lint for the citation. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, from October. spec-reviewer: needs revision, 2 blockers. D-5 closes the first. D-9 settles the second. The body was amended for today's rules, D-1 to D-6, and a new AC-5. implementability-probe: one round, 2 guess-points. D-9 settles the first. The second became the sentence that D-6 requires.

Split: not split. The work is one paragraph in one file.

Explore: done. Read the interview rules, the receipt rules, the records of #1397 and #1429, the evals and #1610.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: AC-4 became PM-1 on the operator's answer (D-9)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
