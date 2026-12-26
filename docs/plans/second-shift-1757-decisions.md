# Decision record — #1757 A design frame is always a file in the repo, and a stale frame is normal

Receipt: v8

## Summary

The build removes the saved screens of a Claude Design from intake, the lint, the scheduler, the review and the docs. A `claude-design` frame is then always a file committed in the repo. One written procedure in `design-faithful-spec` exports a design into the repo. The build also states one rule everywhere: an element that only the frame has, or only the app has, is no fault. #1755 and #1756 merge first, so find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What a frame is under `claude-design` | Always a file committed in the repo. The saved screens go. | user-answered | intent |
| D-2 | What replaces the saving | One short procedure that exports a design into the repo. | user-answered | intent |
| D-3 | Old or future elements in a frame | They are normal. The pipeline does not stop, ask or report because of them. | user-answered | intent |
| D-4 | What goes in `run.sh` | `DESIGN_SAVED`, `design_files`, `design_cells`, `design_unsaved`, `design_hand_over` with its call, and each saved half of a message or prompt. `design_uncommitted` reads `frames_rows` itself. `design_catch_up` and `hash_file` stay. The review prompt always carries the rule on a changed frame file when the run has design frames. | user-delegated | intent |
| D-5 | The stop for a cell that names no committed file | The slug stays `env-design-unsaved`, with exit 2. It comes at the same two moments as today. The message names each row, its cell and the fix, and no longer speaks of a saved file. | user-delegated | intent |
| D-6 | What goes in the lint | The two checks of source and saved-file lines, their helpers, their header text, and the row `Design section lines` in both copies of the version table. Neither provider refuses such a line any more. No new receipt version. | user-delegated | intent |
| D-7 | Whether v8 keeps a rule without that row | Yes. run: `ledger-lint.sh --receipt-version on a trial copy without the row` → 8, from `Delegation limits`. Its whole selftest there gave 349 passed and 29 failed, all in `ll-cd4` and `ll-cd5` | codebase-derived | fact |
| D-8 | A Claude Design link with no committed file, on a `claude-design` repo | Intake asks one question with three answers: export now, name files in the repo, or not the design of this ticket. The link checks and the section "A Claude Design that cannot be read" go. `Design: none — <reason>` stays. On another repo, a link beside a ticket stays context, as today. With no `design.provider`, a link that is the only input still gives the requirements through `design-faithful-spec`, as today: the skill exports the design into the repo first, and the record gets no frames row. Changed in build: the row did not name the link as the only input, and without the spec skill the interview starts with nothing from the design. | user-delegated | intent |
| D-9 | How the export saves files | Text in the skill, no script file. It finds `list_files` and `read_file` by name, saves whole files with their paths, and removes each `<script>` element with one command. It writes no hash, commits nothing, and ends with the list of files to commit. | user-delegated | intent |
| D-10 | How the export draws a picture | It never opens a saved screen itself. It writes a small page outside the repo with `<iframe sandbox="allow-same-origin">` at the board's size. Headless Chrome draws that page with its own `--user-data-dir` and with `--host-resolver-rules="MAP * ~NOTFOUND, EXCLUDE fonts.googleapis.com, EXCLUDE fonts.gstatic.com"`. The session looks at each picture. | user-delegated | intent |
| D-11 | Whether that way of drawing holds | Yes, for the test file. run: `headless Chrome 159 on a page with scripts, handlers, a redirect, nested frames and remote files` → no script ran, no redirect, local CSS and images drawn, other hosts `ERR_NAME_NOT_RESOLVED`. A 390 by 844 px screen came out complete | codebase-derived | fact |
| D-12 | A screen that needs the design runtime | Its HTML holds `{{ }}` and has lost its text, so only its picture can be a frame. The operator downloads the PNG from Claude Design. Without a picture, the procedure names the screen as not exported. | user-delegated | intent |
| D-13 | Where the rule of D-3 lives for the run | One SHARED block, `frame-scope`, in `dev-pipeline/skills/review/SKILL.md`. `run.sh` prints it in the build prompt and the review prompt when the record has `RS-n` rows, for both providers. The block joins the list in `shared_texts_readable`. | user-delegated | intent |
| D-14 | What the block says | The five points of the ticket's section, in short sentences: what is built, ticket before frame, today's behavior and content before the frame's, looks from the frame, one line in the PR body for what is left out. It ends with: a part that the ticket asks for and that is missing or looks wrong is a finding. | user-delegated | intent |
| D-15 | How the review drops such a finding | "Three sources decide a behavior" stays, with the frame limited to parts that the ticket asks for. A finding about an element that only the frame or only the app has is no finding. When pass 1 or the blind review raised it, it gets a `- decided:` line that cites this rule. An element that the left-out line of the PR body names is no finding, unless the ticket's text or a `must-show` value names it. Step 8 reads that line, and does not have to prove from the code that the element is old. | user-delegated | intent |
| D-16 | The text in the design skills | The inventory of `design-faithful-spec`, `figma-faithful-spec` and both templates has a row for each element of a part that the ticket builds. All others share one line. The "no silent drops" rules go. The self-check of `design-faithful` asks for the inventory's rows and the ticket's copy. In `figma-iterate`, elements that only one side has share one row. | user-delegated | intent |
| D-17 | The text in the reviewers | Both copy checks get one sentence: text that the ticket gives, or that the app has today, is no drift. The plan reviewers, `translation-plan-review`, `frame-compare` and `review-lead` stay as they are. They judge the spec's rows or the ticket's parts, and those no longer hold extra elements. | user-delegated | intent |
| D-18 | The text at intake | A `must-show` value belongs to something that the ticket builds. An element that only the frame has gets no question, no row and no Open Question. When a design is the only input, its picked screens are the request, and the operator strikes what is old when they approve the ticket text. | user-delegated | intent |
| D-19 | Older receipts and records | A leftover source or saved-file line is ignored. A cell with a saved path stops with the message of D-5, unless the repo has a file at that path. `docs/migrations/README.md` gets one entry with the two cases of the ticket's Limits and says that an old `<issue>-design/` directory can be deleted. | user-delegated | intent |
| D-20 | PR title and trailer | `feat(dev-pipeline,intake-toolkit,design-toolkit)!: a design frame is always a file in the repo, and a stale frame is no fault`. The `Changelog:` trailer has a `Migration:` line that says the same as D-19. | user-delegated | intent |
| D-21 | The tests of the scheduler | The cases of `run-design-selftest.sh` that only prove the saved copy go. A receipt with leftover lines and a cell with a saved path stops before the claim, and the message names the row and the fix. `ds-handoff` stays, with a committed frame. The cases of the rows and servers suites that use `cd_frames` or `save_screens` get committed frames, and both helpers go. | user-delegated | intent |
| D-22 | The test of the prompts | Under both providers, the build and the review prompt of a ticket with `RS-n` rows hold the `frame-scope` block. A ticket with no rows does not get it. Extend present cases. | user-delegated | intent |
| D-23 | The tests of leftover lines | `ledger-lint-selftest.sh`: a v8 receipt with leftover and malformed lines passes under both providers. `ll-cd4` and `ll-cd5` go. `run-record-selftest.sh`: the case for the lint at a pushed head keeps a record with leftover lines and committed frames, and the run goes on. | user-delegated | intent |
| D-24 | A second export into a folder that holds an earlier version | The whole folder is exported again: each of its screens that the artifact still has counts as picked, and the question about the folder says so. Each picture, drawn or downloaded, is `<Name>.dc.png`. The earlier one of each picked screen is deleted first, and the report lists deleted files and screens that the artifact no longer has. Added in build: without this rule, a new HTML file can sit beside a picture of the earlier version. | user-delegated | intent |

