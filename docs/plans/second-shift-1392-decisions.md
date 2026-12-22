# Decision record — #1392 The config grill proposes no test runner for a Java backend or a subdirectory frontend

Receipt: v6

## Summary

The config grill calls `detect.sh` and proposes one `testRunners` entry for each Maven or Gradle build and each subdirectory frontend that it can judge. `detect.sh` gives the start of each command in a new `run` field. Kotlin and Groovy tests get no entry. When some test files would have no runner, the findings show their entries but onboard does not draft them.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the grill learns the stacks | It runs the `detect.sh` beside it once, with `DETECT_SKIP_GH`, `DETECT_SKIP_MCP` and `DETECT_SKIP_LSREMOTE` set, and reads `stacks`. It does so only when the T6 check is due: the lane's `commands` entry has no `testRunners` entry, and the root is a git work tree. The root `package.json` read stays in the grill, because `stacks` has no entry for it. T5 and T7 keep their own reads. | user-delegated | intent |
| D-2 | The `run` field of `stacks` | Inputs: `[repo-root]`, optional, as today. Outputs: each `stacks` entry is `{kind, dir, buildTool, run}`. `run` is shell-escaped as the drafted commands are. Maven: the wrapper or `mvn`, then `-f <dir>/pom.xml` for a subdirectory, then `-B -ntp`. Gradle: the wrapper or `gradle`, then `-p <dir>` for a subdirectory. JS: `npm --prefix <dir> run`, `yarn --cwd <dir>` or `pnpm -C <dir>`. No trailing space. The drafted commands do not change. Errors: exit 3 on a bad directory or outside a git repo, as today. | user-delegated | intent |
| D-3 | What the grill prints for several runners | Inputs: `<repo-root> [<config-path>]`, as today. Outputs: one finding per proposed runner, all with key `commands.<id>.testRunners`. `value` stays one entry object. The ids are `T6.testRunners.<id>` for the root `package.json`, as today, `T6.testRunners.<id>.<kind>` for a build at the root, and `T6.testRunners.<id>.<kind>.<dir>` for a subdirectory. `<kind>` is `jvm` or `js`. The order is the root one, then `stacks` order. A stack with no proposal gives one `notEvaluated` line under the same id. Errors: exit 0 when it ran, exit 3 on a usage or IO error, as today. | user-delegated | intent |
| D-4 | What onboard drafts | Every T6 finding that carries a `value` gives one entry of `testRunners`, in the order of the findings. Then onboard runs the grill again. The onboard skill's `testRunners` bullet and `stacks` bullet say so. | user-delegated | intent |
| D-5 | The Maven entry | `format` is `junit-xml` and `timeoutSeconds` is 900, as in the docs example. The command is `<run> clean test -Dtest={classes} -Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false`. For a root build, `when` is the two globs of the docs example. For a subdirectory it is `<dir>/src/test/java/*.java` and `<dir>/*/src/test/java/*.java`. `clean` is in it because a class that the head left in `target/` can give a false red. Two Maven builds give two entries. | user-delegated | intent |
| D-6 | The Gradle entry | `format`, `when` and `timeoutSeconds` are those of D-5. The command is `<run> cleanTest test {classes} --continue`. `cleanTest` comes before `test`, because the `--tests` options that `{classes}` writes must follow `test`. It has no task path, so it runs in each module that has a `test` task. It works in every Gradle version, so the grill reads no version. There is no `clean`, as in the docs example for Gradle. Two Gradle builds give two entries. | user-delegated | intent |
| D-7 | Test files that no proposed entry matches | Then no T6 finding of the run carries a `value`. That includes the root `package.json` finding. Each finding keeps its entry in the proposal text. It adds the number of files without a runner, and that a tagged one is red until an entry matches it or its AC is marked `unchecked`. For a `jvm` stack, the files are its tracked `.java`, `.kt` and `.groovy` files under `src/test/`, or under the language directory of another source set whose name says it tests (`integrationTest`, `functional-test`, `it`, `e2e`). Resources and test fixtures are left out. For JS, a test file belongs to the nearest `package.json` below the root that names a runner, at any depth, whether or not `detect.sh` lists it. A manifest in a fixture directory is not read. With a known runner, the test files are those that match its default pattern. With both, they are those that match either pattern. A `js` stack that depends on neither takes the root's one runner, or is undecided. Every other file belongs to the root `package.json`, which counts like the other packages, except when it depends on neither runner and there is a `js` stack. Two more kinds of file count, because a runner config can point at them. A file whose name ends in `_test`, `-test`, `_spec` or `-spec` counts. But when the root depends on exactly one runner, such a file of the root, or of a package that `detect.sh` does not list, counts only under the next rule. The next rule is for a package whose default pattern matches no file. There, each file in a `test`, `tests`, `spec`, `specs`, `e2e` or `__tests__` directory counts, and each file named like `fooTest.ts` or `test.js`. Setup files, mocks, fixtures and type declarations do not count in it. A file that a proposed entry matches never counts. When detection does not work, nothing is counted (D-12). Changed in build: `detect.sh` lists no frontend when the root has scripts or workspaces, a jest package beside a root vitest has `__tests__/` files that the root entry does not match, the proposed globs do not reach another test source set, and a package whose tests sit outside the default pattern was counted as having none. | user-delegated | intent |
| D-8 | Kotlin and Groovy | They get no entry, for Maven and for Gradle. A build with no tracked `.java` file under `src/test/java/` gets one `notEvaluated` line and no entry. With other test files, the line gives their number and says that `junit-xml` takes `.java` files only and that the `test` task runs `src/test/` only, so they stay on an `exit` runner that the operator writes. With no test file, it says so. A mixed build gets the Java entry under D-7, so its finding has no `value`. Changed in build: the tests of another source set, such as `integrationTest`, are counted too, so the line names them. | user-delegated | intent |
| D-9 | The command of a subdirectory frontend | When the subdirectory's `scripts.test` is one plain run of the runner (`t6_body_is_runner`), the command is `<run> test` plus the format's flags. npm gets `--` before the flags. `commands.<id>.test` is not read for it. Otherwise the runner is called directly, with `run` after `vitest` as at the root: `yarn --cwd <dir> <runner>`, `pnpm -C <dir> exec <runner>`, or `cd <dir> && npx <runner>` for npm. The directory is escaped. | user-delegated | intent |
| D-10 | `when` and evidence of a subdirectory frontend | Each default glob gets the prefix `<dir>/`, with the plain directory name. The lockfile version, the runner config files and the second suites are read in that directory. When the globs match no tracked file, the finding has no `value`, as at the root. | user-delegated | intent |
| D-11 | A root `package.json` and a `js` stack together | When the root one depends on vitest or jest, only the root is judged, as today. Each `js` stack gets a `notEvaluated` line that says so. When it depends on neither, or there is no root `package.json`, the `js` stacks are judged. The root line "no readable root package.json" is printed only when `stacks` is empty. The root line "depends on neither" is printed only when there is no `js` stack. The root line "depends on both" stays as today. A subdirectory manifest that `detect.sh` does not read has no `stacks` entry and gets no line. Departs from the ticket's Proposal: it read "from a frontend subdirectory's own manifest", with no condition on the root one or on what `detect.sh` reads. | user-delegated | intent |
| D-12 | When detection does not work | The cases are: `detect.sh` is missing, it exits non-zero, its output does not parse, or its `repoRoot` is not the grill's root. The grill still exits 0. The root `package.json` is judged as today, and its `value` stays. One `notEvaluated` line, `T6.testRunners.<id>.stacks`, says that builds and subdirectories were not inspected, and why. | user-delegated | intent |
| D-13 | A configured test command that joins commands | A command that holds `&&`, `\|\|`, `;` or `\|` is never extended. The runner is then called directly, and the evidence says why. | user-delegated | intent |
| D-14 | A repo that already has a `testRunners` entry | No T6 finding, as today, also when the entry covers one stack of two. The grill cannot tell a declined runner from a forgotten one. | user-delegated | intent |
| D-15 | `doctor.sh` | No change. It prints every finding as a WARN and every `notEvaluated` line, up to 10, as a note. Departs from the ticket's Proposal: it read "Update … the doctor call site (`doctor.sh:531`), and both selftests". The suites that change are those of `config-grill.sh` and `detect.sh`. | user-delegated | intent |
| D-16 | Acceptance criteria | The ticket had none. AC-1 to AC-10 come from its Proposal and from the rows above, and are added to its body. AC-4 holds the Gradle entry since `junit-xml` runs Gradle. Without them the lane has no test-first plan for this ticket. | user-delegated | intent |
| D-17 | Watch-mode scripts in a subdirectory | Out of scope. The T5 check still reads the root `package.json` only, and that gap has no ticket. The PR body names it. | user-delegated | intent |
| D-19 | Do the runners work from the repo root on a subdirectory | Yes, with vitest 4.1.11 and jest 30.5.2 and one absolute test path. The report held only that file, and the tests ran in `frontend/`. The `npm --prefix frontend run test --` form gave the same. run: `bash -c "cd frontend && npx vitest run --reporter=json --outputFile=<abs> --bail=0 '<abs>/frontend/src/a.test.ts'"` → one `testResults` row, exit 1 for the one failing test | codebase-derived | fact |
| D-20 | Does npm's `--prefix` set the directory of a direct call | No, on npm 11.6.1. The runner then starts in the repo root and does not read the subdirectory's config. `npm run`, `yarn --cwd` and `pnpm -C … exec` do start in the subdirectory. run: `npx --prefix frontend jest --json …` → no report, jest stops while it resolves its config; `npx --prefix frontend vitest run …` → the working-directory test fails | codebase-derived | fact |
| D-21 | Does config-lint accept these commands | Yes, on the merged Gradle rules. Checked for a root build, `backend`, `my app`, `it's` and `a$b`, with a wrapper and with the system tool, and for the frontend forms. run: `bash plugins/dev-pipeline/tools/config-lint.sh <config with "my\ app/gradlew -p my\ app cleanTest test {classes} --continue">` → `config-lint: OK`; the same command with no `cleanTest` → refused | codebase-derived | fact |
| D-22 | How `when` matches a subdirectory | `*` crosses `/`, and a space in a directory name matches as itself. run: `/bin/bash -c 'case "server/src/test/java/B.java" in server/*/src/test/java/*.java) echo y;; *) echo n;; esac'` → n, so both globs are needed; `my app/src/a.test.ts` against `my app/*.test.ts` → match | codebase-derived | fact |
| D-23 | What a tagged file without a runner costs | A red on each run, unless the record marks its AC `unchecked`. run: `grep -c 'matches no configured test runner' plugins/dev-pipeline/skills/run/run.sh` → 1, in the arm that adds to `red` | codebase-derived | fact |
| D-24 | The cost of the `detect.sh` call | About 0.1 s, next to 0.1 s for the grill. No network call with the three skips. run: `time (DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1 bash plugins/second-shift/skills/onboard/tools/detect.sh .)` → 0.107 total | codebase-derived | fact |
| D-25 | How the failure cases stay testable | The suite copies `config-grill.sh` into a scratch directory, alone or beside a stub `detect.sh`. No new env variable. The other cases run the real `detect.sh` on scratch repos, as `detect-selftest.sh` does. | user-delegated | intent |
| D-26 | Does one `cleanTest` reach each module | Yes. Gradle looks the name up in the project and in each subproject, and the lookup also finds a task that a rule creates. The same code is in 6.9.4 and 8.14.3. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v8.14.3/subprojects/core/src/main/java/org/gradle/execution/TaskNameResolver.java \| grep 'findByName(taskName) != null'` → `getNames().contains(taskName) \|\| project.getTasks().findByName(taskName) != null` | codebase-derived | fact |

Options weighed:

- D-1: (a) call `detect.sh` — one detection, 0.1 s more for each grill run; (b) detect again in the grill — no new call, but a second copy of the wrapper, Android and ignored-directory rules; (c) let onboard and doctor pass the stacks in — two callers to change. The agent chose (a) because the ticket recommends it and it adds one call only. No new mechanism: this is the existing script.
- D-2: (a) a `run` field — one more field that readers can ignore; (b) No new mechanism: cut the parts out of `commands.test.value` (`detect.sh`, `merge_lane`) — no new field, but it breaks when a part is left out or a Makefile target is used; (c) build the command again from `dir` and `buildTool` — loses the rule for old Maven wrappers. The agent chose (a) because `detect.sh` already computes it.
- D-3: (a) one finding per runner — `value` keeps its shape, and doctor prints one WARN for each; (b) one finding whose `value` is an array — one line, but it changes the shape that onboard reads and hides which part has no `value`. The agent chose (a) because no reader's shape changes.
- D-4: (a) draft each value — both stacks reach the config in one pass; (b) No new mechanism: keep "the one entry" in the skill — the second stack is lost, because the next grill run is silent. The agent chose (a) because the epic asks for no hand-editing.
- D-5: (a) `clean test` and 900 seconds — slower, and no stale class; (b) `test` and the default 600 — faster, and a stale class can give a false red. The agent chose (a) because it equals the documented example.
- D-6: (a) `cleanTest` for every version — one form, and no version to read; (b) `--rerun` for every version — the first form in the docs, but Gradle before 7.6 refuses it; (c) read the version from `gradle-wrapper.properties` and choose — two forms and a parser, and a system Gradle has no such file. The agent chose (a) because the lint accepts it, the docs name it, and it needs no knowledge of the version. No new mechanism: in the question text — no Gradle entry, which loses every Gradle repo.
- D-7: (a) no `value` — the check stays off, as today, and the WARN shows the entry; (b) keep `value` and add a warning — the frontend is judged at once, but each ticket with a tagged backend test goes red; (c) No new mechanism: keep `value` and say nothing — the operator finds out from a red run. The agent chose (a) because a check that is off costs less than a lane that cannot pass. For the files that count, the build weighed: (d) the nearest tracked `package.json` that names a runner, and each source set whose name says it tests — it also covers workspaces and nested packages, and a source set with an unusual name is still missed; (e) the `stacks` of `detect.sh` and `src/test/` only — it misses each frontend that `detect.sh` leaves unread, and `integrationTest`; (f) let `detect.sh` list the unread frontends too — onboard and the grill then read a stack whose checks are not drafted. The build chose (d) because the count must be the test files that no entry matches. For tests outside the default pattern, the build weighed: (g) read names and test directories — a helper in a test directory can hold the values back when the package has no other test, and a test with an unusual name is missed; (h) hold the values back whenever a package matches nothing — a frontend with no test then turns the backend's check off; (i) count such names beside a one-runner root too — a repo with a second suite such as Nest's `app.e2e-spec.ts` loses the entry that it gets today; (j) No new mechanism: the default patterns only (`t6_js_globs` in `config-grill.sh`) — onboard drafts the backend's entry, the frontend's finding goes silent, and its tagged tests are red. The build chose (g) because it counts files that exist and keeps today's root proposals.
- D-8: (a) no entry — a Kotlin repo adds its own; (b) propose an `exit` entry for Kotlin through `-Dtest` or `--tests` — more coverage, but a new command shape that no ticket asks for. The agent chose (a) because the docs keep Kotlin on `exit` by hand. For the line, the build weighed: (c) name the other source sets too — the count and the reason agree; (d) keep the Kotlin and Groovy wording — it is wrong for a build with only `integrationTest` Java files. The build chose (c) because the line must give the true reason.
- D-9: (a) the `test` script, else a direct call in the subdirectory — keeps the script's environment, and `cd` is a new form for npm only; (b) always the direct call — one form, but it drops variables set in the script; (c) `npx --prefix` — starts in the wrong directory (D-20). The agent chose (a) because it is the root rule applied to a subdirectory.
- D-10: (a) read everything in the subdirectory — correct evidence; (b) No new mechanism: keep the root reads of `t6_lock_version` — it names the wrong lockfile or none. The agent chose (a) because wrong evidence misleads the review screen.
- D-11: (a) the root first — nothing that is proposed today changes; (b) judge both — two entries claim the same files, and the first one wins. The agent chose (a) because the root globs already match the subdirectory's files.
- D-12: (a) keep the root proposal and say what was not inspected — no loss against today; (b) drop every T6 finding — a broken helper hides a gap that the grill can see. The agent chose (a) because the grill must never fail on its own helper.
- D-13: (a) never extend a joined command — the direct call runs instead; (b) file it as its own ticket — the wrong command stays for Java and React repos. The agent chose (a) because joined commands are the usual shape for these repos.
- D-14: (a) stay silent, as today — a forgotten stack is not reported; (b) report each stack that no entry matches — finds it, but warns forever on a declined one. The agent chose (a) because it changes nothing for repos that are configured.
- D-15: (a) no change — doctor already prints both kinds of line; (b) a doctor case for JUnit — tests the same loop twice. The agent chose (a) because the grill suite proves the output.
- D-16: (a) add an AC block — the lane plans one test for each AC; (b) record that there is none — the lane skips its test-first checks. The agent chose (a) because #1388 and #1391 did the same.
- D-17: (a) name it in the PR body — the gap stays open; (b) extend T5 here — a second check in this change. The agent chose (a) because the ticket is about T6.
- D-25: (a) copy the script beside a stub — no change to the product; (b) an env variable for the path — a new option for tests only. The agent chose (a) because it adds no option.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: a root Maven build and one in `server/` with a wrapper each give a `junit-xml` value with `clean test` and the right `-f` path. The globs match a test in the build and in a module below it, and no file outside `server/`. config-lint accepts both.
AC-2: for npm, yarn and pnpm, a frontend in `frontend/` gives a vitest or jest value whose globs all start with `frontend/`. A plain `test` script is extended. Any other script gives the direct call that starts in `frontend/`. The evidence names the lockfile and the runner config of `frontend/`. config-lint accepts each value.
AC-3: Maven `server/` with vitest `frontend/`, and Gradle `backend/` with vitest `frontend/`, each give two findings in one run. A config with both values passes config-lint, and the next grill run has no T6 finding.
AC-4: a root Gradle build and one in `backend/`, with and without a wrapper, each give a `junit-xml` value. Its command is the build's command start and then `cleanTest test {classes} --continue`. The globs match a test in the build and in a module below it, and no file outside the build's directory. config-lint accepts each value.
AC-5: a Maven build and a Gradle build with Java and Kotlin tests, and a Java build beside a frontend that depends on both runners and has test files, each give findings that have the entry in the proposal, have no `value`, and state the count of files without a runner. A Java build beside a root `package.json` whose `test` script calls an unread `frontend/` with test files does the same. A vitest frontend that also holds a file under `__tests__/` with no test suffix keeps its `value`.
AC-6: a Maven build and a Gradle build with only Kotlin tests, and one with no tests, each give one `notEvaluated` line with the reason. So does a subdirectory that depends on both runners, and one that depends on neither. A second stack in the same repo still gets its finding.
AC-7: with no `detect.sh`, with one that exits 3, and with a grill root below the git top level, the grill exits 0, prints one line about the builds and subdirectories, and keeps the root proposal. Stub `gh` and `claude` commands on the `PATH` are not called, and no `git ls-remote` runs.
AC-8: for a build and a frontend in directories with a space, `bash -c` parses the proposed command to the right directory, and the globs match the tracked files there.
AC-9: a configured `yarn test && ./mvnw test` on a repo whose `test` script is a plain vitest run gives the direct runner call, with no part of the configured command in it.
AC-10: `detect.sh` prints the right `run` for Maven and Gradle at the root and in a subdirectory, with and without a wrapper, for an old Maven wrapper, and for npm, yarn and pnpm subdirectories.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `config-grill.sh`, read by onboard and doctor | contract (D-3) |
| S-2 | The `stacks` list of `detect.sh`, read by onboard and the grill | contract (D-2) |
| S-3 | The drafted `testRunners` on onboard's review screen | decided (D-4) |
| S-4 | A finding with an entry but no `value` | decided (D-7) |
| S-5 | The line for a build with no Java tests | decided (D-8) |
| S-6 | The line when detection does not work | decided (D-12) |
| S-7 | Doctor's WARN and note lines | decided (D-15) |
| S-8 | The "No `testRunners`" bullet in `docs/config-schema.md` | decided (D-3) |
| S-9 | Integration tests named `*IT.java` | out-of-scope — the docs already state that `junit-xml` does not support Failsafe. |
| S-10 | T5 and T7 of the grill | out-of-scope — T5 is D-17, and T7 asks a different question. |
| S-11 | Proof of the Java entries on a real Maven or Gradle build | out-of-scope — #1393 runs each layout end to end. |

## Checks

- `bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`
- `bash plugins/second-shift/skills/doctor/tools/doctor-selftest.sh`

## Intake steps

Requirements: the ticket body, with an AC block that intake added. spec-reviewer: not ready, 4 blockers. The Interview closed all 4 from the code and from runs on scratch repos. The probe found 1 guess-point, and D-7 now settles it. It reported AC-2 as departed. D-11 and the amended criterion now agree. The record was refreshed after #1390 merged, and Gradle moved into scope. A second probe on the refreshed record found 1 minor guess-point and 1 gap for unread frontends. D-7 now settles both, and AC-2 names what `detect.sh` reads. The operator was not present, so each choice is delegated.

Split: not split. The register holds more than 10 choices, but all of them shape one check in one script and one field that it reads. No part ships alone.

Explore: done. Read the grill and its suite, `detect.sh`, the doctor call, the onboard skill, config-lint and the check in `run.sh`. Ran the proposed frontend commands with a real vitest and a real jest.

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
