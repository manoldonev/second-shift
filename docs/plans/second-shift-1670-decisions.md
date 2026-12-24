# Decision record — #1670 Onboarding finds Maven and Gradle builds at any depth, and counts only the tests their runner can run

Receipt: v7

## Summary

Onboarding finds a Maven or Gradle build at any folder depth and drafts its commands, or names the build as a gap. The grill checks each build on its own. When a Gradle file mentions an exclusion of test classes, or a command is too complex to read, it gives a plain note that names what to check. The drafted `build` command builds the frontend once in the plain case, and a plain install step gets no report line.

Open regions: none.

Provenance legend: `user-answered` = the operator decided it. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which build files count | A `pom.xml`, `build.gradle(.kts)` or `settings.gradle(.kts)` at any depth that git tracks, or that is untracked and not ignored. A folder below a found build is a module and does not count. An Android Gradle build does not count, as today. Below one, a folder counts only with a `pom.xml`, or with its own Gradle settings file or `gradlew`; else it is an Android module. This holds one folder below a root Android build too; else, one folder below the root, today's result stays. More than one folder down, a path with a folder named in `TEST_ONLY_NAMES` does not count. Changed in build: AC-1 says that the modules of an Android build do not count, and the row kept them one folder down. | user-delegated | intent |
| D-2 | Which wrapper a build uses | The wrapper beside the build, else the wrapper of the same tool at the repo root, else the system `mvn` or `gradle`. The root wrapper gets the same `-f` or `-p` argument, for example `./mvnw -f apps/api/pom.xml`. The rule for a wrapper older than maven-wrapper 3.1.1 stays: beside a build in a subfolder it is not used, and the system `mvn` is drafted. | user-delegated | intent |
| D-3 | A build with no wrapper | At the root or one folder down, the system tool is drafted, as today. Deeper, with no wrapper beside it and none at the root, nothing is drafted, and the build goes into the list of D-4. | user-delegated | intent |
| D-4 | The output of `detect.sh` | Each drafted build is a `jvm` entry of `stacks`, as today, with the full folder path in `dir`. A new top-level list holds the others. Inputs: the repo root (optional). Outputs: exit 0 and one JSON document with the present fields and `undraftedBuilds`, a list of `{dir, buildTool, buildFile, reason}`, empty when there is none. Errors: exit 3 on a bad folder or outside git, as today. | user-delegated | intent |
| D-5 | Where T7 gets the builds | From `detect.sh`: the `jvm` entries of `stacks` and `undraftedBuilds`. T7 lists only builds that git tracks, as today. `config-grill.sh` runs `detect.sh` once and shares the output between T6 and T7. T7's own search and its copy of the Android pattern go, with the `android-gradle-signal` markers in both scripts and its mention in `docs/testing.md`. When `detect.sh` cannot be read, T7 is a not-evaluated entry with the reason that T6 gives. | user-delegated | intent |
| D-6 | When T7 calls a build covered | A root build is covered when a `lint`, `typecheck`, `test` or `format` command calls Maven or Gradle. For another build, each command is cut into parts at `&&`, `\|\|`, `;`, `\|` and newlines, with no further shell reading. The build is covered when one part both calls Maven or Gradle and holds the build's folder as a whole path. `api` does not match inside `apps/api`. When a command that calls Maven or Gradle is too complex for that (it holds `cd`, `pushd`, `popd`, `$`, a backtick or a parenthesis), a build that no part covers gets a not-evaluated entry, not a finding. That entry names the build and the command to check. The grill does not follow a `cd`. `extraLanes` do not count, as today. Changed after the second review: the operator chose plain notes over exact parsing. | user-answered | intent |
| D-7 | What T7 reports | One finding with the present id `T7.jvm-build.<key>`, which names each build that is not covered. For a build in `undraftedBuilds` it says that no wrapper was found, so no command and no test runner was drafted. The test files of such a build do not count in `T6_BARE`. When a check runs `make` or a script, the entry is a not-evaluated one, as today, and names the same builds. | user-delegated | intent |
| D-8 | What the grill reads in the Gradle files | Only whether a file mentions a class exclusion. The files are the build's tracked `build.gradle(.kts)` files, modules included. A file mentions one when a line that is not a comment holds `excludeTestsMatching`, or holds `exclude`, `excludes` or `setExcludes` with a quoted string after it on that line. `exclude group:` and `exclude(group = ...)` for a dependency do not count. The grill does not read blocks, tasks, conditions or projects, and it matches no pattern against the class files. Changed after the second review: the operator chose plain notes over exact parsing. | user-answered | intent |
| D-9 | What the grill does with such a file | The T6 evidence for that Gradle build names each such file (the first five, and the number of the rest). It says that the runner cannot run a test class that the file excludes from the `test` task, that a criterion tagged on such a class is red, and that the matched count can hold such classes. The count, the `value`, the `when` globs and `T6_BARE` stay as they are with no exclusion, and the entry is always proposed. No class is named. Changed after the second review: the operator chose plain notes over exact parsing. | user-answered | intent |
| D-10 | Maven integration tests | They stay counted. The drafted runner passes `-Dtest`, and that overrides the `includes` and `excludes` of the pom. Source: https://maven.apache.org/surefire/maven-surefire-plugin/test-mojo.html, parameter `test`: "overriding the parameter `includes` and `excludes`". This was read, not run. The parent ticket first said that the `test` task leaves out `*IT` classes in general. | user-delegated | intent |
| D-11 | Exclusions that the note does not cover | JUnit tags (`excludeTags`), `include` lists, convention plugins, variables, and a pattern on another line than its `exclude`. They get no note. `docs/onboarding.md` says so in one sentence. Changed after the second review: it follows from the operator's choice of plain notes, and the agent settled this detail. | user-delegated | intent |
| D-12 | When the npm build is left out of `build` | Only in the plain case: the root pom's `frontend-maven-plugin` has an execution whose arguments are exactly `build`, `run build` or `run-script build`, in a phase that `-DskipTests package` reaches (absent or not later than `package`, but not `test` or `integration-test`), and it runs in the folder of the one `package.json` that gives a `build` script. The folder is the `workingDirectory` of the execution, the plugin or `pluginManagement`, else the root. A pom that sets a skip for the plugin is not the plain case: a `<skip>` element of the plugin, or a `skip.npm`, `skip.yarn`, `skip.pnpm` or `skip.bun` property, in any place and with any value. The provenance names what was left out and why. In every other case where the root pom names `frontend-maven-plugin`, both parts stay, and the provenance says that `pom.xml` can build the frontend too, so a person must check it and remove the npm part when it does. No more forms are read. Gradle keeps both parts. Changed after the second review: it follows from the operator's choice of plain notes, and the agent settled this detail. Changed in build: a skip setting can turn the plugin off, so leaving the npm part out there could mean that the frontend is never built. | user-delegated | intent |
| D-13 | Which steps count as an install | Only the plain form: one of `npm ci`, `npm clean-install`, `npm install`, `npm i`, `yarn install`, `yarn`, `pnpm install`, `pnpm i`, `bun install`, `bun i`, followed by nothing or only by words that start with `-`. The folder options `--prefix`, `--cwd` and `-C` with their folder are allowed, before or after the verb, and so are a `corepack` prefix and the `cwd` of a lane. `yarn --version` and `yarn --help` are no install. Such a step gets no finding and no not-evaluated entry. In a joined command that is read today, only that part is skipped. Any other form keeps the not-evaluated note of today, for example an install after a `cd`, or one with a separate word such as `--workspace web`. Changed after the second review: it follows from the operator's choice of plain notes, and the agent settled this detail. | user-delegated | intent |
| D-14 | The gaps are real today | All four were reproduced on scratch repos. The first repo had a root `package.json` and `apps/api/build.gradle`, and the grill gave no T7 entry. run: `detect.sh \| jq -c .stacks` → `[]` | codebase-derived | fact |
| D-15 | Whether a second build is missed today | Yes. T7 stops at the first check that calls Maven or Gradle. run: `grep -n 'T7_CHECKS' plugins/second-shift/skills/onboard/tools/config-grill.sh` → one `any(test(...))` over all four checks | codebase-derived | fact |
| D-16 | The docs | `onboard/SKILL.md` Step 1 says "at any depth" and names `undraftedBuilds`. There and in `docs/onboarding.md`, the sentence "found no backend build" holds only when that list is empty too. The Java section of `docs/onboarding.md` states D-1 to D-3, D-6, D-8, D-9 and D-12 in short. The `testRunners` text of `docs/config-schema.md` says that the runner cannot run a class that Gradle excludes from its `test` task, and that the grill names the build files that mention an exclusion. | user-delegated | intent |
| D-17 | PR title | `feat(second-shift): onboarding finds Maven and Gradle builds at any depth`. The `Changelog:` trailer names the per-build finding and the note about Gradle files that mention an exclusion. | user-delegated | intent |
| D-18 | A build one folder down that git ignores, or in a hidden folder | An ignored one does not count, although it counted before: a run's fresh worktree does not hold it. A build directly in a hidden folder such as `.teamcity/` does not count, as today. Added in build: D-1 says both that git must not ignore the file and that today's result stays one folder down. | user-delegated | intent |
| D-19 | Which plugin executions count for D-12 | Only an execution with the goal `npm`, `yarn`, `pnpm` or `bun`, outside `<profiles>` and `<pluginManagement>`. In every other case both parts stay. Added in build: a profile can be off and `pluginManagement` runs nothing, so leaving the npm part out there could mean that the frontend is never built. | user-delegated | intent |
| D-20 | A word after a flag of an install | The step gets the note of today. The grill does not know which flags take a value. Changed after the second review: it follows from the operator's choice of plain notes, and the agent settled this detail. | user-delegated | intent |
| D-21 | An `exclude` in a Gradle block that is not about the `test` task | It gets the note of D-9 too, because the grill does not read blocks. A note for an exclusion that is not about tests, such as one for a jar, is accepted. Changed after the second review: it follows from the operator's choice of plain notes, and the agent settled this detail. | user-delegated | intent |
| D-22 | What names a build's folder for D-6 | The folder, or a path below it, as the value of `-f`, `--file`, `-p`, `--project-dir`, `-b` or `--build-file`, or the path of the `mvnw` or `gradlew` in it. A goal, a task, another option's value or an output file does not name it, so `mvn -f server/pom.xml test` does not cover a build in `test/`. Added in build: a goal such as `test` can have the name of a build's folder, and D-6 does not say how to tell them apart. | user-delegated | intent |

