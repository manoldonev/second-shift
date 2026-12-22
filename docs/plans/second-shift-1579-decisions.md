# Decision record — #1579 run.sh cuts the grant of a check whose path holds a space

Receipt: v6

## Summary

`run.sh` grants a check by its first word, and it cuts that word at a quoted or escaped space. This ticket makes the word rule read quotes and escapes. Onboarding then drafts a path that holds a space in double quotes, because a headless session refuses a backslash before a space.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What `first_word` returns | The program word as typed, quotes included. A space inside double quotes, inside single quotes or after a backslash does not end the word. `"my api/gradlew" -p "my api" test` gives `"my api/gradlew"`. A word that starts with a quote is never a `NAME=value` word. An unclosed quote gives today's result. | user-delegated | intent |
| D-2 | `NAME=value` words | `first_word` skips `NAME="a b"` as one word, so `A="x y" ./gradlew test` gives `./gradlew`. `env_led` uses the same word rule: `CI=1 "my api/gradlew" test` gives `CI=1 "my api/gradlew"`, and `A="x y" ./gradlew test` gives `A="x y" ./gradlew`. The other rules of `env_led` stay: the build alone gets it, and a match with `,` `(` `)` `*` or `{` gives nothing. Departs from the ticket's Proposal: it named `first_word` only, and the row adds `env_led`. | user-delegated | intent |
| D-3 | Which grants stay as they are | Every grant of a command stays byte-identical when its leading `NAME=value` words and its program hold no quoted or escaped space. A quoted space in a later argument changes nothing. Departs from AC-2: it read "the grants of commands with no escaped space do not change", which also froze the double-quoted command of AC-1. | user-delegated | intent |
| D-4 | A configured check that has the backslash form | It is granted by its whole escaped path. `run.sh` does not rewrite it and does not warn. The session still refuses the command (D-9), and the scheduler still runs it. The operator changes the quotes in the config. | user-delegated | intent |
| D-5 | How onboarding writes a directory name | A name that `printf %q` leaves unchanged stays bare. A name that holds `$`, a backquote, `"`, `\` or a control character keeps the `%q` form, as today. Every other name goes in double quotes, with nothing escaped inside them. `!` is in this group. The quotes go around the whole path word: `"my api/gradlew" -p "my api"`, `-f "my server/pom.xml"`, `npm --prefix "my app" run`. | user-delegated | intent |
| D-6 | The grill's own escaped path | The `cd <dir> && npx <runner>` command of `t6_js` takes the same form. It takes the quoted name out of the stack's `run`, which is `npm --prefix <dir> run` there. So the quoting rule lives in `detect.sh` alone. No session runs this command (D-10). It changes because AC-3 covers each command that onboarding drafts. | user-delegated | intent |
| D-7 | The `run` field of `stacks` | Inputs: `[repo-root]`, optional, as today. Outputs: `run` and the drafted commands use the form of D-5. `dir`, `source` and all other fields keep the plain name. Errors: exit 3 on a bad directory or outside a git repo, as today. | user-delegated | intent |
| D-8 | What stays out | A name that holds `;`, `\|` or `&&` is still split there, because `cmd_grants` splits a command without reading quotes. The rules for later commands of a chain do not change, except where they call `first_word`. | user-delegated | intent |
| D-9 | What a headless session accepts | It runs `"my api/chk" -p "my api" test` under `Bash("my api/chk"*)`. It refuses `my\ api/chk`, `my\$api/chk`, `"my \$api/chk"` and `"my \\api/chk"`, each under a rule with its own text. It accepts `!`, `&`, `'`, a comma, parentheses, `\"` and an escaped backquote inside double quotes. It refuses an `A="x y"` command under a rule that names the program alone, and runs it under the rule with the leading words. 28 command and rule pairs were tried, with Haiku. run: `claude -p --allowedTools 'Bash("my api/chk"*)'` → `ran:my api/chk -p my api test` | codebase-derived | fact |
| D-10 | Which drafted commands a session runs | The grants come from `checks_list all` and the render command. That list holds `lint`, `typecheck`, `test`, `format`, `extraLanes` and the record's checks. The `testRunners` commands are not in it, so only the scheduler runs what the grill drafts. run: `grep -n 'cmd_grants "' plugins/dev-pipeline/skills/run/run.sh` → the loop over `checks_list all` and two `$RENDER_CMD` lines | codebase-derived | fact |
| D-11 | Existing configs | No release drafts the backslash form, so there is no migration. run: `git show v19.16.0:plugins/second-shift/skills/onboard/tools/detect.sh \| grep -c '%q'` → 0 | codebase-derived | fact |
| D-12 | bash 3.2 | One regular expression held in a variable reads such a word with `[[ =~ ]]` in bash 3.2 and 5.3. A scratch `first_word` was compared with today's on 13 commands with no quoted space in the leading words, in both versions. run: `cmp <old cmd_grants output> <new cmd_grants output>` → no difference, and `"my api/gradlew"` comes back whole | codebase-derived | fact |
| D-13 | The grill's JVM check (T7) and a quoted wrapper path | Its test for a Maven or Gradle call also accepts a closing quote after `mvnw`, `mvn`, `gradlew` or `gradle`. Without this, the new form gives a false "no check calls Maven or Gradle" finding. The rest of T7 stays. run: `config-grill.sh` on a Gradle build in `my api` → no finding for `my\ api/gradlew -p my\ api test`, and `T7.jvm-build.r` for `"my api/gradlew" -p "my api" test` | user-delegated | intent |

