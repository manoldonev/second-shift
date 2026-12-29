# Decision record — #1845 Intake and build: outsider questions at intake and the outsider's test in the build

Receipt: v8

## Summary

Intake gets a rule for tickets that let an outsider do more, or that rely on a check to keep outsiders out. The session checks the design itself and asks the operator only about real doubts. The outsider's refusal becomes a criterion of the ticket, so today's rules ask for its test. Two messages on how to record a late answer say when a link is not enough. The build prompt, the review rules and the lint do not change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: an "exposure row" is a recorded exposure as the ticket defines it.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How intake asks the outsider questions | The session puts them to the design and answers them from the ticket and the code. It asks the operator only about real doubts: an action that is public on purpose, and a protection that any caller can satisfy. D-14 adds a missing refusal. The rule is new text that every intake reads. | user-answered | intent |
| D-2 | How the outsider's test reaches the build | Through a criterion of the ticket that states the refusal. It names who is refused, the attempt with what an outsider can really obtain, and what must not happen. The build prompt gets no new text. From: F-24, F-28, F-29. Departs from AC-8: the build of a critical change adds a test that makes the outsider's attempt and fails when the protection is removed. Here the ticket's criterion asks for that test, and the present rules judge it. | user-answered | intent |
| D-3 | Something would be open to everyone, and the operator says "your call" or nobody answers | It waits for the operator's yes. This holds for an action that is public on purpose and for a protection that any caller can satisfy, because both leave the action open. After "your call", intake asks once more. After a second one, or with nobody to answer, the row is `deferred` under a `pause-and-ask` region. The present stop on such a region holds. From: F-23 | user-answered | intent |
| D-4 | How the new text is proved | Try it three times before the merge, on the ticket of the Evidence section. It passes when intake asks about the useless token in each run. After a miss, the text is corrected and tried again. AC-7, AC-8 and AC-10 get no automatic test. A person does this, not the build, and the runs start only on the operator's word. Due before the merge. Verify: a comment on the PR gives the three results and names no consumer. From: F-30 | user-answered | intent |
| D-5 | Which tickets get the questions, and who decides | A ticket matches when an outsider could gain something, or when a check must keep outsiders out. A word such as token is no match by itself. The intake session decides from the ticket and the code. When a doubt stays after it read the code, the ticket matches. From: F-1, F-2, F-3, F-27. Departs from AC-7: a ticket that asks for a critical change gets the questions. Here a ticket that matches gets them, because the level is known only at the review. | user-answered | intent |
| D-7 | Where the text goes | One new section in `interview.md`, beside the two sections of the same kind. `explore.md` names it as a third exception. The shared interview rules 1, 5 and 6 name it too. Rule 3, "The nearest example", says that an existing pattern does not show that a protection works. run: `grep -cE "^## (The ticket's architecture\|Input that the work does not control)" plugins/intake-toolkit/skills/intake/interview.md` → 2 | codebase-derived | fact |
| D-8 | What an exposure row looks like | A row of its own, Kind `intent`, with three labeled sentences: `Who:`, `Gets:` and `Bound:`. A row with no real bound is no exposure, so intake asks for the bound. When the operator wants no bound, the answer is an ordinary row and the run can launch. The option says that the review then blocks it. The lint gets no rule for the row. | user-delegated | intent |
| D-9 | Which answers make an exposure row | `user-answered`, or `ticket-sourced` with the link of the operator's comment. Intake never writes one as a `fact` row, as `user-delegated`, or from a parent ticket's text. The review accepts such a row as it stood in the record's first commit. When the answer comes after that commit, the row is `user-answered` and holds `Operator: "<exact words>"`. A link alone does not count then. So the bullet of an open question about an exposure says that the answer needs those words. From: F-9 | user-delegated | intent |
| D-10 | How two plugins hold one definition | The first part of `review-outsider`, from `An outsider is anyone` to the line on interpreted input, becomes a block of its own, `outsider-definition`, marked `LOCKSTEP`. The rest keeps its name and its place after it. `interview.md` holds the same block. `run.sh` prints the two blocks one after the other and has both in its list of blocks. So the text of the review prompt stays the same. `run-shared-text-selftest.sh` gets the new block in its list and in its order. From: F-19 | user-delegated | intent |
| D-11 | Which other intake parts change | None. `plan-interview`, the spec reviewer, the fan-out lenses and the lint stay as they are. | user-delegated | intent |
| D-12 | An old leak near the change | This row holds only on a ticket that matches. No question when the ticket neither extends the leak nor relies on it. The session names it to the operator in the chat, as something to file. It writes it into no record, ticket or comment, because these can be public. When a fan-out item found it, the item's row says only `an old leak near the change` and `told to the operator`, with no place. | user-delegated | intent |
| D-13 | What the record shows | On a ticket that matches, the `Explore:` line names each way that matched and says that the questions were answered. A ticket that does not match gets no line. So a wrong "no match" leaves no trace, which is an accepted limit. From: F-21 | user-delegated | intent |
| D-14 | When intake writes the criterion | On a ticket that matches, when a check that keeps an outsider out has no criterion that states its refusal. One criterion lists each missing refusal, so there is one question. Intake asks the operator with the drafted text, and the yes authorizes the edit. The step "Amend the ticket" writes it with an id above the highest one of the ticket, its parent and its sibling slices, or corrects the criterion that asked for a useless protection. A ticket with no criteria gets the section with this one. Under Jira, the hand-off says that the edit must be in the ticket before the launch. "Your call" takes the drafted text. On a no, a row records it, and the run launches without that test. With nobody to answer, the ticket stays as it is, a `user-delegated` row states the refusal, and the report gives the drafted text. None of these stops a run. An action that is public on purpose refuses nobody, so it needs no such criterion. Its exposure row states the bound. | user-delegated | intent |
| D-15 | A protection that any caller can satisfy | Intake asks which way out to take: a protection that works, the action made public on purpose, or no such action. An unsafe option that the ticket names is still shown, and its consequence says that the review blocks it. When the operator picks it all the same, the answer is an ordinary row and the run can launch. No criterion states a refusal for it. An exposure row never calls the useless check a protection. | user-delegated | intent |
| D-16 | What #1843 merged | One `SHARED` block, `review-outsider`, holds the definition, the blocking rules and the rule on old leaks. `run.sh` prints it by name. One suite, `run-shared-text-selftest.sh`, reads it, with either kind of marker. The sentence on a change that only adds a protection stands in `review-risk`, and intake does not copy it. run: `git grep -lE "review-outsider" -- plugins` → `review/SKILL.md`, `run-shared-text-selftest.sh`, `run.sh`. The rule for two copies is in docs/testing.md:71 | codebase-derived | fact |
| D-17 | Which other sentences of the intake text become false | Four. The baseline says that one answer changes the ticket without a departure. `receipt.md` says that no departure and no limit means no edit. `receipt.md` lets only an unattended intake hand over a receipt that waits for an answer, and D-3 needs that for an attended one too. For the same reason, its hand-off text must name an open question that an attended intake left. The build corrects them. run: `grep -cE "No departure and no such limit\|There is one exception, for an unattended intake" plugins/intake-toolkit/skills/intake/receipt.md` → 2 | codebase-derived | fact |
| D-18 | What a person is told about a late answer that lets an outsider do something | The exact words are needed, and a link alone does not count for such an answer. Every other row may still hold a link. Two messages say so: the stop on a region in `pause_detail`, and the refusal line of `record-changes.sh`. That line is reworded and stays under 400 characters, because `run.sh` cuts it there. No other text that names the link changes for this: not the build skill, the shared interview rules, the `env-receipt-invalid` message or the hand-off prompt. No check changes. run: `git grep -lE "https:// link" -- plugins ':!*selftest*'` → `run.sh`, `record-changes.sh` | user-delegated | intent |
| D-19 | Which row holds the departure when a criterion asked for a useless protection | The row of the operator's own answer on that protection (D-15). That answer also corrects the criterion in place. The row of the refusal (D-14) is never a departure, so "your call" covers it and intake asks it once. Added in build: the intake texts put the departure on the refusal row, which the lint refuses when that row is `user-delegated`. | user-delegated | intent |

