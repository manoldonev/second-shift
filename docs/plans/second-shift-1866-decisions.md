# Decision record — #1866 Review and intake: a change that runs code on a developer's machine or in CI gets the outsider questions

Receipt: v8

## Summary

The outsider questions of intake and review now also cover changes that run code on a developer's machine or in CI. The sign script finds them, the outsider session sees and answers them, and only code with no fixed version or a stranger's PR that reaches a secret blocks. `/dev-pipeline:review` asks before it checks out a PR of someone else that changes agent settings, hooks or MCP servers. `shakedown` gets a red team part for the running app.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which changes are the new signs | The closed list of AC-1, as the sign `run`. It holds what runs with no further step of a person, or in CI. A new package is found by a compare of the parsed `package.json` at the merge base and at the head, because one diff line does not show its section. A test folder is one named `test`, `tests`, `spec`, `fixture`, `fixtures`, `__tests__`, `__mocks__`, `__snapshots__` or `__fixtures__`. A `package.json` in `e2e/` or `cypress/` counts. Count on 927 past merges of seven repos: 575 flagged today and 56 more (6.0%) with this list. The commands and keys for an instruction file are a closed list too, and the count used it. `.mdc` counts as a text document. Inputs: a worktree, a base ref and a head sha, all required. Outputs: one `<sign> <path>` line for each sign of a file, with `run` as a new sign, and exit 0. Errors: exit 1 with no output when the PR is not flagged, exit 2 on wrong arguments or a diff that cannot be read. From: F-8 | user-delegated | intent |
| D-2 | What gets no `run` sign | The list of AC-2: a version bump, prose in an instruction file, a comment in a CI file, plans and the lock files. A form that AC-1 does not name is not flagged, as the script's header says today. A plugin's manifest and its `hooks/hooks.json` get no sign of their own. A path that AC-1 lists is flagged under `plugins/` too. From: F-2, F-3, F-4 | user-delegated | intent |
| D-3 | How the outsider session sees the agent files | As text in its diff, by the list of AC-3. They never enter its working copy, where Claude Code would load them. The prompt file asks for them in its own header, and `run` and `run.sh` read that. So no caller passes a new option, and review-lead works with either version of dev-pipeline. The decision record is kept out three times: by the plans folder, by its file name, and because a text document counts only in the folders that sessions load. A script beside them, such as `.claude/setup.mjs`, is shown. Pass 1 and the plain review stay as they are. From: F-7, F-14, F-25 | user-delegated | intent |
| D-4 | Which of these changes block a PR | Only code with no fixed version, and a workflow that lets a stranger's PR reach a secret. A version tag such as `actions/checkout@v5` and a locked package pass. The operator can still accept a blocked case in the record. From: F-13, F-18 | user-answered | intent |
| D-5 | What counts as a fixed version | The two lists of AC-5. The list that passes wins, so `latest` in a `package.json` passes when the lock file fixes it. A version range passes, because it names a version as `@v5` does. A moving name such as `stable` does not pass. So a new plugin marketplace entry that follows `stable`, from another owner, is blocked until the operator accepts it. Code of the same owner passes, because that owner lacks no privilege. The outsider session cannot see the owner, so it raises such code and the review session ends the finding with the line of code as its quote. No tool gets a new input for this. The system's package manager and runner images pass, because ordinary CI uses them with no version. run: `grep -rnE "apt-get install" .github/workflows \| wc -l` → 3 | user-delegated | intent |
| D-6 | How the operator accepts a blocked case | A row of the operator, of Kind `intent`, that names the code, who controls it and what it can reach. It needs no bound and no caller. On a PR with no record, a sentence of the ticket with these three does it. The finding never starts with `useless protection:`, because no row ends such a finding. The join script stays as it is: it already takes such a row and refuses one that is `user-delegated`. Both were run. An unpinned line that was there before is an old leak. From: F-16, F-28 | user-delegated | intent |
| D-7 | The seventh way and the texts around it | One line is added to the shared definition: `running code`, for code from outside or a stranger's PR that runs on a developer's machine or in CI. The first sentence names whoever controls code from outside the repo as an outsider. The risk text and review-lead's text say that code with a fixed version alone is not `critical`. A CI or hook change is `high`, as today. The two scope lines keep other dependency remarks out. `docs/inventory.md`, `README.md` and the run skill name the new kinds where they describe the outsider session. From: F-5, F-10, F-15, F-17 | user-delegated | intent |
| D-8 | What intake asks | The questions of AC-7. The session answers them from the code. It asks the operator only about the two cases that block. With no answer it takes the safe option: the fixed version, or a workflow with no secret and no write access for a stranger's PR. It never takes the acceptance. | user-delegated | intent |
| D-9 | A PR of someone else that changes agent settings, hooks or MCP servers | `/dev-pipeline:review` reads the file list before the checkout, shows these files and waits for a yes. Other PRs see no change. From: F-11 | user-answered | intent |
| D-10 | The details of that question | The rules of AC-8. Git hooks count as hooks, because git runs `post-checkout` once the checkout has updated the files, and husky 9 then runs the PR's own `.husky/post-checkout` (run: read of `git help githooks` and of the wrapper that husky 9.1.7 writes). The file list comes from the code host page by page, because `gh pr view --json files` can cut it, and its length is compared with `changedFiles`. A PR of a bot gets the question too, because no config names the lane's own bot, and a lane build changes these files rarely. A session that cannot ask makes no checkout and no review. The question is text in the skill, with no new script. The question belongs to this skill alone. | user-delegated | intent |
| D-11 | Where the red team wording goes | Into verify (`shakedown`) only. Review and intake keep their concrete questions. | user-answered | intent |
| D-12 | What the red team covers | The running app only. For package, hook and CI changes it runs nothing, because that would run untrusted code on the operator's machine. The review covers those by reading them. From: F-23, F-24 | user-answered | intent |
| D-13 | How shakedown knows that the part applies | It decides from the code reader's map and the shared definition in review-lead's checklist, in the same plugin. A doubt counts as a match. An outsider finding in any review of the PR counts too, also a closed one, whose steps show that the fix holds. The skill knows it by what the finding says, and an `[outsider` tag settles it. The code reader's map gets one more heading: what the change lets an outsider reach, and which checks refuse them. No script runs, because the hooks refuse one before the yes. From: F-19, F-20, F-30. Changed in build: the tag alone misses each finding of a posted `review-lead` review, because the post removes the tag. | user-delegated | intent |
| D-14 | What the red team part adds | The attempts of AC-9 that the scenario list does not name today. The limits on identities stay: another organization is a made-up id, and a missing login goes under "Not run live". Package, agent and CI changes stand under "What I won't test", and so under "Not covered" in the report. A PR with only such changes gets no new stop. From: F-21, F-22 | user-delegated | intent |
| D-15 | A hole that the red team finds | A hole of this PR is a defect in the report. On a repo that is not private, a hole that is older than the PR goes to the operator in the chat, never into a PR comment. That is the rule of the review for old leaks. When the visibility cannot be read, the repo counts as not private. | user-delegated | intent |
| D-16 | Which criteria get a test | AC-1, AC-2 and AC-3 get tests in the present suites. AC-4 to AC-9 are instruction text and are exempt from a test. No scored replay runs for this ticket. | user-delegated | intent |
| D-17 | Which present tests change with the new signs | Scenarios of `run.sh` whose build adds a CI file or agent settings now start an outsider session, so their calls and costs can move. The build corrects these expectations and names this row. run: `grep -lE "build-(pr-claude-files\|skip-test\|edit-policy\|edit-session-files\|path-names\|polyglot)" plugins/dev-pipeline/skills/run/*-selftest.sh` → run-joined-selftest.sh, run-mcp-access-selftest.sh, run-pass1-selftest.sh, run-rows-selftest.sh | codebase-derived | fact |
| D-18 | What else reads these texts | The lockstep check compares the three copies. The session audit knows the outsider prompt by its first two sentences, so they stay. The replay kit takes functions out of `run.sh`, so a new global there is a literal or stands inside a function. run: `grep -n "Two other sessions review it" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs \| wc -l` → 1 | codebase-derived | fact |
| D-19 | How the `run` sign reads forms on which AC-1 and AC-2 can both apply | A package that moves to another section gets the sign, because AC-1 names each section. An alias that keeps its target and gets another version is a new version of a present package, so it gets none, unless the new version is `latest` or `*`. A text document in a CI folder or in `.husky/` or `.devcontainer/` gets none, because AC-2 leaves out another document. A bar in a table row of an instruction file is no pipe unless it is escaped. Added in build: AC-1 and AC-2 do not say which one wins for these forms. | user-delegated | intent |
| D-20 | How the safe option of AC-7 fits the rule that a delegation covers no departure from the ticket | The interview rules name the two cases of AC-7 as an exception. The delegated row gets no departure sentence, says what differs from the ticket's text, and the report names it. The Receipt asks no second question and rewrites the ticket's text, so that the ticket asks for the safe option alone. Added in build: without the exception, rule 6 of `interviewing-baseline` and the lint would turn the safe option into a parked question. | user-delegated | intent |
| D-21 | How the skill reads the list of AC-8 for links and scripts | One step deep, as AC-8 says. A script counts when an agent setting, a hook or an MCP server names it directly, in the present checkout or at the PR's head. A file that such a script loads in turn does not count, and neither does what a command such as `npm test` runs. A link or a replaced folder at a listed path counts, and so does a changed file that such a path reaches through a link, because that file is the setting or the hook. A listing of the head that is cut counts as a file list that cannot be read whole. The question stays text in the skill. Added in build: AC-8 does not say which version names the script, or what a link at a listed path brings in. | user-delegated | intent |
| D-22 | What the outsider session gets when a `.gitattributes` calls a file binary | The attributes of the merge base decide, so an attribute that the PR adds hides nothing, and a bundle that the base branch marks binary stays one `Binary files … differ` line. The session reads such a file in its copy. An agent file is not in the copy, so its change is always text, also after a rename and whatever the base branch marks, unless it holds a NUL byte. The prompt asks the session to say when it could not read a file that runs. Git reads the attributes through `GIT_ATTR_SOURCE`. A git that does not know it reads those of the checkout, as today, and the agent files stay text there too. Pass 1 and the plain review keep the diff of today, as AC-3 says. Added in build: one line in `.gitattributes` hid an agent file from the only session that sees it. | user-delegated | intent |

