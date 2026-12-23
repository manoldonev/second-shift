# Decision record — #1307 The review-lead bench arm cannot run review-lead's plain review, so its rows measure a reduced skill

Receipt: v6

## Summary

The `review-lead-standalone` arm of the code-review bench measures review-lead without its plain review, and nothing says so. This ticket makes that explicit. The arm declares the plain review off, the bench enforces it, and the README and each row of the arm say it.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which form the arm measures | Review-lead with its plain review off. This is the ticket's recommended option (b). The operator's standing answer for this ticket list is "Take the recommended option". | user-delegated | intent |
| D-2 | The switch that the ticket named | It is gone. No switch turns the plain review off inside review-lead. run: `git grep -l RUN_JOINED_REVIEW origin/main` → `CHANGELOG.md`, two files of `docs/plans/`, and `run-pass1-selftest.sh`, which only unsets it | codebase-derived | fact |
| D-3 | How the bench turns it off | The arm's header says `plain-review: off`. For such an arm, `review_once` sets `SECOND_SHIFT_DEV_PIPELINE_ROOT` in the session's environment to a path in the run's scratch dir that does not exist. Review-lead then takes its own skip. The same call finds its format checker, so the format check is skipped too, as it is today. The allowlist does not change. Departs from the ticket's option (b): it named `RUN_JOINED_REVIEW=false`, which no longer exists. | user-delegated | intent |
| D-4 | That the variable works | `plain-review-tools.sh` fails when the override path is missing. run: `SECOND_SHIFT_DEV_PIPELINE_ROOT=/missing bash plugins/review-toolkit/scripts/plain-review-tools.sh` → `the dev-pipeline plugin is not installed`, exit 1 | codebase-derived | fact |
| D-5 | Any other value of the header key | `parse_arm` stops with a message that names the arm. The bench neither grants the plain review nor scans its session, so `on` would be a false claim. | user-delegated | intent |
| D-6 | What a row records | `plain-review=off`, directly after `src=`. The key has this name because "blind" already means no network in this bench. An arm with no `plain-review` header prints no such field. Rows already in `changelog.md` do not change. | user-delegated | intent |
| D-7 | A rescored row | The bench stores the form with the arm's results, also in the file it writes before the judge runs. `--rescore` prints the stored form, whatever the arm file says now. When the file has none and the arm declares the header, the row says `plain-review=unrecorded`. Otherwise it prints no field. | user-delegated | intent |
| D-8 | What the README says | It lists the header key and the row field. It says that this arm measures review-lead without its plain review, in the arm list and where it says that a PR to review-lead can measure itself. It names the `review-lead` arm of `review-replay-eval` for the joined review. | user-delegated | intent |
| D-9 | The kit that measures the joined review | It exists already, and it counts whether the blind step ran. run: `grep -n '"steps": {"blind"' plugins/review-toolkit/evals/review-replay-eval/replay.py` → one hit, in `lead_evidence` | codebase-derived | fact |
| D-10 | The proof | A new case in `bench-arms-selftest.sh` runs the bench's own `main` with a fake `claude` on the `PATH`. The fake calls the real `plain-review-tools.sh`. The build starts no real session, no replay and no bench run. PM-1 holds what only a real run shows. | user-delegated | intent |

Options weighed:

- D-1: (a) grant the plain review and scan its session too — it measures the shipped skill, but it widens what a blind session may start, and only a paid run proves it; (b) declare it off — each row is honest at no cost, but the arm measures the lead half only. The agent chose (b) because the ticket recommends it and the replay kit already measures the joined review.
- D-3: (a) the environment variable, "No new mechanism" in the skill — it uses the override that `plain-review-tools.sh` already reads, and it holds under any permission; (b) one sentence in the arm's prompt — nothing enforces it, and the arm says to run the skill as written; (c) a new switch in review-lead — the operator retired that switch in an earlier ticket, and #1341 edits the file now. The agent chose (a) because it enforces the choice with no product change.
- D-5: (a) refuse — a typo fails in CI, where the selftest loads every arm; (b) print any value — a row could claim a form that did not run. The agent chose (a) because a false row is the defect of this ticket.
- D-6: (a) a field only for an arm that declares it — other rows keep their shape; (b) a field on every row — it says nothing for an arm that does not run review-lead. The agent chose (a) because it is the smaller change.
- D-7: (a) the stored form, else `unrecorded` — it states what is known; (b) the arm file's value today — an old results file would claim a form that nobody enforced. The agent chose (a) because a stored `src=` is also kept over the arm file's value.
- D-8: (a) README only — it is the text that AC-1 names; (b) `docs/testing.md` too — it names no arm of review-lead, and #1616 edits it now. The agent chose (a) because nothing there is false.
- D-10: (a) the bench's `main` with a fake `claude` — it covers the environment, the row and the rescore with no model call; (b) unit calls of each function — it would miss the wiring between them. The agent chose (a) because one case covers both criteria.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: in the session that the bench starts for the shipped `review-lead-standalone` arm, the real `plain-review-tools.sh` exits 1, and in the `plain` arm's session it exits 0
AC-2: the arm's row carries `plain-review=off`, a rescored row carries the stored form or `plain-review=unrecorded`, and a row of the `plain` arm has no such field

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The arm's changelog row and printed row | decided (D-6) |
| S-2 | A rescored row | decided (D-7) |
| S-3 | The message for a wrong header value | decided (D-5) |
| S-4 | The bench README | decided (D-8) |
| S-5 | The report of the review-lead session | out-of-scope — the skill's own skip text does not change, and the bench does not score it. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket. This intake replaced its open choice with the decision, made both criteria exact and added PM-1. spec-reviewer: two blockers, the retired switch and the open choice. D-1 to D-3 settle them. implementability-probe: both criteria covered, none blocks the build. Its one guess-point is in D-7.

Split: not triggered. One deliverable in one directory.

Explore: done. Read the bench, its selftest and README, the plain review part of review-lead, `plain-review-tools.sh`, and the review-lead arm of the replay kit. Built the change in a scratch copy and ran it with a fake `claude`. Compared the files with the records of #1341, #1616, #1611, #1617, #995 and #1019. No file is shared.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 is new. It holds the part that only a real session shows.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
