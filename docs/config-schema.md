# Config schema guide (static context)

Machine contract: [`schema/second-shift.config.schema.json`](../schema/second-shift.config.schema.json) (JSON Schema 2020-12), `configVersion: 3`. Enforcement the plugins actually run: [`config-lint.sh`](../plugins/dev-pipeline/tools/config-lint.sh) — shipped **inside the dev-pipeline plugin** (so installed-cache consumers can run it), invoked by `/second-shift:onboard` and `/second-shift:doctor` (the scheduler itself does not re-lint). It checks a config against a copy of the schema beside it, `second-shift.config.schema.json`, and adds only the rules that a schema cannot state. An edit of the schema goes into both files, which CI compares. Worked examples: [`valid-github-full.json`](../plugins/dev-pipeline/tools/config-lint-fixtures/valid-github-full.json) and [`valid-jira-readonly.json`](../plugins/dev-pipeline/tools/config-lint-fixtures/valid-jira-readonly.json). Upgrading from `configVersion: 2`: [`migrations/v2-to-v3.md`](migrations/v2-to-v3.md).

Required: `configVersion`, `tracker`, `commands`. Everything else is optional.

| Group | What goes here | Who reads it |
| --- | --- | --- |
| `tracker` | `type`: `github` or `jira`; `writes` (default true for github, false otherwise — under `false` the sessions start without Atlassian write tools; `true` under jira does not allow them either, only an allow rule for `mcp__<server>__<tool>` in the operator's Claude Code settings does; on github the scheduler still swaps the claim labels and posts the claim marker and the closing comment); `branchPrefix` (the work branch is `<branchPrefix><key>`, a jira key lowercased; a run with no prefix, here or in the per-engineer file, stops with `env-branch-prefix`); `keyPattern` (a key that does not match is refused); `labels` (github only: `queue`, `claimed`, `blockers` roles). The lane has no identity setting: it writes through the `gh` and git login of whoever launches it | `/dev-pipeline:run` (`run.sh`) |
| `commands` | The check truth table, a map keyed by an id. The scheduler uses the sole key, else the key equal to the main checkout's directory name (also from a linked worktree); the ids are not checked against anything. Per id: `lint`, `typecheck`, `test`, `format` (`null` = not available); `lanes` (SETUP-only steps, run first and fail-fast, each `cwd` a path under the worktree); `extraLanes` (additive checks, gated by `when` changed-file globs; `failureClass` is optional and changes nothing); `testRunners` (optional: `[{ "when": [<file globs>], "format"?: "exit" \| "cases" \| "vitest-json" \| "jest-json" \| "junit-xml", "command": "…", "timeoutSeconds"?: <n> }]`, how the tagged tests are run on the fails-without-the-change check, below); `testSupport` (optional: `[<file globs>]`, helper files that check brings from the head, never runs); `allowUnverified` (declares a repo with no check at all) | `/dev-pipeline:run` runs every configured check after every build, plus the ticket record's `## Checks`, and every one blocks. Lane commands run with `SECOND_SHIFT_CONFIG` and the other seam vars scrubbed from their environment |
| `reviewers` | Registry deltas (`add`/`remove`); `webComponentGlobs` (the paths that route `a11y-reviewer` and the design-fidelity dimension; default the repo-wide `**/*.{tsx,jsx,vue,svelte,css,scss,less}`; `[]` declares no web-component surface); `tierMap` (retarget an abstract model tier); per-agent `modelOverrides` (`haiku` \| `sonnet` \| `opus` \| `fable`, or a tier name; Fable also ships as the `cross` tier — see [`model-tiering.md`](../plugins/review-toolkit/model-tiering.md)). The lane's review is one session and reads none of these keys: it dispatches only a design-fidelity reviewer, on a record with design frames, picked by `design.provider` | the ad hoc `/review-toolkit:review-lead`; `/second-shift:doctor` (`add`) |
| `paths` | `plansDir` (default `docs/plans`: the committed intake record `<plansDir>/<repo>-<key>-decisions.md`, and the build's task plan beside it; the plan-mode plans directory is Claude Code's own `plansDirectory` setting, not this key) | `/dev-pipeline:run`; `/review-toolkit:shakedown` reads `plansDir` to find the record |
| `design` | `provider`: `figma` \| `claude-design` — the design-fidelity axis. The provider picks the design-fidelity reviewer, in `/dev-pipeline:run`'s review and in the ad hoc `/review-toolkit:review-lead` alike: `claude-design` picks `design-faithful-reviewer`, and `figma` or no provider picks `figma-faithful-reviewer`; a handoff URL in the record does not change the pick. Key absent = no provider declared, not off: `/dev-pipeline:run` requires no design section in the record, and review-lead still routes `figma-faithful-reviewer` on a diff that matches `reviewers.webComponentGlobs`; `webComponentGlobs: []` or `reviewers.remove` turns it off. Optional `liveRender` `{ command, smokeCommand?, readyProbe?, servers?, storageState? }`: after every build the scheduler renders each `## Design frames` row of the record with `command` (`{route}`, `{state}`, `{out}`), then runs `smokeCommand` (`{route}`, `{mustShow}`, optional `{textScale}`), which must fail unless the route shows the row's must-show value; with `{textScale}` it runs at `1` and at `2` and must also fail when any text overflows or is clipped (without it, the run notes `scaled smoke: not configured`). `readyProbe` is curl-checked first. `servers[]` `{ name, start, port, readyUrl, envFile?, envTemplate? }`: on a ticket with frames the scheduler starts each server once per run, on its one fixed `port` (`{port}` in `start` and `readyUrl`; a port another process holds ends the run `env-not-ready`, and no other port is tried), each in its own process group, checks before the smoke and each review that the group holds the port, and stops it at every exit; a missing `envFile` is copied from `envTemplate` before the claim, else the run ends `env-not-ready`. `storageState`: the path of the Playwright storage-state file the harness keeps, absolute or relative to the main checkout (as `envFile`); when the review's headless browser is armed and the file exists, each review spawn passes it to that browser with `--storage-state`; a missing file logs one line per review spawn and the run goes on; doctor warns when it is missing. A provider repo's record carries frames rows or `Design: none — <reason>`. See [`live-render.md`](live-render.md) | `/dev-pipeline:run` (the route smoke); the build and review sessions (the review picks its design-fidelity reviewer by `provider`); the design-toolkit skills |
| *(launch only)* `--max-rounds` and the `RUN_*` limits | Per launch, never in the config: `--max-rounds` (3), `RUN_CHECKS_RED_MAX` (3), `RUN_BUILD_TIMEOUT` (7200 s), `RUN_REVIEW_TIMEOUT` (3600 s, the bound on each session of a review round: pass 1, the plain review and the review session), `RUN_LANE_TIMEOUT` (1800 s, the bound on each setup lane, check and smoke command, the cap on all calls of one fails-without-the-change check together, and the cap on the whole wait for CI after an approve on a failing check), `RUN_COST_CEILING` (100 USD) | `/dev-pipeline:run` |
| *(env only)* `RUN_WATCH_CMD`, `RUN_WATCH_EDITOR` | Per machine, never in the committed config: a way to watch a `--detach` run. `RUN_WATCH_CMD` (unset = off) is a path to an executable the detached run calls once, when its worktree is first ready, as `<cmd> <issue> <repo> <detach-log> <worktree>`, under a 10 s bound; whatever it does is one `watch:` line in the run log and changes no outcome. The bundled `skills/run/herdr-adapter.sh` opens a herdr workspace `<repo>#<issue>` with a tab per launch: the log live with a sidebar state, and the current BUILD/REVIEW session's transcript below it. `RUN_WATCH_EDITOR` (`code` \| `cursor`) makes the adapter open the worktree in that editor too | `/dev-pipeline:run --detach` |

Principles:

- **If two forks differed on a value, it's config.** If they differed on *behavior*, it's a config-selected adapter (`tracker`, or the `design` provider axis).
- **No domain knowledge in config.** Prose-shaped knowledge goes to extension files ([`extension-points.md`](extension-points.md)); config stays enumerable and lintable.
- **A published key has a reader.** [`check-dispatchers-and-readers.sh`](../scripts/check-dispatchers-and-readers.sh) fails when nothing under `plugins/` reads a key; a key nothing reads leaves the schema at the next major, with no `configVersion` bump, and config-lint rejects it as an unknown key, with the path of the key and the migration pointer.
- `configVersion` bumps only on breaking schema changes to keys that are read; plugins support one version per release. The migration contract and per-version upgrade docs live in [`migrations/`](migrations/README.md); config-lint fails older/newer configs with the pointer, never a bare "invalid".
- **The scheduler's environment knobs are spelled `RUN_*`:** `RUN_CLAUDE`, `RUN_GH` (alias `GH`), `RUN_WORKTREE_ROOT`, `RUN_BUILD_TIMEOUT`, `RUN_REVIEW_TIMEOUT`, `RUN_COST_CEILING`, `RUN_CHECKS_RED_MAX`, `RUN_LANE_TIMEOUT`, `RUN_WATCH_CMD`, `RUN_WATCH_EDITOR`. `run.sh -h` is the table of record.
- **The base branch is `baseBranch`, else the remote default branch** (the clone's `origin/HEAD`, else the default branch that the remote names, falling back to `origin/main`, then `origin/master`, when it names none). Set `baseBranch` (a bare name on origin, e.g. `"develop"`) when the repo integrates on a branch other than the host default: the lane forks from it, opens its PR against it and reviews against it, and a configured branch that does not resolve on origin refuses the run before the claim (`env-base-unreadable`) — never a silent fall back. With a branch other than the default, a merge does not close the GitHub ticket, because GitHub reads `Closes #<n>` only on a merge into the default branch: someone closes it by hand. The run-state labels go at the close only when the unclaim workflow is on the default branch; else remove them by hand.

## Result lines of a test command

A configured check, usually `test`, can print one line for each test file that it ran:
`file<TAB><passed|failed><TAB><path from the repo root>`. The scheduler then does not run that file
again from the record's `## Checks` in the same round. It copies the result into the check log, and a
`failed` line keeps the round red. When two lines name one path, the last one counts.

This holds only for a `## Checks` command that is `bash <path>`, or the command of a `testRunners`
entry of the `exit` format whose glob matches the path, with the path in place of `{file}`. Any other
command runs, for example one with its own settings. A check that prints no such line changes nothing.

## The commands for one test file

The build prompt lists the globs and the command of each `testRunners` entry of the `exit` or `cases`
format, and the build session is granted these commands. The build runs the test files that it changed
with them, and does not run `test` for such a file. The scheduler runs `test` in every round. A
`{file}` that is itself the program, also after `env` or `NAME=value` words, is listed, and granted,
as `./{file}`. With no such entry, the prompt and the grants do not change.

## Test runners: the fails-without-the-change check

A record whose `## Test intent` names acceptance criteria has the build tag each one on a test task
of its plan, naming the task's tests in its `(files)` parenthetical. After the checks and the
plan's coverage pass, `/dev-pipeline:run` proves each tagged test depends on the change: it puts the
worktree on the record commit's tree (the base code, none of the build's), applies the head's
tagged test files on top, with the `testSupport` files, and runs them through the first
`testRunners` entry whose `when` glob matches each file. Every named test must fail there; passing
at the head is the configured checks' job. Then it puts the worktree back on the branch.

```json
"commands": {
  "app": {
    "test": "yarn vitest run",
    "testRunners": [
      { "when": ["*.test.ts"], "format": "vitest-json", "timeoutSeconds": 300,
        "command": "yarn vitest run --reporter=json --outputFile={report} --bail=0 {files}" },
      { "when": ["*.spec.ts"], "format": "jest-json",
        "command": "yarn jest --ci --json --outputFile={report} --runTestsByPath --bail=0 {files}" },
      { "when": ["run*-selftest.sh"], "format": "cases", "command": "SELFTEST_CASES={cases} bash {file}" },
      { "when": ["*-selftest.sh"], "command": "bash {file}" }
    ],
    "testSupport": ["plugins/dev-pipeline/skills/run/run-selftest-lib.sh"]
  }
}
```

**The unit is the named test, unless the runner's `format` is `exit`.** A tagged task names a test
as `file::case`; the case is backtick-quoted whenever it holds a space, `>`, `(`, `)`, `,` or `[`:
``(src/a.test.ts::`Importer > dup > rejects (409)`, src/b.test.ts::adds)``. A case without
backticks runs to the next comma, so a space in it makes the task unparseable. A bare file is the
`exit` format's unit.

| `format` | Calls | Placeholders | What judges a test |
| --- | --- | --- | --- |
| `exit` (default) | one per file | `{file}` | the exit code: any non-zero exit but 126 and 127 counts as failing, and the file is the unit |
| `cases` | one per file | `{file}`, optional `{cases}` | the line `case<TAB><passed\|failed><TAB><id>` the test prints for its case at exit |
| `vitest-json` | one per runner, over all its files | `{files}`, `{report}` | the test's row in the JSON report |
| `jest-json` | one per runner, over all its files | `{files}`, `{report}` | the test's row in the JSON report |
| `junit-xml` | one per runner, over all its classes | `{classes}` | the test's rows in the XML reports of [Maven](#junit-through-maven-junit-xml) or [Gradle](#junit-through-gradle-junit-xml) |

- `{file}` becomes the file's repo-relative path, shell-quoted; `{files}` each file's realpath under
  the worktree, each shell-quoted; `{report}` a path the scheduler owns, deleted before the call and
  copied to the run's state (`fails-without-<attempt>-<leg>-<n>.json`) right after; `{cases}` the
  named cases of the file as one shell-quoted, space-separated word. Each placeholder belongs to
  its formats only. The command runs from the worktree root with the lane scrubs. The globs match
  as `extraLanes`' `when` does: `*` crosses `/`.
- config-lint keeps a report whole: `vitest-json` requires `--reporter=json`,
  `--outputFile={report}` and `--bail=0`; `jest-json` requires `--json`, `--outputFile={report}`,
  `--runTestsByPath` (jest reads positional paths as regexes) and `--bail=0` (a config `bail` cuts
  suites and writes no report). Each flag is written `--flag=value`; a space form, a second
  `--reporter`, or an `--outputFile.<x>` (which a config `outputFile` redirects) is refused.
- For vitest and jest, the case split on ` > ` must equal the row's `ancestorTitles` plus its
  `title`, exactly. An `it.each` title is matched as the runner renders it at the head. For
  `cases`, the case equals the id the test prints; in `run-selftest-lib.sh` the id is a fixture
  block's name, the block's `ok`/`bad` rows fold (any `bad` fails it), and a block with no row
  prints no line. With `{cases}` (this repo passes it as `SELFTEST_CASES={cases}`), an unselected
  block's `run_case` launches nothing and its rows are muted.
- The judge, in order. Per call: a timeout, a missing or unreadable report, failed rows with exit
  0, or exit 126 or 127 under `exit` is **one** red naming the runner. Per named test: a form its runner cannot judge (a bare file
  under a reporting runner, `file::case` under `exit`) is red; two matching rows are red
  ("ambiguous"); one row must be `failed` — `passed` is red, and `skipped`, `pending` or `todo` is
  red; no row is red ("not collected" when the file is not in the report, "did not run"
  otherwise). Two cases are **pending** instead: a file that reported no rows and failed with a
  message (it does not load), and, on vitest, a skipped row in a file that failed with an empty
  message and no failed row (a `beforeAll` failure; jest reports those rows `failed`). A `cases`
  file that prints no case line at all is red, naming `testSupport`.
- **The head leg.** After the restore, at the head — one call per json or `junit-xml` runner, one
  per file for `cases` — every pending test, and each selected test of a `{cases}` runner that failed on the
  record commit's tree, must report `passed`; anything else is red. A selected test that passed
  there is already red and is not run again. A pending test that passes is labeled `file-level` in the run
  block.
- `testSupport` (`commands.<id>.testSupport`): globs, matched as `when` is. A file changed since the
  record commit that matches one and exists at the head goes onto the record commit's tree from the
  head, beside the tagged files, and is never run. A matching file the head deleted is left as the
  record commit has it. These paths and the tagged ones are read literally, so a path such as
  `app/[id]/page.test.ts` brings that one file.
- **CI mode.** Every call on both legs runs with `CI=1`, also when the shell that launched the run
  exports another value. The configured checks and the smoke do not get it. Outside CI mode, vitest
  and jest write a missing snapshot. When the change adds that `.snap` file, the written copy stops
  the worktree from going back to the branch. The runner's own command wins: start it with
  `env -u CI` to remove the value, or with `CI=false` to replace it.
  - A repo with snapshots lists them in `testSupport`, for example `"*.snap"`. The test is then
    compared with the head's snapshot. Without the entry, a new snapshot test fails on the record
    commit's tree only because its snapshot is absent, and that does not prove the change.
  - A setup that refuses to start when `CI` is set exits non-zero, and a runner of format `exit`
    counts that as failing. Remove or replace the value in that runner's command.
- Each call is bounded by `timeoutSeconds` (default 600): one file for `exit` and `cases`, the
  batch for a json format or `junit-xml`. The command leads its own process group, so the bound reaches every
  process a test starts: past it the group gets TERM, then KILL 10 s later, and its tests are red
  ("did not finish"), never counted as failing — a runner that hangs on every tree would otherwise
  pass every proof. A clean exit kills whatever the group left running, so nothing it backgrounded
  writes on the tree afterwards. Set the bound well above the call's normal runtime; the build is
  told to tag files that finish inside it.
- All calls of one check, over both legs, share one cap: `RUN_LANE_TIMEOUT` (default 1800 s),
  counted from the start of the first call. Past it no further call starts, and each named test that did
  not run is red, naming the cap. A call in flight keeps its own `timeoutSeconds`, and the results
  already read stay.
- Under `exit`, any non-zero exit but 126 and 127 counts as failing — an assertion, a missing
  import and a setup error alike — and one failing case in the file carries every AC tagged on it.
  126 and 127 say a command could not be executed or found, so they are red, naming the runner and
  the code. The exit code cannot say which command: a test that itself runs something the change
  adds must fail there with another code. A file the runner
  never collects (excluded, outside its `rootDir`, a symlinked path) also exits non-zero, and so
  counts as failing: a reporting format closes that hole.
- A named test that passes there is red, naming its AC and the test: the next build strengthens
  the test on the checks-red counter. A tagged file no entry matches is red too, unless the record
  marks its AC `unchecked — <tier and reason>` (noted, not run). An AC marked `holds — <behavior>`
  (existing behavior) keeps its files off the check: the checks at the head prove it.
- A report is no weaker than the exit code it replaces: a test can print a false line or rewrite
  the report, as it can `exit 1` today. Deliberate forgery is the review's to catch.
- No `testRunners`: the check is not-applicable, a line in the run log and the run block. The key
  is optional and needs no `configVersion` bump. The config grill proposes the entries it can tell,
  one finding for each runner. `/second-shift:doctor` reports each as a WARN, and
  `/second-shift:onboard` drafts each one that carries a `value`.
  - `T6.testRunners.<id>`: the root `package.json` depends on vitest or jest (one, not both). The
    entry has the `vitest-json` or `jest-json` format and the runner's default test-file pattern as
    `when`. Its command extends `commands.<id>.test` when its script is one plain run of the runner,
    else it calls the runner through the package manager. A command that joins several commands is
    never extended.
  - `T6.testRunners.<id>.js.<dir>`: the same for a `package.json` in an immediate subdirectory, when
    the root one is absent or depends on neither runner, and has no scripts of its own that onboard
    drafts. Each glob starts with `<dir>/`. The command extends that directory's `test` script, or
    starts the runner in that directory.
  - `T6.testRunners.<id>.jvm`, or `.jvm.<dir>` in a subdirectory: a Maven or Gradle build with a
    `.java` file under `src/test/java/`. The entry has the `junit-xml` format, with `clean` for Maven
    and `cleanTest` for Gradle. The runner cannot run a class that Gradle excludes from its
    `test` task, so a criterion tagged on one is red. The grill names the build files that mention an
    exclusion.
  - A tagged file that no entry matches is red. So when some test files have no runner among the
    proposed entries (Kotlin or Groovy tests, a test source set such as `src/integrationTest/`, a
    frontend whose runner cannot be told, the `__tests__/` files of a jest package beside a root
    vitest, or a frontend whose tests sit outside the runner's default pattern, such as
    `test/foo_test.ts`), no finding carries a `value`. Each still shows its entry and the number of
    those files. Test resources and fixtures are not counted. A second suite beside a root vitest or
    jest, such as `test/app.e2e-spec.ts`, holds nothing back: add its entry by hand.
- The runners are read once, at launch, so a build cannot change them mid-run. The record commit's
  own package and runner config is what runs on that tree.
- `/dev-pipeline:build` (the handoff path) does not run it: its review notes the check as not run.

### JUnit through Maven: `junit-xml`

```json
{ "when": ["*/src/test/java/*.java", "src/test/java/*.java"], "format": "junit-xml", "timeoutSeconds": 900,
  "command": "mvn -B clean test -Dtest={classes} -Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false" }
```

- **Selection.** `{classes}` becomes the fully qualified class names of the tagged files, joined by
  commas, each once, as one shell-quoted word. The class comes from the path after
  `src/test/java/`. A tagged file that is not a `.java` file under `src/test/java/` is red and is
  not run: a Kotlin file name need not match its class, so keep Kotlin on `exit`.
- **Flags.** config-lint requires each of the four `-D` words above, unquoted. One call covers every
  module: `-Dmaven.test.failure.ignore=true` lets the modules after a failing one run, so failed
  rows with exit 0 are judged by the rows. `-Dsurefire.skipAfterFailureCount` is refused with any
  value, because it cuts the report. `clean` is not required. Without it, a class that the head
  left in `target/` can make a tagged test pass on the record commit's tree, which is a red.
- **Reports.** No Maven flag moves the Surefire reports, so `{report}` is refused. In the module of
  each tagged file (the path before `src/test/java/`), the scheduler deletes
  `target/surefire-reports/TEST-*.xml` before the call and copies those files to the run's state
  (`fails-without-<attempt>-<leg>-<n>/<module>/`) after it. A POM that moves the directory is not
  supported: the runner is red with "left no readable report".
- **Naming a case.** `OrderTest.java::rejectsDuplicate`, or
  ``OrderTest.java::`WhenPaid > refunds` `` for a method of a `@Nested` class, at any depth. A bare
  method is looked up in the top-level class only. The case is the method name alone. All
  invocations of a parameterized test, and all overloads, fold into one result: any failure or
  error fails it, else any skip makes it skipped. A test that passed on a Surefire rerun is passed.
- **Test code that does not compile.** One tagged test that calls new code stops the whole module
  from compiling on the record commit's tree. The runner's tests that have no row are then pending,
  and must pass at the head. This needs a non-zero exit inside the time bound, and a compiler error
  that names a file the check applied: a tagged file or a `testSupport` file. The run log quotes
  that error. A warning does not count. Without such an error, a call that leaves no report is one
  red that names the runner.
- **Limits.** Selecting a class runs its `@Nested` tests from Surefire 3.0.0-M6; an older version
  leaves them out, and they are red as not run. A test behind a failing `@BeforeAll` is red as
  "did not run", because Surefire reports that failure with no method name. Failsafe and
  Surefire reporters that write display names are not supported.

### JUnit through Gradle: `junit-xml`

```json
{ "when": ["*/src/test/java/*.java", "src/test/java/*.java"], "format": "junit-xml", "timeoutSeconds": 900,
  "command": "./gradlew test --rerun {classes} --continue" }
```

Before Gradle 7.6, which has no `--rerun`: `./gradlew cleanTest test {classes} --continue`. For a
build in a subdirectory: `backend/gradlew -p backend test --rerun {classes} --continue`.

What the Maven section says about the class of a file, the module of a file and test code that does
not compile holds here too. The differences:

- **Which tool.** The command says it. `-Dtest={classes}` means Maven, and `{classes}` as its own word
  means Gradle, also behind a wrapper script.
- **Selection.** `{classes}` becomes `--tests <class>` once per class, each name shell-quoted. A
  command that has its own `--tests` is refused. `--tests` and `--rerun` are options of the `test`
  task: write them after it, with no other task between.
- **Words.** config-lint requires `{classes}`, `--continue`, and one of `--rerun`, `cleanTest` or a
  task path that ends in `:cleanTest`, each unquoted. Without `--continue`, a failing module stops
  the modules after it. Without a rerun, an up-to-date `test` task writes no report. `--fail-fast` is
  refused, because it cuts the report.
- **Exit code.** Gradle fails a module that has no matching class, so a call over several modules
  usually exits non-zero. The rows are judged all the same.
- **Reports.** The scheduler reads `build/test-results/test/TEST-*.xml` in the module of each tagged
  file, and deletes the old ones before the call. `{report}` is refused. A build that moves its build
  directory, or that runs the tests in a task with another name, is not supported: the runner is red
  with "left no readable report".
- **Naming a case.** From 6.6, Gradle writes the display name of a test into the report.
  - A test with no display name is named by its method: `OrderTest.java::rejectsDuplicate`. Its rows
    are the name plus a parameter list, an index in brackets, or both, and nothing else. They fold
    as for Maven.
  - A test with a `@DisplayName` is named by that exact text:
    ``OrderTest.java::`refunds a paid order` ``.
  - An invocation of a parameterized test is named by its own text: ``OrderTest.java::`[1] amount=5` ``.
  - The names of `@Nested` classes come first, as for Maven.
  - Two rows with the named text, or one beside a row of a method with that name, are red as ambiguous.
- **One case for all invocations.** Optional, from JUnit 5.8. Put this line in
  `src/test/resources/junit-platform.properties`, in the repo before the run:
  `junit.jupiter.params.displayname.default={displayName}[{index}]`. The rows are then
  `refunds(int)[1]`, and the method name covers them all. A `name` on the annotation overrides it.
- **Limits.** A name that holds ` > ` cannot be named. A Gradle daemon runs outside the process group
  of the call, so the kill at the time bound reaches the client only; the tests of that call are red
  in each case. Kotlin tests stay on `exit`.

## Per-engineer override

The config is committed, so its values are the team's. One value may be personal: the branch
namespace. It goes in `.claude/second-shift.config.local.json`, beside the config, and the file
stays out of git:

```json
{ "tracker": { "branchPrefix": "jdoe/" } }
```

- `/dev-pipeline:run` and `/dev-pipeline:build` use its `tracker.branchPrefix` in place of the
  committed one, and the run log names the override and the prefix it replaced. With
  `SECOND_SHIFT_CONFIG` set, the prefix is read from the `.local.json` beside that file.
- It may set that key and nothing else. A personal file must not change what the team's runs
  check or how they claim, so any other key is refused (`env-config-local`), as are an empty
  prefix, a file that is not a JSON object, and a file that is committed.
- `config-lint.sh` lints it beside the config, so doctor and onboard report the same problems
  before a run hits them.
- A cross-repo setup that finds one repo's branch by name from another (a UI CI looking for the
  backend branch) needs the same override in both repos.