Options weighed:

- D-1: (a) this closed list — 56 more flagged merges of 927, one more session each; (b) every change of these files, all instruction text included — 167 more by the first count, mostly prose; (c) also the manifests of other package managers — not counted, and the lines differ for each. The agent (user-delegated) chose (a) because it covers each row of the ticket's table at the measured cost, and the ticket leaves the count to intake.
- D-2: (a) leave them out — a bad version of a present package is not flagged; (b) flag version bumps too — in one small repo that alone flags 18 more of 27 merges. The agent (user-delegated) chose (a) because a bump keeps its publisher, and a sign on every bump would stop to mean anything.
- D-3: (a) the diff as text for this session alone — the other two blind sessions still do not see these files; (b) put the files into the working copy — a headless session would load them; (c) a new option that each caller passes — review-lead then fails on an older dev-pipeline. The agent (user-delegated) chose (a) because the ticket asks for this session to answer, and nothing of the PR is loaded.
- D-4: (a) only unpinned code — blocks a branch, `@latest`, `curl \| sh` and a stranger's PR that reaches secrets, and a version tag or a locked package passes; (b) version tags too — stricter, because their owner can move them, but ordinary CI PRs would be blocked; (c) never block, only report — the review names the risk in its notes and the PR can still be approved. The operator (user-answered) chose (a), which was marked as recommended.
- D-5: (a) these lists — an ordinary CI job passes, and a publisher can still change what a range or a tag gives; (b) only a commit sha or a lock file passes — each job in the style of today is blocked; (c) let every tag pass, `stable` too — a tag that its owner moves at will then counts as fixed. The agent (user-delegated) chose (a) because it follows the examples of D-4.
- D-6: (a) three facts and no bound — the operator accepts code that can change later; (b) the row for a public action, with its bound — a package has no caller and no call limit, so no row could fit. The agent (user-delegated) chose (a) because D-4 says that the operator can accept a case.
- D-7: (a) a seventh way in the shared text — three copies change together, and the lockstep check holds them; (b) a definition of its own for running code — a second text that each review must read. The agent (user-delegated) chose (a) because every reader already uses the shared text.
- D-8: (a) ask only about a case that blocks — a pinned new package brings no question; (b) ask about each new package — one more question on every such ticket. The agent (user-delegated) chose (a) because the review blocks only these two cases.
- D-9: (a) ask first — before the checkout it reads the PR's file list, shows such files and waits for a yes, and other PRs see no change; (b) refuse such a PR — safest, but this command can then not review it; (c) leave as is — such a PR could run code before the review starts. The operator (user-answered) chose (a), which was marked as recommended.
- D-10: (a) stop when nobody can answer — an unattended review of such a PR does not happen; (b) review from the diff with no checkout — review-lead needs the branch; (c) go on with no question — the PR's settings then arrive unseen. The agent (user-delegated) chose (a) because D-9 says that it waits for a yes.
- D-11: (a) verify only — review and intake keep their questions; (b) in intake and review too — their questions already name what to look for. The operator (user-answered) chose (a).
- D-12: (a) the running app only — package, hook and CI changes are covered by reading alone; (b) try those changes too — it runs untrusted code on the operator's machine. The operator (user-answered) chose (a). Operator: "Yes, your recommendation makes sense"
- D-13: (a) from the map, the definition and what a finding says — two runs can judge a doubt in different ways; (b) run dev-pipeline's sign script — another plugin, and the hooks refuse it before the yes; (c) read the risk label — a PR with no lane review has none; (d) keep the `[outsider` tag in a posted `review-lead` review — the operator's review then shows a run tag that the post removes on purpose, and reviews that are already posted still have none. The agent (user-delegated) chose (a) because review-lead decides in the same way, and it covers every posted review.
- D-14: (a) add the missing attempts to the plan — a few more rows on a matching PR; (b) a second run of its own — a second plan and a second yes. The agent (user-delegated) chose (a) because the ticket asks for the present plan and its yes.
- D-15: (a) chat only on a repo that is not private — the PR comment does not show that something was left out; (b) list it in the comment as other later findings — anyone can then read the way in. The agent (user-delegated) chose (a) because the review already keeps such a line out.
- D-16: (a) tests for the two scripts and `run.sh` alone — a session that ignores the text shows only in use; (b) a model run for each text — CI is free of model calls here. The agent (user-delegated) chose (a) because the repo's rules ask for no test of wording.
- D-19: (a) these readings — a package that only moves costs one more session; (b) the sign on each of these forms — a version bump of an alias and a CI readme are then flagged against AC-2. The agent (user-delegated) chose (a) because each reading keeps the line of AC-2 that names the form.
- D-20: (a) an exception in the present rules — the operator sees the change in the report and not in a question; (b) no exception — an unattended intake then parks the question, although AC-7 says that it takes the safe option; (c) the exception without the edit of the ticket — the review then grades the build against a text that asks for the refused code. The agent (user-delegated) chose (a), with the edit of the ticket, because AC-7 states the outcome.
- D-21: (a) one step deep, with the names of both versions and the files behind a listed link — a file that a named script loads gets past the question; (b) the names of the present checkout alone — an old checkout misses a script that a newer setting of the base branch names; (c) each loaded file too — a hook that runs `npm test` then brings the question on an ordinary source PR, which AC-8 rules out. The agent (user-delegated) chose (a) because AC-8 sets the depth, and both versions are read for the shown files anyway.
- D-22: (a) the attributes of the merge base, and agent files as text unless the change holds a NUL byte — the removed lines of a bundle that the base branch marks are not shown; (b) every file as text unless it holds a NUL byte — a bundle that the base branch marks fills the prompt and the review can end with no verdict; (c) the present diff — an attribute of the PR hides the change. The agent (user-delegated) chose (a) because the copy holds each file that the diff cuts short, and an agent file is never cut short.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: each kind of change in the list gets exit 0 and a `run <path>` line, a CI file whose name says test included
AC-2: a version bump, a lock file, a CI comment, prose in an instruction file and a local package get no `run` line, and a `package.json` that cannot be parsed gets one
AC-3: the outsider prompt holds a change of `.claude/settings.json` and of `.mcp.json`, from `run.sh` and from `plain-review.sh run`, its tree holds neither, no decision record or plan is in the prompt, and the prompts of pass 1 and of the plain review hold none of these files
AC-4: exempt — the questions are instruction text of the outsider prompt (D-16)
AC-5: exempt — the rule is instruction text of the review skills (D-16)
AC-6: exempt — the definition is instruction text, and the lockstep check compares its copies (D-16)
AC-7: exempt — the questions are instruction text of intake (D-16)
AC-8: exempt — the question is instruction text of the review skill, with no script behind it (D-16)
AC-9: exempt — the red team part is instruction text of shakedown (D-16)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `run` lines and exit codes of `outsider-signals.sh` | contract (D-1) |
| S-2 | The diff in the outsider session's prompt | decided (D-3) |
| S-3 | An outsider blocker on unpinned code in the verdict | decided (D-4) |
| S-4 | The row or ticket sentence that accepts such a case | decided (D-6) |
| S-5 | The risk level of a CI or package change | decided (D-7) |
| S-6 | The intake question on code with no fixed version | decided (D-8) |
| S-7 | The question before the checkout | decided (D-9) |
| S-8 | That skill after a no, or with nobody to ask | decided (D-10) |
| S-9 | The red team rows of the shakedown plan | decided (D-14) |
| S-10 | An older hole in the shakedown PR comment | decided (D-15) |

