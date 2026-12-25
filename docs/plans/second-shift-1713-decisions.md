# Decision record — #1713 A base branch other than the default leaves merged tickets open, and a single-branch clone reads as diverged

Receipt: v7

## Summary

A run whose base is not the default branch now says on its GitHub ticket that the merge does not close the ticket. The docs of `baseBranch` say the same. A run in a clone whose fetch setting does not cover the lane's branch or the base stops before the claim. Its message gives the one git command that fixes the clone.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | AC-2: stop before the claim, or fetch without the setting | Stop before the claim. A named fetch would have to change at each place that reads `origin/<branch>`, and the sessions run their own git commands in the same clone. | user-delegated | intent |
| D-2 | What git does in a single-branch clone | A push and a named fetch exit 0 and never create `origin/<branch>`. When the ref exists, they leave it at the old commit. Tried in a `--single-branch` clone with git 2.55.0. run: `git push -q -u origin x/3-rel; git fetch -q origin x/3-rel; git rev-parse -q --verify refs/remotes/origin/x/3-rel` → both exit 0, no ref | codebase-derived | fact |
| D-3 | The refusal | A new terminal `env-fetch-refspec` in preflight, before the base is resolved and before the claim, on a new run, `--resume` and `--review-only`, under both trackers. Inputs: the values of `git config --get-all remote.origin.fetch` in the main checkout, required. A name is covered when one value maps `refs/heads/<name>` to `refs/remotes/origin/<name>`, exactly or with one `*`. Any other form of value does not cover. The run checks the lane's branch, and the base: `baseBranch`, or else the clone's `origin/HEAD` when it resolves, or else the default branch that the remote names. The run then forks from that same branch (D-6). When none of the three gives a name, only the lane's branch is checked. A repo with no `origin` remote keeps today's refusal. With no `tracker.branchPrefix`, `env-branch-prefix` still stops the run first, also before the claim. Outputs: one detail line. It says that the clone fetches only some branches, names each uncovered branch, and gives one command: `git -C <checkout> remote set-branches --add origin '<lane prefix>*' <base>`, with only the uncovered ones, then re-launch. The lane prefix is the lane's branch without its ticket key. Errors: exit code 2, as for each `env-*` slug. No label, comment or branch is written. Changed in build: the check covered the remote's default branch while the run could fork from another one, so the printed command did not always fix the clone. | user-delegated | intent |
| D-4 | The command clears the refusal for this and later tickets | Yes. The pattern also keeps a plain fetch working before the branch exists. An exact name does not: the plain fetch then exits 128. Tried in a `--single-branch` clone. run: `git remote set-branches --add origin 'team/app-*' main; git fetch origin` → exit 0, `origin/main` appears, and a push of `team/app-7` creates `origin/team/app-7` | codebase-derived | fact |
| D-5 | AC-1: where and when the run says it | In the closing comment that `terminal` posts on the GitHub ticket, for every outcome, when the base is not the remote's default branch. It names both branches. It says that the merge does not close the ticket and that someone must close it by hand. It says that the labels go at the close only when the unclaim workflow is on the default branch, and else by hand. Departs from AC-1: the ticket said without a condition that "the labels go when someone closes it". | user-delegated | intent |
| D-6 | How the run learns the default branch | It asks the remote once in preflight: `git ls-remote --symref origin HEAD`. When that gives no name, the ticket comment carries no such sentence and the local log says why. With `baseBranch` unset, the base is the clone's `origin/HEAD` when it resolves, else this default branch. When that branch does not resolve after the fetch, the run stops before the claim with the existing `env-base-unreadable`. `origin/main`, then `origin/master`, stay the fallback only when neither gives a name. Departs from AC-1: the ticket had no exception for a default branch that the remote does not name. Changed in build: a clone with no `origin/HEAD` fell back to `origin/main` or to no base, although the check had named the remote's default branch. | user-delegated | intent |
| D-7 | The local `origin/HEAD` as the source of the default branch | It is not reliable: a single-branch clone can lack it. Tried in a `--single-branch -b rel` clone. run: `git symbolic-ref refs/remotes/origin/HEAD; git ls-remote --symref origin HEAD` → `not a symbolic ref`, then `ref: refs/heads/main HEAD` | codebase-derived | fact |
| D-8 | The build prompt's "so the ticket closes on merge" | Drop that clause. The `Closes #<n>` line stays, because `pr_conventions` requires it. | user-delegated | intent |
| D-9 | Which docs carry AC-1 | The `baseBranch` description in `schema/second-shift.config.schema.json`, the `baseBranch` bullet in `docs/config-schema.md`, and the base-branch sentence in `docs/onboarding.md`. The passage there that says where to merge the unclaim files adds that they must also be on the default branch. The README's table of terminals gets a row for `env-fetch-refspec`. | user-delegated | intent |
| D-10 | GitHub's rule for closing keywords | They count only when the PR targets the default branch. run: `curl -sL https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue` → "If the pull request targets any other branch, then these keywords are ignored" | codebase-derived | fact |
| D-11 | Where the unclaim workflow must be | On the default branch, because an `issues` workflow runs only from there — cited (convention): .github/workflows/unclaim-on-close.yml:21 | codebase-derived | fact |

