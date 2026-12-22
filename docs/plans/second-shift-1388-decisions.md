# Decision record — #1388 The fails-without-the-change check judges a JUnit test only as a whole file, and cannot select tests by class

Receipt: v6

## Summary

The ticket adds a `junit-xml` runner format to `testRunners`, for Maven. The scheduler runs all tagged JUnit classes in one call and judges each named method by its rows in the Surefire XML. When a tagged test does not compile on the record commit's tree, the test is pending and must pass at the head.

Open regions: OR-1, the report shape is taken from the Surefire sources and not from a real Maven run. The default is to build on that shape.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the scheduler finds the report | A fixed place in each tagged module. The module root is the path before `src/test/java/`. Before each call, delete `target/surefire-reports/TEST-*.xml` in each module that holds a tagged file, and nothing else. After the call, copy those files into the run's state, one directory per attempt, leg and runner, with one subdirectory per module. The judge reads the copies. The reason: no Maven flag can move the reports (D-10). A POM that moves the directory gets the existing red "no readable report". Keep the report directory in one place in the code, so that #1390 can add the Gradle one. Departs from the ticket's Report bullet: it said that `{report}` is a directory the scheduler owns. This row refuses `{report}` for this format. | user-delegated | intent |
| D-2 | The `junit-xml` runner entry | One call per leg over all tagged files of the runner. Inputs: `format: "junit-xml"` (required). `when` (required). `command` (required), which carries each of these as its own unquoted word: `-Dtest={classes}`, `-Dmaven.test.failure.ignore=true`, `-DfailIfNoTests=false` and `-Dsurefire.failIfNoSpecifiedTests=false`. `timeoutSeconds` (optional, 600). Outputs: `{classes}` becomes one shell-quoted word, the fully qualified class names joined by commas, each once. Errors: config-lint names each missing flag. It refuses any word that starts with `-Dsurefire.skipAfterFailureCount`, also with the value 0. It refuses `{file}`, `{files}`, `{cases}` and `{report}` under this format. It refuses `{classes}` under each other format. | user-delegated | intent |
| D-3 | A tagged file that has no class name | One red per AC, before any call, and the file is not run. The rule covers a file that does not end in `.java` or is not under `src/test/java/`. The red names the file and the runner, and says that only `src/test/java/**/*.java` maps to a class. | user-delegated | intent |
| D-4 | Tagged tests in more than one module | One call, with `-Dmaven.test.failure.ignore=true` required by config-lint. Maven then runs the later modules after a failure. The call can exit 0 with failed rows, so the rule "reported failed tests but exited 0" does not apply to this format. A non-zero exit with rows is judged by the rows. The JSON formats keep that rule. Departs from the ticket's Lint rules: they named two required flags. This row adds this flag and `-Dtest={classes}`. | user-delegated | intent |
| D-5 | From XML rows to a verdict | Match on `classname` in every copied `TEST-*.xml` of the file's own module. `Inner > Deep > method` needs `classname` `<FQCN>$Inner$Deep`. A bare `method` needs `classname` `<FQCN>`. Cut the row's `name` at the first `(`, `[`, `{` or space, then compare. A row with a direct `failure` or `error` element is failed. A row with `skipped` is skipped. Each other row is passed, so a `flakyFailure` row is passed. Fold the matching rows: any failed gives `failed`. Else any skipped gives `status skipped`. Else `passed`. No matching row gives `did-not-run` when the class or one of its nested classes has a row, else `not-collected`. The format never gives `ambiguous`. | user-delegated | intent |
| D-6 | A compile failure on the record commit's tree | It has a pending path. All of these must hold: it is the record leg, the call did not time out, the call exited non-zero, and an output line is a compiler error for a file that the check applied: a tagged file of any runner, or a `testSupport` file. A Maven line counts when it contains `ERROR` and `<path>:[<digits>`. A javac line counts when it contains `<path>:<digits>: error:`. A `WARNING` line never counts. `<path>` is the file's absolute path, as given or with symlinks resolved, or its repo-relative path. It must start the line or follow a space, so a file with the same relative path in another module does not count. Then each tagged test of the runner with no matching row is pending, and a test with a row is judged by its row. The log gets one line that names the runner, says "does not compile on the record commit's tree" and quotes the first error line. The pending test must pass at the head. Its run block label stays `file-level`, with the reason "does not compile". Without the evidence, a call with no report is one red of the runner, as today. At the head there is no pending path. Departs from the ticket's Compile failure bullet: it counted only a tagged file, and it made every tagged test of the runner pending. | user-delegated | intent |
| D-7 | The XML parser | awk, inside `run.sh`. It adds no tool. It splits on `<`, skips CDATA sections and comments, and reads attributes in any order. Case and class text goes in through the environment, never through `-v`. | user-delegated | intent |
| D-8 | A failing `@BeforeAll` | No pending path. The class-level row has no method name, so the named test is red as "did not run". The docs state this limit. | user-delegated | intent |
| D-9 | One ticket or two | One ticket. The ticket named the compile rule as a clean cut. Without that rule, each test that calls new code is red, so the first slice alone is of little use on Java. | user-delegated | intent |
| D-10 | Is `surefire.reportsDirectory` a user property | No. The parameter has a default and no property name, in 2.22.2, 3.0.0, 3.2.5, 3.5.2 and 3.7.0. run: `curl -sf https://raw.githubusercontent.com/apache/maven-surefire/surefire-3.7.0/maven-surefire-plugin/src/main/java/org/apache/maven/plugin/surefire/SurefireMojo.java \| grep -B1 'File reportsDirectory;'` → `@Parameter(defaultValue = "${project.build.directory}/surefire-reports")` | codebase-derived | fact |
| D-11 | Which file holds the `@Nested` rows | The file of the outer class, `TEST-<Outer FQCN>.xml`, with `classname` `Outer$Inner`. The judge does not depend on it (D-5). run: `curl -sf https://raw.githubusercontent.com/apache/maven-surefire/surefire-3.7.0/surefire-its/src/test/java/org/apache/maven/surefire/its/jiras/Surefire2117XmlReportingNestedIT.java \| grep -A1 'TEST-jira2117.NestedJupiterTest'` → `<testcase name="level1_test" classname="jira2117.NestedJupiterTest$A"` | codebase-derived | fact |
| D-12 | The name of a parameterized row | JUnit 5 gives `m(int)[1]`. JUnit 4 gives `m[0]`. Surefire 2.22.2 writes `{` for `(`. A plain method has its bare name. run: `curl -sf https://raw.githubusercontent.com/apache/maven-surefire/surefire-3.7.0/surefire-providers/surefire-junit-platform/src/main/java/org/apache/maven/surefire/junitplatform/RunListenerAdapter.java \| grep -E 'param +\\|\\|'` → `param \|\| m[0]` (JUnit 4) and `param \|\| m()[1]` (JUnit 5) | codebase-derived | fact |
| D-13 | Does a class selector run `@Nested` tests | From Surefire 3.0.0-M6. An older version leaves them out, and the check reds them as not run. The docs state this minimum version. run: `curl -s https://api.github.com/repos/apache/maven-surefire/issues/2107 \| jq -r '.title,.milestone.title'` → `@Nested tests do not run when selecting enclosing class`, 3.0.0-M6 | codebase-derived | fact |
| D-14 | The awk that the lane and CI have | One prototype of the D-5 and D-7 rules gave the same rows under macOS awk, mawk and gawk, on a hand-written report with `testcase` text inside CDATA. xmllint is on this Mac, but it is not confirmed on the Ubuntu CI image. `run.sh` does not run python3 today. run: `for a in /usr/bin/awk mawk gawk; do $a -f j.awk TEST-com.x.FooTest.xml \| md5; done` → the same sum three times | codebase-derived | fact |
| D-15 | Stale compiled classes | The docs example runs `mvn -B clean test`. config-lint does not require `clean`. A class that the head left in `target/` could let a tagged test pass on the record commit's tree. The check then reports a red, so the error is visible. | user-delegated | intent |
| D-16 | Files that other open work changes | #1512, #1493 and #1389 also edit `run.sh`, and #1493 edits `run-selftest-lib.sh`. The build finds each place by its symbol and never by a line number. It re-reads `runner_for`, `fwc_leg`, `fwc_record_verdict`, `fwc_head_verdict`, `fails_without_change` and the `testRunners` prompt text on its own base. run: `gh pr diff 1570 --name-only \| grep -c 'skills/run/run'` → 3 | codebase-derived | fact |
| D-17 | Proof against a real Maven build | Parked under OR-1. Owner: the operator. It is resolved by the end-to-end run of #1393. | deferred | open |
| D-18 | Acceptance criteria | The ticket had none. AC-1 to AC-10 are drafted from its Proposal and from the rows above, and are added to its body. The reason: without them the lane has no test-first plan and no fails-without-the-change check for this ticket. | user-delegated | intent |

