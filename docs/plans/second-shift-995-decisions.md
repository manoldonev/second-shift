# Decision record — #995 run.sh --review-only gives a hand-started review the same checks as the lane

Receipt: v6

## Summary

`run.sh --review-only <pr>` reviews the current head of an open lane PR with the scheduler's own checks, review and verdict, and never builds. It writes nothing to the ticket and pushes nothing. The part of the ticket that relied on the specialist panel is dropped, because the panel is gone.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or from a probe, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What remains of the ticket | `run.sh --review-only <pr>` stays. The panel checks go. The launch form, the `verdict-check.sh` gate and the `second-shift/review` status remain. https://github.com/manoldonev/second-shift/issues/995#issuecomment-6345077403 | ticket-sourced | intent |
| D-2 | Why it is still needed | Every launch starts with a BUILD. run: `git show origin/main:plugins/dev-pipeline/skills/run/run.sh \| grep -c 'NEED_BUILD=1; NEED_CHECKS=1; INPUT='` → 1, the only start value, also under `--resume` | codebase-derived | fact |
| D-3 | What the manual review lacks | It runs none of the configured checks and has no result of the fails-without-the-change check for a hand build. run: `git show origin/main:plugins/dev-pipeline/skills/review/SKILL.md \| grep -c 'no result of the check exists'` → 1 | codebase-derived | fact |
| D-4 | The refusal of a manual `success` on a substantial diff | Dropped, and AC-2 is retired. `post-review-status.sh` does not change. Departs from AC-2: the original refused a substantial-class approve and pointed to `--review-only`. | user-delegated | intent |
| D-5 | Why it cannot be built | Its inputs do not exist. run: `git grep -lE 'review-signals.sh\|requiredSeats' origin/main -- plugins scripts \| wc -l` → 0 | codebase-derived | fact |
| D-6 | The command | Inputs: `--review-only <pr>` (required, a PR number), `--review-model` with its basis (optional), `--detach` (optional). Outputs: the verdict comment, the `second-shift/review` status and the run block on the PR, then `terminal: <slug>` as the last line. Errors: exit 0 `approved`, 6 `review-needs-work`, 5 `review-unbound`, 4 `checks-red-spent` or `cost-spent`, 2 `usage-review-only`, `env-pr-not-reviewable` or another `env-*`, 1 `build-inflight` and the other stops for a human. | user-delegated | intent |
| D-7 | Flags that do not fit | A ticket argument, `--resume`, `--handoff`, `--max-rounds`, `--build-model`, `--model` and `--model-basis` each end `usage-review-only`. So does a missing value, and a value that is no PR number. The parser needs its own mark for `--max-rounds`, because `MAX_ROUNDS_SET` can be gone (D-20). | user-delegated | intent |
| D-8 | Where the ticket and the branch come from | The PR. The ticket is the one key that `pr_conventions` accepts after `closes`, `#N` or `[KEY]`, in the body without the run block. A second key there refuses the PR (D-9). The branch is the PR's head branch, so the branch prefix is not resolved. A PR from an engineer with another prefix works. The state folder and the worktree path stay the ticket's. | user-delegated | intent |
| D-9 | When a PR is refused | `env-pr-not-reviewable`, exit 2. The PR is not open, is from a fork or targets another base than the lane's. It names no ticket or several, or a key that `tracker.keyPattern` refuses. It has no `Record baseline:` line. The branch has no record at the lane's path. The baseline is not a prefix of the record's first commit. The detail names the reason. `PR` is set only after these checks and the worktree checks of D-15. So a stop before the checks at the head writes nothing to the PR, and an earlier run block stays. A PR that cannot be read ends `env-tracker-unreadable`. | user-delegated | intent |
| D-10 | Which checks run at the head | All checks of a run, in the same order: record lint, setup and configured checks, the record's checks, plan coverage, fails without the change, servers and route smoke. The PR conventions do not run, because they correct a build. The draft hold does not run, so a ready PR stays ready. | user-delegated | intent |
| D-11 | A red check | It ends `checks-red-spent` at the first red, before any session starts. The limit of red checks is 1 in this mode. The detail names the log, and does not say that a build follows. No status is posted. A status that an earlier review posted on this head stays, and the run block shows the red. | user-delegated | intent |
| D-12 | A needs-work | New terminal `review-needs-work` with exit 6. Its detail names the URL of the verdict. The `reason:` lines on line 3 keep `env-not-ready`. The worktree stays. | user-delegated | intent |
| D-13 | A review with no usable verdict | It is started once more, as in a run, then `review-unbound`. When the head moved, the checks run again first. | user-delegated | intent |
| D-14 | The ticket's state | A closed ticket still ends `env-ticket-closed`. The labels, the claim and the build model are not read. No label, no claim marker and no closing comment is written. The hold of `/dev-pipeline:build` does not stop this mode, and this mode does not remove it. | user-delegated | intent |
| D-15 | The worktree | The lane's own path. A missing one is created from the branch. Tracked changes or unpushed commits end `build-inflight`, with a detail that says that nothing was reviewed. Untracked files are archived as after a build. A clean tree is moved forward to origin. No rebase, no push, no record commit. A base that moved does not stop the run. An approve removes the worktree, as in a run. The `closeout-inflight` detail does not say that the ticket is claimed. A detached run calls `RUN_WATCH_CMD` once, when the worktree is ready. | user-delegated | intent |
| D-16 | A run or a build that is live on the same ticket | Not detected. A second launch of a ticket has the same gap today. The run skill says to use this mode only when no run or build of the ticket is active. | user-delegated | intent |
| D-17 | The run block in the PR body | It replaces the earlier block, as every relaunch does. It gets one line that says that this run only reviewed and started no build. The review input says `(no build in this run)` under the heading on the build session's denials. Its heading on archived files lists the files that D-15 archives. | user-delegated | intent |
| D-18 | That the mode fits the present code | A prototype of about 30 changed lines passed. It ran in a scratch copy, with a run that ended `review-unbound` first. run: `bash z-selftest.sh` → approve exit 0, needs-work exit 6, no verdict exit 5, no baseline exit 2, unsaved work exit 1, red check exit 4, and a detached run with a new worktree exit 0; no session of a build, no label or comment on the ticket, no push | codebase-derived | fact |
| D-19 | Texts that change | The header and exit table of `run.sh`. The `review-unbound` and `build-handoff` details of `run.sh`, which name the command. The first says it in a review-only run too, with `/dev-pipeline:review` as the other way. `run/SKILL.md`: a short section and the rows for 5 and 6. `review/SKILL.md` and `build/SKILL.md`: one sentence each, outside the LOCKSTEP blocks. Step 5 of `review/SKILL.md` also stops saying that a hand-built PR never has a run block. `README.md`: the rows on `review-unbound` and `verdict-uncheckable`, and the hand-off after a build. Each says that the operator launches it. | user-delegated | intent |
| D-20 | Order | Build after #1616, #1611 and #1617, on the tree that they leave. #1616 removes `MAX_ROUNDS_SET` and the config limits. #1611 changes how sessions stop. #1617 makes the LOCKSTEP blocks of the skills the source of the prompts. #1573 and #1651 are merged first. So an approve on a head with a red CI check first restarts the failed jobs once and waits, as in a run. When a check fails again, this mode has no next build: it ends `checks-red-spent`, exit 4, and the detail names the check. The verdict comment stays. In every other case it ends `approved`, as in a run. | user-delegated | intent |
| D-21 | Overlap with #1341 | None in files. #1341 edits four files of review-toolkit and excludes `run.sh`. run: `grep -nF 'Which files change' .claude/pipeline-state/1341-ledger.md` → `review-lead/SKILL.md`, `lead-pass-checklist.md`, `performance-reviewer.md`, `reviewer-baseline/SKILL.md` | codebase-derived | fact |
| D-22 | The tests | One new suite, `plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`. It sources the shared library and does not change it. Its own `gh` wrapper answers the new PR fields. The cases on AC-8 stand in the blocks that also check a terminal, so they fail without the change. The suite gets a row in `tools/selftest-suite-timings.tsv` when it takes 9 seconds or more. | user-delegated | intent |
| D-23 | The criterion without a test | AC-3 is exempt. It is only docs and instruction text. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-25 | Details that advise `--resume` | In this mode each says to launch the same command again. One replacement in `terminal` does it for every detail. | user-delegated | intent |
| D-24 | PR title and trailer | `feat(dev-pipeline): run.sh --review-only reviews an open lane PR without a build`. The body has a `Changelog:` trailer that names the flag, exit 6 and the two new terminals. Migration: none. | user-delegated | intent |

