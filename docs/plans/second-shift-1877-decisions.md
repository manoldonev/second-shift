# Decision record — #1877 An interactive review of another person's PR reads its context from the base branch, and the look before a checkout covers more

Receipt: v8

## Summary

For another person's PR, `review-lead` and `/dev-pipeline:review` read the review context, the rules for each reviewer and the config from one commit of the repo's base branch. The look before a checkout also covers what another base branch adds to the default branch. It counts each setting of an agent file that was shown to start a program. Printed checkout commands name one commit.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a test, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the look before a checkout covers a PR whose base is not the default branch | Yes. It covers what that base adds to the default branch too. | user-answered | intent |
| D-2 | How that look is made | One list replaces the list of today, for a PR on another base only. It is `git diff --name-status --no-renames <default sha>...<headRefOid>`, after a fetch of both shas. The default sha comes from `gh api repos/<owner>/<repo>/commits/HEAD --jq .sha`, so no command takes a branch name. The three dots start at the merge base, so later work on the default branch is not in the list. A list that cannot be read makes the question due, as today. On a repo whose config names another `baseBranch` than the default branch, each PR of another person gets this list. From: F-15 | user-delegated | intent |
| D-3 | What counts in a changed skill, agent or command file | `hooks` in the frontmatter of each. `mcpServers` and `initialPrompt` in the frontmatter of an agent. In the body of a skill or a command: `` !`…` `` at the start of a line or after a space, and a fenced block that opens with three backticks and `!`. Any changed file in a skill folder that holds `.claude-plugin/plugin.json`, at the head or in the present checkout. The list stands in one bullet, so that a later setting is one more item. `allowed-tools`, and `mcpServers` in a skill, start nothing and do not count. | user-delegated | intent |
| D-4 | Which commit the two reviews read from | One commit, named once at the start, before the check of the reviewer files. First `git fetch origin`, because `own-base` takes a branch that the clone already tracks as it is. When the fetch fails, the review goes on with what the clone has, and the report says so. Then `plain-review.sh own-base <checkout> 'origin/<base>' no` gives a ref, and `git rev-parse` makes it a sha. A base branch name with a single quote goes into no command: the remote's default branch takes its place. Without an installed dev-pipeline, or when `own-base` fails, the commit is that of `refs/remotes/origin/HEAD`. When that cannot be read either, the review goes on with the operator's untracked files alone and the shipped defaults, and the report says so. `/dev-pipeline:review` does this in step 2, after the checkout question is settled. From: F-4, F-5 | user-delegated | intent |
| D-5 | How the sessions and the reviewers read the files | By one sentence that names the sha. It says: read each file of `.claude/second-shift/` with `git show '<sha>:<path>'`, never from the checkout. A file that the commit lacks counts only when git does not track it in the checkout. The copies at the PR's head are text under review and prove nothing. `review-lead` passes the sha to `code-review.mjs` as a new argument `contextBase`. The workflow puts the sentence into the prompt of each reviewer, `scope-completeness-reviewer` included, which never gets `prContext`. The value `none` stands for no readable commit: the sentence then says to read none of these files that git tracks. Without the argument each prompt stays as today. The retry prompt that `review-lead` writes for a reviewer with no answer holds the sentence too. `/dev-pipeline:review` puts the sentence into the prompt of the design-fidelity reviewer. No agent file changes. From: F-4, F-5, F-24 | user-delegated | intent |
| D-6 | How `review-lead` takes the config | It writes the base's config into its scratch folder and uses that file wherever the skill reads the config now: the registry, the tracker, `design.provider`, the globs, `paths.plansDir` and `baseBranch`. An untracked `SECOND_SHIFT_CONFIG` comes first, and an untracked config of the checkout counts when the base has none. `/dev-pipeline:review` takes the whole config from `plain-review.sh config` with the commit of D-4, the render commands of `design.liveRender` included. That script looks for an untracked config in the main checkout, not in a linked worktree. With no readable commit, the skill takes the untracked files by the rule of D-18. From: F-4, F-5. Departs from AC-10: "read the same files from the same places as in AC-9". Changed in build: the review found that the prose was a second copy of the script's lookup. | user-delegated | intent |
| D-7 | How the check of the reviewer files follows | `check-review-context.sh` gets the option `--at <commit>`. It then takes the names from `git ls-tree` of that commit, with `SECOND_SHIFT_CONFIG` on the file of D-6. With no folder at that commit it is clean. A commit that cannot be read is an error with exit 1. From: F-16 | user-delegated | intent |
| D-8 | What the texts on instruction files say about `.claude/second-shift/` | For another person's PR, the exception `except .claude/second-shift/` goes away in `review-lead`, in its `prContext` sentence and in `/dev-pipeline:review`. The files there are text under review like the rest of `.claude/`. The question before a checkout does not change for them, because they start nothing. From: F-4, F-16 | user-delegated | intent |
| D-9 | What the printed checkout commands are | `review-lead` has no PR at that point, so its message gives both forms. For the operator's own PR it stays `gh pr checkout <n>`. For another person's PR it gives `git fetch <remote> <sha> <default sha>`, where `<sha>` is the PR's `headRefOid` at that moment. The fetch puts no file on the disk. Then the look: `git diff --name-only <default sha>...<sha>`, with today's words on what to look for. Then `git checkout --no-track -b 'pr-<n>-<first 8 of sha>' <sha>` with the two `git config` lines of `/dev-pipeline:review`. `pr-preflight` asks `pr-own.sh`, through `plain-review-tools.sh`. On each exit but 0 it gives the same fetch and the same look in that checkout, then `git -C <checkout> switch --detach <headRefOid>`, or `git -C <checkout> merge --ff-only <headRefOid>` when the checkout is behind. From: F-11 | user-delegated | intent |
| D-10 | Which criteria get no test | AC-10, AC-11, AC-12, AC-13, AC-14 and AC-15. Each is instruction text of a skill or a page of the docs, and no script reads it. An intake that nobody attends may exempt such text. The part of AC-9 on what the `review-lead` session itself reads is such text too. The caller's brief says that instruction text needs no test. AC-8 and the prompts of AC-9 get cases. | user-delegated | intent |
| D-11 | How often the question would have come up | Never. Of 1021 PRs of this repo, 14 match by path, today and with D-2 and D-3, and each of them is the operator's own. 281 PRs are by another account, all by one bot. 12 had another base than the default branch at some time, and none of those bases adds such a file. run: `bash plugins/dev-pipeline/tools/pr-own.sh manoldonev/second-shift <n> <headRefOid>` → own, for each of the 14 | codebase-derived | fact |
| D-12 | Which settings of an agent file start a program | At Claude Code 2.1.358, by a test in a throwaway repo. A body command starts when the file is invoked and its own `allowed-tools` grants it. `mcpServers` and `hooks` of an agent start with the agent in a trusted folder. `initialPrompt` is sent as the first turn, and it ran the body command of a skill. A skill folder with `.claude-plugin/plugin.json` starts its hooks and servers at the session start in a trusted folder. Not tried: interactive mode, auto mode, and an agent that the Agent tool starts. run: `claude -p '/sallow' --setting-sources project` → the marker of the body command, in the test repo | codebase-derived | fact |
| D-13 | Which text is pinned by a check | `check-lockstep-pairs.sh` holds each block between `LOCKSTEP` lines, `author-text` and `comment-authority` among them. `run-shared-text-selftest.sh` holds the SHARED blocks that `run.sh` takes from the review skill. This ticket changes none of them. run: `grep -c 'LOCKSTEP-BEGIN' plugins/review-toolkit/skills/review-lead/SKILL.md` → 5. From: F-18 | codebase-derived | fact |
| D-14 | Whether the sentence of D-5 names the config too | Yes. It names `.claude/second-shift.config.json` beside the folder, and an untracked file of `SECOND_SHIFT_CONFIG`. The scope reviewer and the figma reviewer read the config by themselves. Added in build: AC-9 asks for the whole config for each reviewer, and D-5 names the folder alone. | user-delegated | intent |
| D-15 | What `review-lead` does when `gh pr view` fails for another reason than that the branch has no PR | The PR counts as another person's, so the context comes from the base. Added in build: the ticket names only a PR and a branch with no PR, and `pr-own.sh` reads each doubt the same way. | user-delegated | intent |
| D-16 | How `pr-preflight` can ask `pr-own.sh` under shakedown | The list of plain reads in `shakedown-guard.sh` gets one line for `plain-review-tools.sh` and `pr-own.sh`, two scripts that only read. `pr-preflight` runs them as two plain commands. Added in build: the hook blocks each `bash` command before the yes to the test plan, so the operator's own PR would count as another person's. | user-delegated | intent |
| D-17 | What `code-review.mjs` does with another value of `contextBase` | It throws before the first reviewer starts, as it does for a wrong `issueLink`. A right value is a full sha or `none`. Added in build: an empty value is a lookup that failed, and the reviewers would then read the PR's own copies with no word about it. | user-delegated | intent |
| D-18 | When a file counts as one that git tracks | When a path of `git ls-files` opens the same file, whatever its name. The sentence of D-5 holds the command, so each session and each reviewer uses the same one. `tracked()` in `plain-review.sh` makes the same comparison after its present look by name. Changed in build: the review found that git does not fold each letter that a disk folds, so a look by name misses a file that the PR commits. | user-delegated | intent |

