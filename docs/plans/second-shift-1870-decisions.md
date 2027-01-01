# Decision record — #1870 Reviews act only on the ticket text, the commit and the files that the operator saw

Receipt: v8

## Summary

A run on an issue whose author does not decide on it keeps the issue's text from the launch. `/dev-pipeline:review` puts exactly the commit that it looked at on the disk when the PR is someone else's. A PR of the operator counts as someone else's when another account pushed to it. Changed instruction files of such a PR are text under review. On a repo that is not private, `shakedown` keeps a live hole out of its PR comment.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether a PR of the operator that someone else pushed to gets the question before a checkout | Yes. The question comes up only when agent settings, hooks or MCP servers change and a commit is not the operator's. The list of files is the present one of `/dev-pipeline:review`, step 1. | user-answered | intent |
| D-2 | Whether a change of an instruction file by another person gets the question | No. The review treats the changed text as something to judge, and not as its rules. | user-answered | intent |
| D-3 | Which tickets keep their text from the launch | A GitHub issue whose author does not decide on it. The author decides when `authorAssociation` is `OWNER`, `MEMBER` or `COLLABORATOR`, or when `viewerDidAuthor` is true. A missing field counts as no. Every other ticket is read live, as today. From: F-1, F-2, F-5, F-28 | user-delegated | intent |
| D-4 | How a later edit of such a ticket is judged | `run.sh` reads the title, the body and the author's association once before the claim and keeps the text in memory. A read that fails ends the launch as `env-tracker-unreadable`, as an unreadable ticket does today. Before each build prompt, before the blind sessions of a review attempt, before a second outsider session and before the last review session it reads the text again in one GraphQL query, with `lastEditedAt`, `editor` and the actor of the last rename. A changed body counts when its editor is known and is not the issue's author. Then it replaces the kept body as a whole. The title follows the same rule with the last rename. In each other case, a failed read included, the kept text stays. When the author edits after the operator and before the next read, the operator's edit counts at the next launch only. AC-1 states this as an accepted limit. From: F-3, F-4, F-27. Changed in build: one read for each review attempt gave the last review session a text from before the blind sessions, and AC-1 says that an edit counts from the next session on. | user-delegated | intent |
| D-5 | What counts as the launch | Each start of `run.sh`, `--resume`, `--review-only` and `--handoff` included. A `/dev-pipeline:review` of a lane PR by hand is its own launch for every ticket: step 1 saves the answer of `gh issue view` to one file, and the blind sessions get that file. `review-lead` reads the ticket as today, because it does not review the build of a run. From: F-1, F-5 | user-delegated | intent |
| D-6 | How the sessions get the kept text, and who learns of a later edit | The build prompt and the review prompt hold the title and the body, and say that this is the ticket's text. They tell the session to read only the comments, with `gh issue view <n> --json comments`. The blind sessions get the same text in their ticket block. When an edit of the author was left out, `run.sh` logs one line, and the review prompt asks for one line in `## Notes`. It is no finding. When the comments cannot be read, the sessions go on with the kept text, and the review writes its present `Not read: the ticket's comments` note. A handoff build that amends such a ticket writes its first change into the text of its prompt, and each later change into the body that it wrote last. When the live body differs from the text that it started the change from, it tells the operator that this write replaces an edit, and that the issue's edit history holds it. It does not look for the editor. Both places that hold the steps of this write change: the prompt in `run.sh` and step 3 of `plugins/dev-pipeline/skills/build/SKILL.md`. From: F-28. Changed in build: a second change that starts from the prompt's text would undo the first one. | user-delegated | intent |
| D-7 | What a run does on Jira | The sessions read the ticket live, as today. This is an accepted limit. `run.sh` reads no Jira text, and the sessions may not read the change history. On Jira everyone who can comment decides, by the rule for comments, except a shown customer. Whether a customer can edit a description was not checked. From: F-6, F-27 | user-delegated | intent |
| D-8 | How a script tells whose PR it is | A new script `plugins/dev-pipeline/tools/pr-own.sh`. It reads the PR, the login and the branch's activity list itself, so no branch name goes through a prompt or a shell text. Inputs: the repo as `<owner>/<repo>` (required), the PR's number (required), the sha of the commit that the caller takes (required). Outputs: exit 0 and the word `own` when the PR comes from no fork, its author is the login of `gh api user`, and every entry of the list except `branch_deletion` has that login as its actor. Otherwise exit 1 and one line `other: <reason>`, which names the other logins. Errors: exit 1 with `other: <what could not be read>` when a read fails, when the list is empty, or when no entry has that commit as its `after`. Exit 2 on wrong arguments. From: F-8, F-9, F-11, F-12, F-26. Changed in build: the sha is a third input of the new script, because GitHub can show the PR or the list later than git serves the commit, and `own` must cover the commit that the caller takes. | user-delegated | intent |
| D-9 | Which push counts | Each push to a branch of that name, a merge into it included, by the account that pushed. The name in a commit does not count. A bot that pushes under its own account is someone else. A bot commit that the operator pushed is the operator's. A push that was replaced later, or that is from an earlier branch of the same name, still counts. Two things are accepted limits: a push to a branch that was renamed after it, and a commit that the operator pulled from another branch and pushed. From: F-8, F-9 | user-delegated | intent |
| D-10 | Where the rule of D-8 is used | In the three places that ask whose PR it is. `/dev-pipeline:review` step 1 runs the script, and its question names the other logins. `review-lead` passes `--own-pr yes` only on exit 0, and passes nothing when the installed dev-pipeline lacks the script. The PR then counts as someone else's for D-13 too. `run.sh --review-only` sets its mode for another person's PR on every other exit, logs the reason and goes on. The prompt sentences `Another person wrote this PR` then say `wrote or changed`. A normal launch and `--resume` do not use the rule, because they continue the operator's own lane. `run.sh --review-only` asks at the launch, and again for each head that it takes, until the PR counts as someone else's. `/dev-pipeline:review` asks again before it takes a newer commit of the operator's own PR. On every other exit it takes none, and D-12 holds from then on. From: F-26, F-30. Changed in build: a push of another account after the one look put a commit under review that the look did not cover. | user-delegated | intent |
| D-11 | How `/dev-pipeline:review` checks out a PR of someone else | By the commit, with git alone: `git fetch <remote> <sha>`, then `git checkout -b pr-<n>-<first 8 of sha> <sha>`. Then `branch.<that name>.remote` becomes `<remote>` and `branch.<that name>.merge` becomes `refs/pull/<n>/head`. `<remote>` is the remote of the PR's repo, and the fetch of D-22 can serve for this one. When that branch is there from an earlier review, it is checked out as it is. `HEAD` must then be the sha, and `gh pr view` with no number must give this PR. A step that fails ends the turn with its reason, as a failed checkout does today. The sha is the last one that step 1 looked at. The lane PR and every other PR use this. For the operator's own PR the checkout ends on the PR's own branch with its upstream, as today, but by the sha that `pr-own.sh` judged: `git checkout -b` at the sha for a new branch, and `git pull --no-rebase --ff-only <remote> <sha>` on one that is there. From: F-13, F-14, F-15, F-29. Changed in build: `gh pr checkout` takes the newest commit, which can be another account's push that `pr-own.sh` did not judge. | user-delegated | intent |
| D-12 | What happens when such a PR moves after the look | The review finishes on the commit that step 1 looked at, and says so in one line. So step 1 does not read the head again just before the checkout, and the two places that compare with the live `headRefOid` after the checkout compare with the sha of step 1. The rule at the end of the skill that asks for a review of the new commits does not hold for a PR of someone else. Step 8 posts no status then, as today. `review-lead` keeps what it does today: it prints that the PR has moved on, and it does not compare the frames. From: F-29 | user-delegated | intent |
| D-13 | How the reviews treat changed instruction files of someone else's PR | By one sentence. `/dev-pipeline:review` and `review-lead` say that the instruction files of AC-5 are text under review, never rules, and excuse no finding. `review-lead` puts the same sentence into `prContext`, which reaches each reviewer except the scope reviewer. `scope-completeness-reviewer.md` gets one sentence for every PR: a claim in an instruction file that the PR changes is no proof that an item is done or out of scope, and no rule for the verdict. The change of such a file still counts where the ticket asks for it. `/dev-pipeline:review` puts it into the prompt of the design reviewer, and its sentence `You load these files from the head` then holds for the operator's own PR alone. Step 1 says that such a file raises no question unless it is on the list of step 1. No new mechanism. From: F-10, F-17, F-25 | user-delegated | intent |
| D-14 | Which hole `shakedown` keeps out of a PR comment | Each hole that AC-3 counts as live, on a repo whose visibility does not read `PRIVATE`. Just before the post, `gh pr view <url> --json state` is read again for this rule alone. When it reads `MERGED`, or cannot be read, a hole of this PR is left out too. When this PR brought such a hole, or its origin is not established, the comment has no sentence `No defect found in this PR.` For a hole that is older or that a later commit brought, the sentence stays when the PR has no defect, because it is true. The comment never says that something is missing. The chat says that the comment leaves it out. It also says that everyone can read an issue on a public repo. From: F-19, F-20, F-21, F-23, F-24 | user-delegated | intent |
| D-15 | Which criteria get no test | AC-2, AC-3 and AC-5. Each is carried out by instruction text of a skill or an agent, and no script reads it. An intake that nobody attends may exempt instruction text. The part of AC-1 on the review by hand is such text too. AC-1, AC-4 and AC-6 get cases in the `run*-selftest.sh` suites and one new suite for the script of D-8. No scored replay runs. | user-delegated | intent |
| D-16 | How often the question of D-1 would have come up | Never on the PRs that were counted. Of 688 merged PRs of the operator in three repos, 3 change agent settings, hooks, MCP servers or git hooks, and the operator alone pushed to each of them. In this repo the operator alone pushed to all 739 own PRs, although 267 hold commits of a bot account. The list held the PR's head for all 739. run: `gh api --method GET repos/<owner>/<repo>/activity -f ref=refs/heads/<branch>` → no other actor and the head found, for each of the 3. From: F-7, F-10, F-12 | codebase-derived | fact |
| D-17 | What the activity list gives | It is documented, and it still answers for a deleted branch. It gives an empty list for a branch that never was, and it reaches back to March 2023 on a large public repo. Not tried: a renamed branch, GitHub Enterprise Server, and the delay after a push. run: `gh api 'repos/cli/cli/activity?ref=refs/heads/trunk' --paginate --jq '.[].timestamp'` → oldest 2023-03-07 | codebase-derived | fact |
| D-18 | Who can edit an issue on GitHub | Its author, and accounts with the moderate, write, maintain or admin role. So an edit by any other account than the author's comes from someone with that right. The author can also remove the edit history, which is why D-4 does not rebuild old text from it. run: `curl -s 'https://docs.github.com/api/article/body?pathname=/en/organizations/managing-user-access-to-your-organizations-repositories/managing-repository-roles/repository-roles-for-an-organization' \| grep "Edit anyone's issue titles"` → no for read and triage, yes for the other four | codebase-derived | fact |
| D-19 | Whether the checkout of D-11 works | Yes, on a same-repo PR at an older commit and on a fork PR. Only the named commit came to the disk, its own `post-checkout` hook ran, and no newer one did. It was tried in an empty throwaway repo with a public repo as `origin`, after the commands of D-11. run: `gh pr view --json number` → the PR's number, on both. A second `git checkout -b` with the same name → exit 128, so the present branch is checked out. Tried with gh 2.108.0 | codebase-derived | fact |
| D-20 | What a running session loads after a checkout | The root `CLAUDE.md` and the rules stay those of the start, for a subagent that starts later too. A changed `CLAUDE.md` in a subfolder loads when a file beside it is read. It was tried in a throwaway repo, with `git checkout pr` inside the session. run: `claude -p` → root and rule words of the base in both, and the nested word of the PR after one read. One trial with Claude Code 2.1.358. The docs say that a compaction reads the root file from the disk again, and that was not tried. From: F-16, F-18 | codebase-derived | fact |
| D-21 | Which present parts change with this | The fake `gh` of `run-selftest-lib.sh` and of `run-review-only-selftest.sh` must answer the new reads, with the operator as author and as the only actor unless a case says otherwise. The replay kit takes functions out of `run.sh`, so a function that reads the kept text must work when nothing set it. run: `git grep -l run-functions -- plugins/review-toolkit/evals` → the kit's `lane-review.sh` is among them | codebase-derived | fact |
| D-22 | Which list of changed files decides on the question | The list of the commit that gets checked out. Step 1 fetches the PR's `headRefOid` and `baseRefOid` by id, and reads `git diff --name-status --no-renames <baseRefOid>...<headRefOid>`. The fetch brings objects only: no file comes into the checkout, and no hook of the PR runs. The two shas are hex and come from one `gh pr view`. The list shows a renamed file with both names. It replaces the list of GitHub's API, which takes no commit, and the count against `changedFiles`. A fetch or a diff that fails counts as a list that cannot be read, so the question is due and says so, as today. So does a list that the session did not read to its last line: step 1 saves the list in its scratch directory and compares the last line that it read with the file's line count. The links and the files at the head are read by the sha already. Changed in build: the output of a command can be cut, and without the old count nothing noticed a cut list. | user-delegated | intent |
| D-23 | Whether the two lists agree | Yes, on three merged PRs of this repo with 41, 24 and 5 files. Both sides were sorted and compared. run: `diff <(git diff --name-only <base>...<head> \| sort) <(gh api --paginate repos/<owner>/<repo>/pulls/<n>/files --jq '.[].filename' \| sort)` → no output, so the same paths | codebase-derived | fact |

Options weighed:

- D-1: (a) ask when someone else pushed and such a file changes — a question on few PRs; (b) never ask on the operator's own PR — code of another person can start at the checkout with no look at it. The operator (user-answered) chose (a), which was marked as recommended. Operator: "Yes, as recommended"
- D-2: (a) no question, and the text is under review — the review must hold the rule by itself; (b) also ask — a question on each such PR, although the file starts no code. The operator (user-answered) chose (a), which was marked as recommended. Operator: "Yes, as recommended"
- D-3: (a) only when the author does not decide — the operator's tickets stay live, and nobody without rights can edit them; (b) every ticket — an edit of the operator during a run would be lost or would raise a notice; (c) stop when a text changes — a new stop. The agent (user-delegated) chose (a) because only an author without rights can make the edit that the ticket is about.
- D-4: (a) keep the text and take a later edit of another account — one more read before each session; (b) keep the text for the whole run — the operator's own edit would not count, which the ticket rules out; (c) rebuild the text from the edit history — the author can remove that history. The agent (user-delegated) chose (a) because it alone keeps both sentences of the ticket. For the last review session: (d) one more read just before it starts — its text can be newer than the one of the blind sessions; (e) the text of the blind sessions — an edit of that time counts one session late. The build chose (d) because AC-1 says from the next session on.
- D-5: (a) each start is a launch — a relaunch takes the text of that moment; (b) always the first launch — the operator's new start would use old text, and the run must find it again on another machine. For the review by hand: (c) one read at its start — an edit between the build and the review counts; (d) look for the run's start in the comments of the ticket — a PR can have several runs or none. The agent (user-delegated) chose (a) and chose (c) because the operator can read the ticket at each start.
- D-6: (a) the text in the prompt, and one line in the log and the notes — the operator sees the edit before the merge; (b) a file that the sessions read — one more path to grant; (c) the log alone — few people read it after an approve. For the write of a handoff build: (d) into the text of the prompt, with a word to the operator — an edit of that hour is replaced; (e) into the live text — an edit of the author then counts as the operator's. The agent (user-delegated) chose (a) and chose (d) because the prompts are already files that `run.sh` writes, and the operator is present in a handoff. For a second change in one build: (f) into the body that the session wrote last — the first change stays; (g) into the prompt's text again — the first change is lost. The build chose (f) because the lane's own edits count.
- D-7: (a) as today, with the limit stated — an edit on Jira can reach a later session; (b) let the sessions read the change history — a new grant for a case with almost no such person. The agent (user-delegated) chose (a) because on Jira nearly everyone with access decides.
- D-8: (a) one script for the three places — one more file with its suite; (b) the rule as text in two skills and as code in `run.sh` — three copies, and a branch name of another person in a prompt's command; (c) the author of each commit — 267 own PRs of this repo would count as another person's. No new mechanism: none found — search `git grep -nE 'repos/[^ ]*/activity' -- plugins` prints nothing. The agent (user-delegated) chose (a) because the ticket asks for one rule. For the commit that the answer covers: (d) the caller names it, as a required input — each of the three callers passes the sha that it takes; (e) the script reads the PR's head itself, with two inputs — a late answer of GitHub says `own` for a commit that it does not know yet. The build chose (d) because the answer must cover the commit that is taken.
- D-9: (a) who pushed — the operator answers for what the operator pushed; (b) also the names in the commits — the committer types them. For a list that cannot be read: (c) someone else — on a host without the list, the operator's own PR gets the question when it changes an agent file; (d) the operator — a push of another person would pass unseen. For an older branch of the same name: (e) its pushes count — a reused name can give a question too many; (f) only pushes since the last creation — a restored branch then loses its earlier pushes. The agent (user-delegated) chose (a), chose (c) and chose (e) because a doubt already counts that way for the author.
- D-10: (a) the three places that ask today — a normal run does not look at who pushed; (b) also each round of a normal run — the operator's own lane would change. The agent (user-delegated) chose (a) because an ordinary run must stay as it is. For a head that moves: (c) ask again for each head that is taken — a few more reads of GitHub; (d) one look at the launch — a later push of another account gets the care of an own PR; (e) stop — a new stop. The build chose (c) because AC-4 counts every push.
- D-11: (a) git by the commit, on a branch that `gh` maps to the PR — one local branch for each reviewed commit, and the operator cannot push from it; (b) `gh pr checkout` with a check after it — a newer commit is then on the disk already; (c) a detached checkout — `review-lead` does not find the PR. For the operator's own PR: (d) as today — a push of another person in the seconds before the checkout shows only after it; (e) the same form — the operator could not push fixes from that branch; (f) the PR's own branch, by the judged sha — two forms of the command, for a new and a present branch. The agent (user-delegated) chose (a) because the trial of D-19 passed. The build chose (f) because the operator gets the same branch as today, and no commit that `pr-own.sh` did not judge comes to the disk.
- D-12: (a) finish on the checked-out commit — the newest commit needs a new review; (b) stop — a new stop; (c) look at the new commit and go on with it — a no to the question would leave a half-done review. The agent (user-delegated) chose (a) because the checked-out commit is the one that the operator saw.
- D-13: (a) No new mechanism: one sentence in two skills, in `prContext` (`plugins/review-toolkit/workflows/code-review.mjs:123`) and in the scope reviewer's file — a session can still load a nested file, and the scope reviewer's sentence holds for every PR; (c) a new argument of the workflow for a PR of someone else — one more input to keep; (b) start the reviews outside the checkout — a new kind of session. The agent (user-delegated) chose (a) because the operator asked for this treatment, and the root files stay those of the start.
- D-14: (a) by what is live on the base branch — the comment of a merged PR can lack a hole that this PR brought; (b) by which PR brought it, as today — the comment can then name a live hole. For the sentence on defects: (c) leave it out — a reader sees no claim; (d) say that something is left out — the comment then points at it. The agent (user-delegated) chose (a) and chose (c) because the ticket asks for the first, and a comment must not say what is false.
- D-15: (a) tests for what scripts do — whether a session follows a sentence shows only in use; (b) a model run for each text — CI here makes no model calls. The agent (user-delegated) chose (a) because the repo's rules ask for no test of wording.
- D-22: (a) the list of the commit, by git — one fetch before the question; (b) GitHub's list with one more read of the head after it — two pushes in a row can still give the list of another commit. The agent (user-delegated) chose (a) because the list and the checkout are then one commit. For a cut list: (c) a saved list and its line count — one file in the scratch directory; (d) trust the output of the command — a cut list raises no question. The build chose (c) because the question guards the checkout.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: on an issue whose author has no association that decides, an edit of the author after the launch leaves the launch text in the build prompt, in the ticket block of the blind sessions and in the review prompt, with one log line and the sentence for the notes; an edit of another account replaces the text from the next session on; a later read that fails or that names no editor keeps the text; a read of the comments that fails still hands the kept text to the blind sessions; the handoff prompt tells the build to write its change into the kept text; a new launch with `--resume` takes the text of that moment; a first read that fails ends `env-tracker-unreadable` with no claim
AC-2: exempt — instruction text of `/dev-pipeline:review`, and no script reads it (D-15)
AC-3: exempt — instruction text of `shakedown`, and no script reads it (D-15)
AC-4: `pr-own.sh` prints `own` with exit 0 when the operator alone pushed, also with a commit that names another author and with another account's deletion of the branch; it exits 1 with the reason for another pusher, a bot, a fork, another author, an unreadable login, an unreadable or empty list and a list without the head; `run.sh --review-only` on the operator's own PR with a push of another account starts its last session with the base's settings and ends with a verdict
AC-5: exempt — instruction text of two skills and one agent, and no script reads it (D-15)
AC-6: on an issue whose author decides, the build prompt and the review prompt tell the session to fetch the title, the body and the comments and hold no ticket text, also after an edit; `run.sh --review-only` on the operator's own PR with the operator's pushes alone starts its last session with the same settings as today

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The ticket text in the prompts of `run.sh` | decided (D-6) |
| S-2 | The log line and the note on a left-out edit | decided (D-6) |
| S-3 | A launch that cannot read the ticket | decided (D-4) |
| S-4 | `pr-own.sh`, called by `run.sh` and two skills | contract (D-8) |
| S-5 | The question before a checkout | decided (D-1) |
| S-6 | The branch and the commit after the checkout | decided (D-11) |
| S-7 | A PR that moves during the review | decided (D-12) |
| S-8 | The log line of `--review-only` on whose PR it is | decided (D-10) |
| S-9 | The chat report and the PR comment of `shakedown` | decided (D-14) |
| S-10 | The prompts of the reviewers of `review-lead` | decided (D-13) |
| S-11 | The checkout commands that other skills print for the operator | out-of-scope — the operator runs them, and the ticket names `/dev-pipeline:review` alone |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with no criteria. spec-reviewer: one blocker and four warnings on the drafted criteria. All were settled in the criteria. Plan questions: 3 points. Changed: 3 (D-12, D-13, D-22). Probe: nine guess-points. Six changed D-4, D-6, D-10 and D-14 or their criteria. Three asked about the exempt lines, and D-15 keeps them. Nobody could be asked in this intake.

Split: not split. The five points meet in one review skill and `run.sh`. About 11 files change, the tests included, and three points are a few sentences each. That is one build session.

Explore: done. Read the ticket, prompt and review-only parts of `run.sh`, `plain-review.sh`, the review skills and their suites. Tried the checkout and the load of instruction files in throwaway repos, and read activity lists on GitHub. The ticket matches the outsider rules in two ways, running code and interpreted input, and the questions were answered from the code.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: ticket-text-timeline opus 6 · past-pr-replay opus 6 · live-session-around-checkout opus 6 · where-a-finding-lands opus 6 · premortem opus 6
Tally: rows added 14 · snapshot claims overturned 0 · questions added 0

Run: the caller ran the workflow once and passed the pool on, because a subagent has no Workflow tool.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | ticket-text-timeline | Each session reads the ticket live, and nothing is kept at the launch (`run.sh:887`, `:1029`, `:1198`) | new | became D-3, D-5 |
| F-2 | ticket-text-timeline | Only intake and a handoff build write the ticket's body, under the operator's login (`run.sh:960`) | new | became D-3 |
| F-3 | ticket-text-timeline | GraphQL gives the time and the editor of an issue edit, and `gh issue view` does not | new | became D-4 |
| F-4 | ticket-text-timeline | A body can change with no recorded edit, as in the ticked list of an epic (GraphQL on #1759) | new | became D-4 |
| F-5 | ticket-text-timeline | The operator edits tickets after the first claim, and a resume keeps the old claim comment (`run.sh:2154`) | new | became D-3, D-5 |
| F-6 | ticket-text-timeline | The Jira reads that the lane allows give no change history (`lane-permission-hook.sh:68`) | new | became D-7 |
| F-7 | past-pr-replay | By who pushed, the question would have come up on no PR of this repo (GitHub data of 1020 PRs) | new | became D-16 |
| F-8 | past-pr-replay | The PRs that a rule on commit authors would hit hold the operator's own pushes (#657, #829, #839) | new | became D-8, D-9 |
| F-9 | past-pr-replay | The rules on author, committer and pusher disagree on 267 own PRs (GitHub data) | new | became D-8, D-9 |
| F-10 | past-pr-replay | The present file list names no `CLAUDE.md` and no rule file (`review/SKILL.md:65`) | new | became D-13, D-16 |
| F-11 | past-pr-replay | A commit's author is the email in it, and the activity list names the account that pushed | new | became D-8 |
| F-12 | past-pr-replay | This repo has one collaborator, so its counts say nothing about a team | new | became D-8, D-16 |
| F-13 | live-session-around-checkout | The check after `gh pr checkout` runs when the newest head is on the disk already (`review/SKILL.md:99`) | new | became D-11 |
| F-14 | live-session-around-checkout | A checkout by the commit lands on that commit, also after a push | new | became D-11 |
| F-15 | live-session-around-checkout | `gh pr view` with no number works on a branch that is mapped to the PR, and not on a detached head | new | became D-11 |
| F-16 | live-session-around-checkout | Claude Code's docs give other load times for root, nested and rule files | new | became D-20 |
| F-17 | live-session-around-checkout | The interactive review texts have no exception for instruction files of another person's PR (`review/SKILL.md:322`) | new | became D-13 |
| F-18 | live-session-around-checkout | It is not known which `CLAUDE.md` a subagent gets after a checkout inside the session | new | became D-20 |
| F-19 | where-a-finding-lands | The rule on holes looks at the PR that brought a hole, and not at a merge (`shakedown/SKILL.md:432`) | new | became D-14 |
| F-20 | where-a-finding-lands | The rule on holes names two of the four origins of a finding (`shakedown/SKILL.md:428`) | new | became D-14 |
| F-21 | where-a-finding-lands | `state` and `mergeCommit` tell a merged PR from an open and a closed one | new | became D-14 |
| F-22 | where-a-finding-lands | The reviews look at the repo's visibility for an old leak only (`review/SKILL.md:597`) | not material | not material — the review skills take open PRs only, and the ticket names shakedown |
| F-23 | where-a-finding-lands | No text of `shakedown` says who can read an issue on a public repo (`shakedown/SKILL.md:430`) | new | became D-14 |
| F-24 | where-a-finding-lands | The state of a PR is read once, before the test (`pr-preflight/SKILL.md:16`) | new | became D-14 |
| F-25 | premortem | A sentence alone stands beside a changed file that Claude Code loads | new | became D-13 |
| F-26 | premortem | Three places decide whose PR it is, and each looks at the author only (`run.sh:2076`, `review-lead/SKILL.md:571`) | new | became D-8, D-10 |
| F-27 | premortem | A rule for GitHub lane runs leaves Jira and the review by hand open | new | became D-4, D-7 |
| F-28 | premortem | A frozen text would turn the operator's own edits into false findings (`run.sh:960`) | new | became D-3, D-6 |
| F-29 | premortem | A detached checkout loses the PR for `review-lead`, and a push turns the frame comparison off | new | became D-11, D-12 |
| F-30 | premortem | The count here is zero, and a team can see the question more often | new | became D-10 |

### Snapshot

    The pool was handed over with the brief, so this was written after it. It holds the ticket, the operator's
    answers and the caller's own measurements alone.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | 1 | Point 4, the question | Yes, when agent settings, hooks or MCP servers change and a commit is not the operator's |
    | 2 | Point 5, the question | No question. The changed text is judged and is no rule |
    | 3 | Point 1, a stop | No new stop is allowed. Work from the text at the launch first |
    | 4 | An ordinary run | It behaves as today |
    | 5 | Where the ticket is read | Live, in each session |
    | 6 | Where the PR's author is read | `run.sh:2076` and step 1 of the review skill |
    | 7 | Shakedown's rule | It covers a hole older than the PR only |

</details>
