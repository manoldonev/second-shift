# Decision record — #1216 review-lead: lead pass anchors on the decision record and misses naming, structure and adjacent-screen findings

Receipt: v6

## Summary

review-lead runs its lead pass before it reads the PR's decision record, plan or OpenSpec change. The lead-pass checklist gets three rules: compare each new thing with its closest existing one, judge a name or structure although a decision fixed it, and check the comments that the diff can make false. Only prompt text of review-lead changes. The lane review is unchanged.

Open regions: none.

Provenance legend: `user-answered` = the operator answered this question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which of the seven proposals are built | Proposals 1, 2, 3 and 6. Proposals 4, 5 and 7 are cut. Departs from the ticket's Proposals: the original also asked for an evidence line on each lead-pass row, two seats on each PR with a record, and a rendered before and after comparison of adjacent screens. | user-delegated | intent |
| D-2 | What "before the record is read" means | The session finds the record in Process step 4, but opens only its `## Design frames` (or `## Design`) section, with a command that prints that section alone. The lead pass uses a diff and searches that leave out `<plansDir>`, `openspec/changes/` and a plan file that the user names. When the diff holds nothing else, the pass reads them. When the session has already read them, the pass runs as normal. | user-delegated | intent |
| D-3 | What happens after the lead pass | The session reads the held-back files before the fan-out. Then it does the plan checks and the record-named cost risks, and marks the frame differences that the record accepts or asks for. A dispatched performance seat still gets its cost rows. The session goes back over its lead-pass findings and applies D-7. | user-delegated | intent |
| D-4 | Where the frame comparison runs | Before the lead pass, as today. The operator put it there so that the browser question comes early. review-lead's own section tells the session to use only the frames section at that point. A frame that only another part of the record links is compared after the lead pass. `frame-compare/SKILL.md` is not edited. | user-delegated | intent |
| D-5 | How the order is held | By prompt text in the same session. No new blind session, script or gate. | user-answered | intent |
| D-6 | The neighbor rule | AC-3 as written. It covers new props, components, exported names and layouts, not local variables. The replaced, extended or source surface is always the neighbor. A name mismatch needs a search that shows the prevailing form. A value that a compared frame sets is not a mismatch. A frame that was not compared sets no value. One cause is one finding. | user-delegated | intent |
| D-7 | A recorded decision and the other dimensions | AC-4 as written, whoever made the decision. Layout counts, so a record row never clears a layout mismatch. The decisions are those of the PR's own ticket, record or plan. The rule stands once, under the checklist's universal rules. The Complexity block keeps its own text. The finding quotes the decision's words, never its id. In `SKILL.md` Step 3, a recorded decision is not an artifact that dismisses such a finding. | user-answered | intent |
| D-8 | The exemption that contradicts D-7 | The Maintainability line "Documented architectural decisions." is narrowed. It covers a decision that the repo documented before this PR, such as an ADR. It does not cover the PR's own record or plan. The pass does not search `<plansDir>` for older records. | user-delegated | intent |
| D-9 | The comment rule | AC-5 as written. It covers only comments about behavior that the diff changes, in files that the diff touches. A comment that was already false is pre-existing and is not listed. | user-delegated | intent |
| D-10 | Severity and the Pre-Emit Gate | Warning at most, for the shipped rules of D-6 and D-9. A repo's own Critical rule keeps its severity. A failure today is a correctness finding at its own severity. Question 2 of the gate accepts the citations of D-6 and D-9. The list of permitted out-of-diff reads names the neighbor search and the comments of a touched file, at every change size. | user-delegated | intent |
| D-11 | Which file holds each rule | The order is in `review-lead/SKILL.md`. The three rules are in `lead-pass-checklist.md` only. The reviewer agents, `pass-1-review.md`, `plain-review.md`, `run.sh` and `skills/review/SKILL.md` are not edited. The `review-dependency-read` LOCKSTEP block in the checklist is not touched. | user-delegated | intent |
| D-12 | Replay or bench before the merge | None before the merge. The end read in #1565 measures this change on its tagged cases, once #1591 lets the replay kit run review-lead. The PR body says that the change is not measured yet and names #1565. | user-answered | intent |
| D-13 | How the ACs are proven | Every AC is exempt from a test, because each is instruction text. The operator answered for this batch: "Delegate wording-only skips". The review reads the diff. The build adds no guard and no selftest. | user-delegated | intent |
| D-14 | Order with #1327 | #1327 builds first. Both edit the Maintainability section and question 2 of the Pre-Emit Gate. This build adds to the text of #1327 and keeps its exception for the three capped items. When #1327 is not merged, it adds to today's text. | user-delegated | intent |
| D-15 | Why the work is still needed | The old order still ships. run: `git show origin/main:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -cF 'Read the plan/spec first if available'` → 1 | codebase-derived | fact |
| D-16 | What the blind plain review covers | Not these misses. run: `git show origin/main:plugins/dev-pipeline/skills/run/plain-review.md \| grep -cF 'Ignore style, formatting, naming, typos and documentation'` → 1 | codebase-derived | fact |
| D-17 | The lane review's first pass | It is already blind. run: `git show origin/main:plugins/dev-pipeline/skills/run/pass-1-review.md \| grep -cF 'in a copy of the head with no .git and no plans directory'` → 1 | codebase-derived | fact |
| D-18 | The rows that proposal 4 describes | They are gone from the report. run: `git show origin/main:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -cF 'Lead pass ✅'` → 0 | codebase-derived | fact |
| D-19 | Where the end read stands | #1565 has a review-lead read since 2026-12-22. run: `gh issue view 1565 --json body -q .body \| grep -cF 'The review-lead read'` → 1 | codebase-derived | fact |
| D-20 | Who checks the held-back files for security | The session, after the lead pass and before the fan-out, on a round where the lead pass owns security. It applies the checklist's security section to the lines that the diff adds in the plan files. A dispatched `security-reviewer` covers them itself, because it reads the full diff. Added in build: the diff of the lead pass leaves these files out, so no step checked them for a committed secret. | user-delegated | intent |