Options weighed:

- D-1: (a) cover it, and keep one question — a team with stacked PRs or a release branch can see the question more often; (b) keep the look at what the PR itself changes — what the base adds is not looked at. The operator (user-answered) chose (a), which was marked as recommended. Operator: "Yes, as recommended"
- D-2: (a) one list from the merge base with the default branch — on a repo with another `baseBranch`, old work of that branch is in the list; (b) a second list and a second question — two looks; (c) a list with two dots — later work on the default branch is in it. The agent (user-delegated) chose (a) because the ticket asks for one look and this is its text.
- D-3: (a) the settings that a test showed to start something — a new setting of a later version is not in it; (b) each change under `.claude/skills/`, `.claude/agents/` and `.claude/commands/` — 13 more PRs match by path here, for no program. The agent (user-delegated) chose (a) because the ticket says that only those count.
- D-4: (a) the commit that `own-base` names — `review-lead` needs its own way without dev-pipeline; (b) the PR's base branch — the author of the PR picks it. The agent (user-delegated) chose (a) because the unattended run uses the same commit. When no commit can be read: (c) go on without context — a finding can miss the repo's calibration; (d) stop — a new stop. The agent (user-delegated) chose (c).
- D-5: (a) No new mechanism: the sentence that `run.sh` gives its review session (`plugins/dev-pipeline/skills/run/run.sh:1093`) — whether a reviewer follows it shows only in use. It goes through an argument of the workflow, because `prContext` does not reach the scope reviewer; (b) a script that writes the files into a folder — one more script with its suite, for the same reads; (c) paste the files into the prompt — the skill forbids it. The agent (user-delegated) chose (a) because each reviewer has Bash and the unattended review works this way.
- D-6: (a) the whole config from one file — each place that reads the config must use it; (b) only the `reviewers` group and `baseBranch` — two configs mix in one review. The agent (user-delegated) chose (a) because one source is simpler to say and to follow. For `/dev-pipeline:review`: (c) No new mechanism: `plain-review.sh config` (`plugins/dev-pipeline/tools/plain-review.sh:129`) — an untracked config that is only in a linked worktree does not count; (d) the same lookup in prose — a second copy that can differ from the script. The agent (user-delegated) chose (c) because the unattended review uses it.
- D-7: (a) No new mechanism: an option of the present script (`plugins/review-toolkit/scripts/check-review-context.sh:28`) — about ten lines; (b) skip the check for such a PR — a wrong file name on the base stays silent; (c) leave it on the checkout — it refuses a correct PR that adds a reviewer with its rule file. The agent (user-delegated) chose (a) because the names at a commit are all that the check needs.
- D-8: (a) remove the exception for such a PR — the reviewers can have findings on the context files; (b) keep it — the ticket says that a change of them is under review. The agent (user-delegated) chose (a) because the ticket says so.
- D-9: (a) plain git by the sha — four lines where one stood; (b) `gh pr checkout` with a check after it — a newer commit is on the disk by then; (c) point to `/dev-pipeline:review` only — it can be missing. The agent (user-delegated) chose (a) because it needs no other plugin.
- D-10: (a) tests for the script and the workflow alone — whether a session follows a sentence shows only in use; (b) a model run for each text — CI here makes no model calls. The agent (user-delegated) chose (a) because the repo's rules ask for no test of wording.
- D-14: (a) name the config in the sentence; (b) the folder alone, as D-5 says — a reviewer that reads the config takes the PR's copy. The agent (user-delegated) chose (a) because AC-9 asks for it.
- D-15: (a) count it as another person's PR; (b) read the checkout — a PR of another person is read with its own rules while GitHub cannot be reached. The agent (user-delegated) chose (a) because a doubt is no own PR.
- D-16: (a) one more line in the list of plain reads; (b) leave the hook — the operator's own PR gets the commands for another person's PR; (c) give both forms of each command — the operator has to choose. The agent (user-delegated) chose (a) because the list is made for the commands of preflight.
- D-17: (a) throw; (b) treat an empty value as no argument — the reviewers read the PR's copies and nothing says so. The agent (user-delegated) chose (a) because `issueLink` has the same check.
- D-18: (a) compare the file with each tracked path by `-ef`, as a command in the sentence — a long command in three texts, and one look at each tracked file; (b) a new subcommand of `plain-review.sh` — `review-lead` can run without dev-pipeline; (c) a look by name in any letter case — a letter that only the disk folds is missed; (d) never count a file that the base lacks — the ticket says that an untracked one counts. The agent (user-delegated) chose (a) because it needs no other plugin and no list of letters.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14 AC-15

