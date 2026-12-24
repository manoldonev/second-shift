# Decision record — #1684 A lane round runs each selftest suite once

Receipt: v7

## Summary

The build prompt names the command that runs one test file, and the build session is granted it. The build no longer runs the full sweep to see one suite. The runner prints one result line per suite, and `run.sh` does not repeat such a suite from `## Checks`. No test is deleted and no config key is added.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How `run.sh` learns which suites ran | The runner prints one line per suite that ran, after the whole log. `run.sh` reads the lines from the output of the round's configured checks. Inputs: none — the lines are always printed. Outputs: `file<TAB>passed\|failed<TAB><path from the repo root>`, one line per suite that ran. A deferred or excluded suite gets no line. Errors: none — a check that prints no such line changes nothing, so another repo sees no difference. | user-delegated | intent |
| D-2 | Which record check is not repeated | A `## Checks` command whose text is `bash <path>`, or the text that a `testRunners` entry of the `exit` format gives for that path when `{file}` is filled in. The path must have a result line in this round. Every glob match counts here, not only the first entry. Any other command runs as today. Departs from AC-4: the original text named every suite that the sweep ran. | user-delegated | intent |
| D-3 | The result of a check that is not repeated | It takes the result of the line. The check log says that the suite already ran in this round, and gives `ok` or `RED` with the command. A `failed` line keeps the round red. | user-delegated | intent |
| D-4 | When two lines name one path | The last line counts. The runner prints its own lines after all replayed suite output. | user-delegated | intent |
| D-5 | What the build prompt says about one test file | The prompt lists the glob and the command of each `testRunners` entry of the `exit` or the `cases` format. For `{cases}` it says to give the case ids of that file as one quoted, space-separated word. It tells the build to run each test file that it changed, and the test files or cases that cover the behavior it changed, with that command. It says not to run the configured test command for a file that such a command covers. It says that the scheduler runs the test command in every round. | user-delegated | intent |
| D-6 | The grant for these commands | A new function, `file_grants`, gives one rule for each part of a `testRunners` command as typed, with a `*` for each placeholder. `build_allowlist` does not pass these commands through the grant function of the checks. So `NAME={cases} bash {file}` is granted, the example in `docs/config-schema.md` keeps that form, and an `env`-led command adds no `Bash(env*)`. A `{file}` that is itself the program, also after `env` or `NAME=value` words, is listed and granted as `./{file}`. Changed in build: the grant function of the checks gives no rule that fits a command that starts with `NAME={cases}`, and its rule for the first word grants more than the listed command, so the unit added is one function. | user-delegated | intent |
| D-7 | A repo without an `exit` or `cases` entry | The prompt and the grants stay as they are today. The other formats need a report path or a file list that the scheduler fills in. | user-delegated | intent |
| D-8 | What else the build runs before a push | The lint and the other checks that cover its change, as today. A test file that no listed command covers still uses the configured test command. A changed source file alone is no reason to run the configured test command. | user-delegated | intent |
| D-9 | A red in a suite that the build did not run | The scheduler's sweep finds it at the pushed head. The build gets it as findings, and the round spends one red-check attempt. No limit changes. | user-delegated | intent |
| D-10 | The number of red-check attempts | Three by default. run: `grep -n "^cap CHECKS_RED_MAX" plugins/dev-pipeline/skills/run/run.sh` → cap CHECKS_RED_MAX RUN_CHECKS_RED_MAX 3 int | codebase-derived | fact |
| D-11 | What the prompt promises today | The sentence stays, and a present test pins it. run: `grep -c "running the whole list is not required" plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/run/run-selftest.sh` → 1 in run.sh, 1 in run-selftest.sh | codebase-derived | fact |
| D-12 | The Verification section of CLAUDE.md | The sentence that a lane build runs the sweep in the foreground is replaced. The new text says that a lane build runs the test files that it changed, and that the scheduler runs the sweep. The recipe for a person stays. | user-delegated | intent |
| D-14 | The prompt after a red sweep | The sentence on a red check says to reproduce a red test file with its listed command. Every other red check is reproduced with its own command, as today. | user-delegated | intent |
| D-15 | The prompt of a handoff build | It lists the globs and the commands. It does not say to leave out the configured test command, because no scheduler check runs between the handoff and the PR. | user-delegated | intent |
| D-13 | The docs of the result line | `docs/testing.md` states the line. `docs/config-schema.md` states that a `test` command can print it, and what `run.sh` then skips. No schema key is added. | user-delegated | intent |
| D-16 | The result lines in the findings of a red sweep | The excerpt that the next build reads leaves out the `passed` lines. The `failed` lines stay, and the full log keeps all lines. Added in build: the excerpt holds the last 150 lines of a red check, and one line per green suite would take about half of them. | user-delegated | intent |
| D-17 | A suite whose worker died | The runner prints no result line for it, so a record check of that suite runs. Added in build: such a suite has no result to copy. | user-delegated | intent |