## Checks

- bash scripts/check-lockstep-pairs.sh
- env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh
- env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-outsider-selftest.sh
- env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh
- env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/tools/plain-review-selftest.sh

## Intake steps

Requirements: interviewed (feature), unattended. The ticket had no criteria, so this intake wrote AC-1 to AC-9 into it. spec-reviewer: 3 blockers and 7 warnings on the draft. The wording was corrected for each one that held. Plan questions: 1 point. It was proven and corrected: AC-8 and D-10 now name the git hooks, which the checkout itself can run. implementability-probe: complete, every criterion covered, 5 guess-points. Four were settled in AC-1, AC-5, D-1, D-2 and D-5. The fifth is the exemption of AC-4 to AC-9: they are instruction text alone, which an unattended intake may exempt (D-16), and the report to the operator lists them.

Split: not split. codebase-explorer ran once. The review and intake texts share one definition and one rule. The question before the checkout and the red team part are about 20 lines of skill text each, too thin for a run of their own. An earlier PR of this kind changed 25 files in one build.

Explore: done. Read the sign script, the blind-session tool, the outsider prompt, both review skills, the join, `shakedown` and its code reader. The ticket matches "What an outsider can do" in one way, reach: a PR of a stranger brings settings and hooks into the operator's session. The outsider questions were answered. AC-8 states the refusal.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: flag-rate-count opus 6 · what-reviewers-see-and-load opus 6 · severity-and-definition-walk opus 6 · red-team-dry-run opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

