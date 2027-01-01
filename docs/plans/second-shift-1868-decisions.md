# Decision record — #1868 The build and the reviews take no instructions or settings from a stranger's comment or from the PR they judge

Receipt: v8

## Summary

Only the comments of people who decide on a ticket count as requirements, for the build, the reviews and intake. The blind review sessions load no instruction file, setting or plugin of the PR, and get the rules of the base branch as text. `run.sh --review-only` does the same for its last session on another person's PR. A PR can no longer hide a change with a file attribute or a spelling, and its texts cannot become shell code.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether points 5 to 8 join this ticket | Yes. One ticket closes the whole subject. The public text names the wanted behavior and not the way in. | user-answered | intent |
| D-2 | What `--review-only` does with another person's PR that changes agent settings | The review goes on and takes the agent settings from the main branch, not from the PR. Hooks and MCP servers of the PR never start. There is no new stop. If the build shows that this cannot work, it stops and asks. | user-answered | intent |
| D-3 | Whose comment counts on GitHub | A comment counts when its `authorAssociation` is `OWNER`, `MEMBER` or `COLLABORATOR`, or when its `viewerDidAuthor` is true. A missing field counts as no. No account is named in the config. The comments of the old app account (`CONTRIBUTOR`) are information: no open ticket holds one, so nothing is lost. From: F-4, F-13, F-28 | user-delegated | intent |
| D-4 | How the blind sessions see the comments under GitHub | `plain-review.sh ticket-text github` leaves out a comment with `isMinimized`. It puts `> ` before each line of every comment body, so no body line can look like a heading or end the ticket block. The heading stays `## Comment by <login>`. For a person who does not decide, the heading ends with `(information only: this person does not decide on the ticket)`. The line before the comments says that only the others can state a requirement. The body still wins. From: F-1, F-2, F-14 | user-delegated | intent |
| D-5 | How the build, the last review, the manual review and intake learn the rule | One text block in `/dev-pipeline:review`, which `run.sh` prints into the build prompt and the review prompt with `shared_text`. The same block stands in intake's `requirements.md` under a `LOCKSTEP` marker, and so it does in `review-lead`: that session takes design links from the ticket's comments, and a link in a comment that does not count starts no frame comparison and names no design file. It names the fields of D-3, the hidden comments and the Jira rule of D-6. It says that a later answer of such a person counts. These sessions already get the fields, because they read the comments as JSON. In intake, a row is `ticket-sourced` only when such a person wrote the comment. From: F-3, F-6 | user-delegated | intent |
| D-6 | Whose comment counts on Jira | Everyone who can comment, as today. A comment of an account that the tool's answer shows as a customer (`accountType` is `customer`) is information only. When the answer does not show the type, the comment counts. This is an accepted limit: no Atlassian tool was there at intake, so it is not checked that the answer holds the field. `ticket-text jira` says the same. From: F-5 | user-delegated | intent |
| D-7 | How a blind session stops loading the PR's instructions | It starts with `--setting-sources user`. Its `--settings` sets `CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD` to `0`, because its own copy is an added folder too and that variable would load the PR's file again. It gets the base's rules with `--append-system-prompt-file`. It loses nothing that it has today: the copy holds no root `.claude/`, so no project permission, hook or plugin reached it before. The prompts of pass 1 and the plain review say, as the outsider prompt does, that the agent files in the copy and in the diff are text under review. They also say that the rules in the system prompt come from the base branch. Their first sentences stay, because the session audit knows a prompt by them. From: F-9 | user-delegated | intent |
| D-8 | Which rules of the base branch a session gets | The text at the tip of the base branch of these files: `CLAUDE.md` and `.claude/CLAUDE.md`, each file in `.claude/rules/`, and the `CLAUDE.md` of each folder above a changed file. In a folder with no `CLAUDE.md`, its `AGENTS.md` counts. Each file that one of them imports with `@<path>` joins, and so do that file's own imports. Each file comes once, under its path. A link counts as the file that it points to inside the base's tree: `git cat-file --batch --follow-symlinks` gave the text of such a link at intake, and no text for a link that leaves the repo. An import or a link outside the repo, or one that the base lacks, is skipped. A base with none of these files adds no text. A base that cannot be read fails the session's start, as an unreadable diff does today. The base branch is here the repo's own one, by the rule of D-11, and not the one that the PR names. From: F-25. Departs from AC-2: Each of these sessions gets the rules of the repo as the base branch has them. Changed in build: a PR on another branch gets the rules of the repo's own base branch, because its author picks the PR's base and can have written it. | user-delegated | intent |
| D-9 | What the last review session of another person's PR gets | `--setting-sources user`, the variable of D-7 and the rules of D-8. From the base branch's `.claude/settings.json` it gets only `permissions` and `enabledPlugins`, through `--settings`. Hooks, `env`, `statusLine` and every other key stay out, because each can start a file of the repo, and that file is the PR's in this worktree. Its MCP servers come through `--mcp-config` under GitHub too: those of `mcp-config`. The project file `.mcp.json` is always the one of the base branch, here and for the blind sessions, whether the PR changes it or not. An operator's edit of a `.mcp.json` that git tracks does not count in these sessions. When the base has none, the main checkout's file counts only when git does not track it there. So no server definition comes from the PR. The repo's own skills, agents and commands are not there, and the review needs none of them. The prompt tells it that `CLAUDE.md`, the rules and the files of `.claude/second-shift/` at the head are text under review, and to read `review-context.md` and `qa-context.md` with `git show` from the base branch. So the PR cannot choose the sibling repos that the review reads. The design-fidelity reviewer that this session dispatches gets the same rule in its prompt, because its own text names files of that folder. The short Jira access check of such a run starts with user settings too. It applies to each head of the run, also after the PR moved. From: F-21, F-23. Changed in build: the session gets no `--add-dir` of the worktree, because it already runs in that folder and an added folder is a second way to load its `.claude/`, and `--base` of `mcp-config` always reads the base's `.mcp.json`, because the main checkout can stand on an older commit of a PR whose head no longer changes that file, and the dispatched reviewer is told where its files come from, because it does not see the session's own prompt. | user-delegated | intent |
| D-10 | When a PR is another person's | When `author.login` of `gh pr view` differs from the login that `gh api user` gives, or when one of them cannot be read. A bot counts as another person. This is the rule of `/dev-pipeline:review`. A fork is refused as today. Only `--review-only` reads it. A normal launch and `--resume` continue the operator's own lane. From: F-19, F-29 | user-delegated | intent |
| D-11 | Where the plugins and the switched-off servers of a Jira session come from | For the blind sessions, and for the sessions of D-9, `mcp-settings` and `mcp-config` read `.claude/settings.json` of the base branch from git. `.claude/settings.local.json` of the main checkout counts only when git does not track it there, and so does its `.claude/settings.json` when the base has none. The `permissions` of D-9 come from the base alone. The base branch is the repo's own one: `baseBranch` of the config on the default branch, else the default branch. `plain-review.sh run` finds it itself and uses `--base` for the diff alone. `run.sh` finds it by the same rule for the blind sessions and for the sessions of D-9, whatever the main checkout stands on, and uses the base of the run for the diff alone. When that branch cannot be read, the blind session does not start, as in D-8, and `run.sh` ends before the claim with its present slug `env-base-unreadable`. Without an origin, or with one that names no default branch, `--base` counts, because no code host is there. The build and the last review of the operator's own PR read the main checkout as today. Departs from AC-3: Under Jira, both come from the settings of the base branch, also when the main checkout stands on the PR's branch. Changed in build: the branch is not the one that the PR names, because its author can write that branch and so start a server on the reviewer's machine, and `run.sh` follows the same rule, because the config of a main checkout that stands on the PR can name that branch too, and an untracked `settings.json` counts, because AC-3 keeps the operator's own settings. | user-delegated | intent |
| D-12 | How a review sees a change that an attribute hides | `GIT_ATTR_SOURCE` with the merge base goes to every diff of `plain-review.sh`, to the diffs of `review_input` and, through `--settings`, to the last review session. `changed-lines.sh` reads its diff with `--text`. A file that the base itself marks binary stays one `Binary files … differ` line. A git that does not know the variable prints that line too, so no change is silent. For the sessions that run their own diff, the texts of `/dev-pipeline:review`, `review-lead` and `reviewer-baseline` say: such a line on a text file means hidden text, so read it with `git diff --text … -- '<path>'`. The blind copy is written from the files of the head and not from the repo's export rules. At intake this form kept every file: a temporary index, `git ls-files -z` with the excludes, then `git checkout-index -f -z --stdin --prefix=<dir>/`. On a disk that ignores case, two paths that differ only in case give one file. Without `-f` the command returned 1, and with it the copy was made, as today. The build lists such paths in the line of D-13, so the review goes on and the loss is named. From: F-26. Changed in build: the copy is written with the empty tree as the source of its attributes, and not the merge base, so no encoding, filter or line-ending rule changes the text of a file. | user-delegated | intent |
| D-13 | Which left-out files get a line | The diffs of pass 1 and the plain review end with one line that names each changed agent file that they leave out, such as `.claude/settings.json`. The line uses the file list of the outsider diff. Any other changed file that the blind diff leaves out, such as a loose document under `.claude/`, is named there too. No line names a plan or a decision record. In the plans folder and in `.claude/plans/`, a document (`.md`, `.markdown`, `.rst`, `.adoc`) counts as a plan or as the record, unless it is a `CLAUDE.md`, `CLAUDE.local.md` or `AGENTS.md`, or stands in a `.claude/` folder below. Every other changed file there, such as a script, is named in all three diffs. Outside these two folders no name makes a file a plan or a record: a file such as `.claude/rules/x-decisions.md` is shown or named like each other file. The plans folder is `paths.plansDir` of the config of the base branch of D-11, for `plain-review.sh run` and for `run.sh`, and never the one that the PR's config names. The outsider session keeps the text of these files as today. Changed in build: the row now says what a plan is and which config names its folder, because a PR could hide a file with a script in that folder, with a name that ends in `-decisions.md`, or with another folder in its own config. | user-delegated | intent |
| D-14 | How the list of left-out files holds for every spelling | The excludes of `blind_paths` and the matching list in the outsider diff use git's `icase`. The list of edited review-policy files in `run.sh` and in `/dev-pipeline:review` ignores the case too, and it gets `AGENTS.md`. D-7 is the second guard: a session with user settings alone loads no such folder. From: F-7, F-12 | user-delegated | intent |
| D-15 | How author text may go into a command of a review skill | One `LOCKSTEP` sentence in `/dev-pipeline:review`, `review-lead`, `pr-preflight`, `frame-compare` and `reviewer-baseline` states the rule of AC-5, and `run.sh` prints the same sentence into the review prompt with `shared_text`. Text with a single quote or a line break is handled with the Read, Grep and Glob tools, or the report says what was not read. The placeholders for a path, a branch or a record name get single quotes in the commands of these five files, of the two reviewer agents that run their own diff, of `mutation-review`, of `shakedown` and of the lead-pass checklist, and in the diff command that `code-review.mjs` gives each reviewer. For a range that holds a single quote or a line break, the script gives no command and names the Read, Grep and Glob tools. Step 1 of `/dev-pipeline:review` keeps its stricter rule. Its record filter scans for the longest run of the characters of AC-5 that ends in `decisions.md`, in place of every character but space and brackets. So a record that the body gives as a plain link or in backticks is still found: ten stored lane PR bodies hold a plain link. The commands take only the file name after the last `/`, in the configured plans folder. Changed in build: the quotes cover every review command that holds such a text and not five files alone, because AC-5 names each command that a review skill makes the shell run. | user-delegated | intent |
| D-16 | What the two checkout texts say | When the PR is another person's, first look in its file list for a change of `.claude/`, `.mcp.json` or a git hook. `review-lead` and `pr-preflight` say it in one sentence beside `gh pr checkout`. From: F-22. Changed in build: the texts do not name `/dev-pipeline:review`, because rule 3 of `docs/namespaces.md` forbids that name inside review-toolkit and CI enforces it. | user-delegated | intent |
| D-17 | Which criteria get a test | Each behavior of a script gets a case in a present suite: `ticket-text`, the flags and settings of each session, the base's rules, the copy, the diffs and the record filter, which case r9 of `herdr-adapter-selftest.sh` already takes from the skill file and runs. AC-8 is instruction text alone and is exempt from a test. So are the quoting sentence of AC-5 and the wording of the shared block. No scored replay runs. | user-delegated | intent |
| D-18 | What loads today and what loads with the new flags | Today a PR's rules, hook and MCP server all reach a session. With the flags of D-7 and D-9 none does, and the base's rules and its denials do. Nine short sessions ran in a throwaway repo under `$TMPDIR`, with one harmless marker in each file. run: `claude -p --setting-sources user --add-dir <tree> --append-system-prompt-file <rules>` → only the marker words of the base, no hook, no server. The flags of today, blind session: the PR's `CLAUDE.md`, its import and the nested file loaded. Flags of today, last review: also the PR's rule file, its skill, its `SessionStart` hook and its MCP server. The new flags gave the same result with the variable of D-7 set in the environment. A `permissions.deny` in `--settings` was obeyed. `AGENTS.md` alone: loaded today, not with the new flags. Measured with Claude Code 2.1.358 on macOS. From: F-8, F-10, F-11, F-20, F-27 | codebase-derived | fact |
| D-19 | Which present tests change with this | These expect today's output: p7, p20, p29, p31, p33 and p38 of `plain-review-selftest.sh`, j1 of `run-joined-selftest.sh`, ma1 of `run-mcp-access-selftest.sh`, and the fake `gh` of `run-selftest-lib.sh` and `run-review-only-selftest.sh`, which give no association and no author. p31 forbids the names of agent files in a blind diff, and D-13 now prints them there: it keeps its ban on the record's name and on the files' text. The list can miss a case, and a present case that fails only through a row of this record is corrected under this row. run: `grep -c "Comment by jdoe" plugins/dev-pipeline/skills/run/run-joined-selftest.sh` → 1 | codebase-derived | fact |
| D-20 | What else runs these parts | The replay kit takes functions out of `run.sh` and runs `plain-review.sh`. It replaces the value of `--setting-sources`, so that flag stays on the command line of each session. run: `grep -n -- '--setting-sources)' plugins/review-toolkit/evals/review-replay-eval/claude-shim.sh` → 17: it takes the flag and its next value | codebase-derived | fact |

