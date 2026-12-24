# Decision record — #1651 An approved PR with a flaky CI check costs a build session and ends the run as no-progress

Receipt: v6

## Summary

An approve on a head with a failing CI check no longer starts a build at once. The scheduler first restarts the failed GitHub Actions jobs of that head, once, and waits for them. When they turn green, the run ends `approved`. When they fail again, the next build gets the check and its log, as today. When no restart is possible or it does not end in time, the run ends `approved` and names the red check.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a recorded run, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What a failing CI check does to an approve | The five points of the ticket's Direction section. They replace the part of #1512's D-8 that says that the scheduler re-runs no CI job. The rest of #1512's record stands where the five points do not change it. An approve on a head with no failing check waits for nothing. | user-answered | intent |
| D-2 | Order and merge | The build starts right after #1202 is merged, on the tree that it leaves. The PR is merged under the rules of the current batch. | user-answered | intent |
| D-3 | What the wait covers | The workflow run that holds the failed job, not that job alone. GitHub refuses a restart while any job of the run is still going. So the scheduler first waits for the run to complete, then restarts its failed jobs, then waits for the run to complete again. It waits for no other workflow run. Departs from the ticket's Direction, point 2: "It waits for those jobs only, with a time limit". The row also waits for the other jobs of the same run before the restart. The operator was asked "Wait for the whole check run, up to 30 minutes?" and answered "1 yes". | user-answered | intent |
| D-4 | The time limit | `LANE_TO`, so `RUN_LANE_TIMEOUT`, 1800 seconds by default. One clock covers the whole held approve: the wait before the restart, the restart and all runs. It starts when the approve is held. It counts the seconds slept, as `bounded` does, so that a sleeping laptop does not use up the limit. No new variable and no config key. | user-delegated | intent |
| D-5 | How often the scheduler looks | At once, then after 1, 2, 4, 8 and 16 seconds, then every 30 seconds. It sleeps in steps of 1 second, so that a stop signal ends the run within about a second. No variable sets the interval. | user-delegated | intent |
| D-6 | How a restart is asked | One `"$GH" api -X POST repos/<slug>/actions/runs/<run id>/rerun-failed-jobs` for each distinct run id in the links of the failing checks. A link that holds `/actions/runs/<run id>/job/<job id>` gives the id. A check with no such link has no job to restart. The scheduler asks with the login that it uses for every CI read. Any error answer is a refusal and is not retried. | user-delegated | intent |
| D-7 | How a finished restart is recognized | By the run object, never by `gh pr checks`: `run_attempt` is 2 or more and `status` is `completed`. A restart gives the run a new attempt, and every job of it a new id. gh keeps one entry per check, the one with the latest start time, so an old red can show while the new job is still queued. run: `gh api repos/manoldonev/second-shift/actions/runs/51428109700 --jq '[.run_attempt,.status,.conclusion]'` → `[2,"completed","success"]`, and attempt 1 of that run has `failure` | codebase-derived | fact |
| D-8 | Whether the summary job runs again | Yes. The restart covers the failed jobs, the cancelled jobs and the jobs that depend on them. run: `gh api repos/manoldonev/second-shift/actions/runs/51428109700/attempts/2/jobs --jq '.jobs[] \| [.name,.started_at,.conclusion]'` → shard 2/2 started 20:23:01 and `lint-and-selftests` started 20:28:31, both `success`; the other jobs that had run keep their first times. Run 51402998027 shows the same for a cancelled shard and its failed summary job | codebase-derived | fact |
| D-9 | Permission and refusal | GitHub's REST docs: a classic token needs the `repo` scope, a fine-grained or an App token needs `Actions: write`. The run object needs `Actions: read`. A token without the permission gets HTTP 403 "Resource not accessible by personal access token" (or "by integration"). A run that is still going gets HTTP 403 "This workflow is already running". A run older than 30 days is refused too. run: `gh api repos/cli/cli/issues/10774 --jq .body` → "run 14414132832 cannot be rerun; This workflow is already running" | codebase-derived | fact |
| D-10 | How "once per head" is kept | By `run_attempt`. The scheduler restarts a run only when it is complete and its attempt is 1. A run at attempt 2 or later counts as restarted already, whoever restarted it, also in an earlier launch. The scheduler waits for it when it is still going, and a check that is still red in it goes to the build. No new state file. | user-delegated | intent |
| D-11 | What the head gets when the results differ | The scheduler reads the PR's checks again after the wait. When a check of a run that completed at attempt 2 or later is red in that read, the next build gets every failing check of that read. When only other checks are red, the run ends `approved` and names them. A check that turns red during the wait is handled in the same way, inside the same limit. When a restarted job ends neither green nor red, for example cancelled, and no check of its run is red, the run ends `approved` and names the check. When its summary job is red, the first rule wins: the next build gets the red. | user-delegated | intent |
| D-12 | A failed read and a moved head | When the first read of a run object fails, that counts as a refusal. A later failed read is tried again until the limit. When the checks cannot be read after the wait, or origin's head is no longer the approved one or cannot be read, no build starts. The scheduler also reads origin's head before each restart, and asks for none when the head has moved, because a restart of an old run can cancel the new head's CI. The run then ends `approved` and names the check that was red. | user-delegated | intent |
| D-13 | What the operator reads | At the start of the wait: one log line with the checks and the limit. An unsolved red: the detail of `terminal: approved` names each check and the reason, and the same sentence is a note in the PR's run block. The names come from the read that held the approve when the check is no longer red in the last read. The reasons are: no job to restart, the restart refused with gh's first error line, not finished within the limit, cancelled, CI unreadable, or a moved head. A solved red: a note in the run block says that the check failed once and passed after a restart. The slug, the exit code and the `CI:` word keep their meaning. | user-delegated | intent |
| D-14 | Budgets | The wait costs no round and no paid session. A check that fails again is a held approve as today: it spends a round, ends `rounds-spent` in the last round, and ends `cost-spent` past the ceiling. The restart comes before all three. run: `git show c1eb0799:plugins/dev-pipeline/skills/run/run.sh \| grep -c 'CI_HELD=1; say'` → 1, the one place that holds an approve, ahead of the ceiling check and the round check | codebase-derived | fact |
| D-15 | Where the test cases go | New cases in `run-ci-selftest.sh`. The fake `gh` in `run-selftest-lib.sh` learns the run object and the restart. By default a run is complete at attempt 1, and a restart is accepted and fails again. So the present cases with a red Actions check keep their terminals. Case ci3 changes, since a commit status has no job to restart. The answers copy real gh output, with a comment that names the source. Each new case must also fail with the old library, because the lane's check copies only the tagged suite. | user-delegated | intent |
| D-16 | Texts that change | The header of `run.sh`: the sentence that CI is read and never waited on, and the entry of `RUN_LANE_TIMEOUT`. `docs/config-schema.md`: the entry of `RUN_LANE_TIMEOUT`. `run/SKILL.md`: the rows for exit 0 and exit 4, with the permission that the restart needs, and the list of the scheduler's writes, which gains the restart. The build prompt and the review prompt do not change. | user-delegated | intent |
| D-17 | PR title and trailer | `feat(dev-pipeline): an approve held by a red CI check restarts the failed jobs once before it costs a build`. The body has a `Changelog:` trailer that names the restart, the wait, the end without a restart and the permission. Migration: none. | user-delegated | intent |
| D-18 | A red check from another CI system after an approve | The run ends `approved` at once and names the check, as AC-3 says. The check no longer reaches a build after an approve. This narrows #1512's D-1 for such checks. A build after a needs-work still gets them, as today. The operator was asked "End as approved with the red check named when it comes from another CI system?" and answered "2 yes". | user-answered | intent |

