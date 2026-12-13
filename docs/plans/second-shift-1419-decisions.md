# Decision record — #1419 Shakedown cannot set a test-org state that no app route reaches

Receipt: v6

## Summary

The change adds one rule to the shakedown skill for a state that depends on time, such as an expired lease. The app's own code writes the row while the clock of that one call is set back. The cleanup rule gains two limits for rows that the app refuses to clean up. No direct database write is added.

Open regions: OR-1, how long a wait is short; default: 2 minutes.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How shakedown reaches a state that depends on time | The app's own code writes the row, with no direct database write. The run waits when the wait is short. Otherwise a scratchpad script calls the app's service through the declared in-process boot. The script sets its own `Date` back for that one call and then restores it. The script runs nothing else during that call. The report marks the scenario "state set by a shifted clock". A result that depends on another time stamped in that call says so. Without a declared in-process boot, or where the database sets the time, the run can only wait. A wait that is too long puts the scenario under "Not run live". So does a state that no code path of the app writes. The rule goes in section 5 of the skill. `docs/extension-points.md` gains one sentence on the in-process boot. run: `sed -n 336,372p;850,868p` on the consumer's claim service → the lease is 5 minutes, and a late task lands only when its `requestedAt` equals the stored one. run: the read helper's write check against `db.command({update:…})` → passes. From: F-1, F-2, F-9. Departs from the ticket's Proposed mechanism: the ticket proposed a consumer write helper for limited direct writes to the test org, and this adds no direct write. | user-answered | intent |
| D-2 | What happens to a test row that the app refuses to clean up | Shakedown informs the operator and never writes to the database. The run cleans up through the app, as now. It creates as few such rows as its scenarios need. The report lists each leftover row with its id and what it can still do. run: `sed -n 596,624p` on the consumer's archive method → it refuses an accepted row, and archiving starts a timed purge. From: F-4, F-5. Departs from the ticket's Cleanup: the ticket allowed a direct cleanup write, and this allows none. | user-answered | intent |
| D-3 | How long a wait is short | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. | deferred | open |
| D-4 | Whether hard rule 2 and the privacy text change | Neither changes, because both stay true. run: `git grep -c 'direct write' origin/main -- plugins/review-toolkit/skills/shakedown/SKILL.md docs/privacy.md` → 1 in each file | codebase-derived | fact |
| D-5 | Whether the in-process boot exists today | It does. The skill already allows a scratchpad script to call the app through it. run: `git grep -n -i 'in-process boot' origin/main -- plugins/review-toolkit/skills/shakedown/SKILL.md` → lines 22 and 155 | codebase-derived | fact |
| D-6 | When a wait is too long, for a run that can only wait | The run writes the row early and runs the other scenarios in the meantime. The wait is too long when those are done and the rest of the wait is not short (OR-1). Added in build: D-1 names a wait that is too long and gives no limit. | user-delegated | intent |

Options weighed:

- D-1: (a) clock shift through the in-process boot, No new mechanism — the app's rules and the claim token stay correct, and accepted rows stay live; it needs a declared in-process boot; (b) a consumer write helper that takes row ids — it reaches any state; each consumer builds it, and it can create states the app never writes; (c) a consumer write helper that takes a filter, as the ticket proposed — the same reach over many rows; more checks, and as listed it allows a write that moves a row to another org. The operator chose (a) because it needs no consumer helper and it keeps the app's own rules.
- D-2: (a) clean up through the app, create as few refused rows as needed, and list each leftover, No new mechanism — some rows stay on the board; (b) the report gives a database command for the operator to run — the board gets clean; each consumer keeps a correct command; (c) shakedown runs that write after a yes — the least work each time; it brings back the write helper in every consumer. The operator raised this question and chose (a). No reason was stated.
- D-6: (a) the wait lasts as long as the other scenarios, then at most the short wait of OR-1, No new mechanism — a 5-minute lease is usually reached at no cost; (b) every wait over the short wait of OR-1 is too long — a 5-minute lease never runs without an in-process boot; (c) a second number — one more value to tune. The build chose (a) because it runs the most scenarios and adds no number.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How long a wait is short enough that the run waits instead of shifting the clock | reversible-default-and-flag |