Options weighed:

- D-1: (a) the outermost build on each path — a module never gets commands of its own; (b) every build file — a repo with 30 modules drafts 30 commands; (c) No new mechanism: raise the limit to two folders — loses a build three folders down. The agent (user-delegated) chose (a) because a build runs its modules itself. For a module one folder below a root Android build: (a) leave it out, as deeper ones; (b) keep drafting it, as today. The build chose (a) because AC-1 names those modules.
- D-2: (a) beside, then the root, then the system tool — a pinned version runs when the repo has one; (b) beside only — a repo with one root wrapper needs Maven installed on each machine. The agent (user-delegated) chose (a) because the ticket names both places.
- D-3: (a) name a deep build with no wrapper — the human decides about it; (b) draft the system tool at any depth — a sample project can make every run red; (c) never draft without a wrapper — takes away commands that onboard drafts today. The agent (user-delegated) chose (a) because nothing drafted today changes.
- D-4: (a) a new list in the output — the grill and the skill read one source; (b) No new mechanism: put the build into `stacks` with an empty `run` — T6 would then propose a runner that cannot start. The agent (user-delegated) chose (a) because each reader of `stacks` uses `run`.
- D-5: (a) read `detect.sh` — one place decides what a build is; (b) No new mechanism: copy the new rules into the grill — two copies of four rules that can drift. The agent (user-delegated) chose (a) because T6 reads `detect.sh` already.
- D-6: (a) match the folder in the same plain part, and give a note for a complex command — little code, and never silent; (b) follow `cd`, quotes and subshells — a small shell parser that two reviews found wrong; (c) No new mechanism: any call covers all builds — loses the second build, which the ticket forbids. The operator (user-answered) chose the plain note of (a) because more patches of the parser find more cases. Operator: "1 yes"
- D-7: (a) one finding with all builds, and no effect on T6 — the id stays stable, and the other runners are still drafted; (b) one finding for each build — many lines on a large repo; (c) count an undrafted build's tests in `T6_BARE` — one sample build turns the check off for the whole repo. The agent (user-delegated) chose (a) because one edit of the config clears it.
- D-8: (a) find a mention of an exclusion — one text search; (b) read the test blocks and match the patterns — a small Gradle parser that two reviews found wrong; (c) ask Gradle — needs Java at onboarding. The operator (user-answered) chose (a) because a person can open the named file. Operator: "1 yes"
- D-9: (a) keep the entry and the count, and name the files — true whatever the file means; (b) name the classes and leave them out — needs the parser of D-8; (c) withhold the entry — turns the check off on each Java repo with excluded integration tests. The operator (user-answered) chose (a), a plain note instead of the exact classes, because the note is enough to act on. Operator: "1 yes"
- D-10: (a) keep them counted — it is what the runner does; (b) leave them out — states something false. The agent (user-delegated) chose (a) because the Surefire docs settle it.
- D-11: (a) class patterns only, and the docs say so — small; (b) read tags too — needs the source of each test, and a tag can sit on one method. The agent (user-delegated) chose (a) because no measured repo used tags.
- D-12: (a) leave the npm part out in the plain case, and say in the provenance what to check in the others — bounded; (b) read more forms of the pom — needs Maven's own rules for arguments and properties; (c) never leave it out — builds the frontend twice in the measured repo. The agent (user-delegated) chose (a) because a doubt then costs only a second build. Gradle is left out because it needs a second list of task names. For a pom that sets a skip: (a) any skip setting keeps both parts — at worst the frontend is built twice; (b) read the value of the skip — a profile or the command line can change it. The build chose (a) because it needs no rule for values.
- D-13: (a) skip the plain form only, and keep the note for the rest — a short list; (b) know which flags take a value — a table for four package managers; (c) No new mechanism: a note on each install — noise on each repo that follows the advice. The agent (user-delegated) chose (a) because a note on a rare form is harmless.
- D-16: (a) edit the present sections — short; (b) a new page — more text for one rule. The agent (user-delegated) chose (a) because these sections state the old limit.
- D-17: (a) `feat` — onboard finds what it could not find; (b) `fix` — hides a new output field in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.
- D-18: (a) leave an ignored build out, and keep hidden folders out — each drafted command can run in a fresh worktree; (b) keep an ignored build one folder down — its checks fail on every run; (c) read hidden folders too — a CI definition such as `.teamcity/pom.xml` gets checks.
- D-19: (a) only what surely runs — at worst the frontend is built twice; (b) every execution in the pom — the frontend may never be built.
- D-20: (a) keep the note — no table of flags; (b) accept a value where no package can follow — more forms to get wrong. The agent (user-delegated) chose (a) because of D-13.
- D-21: (a) give the note — no block is read; (b) leave it out — needs the parser of D-8. The agent (user-delegated) chose (a) because of D-8.
- D-22: (a) only a folder option or a wrapper path — a call that names its folder in another way gets a finding; (b) any word equal to the folder, except known goals and tasks — a list that a custom task or a property value escapes. The build chose (a) because each drafted command has that form.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-8 AC-11

