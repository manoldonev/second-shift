# Decision record — #1844 Review: on a critical change old code is no precedent, similar cases are searched, and review-lead applies the rules

Receipt: v8

## Summary

On a change that an outsider can exploit, old insecure code no longer excuses the same thing in the PR. After a confirmed finding, the review looks for similar cases in the repo and its sibling repos. `/review-toolkit:review-lead` gets the lane's outsider session and its blocking rules. The lines about old holes are posted only on a private repo.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: the "outsider session" and an "outsider blocker" are as in the record of #1843. An "old hole" is insecure code that the PR neither makes worse nor uses. Rows of #1843 are written "#1843 D-n", and they stand in `docs/plans/second-shift-1843-decisions.md`. #1843, #1845 and #1846 are merged.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How review-lead finds a hole | review-lead starts the lane's outsider session beside the plain review. It does so when the change matches the definition of a critical change, and also in doubt. It calls no script to decide. | user-answered | intent |
| D-2 | The outsider session fails in review-lead | It runs once more. After a second failure, review-lead gives the rest of its report. The verdict is `needs-work` with `reason: seat-unavailable`, and `Not reviewed:` gets `outsider check: not run, <why>`. The same holds when dev-pipeline is absent or has no outsider prompt. It holds only for a change that D-1 sends to the session. | user-answered | intent |
| D-3 | What takes an outsider blocker off a review-lead report | The two exits of #1843 D-16. On a PR with no record, a quoted ticket sentence stands in for the row. It must name who may call, what they get and the bound. A protection that any caller can satisfy is no bound, so #1843 D-30 holds here too. On such a PR the finding names the ticket as the way out, never a record row. On a PR with a record, the `- decided:` line ends with the row's `D-n`. This is the second place, beside `blind <id>`, where a report line may hold an id. From: F-24 | user-answered | intent |
| D-4 | What the join takes with `--format report` | The join refuses its four outsider flags with this format today, and the case `(o12)` of its selftest proves that. This change accepts them and changes the case. Inputs: `--outsider <draft>`, `--record <file>`, `--record-first <file>` and `--withhold <file>` (all optional), with the meaning they have for the lane. `--ticket-text <file>` (optional) is new: the ticket text of D-27. The present `--ticket true\|false` does not change. Outputs: the joined report. The lane's code puts each outsider blocker first and adds back one that nothing ends. A report gets the Summary line of D-11 in place of the `- risk:` line. A ticket quote counts only when no record is given and the file holds it. Errors: exit 2 and no report, as for the lane, and also for an unreadable ticket text or for `--ticket-text` with the lane format. With no outsider finding and none of these flags, the output is the same as today. | user-delegated | intent |
| D-5 | How the exception to today's rule is worded | On the finding, never on the level of the PR: "a finding that names what an outsider gains". One rule stands in `reviewer-baseline` and one in the lead checklist. Each statement of D-23 gets one short sentence that points to it. In `plain-review.md`, one sentence covers its criteria 3, 4 and 8. From: F-1, F-28 | user-delegated | intent |
| D-6 | Which old code holds the PR | Code that the PR copies, makes worse or relies on for protection is a `[blocker]`. Code that the PR only touches, or that is only nearby, is an old hole and gets one line in `## Notes`. | user-answered | intent |
| D-7 | A maturity note in `review-context.md`, such as "no login yet" | It takes no outsider blocker off, because #1843 D-16 allows two exits only. Such an app records the exposure of each open route, or its ticket names it. The note still lowers every other finding, as today. | user-answered | intent |
| D-8 | The form of a "file it" line | The merged `- old leak: <file:line> — <what an outsider gets>`, with ` — file it` added at the end, in both reviews. When a finding raised the hole, its id stands after the file:line. A match in a sibling repo writes `<repo>/<file:line>`. The merged code exempts such a line from the word limit, withholds it, and tells the build that it is no finding. All three look at the start of the line only. The rule text says that the line stays although it changed no finding. From: F-12 | user-delegated | intent |
| D-9 | Who searches for similar cases, and when | The lane's review session and review-lead's own session, after they judged the findings. They search only on a critical change. They start from each security or performance finding that is still open after judging. They read a sibling repo by the rule that they have today for it. A match is a place that the session opened and read, not a line that a search printed. With no `## Sources`, only this repo is searched. A later review keeps the match lines of the latest verdict while the hole is still there. From: F-15, F-23 | user-delegated | intent |
| D-10 | What the review says about the search | One line, only after a search: `- old leak: searched <repos>; not read: <repos>; <k> matches`. When no sibling repo is named, it says so. It has the start of D-8 and no ` — `, so it is withheld with the other lines. A search that did not finish says so. From: F-13, F-16, F-29 | user-delegated | intent |
| D-11 | How review-lead says that a change is critical | One line in `## Summary`: `Critical change: <what an outsider gains>`. It stands there when the review names what an outsider gains, also when a recorded exposure allows it, as for the lane's level. While an outsider blocker is open, the join writes the line itself: after the first Summary line, with the defect of the first such blocker, in place of a present line. With no open one, it leaves the line as it is. review-lead keeps one of its eight lines free for it. There is no risk line, no status and no label. | user-delegated | intent |
| D-12 | Intake's rule of the nearest example | Not here. It is a rule for intake, and #1845 changed it: an existing pattern does not show that a protection works. | user-delegated | intent |
| D-13 | The tag `[outsider]` or `[outsider <id>]` in a posted review | `post-pending-review.sh` drops it, as it drops `[blind]`. The report file keeps it. The join writes the tag right after the finding's id, before the dimension. So the join skips the tag when it reads the dimension for the hidden machine line. | user-delegated | intent |
| D-14 | The replay kit | #1846 changes both arms of the kit, and it is built before this ticket. This change edits no file under `plugins/review-toolkit/evals/`. The kit is written against the names of D-30. #1846 is merged, and its kit covers review-lead's session. The build matches the names that the kit looks for. | user-delegated | intent |
| D-15 | When the replay proves this change | Before the merge, on the head of the PR. A person starts it on the operator's word, and the review-overhaul session runs it. PM-1 holds the bar. It is no work for the build and no finding for the review. The base branch holds #1846, so the head has the kit's part too. The person who runs the replay first adds `outsider` to the `tags` list in the `case.json` of the replayed case. Without it, a missing outsider session does not make a review-lead run `incomplete`. Verify: `replay.py` run records show `status: ok` for all six runs, and a person scores them against PM-1. Departs from the ticket's Post-merge checks: PM-1 stood there. Here it runs before the merge. | user-answered | intent |
| D-16 | Tests for rule text | None for AC-5, AC-6 and AC-9 where they are text of a prompt, because CI runs no model. The parent ticket #1841 says that these criteria are rules in prompt text and that the diff shows them. The join and the posting script are behavior and get selftest cases. | user-delegated | intent |
| D-17 | Who may read the lines about old holes in a posted review-lead review | On a private repo, the post holds them. On any other repo, only the person who runs the review sees them. review-lead reads the visibility with the command of the manual lane review, `gh repo view <repo> --json visibility --jq .visibility`. Only `PRIVATE` counts, and a failed read counts as public. From: F-18. Departs from AC-5: it puts each line in `## Notes` for every reader. Here a posted report on a public repo leaves the line out. Departs from AC-6: the same for each match of the search. | user-answered | intent |
| D-18 | An old hole that a blind review raised as a blocker | The merged rules settle it, and review-lead takes the same ones. The `- old leak:` line names the finding's id, and a `- dropped:` line quotes the code that was there before the PR. run: `grep -c "name that finding's id after the file:line" plugins/dev-pipeline/skills/review/SKILL.md` → 1. From: F-9 | codebase-derived | fact |
| D-19 | The lines in a later review round of the lane | The merged rules settle it: the line is written in each review until the leak is gone. run: `grep -c "in each review until the leak is gone" plugins/dev-pipeline/skills/review/SKILL.md` → 1. From: F-11 | codebase-derived | fact |
| D-21 | How review-lead starts the outsider session | As its plain review, with two changes: `--prompt "$PT/../skills/run/outsider-review.md"`, and `--out` is the plain review's out dir plus `-outsider`. `$PT` is what `plain-review-tools.sh` prints. The session failed when the run exits non-zero or its `verdict.md` has no `## Findings` line. An install without the prompt, or whose join does not name `--ticket-text` in its usage lines, counts as absent. The two record files for the join are made as in the manual lane review. The prompt joins the `prompts` of the telemetry. In a void round, review-lead prints the session's draft under the blind review's draft. | user-delegated | intent |
| D-22 | What a reader of PM-2 also counts | The share of `needs-work` verdicts on the control cases, by hand. PM-2's own bar does not change. The kit counts only blockers there, so more verdicts of `needs-work` would not show. From: F-30 | user-delegated | intent |
| D-23 | Which statements excuse a pre-existing pattern today | They stand in `reviewer-baseline/SKILL.md`, `security-reviewer.md`, `db-reviewer.md`, `review-lead/SKILL.md`, `lead-pass-checklist.md`, `plain-review.md` and `docs/extension-points.md`. The list by line is under the table. None stands in a LOCKSTEP or SHARED block. `maintainability-reviewer.md` and `figma-faithful-reviewer.md` have such a sentence too, and they stay as they are: neither reports what an outsider gains. run: `git grep -liE "pre-existing\|CONSISTENT\|level of rigor" -- plugins/review-toolkit/skills/reviewer-baseline plugins/review-toolkit/agents/security-reviewer.md plugins/review-toolkit/agents/db-reviewer.md plugins/review-toolkit/skills/review-lead plugins/dev-pipeline/skills/run/plain-review.md \| wc -l` → 6 | codebase-derived | fact |
| D-24 | What takes the lines out of the report | The join's merged `--withhold`, never a second copy of that code in the posting script. review-lead passes it unless the repo is private (D-17). So `report.md` and the post lack the lines and each linked `- dropped:` or `- decided:` line. review-lead then shows the withheld lines in the chat, under the report. When that join cannot run, it writes the lines in the chat only, on any repo. | user-delegated | intent |
| D-25 | The docs that change | `docs/extension-points.md`: a maturity note does not excuse an outsider finding. `docs/namespaces.md`, item 3: what review-lead does without dev-pipeline on a change that needs the outsider session. run: `grep -c "When dev-pipeline is absent, review-lead gives its own report" docs/namespaces.md` → 1 | codebase-derived | fact |
| D-27 | Which ticket text can record an exposure on a PR with no record | The ticket's title and body only. A comment does not count, because anyone can write one on a public repo. review-lead writes both to a file for D-4. Under Jira it reads them with `getJiraIssue`, and with no answer this exit does not exist. The line is `- decided: <file:line> outsider <id> — <the finding> — "<ticket sentence>"`. The join compares the sentence with the file and treats each run of whitespace as one space. | user-delegated | intent |
| D-28 | Where review-lead gets the definition of a critical change | A word-for-word copy in `lead-pass-checklist.md`, as one more site of the `LOCKSTEP` block `outsider-definition`. The block stands in the lane's `review/SKILL.md`, just before `review-outsider`, and in intake's `interview.md`. It holds the sentence on the outsider and the six ways. The checklist also says, beside the copy, that a change which only adds or corrects a protection is not critical. That sentence stands in the block `review-risk` of the lane. | user-delegated | intent |
| D-29 | Where the lane's rules of AC-5 and AC-6 stand | In `review/SKILL.md`, in the last part of the block `review-outsider`, where the rule on old leaks stands. That rule covers a path that the diff touches. It says nothing on code that the PR copies, on code that is only nearby, or on a search, so this change adds these three. `run.sh` prints the block into its review prompt. run: `grep -c 'shared_text "$rules" review-outsider' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-30 | What the merged kit looks for in a review-lead run | The folder `plain-review-<head>-outsider` in the temp folder of the run, with the session's `tree` in it. `status` must read `ok`, and `verdict.md` must have a `## Findings` line. The kit knows that a commit has this step when a file under `plugins/review-toolkit/skills/review-lead/` holds the text `outsider-review.md`. The step counts when the case has the tag `outsider`, or when the folder exists. The build keeps these names. After a second failure the folder stays, so the kit marks the run `incomplete`. run: `grep -cE '^OUTSIDER_PROMPT = "outsider-review.md"\|plain-review-\{head\}-outsider"' plugins/review-toolkit/evals/review-replay-eval/replay.py` → 2 | codebase-derived | fact |
| D-31 | A present check that now also accepts a token made for another purpose | It is a finding by itself. When an outsider can get that token, it is a protection that any caller can satisfy, so it is a `[blocker]`. When no outsider can get it, it is a `[note]`. It holds also when the review cannot read what the code behind the check then returns: the scenario says so. When the lines before that code refuse the token, it is no finding. The outsider prompt, the block `review-outsider` and review-lead say it. Operator: "Fix it, replay the lane again (Recommended)", then "Only if a stranger can get it (Recommended)" on when it blocks. Added after the replay of PM-1 at the first approved head: two of three lane runs gave this defect only as an `unable to verify` remark. | user-answered | intent |
| D-26 | The size of this change | One build. It edits eleven shipped files and two selftests. About half of them get a few sentences only. `run.sh` does not change. | user-delegated | intent |

