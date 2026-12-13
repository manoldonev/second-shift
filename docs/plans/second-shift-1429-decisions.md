# Decision record — #1429 Intake adopts the ticket's architecture as settled, and no stage checks what a caller gets on a retry after each failure

Receipt: v6

## Summary

Intake asks about four kinds of architecture that a ticket states, such as what starts a workflow, even when the ticket says it is decided. For each route that calls an external system or takes a lease, the record says what a retry gets after each failure. Intake checks those answers last, so that a 502 that invites a retry never sits beside a refused retry. The change is skill text in intake-toolkit.

Open regions: OR-1, small details of the two rules. Default: the narrow reading.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which ticket-stated architecture becomes a question | Four kinds: what starts the work, sync or async, which process runs it, and one route that does two jobs. Each question shows at least one shape that the ticket did not choose. Departs from AC-1: the ticket said every architectural choice. | user-answered | intent |
| D-2 | What lets intake skip that question | Nothing. The question names the existing pattern, the ADR or the decision that the ticket states. The "Never re-ask" and "Explore first" rules gain this exception. From: F-26. Departs from AC-1: the ticket skipped the question when an ADR or a repo pattern binds the choice. | user-answered | intent |
| D-3 | Where the answers to a retry go | In the `Errors:` sentence of the route's contract row. Each failure states its status code, the stored state, and what the same request gets when it is sent again, inside and outside a lease. No new section and no new lint rule. Departs from AC-2: the ticket asked for a separate failure matrix in the record. | user-answered | intent |
| D-4 | Which routes owe retry answers | Every route that calls an external system or takes a claim or lease. run: `grep "S7 B" probe/out.txt` (the fan-out's own route) → 502, then 422 on each retry, with no lease. From: F-15 | user-answered | intent |
| D-5 | When intake checks the answers for a clash | Last, on the finished record, after the probe's answers are in and before the lint. A status that invites a retry beside a retry that is refused becomes a question to the operator. | user-answered | intent |
| D-6 | What the lane review needs | No change. It already scores every row of the record, and a violated row is a blocker. run: `grep -c "Score EVERY row" plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-7 | How the replay of AC-5 is judged | By PM-1, which the operator runs after the merge, on the ticket text from before its intake. Departs from AC-5: the ticket made the replay an acceptance criterion. | user-answered | intent |
| D-8 | How AC-1 to AC-4 are tested | No test. They are instructions for Claude in skill text. PM-1 shows whether they work. | user-answered | intent |
| D-10 | An answer the operator gave earlier in an intake | It counts as asked. An answer to an intake question, in the parent, an earlier slice or a ticket comment, is kept. Only what the ticket itself states is asked. | user-answered | intent |
| D-11 | Which refused retry is a clash | A retry that is refused although the work was not done. A retry that truthfully says the work is done is not a clash. Departs from AC-3: the ticket flagged every retry that the stored state refuses. | user-answered | intent |
| D-9 | Small details of the two rules | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. run: `grep -n "misses the 0.90 gate" plugins/intake-toolkit/evals/decision-questions-eval/BASELINE.md` → 36. From: F-11, F-17, F-18, F-21 | deferred | open |

Options weighed:

- D-1: (a) the four kinds — a few extra questions on tickets that state one; (b) every architectural choice — long interviews, and more tickets sent to Split; (c) no new rule — today's text missed the trigger on the consumer ticket. The operator chose (a) because it covers the case and keeps interviews short.
- D-2: (a) only an ADR or a written rule skips it — a pattern in the code is still asked; (b) an existing pattern skips it too — one example can let a wrong trigger through; (c) nothing skips it — choices that the repo wrote down are asked again. The operator chose (c), with the pattern or the ticket's decision named in the question, because wrong architecture is hard and costly to fix later.
- D-3: (a) No new mechanism: the `Errors:` sentence of the contract row (`interviewing-baseline/SKILL.md:216`) — loses a table that is easy to scan; (b) a new table section — a new record version, lint code and a review step; (c) a linked file — the build does not get it. The operator chose (a) because the review already scores that row.
- D-4: (a) any external call or lease — one short phrase on routes where a retry just runs again; (b) only a claim or lease — misses a route whose retry fails with no lease. The operator chose (a) because it covers that route.
- D-5: (a) last, on the finished record — a short extra read; (b) during the interview — misses answers added later; (c) in the cold-read check — it runs before its own questions are answered. The operator chose (a) because the consumer ticket's 502 answer was added after the last check.
- D-10: (a) an earlier answer counts — nothing is asked twice; (b) ask each time — each slice and restart repeats the question. The operator chose (a).
- D-11: (a) only when nothing was done — fewer false alarms; (b) any refused retry — also flags correct answers, such as a repeated 429. The operator chose (a).
- D-7: (a) a check after the merge — the PR merges before the result is known; (b) a replay before the merge — the PR waits for long model runs; (c) an eval case — a new fixture that tests only the questions. The operator chose (a), the form that #1397 used.
- D-8: (a) exempt, and the replay proves them — a weak rule shows only in the replay; (b) an eval case — a new anonymized ticket that the operator runs and pays for. The operator chose (a) because no script can prove skill text.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Small details of the two rules | reversible-default-and-flag |

OR-1 default, chosen by the intake. Reversing any of these costs a sentence in the skill:

- The answers cover HTTP routes. A worker, an event handler or a command-line tool does not owe them.
- A route owes the answers even when its only caller ships in the same ticket. It then counts as a contract surface.
- The architecture question and the clash check apply to intake only. A plan-mode interview is unchanged, except for the wording of `Errors:`.
- A repeat after a success is listed like a failure: the row says whether it runs again or is refused.
- A response invites a retry when it is 429, 502, 503 or 504, when its text says to try again, or when no answer came.
- In PM-1, a missed result on the consumer ticket is run twice more. It passes when two of the three runs pass.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — skill text that tells Claude what to ask, and PM-1 shows whether it does
AC-2: exempt — skill text that tells Claude what a row states, and PM-1 shows whether it does
AC-3: exempt — skill text that tells Claude when to check, and PM-1 shows whether it does
AC-4: exempt — the lane review already scores every row, and this change adds no code to it

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Interview question about a ticket's architecture | decided (D-1) |
| S-2 | The `Errors:` sentence of a route's contract row | decided (D-3) |
| S-3 | Question about a status and retry clash | decided (D-5) |
| S-4 | Lane review verdict | out-of-scope — the review scores the row as it does today (D-6) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, amended in GitHub on the operator's answers. spec-reviewer: needs revision, with no blockers. Its questions for the operator became D-1 to D-5 and D-7. The probe ran on the finished record: D-10 and D-11 came from it, and its other points are in OR-1. The consumer record and ticket behind the issue were read to check its claims.

Split: not split. The two rules edit the same skill text, and neither is a run of its own.

Explore: done. Read plan-interview, interviewing-baseline, interview.md and receipt.md, the review prompt and lint, the decision-questions eval, and the consumer ticket's change history.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: AC-5 moved to PM-1 (D-7)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: record-journey opus 6 · literal-replay opus 6 · matrix-by-hand opus 6 · proof-of-behavior opus 6 · premortem opus 6
Tally: rows added 3 · snapshot claims overturned 0 · questions added 2 (D-2, D-4)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | record-journey | Only D-n rows are scored and only they bind (`run.sh:1298`, `verdict-check.sh:151`). | already-had | already had — D-3, D-6 |
| F-2 | record-journey | A new matrix section with its own ids passes the lint unread (`ledger-lint.sh`). | not material | not material — no new section is added |
| F-3 | record-journey | A matrix that reuses the S-n or D-n id prefix fails the lint (`ledger-lint.sh:724`). | not material | not material — no new section is added |
| F-4 | record-journey | S-n rows are read by no lane script, so binding content sits in a D-n row (`interviewing-baseline/SKILL.md:216`). | already-had | already had — D-3 |
| F-5 | record-journey | The lane does not carry a file that the record only links (`run.sh:2117`). | already-had | already had — D-3 |
| F-6 | record-journey | A record newer than the installed lint is refused before the claim (`run.sh:2028`). | not material | not material — no new receipt version |
| F-7 | literal-replay | AC-1 defines neither an architectural choice nor a requirement (issue #1429). | already-had | already had — D-1 |
| F-8 | literal-replay | AC-1 would ask again four choices that a past ticket records as decided (`second-shift-915-decisions.md:7`). | already-had | already had — D-2 |
| F-9 | literal-replay | Today's rules already question some stated mechanisms, but not the trigger kinds (`plan-interview/SKILL.md:48`). | already-had | already had — D-1 |
| F-10 | literal-replay | Six past tickets would gain zero or one new row from AC-1 (`second-shift-1206-decisions.md:197`). | not material | not material — it shows the rule is cheap |
| F-11 | literal-replay | This repo has no HTTP route, and AC-2 says nothing about a job or a shell call (`interviewing-baseline/SKILL.md:205`). | new | became D-9 |
| F-12 | literal-replay | Extra questions count toward the ten-decision limit that returns a ticket to Split (`interview.md:85`). | already-had | already had — D-1 |
| F-13 | matrix-by-hand | A hand-filled matrix for the ticket's route leaves 13 of 24 cells unstated (probe output). | not material | not material — intake asks for the missing answers |
| F-14 | matrix-by-hand | One failure class has several answers, because they depend on which external call failed (probe output). | already-had | already had — D-3 |
| F-15 | matrix-by-hand | A route with no lease can answer 502 and then refuse every retry (probe output). | new | became D-4 |
| F-16 | matrix-by-hand | A concurrent loser is told already submitted while the winner later fails (probe output). | already-had | already had — D-3 |
| F-17 | matrix-by-hand | A save after a successful save reruns once the lease ends and creates a second object (probe output). | new | became D-9 |
| F-18 | matrix-by-hand | AC-3 does not say which responses invite a retry, for example text that says try again (probe output). | new | became D-9 |
| F-19 | proof-of-behavior | The replay's inputs are in no tracked file, and this repo is public (`git grep already_submitted`). | already-had | already had — D-7 |
| F-20 | proof-of-behavior | The existing eval stops at its questions and forbids a ledger (`decision-questions-eval/case.yaml:24`). | already-had | already had — D-8 |
| F-21 | proof-of-behavior | The last intake rule showed its behavior in 3 of 5 runs (`decision-questions-eval/BASELINE.md:14`). | new | became D-9 |
| F-22 | proof-of-behavior | The verdict check rejects a score for an id that is not a D-n row (`verdict-check.sh:151`). | not material | not material — no new section is added |
| F-23 | proof-of-behavior | A lint fixture can prove AC-3 only if the matrix has a fixed form (`ledger-lint.sh`). | not material | not material — the check is the interviewer's |
| F-24 | proof-of-behavior | The build's allowlist has no `claude` command, so the replay is the operator's (`run.sh:1423`). | already-had | already had — D-7 |
| F-25 | premortem | The earlier mechanism rule merged although its eval missed its gate (`BASELINE.md:36`). | already-had | already had — D-7 |
| F-26 | premortem | A stated trigger passes the lint as a fact row backed by one grep (`ledger-lint.sh`). | new | became D-2 |
| F-27 | premortem | A review can approve code that contradicts a matrix kept outside the rows (`verdict-check.sh:151`). | not material | not material — no new section is added |
| F-28 | premortem | A matrix with the 502 and 409 clash passes the lint (`ledger-lint.sh`). | not material | not material — no new section is added |
| F-29 | premortem | Recent records already have six to nineteen rows, near the ten-decision limit (`interview.md:85`). | already-had | already had — D-1 |
| F-30 | premortem | The replay must use the ticket text from before its intake, which intake rewrote (`interviewing-baseline/SKILL.md:574`). | already-had | already had — D-7 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | S-D1 | Which architecture the ticket states becomes a question (AC-1) | open: the ticket's four kinds (trigger, sync or async, process, two concerns in one route), every choice, or no new rule |
    | S-D2 | What exempts a statement from being asked | open: an ADR or repo pattern with evidence; also a statement that names its decider and reason |
    | S-D3 | Where the failure answers live (AC-2) | open: in the `Errors:` sentence of the contract row, a new lint-known section, or a linked file |
    | S-D4 | Which routes need it | open: any external call, or only a claim or lease |
    | S-D5 | What intake does with a contradictory cell (AC-3) | open: a decision question before the interview closes |
    | S-D6 | How the review checks it (AC-4) | open: as a row it already scores, or a new step |
    | S-D7 | The replay (AC-5) | open: post-merge check with a pass bar and a harm check, run by the operator |
    | S-D8 | How AC-1 to AC-4 are tested | open: the text is prose; an eval case or exempt |

    Facts held:

    - S-F1 (code): plan-interview/SKILL.md:46-48 already treats the ticket's candidate fixes and its prescribed restructuring as options, but the list of mechanism kinds has no trigger, sync or async, process, or two-concern route.
    - S-F2 (code): interviewing-baseline rule 5 says a question "already resolved in the artifact under discussion" is settled, which would let the interviewer skip AC-1.
    - S-F3 (code): a `contract` row's Resolution must carry `Inputs:`, `Outputs:` and `Errors:`; `Errors:` names each status and when it occurs, not what a retry gets. ledger-lint.sh:757-790 checks only that the labels exist.
    - S-F4 (code): the review scores every D-n row of the record; run.sh:1298 and review/SKILL.md:199 say a violated row is a blocker. Other sections are not scored.
    - S-F5 (code): run.sh's review prompt and review/SKILL.md are kept equal by LOCKSTEP blocks, so a change to the review's rules edits both.
    - S-F6 (consumer record): the failing intake ran on receipt v6 with the "No new mechanism" option present, so the rule from the earlier ticket was active and missed the trigger.
    - S-F7 (consumer record): the contradiction sits across three rows: the contract row lists 502, one row says the claim lapses for a rerun, and another says a save inside the 5-minute lease answers 409.
    - S-F8 (consumer ticket): the trigger statement names no decider and no reason. A sibling ticket's trigger was asked, because its ticket left it open.
    - S-F9 (spec-reviewer): no blockers; AC-5 cannot be met by a diff.
    - S-F10 (code): the decision-questions eval fixture is a scheduler ticket; it has no route with an external call.
    - S-F11 (code): decision-questions-eval/case.yaml grades questions only and never reads a ledger.

</details>
