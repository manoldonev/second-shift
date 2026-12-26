# Decision record — #1762 Drop the checks on our own bash and prose that only ever caught test code

Receipt: v8

## Summary

Four checks of this repo's own text go or get small. The fail-open lint, the eval model-name lint and the workflow permission rules go. The ticket-id check reads only the lines that a branch adds. The lockstep checker keeps a plain comparison. About 2,200 lines go and about 200 come. No consumer sees a change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The six items under the ticket's "What goes" go. The checks under "What stays" stay. Nothing beyond what the ticket names replaces them. | user-answered | intent |
| D-2 | The interface of the ticket-id check | `scripts/check-no-archeology.sh` keeps its path. Inputs: one base ref (optional, default `origin/main`). Outputs: one `file:line: text` line for each added line with an id, then what to do about it. Errors: exit 0 when no added line carries an id, and also when no line was added. Exit 1 when one does. Exit 2 when the base or the diff cannot be read. `--list`, the repo-root argument and `scripts/no-archeology-baseline.tsv` go. | user-delegated | intent |
| D-3 | Which files the ticket-id check reads | The same kinds of file as today, so `docs/plans/` stays unread. It skips `*-selftest.sh`, `*-selftest.mjs`, `*-selftest-lib.sh`, and each directory named `tests`, `evals`, `examples`, `fixtures` or `*-fixtures`. The patterns for an id stay as they are. | user-delegated | intent |
| D-4 | An example id on an added line | It goes red like any other id. The author writes a placeholder such as `AC-n` or `D-n`. There is no exempt shape, no skip mark and no exempt file. The header of the script follows this too, because its own lines are added lines. | user-delegated | intent |
| D-5 | Where the ticket-id check runs | In CI it is a step of the `pr-gates` job, with `origin/$BASE_REF` from the environment, as the two steps there do. Its step in the `lint` job goes. `commands.lint` keeps `bash scripts/check-no-archeology.sh` with no argument. | user-delegated | intent |
| D-6 | How the first run of this ticket gets past the old lint command | The launch passes a config copy whose lint command has no fail-open lint. `run.sh` reads the config once, from the main checkout, so the branch's own edit does not reach its checks. run: `grep -n 'CONFIG="${SECOND_SHIFT_CONFIG' plugins/dev-pipeline/skills/run/run.sh` → 258: the environment variable wins over the main checkout's file. The branch still edits the committed config. | codebase-derived | fact |
| D-7 | What the lockstep checker still refuses | Two blocks under one name that differ after runs of whitespace become one space. A name with one site. A BEGIN with no matching END, and an END with no matching BEGIN. A tree with no marker at all. Everything after `LOCKSTEP-BEGIN` is the name, so an old relation word makes a name with one site. The check for an empty block goes. The exit code stays the number of failures. | user-delegated | intent |
| D-8 | Relation words in live markers | None is in use, so no marker changes. run: `git grep -cE 'LOCKSTEP-BEGIN [a-z0-9-]+ (superset\|subset\|verbatim)' -- plugins .github` → no output. A 54-line trial of the new checker passes the same 21 names on main as today's script. | codebase-derived | fact |
| D-9 | What goes from `check-workflows-selftest.sh` | `PERMISSION_RULES`, `permission_problems`, the loop over the workflows that calls it, `expect_problems` with its sample workflows, the `SAMPLE` file, and the header text about permissions. The parse of each workflow and template, the SHA pin check on templates, `workflow_json` and the cases that run workflow steps stay. The case that only one nightly job can write also stays. | user-delegated | intent |
| D-10 | Which assertions go from `committed-config-selftest.sh` | No `tracker.bot` in the config. No `tracker.bot` in the schema. No `run` or `paths.runtimeData` in the schema. `renames` does not name `audit-toolkit`. The stub case for the fail-open lint. The stub cases for `shellcheck` and the ticket-id check stay, with two stubs. The header loses its text about `tracker.bot`. | user-delegated | intent |
| D-11 | Facts behind two of those cuts | A `tracker.bot` in the config still goes red, through `config-lint`. run: `grep -n 'has("bot")' plugins/dev-pipeline/tools/config-lint.sh` → 129. That audit-toolkit is listed is still held by the comparison of the marketplace list with the directories under `plugins/`. run: `grep -c 'lists exactly the directories' scripts/committed-config-selftest.sh` → 1 | codebase-derived | fact |
| D-12 | The line that replaces the fail-open lint | One line in `.claude/skills/writing-tests/SKILL.md`: capture a command's output before `grep -q`, because in a pipe a dead command reads as "no match". | user-answered | intent |
| D-13 | Text that names what goes | The build corrects each place outside the subfolders of `.claude/`. `CLAUDE.md` says what the ticket-id check reads and loses the baseline. `docs/testing.md` loses "What survives as a register" and the relation text. `docs/pipeline-manifesto.md` loses its pointer to that section. The comments in `ci.yml` follow. In `code-review-bench-eval`, `README.md` and `check-data.sh` lose the script's name, and the grep in `check-data.sh` stays. | user-delegated | intent |
| D-14 | Which tests stay or come | For the ticket-id check: an id added to a script and to a doc goes red. An old id in the same file and in another file stays green. An id added to a selftest, a fixture or an eval stays green. A base that cannot be read exits 2. For the lockstep checker: the real tree, drift, a third site, one site, an unclosed marker, `docs/plans/` and an ignored copy. Every other case of the two suites goes. | user-delegated | intent |
| D-15 | The size of the two scripts | The ticket-id check is about 40 lines and the lockstep checker about 60, comments included. The build stops and says so when one needs more than 80. | user-delegated | intent |
| D-17 | Edits in a subfolder of `.claude/` | The session that launches the run makes both by hand, as one commit after the build's first push. They are the line of D-12 and the bullet that goes from `.claude/second-shift/review-context.md`. A build cannot write there. The build leaves both files alone, names them in the PR body, and edits `.claude/second-shift.config.json` itself. | user-delegated | intent |
| D-16 | The title of the pull request | `chore: drop the checks on our own bash and prose that only caught test code`. It is not breaking, because nothing that a consumer runs changes. Two eval files under `plugins/` change, so a commit carries `Changelog: none`. There is no migration note. | user-delegated | intent |

