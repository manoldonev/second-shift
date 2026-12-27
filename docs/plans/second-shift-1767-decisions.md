# Decision record — #1767 The lane no longer proves that a new test fails without the change, and no longer checks test tags

Receipt: v8

## Summary

A run no longer proves that a new test fails without the change, and it no longer checks test tags in the task plan. The config keys and the onboarding proposal for that proof go too. The review names the test of each criterion and judges it. About 3,300 lines go. The build starts from a main that holds the earlier tickets of #1759, up to #1766. Find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The four items under the ticket's "What goes" go. The parts under "What stays" stay. | user-answered | intent |
| D-2 | What leaves `run.sh` | The functions `plan_coverage`, `fails_without_change` and each `fwc_*` helper. The readers of the two config keys. `file_grants`, `file_runners` and `subst_many`. The mark file `red-tree` and its repair at launch. The two lines in the run block. The slug `plan-coverage-uncheckable`, also in the header and in the skill `run`. | user-delegated | intent |
| D-3 | What stays in `run.sh` | `bounded_group` and its limits, because each configured check runs through it. Its variables lose the `FWC_` prefix. `subst`, `shquote`, `record_at_head` and `PLAN_REL` stay, because other code reads them. | user-delegated | intent |
| D-4 | Whether that cut of `run.sh` holds | Yes. run: `run-selftest.sh on a trial cut of run.sh, 3423 to 2893 lines` → 147 passed, 0 failed. run: `SELFTEST_CASES=as2t bash run-audit-selftest.sh` → on the trial 3 passed: a check past its limit is still stopped with its children | codebase-derived | fact |
| D-5 | How a build runs one test file | The build prompt has one text for every repo. Run each test file that you changed, and each test file that covers the changed behavior, on its own, with the repo's test runner. When such a call is refused, write it to a script in the scratch directory and run that script. The prompt's rule on a denied command and the refusal of `lane-permission-hook.sh` name this one exception. Every other refused command is skipped and named in the PR body, also a check of the list. Changed in build: the rule and the hook said to skip each refused command, so one refusal had two answers. | user-delegated | intent |
| D-6 | Whether a build may do that | Yes, with no new permission. run: `grep -c 'Bash(bash \$SCRATCH' plugins/dev-pipeline/skills/run/run.sh` → 1 or more: `build_allowlist` grants `bash` on each script in the scratch directory. The grant for the first word of `commands.test` covers most direct calls until #1768 | codebase-derived | fact |
| D-7 | The whole test command in a build | The prompt still says not to run `commands.<id>.test` for a test file that the build can run on its own, because the scheduler runs it in every round. This now holds in every repo with a `test` command. A handoff session does not get this sentence, as today. | user-delegated | intent |
| D-8 | A file that a check already ran | A `## Checks` command of the form `bash <path>` is still not repeated when a result line names its path. The match on a runner's command goes with the key. | user-delegated | intent |
| D-9 | The task plan | It stays the first commit of a build whose record has a `## Test intent` section. It keeps its groups and tasks, and a test task still comes before its implementation. The ids, the `file::case` grammar and the texts on red plans go. Nothing checks the plan. | user-delegated | intent |
| D-10 | The text in the review prompt | One `SHARED` block, `review-criterion-tests`, in the skill `review`. `run.sh` prints it in the prompt of the review session, and the block joins `shared_texts_readable`. It says: for each criterion of the ticket, name in `## Notes` the test that proves it, and say whether that test would fail without the change. These lines stay although they changed no finding, and they do not count toward the word limit. Each line starts with `- criterion: `, and `verdict-check.sh` leaves such a line out of its count. Changed in build: the checker still counted the lines, so a ticket with many criteria could fail the check. | user-delegated | intent |
| D-11 | A real run or a judgment | A judgment, in both kinds of review. The block names no run on the base commit. Changed in build: the ticket asks for one sentence and allows no other replacement mechanism, and a run on the base commit is the proof that it retires. | user-delegated | intent |
| D-12 | Which session can do that run | None is asked to. The review session of a run may run no test at all, as before. Changed in build: D-11 no longer asks a hand-run review for the run. | user-delegated | intent |
| D-13 | A criterion with no proving test | The block says that this is a completeness finding, when the criterion is about new behavior. The present exceptions stay: docs, instruction text and wording need no test, and a test of behavior that existed before may pass without the change. `pass-1-review.md` does not change. | user-delegated | intent |
| D-14 | What pass 1 already says | run: `grep -c 'with no test that proves it is a completeness finding' plugins/dev-pipeline/skills/run/pass-1-review.md` → 1. So a build with no test for a criterion gets a finding there already | codebase-derived | fact |
| D-15 | The two config keys in the schema | `testRunners` and `testSupport` stay as optional keys with a description only, and accept any value. So a config that passes today passes, also with an entry that was wrong. The rules on `testRunners[].command` leave `config-lint.sh`. Both copies of the schema change alike. | user-delegated | intent |
| D-16 | The message of the lint | `config-lint.sh` exits 0 and names each such key on its `OK` line, with the words that it is ignored and can be deleted. It is the `OK` line because `doctor` shows only the last line of a pass. | user-delegated | intent |
| D-17 | The message of a run | `run.sh` logs one line at launch when the `commands` entry that it reads sets one of the two keys. The line names the keys and says that they are ignored. With no such key it logs nothing. It does not go into the PR body. | user-delegated | intent |
| D-18 | Until when the keys are accepted | Through v21. The schema drops them in v22.0.0, and the lint then refuses them as unknown. The migration note says so. This pull request adds no reminder and no date check. | user-delegated | intent |
| D-19 | The interface of `post-review-status.sh` | It is the second caller of `plan-coverage.sh`, on an approve. Inputs: `<pr> <sha> <body-file> <target-url>` (required), or `--recheck <comment-id> <pr> <sha> <target-url>`, and `--repo` (optional). Outputs: the status `second-shift/review`, `success` on an approve and `failure` on needs-work, with exit 0. Errors: exit 1 when the body breaks a rule, with nothing posted, or `error` posted under `--recheck`. Exit 2 on a usage error, a check that cannot run or a comment that cannot be read. Exit 3 when a post fails. The two record arguments go, because only the coverage read them. | user-delegated | intent |
| D-20 | The skills `build` and `review` | Each text on the coverage check, the proof and the plan beside the record goes, with the note `fails without the change: no result`. In the build prompt, the sentence on what the scheduler grades names only `## Checks`. | user-delegated | intent |
| D-21 | The `## Test intent` section of a receipt | It stays, with the ids, a behavior line for each and `exempt`. Intake no longer writes or asks for `holds` and `unchecked`, because only the removed checks read them. The two paragraphs "A Java criterion" and "A test that no runner takes" in `receipt.md` go. | user-delegated | intent |
| D-22 | Older receipts | They stay valid. `ledger-lint.sh` still accepts `holds` and `unchecked`, with no new receipt version. Only its comments change, where #1766 left a text on the removed checks. | user-delegated | intent |
| D-23 | The intake texts that follow | `receipt.md`, the "Test intent" section of `interviewing-baseline`, and the paragraph on these lines in `implementability-probe.md`. | user-delegated | intent |
| D-24 | The onboarding proposal | All of T6 leaves `config-grill.sh`, the Java runners too, with `is_watcher`, `MANIFEST` and `SCRIPTS`. T7, a Java build that no check runs, stays with the block that reads `detect.sh`. T7 no longer says "and no test runner". | user-delegated | intent |
| D-25 | Whether T7 works without T6 | Yes. run: `config-grill-jvm-selftest.sh on a trial cut of the grill, 1226 to 812 lines` → 22 assertions fail, each one labeled t6. No T7 assertion fails | codebase-derived | fact |
| D-26 | Other readers in onboard and doctor | In `detect.sh`, the `run` value of each `stacks` entry goes with its cases, because only T6 reads it. In `doctor.sh`, the Java check no longer reads `testRunners`. The texts on the runner proposal leave the onboard skill and `docs/onboarding.md`. | user-delegated | intent |
| D-27 | Tests that go whole | `run-cases-selftest.sh`, `run-judge-selftest.sh`, `run-junit-selftest.sh` and `plan-coverage-selftest.sh`. Their lines leave the list of slow suites. The ticket says that tests go with the code they test. | user-delegated | intent |
| D-28 | Cases that go from other suites | The `fw` and `pc` cases of `run-record-selftest.sh`, with the fake builds in the library that only they use. The case `sr-plan`. The coverage cases of `post-review-status-selftest.sh`. The T6 cases of both grill suites. The `testRunners` case of `doctor-selftest.sh`. The runner assertions of `committed-config-selftest.sh`. | user-delegated | intent |
| D-29 | Tests that come or move | One new case in `run-record-selftest.sh`: a config with both keys, a record with an `AC-n` line and a build with no plan. It shows the D-17 line, a runner command that never ran, a review prompt with the block, and an approve. The cases `cs6` and `cs7` move to `run-audit-selftest.sh`, cut to `bash <path>`. The case `poll-bound` moves there too, whole. The cases `cs8` and `cs9` come back there for the prompt text that stays: what an unattended build and a handoff are told about one test file, and the findings without `passed` lines. The table of the lint gets both keys with a value of a wrong shape. Changed in build: `poll-bound`, `cs8` and `cs9` stood in suites that go, but they test the session time limit and prompt text, which stay. | user-delegated | intent |
| D-30 | The library of the run suites | `SELFTEST_CASES` stays, because it runs single cases of a slow suite by hand. The `case` result lines and the code that folds them go. `servers-cleanup-selftest.sh` read one of them, and now reads the `ok` line of the selected case. Changed in build: the row said that nothing reads the lines, and that suite did. | user-delegated | intent |
| D-31 | This repo's own config and text | Both keys leave `.claude/second-shift.config.json`. `CLAUDE.md` gets one sentence under "Verification" on how to run one suite, and single cases of a run suite with `SELFTEST_CASES`. No file in a subfolder of `.claude/` changes. | user-delegated | intent |
| D-32 | The other checks that name the keys | The four rows in `check-config-shadowing.sh` go. So do the mentions of `plan-coverage` in `check-no-archeology.sh` and in the rows of `no-archeology-baseline.tsv`. In `docs/config-schema.md`, the sections on the proof, on JUnit and on one-file commands go. One sentence there says that both keys are ignored. | user-delegated | intent |
| D-33 | The checks of the lane that builds this ticket | The installed version still has both checks, with the runners of the main checkout. They do not run here, because this ticket has no AC block. run: `bash plugins/dev-pipeline/tools/plan-coverage.sh <this record> <no plan>` → exit 3, not applicable. `run.sh` skips the proof on that answer | codebase-derived | fact |
| D-34 | What that means for the build | It writes no ids in its plan, whatever its prompt says about them. The one-file commands of its prompt come from the main checkout and still work. The first receipt with an `AC-n` line that meets the new version is the first real use of the new text. | user-delegated | intent |
| D-35 | A run that an older version left in the proof | Its worktree can still stand on the record commit. The repair for that state goes, and `worktree_ready` still tries to put the tree back on the branch. When the next launch cannot use the worktree, the operator removes it and launches again. | user-delegated | intent |
| D-36 | PR title and trailer | `feat(dev-pipeline,intake-toolkit,second-shift): a run no longer proves that a test fails without the change, and no longer checks test tags`. Not breaking: a config with the keys still passes, and no repo has to act. The `Changelog:` entry carries a `Migration:` line with the text of D-37. | user-delegated | intent |
| D-37 | Migration note | One bullet in the v21.0.0 entry of `docs/migrations/README.md`: delete `testRunners` and `testSupport` when you like. They are ignored in v21, and v22.0.0 refuses them. The slug `plan-coverage-uncheckable` no longer occurs. | user-delegated | intent |
| D-38 | A limit on what comes | Outside tests, docs and skill texts, at most 40 new lines. When it needs more, the build stops and says so in the PR body. | user-delegated | intent |

