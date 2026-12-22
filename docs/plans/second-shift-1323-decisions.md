# Decision record — #1323 Both faithful plan reviewers block on a Decision Ledger the skills' plans never contain

Receipt: v6

## Summary

`figma-faithful` and `design-faithful` tell the session to write a `## Decision Ledger` in the translation plan. Today neither does, and both plan reviewers block a plan without one. The rule is one identical block in both skills. The reviewers do not change. The change is prompt text only.

Open regions: none.

Provenance legend: `user-answered` = the operator answered a question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the mismatch is fixed | In the skills. Both add a `## Decision Ledger` to the translation plan. The requirement stays in the reviewers. | user-delegated | intent |
| D-2 | Do the reviewers' lockstep blocks change | No. Neither reviewer file is edited. | user-delegated | intent |
| D-3 | The empty form the reviewers accept | The exact line `No decisions to record. The code settles every choice.` It always satisfies the reviewers' section check. run: `grep -lF 'No decisions to record. The code settles every choice.' plugins/design-toolkit/agents/*.md` → both plan reviewers | codebase-derived | fact |
| D-4 | The shape of the section | Four columns: `ID`, `Decision`, `Resolution`, `Provenance`. A row carried from a record drops the record's `Kind` cell. cited (convention): plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md:114 | codebase-derived | fact |
| D-5 | What a lane build writes | It carries each record row that the plan relies on. It keeps the row's id and provenance, writes a short Resolution, and names the record's path. A `ticket-sourced` row keeps its URL. It carries a `codebase-derived` row only when that row answers an Open Question of the spec. Departs from AC-2: "each row the plan relies on, except a `codebase-derived` row". Changed in build: the plan reviewers block a plan that uses an Open Question with no ledger row, also when the record's row for it is `codebase-derived`. | user-delegated | intent |
| D-6 | A new decision in a lane build | It goes into the committed record first, as the build prompt already says. Then the plan carries that row. The plan is never the only place that holds it. | user-delegated | intent |
| D-7 | How a spec's rows are carried | An ambiguity that the user resolved is a `user-answered` row with the answer. An Open Question that the plan relies on always has a row. When the code settles it, it is a `codebase-derived` row that names the answer and the file that proves it. Otherwise it is an unsettled choice, so D-6 or D-10 applies first. While it stays open, it is a `deferred` row that names the owner and when it must be resolved. Departs from AC-2: "each Open Question the plan relies on is first handled as AC-3 says and is a `deferred` row while it stays open". Changed in build: the plan reviewers block a plan that uses an Open Question with no ledger row, and the earlier text gave no row to one that the code settles. | user-delegated | intent |
| D-8 | A spec and a record together | The plan uses both sources. When both cover one decision, the record's row wins. | user-delegated | intent |
| D-9 | The user's choices in the session, and a run with no spec and no record | In every run, each choice that the user settles in the session is a `user-answered` or `user-delegated` row. When no source gives a row, the section holds the empty form of D-3. | user-delegated | intent |
| D-10 | A choice that no source and no code settles, with no record | The session asks the user. When nobody answers, it writes a `deferred` row. It never writes the empty form over such a choice. | user-delegated | intent |
| D-11 | Choices that the code settles | They get no row, except a choice that answers an Open Question of the spec: D-5 and D-7 give it a row. For the rest, the plan's own tables already give the reason for a component, the analog and the placement. Departs from AC-3: "A choice the code settles gets no row." Changed in build: the plan reviewers block a plan that uses an Open Question with no ledger row, also when the code settles it. | user-delegated | intent |
| D-12 | Ids of rows that come from no record | `D-1` onward. Beside carried record rows, they continue after the highest `D-n` in the record. | user-delegated | intent |
| D-13 | Where the rule lives | One `LOCKSTEP` block with a new anchor, identical in both skills, in the plan step before the reviewer dispatch. The build picks the anchor name. The checker finds the anchor itself, so there is no register to edit. | user-delegated | intent |
| D-14 | The lockstep sentence in `design-faithful` | It says that only the two tables are held in lockstep. The new block makes that false, so the build corrects it. The "do not copy the token table across" rule stays. | user-delegated | intent |
| D-15 | The text for a `block` verdict | Both skills say to fix what each Blocker names and to emit the plan again. "Fix the table" cannot clear a missing section. | user-delegated | intent |
| D-16 | `figma-iterate` | Its Delta B gets one sentence: the plan carries no `## Decision Ledger`. No plan reviewer reads that plan, and its discrepancy table holds the choices. Without the sentence it would inherit the rule. | user-delegated | intent |
| D-17 | Test for AC-1 to AC-6 | All are exempt. Each one is prompt text, and only a banned grep for prose could test it. The review scores them from the diff. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |
| D-18 | What still guards the block | The normal sweep fails when the two copies differ or one is missing. It cannot fail without the change, so no AC is tagged on it. run: `grep -c 'the live tree is green' scripts/check-lockstep-pairs-selftest.sh` → 1, its case (a) | codebase-derived | fact |

Options weighed:

