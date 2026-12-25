# Decision record — #1689 ledger-lint refuses a delegated row that turns down the plain option

Receipt: v7

## Summary

From receipt v8 the lint refuses rows that settle in the operator's name what only the operator decides. These are a delegated row that turns down "No new mechanism", a delegated departure, a fact row with options, and a `ticket-sourced` choice with no comment. Receipts up to v7 lint as before. The rules do not hold the record at a pushed head.

Open regions: none.

Provenance legend: `user-answered` = the operator chose, here in the text of the ticket. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the lint refuses, and from when | The four kinds of rows in items 1 to 4 of the ticket's Proposal, from the next receipt version, v8. Each needs a `user-answered` row, or a `deferred` row under a `pause-and-ask` region. | user-answered | intent |
| D-2 | The form that items 1 and 2 accept | The rule reads each bullet of a `user-delegated` row that has the words `No new mechanism`, in this case. It passes in two forms only. Form 1: the label stands directly after a letter, `(x) No new mechanism`, the bullet has a `chose (x)`, and each `chose (x)` names that letter. Form 2: no letter has the label, and the bullet says `No new mechanism: none found — search <cmd>`. Any other shape is refused. The message gives both forms. | user-delegated | intent |
| D-3 | The departure rule | A `user-delegated` row of Kind `intent` whose Resolution contains `Departs from ` is refused. The text can stand anywhere in the cell. | user-delegated | intent |
| D-4 | A choice relabeled `ticket-sourced` | The lint refuses it too, as item 5. An `intent` row with that provenance needs an `https://` link with the word `comment`, in any case, after a `#`, a `?` or a `&`. That covers `#issuecomment-<n>` and `?focusedCommentId=<n>`. A `fact` row keeps today's rule, because it may cite a parent ticket. | user-delegated | intent |
| D-5 | The record at a pushed head | The rules of v8 do not run when `LEDGER_LINT_REPO_ROOT` is set. The scheduler sets it only there, and one design rule of the lint uses the same mark. `run.sh` and its build prompt do not change. | user-delegated | intent |
| D-6 | What the build prompt asks of a build session | It asks for the rows that D-1 refuses. A build that changes a row sets `user-delegated`, writes `Departs from`, may choose against "No new mechanism", and does not stop. run: `grep -c "Such a row does not stop the run" plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-7 | Receipts that exist, and resumed runs | They stay as they are. The lint reads the version from the receipt, and a resumed run keeps the version of its first commit. The receipt of #1686 is v7 and has no delegated row. run: `grep -c "user-delegated \| intent" .claude/pipeline-state/1686-ledger.md` → 0 | codebase-derived | fact |
| D-8 | "Your call" when the recommendation leaves the plain option or the ticket | Rule 6 of the baseline says that a delegation does not cover this. The interviewer says so and asks that question once more. An answer that picks an option is `user-answered`. A second "your call" gives the plain option, or the ticket's text, as `user-delegated`. When the plain option itself departs from the ticket, the row is `deferred` under a `pause-and-ask` region. The same holds for a question with no recommendation, when the option that is cheapest to reverse is not the plain one. Rule 5 names this as one more exception to "never re-ask". | user-answered | intent |
| D-9 | An unattended intake | This row covers only a question whose recommendation turns down "No new mechanism" or departs from the ticket. Any other choice stays `user-delegated`, as today. For a covered question, the intake takes the plain option, or keeps the ticket's text, when that delivers the ticket's outcome. Otherwise the row is `deferred` with Kind `open`, under a `pause-and-ask` region. The bullet keeps the options, their consequences and the recommendation. The report names the question. The operator settles it before the launch: the row becomes `user-answered` with Kind `intent`, the bullet gets the choice, and the region goes. | user-delegated | intent |
| D-10 | A surface that such an open question decides | Its row keeps `decided (D-n)` or `contract (D-n)`. The lint refuses the receipt until the answer is in. An unattended intake may hand over a receipt with only that kind of refusal, names it in the report, and sets no sizing label. The session that writes the answer lints again and sets the label. The surface is never marked `out-of-scope` to clear the lint. `intake/receipt.md` says so. The message of the lint does not change. | user-delegated | intent |
| D-11 | What the lint does today with an open row that a surface cites | It refuses it, for `decided` and for `contract`. With no such surface the receipt lints clean. A launch then builds the rest and stops as `build-paused`. run: `bash plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh --receipt <scratch receipt>` → "an open row under pause-and-ask region OR-2 — nothing decides the surface until that question is answered" | codebase-derived | fact |
| D-12 | The implementability probe | A departure that only a `user-delegated` row records becomes a `[human]` guess-point. One that a `user-answered` or `ticket-sourced` row records stays settled. In the probe's eval, row D-2 of the planted record becomes `user-answered`, with its bullet, its answer key and the grader text that name the delegation. The build does not run the eval. | user-delegated | intent |
| D-13 | The texts that change with the lint | In `interviewing-baseline`: rules 5 and 6, "Options weighed", the provenance text of `ticket-sourced`, the version table, the template line and "Departures". In `intake/receipt.md`: the version line, the ticket amendment, the unattended intake and the lines that count a delegated departure as chosen. The header of the lint gets the rules. The version table gets the row `Delegation limits`, v8, in both copies. The label "No new mechanism" is only for a question whose options add a mechanism, and the text says so again. | user-delegated | intent |
| D-14 | The command line of the lint | It does not change. Inputs: `--receipt <path>` (required), and `LEDGER_LINT_REPO_ROOT` (optional), which the scheduler sets for a pushed head. Outputs: `--receipt-version` prints 8. A clean receipt ends with `ledger-lint: OK`. Errors: exit 1 with one `VIOLATION` line for each refused row, which names the row, the rule and the remedy. Exit 2 on a usage error, as today. | user-delegated | intent |
| D-15 | What stays uncovered | The ways past the lint that the ticket lists under Limits stay open. No rule asks for the label "No new mechanism" on each delegated row. | user-delegated | intent |
| D-16 | The form of AC-7 | Exempt. The criterion is only instruction text for the intake and the probe. The operator gave the agent the choice for such criteria. | user-delegated | intent |
| D-17 | Where the tests go | In `ledger-lint-selftest.sh`, as new cases that raise the v7 fixture to v8 by its version line. Case `ll-rv7` expects 8. No new fixture file is needed. | user-delegated | intent |
| D-18 | PR title | `feat(intake-toolkit): the ledger lint refuses a delegated row that turns down the plain option`. The `Changelog:` trailer names v8 and says that receipts up to v7 lint as before. | user-delegated | intent |

Options weighed:

- D-1: (a) the four refusals from the next version — present receipts are safe; (b) instruction text only — the ticket tells of rows that such text did not stop. The operator (user-answered) chose (a) in the ticket.
- D-2: (a) two accepted forms, and all else is refused — an odd bullet gets a message with the right form; (b) refuse only the two shapes that the ticket quotes — a label in another place passes, as in 1 of 218 delegated rows. The agent (user-delegated) chose (a) because a closed form needs no new pattern for the next odd shape.
- D-3: (a) the sentence anywhere in the cell — a build sentence may follow it; (b) only at the end of the cell — a sentence after it hides it. The agent (user-delegated) chose (a) because the words have one meaning in a record.
- D-4: (a) refuse a link that is no comment link — the relabeling that was seen fails, and none of the 3 such rows in the records is hit; (b) name it as a limit — the next receipt passes in the way that was seen. The agent (user-delegated) chose (a) because the baseline already asks for the comment and one pattern checks it.
- D-5: (a) hold only a receipt before its launch — a build says what it did, and the review reads it; (b) hold each pushed head — an honest build row turns the round red, and a relabeled one passes; (c) skip rows that say `Added in build:` or `Changed in build:` — an intake can write those words too. The agent (user-delegated) chose (a) because a build session has nobody to ask.
- D-8: (a) ask once more, then take the plain option — one more question, and never a dead end; (b) take the plain option at once — the operator who saw the recommendation gets something else without a word; (c) accept the delegation — this is what the ticket stops. The operator (user-answered) chose (a) because the ticket keeps this decision with the operator.
- D-9: (a) the plain option when it is enough, else a question — fewer questions, and none is hidden; (b) always a question — the operator is also asked where nothing is lost. The agent (user-delegated) chose (a) because the plain option needs no permission.
- D-10: (a) the receipt stays red until the answer — a launch refuses before the claim and costs nothing; (b) let the lint accept such a surface — a paid build starts and then pauses. The agent (user-delegated) chose (a) because the question must be settled before the launch anyway.
- D-12: (a) the probe reports it — a reader with no stake in the record finds a departure that the row does not mark; (b) leave the probe — it calls such a departure settled, so leaving out the sentence passes both checks. The agent (user-delegated) chose (a) because the lint sees only the sentence.
- D-13: (a) each text that states the old rule — the skill and the lint agree; (b) only rule 6 — the receipt stage still tells the agent that a delegated departure is chosen. The agent (user-delegated) chose (a) because an intake follows the receipt stage.
- D-14: (a) No new mechanism: the present arguments and exit codes — loses nothing; (b) a flag that marks a launch — each caller must pass it. The agent (user-delegated) chose (a) because the version and the present variable are enough.
- D-15: (a) name the limits — the ticket already leaves the unwritten plain option to the readers; (b) ask each delegated bullet for the label or a search — 185 of 218 past rows have neither. The agent (user-delegated) chose (a) because most delegated rows add no mechanism.
- D-16: (a) exempt — no test can prove instruction text; (b) search the texts for the words — the repo forbids it. The agent (user-delegated) chose (a) because the operator gave the agent the choice for criteria that are only instruction text.
- D-17: (a) No new mechanism: the v7 fixture with its version line raised, as case `ll-rv7` does at `plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh:855` — loses nothing; (b) a v8 fixture file — a copy of 100 lines. The agent (user-delegated) chose (a) because each case changes one row.
- D-18: (a) `feat` — the lint refuses something new; (b) `fix` — a patch release for a new receipt version. The agent (user-delegated) chose (a) because the earlier receipt versions came as `feat`.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: at v8 a delegated bullet with the label on (b) and `chose (a)` is refused, and so are the question-text form, a label that no letter has, and a labeled bullet with no `chose (x)`; the labeled option chosen, the none-found form and a `user-answered` row that chose another option lint clean
AC-2: at v8 a `user-delegated` row with a `Departs from` sentence is refused, also with a sentence after it, and the same row as `user-answered` lints clean
AC-3: at v8 a `fact` row whose bullet has two lettered options is refused, and the refusal names the row
AC-4: at v8 a `ticket-sourced` intent row that links only the ticket is refused; an `#issuecomment-` link and a `focusedCommentId=` link lint clean, and so does a `ticket-sourced` fact row that links only the ticket
AC-5: the rows that v8 refuses lint clean in a receipt that names v7, and in a v8 record when `LEDGER_LINT_REPO_ROOT` is set
AC-6: at v8 a `deferred` row under a `pause-and-ask` region with a bullet of two options lints clean, and lints clean again as `user-answered` with a choice against the plain option
AC-7: exempt — only instruction text of the baseline, the receipt stage and the probe (D-16)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `ledger-lint.sh --receipt` and `--receipt-version` | contract (D-14) |
| S-2 | The message for a refused plain-option bullet | decided (D-2) |
| S-3 | The message for a refused departure | decided (D-3) |
| S-4 | The message for a `ticket-sourced` row with no comment | decided (D-4) |
| S-5 | The second question after "your call" | decided (D-8) |
| S-6 | The report of an unattended intake | decided (D-9) |
| S-7 | A receipt that waits for an answer | decided (D-10) |
| S-8 | The probe's report on a delegated departure | decided (D-12) |
| S-9 | The run report on delegated build rows | out-of-scope — it lists them today and does not change. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, which had no criteria. spec-reviewer: needs revision, with 2 blockers and 7 warnings. D-5 settles both blockers. D-2, D-8, D-9 and D-13 settle four warnings, and the amended ticket settles the others. implementability-probe: 4 guess-points, 2 of them blocking. D-8, D-9 and D-10 settle them.

Split: not split. One lint, its suite and the texts beside it fit one build session.

Explore: done. Read the lint, its suite, the build prompt, the head lint and the pause path of `run.sh`, and the probe. Ran a prototype of the rules on the 16 records from #1632 to #1701.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the Workflow tool is not available in this session

</details>