Options weighed:

- D-1: (a) build 1, 2, 3 and 6 — text only, aimed at the observed misses; (b) build all seven — it adds a format rule and two seats on each PR with a record, against the operator's rulings; (c) close the ticket — the old order and the missing rules stay. The agent chose (a) because D-15 and D-16 show that nothing delivered these four.
- D-2: (a) hold back the files and print the frames section alone — routing still sees an armed record; (b) hold back the whole record, its frames too — an armed record looks unarmed and its design seat is not dispatched. The agent chose (a) because routing needs that section.
- D-3: (a) read the files between the lead pass and the fan-out — the cost rows still reach a dispatched seat; (b) read them after the fan-out — a dispatched performance seat loses its cost rows. The agent chose (a) because it loses nothing.
- D-4: (a) keep the order and limit what is read — one sentence in review-lead, held only by prompt text; (b) move the comparison after the lead pass — cleaner, but it reverses an operator decision of #1454; (c) extend the blind mode of `frame-compare` — it changes a skill that two other reviews load. The agent chose (a) because it keeps the decision and touches one plugin.
- D-5: (a) No new mechanism: prompt text in the same session — a session can still slip; (b) a separate blind session for the four dimensions — held by the harness, but each review pays for one more session and its findings need a join. The operator chose (a), asked with its limits: "Instruction only".
- D-6: (a) a cited neighbor and a search — few and checkable findings; (b) report a match or a mismatch for each new thing — it proves the walk, but it fills the report. The agent chose (a) because a listed note makes the verdict `needs-work`.
- D-7: (a) all recorded decisions, limited to names, structure, layout and comments — an operator's own name can come back as a note; (b) only decisions that no human made — closer to the lane, but it can miss the observed prop name; (c) every decision, behavior too — it brings back wrong findings that dispute a product choice. The operator chose (a): "Yes, as a note".
- D-8: (a) narrow the line — one consistent file; (b) leave it — a decision in the PR's own record still excuses a structure. The agent chose (a) because (b) contradicts D-7.
- D-9: (a) comments about changed behavior in touched files — a bounded read; (b) every comment in a touched file — more reads and old errors that this PR did not cause. The agent chose (a) because both observed comments fit it.
- D-10: (a) a Warning with an exception at the gate — the findings survive; (b) no exception — question 2 drops each one, because it asks for a failure today. The agent chose (a) because (b) makes the new rules useless.
- D-11: (a) the checklist only — the lead pass owns these dimensions on every round, so one copy is enough; (b) also `pass-1-review.md` as a LOCKSTEP block — one text for both reviews, but each new note can cost the lane a build round, and no lane miss asked for it; (c) also the two reviewer agents — copies that can drift, and those seats run only on demand. The agent chose (a) because the lane never loads the checklist and keeps its own blind pass.
- D-12: (a) add it to the end read — one measurement, and it adds runs; (b) a small test before the build — sooner, but a small test can miss the difference; (c) ship unmeasured. The operator chose (a): "Add it to #1565".
- D-13: (a) exempt all — only the review checks the text; (b) a selftest that greps the two files — the repo forbids it and it proves nothing about a review. The agent chose (a) because the operator delegated wording-only skips.
- D-14: (a) #1327 first — this build extends a settled sentence; (b) any order — the second build resolves a text conflict in the same sentence. The agent chose (a) because the receipt of #1327 is ready and smaller.
- D-20: (a) one more step in the after-pass list — the files stay closed during the pass and are still checked; (b) let the lead pass read the plan files for security only — it opens the record before the pass is done, against AC-1; (c) dispatch `security-reviewer` on each PR that adds a plan file — a seat on almost every PR with a record, against the ticket's Out list. The build chose (a) because it restores the check and keeps the order.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — instruction text only; the review reads the diff (D-13)
AC-2: exempt — instruction text only; the review reads the diff (D-13)
AC-3: exempt — instruction text only; the review reads the diff (D-13)
AC-4: exempt — instruction text only; the review reads the diff (D-13)
AC-5: exempt — instruction text only; the review reads the diff (D-13)
AC-6: exempt — instruction text only; the review reads the diff (D-13)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | review-lead's process order, depth table and record sections | decided (D-2) |
| S-2 | The frame comparison section of review-lead | decided (D-4) |
| S-3 | The checklist's rules, gate and exemptions | decided (D-10) |
| S-4 | The report's findings from the new rules | decided (D-6) |
| S-5 | The report's format | out-of-scope — no section or line form changes. |
| S-6 | The PR body, which step 4 reads for the ticket key | out-of-scope — the ticket names the record and the plan only. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a feedback ticket with no AC block. This intake rewrote its body and gave it AC-1 to AC-6. spec-reviewer: one blocker and six warnings, all closed in the ticket text and in D-2 to D-10. implementability-probe: one round, three guess-points, settled in D-4, D-7 and D-8. It found every AC covered but AC-6, and the ticket text now matches D-10.

Split: not triggered. One deliverable, in two prompt files.

Explore: done. Read review-lead, its checklist, both blind prompts, the manual lane review, the two reviewer agents, frame-compare, shakedown, epics #1446 to #1449 and the receipts of #1302, #1310, #1327, #1459 and #1464.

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
