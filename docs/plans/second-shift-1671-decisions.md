# Decision record — #1671 Doctor and the commit hook know Java, and the onboarding and intake texts are right

Receipt: v7

## Summary

Doctor warns when a configured command needs Java and none can be found. The commit hook runs the type-check on Java changes when the type-check compiles Java, and it does not block a commit for a missing Java. The texts about workflow permissions, formatting, the config entry's name, `.gitignore` and Java criteria are corrected.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a tool, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a Java runtime is found | With `JAVA_HOME` set, `$JAVA_HOME/bin/java -version` must exit 0. Without it, `java -version` must exit 0. A `java` that is only present does not count. This is doctor's only test. Doctor does not run the command or its launcher, and does not read the command's text for a `JAVA_HOME`, a `cd` or a `cwd`. The hook does not probe: D-7 reads the output of the type-check. Changed after the second review: working out from its text how a command finds Java needs a shell parser, and each review found a new case for it. The orchestrating session chose the plain check under the operator's standing delegation. | user-delegated | intent |
| D-2 | Why presence is not enough | macOS ships a `java` that only prints an error. On this machine there is no JDK, and `command -v java` gives `/usr/bin/java`. run: `java -version` → "Unable to locate a Java Runtime", exit 1 | codebase-derived | fact |
| D-3 | Which commands doctor reads | `lint`, `typecheck`, `test` and `format`, and the commands of `lanes`, `extraLanes` and `testRunners`, of each `commands` entry. Also `command`, `smokeCommand` and each server's `start` under `design.liveRender`. A command counts when it calls `mvn`, `mvnw`, `gradle` or `gradlew`, by the pattern that T7 of `config-grill.sh` uses. Changed in build: the run executes the `design.liveRender` commands too, and AC-3 names any configured command. | user-delegated | intent |
| D-4 | What doctor says | One WARN, never a FAIL. It names the first command that calls Maven or Gradle (D-3) when D-1 finds no Java. It says that the command fails on this machine without Java, and says to install a JDK or set `JAVA_HOME`. It names the bad `JAVA_HOME` when one is set. It also says that the operator can ignore the warning when the command finds its own Java, for example by an inline `JAVA_HOME`, a launcher or a `~/.mavenrc`. So a warning for such a command is accepted: doctor says what it checked, and the person decides. With a runtime, or with no such command, doctor prints no line. Changed after the second review: working out from its text how a command finds Java needs a shell parser, and each review found a new case for it. The orchestrating session chose the plain check under the operator's standing delegation. | user-delegated | intent |
| D-5 | When a Java change triggers the type-check | When the configured `typecheck` calls `mvn`, `mvnw`, `gradle` or `gradlew`, by the pattern of D-3. With any other command, a Java change triggers nothing, as today. That includes `make` and a script, because the hook cannot see what they run. The consent doc says so. | user-delegated | intent |
| D-6 | Which files count as Java changes | `*.java`, `*.kt`, `*.kts`, `*.groovy`, `*.gradle`, `pom.xml`, `gradle.properties` and `*.versions.toml`, in any folder. JS, TS and JSON changes trigger as today, whatever the command is. | user-delegated | intent |
| D-7 | A type-check that fails with no Java | When the command calls Maven or Gradle, it failed, and its output holds the message that `gradlew`, `mvn`, `mvnw` or macOS's `java` prints for a missing Java, the hook gives its present "did not run" message and allows the commit. The reason in the log is `could-not-run`, as for a missing tool. The message text covers it and stays. When the output shows that Gradle or Maven ran and the build failed, the hook denies the commit, also when a frontend's dependencies are not installed. The present rule for a frontend with no installed dependencies stays for each other failure. Changed in build: the probe of D-1 excused real errors when the command had its own Java or failed before the Java call, and the frontend rule excused Java compile errors. | user-delegated | intent |
| D-8 | The pattern in two plugins | The Maven and Gradle pattern of D-3 is in `doctor.sh` and in the hook, inside one pair of `LOCKSTEP` markers. The probe of D-1 is only in `doctor.sh`. The grill keeps its own `jq` form of the pattern. `docs/testing.md` lists the pair with the reason. Changed in build: the hook reads the output (D-7), so only the pattern is shared. | user-delegated | intent |
| D-9 | What the texts about `permissions:` say | The workflow's `permissions:` block gives its token exactly the access that it names, also when the repo's default is read-only. No repo setting has to change. The sentences that ask for read-and-write, and the ones that predict a 403 for that reason, go. Six files: `onboard/SKILL.md` (two places), `second-shift-unclaim.yml`, `unclaim-on-close.yml`, both copies of `SECOND-SHIFT.md`, `docs/team-rollout.md`. | user-delegated | intent |
| D-10 | Proof that the block widens the default | Shown on a real repo with a read-only default: https://github.com/manoldonev/second-shift/issues/1667#issuecomment-8032109443. Six files state the opposite. run: `git grep -lE "read-and-write\|only NARROWS\|only narrow" origin/main -- plugins docs .claude .github` → the six files of D-9 | codebase-derived | fact |
| D-11 | The formatting step | Onboard runs the `format` command first. When it passes, onboard formats nothing. When it names files that this run wrote or changed, onboard runs prettier in write mode on those files only, and then `format` again. By the lockfile: `npx --no-install prettier --write <files>`, `yarn prettier --write <files>` or `pnpm exec prettier --write <files>`. When prettier is installed only in a subfolder, the same command runs there with absolute paths: `(cd <dir> && …)`. | user-delegated | intent |
| D-12 | Proof that the commands run | All three were run in a scratch repo with prettier 3.6.2 only in `frontend/`, on a file at the repo root. The `yarn` and `pnpm exec` forms exited 0 too. run: `(cd frontend && npx --no-install prettier --write "$ROOT/.claude/x.json")` → exit 0, file rewritten | codebase-derived | fact |
| D-13 | Java criteria in the intake text | In the Test intent part of `intake/receipt.md`, for a config with a `junit-xml` runner. Java test code compiles as one unit. So word a criterion as behavior that a test sees through code that exists already, such as a request to an endpoint, when there is such a way. When the only proof is a unit test of a new class, keep it, and know that every tagged Java test of that runner then gets a file-level verdict. | user-delegated | intent |
| D-14 | Java integration tests in the intake text | In the part "A test that no runner takes". A matching glob is not enough for a Java integration test. When the build excludes the class from the `test` task, or the test needs a service that the run does not have, treat it as a test that no runner takes. | user-delegated | intent |
| D-15 | Where the tagging rule sits | Only in the intake text. The build prompt of `run.sh` does not change. The parent ticket first asked how to tag Java tests. Intake words the criterion, and the build session tags the test. | user-delegated | intent |
| D-16 | The name of a new config entry | The last part of the `origin` URL without `.git`. With no `origin`, the main checkout's folder name. The same name goes into the recommended team branch prefix. A re-onboard keeps the names it finds. A config with several entries still needs the folder name, because the scheduler matches on it, and the text says so. | user-delegated | intent |
| D-17 | Why another entry name is safe | A sole entry is read under any name. run: `grep -n 'commands_key()' plugins/dev-pipeline/skills/run/run.sh` → "the sole key, else the main checkout's directory name" | codebase-derived | fact |
| D-18 | `.gitignore` | Step 4 of onboard adds `.claude/pipeline-state/` when `git check-ignore` says that it is not ignored, beside the line that it adds today. It only appends. Step 8 names both lines. The sentence in `README.md` that asks the user to add it says that onboard did. | user-delegated | intent |
| D-19 | Other texts that describe the hook | The hook bullet in both copies of `SECOND-SHIFT.md` and the description in dev-pipeline's `hooks.json` name the Java files and the missing Java. | user-delegated | intent |
| D-20 | Criteria without a test | AC-5, AC-6, AC-7, AC-9 and AC-10 are exempt. Each is only instruction text for a session or a document. The intake rules delegate this kind to an unattended intake (`intake/receipt.md`, "An unattended intake"). | user-delegated | intent |
| D-21 | PR title | `feat(second-shift,dev-pipeline,intake-toolkit): doctor and the commit hook know Java`. The `Changelog:` trailer names the new warning, the new trigger and the corrected permission text. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: only `java_runs` in `doctor.sh`, with a warning that names its limit (D-4) — a short check, and a wrong warning costs one glance; (b) also run each command's launcher with `--version` — needs a parser for `cd`, `cwd`, subshells and assignments, starts each launcher and can download a distribution; (c) look for `java` on the PATH — always true on macOS (D-2). The orchestrating session (user-delegated) chose (a) because two reviews found new cases of the same kind in (b).
- D-3: (a) all configured commands, `design.liveRender` included — each one runs on this machine; (b) only the keys under `commands` — a repo whose only call starts a sibling backend gets no warning; (c) the four checks only — a repo whose only call is a runner gets no warning. The build chose (a) because AC-3 names any configured command.
- D-4: (a) a warning that says when to ignore it — true in each case; (b) a warning only for a command that surely finds no Java — needs (b) of D-1; (c) a failed check — blocks a frontend engineer's doctor result. The orchestrating session (user-delegated) chose (a) because the ticket says "warns".
- D-5: (a) Maven and Gradle only — silent on `make typecheck`, as today; (b) make and scripts too — a Java change can start a check that compiles no Java, and a missing Java then blocks the commit; (c) No new mechanism: run on each Java change, whatever the command — runs a TypeScript check for a Java commit. The agent (user-delegated) chose (a) because onboard drafts direct calls.
- D-6: (a) sources and build files — each can break the compile; (b) `.java` only — misses a changed dependency. The agent (user-delegated) chose (a) because the ticket names build files.
- D-7: (a) allow when the output holds a launcher's message for a missing Java — true to the cause, and a message that the pattern does not know denies the commit; (b) No new mechanism: allow when the probe finds no Java, `java_runs` at `plugins/dev-pipeline/hooks/pre-commit-typecheck.sh:32` — allows real type errors; (c) block always — stops each Java commit on a machine with no JDK. the build chose (a) because only the output shows why the command failed.
- D-8: (a) two marked copies of the pattern — a check compares them; (b) a shared file — two plugins cannot load each other's files safely. The build chose (a) because the repo has this pattern for short blocks.
- D-9: (a) correct all six — no text contradicts another; (b) the three that the ticket named first — leaves three wrong ones. The agent (user-delegated) chose (a) because the same sentence is wrong everywhere.
- D-11: (a) check first, then format what it names — works when the check covers only `frontend/`; (b) No new mechanism: always format each written file — rewrites root files that no check reads, with the frontend's settings. The agent (user-delegated) chose (a) because the step exists for a red format check.
- D-13: (a) word the criterion so that existing code shows it — keeps the verdict per case; (b) forbid unit tests of new classes — removes honest proof. The agent (user-delegated) chose (a) because the lane accepts the file-level verdict.
- D-14: (a) extend the present rule — intake then asks the operator; (b) rely on the grill's text at onboarding — nobody reads it at intake. The agent (user-delegated) chose (a) because a matching glob hides the gap.
- D-15: (a) intake only — the build tests what the criterion says; (b) the build prompt too — more text in each build, with no case that needed it. The agent (user-delegated) chose (a) because the ticket asks for the intake text.
- D-16: (a) the remote's name — the same for each clone; (b) No new mechanism: the folder's name — a clone in another folder gives the shared config a private name; (c) change the scheduler to read the remote — touches three readers. The agent (user-delegated) chose (a) because a sole entry works under any name.
- D-18: (a) onboard adds the line — receipts never show as untracked; (b) No new mechanism: keep the README sentence — loses the case where nobody reads it. The agent (user-delegated) chose (a) because onboard edits `.gitignore` already.
- D-19: (a) update both — they state which files trigger; (b) leave them — they would be false. The agent (user-delegated) chose (a) because a teammate reads the consent doc before trusting the hooks.
- D-20: (a) exempt the five — no test of prose; (b) search the texts for words — this repo does not allow such a test. The agent (user-delegated) chose (a) because the intake rules delegate this kind.
- D-21: (a) `feat` — a new warning and a new trigger; (b) `fix` — hides them in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-3 AC-4 AC-5 AC-6 AC-7 AC-9 AC-10

