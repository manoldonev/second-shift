# Decision record — #1580 The config grill gives no warning for a watch-mode script in a subdirectory

Receipt: v6

## Summary

T5 of `config-grill.sh` also reads the scripts that a configured command calls in a subdirectory. It reads `npm --prefix`, `yarn --cwd` and `pnpm -C` calls, alone or joined with `&&`, with or without `corepack`. It gives the watch-mode and missing-script results against the `package.json` of that directory. The findings for root scripts stay as they are.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which calls count as a subdirectory call | `npm --prefix <dir> [run] <s>`, `yarn --cwd <dir> [run] <s>` and `pnpm -C <dir> [run] <s>`, with the option directly after the manager. A `corepack` word before the manager, and an `@<version>` on the manager, are skipped. Every other spelling keeps the present result. | user-delegated | intent |
| D-2 | How the words of a command are read | Double quotes, single quotes and a backslash before a space each keep the space in the word. The command is never evaluated. `<dir>` is a relative path below the root. `.`, `..` in the path, an absolute path, `~`, `$`, a backquote or a glob character is not a subdirectory call. A `./` before `<dir>` and a `/` after it are dropped. | user-delegated | intent |
| D-3 | Which commands are split into parts | T5 splits at `&&` outside quotes. A command with a part that starts with `cd` or `pushd` is not split. Neither is one with `;`, a pipe, a single `&`, `<`, `>`, a parenthesis, a backquote, `$(` or a line break outside quotes. Neither is a command of a `lanes[]` entry that sets a `cwd` other than `.`. Each keeps the present result in full, because the working directory or the exit is not known. Departs from AC-2: the original ticket gave no exception for a command joined with `&&`. | user-delegated | intent |
| D-4 | What the root check does in a command with a subdirectory call | It reads the first part only, as now. Its findings keep their id, key and text, and quote the full command. A root script in a later part stays unread, as now, and D-6 names it. A command with no subdirectory call gives the same output as now, notes included. | user-delegated | intent |
| D-5 | Result ids and shape in the grill's JSON | One result for each different pair of directory and script in a slot. When the pair is called twice with different arguments, a watcher call wins. Inputs: the root path (required), the config path (optional), both as now. Outputs: findings `T5.watcher.<repo>.<slot>.<dir>.<script>` and `T5.missing-script.<repo>.<slot>.<dir>.<script>`, and notes `T5.<repo>.<slot>.<dir>.<script>`. The `key` stays `commands.<repo>.<slot>`. The evidence quotes the call and names `<dir>/package.json`. No finding has a `value`. Errors: exit 0 when it ran and exit 3 on a usage or read error, as now. | user-delegated | intent |
| D-6 | Parts that no check read | With a readable root `package.json`, a command with a subdirectory call gives at most one note `T5.<repo>.<slot>`. It quotes each part that neither check read, such as a Maven or Gradle call, a later root script, or a call with an option in place of the script. When every part was read, there is no such note. | user-delegated | intent |
| D-7 | The note when there is no readable root `package.json` | The one note `T5.<repo>` stays. When at least one script was looked up in a readable subdirectory `package.json`, it says that only the scripts called in a subdirectory were checked. Otherwise its text does not change. No D-6 note is given, because this note covers the other parts. Departs from AC-8: the first text of AC-8 named the other parts in every repo. Departs from AC-9: its first text kept the present note only for a config that calls no subdirectory script. | user-delegated | intent |
| D-8 | A script that the subdirectory does not have | `npm` and `pnpm` with `run` give a missing-script finding. `yarn` with `run` gives a note, because Yarn also runs an installed binary that way. A call without `run` gives a note that it is ambiguous. Departs from the ticket's Proposal: the original text applied the present missing-script check to all three managers. | user-delegated | intent |
| D-9 | A directory with no readable `package.json` | A note that names `<dir>/package.json`, never a finding. The build can create the directory, and a false finding is the worse error in T5. | user-delegated | intent |
| D-10 | Arguments that the call adds to the script | The watch check reads the script body followed by the call's own arguments. For `npm`, a word that starts with `-` counts only after `--`, and every other word counts. So `npm --prefix frontend run test -- --run` and `npm --prefix frontend run test run` on `vitest` give no finding. A first `--` is dropped, except for `pnpm run <s>` and the shorthand `pnpm <s>` of a script other than `test`: pnpm passes that `--` to the script. Words after a `--` that reaches the script do not count, so `pnpm -C frontend run test -- --run` on `vitest` gives a watcher finding. A `--watch` or `--watchAll` that is last set to off (`=false`, a separate `false`, or `--no-`) is off, in the body or in the arguments. Yarn 2 and later can pass the first `--` on too. The check reads every Yarn as Yarn 1, so a watcher there is missed. The root check does none of this, and stays so. Changed in build: npm also passes positional words without `--` (docs.npmjs.com, `npm run`: "Any positional arguments are passed to the specified script."), the source of pnpm 9.6.0 keeps the `--` after `run <s>`, and the review showed a false finding on `--watch=false`. | user-delegated | intent |
| D-11 | The doubled backslash from `@tsv` | The subdirectory check and its messages use the command as the config holds it. The text of the root findings keeps the present form, so that AC-4 holds to the letter. | user-delegated | intent |
| D-12 | Where a Yarn `run` finds its target | Yarn also runs an installed binary. npm and pnpm refuse it. The scratch repo held `binonly` in `node_modules/.bin` only. run: `for c in 'yarn --cwd frontend' 'npm --prefix frontend' 'pnpm -C frontend'; do $c run binonly; done` → Yarn 1.22.21 runs it, npm 11.6.1 fails, pnpm 11.12.0 prints ERR_PNPM_NO_SCRIPT | codebase-derived | fact |
| D-13 | How arguments reach the script | npm forwards only what follows `--`. Yarn and pnpm forward all. run: `npm --prefix frontend run test --run; npm --prefix frontend run test -- --run; yarn --cwd frontend run test --run; pnpm -C frontend run test --run` → the first call forwards nothing, the other three forward `--run` | codebase-derived | fact |
| D-14 | What T5 gives today for a mixed command | The root finding, which quotes the full command, and nothing for the subdirectory. A backslash in a command is doubled in the text. run: `config-grill.sh <scratch repo with yarn test && npm --prefix frontend run test>` → `T5.watcher.app.test` only | codebase-derived | fact |
| D-15 | `SCRIPTS` has a second reader | T6 reads an empty `SCRIPTS` as "no root manifest". So the subdirectory check does not store its scripts there. run: `grep -c 'if \[\[ -z "$SCRIPTS" \]\]' plugins/second-shift/skills/onboard/tools/config-grill.sh` → 2, one in T5 and one in T6 | codebase-derived | fact |
| D-16 | Emitted text and the oracle of the selftest | The oracle reads each `add_finding` and `add_noteval` statement and single-line assignments. So new text stays in those places. run: `grep -c 'SINK_RE=' plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh` → 1 | codebase-derived | fact |
| D-18 | The directory a lane command runs in | A `lanes[]` command runs in the lane's `cwd`. The other slots run at the root. run: `grep -c '"cd " + ($d' plugins/dev-pipeline/skills/run/run.sh` → 1, in `setup_lanes`, and T5 does not read `cwd` | codebase-derived | fact |
| D-17 | Acceptance criteria | AC-5 to AC-9 are added to the ticket, and AC-2, AC-3 and the Proposal are amended. They state rows D-1 to D-10, so that the test-first plan covers them. | user-delegated | intent |

Options weighed:

- D-1: (a) the three forms and their `corepack` spelling — one word to skip, and the pinned form that onboarding is about to draft is read; (b) the three forms only — the gap opens again when that form ships; (c) every spelling the managers accept — more parsing for commands that onboarding does not draft. No new mechanism: in the question text — loses AC-1. The agent chose (a) because it covers what onboarding drafts now and next.
- D-2: (a) read quotes and backslashes, and refuse a path that the shell would expand — a small word reader; (b) split on spaces as the root check does — a directory with a space is read wrongly; (c) `eval` — runs text from the config. The agent chose (a) because onboarding drafts both spellings of a space.
- D-3: (a) leave a command with `cd`, another operator or a lane `cwd` unread — a watcher there is missed; (b) split every command at `&&` — `cd app && npm --prefix web run test` is read against the wrong directory. The agent chose (a) because T5 prefers a missed warning to a false one.
- D-4: (a) first part only, as now — a root watcher in a later part is named as not read; (b) check root scripts in every part — new root findings, against AC-4. The agent chose (a) because AC-4 fixes it. The gap is reported to the operator.
- D-5: (a) directory and script in the id — ids are longer; (b) the present slot id for each result — two results of one slot look the same; (c) one finding that lists all calls — one proposal has to fix several files. The agent chose (a) because T6 already puts the directory in its ids.
- D-6: (a) one note for each slot — doctor prints as many lines as today; (b) one note for each part — doctor stops after ten notes and could hide others; (c) no note — a part that nobody read looks checked. The agent chose (a) because it hides nothing and adds no line.
- D-7: (a) change the text only when a subdirectory script was checked — two texts; (b) drop the note then — the other commands look checked; (c) keep the text — it says that no command was checked, which is false. The agent chose (a) because it is true in both cases.
- D-8: (a) a note for Yarn — a typo in a Yarn script name is a note only; (b) the present rule for all — a false finding on `yarn --cwd web run eslint`. The agent chose (a) because D-12 shows that the call is valid.
- D-9: (a) a note — a wrong directory name gives no warning; (b) a finding — false when a build step creates the directory. The agent chose (a) because it is the cheaper error.
- D-10: (a) read the arguments as each manager passes them on, positional words, a kept `--` and settings that turn watch mode off included — one more input to the check; (b) read the body only, as at the root — a false finding on a call that runs once; (c) for npm, read only what follows `--` — a false finding on `npm --prefix frontend run test run`; (d) drop the first `--` for every manager — a missed watcher on `pnpm -C frontend run test -- --run`. The build chose (a) because AC-3 says that a call whose own arguments make it run once gives no finding, and AC-1 needs one for a call that still watches.
- D-11: (a) correct the text only for the new check — root messages still double a backslash; (b) correct it everywhere — the text of some root findings changes. The agent chose (a) because AC-4 says that they do not change.
- D-17: (a) amend the ticket — the review grades the ticket's text; (b) keep the rules in this record only — the test-first plan misses them. The agent chose (a) because the plan covers criteria only.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: with `"test": "vitest"` in `frontend/package.json`, the npm, yarn and pnpm forms each give a watcher finding that names `frontend/package.json`. So does the test command that `detect.sh` drafts for a frontend of each manager.
AC-2: `./mvnw -B -ntp test && npm --prefix frontend run test` gives the same watcher finding. So does a call in the first of two parts.
AC-3: a subdirectory script `vitest run` gives no finding. A `vitest` script called with `-- --run` gives none either.
AC-4: `yarn test && npm --prefix frontend run test` with two watchers gives the finding `T5.watcher.app.test` with its present text, and one more for `frontend`. The present T5 cases pass unchanged.
AC-5: `corepack yarn@1.22.19 --cwd frontend test`, `corepack pnpm@9.0.0 -C frontend test`, `npm --prefix "my app" run test` and `npm --prefix my\ app run test` each give a watcher finding that names the right `package.json`.
AC-6: a missing script gives a missing-script finding that names `frontend/package.json` for npm and pnpm with `run`. Yarn with `run`, a call without `run`, and a directory with no `package.json` or a broken one each give a note and no finding.
AC-7: `cd app && npm --prefix frontend run test`, calls joined with `;` or a pipe, a call with a redirect, and a call in a `lanes[]` entry with a `cwd` give no subdirectory finding. Each gives the same T5 result as before.
AC-8: `npm --prefix admin run test && yarn --cwd web test` with two watchers gives two findings with different ids. Two scripts of one directory do too. With a root `package.json`, a Maven part beside a call is quoted in one note.
AC-9: with no root `package.json`, a checked subdirectory script gives its finding, and the note says that only scripts called in a subdirectory were checked. `pytest` alone keeps the present note. So does a call into a directory with no readable `package.json`.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The grill's JSON, read by onboard and doctor | contract (D-5) |
| S-2 | Note for parts that no check read | decided (D-6) |
| S-3 | Note when there is no root `package.json` | decided (D-7) |
| S-4 | Note for a missing script or manifest | decided (D-8) |
| S-5 | Doctor's lines for findings and notes | out-of-scope — doctor prints each id and text as it gets them. |
| S-6 | The commands that `detect.sh` drafts | out-of-scope — other tickets change them, and D-1 and D-2 read both spellings. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`

## Intake steps

Requirements: the ticket body, with five criteria that intake added. spec-reviewer: needs revision, 1 blocker and 3 warnings. The Interview closed all 4 from the code and from runs on a scratch repo. The probe found 3 guess-points and 2 unmarked departures. D-3, D-5, D-7 and D-18 now settle them. The operator was not present, so each choice is delegated.

Split: not triggered. One check in one script, with its selftest.

Explore: done. Read T5, T6 and T7 of the grill, its selftest, the drafting code in `detect.sh`, the doctor call site and the onboard skill. Ran the grill and the three package managers on a scratch repo.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none. Every criterion can be tested before the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
