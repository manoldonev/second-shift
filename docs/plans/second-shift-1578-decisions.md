# Decision record — #1578 Onboarding drafts a command that ignores the Yarn or pnpm version a subdirectory pins

Receipt: v6

## Summary

`detect.sh` drafts `corepack <pin> --cwd <dir>` for Yarn and `corepack <pin> -C <dir>` for pnpm when a subdirectory pins an exact version and Corepack is installed. The command then runs under the pinned version from the repo root. The `run` field of `stacks` takes the same form, so the config grill's proposals follow. The grill also warns when the version in a configured command differs from the pin of the directory. Every other case keeps today's command, and the source says why the pin is not used.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The drafted form | `corepack <pin> --cwd <dir> <script>` for yarn and `corepack <pin> -C <dir> <script>` for pnpm. `<pin>` is the `packageManager` text of the subdirectory. This replaces D-8 of #1391 and adds a case to D-11 of #1391. | user-delegated | intent |
| D-2 | When it is drafted | Three conditions hold. The lockfile gives yarn or pnpm. `corepack` is on the PATH. The pin is an exact version of that same manager: `<manager>@X.Y.Z`, with an optional prerelease and an optional `+` part. In all other cases the command stays as today. The match also keeps every shell character out of the command. Departs from the ticket's Proposal: it read "Draft the `corepack <pin>` form when Corepack is installed", with no condition on the pin. | user-delegated | intent |
| D-3 | A pin with a `+sha…` part | The command holds the pin as written, with the hash. Every source line leaves out the `+` part, also when the command stays as today. | user-delegated | intent |
| D-4 | A pin of another manager than the lockfile names | The lockfile still decides the manager. The command stays as today, and the source names both managers. | user-delegated | intent |
| D-5 | What the source says | For the new form: the pin, that each machine that runs the command needs Corepack, and that the command must change when the pin changes, which doctor reports. For a kept yarn or pnpm command with a pin: the pin and the reason, which is another manager, no exact version, or no Corepack. When several hold, the source gives the first one in that order, because Corepack cannot help a pin that is unusable. An npm directory gets a note only when its pin names another manager, with that reason. A pin of npm itself gets no note, as today. Changed in build: the row gave an npm directory no note at all, but AC-4 asks for the reason whenever the pin names another manager than the lockfile. | user-delegated | intent |
| D-6 | A pin that changes after onboarding | The config grill, which onboard and doctor run, warns when the version in a configured command differs from the pin. It is part of this ticket. The command itself keeps the old version until the operator changes it. | user-answered | intent |
| D-7 | A machine without Corepack that runs a config drafted with it | The check fails with "command not found". The source line and `docs/onboarding.md` say that Corepack is needed. The config has no fallback form. | user-delegated | intent |
| D-8 | The JSON of `detect.sh` | Inputs: `[repo-root]`, optional, as today. Outputs: the shape does not change. `stacks[].run` is `corepack <pin> --cwd <dir>` or `corepack <pin> -C <dir>` under D-2. `buildTool` and `packageManager.value` stay `yarn` or `pnpm`. The five commands and `run` always agree. Errors: exit 3 on a bad directory or outside a git repo, as today. This amends D-2 of #1392. | user-delegated | intent |
| D-9 | The change in the config grill | One new check, T8. It uses `t5_split` and `t5_call` of #1580 and adds no second parser. `t5_call` also gives the manager word with its version when `corepack` comes before it. The results of T5 do not change. T6 needs no change: `t6_js` puts `test`, the runner, or `exec` and the runner after `run`, so the pinned form flows through. This changes the commands that D-9 of #1392 lists. The grill does not set the new skip variable. | user-delegated | intent |
| D-10 | How the suite controls Corepack | One variable, `DETECT_SKIP_COREPACK`, beside the three that `detect.sh` has. When it is set, detection acts as if Corepack is absent. The suite exports it. The cases with Corepack clear it and put a stub `corepack` first on the PATH. No case calls the real one or the network. | user-delegated | intent |
| D-11 | A root `package.json` that pins another manager | No special case. Corepack refuses the new command with a clear message, and it refuses today's command the same way. Departs from the ticket's AC-1: it read "for a yarn or pnpm subdirectory that pins `packageManager`, each drafted command runs under the pinned version", with no exception. run: with the root pinned to yarn@1.22.22, `corepack pnpm@9.12.3 -C ui lint` and `pnpm -C ui lint` → both "This project is configured to use yarn" | user-delegated | intent |
| D-12 | The review session | It gets no grant for a check. Departs from the ticket's AC-2: it read "The build and review sessions are granted that command". run: `awk '/^review_allowlist\(\)/,/^}/' plugins/dev-pipeline/skills/run/run.sh \| grep -c checks_list` → 0, and its prompt says "Do not run the repo's test suites or checks" | user-delegated | intent |
| D-13 | Does the build session run the form | Yes, with no `run.sh` change. The probe used the scheduler's permission flags and a stub `corepack`. run: `cmd_grants 'corepack pnpm@9.12.3+sha512.<hex> -C ui test && corepack yarn@4.10.3 --cwd web test' xargs` → `Bash(corepack*)` and the exact later part. `claude -p --permission-mode acceptEdits --permission-prompts none` with these rules → both parts ran. With only the first part's rule, or only another script's rule → refused | codebase-derived | fact |
| D-14 | Do the commands run under the pin | Yes, from the repo root, with Corepack 0.34.0. run: `corepack pnpm@9.12.3 -C ui lint` → pnpm/9.12.3; `corepack yarn@4.10.3 --cwd web lint` → yarn/4.10.3; `pnpm@9.6.0+sha512.<its hash>` on an empty cache → pnpm/9.6.0; with a wrong hash → "Mismatch hashes" | codebase-derived | fact |
| D-15 | What Corepack does with a pin that is no exact version | It refuses it inside the directory too, so no version is pinned there. With the pins `pnpm@^9`, `pnpm@9` and `pnpm@latest`, each gave the same result. run: `cd ui && pnpm --version` → "expected a semver version" | codebase-derived | fact |
| D-16 | What a changed pin does | The old version runs, with no error. In the runs, `ui` pinned pnpm@11.12.0 and `web` pinned yarn@4.9.0. run: `corepack pnpm@9.12.3 -C ui lint; corepack yarn@4.10.3 --cwd web lint` → pnpm/9.12.3 and yarn/4.10.3, rc 0 each | codebase-derived | fact |
| D-17 | Does config-lint accept the proposed runner | Yes, with and without a hash. run: `bash plugins/dev-pipeline/tools/config-lint.sh <config with "corepack yarn@4.10.3 --cwd web test --reporter=json --outputFile={report} --bail=0 {files}">` → `config-lint: OK` | codebase-derived | fact |
| D-18 | Build order beside #1579 and #1580 | This ticket builds after both have merged. The build re-checks these points on main: how the `case "$PM"` branch quotes the directory (#1579); the `run` cases of `detect-selftest.sh`; the names and results of `t5_split` and `t5_call`; the list of commands that T5 reads; and T7 and `t6_js`, which #1579 edits. | user-delegated | intent |
| D-19 | Which commands T8 reads | `lint`, `typecheck`, `test`, `format`, each command of `lanes` and `extraLanes`, and each `testRunners[].command`, of the entry that the lane reads. A lane with its own `cwd` is skipped, as T5 skips it. T8 reads each part that `t5_call` accepts and that starts with `corepack <manager>@X.Y.Z`. It does not matter who wrote the command. A `corepack` call with no exact version, or in another shape, is not read and gets no line. T8 runs also with no root `package.json`. | user-delegated | intent |
| D-20 | What T8 prints | Inputs: `<repo-root> [<config-path>]`, as today. Outputs: one finding per directory, however many commands are stale. The id is `T8.stale-pin.<id>.<dir>` and the key is `commands.<id>`. The evidence names the directory's `package.json`, its pin, and each other version with the slots that hold it. A slot is named as T5 names it, or `testRunners.<i>`. The proposal gives the exact `corepack <pin>` text to write in those slots, with the pin as the manifest has it. There is no `value`, because several slots change. A directory that D-22 covers gives one `notEvaluated` line under the same id. Errors: exit 0 when it ran, exit 3 on a usage or IO error, as today. | user-delegated | intent |
| D-21 | When a command is stale | Its manager or its version differs from an exact pin. The `+` part is ignored: a hash that differs, or that only one side has, gives no finding, because the same version runs. When the pin names another manager, the proposal names the pin and says to write the command for that manager. It gives no exact text for those slots, because the options differ too. When one directory has both kinds, the proposal gives the exact text for the slots of the pinned manager and names the other slots apart. | user-delegated | intent |
| D-22 | A directory with nothing to compare | One `notEvaluated` line that gives the reason: `package.json` is not readable, it has no `packageManager`, or that pin is not an exact version. It is no finding, because a `corepack` command written by hand is valid there. | user-delegated | intent |
| D-23 | Does #1580's reader accept a pin with a `+sha…` part | Yes. `t5_call` cuts the manager word at the first `@`, and `t5_split` treats `+` as a plain character. It also reads the proposed `testRunners` commands, with their `{report}` and `{files}`. Checked on the branch of #1580, in bash 3.2 and 5.3. The configured `test` was `corepack yarn@4.10.3+sha512.<128 hex> --cwd web test && corepack pnpm@9.12.3 -C ui test`, and both scripts were `vitest`. run: `config-grill.sh . c.json` → `T5.watcher.app.test.web.test` and `T5.watcher.app.test.ui.test` | codebase-derived | fact |

