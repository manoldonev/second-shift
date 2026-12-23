# Decision record — #1512 A check red only in CI never reaches the build or the review

Receipt: v6

## Summary

The scheduler reads the PR's CI status before each build and before the review session. It hands every failing check to the next build, with its log. An approve on a head with a failing check starts another round and does not end the run. The scheduler never waits for CI.

Open regions: OR-1, the CI word in the report keeps its values. OR-2, an old gh gets the log through a second call. OR-3, a failed early PR lookup means no CI read.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | An approve on a head with a failing CI check | The run does not end `approved`. The next build gets the failing check. The scheduler decides this, not the review. The verdict grammar does not change. Case (x6) in `run-claim-selftest.sh` and case (ci3) in `run-ci-selftest.sh` change to match. | user-answered | intent |
| D-2 | CI still running at the read | Read once and never wait. A pending check is not red, and the run goes on. | user-answered | intent |
| D-3 | Which checks count as red | Every check in the `fail` group of `gh pr checks`, required or not. The run's own `second-shift/review` status does not count. A cancelled check does not count. Departs from the ticket's Expected item 1: "A red required check is handed to the build". The row counts every failing check. | user-answered | intent |
| D-4 | What the build gets for a red CI check | The check's name, its link and the `findings_excerpt` of its log. The scheduler also saves the full log in the run's scratch directory and names its path. A check that is not a GitHub Actions job gets its name and link only. So does a job whose log cannot be downloaded. run: `gh api --allow-escape-sequences repos/manoldonev/second-shift/actions/jobs/156278479293/logs` → 1651 lines, the failing group starts 591 lines from the end. From: F-23 | user-answered | intent |
| D-5 | From which build on CI is read | Before every build prompt when the branch has an open PR. This includes the first build of a relaunch, and the `--handoff` prompt. With no open PR, nothing is read. `PR` is empty before the first build of a launch, so that read must look the PR up. Departs from the ticket's Expected item 1: "From the second round on". The row reads CI in round 1 too when a PR is open. | user-answered | intent |
| D-6 | How the review sees CI | The scheduler reads CI just before it starts the review session. The prompt gives the state. A red lists each failing check with its link. The prompt says that a CI red is not a finding by itself, but the review can use it to find a cause in the diff. Pass 1, the plain review and the manual `/dev-pipeline:review` do not change. | user-answered | intent |
| D-7 | Which budget a CI red spends | A round, never the checks-red counter. After needs-work the next build is due anyway, so nothing extra is spent. An approve with a failing check in the last round ends `rounds-spent`, and the message names the check. Departs from the ticket's Expected item 1: "like a local red". A local red spends the checks-red counter. | user-answered | intent |
| D-8 | A CI red with a cause outside this repo's code | The build prompt says: push nothing, and give the reason in a PR comment. When this launch already has a verdict, the run ends with the existing `no-progress` stop. Its message names the failing check. This also applies after an approve. The approve verdict stays on the PR. The scheduler re-runs no CI job. | user-answered | intent |
| D-9 | Which head a CI read describes | The PR's current head. gh gives no SHA with the checks. The scheduler already compares origin's head with `HEAD_SHA` before the review and after the verdict. run: `gh pr checks --help` → JSON fields: bucket, completedAt, description, event, link, name, startedAt, state, workflow. From: F-9 | codebase-derived | fact |
| D-10 | CI that cannot be read | The run goes on and does not count CI as red. It logs gh's error. The report keeps the word `unavailable`. A repo with no CI gives the same exit code as an error. run: `gh pr checks 1101 --required --json name` → no checks reported, rc 1. From: F-11 | user-answered | intent |
| D-11 | What the fake gh can serve today | Only `name` and `state`, and only one failing check named `ci`. The new cases need `bucket`, `link`, pending and cancelled checks, a failed read, and a job log. run: `grep -n 'ci-red' plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → `echo '{"name":"ci","state":"FAILURE"}'`. From: F-12 | codebase-derived | fact |
| D-12 | How a job log can be downloaded | Through the REST endpoint `actions/jobs/<id>/logs`, where the id is the last part of the check's link. gh 2.97.0 and newer refuse that output without `--allow-escape-sequences`. `gh run view --log-failed` refuses a finished job's log while its run is still going. run: `gh api repos/manoldonev/second-shift/actions/jobs/156278479293/logs` → 0 lines, "pass --allow-escape-sequences to output it anyway" | codebase-derived | fact |
| D-13 | A first build of a relaunch that pushes nothing on a CI red | The existing stop does not change. Round 1 still gets its review. If the check is still red after it, the next build runs and the run can then end `no-progress`. Departs from AC-6: "The run then ends `no-progress`". The row lets the first round of a launch get its review first. | user-answered | intent |
| D-14 | Where the full CI log goes on a hand-off | In the run's state directory, beside the prompt file. The prompt names that path. A hand-off has no scratch directory. Departs from AC-1: "the path of the full log in the run's scratch directory". The row uses the state directory on a hand-off. | user-answered | intent |
| D-15 | What the early PR lookup is used for | Only the CI read. A stop before the first build ends leaves the PR body as it is today. The lookup does not set the PR that `terminal` reports to. | user-answered | intent |
| D-16 | Which read decides an approve, and what the next build gets | The scheduler reads CI again right after an approve binds. A failing check in that read holds the approve back, and the next build gets that same read. No second read replaces it. Added in build: a second read before the build can fail or show a re-run as pending, and the build would then get an approve with no failing check, so the scheduler keeps the read behind one internal flag. | user-delegated | intent |
| D-17 | How many log files a build gets | One file for each build, `ci-<build>.log`. It holds the full log of each failing job, each under a line that names the check. Added in build: one file lets the existing 200 KB cap of `findings_excerpt` cover all failing jobs together. | user-delegated | intent |
| D-18 | A held approve when the cost ceiling is passed | The run ends `cost-spent`, as after a needs-work. The message says that the head is approved and names the failing check. Added in build: the next round needs a paid build, and the ceiling is checked before every paid round. | user-delegated | intent |
| D-19 | The log download on a gh that does not know `--allow-escape-sequences` | The scheduler asks with the flag first. When gh answers that the flag is unknown, it asks once more without the flag. Any other failure is not retried. This reverses the OR-2 default. Added in build: AC-1 asks for the log whenever it can be downloaded, and gh 2.96.0 can download it without the flag, so the unit is one fallback call. | user-delegated | intent |

Options weighed:

- D-1: (a) send it back to the build — one more build and review on such a head, and a flaky check can cause one for nothing; (b) No new mechanism: the approve stands — costs nothing, loses the 3 of 11 CI-failed heads that were approved; (c) the review must refuse it — depends on the model and needs a new kind of finding. The operator chose (a) because the ticket's complaint is that nobody tells the build.
- D-2: (a) No new mechanism: read once — costs no time, loses reds that appear after the read (3 of 11 measured heads); (b) wait only before ending as approved — up to about 12 minutes on a normal approve, adds a timeout and a poll loop; (c) wait after every verdict — catches all 11, waits in every round and breaks the never-idle-block rule. The operator chose (a) because it follows that rule and still catches most reds.
- D-3: (a) every failing check — catches 8 of 11 with no wait, works without branch rules, a flaky optional check also reaches the build; (b) required checks only — catches about 4 of 11, and a summary job's log says only `exit 1`; (c) required, else every one — covers repos with no branch rules, has the misses of (b) here. The operator chose (a) because it catches the most reds and works in every repo.
- D-4: (a) name, link and log excerpt, with the full log file — one file per red job, no new permission; (b) No new mechanism: name and link only — loses the reason for the failure, because the build cannot open a link; (c) let the build fetch the log — a wider permission for every lane build; (d) the excerpt alone — names the suite, not the failure; (e) a longer excerpt — 100 to 200 KB in the prompt, and it can still miss. The operator chose (a) because the build then can find the failing test.
- D-5: (a) every build once a PR is open — one PR lookup per launch; (b) round 2 on — loses the first build of each relaunch. The operator chose (a) because a relaunch starts at round 1 with no memory.
- D-6: (a) the review session, as information — one read before the session; (b) all three sessions — mostly pending at that time, changes two shared prompt files; (c) the review session with the failing log — a download per red job before each review. The operator chose (a) because the scheduler, not the review, sends a red back.
- D-7: (a) No new mechanism: a round — the round limit stays a true limit on reviews, a last-round red ends `rounds-spent`; (b) the checks-red counter — up to 2 more reviews beyond the round limit; (c) a round, but the last one approves — says approved on a head it would have sent back earlier. The operator chose (a) because it keeps the limit on paid reviews.
- D-8: (a) the build may push nothing and the run stops — costs one build session; (b) No new mechanism: treat it as any red — loses the honest stop, because the prompt pushes the build to change code; (c) the scheduler re-runs the failed job — adds a retry, a CI write and a wait. The operator chose (a) because many red rounds here came from a runner that never started.
- D-10: (a) go on and say so — an outage can hide a red for one round; (b) stop unless gh says "no checks" — a short network error can end an approved run. The operator chose (a) because repos without CI must work as before.
- D-13: (a) No new mechanism: review once first — costs one more review and build when the red stays; (b) stop at once — saves them, adds a second stop rule, and a relaunch for a fresh review ends without one. The operator chose (a) because a re-run CI job can turn green meanwhile.
- D-14: (a) the run's state directory — a file of about 150 to 250 KB per red job stays there; (b) no full log on a hand-off — nothing extra is stored, and the session downloads the log itself. The operator chose (a) because the state directory stays after the scheduler exits.
- D-15: (a) only read CI — the PR body stays as today; (b) write the report — replaces the previous run's report with one that has no verdict. The operator chose (a) because the ticket does not ask for a new write.
- D-16: (a) keep the read that held the approve — one internal flag, and the build always gets the failing check; (b) No new mechanism: read again before the build, as every build does at `plugins/dev-pipeline/skills/run/run.sh:2539` — a failed read or a re-run job leaves the build with nothing to fix. the build chose (a) because AC-4 says that the next build gets the failing check.
- D-17: (a) one file for all failing jobs — one cap covers them, and a reader searches for the check's line; (b) one file for each job — easier to open alone, but the prompt grows by up to 200 KB for each job. the build chose (a) because it reuses the existing excerpt and its cap.
- D-18: (a) end `cost-spent` — the ceiling keeps its meaning, and a red caused by a runner needs a relaunch; (b) end `approved` — contradicts D-1; (c) run the next round anyway — spends past the ceiling. the build chose (a) because the ceiling already stops every round that is not an approved end.
- D-19: (a) one more call without the flag, only when gh does not know the flag — an older gh gets the log, and a newer gh makes no extra call; (b) No new mechanism: keep the one flagged call at `plugins/dev-pipeline/skills/run/run.sh:1962` — a build on an older gh gets no log that AC-1 promises; (c) read the gh version first — adds a call to every read and a version number to maintain. the build chose (a) because it delivers the log on both kinds of gh with one call more on the older one.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The one-word CI value in the run block | reversible-default-and-flag |
| OR-2 | The log download on gh 2.96.0 or older | reversible-default-and-flag |
| OR-3 | An early PR lookup that fails or finds two PRs | reversible-default-and-flag |

OR-1 default: the report keeps its five words (`red`, `green`, `pending`, `none`, `unavailable`). `red` covers the same checks as D-3. A cancelled check keeps reading `pending`. The agent chose this default. Reversing it costs a few lines in `ci_status`, because nothing parses the word.

OR-2 default: the scheduler passes `--allow-escape-sequences`, and asks once more without it when gh does not know the flag (D-19). The build changed the first default, which gave the build no log on an older gh. Reversing it costs one line.

OR-3 default: the scheduler logs the problem, reads no CI and starts the build. The lookup after the build keeps its stops. The agent chose this default. Reversing it costs one stop before the build.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a relaunch on a branch with an open PR and a failing check that is not required puts the check's name, link, log excerpt and full log path in the first build prompt, and a failed log download leaves the name and the link
AC-2: the review session's prompt lists the failing check with its link and says that a CI red is not a finding by itself, and the pass 1 and plain prompts carry no CI state
AC-3: a needs-work round on a CI-red head with green local checks puts the failing check in the next build prompt (a `run-ci-selftest.sh` case)
AC-4: an approve on a CI-red head starts the next round and its build prompt carries the check, and with no round left the run ends `rounds-spent` with the check's name in the message
AC-5: on a head with one failing, one pending and one cancelled check and the run's own failing status, only the failing check reaches the build, an approve on a head with no failing check ends `approved`, and a failed CI read is logged with gh's error and the run goes on
AC-6: after a verdict of the same launch, a build that pushes nothing on a CI-red head ends the run `no-progress` with the check's name in the message, and the build prompt states when to push nothing

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The red CI check in the build prompt | decided (D-4) |
| S-2 | The build prompt's text for an unfixable CI red | decided (D-8) |
| S-3 | The CI state in the review session's prompt | decided (D-6) |
| S-4 | The first build prompt of a relaunch | decided (D-5) |
| S-12 | The build prompt of a hand-off | decided (D-14) |
| S-13 | The PR body after an early stop | decided (D-15) |
| S-5 | The outcome of an approve with a failing check | decided (D-1) |
| S-6 | The `rounds-spent` message after a red last-round approve | decided (D-7) |
| S-7 | The `no-progress` message on a CI red | decided (D-8) |
| S-8 | The log line when CI cannot be read | decided (D-10) |
| S-9 | The CI word in the PR's run block | out-of-scope — its values stay, under the OR-1 default |
| S-10 | The fake `gh pr checks` that the run suites share | decided (D-11) |
| S-11 | Stop names and exit codes that callers read | out-of-scope — the change adds no stop name, flag or exit code |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body was written. spec-reviewer: needs revision, with one blocker. The interview resolved the blocker and the open gaps. The operator approved the rewrite of the Expected list as AC-1 to AC-6. The probe ran in full. The operator answered 3 of its points, and OR-2 and OR-3 hold 2.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the round loop, the CI read, both prompts and the fake gh. Measured CI end times against 103 lane verdicts.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: historical-replay opus 6 · github-signal opus 6 · loop-state-walk opus 6 · receiving-seats opus 6 · premortem opus 6
Tally: rows added 3 · snapshot claims overturned 0 · questions added 1 (D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | historical-replay | PR #1470 fits the run the ticket describes best (comments on #1466). | new | not material — it names the source run only |
| F-2 | historical-replay | On 5 of 6 red heads of #1470 the red was readable by the verdict (check-runs of each head). | already-had | already had — D-2 |
| F-3 | historical-replay | CI settles at a median of 13.2 minutes after the push, and the verdict lands at 12.5 (172 rounds). | already-had | already had — D-2 |
| F-4 | historical-replay | Before the review started, CI was pending in 64 of 85 rounds. | already-had | already had — D-6 |
| F-5 | historical-replay | 24 of 32 red rounds had a cancelled macOS shard and no failed test (run 47159034889). | already-had | already had — D-8 |
| F-6 | historical-replay | The three required checks come from a ruleset, and two are summary jobs (`rules/branches/main`). | already-had | already had — D-3 |
| F-7 | github-signal | A required summary check is absent from `gh pr checks --required` until its jobs end (#1564). | already-had | already had — D-3 |
| F-8 | github-signal | gh's `bucket` counts TIMED_OUT and ACTION_REQUIRED as failures, and `ci_status` does not (aggregate.go). | already-had | already had — D-3 |
| F-9 | github-signal | The `gh pr checks` output does not name the head it describes (`gh pr checks --help`). | new | became D-9 |
| F-10 | github-signal | The red summary job's log does not name the failing suite (job 151056749170). | already-had | already had — D-4 |
| F-11 | github-signal | No CI, no required checks and a failed login all exit 1 (`gh pr checks`). | new | became D-10 |
| F-12 | github-signal | The fake gh serves only `name` and `state` (`run-selftest-lib.sh`). | new | became D-11 |
| F-13 | loop-state-walk | An approve leaves the loop before anything reads CI (`run.sh:2624`). | already-had | already had — D-1 |
| F-14 | loop-state-walk | On #1556 a shard was red at each spawn while the required check was pending. | already-had | already had — D-3 |
| F-15 | loop-state-walk | The checks-red counter and the round budget lead to different stops (`run.sh:2349`). | already-had | already had — D-7 |
| F-16 | loop-state-walk | A build that pushes nothing ends `no-progress`, and the message omits the CI red (`run.sh:535`). | already-had | already had — D-8 |
| F-17 | loop-state-walk | A relaunch starts at round 1 with empty findings and no PR number (`run.sh:2466`). | already-had | already had — D-5 |
| F-18 | loop-state-walk | CI is read once because a wait cost the review its wall-clock time (commit 0126473e). | already-had | already had — D-2 |
| F-19 | receiving-seats | The build's allowlist lets it open no log link (`run.sh:1590`). | already-had | already had — D-4 |
| F-20 | receiving-seats | Pass 1 and the plain review can use only text in their prompt (`plain-review.sh`). | already-had | already had — D-6 |
| F-21 | receiving-seats | The verdict grammar has no place for a CI red (`verdict-check.sh`). | already-had | already had — D-6 |
| F-22 | receiving-seats | The required red check's own log does not hold the cause (job 156283768745). | already-had | already had — D-3 |
| F-23 | receiving-seats | The last 150 lines of a CI log miss the failure in 8 of 10 jobs (`run.sh:2371`). | already-had | became D-4 |
| F-24 | receiving-seats | Whether the build can reproduce a CI red depends on its kind (`ci.yml`). | new | not material — the full log file serves every kind |
| F-25 | premortem | A single read at round 2 on #1556 finds the required check unfinished. | already-had | already had — D-2 |
| F-26 | premortem | An approve in round 1 never reaches the new code (`run.sh:2624`). | already-had | already had — D-1 |
| F-27 | premortem | The build gets a link it cannot open, to a log without the failure (`run.sh:1590`). | already-had | already had — D-4 |
| F-28 | premortem | An infrastructure red spends paid builds (run 49363560582). | already-had | already had — D-8 |
| F-29 | premortem | A consumer that requires `second-shift/review` would see its own verdict as a red check (`docs/team-rollout.md`). | already-had | already had — D-3 |
| F-30 | premortem | "Required" means nothing on a repo with no required checks (`gh pr checks --required`). | already-had | already had — D-3 |

### Snapshot

    # Snapshot — #1512, before the pool is read

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | What a red CI check does to an approve | open question. Today an approve ends the run `approved` with CI red |
    | D-2 | Pending CI at the read | open question. Recommend no wait |
    | D-3 | Which red checks count | open question. The ticket says required. Recommend every failing check |
    | D-4 | What the build is given | open question. The ticket says the log link. The build cannot open a link |
    | D-5 | When CI is read for the build | open question. The ticket says from round 2. A relaunch restarts at round 1 |
    | D-6 | What the review sees, and in which session | open question. Recommend the review session only, read just before it starts |
    | D-7 | Which budget a CI red spends | open question, after D-1 |
    | D-8 | A CI red the build cannot fix | open question. Today a build that pushes nothing ends `no-progress` |

    Facts held:

    - ci_status is the only CI read, in write_run_block. Nothing branches on its word.
    - ci_status leaves out the lane's own `second-shift/review` status.
    - Case (x6) in run-claim-selftest.sh pins that CI is never waited on, with CI red and an approve.
    - `gh pr checks --json` has `bucket` and `link`. Bucket `fail` is ERROR, FAILURE, TIMED_OUT and ACTION_REQUIRED. CANCELLED is its own bucket.
    - `gh pr checks` exits 1 when a head has no checks.
    - This repo requires lint-and-selftests, pr-gates and selftests (macos, bash 3.2). Two of them are aggregate jobs over shards. An aggregate's own log only says `exit 1`.
    - The build allowlist grants no `gh run view` and no `gh pr checks`.
    - findings_excerpt keeps the last 150 lines of each red check.
    - Of 103 reviewed lane heads, 11 had a failed ci run. The run had ended by the verdict on 4. A failed job had ended by the verdict on 8. Three of the 11 were approves.
    - ROUND, FINDINGS and RED_LOG start empty on every launch.

</details>
