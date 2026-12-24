# Decision record — #1683 The selftest runner starts the longest suites first, and the slow-suite table is complete

Receipt: v7

## Summary

The slow-suite table gets a row for every slow suite, and a CI check names a missing one. The runner starts long suites first and deals the CI shards by seconds. The "fails without the change" step runs single cases of the `run*-selftest.sh` suites. Two repo lints become lint steps. No test is deleted and `run.sh` does not change.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the seconds in the table come from | The ubuntu shards of the newest green CI run of main when the build starts. The build reads each suite's seconds from the group lines of the shard logs. It rewrites every row in this one unit, with the date of the run. The row of `tools/install-topology-selftest.sh` keeps its seconds and date, because the shards exclude it. | user-delegated | intent |
| D-2 | Which suites get a row | Every suite at or over the 9 s limit in that run. A present row below the limit is removed. The limit stays 9. | user-delegated | intent |
| D-3 | How a missing row is reported | A new runner flag, `--check-timings`, that only the ubuntu shards of `ci.yml` pass. Inputs: `--check-timings` (optional), used with `--full`; the table (required). Outputs: after the sweep, one line for each suite that ran at or over the limit and has no row. The line holds the row to add. Errors: exit 1 when such a suite took at least twice the limit. Exit 2 when the table has no limit, or without `--full`. A suite between the limit and twice the limit is only named, and the exit code does not change. | user-delegated | intent |
| D-4 | The start order | The runner gives suites to the job slots by known seconds, longest first. A suite without a row counts as 1 second. Equal seconds keep the alphabetical order. The replayed log keeps its alphabetical order at every job count. | user-delegated | intent |
| D-5 | The shard deal | Each suite, longest first, goes to the shard with the fewest seconds so far. The lowest shard number wins a tie. Every shard computes the whole deal and exits 2 when the deal does not hold each suite exactly once. All lanes use the same ubuntu seconds. | user-delegated | intent |
| D-6 | The table under `--full` | `--full` reads the seconds for the order and the deal only, and defers nothing. A stale, malformed or missing table changes only the order, and never the exit code. `--check-timings` is the one exception, as D-3 says. | user-delegated | intent |
| D-7 | A deferred suite whose script changed | It stays with CI, as `docs/testing.md` says today. The lane sweep now defers more suites, so this limit covers more of them. The ubuntu shards still run every suite on every PR. `SELFTEST_CHANGED_FROM` keeps its rule. | user-delegated | intent |
| D-8 | How the step runs single cases | Config only. A new first `testRunners` entry takes `plugins/dev-pipeline/skills/run/run*-selftest.sh` in the `cases` format. Its command is `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 SELFTEST_CASES={cases} bash {file}`. `testSupport` names `plugins/dev-pipeline/skills/run/run-selftest-lib.sh`. | user-delegated | intent |
| D-9 | Which suites support single cases | All 29 `run*-selftest.sh` suites load the library that prints the case lines. 28 of them have cases to select, and D-15 covers the last one. run: `grep -l "run-selftest-lib.sh" plugins/dev-pipeline/skills/run/run*-selftest.sh \| wc -l` → 29 | codebase-derived | fact |
| D-10 | Which `testRunners` entry wins | The first one with a matching glob, so the new entry goes before `*-selftest.sh`. run: `grep -n "of the first testRunners entry" plugins/dev-pipeline/skills/run/run.sh` → runner_for prints the first testRunners entry whose glob matches the file | codebase-derived | fact |
| D-11 | Where the two lints run | In the lane, `commands.lint` runs `scripts/check-fail-open-shapes.sh` and then `scripts/check-no-archeology.sh` after shellcheck, joined with `&&`. In `ci.yml` they are two steps of the `lint` job. A red lint does not stop the sweep, so the build sees every red of a round. Departs from AC-5: the original text put the lints before the sweep in CI too. They run beside it there. | user-delegated | intent |
| D-12 | The order of the lane checks | `lint` runs before `test`. run: `grep -n "\.lint, \.typecheck, \.test, \.format" plugins/dev-pipeline/skills/run/run.sh` → config_checks lists lint, typecheck, test, format | codebase-derived | fact |
| D-13 | The scan of the fail-open lint | `git grep` over tracked files when the root is a git work tree. Outside a work tree it scans as today. Both scans of the script change: the site list and the pgrep check. The sites that it finds stay the same. | user-delegated | intent |
| D-14 | The lint cases inside the selftests | They stay. The two selftests still check the real tree, so no test is deleted. Only the comment in each of them that says CI has no such step is corrected. | user-delegated | intent |
| D-15 | The one suite of that library without a case | `run-base-port-selftest.sh` gets one `case_begin` line after it loads the library, so the whole suite is one case. Without it, the new entry could not judge this file. No check in it changes. | user-delegated | intent |

