# Decision record — #1685 The full macOS selftest sweep runs nightly and before a release, not on every push to main

Receipt: v7

## Summary

A push to main runs no macOS shard. The nightly workflow runs the full macOS sweep in place of the ubuntu one, and files an issue on a red. The release PR passes its macOS check only with a green sweep of its commit or of the main commit that it releases. No test is deleted.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When the full macOS sweep runs | Nightly, and once before each release. It does not run on a push to main. A macOS-only break can be found up to a day later. | user-answered | intent |
| D-2 | What a push to main does | The macOS shards and their aggregate job run on a pull request only. On a push both are skipped, so the CI run of main can still end green. The job names do not change. | user-delegated | intent |
| D-3 | The check that blocks a release | The ruleset of main requires `selftests (macos, bash 3.2)` before a merge, and the merge of the release PR publishes. run: `gh api repos/manoldonev/second-shift/rulesets/20005986` → lint-and-selftests, pr-gates, selftests (macos, bash 3.2) | codebase-derived | fact |
| D-4 | The nightly run | `nightly-guards.yml` runs the macOS shards of `ci.yml`: three shards, `macos-15-intel`, the same steps, exclusion and `SKIP_STRESS`. They replace the ubuntu sweep, which main's pushes repeat many times a day. `workflow_dispatch` stays. | user-delegated | intent |
| D-5 | The proof for a release PR with derived changes only | The macOS aggregate needs a successful `nightly-guards` run at the commit that `release-scope` gives as the base, and `release-base-swept` as today. It does not wait. With no such run it is red at once. Its message gives the two commands: dispatch `nightly-guards.yml` on main, then run the failed job again. | user-delegated | intent |
| D-6 | The proof for a release PR with other changes | The PR runs the macOS shards itself, as today. With the label the shards still skip, and the aggregate is red. Its message then says to remove the label and to push again. | user-delegated | intent |
| D-7 | The `ci:skip-macos` label on the release PR | It does not pass the aggregate there. The aggregate treats a PR as the release PR on the same test as `release-scope`: the head branch and the head repo. On every other PR the label works as today. | user-delegated | intent |
| D-8 | How a nightly red is reported | A job in `nightly-guards.yml` comments on the open issue whose title holds "nightly macOS sweep red", or files one. It uses the pattern of `file-issue-on-red`. It runs when the shards failed or were cancelled, because a job that no runner picks up is cancelled. Only this job can write issues. The text gives the commit, the run link and the result, and names no suite. | user-delegated | intent |
| D-9 | The macOS job of `install-topology.yml` | It moves to `macos-15-intel`. Its `INSTALL_TOPOLOGY_TIMEOUT` becomes 2400, because the longest suite took 954 s on that runner type and the bound is 1200. | user-delegated | intent |
| D-10 | Why that job failed on release PRs | No runner picked it up. run: `gh api repos/manoldonev/second-shift/actions/runs/51596020192/jobs` → the macOS job is cancelled with 0 steps | codebase-derived | fact |
| D-11 | `release-publish.yml` | It does not change. The required check blocks the merge, and only the merge publishes. | user-delegated | intent |
| D-12 | The first nightly run | PM-1 in the ticket. Only a run after the merge can show it. | user-delegated | intent |

Options weighed:

- D-1: (a) nightly and before each release — a macOS-only break can be found up to a day later; (b) every push to main, as today — 21 to 30 minutes per push. The operator (user-answered) chose (a) because the calling session recommended it. Operator: "yes to all four"
- D-2: (a) skip both jobs on a push — nothing red and nothing to explain; (b) keep the aggregate on a push and let it pass without shards — a green check that tested nothing. The agent (user-delegated) chose (a) because a green name must mean a sweep.
- D-4: (a) macOS in place of ubuntu — one green run then proves the macOS sweep; (b) both sweeps each night — the ubuntu one repeats main. The agent (user-delegated) chose (a) because main runs the ubuntu sweep on every push.
- D-5: (a) look up a green nightly run at the base — one manual dispatch per release at most, and none when the nightly run already covers the commit; (b) run the shards on each derived release PR — the PR is derived again on every push to main, so the cost comes back; (c) a check in the publish workflow — a red then leaves a merged release that is not published. The agent (user-delegated) chose (a) because it blocks before the merge and runs macOS once.
- D-6: (a) keep the shards on the PR — its commit is swept; (b) use the proof of the base — the other changes are not swept. The agent (user-delegated) chose (a) because AC-6 asks for a sweep of the commit or of its base.
- D-7: (a) ignore the label there — a release needs a real sweep; (b) keep the label — one click releases without a macOS run. The agent (user-delegated) chose (a) because AC-6 says that a release cannot be published without the sweep.
- D-8: (a) failed or cancelled — a night without a runner is reported too; (b) failed only — a missing sweep stays silent. The agent (user-delegated) chose (a) because the present macOS job shows that runners can be missing.
- D-9: (a) the runner type of the shards and a longer bound — the job starts, and slow suites fit; (b) leave it — about half of the release runs stay red. The agent (user-delegated) chose (a) because the ticket names this failure.
- D-11: (a) No new mechanism: the present required check — loses nothing; (b) a second check at publish — a late red after the merge. The agent (user-delegated) chose (a) because one gate before the merge is enough.
- D-12: (a) a post-merge check — it is read after the merge; (b) an acceptance criterion — no diff can satisfy it. The agent (user-delegated) chose (a) because the schedule runs only from main.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-6

AC-6: the text of the macOS aggregate step, run with a fake `gh`, is red for a derived release PR without a green nightly run at its base, green with one, red for a release PR that has only the `ci:skip-macos` label, and green for another PR with that label; the shard job is limited to pull requests; the nightly report step comments on an open issue and files one when none is open

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The CI run of main without macOS jobs | decided (D-2) |
| S-2 | The red macOS check on the release PR | decided (D-5) |
| S-3 | The issue that a nightly red files | decided (D-8) |
| S-4 | The label on a normal PR | decided (D-7) |
| S-5 | `docs/releasing.md` and `docs/testing.md`, the new steps | decided (D-5) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with the acceptance criteria of #1680. spec-reviewer on #1680: needs revision, 2 blockers and 6 warnings. All are settled here or in a sibling slice. implementability-probe: 2 guess-points, both settled (D-6, D-8).

Split: split into #1683, #1684 (sequential) and #1685 (after #1683, beside #1684). This receipt is for #1685.

Explore: done. Read the runner, `run.sh`, the workflows, the docs and the run logs of 2026-12-24.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 is new

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the Workflow tool is not available in this session

</details>