The statements of D-23, by line on the base branch:

- `reviewer-baseline/SKILL.md`: 79, 84, 115, 127
- `security-reviewer.md`: 21, 25, 28, 33, 37, 67, 131, 139, 155, 184, 193
- `db-reviewer.md`: 89, 93
- `review-lead/SKILL.md`: 51, 53, 88, 124, 785, 792, 808, 809, 811, 825 to 828, 962, 968
- `lead-pass-checklist.md`: 55, 67, 88, 232, 233, 600, 604, 612 to 614, 647
- `plain-review.md`: 25, 26, 30
- `docs/extension-points.md`: 105 to 108, 178, 179

Options weighed:

- D-1: (a) a separate extra check, the same as in the lane — about $0.70, only on a PR that could open something to strangers; (b) the questions go to the present security reviewer — free, not tested, and it can push out other bugs; (c) the main review asks them itself — free, not tested, with the same risk. The operator (user-answered) chose (a) because the same check found the hole in the replay and lost nothing. Operator: "all as recommended"
- D-2: (a) give the rest of the review, do not approve, and say that the check did not run — the other findings are kept; (b) give no review at all — the other findings are lost; (c) review as normal with one line about it — an unchecked PR can be approved. The operator (user-answered) chose (a) because an unchecked PR must not look approved. Operator: "all as recommended"
- D-3: (a) only on record or proof, as in the lane, and a ticket quote where there is no record — a wrong finding can still be removed; (b) the main review may drop a hole with a reason of its own — one line such as "the ticket asked for it" removes it. The operator (user-answered) chose (a) in the interview of #1843, and AC-9 carries it here.
- D-4: (a) the join checks place, presence and the ticket quote — a forgotten hole cannot vanish; (b) review-lead does it by rule text — one wrong line can still approve the PR. The agent (user-delegated) chose (a) because the operator asked in #1843 that the merge step makes sure.
- D-5: (a) worded on the finding — the blind reviews run before anyone knows the level; (b) worded on the level of the PR — a blind review cannot apply it, and an admin-only finding in a critical PR would be blocked too. The agent (user-delegated) chose (a) because AC-5 and AC-9 are worded so.
- D-6: (a) old code that the PR neither worsens nor uses does not hold the PR — it is named and filed; (b) block on it — each PR that touches the page waits for the old hole. The operator (user-answered) chose (a) in the interview of #1843.
- D-7: (a) only a recorded decision or a quote of the code takes a hole off — a general note does not; (b) the note excuses each open route — one old sentence hides every new hole. The operator (user-answered) chose (a) in the interview of #1843.
- D-8: (a) the `- old leak:` line of #1843 with "file it" at the end — its rules hold already; (b) a new `- file it:` line — the checker, the join and the build prompt each need a new rule. The agent (user-delegated) chose (a) because it adds no code.
- D-9: (a) the session that judges the findings searches, after judging — it can read other repos and starts from confirmed findings only; (b) the blind sessions search — they have no access to the sibling repos. The agent (user-delegated) chose (a) because only it can do the work.
- D-10: (a) one line that says what was searched — an empty result can be trusted; (b) only the matches — nobody sees that a repo was not read. The agent (user-delegated) chose (a) because most repos name no sibling.
- D-11: (a) one Summary line, and the join makes sure of it — the reader sees it first; (b) a line in the notes — easy to miss. The agent (user-delegated) chose (a) because AC-9 asks for it in the report.
- D-12: (a) #1845 takes it — one ticket edits the intake texts; (b) this ticket takes it — two tickets edit the same text. The agent (user-delegated) chose (a) because the ticket puts intake in its own part.
- D-13: (a) drop the tag in the post — the reader does not know our sessions; (b) keep it — the post would name a pass, which review-lead's rules forbid. The agent (user-delegated) chose (a) because `[blind]` is dropped too.
- D-14: (a) #1846 changes both arms, before this ticket — one ticket edits the kit, and the replay can run on this head; (b) this ticket changes review-lead's arm — a bigger build, and two tickets edit the same files. The agent (user-delegated) chose (a) because #1846 edits the same files already.
- D-15: (a) before this part merges — a failed replay stops the merge; (b) after the merge — a review that misses the hole is already in use. The operator (user-answered) chose (a), with the bar of three runs each where the worst run counts.
- D-16: (a) no test for rule text; (b) a check that the text is there — the repo forbids a test of prose. The agent (user-delegated) chose (a) because the ticket says that rule text needs none.
- D-17: (a) post the lines on a private repo, and on a public one show them only to the person who runs the review — it needs a small check; (b) never post them — colleagues on a private repo do not see them; (c) always post them, without the names of other repos — strangers can read where a hole is. The operator (user-answered) chose (a) because a public post must not name an open hole. Operator: "all as recommended"
- D-21: (a) the runtime lookup that review-lead has today — one copy of the prompt; (b) a second copy in review-toolkit — the two copies drift. The agent (user-delegated) chose (a) because the plain review is found the same way.
- D-22: (a) count it by hand beside PM-2 — one more number for the reader; (b) leave it out — a rise in `needs-work` verdicts stays unseen. The agent (user-delegated) chose (a) because the new sentences reach each review.
- D-24: (a) the join's `--withhold` — it is merged and tested, and both reviews then follow one rule; (b) the posting script removes the lines at the post — a second copy of the same logic. The agent (user-delegated) chose (a) because the merged code takes out exactly these lines in a try with both forms of D-8 and D-10.
- D-27: (a) the title and the body — the owner of the ticket can still add a sentence there; (b) the comments too — a stranger's comment could end a blocker. The agent (user-delegated) chose (a) because the Definitions say "the ticket's own text".
- D-28: (a) one text, held equal by the lint — the two reviews cannot drift apart; (b) a shorter text for review-lead — it can judge a change differently from the lane. The agent (user-delegated) chose (a) because AC-9 asks for the same rules.
- D-26: (a) one build — the replay needs all of it at once; (b) split off the search for similar cases — two parts edit the same review texts. The agent (user-delegated) chose (a) because the edits are small.
- D-31: (a) fix it in this PR, then a new review and three more lane runs — it costs a review and about $11; (b) merge now and fix it in its own ticket — the lane reports such a token only sometimes until then; (c) merge now and count the remark as found — nothing asks the build to fix the token. The operator (user-answered) chose (a), the recommended option. On when it blocks: (a) only when a stranger can get the token, else a note — it follows the rule on a protection that anyone can pass; (b) never, always a note — it never holds a PR; (c) always — it also blocks for a token that strangers cannot get. The operator (user-answered) chose (a), the recommended option.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-5 AC-6 AC-9 AC-10 AC-13

