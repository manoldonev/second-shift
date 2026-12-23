# Decision record — #1056 dev-pipeline: cap the fails-without-the-change leg and harden it against snapshots and glob paths

Receipt: v6

## Summary

The fails-without-the-change leg of `run.sh` gets a total time cap, and it runs every call with `CI=1`. The one checkout that takes tagged paths reads them literally. `bounded()` polls faster for the first 5 seconds of a session. The bound on the configured checks is already on main and is not in this ticket.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The bound on the configured checks | It is on main. `lane` calls `bounded_group "$LANE_TO"`, and a check past the bound is an ordinary red. run: `git log origin/main --oneline --grep=1097` → `feat(dev-pipeline): bound every lane command in time (#1097)` | codebase-derived | fact |
| D-2 | The value of the total cap | `LANE_TO`, which is `run.laneTimeoutSeconds` (default 1800) with its `RUN_LANE_TIMEOUT` override. No new config key and no constant. The schema, `docs/config-schema.md` and the `RUN_LANE_TIMEOUT` line in the header of `run.sh` name the leg in the key's description. | user-delegated | intent |
| D-3 | What the cap covers | One deadline for one checks pass, over the record leg and the head leg together. The clock starts at the leg's first call. | user-delegated | intent |
| D-4 | A call in flight at the deadline | It keeps its runner's `timeoutSeconds`. The cap only stops the next call from starting. So a pass ends within the cap plus one `timeoutSeconds` plus 10 s, and a `timeoutSeconds` above the cap still works. | user-delegated | intent |
| D-5 | The result when the cap stops a call | It blocks as an ordinary red on the checks-red counter, not a terminal and not a note. Each test that did not run is red under its AC ids. The text names the cap, its value and `run.laneTimeoutSeconds`, and says to tag smaller files. Results already read stay. When the last call has started before the deadline, the cap changes nothing. | user-delegated | intent |
| D-6 | What the build is told about the cap | The build prompt's paragraph on the leg gets one sentence: all calls together have this cap, with its value in seconds. | user-delegated | intent |
| D-7 | Is 1800 s enough today | Yes. In this repo's run logs the longest of 73 legs took 662 s, with one 600 s timeout in it. The median is 65 s. run: `a script over .claude/pipeline-state/*-lean-run-*.log, first bound line to result line of each leg` → max 662, next 483, median 65 | codebase-derived | fact |
| D-8 | Where `CI=1` applies | On every call of both legs, through every runner format. Not on the configured checks, the smoke, the prettier call or the sessions. `bounded_group` serves those too, so the value is not set inside it for all callers. | user-delegated | intent |
| D-9 | A `CI` value that the caller exported | The leg always gets `CI=1`, also over `CI=false`. A runner's own command wins, because it runs inside that environment: `env -u CI <command>` or `CI=false <command>`. The docs state both facts. | user-delegated | intent |
| D-10 | `run.sh`'s own `CI` variable | `run.sh` keeps the PR's CI status in a shell variable named `CI`, and the report prints it. The leg must not change or export it. Today `CI=""` also blanks a `CI` that the caller exported, for every child. That stays, and it is not this ticket's to fix. run: `export CI=false; CI=""; bash -c 'echo "[$CI]"'` → `[]` | codebase-derived | fact |
| D-11 | What `CI=1` changes in vitest and jest | A missing snapshot is no longer written, and its test fails. vitest: "CI runs (process.env.CI is truthy): works same as none", from vitest.dev/config/update. jest: its `--ci` flag does the same, from jestjs.io/docs/cli. Not run at intake. The repo's sample jest command already passes `--ci`. run: `git show origin/main:docs/config-schema.md \| grep -c 'jest --ci'` → 1 | codebase-derived | fact |
| D-12 | A new snapshot test under `CI=1` | It fails on the record commit's tree because the snapshot is absent. That alone does not prove the change. So the docs tell a repo with snapshots to list its `.snap` files in `testSupport`. The leg then compares with the head's snapshot. `run.sh` does not add `.snap` files itself. | user-delegated | intent |
| D-13 | Tools that act differently under `CI=1` | The docs warn that a setup which refuses to start under `CI` counts as failing for a runner of format `exit`. Their remedy is the command override of D-9. No exception is built in. | user-delegated | intent |
| D-14 | Why the checkout back refuses today | git refuses over an untracked file that the branch tracks, also when the content is the same. Tried in a scratch repo with an untracked `a.snap`, with equal and with different content. run: `git checkout -q <branch>` → `would be overwritten by checkout`, exit 1 both times | codebase-derived | fact |
| D-15 | Literal paths | Use git's `--literal-pathspecs` option on the one checkout in `fails_without_change` that takes the tagged and `testSupport` paths. No export of `GIT_LITERAL_PATHSPECS`, because other calls in `run.sh` use `:(exclude)`. | user-delegated | intent |
| D-16 | Glob characters, spaces and a leading dash | Only glob characters and magic go wrong. Spaces and a leading dash already work, because the list goes through `xargs -0` after `--`. Tried in a scratch repo, where `--literal-pathspecs` gave only the named file each time. run: `git checkout <sha> -- 'app/[id]/p.test.ts'` → also brings `app/i/p.test.ts`; `sp ace/p.test.ts` and `-d.test.ts` are right with and without the option | codebase-derived | fact |
| D-17 | The poll of `bounded()` | 0.2 s while less than 5 s of waiting is counted, then 1 s as today. It still counts its waits and does not read `$SECONDS`. So a laptop's sleep does not use up a session's bound, and no session is stopped before its bound. The grace loop after TERM stays. | user-delegated | intent |
| D-18 | Load and saving of the faster poll | At most 25 `sleep` processes per session in place of 5, all in the first 5 s. A long session polls as today. It saves up to 0.8 s per spawned session. That matters only for the suites, whose fake sessions end at once. Tried with a prototype in a scratch copy. run: `bash run-pass1-selftest.sh` → 111 s and 66 s before, 81 s and 53 s after, 36 sessions, two pairs on a loaded machine | codebase-derived | fact |
| D-19 | Where the test cases go | `run-judge-selftest.sh`, which the lane's sweep runs. A poll case puts a `sleep` on the path that logs its argument, and reads that log. It does not measure time. | user-delegated | intent |

