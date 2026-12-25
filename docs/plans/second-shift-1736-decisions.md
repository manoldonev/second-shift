# Decision record — #1736 A lane run learns only from CI that a slow test suite has no row in the timing list

Receipt: v7

## Summary

`CLAUDE.md` tells a session that adds or changes a test suite to time it, and to add its row to the table of slow suites when it is slow. The build does this before the review. No check, flag or config key is added, because the seconds on the lane's machine do not predict the seconds on Ubuntu. The check in CI stays as it is, and it still catches a build that did not follow the instruction.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a probe, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | A check in the lane, or an instruction to the build | An instruction. The build adds the row itself. A lane run does not turn red for a time, and it prints no new line. | user-delegated | intent |
| D-2 | Whether the seconds on the lane's Mac predict the seconds on Ubuntu | No. The Mac took from 0.65 to 3 times the seconds of Ubuntu. run: `<middle seconds of each suite in the checks logs of 15 lane rounds and in the Ubuntu shards of 5 CI runs>` → `sweep-selftest.sh` of the PR of #1676 13 and 20 (one Ubuntu run), `derive-release-selftest.sh` 15 and 5, `pre-commit-typecheck-selftest.sh` 16 and 7, `bench-arms-selftest.sh` 12 and 5 | codebase-derived | fact |
| D-3 | The file that holds the instruction | The section "Adding or changing a test" of `CLAUDE.md`. Each build session loads this file. The `writing-tests` skill does not change. | user-delegated | intent |
| D-4 | Whether a lane build can edit the `writing-tests` skill | No. The lane's hook refuses an edit in a subdirectory of `.claude/`. run: `grep -c "lane sessions never edit it" plugins/dev-pipeline/tools/lane-permission-hook.sh` → 2 | codebase-derived | fact |
| D-5 | When a session measures, and how | When it adds a suite, or changes a suite that has no row. It runs the whole suite once, with the word `time` in front of the command that it uses for the file. A run of some cases does not count. | user-delegated | intent |
| D-6 | Whether a lane build may run a command with `time` in front | Yes, when the command itself is allowed. Claude Code removes `time` before it matches the rule. `/usr/bin/time` is refused. run: `claude -p --permission-prompts none --allowedTools "Bash(env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash *)"` → on 2.1.358, `time env -u … bash <suite>` ran and printed `2.022 total`, and `/usr/bin/time -p env …` was denied | codebase-derived | fact |
| D-7 | From how many seconds the session adds the row | From the table's own `threshold-seconds`, counted on the machine of the session. The text names the directive and not its number. The row holds the measured seconds, rounded to a whole number, and the date of the measurement. | user-delegated | intent |
| D-8 | Whether D-7 would have caught the suite of #1676 | Yes. It took 12 seconds on the Mac, and the limit is 9. run: `time env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh` → 12.10 and 12.09 seconds in two runs on the code of that PR | codebase-derived | fact |
| D-9 | What a row costs that Ubuntu does not need | The lane leaves the suite to CI while the branch does not change it. A branch that changes the suite still runs it. CI runs each suite with or without a row. run: `grep -c "SELFTEST_CHANGED_FROM=origin/main" .claude/second-shift.config.json` → 1. run: `grep -c -- "--full --check-timings" .github/workflows/ci.yml` → 1 | codebase-derived | fact |
| D-10 | The other texts that change | One sentence in `docs/testing.md`, "The slow-suite table", and one in the header of `tools/selftest-suite-timings.tsv`. Each says that a row can also hold the seconds of the machine that built the change. The sentence near "How the sweep runs" that speaks of the same ubuntu seconds for all lanes is corrected when it would be wrong. No present row changes. | user-delegated | intent |
| D-11 | The form of AC-1 and AC-2 | Both are exempt. They are only docs and instruction text. The operator gave the agent the choice for such criteria. | user-delegated | intent |
| D-12 | PR title | `docs: a session that adds or changes a slow test suite adds its row to the timing list`. The PR touches no plugin. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: a sentence in `CLAUDE.md`, whose section "Adding or changing a test" is there already — a build session reads it before the review, and a build that does not follow it is caught by CI as today; (b) a red check of the changed suites in `tools/run-selftests.sh` — the next build session reads it, but it costs a build attempt, and a suite of 5 seconds on Ubuntu can take 15 on the Mac; (c) a printed line in the same place — it lands in the checks log, which a build gets only when a check is red, so nobody reads it in a green run. The agent (user-delegated) chose (a) because the machine cannot predict the limit, and one PR since the check shipped had this cause in a suite of its own.
- D-3: (a) `CLAUDE.md` — each session loads it, and lane builds have changed it before; (b) the `writing-tests` skill — it is the place for test rules, but a session loads it by its own choice and a lane build cannot edit it; (c) the build prompt in `run.sh` — it goes to every consumer repo, and the table is only in this one. The agent (user-delegated) chose (a) because it is sure to be read.
- D-5: (a) `time` in front of the present command — no new tool, and the build runs the suite anyway; (b) No new mechanism: `tools/run-selftests.sh` with `--root` on the suite's directory, which prints the seconds of each suite — it runs each suite of that directory, which takes many minutes in `skills/run`; (c) the seconds in the scheduler's checks log — they exist only after the build has ended. The agent (user-delegated) chose (a) because it costs no extra run.
- D-7: (a) the table's limit on the session's machine — it adds a few rows that Ubuntu does not need; (b) twice the limit, as in CI — it misses the suite of #1676, which took 12 seconds on the Mac. The agent (user-delegated) chose (a) because a row too many costs little.
- D-10: (a) one sentence in each of the two texts — the header says today that all seconds come from Ubuntu, which would be wrong; (b) leave both — less to change, and a wrong statement. The agent (user-delegated) chose (a) because a reader of the table must know what its numbers are.
- D-11: (a) exempt — no test can prove instruction text; (b) search the texts for the words — the repo forbids it. The agent (user-delegated) chose (a) because the operator gave the agent the choice for such criteria.
- D-12: (a) `docs` — only docs and instruction text change; (b) `test` — no suite changes. The agent (user-delegated) chose (a) because it is the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: exempt — only the instruction text of `CLAUDE.md` (D-11)
AC-2: exempt — only docs and a comment in the table's header (D-11)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The instruction that a build session reads | decided (D-3) |
| S-2 | The table's header and its docs | decided (D-10) |
| S-3 | The red shard and its message in CI | out-of-scope — CI keeps its check as it is. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a bug ticket with evidence and no criteria. Wrote two criteria, the numbers and the scope limits into its body. Corrected one piece of evidence: the red CI run of the PR of #1532 had another cause. No spec-reviewer pass, because the route for a bug has none. implementability-probe: no guess-point, both criteria covered. It named one more sentence of `docs/testing.md`, which D-10 now covers.

Split: not triggered. Three short texts fit one build session.

Explore: done. Read the runner, its suite, the table, the CI job, the checks code of `run.sh` and the lane's hook. Compared the seconds of 15 lane rounds with five CI runs. Ran one suite twice and two short probe sessions.

Fan-out: failed, see Fan-out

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