AC-3: with a config that calls `./gradlew` and a fake `java` that exits 1 first on the PATH, doctor prints one WARN that names the command, and the failed count stays 0. With a fake `java` that exits 0 there is no such line. With a `JAVA_HOME` that has no `bin/java` the WARN names it. With only npm commands there is no such line
AC-4: with a `typecheck` that calls `./gradlew`, a changed `.java`, `build.gradle.kts` or `pom.xml` runs it, and a failure with a working fake `java` denies the commit. The same failure with a fake `java` that exits 1 allows the commit with the "did not run" message. With a `typecheck` that calls `tsc`, or `make`, a changed `.java` runs nothing
AC-5: exempt — only text in documents, workflow comments and the onboard skill (D-20)
AC-6: exempt — only instruction text in the onboard skill (D-20)
AC-7: exempt — only instruction text for the intake stages (D-20)
AC-9: exempt — only instruction text in the onboard skill (D-20)
AC-10: exempt — only instruction text in the onboard skill and the README (D-20)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Doctor's line about Java | decided (D-4) |
| S-2 | A denied commit after a Java type error | decided (D-7) |
| S-3 | The message when Java is missing at a commit | decided (D-7) |
| S-4 | The texts about workflow permissions | decided (D-9) |
| S-5 | The formatted files after onboarding | decided (D-11) |
| S-6 | The entry name on the review screen | decided (D-16) |
| S-7 | The hook's limit of 120 seconds | out-of-scope — a slow compile is allowed unchecked today, and `hooks.json` says so |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer ran once on the parent #1667: needs revision. Its gaps on AC-3 to AC-7 became rows. The probe ran once on this record. Its 3 guess-points changed D-5, D-7 and D-8.

Split: split into #1670, #1671. This receipt is for #1671. The parent #1667 becomes the epic. Neither slice needs the other. Both edit `onboard/SKILL.md`, so they build one after the other.

Explore: done. Read `doctor.sh`, the commit hook and its suite, the onboard skill, the unclaim templates, the intake stages and the build prompt of `run.sh`. Ran the prettier commands and the `java` probe. codebase-explorer mapped the files.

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
