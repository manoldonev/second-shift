# Decision record — #1846 Replay kit and session audit: follow the lane's outsider session

Receipt: v8

## Summary

The replay kit runs the outsider session of #1843 in its lane arm, with the same retry and the same stop. In its review-lead arm it covers the session that #1844 will start, and it shows whether that session ran. The session audit reads the outsider session as one of the lane's blind reviews. No lane run and no review changes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: the "outsider session" is the third blind session of #1843. The "kit" is `plugins/review-toolkit/evals/review-replay-eval/`. The "audit" is `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs`. Rows of other records are written "#1843 D-n" and "#1844 D-n".

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What this ticket covers | The replay kit and the session audit, as their own ticket after #1843. No change to `run.sh`, the join, the outsider prompt, the review rules or review-lead. A scored replay starts only on the operator's word. | user-answered | intent |
| D-2 | review-lead's arm of the kit, and the order of the builds | The arm is part of this ticket. #1846 is built after #1843 and before #1844. The replay of #1844 needs both arms on its head. The names come from #1844 D-30 and D-21, because that code does not exist yet. run: `gh issue view 1844 --json body --jq .body \| grep -c 'The replay kit must know the outsider session first, #1846'` → 1. From: F-25 | user-delegated | intent |
| D-3 | How the lane arm runs the outsider session | As the review round of `run.sh` does, in the same order. After pass 1 and the plain review started, `lane-review.sh` calls `outsider_due`. When it returns 0, `blind_start outsider` starts the session. The arm collects pass 1 and the plain review first, then calls `outsider_draft`. When pass 1 did not start, no outsider session starts in that round. `review_prompt` and `joined_post` read the draft by themselves and hand the join its flags. A good draft of round 1 is used again in round 2. | user-delegated | intent |
| D-4 | The outsider session fails in the lane arm | `outsider_draft` runs only that session once more, and returns 1 after a second failure. A failure is a session that did not start, ran past its bound, or returned no verdict or no `## Findings` line. The arm then stops, also when pass 1 failed in that round. It starts no second round and posts nothing. By then each session that it started is collected. `lane.status` holds one line, `miss: outsider-unbound — <why>`, in the form of each other stop. The run record is `no-verdict`, as for each other miss. From: F-3, F-4, F-28 | user-delegated | intent |
| D-5 | What each try costs in the lane arm | `cost_usd` and `sessions` hold each try that left a result file. The second try has its own files with `-try2`, so no file is lost. A try that was killed leaves no price. The run record then names it under `unpriced`, such as `outsider-1`, so `cost_usd` reads as a lower bound. This holds for each session of the lane arm. The key is there only when a session has no price. The kit has no cost ceiling. `outsider_draft` asks `over_ceiling` before the retry, and that reads `COST_CEIL`, which the kit does not have. So `lane-review.sh` defines `over_ceiling` to answer no. Without this, each retry ends on an unbound variable. run: `grep -c COST_CEIL plugins/review-toolkit/evals/review-replay-eval/lane-review.sh` → 0. From: F-5, F-27 | user-delegated | intent |
| D-6 | The repo's visibility in a replay | The kit's local `gh` answers `repo view` with the visibility `PRIVATE`, and with a made-up `nameWithOwner`. The joined verdict then keeps its lines about old leaks, and the grader sees them. The verdict stays on the machine. `repo_private` first reads `nameWithOwner` and then the visibility, and each failed read counts as not private. Without an answer, `joined_post` takes the old-leak lines out of each replay. run: `bash plugins/review-toolkit/evals/review-replay-eval/gh repo view a/b --json visibility` → unknown command "repo" for "gh" | user-delegated | intent |
| D-7 | What `--lane-at` needs of an older commit | `outsider_due` and `outsider_draft` are required only when that commit's own `lane-review.sh` calls them. This checkout must have them. No new entry goes into `RUN_VARS`. A commit from 4887749e, the merge of #1843, up to this ticket is accepted. Its lane arm starts no outsider session, and the README says so. Today one new required name refuses each older commit. run: `grep -c 'missing = \[n for n in RUN_NEEDS if n not in names\]' plugins/review-toolkit/evals/review-replay-eval/replay.py` → 1. From: F-7, F-10, F-26 | user-delegated | intent |
| D-8 | Which folders the sandbox rules get | Lane arm: `blind/outsider-<n>/tree` and `blind/outsider-<n>-try2/tree`, for rounds 1 and 2. review-lead arm: `tmp/plain-review-<head>-outsider/tree`. The other arms get none. A missing folder leaves the run `ok` and loses only the session's transcript, so the test reads the transcript and the rules. The folders also count for the present path-length check. On Linux that check then refuses an out path up to 9 characters sooner, because a longer name loses the transcript. macOS does not change. run: `session_cwds` for a review-lead run → `checkout` and `tmp/plain-review-<head>/tree` only. From: F-22, F-29 | user-delegated | intent |
| D-9 | How a case says that it needs the session, and what the run record shows | The present `tags` list of `case.json` takes one more value, `outsider`. No new field. Inputs: the tag (optional), and the files `status` and `verdict.md` in the outsider folder. Outputs: `steps.outsider` in the run record. It is true when `status` reads `ok` and `verdict.md` has a `## Findings` line. The key is there only when the commit has the step (D-10) and the case has the tag, or when the outsider folder exists. Else the record has the three steps of today. Errors: with the key false, a run that has a report is `incomplete`, and `detail` holds `outsider did not run`. | user-delegated | intent |
| D-10 | How the kit knows that a commit's review-lead has the outsider step | A file under `plugins/review-toolkit/skills/review-lead/` of the replayed commit names `outsider-review.md`. #1844 D-21 makes review-lead start the session from that prompt file. Any other commit is judged as today, and none is refused. | user-delegated | intent |
| D-11 | The cost of a retry in the review-lead arm | The second try clears the folder of the first, so the first price is lost. The shim has stored the id of each session. So the first try stands under `unpriced`, and `cost_usd` is a lower bound. A first try that left neither a result file nor a transcript makes the run `incomplete`, as for each other session. This works today, and a selftest case covers it. run: `grep -c 'echo "$sid" >> "$REPLAY_SESSIONS"' plugins/review-toolkit/evals/review-replay-eval/claude-shim.sh` → 1, and `grep -c 'rm -f "$out"/{why,status,verdict.md' plugins/dev-pipeline/tools/plain-review.sh` → 1 | codebase-derived | fact |
| D-12 | How the selftests reach the session | One new patch, `fixture/route.patch`, adds a public route. The suites make a flagged case from it in their temp folder. The two present cases stay, and `rename` proves the unflagged path. Neither is flagged (D-17), so the present counts stay. The fake knows the outsider prompt by `You answer one question only: what can an outsider do`. It can fail once, fail twice, and return no findings section. The older commit of a test has no outsider function in its `run.sh`. The review-lead suite makes one commit with the outsider step and one without, whatever this checkout has. From: F-12, F-19, F-20, F-21 | user-delegated | intent |
| D-13 | Where the audit learns the kind `outsider` | In each place of `sweep.mjs` that names `pass1`: the first sentences, the common folder names, the parts of lane names, the name mask, the spawned names, the blind flag, the folders of a manual review, the cost files, the blind count and the kinds. So a session with no name, from a manual review, counts too. The outsider prompt and the pass-1 prompt have the same first sentence. So the opening of the outsider kind holds the second sentence too, `Two other sessions review it for completeness and correctness.`, and the audit looks for it before that of `pass1`. The kit's outsider folders are common names. run: `grep -c 'before it merges. Two other sessions review it' plugins/dev-pipeline/skills/run/outsider-review.md` → 1. run: `grep -cE "pass1\|PASS1" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → 10. From: F-13, F-15, F-17, F-18, F-30 | user-delegated | intent |
| D-14 | What the README of the kit says | The outsider session and its retry in the lane arm, the stop `outsider-unbound`, the tag `outsider`, the step and the `unpriced` key in the run record, and the commits of D-7 whose lane arm has no outsider session. The tag's text says that a case whose change is critical needs it before a replay of review-lead. | user-delegated | intent |
| D-15 | What the kit takes from the merged `run.sh` | The functions `outsider_due <attempt>`, `outsider_draft <attempt> <pid>` and `repo_private`, and the line that starts `OUTSIDER_PID`, `OUTSIDER_DRAFT`, `OUTSIDER_HEAD` and `OUTSIDER_WHY` as empty, come along by themselves. `OUTSIDER_PROMPT_FILE` does not, so `lane-review.sh` sets it beside the two other prompt files. `outsider_due` handles the exit codes of `outsider-signals.sh`: 1 is not flagged, 0 and 2 are. run: `grep -cE '^(outsider_due\|outsider_draft\|repo_private)\(\) \{' plugins/dev-pipeline/skills/run/run.sh` → 3. run: `grep -c '^OUTSIDER_PID=""; OUTSIDER_DRAFT=""; OUTSIDER_HEAD=""; OUTSIDER_WHY=""$' plugins/dev-pipeline/skills/run/run.sh` → 1. From: F-11 | codebase-derived | fact |
| D-16 | The names of the lane's outsider session | The kind is `outsider`. The folder is `outsider-<attempt>`, and the second try is `outsider-<attempt>-try2`. The result file, the draft and the session name follow the same pattern: `outsider-1-try2.json`, `outsider-verdict-1-try2.md`, `<issue>-outsider-1-try2`. The manual review's folder ends in `-outsider`. run: `grep -c 'a="$1-try2"' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-17 | Which fixture cases the script flags | Neither `discount` nor `rename`. A new file `src/routes/invite.js` with `app.get('/invite', …)` is flagged. run: `bash plugins/dev-pipeline/tools/outsider-signals.sh <repo with the patch> main <head>` → exit 1 for `discount.patch`, exit 1 for `rename.patch`, exit 0 with `path`, `route` and `effect` for the new route | codebase-derived | fact |

Options weighed:

- D-1: (a) Cut the replay kit out — a small ticket of its own, built after #1843; (b) Build it whole — #1843 touches about 17 files and can run out of its review rounds. The operator (user-answered) chose (a) because it was the recommended option. Operator: "all as recommended"
- D-2: (a) both arms here — one build opens the kit, and #1844 finds it ready; (b) the review-lead arm in #1844 — that build changes the review and its measure at once. The agent (user-delegated) chose (a) because the replay needs both arms before #1844 merges. The ticket had this arm under Out, and its text was amended first.
- D-3: (a) the order of `run.sh`, with its functions — a replay shows what a lane run does; (b) a session of the kit's own — the two can differ unseen. The agent (user-delegated) chose (a) because the ticket asks for the same calls.
- D-4: (a) retry that session, then stop at once — the scheduler does the same (#1843 D-4 and D-20); (b) an ordinary miss, which repeats the round — up to four tries, and a verdict where the lane would stop. The agent (user-delegated) chose (a) because a replay must end as the lane does. The operator chose the retry and the stop for the lane.
- D-5: (a) count each result file, and name a killed try under `unpriced` — the review-lead arm has that field today; (b) name it in `lane.log` alone — the record looks complete and is too low. The agent (user-delegated) chose (a) because the ticket says that each try counts.
- D-6: (a) always `PRIVATE` — the lines stay in the graded text; (b) a field in `case.json` — each case must set it; (c) no answer — the lines vanish from each replay. The agent (user-delegated) chose (a) because nothing leaves the machine.
- D-7: (a) require the new functions only where the commit calls them — older commits still run, and a rename in `run.sh` is still caught; (b) add them to the one list — each older commit is refused, against AC-4; (c) leave them off — a rename shows only in a paid run. The agent (user-delegated) chose (a) because it keeps both.
- D-8: (a) list each folder that a try can use; (b) allow every folder under `blind` — wider than the sessions need. The agent (user-delegated) chose (a) because the kit lists its folders today.
- D-9: (a) a value of the present `tags` list — the case's author sets it once, and `score --tag outsider` works too; (b) the flag script of #1843 decides — it flags about 4 in 10 code PRs, so healthy control runs would drop out; (c) each run without the session is `incomplete` — the same, for each control. The agent (user-delegated) chose (a) because review-lead decides by itself when it needs the session.
- D-10: (a) look for the prompt's file name in the skill — no list of commits to keep; (b) a stored first sha — somebody must update it. The agent (user-delegated) chose (a) because review-lead must name that file to start the session.
- D-12: (a) one patch, with the case made in the suites — the present counts stay; (b) a third case in `fixture/cases` — each present count changes. The agent (user-delegated) chose (a) because fewer lines change.
- D-13: (a) each place that names `pass1` — the audit reads the session as it reads the others; (b) the session name alone — the name is masked wrongly and the counts leave it out. The agent (user-delegated) chose (a) because a probe showed (b) to fail.
- D-14: (a) the facts that a person needs to start or read a replay; (b) the lane arm alone — nobody learns of the tag. The agent (user-delegated) chose (a) because the operator writes the cases.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: on a flagged case, the lane run holds four sessions, and a blocker that only the outsider session raised stands in the posted verdict. The check is red when that session did not start
AC-2: on an unflagged case, the lane run holds the three sessions of today and the same joined verdict
AC-3: when the session fails once, the run posts its verdict, and its cost and sessions hold both tries. When it fails twice, no comment is posted, `lane.status` starts with `miss: outsider-unbound`, no second round starts, and the cost holds each session. A try that was killed at its bound stands under `unpriced`
AC-4: a commit whose `run.sh` and `lane-review.sh` have no outsider step replays to a verdict with three sessions. This checkout is refused when its `run.sh` lacks a function that its `lane-review.sh` calls
AC-5: the sandbox rules of a lane run let each outsider try write its own transcript folder. In the real sandbox, an outsider session reads its tree and its transcript, and a file outside the rules is refused
AC-6: sessions named with the outsider kind, first and second try, are matched as spawned lane sessions and counted as blind reviews. The ticket number in the name is masked, the kind stays readable, and the cost file is summed. A session with no name that starts with the outsider prompt's first sentence counts too
AC-7: the sandbox rules of a review-lead run let the outsider session write its own transcript folder. In the real sandbox, that session writes and reads its transcript
AC-8: on a commit with the step, a run of a tagged case without the session is `incomplete`, and `detail` names the outsider step. With the session it is `ok`, and `steps.outsider` is true. A session that started and failed twice makes the run `incomplete`, also with no tag. With no tag and no session, the run is `ok` with the three steps of today
AC-9: on a commit without the step, a run of a tagged case is `ok` with the three steps of today, and `--lane-at` accepts the commit

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `lane.status` and the run's `detail` after two failures | decided (D-4) |
| S-2 | The run record and the tag of a case | contract (D-9) |
| S-3 | Cost and sessions in the run record | decided (D-5) |
| S-4 | The verdict's old-leak lines in a replay | decided (D-6) |
| S-5 | A refusal of `--lane-at` | decided (D-7) |
| S-6 | The audit's report and digests | decided (D-13) |
| S-7 | The kit's README | decided (D-14) |
| S-8 | A replay started by an arm other than these two | out-of-scope — it starts no outsider session |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, then amended for the review-lead arm. spec-reviewer: implementable once #1843 is merged, with nine gaps that the code or the records settle. #1843 merged as 4887749e, and the rows were then checked against its code. The implementability probe ran on the finished record. It found one guess-point, the cost of a killed try, which is settled in D-5 as the ticket says. After #1843 merged, the probe ran again on the refreshed record. It found two, both settled by today's code, in D-8 and D-11. It reported each criterion as covered.

Split: not split. The change has three parts: the lane arm, the review-lead arm and the audit. The first two edit the same files. The audit is one script and its suite, too small for a run of its own. The build changes about 12 files, five of them tests or fixtures.

Explore: done. Read the kit, its four suites, the fake session, the review round of `run.sh`, `plain-review.sh`, the audit, and the records of #1843 and #1844. Read the merged code of #1843 and ran its flag script on the fixtures. Ran the lenses' probes again on `--lane-at` and on the audit.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: round-state-walk opus 6 · mixed-commit-matrix opus 6 · audit-identity-trace opus 6 · can-the-tests-go-red opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 0 · questions added 0
Run: made on the ticket before the review-lead arm joined it. That arm rests on #1844 D-30 and on the code. The coordinating session ran it before this intake read the ticket, so the snapshot was written after the pool was read.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | round-state-walk | Two loops, in `run.sh` and `lane-review.sh`, start the same sessions, and two tickets claim the kit | already-had | already had — D-1; #1843's body was amended since |
| F-2 | round-state-walk | No text fixes whether a retry repeats the session or the round (`lane-review.sh:53`) | already-had | already had — D-4, from #1843 D-20 |
| F-3 | round-state-walk | A session that never started, and a draft with no findings section, have no rule (`run.sh:1189-1219`) | new | became D-4 |
| F-4 | round-state-walk | The kit has two forms of a miss, and a stop can leave a sibling session unpriced (`lane-review.sh:22`) | new | became D-4 |
| F-5 | round-state-walk | The kit sums result files, so a second try with the same file name hides the first (`replay.py:773`) | new | became D-5 |
| F-6 | round-state-walk | A good outsider draft of round 1 would be thrown away in round 2 (`lane-review.sh:69`) | already-had | already had — D-3, from #1843 D-20 |
| F-7 | mixed-commit-matrix | One new name in `RUN_NEEDS` or `RUN_VARS` refuses each older commit (`replay.py:63`) | new | became D-7 |
| F-8 | mixed-commit-matrix | The oldest commit that `--lane-at` accepts is the kit's first one | not material | not material — it changes no choice |
| F-9 | mixed-commit-matrix | The named commit gives its own step order, and this checkout gives the rules (`replay.py:992`) | not material | not material — it is how the kit works, and D-7 keeps it |
| F-10 | mixed-commit-matrix | A commit after #1843 and before this ticket starts no outsider session, unseen | new | became D-7 |
| F-11 | mixed-commit-matrix | The extraction drops a new global without an error (`replay.py:236`) | new | became D-15 |
| F-12 | mixed-commit-matrix | The older commits of the selftests are copies of today's tree (`replay-arms-selftest.sh:145`) | new | became D-12 |
| F-13 | audit-identity-trace | The lane kinds stand in 8 places of `sweep.mjs`, with no shared list | new | became D-13 |
| F-14 | audit-identity-trace | Today the audit drops a session of an unknown kind (`sweep.mjs:2037`) | already-had | already had — D-13 |
| F-15 | audit-identity-trace | With only two places changed, the name is masked wrongly and the counts leave the session out | new | became D-13 |
| F-16 | audit-identity-trace | `run.sh` builds the name, the folder and the cost file from the kind (`run.sh:1190`) | already-had | already had — D-13, from #1843 D-34 |
| F-17 | audit-identity-trace | The kit's folders other than `pass1-1` are masked as organization names (`sweep.mjs:71`) | new | became D-13 |
| F-18 | audit-identity-trace | The audit's selftest never reads the count of blind reviews | new | became D-13 |
| F-19 | can-the-tests-go-red | Neither fixture case is surely flagged (`fixture/discount.patch`) | new | became D-12 |
| F-20 | can-the-tests-go-red | The fake session tells kinds apart by phrases in a fixed order (`fake-claude.sh:19`) | new | became D-12 |
| F-21 | can-the-tests-go-red | The fake cannot fail once and then succeed (`fake-claude.sh:58-68`) | new | became D-12 |
| F-22 | can-the-tests-go-red | A folder missing from `session_cwds` leaves the replay `ok` (`replay.py:914`) | new | became D-8 |
| F-23 | can-the-tests-go-red | A new name in `RUN_NEEDS` refuses older commits, and no test sees it | already-had | already had — D-7, the same as F-7 |
| F-24 | can-the-tests-go-red | The audit drops an unknown kind and its cost file (`sweep.mjs:1363`) | already-had | already had — D-13 |
| F-25 | premortem | Nothing orders #1846 before #1844, whose replay needs the kit | new | became D-2 |
| F-26 | premortem | `--lane-at` can refuse an old lane or accept a wrong one | new | became D-7 |
| F-27 | premortem | The failed first try disappears from the cost | new | became D-5 |
| F-28 | premortem | A second failure written as an ordinary miss repeats the round (`lane-review.sh:83`) | new | became D-4 |
| F-29 | premortem | The sandbox suite reads no refused file in a lane session (`replay-sandbox-selftest.sh:203`) | new | became D-8 |
| F-30 | premortem | The manual review's sessions have no name, so AC-6 misses them (`sweep.mjs:722-732`) | new | became D-13 |

### Snapshot

    # Snapshot — #1846 (2026-12-29)

    The fan-out ran before this session started, so this register was not written before the pool. It holds only what the ticket body, the record of #1843 and the code gave.

    ## Register

    | ID | Decision | Resolution as it stands |
    | --- | --- | --- |
    | P-1 | What the ticket covers | The kit's lane arm and the audit; `run.sh` and the review rules do not change |
    | P-2 | How the lane arm starts the session | The calls of `run.sh`: the flag script, the session, its retry, the join with draft and records |
    | P-3 | The session fails twice | Nothing is posted; `lane.status` holds `miss: outsider-unbound` |
    | P-4 | The good draft in a second round | Used again, as #1843 D-20 says |
    | P-5 | `--lane-at` before the session existed | The commit is replayed without it |
    | P-6 | Sandbox | `session_cwds` gets the folder |
    | P-7 | Audit | The kind `outsider` joins `pass1` and `plain` |

    ## Facts held

    - The lane arm copies the order of the calls and takes the functions of `run.sh`.
    - #1843 fixes the prompt file, the kind, the folder and the session name (D-34), the script (D-13) and the flags of the join (D-21).
    - The kit's local `gh` answers no `repo view`.

</details>
