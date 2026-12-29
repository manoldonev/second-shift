# Decision record — #1860 Intake: settle what a new test may do to a real system

Receipt: v8

## Summary

The interview gets one new item in its list of material decisions. It asks what a test may do when it reaches a real or shared system and would send a message, change shared test data or cost money there. The answer is a decision row, which binds the build. The change is one bullet in one instruction file. The build prompt, the lint and the receipt format do not change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the item goes | One bullet in `plugins/intake-toolkit/skills/plan-interview/SKILL.md`, step 2, list "How it is built". It stands directly before the bullet "an absent standard practice". It has the words under "Exact text". No other shipped file changes. | user-delegated | intent |
| D-2 | Which effect makes a test a case | It sends a message, changes or uses up shared test data, or costs money in a real or shared system. What the test reaches counts, not where it runs. A local suite with a real mail client is a case. From: F-9 | user-delegated | intent |
| D-3 | What stays quiet | A local or throwaway system, a read-only test, a record that the test creates and removes itself, and a present test that had the effect before this work. Intake asks nothing and writes no row and no "none" line. | user-delegated | intent |
| D-4 | A target that is not clear from the repo | Localhost counts as local, unless the source, the config, the setup, the CI files or the docs point elsewhere. An address that the repo does not show counts as real. Both matter only for a test with an effect of D-2. From: F-7, F-8 | user-delegated | intent |
| D-5 | What the question holds | It is one decision question. It names the effect, and the test and its data at `path:line` when the repo holds them. One option tests only the refusals there and the success with a mock. The recommended option does not have the effect. From: F-10 | user-delegated | intent |
| D-6 | What the row and the Test intent lines hold | The row says what tests may do on that system and what they must not do. That binds a present test too: the build changes it when the row forbids what it would now do. The ticket's Out line covers only the edits of this ticket. No `AC-n` line asks for a test that the row forbids. A limit is never written as `exempt`. The lint does not change. From: F-14, F-15 | user-delegated | intent |
| D-7 | An unattended intake | Rule 6 of the shared interview rules settles it, and no text is added. It takes the safe option as `user-delegated` when the ticket does not ask for the harmful test. When the ticket asks for that test, rule 6 keeps the ticket's text if it delivers the outcome. Otherwise the row is `deferred`. run: `grep -c "keep the ticket's text, when that delivers the ticket's outcome" plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` → 1. From: F-27 | codebase-derived | fact |
| D-8 | A sentence in the build prompt | None. The row binds each test of the build, also one that extends a present test or belongs to no criterion. The replayed ticket says nothing about its tests, so a delegated row holds there. Three gaps stay. The ticket's text wins when it asks for the harmful test. A delegated row that the build breaks is no review finding of its own. No row exists when intake misses the case. From: F-5, F-17, F-25, F-29 | user-delegated | intent |
| D-9 | Tests of the new text | None. AC-1, AC-2, AC-3 and AC-4 are `exempt`: they are pure instruction text for a session, and CI runs no model. The operator's standing rule gives this choice to the agent. PM-1 is the proof, and it runs only on the operator's word. | user-delegated | intent |
| D-10 | PR title and trailer | `feat(intake-toolkit): intake asks what a test may do to a real system`. The `Changelog:` trailer says that an intake and a plan interview can ask one more question. It has `Migration: none`. | user-delegated | intent |
| D-11 | Which item wins beside "an absent standard practice" | The new one. One sentence of the bullet says so. Without it, a missing test account could count as an absent practice, and an unattended intake would take "Not now" there. From: F-20 | user-delegated | intent |
| D-12 | A ticket that already says how to test | A ticket that settles safe tests, also for a present test that gets the effect, leaves no test of D-2. So intake asks nothing and writes no row, and the ticket's text binds the build. A ticket that asks for the harmful test gets the question once, as AC-2 says. A safe answer then departs from that ticket and is `user-answered`. From: F-21 | user-delegated | intent |
| D-13 | Whether a present test counts | Yes. A new or present test counts when this work makes it have an effect of D-2. A present test counts also when only the code behind it changes, because the build and the scheduler run it. run: `grep -c "each test file that covers the behavior you changed" plugins/dev-pipeline/skills/run/run.sh` → 1. Departs from AC-1: the ticket said "the tests that the ticket needs", and this row also covers each present test that the ticket makes have the effect. | user-answered | intent |

