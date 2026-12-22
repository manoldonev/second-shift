# Decision record — #1271 The no-archeology lint does not read prompt and skill markdown, where ticket ids and origin stories remain

Receipt: v6

## Summary

`scripts/check-no-archeology.sh` also reads the plugins' markdown, the config schema and the workflow templates. Five lines lose a ticket id, and four origin stories go. The lines that state an id format stay, each file under a `data` row. No instruction in a prompt changes.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the lint reads in addition | `plugins/**/*.md`, `schema/*.json` and `.yml` files under a plugin's `templates/` directory. It reads the whole file, not only the schema's descriptions. Departs from AC-1: the ticket named only `plugins/**/*.md` and the schema descriptions; the row adds the workflow templates, which the ticket's notes put first. | user-delegated | intent |
| D-2 | What the lint excludes | Only markdown whose path under `plugins/` has a directory named `evals`, `examples`, `fixtures` or `*-fixtures`. A `.sh`, `.mjs` or `.py` file in such a directory is still read, as today. | user-delegated | intent |
| D-3 | The lines with an id that stay | They keep their text. Each file gets one `data` row whose reason says what the ids are. None is reworded to a placeholder, because that would change a prompt. | user-delegated | intent |
| D-4 | The files that need a `data` row, with counts | `design-faithful-reviewer.md` 1, `design-faithful/SKILL.md` 1, `figma-faithful/SKILL.md` 1, `frame-compare/SKILL.md` 1, `implementability-probe.md` 4, `intake/receipt.md` 2, `interviewing-baseline/SKILL.md` 5, `scope-completeness-reviewer.md` 2, `review-lead/SKILL.md` 3. The build recounts with `--list` on its own base. A scratch clone of 53e74334 got the D-1 and D-2 scope, the D-5 and D-6 edits and these nine rows. run: `bash scripts/check-no-archeology.sh` → 279 file(s) checked, rc 0 | codebase-derived | fact |
| D-5 | The five lines that lose an id | In the schema and the template, only the parenthesis with the id goes. In the tracker README, the clause about the deleted `SKILL.md` goes with `Since #348`. The statement stays that the script which enforces a rule is its contract. In `scope-completeness-reviewer.md`, the sentence about past markers goes. The instruction to put markers on both copies stays. Departs from AC-2: the ticket named only markdown under `plugins/`; the row adds the schema and the template. | user-delegated | intent |
| D-6 | The origin stories without an id | `split.md`: "This cross-ticket review runs here, on the **same map** from Step 3 — it dispatches nothing." reviewer-baseline: the paragraph becomes "How you reach for tools when gathering evidence. It sets the standard your review is held to." The schema: the two parentheses that the ticket quotes go. Departs from AC-3: the ticket named two stories by line number; the row adds the two in the schema and names each by its text. | user-delegated | intent |
| D-7 | The rest of the Tool Discipline section | Unchanged. The condition about `Grep` and `Glob`, and the sentence on batching, tell the reviewer how to act. | user-delegated | intent |
| D-8 | Other origin stories without an id | Not searched for and not swept. The build does not widen the list. | user-delegated | intent |
| D-9 | Texts that state the lint's scope | The build updates the header comment of the lint, the sentence on the lint in `CLAUDE.md` (the operator allowed that one sentence: "Yes, that sentence"; nothing else in the file changes), the header of the baseline file where it needs it, and the title of selftest case `(s2)`, which says that json is out of scope. | user-delegated | intent |
| D-10 | The selftest's own row in the baseline | Its count rises by the lines the new cases add. The row is `data`, for the lint's own fixtures. No other existing row rises. | user-delegated | intent |
| D-11 | Checks that copy or hash an edited text | None breaks. No checked-in file holds a hash of an edited prompt, and no edit is inside a lockstep block. The scratch clone of D-4 held every edit. run: `bash scripts/check-lockstep-pairs.sh` → 34 anchors checked, 0 failed. run: `git grep -ln 'not a dispatch-time nudge\|reviewer. used to run' -- ':!CHANGELOG.md'` → only the two edited files | codebase-derived | fact |
| D-12 | How AC-3 and AC-4 are proven | Both are exempt from a test. They are instruction text and the text of the PR body, and the review reads them. The operator answered for the later tickets of this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-13 | Order against other tickets | Build after #1216, which edits `review-lead/SKILL.md`, and after #1316, which edits `split.md`. Do not run beside #1270, which edits the same baseline. No shared file with #1189, #1212, #1286, #1302, #1312 or #1591. A pull request that merges after this one must carry no ticket id in plugin markdown. | user-delegated | intent |
| D-14 | The lint's command-line interface | Unchanged but for the files it reads. Inputs: `--list` (optional), a repo root (optional). Outputs: a summary line, or one line per violation on stderr. Errors: the exit code is the number of violations, capped at 100. | user-delegated | intent |
| D-15 | What the AC-4 list in the PR body holds | The old and new text of each paragraph that lost a story: `split.md`, reviewer-baseline, the tracker README and the comment in `scope-completeness-reviewer.md`. It says that no instruction changed, or names the one that did. | user-delegated | intent |