Options weighed:

- D-1: (a) the four items — two checks with little yield go; (b) keep the check in a smaller form — most of the code stays. The operator (user-answered) chose (a) because they approved the plan with two exceptions that are not in this ticket. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) all of it, the repair at launch too — no leftover; (b) keep the repair for one release — code for a stop in one short phase. The agent (user-delegated) chose (a) because the ticket wants no tombstones.
- D-3: (a) keep the function and rename its variables — each name says what it does; (b) keep the names — they point at a check that is gone. The agent (user-delegated) chose (a) because it is a few lines.
- D-5: (a) one text and the present permissions — nothing to configure; (b) keep `testRunners` for this use alone — the key is then not ignored, against the ticket; (c) a new key for one test file — new configuration; (d) skip a refused test run — in a repo whose runner is not granted, a build then tests nothing before the push. The agent (user-delegated) chose (a) because the ticket allows no other replacement, and the rule on a denied command and the hook now say the same.
- D-7: (a) the sentence for every repo — a build saves a full test run, and a missed red costs one attempt; (b) drop it — each build runs the whole suite and the scheduler runs it again. The agent (user-delegated) chose (a) because that is how the repos with runners work today.
- D-8: (a) keep `bash <path>` only — the usual form is covered; (b) drop the rule — a slow suite can run twice in a round. The agent (user-delegated) chose (a) because it needs no config.
- D-9: (a) keep the plan without ids — the build still starts from its tests; (b) drop the plan — the ticket names only the tags. The agent (user-delegated) chose (a) because the ticket's text says so.
- D-10: (a) a block in the review session — both kinds of review use one text; (b) in pass 1 — that prompt asks for the test already, and #1565 measures it. The agent (user-delegated) chose (a) because the result lands in the verdict. For the word limit: (c) the checker leaves the lines out, by a fixed start — the lines never push out other notes; (d) the lines count — ten criteria already pass the limit. The agent (user-delegated) chose (c) because the other judgment lines work the same way.
- D-11: (a) run it where the session may, else read — a proof where it is cheap; (b) always read — an opinion only; (c) let the lane's review run tests — new permissions and new time. The agent (user-delegated) chose (b) because the ticket asks only what the reviewer judges.
- D-12: (a) no review is asked for the run — it follows D-11; (b) only a hand-run review — it repeats the retired proof by hand. The agent (user-delegated) chose (a) because D-11 changed.
- D-13: (a) the severity that pass 1 has — one rule in both places; (b) never a finding — a missing test passes in silence. The agent (user-delegated) chose (a) because CLAUDE.md asks for a test with each noticed change.
- D-15: (a) accept any value — no config goes red; (b) keep the shape rules — code for a value that nobody reads. The agent (user-delegated) chose (a) because the ticket says that the keys are ignored.
- D-16: (a) on the `OK` line — `doctor` shows it with no change; (b) a line of its own — `doctor` hides it. The agent (user-delegated) chose (a) because people read `doctor`.
- D-17: (a) one log line — the ticket asks for one line; (b) also in the PR body — noise on every pull request. The agent (user-delegated) chose (a) because it is the least that the ticket asks for.
- D-18: (a) through v21 — one major release, as the ticket says; (b) drop them at once — each config that sets them goes red. The agent (user-delegated) chose (a) because the ticket says so.
- D-19: (a) drop the two arguments — no dead input; (b) keep them unused — callers stay the same. The agent (user-delegated) chose (a) because only the skill `review` calls the script.
- D-20: (a) remove each text — a session gets no order that it cannot follow; (b) keep the note on the missing proof — it names a check that is gone. The agent (user-delegated) chose (a) because removal means removal.
- D-21: (a) drop the two forms for new receipts — intake asks one kind of question less; (b) keep them — intake asks about a check that is gone, and can hold a launch on it. The agent (user-delegated) chose (a) because they have no reader.
- D-22: (a) the lint still accepts them — old receipts and records launch; (b) refuse them — a new receipt version. The agent (user-delegated) chose (a) because #1766 allows no new version.
- D-23: (a) the three texts — they agree with each other; (b) only `receipt.md` — the probe asks for forms that are gone. The agent (user-delegated) chose (a) because each one is read in every intake.
- D-24: (a) all of T6 — the proposal feeds only the removed check; (b) keep the Java runners — they feed nothing. The agent (user-delegated) chose (a) because T7 is the Java support that #1765 keeps.
- D-26: (a) remove what only T6 read — no value without a reader; (b) leave `run` in place — dead code. The agent (user-delegated) chose (a) because this change orphans it.
- D-27: (a) delete the four suites — their code is gone; (b) rewrite them — nothing is left to test. The agent (user-delegated) chose (a) because the ticket says so.
- D-28: (a) delete these cases — what they guard is gone; (b) adapt them — tests of an absence. The agent (user-delegated) chose (a) because other cases cover what stays.
- D-29: (a) one new case and five moved ones — each point of "Done when" has a proof, and the session time limit and the build prompt keep their tests; (b) no new case — an ignored key could start a runner again. The agent (user-delegated) chose (a) because `CLAUDE.md` asks for a case for a change in `run.sh`.
- D-30: (a) keep the selection and drop the lines — a few lines stay; (b) drop both — a one-case run of a slow suite is gone. The agent (user-delegated) chose (a) because sessions use the selection, and the one reader of the lines can read the `ok` line.
- D-31: (a) one sentence in `CLAUDE.md` — a build reads it; (b) nothing — a build must find the settings in the library. The agent (user-delegated) chose (a) because the config no longer carries them.
- D-32: (a) one sentence in the guide — a reader learns what the key does; (b) nothing — the schema accepts a key that the guide does not know. The agent (user-delegated) chose (a) because the keys stay for one release.
- D-34: (a) a record with no AC ids, as the ticket has none — the old checks stay out of the way; (b) add ids to the ticket — the old lane then asks for tests that fail on main, and tests of a removal rarely can. The agent (user-delegated) chose (a) because the ticket has a "Done when" list.
- D-35: (a) the operator removes the worktree — no code for a rare stop; (b) keep the repair for one release — a tombstone. The agent (user-delegated) chose (a) because the ticket wants no tombstones.
- D-36: (a) `feat` without a breaking mark — nobody has to act; (b) a breaking mark — a reader looks for an action that is not there; (c) `refactor` — a patch for a change that each run shows. The agent (user-delegated) chose (a) because the keys are still accepted.
- D-37: (a) one bullet with the next step — the later refusal is no surprise; (b) only the changelog — the v22 change has no notice. The agent (user-delegated) chose (a) because the refusal comes later.
- D-38: (a) a limit — growth shows early; (b) no limit — a new check can grow in its place. The agent (user-delegated) chose (a) because the ticket is about less code.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-29 names what the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The log line of a run with an ignored key | decided (D-17) |
| S-2 | The `OK` line of `config-lint.sh`, also in `doctor` | decided (D-16) |
| S-3 | `post-review-status.sh`, called by the skill `review` | contract (D-19) |
| S-4 | The review prompt and the lines in `## Notes` | decided (D-10) |
| S-5 | The build prompt on one test file and on the plan | decided (D-5) |
| S-6 | The run block on the pull request | decided (D-2) |
| S-7 | The terminal slugs of a run | decided (D-2) |
| S-8 | The public schema that editors read | decided (D-15) |
| S-9 | The findings of the grill in onboard and `doctor` | decided (D-24) |
| S-10 | What intake asks about a criterion | decided (D-21) |

## Checks

- test -z "$(git grep -lE 'plan-coverage|plan_coverage|fails_without|fails-without|fwc_|FWC_|file_runners|T6[.]testRunners' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations')"
- test -z "$(git grep -lE 'testRunners|testSupport' -- .claude plugins/intake-toolkit plugins/second-shift plugins/dev-pipeline/skills/build plugins/dev-pipeline/skills/review scripts)"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs another pass, with three blockers, six warnings and one note. D-5 to D-8 settle the first blocker, D-15 to D-18 the second, and D-21 to D-23 the third. D-3, D-9 to D-13, D-19, D-24 to D-31 and D-35 settle the rest. No implementability-probe, because the ticket has no AC block.

Split: not split. Most of the change is deletion, and the two checks share one code path. It fits one build session.

Explore: done. Searched for every caller on main at `2bb588a8`. Cut `run.sh` and the grill in a scratch copy and ran suites on both. The builds that land first are not in that tree.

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
