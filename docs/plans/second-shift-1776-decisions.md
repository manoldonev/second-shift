# Decision record — #1776 Planning never says that a standard practice is absent

Receipt: v8

## Summary

Intake and the plan interview get one new item in their list of decisions: a standard practice that is absent. `plan-reviewer` gets one new check for the same gap. The change is three short edits in two files, and it adds no lint, receipt section, checklist file or agent. The build starts from today's main, before #1766 shortens the same skill, so the file still names the Product-Essence Brief. Leave that text alone. Find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the text for intake and the plan interview goes | One bullet in `plugins/intake-toolkit/skills/plan-interview/SKILL.md`, step 2, list "How it is built". It stands directly before the "human setup" bullet. It has the words of Text 1. `interview.md` and `interviewing-baseline` do not change. | user-delegated | intent |
| D-2 | Whether intake reads that bullet | Yes. run: `grep -n "materiality bar" plugins/intake-toolkit/skills/intake/interview.md` → 13: "follow its **materiality bar** (what the user gets" | codebase-derived | fact |
| D-3 | The present rule "Never ask about it" on human setup | It stays. One sentence after it, Text 2, says that it does not cover the question whether a file defines the configuration of a provider. | user-delegated | intent |
| D-4 | "No new mechanism" and the size of the mechanism | "Not now" is always an option and carries the label "No new mechanism". "Size the mechanism to the need" still shapes the recommendation. It never removes the question. | user-delegated | intent |
| D-5 | What an unattended intake does | It follows rule 6 of the baseline. It records "Not now" as `user-delegated`, with the options and their costs in the bullet, and names the practice in its report. When "Not now" does not deliver the ticket's outcome, rule 6 gives a `deferred` row under a `pause-and-ask` region. | user-delegated | intent |
| D-6 | How the operator's "not now" is recorded | As a `user-answered` row, like any other answer. It is not a `deferred` row, and it opens no region. No text is added for this. | user-delegated | intent |
| D-7 | What keeps small work quiet | The answer must change this work, and no ADR, repo doc or earlier record decides it. One secret, flag, access grant or sign-off is no absent practice. With none, no row and no "none" line. | user-delegated | intent |
| D-8 | Where the check of `plan-reviewer` goes | One section in `plugins/review-toolkit/agents/plan-reviewer.md`, under "Additional Checks", directly before "Step Ordering Risks (all types)". It has the words of Text 3. | user-delegated | intent |
| D-9 | How strong that finding is | A Warning, never a Blocker, on every plan type. A decision in the plan or in the repo closes it. The agent names the practice and what its absence costs, and proposes no design. | user-delegated | intent |
| D-10 | Proof that the text works | Seen in single Opus runs on a made-up repo. run: `the changed text on a first-deployment ticket, asked and unattended` → question 1 is infrastructure as code with three costed options; unattended, "Not now" as `user-delegated` and named in the report. run: `today's text and the changed text on a bug ticket` → no question from either | codebase-derived | fact |
| D-11 | Proof for `plan-reviewer` | Seen in single Opus runs. run: `the changed agent on a deployment plan without the decision` → a Warning on infrastructure by hand. run: `the same plan with "Not now" recorded` → no finding on it | codebase-derived | fact |
| D-12 | Tests and evals | The build adds none. No test in this repo can check instruction text, and CI runs no model. The calling session repeats the trial on the pull request's text before the merge. | user-delegated | intent |
| D-13 | PR title and trailer | `feat(intake-toolkit,review-toolkit): intake and plan review name a standard practice that is absent`. It is not breaking. The `Changelog:` trailer says that an intake can ask one more question, and `Migration: none.` | user-delegated | intent |

Options weighed:

- D-1: (a) one bullet in the list that intake and the plan interview both read — one text for two callers, about 100 words; (b) a rule in `interviewing-baseline` — also reaches `grill-me`, and makes the longest file longer; (c) a section in `interview.md` — the plan interview does not read it. The agent (user-delegated) chose (a) because the ticket names both callers and wants text in the present protocol.
- D-3: (a) keep the rule and add one sentence — a secret still gives no question; (b) leave the rule alone — two instructions fight over the settings of a provider; (c) take "third-party configuration" out of the rule — the setup row for a plain setting is lost. The agent (user-delegated) chose (a) because the reported failure is exactly this clash.
- D-4: (a) "Not now" carries the present label — rule 6 and the lint then cover it with no new rule; (b) a label of its own — one more form for each reader. The agent (user-delegated) chose (a) because it adds nothing.
- D-5: (a) rule 6 as it stands, and a line in the report — the operator reads it before the launch; (b) always a `pause-and-ask` region — each unattended intake of a deployment stops for a "not now". The agent (user-delegated) chose (a) because the practice is recorded and shown, which is what the ticket asks.
- D-6: (a) `user-answered` — the answer is a decision; (b) `deferred` — it needs an owner, a date and a region, and can stop a build. The agent (user-delegated) chose (a) because the ticket says that "not now" is a valid answer.
- D-7: (a) three short limits in the bullet — no question on an ordinary fix; (b) a list of areas or practices — a checklist, which the ticket rules out. The agent (user-delegated) chose (a) because the ticket states these limits.
- D-8: (a) an own section under "Additional Checks" — runs on every plan type; (b) a line in "Plan Omissions" — that table is about files. The agent (user-delegated) chose (a) because an absent practice is not a file.
- D-9: (a) Warning — the plan can go on, and the human decides; (b) Blocker, as for a decision with no ledger row — each first deployment is blocked; (c) Note — easy to skip. The agent (user-delegated) chose (a) because the agent's own rule says Warning for a gap that leaves the main path working.
- D-12: (a) a few single runs before the merge — minutes, and they show the three points; (b) a new eval case — a fixture and a baseline to keep. The agent (user-delegated) chose (a) because the ticket wants text only.
- D-13: (a) `feat` — a minor release; (b) `docs` — a patch that hides a new question. The agent (user-delegated) chose (a) because an intake asks something that it did not ask before.

## Exact text

Text 1, the new bullet (D-1, D-4, D-5, D-7). It has the indent of its neighbors:

> - an absent standard practice — check two things about the area that this work touches. Which standard practice of the area is absent here? What does this work configure by hand that no file records? Admit an answer only when it would change this work and no ADR, repo doc or earlier record decides it. One secret, flag, access grant or sign-off is human setup, below. Each admitted practice is a decision question, also when you would recommend to wait. Its options give the cost of each, and "Not now" is always one of them, as the "No new mechanism" option. An unattended intake settles it by the baseline's rule 6 and names the practice in its report. With no such practice, write no row and no "none" line,

Text 2, one sentence in the "human setup" bullet, directly after "Never ask about it, not even whether it exists already, and reopen no settled row for it." (D-3):

> Whether a file should define third-party configuration is not this item: it is the one above.

Text 3, the new section in `plan-reviewer.md` (D-8, D-9):

> ### Absent Practice (all types)
>
> Check two things about the area that the plan touches. Which standard practice of the area is absent here? What does the plan configure by hand that no file records? Report each answer as one **Warning**, never a Blocker, when it would change this plan and neither the plan nor the repo holds a decision on it. Name the practice and what its absence costs, and leave the choice to the human. A recorded "not now" is a decision. One secret, flag, access grant or sign-off gives no finding.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. All three points are about what a model session does with instruction text. D-10 and D-11 hold what was seen, and D-12 says who repeats it.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The question on an absent practice | decided (D-1, D-4) |
| S-2 | An ordinary ticket with no such practice | decided (D-7) |
| S-3 | The record and the report of an unattended intake | decided (D-5) |
| S-4 | The finding of `plan-reviewer` | decided (D-8, D-9) |
| S-5 | The review of a pull request | out-of-scope — the ticket leaves it until the measurement of #1565 is read |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: one blocker and six warnings. The blocker is the clash with the "human setup" rule, which D-3 settles. D-5, D-6, D-7, D-9 and D-12 settle the warnings that need an answer. No implementability-probe, because the ticket has no AC block.

Split: not split. Three short edits in two files.

Explore: done. Read the protocol, the interview stage, the agent and the record of #1766 on main at `c70944af`. Tried the text on a copy in single agent runs.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
