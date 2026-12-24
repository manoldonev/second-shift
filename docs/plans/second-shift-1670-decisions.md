# Decision record — #1670 Onboarding finds Maven and Gradle builds at any depth, and counts only the tests their runner can run

Receipt: v7

## Summary

Onboarding finds a Maven or Gradle build at any folder depth and drafts its commands, or names the build as a gap. The grill checks each build on its own. It names the test classes that the Gradle build excludes from its `test` task. The drafted `build` command no longer builds the frontend twice, and an install step gets no report line.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which build files count | A `pom.xml`, `build.gradle(.kts)` or `settings.gradle(.kts)` at any depth that git tracks, or that is untracked and not ignored. A folder below a found build is a module and does not count. An Android Gradle build does not count, as today. Below one, a folder counts only with a `pom.xml`, or with its own Gradle settings file or `gradlew`; else it is an Android module. This holds one folder below a root Android build too; else, one folder below the root, today's result stays. More than one folder down, a path with a folder named in `TEST_ONLY_NAMES` does not count. Changed in build: AC-1 says that the modules of an Android build do not count, and the row kept them one folder down. | user-delegated | intent |
| D-2 | Which wrapper a build uses | The wrapper beside the build, else the wrapper of the same tool at the repo root, else the system `mvn` or `gradle`. The root wrapper gets the same `-f` or `-p` argument, for example `./mvnw -f apps/api/pom.xml`. The rule for a wrapper older than maven-wrapper 3.1.1 stays: beside a build in a subfolder it is not used, and the system `mvn` is drafted. | user-delegated | intent |
| D-3 | A build with no wrapper | At the root or one folder down, the system tool is drafted, as today. Deeper, with no wrapper beside it and none at the root, nothing is drafted, and the build goes into the list of D-4. | user-delegated | intent |
| D-4 | The output of `detect.sh` | Each drafted build is a `jvm` entry of `stacks`, as today, with the full folder path in `dir`. A new top-level list holds the others. Inputs: the repo root (optional). Outputs: exit 0 and one JSON document with the present fields and `undraftedBuilds`, a list of `{dir, buildTool, buildFile, reason}`, empty when there is none. Errors: exit 3 on a bad folder or outside git, as today. | user-delegated | intent |
| D-5 | Where T7 gets the builds | From `detect.sh`: the `jvm` entries of `stacks` and `undraftedBuilds`. T7 lists only builds that git tracks, as today. `config-grill.sh` runs `detect.sh` once and shares the output between T6 and T7. T7's own search and its copy of the Android pattern go, with the `android-gradle-signal` markers in both scripts and its mention in `docs/testing.md`. When `detect.sh` cannot be read, T7 is a not-evaluated entry with the reason that T6 gives. | user-delegated | intent |
| D-6 | When T7 calls a build covered | A root build is covered when a `lint`, `typecheck`, `test` or `format` command calls Maven or Gradle. Another build is covered when one Maven or Gradle call in these commands holds the build's folder as a whole path, or runs in that folder after a `cd`. The other parts of a joined command do not count. `api` does not match inside `apps/api`. `extraLanes` do not count, as today. Changed in build: the folder in another part of the command, such as `npm --prefix web`, hid a build that no check calls. | user-delegated | intent |
| D-7 | What T7 reports | One finding with the present id `T7.jvm-build.<key>`, which names each build that is not covered. For a build in `undraftedBuilds` it says that no wrapper was found, so no command and no test runner was drafted. The test files of such a build do not count in `T6_BARE`. When a check runs `make` or a script, the entry is a not-evaluated one, as today, and names the same builds. | user-delegated | intent |
| D-8 | Which test classes the Gradle runner cannot run | The `.java` files that a class pattern excludes inside a `test` block of the build's `build.gradle(.kts)` files: the `exclude` call, the `excludes` property and `excludeTestsMatching`, each with literal strings. A `test` block is `test {`, `tasks.test {`, `tasks.named("test")` or `withType<Test>`, in both languages. A pattern applies to the projects that its block configures: the file's own project, the ones below it inside `subprojects`, both inside `allprojects`, and the named one inside `project(":x")`. A block for a computed set of projects, such as `subprojects.findAll { }`, is not read, and its classes stay counted. A project is the folder that holds `src/test/java/`. An `exclude` outside such a block is ignored. Changed in build: a `test` block at the top level of a Gradle file does not configure the modules, so the drafted runner does run their classes. | user-delegated | intent |
| D-9 | What the grill does with these classes | It leaves them out of the matched count. The evidence names the first five and the number of the rest, and says that a criterion tagged on one is red. The entry keeps its `value` and its `when` globs, and these classes do not count in `T6_BARE`. When every matched class is excluded, no entry is proposed, and a not-evaluated entry says why. | user-delegated | intent |
| D-10 | Maven integration tests | They stay counted. The drafted runner passes `-Dtest`, and that overrides the `includes` and `excludes` of the pom. Source: https://maven.apache.org/surefire/maven-surefire-plugin/test-mojo.html, parameter `test`: "overriding the parameter `includes` and `excludes`". This was read, not run. The parent ticket first said that the `test` task leaves out `*IT` classes in general. | user-delegated | intent |
| D-11 | Exclusions that the grill does not read | JUnit tags (`excludeTags`), `include` lists, convention plugins and variables. Such a class stays counted. `docs/onboarding.md` says so in one sentence. | user-delegated | intent |
| D-12 | When the npm build is left out of `build` | When the root pom's `frontend-maven-plugin` has an execution whose arguments run the `build` script, and `-DskipTests package` runs it. That means a phase that is absent or not later than `package`, but not `test` or `integration-test`: the plugin skips these two with `skipTests`. The execution's arguments are `build`, `run build` or `run-script build`. As for tests, it holds only when at most one `package.json` gives a `build` script. The plugin must also run in the folder of that `package.json`: its `workingDirectory` in the execution, the plugin or `pluginManagement`, else the root. A folder that holds another property than `basedir` fits none, and both parts stay. The provenance names what was left out and why. Gradle keeps both parts. Changed in build: a plugin that builds another folder would leave this package never built. | user-delegated | intent |
| D-13 | Which steps count as an install | A command of these words, with any flags after them: `npm ci`, `npm clean-install`, `npm install`, `npm i`, `yarn install`, `pnpm install`, `pnpm i`, `bun install`, `bun i`, and `yarn` alone or with flags only, except `--version` and `--help`. It gets no finding and no not-evaluated entry. This holds at the root, through `--prefix`, `--cwd` or `-C`, and with the `cwd` of a lane. A `corepack` prefix is allowed, as T5 allows it elsewhere. In a joined command only that part is skipped. Changed in build: AC-11 covers each step that only installs, and the list left out Yarn's default form and two aliases. | user-delegated | intent |
| D-14 | The gaps are real today | All four were reproduced on scratch repos. The first repo had a root `package.json` and `apps/api/build.gradle`, and the grill gave no T7 entry. run: `detect.sh \| jq -c .stacks` → `[]` | codebase-derived | fact |
| D-15 | Whether a second build is missed today | Yes. T7 stops at the first check that calls Maven or Gradle. run: `grep -n 'T7_CHECKS' plugins/second-shift/skills/onboard/tools/config-grill.sh` → one `any(test(...))` over all four checks | codebase-derived | fact |
| D-16 | The docs | `onboard/SKILL.md` Step 1 says "at any depth" and names `undraftedBuilds`. There and in `docs/onboarding.md`, the sentence "found no backend build" holds only when that list is empty too. The Java section of `docs/onboarding.md` states D-1 to D-3, D-8 and D-12 in short. The `testRunners` text of `docs/config-schema.md` says that excluded Gradle classes are named and not covered. | user-delegated | intent |
| D-17 | PR title | `feat(second-shift): onboarding finds Maven and Gradle builds at any depth`. The `Changelog:` trailer names the per-build finding and the excluded test classes. | user-delegated | intent |
| D-18 | A build one folder down that git ignores, or in a hidden folder | An ignored one does not count, although it counted before: a run's fresh worktree does not hold it. A build directly in a hidden folder such as `.teamcity/` does not count, as today. Added in build: D-1 says both that git must not ignore the file and that today's result stays one folder down. | user-delegated | intent |
| D-19 | Which plugin executions count for D-12 | Only an execution with the goal `npm`, `yarn`, `pnpm` or `bun`, outside `<profiles>` and `<pluginManagement>`. In every other case both parts stay. Added in build: a profile can be off and `pluginManagement` runs nothing, so leaving the npm part out there could mean that the frontend is never built. | user-delegated | intent |
| D-20 | A word after a flag of an install | After `npm ci`, `npm clean-install` and `yarn install` it is the value of the flag, as in `yarn install --network-timeout 100000`, and the step is still an install. After `yarn` with no command, it is a value only for the Yarn flags that take one, such as `--cache-folder`; else it can be a script. After the other commands of D-13 it can be a package to add, so the note stays. Added in build: D-13 says "any flags" and does not name their values. | user-delegated | intent |
| D-21 | A `test` block inside `sourceSets` | An `exclude` there is ignored. Added in build: that block configures a source set, not the `test` task that D-8 means. | user-delegated | intent |

