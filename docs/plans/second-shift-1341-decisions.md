# Decision record — #1341 review-lead: measure parser cost, state the search behind a pointer

Receipt: v6

## Summary

When a diff adds parsing, sanitizing or pattern matching of user-controlled input, review-lead dispatches `performance-reviewer`, and that seat runs the worst admitted input instead of estimating its cost. A run that cannot happen is a listed finding. The shared reviewer rules gain two sentences: read a named sibling checkout before writing a pointer, and mark a finding that rests only on a version number. Only instruction text of review-toolkit changes.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who measures | `performance-reviewer`, dispatched by a conditional trigger in review-lead's Routing. The trigger is review-lead's judgment over the diff hunks, exempt from depth routing. The lead pass keeps its estimate-based rule. Each statement in `SKILL.md` that performance is never spawned or never routed names the exception, and so does the opening of `lead-pass-checklist.md`. A triggered dispatch counts as a dispatch on demand. The security deferral on runaway work is unchanged. | user-delegated | intent |
| D-2 | What the seat gets | One line in `prContext`: `For performance-reviewer — measure: <path:line of the new code>, reached from <path:line of each entry point>`. It comes from the diff, never from the record. It can stand beside the `named cost risks` lead-in. | user-delegated | intent |
| D-3 | How the seat measures | It measures first, before its other checks. It runs the parsing code of the checkout alone, inline through Bash, and writes no file. It starts no server and reaches no database or network. It tries length, depth, repetition and nesting. The "Amplification Through a New Entry Point" section covers the case behind a new or an existing entry point. The exemption "Code processing a single record" does not apply. The seat's Process step 1 recognizes the lead-in. The Bash list in `reviewer-baseline` gains this use, for a triggered case only. | user-delegated | intent |
| D-4 | The timeout of a run | The seat chooses it. The inline command runs the parser in a child process of the same runtime, and the parent kills the child at the limit. The Bash tool's own timeout is set longer and is not the limit. All runs together stay under 5 minutes, because the 15-minute limit of a seat also covers its reading, its result and one retry. A killed run is reported as `> N s, killed` at the normal severity, only when the parent reported the kill. Changed in build: the timeout moved from the Bash tool to a parent process, because the tool can move a command to the background and leave it running, and runs that fill the 15 minutes lose the result. | user-delegated | intent |
| D-5 | A run that cannot happen | A `major` Warning at confidence 80 or above, in the form of the ticket's Data Contracts. It covers a missing runtime, missing dependencies, a needed upstream and a denied command. The seat installs nothing. A result emitted before a run is done carries the same Warning, and a later result replaces it. | user-delegated | intent |
| D-6 | How the report shows an unmeasured case | review-lead lists it as a `[note] [Performance]` finding, so the verdict is `needs-work`. Its `Fix:` line names the input and the command. An estimate does not dismiss it. Departs from the ticket's Sad paths: the original said that the Performance row reads Fail and that "Ready to merge?" stays the orchestrator's judgment. Both are gone from the report. | user-delegated | intent |
| D-7 | How the report shows a small measured time | The seat reports it at `nit` with the number. review-lead carries it as one `## Notes` line, as it does for a record-named cost risk. The line does not change the verdict. The severity table and Synthesis Steps 2 and 3, which leave a `nit` out, name this exception. Departs from AC-4: the original named only the seat's `nit`, which review-lead leaves out of the report today. | user-delegated | intent |
| D-8 | Which sibling checkout a seat reads before a pointer | The one that the loaded CLAUDE.md files or `## Sources` in `.claude/second-shift/qa-context.md` name, when it is on disk. A path in CLAUDE.md is used as it stands. A `## Sources` repo is the clone with a matching remote beside the main checkout, which is the first entry of `git worktree list`. The rule binds code-review dispatches only. Departs from AC-7: the original named CLAUDE.md only. | user-delegated | intent |
| D-9 | Which version of the sibling a seat reads | The remote-tracking default branch, `<matching remote>/<default>`, as the clone has it, with `git show` and without fetching. It is never the local branch of that name. The seat names the sha. When the clone records no default branch, it reads the clone's `HEAD` and says so. Departs from AC-7: the original read the current checkout, which can be an unmerged branch. | user-delegated | intent |
| D-10 | What a remaining pointer says | It names the checkouts that the seat read. It names the one that the emit deadline left unread. Otherwise it says that none is named. No fixed grammar. | user-delegated | intent |
| D-11 | Where the defining-artifact rule changes | In the checklist's paragraph "A test double is not the defining artifact", outside the `review-dependency-read` block. The paragraph accepts the handler and validation source of a checkout that CLAUDE.md or `## Sources` names. The new text in `reviewer-baseline` says the same. A test double in that checkout is still not one. The lead pass keeps the fetch rule of the block. Only the seats read without fetching. | user-delegated | intent |
| D-12 | A finding on a version number | `reviewer-baseline` gets AC-9 as written, for code-review dispatches only. | user-delegated | intent |
| D-13 | Which files change | `review-lead/SKILL.md`, `lead-pass-checklist.md`, `agents/performance-reviewer.md` and `reviewer-baseline/SKILL.md`. `code-review.mjs`, the emit-deadline paragraphs, `run.sh` and each LOCKSTEP block are not edited. | user-delegated | intent |
| D-14 | How the ACs are proven | Every AC is exempt from a test, because each is instruction text. The operator answered for this batch: "Delegate wording-only skips". The review reads the diff. The build adds no guard and no selftest. | user-delegated | intent |
| D-15 | The measured proof | PM-1, after the merge, by the operator. The ticket lists the steps. The build runs no replay. The PR body says that the change is not measured yet and names PM-1. | user-delegated | intent |
| D-16 | Why the work is still needed | review-lead still never spawns the performance seat by itself. run: `git show origin/main:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -cF 'Lead-pass dimensions (never spawned)'` → 1 | codebase-derived | fact |
| D-17 | What a listed note does to the verdict | It makes it `needs-work`. run: `git show origin/main:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -cF 'the same as a'` → 1 | codebase-derived | fact |
| D-18 | The precedent for the Notes line | run: `git show origin/main:plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md \| grep -cF 'is still stated — in one'` → 1 | codebase-derived | fact |
| D-19 | Whether the seats already have a sibling rule | They do not. The shipped rule sits in the lead pass only. run: `git show origin/main:plugins/review-toolkit/skills/reviewer-baseline/SKILL.md \| grep -c 'qa-context'` → 0 | codebase-derived | fact |
| D-20 | What review-lead does when the seat returns neither a time nor a Warning for a case it was sent | It lists the case as not measured, as in D-6, with the reason `no time was reported`. Added in build: the dispatch prompt lets a seat approve with no findings by its 8th tool call, and without this rule such a result would read as clean. | user-delegated | intent |

