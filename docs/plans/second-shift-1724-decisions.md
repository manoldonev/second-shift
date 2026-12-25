# Decision record — #1724 A build can change a decision row without saying who decided

Receipt: v7

## Summary

The scheduler compares the record at the pushed head with the record at its first commit. A changed or added row must give its reason. When it credits the operator, it must point to the operator's words. A row that fails goes back to the build before a review starts. A launch also stops on an operator answer with no pointer that is already on the branch.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which part does the check | A new script, `plugins/dev-pipeline/tools/record-changes.sh`. `run.sh` calls it in `head_record_lint`, after the lint passes. A red goes to the next build as a `record lint` red, on the present checks-red counter. In a `--review-only` run it ends the run, as each red does there. | user-delegated | intent |
| D-2 | The contract of the script | Inputs: `[--answers-only] <record-at-first> <record-at-head>`. Both files are required and can be process substitutions. `--answers-only` applies only the rule of D-5. Outputs: one `record-changes: RED: D-n …` line for each refused row, with the remedy, then one summary line. A pass prints the number of changed rows. Errors: exit 0 on a pass, 1 on a red, 2 on a usage error or a file that it cannot read. `run.sh` treats an exit above 1 as no verdict and stops as it does for the lint: `env-receipt-lint-unavailable`. | user-delegated | intent |
| D-3 | What counts as a changed row | A row is an unindented `\| D-n \|` line. Rows match by id, and the first copy of an id counts. A row is changed when its line differs after all spaces are removed. An escaped pipe does not split a cell. An edit of the bullet alone is no change. | user-delegated | intent |
| D-4 | The rule for a changed or added row that does not credit the operator | Its Resolution has a sentence that starts with `Changed` or `Added`, then text with no period, colon or pipe, then a colon and a reason. The sentence stands at the start of the cell or after the end of another sentence. A sentence that the same row had at the first commit does not count. So `Changed in build: <reason>` and `Changed after the second review: <reason>` both pass. The rule holds for each provenance but `user-answered` and `ticket-sourced`. The instructions keep asking for `Changed in build:` and `Added in build:`. | user-delegated | intent |
| D-5 | The rule for a changed or added row that is `user-answered` at the head | Its Resolution or its first `- D-n:` bullet holds a pointer that the same row and bullet did not hold at the first commit. It holds also when the row was `user-answered` before. A row with a pointer needs no reason sentence for this check. The message gives both remedies. When the operator said it, add the exact words or the link. Otherwise set `user-delegated` and give the reason, or put back the row of the first commit. It also says never to write words that the operator did not say. | user-delegated | intent |
| D-6 | What counts as a pointer | `Operator: "<exact words>"` for an answer in a chat, with straight or curly quotes and at least one letter or digit. An `https://` link for an answer in a comment. After the first commit a plain pick owes the quote too, for example `Operator: "1 yes"`. The redaction rule of the baseline holds. | user-delegated | intent |
| D-7 | A `ticket-sourced` row at the head | The new script skips it. The lint already asks for an `https://` link in each such row. run: `grep -c "'ticket-sourced' provenance requires the Resolution cell to cite the source comment by URL" plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh` → 1 | codebase-derived | fact |
| D-8 | A deleted row | Red. The remedy is to put the row back and change it in place with a reason. No row was deleted in the 144 records that were checked. | user-delegated | intent |
| D-9 | An operator answer with no pointer that is on the branch at launch | When the branch already has its record, `run.sh` runs the script with `--answers-only` on the first commit and the pushed tip, before the claim. A red ends the launch as `env-receipt-invalid`. The detail names the row, the record's path on the branch and the remedy: add the pointer, push, launch again. This holds for a run, a `--resume`, a handoff and a `--review-only` launch. When the first commit cannot be found there, the present later refusal stays in charge. | user-delegated | intent |
| D-10 | What the lint accepts today | A record whose changed rows credit the operator with no quote and no link lints clean. Two such rows are D-24 and D-25 of the record that PR 1468 merged. run: `ledger-lint.sh --receipt <that record at its merge commit>` → `ledger-lint: OK` | codebase-derived | fact |
| D-11 | Honest records that the rules would refuse | 144 merged records have both versions, with 240 changed or added rows. The rules refuse 23 rows in 8 records. D-5 refuses 21 of 24 rows, in 7 records. All 21 look honest: their text says what the operator chose. They predate the `Operator:` form. D-4 refuses 2 of 216 rows, in 1 record. Those 2 rows were reworded with no note. In the 22 records merged since the form exists, 2 of 51 rows are refused, and 3 of 3 `user-answered` rows pass. 66 older records entered this history in one commit, so they have no first version to compare. run: `<scratch prototype of D-3 to D-6 and D-8> over each record's first commit in its PR and its merge commit` → 23 of 240 rows, 8 of 144 records | codebase-derived | fact |
| D-12 | Records of runs that are open at the upgrade | The rules hold them from the first launch with the new version. The receipt version does not change. The message gives the remedy, and only changed rows are judged. | user-delegated | intent |
| D-13 | The texts that change | `build/SKILL.md`: the steer step asks for the pointer, and the check list before the handoff runs the script. `run.sh`: the interactive pause text, the `build-paused` detail and the header. `run/SKILL.md`: the `env-receipt-invalid` row of the exit table. `interviewing-baseline`: one sentence in the paragraph on a decision that surfaces during BUILD. `SECOND-SHIFT.md` stays as it is, because it only describes the behavior. It says that a row that is `user-answered` through a build edit owes the pointer, a plain pick included. | user-delegated | intent |
| D-14 | Overlap with #1689 | None in the lint: this ticket does not touch `ledger-lint.sh`, its suite or the version table. Both change `interviewing-baseline/SKILL.md`, so this ticket adds one sentence there and edits no present sentence. The ticket that merges second resolves a conflict there by keeping both texts. | user-delegated | intent |
| D-15 | Where the tests go | `plugins/dev-pipeline/tools/record-changes-selftest.sh` holds the rules, with two small records per case. `run-record-selftest.sh` gets one case for the red at a pushed head and one for the launch stop. Present fixtures that the new rules turn red get a reason or a pointer, so their cases keep their subject. Known ones are `build-pr-add-row`, `build-pr-cite-head-file`, `build-pr-operator-departure` and `sg_edit`. Case `b4` deletes a row and expects an approve. Its deletion moves to a run that ends before the record lint, as `b7` does, so the `Deleted.` line keeps its test. | user-delegated | intent |
| D-16 | The form of AC-6 | Exempt. The criterion is only instruction text for a session or the operator. The operator gave the agent the choice for such criteria. | user-delegated | intent |
| D-17 | PR title | `feat(dev-pipeline,intake-toolkit): a changed decision row names its reason or the operator's words`. The `Changelog:` trailer says that a run stops on an operator answer with no quote and no link, and how to add one. | user-delegated | intent |

