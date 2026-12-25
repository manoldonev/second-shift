# Decision record — #1714 A nightly macOS sweep that got no machine files no issue

Receipt: v7

## Summary

GitHub reports a matrix with a shard that got no machine as `abandoned`. The nightly run then files its issue for each result that is not `success`, and the issue names the outcome of each shard. The `ci:skip-macos` label then passes `abandoned` shards on a PR, but only when no shard failed. On `push` and manual runs, the install-topology workflow files its issue also when one of its jobs got no machine.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the run records, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The combined result when a shard gets no machine | `abandoned`, in each of the 53 PR runs whose log is available. run: `gh run view --job 158878392352 --log \| grep "shards:"` → shards: abandoned, release base swept: skipped | codebase-derived | fact |
| D-2 | What `abandoned` says about the other shards | Nothing. It can hide a failed shard. In run 49430858915 two shards failed, one got no machine, and the result was `abandoned`. run: `gh run view --job 152171023586 --log \| grep "shards:"` → shards: abandoned, release base swept: skipped | codebase-derived | fact |
| D-3 | How a shard without a machine looks in the jobs API | Its conclusion is `cancelled` and it has zero steps. All 131 such shards in 300 runs have no runner, and all 91 cancelled shards with steps have one. run: `gh api repos/manoldonev/second-shift/actions/runs/51763202896/attempts/1/jobs --jq '[.jobs[] \| select(.conclusion == "cancelled" and (.steps \| length) == 0)] \| length'` → 2 | codebase-derived | fact |
| D-4 | When the nightly run reports | The job condition of `file-issue-on-red` is `always() && needs.macos-sweep.result != 'success'`. It lists no result names. The present text check in the suite changes to compare the whole condition. | user-delegated | intent |
| D-5 | When the label passes a PR that is not the release PR | `failure` stays red and `skipped` passes as today. For each other result the step reads the shards of this run from the jobs API. It passes only when it finds at least one macOS shard and each one is `success`, `cancelled` or `skipped`. This covers `cancelled` too. A failed API call is red. | user-delegated | intent |
| D-6 | What the nightly issue says | The present lines stay. The text adds one line for each shard with its name and its outcome. A shard as in D-3 reads "got no machine". When no shard failed and at least one got no machine, one sentence says so. A shard failed when its conclusion is not `success`, `cancelled` or `skipped`. The sentence never appears when a shard failed. A shard that a person cancelled in the queue also got no machine, so it reads the same. | user-delegated | intent |
| D-7 | The nightly report when the jobs API does not answer | The step still files the issue or the comment. The text says that the shards could not be read. It does not say that no shard failed. An answer without a macOS shard gets the same text. | user-delegated | intent |
| D-8 | The permission for the nightly report | `file-issue-on-red` gets `actions: read` beside `issues: write`. The present permission check in the suite expects exactly these two. The job `selftests-bash32` in `ci.yml` has `actions: read` already. run: `git show origin/main:.github/workflows/ci.yml \| grep -c "actions: read"` → 2 | user-delegated | intent |
| D-9 | Which jobs count as the macOS shards | The jobs whose name starts with the fixed part of the shard job's `name` in the same workflow. The ubuntu shards, the aggregate job and the report job do not count. The test builds its shard names from the workflow file, so a rename of the shards turns the test red. | user-delegated | intent |
| D-10 | Where the tests go | In the present case groups of `scripts/check-workflows-selftest.sh`, which run the real step scripts against a fake `gh`. The fake gets one more answer, for the jobs of a run. The report step of `install-topology.yml` runs there in the same way. | user-delegated | intent |
| D-11 | The text that names the results | The comments above the changed jobs, the `ON RED` header of `install-topology.yml`, its sentence on the issue in `docs/testing.md`, and the two paragraphs on the macOS sweep in `docs/testing.md`, name `abandoned` and the shard check. They no longer say that GitHub gives `cancelled` for a shard without a machine. | user-delegated | intent |
| D-12 | What the install-topology jobs report | A single job without a machine reports `abandoned`. run: `gh run view --job 151611853429 --log \| grep "BASH32_RESULT:"` → BASH32_RESULT: abandoned | codebase-derived | fact |
| D-13 | Which results are normal in the install-topology workflow | `success`, and `skipped`. Both jobs have the same `if`, so both skip on a PR that is not the release PR. No other trigger skips them. run: `git show origin/main:.github/workflows/install-topology.yml \| grep -c "github.event_name != 'pull_request' \|\|"` → 2 | codebase-derived | fact |
| D-14 | When the install-topology workflow reports | A `failure` is reported on each trigger, as today. Any other result that is not `success` is reported only on `push` and `workflow_dispatch`, where no job skips. The condition is `always() && (contains(needs.*.result, 'failure') \|\| (github.event_name != 'pull_request' && (needs.install-topology.result != 'success' \|\| needs.install-topology-bash32.result != 'success')))`. The suite compares the whole condition as text. | user-delegated | intent |
| D-15 | What the install-topology issue says | A job with `failure` keeps its present section. A job with `abandoned` gets a section that says that it got no machine and ran no test. A job with another result that is not `success` or `skipped` gets a section with that result. The first line says that the guard failed only when a job has `failure`. Else it says that no job failed and that the guard did not run in full. The title, the search and the permissions stay. | user-delegated | intent |