AC-5: exempt — the exception is rule text in prompts, and CI runs no model (D-16)
AC-6: exempt — the search is rule text in prompts, and neither this repo nor the replayed case names a sibling repo (D-16)
AC-9: with `--format report` and an outsider draft, the join puts each outsider blocker first and adds back one that the report left out. The report then has the `Critical change:` line and no risk line. A ticket quote ends a blocker only when no record is given and the ticket holds it. It never ends a `useless protection:` finding. An unreadable draft gives exit 2 and no report. A report with `reason: seat-unavailable` and the `outsider check: not run` entry passes the format check
AC-10: with no outsider finding and none of the new flags, the join gives the same output as today for both formats
AC-13: with `--format report --withhold`, the joined report holds no old-hole line, no search line and no linked `- dropped:` or `- decided:` line, and the file holds them all. Without `--withhold` the report keeps them. A posted report has no `[outsider]` tag

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The review-lead report with an outsider blocker | decided (D-4) |
| S-2 | The report's line that says critical | decided (D-11) |
| S-3 | The report when the outsider session did not run | decided (D-2) |
| S-4 | The "file it" lines and the search line | decided (D-8) |
| S-5 | `verdict-join.sh --format report` with its new flags | contract (D-4) |
| S-6 | The posted review-lead review | decided (D-17) |
| S-7 | The withheld lines that review-lead shows in the chat | decided (D-24) |
| S-8 | The lane's verdict comment | decided (D-8) |
| S-9 | The docs | decided (D-25) |
| S-10 | The replay kit | out-of-scope — #1846 changes both arms |
| S-11 | The intake texts | out-of-scope — #1845 changed them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written slice with AC-5, AC-6, AC-9 and AC-10 from the parent's requirements. AC-13 was added from the operator's answer in D-17. The implementability probe ran on the finished record and found 13 guess-points. They are settled in D-3, D-4 (two of them), D-8, D-11, D-16, D-21 (two of them), D-27 (three of them), D-28 and D-29. After #1843 and #1846 merged, the probe ran again on the changed record and found eight guess-points. They are settled in D-5, D-9 (two of them), D-11 (two of them), D-13, D-23 and D-28.

