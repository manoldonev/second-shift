# Decision record — #1391 Onboarding detects no frontend that lives in a subdirectory beside the backend

Receipt: v6

## Summary

`detect.sh` reads the `package.json` of each immediate subdirectory when the root one gives it nothing. It drafts each script through that directory's own package manager and joins it after the Maven or Gradle command. The JSON output lists each such directory in `stacks`, which #1392 needs. The onboard skill and the onboarding guide describe the new behavior.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When the subdirectories are read | When the root has no `package.json`. Also when the root one declares no `workspaces` and has none of the scripts that detection reads. npm's "no test specified" placeholder counts as no script. Otherwise the root is read alone, and `topology.source` names each subdirectory `package.json` not read. Departs from the ticket's Proposal: it read "Read a `package.json` in an immediate subdirectory", with no condition. | user-delegated | intent |
| D-2 | Which subdirectories count | Every immediate visible subdirectory with a `package.json`, in directory order. A directory whose `package.json` git ignores is skipped. A directory whose name matches the existing test-only workspace names is skipped, and `topology.source` names it. No other name list and no check for React. run: `git check-ignore -q dist/package.json` with `dist/` ignored → rc 0; `frontend/package.json` → rc 1 | user-delegated | intent |
| D-3 | No Maven or Gradle build beside the frontend | The frontend commands are drafted all the same. The onboard skill says on the review screen that detection found no backend build and names the directories that the drafted checks cover. | user-delegated | intent |
| D-4 | A root Makefile | A check that a Makefile target drafts today keeps the target. That is each check with a target and no JVM command. Its source names the subdirectory script left out. Every other check gets the subdirectory script, joined after the JVM command when there is one. A Makefile beside a root `package.json` stays unread, as today. `packageManager` stays `make` when the Makefile is used. run: `grep -n '! -f package.json && -f Makefile' plugins/second-shift/skills/onboard/tools/detect.sh` → 241 | user-delegated | intent |
| D-5 | The JSON that `detect.sh` prints | One new `stacks` kind, no new top-level key. Inputs: `[repo-root]`, optional, as today. Outputs: each subdirectory `package.json` read adds `{kind: "js", dir, buildTool}` after the `jvm` entries. `buildTool` is `npm`, `yarn` or `pnpm`. A root `package.json` adds no entry. `packageManager` keeps the root value when a root `package.json` or a used Makefile exists. Otherwise it is the first `js` entry's, and its source is the path of the lockfile, or `<dir>/package.json (no lockfile)`. `topology.value` is `monorepo` when a subdirectory manifest is read, and its source names each build file and manifest. A sibling checkout still wins. Errors: exit 3 on a bad directory or outside a git repo, as today. A `package.json` that does not parse drafts no command but still counts as read, as at the root. Departs from the ticket's Proposal: it read "Topology becomes `monorepo`", with no exception for a sibling checkout. | user-delegated | intent |
| D-6 | npm tests that the JVM build already runs | The existing rule for a root build applies to a subdirectory only when exactly one subdirectory drafts a `test` part. That part is left out and the source says so. With more than one, all stay. A build in a subdirectory never drops an npm test. | user-delegated | intent |
| D-7 | A directory name that needs shell quoting | Every part of a drafted command escapes it with `printf %q`: npm, yarn, pnpm, Maven and Gradle. A plain name is unchanged. `stacks` and the sources keep the plain name. run: `bash -c "npm --prefix my\ app run lint"` → rc 0, script ran in `my app`. Changed in build: AC-9 has no exception for Maven or Gradle, and an unescaped Maven or Gradle part also stops the frontend part joined after it. | user-delegated | intent |
| D-8 | A yarn or pnpm subdirectory that pins `packageManager` | The command is still drafted. Its source names the pin and says that Corepack picks the version at the repo root. run: `yarn --cwd web lint` with `web` pinned to yarn@4.10.3 → ran under 1.22.21; `pnpm -C ui lint` with `ui` pinned to pnpm@9.12.3 → refused by pnpm 11.12.0 | user-delegated | intent |
| D-9 | The install hint on the review screen | One commented `lanes` entry per `js` stack, with `cwd` set to its directory and that package manager's install command. For a directory with no lockfile it is `npm install`, because `npm ci` needs one. The root hint stays when a root `package.json` exists. Onboard still writes none of them. run: `grep -n 'must be an object {name, cwd?, commands' plugins/dev-pipeline/tools/config-lint.sh` → 192 | user-delegated | intent |
| D-10 | The config grill | Not changed here. Its T5 and T6 checks read the root `package.json` only, so a watch-mode script in a subdirectory gets no warning. #1392 owns T6. The T5 gap has no ticket and goes in the PR body. | user-delegated | intent |
| D-11 | The package manager and its flag | The subdirectory's own lockfile decides, in the root's order: yarn, pnpm, npm. With no lockfile it is npm. The forms are `npm --prefix <dir> run <script>`, `yarn --cwd <dir> <script>` and `pnpm -C <dir> <script>`. run: `npm --prefix frontend run lint; yarn --cwd web lint; pnpm -C ui lint` → rc 0 each, and each script ran in its directory | codebase-derived | fact |
| D-12 | Maven and Gradle builds in a subdirectory | #1387 finds them already, so the JVM scan does not change. run: `detect.sh <scratch repo>` → `backend gradle` on one repo and `server maven` on the other, with no frontend command on either | codebase-derived | fact |
| D-13 | The guards on scripts that rewrite files | They sit outside `script_cmd` and read the root path, so both need a directory. run: `grep -c "jq -r '.scripts.[a-z]* // \"\"' package.json" plugins/second-shift/skills/onboard/tools/detect.sh` → 2 | codebase-derived | fact |
| D-14 | dev-pipeline files | None change. The build's grants accept the new forms today. run: `cmd_grants 'backend/gradlew -p backend test && npm --prefix frontend run test' xargs` → `,Bash(backend/gradlew*),Bash(npm --prefix frontend run test)` | codebase-derived | fact |
| D-15 | The design question for a subdirectory frontend | Onboard asks it when a `js` stack's `package.json` depends on a UI framework, as it does for the root one. The search for a render harness does not change. | user-delegated | intent |
| D-16 | A root `package.json` with an empty `workspaces` | An empty list counts as no `workspaces`, so D-1 still reads the subdirectories. Added in build: D-1 does not name this case, and the topology check already treats an empty list as none. | user-delegated | intent |

Options weighed:

- D-1: (a) read them when the root gives nothing — a root that holds only git hooks no longer hides the frontend; (b) always read them — a root script that fans out runs every check twice; (c) only with no root `package.json` — loses the git-hooks root. user-delegated chose (a) because it adds a frontend only where today's draft has none.
- D-2: (a) every directory except ignored and test-only ones — a docs site may be drafted, and the review screen shows it; (b) only directories that depend on a UI framework — a new list to maintain, and it misses frameworks; (c) no filter — an `e2e/` suite becomes a blocking check that needs a running app. user-delegated chose (a) because it mirrors the JVM scan and reuses the existing test-only names.
- D-3: (a) draft and say so — a Python or Go backend stays the human's to add, and the screen says it; (b) draft only beside a JVM build — a frontend stays invisible, which is the ticket's problem. user-delegated chose (a) because the ticket sets no such condition.
- D-4: (a) a target keeps the check it drafts today — the frontend script for that check is only named; (b) join both — `make test` may already run the frontend tests; (c) the subdirectory wins — a Python repo loses its `make test`. user-delegated chose (a) because it never removes a check drafted today.
- D-5: (a) No new mechanism: a `js` entry in `stacks` (`detect.sh`, the `STACKS` line) — loses nothing, and #1392 reads the directory from it; (b) a new `frontends` key — a second list of the same kind. user-delegated chose (a) because the ticket depends on `stacks`.
- D-6: (a) drop with exactly one test part — a root pom that builds `frontend/` runs its tests once; (b) drop always — another subdirectory's tests are lost; (c) never drop — tests run twice in a common layout. user-delegated chose (a) because it never loses a test of a second subdirectory.
- D-7: (a) escape every part — the whole command runs; (b) escape only the npm, yarn and pnpm parts — a Maven or Gradle directory such as `my api` breaks the joined command; (c) skip the directory — its checks are invisible again. user-delegated chose (a) because it costs one shell builtin and AC-9 names no exception.
- D-8: (a) draft and name the pin — the human checks one line; (b) `cd <dir> && yarn <script>` — picks the right version, but breaks a join of two directories and departs from the ticket's form; (c) say nothing — the wrong version runs without a word. user-delegated chose (a) because it keeps the ticket's form and hides nothing.
- D-9: (a) No new mechanism: the `cwd` that `lanes` already takes (`config-lint.sh`) — loses nothing; (b) keep the root hint — `npm ci` at the root fails with no lockfile there. user-delegated chose (a) because every drafted frontend check needs an install first.
- D-10: (a) leave the grill to its own ticket — a watch-mode script goes unflagged until then; (b) extend T5 here — a second script and its suite in this change. user-delegated chose (a) because #1392 changes the same file.
- D-15: (a) one phrase in the onboard skill — a detected frontend gets the question; (b) No new mechanism: leave the skill's "in package.json" test (`onboard/SKILL.md`, Step 3) — the design checks stay off with no question asked. user-delegated chose (a) because a sibling frontend already gets the question.
- D-16: (a) an empty list counts as none — the frontend is drafted, as with no key; (b) the key alone counts — a list that names no package hides the frontend. user-delegated chose (a) because it matches the topology check.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: Gradle `backend/` with npm `frontend/` drafts the joined `test`, a source that names both manifests, and the frontend's `lint` alone
AC-2: Maven `server/` with yarn `web/` drafts the joined `test`; the `--fix` and `--write` guards act on `web/package.json`; a pnpm `ui/` drafts `pnpm -C ui lint`
AC-3: `stacks` holds a `js` entry per manifest read, after the `jvm` ones; `packageManager` is the first one's with its path as source; no lockfile gives npm
AC-4: `topology.value` is `monorepo` with each manifest named in the source, and `be-fe-pair-candidate` when a sibling checkout exists
AC-5: a root `package.json` with a read script or with `workspaces` is read alone and the source names the subdirectory manifest not read; a root one with neither still lets `frontend/` be drafted
AC-6: two manifests are joined in directory order; an ignored and a hidden directory add nothing; `e2e/` adds nothing and is named in the topology source
AC-7: with a Makefile, `test` stays `make test` when no JVM build drafts one, and its source names the script left out; a check with no target gets the subdirectory script
AC-8: a root pom that runs npm tests in its test phase drops the single subdirectory's npm test and says so; with two subdirectory test scripts both stay
AC-9: a directory named `my app` gives a command that a shell parses to that directory; a yarn or pnpm subdirectory with `packageManager` has the pin in its source

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `detect.sh`, read by onboard and later #1392 | contract (D-5) |
| S-2 | Drafted commands and sources on the review screen | decided (D-11) |
| S-3 | The review screen when no backend build is found | decided (D-3) |
| S-4 | The commented install hint | decided (D-9) |
| S-5 | A subdirectory manifest that was not read | decided (D-1) |
| S-6 | The design question at onboarding | decided (D-15) |
| S-7 | Config grill findings, in onboard and doctor | out-of-scope — #1392 changes the grill (D-10). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, with an AC block that intake added. spec-reviewer: needs revision. The interview resolved its 2 blockers and its gaps. The probe found no blocking guess-point, and its 5 minor ones are in D-1, D-4, D-5, D-9 and D-15. The operator was not asked: this intake ran unattended.

Split: not split. The register holds 11 choices, but all of them shape one scan in one script. No part ships alone.

Explore: done. Read `detect.sh`, its selftest, the grill, the onboard skill, the onboarding guide, `cmd_grants` and #1387's PR. Ran the package managers and `detect.sh` on scratch repos.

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
