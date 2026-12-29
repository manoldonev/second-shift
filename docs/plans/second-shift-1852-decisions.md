# Decision record — #1852 Intake asks a cold session what is most likely wrong with the plan

Receipt: v8

## Summary

Intake gets one more check at its end. A fresh read-only agent reads the finished record and names at most three points that are most likely wrong. The intake session settles each point before the probe runs. A proven point corrects the plan. A doubt that nobody can settle is written into the plan. The build, the review, the record lint and the scheduler do not change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: point, proven, refuted, too small, doubt and unattended intake are used as the ticket defines them.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the question is tested before it is built | Yes, on 10 plans with a bar fixed first. The test passed with one line at its limit: 3 of 6 good plans got a false alarm. No right decision got worse. All 4 known faults were named. From: F-1, F-2, F-7, F-8, F-9, F-25 | user-answered | intent |
| D-2 | Whether to build it after that result | Yes. The intake session drops the points that are too small itself. It does not bring them to the operator. | user-answered | intent |
| D-3 | Where the question lives | In a small agent of its own in intake-toolkit. It runs before the probe, so the probe reads each changed decision. The text of the probe does not change. From: F-20, F-21, F-22, F-24 | user-answered | intent |
| D-4 | A doubt, and nobody is there | The intake goes on. The doubt is written into the row, and the report names it. No stop. From: F-17 | user-answered | intent |
| D-5 | A proven point against the operator's own answer or the ticket's text, and nobody is there | That ticket waits for the operator. Other tickets go on. | user-answered | intent |
| D-6 | Who may skip the step | Only the operator. The text says so, and nothing refuses a record without the step. | user-answered | intent |
| D-7 | What "too small" means | The point is true, but it changes nothing in what gets built, or the plan already covers or accepts it. These are the reasons that the test gave for its class of true but harmless points. The rule stands in the text for the intake session, not in the question. | user-delegated | intent |
| D-8 | The wording of the question | The tested text, word for word. No line about missing data. The present cases cannot show whether such a line helps, because it would be fitted to the misses that suggested it. From: F-4 | user-delegated | intent |
| D-9 | What the agent reads | The code and two files in the scratch folder of the session: the ticket body, and a copy of the record that ends before the evidence fold. The step lines and the `From: F-n` marks stay in the copy, as in the second test. The agent opens no other file of the intake. | user-delegated | intent |
| D-10 | Name and settings of the agent | `plan-questioner`. Tools Read, Grep and Glob. Model opus, effort high. No `maxTurns`, because the test runs had none and some made more than 40 tool calls. From: F-3 | user-delegated | intent |
| D-11 | When the step runs | Once for each ticket or slice, after the record is written and before the probe. Also with no criteria and in an unattended intake. Not when the record has no `D-n` row. A run that fails is not repeated. From: F-30 | user-delegated | intent |
| D-12 | How the intake session settles a point | It runs the named check, or a cheaper one that settles the same point, when that is cheap and changes nothing outside a scratch folder. Only a command output, an opened source line or the tool's official documentation proves or refutes a point. An argument alone leaves a doubt. From: F-13, F-27 | user-delegated | intent |
| D-13 | A proven point, on a row that the operator did not decide | The row is corrected in place with the proof. When the correction would depart from the ticket or needs a decision of the operator, it is handled as a point against the ticket's text. All that rests on the row is corrected with it: its bullet, other rows, test intent, checks and summary. From: F-15 | user-delegated | intent |
| D-14 | A proven point against the operator's answer or the ticket's text, with the operator there | The question is asked once more, with the proof beside the earlier answer. The second answer stands. When the operator keeps the plan against the proof, the row says so, so that the build and the review see it. A ticket sentence that no row holds gets a row for this. This is a sixth exception to "never ask again", and it covers the question of D-15 too. "Amend the ticket" runs again for a row that the operator changed. From: F-14, F-26 | user-delegated | intent |
| D-15 | A doubt, with the operator there | One question. The first option keeps the plan as it is, because nothing is proven. When the operator keeps it, the row stays as it is. | user-delegated | intent |
| D-16 | What an unattended intake writes when a ticket waits | The row becomes `deferred` with Kind `open`, under a `pause-and-ask` region. A ticket sentence that no row holds gets such a row. The same holds for a proven point whose correction needs a decision of the operator. Its bullet keeps the earlier words, the proof, the options and the recommendation. At least one surface row cites it as `decided` or `contract`, and the intake adds one when none does. The present lint then refuses the record. The intake sets no sizing label. | user-delegated | intent |
| D-17 | Where a doubt stands | In the row, before a departure sentence or the evidence that must end the cell. When no row holds the point: on the `Requirements:` line, in one sentence. The build and the review read the whole record. | user-delegated | intent |
| D-18 | How the record shows the step | On the `Requirements:` line: the number of points and what happened to each: changed, kept by the operator, refuted, too small, doubt or waiting. A waiting point changes to changed or kept when the operator settles it. It never says that the plan was checked or is right. No step line of its own and no new record version. From: F-29 | user-delegated | intent |
| D-19 | A step that does not run or gives no usable answer | The `Requirements:` line says so with the reason, and the intake goes on. An answer that is cut short counts with the points that it holds, and the line says that it was cut. | user-delegated | intent |
| D-20 | A point about something open to everyone, or about an old leak | The outsider rules of the interview stage apply, also to a doubt in an unattended intake. An old leak is told to the operator in the chat only, with no place in the record. The point counts as too small on the line, so the record shows no leak. | user-delegated | intent |
| D-21 | Whether instruction text and docs get a test | No. The repo's rule says that wording needs no test, and CI runs no model. The operator gets the list of these criteria in the report. | user-delegated | intent |
| D-22 | What is read after the merge | The `Requirements:` lines of the first ten records with the step, as PM-1 of the ticket. It counts the points, what happened to them, and the changed rows that were changed back. No model test. | user-delegated | intent |
| D-23 | What a waiting record does at a launch | The lint refuses a `decided` or a `contract` surface that cites the open row. The scheduler then ends with `env-receipt-invalid` and exit 3 before it claims. With no such surface the lint passes, so the surface row of D-16 is needed. run: `grep -c "an open row under pause-and-ask region" plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh` → 1 | codebase-derived | fact |
| D-24 | Which present sentences become false or incomplete | Seven in the intake text. The table of who emits what lacks the step. "A receipt that waits for an answer" and rule 6 allow only questions that a delegation does not cover. `receipt.md` says that the probe and the retry check are what runs after the write. Its gate 3 names the later steps that run it again. The baseline counts five exceptions to "never ask again". The gates table has no row for the step. run: `grep -c "Five exceptions" plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` → 1 | codebase-derived | fact |
| D-25 | Whether an agent may ship with no turn limit | Yes. The deadline check reads only agents that set `maxTurns`, and five shipped agents set none. run: `grep -L "^maxTurns:" plugins/*/agents/*.md \| wc -l` → 5 | codebase-derived | fact |
| D-26 | Whether intake announces the step and how to skip it | No. The skill text names the skip, and no new text is shown in each intake. | user-delegated | intent |