Options weighed:

- D-1: (a) the seconds of one CI run — one machine type and one date, and the log already prints them; (b) new local measurements on a Mac — they need a whole sweep on a loaded machine. The agent (user-delegated) chose (a) because the 9 s limit was counted on ubuntu and CI needs no extra run.
- D-2: (a) every suite at or over 9 s — the lane sweep drops to about 50 suites; (b) a higher limit — fewer rows, but the lane sweep stays long. The agent (user-delegated) chose (a) because the ticket keeps the limit of the table.
- D-3: (a) a flag that names a missing row at the limit and is red at twice the limit — small timing noise turns nothing red; (b) red at the limit — a suite near 9 s turns CI red at random; (c) No new mechanism: a hand check of the group lines — the table goes stale again, as it did. The agent (user-delegated) chose (a) because a check without a red was ignored before.
- D-4: (a) reorder only the hand-out to the slots — the log and its test stay; (b) reorder the log too — two runs are harder to compare. The agent (user-delegated) chose (a) because the present test pins the order of the log.
- D-5: (a) one deal from the ubuntu seconds — one column, and the macOS shards stay uneven for a few suites; (b) a second column for macOS — two sets of numbers to keep. The agent (user-delegated) chose (a) because the macOS lane goes nightly, where nobody waits for it.
- D-6: (a) read the seconds for order only — a bad row cannot turn the sweep of record red; (b) fail on a bad row under `--full` — a renamed suite blocks CI. The agent (user-delegated) chose (a) because `docs/testing.md` promises that a stale row cannot red that sweep.
- D-7: (a) keep the rule — some reds come from CI and not from the lane; (b) run a slow suite when any file in its directory changed — nearly every `run.sh` change brings all 29 suites back. The agent (user-delegated) chose (a) because the second choice undoes the time that this ticket saves.
- D-8: (a) No new mechanism: the present `cases` format, through config — loses nothing; (b) a new selection in `run.sh` — a second way to do the same. The agent (user-delegated) chose (a) because the format exists and its tests prove it.
- D-11: (a) lint steps in the present lint command and the present CI job — a red lint shows in about a minute; (b) the shards wait for the lint job — each CI run gets longer. The agent (user-delegated) chose (a) because the reader sees the lint red at once and no run gets longer.
- D-13: (a) `git grep` in a work tree — seconds, and the same sites; (b) keep the recursive grep and skip some directories — a list to maintain. The agent (user-delegated) chose (a) because the script already drops untracked files after the scan.
- D-15: (a) one line in the suite — the glob holds for all 29 suites; (b) an `exit` entry for this file before the new one — a config entry for one file. The agent (user-delegated) chose (a) because one glob needs no exception.
- D-14: (a) keep the cases — one violation is red in two places; (b) delete them — less time. The agent (user-delegated) chose (a) because the operator said that no test is deleted.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-5

AC-1: with `--check-timings`, a suite without a row that takes twice the limit is named and gives exit 1, one between the limit and twice the limit is named with exit 0, and one with a row is not named
AC-2: with given seconds, the longest suite starts first at one job, the shards hold the suites that the deal rule gives, each suite runs in exactly one shard, and a stale row under `--full` gives exit 0
AC-3: in the committed config, a `run*-selftest.sh` file resolves to a `cases` runner that passes the selected cases, and `testSupport` names the library
AC-5: the committed lint command is red when either lint script is red, and the fail-open lint does not read an ignored file

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `run-selftests.sh --check-timings`, called by CI | contract (D-3) |
| S-2 | The order of the replayed sweep log | decided (D-4) |
| S-3 | The suites that each CI shard runs | decided (D-5) |
| S-4 | The lint result in the lane and in CI | decided (D-11) |
| S-5 | `docs/testing.md`, the sweep and the slow-suite table | decided (D-6) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with the acceptance criteria of #1680. spec-reviewer on #1680: needs revision, 2 blockers and 6 warnings. All are settled here or in a sibling slice. implementability-probe: 2 guess-points, both settled (D-3, D-15).

Split: split into #1683, #1684 (sequential) and #1685 (after #1683, beside #1684). This receipt is for #1683.

Explore: done. Read the runner, `run.sh`, the workflows, the docs and the run logs of 2026-12-24.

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
