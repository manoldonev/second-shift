# Decision record — #1843 The lane review rates a change that an outsider can exploit as critical, and blocks it when it is unsafe

Receipt: v8

## Summary

The lane review gets a risk level `critical` above `high`. A script flags a PR that can change what an outsider can do. On a flagged PR, a third blind session answers the outsider questions. The join puts each hole that it found first in the verdict, keeps it there, and raises the PR to `critical`. When that session fails twice, the run stops.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: an "outsider blocker" is a `[blocker]` finding that carries `[outsider]` or `[outsider <id>]`. The "outsider session" is the third blind session.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who asks the outsider questions | A third blind session. It runs only on a flagged PR, in each review round, beside pass 1 and the plain review. It gets the same tree, ticket and diff as they do. Its prompt holds only the outsider questions. | user-answered | intent |
| D-2 | What flags a PR | A wide list of signs in the diff: routes and pages, guards and permissions, tokens and sessions, tenant scope, webhooks, emails and invites, payments, limits and uploads, and input that reaches a query, a template, a path, a URL or HTML. Added, removed and moved lines count, and so do renamed files. Docs, tests and lock files do not count. A form that the list does not know is not flagged. That is an accepted limit. From: F-1, F-3 | user-answered | intent |
| D-3 | `critical` on a PR that the script did not flag | Allowed. The review session may find a hole itself. It then writes the finding with `[outsider]` and no id. | user-answered | intent |
| D-4 | The outsider session fails or returns nothing | It runs once more. When it fails again, the run stops with its own slug, `outsider-unbound`, and exit code 5. No verdict, status or label is written for that head. No round is spent, and no build starts. A draft with no `## Findings` line is a failure. | user-answered | intent |
| D-5 | A useless protection that the ticket asked for | It is a `[blocker]`, and the finding quotes the ticket's text. The run then ends by today's stops, `no-progress` or `rounds-spent`. There is no new stop for it. | user-answered | intent |
| D-6 | An old leak on a code path that the PR touches | The PR is not held when it does not make the leak worse and does not depend on it. The verdict gets one line in `## Notes`: `- old leak: <file:line> — <what an outsider gets>`. The line does not count toward the word limit. D-31 says who sees it. Departs from AC-4: it makes each such path on a critical change a `[blocker]`. Here an old leak that the PR neither worsens nor uses is a Notes line. | user-answered | intent |
| D-7 | Where an outsider blocker stands in the verdict | Always first, before every other blocker. The join makes sure, also when the review session lists it lower. Each one keeps its own entry, and the join never merges it into another finding. Its marker is `[outsider <id>]`, so its id never collides with a pass-1 id. The join adds it also on a line that did not change. From: F-8, F-9, F-28 | user-answered | intent |
| D-8 | Whether a security finding may be a note | No new rule. A note already makes the verdict `needs-work`. | user-delegated | intent |
| D-9 | What the review does when the outsider's test is missing | No new rule. Today's rule on criterion tests stands. The outsider's test is part of #1845. | user-delegated | intent |
| D-10 | "Accept the gap" and accepted rebuttals | Neither ends an outsider blocker. Its Fix line never offers "accept the gap". A later review keeps the blocker open until the code is fixed or an exit of D-16 holds. The round-3 rule for later-round notes never covers it. These rules stand in a block that only the lane uses, because `verdict-style` is shared with `review-lead`. | user-delegated | intent |
| D-12 | Where the PR's risk level comes from | The joined verdict, no longer the review session's draft. When an outsider blocker is open, the join writes the level `critical` with the first blocker's defect as the reason. It does so also when the draft has no risk line. From: F-26 | user-delegated | intent |
| D-13 | The script that flags a PR | `plugins/dev-pipeline/tools/outsider-signals.sh`. `run.sh` and the manual review call it, and later the replay kit (#1846). It reads the diff with fixed git options, so a machine's git config never changes the result. Inputs: the worktree (required), the base ref (required), the head sha (required). Outputs: exit 0 on a flagged PR, with one line `<sign> <path>` for each sign. Exit 1 and no output on any other PR. Errors: exit 2 on wrong arguments or an unreadable diff. Each caller treats exit 2 as flagged. From: F-6 | user-delegated | intent |
| D-14 | The replay kit and the session audit | They are not part of this ticket. #1846 is the ticket for both, and it is built after this one. This change edits no file under `plugins/review-toolkit/evals/` and not `sweep.mjs`. Until #1846 is built, a replay does not start the outsider session. From: F-24. Departs from the ticket's Scope: it had the lane arm of the replay kit in this part. Here that work is in #1846. | user-answered | intent |
| D-15 | Which rules apply to a PR that is not flagged | The review session of every lane PR has the definition and the blocking rules. Only the outsider session, on a flagged PR, answers the questions for each entry point. A PR with no hole and no flag starts no new session. Two sentences of `review-record-grounds` get an exception: a recorded exposure can end a finding, and a quote for D-27 may come from the code before the PR. | user-delegated | intent |
| D-16 | What takes an outsider blocker off the list | Two things only. The first is a `- decided:` line that names `outsider <id>` and ends with a `D-n`. That row names who may call, what they get and the bound, and it is the operator's own (D-33). The second is a `- dropped:` line that names `outsider <id>` and gives a `path:line` and a code quote in backticks. The join ignores every other line, a later-round note included, and a marker on a `[note]`. It then adds the blocker back. From: F-10, F-25. Departs from the ticket's Definitions: a recorded exposure is any row of the decision record that names the three things. Here the row must also be the operator's own. | user-answered | intent |
| D-17 | A PR that only adds a correct protection | It is not `critical`. AC-3 rates a PR `critical` only when the review names what an outsider gains. The Definitions get one sentence that says so. From: F-16 | user-delegated | intent |
| D-18 | A record row that accepts a cost risk | It ends an outsider's cost finding only when it is a full recorded exposure of D-16. For any other cost finding, today's cost-row rule stands. From: F-17 | user-delegated | intent |
| D-19 | Where the answers per entry point go | They stay in the outsider session's draft, under `## Answers`. The review session reads them there. Only findings reach the posted verdict. From: F-30 | user-delegated | intent |
| D-20 | How the retry and the stop of D-4 work on each path | In `run.sh`, a retry repeats only the outsider session. A good draft for the same head is used again when the review round itself runs twice. The manual review runs its block once more, then tells the operator why, posts nothing and ends the turn. The cost of each try counts. Before the retry, the run checks the cost ceiling. From: F-22 | user-delegated | intent |
| D-21 | What the join script takes for the outsider findings | `verdict-join.sh` gets four flags. Inputs: `--outsider <draft>` (optional), the outsider session's draft. `--record <file>` (optional), the decision record at the head. `--record-first <file>` (optional), the record at its first commit. `--withhold <file>` (optional), where the lines of D-32 go in place of the verdict. Outputs: the joined verdict with D-7, D-12, D-16, D-30, D-32 and D-33 applied. Without `--outsider`, an `[outsider]` finding of the lane draft still goes first and still raises the level. Without both record files, no `- decided:` line ends an outsider blocker. Errors: exit 2 and no verdict when a named file cannot be read or written, or when the draft has no `## Findings` line. `--format report` accepts none of the four and joins as today. The hidden machine line counts the outsider prompt only on a flagged PR. | user-delegated | intent |
| D-22 | Tests for rule text | None for AC-2, because it is text of a prompt and CI runs no model. Each behavior of the scripts and of the scheduler gets a selftest case. | user-delegated | intent |
| D-23 | How pass 1 fails today, beside D-4 | A failed pass 1 repeats the whole round once, with all its sessions. A second miss ends `review-unbound`. This rule stays as it is. D-4 has its own slug, so the operator sees which session failed. run: `grep -c 'terminal review-unbound "\$miss. This happened twice' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-24 | What a launch does after `outsider-unbound` | The same as after `review-unbound`. A normal launch, with `--resume` or without it, starts with a new build. So the stop's message names `run.sh --review-only <pr>`, which reviews the same head with no build, and the manual review. run: `grep -c 'NEED_BUILD=1; NEED_CHECKS=1; INPUT=""' plugins/dev-pipeline/skills/run/run.sh` → 1, set at each start | codebase-derived | fact |
| D-25 | What this change must not break in the replay kit and the audit | The kit takes each function of `run.sh`, and only the globals that start as `""` or a number. So each new global that `review_prompt`, `joined_post` or another function of `RUN_NEEDS` reads has such a start value, and an unset outsider prompt starts no session. The kit's present selftests stay green with no edit. Until #1846, the audit does not know the name of an outsider session. run: `grep -c '^INIT_RE = re.compile' plugins/review-toolkit/evals/review-replay-eval/replay.py` → 1 | codebase-derived | fact |
| D-26 | Which docs become false | `docs/team-rollout.md` and `docs/inventory.md` (three risk labels, two blind reviews), `docs/config-schema.md` (the sessions of a review round), `README.md` (the table of stops), and the skill file of `/dev-pipeline:run` (the sessions of a round, exit code 5, the slug list). run: `grep -c "risk:high" docs/inventory.md docs/team-rollout.md` → 1 and 2 | codebase-derived | fact |
| D-27 | An old leak that the outsider session raised as a blocker | The outsider prompt puts an old leak that the PR neither worsens nor uses under `## Old leaks`, not under `## Findings`. When it is a finding all the same, the review session writes both lines. The `- dropped:` line quotes the code that was there before the PR, which proves that the PR did not open the path. The `- old leak:` line of D-6 names it. The `- old leak:` line alone takes nothing off the list. | user-answered | intent |
| D-28 | Which forms the signs of D-2 have | The list that was measured at intake is the start. By path: a changed or renamed file with controller, route, resolver, guard, middleware, dto or auth in its path, or in a folder of pages or api handlers. By line: route and guard decorators and calls, role and public marks, token, secret, permission, tenant or organization id, signature, webhook, upload, limit and page size, JWT and HMAC calls, API keys, mail and invite sends, payment and HTTP client calls, raw queries, raw HTML, and a pattern built from input. The same words count in every language and in config files. The block "Signs measured at intake" below gives the exact patterns. They match a part of a word too. Each form counts on an added and on a removed line, also where a pattern of the block reads added lines only. The build may add forms. It removes none. Changed in build: AC-3 and D-2 count removed lines, and the added-only patterns missed a removed login check. | user-delegated | intent |
| D-29 | A `[note]` in the outsider session's draft | The prompt asks for blockers only. The join adds no note from that draft. The review session reads it and may file its own finding. | user-delegated | intent |
| D-30 | A protection that any caller can satisfy, when a recorded exposure exists | It stays a `[blocker]`. A record row never ends it, as AC-4 says. The outsider session and the review session write `useless protection:` at the start of the defect. The join ignores a `- decided:` line for such a finding. Only a `- dropped:` line with a code quote ends it. | user-delegated | intent |
| D-31 | Who may read the lines about old leaks | On a private repo, the PR comment holds them. On a public repo, only the operator sees them, and the PR gets no word of them. The visibility is read with `gh repo view <repo> --json visibility --jq .visibility`. A visibility that cannot be read counts as public. | user-answered | intent |
| D-32 | How the operator sees the lines on a public repo | The join takes each `- old leak:` line out of the verdict. It also takes out each `- dropped:` or `- decided:` line of the same leak. For that, the `- old leak:` line names, before its first ` — `, the id of each finding that raised the leak: `outsider <id>`, `pass-1 <id>` or `blind <id>`. The join then takes out each line that names one of these ids. It also leaves these findings out of the hidden machine line and of the `lane vs blind:` counts, because the machine line holds their path and line. `run.sh` prints the lines of all rounds in its local log, each one once, just before the `terminal:` line, and sends them to no comment, status or PR body. The skill of `/dev-pipeline:run` tells its session to report them to the operator in the chat. The manual review tells the operator in its chat. Only the answer `PRIVATE` counts as private, so `INTERNAL` is treated as public. | user-delegated | intent |
| D-33 | When a record row is the operator's own, for D-16 | Its Kind is `intent`, and one of two holds. It is `user-answered` or `ticket-sourced` and stands unchanged since the record's first commit. Or it is `user-answered`, was added or changed later, and its row or its bullet holds the operator's words (`Operator: "…"`). A link alone is not enough here, because a build can link any comment. A row that the build decided does not count, and neither does a `user-delegated` row of intake. | user-delegated | intent |
| D-34 | Fixed names that the next parts use | The prompt is `plugins/dev-pipeline/skills/run/outsider-review.md`. The session's kind is `outsider`, so its folder is `outsider-<attempt>` beside `pass1-<attempt>`, and its session name is `<issue>-outsider-<attempt>`. The second try adds `-try2` to both, so no file of the first try is lost. In the manual review, its out folder is the plain review's folder name with `-outsider` at the end. | user-delegated | intent |
| D-35 | What the next build does with an `- old leak:` line | It is not a finding, and the build does not fix it. The build prompt and the build skill say so beside the `- later-round note:` line, the only line that they exempt today. run: `grep -c "is not a finding: it is for the human who merges" plugins/dev-pipeline/skills/run/run.sh` → 1 | user-delegated | intent |
| D-36 | A `- dropped:` line that says `too small` | The join ignores it for an outsider blocker, and adds the blocker back. Such a line does not prove the finding wrong, so it is no exit of D-16. The proof stands after the finding's text: a second `path:line`, then the code in backticks. A command and its output are no code quote. | user-delegated | intent |
| D-37 | Several markers on one finding | One entry holds one `[outsider <id>]` marker. The join adds a second outsider id back as its own entry. `[pass-1 <id>]` markers may stand beside it, in any order, and each one counts. | user-delegated | intent |
| D-38 | Which PRs the old-leak rule covers, and what a later review does | It covers each lane PR, critical or not. A PR that only touches an old leak gives an outsider nothing new, so it is often not critical. On a private repo, a later review writes the line again until the leak is gone, because the earlier comment is collapsed. | user-delegated | intent |
| D-39 | The marker of an outsider blocker from an earlier round | A later review writes a carried blocker with `[outsider]` and no id. It gets an id only when this round's outsider session raised the same hole again. An old id would hide this round's finding with the same number. | user-delegated | intent |
| D-40 | Where the rule of D-33 is computed | `record-changes.sh` gets the option `--operator-rows <record-at-first> <record-at-head>`. It prints the id of each row that is the operator's own, one per line, and checks nothing. `verdict-join.sh` reads that list. On a row that was changed later, the operator's words must be new. Added in build: the option `--operator-rows` keeps one reader of record rows, so the join holds no second copy of the rule. | user-delegated | intent |

Options weighed:

- D-1: (a) a separate extra review on a flagged PR — about $0.70 for each flagged round; (b) the questions inside the first review — free, but the replay lost two other bugs; (c) No new mechanism: the main review asks them — free, not tested. The operator (user-answered) chose (a) because it finds the hole and loses nothing.
- D-2: (a) a wide list — it flags about 4 in 10 PRs that change code; (b) only clear signs — it flags about 2 in 10 and misses more; (c) everything except docs and tests — it flags about 9 in 10. The operator (user-answered) chose (a) because a PR must be flagged easily.
- D-3: (a) yes — the review can still call a PR `critical` when the script misses it; (b) no — a missed PR can never be `critical`. The operator (user-answered) chose (a) because no list is complete.
- D-4: (a) the main review answers the questions itself, and the verdict says so — no new stop; (b) No new mechanism: go on without the answers, with one line in the verdict; (c) try again, then stop the run — a new stop, and no verdict without the check. The operator (user-answered) chose (c) because a flagged PR must not pass unchecked. The question said that this failure was not seen yet. Operator: "Try again, then stop the run"
- D-5: (a) No new mechanism: block, and the run ends as today — it can spend its rounds; (b) stop at once and ask — a new stop. The operator (user-answered) chose (a) because the present stops are enough.
- D-6: (a) no, tell me in the verdict — the PR is not held for old code; (b) yes, block — each PR that touches the page waits for the old leak. The operator (user-answered) chose (a) because the PR did not cause the leak.
- D-7: (a) always first, and the merge step makes sure; (b) No new mechanism: first only when the main review puts it there — a forgotten hole stands below a missing test. The operator (user-answered) chose (a) because a hole must not be buried.
- D-8: (a) No new mechanism: today's rule — a note holds the PR too; (b) a security finding is always a blocker — one more rule, with no case that needs it. The agent (user-delegated) chose (a) because no case was seen.
- D-9: (a) No new mechanism: today's rule; (b) a missing outsider's test is a blocker — a new refusal with no case. The agent (user-delegated) chose (a) because the build half of this rule is in #1845.
- D-10: (a) neither one ends an outsider blocker — the build must fix it or the operator must record it; (b) both do, as for other blockers — the build can write the hole off alone. The agent (user-delegated) chose (a) because the ticket makes the recorded exposure the one way out.
- D-12: (a) the joined verdict — a hole that the review session forgot still raises the level; (b) the review session's draft — a forgotten hole leaves the PR at `normal`. The agent (user-delegated) chose (a) because AC-3 rates the PR by what the review found.
- D-13: (a) an unreadable diff counts as flagged — one more session on a rare fault; (b) it counts as not flagged — the check is skipped in silence. The agent (user-delegated) chose (a) because a failed read is never a pass.
- D-14: (a) Cut the replay kit out — the replay kit and the audit's session names become their own small ticket, built after this one and before the replay; (b) Build it whole — the part touches about 17 files and has 28 decisions, and it can run out of its three review rounds. The operator (user-answered) chose (a) because it was the recommended option. He gave no other reason. Operator: "all as recommended"
- D-15: (a) the rules on every lane PR, the questions only on a flagged one; (b) both only on a flagged PR — D-3 would have no rule to apply. The agent (user-delegated) chose (a) because D-3 needs the definition everywhere.
- D-16: (a) only on record or proof — the join checks the line; (b) No new mechanism: trust the main review with a written rule — one line such as "the ticket asked for it" removes the hole; (c) never — a wrong finding could not be removed. The operator (user-answered) chose (a) because one line was enough to approve a PR with the hole.
- D-17: (a) not `critical` — the level stays rare; (b) `critical` for each change of a token or a permission — a good protection gets the highest level. The agent (user-delegated) chose (a) because AC-3 says so.
- D-18: (a) only a full recorded exposure ends an outsider's cost finding; (b) any row that accepts the cost — a row with no bound would end it. The agent (user-delegated) chose (a) because AC-4 asks for a recorded exposure.
- D-19: (a) in the session's draft — the verdict stays short; (b) in the posted verdict — several routes break the 150-word limit, and the verdict is rejected. The agent (user-delegated) chose (a) because the limit is checked before each post.
- D-20: (a) repeat only the outsider session — the other drafts are kept; (b) repeat the whole round, as for pass 1 — good drafts are paid for twice. The agent (user-delegated) chose (a) because the operator asked for a second try of that review.
- D-21: (a) flags of the join script for the outsider draft, the two records and the withheld lines; (b) the outsider draft goes into the pass-1 draft with new ids — the two exits of D-16 cannot be told apart from pass 1's. The agent (user-delegated) chose (a) because D-7 and D-16 are rules for outsider findings only.
- D-22: (a) no test for rule text; (b) a check that the text is there — the repo forbids a test of prose. The agent (user-delegated) chose (a) because the ticket says that rule text needs none.
- D-27: (a) Yes, as recorded — an old leak does not hold the PR, and the code quote takes it off the list; (b) No, block old leaks too — the PR waits for the old leak. The operator (user-answered) chose (a) because it was the recommended option. He gave no other reason. Operator: "all as recommended"
- D-28: (a) lines and file paths, each form on added and removed lines — it flags more than the measured 319 of 777 commits, and the new rate was not measured; (b) lines and file paths, as measured, with some forms on added lines only — a PR that only removes a login check is not flagged; (c) lines only — a new field in an old public handler is not flagged. The build chose (a) because AC-3 says that removed lines count.
- D-29: (a) no note joins — the review session still sees it; (b) each note joins — it holds the PR with a remark that the prompt did not ask for. The agent (user-delegated) chose (a) because the session is asked for holes only.
- D-30: (a) the join refuses a record row for such a finding — the finding carries fixed words; (b) rule text alone — one wrong line can still approve the PR. The agent (user-delegated) chose (a) because AC-4 blocks it also when the record asked for it.
- D-31: (a) Post on a private repo; on a public one show them only to me — on a public repo everyone could read about a hole that is still open; (b) Never post them, show them only to me; (c) Always post them, but never name another repo. The operator (user-answered) chose (a) because it was the recommended option. He gave no other reason. Operator: "all as recommended"
- D-32: (a) the local log, just before the `terminal:` line — no new channel, and the session that watches the run reads the last lines; (b) the detail of the terminal — it is posted as a comment on the ticket; (c) a file in the run's folder alone — nobody is told to open it. The agent (user-delegated) chose (a) because it is the smallest channel that stays on the machine.
- D-33: (a) compare the row with the record's first commit, and ask for his words on a later one; (b) read the provenance cell alone — a build can write that cell itself. The agent (user-delegated) chose (a) because a build must not write its own exemption.
- D-34: (a) the names in the pattern of pass 1; (b) leave the names to the build — the next part cannot cite them. The agent (user-delegated) chose (a) because the next part names the prompt.
- D-35: (a) one more exempt line in the two texts; (b) no change — the build may edit old code that the ticket does not ask for. The agent (user-delegated) chose (a) because an old leak does not hold the PR.
- D-36: (a) ignore the line — a hole leaves the list only on record or proof; (b) accept it — the review may call a hole small and approve the PR. The agent (user-delegated) chose (a) because D-16 allows record or proof only.
- D-37: (a) one outsider id for each entry — no hole is merged away; (b) several ids on one entry, as for pass 1 — two holes can stand in one entry. The agent (user-delegated) chose (a) because D-7 gives each hole its own entry.
- D-38: (a) each lane PR, with the line repeated — the last verdict holds each old leak; (b) critical PRs only — a PR that only touches the old page could still be held; (c) the line once — it stays in a collapsed comment. The agent (user-delegated) chose (a) because the operator said that such a PR does not wait.
- D-39: (a) `[outsider]` with no id; (b) keep the old id — a new hole with the same number is lost. The agent (user-delegated) chose (a) because pass 1 has the same rule today.
- D-40: (a) an option of `record-changes.sh` — one script reads the rows, and it has one more mode; (b) the join reads the two records itself — a second parser of the table can drift from the first; (c) No new mechanism: the present check at `plugins/dev-pipeline/tools/record-changes.sh:128` — it accepts a link, so a build could write its own exemption, and it names no rows. The build chose (a) because the parser and the comparison with the first commit are already there.

Signs measured at intake, on 777 commits. Only `.ts` and `.tsx` files that are not tests were read, with moved lines counted. In the first two, case matters.

    ^\+ *@(Controller|Get|Post|Put|Patch|Delete|All)\(|^[-+] *@(UseGuards|Public|SkipAuth|AllowAnonymous|Roles)\b|^[-+].*(APP_GUARD|useGlobalGuards)|^\+.*(\$queryRaw|\.query\(|\$where|aggregate\(|dangerouslySetInnerHTML|new RegExp\()
    ^\+\+\+ .*(controller|guard|middleware|route|resolver|\.dto|auth)
    ^[-+].*(jsonwebtoken|jwt\.(sign|verify)|jwtService|createHmac|timingSafeEqual|_SECRET|apiKey|api_key)|^\+.*(sendMail|sendEmail|sendInvit|nodemailer|sendgrid|stripe|httpService\.|axios\.|fetch\()
    ^[-+].*(token|secret|permission|tenant|orgId|organizationId|signature|webhook|upload|limit:|pageSize)

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-10 AC-11

AC-1: the scheduler writes the status and the label for `critical` from the joined verdict, and a later lower level leaves a `risk:critical` label in place
AC-2: exempt — the definition and the six ways are rule text in a prompt, and CI runs no model (D-22)
AC-3: the script flags a diff for each of the six ways, for a removed guard, a moved route, a renamed route file and a new field in a present controller, and not a harmless diff. A flagged PR starts the outsider session, and an unflagged one does not. An open outsider blocker raises the level to `critical`, also on an unflagged PR
AC-4: the join puts an outsider blocker first, and adds it back when the review session left it out. Only a `- decided:` line with an operator's row or a `- dropped:` line with a code quote takes it out. A useless protection stays although an operator's row is cited. A row that the build added does not count. An `- old leak:` line does not count toward the word limit. On a private repo it is posted. On a public repo, or when the visibility cannot be read, it is only in the local log
AC-10: a review round on an unflagged PR starts the same sessions as today, and its joined verdict is the same as today
AC-11: a failed outsider session runs once more, and the run then goes on. After a second failure the run ends `outsider-unbound` with exit code 5, and it posts no verdict and no status

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The posted verdict with an outsider blocker | decided (D-7) |
| S-2 | The risk line, the status and the label | decided (D-12) |
| S-3 | The verdict's line for an old leak | decided (D-6) |
| S-4 | The stop `outsider-unbound`: message and exit code | decided (D-4) |
| S-5 | The next launch after that stop | decided (D-24) |
| S-6 | The manual review when the session fails twice | decided (D-20) |
| S-7 | `outsider-signals.sh`, called by `run.sh` and the manual review | contract (D-13) |
| S-8 | `verdict-join.sh` with its four new flags | contract (D-21) |
| S-9 | The replay kit's lane arm | out-of-scope — #1846 does it |
| S-10 | The session names in the audit sweep | out-of-scope — #1846 does it |
| S-11 | The docs | decided (D-26) |
| S-13 | The old-leak lines for the operator on a public repo | decided (D-32) |
| S-12 | A `review-lead` report | out-of-scope — `review-lead` is the next part, and its join stays as today |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written slice with AC-1, AC-2, AC-3, AC-4 and AC-10 from the parent's requirements. The implementability probe ran on the finished record and found six guess-points. They are settled in D-27, D-28 (two of them), D-29, D-25 and D-26. The operator then answered three more questions (D-14, D-27, D-31). The probe ran again on the changed record and found eight guess-points. They are settled in D-21, D-32 (two of them), D-33 (two of them), D-36 and D-37 (two of them). A third probe found nine. They are settled in D-32, D-33, D-36, D-38 (two of them), D-39, D-10, D-34 and D-28.

Split: split into #1843, #1844, #1845 (sequential). This receipt is for #1843.

Explore: done. Read `run.sh`, the review skill, the join, the verdict check, the risk writer, the blind prompts, the replay kit and the replay of the Evidence section. Probed the join with made-up drafts. Counted the signs on 777 recent commits.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none. The replay of the Evidence section is a guardrail on #1844, not a criterion here.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: signal-probe opus 6 · finding-state-walk opus 6 · rule-collision-map opus 6 · caller-parity-and-dead-session opus 6 · premortem opus 6
Tally: rows added 10 · snapshot claims overturned 1 · questions added 1 (D-16)
Run: made for this slice of the #1841 split. The slices #1844 and #1845 run their own.
Ids: three snapshot ids differ from the ledger. Snapshot D-5 is ledger D-7, snapshot D-6 is ledger D-5, and snapshot D-7 is ledger D-6. Snapshot D-11 is part of ledger D-16.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | signal-probe | On 55 made-up diffs, a keyword list caught 6 of 33 critical ones and a typed list 22 | new | became D-2 |
| F-2 | signal-probe | At the default context, a new public route and a new guarded route give the same hunk | not material | not material — each added route is flagged |
| F-3 | signal-probe | A moved route or a renamed file can be critical and adds no line | new | became D-2 |
| F-4 | signal-probe | On this repo's commits, the keyword list fires on 259 of 300 | not material | not material — one short extra session, in this repo only |
| F-5 | signal-probe | The lane already writes one full diff per attempt (`plain-review.sh:122`) | already-had | already had — D-13 |
| F-6 | signal-probe | The diff of `plain-review.sh` changes with the machine's git config | new | became D-13 |
| F-7 | finding-state-walk | The join puts an added finding after the lane's own blockers | already-had | already had — D-7 |
| F-8 | finding-state-walk | A finding of the blind slot within 3 lines of another finding loses its entry | new | became D-7 |
| F-9 | finding-state-walk | In a later review, a blind finding on an unchanged line is left out | new | became D-7 |
| F-10 | finding-state-walk | One Notes line that names the id takes an outsider blocker out, with no check of the reason | new | became D-16 |
| F-11 | finding-state-walk | `critical` is lost today without a stop (`run.sh`, `post-risk-level.sh`) | already-had | already had — D-12 |
| F-12 | finding-state-walk | Two drafts that both start at B1 collide in the join, and one blocker vanishes | already-had | already had — D-7 |
| F-13 | rule-collision-map | A recorded exposure collides with the rule that no row removes a finding | already-had | already had — D-16 |
| F-14 | rule-collision-map | The definition names no provenance, so a build can write its own exemption | already-had | already had — D-16 |
| F-15 | rule-collision-map | "Accept the gap" is a second way out today | already-had | already had — D-10 |
| F-16 | rule-collision-map | The definition and AC-3 disagree on a PR that adds a correct protection | new | became D-17 |
| F-17 | rule-collision-map | An outsider's cost has two severities, in AC-4 and in the cost-row rule | new | became D-18 |
| F-18 | rule-collision-map | The join does not keep "before every other blocker", and no check sees it | already-had | already had — D-7 |
| F-19 | caller-parity-and-dead-session | Three separately written orders start the same sessions | already-had | already had — D-14 |
| F-20 | caller-parity-and-dead-session | A failed pass 1 repeats the round, and a failed plain review does not | already-had | already had — D-4 |
| F-21 | caller-parity-and-dead-session | The cost ceiling is not read between the sessions of one attempt | not material | not material — about $0.70 beside a ceiling of $100 |
| F-22 | caller-parity-and-dead-session | The manual path calls a draft with no findings section `ok` | new | became D-20 |
| F-23 | caller-parity-and-dead-session | The kit gets new functions by itself, but not a new call | already-had | already had — D-14 |
| F-24 | caller-parity-and-dead-session | The kinds of sessions are written by name in several places, some silent | new | became D-14 |
| F-25 | premortem | The hole is found, then removed as "decided by the ticket" | new | became D-16 |
| F-26 | premortem | The hole gates, but the PR is labeled `normal` | overturned (snapshot D-12: "The one `- risk:` line of the review session's draft") | became D-12 |
| F-27 | premortem | A recorded exposure does not work, and the run spends its rounds | already-had | already had — D-16 |
| F-28 | premortem | A hole first found in round 2 is left out on an unchanged line | new | became D-7 |
| F-29 | premortem | The replay does not run the new session and looks like a proof | already-had | already had — D-14 |
| F-30 | premortem | The answers per entry point break the word limit of the verdict | new | became D-19 |

### Snapshot

    # Snapshot — #1843, before the fan-out pool was read (2026-12-29)

    ## Register

    | ID | Decision | Resolution as it stands | Status |
    | --- | --- | --- | --- |
    | D-1 | Where the outsider questions are asked | Own blind session beside pass 1 and the plain review, on candidates only, with a narrow prompt | to ask |
    | D-2 | What flags a candidate, and a form the script does not know | A wide signal list; an unknown form is not flagged | to ask |
    | D-3 | `critical` on a PR the script did not flag | Allowed | to ask |
    | D-4 | The outsider session fails | The review session answers the questions itself; one Notes line says so; no new stop | to ask |
    | D-5 | How its findings are joined and ordered | Merged into the pass-1 draft with new ids, so today's add-back covers them; an added-back one goes on top | to ask |
    | D-6 | A protection the ticket asked for is blocked | Block; the present stops end the run | to ask |
    | D-7 | An old leak on a route that the PR alters but does not widen or rely on | Not held; one Notes line | to ask |
    | D-8 | A security finding on a critical change as a note | Allowed as today, except where AC-4 makes it a blocker | to ask |
    | D-9 | A missing outsider's test | Nothing in this part; today's test rule stands | CLAUDE.md Intake rule, no observed case |
    | D-10 | Ways out of an outsider blocker | Only a recorded exposure: not "accept the gap", not an accepted rebuttal, not "decided by the ticket" | AC-4 and Scope |
    | D-11 | Which row is a recorded exposure on a lane PR | A user-answered or ticket-sourced row that names who, what and the bound; ticket text alone counts only on a PR with no record | Definitions, parent answer |
    | D-12 | Where the level comes from | The one `- risk:` line of the review session's draft | code |
    | D-13 | Home of the script | plugins/dev-pipeline/tools, called by run.sh, the manual review and lane-review.sh | code precedent |
    | D-14 | Replay kit | lane-review.sh, RUN_NEEDS and session_cwds of replay.py take the third session | code |

    ## Facts held

    - lane-review.sh repeats the round by hand; run.sh functions reach it through replay.py run-functions.
    - replay.py session_cwds names only the pass1 and plain blind trees, so a third tree is outside the sandbox rules.
    - reap() stops only PLAIN_PID and PASS1_PID.
    - The plain review found both token defects in 3 of 3 lane runs, pass 1 too.
    - The candidate prompt also blocked in 3 of 3 runs on data that the public lookup returned before the PR.
    - The Fix rule and the later-round rule let "accept the gap, or add <unit>" end a blocker without a fix.
    - Signal rates over 777 commits of eight backend and full-stack repos: any non-test TypeScript 522; narrow list 138; wide list 319.
    - One outsider run cost $0.67 to $0.79 and 65 to 77 s; a lane review $1.92 to $2.41 and 138 to 179 s.

</details>