Options weighed:

- D-1: (a) the five points: restart once, wait with a limit, then decide — up to one wait per approved red head, and a new write to CI; (b) today's behavior: the approve starts another round — a flaky check costs a paid build and ends the run `no-progress`. The operator chose (a). On (b) they said "That doesnt seem smart", and on the five points "Yes".
- D-2: (a) right after #1202 — the queued tickets behind it wait for one more build; (b) after the other queued tickets — approved PRs keep paying for flaky checks until then. The operator chose (a) when they answered "Yes" to the proposal.
- D-3: (a) wait for the whole run, then restart — the wait can be longer, and a real defect in a fast job still reaches the build; (b) No new mechanism: ask at once and take the 403 as a refusal, as AC-3 allows — nothing extra to wait for, but a fast red beside a slow job ends `approved`, so a real CI-only defect loses the build that #1512 gave it; (c) send a red of a run that is still going to the build — the flaky case keeps today's cost. The agent (user-delegated) chose (a) because in #1512's measurement the workflow run had ended by the verdict on only 4 of 11 red heads.
- D-4: (a) No new mechanism: reuse `RUN_LANE_TIMEOUT`, the `cap LANE_TO` line of `run.sh` — loses a separate value for the CI wait; (b) a new `RUN_CI_TIMEOUT` — one more limit to document and to test; (c) a clock that starts at the restart — a long first attempt can double the wait. The agent (user-delegated) chose (a) because the recorded restarts took 6 minutes on Linux and 12 to 19 minutes on macOS, inside 1800 seconds.
- D-5: (a) a growing interval — about 65 reads in a full wait, and a suite waits a few seconds; (b) a fixed 30 seconds with a variable for the suites — a new variable that only tests use. The agent (user-delegated) chose (a) because it needs no test-only setting. No new mechanism: none found — search `grep -n 'sleep ' run.sh`, whose loops watch local processes and servers.
- D-6: (a) `gh api` on the endpoint — the same tool and slug as the log download, and gh prints GitHub's own message; (b) `gh run rerun <run id> --failed` — the same endpoint after an extra read, and older gh versions print "its workflow file may be broken" for a 403; (c) one restart for each job — GitHub refuses the second job of a run, because the first one starts a new attempt. The agent (user-delegated) chose (a) because its refusal text is right on every gh version.
- D-10: (a) read `run_attempt` — no state, and it holds across launches, but a restart by a person uses up the one restart; (b) No new mechanism: a shell variable of the launch, like `CI_HELD` — loses the count on a relaunch, so one head can be restarted twice. The agent (user-delegated) chose (a) because AC-4 speaks of the head and not of the launch.
- D-11: (a) the build gets every failing check when a restarted one is red again — the build can see a red that it cannot fix, and its prompt already covers that; (b) only the check that failed twice — hides a red from the build; (c) end `approved` when at least one turned green — hides a red that was proven twice; (d) end `approved` when a red summary job only reports a cancelled job — spares a build when a runner fails twice, but needs a read of the job list and a rule that tells a summary job from a test. The agent (user-delegated) chose (a) because point 4 of the Direction and AC-2 send every second red to the build.
- D-12: (a) end `approved` and name the check — the operator looks, and no paid session starts on a guess; (b) start the next build with the earlier read — spends a session on checks of another commit; (c) stop under an `env-*` slug — reports an approved PR as a failed run, which is the ticket's complaint. The agent (user-delegated) chose (a) because AC-3 gives the same end to each other wait without a result.
- D-13: (a) the detail line and one note in the run block — reuses `RUN_NOTES`; (b) No new mechanism: the detail line and the `CI:` word only — the word reads `pending` after the limit and names no check, so AC-3 is not met; (c) a new slug such as `approved-ci-red` — every caller that routes on `approved` must learn it. The agent (user-delegated) chose (a) because AC-3 names both places and the ticket asks for `approved`.
- D-15: (a) a default that fails again — the other suites with a red CI check stay as they are; (b) a default that turns green — cases x6, ci8, ci8b, ci11 and the two CI cases of `run-judge-selftest.sh` need a new setup. The agent (user-delegated) chose (a) because it changes the fewest cases.
- D-16: (a) the places that state the old rule or the limit — short edits; (b) also a new docs page — more text for one behavior. The agent (user-delegated) chose (a) because no text beyond these states the rule.
- D-17: (a) `feat` — a minor release, since the scheduler gains an action; (b) `fix` — hides a new CI write behind a patch release. The agent (user-delegated) chose (a) because the repo asks for the honest verb.
- D-18: (a) end `approved` and name it — a real red from such a system waits for the operator; (b) No new mechanism: send it to the build as today — loses what AC-3 asks, and a build can see only the name and the link of such a check. The agent (user-delegated) chose (a) because AC-3 states it.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: an approve on a head with a failing Actions check, whose restart turns green, ends `approved` with one build and one review session, also when the run object first reads `in_progress` at attempt 1, and the run block says that the check passed after a restart
AC-2: an approve whose restarted check fails again asks for one restart, and the next build prompt carries the check with its link and the end of its log
AC-3: the run ends `approved` with exit 0 and no further session, and both the detail line and the run block name the red check and the reason, in each of three cases: the restart answers HTTP 403, the check is a commit status with no Actions job, and the restarted run is not complete at the limit
AC-4: a needs-work verdict on a red head asks for no restart, an approve on a red head asks for exactly one, and a relaunch that approves the same head, whose run is at attempt 2 and still red, asks for none and gives the check to the next build
AC-5: in one run, the approve on the first head has a failing check and causes one restart and one wait line, and the approve on the second head has only a passing, a pending and a cancelled check, ends `approved`, and adds no restart, no read of a run object and no wait line

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The end of a run whose restart turns green | decided (D-1) |
| S-2 | The next build after a second failure | decided (D-11) |
| S-3 | The detail line of `terminal: approved` | decided (D-13) |
| S-4 | The PR's run block | decided (D-13) |
| S-5 | The log during the wait | decided (D-13) |
| S-6 | The restart that GitHub shows on the PR | decided (D-6) |
| S-7 | A stop signal during the wait | decided (D-5) |
| S-8 | `RUN_LANE_TIMEOUT` | decided (D-4) |
| S-9 | The header of `run.sh`, the skill text and the config docs | decided (D-16) |
| S-10 | A red check from another CI system | decided (D-18) |
| S-11 | Slugs and exit codes | out-of-scope — the change adds none. |
| S-12 | `/dev-pipeline:review` and `--handoff` | out-of-scope — neither reaches the scheduler's approve. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body was written. spec-reviewer: needs revision, with one blocker and six gaps. The blocker was the refused restart of a run that is still going, and D-3 settles it. D-7, D-10 to D-13 and D-18 settle the gaps. The probe ran in full and found three guess-points. D-11, D-12 and D-16 settle them.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the CI functions, the round loop, the terminal and the run block of `run.sh`, the fake `gh`, the suites with a red CI check, #1512's record, the records of #1202, #1203, #995 and #1019, the GitHub docs, gh's source and three real restarts of this repo.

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