- D-1: (a) both skills write the ledger — each plan gets one more short section, and the spec's rows survive; (b) drop the requirement from the shared reviewer block — less text, but the spec's parked questions can become silent assumptions. No new mechanism: (a) reuses the section and the empty form that the reviewers accept today. The operator delegated the ticket's recommendation, and the agent chose (a) because today's code still supports it.
- D-2: (a) leave the blocks — the accepted forms already fit all three cases; (b) add a lane exception that accepts a link to the record — less copying, but both reviewers change and a pasted plan cannot be checked alone. The agent chose (a) because no reviewer edit is needed.
- D-5: (a) carry the rows the plan relies on — a few repeated cells; (b) the empty form with a link to the record — shorter, but the line is false when the record holds decisions, and the reviewer's second ledger Blocker still fires on a consumed resolution; (c) copy the whole record — complete, but long and mostly unrelated to the screen; (d) as (a), and drop every `codebase-derived` row — shorter, but an Open Question that such a row answers has no row, and the reviewer blocks the plan. The build chose (a), with the `codebase-derived` rows that answer an Open Question, because it clears both ledger Blockers with the fewest rows.
- D-6: (a) the record first, then the plan — one place holds the decision; (b) a `deferred` row in the plan only — it contradicts the build prompt, and the review reads the record. The agent chose (a) because the build prompt already requires it.
- D-7: (a) carry both kinds, and try to settle an Open Question first — one path for every unsettled choice, at the cost of a question to the user in an interactive run; (b) carry both kinds, and copy each Open Question as `deferred` at once — no question asked, but on a lane build the parked item would stand only in the plan, against D-6; (c) carry only the open ones — shorter, but the reviewer also blocks on a consumed resolution with no row; (d) as (a), with no row for an Open Question that the code settles — shorter, but the reviewer blocks that plan. The build chose (a), with a `codebase-derived` row when the code settles the question, because the plan cannot rely on an answer that nobody gave, and the reviewer needs a row for each question that the plan uses.
- D-8: (a) both sources, the record wins — it matches the precedence of `interviewing-baseline`; (b) the record only — simpler, but a spec question that the record missed is lost. The agent chose (a) because nothing is dropped.
- D-9: (a) rows for the user's choices, else the empty form — honest in both cases; (b) always the empty form — shorter, but it hides what the user decided. The agent chose (a) because (b) makes a false statement.
- D-10: (a) ask, else defer — each choice has a named source; (b) let the agent decide and note it — faster, but the enum has no value for an agent's own choice outside a delegation. The agent chose (a) because a silent assumption is what the ledger prevents.
- D-11: (a) no row — the ledger stays short; (b) a `codebase-derived` row for each — a dozen rows that repeat the tables; (c) a row only for a choice that answers an Open Question of the spec — a few rows, and each one is a row that the reviewer asks for. The build chose (c) because (a) leaves a plan that the reviewer blocks, and the tables already carry the reasons for the rest.
- D-12: (a) continue after the record's highest id — no two rows share an id; (b) restart at `D-1` — an id then means two things. The agent chose (a) because ids are stable.
- D-13: (a) one lockstep block — the checker keeps the copies equal; (b) separate text in each skill — free wording, but the copies can drift. No new mechanism: (a) uses the existing marker checker. The agent chose (a) because the rule is the same in both skills.
- D-14: (a) correct the sentence — one line; (b) leave it — the file contradicts itself. The agent chose (a) because this change causes the contradiction.
- D-15: (a) change the verdict text — one phrase in each skill; (b) leave it — the instruction still names only the table. The agent chose (a) because the ticket names this phrase as part of the defect.
- D-16: (a) one sentence that opts out — a third file changes; (b) say nothing — the skill inherits every rule of `figma-faithful` that it does not list as a delta, so its plan would repeat the discrepancy table. The agent chose (a) because nothing reads a ledger there.
- D-17: (a) exempt all six — no test, and the review reads the diff; (b) `holds` on the lockstep suite — it suggests a proof of the new text that the suite does not give; (c) a grep for the new heading — the repo forbids it. The operator approved (a), which the agent proposed because it claims no proof that does not exist.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — skill prose; only a banned grep for prose fits, so the review reads the diff (D-17)
AC-2: exempt — skill prose; the review reads the diff (D-17)
AC-3: exempt — skill prose; the review reads the diff (D-17)
AC-4: exempt — skill prose; the review reads the diff (D-17)
AC-5: exempt — skill prose; the review reads the diff (D-17)
AC-6: exempt — skill prose; the lockstep suite in the normal sweep compares the copies, and the review reads the rest (D-17, D-18)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The plan's ledger on a lane build | decided (D-5) |
| S-2 | The plan's ledger with a spec | decided (D-7) |
| S-3 | The plan's ledger with no spec and no record | decided (D-9) |
| S-4 | The instruction after a `block` verdict | decided (D-15) |
| S-5 | The `figma-iterate` plan at its checkpoint | decided (D-16) |
| S-6 | The plan reviewers' output | out-of-scope — the reviewers do not change. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with no AC block. The agent added the decision, the scope and six ACs under the operator's delegation. spec-reviewer: no blockers, three warnings on AC-2, all folded in. The implementability probe found one fork, between D-7 and D-6 or D-10, which D-7 now closes.

Split: not triggered. One rule in two skills and one sentence in a third.

Explore: done. Read the three skills, both plan reviewers, the spec skills, the baseline, the build prompt and the lockstep checker. Ran the design plan reviewer on three fixture plans, one run each. With no ledger it raised the ledger Blocker. The empty form and the carried record rows raised none.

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
