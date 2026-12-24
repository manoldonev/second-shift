# Decision record — #1641 Intake leaves three things for the build to find: an unrunnable test, human-only setup, and the operator's own condition

Receipt: v6

## Summary

Three wording changes in intake and two sentences in the build prompt. Intake asks about a test that no runner can take before the build finds it. It records what a person must set up as a row, without a question. It keeps the operator's own words when an answer adds a condition.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the logs or a trial, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When the Receipt stage looks at the runners | In "Test intent" of `receipt.md`, when the config entry that the lane reads has `testRunners`. For each behavior line, the stage finds where a sibling test of such behavior lives. With no sibling, it takes the place where the repo keeps tests of that kind. When one fitting place matches a `when` glob, it asks nothing and writes nothing extra. With no `testRunners`, it skips the step. | user-delegated | intent |
| D-2 | How a path matches | As in the scheduler: a shell `case` pattern, so `*` also crosses `/`. run: `git show origin/main:plugins/dev-pipeline/skills/run/run.sh \| grep -c 'case "$1" in $g)'` → 1, in `runner_for`; `docs/config-schema.md` says the same of `testRunners` | codebase-derived | fact |
| D-3 | What the question offers | Only when no fitting place matches. The options are `unchecked`, a test in a place that a runner matches, and a new runner in the config before the launch. The answer is the `intent` row that the present rule asks for. For the second option the row names the path. An unattended intake follows the present rule for it: a `pause-and-ask` region. | user-delegated | intent |
| D-4 | Whether the stage also checks that the suite boots what the test needs | No. Only the glob match stays. Departs from the ticket's Proposal: Check that a configured `testRunners` glob matches that path, and that the suite there boots what the test needs. | user-delegated | intent |
| D-5 | Whether human setup is a question | Never. One bullet under "How it is built" in step 2 of `plan-interview/SKILL.md` says so. The need comes from the ticket, the code or a settled row. It becomes a `codebase-derived` row and reopens no settled row. A ticket without such a need gets no row and no "none" line. Whether the thing exists already is not asked, because the check in the row shows it. | user-delegated | intent |
| D-6 | The form of a setup row | The Resolution says what to do and whether it is due before the merge or before the deploy. Then comes `Verify: <how>`, then the evidence of the need as `run:`. For a need that the ticket states, that is the read of the ticket and its sentence. Under jira the read is `getJiraIssue <KEY>`. For a need that follows from the code or a settled row, it is a search of the repo, and the text names the row. `Verify:` is the mark by which the build finds these rows. A check that works only after the deploy can be the `Verify:` text. It does not become a `PM-n` item. | user-delegated | intent |
| D-7 | Whether `Verify:` is free to use as a mark | Yes. run: `git grep -hE '^\\| D-[0-9]+ .*Verify:' origin/main -- docs/plans \| wc -l` → 0 | codebase-derived | fact |
| D-8 | The build prompt | Two additions in `build_prompt`, for both trackers. The `## Before you merge` item asks to name each record row whose Resolution holds a `Verify:` sentence: what to set up, when it is due, how to check it. The task-plan paragraph says that a task is work that the session can do, and that such a row is not a task. The item stands in round 1 only, because later rounds keep the body. | user-delegated | intent |
| D-9 | When a bullet carries the operator's words | When the answer adds a condition, or is free text that does more than pick a shown option or delegate. This includes the answer to a fact question. The bullet then ends with `Operator: "<exact words>"`, on one line. It quotes only the words on that decision. The condition itself also stands in the Resolution, because only rows bind the build. A plain pick and "your call" get no quote. The rule stands in `interviewing-baseline/SKILL.md`, "Options weighed", with one example. | user-delegated | intent |
| D-10 | Private names and secrets in a quote | The quote follows the redaction rule of `requirements.md`, "Redaction, title and body", with the same placeholders inside the quote. A name that the repo's own rules keep out of committed text becomes `<redacted>`. Redaction comes before "exact". Departs from AC-5: A row answered in free text, or with an added condition, carries the operator's exact words at the end of its `Options weighed` bullet, and `ledger-lint` passes such a record. | user-delegated | intent |
| D-11 | Whether a present rule covers quotes | No. The redaction rule speaks of the ticket body only, and the baseline has none. run: `git grep -ilE 'redact' origin/main -- plugins/intake-toolkit/skills ':!*selftest*' ':!*fixtures*'` → `requirements.md` only | codebase-derived | fact |
| D-12 | Whether the lint accepts the form | Yes, with no change to the lint. Tried in a scratch copy with the example in the baseline and a case that lints it. run: `bash ledger-lint-selftest.sh` → the example passes as the bullet of a `user-answered` row; without the example the new case fails | codebase-derived | fact |
| D-13 | A quote that a build edit replaces | Accepted. A build that changes a row may replace its bullet. The first commit of the record keeps the quote. Quotes of answers given during a build are not part of this ticket. | user-delegated | intent |
| D-14 | Whether a held-out check on old tickets must come first | No. No part adds a question to an ordinary ticket, and none reopens a settled row. Reopened right rows were the harm that was measured before. The question of D-3 stands only where the scheduler would later end red. The operator's normal read of runs shows a wrong effect. | user-delegated | intent |
| D-15 | How often the question of D-3 would have come up here | Never, in the saved runs. run: `find .claude/pipeline-state -name 'fails-without*log' -print0 \| xargs -0 grep -l 'matches no configured' \| wc -l` → 0 of 184 logs; the 95 committed record and plan pairs with tagged tests also name no behavior test outside the two globs | codebase-derived | fact |
| D-16 | Where the tests go | AC-4 and AC-7: beside case (pc1) in `run-record-selftest.sh`, whose record has a Test intent section. AC-5: a new case in `ledger-lint-selftest.sh`. The example starts with the literal `- D-n:`. The case takes it out of the baseline, puts the row's id in, and lints it as that row's bullet. It fails when the baseline has not exactly one such example. No fixture and no shared library changes. | user-delegated | intent |
| D-17 | Criteria without a test | AC-1, AC-2, AC-3 and AC-6 are exempt. Each is only instruction text for an intake session. The first sentence of AC-5 is instruction text too, and its line tests the rest. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-18 | One build or two | One. It changes three instruction files, two prompt sentences and two suites. No part has to wait for another. | user-delegated | intent |
| D-19 | Order | The build starts after #1617, #1202, #1203, #995, #1019 and #1639 are merged. It finds each place by its text and never by a line number. Neither prompt place is in a block that #1617 moves into a skill. | user-delegated | intent |
| D-20 | PR title and trailer | `feat(intake-toolkit,dev-pipeline): intake settles unrunnable tests and human setup, and quotes the operator's conditions`. The body has a `Changelog:` trailer. Migration: none. | user-delegated | intent |

