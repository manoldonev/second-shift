# Decision record — #1585 Written rules on test exemptions, toolkit arrows and Critical findings do not match their neighbors

Receipt: v6

## Summary

The ticket makes three written rules agree with their neighbors. The receipt lint refuses a new receipt whose test exemption cites no operator decision. Rule 3 of `docs/namespaces.md` lists every use between toolkits and says what happens when the other toolkit is absent. The Performance and Test coverage lists of the review agree with the general rule for Critical findings.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who may exempt a criterion from a test | An unattended intake may exempt a criterion that is only docs or instruction text. It records a `user-delegated` row and lists the exemption in its report. An `exempt`, `holds` or `unchecked` line about behavior stays the operator's own answer. | user-answered | intent |
| D-2 | How the lint tells a new receipt from an old one | By the receipt version. The rule starts at v7, as a new row `Exemption rows` in both `receipt-versions` tables. A receipt below v7 lints as today, committed or not. The lint reads no git state. | user-delegated | intent |
| D-3 | What the present records and receipts declare | None is above v6, so the v7 rule reaches none of them. run: `git grep -hE '^Receipt: v([7-9]\|[1-9][0-9])' origin/main -- docs/plans \| wc -l` → 0; the same pattern over the receipts in `.claude/pipeline-state/` → 0. 144 committed exemption lines name no `D-n`, so a rule with no version would refuse old records. | codebase-derived | fact |
| D-4 | Contract of the new lint rule, `ledger-lint.sh --receipt` | Inputs: each `exempt`, `holds` or `unchecked` line of `## Test intent` in a receipt at v7 or higher (required: at least one `D-n` id anywhere on the line). Outputs: exit 0 when at least one cited id is a declared row of Kind `intent`; `--receipt-version` prints 7. Errors: exit 1 when the line cites no id, only undeclared ids, or only `fact` or `open` rows. The message names the criterion, the form and the remedy. Exit 2 stays a usage error. At v7 a line that gives only ids after the dash also exits 1, as a line with no reason. Changed in build: the id that v7 requires also passed the check for a missing reason. | user-delegated | intent |
| D-5 | Whether a `ticket-sourced` row satisfies the rule | Yes, when its Kind is `intent`. That is the operator's answer in a ticket comment. Departs from the ticket's Decisions section: the text allowed only `user-answered` or `user-delegated`. | user-delegated | intent |
| D-6 | Who checks wording against behavior | The intake session judges each line. `implementability-probe` then checks it cold: it reports an `exempt`, `holds` or `unchecked` line on a behavior criterion as a `[human]` guess-point, unless a cited row records the operator's decision on that very line. A `user-delegated` row counts only when it says that the operator gave this very choice to the agent. The lint does not judge it. The lane review keeps its present rule. Changed in build: a line that cited a `user-answered` row on another subject passed both the lint and the probe. | user-delegated | intent |
| D-7 | What an intake that cannot ask does with a behavior criterion | It writes no exemption. The Test intent line states the behavior. It adds a `deferred` row under a `pause-and-ask` region that holds the question, and it names the question in its report. The operator must settle the question in the receipt before the launch. `receipt.md`, `interviewing-baseline/SKILL.md` and the hand-off say so. Changed in build: the scheduler reads the form of a line from the record's first commit, so an answer on the branch after the launch has no effect on it. | user-delegated | intent |
| D-8 | Which instruction files state the exemption rule | `receipt.md` (template at v7, the Test intent bullet, the hand-off that lists each exemption) and `interviewing-baseline/SKILL.md` (version table, Test intent section, example lines). The sentence "no receipt version names them" goes, and so does its copy in the header of `ledger-lint.sh`. | user-delegated | intent |
| D-9 | The intake-toolkit to design-toolkit arrow | Sanctioned, as optional. It covers the two spec skills that Requirements runs on a design handoff. Rule 3 says what intake does when design-toolkit is absent. | user-answered | intent |
| D-10 | What intake does when design-toolkit is absent | It says so and takes the rough-input route, with the link beside the input. `requirements.md` gains this sentence, because it has no absent case today. run: `git show origin/main:plugins/intake-toolkit/skills/intake/requirements.md \| grep -ciE 'design-toolkit.*(absent\|not installed)'` → 0 | user-delegated | intent |
| D-11 | Other uses that rule 3 does not list | Rule 3 lists two more. First, design-toolkit to intake-toolkit, optional: the design skills name `grill-me`, `/intake-toolkit:intake` and `interviewing-baseline` "where installed". When it is absent, an unresolved point stays an Open Question. Second, the design-toolkit to review-toolkit bullet also names `reviewer-baseline`, which four design agents preload. When it is absent, Claude Code skips the preload and they run without the shared protocol (https://code.claude.com/docs/en/sub-agents, "Preload skills into subagents"). "Exactly three" goes, with no new count. | user-delegated | intent |
| D-12 | Absence text for the intake-toolkit to review-toolkit arrow | This arrow is not optional. When review-toolkit is absent, a route that owes a `spec-reviewer` pass escalates and does not go on without it. A bug report and a design handoff owe none. Split falls back to the session's own reads when `codebase-explorer` fails. The fan-out is recorded as failed. run: `git show origin/main:plugins/intake-toolkit/skills/intake/requirements.md \| grep -c 'failing to return'` → 1; `git show origin/main:plugins/intake-toolkit/skills/intake/split.md \| grep -c 'A failed explorer'` → 1 | codebase-derived | fact |
| D-13 | Mentions that are not uses | Names in comments and descriptions of a caller are not arrows. The audit-toolkit names in intake files are HTML comments. The intake-toolkit names in review-toolkit describe who dispatches a file. Rule 3 needs no line for them. | user-delegated | intent |
| D-14 | Severity of the Performance and Test coverage items | Split by item. A Performance item is Critical only when it hurts at today's data size, otherwise a Warning. A missing test for new public behavior, for deferred or background work, or for a correctness-bearing computation stays Critical, as an exception that the general rule names. The repo's own review rules still win in both sections. | user-answered | intent |
| D-15 | How a reviewer knows today's data size | From evidence it can cite: the repo's `## Performance budgets`, a limit or a count in the code, or a caller that can send a large request today. With no evidence, the finding is a Warning and says that the size is unknown. | user-delegated | intent |
| D-16 | Which Performance items the test covers | N+1 access, missing index, unbounded result sets and O(n²). The amplification rule keeps its own test, which already agrees with the general rule. A record-named cost risk follows the rule that fits it, and is a Warning when none fits, in the checklist and in `performance-reviewer.md`. Changed in build: a named risk such as retained jobs fits no rule above it, so it had no severity. | user-delegated | intent |
| D-17 | The Pre-Emit Gate, question 2 | It gains three exceptions. A finding under the four items of D-16, or under the amplification rule, passes when it cites the diff line and states the cost and how it grows. It is then a Warning unless D-14 or the amplification rule makes it Critical. A record-named cost risk passes when it cites the record row or region and the diff line that carries the cost, and states the worst-case bound. The section's Warning list keeps the gate it has today, except for a cost that the record names. One of the three missing-test items passes when it cites the unit in the diff and what shows the gap: the search that found no test, or the tests it has and the case that they miss. Changed in build: a new job with only a success test is Critical in the section, and no search finds "no test" for it; and the gate dropped a record-named cost risk that the section requires as a finding. | user-delegated | intent |
| D-18 | The dispatched reviewers | `performance-reviewer.md` gets the same severity rule as the checklist, for the same four items. `test-coverage-reviewer.md` and the `reviewer-baseline` table do not change. They already keep a missing test Critical through "a rule that your own prompt makes Critical". | user-delegated | intent |
| D-19 | Tests of the lint rule | New cases in `ledger-lint-selftest.sh`. At v7: each of the three forms with no id, with an undeclared id and with only a `fact` row is refused. Each form with a `user-answered`, a `user-delegated` or a `ticket-sourced` intent row passes. The same uncited lines at v6 pass. A new fixture `valid-receipt-v7.md` follows the prose of `receipt.md`. The case that expects version 6 expects 7, and the case that lifts a fixture to the highest version uses the v7 fixture. | user-delegated | intent |
| D-20 | Exemptions of AC-2, AC-3 and AC-4 | All three are exempt. Each is only docs or instruction text, and the repo forbids a test that greps for prose. The operator gave wording-only exemptions to the agent for this batch: "Delegate wording-only skips". The review reads the diff. | user-delegated | intent |
| D-21 | A CI check for the arrows | None. No criterion asks for one, and the arrows are prose that rarely changes. The ticket now lists it under "Not in scope". | user-delegated | intent |
| D-22 | The no-archeology lint | New prose and comments write the placeholder `D-n`, never a numbered id, so no baseline count goes up. New selftest titles carry no id. run: `git show origin/main:scripts/no-archeology-baseline.tsv \| grep -c 'intake-toolkit/skills'` → 6 counted files | codebase-derived | fact |
| D-24 | What an intake that can ask does with a wording-only criterion | It asks, as `receipt.md` says today, and records the answer: `user-answered`, or `user-delegated` when the operator says "your call". An intake is unattended when its caller told it to ask nobody, or when the session has no operator to answer. | user-delegated | intent |
| D-23 | Replay of the changed review text | Ship it with no replay, and say so in the PR body. The operator already decided that prompt changes of the review overhaul ship as built and are measured once at the end. This change removes a contradiction and claims no better detection. | user-delegated | intent |

Options weighed:

- D-1: (a) delegate wording-only exemptions — unattended intakes can go on, and each exemption is recorded and reported; (b) keep every exemption with the operator — each unattended intake stops on prose. The operator chose (a) through the question dialog on 2026-12-22.
- D-2: (a) a receipt version — the mechanism that every earlier rule used, and it leaves old files alone; (b) ask git whether the file is committed — the lint is offline and also reads files outside a repo; (c) No new mechanism: apply the rule to every receipt — it refuses old records. The agent chose (a) because of AC-1.
- D-4: (a) at least one cited `intent` row — short, and a reason may also name a fact row; (b) every cited id must be an `intent` row — it refuses a line that also points at evidence; (c) `holds` and `unchecked` accept no `user-delegated` row — stricter, but it refuses an operator who said "your call", and the ticket's text allows it; (d) at least one cited `intent` row, and text beside the ids — a line still has to give its reason. The build chose (d) because (a) let a citation stand in for the reason.
- D-5: (a) accept it — an answer in a ticket comment is the operator's; (b) refuse it — the intake would have to mislabel that answer. The agent chose (a) because AC-1 says "an operator provenance", and the lint already counts the three as human decisions.
- D-6: (a) the probe — it already reads the ticket and the record cold before the lint, at the cost of a few sentences; (b) the lane review — it is later, after the build has skipped the test, and it edits dev-pipeline; (c) No new mechanism: only the intake session — loses the second reader; (d) the probe, which also checks that the cited row decides the line — one more condition in the same paragraph. The build chose (d) because (a) passed a behavior line that cites the operator's answer on another subject.
- D-7: (a) a `pause-and-ask` region — nothing is decided for the operator, and the build stops until the answer; (b) stop with no receipt — loses the finished work; (c) write the behavior line alone — a criterion that no test can prove turns the run red later; (d) a `pause-and-ask` region, with the text that the operator must settle it before the launch — the answer takes effect, and the region still stops a run that starts too early; (e) let the scheduler read the form from the head — a build could then exempt a criterion itself, and it edits dev-pipeline. The build chose (d) because (a) lets the operator answer where the run ignores the answer.
- D-8: (a) both files — the baseline owns the contract; (b) `receipt.md` alone — it leaves the owner contradicting the lint. The agent chose (a) because of `docs/testing.md`, which asks a tighter lint to move its prose.
- D-9: (a) allow it as optional — it matches what intake does; (b) refuse it — intake loses the design handoff route. The operator chose (a) through the question dialog on 2026-12-22.
- D-10: (a) the rough-input route — the same route that a `figma.com` link without the provider takes; (b) stop and ask for an install — safer for fidelity, but the arrow is optional. The agent chose (a) because the file already has that route.
- D-11: (a) list both uses — AC-3 asks for every one; (b) list only the arrow that the operator approved — the list stays incomplete, and the criterion fails. The agent chose (a) because both uses ship today and both degrade.
- D-13: (a) no line — the rule stays about uses; (b) list the mentions — the rule gets noise that no install depends on. The agent chose (a) because nothing breaks when the named plugin is absent.
- D-14: (a) split by item — each item gets the severity that fits it; (b) the general rule wins — a missing test drops to a Warning; (c) the lists win — a missing index with no effect today blocks a merge. The operator chose (a) through the question dialog on 2026-12-22.
- D-15: (a) cited evidence, and a Warning when there is none — it follows the general rule's "a concrete failure you can describe"; (b) Critical when the size is unknown — it restores the conflict. The agent chose (a) because of D-14.
- D-16: (a) the four items — amplification already has the same test in its own words; (b) one test for all six — it rewrites a rule that has no conflict; (c) the four items, and a Warning for a record-named risk that fits no rule — every item has a severity. The build chose (c) because (a) left that risk with none.
- D-17: (a) two exceptions at the gate — the findings stay reportable at the severity that the operator chose; (b) an exception for the whole section — it adds Warnings that nobody asked for; (c) No new mechanism: leave the gate — loses the Warning, because question 2 drops a finding with no failure today; (d) two exceptions, and the missing-test one also accepts the existing tests with the case that they miss — a partly tested unit passes the gate at the section's severity; (e) (d), and a third exception for a record-named cost risk — the risk that the operator recorded reaches the report. The build chose (e) because D-14 keeps a partly missing test Critical, and AC-4 lets the gate drop no Performance item for having no failure today.
- D-18: (a) edit the performance agent too — both paths give one severity; (b) the checklist alone — the dispatched seat still calls the same finding Critical. The agent chose (a) because the baseline makes a prompt's own rule Critical.
- D-19: (a) new cases and a v7 fixture — they follow the suite's pattern for v4, v5 and v6; (b) edit the v6 fixture to cite a row — it loses the proof that a v6 receipt still passes. The agent chose (a) because AC-1 has both halves.
- D-20: (a) exempt all three — honest, and the review reads the text; (b) a selftest that greps the files — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-21: (a) no check — the scope stays with the criteria; (b) a grep for each pair of plugin names — it also matches comments and descriptions. The agent chose (a) because no criterion needs it.
- D-24: (a) it still asks — the operator's answer covers unattended intakes only; (b) every intake exempts wording itself — fewer questions, but it widens what the operator allowed. The agent chose (a) because the ticket says "An unattended intake may exempt".
- D-23: (a) ship with no replay and say so — no cost, and the effect stays unmeasured; (b) a small replay — it costs a scored run that the overhaul keeps for its end. The agent chose (a) because of that standing rule.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: at v7 the lint refuses an `exempt`, a `holds` and an `unchecked` line that cite no declared `intent` row, naming the criterion, and the same lines at v6 still lint clean
AC-2: exempt — instruction text that a model reads; no model-free test proves it (D-20)
AC-3: exempt — docs and instruction text; the repo forbids a test that greps for prose (D-20)
AC-4: exempt — review instruction text that a model reads (D-20)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `ledger-lint.sh --receipt` and `--receipt-version` | contract (D-4) |
| S-2 | The receipt template and the exemption rule | decided (D-8) |
| S-3 | The report of an intake with exemptions | decided (D-1) |
| S-4 | A behavior criterion that an unattended intake cannot settle | decided (D-7) |
| S-5 | A design handoff with no design-toolkit installed | decided (D-10) |
| S-6 | Severity of a Performance finding | decided (D-14) |
| S-7 | A Performance finding with an unknown data size | decided (D-15) |
| S-8 | The tag and verdict rules of a posted review | out-of-scope — `review-lead/SKILL.md` owns them, and they do not change. |

## Checks

- `bash scripts/check-no-archeology.sh`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: a written ticket, amended. spec-reviewer: needs revision, no blocker and 9 warnings. D-2, D-4 to D-8, D-10, D-11 and D-15 to D-18 settle them. The operator was not present, so each new choice is delegated. The probe ran in full: every criterion covered, 3 guess-points, settled in D-24, D-17 and D-12.

Split: not triggered. One small lint rule with its tests, and prose in seven files.

Explore: done. Read the lint, its selftest, the receipt contract, rule 3, the uses between the toolkits, the checklist, the reviewer agents and the run.sh lint calls. Ran today's lint over all the local receipts.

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
