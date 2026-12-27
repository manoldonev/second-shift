# Decision record — #1799 run: sweep the worktrees of merged or closed PRs

Receipt: v8

## Summary

Each launch of `run.sh` first removes the worktrees that finished PRs of earlier runs left behind. A worktree goes only when its PR is merged or closed, its tree is clean, its last commit is in that PR, and no run uses it. Every other pipeline worktree stays, and the log says why. The log also gives the disk that the remaining worktrees hold. The approved ending keeps its own removal and prints git's error when that removal fails.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When the sweep runs | Once in each launch that gets past its claim, before the step that attaches or creates the ticket's own worktree. It also runs when that worktree exists already. `--resume`, `--handoff` and `--review-only` launches sweep too. A launch that is refused before or at the claim starts no run, so it does not sweep. The launch waits for the sweep. There is no `--sweep` flag and no second sweep at the end of a run. The ticket allows the launch or the flag. The approved ending still removes its own worktree at once. | user-delegated | intent |
| D-2 | Which worktree is the pipeline's own | All of these hold. It is a direct child of the run's worktree folder (`WT_ROOT`). It is a linked worktree of this repo. The main checkout has the state folder `run-<folder name>`. Its branch name ends with the folder name in lowercase. The branch prefix is not compared, because a `--review-only` run uses the PR's own branch. The worktree of the launched ticket is left out of the sweep. A folder with no such state folder belongs to a person: the sweep does not touch it and does not name it. A pipeline worktree with a detached HEAD has no branch, so no PR can be read for it. It stays and is named. | user-delegated | intent |
| D-3 | What shows that a worktree is in use | Three local signs, and no new lock file. (1) A live run: the name of a run folder in `run-<ticket>/` ends with the pid of its run. When any such pid is alive, the worktree stays. This is read again directly before the removal. (2) A hand-off: the last `build-*.prompt` in the run folders of the ticket has no `build-*.json` of the same name. That run gave the build to a session. A later run that writes no build prompt, such as a `--review-only` run, does not end the hand-off. A later run that builds ends it. Such a worktree stays while its commit is only in a closed PR. A merge ends the hand-off. (3) The launch itself: a worktree that holds the directory of this launch stays, because the run and its caller still work from there. The log names each of these. A claimed label or a `handoff` file alone keeps nothing, because both can outlive the PR. Changed in build: the newest run folder alone hid a hand-off after a `--review-only` run, and the session goes on in that worktree. | user-delegated | intent |
| D-4 | What a race can do | A run of the same ticket can start in the seconds of the removal. Its worktree is then gone or half gone, and it stops with an `env-*` slug. It can lose only a record copy, and the receipt is still in place. A launch of the same command starts it again. Two sweeps at the same time are safe: the second one gets git's error and goes on. No lock is added for this. | user-delegated | intent |
| D-5 | Which PR state lets a worktree go | One `gh pr list --head <branch> --state all` with the fields for the state, the head commit, the commits and the fork flag. PRs from forks are ignored. An open PR on the branch keeps the worktree. Otherwise the worktree's HEAD must be the head commit or one of the commits of a merged or closed PR. So a squash merge, a deleted remote branch and a later push by another person do not matter. A HEAD that no such PR holds counts as unpushed work. So new local commits, a second run of the ticket and a rewritten PR branch keep the worktree. No PR keeps it too. The sweep fetches nothing. | user-delegated | intent |
| D-6 | Unsaved work and failed reads | An uncommitted edit or an untracked file keeps the worktree, also when a tool wrote the file. The log names up to 20 files, as `worktree_inflight` does. This is checked before the PR read, so such a tree costs no `gh` call. A status or a HEAD that cannot be read keeps the worktree. After the first PR read that fails, the sweep makes no more PR reads and removes nothing more. It still checks the trees that are left, and names each one with its unsaved work or with the PR state that was not read. The count and disk line still follows. The sweep never uses `--force`, never deletes a branch, and never changes the result or the exit code of the run. | user-delegated | intent |
| D-7 | Files that git ignores | Operator, asked on 2026-12-27 whether files that git ignores may go with the worktree and cannot be recovered: "Delete them too (Recommended)". They go with the worktree, as at the approved ending. They do not count as unsaved work, and the sweep does not name them. The ticket defines a clean tree as one with no uncommitted and no unpushed work. Every worktree of a repo with an install has ignored files, so a rule that keeps them needs a list, or it frees nothing. | user-answered | intent |
| D-8 | What the log says | One line for each pipeline worktree that the sweep looked at: its path, and either that it was removed, with the PR and its state, or why it stays. A removal that git refuses, such as a locked worktree, gives git's own error line. Then one line gives the number of pipeline worktrees that are left and the disk that they hold together, the launched ticket's own included. When none is left, the line says so. | user-delegated | intent |
| D-9 | Cost of the disk figure | One `du` over the worktrees that are left, after the removals. It has no time limit, so the figure is always there. A worktree that `du` cannot read in full counts with the size that `du` prints. | user-delegated | intent |
| D-10 | How long a launch waits | About 15 seconds for each removed worktree with 1 GB of packages, and once only for each. One `gh` call of about 1 second for each clean leftover. `du` took 11 seconds for five worktrees of 1.1 to 1.5 GB. run: `time git worktree remove ../w` → 15.299 total, for 73132 files; run: `du -sk <five worktrees>` → total 11s | codebase-derived | fact |
| D-11 | Approved ending when the removal fails | The line keeps "left in place" and "remove it by hand", and gives git's first error line in place of the guess about a lock. The ending and its exit code stay as they are. | user-delegated | intent |
| D-12 | Docs and tests | `run/SKILL.md` says who cleans up after an ending that is not approved: the next launch in the repo. It says what keeps a worktree, that ignored files go, and that `git worktree lock` keeps one on purpose. To free the disk at the merge, run `git worktree remove <path>`. `docs/inventory.md` says that a run removes such worktrees. The tests are cases in the present `run*-selftest.sh` suites, with a sibling worktree in the fixture. They cover each keep reason of D-2, D-3, D-5 and D-6 and both removals. | user-delegated | intent |
| D-13 | A launch that runs the script of a leftover worktree | A worktree that holds the directory of the running `run.sh` stays too, with the same reason in the log as sign (3) of D-3. This happens in a repo that carries the plugin itself. Later rounds read the tools and the prompts beside the script. Added in build: D-3 covers the directory of the launch only, and the removal of the script's directory would break the run. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: at launch, where `git worktree prune` already runs — nobody has to remember it, but the launch waits for the removals; (b) a `--sweep` flag — a person picks the moment, but a command that nobody runs is the present gap; (c) at the launch and at the end of a run — some worktrees go hours sooner, but a second trigger needs its own cases, and no run ends when a person merges. The agent (user-delegated) chose (a) because one trigger covers every leftover.
- D-2: (a) No new mechanism: the state folder of the ticket's runs shows that the pipeline made it — a hand-made worktree in the same folder is safe; (b) the folder and the branch prefix — simple, but a person's own branch can have the same prefix, and a reviewed PR can have another one; (c) a marker file in each new worktree — exact, but it misses all present leftovers. The agent (user-delegated) chose (a) because it covers old worktrees and spares a person's.
- D-3: (a) No new mechanism: the pid in the run folder's name, the files of a hand-off and the launch directory — it needs no new state, and a reused pid only keeps a worktree longer; (b) a lock file that each run holds — exact, but a killed run leaves it, and older runs have none; (c) read the claim on the ticket — it needs more network reads, and a stopped run keeps its claim; (d) as (a), with the hand-off read from the newest run folder only — a `--review-only` run hides the hand-off, and the session loses its worktree. The agent (user-delegated) chose (a), with the last build prompt of all run folders, because each error keeps a worktree.
- D-4: (a) No new mechanism: accept a loud stop — it needs a second launch of a finished ticket in those seconds; (b) a lock around the removal and the attach — it closes the gap, but each launch then depends on that lock. The agent (user-delegated) chose (a) because no work is lost.
- D-5: (a) the PR's own list of commits — it works after a squash merge and a deleted branch, with one read; (b) equal to the PR's last commit only — simpler, but a fix that a person pushed from another place keeps the worktree forever; (c) compare histories in the local clone — it needs a fetch, which the ticket forbids. The agent (user-delegated) chose (a) because it covers the case that the ticket saw.
- D-6: (a) keep and name each tree with an untracked file — a file that a dev server wrote keeps its worktree until a person looks; (b) ignore untracked files once the PR is merged — more disk is freed, but a person's new file is lost. The agent (user-delegated) chose (a) because the ticket never removes uncommitted work.
- D-7: (a) No new mechanism: ignored files go, as the approved ending does — the disk is freed, but data that an app wrote into an ignored folder is lost; (b) keep the worktree when it has ignored files outside a list in `run.sh` — such data is safe, but the list needs a change for each new framework, and one `.env` file keeps the whole install; (c) a config key for the folders to keep — exact, but that key was removed on purpose. The operator chose (a).
- D-8: (a) one line for each worktree and one sum — the reason is next to the path; (b) only the removed paths and the sum — shorter, but a worktree that stays for months gives no reason. The agent (user-delegated) chose (a) because the ticket asks for the reason.
- D-9: (a) No new mechanism: one plain `du` — always a figure, but a cold disk can hold the launch for a minute or more; (b) a `du` with a time limit — a fixed cost, but the figure that the ticket asks for is sometimes missing; (c) no figure — free, but the ticket asks for one. The agent (user-delegated) chose (a) because only it meets the criterion, and a run takes far longer.
- D-11: (a) git's first error line — it names the cause; (b) the whole error — more lines in the log for the same cause. The agent (user-delegated) chose (a) because the script already prints other errors this way.
- D-12: (a) extend the present suites — they drive the real `run.sh`; (b) a new suite — a second set of the same fixtures. The agent (user-delegated) chose (a) because the repo's rule is to extend a present case.
- D-13: (a) keep the worktree that holds the running script — it goes at a later launch from another place; (b) check the directory of the launch only — one check less, but such a run loses its own tools. The agent (user-delegated) chose (a) because the run must be able to finish.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: a launch removes the clean worktree of another ticket when its PR is merged, and also when its PR is closed, and the branch stays
AC-2: a launch keeps a worktree with an uncommitted edit, an untracked file or a commit that no finished PR holds, and the log names the worktree and the reason
AC-3: when the read of the PRs fails, the launch removes nothing, the log still names a tree with unsaved work, and the run goes on. The sweep makes no other network call
AC-4: the log names each removed path, and gives the number of pipeline worktrees that are left and the disk that they hold

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Log line of a removed worktree | decided (D-8) |
| S-2 | Log line of a worktree that stays, with its reason | decided (D-8) |
| S-3 | Log line with the number and the disk | decided (D-9) |
| S-4 | Launch with no pipeline worktree left | decided (D-8) |
| S-5 | Launch while `gh` cannot read the PRs | decided (D-6) |
| S-6 | Worktree that a person made in the same folder | decided (D-2) |
| S-7 | Worktree of a live run or a hand-off | decided (D-3) |
| S-8 | Approved ending with a failed removal | decided (D-11) |
| S-9 | Flags, slugs and exit codes of `run.sh` | out-of-scope — none is added or changed |
| S-10 | Run skill and inventory text on the cleanup | decided (D-12) |
| S-11 | Unregistered folder that a failed removal left behind | out-of-scope — git no longer lists it, so nothing shows what it held |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. The four criteria have no ids, so AC-1 to AC-4 number them in order. spec-reviewer: three blockers, on ownership, use and ignored files. D-2, D-3 and D-7 settle them. The probe gave six guess-points. D-1, D-2, D-3, D-5, D-6 and D-9 settle them.

Split: not split. The work is one function in one script, one changed line, and its docs.

Explore: done. Read the worktree, claim, hand-off, baseline and close-out code, the run and build skills, the fake `gh` and the close-out cases. Timed the removal and `du` on real installs.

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