Options weighed:

- D-1: (a) the outermost build on each path — a module never gets commands of its own; (b) every build file — a repo with 30 modules drafts 30 commands; (c) No new mechanism: raise the limit to two folders — loses a build three folders down. The agent (user-delegated) chose (a) because a build runs its modules itself. For a module one folder below a root Android build: (a) leave it out, as deeper ones; (b) keep drafting it, as today. The build chose (a) because AC-1 names those modules.
- D-2: (a) beside, then the root, then the system tool — a pinned version runs when the repo has one; (b) beside only — a repo with one root wrapper needs Maven installed on each machine. The agent (user-delegated) chose (a) because the ticket names both places.
- D-3: (a) name a deep build with no wrapper — the human decides about it; (b) draft the system tool at any depth — a sample project can make every run red; (c) never draft without a wrapper — takes away commands that onboard drafts today. The agent (user-delegated) chose (a) because nothing drafted today changes.
- D-4: (a) a new list in the output — the grill and the skill read one source; (b) No new mechanism: put the build into `stacks` with an empty `run` — T6 would then propose a runner that cannot start. The agent (user-delegated) chose (a) because each reader of `stacks` uses `run`.
- D-5: (a) read `detect.sh` — one place decides what a build is; (b) No new mechanism: copy the new rules into the grill — two copies of four rules that can drift. The agent (user-delegated) chose (a) because T6 reads `detect.sh` already.
- D-6: (a) match the folder in each Maven or Gradle call, and follow a `cd` — a second build is no longer hidden by the first; (b) match it anywhere in the command — a frontend part in the same folder hides the build; (c) match it in the call and ignore `cd` — a false warning on `cd api && mvn test`; (d) No new mechanism: any call covers all builds — loses the second build, which the ticket forbids. The build chose (a) because AC-1 says never silent.
- D-7: (a) one finding with all builds, and no effect on T6 — the id stays stable, and the other runners are still drafted; (b) one finding for each build — many lines on a large repo; (c) count an undrafted build's tests in `T6_BARE` — one sample build turns the check off for the whole repo. The agent (user-delegated) chose (a) because one edit of the config clears it.
- D-8: (a) read the patterns inside the test blocks — finds what the measured repo uses; (b) take each `*IT` name — wrong for a Gradle build that runs them; (c) ask Gradle — needs Java at onboarding. The agent (user-delegated) chose (a) because Gradle excludes no class by its name alone. For the projects of a block: (a) read `subprojects`, `allprojects` and `project(":x")`; (b) every folder below the file — names module classes that do run; (c) the file's own project only — counts classes that a `subprojects` block excludes. The build chose (a) because AC-2 covers exactly the classes that the runner cannot run.
- D-9: (a) keep the entry and name the classes — the check works for the unit tests; (b) withhold the entry, as for files with no runner — turns the check off on each Java repo with excluded integration tests; (c) narrow the `when` globs — a glob cannot say "not *IT" without many patterns. The agent (user-delegated) chose (a) because the measured run on the reference repo needed the entry.
- D-10: (a) keep them counted — it is what the runner does; (b) leave them out — states something false. The agent (user-delegated) chose (a) because the Surefire docs settle it.
- D-11: (a) class patterns only, and the docs say so — small; (b) read tags too — needs the source of each test, and a tag can sit on one method. The agent (user-delegated) chose (a) because no measured repo used tags.
- D-12: (a) Maven only — it is the case that was measured; (b) Gradle too — needs a second list of task names. The agent (user-delegated) chose (a) because a double build costs time and breaks nothing. For the folder: (a) compare `workingDirectory` with the folder of the `package.json`; (b) ignore it — a package can stay unbuilt; (c) resolve every Maven property — needs the parent poms. The build chose (a) because a doubt then costs only a second build.
- D-13: (a) no line at all — there is nothing to check in an install; (b) a line with a better text — still noise on each repo that follows the advice. The agent (user-delegated) chose (a) because the skill suggests the command. For `yarn` with no command: (a) an install, also with flags; (b) a note, as for an unknown command. The build chose (a) because Yarn installs by default.
- D-16: (a) edit the present sections — short; (b) a new page — more text for one rule. The agent (user-delegated) chose (a) because these sections state the old limit.
- D-17: (a) `feat` — onboard finds what it could not find; (b) `fix` — hides a new output field in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.
- D-18: (a) leave an ignored build out, and keep hidden folders out — each drafted command can run in a fresh worktree; (b) keep an ignored build one folder down — its checks fail on every run; (c) read hidden folders too — a CI definition such as `.teamcity/pom.xml` gets checks.
- D-19: (a) only what surely runs — at worst the frontend is built twice; (b) every execution in the pom — the frontend may never be built.
- D-20: (a) accept a value where no package can follow — covers the usual timeout and cache flags; (b) flags only — a note on a plain install; (c) any word — hides a step that adds a package.
- D-21: (a) ignore it — it reads what the ticket names; (b) count it — a resource pattern would name classes that do run.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-8 AC-11

AC-1: with a root `package.json` and a build with its wrapper in `apps/api/`, `detect.sh` drafts the backend `test` and `typecheck` commands ahead of the npm ones. With no wrapper there and none at the root, it drafts none, and the grill's T7 finding names `apps/api`. With a second build that no check calls, T7 names only that one. A module below a found build is neither drafted nor named
AC-2: on a Gradle build whose `test` block excludes `**/*IT.class`, the grill's T6 evidence leaves the `*IT` class out of the count and names it, and the finding still carries its `value`. A Maven build with an `*IT` class counts it
AC-8: with a root pom that runs `run build` in `frontend-maven-plugin` at `package`, `detect.sh` drafts `build` as the Maven command alone, and its source says that the npm build was left out. With the plugin bound to `test` or `deploy`, both parts stay
AC-11: `npm ci` as a setup command, at the root and with a lane `cwd`, gives no T5 entry in `findings` or `notEvaluated`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `detect.sh` | contract (D-4) |
| S-2 | The T7 line in onboard and doctor | decided (D-7) |
| S-3 | The T6 evidence with excluded classes | decided (D-9) |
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
