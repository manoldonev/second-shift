# Decision record — #1768 Remove lane code that never fired

Receipt: v8

## Summary

`run.sh` loses the CI restart, the deleted-path scan, the second-run machinery, the permission parser, the recovery code that never fired, some leftovers and the manual in its header. Three small things come: check scripts, a render script and a receipt that moves into the run folder. The build starts from a main that already holds #1755 to #1757 and #1760 to #1767. Find each place by its text, not by a line number. When an earlier ticket removed a place already, skip it.

Open regions: OR-1, how #1767 leaves the commands for one test file. The default is that a build runs one test file through a script of its own.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the logs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The seven items under "What goes" go. The parts under "What stays" stay. | user-answered | intent |
| D-2 | Whether these paths ever fired | Not in 383 run logs on one machine. run: `grep -lE 'ci: restarted the failed jobs\|is 100755 in its commit\|worktree: archived\|merged into the branch and pushed\|is the one of an earlier run\|check: not repeated' <each run log>` → no file. The CI restart, the second-run code and the "already ran" arm shipped only on 2026-12-23 and 2026-12-24, so their window is short. | codebase-derived | fact |
| D-3 | An approve on a head with a failing CI check | It is held, as it is today after a restart that fails. `ci_read` reads once. The next build gets the check and its log. In the last round the run ends `rounds-spent`. `--review-only` ends `checks-red-spent`. A pending or an unreadable check is not red. Nothing is restarted and nothing waits. | user-delegated | intent |
| D-4 | What goes with the restart | `ci_settle` and each function and variable that only it uses, with the sentences on a restart in the run block and the detail lines. `ci_read`, `ci_red_names`, `ci_red_list`, `ci_job_log`, `ci_before_build` and `CI_HELD` stay. | user-delegated | intent |
| D-5 | Why the reading of CI before a build stays | It fires. run: `grep -h 'ci: red —' <each run log>` → 5 lines in 4 logs, all since 2026-12-24 | codebase-derived | fact |
| D-6 | The deleted-path scan | `path_refs`, its input section, the two prompt lines, "a deleted-path hit" in the later-round text and the shared block `deleted-path-hits` go. So does its entry in `shared_texts_readable`. The review skill and the scheduler's review prompt keep one sentence: search the head for each path that the diff deletes or renames. The fetch of the base at the top of `review_input` stays. | user-delegated | intent |
| D-7 | The second-run machinery | `receipt_already_ran`, the preflight refusal for the receipt of an earlier run, `base_took_record`, `merge_base_in` with its call, and the `merged=` block of `record_first_commit` go. `record_shape` stays, because `format_record` uses it. In `record_first_commit` the range from the base with `--diff-filter=AM` stays, because it lets a fresh record replace the one of the base. | user-delegated | intent |
| D-8 | A branch whose own pull request is merged while the run goes on | A rebase that drops the record commit ends the run `staleness-expired`, with the present text that the rebased branch does not carry the record. | user-delegated | intent |
| D-9 | When and where the receipt moves | Directly after the push of the record commit, from `<state>/<issue>-ledger.md` to `receipt.md` in this run's own folder `run-<issue>/<stamp>/`. One log line names both paths. When the push fails, the receipt stays. When the move fails, one log line says so and the run goes on. A run that finds the record on its branch moves nothing. | user-delegated | intent |
| D-10 | Texts that rely on the receipt at its old place | The `env-no-record` detail says that a run moves the receipt into its run folder, and that a new run from the start needs it copied back when no pull request of the ticket is merged. When one is merged, it sends the operator to a new intake. `run/SKILL.md` says the same. A message that sends the operator to the receipt after the commit names the new place. In `split.md`, a slice also "has a receipt" when `.claude/pipeline-state/run-<slice>/` exists. Changed in build: the receipt of a merged ticket holds the decisions of the finished run, so copying it back starts that run again. | user-delegated | intent |
| D-11 | The check scripts | Before each build session, the scheduler writes one `check-<n>.sh` for each line of `checks_list all` into the scratch directory. Each holds `cd <worktree> \|\| exit 1` and then the command as configured. The files are written again for each session, so an edit by a build does not last. The build prompt lists `bash <scratch>/check-<n>.sh` with the command beside it. The review session gets none, because it runs no checks today. | user-delegated | intent |
| D-12 | Whether a build may run a script there | Yes, since v20.2.0. run: `grep -c 'Bash(bash $SCRATCH/\*)' plugins/dev-pipeline/skills/run/run.sh` → 1. On 2026-12-26, 28 of 28 such calls ran under that version. The two that were denied on that day came from v20.1.0, which has no such rule. | codebase-derived | fact |
| D-13 | The render command | When `design.liveRender.command` is set, the scheduler writes `render.sh` into the scratch directory for the build and for the review. Inputs: `<route> <state> <out>`, all required, in this order. They take the place of `{route}`, `{state}` and `{out}` as quoted arguments, and a placeholder that the command does not use is ignored. Outputs: what the render command prints, and the screenshot at `<out>`. Errors: exit 2 with a usage line when an argument is missing, exit 1 when the worktree cannot be entered, else the exit code of the command. | user-delegated | intent |
| D-14 | The one new permission | `Bash(bash <scratch>/render.sh *)` for the review session, only when the render command is set. The rules for the render command itself go. The review gets no rule for the rest of the scratch directory. | user-delegated | intent |
| D-15 | What goes with the parser | `WORD_PIECE`, `first_word`, `xargs_runs`, `env_led`, `cmd_grants`, and `file_grants` when it is still there. The prompt text that explains how to split or repeat a configured command so that it matches a permission goes too. | user-delegated | intent |
| D-16 | A session that is handed off | `--handoff` has no scratch directory. Its prompt keeps the plain commands, and no script is written. | user-delegated | intent |
| D-17 | Untracked files and an executable bit that is only in the index, after a build | They count as unsaved work. `worktree_inflight` reads the status with untracked files shown, whatever the git config says. The run ends `build-inflight`, or `closeout-inflight` at close-out, each with exit 1. The detail line names the files. `--resume` hands them to the next build. | user-delegated | intent |
| D-18 | What goes with that recovery code | `exec_bit_restore`, `quarantine_untracked`, the tag argument of `worktree_inflight` and the review-input section on archived files. In the header of `lane-permission-hook.sh`, the clause that the scheduler sets the committed bit on disk goes. The hook's allowance for `chmod +x` stays. | user-delegated | intent |
| D-19 | The "already ran" arm | `already_ran` and its use in `run_checks` go, so each check of the record runs in each round. The result lines of the test runner stay, because the excerpt of a red check drops its green lines. In `docs/config-schema.md`, the promise that the scheduler does not run such a file again goes. | user-delegated | intent |
| D-20 | The removed flags | `--dry-run`, `--max-continuations` and `--model` have no code of their own. Each ends `usage-unknown-option` with exit 2, as any unknown flag does. | user-delegated | intent |
| D-21 | The scrub list | A name leaves `SEAM_SCRUB` when nothing else in the tree reads it from the environment. Search each name again on the main that the build starts from. Today these qualify: `STATECTL_STATE_DIR`, `STATECTL_WRITER`, `DEV_PIPELINE_MODE`, `MUTATION_SWEEP_NO_DEFER`, `LANE_ATTEND_MODE`, `BRANCH_PREFIX`, `KEY_PATTERN`. Case `s4` of `run-queue-selftest.sh` keeps only names that stay. | user-delegated | intent |
| D-22 | The first five names of D-21 | No code reads them. run: ``for n in STATECTL_STATE_DIR STATECTL_WRITER DEV_PIPELINE_MODE MUTATION_SWEEP_NO_DEFER LANE_ATTEND_MODE; do git grep -lw $n origin/main -- . ':!CHANGELOG.md' ':!docs/plans'; done`` → `run.sh` for each, and a migration page for the last | codebase-derived | fact |
| D-23 | The old cost block | The `Cache-hit rate` end mark goes from `run.sh` and from `herdr-adapter.sh` in the same change, with its test cases. The branch for a block without an end stays. A pull request that still has the old block loses the text below that block, and the present message says so. | user-delegated | intent |
| D-24 | The label `needs-plan-review` | It leaves the default list in `run.sh`, the schema text and its copy beside the lint, `docs/onboarding.md`, the onboard skill, and the unclaim suite when that is still there. A repo that wants it lists it in `tracker.labels.blockers`. | user-delegated | intent |
| D-25 | The stale column and file name | In `review-lead`, the section "Cross-agent severity vocabulary" loses its intro, its table and the paragraph on the planning agents. The paragraph on the reviewers' input severities stays. The file name is `8-code-review.md` in a comment of `code-review.mjs`. That comment then names only `review-lead`. | user-delegated | intent |
| D-26 | Whether that file exists | No. run: `git ls-files '*8-code-review.md'` → nothing | codebase-derived | fact |
| D-27 | The help text | `-h` and `--help` print a fixed text of about 35 lines, and never more than 45. It holds the two usage forms, each flag, each `RUN_*` limit with its default, the other variables by name, and the exit codes with one line each. It exits 0. | user-delegated | intent |
| D-28 | What stays of the header | The purpose in one line, and the block "Rules every line below keeps" without what #1767 made false. The phases, the environment list and the exit table go. `run/SKILL.md` is the manual. A fact that is only in the old header and that an operator needs moves there. That holds for the `RUN_WATCH_CMD` call, the handoff file under a tracker other than GitHub, and each exit slug. | user-delegated | intent |
| D-29 | Texts that follow | `run/SKILL.md`: the sentence that calls the header the truth, the exit rows 0, 3, 4 and 7, the `--review-only` bullet and the list of writes. `review/SKILL.md`: the manual scan. `docs/config-schema.md`, `docs/live-render.md` and `docs/testing.md` where they describe a removed part. | user-delegated | intent |
| D-30 | The tests | A case goes when what it guards is gone. `run-second-run-selftest.sh` goes as a file, with its row in the list of slow suites. The case that a fresh intake replaces the record of the base moves to `run-record-selftest.sh`. New or changed cases prove D-3, D-9, D-11, D-13, D-17 and D-27. In `run-ci-selftest.sh`, the cases from `ci14` on go, and `ci3` turns into a held approve. | user-delegated | intent |
| D-31 | The replay kit | `review-replay-eval` copies functions out of `run.sh` by name. Keep the names `review_input`, `review_prompt`, `review_allowlist`, `spawn` and the other ones that `replay.py` lists. The kit's own files do not change. | user-delegated | intent |
| D-32 | The size | About 900 lines go, tests included. This is an estimate. New code outside tests stays below 80 lines, the help text not counted. The build stops and says so when it needs more. | user-delegated | intent |
| D-33 | PR title and trailer | `feat(dev-pipeline)!: a run gets its checks as scripts, moves its receipt into its run folder and no longer restarts CI`. Breaking, because the flag `--model` ends in a usage error. The other touched plugins do not break, so the scope leaves them out. The `Changelog:` trailer has the `Migration:` lines of D-34. | user-delegated | intent |
| D-34 | The migration lines | Write `--build-model` in place of `--model`. Delete the old receipt of each ticket whose pull request is merged, because a run no longer recognizes it. List `needs-plan-review` in `tracker.labels.blockers` when the repo uses that label. | user-delegated | intent |
| D-35 | One test file, or another tool of the repo | Parked under OR-1. | deferred | open |