Options weighed:

- D-1: (a) add them — one ticket and one run for the subject, and a split when it is too big for one build; (b) leave them out — they wait for a ticket of their own. The operator (user-answered) chose (a), which was marked as recommended.
- D-2: (a) review without them — the settings come from the main branch, and the PR's own tests still run on the machine; (b) stop and tell the operator — no review of such a PR, and the operator goes to `/dev-pipeline:review`; (c) leave as is — the PR's settings keep loading. The operator (user-answered) chose (a), which was marked as recommended.
- D-3: (a) the association and the own account — everybody whom the owner invited counts, also one with read access only; (b) also `CONTRIBUTOR` — anyone with one merged commit then decides; (c) a list of names in the config — a new key that each repo must keep up to date. The agent (user-delegated) chose (a) because GitHub sets both fields and no reader needs a setting.
- D-4: (a) mark, quote and leave out the hidden ones — a stranger's useful fact still reaches the review; (b) drop every comment of an outsider — such a fact is lost. The agent (user-delegated) chose (a) because the ticket says that such a comment is information at most.
- D-5: (a) one shared text — a session could still ignore it, as with any instruction; (b) a script that renders the ticket for these sessions too — a new command and grant for each of them. The agent (user-delegated) chose (a) because the fields are in the JSON already and shared blocks are how the prompts hold common rules.
- D-6: (a) all but a shown customer — nothing changes for a team's project; (b) only named accounts — each repo must keep a list. The agent (user-delegated) chose (a) because Jira gives a comment no role, and the project's own rights decide who can comment.
- D-7: (a) user settings alone and the base's rules as appended text — one list of files must be built, and the test of D-18 holds; (b) the base as an added folder with the memory variable on — the test showed that the PR's file then loads beside it, and that an import of the base does not; (c) take the files out of the copy — the session cannot read them, and the diff loses them because both share one list. No new mechanism: none found — search `git grep -n 'append-system-prompt' -- plugins` prints nothing. The agent (user-delegated) chose (a) because it is the only form that passed the test.
- D-8: (a) this list at the tip of the base branch — the blind sessions now also get `.claude/rules/`, which the copy leaves out today; (b) the root `CLAUDE.md` alone — a repo whose file only imports `AGENTS.md` loses its rules; (c) the merge base — a PR from an old branch is held to old rules; (d) the base that the PR names — its author can write the rules of its own review. The agent (user-delegated) chose (a), on the repo's own base branch, because D-2 names the main branch, and one text for every session is less to keep.
- D-9: (a) permissions and plugins of the base alone — a hook that the repo runs in every session does not run in this one; (b) every key of the base's settings, hooks included — a base hook that names a script then runs the PR's copy of it; (c) no project setting at all — the repo's own denials are lost. For the project servers, each with the settings of (a): (d) the base's file only when the PR changes `.mcp.json`, through a flag — a main checkout on an older commit of the PR still gives the PR's server; (e) no project file — a repo whose Atlassian server stands there gets no verdict; (f) No new mechanism: `--base` of `mcp-config` in `plugins/dev-pipeline/tools/plain-review.sh` always reads the base's file — an operator's edit of a tracked `.mcp.json` is then lost in these sessions, also for a PR that does not touch the file. The agent (user-delegated) chose (a) because D-2 wants the settings of the main branch and nothing of the PR started, and for the servers the build chose (f) because it alone starts no server of the PR and still gives a verdict.
- D-10: (a) the author, with a doubt counted as another person — a PR that a bot opened for the operator is reviewed without its own settings, and the review still happens; (b) every `--review-only` run — the operator's own PRs change, which the ticket rules out. The agent (user-delegated) chose (a) because both doors then follow one rule.
- D-11: (a) the base branch — a plugin that the operator's own PR enables is missing in its blind sessions; (b) the checkout, unless the PR changes the file — the same result for twice the cases. For which branch is the base: (c) `plain-review.sh` finds the repo's own one, for its `run` and for `run.sh` — both review skills are safe, also an older `review-lead`, and so is a main checkout that stands on the PR; (d) a new flag that the skills pass — an older `review-lead` does not pass it and stays open; (e) No new mechanism: `--base` as it is (`plugins/dev-pipeline/skills/review/SKILL.md:179`) — the PR's author picks the servers. The agent (user-delegated) chose (a) because it needs no compare of the PR, and the build chose (c) because it closes every door with no new flag.
- D-12: (a) the base's attributes — a bundle that the base marks binary still gives one line; (b) `--text` on every diff — images and bundles then fill the prompt. The agent (user-delegated) chose (a) because the outsider session already works that way.
- D-13: (a) name the agent files — the session can say that it did not read them; (b) give all three sessions their text — two more sessions then judge what the outsider session and the last review already read. For a document in the plans folder: (c) it counts as a plan — a loose note there gets no line; (d) only `*-plan.md` and `*-ledger.md` count — a plan with a free name, as plan mode writes it, is then named. For a file outside the plans folders with the name of a record: (e) it is shown or named — a record that someone keeps in another folder reaches the blind sessions; (f) it stays out with no line — a PR hides any agent file by its name. For the name of the plans folder: (g) the base's config — a PR that moves the folder shows its new plans to the blind sessions; (h) the PR's config — a PR hides any folder. The agent (user-delegated) chose (a) because the ticket accepts a line, (c) because the ticket wants no line about a plan, and (e) and (g) because the ticket lets no PR hide a change.
- D-14: (a) ignore the case in the lists — two paths that differ only in case are both left out; (b) rely on D-7 alone — the ticket asks that the list itself holds. The agent (user-delegated) chose (a) because it is one word for each path.
- D-15: (a) single quotes and a ban on what they cannot hold — ordinary paths with brackets or spaces still work; (b) no author text in any command — a path could no longer be passed to `git diff`; (c) only letters and digits everywhere — a path such as `app/[id]/page.tsx` could no longer be read; (d) a stop of `code-review.mjs` for a range with a single quote — a new refusal, and no reviewer then runs. The agent (user-delegated) chose (a), in every review command, because a shell runs nothing between single quotes.
- D-16: (a) one sentence in both places that says what to look at — the person looks before the checkout; (b) copy the whole question of `/dev-pipeline:review` — a second long list to keep. The agent (user-delegated) chose (a) because the ticket asks the text to say it, and no new stop.
- D-17: (a) tests for what scripts do — whether a session follows a sentence shows only in use; (b) a model run for each text — CI here makes no model calls. The agent (user-delegated) chose (a) because the repo's rules ask for no test of wording.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: `ticket-text github` marks a comment of an outsider as information, leaves the heading of an owner, a member, a collaborator and the own account unmarked, leaves out a hidden comment, and a body that holds `## Comment by <login>` or `</ticket>` gives no such line; the build prompt and the review prompt hold the shared block, and the review prompt holds the quoting sentence
AC-2: each blind session of `run.sh` and of `plain-review.sh run` starts with user settings alone, with the memory variable off and with a text that holds the base's `CLAUDE.md`, its import, a nested file above a changed file and, with no `CLAUDE.md`, its `AGENTS.md`, and that holds no line which only the PR has; the copy and the diff still hold the PR's files
AC-3: with the main checkout on the PR's branch, the settings of a Jira blind session hold the base's plugins and its switched-off servers, no plugin that only the PR enables, and the untracked local settings of the operator
AC-4: a `--review-only` run on a PR of another author, and on one whose author or own login cannot be read, starts its last session with user settings alone, the base's permissions, plugins and rules, no hook of the repo (the plugin's own permission hook for ticket and design reads stays) and no server of a changed `.mcp.json`, and ends with a verdict
AC-5: the record filter, taken from the skill file and run on a body, prints no character outside the list for a name that holds one, and still gives the record's file name for a plain path, a markdown link, a plain link and a path in backticks
AC-6: a text file that the PR marks as binary stands as text in the diff of each blind session and in the review input, a file that the PR keeps out of exports is in the copy, and a changed agent file that a blind diff leaves out is named in one line, and so is a loose document under `.claude/`, while the record and the plans are not; two paths that differ only in case do not stop the copy
AC-7: a head with `.Claude/settings.json`, `.MCP.json` and `claude.local.md` gives a copy with none of them, on a disk of either kind
AC-8: exempt — one sentence of instruction text in two skills, and no script reads it (D-17)
AC-9: a normal run, and a `--review-only` run on the operator's own PR, start the build and the last review with the same setting sources, MCP options and settings as today, except for the `GIT_ATTR_SOURCE` variable of D-12 in the review's settings

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The ticket text of the blind sessions | decided (D-4) |
| S-2 | The build prompt and the review prompt of `run.sh` | decided (D-5) |
| S-3 | Flags and settings of a blind session | decided (D-7) |
| S-4 | The rules text from the base branch | decided (D-8) |
| S-5 | The last review of another person's PR | decided (D-9) |
| S-6 | The last review of the operator's own PR | decided (D-10) |
| S-7 | The diff and the copy of a blind session | decided (D-12) |
| S-8 | The line on left-out agent files | decided (D-13) |
| S-9 | The list of edited review-policy files | decided (D-14) |
| S-10 | The texts that ask for a checkout | decided (D-16) |
| S-11 | A Jira ticket with no comments or an unread comment | out-of-scope — the sessions say so today, and that stays |
| S-12 | The flags of `plain-review.sh run` that review-lead passes | out-of-scope — no flag changes, so an older or newer review-toolkit still works |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket. Points 5 to 8 joined it on the operator's answer. spec-reviewer: two contradictions and no criteria. Both were settled in the new acceptance criteria. Plan questions: 2 points. Changed: 2 (D-15, D-19). Cold probe: 8 points, all settled in the rows (D-5, D-8, D-9, D-12, D-13, D-15) and in the test intents of AC-1, AC-4, AC-6 and AC-9.

