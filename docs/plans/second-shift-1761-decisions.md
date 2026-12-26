# Decision record — #1761 A small test runner, macOS tests at night only, and no second run of every suite from a fake install

Receipt: v8

## Summary

The build cuts `tools/run-selftests.sh` down to a short script and turns its timing table into a plain list of slow suites. It removes the macOS jobs from `ci.yml`, and it removes the install-topology check with its workflow. The nightly macOS sweep stays, with the issue that it files when it is red. #1757 may merge while this builds, and #1760 merges after it. Find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes from the runner | Measured seconds, dates, the longest-first deal, `--check-timings` and the exit code without a reader. The timing table becomes a plain list of slow suites. The runner keeps the list of functions in the ticket. | user-answered | intent |
| D-2 | What goes from the macOS tests | The shards, the aggregate job, the macOS half of `release-base-swept` and the `ci:skip-macos` label go from `ci.yml`, with their cases. | user-answered | intent |
| D-3 | What goes from the fake-install check | `tools/install-topology-selftest.sh` and `install-topology.yml`, with their cases, exclusions and docs. Nothing replaces them. | user-answered | intent |
| D-4 | What stays | The ubuntu sweep on every pull request. The nightly macOS sweep with three shards and a manual start, and a way to see that it went red. `shellcheck`, `actionlint` and the JSON checks. | user-answered | intent |
| D-5 | How the new runner is built | One script for bash 3.2, about 110 lines with comments. If it passes 180 lines, stop and say so in the PR body. `xargs -P` starts one inline worker for each suite. The worker writes the log and then the exit code. The replay reads both in path order. `--run-one` and the two `RUN_SELFTESTS_DROP_*` test seams go. | user-delegated | intent |
| D-6 | Whether a runner of that size holds | Yes. run: `a trial runner of 103 lines on seven small suites, under bash 3.2 and bash 5, beside today's runner` → the same pass or red for each suite, exit 1, also for a suite that fails, that crashes with a signal, and whose worker is killed. The killed worker reads "no verdict" where today reads rc=137 | codebase-derived | fact |
| D-7 | The interface of the new runner | It keeps `--full`, `--exclude`, `--shard <i>/<n>` and `--root`, and `SELFTEST_JOBS`, `SELFTEST_BASH` and `SELFTEST_CHANGED_FROM`. `--jobs` goes, because only its own suite uses it. Inputs: all of these are optional. Outputs: one `::group::` block for each suite in path order, then one `file<TAB>passed\|failed<TAB>path` line for each suite with a verdict, then the names of the failed suites. No suite inherits `SELFTEST_BASH` or `SELFTEST_CHANGED_FROM`. Errors: exit 1 when a suite fails or gives no verdict. Exit 2 for a wrong argument, a bash or a ref that cannot be used, or no suite to run. | user-delegated | intent |
| D-8 | A worker that is killed | Its suite is red and is named as "no verdict". It gets no `file` line. The other suites still run. A plain `bash -c` worker makes `xargs` stop at the first killed worker, so run the suite in a subshell of the worker. | user-delegated | intent |
| D-9 | An exclusion or a list line that names no suite | It changes nothing and is no error. | user-delegated | intent |
| D-10 | Why the exclusion must not be an error | run: `grep -n '^CONFIG=' plugins/dev-pipeline/skills/run/run.sh` → `CONFIG="${SECOND_SHIFT_CONFIG:-$MAIN_ROOT/.claude/second-shift.config.json}"`. The run that builds this ticket still calls the sweep with `--exclude tools/install-topology-selftest.sh`, after the build deleted that file | codebase-derived | fact |
| D-11 | The deal of the shards | By position: shard i of n runs every n-th suite of the path order, from the i-th. The number of shards stays 2 on ubuntu and 3 at night. | user-delegated | intent |
| D-12 | What the simple deal costs | run: `a simulation of four jobs with the seconds of today's table` → the longest ubuntu shard goes from 329 s to 365 s, and the longest nightly shard from 220 s to 286 s, counted in ubuntu seconds | codebase-derived | fact |
| D-13 | The list of slow suites | `tools/slow-suites.txt`: one path on each line, and `#` for a comment. It takes the suites that the table names at that time, without the install-topology line. `tools/selftest-suite-timings.tsv` goes. A sweep without `--full` prints the name of each suite that it leaves to CI. | user-delegated | intent |
| D-14 | The time of each suite in the log | It goes too. The block header is `pass` or `FAIL` and the path. | user-delegated | intent |
| D-15 | How a red night shows | The job `file-issue-on-red` of `nightly-guards.yml` stays as it is, with its cases. Only its comment that names `install-topology.yml` changes. | user-delegated | intent |
| D-16 | The rest of `ci.yml` | `release-scope` and the job `release-base-swept` stay for the ubuntu sweep: the release pull request skips it when `main` is green. The macOS half that goes is the aggregate's use of that job and the comments on it. The sweep step loses `--check-timings` and the exclusion. | user-delegated | intent |
| D-17 | The macOS sweep step in `nightly-guards.yml` | It loses the exclusion and its `macos-sweep-step` lockstep markers. A marker with one copy is red in `check-lockstep-pairs.sh`. The header no longer says that a release needs this run. | user-delegated | intent |
| D-18 | The cases in `check-workflows-selftest.sh` | The cases of the macOS aggregate, of the two `if:` lines, of the install-topology report and of its guard go. So do the two arms of the fake `gh` and the helpers that only they use. The nightly report cases, the `release-scope` cases and the YAML parse stay. | user-delegated | intent |
| D-19 | The suite of the runner | `run-selftests-selftest.sh` shrinks to about 230 lines. It proves on fixture trees: each red suite is named, with exit 1; a killed worker is red and the others still run; the output is in path order at four jobs. Also: the shards together hold each suite once; the slow list, `--full` and a changed slow suite; `--exclude`, and one that names nothing; `SELFTEST_BASH` inside a suite; the `file` lines come after the replay; each exit 2. | user-delegated | intent |
| D-20 | `exit 77` in plugin suites | These arms stay. The sweep already reads 77 as a red. Comments in `config-lint-selftest.sh` and in any other file that name the removed check lose that sentence. The recorded issue title in `sweep-selftest.sh` stays, because it is test data. | user-delegated | intent |
| D-21 | The config and the instructions of this repo | `commands.test` and the recipe in `CLAUDE.md` lose the exclusion. In `CLAUDE.md`, one sentence replaces the paragraph on timing a suite: a suite that takes about ten seconds or more goes on the slow list. The table in `.claude/skills/writing-tests/SKILL.md` loses its install row, but the build does not make that edit: a lane build may not edit a file in a subfolder of `.claude/`. The calling session commits it to the branch by hand after the build's first push. The PR body says so. | user-delegated | intent |
| D-22 | The docs | In `docs/testing.md`, "How the sweep runs" and its two subsections become one section of about 35 lines under the same heading. It keeps the command that finds the leftovers of a killed sweep. Each text on install-topology goes there. In `docs/releasing.md`, "The macOS sweep before a release" and step 2 of the command list go. | user-delegated | intent |
| D-23 | The ruleset on `main` | It no longer asks for `selftests (macos, bash 3.2)`. run: `gh api repos/manoldonev/second-shift/rulesets/20005986` → `updated_at` 2026-12-26T19:41:36Z, required: `lint-and-selftests`, `pr-gates`. A read some minutes earlier still had the macOS check | codebase-derived | fact |
| D-24 | What the build does about the ruleset | It changes nothing there. The PR body says that this change needs a ruleset without the macOS check, and that intake found the check gone on 2026-12-26. The session that merges reads the ruleset again. | user-delegated | intent |
| D-25 | PR title and trailer | `refactor: a small selftest runner, macOS tests at night only, and no install-topology check`. The body has `Changelog: none`. It is not breaking, because no consumer runs these files. No migration note. | user-delegated | intent |

