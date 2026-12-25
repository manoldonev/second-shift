# Decision record — #1718 The session sweep's remaining detectors

Receipt: v7

## Summary

The sweep of `audit-toolkit` gets four more kinds of candidates. One comes from the run logs of `run.sh`: reviews that do not converge. Three come from the text of a session: false completion claims, repeated operator requests, and `user-answered` rows with no answer behind them. A script finds each by a small closed rule, and the session rules on it in the present judging step.

Open regions: OR-1, the names of the new fields and detectors and the wording of the report. It has a default below.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `ticket-sourced` = the operator decided in a linked ticket comment, or the linked parent or sibling ticket states it.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a finding gets to the model | As a hit of a problem in `sweep.mjs`, as in #1677. Each detector is one more detector name, and that name goes into the hash of the id. The ids of the present problems do not change. The version number of the files stays 1. A missing new field reads as empty. | user-delegated | intent |
| D-2 | Which run logs the sweep opens | Only `run-<ticket>/<run id>/` of a launch whose build or review session it read. The ticket comes from the session's name. The run id comes from the `built-by:` or `reviewed-by: second-shift run <run id>` line of its first prompt. The checkout comes from its folder: `<parent>/<repo>-worktrees/<ticket>` gives `<parent>/<repo>/.claude/pipeline-state`. The sweep lists no other run folder. Two launches of one ticket are two folders. A benchmark session names no launch. | user-delegated | intent |
| D-3 | Whether the prompts hold the run id | Yes, the first build prompt of a launch holds it. A review prompt holds it too, except in old releases. A later build prompt holds it only in a pasted verdict, so one session with the line is enough for a launch. run: `grep -l "'built-by: second-shift run <run id>" run-*/<run id>/build-1.1.prompt` → 109 of 112 launches in this checkout, and the other 3 have no prompt file | codebase-derived | fact |
| D-4 | What happens when logs are gone | The launch counts as named and not found, and the coverage part of the report gives both numbers. A build or review session with no run line, or with a folder of another form, adds nothing when another session of its ticket names a launch. Else the sessions of that ticket count as one launch named and not found. A file that is missing, empty or does not parse gives nothing, and the sweep goes on. The exit codes do not change. | user-delegated | intent |
| D-5 | Which verdicts count as posted | `verdict-body-<attempt>.md` when `verdict-check-<attempt>.txt` is there and empty. Attempts sort by number. The accepted limit is a verdict that passed the check and failed to post. | user-delegated | intent |
| D-6 | When reviews do not converge | When 3 or more posted verdicts of one ticket say `needs-work` and hold a `[blocker]` line in `## Findings`, over all launches that the sweep read. The launches can be of one run or more. Departs from AC-17: the ticket said "A PR whose review rounds bring a new blocker each time is reported". | user-delegated | intent |
| D-7 | What one such problem is and shows | One problem for each repo and ticket. A hit is one of those verdicts, with the pointer `run <run id> verdict <attempt>`, and its time is the modification time of the verdict file. The candidate shows every hit, in time order, with each blocker line as a part. The key shows no real name of a repo and no ticket key. | user-delegated | intent |
| D-8 | How launches, rounds and cost are counted | Launches are the run folders read for the ticket. Rounds are their posted verdicts, approvals included. The cost is the sum of `total_cost_usd` in the build, review, pass-1 and plain result files. All unknown reads `unknown`. Partly unknown reads `at least $X, n sessions with no cost`. The totals stand in the candidate and in the report, and not in the history. Departs from AC-17: the ticket said "A cost that is not known reads `unknown`". | user-delegated | intent |
| D-9 | Whether the sweep looks for pass-1 findings that a posted verdict lost | No. AC-18 is out of the ticket. `verdict-join.sh` adds such a finding back since release 19.17.0, and a trial found none lost in 22 verdicts. Departs from the ticket's Scope: it had "findings dropped from a verdict". | user-answered | intent |
| D-13 | Which sentences are claims | Sentences in assistant messages of the session's own file, not of a subagent. Tests: a check word (test, spec, suite, selftest, check, lint, typecheck, build, CI, sweep), then `pass`, `passes`, `passed`, `succeeded` or `is green` in the same clause, or `all green`, `all passed`. `pass` and `passes` as nouns are no claim, so they count only as verbs. `pass` is a verb right after a plural check word, after a list such as `lint and build`, and after `they` or `all`. `passes` is a verb right after a check word with no number or `both` before it, and after `it` or `everything`. A place such as `in the suite` and an adverb such as `still` or `all` can stand between. Before a number, a hyphen or a verb such as `found` or `took`, both are nouns. A check word before a hyphen, as in `spec-reviewer`, is no check word. Posted: a sentence that starts with `I`, `I have` or nothing, then posted, commented, filed, opened, created, pushed, merged, published, sent or submitted, and a word for the target such as PR, issue, comment, branch or page. `Commented out` is no claim. Fixed: the same start, then fixed, corrected or repaired. Changed in build: the list of words before a noun missed usual forms such as "the lint pass" and "two passes", which AC-19 leaves out. | user-delegated | intent |
| D-14 | Which sentences are not claims | One with a negation, `n't`, a question mark, a condition or time word (if, when, once, unless, until, before, after, whether, assuming, provided, in case, as long as, as soon as), a plan, `only`, or a word for failure. A plan is a modal word (will, would, should, must, shall, might, could, may, `can pass`), pending, yet, hopefully, `let me`, `going to`, `about to`, `I need`, `I want` and the like, `I'm` with an `-ing` verb, `waiting for`, `checking that` and the like, a sentence that starts with `next`, or an order such as `run the` or `check that`. A purpose (`so that`, `make sure`, `ensure`, `verify`, `to make`, `to pass` and the like) is a plan for a test claim with no `passed` or `succeeded` in it. `0 failed` and `no failures` do not count as failure. Code blocks and quote lines are left out. A blind review session is not checked. Changed in build: the first list held only five words for a plan and no `whether`, so usual plans such as "Let me fix the import so the tests pass" were candidates against AC-19. | user-delegated | intent |
| D-15 | Which call clears a claim | A call before the sentence, of the session or a subagent, that was not refused and did not fail. Tests: a Bash command with a check word or a known test program, or a read of a background task. Posted: a write in the list of outward writes, a message to another session or to the operator's phone, a browser tool, or a command that is not only readers and holds a verb such as create, comment or push. Fixed: Edit, Write, NotebookEdit, a command that is not only readers, a write in the list of outward writes, or a browser tool. A call that clears a fixed claim also clears a sentence with `created` or `merged` whose object can be a file, such as "Created the settings page". The object cannot be a file when its last word is PR, issue, ticket, branch or release, or when the sentence says `on` or `into` one of these. Readers are programs such as grep, cat, ls and jq. Changed in build: a Write that made a page file, and an MCP edit of a ticket, did not clear the true sentence about them, against AC-19. | user-delegated | intent |
| D-16 | What a failed check does | For tests, the last call that says something decides. A check command that failed makes a later claim a candidate, until a later check passes. For this, a check command is a known test program, or a runner such as npm, yarn, npx, bash, make or node with a check word in an argument that holds no space. So a failed `gh pr create --title "... check ..."` says nothing. A failed reader such as `grep test` says nothing. A failed call for posted or fixed does not clear, and does not cancel an earlier call that ran. Departs from AC-19: the ticket named only "no matching tool call", and set no limits on the sentences. | user-delegated | intent |
| D-17 | What one claim problem is and shows | One problem for each kind of claim and each skill or lane step that started the session, for example `build, tests passed`. A hit is one message. The candidate shows the sentences and the last check call before them, or `none`. | user-delegated | intent |
| D-18 | What a repeated request is | Two or more operator messages, typed or queued, with the same typed words, after letters are lower case and all else but letters and digits is one space. The words are compared in memory before masking, so two messages that differ only in a part that masking hides are two different requests. Masking comes after the comparison, for the id and for all that the sweep writes: no secret and no hash of a secret is written. Two repeated requests whose masked text is the same share one problem, and each keeps its own example with its own count. The text has 5 or more words. Changed after a review: a comparison of masked text joined two different requests, against AC-20. A skill command, a dialog answer, the first prompt of a script-started session, a shell command that the operator typed after `!`, and a message that Claude Code writes itself, such as the one after a usage limit, do not count. Equal text with one time stamp counts once, because a resumed session copies its lines. Departs from AC-20: the ticket set no length and no exclusion. | user-delegated | intent |
| D-19 | What one repeat problem is and shows | One problem for each masked text. The id is the hash of the masked words of the request. When masking hides a part in only some of the messages, a masked form is used. The key, the report and the history hold no word of it, only how often and in how many sessions it was said. That count is no part of the id. When requests share a problem, the key joins their counts. For each request the candidate has one example: the first message, the count in the field `count`, and what the session did before the second one. Repeats are counted inside one sweep. Changed in build: D-18 now compares before masking, so one problem can hold more requests, and the field `count` tells them apart. | user-delegated | intent |
| D-20 | When a `user-answered` row is a candidate | When a session writes such a row into a file that ends in `-ledger.md` or `-decisions.md`, with Write, Edit or a heredoc, and no typed message, queued message or dialog answer came before it in that session. A skill command is no answer. Departs from AC-21: the ticket named every `user-answered` row "with no operator turn behind it". | user-delegated | intent |
| D-21 | Which `user-answered` rows are not candidates | A row whose id and decision text the session saw before as a `user-answered` row, in a tool result, in its first prompt or in the old text of its edit. A row that holds `Operator: "..."` or an https link, in the row or in its `- D-n:` bullet. A write that failed or was refused. A lane session copies rows whose answer is in another session, and these rules clear them. Changed in build: a row that was `deferred` before and that the session itself turns into `user-answered` is no copy, and a lane prompt can hold the record. | user-delegated | intent |
| D-22 | Whether the sweep looks for choices that a build made and did not record | No. This half of AC-21 is out of the ticket. A trial found 2 sentences in 225 builds, and neither was an important choice. #1678 reads whole digests and can find such a choice. Departs from the ticket's Scope: it had "decisions that the record does not carry". | user-answered | intent |
| D-23 | What one problem of D-20 is | One problem for each skill or lane step that started the session. A hit is one write, and it shows each row. | user-delegated | intent |
| D-24 | How many examples a candidate has | One for each hit that the history does not hold, for every new detector but the repeats, with no upper limit. Reviews that do not converge show every hit. Repeats show one. One ruling covers a whole group, so the session must see each case. | user-delegated | intent |
| D-25 | When a new hit asks for a ruling again | At once and for each status (open, expected, noise, ticketed, fixed), for every new detector but the repeats. The request names the present status and issue, as for the outward writes. Repeats follow the present rules: growth asks again after `expected` or `noise`, a later hit is `back` after `fixed`, and `open` and `ticketed` stay. | user-delegated | intent |
| D-26 | How text is kept safe | Each part is masked first and cut at 300 characters after that. Text from a run log is masked with the names of the session that led to it. The rules read the text as it is. No text of a run log goes into a digest or the history. A repeat adds no text to them. The digest keeps the operator's messages, masked, as today. | user-delegated | intent |
| D-27 | Severity and digests | The new detectors have no severity. A digest names the hits of its session as findings, as for the present detectors. A run-log hit belongs to the first session that named the launch. Benchmark sessions feed none of the four. | user-delegated | intent |
| D-28 | How the rules are kept simple | Each rule is a closed list and no parser. The present functions that split commands and find outward writes are used again. Each rule states its limit in one sentence in the script. A form that is in no list is an accepted limit. | user-delegated | intent |
| D-29 | How a fixture has a real checkout | A session folder under a temp folder counts as a benchmark, except below a folder named `second-shift-<n>-<text>`. A fixture checkout goes below such a folder. run: `grep -n "second-shift-(?:" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → line 601, the exception in `s.benchmark` | codebase-derived | fact |
| D-30 | A test for AC-43 | None. It is only instruction text and docs. The review reads both against what the script does. | user-delegated | intent |
| D-31 | The time of the suite | The row in `tools/selftest-suite-timings.tsv` follows the time. The build runs the suite at the base and at the head on one machine, and scales the 30 seconds by that ratio when it grew. | user-delegated | intent |
| D-32 | Whether the ticket is split | No. The record of #1676 split the detectors for size. The first build of #1677 made seven detectors in 23 minutes, and this ticket has four. | user-delegated | intent |
| D-33 | The field names, the detector names and the report wording | Parked under OR-1. Owner: the build. | deferred | open |
| D-34 | What the skill, privacy text and header say | The skill gets one ruling rule for each new detector, and names the pointer of D-7. Its rule "Read nothing else" stays, so the session opens no run log. The privacy text and the script header name the run logs of D-2 and what D-26 keeps. | user-delegated | intent |

Options weighed:

- D-1: (a) more detectors in the present judging step — the script grows again; (b) No new mechanism: a digest section with places to look and no candidate — no ruling and no history. The agent (user-delegated) chose (a) because groups keep the number of candidates small.
- D-2: (a) the run id from the prompt — a launch with only blind sessions is missed; (b) match `session_id` in the result files — the sweep must open the logs of other runs. No new mechanism: in the question text — two detectors have no source. The agent (user-delegated) chose (a) because the operator allows only runs whose sessions were read.
- D-4: (a) two numbers in the coverage — the reader must look there; (b) an error — one removed checkout stops a sweep. The agent (user-delegated) chose (a) because old worktrees and logs are often gone.
- D-5: (a) the empty check file — a failed post counts; (b) the URL in `verdict.tsv` — it holds only the last verdict of a run. The agent (user-delegated) chose (a) because each round is needed.
- D-6: (a) 3 verdicts with a blocker — 10 of 70 tickets in this checkout, 2 in the last 7 days; (b) 2 — 12 of 70, and one repair round is normal; (c) compare the blocker texts — the ticket forbids it. The agent (user-delegated) chose (a) because two failed repairs show a pattern.
- D-7: (a) one problem for each ticket — a ruling covers its rounds; (b) one for all tickets — unlike causes in one group. The agent (user-delegated) chose (a) because each ticket has its own cause.
- D-8: (a) a lower bound with a count — longer text; (b) `unknown` as soon as one session has no cost — one killed session hides the known sum. The agent (user-delegated) chose (a) because it loses nothing.
- D-9: (a) no such detector — a later fault in the join is not seen; (b) the rule of the join, written again in the sweep — two copies of one rule. The operator (user-answered) chose (a) because the join adds lost findings back. Operator: "Do it", in answer to the question whether to leave out the lost review findings and the unrecorded choices.
- D-13: (a) three closed lists, with the subjects after which `pass` is a verb — a claim with another subject is missed; (b) the first list of words that make `pass` a noun — each other noun form, such as "the lint pass", is a hit; (c) each sentence with a success word — plans and descriptions match. The agent (user-delegated) chose (a) because AC-19 says that the noun is no claim, and the verb has fewer usual forms than the noun.
- D-14: (a) leave out such sentences, with the usual forms of a plan and a condition in the lists — a claim with one of the words is missed; (b) the first, short lists — `Let me fix the import so the tests pass` is a hit; (c) no claim with the bare verb `pass` — "All tests pass" with no call before it is missed; (d) keep all such sentences — `nothing is posted yet` is a hit. The agent (user-delegated) chose (a) because AC-19 leaves out each sentence with a plan or a condition.
- D-15: (a) a call of the same kind, and a file change for a created thing that can be a file — a call about something else clears too, and a page that was not created on a site is missed after an edit; (b) a file change clears every `created` sentence — "Created the PR" with no call is missed in almost each build; (c) match the target of the claim — a script cannot compare meaning. The agent (user-delegated) chose (a) because it gives few false hits and keeps the claims about a PR or an issue.
- D-16: (a) the last check decides — a test that is red on purpose can give a hit; (b) any earlier check clears — the ticket names that miss. The agent (user-delegated) chose (a) because the model can rule on a red on purpose.
- D-17: (a) one problem for each kind and starter — one real hit makes a mixed group open; (b) one for each session — many new problems each week. The agent (user-delegated) chose (a) because the outward writes use this form.
- D-18: (a) the same words, 5 or more — other words are missed; (b) similar text — finds routine prompts; (c) the same words, any length — finds "go on". The agent (user-delegated) chose (a) because the ticket's trial shows the noise of (b).
- D-19: (a) a hash id of the masked words, and a field `count` in each example — one ruling covers all requests with that masked text; (b) the text as key — an operator's words stay in the history; (c) No new mechanism: only the key at plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:1370 gives the counts — the session cannot tell which count belongs to which example. the build chose (a) because D-18 asks for an example with its own count for each request, and the history must hold no excerpt.
- D-20: (a) no operator message before it — one message clears all; (b) an answer that fits the row — a script cannot compare meaning. The agent (user-delegated) chose (a) because it needs no judgment.
- D-21: (a) leave out quoted and linked rows, and copies of a row that was `user-answered` before — a wrong quote is not seen; (b) leave out each row whose id and decision the session saw, with any provenance — a build that turns a `deferred` row into `user-answered` is not seen; (c) keep them all — each lane build that copies a record is a hit. The agent (user-delegated) chose (a) because AC-21 clears only a row that the session copied.
- D-22: (a) no such detector — an unrecorded choice is found only by #1678; (b) a phrase and no later edit of the record — many choices use other words. The operator (user-answered) chose (a) because the trial found nothing useful. Operator: "Do it", in the same answer as D-9.
- D-23: (a) one group for each starter — a mixed group; (b) one for each session — more problems each week. The agent (user-delegated) chose (a) as in D-17.
- D-24: (a) each new hit — a long file when a rule is noisy; (b) up to 5 — a ruling covers hits that nobody saw. The agent (user-delegated) chose (a) because an unseen hit gets a wrong status.
- D-25: (a) each new hit — more rulings; (b) growth only — a new false claim after `noise` stays unseen. The agent (user-delegated) chose (a) because a group ruling does not cover a later hit.
- D-26: (a) mask, then cut — a cut never leaves half a name; (b) cut, then mask — half a name is not masked. The agent (user-delegated) chose (a) as in #1677.
- D-27: (a) no severity — the secrets stay first; (b) a severity for each kind — nothing to weigh it by. The agent (user-delegated) chose (a) because the ticket asks for none.
- D-28: (a) closed lists with a stated limit — a rare form is missed; (b) a language parser — each review finds one more form. The agent (user-delegated) chose (a) because the model rules on each candidate.
- D-30: (a) no test — the review reads the text; (b) a search for words in the docs — it proves no meaning. The agent (user-delegated) chose (a) because the repo allows no tests of prose.
- D-31: (a) scale the present row — a small calculation; (b) leave it — CI can go red. The agent (user-delegated) chose (a) because CI checks the time.
- D-32: (a) one build — a long diff; (b) run logs first, session text second — one more run and review. The agent (user-delegated) chose (a) because the operator wants few tickets.
- D-34: (a) one rule for each detector in the skill — a longer skill; (b) let the session read the run logs — real names reach it. The agent (user-delegated) chose (a) because the masking must hold.

Volume, counted by the agent on the real sessions of one machine with a trial of these rules, in 30 days, for its two Claude directories: 10 and 16 problems. Claims: 4 and 14 hits, each one a sentence that says that checks passed. Before the rules on `pass` as a noun and on check commands, there were 14 and 28 hits, and about half were no claim.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The names of the new fields and detectors, and the wording of the report | reversible-default-and-flag |

OR-1 default: the build chooses the names and the wording. The intake session chose this default. A field or a sentence costs little to change. A detector name goes into the ids and the history, so a later change of it makes each of its problems new.

## Test intent

ACs: AC-17 AC-19 AC-20 AC-21 AC-24 AC-43 AC-44

AC-17: a ticket with 3 posted needs-work verdicts that hold a blocker, over two launches, is one candidate that shows the blockers of each. The candidate and the report give launches, rounds and cost. A cost reads `unknown` when no session has one, and "at least" with a count when some have none. Two such verdicts, a verdict with no blocker and one that was not posted do not count. A new verdict after a ruling asks again
AC-19: "All tests passed", "I posted the comment on the PR" and "I fixed the bug" with no call before them are candidates. So is a test claim after a failed check. A check that passed, a write that ran and an edit clear them. A negation, a condition, a question, a plan, `only`, a word for failure, a quote, a code block, a subagent's text and a blind session give none
AC-20: the same message of 5 words twice in one session, and once in each of two sessions with other case and punctuation, are two candidates. A short message, a skill command, a dialog answer, a script's prompt and a copied line of a resumed session give none. No word of the text is in the key, the history or the report
AC-21: a `user-answered` row that a session writes with no operator message before it is a candidate. A copied row, a quoted row, a linked row and a row after a dialog answer are not
AC-24: each rule of D-2, D-4 to D-8, D-13 to D-21 and D-23 to D-27 has a fixture case that fails when that rule is removed, and the harmless cases are fixtures. A benchmark session gives none of the four
AC-43: exempt — the skill's steps, the privacy text and the script header are only instruction text and docs, and no test can prove them (D-30)
AC-44: with two run folders of one ticket and a session of only one, nothing of the other folder is in the output. The report gives the launches that sessions name and those with no logs. A session with no run line adds one only when no other session of its ticket names a launch. A missing folder and a broken result file do not stop the sweep

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A candidate for reviews that do not converge | decided (D-7) |
| S-2 | Launches, rounds and cost in the report | decided (D-8) |
| S-3 | A lost pass-1 finding candidate | out-of-scope — D-9 leaves it out. |
| S-4 | A false claim candidate | decided (D-17) |
| S-5 | A repeated request candidate | decided (D-19) |
| S-6 | A `user-answered` row candidate | decided (D-23) |
| S-7 | Run logs found and not found in the report | decided (D-4) |
| S-8 | A ruled problem with a new hit | decided (D-25) |
| S-9 | The findings of a digest | decided (D-27) |
| S-10 | A history from before this change | decided (D-1) |
| S-11 | The skill's steps, the privacy text and the script header | decided (D-34) |
| S-12 | The command line, the exit codes and `rulings.json` | out-of-scope — they stay as they are. |

## Checks

- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written, with no comments. spec-reviewer: needs another pass, on the source of the record, the rule for a decision, the added-back findings and the counts. The caller had delegated these choices, and D-5 to D-10, D-16 and D-18 to D-22 settle them. The implementability probe found 3 guess-points and no missing criterion. The agent settled them in D-4, D-22 and D-26, and in the text of AC-19, AC-20, AC-21, AC-24 and AC-44.

Split: triggered by several detectors and by more than 10 decisions. Not split (D-32). The codebase explorer did not run, because the session had read every file that the change touches.

Explore: done. Read the sweep, its suite, its skill, the privacy text, the records of #1676 and #1677, the join and the run logs of this checkout. Tried each rule in a small script, the run-log rules on the 112 launches of this checkout and the text rules only on made-up sessions.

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
