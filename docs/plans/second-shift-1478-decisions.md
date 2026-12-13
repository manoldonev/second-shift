# Decision record — #1478 A resumed lane launch reviews from the verdict an earlier launch read

Receipt: v6

## Summary

The first review of a `run.sh` launch becomes a later review when an earlier launch of the same issue read a verdict on the same PR. Its baseline is the reviewed sha in that launch's `verdict.tsv`, never a PR comment. With no usable baseline the review stays a full review, and the log says why. The later-round gate itself does not change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What gates in a later review round | Today's rule stays: a new `[blocker]` gates on any line, as #1374 D-16 decided. The changed-lines-only proposal is not built. | user-answered | intent |
| D-2 | Scope of this ticket | The resume gap and the stale header of `changed-lines.sh`. The gating evidence lives in https://github.com/manoldonev/second-shift/issues/1478#issuecomment-7674732442. | user-answered | intent |
| D-3 | Where a launch's first review gets its baseline | From the newest earlier `run.sh` launch's `verdict.tsv` for the issue. The sha is read from its stored body (field 2), and no comment is fetched again. No PR comment alone sets it. The manual `/dev-pipeline:review` is unchanged. run: `gh api repos/manoldonev/second-shift/issues/comments/7672184147 --jq '[.created_at,.updated_at]\|@tsv'` → 12:27:58Z vs 12:49:42Z: a minimize moves `updated_at`. From: F-25, F-26 | user-answered | intent |
| D-4 | First review with no usable baseline | A full review, as today. One log line names the reason. Nothing stops. This covers no candidate run dir, an empty PR URL, and a `changed-lines.sh` failure. | user-answered | intent |
| D-5 | Whether the seeded sha also sets `BOUND_SHA` | No. The seeded sha feeds only `later_review()`: the changed set, the later-review prompt block and the join's `--changed`. `BOUND_SHA` stays per launch, so the no-progress stop and a resume after a ticket edit keep working. | user-answered | intent |
| D-6 | Which state file holds the earlier baseline | `verdict.tsv` as it stands: the last verdict the scheduler read in that launch, bound or not. An empty file is skipped. A stored body whose line 3 is a `reason:` line is skipped. The walk then goes to the next older launch. | user-answered | intent |
| D-7 | How the prompt names the baseline | The echo at `run.sh:1329` is reworded to name the baseline as the head that the last verdict a `run.sh` launch read reviewed. It no longer says the PR's latest verdict. | user-answered | intent |
| D-8 | Log line for a seeded later review | Its own line: `review: a later review — the verdict launch <run-id> read reviewed <sha>; <n> changed range(s) since`. The in-launch line stays as it is. | user-answered | intent |
| D-9 | How a `verdict.tsv` proves it names the current PR | Field 3 must start with `$PR_URL` followed by `#`. An empty `PR_URL` gives no baseline. run: `grep -n 'x/pr/7' plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → 84: html_url `https://x/pr/7#verdict`, 89: pr view url `https://x/pr/7`. From: F-22, F-29 | user-answered | intent |
| D-10 | Test intent of AC-4 | holds. (lr2) already asserts that a resume whose first build pushes nothing is reviewed, with or without this change. From: F-24 | user-answered | intent |
| D-11 | Test intent of AC-6 | exempt. The header is comment text, and a grep guard over it is a prose-presence guard that docs/testing.md rules out. From: F-24 | user-answered | intent |
| D-12 | Which prompt text says "latest" | Only the echo at `run.sh:1329`, outside the `review-later-round` LOCKSTEP block, which starts at line 1332. That block stays unchanged. It still has the session read findings, notes and resolved lines from the newest lane verdict on the PR. run: `grep -n 'The latest one reviewed\|LOCKSTEP-BEGIN review-later-round' plugins/dev-pipeline/skills/run/run.sh` → 1329, 1332. From: F-13, F-14, F-15 | codebase-derived | fact |
| D-13 | Shape of `verdict.tsv` | One line, four tab-separated fields: the verdict, the body in base64, the comment URL, the comment id. `verdict()` writes it and truncates it on each call. Inputs: none — the walk only reads an existing file. Outputs: the stored body's reviewed sha and the comment URL. Errors: none — an empty file, a missing field or a body that fails a check skips that run dir. run: `awk -F'\t' '{print NF}' .claude/pipeline-state/run-1452/20261213T112957Z-93863/verdict.tsv` → 4 | codebase-derived | fact |
| D-14 | Existing selftest assertions this changes | (lr2)'s resume rows (lines 38-43) flip. (lr1) and (lr4) grep the sentence that D-7 rewords (lines 51, 86, 98). run: `grep -n 'The latest one reviewed' plugins/dev-pipeline/skills/run/run-later-round-selftest.sh` → 51, 54, 86, 98, 101. From: F-23 | codebase-derived | fact |
| D-15 | Fallback log line by case | No earlier run dir holds a `verdict.tsv`: today's line `review: a full review — this launch has bound no verdict yet`, so (lr1) stays green. Earlier dirs exist but none is usable, or `PR_URL` is empty: `review: a full review — no earlier launch read a usable verdict on PR #<n>`, plus the reason. Departs from the ticket's Sad paths: "`review: a full review — no earlier launch read a verdict on PR #<n>`" — the line says "a usable verdict" and applies only when earlier dirs exist. | user-answered | intent |
| D-16 | Other comments the change makes false | Corrected. `changed-lines.sh:10`, the comment of `later_review()`, the stage-6 line of the `run.sh` header and the later-review sentence of the run skill (`skills/run/SKILL.md:16`) name the new baseline source: an earlier launch's `verdict.tsv` or this launch's bound verdict. Departs from the ticket's Scope: "The header of `plugins/dev-pipeline/tools/changed-lines.sh` states the current gating rule." — four more texts change. Changed in build: the `run.sh` header at line 55 and the run skill at line 16 also said that only a verdict this launch bound gives the later review, and the change makes both false. | user-delegated | intent |