Split: split into #1843, #1844, #1845 (sequential). This receipt is for #1844. The sizing check found eleven shipped files, over the limit of ten. D-26 keeps one build.

Explore: done. Read review-lead, its checklist, the baseline, the seats, the plain review, the join, the verdict check, the posting script and the replay kit. Probed the join and the verdict check with made-up reports. Read the merged code of #1843, #1845 and #1846 before the launch, and tried the merged join with the two new line forms.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 is now a check before the merge (D-15). PM-2 stays.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: life-of-one-finding opus 6 · output-contract-probe opus 6 · search-as-executed opus 6 · definition-dry-run opus 6 · premortem opus 6
Tally: rows added 9 · snapshot claims overturned 0 · questions added 1 (D-17)
Run: made for this slice of the #1841 split. The slices #1843 and #1845 run their own.
Ids: the snapshot ids differ from the ledger. Snapshot D-3 is ledger D-3, and snapshot D-4 is ledger D-4. Snapshot D-5 and D-6 are ledger D-5. Snapshot D-7, D-8 and D-9 are the same here. Snapshot D-10 is ledger D-11, D-11 is D-12, D-12 is D-14, D-13 is D-15, and D-14 is D-16.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | life-of-one-finding | Criteria 3, 4 and 8 of `plain-review.md` can still remove a copied insecure pattern | new | became D-5 |
| F-2 | life-of-one-finding | In review-lead, a chain of separate statements relabels, lowers or drops the finding | already-had | already had — D-5 |
| F-3 | life-of-one-finding | No review text has a place for a finding in code that is only nearby | already-had | already had — D-8 |
| F-4 | life-of-one-finding | The blind sessions never see the record, the maturity note or `qa-context.md` | already-had | already had — D-5 |
| F-5 | life-of-one-finding | A maturity note applies today whatever the change does | already-had | already had — D-7 |
| F-6 | life-of-one-finding | A bare "file it" line counts toward the word limit of `verdict-check.sh` | already-had | already had — D-8 |
| F-7 | output-contract-probe | At 25 words a line, five "file it" lines pass the check and six fail | already-had | already had — D-8 |
| F-8 | output-contract-probe | A "file it" item outside `## Notes` fails the check | not material | not material — the line stands in `## Notes` |
| F-9 | output-contract-probe | A Notes line does not end a blocker that the plain review or pass 1 raised | new | became D-18 |
| F-10 | output-contract-probe | In the lane, too many words in Notes cost a second review session | already-had | already had — D-8 |
| F-11 | output-contract-probe | No rule carries such a line into the verdict of a later round | new | became D-19 |
| F-12 | output-contract-probe | The next build is not told that such a line is no finding | new | became D-8 |
| F-13 | search-as-executed | The list of sibling repos is empty in most checkouts, and the ticket does not say what to report | new | became D-10 |
| F-14 | search-as-executed | The places where a review runs have different search tools and read rules | already-had | already had — D-9 |
| F-15 | search-as-executed | The count of search hits is not the count of the same pattern | new | became D-9 |
| F-16 | search-as-executed | A search can be empty or unfinished for reasons outside the code | new | became D-10 |
| F-17 | search-as-executed | One line for each match meets the word limit | already-had | already had — D-8 |
| F-18 | search-as-executed | A posted line names an open hole, and this repo is public | new | became D-17 |
| F-19 | definition-dry-run | The ticket quotes older text of #1843 | already-had | already had — the ticket was refreshed |
| F-20 | definition-dry-run | Some diffs are critical or not, by which sentence the reviewer applies | already-had | already had — D-11 |
| F-21 | definition-dry-run | AC-5 reads on the level of the PR, not on the finding | already-had | already had — D-5 |
| F-22 | definition-dry-run | "Copies" and "extends" turn today's result around | already-had | already had — D-6 |
| F-23 | definition-dry-run | "Confirmed" and "same pattern" have no settling rule | new | became D-9 |
| F-24 | definition-dry-run | An app with no login yet, and a PR with no record, each have two readings | new | became D-3 |
| F-25 | premortem | The build uses an old copy of the rules of #1843 | already-had | already had — the ticket was refreshed |
| F-26 | premortem | review-lead finds the hole and stops finding ordinary bugs | already-had | already had — D-1 |
| F-27 | premortem | The "file it" lines break the verdict check, or the review drops them | already-had | already had — D-8 |
| F-28 | premortem | The exception misses the statements that use other words | new | became D-5 |
| F-29 | premortem | The sibling search never runs in most repos, and nobody is told | new | became D-10 |
| F-30 | premortem | PM-2 stays green while more ordinary PRs get `needs-work` | new | became D-22 |