Options weighed:

- D-1: (a) a result line from the runner — a small new contract, in the shape of the present `case` line; (b) No new mechanism: a rule for the author of `## Checks` — the rule exists, and a recent record still listed a suite that the sweep ran; (c) `run.sh` parses the group lines — it ties `run.sh` to the log format of one repo. The agent (user-delegated) chose (a) because only the runner knows which suites it deferred.
- D-2: (a) only a command that runs the suite as the repo does — a check with its own settings still runs; (b) every command that names the suite — a check of one case or with other settings is lost. The agent (user-delegated) chose (a) because a record check can be stricter than the sweep.
- D-3: (a) copy the result into the log — the reader sees why the check did not run; (b) leave the check out of the log — a declared check disappears. The agent (user-delegated) chose (a) because a skipped check must be visible.
- D-4: (a) the last line counts — output replayed from a suite cannot replace a real result; (b) the first line counts — a fixture that prints such a line could win. The agent (user-delegated) chose (a) because the runner prints its lines last.
- D-5: (a) the prompt names the commands and gives the scheduler the sweep — a red in another suite comes one step later; (b) the build runs the full sweep, as today — 7 to 38 minutes for each call, and the scheduler repeats it; (c) No new mechanism: only a CLAUDE.md sentence — the prompt still lists the sweep as a check and names no other command. The agent (user-delegated) chose (a) because the scheduler checks every round anyway.
- D-6: (a) No new mechanism: `cmd_grants` alone, plugins/dev-pipeline/skills/run/run.sh:483 — the prompt lists commands that the session is denied, and an `env`-led one grants every command through `env`; (b) one function of its own that turns each placeholder into a `*` — every listed command has a rule that fits and no wider one, and the grants of the checks do not change; (c) widen `cmd_grants` itself — each configured check then also gets the wider rules; (d) leave a command without a grant out of the list — a config with the documented form gets no one-file command. the build chose (b) because existing configs must work without an edit and the session needs only the listed commands.
- D-7: (a) no change — the build has no single-file command to use; (b) tell every build to leave out the test command — some repos would then test nothing before a push. The agent (user-delegated) chose (a) because the build must still see the red of what it changed.
- D-8: (a) keep the other checks — they are short; (b) leave every check to the scheduler — a lint error then costs a round. The agent (user-delegated) chose (a) because a lint red is cheap to find in the session.
- D-9: (a) keep three attempts — a run can need one round more; (b) add an attempt — a longer run on a real failure. The agent (user-delegated) chose (a) because no run has shown that three is too few for this.
- D-12: (a) correct the sentence — the text and the prompt agree; (b) leave it — the session reads two rules that disagree. The agent (user-delegated) chose (a) because the old sentence was one cause of the repeated sweep.
- D-14: (a) the command of the one file — the build sees the same red in one suite; (b) the whole test command — the build runs the full sweep again after each red. The agent (user-delegated) chose (a) because the old sentence would undo AC-7 in a fix round.
- D-15: (a) list the commands only — the person who steers runs all checks, as that skill says; (b) the same text as an unattended build — the sweep would run nowhere before the PR. The agent (user-delegated) chose (a) because the build skill of the handoff asks for all checks.
- D-13: (a) document the line in both files — a consumer can print it too; (b) only in the test docs — a consumer cannot find it. The agent (user-delegated) chose (a) because `run.sh` ships to other repos.
- D-16: (a) leave out the `passed` lines — the red suite's output keeps its place; (b) keep all lines — the build loses output of the red suite. the build chose (a) because a green suite is no finding.
- D-17: (a) no line — the record check runs and gives a real result; (b) a `failed` line — a dead worker reads as a red suite. the build chose (a) because the runner already names this case as infrastructure.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-4 AC-7

AC-4: a record check whose suite has a result line runs no second time and its result is in the log, a failed line keeps the round red, and a check with no line or with its own settings runs
AC-7: with an `exit` or `cases` runner, the build prompt names its glob and command and says not to run the configured test command for a covered file, and the session is granted the command; without such a runner the prompt has none of this, and a handoff prompt has only the list

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `file` result line of a test command | contract (D-1) |
| S-2 | The check log line of a check not repeated | decided (D-3) |
| S-3 | The build prompt's text on test files | decided (D-5) |
| S-4 | The build session's grants | decided (D-6) |
| S-5 | CLAUDE.md, the Verification section | decided (D-12) |
| S-6 | `docs/testing.md` and `docs/config-schema.md` | decided (D-13) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with the acceptance criteria of #1680. spec-reviewer on #1680: needs revision, 2 blockers and 6 warnings. All are settled here or in a sibling slice. implementability-probe: 5 guess-points, all settled (D-5, D-6, D-7, D-8, D-14, D-15).

Split: split into #1683, #1684 (sequential) and #1685 (after #1683, beside #1684). This receipt is for #1684.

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