Options weighed:

- D-1: (a) one fitting place that matches is enough — no question on an ordinary ticket; (b) the most likely place only — it asks although a test can run elsewhere. The agent chose (a) because extra questions did harm before.
- D-3: (a) three options, recorded in the present row — no new form in the receipt; (b) offer only `unchecked` — the operator cannot choose a test that runs. The agent chose (a) because a question needs at least two viable options.
- D-4: (a) drop it — the match is mechanical; (b) keep it with a look at one sibling test — a guess that can add a question to any ticket. The agent chose (a) because the ticket itself calls it a judgment.
- D-5: (a) a fact row — it adds no question, as the data provenance item does today; (b) a decision question — one more question for each such ticket; (c) No new mechanism: rely on the prompt's "each deploy, migration or other PR" — loses secrets, grants and sign-offs. The agent chose (a) because the need is a fact and not a choice.
- D-6: (a) `Verify:` as the mark — the ticket names it already; (b) a mark of its own such as `Setup:` — one more word for the same row. The agent chose (a) because no present row uses it.
- D-8: (a) two sentences in the prompt — small, and both build paths get them; (b) the scheduler reads the rows and lists them — more code for the same list. The agent chose (a) because the build already fills that section from the record.
- D-9: (a) quote only what a pick does not say — a plain answer looks as today; (b) quote every answer — a log of the interview, which the ticket rules out. The agent chose (a) because of AC-6.
- D-10: (a) the present redaction rule plus the repo's own rules — nothing private reaches a public record; (b) no rule — an exact quote can carry a name or a token; (c) no quote when something must be redacted — the condition's wording is lost. The agent chose (a) because the record is committed.
- D-13: (a) accept — the first commit has the words; (b) tell the build to keep the quote — a longer prompt for a rare case. The agent chose (a) because nothing is lost for good.
- D-14: (a) ship without a check — D-15 shows no effect on an ordinary ticket; (b) a held-out check first — the last one used about 16 million tokens on 28 tickets, for a question that never came up here; (c) wait for the next evaluation of intake — none is planned. The agent chose (a) because the design adds no question to an ordinary ticket.
- D-16: (a) present suites — each case stands beside its like; (b) a new suite — one more file for two cases. The agent chose (a) because it is smaller.
- D-17: (a) exempt the four — no test of prose; (b) search the text for words — this repo does not allow such a test. The agent chose (a) because the operator delegated this kind.
- D-18: (a) one build — it fits one session; (b) split off part 1 or the `run.sh` part — it helps only when a part must wait for a check. The agent chose (a) because of D-14.
- D-19: (a) after the six — no conflict in `run.sh`; (b) before them — a later build must merge its prompt edits. The agent chose (a) because the calling session set that order.
- D-20: (a) `feat` — intake gains three abilities; (b) `fix` — nothing worked wrongly. The agent chose (a) because it is the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: exempt — only instruction text for the Receipt stage (D-17)
AC-2: exempt — only instruction text for the Receipt stage (D-17)
AC-3: exempt — only instruction text for the Interview stage (D-17)
AC-4: the first build prompt asks, in its `## Before you merge` item, to name each record row whose Resolution holds a `Verify:` sentence, with what a person must set up, when it is due and how to check it
AC-5: a record whose bullet of a `user-answered` row is the baseline's own example of a quoted answer passes `ledger-lint.sh --receipt`, and the baseline has exactly one such example
AC-6: exempt — only instruction text for the interview (D-17)
AC-7: the task-plan paragraph of the first build prompt says that a task is work that the session can do, and that a record row with a `Verify:` sentence is not a task

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The runner question in the Receipt stage | decided (D-3) |
| S-2 | An intake whose config has no test runners | decided (D-1) |
| S-3 | A setup row in the decision record | decided (D-6) |
| S-4 | The PR body's `## Before you merge` section | decided (D-8) |
| S-5 | The task plan of a build | decided (D-8) |
| S-6 | A quoted answer in the record | decided (D-9) |
| S-7 | Private text in a quoted answer | decided (D-10) |
| S-8 | An in-plan ledger from plan mode or grill-me | out-of-scope — it reads the same shared text and gets no text of its own. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket, amended. spec-reviewer: no blocker. Its gaps are in D-3, D-5, D-6, D-8, D-9, D-10, D-13 and D-17. AC-7 is new, for a part of the proposal that had no criterion. implementability-probe: seven criteria covered, no blocking guess-point. Its two are settled in D-6 and D-16.

Split: not split. D-18 gives the reason.

Explore: done. Read the intake files, both prompt places, the runner match and its red text, the lint's options check, and the records of the six tickets that build first. Counted the saved logs and the committed plans. Tried the example, the two prompt sentences and their cases in scratch copies.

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