Options weighed:

- D-1: (a) check first, and ask only about real doubts — one more short rule in every intake, and at most one question in three tickets that were worked through; (b) ask every safety question — a small ticket can bring six to ten; (c) No new mechanism: change nothing in intake — the review finds the hole after the build is paid for, and it blocks what is public on purpose. The operator (user-answered) chose (a) because it leaves only the risky points to the operator.
- D-2: (a) through the ticket — no new build rule, and the review checks it, but it misses a risk that intake did not see; (b) a new rule in every build — it covers that risk, but no review rule checks it; (c) No new mechanism: leave it out — a refusal that the ticket does not mention may have no test. The operator (user-answered) chose (a) because the present rules then carry the test.
- D-3: (a) it waits for the operator's yes — that part is not built before the answer; (b) build it closed when the ticket still works that way, else wait — it can be stricter than wanted; (c) No new mechanism: go on as today — the build is paid for, and then the review blocks it. The operator (user-answered) chose (a) because only the operator's own answer makes something public.
- D-4: (a) three tries before the merge — a few model runs, with no measured cost; (b) no try — a miss stays hidden until the review. The operator (user-answered) chose (a) because a similar rule was followed in 3 of 5 runs at best.
- D-5: (a) only when an outsider could gain something, or a check must keep outsiders out — about 4 or 5 of 28 sampled tickets; (b) every ticket that mentions a login, a token or a permission — about half of the sample, mostly with no outsider; (c) every ticket — each intake gets slower. The operator (user-answered) chose (a) because it covers the case of the Evidence section and leaves out most others.
- D-8: (a) labeled sentences and no lint rule — a row with no bound passes the lint, and the review must see it; (b) a lint rule — a new refusal with no observed case. The agent (user-delegated) chose (a) because the operator decides each new refusal.
- D-9: (a) the operator's answer in the session or in a linked comment; (b) also a fact from a parent ticket — nobody answered the question there. The agent (user-delegated) chose (a) because AC-7 asks for the operator's own answer.
- D-10: (a) a small block of its own — `run.sh` and one suite name one more block; (b) mark the whole present block — review rules are copied into the intake text; (c) a definition in other words at intake — the two can drift apart, and no check sees it. The agent (user-delegated) chose (a) because a check holds the two copies equal.
- D-11: (a) leave them — a plan in plan mode gets no outsider questions; (b) change them too — more text for sessions that AC-7 does not name. The agent (user-delegated) chose (a) because the ticket is about intake.
- D-12: (a) name it in the chat only — the operator can file it, and no public text shows where a leak is; (b) ask about it — a question on code that the ticket does not touch. The agent (user-delegated) chose (a) because the operator decided on the parent that such code is only reported.
- D-13: (a) a line only on a match; (b) a line on every ticket — it also shows a wrong "no match", but it changes each record. The agent (user-delegated) chose (a) because AC-10 keeps other tickets as they are.
- D-14: (a) ask with the drafted text when no criterion states the refusal — at most one more question on a ticket that matches; (b) write it without a question — an edit of the ticket that nobody approved; (c) write one only after another question — a sound but untested protection gets no test. The agent (user-delegated) chose (a) because the operator wants the test for each risky change.
- D-15: (a) three safe ways out, and the unsafe one shown with its consequence; (b) let a row accept the useless protection — the review blocks it all the same. The agent (user-delegated) chose (a) because #1843 blocks such a protection also when the record asked for it.
- D-18: (a) say it in the two messages that a person sees when the answer is due — other texts still name the link with no limit; (b) say it in each text that names the link — more text for every build and intake, with no observed case; (c) leave the texts — a person records a link as told, and the review blocks the action all the same; (d) let a link count for such an answer — a build can link any comment. The agent (user-delegated) chose (a) because it reaches the person at the moment that matters.
- D-19: (a) the row of the answer on the protection; (b) the row of the refusal, asked once more after "your call"; (c) the row of the refusal, with a lint exception for a delegated one. The agent (user-delegated) chose (a) because the operator always gives that answer in person (D-3), and AC-8 asks for the refusal once.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-7 AC-8 AC-10 AC-14