Options weighed:

- D-1: (a) read quotes and escapes in the word — the grant names one program; it costs one expression in `run.sh`; (b) No new mechanism: keep the cut word, as `Bash("my*)` also lets the session run the command — loses the ticket's outcome, because the rule then covers each path that starts with `my`; (c) normalize the word to the double-quoted form — the rule no longer has the typed text that the session matches. The agent chose (a) because the ticket asks for the whole path and the typed text is what the session matches.
- D-2: (a) fix `first_word` and `env_led` — both rules of one check name the program; (b) fix `first_word` only — the rule that a check led by `NAME=value` needs stays cut. The agent chose (a) because the session needs the second rule when the value holds a space (D-9).
- D-3: (a) freeze each command with no quoted or escaped space in its leading words — consumers keep their grants; (b) freeze only the commands of the present cases — a silent change can pass. The agent chose (a) because it is checkable on any command.
- D-4: (a) grant the whole escaped path, with no rewrite — costs nothing, and the session still refuses it; (b) `run.sh` rewrites the command for the session — the prompt and the scheduler then hold two forms; (c) config-lint warns — a new check for a form that no release drafts. The agent chose (a) because D-11 shows no such config from a release.
- D-5: (a) double quotes, and `%q` for the names that they do not protect — the shell is right for every name, and a session still refuses the rare second group; (b) double quotes with a backslash before those four characters — a session then runs a name with a space and a `"` or a backquote, but still refuses `\$` and `\\` (D-9); (c) No new mechanism: `%q` for all (`detect.sh`) — the session refuses each name with a space. The agent chose (a) because (b) gains only names with a `"` or a backquote, and (a) keeps today's output for all four.
- D-6: (a) take the quoted name from `run` — one place holds the rule; (b) a copy of the quoting function in the grill — two copies to keep the same; (c) keep `%q` there — it works, but the config then has two forms and AC-3 is met in part. The agent chose (a) because it adds no code to keep the same.
- D-7: (a) `run` takes the form of the drafted commands — the grill's Maven, Gradle and script commands follow with no change; (b) keep `run` escaped — the grill drafts the old form. The agent chose (a) because the field states that it is written as the drafted commands are.
- D-8: (a) leave the split alone — a name with `;` stays broken, as today; (b) read quotes in the split too — a larger change to each grant for a rare name. The agent chose (a) because no failure was seen.
- D-13: (a) accept a closing quote in T7's expression — one character class; (b) No new mechanism: leave T7 (`config-grill.sh`) — onboarding then reports its own draft as a missing backend check. The agent chose (a) because the change of form causes the false finding.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: a run whose config has `"my api/gradlew" -p "my api" test` grants the build `Bash("my api/gradlew"*)`. `"my api/gradlew" -p "my api" build` is granted, and `"my other/tool" x` is not
AC-2: a run whose config has `A="x y" ./gradlew test` grants `Bash(./gradlew*)` and has no rule that starts with `y"`. The rules of `./mvnw …`, `SKIP_STRESS=1 bash …` and `bash -c "a b"` checks are compared as exact text with today's
AC-3: for `my api` (Gradle), `my server` (Maven) and `my app` (npm, yarn, pnpm), the drafted commands and `run` hold the double-quoted path and no backslash, and a shell passes the directory as one word. The grill's direct `npx` command holds `cd "my app"`. A directory with `$` in its name still reaches the program as one unexpanded word
AC-4: a run whose config has `CI=1 "my api/gradlew" test` grants the build `Bash(CI=1 "my api/gradlew"*)`
AC-5: a config whose `test` is `"my api/gradlew" -p "my api" test`, in a repo with that Gradle build, gets no T7 finding. The same holds for `"my server/mvnw"`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The JSON of `detect.sh`, read by onboard and the grill | contract (D-7) |
| S-2 | The grill's `testRunners` command on onboard's review screen | decided (D-6) |
| S-3 | The `--allowedTools` text of the build session | decided (D-1) |
| S-4 | The rule for a check led by `NAME=value` | decided (D-2) |
| S-5 | The grill's T7 finding | decided (D-13) |
| S-6 | A configured check in the backslash form | decided (D-4) |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`

## Intake steps

Requirements: the ticket body, amended by intake. AC-2 and AC-3 are more exact, and AC-4 and AC-5 are new. spec-reviewer: close to ready, no blockers, 5 warnings. D-2, D-3, D-4, D-5 and D-6 settle them. The operator was not present, so each choice is delegated. The probe found 1 guess-point, the T7 check, and D-13 settles it. It reported all criteria as covered.

Split: not triggered. One deliverable, 9 choices that shape one word rule and one quoting rule.

Explore: done. Read `first_word`, `env_led`, `xargs_runs`, `cmd_grants` and their callers, both onboarding tools and the three suites. Ran 28 command and rule pairs in headless sessions, and a scratch word rule in two bash versions. #1578 edits the same `detect.sh` branch and builds after this ticket: it must use the quoted name. #1580 must read the double-quoted form. PR #1573 also edits `run-claim-selftest.sh`, so the build re-checks for a conflict there.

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
