# Decision record — #1390 The junit-xml runner has no Gradle report location, and an up-to-date test task writes no report

Receipt: v6

## Summary

The ticket makes the `junit-xml` runner format work for Gradle. The scheduler runs all tagged JUnit classes in one Gradle call and judges each named test by its rows in `build/test-results/test/`. Gradle writes display names into those rows, so a Gradle runner gets its own name rule. The Maven behavior does not change.

Open regions: OR-1, the shapes come from the Gradle and JUnit sources and not from a real Gradle run. The default is to build on those shapes.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How lint and the scheduler tell Gradle from Maven | By the command, under the one format `junit-xml`. The unquoted word `-Dtest={classes}` means Maven. If that word is absent, `{classes}` as its own unquoted word means Gradle. For lint only, a command with neither word that calls `gradle` or `gradlew`, with or without a path, is Gradle too, so that it gets the Gradle messages. Each other command gets the Maven messages, as today. The scheduler never runs lint. It takes a command that holds the text `-Dtest={classes}` anywhere as Maven, and each other `junit-xml` command as Gradle. | user-delegated | intent |
| D-2 | The Gradle form of the `junit-xml` entry | One call per leg over all tagged files of the runner. Inputs: `format: "junit-xml"` (required). `when` (required). `command` (required), which carries as its own unquoted words `{classes}`, `--continue`, and one of `--rerun`, `cleanTest` or a task path that ends in `:cleanTest`. `timeoutSeconds` (optional, 600). Outputs: each `{classes}` becomes `--tests <class>` once per tagged class, joined by spaces, with the fully qualified name shell-quoted. Errors: config-lint names each missing word. It refuses a word that is `--tests` or starts with `--tests=`, and says that `{classes}` already writes it. It refuses the word `--fail-fast`, because it cuts the report. It refuses `{file}`, `{files}` and `{cases}` as for Maven. It refuses `{report}` with a Gradle message that names `build/test-results/test`. The four Maven words are not required. | user-delegated | intent |
| D-3 | Where the scheduler finds the Gradle reports | `build/test-results/test/TEST-*.xml` in the module of each tagged file. The module root is the path before `src/test/java/`, as for Maven. The scheduler deletes, runs, copies and reads as it does for Maven, with this directory in place of the Surefire one. No init script ships. A build that moves its build directory, or that runs the tests in a task with another name, gets the red "no readable report", which names this directory. | user-delegated | intent |
| D-4 | Which Gradle row belongs to a named test | `classname` matches as for Maven. Decode `&lt;`, `&gt;`, `&quot;` and `&amp;` in the row's `name` first. A row is a method row when its name is the case plus a parameter list, an index in brackets, or both, and nothing else: `m()`, `m(int)`, `m[0]`, `m(int)[1]`. A row is an exact row when its name equals the case. The method rows fold as for Maven. One exact row and no method row is judged by that row. Two or more exact rows, or an exact row beside a method row, give `ambiguous <n>`, with n the number of matching rows. The Surefire cut at the first space or bracket stays for Maven only. | user-delegated | intent |
| D-5 | How a parameterized or display-named test is named in the plan | By the text that Gradle writes, in backticks: ``OrderTest.java::`refunds a paid order` ``, ``OrderTest.java::`[1] amount=5` ``. For a `@Nested` class, the class names still come first. The build prompt says this only when a Gradle runner is configured. For a config that also has a Maven runner, the prompt says which rule belongs to which runner. A name that holds ` > ` cannot be named. The docs state that limit. | user-delegated | intent |
| D-6 | One case for all invocations of a parameterized test | The docs describe a consumer setting, and nothing requires it. `src/test/resources/junit-platform.properties` with `junit.jupiter.params.displayname.default={displayName}[{index}]` makes the row `m(int)[1]`. The method name then covers all invocations. It needs JUnit 5.8 or later. A `name` on the annotation overrides it. The file must be in the repo before the run. | user-delegated | intent |
| D-7 | The staleness rule | Keep the ticket's lint rule, beside the scheduler's own delete of the old reports. The delete alone makes the task out of date (D-11). The lint word covers a watcher that misses the delete, and it costs the consumer one word. Lint cannot see the Gradle version, so the docs say that `--rerun` needs 7.6. | user-delegated | intent |
| D-8 | Exit code and modules with no matching class | Judged by the rows, as for Maven. A module with no matching class fails with "No tests found for given includes" (D-12), so a call over a multi-module build usually exits non-zero. The rows of the other modules still count, because `--continue` is required. No setting is asked of the consumer. | user-delegated | intent |
| D-9 | The Gradle daemon and the time bound | config-lint does not require `--no-daemon`. The docs say that a daemon runs outside the process group of the call, so the kill reaches the client only. The tests of that call are red in each case. | user-delegated | intent |
| D-10 | Which name Gradle writes in the XML | The display name, from Gradle 6.6 to 9.9.4. Gradle 6.5.1 and older write the method name. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v9.9.4/platforms/software/testing-base/src/main/java/org/gradle/api/internal/tasks/testing/junit/result/JUnitXmlResultWriter.java \| grep 'new TestCase(methodResult'` → `new TestCase(methodResult.getDisplayName(), className, …)`. A default JUnit 5 invocation is `[1] first`, with no method name. A plain method is `m()`. | codebase-derived | fact |
| D-11 | Does `test` write the XML again after the scheduler deleted it | Yes. The report directory is a declared output of the task, so a deleted report makes the task run again. With the build cache on, the task restores the XML of the same inputs instead. A failed task is never up to date. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v9.9.4/platforms/software/reporting/src/main/java/org/gradle/api/reporting/DirectoryReport.java \| grep -A2 '@OutputDirectory'` → `DirectoryProperty getOutputLocation();` | codebase-derived | fact |
| D-12 | Does `--tests` fail a module with no matching class | Yes, and no command-line option turns it off. The only switch is `failOnNoMatchingTests` in the build script. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v9.9.4/platforms/software/testing-base/src/main/java/org/gradle/api/tasks/testing/AbstractTestTask.java \| grep -B1 'return createNoMatchingTestErrorMessage'` → `} else if (shouldFailOnNoMatchingTests()) {` | codebase-derived | fact |
| D-13 | What `--continue` runs after a failure | Each task whose own dependencies did not fail. So a compile error in one module does not stop the tests of an independent module. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v8.14.3/platforms/documentation/docs/src/docs/userguide/running-builds/features/command_line_interface.adoc \| grep 'When executed with'` → `Gradle executes _every_ task in the build if all the dependencies for that task are completed without failure.` | codebase-derived | fact |
| D-14 | Does `--tests <class>` run the `@Nested` classes | Yes. The filter checks each enclosing class, in 6.9.4 and in 9.9.4. Each nested class gets its own report file with `classname` `Outer$Inner`, and the judge reads all files of the module. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v9.9.4/platforms/jvm/testing-jvm-infrastructure/src/main/java/org/gradle/api/internal/tasks/testing/junitplatform/filters/ClassMethodNameFilter.java \| grep transitively` → `--tests Parent} should pull in tests from {@code Parent$Nested} transitively` | codebase-derived | fact |
| D-15 | Where the options go on the command line | `--tests` and `--rerun` are task options. They follow the `test` task, with no other task between. `--continue` is a Gradle option and can go anywhere. A wrong place is a Gradle error, and the run shows it as a red. run: `curl -sf https://docs.gradle.org/7.6/release-notes.html \| grep -o 'All tasks can now use the <code>--rerun</code> option'` → the same text, in the notes of 7.6 | codebase-derived | fact |
| D-16 | Does `fwc_compile_error` read Gradle's compiler output | Yes, with no change. Gradle prints javac's form with the absolute path, and an indented copy in the failure summary. run: `curl -sf https://raw.githubusercontent.com/gradle/gradle/v9.9.4/platforms/jvm/java-compiler-worker/src/main/java/org/gradle/api/internal/tasks/compile/DiagnosticToProblemListener.java \| grep -m1 'error: '` → `/.../src/main/java/Foo.java:10: error: ';' expected` | codebase-derived | fact |
| D-17 | Builds in a subdirectory | No extra rule. `gradle -p backend` and `backend/gradlew -p backend` run from the repo root, and the module root comes from the path of the tagged file. run: `grep -c 'inv -p \$q' plugins/second-shift/skills/onboard/tools/detect.sh` → 1 | codebase-derived | fact |
| D-18 | Files that other open work changes | Two open PRs edit `run.sh` and `run-selftest-lib.sh`. Neither touches a `junit` line. The build finds each place by its symbol, and re-reads `fwc_leg`, `fwc_junit_verdict` and the `testRunners` prompt text on its own base. The runner proposals of #1392 also edit `docs/config-schema.md`, in another section. run: `gh pr diff 1570 \| grep -c '^[-+].*junit'` → 0, and the same for `gh pr diff 1573` | codebase-derived | fact |
| D-19 | Where the tests go | `run-junit-selftest.sh` gets a fake Gradle beside its fake Maven and reuses its fixture helpers. config-lint gets cases in its two reporting-runner fixtures. No case needs a real Gradle. | user-delegated | intent |
| D-20 | Proof against a real Gradle build | Parked under OR-1. Owner: the operator. It is resolved by the end-to-end run of #1393. | deferred | open |
| D-21 | Acceptance criteria | The ticket had none. AC-1 to AC-8 are drafted from its Proposal and from the rows above, and are added to its body. The reason: without them the lane has no test-first plan for this ticket. | user-delegated | intent |