OR-1 default: 2 minutes. The intake session chose it, so that the 5-minute lease of the ticket's example uses the shifted clock. Reversing it costs one number in the skill text.

## Test intent

ACs: none — the ticket has no AC-n block. Its Proposed mechanism bullets and the D-n rows carry the behavior.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The report's label for a shifted-clock scenario | decided (D-1) |
| S-2 | The report's list of leftover test rows | decided (D-2) |
| S-3 | Scenarios that cannot use the shifted clock | decided (D-1) |
| S-4 | The in-process boot text in `docs/extension-points.md` | decided (D-1) |
| S-5 | The privacy text on shakedown | decided (D-4) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs another pass, with 2 blockers on the write helper. D-1 drops the helper, so neither applies. The implementability probe did not run, because the ticket has no AC block.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the shakedown skill, its docs and decision record, and one consumer's context file, read helper and claim code.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12. The open ticket #1418 edits the same skill file and is not queued.

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: replay-the-motivating-run opus 6 · attack-the-write-guard opus 6 · walk-the-session opus 6 · adopt-it-cold opus 6 · premortem opus 6
Tally: rows added 1 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | replay-the-motivating-run | The lease timestamp is also the claim's token, so an edited timestamp makes the app refuse a late task that waiting would accept (consumer repo, the claim service). | already-had | became D-1 |
| F-2 | replay-the-motivating-run | The lease is 5 minutes, and only the in-process boot can make the claim (consumer repo, the claim service). | already-had | became D-1 |
| F-3 | replay-the-motivating-run | A direct lease write must use the exact nested path, and a match count cannot show a wrong path (consumer repo, the record schema). | already-had | already had — D-1 |
| F-4 | replay-the-motivating-run | The app archives a row with two fields, and a timed purge reads the second one (consumer repo, the record schema). | new | became D-2 |
| F-5 | replay-the-motivating-run | Archiving an accepted row changes its parent record and can leave an upstream contract without its record (consumer repo, the archive method). | new | became D-2 |
| F-6 | replay-the-motivating-run | The test org is the pair of an origin and an account, and no committed value names it (consumer repo, `.env.template`). | already-had | already had — D-1 |
| F-7 | attack-the-write-guard | The `^QA ` prefix also matches rows of other QA runs (SKILL.md:164). | already-had | already had — D-1 |
| F-8 | attack-the-write-guard | The ticket's refusals do not check which fields an update sets, or the upsert option (ticket, Proposed mechanism). | already-had | already had — D-1 |
| F-9 | attack-the-write-guard | A consumer's read-only helper accepts some write forms, so a write helper beside it is not the only write path (consumer repo, the read helper). | already-had | became D-1 |
| F-10 | attack-the-write-guard | The account id alone does not name the tenant in one consumer (consumer repo, the record schema). | already-had | already had — D-1 |
| F-11 | attack-the-write-guard | No trusted source exists for the test org's id or the created ids (consumer repo, `qa-context.md`). | already-had | already had — D-1 |
| F-12 | attack-the-write-guard | A date passed as JSON becomes a string, and the app's equality check can fail on it (consumer repo, the claim service). | already-had | already had — D-1 |
| F-13 | walk-the-session | The plan's values do not exist when the scenario list is shown (SKILL.md:146). | already-had | already had — D-1 |
| F-14 | walk-the-session | No line covers a run that stops between a write and its cleanup (SKILL.md:164-171). | already-had | already had — D-1 |
| F-15 | walk-the-session | The read helper's write check can be passed by some write forms (consumer repo, the read helper). | already-had | already had — D-1 |
| F-16 | walk-the-session | Writing the recorded timestamp back can overwrite a newer claim (consumer repo, the claim service). | already-had | already had — D-1 |
| F-17 | walk-the-session | The account id and the `^QA ` name do not fit every record (consumer repo, the record schemas). | already-had | already had — D-1 |
| F-18 | walk-the-session | The PR comment template has no place for a list of direct writes (SKILL.md:180). | already-had | already had — D-1 |
| F-19 | adopt-it-cold | The consumer file cannot permit a write, because hard rule 2 forbids it (SKILL.md:20-31). | already-had | already had — D-1 |
| F-20 | adopt-it-cold | An unknown heading in `qa-context.md` is ignored, and an unknown line is not (SKILL.md:59-71). | already-had | already had — D-1 |
| F-21 | adopt-it-cold | A helper from a repo with no PR loads from disk without git checks (SKILL.md:80). | already-had | already had — D-1 |
| F-22 | adopt-it-cold | The ticket's filter terms do not fit every tenant model or database (consumer repo, the record schemas). | already-had | already had — D-1 |
| F-23 | adopt-it-cold | The model would supply the values that the helper checks (consumer repo, `qa-context.md`). | already-had | already had — D-1 |
| F-24 | adopt-it-cold | The only example helper enforces its read-only rule by matching text (consumer repo, the read helper). | already-had | already had — D-1 |
| F-25 | premortem | A moved lease timestamp gives a false lease result (consumer repo, the claim service). | already-had | already had — D-1 |
| F-26 | premortem | A direct archive write is a delayed delete that the app refuses on purpose (consumer repo, the archive method). | already-had | already had — D-2 |
| F-27 | premortem | The org check would compare the model's input with itself (consumer repo, `qa-context.md`). | already-had | already had — D-1 |
| F-28 | premortem | The read helper can write without the plan or the org check (consumer repo, the read helper). | already-had | already had — D-1 |
| F-29 | premortem | The skill forbids a change to a row the run did not create, and the ticket's filter allows it (SKILL.md:165). | already-had | already had — D-1 |
| F-30 | premortem | The ban on direct writes is stated in the skill and in the privacy doc (docs/privacy.md:14). | already-had | already had — D-4 |