Options weighed:

- D-4: (a) drop it — the manual path keeps its status; (b) refuse every manual `success` — each hand review then needs a second, paid review; (c) define "substantial" anew — a new classifier that nobody asked for. The agent chose (a) because the operator's comment leaves it out of what remains.
- D-6: (a) `--review-only <pr>` — the ticket's form, and it matches `/dev-pipeline:review <pr>`; (b) `<ticket> --review-only` — less code to find the ticket, but a branch with another prefix is not found. The agent chose (a) because it is the ticket's recommendation.
- D-7: (a) refuse — the operator sees that the flag does nothing; (b) ignore — a silent surprise. The agent chose (a) because each of these flags only concerns a build or a claim.
- D-8: (a) take both from the PR — works for a colleague's PR; (b) No new mechanism: derive the branch from the prefix and the ticket — it fails for another prefix. The agent chose (a) because the ticket says that the PR is the source.
- D-9: (a) one terminal with a reason — one row to learn; (b) one terminal per reason — six rows with the same remedy. The agent chose (a) because nobody branches on the reason.
- D-10: (a) every check of a run — the verdict means the same as a run's; (b) the review only — faster, but `success` could stand on a red head. The agent chose (a) because the title asks for the same checks.
- D-11, the status: `failure` on a red check was also weighed. It was not chosen, because the status states the verdict of a review.
- D-11: (a) No new mechanism: `checks-red-spent` with a limit of 1 — the code and the README row exist; (b) a new terminal — one more slug for the same remedy; (c) review in spite of the red — a paid review of a head that must change. The agent chose (a) because the ticket keeps the present codes for each refusal.
- D-12: (a) a new terminal and exit 6 — a caller can tell it from a spent budget; (b) `rounds-spent` with exit 4 — no new code, but it says that rounds were used up. The agent chose (a) because the ticket asks for a new code, and 6 is free.
- D-13: (a) one more try — the same as a run; (b) no second try — cheaper, but one lost session ends it. The agent chose (a) because the ticket says so.
- D-14: (a) ignore the hold of a hand build — the PR of such a build is a main use; (b) respect it — the operator must clear it first. The agent chose (a) because the check for unsaved work protects the build.
- D-15: (a) No new mechanism: the lane's worktree with the present in-flight check — a red or unsaved state stops it; (b) a second worktree for the review — it never meets a build, but it needs its own setup, server and clean-up rules. The agent chose (a) because it adds no path.
- D-16: (a) No new mechanism: say it in the skill — two sessions can still meet in one worktree; (b) a lock file for each ticket — it also changes every other launch. The agent chose (a) because no such clash was observed.
- D-17: (a) replace the block — one block, as today; the earlier run's cost stays only in the closing comment on the ticket; (b) keep both — the code that replaces the block needs a second form. The agent chose (a) because relaunches already work this way.
- D-19: (a) name the command in each place where a reader needs it — six small edits; (b) only in `run.sh -h` — nobody finds it. The agent chose (a) because AC-3 asks for it.
- D-20: (a) after the three tickets — one rebase-free build; (b) at once — conflicts in `run.sh` with each. The agent chose (a) because all four edit the same places.
- D-20, a check that fails again: (a) `checks-red-spent` — a red check ends this mode with one slug, as D-11 says; (b) `rounds-spent` — it says that rounds were used up, which D-12 already refused. The agent chose (a) because the remedy is the same as for any red check.
- D-22: (a) a new suite — it runs beside the others; (b) cases in a present suite — those take 4 to 5 minutes each. The agent chose (a) because a run of one suite then stays short.
- D-23: (a) exempt — the review reads the text; (b) a test that searches for words — the repo forbids it. The agent chose (a) because the operator delegated wording-only skips.
- D-25: (a) one replacement in `terminal` — every present and later message is right; (b) edit each message — many edits, and the next one is missed. The agent chose (a) because `--resume` starts a build.
- D-24: (a) `feat` — a new capability, a minor release; (b) `fix` — it hides a new flag. The agent chose (a) because CLAUDE.md asks for the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11