AC-1: with a root `package.json` and a build with its wrapper in `apps/api/`, `detect.sh` drafts the backend `test` and `typecheck` commands ahead of the npm ones. With no wrapper there and none at the root, it drafts none, and the grill's T7 finding names `apps/api`. With a second build that no check calls, T7 names only that one. A module below a found build is neither drafted nor named. A build that only a command with a `cd` could call gets a not-evaluated entry that names the build and the command
AC-2: on a Gradle build whose build file holds `exclude '**/*IT.class'`, the grill's T6 evidence names that file and says that the runner cannot run a class it excludes, and the finding still carries its `value`. A Gradle build whose files hold only `exclude group:` gets no such note, and neither does a Maven build
AC-8: with a root pom that runs `run build` in `frontend-maven-plugin` at `package`, `detect.sh` drafts `build` as the Maven command alone, and its source says that the npm build was left out. With the plugin bound to `test` or `deploy`, both parts stay, and the source says that `pom.xml` can build the frontend too
AC-11: `npm ci` as a setup command, at the root and with a lane `cwd`, gives no T5 entry in `findings` or `notEvaluated`. An install after a `cd` keeps its not-evaluated entry

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `detect.sh` | contract (D-4) |
| S-2 | The T7 line in onboard and doctor | decided (D-7) |
| S-3 | The T6 evidence when a Gradle file mentions an exclusion | decided (D-9) |
| S-4 | The drafted commands on the review screen | decided (D-2) |
| S-5 | The provenance of a `build` without the npm part | decided (D-12) |
| S-6 | A setup step that installs dependencies | decided (D-13) |
| S-7 | A `package.json` more than one folder down | out-of-scope — the ticket names only Maven and Gradle builds |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer ran once on the parent #1667: needs revision. Its two blockers were about AC-2 and became D-8 to D-11. The probe ran once on this record. Its 5 guess-points changed D-1, D-7, D-8, D-12, D-13 and D-16, and the ticket's criteria were made exact.

Split: split into #1670, #1671. This receipt is for #1670. The parent #1667 becomes the epic. Neither slice needs the other. Both edit `onboard/SKILL.md`, so they build one after the other.

Explore: done. Read `detect.sh`, `config-grill.sh`, the onboard skill, `run.sh`'s check of tagged tests, and the evidence of the onboarding run. Reproduced each gap on scratch repos. codebase-explorer mapped the files.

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
