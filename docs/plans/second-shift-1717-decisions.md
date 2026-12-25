# Decision record — #1717 Build sessions run gh pr list, which they are not granted

Receipt: v7

## Summary

A build session looks for the open PR of its branch with `gh pr list`. That command is not granted, so the call is refused. The change adds one rule for `gh pr list` to the build's allowlist in `run.sh`. The prompt text, the review's allowlist and `gh pr checks` do not change.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a build learns of an open PR without a refused call | Add the rule `Bash(gh pr list*)` to `build_allowlist`. Do not change the prompt text. The command only reads, and the build already holds `gh pr view*`, which reads any PR. The rule works in every round. Departs from the ticket's Expected: "Either the prompt names a granted command, such as `gh pr view <branch>`, or the scheduler, which knows the answer, puts it in the prompt." The row grants the command that the build runs. | user-delegated | intent |
| D-2 | `gh pr checks`, refused 6 times | Leave it refused. The scheduler reads the PR's checks before a build when one PR is open, and puts the failing ones in the prompt. A build that waits for CI spends its time bound on a result that the scheduler reads itself. | user-delegated | intent |
| D-3 | The review session's allowlist | Do not change it. The ticket measures build sessions only, and the review prompt states the PR number. | user-delegated | intent |
| D-4 | What the prompt asks about the PR, and in which rounds | Only the text of round 1 says "If no PR is open for this branch". Every attempt of round 1 gets it, a relaunch included. A later round gets `gh pr edit <pr>`, and that text does not fill in the number. The text for a build with unpushed commits says "unless one is already open". No text names a command to find the PR. That these texts cause the calls is an inference. run: `grep -n 'If no PR is open for this branch\\|gh pr edit <pr>\\|already open\\|gh pr list' plugins/dev-pipeline/skills/run/run.sh` → 1651 (in the round 1 branch), 1663 (in its `else`), 2940 (`unpushed_log`), and no `gh pr list` | codebase-derived | fact |
| D-5 | What the scheduler knows when it writes the prompt | `PR` is empty before the first build of a launch. `ci_before_build` then lists the open PRs, but keeps the answer in a local variable for its CI read. The build prompt does not state the answer, in that build or a later one. run: `grep -n 'open_prs\\|PR="$prs"' plugins/dev-pipeline/skills/run/run.sh` → 2311 `prs="$(open_prs)"` in `ci_before_build`, 3108 `PR="$prs"` after the build | codebase-derived | fact |
| D-6 | What `gh pr view <branch>` returns when the branch has no open PR | It can return a merged PR. So it does not answer the question unless the build also reads the state. run: `gh pr view <branch of a merged PR> --json number,state` → `"state":"MERGED"`, exit 0; `gh pr list --head <same branch> --state open --json number` → `[]` | codebase-derived | fact |

Options weighed:

- D-1: (a) grant `gh pr list` — one rule, it works in every round and whatever leads to the call, and a build can list the repo's PRs; (b) name a granted command, `gh pr view <branch>`, in the prompt — no new grant, but it can return a merged PR and a build can still run `gh pr list`; (c) the scheduler puts its answer in the prompt — no lookup is needed, but it adds text for no PR, one PR, several PRs and a failed read, and a build can still run `gh pr list`. The agent (user-delegated) chose (a) because only the grant removes the refusal itself, and it is the smallest change.
- D-2: (a) leave it refused — 6 refusals in 131 sessions stay possible, and no build waits on CI; (b) grant `gh pr checks` — no refusal, but a build can wait for CI with `--watch` inside its time bound. The agent (user-delegated) chose (a) because the scheduler already gives the build the failing checks.
- D-3: (a) leave the review as it is — nothing changes for it; (b) grant it `gh pr list` too — one more rule with no measured need. The agent (user-delegated) chose (a) because no refusal was measured there.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1

AC-1: the allowlist that the build session starts with grants `gh pr list` alone and with `--head <branch> --state open --json number`, and it does not grant `gh pr checks` or `gh pr merge`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The allowlist that the build session starts with | decided (D-1) |
| S-2 | The refusal of `gh pr checks` in a build | decided (D-2) |
| S-3 | The allowlist of the review session | decided (D-3) |
| S-4 | The build prompt | decided (D-1) |
| S-5 | The refusal text of `lane-permission-hook.sh` | out-of-scope — the hook runs only on a call that the allowlist does not grant, so it needs no change |
| S-6 | A build in the operator's own session (`--handoff`) | out-of-scope — the scheduler does not start that session, so it does not set its allowlist |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a bug report with no acceptance criteria. The agent wrote AC-1 into the body. spec-reviewer: one blocker, `gh pr view <branch>` can return a merged PR. D-1 avoids that command. implementability-probe: complete, no guess-points, AC-1 covered.

Split: not triggered. There is one deliverable and no `epic` label.

Explore: done. Read `build_allowlist`, `review_allowlist`, `build_prompt`, `ci_before_build`, the build loop, `lane-permission-hook.sh` and the allowlist cases of the selftests.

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