AC-7: exempt — instruction text for a session, and CI runs no model (D-4)
AC-8: exempt — instruction text for a session, and CI runs no model (D-4)
AC-10: exempt — instruction text for a session, and CI runs no model (D-4)
AC-14: a run that stops on a region, and the refusal line of the record check, each say that a link alone does not count for an answer that lets an outsider do something. The refusal line reaches the next build uncut. A link still passes the record check on any row

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The questions that the operator gets at intake | decided (D-1) |
| S-2 | A ticket that does not match | decided (D-5) |
| S-3 | The exposure row in the record | decided (D-8) |
| S-4 | The new criterion in the ticket | decided (D-14) |
| S-5 | An unattended intake, or one run by a subagent | decided (D-3) |
| S-6 | The `Explore:` line of the record | decided (D-13) |
| S-7 | The chat message on an old leak | decided (D-12) |
| S-8 | The definition in the review skill | decided (D-10) |
| S-12 | The two messages on how to record a late answer | decided (D-18) |
| S-9 | The build prompt | out-of-scope — the test comes through the ticket (D-2) |
| S-10 | The verdict of the review | out-of-scope — the two review parts own it |
| S-11 | An interview in plan mode | out-of-scope — the ticket is about intake |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: a written slice with AC-7, AC-8 and AC-10 from the parent's requirements. The implementability probe ran on the finished record and found each criterion covered. Its seven guess-points are settled in D-3, D-8, D-12, D-14 (two of them) and D-17 (two of them). One item stayed unverified, because #1843 was not merged then. After the merge, D-10 and D-16 settled it, and the probe ran again. It found each criterion covered, no unverified item and five guess-points, settled in D-12, D-14 (two of them), D-15 and D-17. AC-14 and D-18 came after the second probe.

