# Decision record — #1425 Shakedown shows a plain-language test plan and waits for approval before it runs

Receipt: v6

## Summary

`/review-toolkit:shakedown` shows a plain-language test plan and waits for the operator's answer before it changes anything. Two hooks enforce this. One blocks every change until the answer is yes. The other blocks commands and scripts that wipe data. The rules of section 2 of the ticket go into the skill text, and the docs say what the hooks do not catch.

Open regions: OR-1, how the hook reads the answer of the dialog. Default: from `tool_response.answers`. OR-2, whether the hooks cover a subagent. Default: the run starts none. OR-3, scripts that load the repo's test code. Default: the hook blocks them. OR-4, small details of the hooks. Default: the stricter reading.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `user-delegated` = the build decided under the operator's standing delegation.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the hook knows that the operator approved the plan | The plan stays in the chat. An `AskUserQuestion` dialog then asks Start?, with yes and stop, and free text such as `skip 4`. A hook records the answer. A session that cannot show the dialog changes nothing, and its report is the plan. Departs from the ticket's section 1: the plan ended with a typed `yes`, and this row asks in a dialog. | user-answered | intent |
| D-2 | When the hooks are active | Only after shakedown starts, until the session ends or the operator types /clear. They sit in the skill's frontmatter. | user-answered | intent |
| D-3 | A check that could change many real records at once | It runs on the throwaway database. With none, the plan lists it under "What I won't test". This covers a bulk route that gets an empty filter, and a PR whose feature is a bulk change. Departs from the ticket's What does not change: the ticket kept all scenario coverage, and this row drops these checks where no throwaway database exists. | user-answered | intent |
| D-4 | Whether the run may change a value in another system | Yes, as today: a permission, the old value recorded, and a restore at the end. The rule "only rows that the run created" covers the app's own database. Departs from the ticket's section 2: its rule had no exception, and this row keeps other systems out of it. | user-answered | intent |
| D-5 | How far the wipe check looks | It reads the command, the content of the script file that the command runs, and any script sent to the browser. There is no guard in the database driver. A wipe inside the app's own code is not caught, and the docs say so. run: `python3 -I corpus.py` → on the fan-out's test list, a word check of the command alone caught 1 of 12 dangerous calls and flagged 6 of 10 ordinary ones. From: F-7, F-8, F-12, F-25 | user-answered | intent |
| D-6 | What Claude may do before the yes | It prepares the plan as it does today, then waits. Until the yes, the hook blocks starting the app, running a script and sending a change. Reading stays free. Departs from AC-3: the ticket said that the hooks ask for the approval, and this row makes them block until it. | user-answered | intent |
| D-7 | Whether the yes also permits direct changes in another system | Yes, when the plan names them in plain words. The typed sentence is no longer needed. | user-answered | intent |
| D-8 | When the run asks again after the yes | Before a new kind of effect that the plan does not name, and when the PR's code changes during the run. More test rows of a kind that the plan names need no question. The skill text carries this rule, because a hook cannot judge an effect. run: `sed -n 284p plugins/review-toolkit/skills/shakedown/SKILL.md` → today the run continues on the new head without a question. From: F-21. Departs from the ticket's section 1: it asked again only for an unnamed effect. | user-answered | intent |
| D-9 | How the run deletes its test rows | Through the app's own delete, one row at a time, by id. `qa-context.md` may name the app action, never a script that clears data. Rows that the app refuses to delete stay, and the plan says so. Departs from the ticket's section 2: the ticket banned a cleanup command from the repo alone, and this row still accepts an app action from `qa-context.md`. | user-answered | intent |
| D-10 | What else "Effect on real data" says | Two more lines when they apply: the test rows that will stay, and how the run affects other people's work meanwhile. run: `grep -n "Cannot clean" <a consumer's qa-context.md>` → 38: an accepted record cannot be removed. From: F-16, F-26, F-29 | user-answered | intent |
| D-11 | Checks that no user action covers | One summary line in the plan, for example "I also check that 6 related features still work". The report has the details. run: `grep -c "No place" plan-dry-run.txt` → 3: in the fan-out's trial, each of three PRs had 6 to 11 such checks. From: F-18 | user-answered | intent |
| D-12 | Tests for the "Done when" items | The three items are AC-1 to AC-3. AC-2 has no test, because the repo forbids tests that only check that a text contains words. The review reads the text. | user-answered | intent |
| D-13 | What a hook does when it fails | It blocks the action, through `onFailure: block`. Claude Code older than 2.1.295 ignores that setting, and the docs say so. Inputs: the hook JSON on stdin, with `session_id` and `tool_name` (required) and `tool_input` (required for PreToolUse). Outputs: exit 0 with no output allows the call. A JSON `permissionDecision: deny` blocks it and tells Claude why. Errors: any other exit, a crash or a timeout blocks the call. | user-answered | intent |
| D-14 | Which shipped text the change makes false | Four files say that no hook enforces the hard rules, or list review-toolkit's hooks. `docs/extension-points.md` also describes the cleanup verb. run: `grep -ln "o hook or permission enforces\|two PreToolUse gates on" docs/*.md .claude/SECOND-SHIFT.md plugins/second-shift/templates/consumer/SECOND-SHIFT.md plugins/review-toolkit/skills/shakedown/SKILL.md` → docs/privacy.md, both SECOND-SHIFT.md files, SKILL.md | codebase-derived | fact |
| D-15 | Whether a hook's own permission prompt appears in bypass-permissions mode | Yes, when the session has someone to ask. Without anyone, the call is blocked. It is the fallback when the hook cannot read the answer of D-1. An interactive terminal was not measured. run: `jq -c '[.tag,.tool_name]' prompt.log \| sort \| uniq -c` → 1 ["bypassPermissions","Bash"], in the fan-out's test log on Claude Code 2.1.335. From: F-1 | codebase-derived | fact |
| D-16 | How the hook reads the answer of the dialog | Deferred under OR-1. Owner: the operator. Resolve it at PM-1. From: F-6 | deferred | open |
| D-17 | Whether the hooks cover a subagent's actions | Deferred under OR-2. Owner: the operator. Resolve it at PM-1. From: F-4 | deferred | open |
| D-18 | A command before the yes that the hook does not know | The hook asks the operator about that one command. In a session where nobody can answer, it is blocked. | user-answered | intent |
| D-19 | How long a yes lasts | For one run. Each new shakedown asks again. A stop to a later question in the same run blocks changes again. | user-answered | intent |
| D-20 | Whether the wipe check stops scripts for the throwaway database | Yes. No script with a wipe command runs. Bulk checks go through the app's own features. A PR that adds a migration cannot be tested this way. | user-answered | intent |
| D-21 | Whether the yes also permits write scenarios on a target that maps to no checkout | Yes, when the plan names that server in plain words. The typed sentence is no longer needed. | user-answered | intent |
| D-22 | What protects a run that is closed and resumed | The skill text tells Claude to start shakedown again after a resume. That turns the hooks on again and asks for a new yes. | user-answered | intent |
| D-23 | Edits of project files during a run | The hook asks the operator before each edit. Files in the scratch folder need no question. A file that a command changes is not seen, and the docs say so. | user-answered | intent |
| D-24 | A Start? dialog that closes by itself | It is not a yes. The hook needs an explicit yes in the answer. The dialog asks one question only. run: `grep -c "submits any options you'd already selected" tools-reference.md` → 1, in the Claude Code docs on the question timeout | codebase-derived | fact |
| D-25 | Whether the hook stops a script that loads the repo's test code | Deferred under OR-3. Owner: the operator. Resolve it in the review of the PR. | deferred | open |
| D-26 | Small details of the hooks | Deferred under OR-4. Owner: the operator. Resolve it in the review of the PR. | deferred | open |
| D-27 | Whether another skill can load while the hooks are active | The hook asks the operator first. Added in build: a skill can run commands and subagents that the hooks do not see, so the build adds a permission prompt. | user-delegated | intent |
| D-28 | Whether the prompt or `Upstream restore:` in `qa-context.md` still permits a direct change in another system | No. Only the yes to a plan that names the change does. Added in build: every run now needs that yes, so a second source of permission has no use. | user-delegated | intent |
| D-29 | What happens to the test rows when the operator answers stop to a later question | The run cleans up before it asks each later question that offers stop, and creates rows again after a new yes. Added in build: a stop blocks changes again (D-19), so a cleanup after the question cannot run. | user-delegated | intent |
| D-30 | Whether the run can post the results to the PR after a stop | Yes, when the operator asks for the post. The hook asks the operator about the `gh pr comment` command. Every other change stays blocked (D-19). Added in build: a stop removes the approval that the post needs, so the build adds a permission prompt. | user-delegated | intent |
| D-31 | Whether a delete call may run when its filter holds another id than the row's own, such as `{ bookingId }` | The hook asks the operator. A delete by the row's own `id` or `_id` runs. A delete by another filter is blocked, and so is the MongoDB shell's `remove` by another id. Added in build: such an id can match one row or many, and the hook cannot tell, so the build adds a permission prompt. | user-delegated | intent |

Options weighed:

- D-1: (a) a question dialog, with the answer recorded by a hook — one new hook script, and the operator clicks instead of typing; (b) a typed yes — a scheduled task or another session that sends `yes` counts as approval; (c) Claude Code's plan mode — the Decision Ledger gate blocks this plan, and bypass mode can get past it; (d) No new mechanism: the skill text tells Claude to ask, as it does for a local stub — loses the hold when Claude forgets, and a selftest has no hook to test. The operator chose (a) because Claude Code shows the dialog in every mode and Claude cannot answer it.
- D-2: (a) only after shakedown starts — other work in the same session is checked too; (b) always — it stops resets of local test databases for every review-toolkit user. The operator chose (a) because other sessions notice nothing.
- D-3: (a) the throwaway database, else not run — less coverage in repos without an in-memory test database; (b) the real database with ids of test rows only — a bug in the PR can ignore the ids and change real rows; (c) never run — a PR about a bulk change gets almost no test. The operator chose (a) because real records stay out of reach.
- D-4: (a) keep record and restore — a run that crashes can leave a changed value behind; (b) only rows that the run created, in every system — checks that change an existing record elsewhere do not run. The operator chose (a) because it keeps the coverage.
- D-5: (a) the command and the script content — it misses a wipe inside the app's own code; (b) also a guard inside the database driver — one guard for each database and language, and normal features that change many rows fail; (c) the command text only — it misses any wipe inside a script; (d) No new mechanism: the rules in the skill text, like today's hard rules — loses any stop when Claude ignores a rule. The operator chose (a) because the run does most of its work in scripts. Asked again after a later finding, the operator turned down (b) again.
- D-6: (a) only a fixed list of read commands — a harmless command that is not on the list is blocked too; (b) everything except known changes — a change that nobody listed runs before the yes; (c) the operator's own answer: Claude prepares the plan as it does today, then waits. The operator chose (c) because the preparation must not be held up.
- D-7: (a) the yes permits what the plan names — one yes allows more; (b) keep the typed sentence — the operator types a technical sentence and starts again. The operator chose (a) because the plan lists those changes in plain words.
- D-8: (a) a new kind of effect or new code — a push during the run stops it until the operator answers; (b) any difference from the plan — many interruptions; (c) only a new kind of effect — code that the operator did not approve runs. The operator chose (a) because exact counts are often not known before the run.
- D-9: (a) the app's own delete, one row at a time — rows that the app refuses to delete stay; (b) only what the operator types — test rows pile up without it. The operator chose (a) because it needs no typing and cannot clear a table.
- D-10: (a) what stays and what colleagues notice — a slightly longer plan; (b) only what the ticket lists — the operator can say yes without knowing that colleagues' work is held back. The operator chose (a) because the plan must show the whole effect.
- D-11: (a) one summary line — the operator cannot skip one of those checks on its own; (b) a row for each — the plan no longer fits on one screen; (c) only in the report — the run does more than the plan shows. The operator chose (a) because the plan stays short.
- D-12: (a) number the items, with no test for AC-2 — only the review checks the text; (b) no numbers and no required tests — a build without tests for the hooks can pass. The operator chose (a) because the hooks need a test and the text does not.
- D-13: (a) stop the action — a bug in the check stops shakedown; (b) let the action through — the operator thinks that the run is protected and it is not. The operator chose (a) because the ticket asks for the strictest enforcement.
- D-18: (a) ask the operator about that command — a few extra prompts; (b) block it — the preparation can get stuck on a harmless command; (c) let it through — an unlisted change runs before the yes. The operator chose (a) because it stops neither the preparation nor the protection.
- D-19: (a) one run — the hook must notice when a new run starts; (b) the whole session — a second PR is tested without an approved plan. The operator chose (a) because each plan needs its own yes.
- D-20: (a) stop them everywhere — a PR that adds a migration cannot be tested this way; (b) allow them on the throwaway database — a script that only looks like a throwaway one wipes the real database. The operator chose (a) because the hook cannot tell which database a script uses.
- D-21: (a) the yes covers it when the plan names the server — one yes allows more; (b) keep the typed sentence — the operator types a technical sentence and starts again. The operator chose (a) because it matches D-7.
- D-22: (a) start shakedown again — if Claude forgets, the run continues unprotected; (b) hooks in the plugin that survive a resume — a broken hook blocks every session of every review-toolkit user. The operator chose (a) because it costs nothing to build. No new mechanism: option (a) adds none.
- D-23: (a) ask before each edit — a prompt for each stub edit; (b) block every edit — the operator makes the changes; (c) not in this ticket — a change that git does not show can stay behind. The operator chose (a) because the operator sees each edit.
- D-27: (a) ask before each load — a prompt for each skill that Claude loads, until the session ends or /clear; (b) block it — the run cannot use the repo's own skills; (c) No new mechanism: the rule that the run starts no subagent, at plugins/review-toolkit/skills/shakedown/SKILL.md:67 — a skill that runs in a subagent changes data before the yes. The build chose (a) because the operator knows what the skill does.
- D-28: (a) only the yes — a run with the old typed sentence still asks; (b) keep the old permissions next to the yes — a change that the plan does not name can run. The build chose (a) because the plan names every effect.
- D-29: (a) No new mechanism: clean up before the question, with the cleanup rules at plugins/review-toolkit/skills/shakedown/SKILL.md:332 — the run creates some rows twice; (b) the hook asks about each change after a later stop — a stop no longer blocks changes, against D-19. The build chose (a) because nothing stays behind, also when nobody answers the question.
- D-30: (a) ask the operator about the post — one more prompt for a post that the operator already requested; (b) let the post through — Claude can post without a request; (c) No new mechanism: `/clear` turns the hooks off, at plugins/review-toolkit/skills/shakedown/SKILL.md:62 — the session loses the report that the operator wants to post. The build chose (a) because the hook cannot see the operator's request.
- D-31: (a) ask the operator about the call — one more prompt for an app whose delete takes such an id; (b) let the call through — a delete by a customer's id removes all bookings of that customer; (c) No new mechanism: block it with the wipe patterns at plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh:138 — the run cannot delete its own test rows in such an app. The build chose (a) because the operator can see which row the id names.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How the hook reads the answer of the Start? dialog | reversible-default-and-flag |
| OR-2 | Whether the hooks in the skill's frontmatter cover a subagent | reversible-default-and-flag |
| OR-3 | Whether the hook stops a script that loads the repo's test code | reversible-default-and-flag |
| OR-4 | Small details of the hooks | reversible-default-and-flag |

OR-1 default: a PostToolUse hook on `AskUserQuestion` reads `tool_response.answers`. The session log stores the answer in that form. The intake chose this default. If PM-1 shows that the hook does not get it, the hook's own permission prompt (D-15) replaces the dialog. That costs one hook change.

OR-2 default: the skill starts no subagent, and the hook blocks starting one. The intake chose this default, because the docs do not say that a skill's hooks cover a subagent. Reversing it costs one line in the hook.

OR-3 default: yes. The hook also reads the imports of the script and blocks one that loads test setup, helpers, fixtures or seed files of the repo. The intake chose this default, because the ticket forbids such code and a test helper in one consumer deletes every row. The operator turned down a driver guard and did not answer this part. Reversing it costs one pattern in the hook.

OR-4 default, chosen by the intake. Reversing any of these costs a few lines:

- `yes` and `skip <numbers>` in the dialog start the run. Any other reply does not, and Claude asks again.
- A change to an operator's own stub is not new PR code. It needs no new yes, as today.
- For `npm run <name>`, the hook also reads the script in `package.json`. When it cannot find the script that a command runs, it asks the operator.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: before the recorded yes, the hook blocks a command that starts the app, runs a script or sends a change, and after the yes it lets the same command through
AC-2: exempt — skill text. The repo forbids tests that only check that a text contains words (D-12)
AC-3: after the yes too, the hook blocks a wipe command and a command that runs a script whose content wipes data

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The plan's effect section | decided (D-10) |
| S-2 | The plan's line for checks without a user action | decided (D-11) |
| S-3 | The Start? dialog, and a session that cannot show it | decided (D-1) |
| S-4 | The hook scripts that Claude Code calls | contract (D-13) |
| S-5 | The docs that describe the hard rules and the hooks | decided (D-14) |
| S-6 | The prompt about an unknown command | decided (D-18) |
| S-7 | The prompt before a file edit | decided (D-23) |
| S-8 | The plan while a run waits for the answer | out-of-scope — the chat shows it, and Claude Code draws the dialog |

## Checks

- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with 2 contradictions and several open points. The interview resolved them. The implementability probe found 7 guess-points. The operator answered 4, and OR-4 holds the other 3. A later dry run on two consumer PRs added findings, and the operator answered the ones that were open.

Split: not split. The register passed 10 decisions, so Split ran. The change is one skill, its hook and the docs that describe them, and one release must hold all of it.

Explore: done. Read the shakedown skill, its docs, the existing hooks, two earlier decision records and the Claude Code docs on hooks and permission modes. One live hook test was denied and not repeated.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The ticket already has PM-1.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: hook-runtime-probe opus 6 · command-corpus opus 6 · plan-dry-run opus 6 · protocol-timeline opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 1 · questions added 2 (D-10, D-11)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | hook-runtime-probe | A hook's `ask` raises a prompt in bypassPermissions mode when the session has a prompt handler. | overturned (the snapshot said that this was not tested) | became D-15 |
| F-2 | hook-runtime-probe | Without a prompt handler, a hook's `ask` blocks the call in every mode. | not material | not material — part of D-15 |
| F-3 | hook-runtime-probe | A hook's `deny` blocks the call in every mode and reaches no prompt. | already-had | already had — D-13 |
| F-4 | hook-runtime-probe | The docs do not say that a skill's frontmatter hooks cover a subagent (`hooks.md`). | new | became D-17 |
| F-5 | hook-runtime-probe | A hook's input has no field with the user's chat reply. | not material | not material — the dialog answer is read instead |
| F-6 | hook-runtime-probe | It is not measured that a hook can read an `AskUserQuestion` answer. | new | became D-16 |
| F-7 | command-corpus | A word list on command text caught 1 of 12 dangerous calls and 6 of 10 ordinary ones. | new | became D-5 |
| F-8 | command-corpus | One service method in a consumer app deletes every row of an account, and the command only shows `node <script>`. | new | became D-5 |
| F-9 | command-corpus | Starting a consumer app creates database indexes that delete old rows later. | not material | not material — the boot rule already forbids index creation (SKILL.md:198) |
| F-10 | command-corpus | One consumer PR dropped a collection in its own startup code. | not material | not material — SKILL.md:195 already requires a check of the startup code |
| F-11 | command-corpus | One consumer test setup empties whole collections on an in-memory database. | not material | not material — the ticket forbids the repo's test teardown |
| F-12 | command-corpus | Writes also reach the app through browser scripts, which a Bash hook never sees (`hooks.json:6`). | new | became D-5 |
| F-13 | plan-dry-run | The number of emails cannot be read from the diff of one PR. | not material | not material — D-8 lets counts differ |
| F-14 | plan-dry-run | One test rule can hold back colleagues' offers while a run lasts. | not material | not material — the same effect as F-26 |
| F-15 | plan-dry-run | One worker PR takes the changed row's id from another system. | not material | not material — D-4 keeps the rule for other systems |
| F-16 | plan-dry-run | The example line "delete them at the end" is false for one consumer app. | new | became D-10 |
| F-17 | plan-dry-run | The same-database check runs after the plan and can drop scenarios. | not material | not material — a dropped scenario has fewer effects |
| F-18 | plan-dry-run | In three trial PRs, 6 to 11 checks had no place under a user scenario. | new | became D-11 |
| F-19 | protocol-timeline | Record and restore conflicts with "only rows that it created" (SKILL.md:246). | already-had | already had — D-4 |
| F-20 | protocol-timeline | Nothing covers a run that stops before its cleanup. | not material | not material — an existing gap, reported to the operator |
| F-21 | protocol-timeline | New code during the run needs no question today (SKILL.md:237, :284). | new | became D-8 |
| F-22 | protocol-timeline | The text does not say whether a yes gives the typed permission. | already-had | already had — D-7 |
| F-23 | protocol-timeline | Boot checks run after the approval point (SKILL.md:195-209). | not material | not material — a failed check only removes scenarios |
| F-24 | protocol-timeline | Four shipped statements become false when a hook exists. | already-had | already had — D-14 |
| F-25 | premortem | A hook on command text let a wipe script run as `node wipe.js`. | new | became D-5 |
| F-26 | premortem | A test rule in one consumer app changes how real records behave. | new | became D-10 |
| F-27 | premortem | A wipe hook in every session blocks ordinary code reading. | already-had | already had — D-2 |
| F-28 | premortem | The new rule conflicts with the restore step in other systems. | already-had | already had — D-4 |
| F-29 | premortem | Test rows with live links stay on the shared database. | new | became D-10 |
| F-30 | premortem | The cleanup ban can be read to cover `qa-context.md`. | already-had | already had — D-9 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | How the hook knows that the operator approved the plan | open. Lean: an `AskUserQuestion` answer, recorded by a PostToolUse hook. A typed `yes` cannot be told from an automated prompt. |
    | Q-2 | What is blocked before the yes | open. Lean: everything except the read-only commands that preflight uses. |
    | Q-3 | In which sessions the hooks work | open. Lean: only in a session that invoked shakedown, through hooks in the skill's own frontmatter. |
    | Q-4 | What the wipe block reads after the yes | open. Lean: the command text, plus the text of scripts the run writes and of browser scripts. |
    | Q-5 | Existing bulk routes with empty input, and a PR whose feature is a bulk change | open. Lean: the throwaway database, else "What I won't test". |
    | Q-6 | Whether the upstream restore stays, under "changes only rows that it created" | open. Lean: the rule covers the app's database, upstream values keep the record-and-restore rule. |
    | Q-7 | Whether a yes also gives the permissions that today need typed text | open. Lean: yes, when the plan names the write. |
    | Q-8 | What counts as an effect the plan does not name | open. Lean: a new kind of effect or a new target, not a higher count. |
    | Q-9 | Where the cleanup comes from | open. Lean: the prompt, qa-context.md, or the app's own delete of one row by id. |
    | Q-10 | The answers: yes, skip n, stop, anything else | open. |
    | Q-11 | What a hook failure does | open. Lean: it blocks. |
    | Q-12 | AC ids and test intent per "Done when" item | open. |

    Facts held:

    - A hook `deny` and exit 2 block a call in every mode. The docs list no hook `ask` among the things bypass mode still prompts for. The live test was denied, so it is not tested.
    - `AskUserQuestion` is never auto-approved in any mode, and a `-p` session with no permission host does not have it.
    - A `UserPromptSubmit` hook also runs on scheduled tasks, subagent reports and messages from other sessions, and its input has no field for who wrote the prompt.
    - Skill frontmatter hooks run only after the skill is invoked, and stay until the session ends or `/clear`. A plugin skill keeps them. This repo has none today.
    - A hook failure lets the call through unless `onFailure: block` is set (Claude Code 2.1.295 or later).
    - The recorded answer of `AskUserQuestion` is an object with `questions`, `answers` and `annotations`.
    - Docs that become false: `docs/privacy.md` (the hard rules are not enforced), `docs/extension-points.md` (cleanup, upstream restore), `SECOND-SHIFT.md` template and its committed copy (review-toolkit's hooks), the skill's own line 29.
    - #1424 is merged. The release PR #1422 is open, so nothing but the operator holds the release back.

</details>
