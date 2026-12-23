# Decision record — #1333 reviewer-baseline's Output Mode bullets name fields the intake schema does not have

Receipt: v6

## Summary

The shared reviewer baseline tells each reviewer how to fill its result block. Those rules fit code review only. After this change they say so, and an intake reviewer follows the fields that its dispatch prompt names. An intake reviewer leaves out findings below the confidence threshold. No script and no schema changes.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the sub-threshold findings of an intake reviewer go | They are left out. This is option (a), which the ticket recommends. The intake schema does not change. Today its dispatch prompt names no field for them. | user-delegated | intent |
| D-2 | Which text changes in "Output Mode" | The mapping list, all three bullets, says that it is for a `code-review.mjs` dispatch. One sentence after it covers `intake-review.mjs`: fill the fields that the dispatch prompt names, and leave out findings below the threshold. The first paragraph and the prose case stay. | user-delegated | intent |
| D-3 | Which text changes outside "Output Mode" | The last sentence of "Suppressed Findings" says `code-review.mjs` dispatch. The same section says that an `intake-review.mjs` dispatch writes no `## Suppressed` section. No other section changes. The severity mapping and "Recording the grounding" already treat intake apart. Step 6 of "Review Process Template" stays, because "Output Mode" governs it. The two plan reviewers of design-toolkit keep their own output rule. | user-delegated | intent |
| D-4 | Whether the intake schema has the field today | No. run: `git grep -cF suppressed origin/main -- plugins/review-toolkit/workflows/intake-review.mjs` → no match; `git grep -nF 'suppressed: {' origin/main -- plugins/review-toolkit/workflows/code-review.mjs` → one line | codebase-derived | fact |
| D-5 | Which intake agents load the baseline | Only spec-reviewer. codebase-explorer and the two lens agents state that they do not. run: `git grep -l baseline-non-adoption origin/main -- plugins/review-toolkit/agents` → `codebase-explorer.md`, `intake-lens-writer.md`, `intake-lens.md` | codebase-derived | fact |
| D-6 | Criteria without a test | AC-1 and AC-2 are exempt. The change is only instruction text. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-7 | Order | The build starts after #1341 is merged. Both edit `plugins/review-toolkit/skills/reviewer-baseline/SKILL.md`. The build reads the section text again on the new main. #1341 changes the grounding rules and "Tool Discipline", not the sections of D-2 and D-3. | user-delegated | intent |
| D-8 | Commit verb and trailer | `fix(review-toolkit):` in the PR title, a `Changelog:` line and `Migration: none.` | user-delegated | intent |

Options weighed:

- D-1: (a) leave them out — the intake session sees no more than today; (b) add a `suppressed` field to the intake schema — a new field that no reader needs yet. The agent chose (a) because the ticket recommends it and no mechanism is added.
- D-2: (a) one scope on the list and one sentence for intake — short, and the fields stay in the dispatch prompt; (b) a second list with the intake fields — a copy that can go stale. The agent chose (a) because the prompt already names the fields.
- D-3: (a) also fix "Suppressed Findings" — it repeats the same rule; (b) change only "Output Mode" — the two sections contradict each other. The agent chose (a) because (b) leaves the defect in place.
- D-6: (a) exempt both — no test of prose; (b) search the text for words — the test rules of this repo exclude it. The agent chose (a) because the operator delegated this kind.
- D-7: (a) wait for #1341 — no merge conflict; (b) build now — two open builds edit one file. The agent chose (a) because the operator's rule for this batch is no shared file.
- D-8: (a) `fix` with a changelog line — tells consumers that the reviewer's output changes; (b) `docs` with `Changelog: none` — hides it. The agent chose (a) because both derive a patch and (a) says more.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: exempt — only instruction text of a skill (D-6)
AC-2: exempt — only instruction text of a skill (D-6)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The result block of an intake reviewer | decided (D-1) |
| S-2 | The mapping rules in "Output Mode" | decided (D-2) |
| S-3 | The rules in "Suppressed Findings" | decided (D-3) |
| S-4 | The result block of a code reviewer | out-of-scope — its rules stay the same. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. The body now states the chosen option and has AC ids. spec-reviewer: no blocker and no warning. Its note on the third bullet is in D-2. implementability-probe: one round, both criteria covered, no blocking guess-point. Its guess-point on the plan reviewers and its note on step 6 are in D-3.

Split: not triggered. One deliverable, in one file.

Explore: done. Read the reviewer baseline, both workflow scripts, the agents that load the baseline, and the open branch of #1341.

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