Split: split into #1843, #1844, #1845 (sequential). This receipt is for #1845.

Explore: done. Read the intake stages, the shared interview rules, the lint, the build prompt, the review rules, the record of #1843 and the replay of the Evidence section.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The three tries are due before the merge (D-4).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: definition-on-real-tickets opus 6 · exposure-row-provenance-probe opus 6 · build-session-seat opus 6 · end-to-end-handoff-and-side-doors opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 1 · questions added 1 (D-5)
Run: made for this slice of the #1841 split. The slices #1843 and #1844 run their own.
Ids: snapshot D-6 is part of ledger D-5.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | definition-on-real-tickets | Of 28 closed tickets, 3 are critical, and 14 can be read either way | new | became D-5 |
| F-2 | definition-on-real-tickets | The identity way matches by word: 95 of the last 120 closed tickets hold one of its nouns | overturned (snapshot D-5: "One that matches any of the six ways") | became D-5 |
| F-3 | definition-on-real-tickets | On 4 of 7 invented tickets, the deciding fact is in the code and not in the ticket | new | became D-5 |
| F-4 | definition-on-real-tickets | On three tickets, 14 of 16 answers came from the ticket and the code | already-had | already had — D-1 |
| F-5 | definition-on-real-tickets | One small route ticket needs 6 to 10 answers | already-had | already had — D-1 |
| F-6 | definition-on-real-tickets | AC-7 does not say which provenance counts as the operator's own answer | already-had | already had — D-3 |
| F-7 | exposure-row-provenance-probe | The lint accepts a public row that names no decision of the operator | already-had | already had — D-9 |
| F-8 | exposure-row-provenance-probe | The lint does not read the caller, the result or the bound | already-had | already had — D-8 |
| F-9 | exposure-row-provenance-probe | A build can add a `ticket-sourced` fact row on a plain ticket link, and both checks pass | new | became D-9 |
| F-10 | exposure-row-provenance-probe | A build can widen an exposure row when it marks it `user-delegated` | not material | not material — such a row is no exposure any more |
| F-11 | exposure-row-provenance-probe | An answer in a ticket comment is `ticket-sourced` with Kind `intent` | already-had | already had — D-9 |
| F-12 | exposure-row-provenance-probe | Rule 6 does not cover a public action that the ticket asks for | already-had | already had — D-3 |
| F-13 | build-session-seat | The build prompt never names an outsider (`run.sh:869-1005`) | already-had | already had — D-2 |
| F-14 | build-session-seat | For code that sends something out, a proof is a held run or a reading | already-had | already had — D-2 |
| F-15 | build-session-seat | A build can remove a protection only with the Edit tool | not material | not material — no build text is added |
| F-16 | build-session-seat | A build cannot say by itself that the outsider's test cannot be written | not material | not material — the operator can exempt a criterion at intake |
| F-17 | build-session-seat | The lint refuses a Test intent line that belongs to no criterion | already-had | already had — D-2 |
| F-18 | build-session-seat | Four places in the build prompt could hold the line | not material | not material — no build text is added |
| F-19 | end-to-end-handoff-and-side-doors | #1843 and this ticket define the exposure and the critical change differently | new | became D-10 |
| F-20 | end-to-end-handoff-and-side-doors | No part owns the review of a missing outsider's test | already-had | already had — D-2 |
| F-21 | end-to-end-handoff-and-side-doors | With no line in the record, "does not apply" and "was not asked" look the same | new | became D-13 |
| F-22 | end-to-end-handoff-and-side-doors | A fact row from a parent ticket passes the provenance filter of #1843 | already-had | already had — D-9 |
| F-23 | end-to-end-handoff-and-side-doors | An unattended intake records a public action as `user-delegated`, and the run can launch | new | became D-3 |
| F-24 | end-to-end-handoff-and-side-doors | Under Jira, a new criterion can be in the record and missing from the ticket | new | became D-2 |
| F-25 | premortem | Rules 1 and 3 make the session settle an insecure design from the code | already-had | already had — D-7 |
| F-26 | premortem | An exposure row with no effect and no bound passes the lint | already-had | already had — D-8 |
| F-27 | premortem | By this ticket's old text, a fix of a guard counts as critical | new | became D-5 |
| F-28 | premortem | A test with an invalid token proves nothing when any caller can get a valid one | new | became D-2 |
| F-29 | premortem | A build rule with no observed case was removed on the day that it shipped (#1830) | new | became D-2 |
| F-30 | premortem | A similar interview rule was followed in 3 of 5 runs at best | new | became D-4 |

### Snapshot

    # Snapshot — #1845, before the fan-out pool was read (2026-12-29)

    ## Register

    | ID | Decision | Resolution as it stands | Status |
    | --- | --- | --- | --- |
    | D-1 | Whether and how intake asks the outsider questions | The session puts them to the design and answers them from the code. It asks the operator only about an action that is public on purpose and about a protection that any caller can pass | to ask |
    | D-2 | How the outsider's test gets into the build | Intake writes the agreed refusal into the ticket as an acceptance criterion. No new build text | to ask |
    | D-3 | Nobody answers, or the operator says "your call" on a public action | The question stays open under a pause-and-ask region | to ask |
    | D-4 | How this part is proved | One trial of the new intake text on the ticket of the Evidence section, before the merge. No automatic test | to ask |
    | D-5 | Which tickets get the questions | One that matches any of the six ways, not one that is already known to be `critical`. In doubt it matches | delegated |
    | D-6 | Who decides the match | The intake session, from ticket and code. No script, because there is no diff | delegated |
    | D-7 | Where the text stands | A section of interview.md beside "The ticket's architecture"; the exception lists in explore.md and the baseline (rules 1, 5, 6) name it | delegated |
    | D-8 | Form of the recorded-exposure row | Own row, Kind intent, three labeled sentences: who may call, what they get or trigger, the bound. No lint rule | delegated |
    | D-9 | Ticket comment as the operator's own answer | Yes, ticket-sourced with the comment's link; a parent-ticket fact row is no exposure | part 1 D-16 |
    | D-10 | Definition in two plugins | One lockstep block in the review skill and in interview.md | docs/testing.md |
    | D-11 | plan-interview, spec-reviewer, fan-out lenses | Unchanged | scope |
    | D-12 | Old leak near the change | No question. Named in the report as something to file | parent answer |

    ## Facts held

    - The intake skills have one security line: plan-interview/SKILL.md:39, a materiality item.
    - interview.md has two "always ask" sections with other triggers.
    - The build prompt has no outsider or security test rule. It makes each criterion's test prove its Test intent line (run.sh:954-957).
    - The review blocks a criterion on new behavior with no test that fails without it (review/SKILL.md:234).
    - On the Evidence case, tests that fail when the token check is removed were there, and the hole was there too.
    - A failing-without-protection proof is a reading for code that sends something out (review/SKILL.md:238-240).
    - Installed intake skills 21.4.0 equal the repo's.

</details>