The coordinating session ran the fan-out. The snapshot holds what the ticket and that session's own notes held before the pool. This session wrote it down after it had opened the pool.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | flag-rate-count | This repo: 417 of 1001 commits flagged, 42 more with every wanted class (`flagrate/u.py`) | already-had | already had — D-1, counted on seven repos |
| F-2 | flag-rate-count | Three of 14 new CI flags change only comments (`git diff` of 14 commits) | new | became D-2 |
| F-3 | flag-rate-count | Instruction files are the largest source of new flags, mostly prose (`flagrate/agg.out`) | already-had | already had — D-2 |
| F-4 | flag-rate-count | Plugin manifests as a sign would flag 154 of 156 release commits (`flagrate/agg.py`) | new | became D-2 |
| F-5 | flag-rate-count | 62 of 73 CI commits are flagged today, 40 by the CI file itself (`flagrate/own.py`) | not material | not material — the new sign covers the file |
| F-6 | flag-rate-count | This repo's history has no bot bump and no `.mcp.json`, so it gives no rate for a product repo | already-had | already had — D-1, counted on seven repos |
| F-7 | what-reviewers-see-and-load | The blind sessions get no diff and no file of the root `.claude/`, `.mcp.json`, `CLAUDE.local.md` (`plain-review.sh:122`) | already-had | already had — D-3 |
| F-8 | what-reviewers-see-and-load | The other classes reach the sessions. Nested agent files do too, with no sign | new | became D-1 |
| F-9 | what-reviewers-see-and-load | The final review lists edited session files and asks only who decided the edit (`run.sh:1070`) | not material | not material — that rule stays, and D-3 adds the questions |
| F-10 | what-reviewers-see-and-load | Two texts put supply chain out of scope, and review-lead calls no sign script (`lead-pass-checklist.md:691`) | new | became D-7 |
| F-11 | what-reviewers-see-and-load | A PR from a fork is checked out in the open session with no look at its settings (`review/SKILL.md:47`) | already-had | already had — D-9 |
| F-12 | what-reviewers-see-and-load | an old leak near the change | not material | told to the operator |
| F-13 | severity-and-definition-walk | No sentence decides whether a publisher or an action owner is an outsider (`outsider-review.md:36`) | already-had | already had — D-4 |
| F-14 | severity-and-definition-walk | New questions alone do not reach agent settings, because the diff is empty (`plain-review.sh:128`) | already-had | already had — D-3 |
| F-15 | severity-and-definition-walk | The definition has three locked copies and more copies with no marker (`review/SKILL.md:298`) | new | became D-7 |
| F-16 | severity-and-definition-walk | The join takes any unchanged row of the operator. The text asks for a caller and a bound (`review/SKILL.md:311`) | new | became D-6 |
| F-17 | severity-and-definition-walk | Present texts call a CI change `high` and trace an edit of agent settings (`review/SKILL.md:452`) | new | became D-7 |
| F-18 | severity-and-definition-walk | Is a publisher an outsider, and does a pin decide the severity? | already-had | already had — D-4 |
| F-19 | red-team-dry-run | Shakedown cannot know that a PR is flagged, and its hooks refuse the script before the yes | new | became D-13 |
| F-20 | red-team-dry-run | An outsider finding reaches the PR comment. After an approve it stands in an earlier one (`shakedown/SKILL.md:190`) | new | became D-13 |
| F-21 | red-team-dry-run | Most attempts are on the scenario list. A token for another purpose, a used token and another route are not (`:204-219`) | new | became D-14 |
| F-22 | red-team-dry-run | Another tenant is a made-up id, and a lower role needs another login (`shakedown/SKILL.md:64`) | new | became D-14 |
| F-23 | red-team-dry-run | On a hook, package or CI change shakedown has nothing to try, and rule 7 forbids an install (`:49`) | new | became D-12 |
| F-24 | red-team-dry-run | A session told to break such a change can run its code, and the hooks stop few forms | new | became D-12 |
| F-25 | premortem | The new sign starts a session that cannot see the change (`plain-review.sh:122`) | already-had | already had — D-3 |
| F-26 | premortem | an old leak near the change | not material | told to the operator |
| F-27 | premortem | The sign is so wide that it means nothing. The reading of instruction files decides it (`noise.sh`) | already-had | already had — D-1 |
| F-28 | premortem | An unpinned action becomes a blocker that no decision ends, and an ordinary CI job is blocked (`review/SKILL.md:311`) | new | became D-6 |
| F-29 | premortem | The lane installs packages before the review reads the diff (`run.sh:662-682`) | new | not material — accepted, and stated under Limits in the ticket |
| F-30 | premortem | The red team part never starts, or has nothing that it may do (`shakedown/SKILL.md:153`) | new | became D-13 |

