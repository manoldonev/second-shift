# Decision record — #1242 Two documents state different rules for when the code-review bench runs

Receipt: v6

## Summary

`docs/testing.md` takes the rule of `docs/releasing.md`: a bench run is needed before the review model default or the tier table moves. A change to a reviewer prompt needs none, and no release check is added. `bench.py` records "unresolved" when the CLI reports no model usage, and its family gate refuses when it has nothing to compare. The model-identity guard sees an alias before a backtick, and the bench README stops writing one.

Open regions: none.

Provenance legend: `user-answered` = the operator decided. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which rule binds | The one in `docs/releasing.md`. A run is needed before `REVIEW_MODEL_DEFAULT` or the tier table moves. A new model alone needs no bench row, so the bold lead of that rule names only the model default change. The rest of the rule keeps its text. `docs/testing.md` points to that rule. It says that review changes ship as built, and that the operator starts a replay for a new model or a batch of changes. The operator was asked: "may I drop the release check and require a benchmark run only before the default review model or the model table changes?" and answered yes (2026-12-24). Departs from the ticket's open question: it recommended a row after each change to a reviewer prompt, review-lead or the lead-pass checklist. | user-answered | intent |
| D-2 | Whether a release check reads the bench rows | No. It would block most releases on a run that the operator decided not to make for each change (#1447, #1565, #1610). The operator was asked: "may I drop the release check and require a benchmark run only before the default review model or the model table changes?" and answered yes (2026-12-24). Departs from AC-2: the ticket asked for a check on the release PR that compares the newest bench row with the newest change to the named files. AC-2 is retired. | user-answered | intent |
| D-3 | What is recorded when the CLI reports no model usage | The word `unresolved`, for an alias and for a pinned id. This holds for the reviewer and the judge, and for the two places in `report_arm` where the row falls back to the requested model. A row with both kinds of session shows both, as in `<id>+unresolved`. With model usage, the recorded id is always one that the CLI reported: the requested id or its one match, else the reported id with the highest `costUSD`, because the usage includes subagents and `inputTokens` leaves out cache reads. The requested id is never recorded when the usage does not hold it. A judge verdict with an unresolved model is used but not cached, so that a later run can resolve it. A value that an older results file or cache holds stays as it is. Changed in build: a pinned id that the usage did not name was recorded as if it had run, and AC-3 compares resolved ids only. | user-delegated | intent |
| D-4 | What the family gate does with an unresolved model | It ignores `unresolved` and compares the resolved ids. Inputs: the resolved reviewer ids of the arm (required), the resolved ids of the judge sessions that scored the arm (required; the ids of the calibration when the arm has no comment to judge), `--allow-same-family` (optional). The gate runs after the arm is judged, and `judge=` names the same ids. The same check also runs before the arm is judged, on the reviewer ids and the resolved judge ids of the calibration. There it refuses the same family, and a reviewer side with no resolved id. It does not refuse an unresolved judge there, because the arm's own judge sessions can still resolve it. Outputs: the row is written as today. An arm with no `ok` run still gets its row. Errors: exit 1, with a message that names the side, when the arm has an `ok` run and one side has no resolved id. Exit 1 on the same family, as today. `--allow-same-family` lifts both. The bench README says this. Changed in build: a judge id cached at calibration passed the gate for an arm whose own judge sessions had no resolved id, which AC-3 refuses, and a gate only after the judging bills the judge calls of an arm that the known ids already refuse, so a refactor moves the check into `check_families`, which runs twice. | user-delegated | intent |
| D-5 | Whether an alias is allowed | The operator may pass one in the environment. No file under `evals/` writes one in a model position. The README line that recommends a reviewer for a decision row names the model in words. | user-delegated | intent |
| D-6 | What the model-identity guard matches | A backtick also ends an alias, in the flag form and in the `*MODEL=` form. Inputs: a root directory (optional). Outputs: exit 0 and one line with the file count. Errors: exit 1 with each hit, now also for an alias before a backtick. Exit 2 on an empty scan or a bad root, as today. | user-delegated | intent |
| D-7 | Other sentences that say that a PR runs the bench | Two change with the rule: "the cheap check a PR runs" in `docs/testing.md`, and "the cheap before/after check a PR to review-lead runs" in the bench README. The release checklist line in `scripts/derive-release.sh` already states the rule, and its label now names only the model default change. Changed in build: the label still said "or new model", the trigger that D-1 removes. | user-delegated | intent |
| D-8 | A test for AC-1 | None. The change is text in documents only, and the repo forbids tests that check that a text contains words. The operator allowed it for such text: "Delegate wording-only skips", with each one listed in the report. | user-delegated | intent |
| D-9 | Whether the alias defect is live | Yes. run: `bench.resolved_model({}, "opus")` → `opus` | codebase-derived | fact |
| D-10 | Whether `unresolved` alone would weaken the gate | Yes. Today `family("opus")` is `opus`, so an alias of the judge's family is refused. `unresolved` equals no family. A scratch copy with D-3 and D-4 refused a fake arm without usage. run: `bench.py --arm plain` → `cannot compare families: the CLI named no model for the reviewer` | codebase-derived | fact |
| D-11 | Files that the backtick change turns red | One line, in the bench README. A scratch copy had the changed regex. run: `bash scripts/check-eval-model-identity.sh` → 1 hit, `REVIEWER_MODEL=opus` in `code-review-bench-eval/README.md` | codebase-derived | fact |
| D-12 | Whether the replay eval shares the alias defect | No. It lists only the ids that the CLI reported. run: `grep -n modelUsage replay.py` → `models=sorted({m for j in results for m in (j.get("modelUsage") or {})})`, with no fallback to the requested model | codebase-derived | fact |

Options weighed:

- D-1: (a) the rule of the release checklist — a prompt change ships without a bench row; (b) a row after each prompt change, as the ticket recommended — a paid run for most releases, which the operator decided against. The operator chose (a). The agent recommended it because the operator measures review changes once, in a batch. The lead changes because "A new Claude model" reads wider than the condition after it.
- D-2: (a) No new mechanism: the checklist line in the release PR body — nothing enforces it; (b) the release check of the ticket — it blocks a release until somebody pays for a run; (c) a check for the narrow rule only — a script and a selftest for a change that is rare and that a person makes on purpose. The operator chose (a). The agent recommended it because no present need asks for a check.
- D-3: (a) `unresolved` without usage, and the reported id when the usage names only another model — a pinned id that did not run loses its name in the row; (b) `unresolved` in both cases — the gate then ignores a run that is known to have used the judge's family; (c) keep the pinned id when the usage does not hold it — the row then claims an id that the CLI never confirmed. The build chose (a) because it records only what the CLI reported and hides nothing from the gate. Which reported id, when the requested one is absent: (d) the one with the highest cost, as `plugins/dev-pipeline/tools/verdict-join.sh:122` picks it; (e) the one with the most input tokens — a subagent on a small model can win over a review that reads from the cache. The build chose (d). A requested id that the usage holds still wins over a costlier subagent, because the arm asked for it and it ran.
- D-4: (a) one gate after the arm is judged, on the ids of its own judge sessions — a refused arm has spent its judge calls, and they do not help a corrected run, because the cache key holds the judge model; (b) No new mechanism: one gate before, on the calibration ids, as at `plugins/review-toolkit/evals/code-review-bench-eval/bench.py:452` of the record commit — a cached id hides unresolved judge sessions; (c) one check, called before and after — a refusal that the known ids decide costs no judge call, and the arm's own judge ids are still checked. The build chose (c) because (a) wastes paid calls and (b) does not meet AC-3.
- D-5: (a) allowed in the environment, never written in the tree — the README names the model in words; (b) allowed in the README too — the guard needs an exemption. The agent chose (a) because the guard's selftest already rejects the same line without backticks.
- D-6: (a) the regex sees the backtick — one more selftest case; (b) change only the README — the next such line passes unseen. The agent chose (a) because the blind spot is the defect that the ticket names.
- D-7: (a) change both sentences and the label of the release checklist line — three more lines; (b) change only the two sentences — the label still suggests a run for a new model; (c) leave all three — the text also still tells a PR to run the bench. The build chose (a) because AC-1 asks for one rule.
- D-8: (a) no test — only the review reads the text; (b) a test that greps the text — the `writing-tests` skill forbids it. The agent chose (a) because no script changes for AC-1.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-3 AC-4

AC-1: exempt — text in documents only, and no script changes (D-8)
AC-3: an arm whose session reports no model usage is refused by the family gate, and with `--allow-same-family` its row says `model=unresolved`
AC-4: the guard exits 1 on a README line that holds an alias assignment between backticks, and exits 0 on the real tree

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `model=` and `judge=` fields of a bench row | decided (D-3) |
| S-2 | The family gate of `bench.py` and its exit code | contract (D-4) |
| S-3 | The model-identity guard and its exit codes | contract (D-6) |
| S-4 | The bench rule in `docs/testing.md` and `docs/releasing.md` | decided (D-1) |
| S-5 | The bench README | decided (D-5) |
| S-6 | The release PR checklist | decided (D-7) |
| S-7 | Verdicts that the judge cache holds from earlier runs | out-of-scope — they are local files of the operator, and they keep what they recorded. |

## Checks

- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket, amended where it was stale. spec-reviewer: blocked, on AC-2 only, which D-2 retires. Its gaps are settled in D-3 to D-7. implementability-probe: one round, no blocking guess-point. Its two open points are settled in D-1 (the lead of the rule) and D-3 (the judge cache).

Split: not triggered. One small deliverable.

Explore: done. Read the two documents, the bench and its selftest, the guard and its selftest, the replay eval, the release script, and #1447, #1565 and #1610. The changes to `bench.py` and the guard were tried in a scratch copy with a fake `claude`, and no model was called.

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