Options weighed:

- D-1: (a) delete the saved screens — a frame is always in git, and a resume works on any machine; (b) keep both kinds — two ways to read, check and explain a frame. The operator (user-answered) chose (a) because the recommendation was accepted. Operator: "1 and 2 yes, file a ticket"
- D-2: (a) one short export step — a design still gets into the repo without work by hand; (b) no step — the operator copies the files. The operator (user-answered) chose (a) because the recommendation was accepted. Operator: "1 and 2 yes, file a ticket"
- D-3: (a) extra elements are normal — a run goes on with an old board; (b) each one is a row or a question — runs stop on boards that are never current. The operator (user-answered) chose (a) because a frame is rarely current. Operator: "design screens by default contain either stale or future elements -- they are rarely 100% "current" so the pipeline should not freak out"
- D-4: (a) remove the functions — one kind is left, so nothing has to tell two apart; (b) keep `design_cells` with one kind — an argument that never changes. The agent (user-delegated) chose (a) because it leaves less code.
- D-5: (a) keep the slug — nothing that reads it changes; (b) rename it to fit the new text — each reader of the slug breaks for a word. The agent (user-delegated) chose (a) because it costs a consumer nothing.
- D-6: (a) ignore a leftover line — an older receipt still lints clean; (b) refuse it — older receipts break, and it is a new check. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-8: (a) one question — the operator knows whether the link is the design; (b) check the link for a canvas first — the check needs the artifact tools and fails on a colleague's design. The agent (user-delegated) chose (a) because it needs no tool. For a link that is the only input on a repo with no `design.provider`: (c) run `design-faithful-spec` through its export — the requirements come from the design, and files land in the repo; (d) take the rough-input route — the operator tells the interview what the design shows. The agent (user-delegated) chose (c) because intake reads such a link today, and the export is the one way left to read it.
- D-9: (a) text in the skill — each step is one tool call or one command; (b) a script — a new file with tests for a step that runs once for each design. The agent (user-delegated) chose (a) because the trial needed no script.
- D-10: (a) a sandboxed frame and a host rule — one form stops every kind of script; (b) strip handlers, frames and links from the HTML — a list of patterns that is never complete; (c) open the stripped file directly — handlers and redirects still run. The agent (user-delegated) chose (a) because it needs no list.
- D-12: (a) the operator's PNG — it shows the real screen; (b) keep the script for its text — the session then reads code as a design. The agent (user-delegated) chose (a) because the ticket drops the scripts.
- D-13: (a) one shared block — the prompts and the manual review cannot drift apart; (b) the same sentences in three places — they drift. The agent (user-delegated) chose (a) because the present SHARED blocks do exactly this.
- D-14: (a) the ticket's points with the closing sentence — a missing part still counts; (b) only "ignore extra elements" — a build could call a missing part old. The agent (user-delegated) chose (a) because the ticket says that the rule must not hide a missing part.
- D-15: (a) limit the frame's say to parts the ticket asks for — a frame stays the source for looks; (b) take the frame out of the sentence — a wrong look could be dropped as undecided. The agent (user-delegated) chose (a) because it is the ticket's split between what and how.
- D-16: (a) rows for the ticket's parts and one line for the rest — the inventory still guards what is built; (b) a row with the reason `not in the ticket` for each — a row each, which the ticket rules out. The agent (user-delegated) chose (a) because it is shorter.
- D-17: (a) one sentence in the two copy checks — they are the only reviewer rule that can hit the ticket's own text; (b) the rule in all reviewers — text that changes no result. The agent (user-delegated) chose (a) because the others never see the frame, or limit themselves already.
- D-18: (a) the picked screens are the request — the operator approves the text before it is filed; (b) ask about each element that looks old — many questions, which the operator ruled out. The agent (user-delegated) chose (a) because one approval already exists there.
- D-19: (a) one entry in the migration notes — the message and the note are enough for a rare case; (b) read old saved files for one more release — the removed code stays. The agent (user-delegated) chose (a) because removal means removal.
- D-20: (a) a breaking title for the three plugins — a record that ran before can stop, and saving at intake ends; (b) a plain `feat` — the break is hidden. The agent (user-delegated) chose (a) because `CLAUDE.md` names each plugin that breaks.
- D-21: (a) delete the cases with the code they prove — nothing is left to test; (b) turn each one into a check that the saved copy is gone — it guards an absence. The agent (user-delegated) chose (a) because one case for an older receipt shows what a user would meet.
- D-22: (a) one assertion for each prompt and provider — a prompt that loses the rule fails; (b) no test — the ticket's last criterion has no proof. The agent (user-delegated) chose (a) because `CLAUDE.md` asks for a test when a session is told something new.
- D-23: (a) leftover lines in one lint case and one run case — both readers are proven; (b) the lint case alone — the lint at a pushed head stays unproven. The agent (user-delegated) chose (a) because both cases exist and only change.
- D-24: (a) export the whole folder again — each HTML file and picture shows one version; (b) replace only the picked screens and their pictures — a screen that was not picked loads new shared files beside its old picture; (c) refuse a folder that holds an earlier version — the frame paths change with each version. The agent (user-delegated) chose (a) because every picture must show the version that the same export saved, and the operator can still name another folder.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-21 to D-23 hold the tests that the build owes.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The stop `env-design-unsaved` | decided (D-5) |
| S-2 | The build prompt and the review prompt of a ticket with frames | decided (D-13) |
| S-3 | The stop of a review that cannot open a frame | decided (D-4) |
| S-4 | The lint on an older receipt | decided (D-6) |
| S-5 | Intake's question about a design link | decided (D-8) |
| S-6 | The export procedure and what it reports | decided (D-9) |
| S-7 | The verdict's notes about a dropped frame finding | decided (D-15) |
| S-8 | `README.md`, `docs/live-render.md`, `docs/privacy.md`, `docs/extending.md`, the config schema's text and the design-toolkit description | decided (D-1) |
| S-9 | The migration entry | decided (D-19) |
| S-10 | Figma frames in a receipt | out-of-scope — only the rule on old and future elements changes there |

## Checks

- test -z "$(git grep -lIiE 'saved.screen|saved-file|saved cop|Design source:|-design/|DESIGN_SAVED|save_screens|Design section lines|Read and save' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations' ':!*selftest*')"

## Intake steps

Requirements: the ticket body, amended at intake for what the spec-reviewer found and the export trial showed. spec-reviewer: needs revision, with three blockers. The amended body and D-8, D-12, D-15 and D-19 settle them. No implementability-probe, because the ticket has no AC block.

Split: not split. The rule and the removal change the same prompts, skills and intake files. The two earlier builds on these files took 21 and 34 minutes in their first round.

Explore: done. Listed each place that reads or mentions a saved screen, and each text that treats an unmatched frame element as a fault, on main at `2f03eff5`. Removed the lint part on a trial copy. Tried the drawing with headless Chrome.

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
