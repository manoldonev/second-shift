# Decision record — #1584 The config grill, the review and a run suite report results they did not establish

Receipt: v6

## Summary

The ticket corrects six checks that report something that they did not establish. They are two in the config grill, one in a run suite, one in the review skill, one in `run.sh`, and this repo's own lane test command. After the change, the lane test command of this repo runs the suites under `/bin/bash`, and it also runs a slow suite that the branch changed.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which managers run a binary when no script has the name | `yarn run` and `bun run` do. `npm run` and `pnpm run` do not. This was run in a directory whose only `zzbin` is a file in `node_modules/.bin`. run: `yarn run zzbin; npm run zzbin; pnpm run zzbin` → `BIN-RAN`; `Missing script: "zzbin"`; `ERR_PNPM_NO_SCRIPT`. bun is not installed here; https://bun.sh/docs/runtime lists "Binaries from project packages" for `bun run`. | codebase-derived | fact |
| D-2 | When a root call gives `T5.missing-script` | Only for `npm run <name>` or `pnpm run <name>` with no word that starts with `-` before `--`. The script must be absent from the root `package.json`. A `yarn run` or `bun run` call, or a call with such an option, gives a note that says why. This holds in a command that T5 does not split too. | user-delegated | intent |
| D-3 | A command of a lane whose `cwd` is another directory | It gives no T5 finding. One note under `T5.<repo>.<slot>` says that the command runs in that directory and that T5 reads only the root `package.json`. With no readable root `package.json`, only the present note for the repo appears. This replaces the present note of such a lane, whose text one existing selftest case pins. | user-delegated | intent |
| D-4 | What T5 gives today for that lane | Two false findings. The lane had `cwd: web` and the commands `npm run check` and `npm run test`. The root had `test: vitest`, and `web/package.json` had both scripts. run: `config-grill.sh .` → `T5.missing-script.x.lanes.0.0` and `T5.watcher.x.lanes.0.1` | codebase-derived | fact |
| D-5 | Which parts of a command the root check reads | Every part of a command that `t5_split` splits. Each part that is no subdirectory call gets the root check. A command that `t5_split` refuses keeps its present result, except for D-2. | user-delegated | intent |
| D-6 | Ids and texts of root findings | A command with one part, and the first part of a chain, keep today's id and text. A finding for a later part has the id `T5.<kind>.<repo>.<slot>.<name>`. Its text quotes that part and names the script of the root `package.json`. One script gives one finding for a slot. | user-delegated | intent |
| D-7 | The note about unread parts of a chain | One note for each command, under `T5.<repo>.<slot>`, quotes each part that no check resolved. When a part is a call that D-2 only notes, the text after the dash gives that reason. Its text no longer says that only a first part is read. A chain with no subdirectory call gets this note too. A command with one part keeps its present note. With no readable root `package.json`, the present notes stay. | user-delegated | intent |
| D-8 | Existing selftest cases of T5 that change | Only the cases that pin the old limits may change: the `expect_unread` case whose later part is `yarn test`, the text of the lane with its own `cwd` (D-3), and any case that quotes the end of the old note. Every other T5 case stays as it is. | user-delegated | intent |
| D-9 | The fix in `run-claim-selftest.sh` | `granted()` expands its list with the guarded form `${r[@]+"${r[@]}"}`. No other `run*-selftest.sh` suite has the fault. run: `grep -nE '"\$\{[A-Za-z_]+\[@\]\}"' run*-selftest*.sh` → `granted()`, and one loop in a fake runner that always gets a file | codebase-derived | fact |
| D-10 | The other suites under bash 3.2 | They already run a selected late case to the end, so the build changes only `run-claim-selftest.sh`. run: `SELFTEST_CASES=<last id> /bin/bash <suite>` → exit 0 and the case's line for the 22 other suites with cases. `run-claim-selftest.sh` gives `r[@]: unbound variable`, and exit 0 with the guarded form. `run-base-port-selftest.sh` has no case to select | codebase-derived | fact |
| D-11 | The test for the claim suite | A case in `run-cases-selftest.sh` runs `run-claim-selftest.sh` under `/bin/bash` with only its last case selected. It expects exit 0 and one `case` line for that id. The run takes about 17 seconds. The other suites get no permanent case. | user-delegated | intent |
| D-12 | The session-start check | Not in this ticket. Case 4 and its criterion moved to #1612. Do not change `second-shift-doctor.sh` or its suite. | user-delegated | intent |
| D-13 | Why the session-start check moved | A build cannot finish it. `second-shift-doctor-selftest.sh` compares the template with this repo's copy in `.claude/tools/`, and the lane's hook denies that copy. run: `grep -n 'a subdirectory of the worktree' plugins/dev-pipeline/tools/lane-permission-hook.sh` → the denial of every subdirectory of `.claude/` | codebase-derived | fact |
| D-14 | The sign of a handoff PR | The PR body has no `## second-shift run` line. The review tests for it with a `gh` filter that prints only true or false, because step 1 lets it read no other part of the body. The two old signs and the ticket comment go. | user-delegated | intent |
| D-15 | The text of the note | `fails without the change: no result — the PR body has no run block, as on the handoff path`. It states what was read. A lane run that was killed before its end leaves the same sign. Departs from the ticket's case 5: the old text was `fails without the change: not run on the handoff path`. | user-delegated | intent |
| D-16 | When the run block exists | Each run that ends with a PR writes it. run: `grep -n 'write_run_block "\$1"' plugins/dev-pipeline/skills/run/run.sh` → one call, in `terminal()`, when `PR` is set. A handoff ends before a PR exists. | codebase-derived | fact |
| D-17 | The fix in `expectations_changed` | `git --literal-pathspecs diff`, as the fails-without-the-change check does. Both `app/[id]/page.test.ts` and `app/i/page.test.ts` were edited. run: `git diff F..HEAD -- "app/[id]/page.test.ts"` → both files' lines; with `--literal-pathspecs` → one file's | codebase-derived | fact |
| D-18 | Interface of `SELFTEST_BASH` and `SELFTEST_CHANGED_FROM` in `tools/run-selftests.sh` | Inputs: `SELFTEST_BASH` (optional), an absolute path to a `bash`. `SELFTEST_CHANGED_FROM` (optional), a git ref. Outputs: with the first, a directory with a link named `bash` is first on the PATH of every suite, so nested `bash` and `env bash` calls use it too, and one line prints its version. With the second, a slow-table suite that differs between the merge base with that ref and the working tree runs in the sweep. `--exclude` wins over it. With `--full` it does nothing. With neither, the runner does what it does today. Errors: exit 2 when `SELFTEST_BASH` is not an absolute path to a program, and when git cannot compare with the ref. | user-delegated | intent |
| D-19 | Nested runners | The worker unsets both variables for each suite, as it does for the runner's other seams. The PATH stays, as in the macOS job. | user-delegated | intent |
| D-20 | This repo's `commands.test` | It gains `SELFTEST_BASH=/bin/bash SELFTEST_CHANGED_FROM=origin/main` before `bash tools/run-selftests.sh`. It has no test for 3.2: where `/bin/bash` is newer, the suites run under that one. `testRunners` does not change, because it judges a test on the record commit's tree and never at the head. | user-delegated | intent |
| D-21 | Whether the runner caches a passed suite | No. It writes each result to a new `mktemp` directory and removes it, so no result of bash 5 can pass for 3.2. run: `grep -ci cache tools/run-selftests.sh` → 0 | codebase-derived | fact |
| D-22 | Time of the sweep under bash 3.2 | It stays inside the check's bound of 1800 seconds. It ran on `00d0ef66` with a link to `/bin/bash` first on the PATH, beside other builds, with a load of 6 to 18. run: `SKIP_STRESS=1 bash tools/run-selftests.sh --exclude tools/install-topology-selftest.sh` → `summary: 80 run, 0 failed` in 721 seconds. The suites took 2389 seconds in sum, at 4 jobs. The slow suites of the table, without the excluded one, add at most about 1950 seconds in sum when a branch changes all of them, so about 8 more minutes. | codebase-derived | fact |
| D-23 | An older branch under the new config | It runs as it does today. The old runner ignores both variables. The new command ran in a tree with the old runner, on a fixture. run: `SELFTEST_BASH=/bin/bash SELFTEST_CHANGED_FROM=origin/main bash tools/run-selftests.sh --root <fixture>` → `summary: 1 run, 0 failed`. A new flag in its place would end with exit 2 there. | codebase-derived | fact |
| D-24 | The test of AC-7 | `run-selftests-selftest.sh` reads `commands.test` from `.claude/second-shift.config.json` and runs it with `--root <fixture>` added. The fixture is a git repo with a suite that fails under bash 3 only, and a changed slow suite. Where `/bin/bash` is not 3.x, the 3.2 cases print that they did not run. A stub `bash` proves the PATH part on every machine. | user-delegated | intent |
| D-25 | Docs | `docs/testing.md` names the two variables, the lane's caller row of the slow table, and the limit: a slow suite that the branch did not change stays with CI. | user-delegated | intent |
| D-26 | Exemption of AC-5 | Exempt. It is only instruction text in a skill that a model reads. The operator gave wording-only exemptions to the agent for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-27 | Order with other work | The build starts after #1603 and #1302 are merged. #1585 may still be open: its PR changes none of the files of this ticket. #1603 and #1302 edit `tools/run-selftests.sh`, `docs/testing.md`, `run.sh` and the review skill. In `run.sh` this build changes one line of `expectations_changed` only. | user-delegated | intent |
| D-28 | A root call whose script name the shell or the manager can expand, such as `npm run $NAME` or `pnpm run /^build:/` | In a command that T5 splits, it gives a note and no `T5.missing-script` finding, alone or as a part of a chain. A command that T5 does not split keeps its present result. Added in build: the root check now reads later parts, and it would report such a name as a missing script. | user-delegated | intent |