Options weighed:

- D-1: (a) keep today's rule — every completeness or correctness miss gates, at the cost of a rare long tail; (b) gate only on changed lines, open findings and new breaks of existing code — settles about 2 rounds sooner, but real AC and record misses on new code merge as notes; (c) gate unchanged-line blockers on severity — keeps most misses, settles almost nothing sooner, needs a new gating axis; (d) one full review, then delta reviews — settles fastest, never reads unchanged new code again. A hard cap with the rest as notes was dropped: `MAX_ROUNDS=3` exists, and #1468 was resumed through it 4 times. The operator chose (a) because merged history showed every unchanged-line blocker was a real completeness miss.
- D-2: (a) close #1478 and file the gap — keeps the ticket and its build aligned; (b) rescope #1478 to the gap — saves a ticket, and the gating decision lives in a comment; (c) close and drop the gap — no new mechanism, resumes keep re-raising accepted findings. The operator chose (b).
- D-3: (a) read the earlier launch's state — trusted, ignores later manual verdicts, so the set is wider; (b) the latest verdict in PR comments — picks up manual verdicts but reverses #1409's forgery guard; (c) no new mechanism — keep the full review on a launch's first round. The operator chose (a). On the late finding: (a) read field 2 with no re-fetch — immune to minimize, no API call; (b) re-fetch and test GraphQL `lastEditedAt` — notices edits, costs a call and a fake route; (c) keep the `updated_at` test — rejects every minimized verdict. The operator chose (a).
- D-4: (a) a full review with the reason logged — nothing stops; (b) stop the launch — stricter, but another machine or cleaned state could never resume. The operator chose (a).
- D-5: (a) the review baseline only — (lr2) and the ticket-edit resume keep working; (b) also seed `BOUND_SHA` — saves one review, breaks the recovery that `run.sh:523` prescribes. The operator chose (a).
- D-6: (a) `verdict.tsv` as it is — no new mechanism, may hold a verdict that never bound; (b) a new `bound.tsv` written at the bind — exact, but a second writer and absent from older state dirs. The operator chose (a).
- D-7: (a) reword the sentence for both cases — stays true in-launch and across launches; (b) keep the sentence — no new mechanism, false after a manual verdict between launches. The operator chose (a).
- D-8: (a) a separate line that names the run id — traceable to its state dir, (lr4) unchanged; (b) one neutral line for both — one string, says less, (lr4) changes. The operator chose (a).
- D-9: (a) prefix `"$PR_URL#"`, empty URL gives no baseline — works for real and fake URLs; (b) match `/pull/$PR#` — independent of `PR_URL`, but no fixture URL has that form. The operator chose (a).
- D-10: (a) holds — kept off the fails-without check, still tagged; (b) a behavior AC — no honest failing test exists. The operator chose (a).
- D-11: (a) exempt — the review reads the header; (b) a behavior AC — a grep guard that docs/testing.md rules out. The operator chose (a).
- D-15: (a) two lines by case — (lr1) unchanged, new reasons only where an earlier dir was rejected; (b) always the new reason line — one wording, (lr1:79) flips. The operator chose (a).
- D-16: (a) correct all four texts — traces to this change, three comment blocks and one skill sentence; (b) correct only the two the intake named — the `run.sh` header and the run skill stay false after the merge; (c) leave them — four texts stay false after the merge. The build chose (a) because the operator chose to correct the texts this change makes false, and the header and the skill sentence are two of them.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a resumed launch, after an earlier launch read a verdict on the PR, gives its first review a changed-line set, the later-review block and the join's `--changed`
AC-2: an earlier launch's `verdict.tsv` that is empty, names another PR, or holds a body with a `reason:` line is skipped for the next older launch, and no PR comment alone seeds the baseline
AC-3: with no usable earlier `verdict.tsv`, or an empty PR URL, the first review is a full review, and the log line names the reason
AC-4: holds — (lr2): a resumed launch whose first build pushes nothing is still reviewed
AC-5: the later-review block names the baseline as the head that the last verdict a `run.sh` launch read reviewed, not as the PR's latest verdict
AC-6: exempt — the `changed-lines.sh` header is comment text; no test can prove it, and a grep guard is ruled out

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The later-review block in the first review's prompt | decided (D-7) |
| S-2 | The log line for a seeded later review | decided (D-8) |
| S-3 | The log line for a fallback full review | decided (D-15) |
| S-4 | `verdict.tsv` of earlier launches, read by the walk | contract (D-13) |
| S-5 | The join's `--changed` input and its plain-vs-lane line | decided (D-3) |
| S-6 | The no-progress stop and its terminal message | decided (D-5) |
| S-7 | The header comment of `changed-lines.sh` | decided (D-2) |
| S-11 | The comment of `later_review()` in `run.sh` | decided (D-16) |
| S-8 | The `changed-lines.sh` command line | out-of-scope — its flags, output and exit codes do not change. |
| S-9 | The manual `/dev-pipeline:review` | out-of-scope — it keeps reading its baseline from the PR comments. |
| S-10 | The `review-later-round` LOCKSTEP text | out-of-scope — it stays unchanged, and D-12 records why. |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-record-selftest.sh`
- `bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `bash plugins/dev-pipeline/skills/run/run-audit-selftest.sh`