Options weighed:

- D-1: (a) a script in dev-pipeline that the scheduler and the interactive build call — it needs both versions of the record, and only this side has them; (b) a second file argument for `ledger-lint.sh` — it changes the file that #1689 changes now, and the lint judges one record; (c) No new mechanism: the changed-row table of `decisions_made` at `plugins/dev-pipeline/skills/run/run.sh:2546` — it is written when the run ends, so a review was already paid for. The agent (user-delegated) chose (a) because `plan-coverage.sh` has the same shape and the same two callers.
- D-2: (a) a flag for the launch check — one script holds both uses; (b) the launch reads the text of the RED lines — a new wording breaks it; (c) No new mechanism: each red stops the launch — a build that crashed after it changed a row could not be resumed to fix it. The agent (user-delegated) chose (a) because a build can write a reason, and only the operator has the words.
- D-3: (a) the whole line with no spaces — the run report uses the same rule; (b) only the Resolution cell — a changed provenance passes. The agent (user-delegated) chose (a) because a relabeled row is what the ticket describes.
- D-4: (a) `Changed …:` or `Added …:` — it refuses 2 of 216 past rows; (b) only the exact words `in build:` — it refuses 8, and 6 of them give an honest reason in other words. The agent (user-delegated) chose (a) because the reason matters and not the label.
- D-5: (a) each changed `user-answered` row, with a new pointer — a build that forgets to change the provenance is found, and it can relabel its own row because D-9 already stopped on a real answer; (b) only a row that was not `user-answered` before — it misses 12 of the 24 past rows, where the text changed and the credit stayed; (c) accept words such as "the operator chose" — it accepts the claim with no source that the ticket reports. The agent (user-delegated) chose (a) because an old quote does not prove a new answer.
- D-6: (a) No new mechanism: the `Operator:` quote of `plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` and the link of a `ticket-sourced` row — loses nothing; (b) a session id or a transcript path — another person cannot open it. The agent (user-delegated) chose (a) because both forms exist and the 3 changed operator rows since then use the quote.
- D-8: (a) refuse it — a deleted decision names nobody; (b) leave it to the review — the review reads only a deleted `deferred` row. The agent (user-delegated) chose (a) because it costs no past record.
- D-9: (a) stop the launch — the operator is there and has the words; (b) let the next build get the red — it does not have the words, so it would relabel or undo a real answer. The agent (user-delegated) chose (a) because (b) is the defect that the ticket reports.
- D-12: (a) no version — the rules compare two versions of one record; (b) hold only a new receipt version — #1689 takes v8, and both tickets would change the version table. The agent (user-delegated) chose (a) because the remedy is one short line.
- D-13: (a) each text that tells a session to write such a row — nobody is refused for a form that no text names; (b) only the message of the script — each first answer is refused once. The agent (user-delegated) chose (a) because the baseline says today that a plain pick gets no quote.
- D-14: (a) one added sentence in a shared file — a small conflict at most; (b) wait for #1689 — this ticket does not need it. The agent (user-delegated) chose (a) because the two changes do not depend on each other.
- D-15: (a) the rules in the script's own suite, and two scheduler cases — fast, and each stop is proved once; (b) all in the `run.sh` suites — each case starts a full fake run. The agent (user-delegated) chose (a) because the script reads only two files.
- D-16: (a) exempt — no test can prove instruction text; (b) search the texts for the words — the repo forbids it. The agent (user-delegated) chose (a) because the operator gave the agent the choice for criteria that are only instruction text.
- D-17: (a) `feat` — a run refuses something new; (b) `fix` — a patch release for a new stop. The agent (user-delegated) chose (a) because the repo asks for the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a build that adds a `user-delegated` row with no reason sentence gets a `record lint` red that names the row, before any check or review runs, and the next build reads that finding
AC-2: a changed `user-answered` row with no new quote and no new link is red, also when it was `user-answered` before and when its only quote was there at the first commit
AC-3: a row that is missing at the head is red, and the finding names it
AC-4: the same red record passes once its rows carry a reason, a new quote or a new link; a row that only got other spacing passes, and so does an unchanged `user-answered` row with no pointer
AC-5: a `--resume` on a branch whose pushed record has a changed `user-answered` row with no pointer ends `env-receipt-invalid`, names the row and starts no session; the same launch with only a missing reason goes on to a build
AC-6: exempt — only instruction text of the build skill, the prompts and the baseline (D-16)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `record-changes.sh` | contract (D-2) |
| S-2 | The finding for a row with no reason | decided (D-4) |
| S-3 | The finding for an operator row with no pointer | decided (D-5) |
| S-4 | The finding for a deleted row | decided (D-8) |
| S-5 | The stop at launch | decided (D-9) |
| S-6 | The `build-paused` detail and the interactive prompt | decided (D-13) |
| S-7 | The changed-row table of the run report | out-of-scope — it lists changed rows today and does not change. |
| S-8 | `/dev-pipeline:review` by hand | out-of-scope — the ticket asks for the check before a review starts. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a bug ticket with evidence and no criteria. Wrote six criteria and the two open choices into its body. No spec-reviewer pass, because the route for a bug has none. implementability-probe: 5 guess-points, 2 of them blocking. D-4, D-5 and D-15 settle four. D-13 leaves the consumer document as it is.

Split: not triggered. One small script, its two callers and the texts beside it fit one build session.

Explore: done. Read the lint, `head_record_lint`, the launch checks, the pause path, the run report, `plan-coverage.sh`, the build skill and the record of #1689. Ran a prototype of the rules on 144 merged records.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12. #1689 also changes the ledger rules, and D-14 names the overlap.

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