Split: not split. The eight points meet in `plain-review.sh` and `run.sh`, and the impact map gives 11 files that must change and about 25 with the likely ones. That is one build session.

Explore: done. Read `plain-review.sh`, the session, prompt and review-only parts of `run.sh`, the review skills, their suites and intake's stage files. Ran live sessions and git checks in a throwaway repo, which is removed. The ticket matches the outsider rules in two ways, identity and interpreted input, and the questions were answered from the code. The pool was in hand before the snapshot was written, so the tags compare it with the ticket, the operator's answers and the spec review alone.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: comment-identity-trace opus 6 · loader-probe opus 6 · ordinary-work-census opus 6 · every-door-walkthrough opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | comment-identity-trace | An outsider's comment reached twelve blind prompts of one past run (`plain-review.sh:174`) | new | became D-4 |
| F-2 | comment-identity-trace | The render keeps the login and the body, and a body can hold a heading (`plain-review.sh:177`) | already-had | already had — D-4 |
| F-3 | comment-identity-trace | The build and the last review get the association as JSON, and no text uses it (`run.sh:879`, `run.sh:1018`) | new | became D-5 |
| F-4 | comment-identity-trace | On this repo the owner reads `OWNER` and the one stranger reads `NONE` | already-had | already had — D-3 |
| F-5 | comment-identity-trace | No Jira instruction names the writer, and Jira's comment has an account type but no role (`plain-review.sh:179`) | new | became D-6 |
| F-6 | comment-identity-trace | Intake ties a `ticket-sourced` row to a comment and not to its writer (`interviewing-baseline/SKILL.md:75`) | new | became D-5 |
| F-7 | loader-probe | The list of left-out files is matched by exact case (`plain-review.sh:125`) | already-had | already had — D-14 |
| F-8 | loader-probe | A worktree session loads the worktree's settings, and none with user settings alone (`run.sh:406`) | already-had | already had — D-18 |
| F-9 | loader-probe | An added folder is a second way in, and a variable turns its memory files on | new | became D-7 |
| F-10 | loader-probe | Four launch options bring text from outside the folder into a session | already-had | already had — D-7 |
| F-11 | loader-probe | User settings alone keep a folder's own rules out | already-had | already had — D-7 |
| F-12 | loader-probe | The copy keeps `AGENTS.md` and nested files, and the policy list lacks `AGENTS.md` (`run.sh:816`) | new | became D-14 |
| F-13 | ordinary-work-census | The old app account reads `CONTRIBUTOR` on its comments | already-had | already had — D-3 |
| F-14 | ordinary-work-census | A comment that was hidden as spam still reached sessions | already-had | already had — D-4 |
| F-15 | ordinary-work-census | Decision records cite later answers in ticket comments by link | already-had | already had — D-3 |
| F-16 | ordinary-work-census | PRs that change `CLAUDE.md` are ordinary here, and PRs that change settings are rare | not material | not material — the counts change no row, and they were not checked |
| F-17 | ordinary-work-census | Reviews use `CLAUDE.md` as a ground, and the rule stood in the base each time | already-had | already had — D-8. The counts were not checked |
| F-18 | ordinary-work-census | This repo has no fork PR and no PR of a second person | not material | not material — gives no rate for AC-4 |
| F-19 | every-door-walkthrough | `--review-only` reads no PR author, and `/dev-pipeline:review` does (`run.sh:242`) | new | became D-10 |
| F-20 | every-door-walkthrough | The last review starts the worktree's hook and MCP server with no question (`run.sh:406`) | already-had | already had — D-18 |
| F-21 | every-door-walkthrough | The Jira access check also starts a session in the main checkout with project settings (`run.sh:2074`) | new | became D-9 |
| F-22 | every-door-walkthrough | Only `/dev-pipeline:review` asks before a checkout, and nobody can answer in `run.sh` | already-had | already had — D-2, D-16 |
| F-23 | every-door-walkthrough | The head can move during a run, and the author is read once (`run.sh:2428`) | new | became D-9 |
| F-24 | every-door-walkthrough | A refusal of `--review-only` has one slug, and the open choice is the operator's (`run.sh:235`) | already-had | already had — D-2 |
| F-25 | premortem | Some repos have a `CLAUDE.md` that only imports `AGENTS.md` | already-had | already had — D-8 |
| F-26 | premortem | One list cuts both the copy and the diff, so an exclusion would hide the edit (`plain-review.sh:122`) | already-had | already had — D-7, D-12 |
| F-27 | premortem | A test in the session scratchpad gives a false negative | already-had | already had — D-18 |
| F-28 | premortem | A rule by association alone drops the app's comments or admits everybody with a commit | already-had | already had — D-3 |
| F-29 | premortem | The author of a PR and the login of the run can differ for the operator's own PR | new | became D-10 |
| F-30 | premortem | The repo's checks run before the last review session (`run.sh:2403`) | already-had | already had — D-2. Out of scope in the ticket |