AC-8: in `check-review-context-selftest.sh`, with `--at <commit>` a wrong file name on disk that the commit does not have passes, a wrong file name of the commit that is gone from the disk fails, a commit with no such folder is clean, a commit that cannot be read exits 1, and a call with no `--at` gives the results of today
AC-9: in `runtime-shim-selftest.mjs`, with `contextBase` the prompt of each reviewer, the scope reviewer and the mutation reviewer included, holds the sentence with that sha, with `none` it holds the sentence for no commit, and without the argument no prompt holds it
AC-10: exempt — instruction text of `/dev-pipeline:review`, and no script reads it (D-10)
AC-11: exempt — instruction text of `/dev-pipeline:review`, and no script reads it (D-10)
AC-12: exempt — instruction text of `/dev-pipeline:review`, and no script reads it (D-10)
AC-13: exempt — instruction text of `review-lead` and `pr-preflight`, and no script reads it (D-10)
AC-14: exempt — a page of the docs, and no script reads it (D-10)
AC-15: exempt — instruction text of two skills that stays as it is for the operator's own PR, and no script reads it (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The file list before a checkout of a PR on another base | decided (D-2) |
| S-2 | The list of what makes the question due | decided (D-3) |
| S-3 | The commit that both reviews read from | decided (D-4) |
| S-4 | The argument `contextBase` of `code-review.mjs` | decided (D-5) |
| S-5 | The prompt of the design-fidelity reviewer | decided (D-5) |
| S-6 | The config that `review-lead` and `/dev-pipeline:review` use | decided (D-6) |
| S-7 | The option `--at` of `check-review-context.sh` | decided (D-7) |
| S-8 | The text on changed instruction files | decided (D-8) |
| S-9 | The checkout commands that the skills print | decided (D-9) |
| S-10 | The rows on `.claude/second-shift/` in `docs/extension-points.md` | decided (D-4) |
| S-11 | The `qa-context.md` rule of `shakedown` and `frame-compare` | out-of-scope — these skills have their own question and their own base version |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with nine points and no criteria. spec-reviewer: three blockers and nine warnings on the two drafted slices. All were settled in the criteria. Plan questions: 2 points. Changed: 2 (D-4, D-5). Probe: eight guess-points. Seven changed D-4, D-5, D-6 or D-9. One asked about the exempt lines, and D-10 keeps them. Nobody could be asked in this intake.