Options weighed:

- D-1: (a) cut the runner to what it needs — nobody times a suite before a push; (b) keep the table — it takes most of the repairs of this tool. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) macOS at night only — a macOS fault can be in `main` and in a release for a day; (b) keep it on pull requests — most of them skip it by label. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-3: (a) remove the check — a tool that breaks only in the install cache is found on first use; (b) keep it — it runs each shipped suite twice. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-4: (a) keep these checks — each pull request still has a full sweep; (b) drop more of them — faults reach `main` unseen. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-5: (a) an inline worker — no second mode and no test seams; (b) the script calls itself for each suite — a second argument form to guard. The agent (user-delegated) chose (a) because the trial works with it.
- D-7: (a) keep the present names — each caller works on; (b) new names — each caller changes for nothing. The agent (user-delegated) chose (a) because it costs nothing.
- D-8: (a) a subshell in the worker — one killed suite does not hide the results of the others; (b) a plain worker — the sweep is red but most suites have no result. The agent (user-delegated) chose (a) because today's runner also goes on.
- D-9: (a) ignore it — a line that is out of date can only run more suites, never fewer; (b) exit 2, as today — the run that builds this ticket could not pass its own sweep. The agent (user-delegated) chose (a) because of D-10.
- D-11: (a) by position — one line of code; (b) slow suites first, then by position — the longest ubuntu shard is also 365 s and the longest nightly one 306 s. The agent (user-delegated) chose (a) because (b) gains nothing.
- D-13: (a) a new file name — the old one speaks of timings that are gone; (b) keep the old name — fewer lines change, but the name is wrong. The agent (user-delegated) chose (a) because the runner is the only reader.
- D-14: (a) remove it — the ticket lists the measured seconds under what goes; (b) keep it — it needs one more file for each suite. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-15: (a) keep the job — it also reports a shard that got no machine; (b) rely on the mail of GitHub — it removes about 60 lines, and only one person gets it. The agent (user-delegated) chose (a) because the ticket keeps a way to see a red night.
- D-16: (a) keep both jobs for ubuntu — a later ticket of the epic simplifies them; (b) remove them now — the release pull request loses its skip. The agent (user-delegated) chose (a) because the ticket names only the macOS half.
- D-17: (a) remove the markers — one copy is left; (b) keep them — the lockstep check goes red. The agent (user-delegated) chose (a) because only that passes.
- D-18: (a) delete the cases with the jobs — nothing is left to test; (b) turn them into checks that the jobs are gone — they guard an absence. The agent (user-delegated) chose (a) because tests go with the code they test.
- D-19: (a) a short suite on fixture trees — each behavior that is left has one case; (b) keep the present cases that still pass — most of them prove the parts that go. The agent (user-delegated) chose (a) because the ticket wants less test code.
- D-20: (a) leave the arms — other tickets of the epic rewrite some of these suites; (b) remove them here — it changes suites that a measurement uses now. The agent (user-delegated) chose (a) because the sweep's result does not depend on them.
- D-21: (a) change them in this pull request — no instruction names a file that is gone; (b) leave the exclusion in the config — it is harmless and wrong. The agent (user-delegated) chose (a) because the ticket removes the exclusions. The hand commit is the only way for the skill file.
- D-22: (a) shorten the two sections now — they describe what this ticket removes; (b) leave them to the docs ticket — the page is wrong until then. The agent (user-delegated) chose (a) because the ticket asks for the docs too.
- D-24: (a) one sentence in the PR body — the merging session can check it in one call; (b) a check in CI — more machinery for one moment. The agent (user-delegated) chose (a) because the ticket asks for that sentence.
- D-25: (a) `refactor` — it derives a patch at most; (b) `feat` — a minor release for tools that no consumer has. The agent (user-delegated) chose (a) because nothing changes for a consumer.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-18 and D-19 hold the tests that the build owes.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The command line and output of `tools/run-selftests.sh` | contract (D-7) |
| S-2 | `tools/slow-suites.txt` | decided (D-13) |
| S-3 | The checks on a pull request and on the release pull request | decided (D-2) |
| S-4 | The nightly sweep and its issue | decided (D-15) |
| S-5 | `commands.test`, `CLAUDE.md` and the `writing-tests` skill | decided (D-21) |
| S-6 | `docs/testing.md` and `docs/releasing.md` | decided (D-22) |
| S-7 | The ruleset on `main` | decided (D-24) |
| S-8 | The label `ci:skip-macos` in the repo settings | out-of-scope — the merging session handles the label by hand after the merge |

## Checks

- test -z "$(git grep -lIE 'install-topology|INSTALL_TOPOLOGY|selftest-suite-timings|check-timings|skip-macos|selftests-bash32|macos-sweep-step' -- . ':!CHANGELOG.md' ':!docs/plans' ':!.claude/skills/writing-tests/SKILL.md' ':!plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh')"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs small revisions, with one blocker, the exclusion that names a deleted file. D-9 settles it. D-7, D-11, D-13, D-16, D-17, D-20 and D-23 settle its gaps. No implementability-probe, because the ticket has no AC block.

Split: not split. The three removals change the same workflow file, workflow suite and docs, and almost all of it is deletion.

Explore: done. Read the runner, its suite, the table, the workflow files, the workflow suite, the docs and the readers of the result lines in `run.sh`, on main at `2f03eff5`. Built a trial runner and simulated the shards.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