Options weighed:

- D-1: (a) markdown, schema and workflow templates — every file the ticket sweeps is also checked, for one more pattern; (b) markdown and schema only, as AC-1 said — the id in the template could come back unseen. user-delegated chose (a) because an unchecked sweep regresses.
- D-2: (a) exclude markdown only, by directory name — scripts under `evals/` stay checked; (b) exclude the directories for every file type — the lint would stop reading scripts it reads today; (c) exclude only fixtures inside `evals/` — recorded results would need rows, and no consumer session loads them. user-delegated chose (a) because AC-1 asks for eval data to be excluded, and nothing checked today is lost.
- D-3: (a) `data` rows — nine rows, and no prompt text changes; (b) reword to `D-n` and `AC-n` — fewer rows, but examples lose the concrete form that a model copies. user-delegated chose (a) because the ticket forbids rewording an instruction.
- D-5: (a) remove the story with its id — the sentence stays readable; (b) remove only the id — "Since the implementation is the contract" and "until, with no counterpart" do not read. user-delegated chose (a) because a story is archeology too.
- D-6: (a) the two stories of AC-3 and the two in the schema — the schema is what the ticket's notes put first; (b) only the two of AC-3 — the build edits the same schema file and leaves two stories in it. user-delegated chose (a) because it costs two deletions.
- D-7: (a) leave it — no instruction is at risk; (b) trim the parenthesis on the harness — it also tells a reviewer when batched search is right. user-delegated chose (a) because the ticket names only the opening.
- D-8: (a) leave them — the ticket stays one small change; (b) read every prompt file for stories — a judgment over about 80 files, with a risk to prompts. user-delegated chose (a) because the ticket names its stories.
- D-9: (a) update all of them — no text states a false scope; (b) only the lint header — `CLAUDE.md` would list an incomplete scope. user-delegated chose (a) because every session loads `CLAUDE.md`.
- D-10: (a) raise the row — the fixtures must hold ids to test the lint; (b) build the ids from parts to hide them — harder to read for no gain. user-delegated chose (a) because the row exists for this.
- D-12: (a) exempt — the review reads the sentences; (b) a test that greps the prompts — the `writing-tests` skill forbids it. user-delegated chose (a) because the operator delegated wording-only skips.
- D-13: (a) after #1216 and #1316, and not beside #1270 — no conflict, and it costs only order; (b) at any time — two builds edit one file. user-delegated chose (a) because the shared files make a conflict likely.
- D-14: (a) keep the interface — CI and the selftest call it as it is; (b) a flag for the prompt files — a mode that no caller passes. user-delegated chose (a) because one scope is simpler.
- D-15: (a) list each paragraph that lost a story — the reviewer can compare the meaning; (b) write "none", because no instruction changes — the reviewer must find the rewrites alone. user-delegated chose (a) because AC-4 exists so that a prompt edit is seen.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: an issue number in a plugin's skill markdown, in a `schema/*.json` file and in a workflow template each makes the lint fail; the same text in markdown under `evals/`, `examples/`, `fixtures/` and `*-fixtures/` does not; a script under `evals/` with an id still fails
AC-2: the widened lint passes on the repo itself, so every prompt, schema or template line with an id is under a baseline row
AC-3: exempt — instruction text and descriptions only; the review compares them with the quotes in the ticket (D-12)
AC-4: exempt — the text of the PR body; the review reads it (D-12)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `scripts/check-no-archeology.sh` as a command | contract (D-14) |
| S-2 | `scripts/no-archeology-baseline.tsv` rows | decided (D-4) |
| S-3 | Schema descriptions an editor shows | decided (D-5) |
| S-4 | The unclaim workflow a consumer receives | decided (D-5) |
| S-5 | Prompt text that a session loads | decided (D-6) |
| S-6 | Copies of the unclaim workflow in consumer repos | out-of-scope — only a comment changes, so no copy needs an update |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended to today's code. spec-reviewer: no blockers, 8 warnings. All are answered by rows or by the amended body. implementability-probe: every criterion covered, and one guess-point, now D-15.

Split: not split. Five id lines, four stories, nine rows and one lint change fit one build session.

Explore: done. Ran the lint's own pattern over the plugins, the schema and the templates. Applied the whole change on a scratch clone, where the lint and the lockstep check pass.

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