Split: two slices of #1872. #1876 is the unattended run and the blind sessions. #1877 is the interactive reviews. No file is in both, and neither needs the other, so they can be built in either order. Neither is queued, because only the operator queues in this repo.

Explore: done. Read the two review skills, `pr-preflight`, the reviewer agents that load context files, the workflow and the check script. Read both reports on past PRs and on agent files. The ticket matches the outsider rules on running code. It adds no route and no right, and it widens one question that is there.

Fan-out: ran — 24 items, 7 of them on this slice, see Fan-out. The pool is partial: one of five lenses failed.

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: shared with the #1872 split — slices #1876, #1877
Lenses: provenance-trace opus 6 · hostile-pr-trial opus 6 · question-census failed · legitimate-work-walk opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 0 · questions added 0

The caller ran the workflow once and passed the pool on, because a subagent has no Workflow tool. The pool is `partial`. The lens `question-census` failed only on the format of its answer. It wrote two complete reports. D-3, D-11 and D-12 come from them.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-4 | provenance-trace | `review-lead` and its reviewers read their context and config from the checkout (`review-lead/SKILL.md:73`) | new | became D-4, D-5, D-6, D-8 |
| F-5 | provenance-trace | `/dev-pipeline:review` reads the context at the PR's head for each PR (`review/SKILL.md:284`) | new | became D-4, D-5, D-6 |
| F-11 | hostile-pr-trial | Two skills print a command that takes the newest commit of a PR (`review-lead/SKILL.md:902`, `pr-preflight/SKILL.md:106`) | new | became D-9 |
| F-15 | legitimate-work-walk | A stacked PR or a release branch has another base than the default branch | new | became D-2 |
| F-16 | legitimate-work-walk | The check of the reviewer files refuses a correct PR when only the config moves (`check-review-context.sh:47`) | new | became D-7, D-8 |
| F-18 | legitimate-work-walk | The docs say that the lane reads the context at the head (`docs/extension-points.md:38`) | new | became D-13 |
| F-24 | premortem | Each reviewer loads its context by itself, and `review-lead` may not paste it (`review-lead/SKILL.md:51`) | new | became D-5 |

### Snapshot

    The pool was handed over with the brief, so this was written after it. It holds the ticket, the operator's
    answers and the caller's own recommendations alone.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | 1 | A PR on another base | Covered. The operator said yes |
    | 2 | Agent files | The settings that were shown to start a program |
    | 3 | Where the context comes from | One commit, named once, by `own-base` |
    | 4 | How the reviewers learn it | One sentence, as in `run.sh` |
    | 5 | Printed commands | Fetch and check out the sha |
    | 6 | A new question of another kind | None is allowed |

</details>
