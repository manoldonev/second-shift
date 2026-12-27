# Decision record — #1791 The GitHub release page is long, repeats each change and hides what to do

Receipt: v8

## Summary

The script that writes the GitHub release page gives a short page: what to do, how to upgrade, what is new, and each change once. A `Migration:` text gets one fixed form, so the script can put it in a table. The check on a pull request refuses a `Migration:` text in another form. The docs and `CLAUDE.md` show the new form.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Text form of a `Migration:` line | `Migration: if you <case> -> <action>`. The `if` can have a capital letter. The separator is the first ` -> `. The text after `Migration:` has at most 200 characters. `Migration: none` stays, in any case, with or without one period. The table prints the case without `if you`. | user-delegated | intent |
| D-2 | How the text of one commit is read | A `Changelog:` line opens a block, and indented lines continue it. Join the lines of a block with one space. Split the joined text at each `Migration:` that follows a space. The first part is the entry text. Each other part is one migration. So a wrapped line is legal, each case has its own `Migration:`, and `Migration: none.` in the middle of a line passes. A commit with several blocks gives the migrations of all its blocks. A `Migration:` directly after a backtick is prose. | user-delegated | intent |
| D-3 | What the pull request check refuses | It reads every commit from the merge base to the head, as today, and only when the pull request changes `plugins/**`. Inputs: `<base-ref>` (required). Outputs: exit 0 when a `Changelog:` line is present and each migration has the form of D-1 or is `none`. Errors: exit 1 when no `Changelog:` line is present, as today. Exit 1 when a migration has another form, is empty or is longer than 200 characters. Exit 1 when a line outside a block starts with `Migration:` and its text is not `none`. Exit 2 on a usage error, as today. The message shows each refused text, a correct example and the repair. The repair is `git commit --amend` for the last commit and a reword for an older one. | user-delegated | intent |
| D-4 | Old-form migrations and `BREAKING CHANGE:` footers on the page | They stand under the table as bullets with their PR number, after the line `Read these notes too:`. The whole text is printed on one line. A footer is printed only when its commit has no migration, `none` aside. A footer also ends at a line that starts another trailer, such as `Co-Authored-By:`. `Nothing to do.` stands there only when there is no row and no bullet. A migration never makes the script fail. | user-delegated | intent |
| D-5 | Source of the points under What is new | The first sentence of the first entry text of a commit that is not `none`, with the PR number. A sentence ends at the first `.`, `!` or `?` that a space follows. A commit with only `Changelog: none`, or with no trailer, is left out. A later block of the same commit gives no point. With no point, the section says `Nothing that a user notices.` | user-delegated | intent |
| D-6 | Form of All changes | One line for each commit that touches a plugin, in commit order, in a closed `<details>` block whose summary gives the count. The line is the commit subject without its type, its scope and its `(#n)`. Then come `**(breaking)**` for a major commit and `(#n)`, which GitHub links. The heading for each plugin goes, the `removed` heading included. | user-delegated | intent |
| D-7 | Clean-up of a text that goes on the page | The first letter becomes a capital when the first word has only the letters a to z. So `config-lint` keeps its form. A case in the table keeps its small letter, because it continues `If you…`. A pipe character in a table cell is printed as `\|`. Outside the table it stays as it is. A `<` outside backticks is printed as `&lt;`, because GitHub drops an unknown tag such as `<issue>`. Two equal table rows are printed once. Changed in build: outside a table, GitHub shows the backslash of a `\|` that stands in backticks. | user-delegated | intent |
| D-8 | Release PR body | It shows the same What to do part as the page, from the same text, under `## What to do (preview)`. The checklist line that names What-breaks and the entries of each plugin is corrected. The list of commits without a trailer stays. | user-delegated | intent |
| D-9 | Upgrade part | Two bullets with the text of the model page. The first is for a repo that follows `stable`: nothing to do, and `/reload-plugins` for an open session. The second is for a repo that pins a release: the `ref` in the settings and `.claude/second-shift.lock.json` in one PR, then the marketplace update and a reinstall. The version comes from the script. | user-delegated | intent |
| D-10 | Where the reader of the trailer text lives | One bash file, `scripts/changelog-lib.sh`, that `derive-release.sh` and `check-changelog-trailer.sh` both source. It replaces `extract_trailers` and the awk block for migrations. The `changelog` field of the `manifest` mode becomes the list of entry texts. Only the selftest reads that field. | user-delegated | intent |
| D-11 | Parts of the model page that the script does not write | The opening paragraph, the list `You can delete` and the link to the migration notes were written by hand. The ticket's four parts do not name them. A file or a key that can be deleted is an ordinary table row. | user-delegated | intent |
| D-12 | Tests | Extend `scripts/derive-release-selftest.sh` and `scripts/check-changelog-trailer-selftest.sh`. The cases cover: a row, a wrapped row, two rows, two blocks in one commit, equal rows, a pipe and a `<` in a cell, an old-form text, a footer with and without a row, `Nothing to do.`, a change that touches two plugins and is printed once, a title without verb and scope, the breaking mark, a commit that is left out of What is new, and the same What to do part in the PR body. For the check: a good row, `none`, another form, a text that is too long, and a line outside a block. Cases on removed output go. | user-delegated | intent |
| D-13 | Commits with the old form after v21.0.0 | None on main today, so D-4 serves only a merge that comes before this change. run: `git rev-list --count v21.0.0..origin/main` → 0 | codebase-derived | fact |
| D-14 | Sessions that write trailers | Lane builds and interactive sessions. Both learn the form only from `CLAUDE.md` and from the message of the check. No prompt or skill of dev-pipeline names the trailer, so no prompt changes. run: `git grep -n Changelog -- plugins/dev-pipeline/skills \| wc -l` → 0 | codebase-derived | fact |
| D-15 | Consumer repos | Not affected. The two scripts and the check are not shipped in a plugin. run: `git grep -lE 'derive-release\|changelog-trailer' -- plugins \| wc -l` → 0 | codebase-derived | fact |
| D-16 | Squash body | It holds the messages of all commits of the PR, so one commit on main can hold several blocks. run: `gh api repos/manoldonev/second-shift --jq .squash_merge_commit_message` → COMMIT_MESSAGES | codebase-derived | fact |
| D-17 | Docs that change with the script | `docs/releasing.md` (steps 1, 2 and 4 and the row of the check in the Gates table), the example in `CLAUDE.md`, and the header comments of both scripts and of `release-publish.yml`. The `CLAUDE.md` example shows one real row, and the text beside it says that `Migration: none` stays. run: `git grep -lE 'What.breaks\|Migration: none' -- docs/releasing.md CLAUDE.md .github` → all three places state the old form | codebase-derived | fact |
| D-19 | An indented `Migration:` line outside a block | The check of D-3 refuses it too, unless its text is `none`. Added in build: a blank line above an indented `Migration:` ends the block, and the page would lose the instruction without a word. | user-delegated | intent |
| D-20 | Which line ends a footer (D-4) | `Changelog:`, `Migration:`, another `BREAKING CHANGE:`, or a name that starts with a capital and holds a hyphen, such as `Co-Authored-By:`. Added in build: a wrapped footer line can start with `config-lint:` or `Note:`, and cutting there loses an instruction. | user-delegated | intent |
| D-18 | When a build sees a bad trailer | Before it pushes. `commands.second-shift.lint` in `.claude/second-shift.config.json` also runs `bash scripts/check-changelog-trailer.sh origin/main`, after the present two commands. `CLAUDE.md` says in one sentence to run it after the commit and before the push. The CI step stays. | user-delegated | intent |