Options weighed:

- D-4: (a) No new mechanism: `!= 'success'` in the present condition — closed for each result that GitHub adds, and the suite can check it only as text; (b) add `abandoned` to the list — the next unknown value is silent again; (c) run the job each night and decide in its script — the script can be tested, but each green night needs one more runner, and a red there blocks a release. The agent (user-delegated) chose (a) because one comparison needs no script.
- D-5: (a) read the shards for each result except `failure` and `skipped` — one API call, and a hidden failure stays red; (b) No new mechanism: add `abandoned` to the present condition — loses the red of a failed shard, as in run 49430858915. The agent (user-delegated) chose (a) because AC-2 keeps a failed shard red.
- D-6: (a) one line for each shard and one sentence — the reader sees a failure that `abandoned` hides; (b) the sentence only — shorter, but it is silent when a failure is hidden; (c) No new mechanism: the result word alone — loses AC-3, because `abandoned` does not say whether a test failed. The agent (user-delegated) chose (a) because the same API answer gives both.
- D-7: (a) file without the shards — the red is never silent; (b) fail the step — no issue is filed, which is the defect of this ticket. The agent (user-delegated) chose (a) because AC-1 is the point of the report.
- D-8: (a) `actions: read` on this one job — states what the call needs; (b) no permission, because the repo is public — not proven, and it fails silently into D-7. The agent (user-delegated) chose (a) because it is a read and `ci.yml` does the same.
- D-9: (a) the fixed part of the job name — the API gives no job id from the workflow file; (b) each job of the run — a red `lint` job would keep the macOS check red. The agent (user-delegated) chose (a) because only the shards decide this check.
- D-10: (a) No new mechanism: the present groups — loses nothing; (b) a new suite — a second fake `gh`. The agent (user-delegated) chose (a) because the groups run the real scripts.
- D-11: (a) change the text with the code — it stays true; (b) leave it — it states the cause that this ticket disproves. The agent (user-delegated) chose (a) because a reader acts on `docs/testing.md`.
- D-14: (a) a job without a machine only on `push` and manual runs — the release PR shows that job itself, and it files nothing there; (b) each result except `success` and `skipped` on each trigger — never silent, but it would have reported 18, 15 and 9 times on 2026-12-22, 12-23 and 12-24, nearly all on the release PR; (c) No new mechanism: add `abandoned` to the present condition — loses the next unknown result, and is as frequent as (b). The agent (user-delegated) chose (a) because an issue with that many comments is not read.
- D-15: (a) one section for each job, from its result — no API call, because a single job hides nothing; (b) No new mechanism: the present text — loses the cause, because it says that the guard failed and lists no job. The agent (user-delegated) chose (a) because a reader must not look for a broken test.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: the condition of the nightly report job is true for each result except `success`, and its step files or comments for `abandoned`, also when the jobs API fails
AC-2: with the label, `abandoned` shards of which none failed pass, and `abandoned` or `cancelled` shards of which one failed are red; without the label, on the release PR, or with no macOS shard in the API answer, `abandoned` is red
AC-3: when no shard failed and one got no machine, the issue text says so and names that shard; when a shard failed beside it, the text names the failed shard and does not say that none failed
AC-4: the condition of the install-topology report job is true for a `failure` on each trigger, and for another result that is not `success` only on `push` and manual runs; its text for an `abandoned` job names that job, says that it got no machine, and says that the guard failed only when the other job has `failure`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The text of the nightly issue and comment | decided (D-6) |
| S-2 | The nightly text when the shards cannot be read | decided (D-7) |
| S-3 | The check `selftests (macos, bash 3.2)` on a labeled PR | decided (D-5) |
| S-4 | The macOS paragraphs in `docs/testing.md` | decided (D-11) |
| S-5 | The text of the install-topology issue and comment | decided (D-15) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with ids on its criteria and the fact of D-2 added. spec-reviewer: light revision, no blocker and 2 warnings. Both are settled (D-2, D-3, D-6). implementability-probe: no guess-point, and the three criteria of that time are covered. AC-4 and D-12 to D-15 came after the probe.

Split: not split. Three workflow steps with one cause and one test suite fit one PR.

Explore: done. Read both workflows, `install-topology.yml`, the suite, the docs, and the shard results and logs of 300 CI runs, and the job results of 424 install-topology runs.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the Workflow tool is not available in this session

</details>