### Snapshot

    # Snapshot — #1844, before the fan-out pool was read (2026-12-29)

    ## Register

    | ID | Decision | Resolution as it stands | Status |
    | --- | --- | --- | --- |
    | D-1 | How review-lead finds the hole | The outsider session of #1843, started beside the plain review when the change matches the definition, in doubt too | to ask |
    | D-2 | That session fails twice in review-lead | needs-work with `reason: seat-unavailable`; the rest of the report is given | to ask |
    | D-3 | Exits of an outsider blocker in review-lead | As #1843 D-16; with no record, a quoted ticket sentence that names who, what and the bound; a protection any caller can satisfy is no bound | parent answers, AC-9 |
    | D-4 | Who guarantees place and presence | `verdict-join.sh --format report` takes `--outsider` and `--record`; without them as today | delegated |
    | D-5 | Wording of the no-precedent exception | On the finding (it names what an outsider gains), never on the PR's level | delegated |
    | D-6 | Where the exception goes | One rule in reviewer-baseline and in the checklist; one sentence at each conflicting statement in the two agents, review-lead and plain-review.md | delegated |
    | D-7 | A maturity claim in review-context.md | Takes no outsider blocker off | #1843 D-16 |
    | D-8 | The "file it" line | `- old leak: <file:line> — <what an outsider gets> — file it`, the #1843 D-6 line; no word count | delegated |
    | D-9 | Who searches for similar cases, where | The lane's pass 2 and the lead, after judging; same repo, and siblings by the present read rules | delegated |
    | D-10 | How review-lead says critical | One Summary line, no risk line, status or label | delegated |
    | D-11 | Intake's nearest-example rule | Not here; goes to #1845 | scope |
    | D-12 | Replay kit, review-lead arm | Counts a run without the outsider session as incomplete; sandbox covers its folder | code |
    | D-13 | Replay before the merge | Human setup, due before the merge | operator |
    | D-14 | Tests | Join, posting script, kit: selftest cases. Rule text: none | CLAUDE.md |

    ## Facts held

    - review-lead found K1 0 of 3, K2 3 of 3, K3 1 of 3 on 2026-12-29; the lane 0, 3, 3.
    - No statement of the existing-pattern rule sits in a LOCKSTEP or SHARED block.
    - `verdict-join.sh` exits 2 today on `--outsider`.
    - `post-pending-review.sh` strips only the [blind] family of tags.
    - The kit's review-lead arm runs the plugins of the --lane-at commit; its steps are blind, join and format.
    - This repo has no qa-context.md, and the replayed case names no sibling store.

</details>