Options weighed:

- D-1: (a) `corepack <pin>` — runs under the pin from the root and can be granted, and it copies the pin; (b) `(cd <dir> && …)` — reads the pin at run time, but a headless session refuses the group; (c) `cd <dir> && …` — reads the pin too, but breaks a join of two directories; (d) No new mechanism: today's command and the note (`detect.sh`, the `case "$PM"` branch) — the operator still edits each command by hand. The agent chose (a) because the ticket proposes it and it is the only form that both runs and is granted.
- D-2: (a) an exact version only — the same rule as Corepack's own; (b) any pin text — `pnpm@^9` picks a version that the repo does not pin, and odd text reaches a shell command. The agent chose (a) because Corepack refuses the other pins in the directory itself (D-15).
- D-3: (a) keep the hash — a long command, and Corepack checks the first download; (b) cut it — a short command that no longer holds the whole pin. The agent chose (a) because it is the ticket's `<pin>` and needs no extra step. Cutting it later is a small change.
- D-4: (a) today's command and a note — the operator sees the conflict; (b) the pinned manager — it overrides the lockfile rule of #1391, and `corepack pnpm@… --cwd web` fails; (c) say nothing — hides a repo mistake. The agent chose (a) because detection must not pick a side silently.
- D-5: (a) a reason for each case — one note, two wordings and three reasons; (b) No new mechanism: keep today's text (`detect.sh`, the `note` line) — it is false for the new form and without Corepack; (c) as (a), but with no note for any npm directory — a yarn or pnpm pin beside an npm lockfile is dropped in silence. The build chose (a), npm directories included, because the source line is the operator's only view of this choice.
- D-6: (a) warn in the config check, in this ticket — a small warning when the version in a command differs from the pin, and the ticket gets slightly bigger; (b) no check, as this record had it — the source line and the guide say it once, and a pin that changes later goes stale in silence. The operator chose (a) because they want the warning in this ticket. The calling session asked the question in a dialog and relayed the answer. The text of (a) is as shown there, and (b) is the earlier resolution of this row.
- D-7: (a) say that Corepack is needed — a machine without it fails loudly; (b) a fallback such as `command -v corepack && … \|\| …` — hides which version ran and complicates the grants. The agent chose (a) because a loud failure is better than a wrong version.
- D-8: (a) `run` changes with the commands — one start of the command for all readers; (b) No new mechanism: leave `run` as it is (`detect.sh`, `add_stack`) — the fails-without-the-change check runs under the wrong version. The agent chose (a) because #1392 defines `run` as the start of each command.
- D-9: (a) a check of its own on #1580's reader — one more variable in `t5_call`, and T5 keeps its results; (b) compare inside `t5_subdirs` — one loop less, but it gives a result per slot and never sees `testRunners`; (c) No new mechanism: the source line and the guide only — loses the warning of D-6. The agent chose (a) because the operator asked for the warning, and one reader must serve both checks.
- D-10: (a) one more skip variable — one line, in the style of the file; (b) No new mechanism: a PATH with no `corepack` (`detect-selftest.sh`, the `STUBS` directory) — `git` and `jq` can sit in the same directory as `corepack`, so each machine needs another list. The agent chose (a) because the result must not depend on the machine.
- D-11: (a) no special case — the first run fails with Corepack's own message; (b) keep today's command there — it fails too, for one more rule; (c) set `COREPACK_ENABLE_STRICT=0` in the command — it adds a leading assignment to each command for a rare layout. The agent chose (a) because no option without extra mechanism makes it run.
- D-12: (a) build session only — the criterion agrees with the scheduler; (b) grant checks to the review — it contradicts the review prompt. The agent chose (a) because the scheduler runs the checks itself.
- D-18: (a) after both — one build on settled code; (b) before #1580 — this ticket then has to write the reader that #1580 has; (c) beside #1579 — both edit `detect.sh` and the grill, and conflict. The agent chose (a) because D-9 needs the reader of #1580.
- D-19: (a) the commands of T5 and `testRunners` — each place where onboard writes the pin; (b) the four check slots only — a stale test runner goes unseen; (c) only commands that onboard drafted — nothing in the config marks them. The agent chose (a) because D-8 puts the pin in `testRunners` too.
- D-20: (a) one finding per directory — one changed pin gives one doctor warning; (b) one per slot — up to five warnings for one change; (c) a `value` with the new `commands` entry — onboard could write it, but it would rewrite commands that the operator edited. The agent chose (a) because the operator has one thing to fix.
- D-21: (a) compare manager and version — a hash added later gives no noise; (b) compare the whole text — a warning when nothing different runs. The agent chose (a) because the warning is about the version that runs.
- D-22: (a) one note — the operator can see that the copy is not checked; (b) a finding — a permanent warning on a valid command; (c) nothing — a removed pin leaves no trace. The agent chose (a) because the grill reports what it did not evaluate.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: with a stub `corepack`, a pnpm `ui/` and a yarn `web/` that pin exact versions, one of them with a hash and one with a script that rewrites files, give the exact `corepack <pin> -C ui` and `corepack <pin> --cwd web` text in each drafted command and in `run`. A shell that runs a drafted command passes the pin, the directory and the script to the stub. The source says that Corepack is needed and that the command must change with the pin. The grill's proposed `testRunners` command for a pinned vitest directory starts with the same text.
AC-2: two pinned directories, and a Maven or Gradle build beside one, give one joined command whose parts are each a plain `corepack <pin> …` call, compared as exact text: no parentheses, no `cd` and no leading `NAME=value`, which is the form that the build's grants cover (D-13)
AC-3: with a stub `corepack`, an npm directory that pins npm, and a yarn and a pnpm directory with no pin, give today's commands, `run` and sources
AC-4: a pinned yarn or pnpm directory gives today's command and `run` in each of these cases, and its source names the pin and the reason: Corepack is skipped, the pin is a range, the pin has no version, and `yarn.lock` is beside a pnpm pin. With Corepack skipped and `yarn.lock` beside a pnpm pin, the reason is the other manager. An npm directory that pins yarn or pnpm keeps its npm command and `run`, and its source names the pin and the other manager
AC-5: with `web/` pinned to yarn@4.11.0, stale `corepack yarn@4.10.3 --cwd web …` calls in a check slot, in the second part of a joined command, in a lane, in an extra lane and in a `testRunners` command give one `T8.stale-pin.app.web` finding. Its evidence names the pin and each slot, and its proposal holds the exact `corepack` text with the new pin. Two stale directories give two findings. A pin that is now pnpm gives a finding that says to write the command for pnpm. The key is `commands.app` and there is no `value`
AC-6: these give no T8 finding: the commands and the test runner that onboarding drafts for the present pin, the same version with a hash on one side only or with two hashes, a `corepack yarn --cwd web` call with no version, and a lane with its own `cwd`. A directory whose manifest is absent, does not parse, has no pin or has a range gives one note with the reason. The T5 results for the same commands stay as they are

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `detect.sh`, read by onboard and the grill | contract (D-8) |
| S-2 | The source line on onboard's review screen | decided (D-5) |
| S-3 | The grill's `testRunners` proposal | decided (D-9) |
| S-4 | The Corepack sentences in `docs/onboarding.md` | decided (D-5) |
| S-5 | The provenance sentence in the onboard skill's `stacks` bullet | decided (D-5) |
| S-6 | A check on a machine without Corepack | decided (D-7) |
| S-7 | The grill's watch-mode check on the new form | out-of-scope — #1580 reads that form. |
| S-9 | The JSON of `config-grill.sh`, read by onboard and doctor | contract (D-20) |
| S-10 | The warning for a stale pin, in onboard and doctor | decided (D-20) |
| S-11 | The note for a directory with nothing to compare | decided (D-22) |
| S-12 | `doctor.sh` | out-of-scope — it prints each finding and note already. |
| S-8 | The commented install hint of the onboard skill | out-of-scope — it runs in the directory, where Corepack reads the pin. |

## Checks

- `bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`

## Intake steps

Requirements: the ticket body, amended by intake. AC-1 and AC-2 are more exact, and AC-4 to AC-6 are new. spec-reviewer: needs a small revision, 1 blocker and 6 warnings. D-2, D-4, D-5, D-7, D-8, D-10, D-12 and D-18 settle them. The operator was not present, so each choice is delegated, except D-6. The operator answered D-6 later, in a dialog of the calling session, and the record was amended. The probe found no blocking guess-point. Its 2 minor ones, both on the text of the source line, are settled in D-3 and D-5. A second probe on the amended record found 1 minor guess-point, which D-21 settles.

Split: not triggered. One deliverable. The register holds 17 choices. They shape one branch in `detect.sh` and one check in the grill that needs the form of that branch.

Explore: done. Read `detect.sh`, its suite, T5 and T6 of the grill, the onboard skill, the onboarding guide, `cmd_grants` and both allowlists. Ran the package managers through Corepack on scratch repos, and the grants in headless sessions. For the amendment, read the diff of #1580 (`gh pr diff 1583`) and ran its grill. D-18 lists what the build re-checks. PR #1573 and PR #1570 edit `run.sh`, which this ticket does not touch.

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
