# Decision record — #1327 Maintainability lists Critical items the universal Critical trigger can never fire

Receipt: v6

## Summary

The review files disagree on what makes a maintainability finding Critical. The ticket caps naming, dead code and long signatures at Warning in the lead-pass checklist and in the maintainability reviewer. It also changes the shared definition of Critical so that a rule violation counts only when a review file makes it Critical. Only prompt text changes.

Open regions: none.

Provenance legend: `user-answered` = the operator answered a question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Cap the three items, or exempt rule violations from the trigger | Cap them at Warning in the checklist and in `maintainability-reviewer.md`. Each file says that every item there is a Warning at most. Each also says that an instance with a wrong result or a failure today is reported as a correctness finding, at the severity that the Critical definition gives it. The maintainability reviewer reports it itself, because no other reviewer owns correctness. The rules' text and examples stay. This is the ticket's recommended option. | user-delegated | intent |
| D-2 | The baseline's new definition of Critical | Two cases. Case 1: a NEW risk or regression with a concrete failure, exploit or breach as shipped today. Case 2: a NEW violation of a rule that the reviewer's own prompt, or the repo's own review rules, make Critical. Those rules are the `.claude/second-shift/` review files and an owner document they point to. The other rows of the table stay. | user-delegated | intent |
| D-3 | What the new definition does to the other reviewers | No rule that a file makes Critical is capped. Case 2 keeps each reviewer's own Critical rules, such as tenant isolation and missing tests on shared code. It also keeps a repo's own Critical rules. run: `grep -l '^## Critical' plugins/review-toolkit/agents/*.md` → a11y, maintainability, performance, pipeline, security and test-coverage; `grep -c 'is Critical regardless of size' .claude/second-shift/review-context.md` → 1 | codebase-derived | fact |
| D-12 | Rules that name no severity | They are Critical only under case 1. So an unlabeled convention rule, such as the id strategy in `db-reviewer.md`, drops to Warning when nothing fails today. A destructive migration or a lookup that returns wrong rows still meets case 1. A repo-local reviewer with unlabeled rules is affected the same way. The `Changelog:` trailer says so. | user-delegated | intent |
| D-13 | A repo rule that makes a maintainability item Critical | It stays Critical. The cap covers the shipped items only, in both files. The same limit applies in the Pre-Emit Gate exception for the three capped items (D-4). Each cap sentence says so. The report's tag is a `[note]` either way. | user-delegated | intent |
| D-4 | The checklist's Pre-Emit Gate | Question 2 gets an exception for the three capped items only, beside the one for over-engineering. They are naming that needs context to decode, dead code and long signatures. Such a finding passes when it quotes the diff line and says what a reader would misread or miss, or cites the repo convention that the line breaks. It stays a Warning at most, with the limit of D-13. The section's other Warnings keep the gate they have today. | user-delegated | intent |
| D-5 | Why the gate needs the exception | Question 2 asks for a concrete failure today, and only over-engineering is excepted. A capped naming finding would be dropped. run: `grep -c 'An over-engineering finding (Complexity) meets it' plugins/review-toolkit/skills/review-lead/lead-pass-checklist.md` → 1 | codebase-derived | fact |
| D-6 | Effect on the report's tags and verdict | None. The tag rule already makes a maintainability problem a `[note]`, and a listed `[note]` makes the verdict `needs-work`. `review-lead/SKILL.md` is not edited. run: `grep -c 'a maintainability, test-coverage, over-engineering or' plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-7 | Evals, fixtures and selftests that need a Maintainability Critical | None. The only tracked files outside `docs/plans` and the changelog that hold the changed text are the three files of this ticket. run: `git grep -l -F -e 'needs context to decode' -e 'Function Signature Readability' -e 'rule violation' -- . ':!docs/plans' ':!CHANGELOG.md'` → those three files | codebase-derived | fact |
| D-8 | The rule that a reviewer-prompt fix is replayed before it ships | Ship it unreplayed, and say so in the PR body. The operator decided on 2026-12-19 that prompt changes of epic #1448 ship as built, with no replay of their own. The PR body also says that the end read in #1565 does not measure review-lead, so nothing measures this change. | user-delegated | intent |
| D-9 | How the ticket is proven | Every AC is exempt from a test, because each is prompt text. The repo forbids a test that greps for prose. The review reads the diff. The build adds no guard and no selftest. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |
| D-10 | Order with #1216 and #1333 | None. #1216 adds rules to other parts of the checklist. #1333 edits the baseline's Output Mode bullets. The one built second resolves any text conflict. | user-delegated | intent |
| D-11 | The Test coverage and Performance sections, which have the same tension | Not changed. Their Critical lists also have items with no failure today. The ticket does not name them, and lowering them is a choice for the operator. The PR body names them as left over. | user-delegated | intent |

