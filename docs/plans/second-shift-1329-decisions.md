# Decision record — #1329 review-lead's Suggestions section has no severity that feeds it

Receipt: v6

## Summary

`performance-reviewer` can show that a cost risk named by the decision record is small. It reports that at the lowest severity, and review-lead then leaves it out of the report. After this change the reviewer names an exact severity, and review-lead's rules say what the report does with it. Only instruction text of review-toolkit changes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose it. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the report shows a small bound that the dispatched reviewer found for a record-named cost risk | "note" (2026-12-23): one `## Notes` line, and the verdict does not change. Departs from the ticket's recommended option: it was a non-blocking Suggestion carried as `minor`. | user-answered | intent |
| D-2 | What `performance-reviewer.md` says | "A Record-Named Cost Risk" names the exact severity value `nit`. The finding has confidence 80 or above, and its description starts with the `D-n` or `OR-n` id. The rest of the section stays. | user-delegated | intent |
| D-3 | What `review-lead/SKILL.md` says | The exception in Step 2 for a `nit` that holds a measured time also covers the small bound of a record-named cost risk. Step 3 says that such a `nit` becomes one `## Notes` line with the bound and the citation that proves it. It is not a finding and does not change the verdict. The two texts in the same file that name the measured result, before Step 1 and in the list of `## Notes` lines, also name this one. | user-delegated | intent |
| D-4 | The two texts that #1341 left behind | They go into this build, but only if it edits `review-lead/SKILL.md`. Process step 6 and the paragraph "Void applies to the selected subagents" say that performance goes to its reviewer when that one is dispatched. No other mention of the four dimensions changes. | user-delegated | intent |
| D-5 | Which files change | `plugins/review-toolkit/agents/performance-reviewer.md` and `plugins/review-toolkit/skills/review-lead/SKILL.md`. `lead-pass-checklist.md` already says the right thing and is not edited. `reviewer-baseline/SKILL.md` and each LOCKSTEP block are not edited. | user-delegated | intent |
| D-6 | Criteria without a test | AC-1 to AC-4 are exempt. The change is only instruction text. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-7 | Commit verb and trailer | `fix(review-toolkit):` in the PR title, a `Changelog:` line and `Migration: none.` | user-delegated | intent |
| D-8 | Whether the Suggestions section still exists | No. #1215 removed it, and the checker refuses it. run: `git grep -cF 'There is no Strengths, Suggestions' origin/main -- plugins/review-toolkit/skills/review-lead/SKILL.md` → 1; `git grep -cF 'a Suggestions section, a Verdicts section' origin/main -- plugins/dev-pipeline/tools/verdict-check-selftest.sh` → 1 | codebase-derived | fact |
| D-9 | Whether the seat's small bound is still lost | Yes. The seat still says "at the lowest severity", and the only exception for a `nit` needs a measured time. run: `git grep -cF 'at the lowest severity' origin/main -- plugins/review-toolkit/agents/performance-reviewer.md` → 1; ``git grep -cF 'A `nit` that holds a measured time' origin/main -- plugins/review-toolkit/skills/review-lead/SKILL.md`` → 1 | codebase-derived | fact |
| D-10 | What the checklist says today | A small bound goes in one `## Notes` line, for the lead pass and for the dispatched seat. run: ``git grep -cF 'is still stated — in one `## Notes` line' origin/main -- plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md`` → 1; `git grep -cF 'dispatched seat) states the worst-case bound' origin/main -- plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) one `## Notes` line — the lead pass and a small measured time already use it; (b) `minor`, a `[note]` in `## Findings` — the verdict becomes `needs-work` for a cost that was shown to be small; (c) bring the Suggestions section back — it reverses the decision in #1215; (d) change nothing and close the ticket — the report stays silent about the risk. The operator chose (a).
- D-2: (a) an exact value with the row id in front — review-lead can tell this `nit` from a pre-existing one; (b) an exact value alone — review-lead must guess which `nit` it is. The agent chose (a) because review-lead leaves out every other `nit`.
- D-3: (a) No new mechanism: widen the exception that #1341 added — a few sentences in one file; (b) a new severity value or section — it changes the schema and the checker. The agent chose (a) because the report already has a place for this line.
- D-4: (a) fix both texts here — two short clauses in a file that this build opens anyway; (b) a ticket of its own — one more build for two clauses. The agent chose (a) because the calling session asked for it on this condition.
- D-5: (a) two instruction files — no overlap with the running builds; (b) also the severity table of the baseline — a running build edits that file, and the table is right. The agent chose (a) because the exception belongs to review-lead.
- D-6: (a) exempt all four — no test of prose; (b) search the text for words — the test rules of this repo exclude it. The agent chose (a) because the operator delegated this kind.
- D-7: (a) `fix` with a changelog line — tells consumers that the report changes; (b) `docs` with `Changelog: none` — hides it. The agent chose (a) because both derive a patch and (a) says more.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — only instruction text of an agent (D-6)
AC-2: exempt — only instruction text of a skill (D-6)
AC-3: exempt — only instruction text of a skill (D-6)
AC-4: exempt — only instruction text of a skill (D-6)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The report line for a small bound from the seat | decided (D-1) |
| S-2 | The seat's result for a record-named cost risk | decided (D-2) |
| S-3 | The lead-pass texts in Process step 6 and the void rule | decided (D-4) |
| S-4 | The report line for a small measured time | out-of-scope — it stays as it is. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a thin bug ticket, checked against main at `5c340bce`. The body now states today's defect, the operator's answer and AC ids. No spec-reviewer, because the input is a bug report. implementability-probe: one round. It named one open question, which the operator then answered (D-1). Its guess-point on two more texts in `SKILL.md` is in D-3, and its note on AC-4 is in D-4.

Split: not triggered. One deliverable, in two files.

Explore: done. Read the performance reviewer, the reviewer baseline, review-lead with its checklist, and the records of #1215 and #1341.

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