Options weighed:

- D-1: (a) read the tool from the form of `{classes}` in the command — one format, no new key, and it works behind a wrapper script; (b) a second format value for Gradle — explicit, but it adds a name to the schema, the docs, the prompts and each format list; (c) a new key on the entry — explicit, but the command already says it, and the two can disagree; (d) look for `gradle` in the command — it misses a wrapper script. The agent chose (a) because the two selectors already differ and lint requires one of them. No new mechanism: in the question text — the Maven form alone, which loses every Gradle repo.
- D-2: (a) `{classes}` writes `--tests` itself — the ticket's form, and it needs one lint rule against a second `--tests`; (b) `--tests {classes}` with a comma list — Gradle does not split a comma. The agent chose (a) because (b) does not work.
- D-3: (a) read the fixed directory — nothing ships, and it reuses the Maven path; (b) ship an init script — it could also write method names, ignore failures and move the reports, but it adds a Groovy program that no lane or CI machine runs, a placeholder and a dispatcher entry. The agent chose (a) because the ticket recommends it and D-4 covers the names.
- D-4: (a) method rows plus an exact row — each Gradle test can be named; (b) method names only — smaller, but no display-named and no default parameterized test can be judged; (c) the Surefire cut unchanged — a row `refunds nothing` would count for a method `refunds`, which can prove a wrong test. The agent chose (a) because both kinds of test are common in a Java repo, and the vitest and jest formats already take the rendered title.
- D-5: (a) the rendered text as the case — the same rule as vitest and jest; (b) read `@DisplayName` from the Java source — the plan keeps method names, but it adds a Java parser. The agent chose (a) because it adds no parser.
- D-6: (a) document the JUnit setting — a consumer can choose it; (b) require it in lint — lint reads the config only and cannot see the file; (c) say nothing — the build names one invocation. The agent chose (a) because it costs a few lines of docs.
- D-7: (a) keep the ticket's rule — one more required word; (b) drop it, because the scheduler deletes the reports — shorter commands, but it departs from the ticket. The agent chose (a) because it is the ticket's text and it is cheap.
- D-8: (a) judge by rows — no consumer change; (b) require `failOnNoMatchingTests = false` in the build — a clean exit code, but each consumer edits a build script; (c) one runner per module — clean, but a change across two modules needs two entries. The agent chose (a) because the merged code already judges by rows.
- D-9: (a) a docs line — no cost; (b) require `--no-daemon` — slower, and Gradle can still start a daemon for one build when the JVM settings differ. The agent chose (a) because (b) is no guarantee.
- D-19: (a) extend the JUnit suite — it shares the helpers; (b) a second suite — separate, but it copies the helpers. The agent chose (a) because it adds no copy.
- D-21: (a) add an AC block to the ticket — the lane plans and checks one test per AC; (b) record that the ticket has no ACs — the lane skips its test-first checks. The agent chose (a) because the ticket is itself about those checks.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The Gradle report, name and output shapes are not proven against a real Gradle run | reversible-default-and-flag |