Options weighed:

- D-1: (a) test 10 plans first — about $10 and the checking, and the build waits; (b) do not build it, and run the full intake more often — no cost here, but no present check asks this question; (c) build now, with no test — false alarms land in real tickets. The operator (user-answered) chose (a) because all plans of the first test were wrong ones. Operator: "Test 10 plans first (Recommended)"
- D-2: (a) build it — about $1 and 1.5 minutes for each intake, and the checking of one to three points; (b) No new mechanism: do not build it — wrong plans go on to the build as today. The operator (user-answered) chose (a) because the test passed. Operator: "Yes, build it (Recommended)"
- D-3: (a) a small agent of its own — one more line of agent description in every session with the plugin; (b) No new mechanism: put it into the present probe — the probe is told not to judge, has 30 turns and skips a ticket with no criteria; (c) the present `plan-reviewer` — it has long checklists and no limit of three points. The operator (user-answered) chose (a) because it keeps the tested question. Operator: "Small agent of its own (Recommended)"
- D-4: (a) go on, with the doubt written down — a real fault can get built, but the build, the review and the report show the doubt; (b) stop when the bad result cannot be undone — a rare new stop; (c) always stop — one doubt holds a ticket until the operator returns. The operator (user-answered) chose (a) because it adds no stop. Operator: "Go on, doubt written down (Recommended)"
- D-5: (a) that ticket waits — one question for the operator, and a new reason to wait; (b) build it as answered — it can pay for a build that is known to be wrong; (c) the agent changes the answer and says so — it overrules the operator. The operator (user-answered) chose (a) because only the operator changes such an answer. Operator: "That ticket waits for you (Recommended)"
- D-6: (a) only the operator, as text — a session can still ignore it; (b) any session, with a reason — the step will be missing where it is needed; (c) the lint refuses a record without it — a new refusal that can block a launch. The operator (user-answered) chose (a) because it adds no refusal. Operator: "Only you, as text (Recommended)"
- D-7: (a) the two reasons of the test, in the text for the session; (b) a line in the question — the question was tested without it; (c) no definition — each session draws its own line. The agent (user-delegated) chose (a) because it matches what was measured.
- D-8: (a) the tested text; (b) one more line about missing data — the misses that suggested it are the only cases for it. The agent (user-delegated) chose (a) because only this text was tested.
- D-9: (a) a cut copy in the scratch folder — one shell command, and the fold is not in it; (b) paste the record into the task message, as in the tests — the session writes the whole record out again; (c) the path of the whole record — the findings of others are one read away. The agent (user-delegated) chose (a) because it keeps the findings out at no cost.
- D-10: (a) no turn limit, as tested; (b) 30 turns, as the probe — some test runs made more tool calls than that; (c) 60 turns with a deadline — one more text beside the question. The agent (user-delegated) chose (a) because it is the tested setting.
- D-11: (a) before the probe — about 1.5 minutes more, and the probe reads the changed rows; (b) beside the probe — faster, and nobody cold reads the changed rows; (c) only with criteria, as the probe — plans with no criteria list had faults too. The agent (user-delegated) chose (a) because a corrected row can be wrong as well.
- D-12: (a) only evidence settles a point; (b) the session's own judgment — the same reasoning that wrote the row would judge it. The agent (user-delegated) chose (a) because the test used this rule.
- D-13: (a) correct the row with the proof; (b) ask the operator each time — questions on facts that the code answers. The agent (user-delegated) chose (a) because a fact is never a question.
- D-14: (a) ask once more; (b) keep the answer and name the proof — the operator is there and does not hear of it before the build; (c) change the row — it overrules the operator. The agent (user-delegated) chose (a) because it is the rule for a late finding too.
- D-15: (a) one question, the present plan first; (b) write the doubt down as in an unattended intake — the operator could often settle it in one word. The agent (user-delegated) chose (a) because a doubt was rare in both tests.
- D-16: (a) the present form of a waiting record, with a surface row that cites it; (b) the same form with no surface row — the lint passes, the run starts and stops in the middle; (c) a new lint rule — a new refusal that the operator did not choose. The agent (user-delegated) chose (a) because the ticket then waits with no new rule.
- D-17: (a) the row, else the `Requirements:` line; (b) an open region with a default — a default can only be used where a reversal is cheap; (c) a new row — a doubt is no decision. The agent (user-delegated) chose (a) because the line already tells what the step found.
- D-18: (a) the `Requirements:` line, as for the probe; (b) a step line of its own — a new record version, and changes in the lint and in the fixtures. The agent (user-delegated) chose (a) because it needs no code.
- D-19: (a) say it and go on; (b) stop the intake — a new stop; (c) run it again — more cost with no observed case. The agent (user-delegated) chose (a) because the step may not become a stop.
- D-20: (a) the present outsider rules; (b) the same handling as for each other point — a record can be public and would show where a leak is. The agent (user-delegated) chose (a) because the operator decided those rules.
- D-21: (a) no test for text; (b) a search for sentences in the text — a test cannot prove prose. The agent (user-delegated) chose (a) because the repo's rule says so.
- D-22: (a) read ten records once; (b) a new scored run — it costs money again; (c) nothing — a step that always finds something small stays unseen. The agent (user-delegated) chose (a) because the records are there anyway.
- D-26: (a) no notice — an operator who does not read the skill does not learn of the skip; (b) a printed notice, as for the fan-out — one more text in each intake. The agent (user-delegated) chose (a) because the ticket names no notice, and a new text in each intake is for the operator to decide.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: the new agent passes the frontmatter check, a skill starts it, and its tools line grants only Read, Grep and Glob
AC-2: exempt — the wording of a prompt, which the review compares with the ticket (D-21)
AC-3: exempt — instruction text for a session, and CI runs no model (D-21)
AC-4: exempt — instruction text for a session, and CI runs no model (D-21)
AC-5: exempt — instruction text for a session, and CI runs no model (D-21)
AC-6: a record whose decided or contract surface cites an open row under a pause-and-ask region is refused by the lint, and a launch on a refused record stops before the claim
AC-7: exempt — instruction text for a session, and CI runs no model (D-21)
AC-8: a record of the present version still lints clean, and the lint asks for no new section or step line
AC-9: exempt — docs, descriptions and tables (D-21)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The questions that the operator gets on a point | decided (D-14) |
| S-2 | The question on a doubt | decided (D-15) |
| S-3 | A row with a doubt in it | decided (D-4) |
| S-4 | A record that waits, and the refusal at the launch | decided (D-16) |
| S-5 | The report of an unattended intake | decided (D-5) |
| S-6 | The `Requirements:` line | decided (D-18) |
| S-7 | An answer of `NONE` | decided (D-18) |
| S-8 | A step that failed or was cut short | decided (D-19) |
| S-9 | A step that the operator skipped | decided (D-6) |
| S-10 | A record with no decision row | decided (D-11) |
| S-11 | The agent in the list of each session | decided (D-10) |
| S-12 | The build prompt and the review | out-of-scope — they read the record as today |
| S-13 | An interview in plan mode | out-of-scope — the ticket is about intake |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`
- `grep -qx "tools: Read, Grep, Glob" plugins/intake-toolkit/agents/plan-questioner.md`

## Intake steps

Requirements: a thin ticket with no criteria. The new body has nine criteria, drafted from the operator's answers. spec-reviewer: one blocker, on what the agent gets, closed by D-9. Seven warnings, settled in D-13 to D-18, D-20 and D-24 and in the criteria. The plan questions did not run, because this ticket builds that step. The implementability probe ran on the finished record. It found each criterion covered, no departure and no blocking guess-point. Its five guess-points are settled in D-14, D-18, D-20, D-24 and D-26.

Split: not split. One agent file and the text around it fit one build.

Explore: done. Read the intake stages, the shared interview rules, the probe, the record lint, the launch path of the scheduler, and the two tests of the question.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no criterion moved. PM-1 is new (D-22).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: replay-evidence-transfer opus 6 · good-plan-base-rate opus 6 · claim-lifecycle-walk opus 6 · rung-overlap-and-seams opus 6 · premortem opus 6
Tally: rows added 10 · snapshot claims overturned 1 · questions added 0
Ids: the ids of the snapshot are not the ids of the ledger above.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | replay-evidence-transfer | The totals of the first test are the loose count; the strict one is 11 of 16 plans and 29 of 35 points | new | became D-1 |
| F-2 | replay-evidence-transfer | Only one of the 16 plans records every check of intake | already-had | already had — D-1 |
| F-3 | replay-evidence-transfer | The tested setup had no turn limit and no shell; the probe has 30 turns and Bash | new | became D-10 |
| F-4 | replay-evidence-transfer | One missed fault rested on a library that the test folder did not hold | new | became D-8 |
| F-5 | replay-evidence-transfer | One missed fault stood on lines that the session had opened | not material | not material — it confirms one miss |
| F-6 | replay-evidence-transfer | One missed fault was about sparse records, and the session named three other true points | not material | not material — it confirms one miss |
| F-7 | good-plan-base-rate | 221 plans of this repo merged since 2026-10-16, and 69 look clean | new | became D-1 |
| F-8 | good-plan-base-rate | Most clean plans are younger than seven days | new | became D-1 |
| F-9 | good-plan-base-rate | A plan that looks clean had a decision reversed 20 days later | new | became D-1 |
| F-10 | good-plan-base-rate | A trial by hand on four clean plans gave no point worth a change | not material | not material — the session knew the later history |
| F-11 | good-plan-base-rate | Some points of a merged plan cannot be settled at intake | already-had | already had — D-4 |
| F-12 | good-plan-base-rate | A row marked as changed in the build is a poor sign of a fault | not material | not material — the test used unmarked plans |
| F-13 | claim-lifecycle-walk | A wrong fact row passes the lint and can be corrected from the installed library | new | became D-12 |
| F-14 | claim-lifecycle-walk | "Never ask again" has no exception for a point of this check (`interviewing-baseline/SKILL.md:33`) | new | became D-14 |
| F-15 | claim-lifecycle-walk | A ticket sentence that is false about the code has no route of its own (`receipt.md:99`) | new | became D-13 |
| F-16 | claim-lifecycle-walk | An unattended intake can record an open point in three ways, and the lint passes all three | already-had | already had — D-4 |
| F-17 | claim-lifecycle-walk | A parked row fails the lint when a contract surface cites it, and a doubt in the row passes | new | became D-4 |
| F-18 | claim-lifecycle-walk | A corrected row can ask for gate 3, the retry check and the lint again | already-had | already had — D-11 |
| F-19 | rung-overlap-and-seams | Only one of the 16 records names the spec reviewer, the probe and the fan-out | already-had | already had — D-1 |
| F-20 | rung-overlap-and-seams | No present check asks whether a decision of the finished record is wrong | new | became D-3 |
| F-21 | rung-overlap-and-seams | `plan-reviewer` covers most of the question, and no intake stage starts it | new | became D-3 |
| F-22 | rung-overlap-and-seams | By their texts, most of the known faults fall to no present check | new | became D-3 |
| F-23 | rung-overlap-and-seams | To extend the probe, its role text must change in several places | already-had | already had — D-3 |
| F-24 | rung-overlap-and-seams | An agent with no step line of its own needs no change of the lint | new | became D-3 |
| F-25 | premortem | An earlier check of a similar kind reopened decisions that were right | new | became D-1 |
| F-26 | premortem | Many points touch rows that the operator answered or delegated | new | became D-14 |
| F-27 | premortem | Many named checks cannot be run at intake | new | became D-12 |
| F-28 | premortem | A point that cannot be checked becomes a stop when the present pattern is copied | already-had | already had — D-4 |
| F-29 | premortem | A clean answer can be read as "the plan was checked" | new | became D-18 |
| F-30 | premortem | A true point can lead to a wrong new row that nobody reads cold | overturned (snapshot: the step runs beside the probe) | became D-11 |

### Snapshot

    # Snapshot — #1852, written before the fan-out pool was read

    ## Decision register

    | ID | Decision | Resolution as it stands | Whose |
    | --- | --- | --- | --- |
    | D-1 | Measure before the build | Yes. 15 plans: 10 with no known fault, 5 wrong ones. The bar is fixed first | operator, open |
    | D-2 | Where the question stands | An agent of its own, started from the Receipt beside the probe | operator, open |
    | D-3 | Nobody there, and the claim cannot be checked | The row stays, with the doubt written into it. The report names it. No stop | operator, open |
    | D-4 | Nobody there, and a proven claim contradicts the operator's own answer | The ticket waits for the operator | operator, open |
    | D-5 | Who may skip the step | Only the operator, by skill text. No lint refusal | operator, open |
    | D-6 | Exempt lines for criteria that are instruction text | Asked after D-1 to D-5, which fix the criteria | operator, waits |
    | D-7 | A line about missing data in the question | No. The tested wording stays | delegated |
    | D-8 | What the session reads | The ticket body, the record above its evidence fold, the code. Not the fan-out section, the knowledge source or the snapshot | delegated |
    | D-9 | Tools, model, effort | Read, Grep, Glob. opus, high, as tested | delegated |
    | D-10 | When it runs | Once, beside the probe, also on a ticket with no AC block. Not when the ledger has the empty form | delegated |
    | D-11 | A claim that holds, operator there | Fact row: corrected with evidence. A choice of the agent: changed inside the delegation. A choice of the operator or the ticket's text: asked once more | delegated |
    | D-12 | A claim that does not hold | Dropped. It is counted on the step line | delegated |
    | D-13 | A claim that cannot be checked, operator there | One question to him | delegated |
    | D-14 | Where the outcome is recorded | The Requirements step line, as for the probe. No new receipt version | delegated |
    | D-15 | A run that fails or gives no usable answer | Said on the step line. The intake goes on | delegated |

    ## Facts held

    - The probe runs only on a ticket with an AC block, has 30 turns, and is told that it is no reviewer (receipt.md:209-218, implementability-probe.md:7,16,48).
    - 15 of the 16 plans of the replay had no fan-out. 11 records say that no probe ran, 4 do not mention one, 1 had every check (#1814).
    - That one plan still had a fault, and the question named it (#1814 D-16).
    - The question used 4 to 9 model turns and 15 to 61 tool calls. Mean cost $1.04.
    - 6 of 35 claims were about a row that the operator had answered, in 3 of 16 plans. 5 of the 6 held.
    - 1 of 35 claims could not be checked.
    - This repo has 32 plans with a fan-out and no changed row. The two private repos have none with a fan-out.
    - A subagent has the Agent tool and no Workflow tool.
    - dup-scan: exit 0, corpus empty.
    - The ticket has no acceptance criteria, so Requirements takes the rough-input route. The one spec-reviewer pass runs on the assembled body.

</details>