Options weighed:

- D-1: (a) cap at Warning — one rule everywhere, and the Complexity precedent; no style finding is Critical any more; (b) exempt "rule violation" classes from the trigger — the three items stay Critical, but the trigger gets a hole that any style rule fits. The agent chose (a) because the ticket recommends it and the items have no failure today.
- D-2: (a) two cases, the second tied to a named Critical rule — agrees with the trigger for unlisted findings and keeps every listed rule; (b) the two-condition trigger alone — shortest, but it would cap a missing test on shared code and a repo's own Critical rule; (c) No new mechanism: keep the row — loses the alignment that the ticket asks for. The agent chose (a) because (b) lowers other reviewers' rules by accident.
- D-12: (a) apply case 1 to them — a real defect stays Critical and a convention breach becomes a Warning; (b) label each db-reviewer rule — exact, but it edits a reviewer outside the ticket and cannot reach a repo-local reviewer; (c) No new mechanism: keep every rule violation Critical — loses the alignment that the ticket asks for. The agent chose (a) because a convention breach with no failure is the case that the ticket caps.
- D-13: (a) the repo's rule wins — it agrees with case 2 of D-2, at the cost of one clause in each cap sentence; (b) the cap wins — one simple rule, but it contradicts the baseline and silently lowers a consumer's rule. The agent chose (a) because (b) builds the kind of contradiction that this ticket removes.
- D-4: (a) an exception for the three capped items — they stay reportable, and nothing else changes at the gate; (b) an exception for the whole Maintainability section — one simpler sentence, but it adds style findings that nobody asked for and nothing measures, and each listed `[note]` makes the verdict `needs-work`; (c) No new mechanism: leave the gate — loses the three items, because the gate drops each one. The agent chose (a) because the cap needs the exception only for those three.
- D-8: (a) ship unreplayed and say so — no cost, and the effect stays unmeasured; (b) a small before and after replay with two agents — cheap, but it needs a motivating consumer diff that this ticket does not have; (c) add review-lead to #1565 — a real measurement, but it widens the operator's run. The agent chose (a) because of the operator's ship rule, and because the change removes a contradiction and claims no better detection.
- D-9: (a) exempt all — honest, and only the review checks the text; (b) a selftest that greps the three files — it passes the harness check, but the repo forbids it and it proves nothing about a reviewer. The operator approved (a), which the agent proposed because no model-free test can prove prompt text.
- D-10: (a) no order — each can go now, with a small chance of a text conflict; (b) wait for both — no conflict, but the contradiction stays. The agent chose (a) because the edited parts differ.
- D-11: (a) leave it and name it — the scope stays with the ticket; (b) cap or exempt it here — one consistent file, but it changes the weight of missing tests and slow queries with no decision. The agent chose (a) because nobody asked for it.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — prompt text; no model-free test can prove it, so the review reads the diff (D-9)
AC-2: exempt — prompt text; the review reads the diff (D-9)
AC-3: exempt — prompt text; the review reads the diff (D-9)
AC-4: exempt — prompt text; the review reads the diff (D-9)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Maintainability section of `lead-pass-checklist.md` | decided (D-1) |
| S-2 | Rule headings of `maintainability-reviewer.md` | decided (D-1) |
| S-3 | Critical row of the baseline's severity table | decided (D-2) |
| S-4 | Pre-Emit Gate, question 2 | decided (D-4) |
| S-5 | Tags and verdict of the posted report | out-of-scope — they do not change (D-6). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with no AC block. This intake amended it: it gained AC-1 to AC-4, and its stale "Ready to merge?" claim was replaced. spec-reviewer: no blocker. Its four warnings are closed in the ticket text, D-1, D-2, D-4 and D-12. implementability-probe: one round, all four ACs covered. Its two guess-points are settled in D-13 and D-1.

Split: not triggered. One deliverable, in three prompt files.

Explore: done. Read the three files, the Complexity precedent, the severity rules of the 15 agents that load the baseline, the tag rule, epic #1448, #1216, #1333, #1565, the open PRs and the evals.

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