## Intake steps

Requirements: a ticket without acceptance criteria, interviewed in feature mode. A Distinguished Architect horde ran first, as the ticket asked, and the operator kept the gate and rescoped the ticket. spec-reviewer: no blockers; 7 warnings folded into the body. The probe ran on the finished record: 2 guess-points, both answered as D-15 and D-16.

Split: not triggered. No epic label, and one deliverable in `run.sh` with one header comment.

Explore: done. Read `later_review()`, `verdict()`, the bind at `run.sh:2403`, `changed-lines.sh`, the later-round selftest, and the run-1452 state dirs.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: state-dir-lifecycle opus 6 · trust-boundary opus 6 · prompt-and-join-coherence opus 6 · test-harness-reach opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 4 (D-3, D-9, D-10, D-11)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | state-dir-lifecycle | `verdict()` truncates `verdict.tsv` on each call, so a review-unbound launch can leave it empty (`run.sh:1743`) | already-had | already had — D-6 |
| F-2 | state-dir-lifecycle | A grammar-rejected verdict stays in `verdict.tsv` when the launch ends unbound (`run.sh:2386-2398`) | already-had | already had — D-6 |
| F-3 | state-dir-lifecycle | Handoff and early-stop run dirs hold no `verdict.tsv` (`run.sh:2266`) | already-had | already had — D-6 |
| F-4 | state-dir-lifecycle | Same-second run ids sort by pid text, not start order (`run.sh:149`) | not material | not material — the claim label stops two same-second launches of one issue |
| F-5 | state-dir-lifecycle | Pre-October `verdict.tsv` files have two fields and no URL (`run.sh` history, d8d21874) | not material | not material — they fail the D-9 match and fall back per D-4 |
| F-6 | state-dir-lifecycle | One old run dir uses a flat layout with files directly inside (`.claude/pipeline-state/run-883`) | not material | not material — a flat file is no run dir and is skipped |
| F-7 | trust-boundary | A build could write an earlier run's `verdict.tsv` through `git --output` (`run.sh:1426`) | not material | not material — a hostile build is outside the accident guard this keeps |
| F-8 | trust-boundary | Author and shape checks cannot tell a build-posted comment from a verdict (`run.sh:1739`) | not material | not material — D-3 reads scheduler state, not PR comments |
| F-9 | trust-boundary | The unedited check stops an edit after the read (`run.sh:1737`) | not material | not material — D-3 fetches no comment again |
| F-10 | trust-boundary | The worktree-holds-sha check stops an accident, not a forgery (`changed-lines.sh:65`) | not material | not material — guarding accidents is the intent |
| F-11 | trust-boundary | `verdict.tsv` records the last verdict read, not one that bound (`run.sh:2403`) | already-had | already had — D-6 |
| F-12 | trust-boundary | Fields 3 and 4 could disagree, and run ids sort as text (`run.sh:149`) | not material | not material — both fields come from one API object |
| F-13 | prompt-and-join-coherence | The "latest" sentence sits outside the LOCKSTEP block (`run.sh:1329`) | new | became D-12 |
| F-14 | prompt-and-join-coherence | The LOCKSTEP block reads the newest PR verdict itself (`run.sh:1333-1339`) | new | became D-12 |
| F-15 | prompt-and-join-coherence | A manual review between launches makes the newest PR verdict differ (`review/SKILL.md:347-354`) | new | became D-12 |
| F-16 | prompt-and-join-coherence | No consumer of the changed set assumes the baseline came from this launch (`verdict-join.sh:26-29`) | not material | not material — confirms that no downstream change is needed |
| F-17 | prompt-and-join-coherence | A rejected or emptied `verdict.tsv` changes which launch seeds (`run.sh:1736-1744`) | already-had | already had — D-6 |
| F-18 | prompt-and-join-coherence | Whether the baseline sentence and the LOCKSTEP "latest" must agree (`run.sh:1329,1340`) | already-had | already had — D-7 |
| F-19 | test-harness-reach | (lr2)'s resume assertions flip under AC-1 (`run-later-round-selftest.sh:38-43`) | already-had | already had — D-14 |
| F-20 | test-harness-reach | The fake gh cannot serve a by-id comment fetch (`run-selftest-lib.sh:104-109`) | not material | not material — D-3 fetches no comment again |
| F-21 | test-harness-reach | Author and edit cases need jq edits to `comments.json` (`run-selftest-lib.sh:84`) | not material | not material — D-3 checks no author or edit |
| F-22 | test-harness-reach | The fixture's comment URL is `https://x/pr/7#verdict` (`run-selftest-lib.sh:84,89`) | new | became D-9 |
| F-23 | test-harness-reach | (lr1) and (lr4) grep the sentence AC-5 rewords (`run-later-round-selftest.sh:51,98`) | new | became D-14 |
| F-24 | test-harness-reach | AC-4 passes without the change, and AC-6 has no honest test (`run-later-round-selftest.sh:34-37`) | new | became D-10, D-11 |
| F-25 | premortem | A minimize moves a comment's REST `updated_at` (GraphQL `lastEditedAt` stays null) | already-had | became D-3 |
| F-26 | premortem | On #1468 the unedited test would have seeded no launch after the manual review (`run-1452/*/verdict.tsv`) | already-had | became D-3 |
| F-27 | premortem | The fake cannot reproduce the minimize effect or a by-id fetch (`run-selftest-lib.sh:101-109`) | not material | not material — D-3 fetches no comment again |
| F-28 | premortem | A head-moved verdict stays in `verdict.tsv` and can seed the next launch (`run.sh:2381`) | already-had | already had — D-6 |
| F-29 | premortem | `PR_URL` can be empty, so a bare prefix match would accept any PR (`run.sh:2290`) | new | became D-9 |
| F-30 | premortem | The LOCKSTEP "latest lane verdict" and the baseline can name different heads (`run.sh:1335`) | already-had | already had — D-7 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Later-round gate | Keep today's rule: a new blocker gates on any line (#1374 D-16) |
    | D-2 | Fate of the ticket | Rescope #1478 to the resume gap and the changed-lines.sh header |
    | D-3 | Baseline source for a launch's first review | The newest earlier run.sh launch's verdict.tsv for the issue and PR, re-fetched by comment id and checked |
    | D-4 | No usable baseline | Full review, log line names why, nothing stops |
    | D-5 | Seed BOUND_SHA too? | No. The seeded sha feeds only later_review(). (lr2) resume still reviewed |
    | D-6 | Which state file | verdict.tsv as is; skip empty files and reason: verdicts to the next older launch |
    | D-7 | Prompt baseline sentence | Reworded so it stays true across launches |
    | D-8 | Log line for a cross-launch later review | open — recommend naming the earlier run id and sha |
    | F | verdict.tsv format | 4 tab fields: verdict, base64 body, URL, comment id (run.sh:1742) |
    | F | verdict() filter | Bot or $GH's login, created_at == updated_at, review window, head match (run.sh:1730-1741) |
    | F | Run dir order | run id YYYYMMDDTHHMMSSZ-<pid> (run.sh:149); state at .claude/pipeline-state/run-<issue>/<run-id> (run.sh:318) |
    | F | Handoff run dirs | hold no verdict.tsv (run-1452: 5 of 9 dirs) |
    | F | Tests that flip | (lr2) resume assertions; (lr4) greps "The latest one reviewed" |
    | F | Manual review path | changed-lines.sh without --reviewed, reads PR comments; unchanged |

</details>