### Snapshot

    # Snapshot — #1868

    The blind pool was in hand before this was written. So this holds only what the ticket, the operator's answers, the
    orchestrator's measurements and the spec review state, and no claim that came from the pool alone.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Points 5 to 8 | in, by the operator's answer |
    | D-2 | `--review-only` on another person's PR | review goes on with the settings of the main branch |
    | D-3 | Who decides on a GitHub ticket | OWNER, MEMBER, COLLABORATOR and the account of the lane |
    | D-4 | The comments in the blind sessions' ticket text | others are marked, hidden ones are left out, no comment imitates a heading |
    | D-6 | Jira | every commenter but a service desk customer, when the tool shows that |
    | D-7 | The blind sessions' loading | `--setting-sources user` may be enough, base rules as text |
    | D-8 | Which files are instruction files | CLAUDE.md, AGENTS.md, nested files, imports |
    | D-9 | What the last review keeps | permissions and plugins must be checked, no project hook runs |
    | D-11 | Plugins under Jira | not from a checkout on the PR's branch |
    | D-12 | Hidden changes | each session gets the text or a line, method open |
    | D-14 | The list of left-out files | must hold whatever the case of the letters |
    | D-15 | Author text in commands | the record name filter accepts too much |
    | D-16 | Checkout texts | review-lead and pr-preflight, from the spec review |

    Facts: a blind session obeyed a planted CLAUDE.md line under `$TMPDIR`. The session scratchpad gives a false negative.
    `ticket-text` prints the login alone. The spec review found two clashes: point 6 against the record-blind sessions, and
    points 1 to 3 against "behaves as today".

</details>