Options weighed:

- D-2: (a) a note for `yarn`, `bun` and option calls — a real missing script behind an option is only noted; (b) read `node_modules/.bin` — it depends on an install that a fresh clone lacks; (c) No new mechanism: leave the finding for option calls — it keeps a false finding on a valid command. The agent chose (a) because T5 prefers a missed warning to a false finding.
- D-3: (a) a note for the lane — no false finding, and the lane is not checked; (b) read the `package.json` of that directory — a new check that no criterion asks for; (c) leave it for another ticket — the same fault stays in the function that this build rewrites. The agent chose (a) because it is the smallest true result.
- D-5: (a) every part of a split chain — it finds the watcher that never exits; (b) No new mechanism: the first part only, as now — loses AC-2. The agent chose (a) because AC-2 asks for it.
- D-6: (a) old ids for the first part, the script name in later ones — no present id changes, and two findings of a slot stay apart; (b) one id form for all — it renames findings that callers and tests know. The agent chose (a) because it leaves present output alone.
- D-7: (a) one note that quotes the unread parts — the form that #1580 made; (b) no note without a subdirectory call — the command looks fully checked. The agent chose (a) because a check states only what it read.
- D-8: (a) name the cases that may change — the review can trace each one; (b) leave it to the build — the review finds untraced changes. The agent chose (a) because an untraced expectation is a blocker.
- D-11: (a) one nested run of the claim suite — about 17 seconds in a suite that the lane runs; (b) a loop over every suite — many minutes in each sweep; (c) a grep for the unguarded form — it checks the text and not the behavior. The agent chose (a) because only that suite has the fault.
- D-12: (a) its own ticket, built with the operator — the other six corrections go on now; (b) leave it here — the build changes the template and stays red. The agent chose (a) because (b) cannot finish.
- D-14: (a) the missing run block — it exists under every tracker and needs only a text change; (b) the file that a jira handoff writes — it is absent under github and on another machine; (c) a mark in the `built-by:` line of the handoff prompt — exact, but it changes `run.sh`, and a PR opened before the change lacks it. The agent chose (a) because it is the simplest reversible option.
- D-15: (a) say that there is no result and why — true for a killed run too; (b) keep the old text — false for a killed run. The agent chose (a) because the ticket is about claims that nobody checked.
- D-18: (a) two environment variables — an older branch ignores them, as D-23 shows; (b) two flags — an older branch turns red; (c) No new mechanism: a PATH prefix in the config command — it needs a link directory made in the command, and it loses the changed slow suites. The agent chose (a) because open branches run under the new config at once.
- D-19: (a) unset both for each suite — the runner's own suite sweeps fixture trees with no such ref; (b) let them pass — that suite turns red. The agent chose (a) because the runner already does this for its other seams.
- D-20: (a) the sweep under `/bin/bash`, with changed slow suites — one command and one log; (b) a second sweep under 3.2 — twice the time for the same suites; (c) only the changed suites under 3.2 — it misses a fast suite that breaks because its script changed. The agent chose (a) because the ubuntu job still runs every suite under bash 5.
- D-24: (a) run the configured command on a fixture — it proves the config and the runner together; (b) test the runner only — the config could lose the variables unseen. The agent chose (a) because AC-7 is about `commands.test`.
- D-25: (a) the testing doc — it owns the slow table and its callers; (b) no doc change — its caller table is then incomplete. The agent chose (a) because the doc lists each caller.
- D-26: (a) exempt — honest, and the review reads the text; (b) a selftest that greps the skill — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-27: (a) build after the three — no conflict; (b) build now — four shared files conflict. The agent chose (a) because the calling session set that order.
- D-28: (a) a note in every split command — a lone call and a part of a chain get the same result; (b) a note for later parts only — AC-2 asks for the same check in both places; (c) keep the finding — it is false when the expanded name is a script. The build chose (a) because the subdirectory check already leaves such a name unread.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-5 AC-6 AC-7