Options weighed:

- D-1: (a) one bullet in the list that intake and the plan interview both read — one text for two callers; (b) a section in `interview.md` — the plan interview does not read it; (c) a rule in the shared interview rules — it makes the longest file longer for every interview. The agent (user-delegated) chose (a) because the ticket names this list.
- D-2: (a) what the test reaches — it also finds a local suite that sends real mail; (b) where the test runs — shorter to check, and it misses that suite. The agent (user-delegated) chose (a) because the effect is the harm.
- D-3: (a) leave out records that the test creates and removes itself — a test that fails to clean up is not asked about; (b) every write to a shared system — a question on many ordinary tickets of a repo with a live suite. The agent (user-delegated) chose (a) because the ticket is about shared test data.
- D-4: (a) localhost is local unless something points elsewhere, and a hidden address is real — an unknown address can still cause a needless question; (b) every unclear target is real — a question on ordinary tickets with a localhost default; (c) every unclear target is local — it misses a target that only an environment variable names. The agent (user-delegated) chose (a) because it asks less than (b) and misses less than (c).
- D-5: (a) one question with a safe recommendation — the real send is never tested automatically; (b) a rule with no question — the operator does not see the choice. The agent (user-delegated) chose (a) because the ticket asks for one question.
- D-6: (a) the row holds the limit and the lines do not contradict it — only a reader can check the match; (b) a new form of the Test intent line — a change of the lint, which the ticket excludes; (c) the limit as an `exempt` line — it would also excuse a missing mocked test. The agent (user-delegated) chose (a) because only the rows bind the build.
- D-8: (a) No new mechanism: leave the build prompt as it is, where the record's rows already bind — it loses the three gaps that the row names; (b) one sentence in every build prompt — it covers a test that intake did not foresee, and every build reads it with no seen case. The agent (user-delegated) chose (a) because no build was seen that added such a test beyond its record.
- D-9: (a) no test — a later edit can weaken the text without a red check; (b) a search for the words — it proves only that the words are there. The agent (user-delegated) chose (a) because the repo bans tests of prose.
- D-10: (a) `feat` — a minor release; (b) `docs` — a patch that hides a new question. The agent (user-delegated) chose (a) because an intake asks something new.
- D-11: (a) one short sentence in the new bullet — the present bullet stays as it is; (b) no sentence — two items can give opposite results for one ticket. The agent (user-delegated) chose (a) because the unattended result must be the safe one.
- D-12: (a) ask once when the ticket asks for the harmful test — the operator confirms a choice that the ticket may have made on purpose; (b) never ask, because the ticket's text settles it — the effect can go unseen. The agent (user-delegated) chose (a) because AC-2 has no exception.
- D-13: (a) new and present tests — some tickets get one more question, and a build may have to change the old test; (b) only tests that the work adds or extends — fewer questions, and an old live test can start to send real mail with no warning. The operator (user-answered) chose (a), the recommended option, because this case is then caught.

### Exact text

The new bullet, with the indent of its neighbors:

> - a test that reaches a real system — would this work make a new or present test send a message, change or use up shared test data, or cost money in a real or shared system? Look at where the neighboring tests run and what the code behind them calls: source, config, setup, CI, docs. Localhost is local unless one of these points elsewhere. An address that the repo does not show is real. Data that the test creates and removes itself is not shared. Ask one decision question that names the effect, and the test and its data at `path:line`. One option tests only the refusals there and the success with a mock. Recommend an option without the effect. The row says what tests may and must not do there, and no `AC-n` line contradicts it. This is not an absent standard practice, below. With no such test, write no row and no "none" line,

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — instruction text for a session, and CI runs no model (D-9)
AC-2: exempt — instruction text for a session, and CI runs no model (D-9)
AC-3: exempt — instruction text for a session, and CI runs no model (D-9)
AC-4: exempt — instruction text for a session, and CI runs no model (D-9)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The question that the operator gets | decided (D-5, D-13) |
| S-2 | A ticket with no such test | decided (D-3) |
| S-3 | A ticket whose target is unclear | decided (D-4) |
| S-4 | The decision row and the Test intent lines | decided (D-6) |
| S-5 | An unattended intake | decided (D-7) |
| S-6 | A ticket that already says how to test | decided (D-12) |
| S-7 | The build prompt | out-of-scope — the row carries the limit (D-8) |
| S-8 | The review prompts and the lint | out-of-scope — the ticket excludes a new lint rule or stop |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with corrected places. AC-1 and the Out line state the operator's choice of D-13. The sentence on present instructions now names the nearest rule. The two open points hold their answers. PM-1 says what it needs. spec-reviewer: implementable, no blockers, nine warnings, settled in D-2 to D-9. AC-1 to AC-4 are exempt by a delegated decision. Plan questions: 1 point. Changed: 1 (D-13, with D-3, D-5, D-6 and D-12). Probe: two guess-points. The operator settled one (D-13), and one changed D-12.