Options weighed:

- D-1: (a) dispatch the seat on a trigger — it costs one Sonnet seat on such a diff; (b) No new mechanism: let the lead pass measure — the same session that estimated "small" owns the check, and the plan excludes it on purpose; (c) lift the security seat's deferral — two seats then report one cause. The agent chose (a) because it is the ticket's recommendation.
- D-2: (a) a second lead-in for the same seat — one more fixed string; (b) reuse `named cost risks` — the seat would look for record rows that do not exist. The agent chose (a) because the two cases ask for different work.
- D-3: (a) the parser alone, inline — bounded and without side effects; (b) the whole route — it needs a running app and can write data. The agent chose (a) because the cost under test sits in the parser.
- D-4: (a) a parent process in the parser's own runtime kills the child at a limit that the seat chooses — it needs only the runtime that the run needs anyway, and the inline command gets longer; (b) No new mechanism: the Bash tool's `timeout` parameter, as `plugins/review-toolkit/agents/performance-reviewer.md:77` had it — the tool can move the run to the background, where it slows every later run and is reported as killed; (c) the `timeout` command — it is missing on some machines, macOS included; (d) background tasks off for the dispatch, as `plugins/dev-pipeline/skills/run/run.sh:2679` does for the lane — it changes the operator's whole session. For the total: 5 minutes leaves time for the review, and the full 15 loses the result. The build chose (a) because the kill then holds on every machine that can run the parser.
- D-5: (a) a Warning, also in an early result — an unfinished run never reads as clean; (b) a Warning only when the run is impossible — the dispatch asks for a full result by the 8th tool call, and that result could approve. The agent chose (a) because it keeps the ticket's goal.
- D-6: (a) a listed note — the verdict is `needs-work` until someone measures; (b) an entry on the `Not reviewed:` line — visible, but the report can still say `Mergeable as it is.`; (c) a blocker — it claims a defect that nobody proved. The agent chose (a) because the goal says that an unmeasured case never reads as clean.
- D-7: (a) one Notes line — the reader sees the number; (b) leave it out — an unmeasured and a cheap parser look the same. The agent chose (a) because the record-named risk already works this way.
- D-8: (a) CLAUDE.md or `## Sources` — one more file to look in; (b) CLAUDE.md only — the seats and the lead pass would look in different places. The agent chose (a) because `## Sources` became the list of sibling repos after the ticket was written.
- D-9: (a) the default branch as the clone has it — it can be some days old, and the sha shows it; (b) the working tree — it can hold an unmerged branch; (c) fetch first, as the lead pass does — fresh, but parallel seats write one `FETCH_HEAD` and spend turns. The agent chose (a) because the operator refused the working tree for the lead pass, and a seat has 15 turns.
- D-10: (a) free wording with these facts — cheap; (b) a fixed `searched:` grammar held by a lockstep group — the ticket defers it. The agent chose (a) because it follows the ticket.
- D-11: (a) the paragraph beside the block — one file; (b) the block itself — it is held equal in three files, two of them in the lane, which the ticket excludes. The agent chose (a) because the lane stays out.
- D-12: (a) as written — one sentence; (b) also in the lead pass — the ticket limits it to the seats. The agent chose (a) because it follows the ticket.
- D-13: (a) four instruction files — small; (b) also `code-review.mjs` — a dispatch argument that the ticket defers until PM-1. The agent chose (a) because it follows the ticket.
- D-14: (a) exempt all — only the review checks the text; (b) a selftest that greps the files — the repo forbids it, and it proves nothing about a review. The agent chose (a) because the operator delegated wording-only skips.
- D-15: (a) one before and after replay by the operator — it needs the consumer's checkout and its registry; (b) a replay in the build — the lane has neither. The agent chose (a) because the ticket says so.
- D-20: (a) list the case as not measured — an incomplete result never reads as clean; (b) trust the seat to always write the Warning — one missed instruction gives an approve; (c) dispatch the seat again — one more seat run for a rare case. The build chose (a) because it keeps the ticket's goal with one sentence.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-6 AC-7 AC-8 AC-9

