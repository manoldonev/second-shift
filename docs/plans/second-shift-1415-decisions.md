# Decision record — #1415 run.sh reports its own review status as the CI result

Receipt: v6

## Summary

`ci_status` in run.sh stops counting the scheduler's own `second-shift/review` commit status. The one-word CI value in the run report then shows only the repo's own checks. A head whose only check is that status reads `none`. The shared fake gh in the run suites starts to return the statuses a run posts, so the suites see the self-count.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which entries the CI word leaves out | Only entries whose name equals `$STATUS_CONTEXT`. ci_status drops them first, then classifies the rest as today. Other commit statuses, such as a deploy preview, still count. | user-answered | intent |
| D-2 | An AC block on the ticket | The two expectations under `## Expected` carry the labels AC-1 and AC-2. Their wording is unchanged. The body was amended at intake. | user-answered | intent |
| D-3 | How the run suites feed the review status to ci_status | The shared fake gh's `pr checks` arm also returns each status posted to `$S/statuses`, the latest post per context, as gh shows it: name is the context, state is upper case. A new needs-work case expects `none`. run: `sed -n 73p plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → the arm reads only `$S/ci-red`, else `[]`. From: F-7, F-8, F-9, F-10, F-17, F-22, F-28 | user-answered | intent |
| D-4 | A head with no checks at all | Out of scope, and no follow-up is filed. Such a head keeps reading `unavailable`. AC-1 covers a head where the review context is present and removed. run: `gh pr checks 1101 --json name,state; echo rc=$?` → `No checks reported on the 'mdonev/review-pr2' branch`, rc=1. From: F-2, F-3, F-12, F-16, F-25 | user-answered | intent |
| D-5 | CANCELLED, TIMED_OUT, ACTION_REQUIRED and STARTUP_FAILURE | Out of scope, and no follow-up is filed. These states keep reading `pending`. run: `sed -n 1722,1724p plugins/dev-pipeline/skills/run/run.sh` → red only on FAILURE or ERROR, green only on SUCCESS, NEUTRAL or SKIPPED, else pending. From: F-5, F-6, F-27 | user-answered | intent |
| D-6 | Which head ci_status reads | Out of scope, and no follow-up is filed. ci_status keeps reading the PR's current head, not `$HEAD_SHA`. run: `sed -n 1720p plugins/dev-pipeline/skills/run/run.sh` → `pr checks "$PR" --json name,state`, no sha. From: F-13, F-29 | user-answered | intent |
| D-7 | How the review status appears in `gh pr checks --json` | Name `second-shift/review`, state FAILURE on needs-work, empty workflow and event. gh exits 0 with a failing entry when `--json` is given. run: `gh pr checks 1414 --json name,state,workflow,event; echo rc=$?` → `{"event":"","name":"second-shift/review","state":"FAILURE","workflow":""}`, rc=0 | codebase-derived | fact |
| D-8 | Readers of the CI word | Nothing branches on the word. It is printed in the summary, the Outcome line, the table row and the `ci:` log line. The herdr adapter and the docs do not parse it. run: `grep -rn 'pr checks\|ci_status' plugins scripts tools \| grep -v selftest` → run.sh:1719, 1720, 1918 only. run: `grep -n 'watch_line' -A12 plugins/dev-pipeline/skills/run/herdr-adapter.sh` → matches only round, terminal and rc lines. From: F-21, F-23 | codebase-derived | fact |
| D-9 | The guard that a failing non-review check still reads red | Case x6 stays green. It marks the `ci` check red on an approved run and expects `\| red \|` in the run block. run: `sed -n 266,267p plugins/dev-pipeline/skills/run/run-claim-selftest.sh` → `touch "$FAKE_GH/ci-red"` and `grep -q '\| red \|'` | codebase-derived | fact |

Options weighed:

- D-1: (a) exact context — drop only entries named `$STATUS_CONTEXT`; other commit statuses still count; touches only run.sh; (b) every commit status — drop every entry with an empty workflow; also hides a consumer's status-based CI. The operator chose (a) because it is the ticket's named fix and keeps a consumer's own statuses.
- D-2: (a) add AC-1 and AC-2 — the wording is kept; one tracker write; the probe and the AC-bound checks run; (b) leave the body — `ACs: none`, no probe, the selftest requirement is held only by prose. The operator chose (a) because the scheduler binds the test plan to AC ids.
- D-3: (a) the stub echoes posted statuses — tests the status the run really posts; the existing `CI none` assertions become regression guards; changes the shared lib; (b) a case-local wrapper — no shared change; proves the filter only on a literal entry. The operator chose (a) because it tests the run's own posted status.
- D-4: (a) out of scope, file it — no change here, a separate issue; (b) fold it in — map gh's `no checks reported` error to `none` with a stderr text match; (c) out of scope, no ticket — keep `unavailable`, file nothing. The operator chose (c). No reason was stated.
- D-5: (a) out of scope, file it — a separate issue for the state classification; (b) fold it in — classify by gh's `bucket` field; (c) out of scope, no ticket — keep today's mapping. The operator chose (c). No reason was stated.
- D-6: (a) out of scope, file it — a separate issue for the head mismatch; (b) fold it in — read check runs and statuses for `$HEAD_SHA` through the REST API; (c) out of scope, no ticket — keep the current-head read. The operator chose (c). No reason was stated.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: a run whose only check on the head is its own `second-shift/review` status writes `CI none` in the run block, on needs-work and on approve
AC-2: the run suite's new needs-work case, fed only the run's failing `second-shift/review` status, reads `none` with the fix and `red` on the current run.sh

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | CI word in the run block summary, Outcome and table row | decided (D-1) |
| S-2 | The scheduler's `ci:` log line | decided (D-1) |
| S-3 | CI word on a head with no checks at all | decided (D-4) |
| S-4 | CI word for cancelled, timed-out and similar states | decided (D-5) |
| S-5 | CI word when the PR head moved after the review | decided (D-6) |
| S-6 | The fake gh `pr checks` arm the run suites share | decided (D-3) |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`

## Intake steps

Requirements: the ticket body as written, with the labels AC-1 and AC-2 added on the operator's yes. spec-reviewer: implementable, no blockers. The interview closed its 3 gaps in D-1, D-2 and D-3. implementability-probe: no guess-points, AC-1 and AC-2 covered.

Split: not triggered. The ticket has no epic label, holds one deliverable, and the register holds 9 rows.

Explore: done. Read ci_status, review_status and the report lines in run.sh, the fake gh in run-selftest-lib.sh and the CI-word assertions in the run suites. Probed `gh pr checks` on #1414 and #1101.

Fan-out: ran — 29 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. AC-1 and AC-2 both show in the diff and its checks.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: real-gh-semantics opus 6 · stub-fidelity opus 6 · which-head-which-moment opus 6 · downstream-readers-of-ci opus 6 · premortem opus 5
Tally: rows added 5 · snapshot claims overturned 0 · questions added 4 (D-3, D-4, D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | real-gh-semantics | With `--json`, `gh pr checks` exits 0 whatever the states (gh checks.go:189-190). | already-had | already had — D-7 |
| F-2 | real-gh-semantics | A head with no checks makes gh exit 1, so ci_status reads `unavailable` (gh checks.go:302-304). | new | became D-4 |
| F-3 | real-gh-semantics | The stub's `[]` answer is an output real gh never gives (run-selftest-lib.sh:73). | new | became D-4 |
| F-4 | real-gh-semantics | The entry name is the only handle that marks the review status (gh aggregate.go:42-59). | already-had | already had — D-1 |
| F-5 | real-gh-semantics | TIMED_OUT, CANCELLED and STARTUP_FAILURE read `pending` in ci_status (run.sh:1722-1724). | new | became D-5 |
| F-6 | real-gh-semantics | gh keeps one entry per context, and its `bucket` field sorts states (aggregate.go:96-119). | new | became D-5 |
| F-7 | stub-fidelity | The fake gh's `pr checks` arm never reads the statuses file (run-selftest-lib.sh:73). | new | became D-3 |
| F-8 | stub-fidelity | The status POST arm only appends to `$S/statuses` (run-selftest-lib.sh:91-92). | new | became D-3 |
| F-9 | stub-fidelity | A case-local RUN_GH wrapper can feed a literal review entry (run-block-selftest.sh:15-23). | new | became D-3 |
| F-10 | stub-fidelity | A stub that echoes posts turns the `CI none` approve assertions red before the fix (run-block-selftest.sh:35). | new | became D-3 |
| F-11 | stub-fidelity | Real gh lists the status as `second-shift/review` FAILURE with rc 0 (`gh pr checks 1414`). | already-had | already had — D-7 |
| F-12 | stub-fidelity | Should the case or the ticket cover the zero-checks `unavailable` path (run.sh:1720)? | new | became D-4 |
| F-13 | which-head-which-moment | ci_status reads the PR's current head, the report prints `$HEAD_SHA` (run.sh:1720, 1898). | new | became D-6 |
| F-14 | which-head-which-moment | On each terminal path, the fix changes the word only as the ticket says (run.sh:2249-2427). | not material | not material — confirms the ticket's stated effect |
| F-15 | which-head-which-moment | A resumed launch can see an earlier launch's review status on the head (run.sh:2292). | already-had | already had — D-1 |
| F-16 | which-head-which-moment | Real gh exits 1 on a head with zero contexts (`gh pr checks 1101`). | new | became D-4 |
| F-17 | which-head-which-moment | No existing case can see the review context in the checks set (run-selftest-lib.sh:73). | new | became D-3 |
| F-18 | which-head-which-moment | The check set of #1414 changed after the ticket was written (`gh api .../actions/runs`). | not material | not material — the fix does not depend on it |
| F-19 | downstream-readers-of-ci | `$CI` is set once and copied into four places, none branching on it (run.sh:1918). | already-had | already had — D-8 |
| F-20 | downstream-readers-of-ci | ci_status emits five words, and the status is posted before it runs (run.sh:1719-1725). | already-had | already had — D-8 |
| F-21 | downstream-readers-of-ci | The herdr adapter does not parse the `ci:` line (herdr-adapter.sh:68-79). | new | became D-8 |
| F-22 | downstream-readers-of-ci | The stub never echoes the posted status, so no current case shows the self-count (run-selftest-lib.sh:73). | new | became D-3 |
| F-23 | downstream-readers-of-ci | No doc or script outside run.sh parses the CI word (`grep -rnIw G11`). | new | became D-8 |
| F-24 | downstream-readers-of-ci | Run blocks already written keep the old self-counted word (run.sh:1918-1923). | not material | not material — the Changelog trailer states the change |
| F-25 | premortem | A failed status POST plus no CI reads `unavailable`, not `none` (run.sh:1720). | new | became D-4 |
| F-26 | premortem | A filter on an empty workflow would hide a consumer's status-based CI (`gh pr checks 1414`). | already-had | already had — D-1 |
| F-27 | premortem | Without the forced red, a cancelled or timed-out run reads `pending` (run.sh:1722-1724). | new | became D-5 |
| F-28 | premortem | A literal stub entry does not prove the run's own posted status is removed (run-selftest-lib.sh:91-92). | new | became D-3 |
| F-29 | premortem | Should ci_status read checks on `$HEAD_SHA` instead of the PR head (run.sh:1918)? | new | became D-6 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Give the ticket an AC block | open: ask. The body states two scorable expectations in prose and no AC-n ids |
    | D-2 | Which entries the CI word leaves out | open: ask. Ticket names the exact `second-shift/review` context; alternative is every commit status |
    | D-3 | How the review status appears in `pr checks` | name `second-shift/review`, state FAILURE, empty workflow and event. run: `gh pr checks 1414 --json name,state,workflow,event` |
    | D-4 | Exit code of `gh pr checks --json` with a failing entry | 0. run: `gh pr checks 1414 --json name,state; echo $?` → 0 (plain form → 1) |
    | D-5 | Other readers of `pr checks` | none. run: `grep -rn 'pr checks\|ci_status' plugins scripts tools \| grep -v selftest` → run.sh:1719,1720,1918 only |
    | D-6 | Where `$CI` is printed | summary line (run.sh:1826), Outcome line (1898), record table row (1902), log line (1918) |
    | D-7 | Guard that a non-review red still reads red | case x6, run-claim-selftest.sh:266-267, stub `ci-red` → `[{"name":"ci","state":"FAILURE"}]` (run-selftest-lib.sh:73) |

    Facts from spec-reviewer: implementable, no blockers. Gaps: selftest launch shape and assertion target unnamed; match key literal vs `$STATUS_CONTEXT`; no AC-n ids. The run suites drive run.sh only end to end through `run_case`.

    Unverified: whether `gh pr checks --json` exits non-zero on a PR with zero checks (would print `unavailable`, pre-existing).

</details>