Split: not split. One bullet in one file.

Explore: done. Read the interview list, the shared interview rules, the receipt stage, the build prompt, the review rules, the lint and the test rules. Read the six runs of the replay that the ticket names, and they show what the ticket says. That a real call sends an email comes from the code and was not run.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The ticket already has PM-1.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: test-execution-path opus 6 · cold-detection opus 6 · record-line-trace opus 6 · answer-space-walk opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 2 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | test-execution-path | The build prompt has one rule on sending code, and it covers only runs without the change (`run.sh:901`, `review/SKILL.md:267-268`) | already-had | already had — the ticket's sentence is corrected |
| F-2 | test-execution-path | A test of the build runs again in every round (`run.sh:986-989`, `run.sh:2403`) | already-had | already had — D-8 |
| F-3 | test-execution-path | Tests inherit the environment of the shell that starts the run (`run.sh:380-388`, `run.sh:706`) | not material | not material — it changes nothing in the item |
| F-4 | test-execution-path | Every build session gets the whole record, and only its rows bind (`run.sh:928`, `run.sh:955`) | already-had | already had — D-6 |
| F-5 | test-execution-path | The stored-field rule or a review finding can prompt a test beyond the record (`run.sh:899`, `run.sh:925`) | new | became D-8 |
| F-6 | test-execution-path | A Test intent line has no slot for where a test runs (`interviewing-baseline/SKILL.md:614-618`) | already-had | already had — D-6 |
| F-7 | cold-detection | In 3 of 7 made-up repos the files do not show what the suite reaches (`c-env-url`, `f-indirect`, `d-sandbox`) | overturned (snapshot: "Treat the system as real") | became D-4 |
| F-8 | cold-detection | AC-1 and AC-4 give no result for an unclear target (`interview.md:112-113` has a rule for doubt) | new | became D-4 |
| F-9 | cold-detection | A local suite with an unmocked mail client sends real mail (`a-container/src/mailer.ts:1`) | overturned (snapshot: "runs on a real or shared system") | became D-2 |
| F-10 | cold-detection | Test data can have no line in the repo (`g-none/src/invites.ts:1`) | new | became D-5 |
| F-11 | cold-detection | Only the last two items of the list have an empty case (`plan-interview/SKILL.md:43-44`) | already-had | already had — D-3 |
| F-12 | cold-detection | Does the limit reach the build by the AC line or only by the row? (`interviewing-baseline/SKILL.md:614-618`) | already-had | already had — D-6 |
| F-13 | record-line-trace | A limit passes the lint only inside the one line of its criterion (`ledger-lint.sh:890-917`) | not material | not material — the row holds the limit |
| F-14 | record-line-trace | The lint does not compare a behavior line with its row (`ledger-lint.sh:890-915`) | new | became D-6 |
| F-15 | record-line-trace | An `exempt` line would also excuse a missing mocked test (`review/SKILL.md:220`) | new | became D-6 |
| F-16 | record-line-trace | No build sentence limits where a test runs (`run.sh:962-965`) | already-had | already had — D-8 |
| F-17 | record-line-trace | Code against a delegated row is no named review finding (`review/SKILL.md:179`) | new | became D-8 |
| F-18 | record-line-trace | A mocked test meets the review's rule, which names no tier (`review/SKILL.md:263`) | not material | not material — it supports the option of D-5 |
| F-19 | answer-space-walk | Rule 6 already gives the safe option to an unattended intake (`interviewing-baseline/SKILL.md:40`) | already-had | already had — D-7 |
| F-20 | answer-space-walk | "An absent standard practice" can match too, with the opposite unattended result (`plan-interview/SKILL.md:43`) | new | became D-11 |
| F-21 | answer-space-walk | A ticket that says how to test has no rule on the question or the provenance (`interviewing-baseline/SKILL.md:33`) | new | became D-12 |
| F-22 | answer-space-walk | A criterion that only a live system shows can meet three questions (`receipt.md:26-36`) | not material | not material — the present rules on it do not change |
| F-23 | answer-space-walk | A deferred row with no surface does not hold the launch (`receipt.md:273-275`) | not material | not material — an old gap, told to the operator |
| F-24 | answer-space-walk | A choice in a parent ticket has no provenance for its test part (`interviewing-baseline/SKILL.md:73`) | not material | not material — the item changes no provenance rule |
| F-25 | premortem | The build may extend the live test although the record is right (`run.sh:964`, `run.sh:986`) | new | became D-8 |
| F-26 | premortem | A refusal test sends the message when the refusal is broken (`review/SKILL.md:268`) | not material | not material — rare, and the ticket names this option |
| F-27 | premortem | The ticket's text beats a delegated row that differs from it (`run.sh:928`) | new | became D-7 |
| F-28 | premortem | No later step finds a miss of the interview (`implementability-probe.md:78-79`) | not material | not material — D-8 names the gap |
| F-29 | premortem | A test for no criterion has no Test intent line (`run.sh:899`) | new | became D-8 |
| F-30 | premortem | One run of PM-1 is weak proof, and none covers AC-4 (the ticket's PM-1) | not material | not material — more runs are the operator's choice |

### Snapshot

    | ID | Decision | Resolution | State |
    | --- | --- | --- | --- |
    | D-1 | Where the item goes | One bullet in `plan-interview`, step 2, "How it is built", directly before "an absent standard practice". No other shipped file changes | user-delegated |
    | D-2 | What makes a test a case | A new or extended test of this work that runs on a real or shared system and there sends a message, changes or uses up shared test data, or costs money | user-delegated |
    | D-3 | What stays quiet | A local or throwaway system, a read-only test, and a record that the test creates and removes itself. No row and no "none" line | user-delegated |
    | D-4 | A repo that does not show where the test runs | Treat the system as real. It is the same one question, with no extra fact question | user-delegated |
    | D-5 | The question | The effect, the test data at path:line, and an option with refusals there and the success with a mock. The recommendation has no such effect | user-delegated |
    | D-6 | What the row and the Test intent lines hold | The row says what tests may do there and what they must not do. No AC line asks for a test that the row forbids. The lint does not change | user-delegated |
    | D-7 | An unattended intake | Rule 6 of the baseline already settles it. No new text | codebase-derived |
    | D-8 | A sentence in the build prompt | Left out. No case was seen of a build that added such a test beyond its record, and a row binds every test of the build | user-delegated |
    | D-9 | Tests | None. AC-1 to AC-4 are instruction text. PM-1 is the proof of behavior | user-delegated |
    | D-10 | PR verb | `feat(intake-toolkit)`, Migration: none | user-delegated |

    Facts:

    - interview.md:10-14 sends intake to the list in plan-interview, steps 2 to 5. grill-me and the fan-out agents do not get that file.
    - The nearest texts are interview.md:101 (an outsider's effects), run.sh:900 (the shape of a test double), review/SKILL.md:267-268 (a proof without the change is held) and shakedown/SKILL.md:217. None settles what a new test may do to a real system.
    - The replay behind the ticket was found and read. In 3 of 3 intakes with fan-out, plan questions and probe, the API tests were read and no record names the effect. In 3 of 3 runs of the other tool the effect is named.
    - On that ticket no acceptance criterion covers the successful send, so only a decision row can hold the limit.
    - That consumer's normal live tests create their own records and remove them, so a rule on every write there would ask on ordinary tickets.
    - run.sh runs the configured checks at every pushed head, so a harmful test acts in each round.
    - spec-reviewer: no blockers, nine warnings. D-2 to D-6 and D-9 settle them.
    - No eval or selftest covers the contents of the list. decision-questions-eval grades the shape of questions on one other ticket.

</details>