Options weighed:

- D-1: (a) remove the six items as listed — fewer checks to feed, and a few shapes are no longer refused; (b) keep them — each red costs a round, and every line they named was in test code. The operator (user-answered) chose (a) because the study found no catch in shipped code. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) the base is optional with a default — the old and the new script both run from the same lint command, so an older open branch stays green; (b) the base is required — the lint command changes, and an older branch reads the ref as a repo root and goes red. The agent (user-delegated) chose (a) because a branch in flight then needs nothing.
- D-3: (a) today's kinds of file, less tests, fixtures and evals — no new kind to clean up; (b) every text file — each lane pull request goes red on its own record in `docs/plans/`. The agent (user-delegated) chose (a) because the ticket names scripts and docs, and the records are neither.
- D-4: (a) every id is red and an example uses a placeholder — an edit to one of about 35 present example lines must reword it; (b) keep the exempt record shapes — the parser stays, and it does not cover most of those lines; (c) a skip mark — a new escape to police. The agent (user-delegated) chose (a) because the ticket asks for a plain check of added lines. On the last 87 merged pull requests, two example edits and one real id would have gone red.
- D-5: (a) the `pr-gates` job — it already has the base and a full clone, and does not run on a push to main; (b) the `lint` job — the base name is empty on a push, which needs a condition. The agent (user-delegated) chose (a) because it needs no condition.
- D-7: (a) two rules for a marker, the whole rest of the line as the name — a mistyped marker still goes red; (b) keep a separate message for each malformed marker — about 40 more lines. The agent (user-delegated) chose (a) because the ticket keeps the group of one and the unclosed marker, and those two cover the rest.
- D-9: (a) the rule set and its samples go, and the nightly case stays — one assertion guards the one workflow that files issues; (b) the nightly case goes too — one line less, and a wider token there is seen only by a reviewer. The agent (user-delegated) chose (a) because the ticket names the rules, and that case is part of the nightly report cases.
- D-10: (a) keep the two stub cases that still have a linter — six lines that show that a red linter reds the lane's lint command; (b) drop all stub cases — nothing then shows that the command stops on a red. The agent (user-delegated) chose (a) because those two are not about something that is gone.
- D-12: (a) one line in the skill — a new pipe into `grep -q` in a shipped script is seen by a reviewer or not at all; (b) keep a small lint — the ticket removes it. The operator (user-answered) chose (a) because the ticket names this line. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-13: (a) correct each place in this pull request — two eval files change that a later ticket deletes; (b) leave the eval files — they name a missing script until then. The agent (user-delegated) chose (a) because nothing should point at a removed file.
- D-14: (a) one case for each rule that stays — about 120 lines in two suites; (b) keep today's cases that still pass — about 300 lines, most for shapes and rows that are gone. The agent (user-delegated) chose (a) because tests go with the code they test.
- D-15: (a) a line where the build stops — a growing replacement shows early; (b) no limit — the new script can grow back into a parser. The agent (user-delegated) chose (a) because the ticket is about less machinery.
- D-16: (a) `chore:` with no scope — a patch for the one plugin whose eval files change; (b) `feat:` or a breaking mark — a release level that no consumer change backs. The agent (user-delegated) chose (a) because it is the honest verb.
- D-17: (a) a commit by hand after the first push — the review sees the whole change; (b) the build tries the edits — it cannot write there, and the run goes red. The agent (user-delegated) chose (a) because only that works.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-14 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `check-no-archeology.sh`, called by CI and by the lane's lint command | contract (D-2) |
| S-2 | The output of `check-lockstep-pairs.sh` | decided (D-7) |
| S-3 | The lint command in the committed config | decided (D-5) |
| S-4 | The steps of `ci.yml` | decided (D-5) |
| S-5 | `CLAUDE.md`, the testing docs and the review context | decided (D-13) |
| S-6 | The namespace step in `ci.yml` | out-of-scope — the ticket does not name it, and it stays as it is |
| S-7 | `check-dispatchers-and-readers.sh`, `check-frozen-files.sh`, `check-changelog-trailer.sh` | out-of-scope — the ticket keeps them |

## Checks

- test -z "$(git grep -lE 'check-fail-open-shapes|fail-open-sites|check-eval-model-identity|no-archeology-baseline|what-survives-as-a-register' -- . ':!CHANGELOG.md' ':!docs/plans' ':!.claude/second-shift')"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with one blocker and seven warnings. D-6 settles the blocker. D-2 to D-5, D-7, D-9, D-10 and D-13 settle the warnings. No implementability-probe, because the ticket has no AC block.

Split: not split. Six removals with one cause, one approval and one PR. They fit one build session.

Explore: done. Searched for every caller on main at `2f03eff5`. Wrote both small scripts as a trial. Ran the lockstep trial on the real tree, and the ticket-id trial on the last 87 merged pull requests. The builds that land first are not in that tree, so the build finds each place by its text.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