Options weighed:

- D-1: (a) a fixed place in each tagged module — no flag and no config key, and a POM that moves the directory is not supported; (b) `{report}` through a `-D` flag — Surefire has no such property, so the runner always reds; (c) a new config key for the report directory — supports a moved directory, but no present caller needs it. The agent chose (a) because it is the ticket's own fallback and it also fits Gradle. No new mechanism: in the question text — the JSON formats' `{report}` file, which loses every Maven run.
- D-2: (a) fully qualified class names and required flags — a same-named class in another package does not run; (b) simple class names — shorter, but they also run same-named classes. The agent chose (a) because the Surefire docs support qualified names and the row match needs them anyway.
- D-3: (a) a red before the call — the build sees at once which file has no class; (b) guess the class from a `package` line — also covers other source directories, but adds a parser that no present caller needs. The agent chose (a) because the ticket keeps Kotlin and other layouts on `exit`.
- D-4: (a) require `-Dmaven.test.failure.ignore=true` and judge by rows — every module runs in one call; (b) require `--fail-at-end` — a module that depends on the failed one is still skipped, and its tests red with no fix for the build; (c) one module per runner entry — smallest, but a change across two modules cannot pass; (d) one call per module — no exit-code change, but one more loop and a Maven start for each module. The agent chose (a) because a change across two modules is common in a Java repo.
- D-5: (a) read every report file and match on `classname` — independent of the Surefire version; (b) open only `TEST-<FQCN>.xml` — fewer reads, but it breaks when a version or a name suffix changes the file. The agent chose (a) because it needs no version knowledge.
- D-6: (a) pending when the error names a tagged file or an applied `testSupport` file — a test helper that uses new code does not block the build; (b) pending only for a tagged file, as the ticket says — a broken helper is a red that no test change can fix; (c) a compile failure stays red — strictest, but most Java changes cannot pass. The agent chose (a) because the head leg still proves each pending test, and the JSON formats already treat a file that does not load in the same way.
- D-7: (a) awk — already used by `run.sh`, and it needs a rule for CDATA; (b) xmllint — a real parser, but it is a new dependency that is not confirmed on the CI image; (c) python3 — a real parser, but a new dependency for each consumer machine. The agent chose (a) because it adds no dependency and the ticket recommends it.
- D-8: (a) red as "did not run" — no new mechanism, and the build can move the setup into the test; (b) pending, as for vitest — kinder to the build, but Surefire versions name the row differently. The agent chose (a) because the ticket does not ask for it.
- D-9: (a) one ticket — about ten files and one useful outcome; (b) split off the compile rule — two smaller runs, and the first one ships a format that reds on new code. The agent chose (a) because the two parts are of use only together.
- D-15: (a) `clean` in the docs example only — a consumer can leave it out to save time; (b) config-lint requires `clean` — safer against stale classes, but it refuses commands that work. The agent chose (a) because a stale class can only cause a red.
- D-18: (a) add an AC block to the ticket — the lane plans and checks one test per AC; (b) record that the ticket has no ACs — no ticket edit, but the lane skips its test-first checks. The agent chose (a) because the ticket is itself about those checks.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The report and compiler-error shapes are not proven against a real Maven run | reversible-default-and-flag |