Options weighed:

- D-1: (a) the seven items — about 900 lines go; (b) keep them until one fires — each stays code to read, test and carry. The operator (user-answered) chose (a) because they approved the plan with two exceptions that are not in this ticket. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-3: (a) hold the approve — a check that is red by chance costs a build round or a manual restart; (b) end approved and name the red check — a real failure reaches the operator as an approve. The agent (user-delegated) chose (a) because the ticket says that the next build still gets a failing check.
- D-4: (a) remove only what the restart uses — the reading of CI stays as it is; (b) also simplify the reading — a second change in one step. The agent (user-delegated) chose (a) because that part fires.
- D-6: (a) one sentence in both review texts — the reviewer does the search; (b) no sentence — nobody looks for a stale path. The agent (user-delegated) chose (a) because the ticket says that the prompt asks for it.
- D-7: (a) keep the range from the base — a fresh intake still works on a ticket with a merged record; (b) go back to the first add in the whole history — such a run would read the old record. The agent (user-delegated) chose (a) because the ticket names this case as one that still works.
- D-8: (a) the present stop — a human decides about a branch that is merged already; (b) keep the merge of the base — the removed code stays. The agent (user-delegated) chose (a) because the ticket removes that code.
- D-9: (a) after the push — a failed push leaves the receipt for the next launch; (b) after the local commit — a failed push leaves neither a record on the branch nor a receipt; (c) at the end of the run — a stopped run leaves the old receipt. The agent (user-delegated) chose (a) because it never loses the only copy.
- D-10: (a) name the new place, and send a merged ticket to a new intake — the operator finds the file and does not start a finished run again; (b) name the new place for every ticket — a merged ticket starts from old decisions; (c) leave the texts — they send the operator to a file that is gone. The agent (user-delegated) chose (a) because someone acts on them.
- D-11: (a) one script for each command, for the build only — each command keeps its exact text; (b) one script for all of them — a build could not run one alone; (c) scripts for the review as well — a new ability that nobody asked for. The agent (user-delegated) chose (a) because it changes the least.
- D-13: (a) three arguments in a fixed order — one file works for each screen; (b) one script for each screen — the scheduler must know the paths in advance. The agent (user-delegated) chose (a) because the session picks the output path.
- D-14: (a) one rule for one file — the review gets nothing else; (b) the whole scratch directory, as the build has — a review could run any script it writes. The agent (user-delegated) chose (a) because it is the narrower one.
- D-15: (a) remove all of it — a build runs a configured command only through its script; (b) keep the rule for the first word — half of the parser stays. The agent (user-delegated) chose (a) because the ticket removes the parser.
- D-16: (a) plain commands — the calling session has its own permissions; (b) a scratch directory for a handoff — a new thing to clean up. The agent (user-delegated) chose (a) because it is what happens today.
- D-17: (a) stop as unsaved work — a forgotten file cannot make the checks green by chance; (b) ignore the files — the run goes on, and such a green can be false; (c) delete them — the scheduler would discard work. The agent (user-delegated) chose (a) because the files never appeared in 383 logs since the archive shipped.
- D-18: (a) remove the header clause only — the hook works as before; (b) also change the allowance — builds use it. The agent (user-delegated) chose (a) because it is the smallest true edit.
- D-19: (a) keep the result lines — the excerpt of a red check stays short; (b) remove them as well — the test runner changes again. The agent (user-delegated) chose (a) because another reader is left.
- D-20: (a) the general refusal — no code for a removed flag; (b) keep the three texts — the ticket removes them. The agent (user-delegated) chose (a) because the ticket says so.
- D-21: (a) search again at build time — the earlier tickets remove readers; (b) the list of today only — a name can stay without a reader. The agent (user-delegated) chose (a) because eleven tickets land first.
- D-23: (a) change both readers together — they agree on where a block ends; (b) change `run.sh` alone — the adapter keeps a rule for a mark that nothing writes. The agent (user-delegated) chose (a) because both read the same text.
- D-24: (a) remove the default everywhere — one list; (b) only in `run.sh` — the docs name a label that blocks nothing. The agent (user-delegated) chose (a) because nothing sets the label.
- D-25: (a) remove the table — the other two columns are in `reviewer-baseline` already; (b) remove one column — a second copy of that mapping stays. The agent (user-delegated) chose (a) because the column is the only reason for the table.
- D-27: (a) a fixed text in the script — `-h` works in each install; (b) print a part of `run/SKILL.md` — a read of a second file that can fail. The agent (user-delegated) chose (a) because the ticket asks for a usage text.
- D-28: (a) keep the rules as a comment — they say why the code refuses, and no other file holds them; (b) remove the whole header — a later change breaks a rule without notice. The agent (user-delegated) chose (a) because they are not a copy of the manual.
- D-29: (a) change each text that names a removed part — the docs stay true; (b) only the two skills — three pages describe code that is gone. The agent (user-delegated) chose (a) because people act on them.
- D-30: (a) delete cases and move one — fewer lines; (b) rewrite the cases for the new behavior — the suites keep their size. The agent (user-delegated) chose (a) because tests go with the code that they test.
- D-31: (a) keep the names — the kit works without an edit; (b) rename and change the kit — its results no longer compare. The agent (user-delegated) chose (a) because the kit is frozen.
- D-32: (a) a limit of 80 lines — the removal stays a removal; (b) no limit — a new mechanism can grow. The agent (user-delegated) chose (a) because fewer lines are the point.
- D-33: (a) breaking — a wrapper that passes `--model` stops with a usage error; (b) not breaking — such a wrapper fails after a minor update. The agent (user-delegated) chose (a) because dev-pipeline gets a major from this epic anyway.
- D-34: (a) three lines — each names an act that a repo may need; (b) no lines — an old receipt starts a finished ticket again. The agent (user-delegated) chose (a) because only the operator can delete such a file safely.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How a build runs one test file after #1767 removed `testRunners` | reversible-default-and-flag |