### Snapshot

    | ID | Decision | Resolution | State |
    | --- | --- | --- | --- |
    | D-1 | Which changes are the new signs | A new package name or install script in package.json, a CI file, a non-text agent file (settings, hooks, MCP, editor tasks) | user-delegated |
    | D-2 | Instruction text | Flagged only when an added line runs or fetches something. Prose and plain version bumps stay unflagged | user-delegated |
    | D-3 | Agent files that the blind sessions do not see | The outsider session gets their diff as text. They stay out of its working copy. The record and the plans stay out of both | user-delegated |
    | D-4 | What blocks | Code with no fixed version, and a stranger's PR that reaches secrets. The operator can accept a case in the record | user-answered |
    | D-5 | A PR of someone else that changes agent settings, hooks or MCP servers | /dev-pipeline:review shows them and waits for a yes before the checkout | user-answered |
    | D-6 | Red team wording | In shakedown only | user-answered |
    | D-7 | What the red team does on package, hook and CI changes | Nothing is installed or run | user-delegated at the time of the snapshot |
    | D-8 | The two lines "supply chain is out of scope" | Narrowed to agree with D-4 | user-delegated |

    Facts:

    - Count on 927 past merges of seven repos: 575 flagged today. The signs of D-1 add 54 (6%). All instruction text would add 167 (18%). Text by D-2 adds 60 in total (6%).
    - plain-review.sh blind_paths drops the root .claude, .mcp.json and CLAUDE.local.md from the tree and from the diff of all three blind sessions.
    - lead-pass-checklist.md and security-reviewer.md call dependencies and supply chain out of scope.
    - The shared definition has a third locked copy in dev-pipeline's review skill.
    - Agent settings that arrive with a checkout take effect in the running headless session. An interactive session was not tested.

</details>