Options weighed:

- D-1: (a) `if you <case> -> <action>` — it reads as a sentence in `git log`, fits the table header and refuses free prose; (b) `<case>: <action>` — shorter, but a case or an action often holds a colon; (c) two labels, `If:` and `Do:` — clear, but two lines for each case and more parsing. The agent (user-delegated) chose (a) because the separator is not in normal prose. The longest row of the model page has 181 characters in this form, so 200 is enough.
- D-2: (a) join a block and split it at `Migration:` — wrapped commit text works, and one rule covers all positions; (b) one physical line for each case — less to explain, but a session that wraps its commit text gets a red check. The agent (user-delegated) chose (a) because a red check on a pushed commit is costly to repair.
- D-3: (a) check every commit of the PR — each text that reaches the page is right, but a bad older commit needs a reword; (b) check only the newest trailer — easy to repair, but a bad older text still reaches the page; (c) also refuse a breaking commit without a row — a stricter gate that the ticket does not ask for. The agent (user-delegated) chose (a) because the squash keeps every commit message.
- D-4: (a) bullets under the table — the text stays whole, and nobody has to guess a case; (b) table rows with an empty case — one shape, but long text in a cell; (c) no output for old text — less code, but the ticket asks for it. The agent (user-delegated) chose (a) because it loses no instruction.
- D-5: (a) the first sentence of the first entry — no new rule for writers, and at most 176 characters on the 17 changes of v21.0.0; (b) the PR title — it repeats All changes; (c) a length limit on the entry text in the check — a new gate that the ticket does not ask for. The agent (user-delegated) chose (a) because it needs no gate and no model.
- D-6: (a) titles only, one list — each change once; (b) titles in a list for each plugin — a change that touches several plugins repeats. The agent (user-delegated) chose (a) because the ticket asks for each change once.
- D-7: (a) clean the text when the script prints it, and escape a pipe only in a table cell — old text is safe too, and a bullet shows no backslash; (b) escape a pipe everywhere — one rule, but a bullet with a pipe in backticks shows the backslash; (c) let the check refuse a pipe and a `<` — more refusals, and old text stays unsafe. The build chose (a) because only a table cell ends at a pipe.
- D-8: (a) the same What to do part in both places — one text; (b) the full page in the PR body — longer than the ticket asks for. The agent (user-delegated) chose (a) because the ticket asks for the same table.
- D-9: (a) the two bullets of the model page — the page that replaced the old one uses that text; (b) keep the present recipe with its code block — longer. The agent (user-delegated) chose (a) because the ticket asks for one line for each kind of repo.
- D-10: (a) one sourced file — the check and the page cannot disagree; (b) a new mode of `derive-release.sh` that the check calls — no new file, but the check then depends on a script that needs a release tag; (c) a second copy of the awk in the check — the two copies can drift. The agent (user-delegated) chose (a) because two callers need the same reading. No new mechanism: none found — search `git grep -l 'Changelog:' -- scripts tools`, which gives only these two scripts and selftests.
- D-11: (a) leave the hand-written parts out — the page has the four parts of the ticket; (b) a second form for things to delete — more grammar and more code. The agent (user-delegated) chose (a) because a table row can say the same.
- D-12: (a) extend the two present suites — they already build a git repo with a tag; (b) a new suite for the shared file — a second harness for the same behavior. The agent (user-delegated) chose (a) because the present suites run the real scripts.
- D-18: (a) the lint command of this repo runs the check too — a session can still amend a commit that is not pushed; (b) CI alone, as today — a bad text shows after the push, and an unattended run can then not reword an older commit. The agent (user-delegated) chose (a) because it prevents a run that stays red.
- D-19: (a) refuse the indented line too — no instruction is lost, but an indented sample in a commit body is refused; (b) refuse only a line at the left margin — fewer refusals, but the common slip passes. The build chose (a) because a refusal before the push is cheap.
- D-20: (a) a capital and a hyphen — keeps wrapped text, but a trailer such as `Refs:` stays in the bullet; (b) each `word:` line — shorter bullets, but wrapped text can be cut. The build chose (a) because an extra word is better than a lost instruction.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has no AC block. D-12 names the cases.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | What to do table and the old-form bullets | decided (D-4) |
| S-2 | What to do with no row and no bullet | decided (D-4) |
| S-3 | Upgrade part of the page | decided (D-9) |
| S-4 | What is new, also with no point | decided (D-5) |
| S-5 | All changes list | decided (D-6) |
| S-6 | Release PR body | decided (D-8) |
| S-7 | Exit codes and message of `check-changelog-trailer.sh` | contract (D-3) |
| S-8 | `manifest` mode of `derive-release.sh` | decided (D-10) |
| S-10 | The lint command of this repo | decided (D-18) |
| S-9 | Pages of older releases | out-of-scope — the ticket excludes them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not ready, with one blocker and nine gaps. D-5 settles the blocker, the source of What is new. D-1 to D-12 settle the gaps. No probe, because the ticket has no AC block.

Split: not split. The work fits one PR and one build session.

Explore: done. Read both scripts, their selftests, the three workflows, the docs and the build prompt. A prototype on the 17 changes of v21.0.0 gave a page of 61 lines in place of 566.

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