AC-1: exempt — instruction text only; the review reads the diff (D-14)
AC-2: exempt — instruction text only; the review reads the diff (D-14)
AC-3: exempt — instruction text only; the review reads the diff (D-14)
AC-4: exempt — instruction text only; the review reads the diff (D-14)
AC-6: exempt — it says which instruction text stays unchanged; the review reads the diff (D-14)
AC-7: exempt — instruction text only; the review reads the diff (D-14)
AC-8: exempt — instruction text only; the review reads the diff (D-14)
AC-9: exempt — instruction text only; the review reads the diff (D-14)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | review-lead's Routing and its "never spawned" statements | decided (D-1) |
| S-2 | The `measure` lead-in in `prContext` | decided (D-2) |
| S-3 | The report's finding for an unmeasured case | decided (D-6) |
| S-4 | The report's Notes line for a small time | decided (D-7) |
| S-5 | The report for a measured or killed large time | decided (D-4) |
| S-6 | The `unable to verify` pointer of a seat | decided (D-10) |
| S-7 | A dead performance seat after a trigger | out-of-scope — the existing dark-seat rule covers a seat dispatched on demand. |
| S-8 | The lane review | out-of-scope — it does not dispatch this seat. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the written ticket, amended for what changed since November. spec-reviewer: no blocker and four warnings, all closed in the ticket text and in D-1, D-3, D-7 and D-11. implementability-probe: one round, every AC covered, no blocking guess-point. Its two guess-points are settled in D-8 and D-9.

Split: not triggered. One deliverable, in four prompt files. The register has 15 choices, and most of them confirm the ticket's own text.

Explore: done. Read review-lead, its checklist, `reviewer-baseline`, `performance-reviewer`, `code-review.mjs`, the replay kit, the records of #1216, #1462, #1611, #1616 and #1617, and the bodies of #1019, #1020, #1205, #1214 and #1565.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 was already outside the ACs. Its operator steps were added to the ticket.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