OR-1 default: the build writes the command into a script in its scratch directory and runs `bash <scratch>/<name>.sh`, which it may do already. One sentence in the build prompt says this, for a test file and for any other command of the repo. When #1767 left such a sentence, keep that one. The agent chose this default. The PR body names it. To reverse it costs one sentence.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-30 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | An approve with a failing CI check | decided (D-3) |
| S-2 | The place of a receipt after a launch | decided (D-9) |
| S-3 | The `env-no-record` message | decided (D-10) |
| S-4 | The list of checks in the build prompt | decided (D-11) |
| S-5 | `render.sh`, called by the build and the review | contract (D-13) |
| S-6 | The stop on unsaved work after a build | decided (D-17) |
| S-7 | A launch with a removed flag | decided (D-20) |
| S-8 | `run.sh -h` | decided (D-27) |
| S-9 | The exit slugs and codes that a run can still reach | out-of-scope — none changes; each keeps its slug and code |
| S-10 | A build that wants one test file | decided (D-35) |

## Checks

- test "$(bash plugins/dev-pipeline/skills/run/run.sh -h | wc -l)" -le 45
- ! grep -nE 'cmd_grants|env_led|ci_settle|path_refs|merge_base_in|quarantine_untracked|exec_bit_restore|already_ran' plugins/dev-pipeline/skills/run/run.sh
- ! git grep -nE 'needs-plan-review|8-code-review' -- plugins schema docs/onboarding.md

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with four blockers and nine gaps. D-3, D-9, D-11, D-13, D-14 and D-17 settle the blockers. D-7, D-10, D-15, D-18, D-20, D-23 to D-25, D-28 and OR-1 settle the gaps. No implementability-probe, because the ticket has no AC block.

Split: not split. One script, its suites and the texts that name them. It is near the limit of one build session. If it must be cut, items 1, 2 and 5 of the ticket are one half.

Explore: done. Read `run.sh` with each caller, its suites, the review and run skills, and the replay kit, on main at `2bb588a8`. Read 383 run logs and 1,144 denial files on one machine. No prototype was built and no suite was run. The builds that land first are not in that tree.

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
