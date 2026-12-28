# Decision record — #1818 The run reads CI as green when every check was skipped

Receipt: v8

## Summary

The run says `skipped` when a PR has checks and each one is skipped or neutral. Today it says `green`. Nothing else of the run changes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The word when no check succeeded and each one is skipped or neutral | `skipped`, a word of its own. `none` keeps its meaning: no check is left besides the run's own statuses. From: F-10, F-28 | user-answered | intent |
| D-2 | Whether that word holds an approval back | No. Only a failing check does, as today. run: `grep -n "end approved" plugins/dev-pipeline/skills/run/run.sh` → line 2417, which only a failing check reaches | codebase-derived | fact |
| D-3 | The words for the other cases | They stay. A cancelled or running check gives `pending`, and a failed one gives `red`. The proof is the filter of `ci_read` on a cancelled and a skipped check. run: `jq -r "$FILTER"` → `pending` | codebase-derived | fact |
| D-4 | Who reads the word | Only people and the review session. No other code reads it. run: `grep -nE '\$CI\b' plugins/dev-pipeline/skills/run/run.sh` → five places print it, and one tests that it is not empty | codebase-derived | fact |
| D-5 | Present tests for `green` | None. The new cases go into `run-ci-selftest.sh`, which has helpers for a check and for the word. run: `grep -cE 'SKIPPED\|NEUTRAL' plugins/dev-pipeline/skills/run/run-ci-selftest.sh` → 0. From: F-6 | codebase-derived | fact |

Options weighed:

- D-1: (a) its own word `skipped` — the reader sees that checks exist and that none succeeded; (b) No new mechanism: `none` — the reader cannot see that checks exist and were skipped. The operator (user-answered) chose (a) because the run must say which case it saw.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: a run whose checks are all skipped, all neutral, or a mix of both shows `skipped` in the run block and the log, and the review prompt holds that word
AC-2: a run with one successful check, one skipped and one neutral shows `green`
AC-3: an approved run whose checks are all skipped ends `approved` after one round

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The CI word in the log and in the run block | decided (D-1) |
| S-2 | The CI word in the review prompt | decided (D-1) |
| S-3 | The end of an approved run | decided (D-2) |
| S-4 | A list of the skipped checks by name | out-of-scope — the ticket asks which case it was, not which checks |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: ready, no blocker. The requirements became AC-1 to AC-3. The implementability probe ran on the finished record: no guess-points.

Split: not split. One expression and its tests.

Explore: done. Read each CI read of the run and each place that prints the word.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: ci-word-consumers opus 6 · check-state-truth-table opus 6 · real-pr-check-census opus 6 · read-timing-and-registration opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | ci-word-consumers | `ci_read` gives five words, and all-skipped and all-neutral give `green` | already-had | already had — D-1 |
| F-2 | ci-word-consumers | Each branch after a CI read tests the failing checks, never the word | already-had | already had — D-2 |
| F-3 | ci-word-consumers | The word is printed in five places with no explanation | already-had | already had — D-4 |
| F-4 | ci-word-consumers | The word does not reach the statuses or the end message | not material | not material — nothing changes there |
| F-5 | ci-word-consumers | No code outside `run.sh` reads the word | already-had | already had — D-4 |
| F-6 | ci-word-consumers | No test covers `green`, a skipped or a neutral check | new | became D-5 |
| F-7 | check-state-truth-table | A `STARTUP_FAILURE` check is not read as red | not material | not material — another defect, not in this ticket |
| F-8 | check-state-truth-table | Neutral checks read `green` too | already-had | already had — D-1 |
| F-9 | check-state-truth-table | Cancelled and stale checks read `pending` | already-had | already had — D-3 |
| F-10 | check-state-truth-table | `none` means that only the own statuses are there | new | became D-1 |
| F-11 | check-state-truth-table | The word changes no control flow | already-had | already had — D-2 |
| F-12 | check-state-truth-table | Skipped plus successful is the normal case here | not material | not material — supports AC-2 |
| F-13 | real-pr-check-census | No PR of the last 400 has no success | not material | not material — other repos can have it |
| F-14 | real-pr-check-census | The PRs before the 11 red hours were not all skipped | not material | not material — the ticket calls that link not verified |
| F-15 | real-pr-check-census | A label let the macOS check pass while its jobs were skipped | not material | not material — the label is gone from the workflow |
| F-16 | real-pr-check-census | Each PR here has a job that always runs | not material | not material — other repos can differ |
| F-17 | real-pr-check-census | A PR with no checks at all reads `unavailable` | already-had | already had — D-3 |
| F-18 | real-pr-check-census | Only `red` changes what the run does | already-had | already had — D-2 |
| F-19 | read-timing-and-registration | The run reads CI at five places, once each | not material | not material — unchanged |
| F-20 | read-timing-and-registration | An approved run can read `pending` at its end | not material | not material — unchanged |
| F-21 | read-timing-and-registration | One read was `green` before the test jobs were registered | not material | not material — a success was there, so AC-2 applies |
| F-22 | read-timing-and-registration | Most reads happen before CI has finished | not material | not material — unchanged |
| F-23 | read-timing-and-registration | All-skipped is not observed in this repo | not material | not material — other repos can have it |
| F-24 | read-timing-and-registration | A read right after a push gives `unavailable` | already-had | already had — D-3 |
| F-25 | premortem | `main` turns red again although the block said `green` | not material | not material — another cause, and it is fixed |
| F-26 | premortem | No run of this repo will show the change | not material | not material — the tests show it |
| F-27 | premortem | The run still ends approved | already-had | already had — D-2 |
| F-28 | premortem | A reader cannot tell no CI from skipped CI | new | became D-1 |
| F-29 | premortem | A fix for skipped only misses neutral checks | already-had | already had — D-1 |
| F-30 | premortem | The mixed case names no skipped check | not material | not material — AC-2 wants `green` |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | D-1 | The word for a PR where no check succeeded and none failed or waits | open: a word of its own, or none |
    | D-2 | Does that state hold back an approve | open: no, as none and pending do not today |

    Facts held:
    - ci_read sets CI to unavailable, red, none, green or pending. Green is all of SUCCESS, NEUTRAL, SKIPPED.
    - Only CI_RED holds back an approve. No code branches on the word green.
    - The word is shown in the run log, the review prompt, the PR run block, its table and the summary line.
    - The selftests assert only "CI none" for this word.
    - The review replay kit copies parts of run.sh and reads no CI.

</details>
