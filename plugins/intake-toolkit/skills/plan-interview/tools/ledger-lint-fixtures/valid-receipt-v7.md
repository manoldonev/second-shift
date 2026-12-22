# Decision record — PROJ-9999 Fixture receipt for ledger-lint receipt mode, v7

Receipt: v7

## Summary

Fixture. A well-formed v7 receipt in the section order of the receipt template. Each `exempt`, `holds`
and `unchecked` line cites an `intent` row, one per human provenance.

Open regions: OR-1, the order of the historical backfill.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `ticket-sourced` = the operator decided in a linked ticket comment, or the linked parent or sibling ticket states it.

Open region legend: `pause-and-ask` = the build stops and asks.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the small-import criterion needs a failing test | No. The behavior already exists, so its test only keeps it. | user-answered | intent |
| D-2 | Whether the README criterion needs a test | No. It is only docs text. | user-delegated | intent |
| D-3 | Whether the scheduler can run the API tier | No. It needs the running app, per https://example.invalid/tracker/PROJ-9999#comment-7 | ticket-sourced | intent |
| D-4 | DTO validation library | class-validator. run: `grep -c "class-validator" src/dto.ts` → 1 | codebase-derived | fact |
| D-5 | Backfill order for historical records | Parked under OR-1. Owner: the reporter. | deferred | open |

Options weighed:

- D-1: (a) mark it holds — the test keeps the behavior; (b) plan a failing test — no test can fail today. The operator chose (a) because the behavior already exists.
- D-2: (a) exempt it — the review reads the text; (b) test the text — a test cannot prove prose. The agent chose (a) because the criterion is only docs text.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Order of the historical backfill | pause-and-ask |

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: a second import of the same document by one user answers 409 and writes no row
AC-2: exempt — the README's import section is prose (D-2)
AC-3: holds — an import under 50 MB still lands in one row (D-1)
AC-4: unchecked — the black-box API tier needs the running app (D-3)

## Surface Inventory

No user-visible surface — this change renders nothing a user reads.

## Checks

- `bash scripts/import-selftest.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable.

Split: not split. The work fits one PR.

Explore: done. Read the import worker and its DTOs.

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