AC-1: after a run that ended `review-unbound`, a review-only run starts no build session; its approve posts one verdict comment and a success status on the head, and it ends `approved` with exit 0
AC-3: exempt — docs and instruction text only; the review reads the diff (D-23)
AC-4: a needs-work without a `reason:` line posts the verdict comment and a failure status, starts no build session, and ends `review-needs-work` with exit 6
AC-5: each kind of PR that D-9 refuses ends `env-pr-not-reviewable` with exit 2 and its own reason in the detail, no session starts, and nothing is written to the PR
AC-6: a review session that leaves no verdict is started once more; after the second miss the run ends `review-unbound` with exit 5; the detail names `--review-only` with the PR number, in a normal run too
AC-7: with a check that is red at the head, the run ends `checks-red-spent` with exit 4, names the log in the detail, and starts no session; with an approve and a CI check that fails again after its restart, it ends `checks-red-spent` with exit 4, names the check, and starts no build session
AC-8: after an approve and after a needs-work, the ticket's labels and comments and the branch on origin are what they were before the run
AC-9: with an uncommitted tracked change, and with an unpushed commit, the run ends `build-inflight`, starts no session, and the change or commit is still there
AC-10: each flag and value that D-7 names ends `usage-review-only` with exit 2
AC-11: a review-only run that stops on an unready environment, where a run advises `--resume`, says to launch the same command again

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `run.sh --review-only <pr>` | contract (D-6) |
| S-2 | The refusal of flags that do not fit | decided (D-7) |
| S-3 | The refusal of a PR | decided (D-9) |
| S-4 | The stop on a red check | decided (D-11) |
| S-5 | The stop on a needs-work | decided (D-12) |
| S-6 | The run block in the PR body | decided (D-17) |
| S-7 | The help text, the skills and the README | decided (D-19) |
| S-9 | Advice in a detail line | decided (D-25) |
| S-8 | The manual `/dev-pipeline:review` and its status | out-of-scope — it works as before (D-4). |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`

## Intake steps

Requirements: a written ticket, rewritten because the panel that it relied on is gone. spec-reviewer: one blocker, the needs-work with a `reason:` line, which D-12 settles. Its six warnings are in D-9 to D-11, D-14, D-15, D-19 and D-25. implementability-probe: one round, every AC covered, no blocking guess-point. Its eight guess-points are settled in D-7 to D-9, D-15, D-17, D-19 and D-20.

Split: not triggered. One flag in one script, with one new suite. The record has more than 10 choices, and most of them only say which present behavior the mode keeps.

Explore: done. Read the parse, preflight, claim, baseline, round and close-out phases of `run.sh`, the three skills, `post-review-status.sh`, the records of #1341, #1611, #1616 and #1617, and the tickets #994, #1099, #1229, #1248 and #1408. Built and ran a prototype in a scratch copy.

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