AC-1: at the root, `yarn run eslint .`, `bun run eslint .`, `npm run -s test` and `npm run lint --workspace web` give no `T5.missing-script` finding and one note each; so does `npm run -s test | tee log`; a command of a lane with another `cwd` gives a note and no T5 finding; `npm run eslint` and `pnpm run eslint` with no such script still give the finding
AC-2: `./mvnw test && npm run test` and `npm run lint && npm run test` with `test: vitest` give `T5.watcher`; `npm run lint && npm run nope` gives `T5.missing-script`; a note quotes `./mvnw test`; a command that T5 does not split gives what it gives today
AC-3: `run-claim-selftest.sh` run by `/bin/bash` with only its last case selected exits 0 and prints that case's line
AC-5: exempt — instruction text that a model reads; no model-free test proves it (D-26)
AC-6: with `app/[id]/page.test.ts` and `app/i/page.test.ts` both edited, each entry of the changed expectations in the review input holds its own removed lines only
AC-7: this repo's `commands.test`, run on a fixture tree, is red when a suite fails under bash 3.2 only, and it runs a changed suite of the slow table but not an unchanged or an excluded one

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | T5 findings for a root call | decided (D-2) |
| S-2 | T5 findings and notes for a chain | decided (D-6) |
| S-3 | T5 note for a lane with its own `cwd` | decided (D-3) |
| S-4 | The nudge of the session-start check | out-of-scope — it moved to #1612, because a lane build cannot edit the copy in `.claude/tools/`. |
| S-5 | The note in a review verdict | decided (D-15) |
| S-6 | Changed expectations in the review input | decided (D-17) |
| S-7 | Environment variables of `tools/run-selftests.sh` | contract (D-18) |
| S-8 | The macOS and ubuntu jobs of `ci.yml` | out-of-scope — they pass `--full` and set neither variable. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash tools/run-selftests-selftest.sh`
- `bash scripts/check-no-archeology.sh`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: a written ticket, amended after each case was run on today's main. spec-reviewer: one blocker and five warnings. All six are settled in the ticket text and in D-2, D-3, D-14, D-15, D-18 and D-19. The operator was not present, so each new choice is delegated. The probe ran in full: every criterion covered, and 2 guess-points, settled in D-3 and D-7.

Split: the session-start check moved to its own ticket (D-13). Six small corrections with their suites fit one build session.

Explore: done. Ran T5 on 17 commands, the claim suite under bash 3.2, the session-start check with another config directory, the glob pathspec, a prototype of the runner change, and the lane sweep under bash 3.2. Read the review skill and `run.sh` for the handoff sign.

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
