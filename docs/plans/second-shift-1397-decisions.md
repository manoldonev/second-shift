# Decision record — #1397 Intake asks how a new mechanism behaves without showing the option that adds none

Receipt: v5

## Summary

Intake must show the cheap path whenever a decision would add a new unit of mechanism. The change edits `plan-interview/SKILL.md`, `intake/interview.md` and `interviewing-baseline/SKILL.md`, and adds one grader to the decision-questions eval. New units enter the register, every such question shows a labeled "No new mechanism" option, placement of new files needs two examples or a convention, and guards name the failure they prevent.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Position and label of the cheap option | Every decision question whose options add a unit of mechanism shows an option labeled "No new mechanism". It names the existing thing at `path:line` with `run:` evidence and what the outcome loses. Its position is not fixed. Rule 4's recommended-first order is unchanged. Departs from the ticket's Proposal 2: it said "option (a) is 'no new mechanism'", a fixed first slot; the row fixes the label instead. | user-answered | intent |
| D-2 | Where the nothing-found disclosure goes | In the question's reason text, with the search that was run. It takes no option slot. Departs from the ticket's Proposal 2: it said "option (a) says so and gives the search it ran". | user-answered | intent |
| D-3 | Every mechanism question or a size threshold | Every question whose options add a unit. No size threshold. The PM-1 interview-length count can justify a threshold later. | user-answered | intent |
| D-4 | Do the fan-out lenses hunt the existing mechanism | No. Only the main intake session hunts it. `review-toolkit` and `intake-fanout.mjs` are not changed. | user-answered | intent |
| D-5 | The four-option cap and the cheap option | The "No new mechanism" option counts toward the four and ranks above options the interviewer invented. When four ticket-named options fill the list, it goes in the question text with what it loses. run: `sed -n 21p plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` → "Two to four viable options". From: F-20, F-23, F-25 | user-answered | intent |
| D-6 | Do new units pass the materiality bar | Yes. Step 2's materiality bar in `plan-interview/SKILL.md` admits a new unit of mechanism, so it becomes a decision question. run: `grep -n "^Everything below" plugins/intake-toolkit/skills/plan-interview/SKILL.md` → 43: decided silently. From: F-3, F-26. Departs from the ticket's Proposal: it widened only the sizing rule; this row adds item 5. | user-answered | intent |
| D-7 | Which files carry the change | `plan-interview/SKILL.md` gets D-6, the wider sizing rule, D-8 and D-9. `intake/interview.md`'s list names the sizing rule. `interviewing-baseline/SKILL.md` rule 3 gets D-1, D-2 and D-5. Its Options weighed rule labels the cheap option and what it loses. The `- D-n:` prefix and lettered options stay. No lockstep mirror changes. Departs from the ticket's Proposal 1: it named only `plan-interview/SKILL.md`. | user-answered | intent |
| D-8 | When a placement row is a fact | Only a row placing a new file, module or namespace is covered. It is `codebase-derived` when `run:` shows two existing examples of the same kind, or a stated repo convention covers it. Otherwise it is asked. run: ``grep -HnE "^\| *D-[0-9]+ *\|" docs/plans/*-decisions.md \| grep -iE "beside\|next to\|new (file\|module)\|goes in\|namespace" \| grep -cE "codebase-derived"`` → 20 keyword hits, none citing two examples. From: F-4, F-22. Departs from the ticket's Proposal 3: it covered any "module, scope, namespace" placement and two examples only. | user-answered | intent |
| D-9 | Does a guard name its purpose | Yes. A question whose option adds a timeout, retry, lock or cache states the failure the guard prevents and how the guard stops it. Departs from the ticket's Proposal: it had no such item; this row adds item 6. | user-answered | intent |
| D-10 | Acceptance criteria and the trial | The ticket body gains AC-1 to AC-10, one per decided behavior. The trial and the harm check are PM-1 and PM-2 under `## Post-merge checks`. The operator owns and scores them. | user-answered | intent |
| D-11 | The decision-questions eval | The build adds one grader to `decision-questions-eval/case.yaml`. It passes when the central mechanism question shows a labeled "No new mechanism" option, its nothing-found disclosure, or, when four protected options fill the cap, a "No new mechanism" line in the question text naming the existing thing and what it loses. The operator runs the eval before merge and records the row in `BASELINE.md`. run: `grep -n "name:" plugins/intake-toolkit/evals/decision-questions-eval/case.yaml` → five graders, none for the cheap option. From: F-10. Departs from AC-10: "gains a grader that passes when the central mechanism question shows a labeled "No new mechanism" option or its nothing-found disclosure". Changed in build: the eval ticket has three named candidates plus the protected replace-the-primitive option, so a run that follows D-5 and D-18 puts the cheap path in the question text and the two-path grader would fail it. | user-delegated | intent |
| D-12 | PM-1's keep or revert rule | Keep the change when RIGHT minus WRONG minus HARM is above zero across the tickets and HARM is at most one per ticket. Otherwise revert or trim it. | user-answered | intent |
| D-13 | Test intent for AC-1 to AC-10 | All ten are exempt. They are skill prose and an eval grader. The repo bans prose-presence tests and CI runs no model. The proof is the operator's eval run and PM-1. | user-answered | intent |
| D-14 | Coupling with #1396 | No hard dependency. #1396 lints that the Options weighed bullet exists with lettered options. Both tickets edit the same baseline paragraph, and the second to merge rebases. run: `gh issue view 1396 --json state -q .state` → OPEN | codebase-derived | fact |
| D-15 | Where the sizing rule sits today | `plan-interview/SKILL.md` line 47, inside step 2. run: `grep -n "Size the mechanism" plugins/intake-toolkit/skills/plan-interview/SKILL.md` → 47 | codebase-derived | fact |
| D-16 | Tests that pin the edited prose | None. No selftest, `.mjs` or `.sh` file quotes the rules this change edits. run: `git grep -ln "Two to four viable\|Size the mechanism\|recommended option is first\|Options weighed\|materiality" origin/main -- '*selftest*' '*.mjs' '*.sh'` → no output | codebase-derived | fact |
| D-17 | What counts as a unit of mechanism | The ticket's item-1 list only, as a closed list. A harness, filter condition or checker rule is not a unit unless the trial shows it should be. run: `sed -n 47p plugins/intake-toolkit/skills/plan-interview/SKILL.md` → the structural list stays beside it. From: F-21 | user-answered | intent |
| D-18 | The replace-the-primitive option under the cap | Protected like a ticket-named option. The "No new mechanism" option outranks only the other invented options. When protected options fill the list, it goes in the question text. `plan-interview/SKILL.md:45` is not edited. | user-answered | intent |
| D-19 | A named option that already reuses an existing thing | It carries the "No new mechanism" label, with its `path:line` and what the outcome loses. No duplicate option is added. | user-answered | intent |
| D-20 | The bullet when the cheap path was not an option | One unlettered clause after the lettered options. The clause reads `No new mechanism: in the question text — loses <x>` or `No new mechanism: none found — search <cmd>`. Letters stay on shown options only. | user-answered | intent |
| D-21 | Where the placement and guard rules sit | Inside the "Size the mechanism to the need" paragraph or the materiality bar, so the parts `/intake` follows cover them. A separate paragraph would be skipped. run: `sed -n 10,14p plugins/intake-toolkit/skills/intake/interview.md` → names only the listed parts | codebase-derived | fact |

Options weighed:

- D-1: (a) Fixed label, any position — the cheap option always appears labeled, the recommendation stays first, #1396's format is untouched; (b) Always first, as (a) — matches the ticket literally, needs an exception to the recommended-first rule that every interview surface and the eval depend on. The operator (user-answered) chose (a) because the study's failure was a missing option, not its position.
- D-2: (a) Question text — uses no option slot and keeps the viable-option bar; (b) An option in the list — matches the ticket, uses a slot and breaks the viable-option bar; (c) Drop it — shortest, but "never looked" and "found nothing" read the same. The operator (user-answered) chose (a) because the viable-option bar stays intact.
- D-3: (a) Every such question — costs interview length, which the trial counts; (b) Only with a found candidate — shorter, silent on "nothing found"; (c) Size threshold — needs a definition with no data. The operator (user-answered) chose (a) because no threshold definition is grounded yet.
- D-4: (a) Main session only — intake-toolkit-only, no lens writer change; (b) Lens writer told too — a second plugin and a changed shared fan-out protocol. The operator (user-answered) chose (a) because the trial measures the main session alone.
- D-5: (a) Counts and bumps invented options — one sentence, no tool limit hit; (b) Never counts toward four — breaks the four-option dialog; (c) Counts like any other — the cheap option can be the one dropped. The operator (user-answered) chose (a) because the dialog limit is hard and named options are already protected.
- D-6: (a) Add units to the bar — every new unit becomes a question, interviews get longer; (b) Leave the bar — shorter, the timeout and env-setting cases stay uncovered. The operator (user-answered) chose (a) because two of five intake cases came in by the silent path.
- D-7: (a) Three intake-toolkit files — reaches plan mode, /intake and grill-me, one plugin, no mirrors; (b) plan-interview only — smallest diff, /intake likely keeps skipping the rule. The operator (user-answered) chose (a) because /intake follows only the parts interview.md lists.
- D-8: (a) New units, two examples or a convention — a moderate rise in questions; (b) Literal, any placement, two examples — about 11 of 12 past rows become questions; (c) Always ask a new module — the most questions. The operator (user-answered) chose (a) because the study's failure was a new module beside one sibling.
- D-9: (a) Guard names its failure — one sentence, guard questions get longer; (b) No extra rule — a guard that cannot act could still pass. The operator (user-answered) chose (a) because that question was the one missing in the timeout case.
- D-10: (a) Add ACs and PM-1, PM-2 — one ticket edit, the review and the probe can score; (b) No AC block — positional scoring, no probe. The operator (user-answered) chose (a) because an AC no diff can show fails every review round.
- D-11: (a) Add grader, operator runs it pre-merge — the only pre-merge behavioral evidence; (b) Add grader, run later — merges sooner without evidence; (c) No eval change — the eval keeps passing interviews without the cheap option. The operator (user-answered) chose (a) because a prompt change is unproven until replayed.
- D-12: (a) Net above zero and HARM at most one per ticket — a clear keep or revert line; (b) Net above zero only — one harmful ticket can hide; (c) No threshold — not pre-registered. The operator (user-answered) chose (a) because a miss-only score once passed a net-harmful change.
- D-17: (a) Closed list only — shortest interviews, a harness or filter rule is not covered; (b) List plus a catch-all sentence — covers the fan-out's examples, the trial may count extra questions as harm; (c) List plus named extras — three more kinds to ask about. The operator (user-answered) chose (a) because the list is countable and the trial shows what it misses.
- D-18: (a) Protect the replace-tool option — one clause, line 45 untouched; (b) The cheap option outranks it — line 45 amended, can hide the replace-the-tool choice. The operator (user-answered) chose (a) because both rules then hold.
- D-19: (a) Label the named option — no duplicate, no extra slot; (b) Always a separate option — simpler to check, duplicates a visible choice. The operator (user-answered) chose (a) because a duplicate wastes a slot.
- D-20: (a) Unlettered clause — letters match what was shown, #1396's lint still passes; (b) A letter anyway — uniform, but claims a choice never shown. The operator (user-answered) chose (a) because letters stay true to the dialog.
- D-13: (a) Exempt all ten — no tests, the proof is the eval and the trial; (b) Exempt AC-1 to AC-9 only — AC-10 would need a banned prose-presence test. The operator (user-answered) chose (a) because no CI test can prove prose.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: exempt — skill prose in `plan-interview/SKILL.md`; no CI test can prove a prompt rule
AC-2: exempt — skill prose in `plan-interview/SKILL.md`; no CI test can prove a prompt rule
AC-3: exempt — skill prose in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule
AC-4: exempt — skill prose in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule
AC-5: exempt — skill prose in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule
AC-6: exempt — skill prose in `plan-interview/SKILL.md`; no CI test can prove a prompt rule
AC-7: exempt — skill prose in `plan-interview/SKILL.md`; no CI test can prove a prompt rule
AC-8: exempt — skill prose in `interviewing-baseline/SKILL.md`; no CI test can prove a prompt rule
AC-9: exempt — skill prose in `intake/interview.md`; no CI test can prove a prompt rule
AC-10: exempt — a grader in the model-billed eval, which CI never runs

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Decision question dialog shape | decided (D-1) |
| S-2 | Nothing-found disclosure in the question text | decided (D-2) |
| S-3 | Option cap with the cheap option | decided (D-5) |
| S-4 | Options weighed bullet in receipts and plan ledgers | decided (D-7) |
| S-5 | Placement rows in decision records | decided (D-8) |
| S-6 | Guard questions | decided (D-9) |
| S-7 | Fan-out lens prompts | decided (D-4) |
| S-8 | decision-questions eval graders and baseline | decided (D-11) |
| S-9 | grill-me interviews reading baseline rule 3 | decided (D-7) |
| S-10 | ledger-lint receipt checks | out-of-scope — this change adds no lint check, and #1396 owns the bullet lint. |
| S-11 | ExitPlanMode ledger gate | out-of-scope — the gate lints structure only, and no lint changes here. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: one blocker, the fixed option (a) slot against the recommended-first rule, closed by D-1. Its gaps became interview questions. The body was amended on the operator's yes with the departures, AC-1 to AC-10, PM-1 and PM-2. implementability-probe: one round. Three guess-points became D-18 to D-20 on the operator's answers, and one became the fact row D-21. The ACs were amended to match.

Split: not triggered at the start. No epic label and one deliverable. The register passed 10 decisions and returned to Split, which decided not split: one prompt change across four files in one plugin.

Explore: done. Read plan-interview step 2, baseline rules 3 and 4 and the Options weighed rule, interview.md's protocol list, the fan-out's protocol, the decision-questions eval and #1396.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: the ticket had no AC block. PM-1 and PM-2 were written as post-merge checks with the new ACs.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: protocol-seams opus 6 · measurement-and-enforcement opus 6 · downstream-readers opus 6 · apply-to-real-records opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 1 · questions added 2 (D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | protocol-seams | A fixed option (a) slot contradicts the recommended-first rule (`interviewing-baseline/SKILL.md:28`). | already-had | already had — D-1 |
| F-2 | protocol-seams | A nothing-found option (a) is not a viable option under rule 3.2 (`interviewing-baseline/SKILL.md:21`). | already-had | already had — D-2 |
| F-3 | protocol-seams | Units below the materiality bar are decided silently, so option (a) never appears (`plan-interview/SKILL.md:43`). | new | became D-6 |
| F-4 | protocol-seams | The baseline already calls a placement a choice, and one grep passes as evidence (`interviewing-baseline/SKILL.md:61`). | new | became D-8 |
| F-5 | protocol-seams | The cheap option cannot reopen a settled choice under never-re-ask (`interview.md:19-22`). | not material | not material — rule 5 already binds; no change needed |
| F-6 | protocol-seams | Item 4 mostly repeats the Options weighed form; the new part is "what it loses" (`interviewing-baseline/SKILL.md:71-75`). | already-had | already had — D-7 |
| F-7 | measurement-and-enforcement | The lint reads no Options weighed list in either mode (`ledger-lint.sh`). | already-had | already had — D-14 |
| F-8 | measurement-and-enforcement | The evidence check counts no examples and marks no placement row (`ledger-lint.sh:280-286`). | not material | not material — placement stays a prompt rule; no lint change |
| F-9 | measurement-and-enforcement | The ExitPlanMode hook runs the lint without `--receipt` (`exitplan-ledger-gate.sh:78`). | not material | not material — plan-mode gate is out of scope |
| F-10 | measurement-and-enforcement | No eval grader checks for a no-new-mechanism option (`decision-questions-eval/case.yaml:64-104`). | overturned (snapshot: "decision-questions eval unchanged") | became D-11 |
| F-11 | measurement-and-enforcement | Trial counts need a fixed marker; interview length is not recorded (`receipt.md:126-128`). | not material | not material — the fixed label in D-1 serves the count |
| F-12 | measurement-and-enforcement | No artifact records what the harm check scores (`ledger-lint.sh:750-771`). | not material | not material — the operator scores PM-2 by hand |
| F-13 | downstream-readers | Lenses get no plan-interview text; the sizing rule is unnamed in interview.md (`explore.md:70-71`). | already-had | already had — D-4 |
| F-14 | downstream-readers | The fan-out selftest pins the pool item's keys (`runtime-shim-selftest.mjs:855`). | not material | not material — the fan-out is not changed |
| F-15 | downstream-readers | No model-free reader parses the Options weighed list (`ledger-lint.sh`). | already-had | already had — D-7 |
| F-16 | downstream-readers | A fixed (a) slot breaks recommended-first ordering (`interviewing-baseline/SKILL.md:28`). | already-had | already had — D-1 |
| F-17 | downstream-readers | The lane review keys over-engineering notes on who decided a mechanism row (`run.sh:1236`). | not material | not material — review is unchanged; asked rows strengthen it |
| F-18 | downstream-readers | A two-example bar would be prose-only unless the lint changes (`ledger-lint.sh:259-308`). | not material | not material — prose-only by D-8 |
| F-19 | apply-to-real-records | Only 4 of 78 records use lettered Options weighed bullets (`docs/plans/*-decisions.md`). | not material | not material — corpus count; no decision depends on it |
| F-20 | apply-to-real-records | A separate option (a) pushes 3 of 47 past questions over four options (`second-shift-1375-decisions.md:35`). | new | became D-5 |
| F-21 | apply-to-real-records | The unit is ambiguous for harnesses, filters, checker rules and prompt lines (`second-shift-1374-decisions.md:47-64`). | new | became D-17 |
| F-22 | apply-to-real-records | Read literally, item 3 turns about 11 of 12 past placement rows into questions (`docs/plans/*-decisions.md`). | new | became D-8 |
| F-23 | apply-to-real-records | On the eval ticket, option (a) makes five options with the primitive rule (`case.yaml:69-88`). | new | became D-5 |
| F-24 | apply-to-real-records | "Rule 4" is ambiguous; the cap is rule 3.2 (`interviewing-baseline/SKILL.md:21,28`). | already-had | already had — D-1 |
| F-25 | premortem | A mandatory option (a) exceeds the four-option cap on the eval ticket (`interviewing-baseline/SKILL.md:21`). | new | became D-5 |
| F-26 | premortem | The timeout case never became a question, so the rule never fires (`plan-interview/SKILL.md:43`). | new | became D-6 |
| F-27 | premortem | Item 3 repeats an existing rule and its exception loosens it (`interviewing-baseline/SKILL.md:61`). | not material | not material — D-8 keeps the choice rule and scopes the exception |
| F-28 | premortem | /intake does not follow the sizing rule; interview.md's list omits it (`interview.md:10-15`). | already-had | already had — D-7 |
| F-29 | premortem | Lens changes need review-toolkit, a second plugin (`explore.md:70-71`). | already-had | already had — D-4 |
| F-30 | premortem | #1396 is open, and its lint proves only that a bullet exists (`gh issue view 1396`). | already-had | already had — D-14 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | Option (a) vs rule 4 "recommended option first" | open — recommend: the no-new-mechanism option is always shown and named, not pinned to position or letter; rule 4 stands |
    | Q-2 | Where the "nothing found" search goes | open — recommend: question text, not an option slot |
    | Q-3 | Which files carry items 1-4 | open — recommend: plan-interview step 2, interview.md names the sizing rule, baseline Options weighed gains one sentence; no lockstep mirror changes; keep `- D-n:` and `(letter)` per #1396 |
    | Q-4 | Every mechanism question or a size threshold | open — recommend: every question |
    | Q-5 | Fan-out lenses told to hunt the existing mechanism | open — recommend: main session only |
    | Q-6 | Placement bar in a one-precedent repo | open — recommend: two examples by run: evidence; one precedent → asked |
    | Q-7 | Timeout-purpose pattern | open — recommend: a guard unit states the failure it prevents |
    | Q-8 | AC block, post-merge trial, eval | open — recommend: add AC-1..n; trial as PM-1/PM-2; decision-questions eval unchanged |

    Facts held: the sizing rule at plan-interview/SKILL.md:47; baseline rule 4 at :28 and rule 3.2 at :21; the Options weighed form at :73 and receipt.md:161-162; interview.md:10-14 omits the sizing rule; the plan-reviewer mirror holds the provenance enum only; the fan-out's BUILD_RULES at intake-fanout.mjs:31-37; the eval is operator-run; #1396's lint shape from its peer session; no knowledge source; spec-reviewer found one blocker.

</details>