Options weighed:

- D-2: (a) `run.laneTimeoutSeconds` — one bound per check, and a slow repo can already raise it; a repo that lowered it also lowers this cap; (b) a new key — one more key in the schema, the lint and the docs, with no caller that asks for it; (c) a constant — a repo with a slow leg has no way out. No new mechanism: in the question text — loses the bound on five hanging files. The agent chose (a) because it adds no key and stays adjustable.
- D-3: (a) one deadline for both legs — the pass has one bound; (b) one deadline per leg — twice the time. The agent chose (a) because the cost to bound is that of the pass.
- D-4: (a) stop only the next call — no call is cut below its configured time; (b) cut the call in flight to the time left — a tighter bound, but its red would blame the runner, and a `timeoutSeconds` above the cap would be void. The agent chose (a) because it breaks no config that works today.
- D-5: (a) an ordinary red — the next build can tag smaller files, as after a call that times out; (b) a note — tests that nobody ran would pass; (c) a terminal — ends a run that a build can repair. The agent chose (a) because it is what #1097 does for a check past its bound.
- D-6: (a) one sentence in the prompt — the build can choose files that fit; (b) nothing — the build learns it from a red. The agent chose (a) because the prompt already states each runner's bound.
- D-8: (a) the leg only — the snapshot failure was found there; (b) every lane command — a consumer's checks can turn warnings into errors. The agent chose (a) because (b) changes checks that work today.
- D-9: (a) always `CI=1` — the leg is the same on every machine; (b) keep the caller's value — `CI=false` in a shell brings the failure back. The agent chose (a) because the command can still override it.
- D-12: (a) document `testSupport` — an existing key does the job; (b) apply each changed `.snap` with no config — a new rule about one kind of file. The agent chose (a) because it adds no mechanism.
- D-13: (a) a warning in the docs — the operator who meets it has a remedy; (b) an option per runner — one more key with no caller. The agent chose (a) because no such consumer is known.
- D-15: (a) the option on the one call — the smallest change; (b) export the variable for the run — breaks the `:(exclude)` calls. The agent chose (a) because of that break.
- D-17: (a) 0.2 s, then 1 s — the saving with no added load on a long session; (b) 0.2 s throughout — five times the processes for hours, and a count that drifts; (c) a `$SECONDS` deadline — a machine that slept would lose its session on waking; (d) a watchdog process — one more process to reap; (e) No new mechanism: keep 1 s — loses up to 0.8 s per fake session. The agent chose (a) because the wait matters only for short sessions.
- D-19: (a) `run-judge-selftest.sh` — it has the fake runners and it is in the sweep; (b) `run-record-selftest.sh` — it holds the older cases of the leg, but the sweep skips it. The agent chose (a) because the lane then runs the cases.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-2 AC-3 AC-4 AC-6

AC-2: with `RUN_LANE_TIMEOUT=2` and two tagged files whose first call takes longer than 2 s, the second never starts. Its AC is red, and the text names the cap. A pending or selected test whose head call would start after the cap is red in the same way. The red is on the checks-red counter, and the worktree is back on its branch
AC-3: a tagged test that writes a snapshot which the change adds, unless `CI` is set, does not end the run `env-worktree`. The runner sees `CI=1` with `CI` unset and with `CI=false` exported. A configured check in the same run does not see `CI=1`. The report still prints the PR's CI status
AC-4: the change edits `src/[ab]/x` and `src/a/x`, and only the first is tagged. The record commit's tree keeps its own `src/a/x`. The same holds for a file whose name starts with `:(glob)`, and for a `testSupport` file with glob characters. A tagged path with a space is applied
AC-6: a run whose fake sessions end at once calls `sleep` with 0.2 and never with 1. A session that outlives its bound is stopped, and not before the bound

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The red text of a test that did not run | decided (D-5) |
| S-2 | The leg's paragraph in the build prompt | decided (D-6) |
| S-3 | The environment of a consumer's runner command | decided (D-9) |
| S-4 | `run.laneTimeoutSeconds` in the schema and the docs | decided (D-2) |
| S-5 | The snapshot and `CI` text in `docs/config-schema.md` | decided (D-12) |
| S-6 | The report's CI value | decided (D-10) |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-record-selftest.sh`

## Intake steps

Requirements: the ticket body, amended by intake. AC-1 and AC-5 are retired, AC-2, AC-3 and AC-4 are more exact, and AC-6 is new. spec-reviewer: blocked on the undefined cap and the poll with no criterion. D-2 to D-6 and D-17 settle both. The operator was not present, so each choice is delegated. The probe found 1 guess-point, the header line of `run.sh`, and D-2 settles it. It reported each criterion as covered.

Split: not triggered. Four small changes in one file, one build session.

Explore: done. Read `lane`, `bounded`, `bounded_group`, `support_files`, `fwc_call`, `fwc_leg` and `fails_without_change`, the schema, the docs and the suites. Ran git and bash 3.2 probes in scratch, and read the leg times from the run logs. PR #1573 also edits `run.sh`: it sets the `CI` variable during the rounds, so the build re-reads D-10 on main. PR #1570 edits a different part of the build prompt. #1579 edits `first_word` and `env_led`, beside `bounded`. None of them touches the functions of this ticket.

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