OR-1 default:

- Build on the shapes of D-10 to D-16, which come from the Gradle and JUnit sources and docs. The agent chose this default.
- No Java and no Gradle is installed on the lane machine. The selftest uses a fake Gradle.
- The PR body states that no real Gradle run proved the format.
- To reverse it, change one awk function or one directory name. No stored data depends on them.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: config-lint accepts the documented Gradle entries, with `--rerun` and with `cleanTest`. It names each missing word: `{classes}`, `--continue`, and the rerun word. It refuses `--tests`, `--fail-fast` and `{report}` in a Gradle command.
AC-2: two tagged files with three tagged cases give one call on the record leg, with `--tests` once before each of the two qualified class names.
AC-3: tests in two modules, one of them in a build under a subdirectory, are judged from one call that exits 1 with failed rows. A report left in `build/test-results/test/` before the call does not change a result.
AC-4: rows named `m()`, `m(int)`, `m(int)[1]` and `m[0]` are judged for the case `m`. `Inner > m` is judged by the rows of the nested class.
AC-5: a case that equals a display name is judged by that row, also when the text holds `<`, `>`, `&` or `"`. A row `m does more` gives no result for the case `m`. Two rows with the same named text are red as ambiguous.
AC-6: a call that prints a javac error for a tagged file on the record commit's tree makes the tests with no row pending. They pass only when the head leg reports them passed.
AC-7: a Gradle call that leaves no report and prints no compiler error is one red that names the runner and `build/test-results/test`.
AC-8: with a Gradle runner in the config, the build prompt says how to name a display-named test and a parameterized test. With only a Maven runner, the prompt does not carry that text.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The Gradle `junit-xml` entry in the consumer config | contract (D-2) |
| S-2 | The per-test lines in the run log | decided (D-4) |
| S-3 | The red for a call with no report | decided (D-3) |
| S-4 | The build prompt's text on Gradle case names | decided (D-5) |
| S-5 | `docs/config-schema.md` and the schema descriptions | decided (D-6) |
| S-6 | The config grill's runner proposal | out-of-scope — #1392 adds it. |
| S-7 | Kotlin tests and the source set of another test task | out-of-scope — they stay on the `exit` format. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, without an AC block. spec-reviewer: not ready, 2 blockers and 6 gaps. The rows above close all 8 from the Gradle sources and the code. The probe found 1 guess-point and all 8 criteria covered, and D-1 now settles the guess-point. The operator was not present, so each choice is delegated.

Split: not triggered. No epic label and one deliverable. The register holds 11 delegated rows, but they change one format in about 8 files, so one build session can finish it.

Explore: done. Read the junit-xml code in run.sh, config-lint, the docs, the schema, the JUnit selftest and detect.sh. Read the Gradle sources from 5.6.4 to 9.9.4 and the JUnit sources from 5.7 to 6.0.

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