### Snapshot

    # Snapshot — #1419, written before the pool was read

    ## Decision register

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | What carries a direct write | Open. Ticket: a consumer write helper that takes a filter. Smaller: the helper takes row ids. No new mechanism: in-process boot plus waiting |
    | D-2 | When the operator approves | Open. The ticket asks once for the whole list, but the rows do not exist when the scenario list is shown |
    | D-3 | Which rows a write may touch | Open. Ticket: `^QA ` names or ids this run created. The helper cannot know which ids the run created |
    | D-4 | Match limit | Open. With an ids interface the count cannot exceed the ids given |
    | D-5 | Restore of the recorded values | Open. Ticket asks whether the helper restores them |
    | D-6 | Where the helper is declared | Open. A line in `## Test data` or a new section |
    | D-7 | Where the write goes when the target runs elsewhere | Open. Preflight accepts remote targets that map to no checkout |
    | D-8 | Acceptance criteria | The ticket has no AC block |

    ## Facts held

    - Hard rule 2 and docs/privacy.md:14 both state that there is no direct write. Both become false.
    - SKILL.md:20 and :31 say that no extension file weakens the hard rules, so rule 2 itself must hold the exception.
    - The plugin ships no data helper; each consumer keeps its own (the shakedown decision record, D-6).
    - A consumer's read helper refuses writes by a pattern over the expression text, connects to a shared development database, and reads the credentials itself.
    - The lease in that consumer is 5 minutes and is compared with the server's clock, so waiting also reaches the expired state once a claim is abandoned.
    - A PR that changes a file qa-context.md points at is already covered: an interactive session asks once, a session that cannot ask uses the base version.
    - The change is prose: the skill, the qa-context template and the privacy text. No script in this repo reads the headings of qa-context.md.
    - An open sibling ticket (a local stub in a checkout under test) edits the same skill file.

</details>