OR-1 default:

- Build on the shapes of D-5, D-6, D-11 and D-12, which come from the Surefire, Maven compiler and plexus-compiler sources. The agent chose this default.
- No Java and no Maven is installed on the lane machine, and CI runs no Maven. The selftest uses a fake Maven that writes Surefire-shaped XML.
- The PR body states that no real Maven run proved the format.
- To reverse it, change one awk program or one error pattern. No stored data and no config key depends on them.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: config-lint accepts the documented `junit-xml` entry. It names each missing required flag, a `-Dsurefire.skipAfterFailureCount` word, and each foreign placeholder. It refuses `{classes}` under `exit`, `cases`, `vitest-json` and `jest-json`.
AC-2: two tagged files with three tagged cases give one call on the record leg, whose `-Dtest` value is the two qualified class names joined by a comma, each once. A tagged `.kt` file or a file outside `src/test/java/` is red, and no call names it.
AC-3: on the record commit's tree a method with a `failure` row and a method with an `error` row are ok. A method with a passed row is red. A skipped method, a method with no row, and a class with no row are red with three different reasons.
AC-4: `Inner > method` and `Inner > Deep > method` are judged by their nested class's rows. A bare `method` that exists only in a nested class is red as "did not run".
AC-5: a method with one failed and one passed invocation row is failed. A method whose invocation rows all passed is passed. Two overloads fold into one result.
AC-6: tests in two modules are both judged ok from one call that exits 0 with failed rows. A passed report left in a module before the call does not change the result.
AC-7: a `testcase` element printed inside a CDATA section adds no row and changes no result.
AC-8: a call that writes no report and prints a compiler error for a tagged file, or for an applied `testSupport` file, makes the runner's tests pending with one runner-level note. They pass only when the head leg reports them passed.
AC-9: a call that writes no report is one red that names the runner, when the compiler error names only an untagged file or there is no compiler error. A compiler warning for a tagged file does not count as an error.
AC-10: with a `junit-xml` runner in the config, the build prompt shows the plain form and the `@Nested` form of a JUnit case.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `junit-xml` entry in the consumer config | contract (D-2) |
| S-2 | The red for a file with no class name | decided (D-3) |
| S-3 | The per-test lines in the run log | decided (D-5) |
| S-4 | The runner-level compile note in the log | decided (D-6) |
| S-5 | The run block line of a pending test | decided (D-6) |
| S-6 | The red for a call with no report | decided (D-6) |
| S-7 | The build prompt's text on JUnit case names | decided (D-5) |
| S-8 | `docs/config-schema.md` and the schema descriptions | decided (D-2) |
| S-9 | The config grill's runner proposal | out-of-scope — #1392 adds it. |
| S-10 | Gradle commands and reports | out-of-scope — #1390 adds them. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, without an AC block. spec-reviewer: not ready, 4 blockers. The Interview closed all 4 from the Surefire sources and the code. The probe found 1 guess-point and 1 narrowed criterion, and D-6 now settles both. The operator was not present, so each choice is delegated.

Split: not triggered. No epic label and one deliverable. The compile rule was weighed as a second slice and kept (D-9).

Explore: done. Read the fails-without-the-change check in run.sh, config-lint, the schema, the docs, the judge selftest and the Surefire sources of five versions.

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