Options weighed:

- D-1: (a) stop before the claim — one check and one message, and the user runs one git command once per clone; (b) fetch with an explicit refspec at each place — no user step, but five fetches and the refs after each push change, and a build or review session still reads a missing or old ref; (c) give git the wider setting through the environment of the run — one line, but it reaches the git commands of the repo's own checks and is absent in a handed-off build; (d) No new mechanism: keep `env-worktree-diverged` and reword it — loses the stop before the claim, which AC-2 asks for. The agent (user-delegated) chose (a) because it is the smallest one that also protects the sessions, and it is easy to reverse.
- D-3: (a) check the lane's branch and the base, before the base is resolved — a clone of one branch gets the true cause at the first refusal; (b) check only the lane's branch — with `baseBranch` on another branch, the run still ends with `env-base-unreadable` and says "push the branch or fix the key", which is wrong there; (c) command `git remote set-branches origin '*'` — shorter, but it replaces the user's fetch setting and downloads every branch. No new mechanism: in the question text — loses the cause and the command that AC-2 asks for. For the base with no `baseBranch`: (d) check the branch that the run forks from — the command always fixes the clone; (e) check the remote's default branch only — the relaunch can fork from another branch. The agent (user-delegated) chose (a) with (d) because one message then fixes the clone, and the added patterns keep it small.
- D-5: (a) the closing comment on the ticket, for every outcome, with the condition for the labels — true in each repo, one sentence more on an outcome with no PR; (b) only for an approved run — silent when a human merges the PR of another outcome; (c) the ticket's words with no condition — false where the unclaim workflow is absent or is only on the base branch. The agent (user-delegated) chose (a) because it is the ticket's scope and it is always true.
- D-6: (a) ask the remote — one more network read in preflight; (b) No new mechanism: read the local `origin/HEAD`, as the base resolution does — loses the sentence in the single-branch clone that the ticket reports. For the base with no `baseBranch`: (c) use the remote's answer when the clone has no `origin/HEAD` — the check and the run agree, and a base that an operator set with `git remote set-head` still wins; (d) use the remote's answer always — overrides that operator setting; (e) add `git remote set-head` to the printed command — a second command, and AC-2 asks for one. The agent (user-delegated) chose (a) because the reported clone has no local value, and (c) because it adds no read and no step.
- D-8: (a) drop the clause — the prompt is true for each base; (b) keep it and add a condition — one more branch in the prompt for a reason that the build does not need. The agent (user-delegated) chose (a) because the instruction itself does not change.
- D-9: (a) the three places that describe `baseBranch` and the README's table — each reader of the key sees the limit; (b) only the schema and its page — the onboarding docs stay silent, which the ticket names as a gap. The agent (user-delegated) chose (a) because the ticket names both.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: a run with `baseBranch` on a branch that is not the remote's default posts a closing comment on the ticket that names both branches and says the merge does not close it; a run on the default branch posts none of that
AC-2: a run in a clone that fetches one branch ends `env-fetch-refspec` with the queue label still on, no comment and no session, also when only the base is uncovered; after the command from its message, the same launch ends approved

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Closing comment on the GitHub ticket, base not the default | decided (D-5) |
| S-2 | Closing comment when the default branch is unknown | decided (D-6) |
| S-3 | `run.sh` terminal `env-fetch-refspec` and its exit code | contract (D-3) |
| S-4 | The build prompt's `Closes` item | decided (D-8) |
| S-5 | `baseBranch` docs and the README's table of terminals | decided (D-9) |
| S-6 | The run block in the PR body | out-of-scope — the ticket asks for the report on the ticket |
| S-7 | A Jira ticket | out-of-scope — the lane posts no closing comment there, and a GitHub merge does not close it |
| S-8 | `/dev-pipeline:review` by hand | out-of-scope — it does not go through the preflight of `run.sh` |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs-revision, with 1 blocker and 4 warnings. All five hold, and D-3, D-5, D-6, D-8 and D-9 settle them. The implementability probe found 3 guess-points, which D-3 and D-9 now answer, and one departure, which D-6 now marks. The session ran unattended.

Split: not split. The two parts are small and fit one build session.

Explore: done. Read the preflight, the fetches and the terminals of `run.sh`, the docs of `baseBranch` and the log of the failed run. Tried the git behavior in scratch clones.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12. The open work on #1675 also edits `README.md` and `docs/onboarding.md`, so this ticket builds after it is merged.

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
