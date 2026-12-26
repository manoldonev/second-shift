# Decision record — #1764 The config schema is the only contract: a small generic checker replaces the hand-written lint

Receipt: v8

## Summary

`config-lint.sh` reads the config schema and checks a config against it. Only the rules that a schema cannot state stay in code. The parity suite, the fixtures and the per-key messages go. About 2,200 lines become about 400, and `extraLanes[].failureClass` is optional. The build starts from a main that already holds #1755, #1756, #1757 and #1760 to #1763. Find each place by its text, not by a line number.

Open regions: OR-1, the value `false` in place of a list. The default is that the lint refuses it.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The four items under "What goes" go. The parts under "What stays" stay. | user-answered | intent |
| D-2 | The interface of `config-lint.sh` | The path and the call stay. Inputs: one config file (required), `SECOND_SHIFT_TIER_DOC` in the environment (optional). Outputs: `config-lint: OK (…)` on stdout, or one `✗ <path of the key>: <what is wrong>` line on stderr for each violation. Errors: exit 1 on a violation or on text that is not JSON. Exit 3 on a missing config file, and on a schema file that is missing or unreadable, with its path. | user-delegated | intent |
| D-3 | Where the schema copy lives | `plugins/dev-pipeline/tools/second-shift.config.schema.json`, beside the lint, which reads that file and no other. `schema/second-shift.config.schema.json` stays the public address. One `cmp` in `scripts/committed-config-selftest.sh` keeps the two files the same, byte for byte. | user-delegated | intent |
| D-4 | The generic checker | One recursive `jq` function. It handles `type`, `required`, `enum`, `const`, `pattern`, `minLength`, `minItems`, `minProperties`, `minimum`, `maximum`, `properties`, `additionalProperties` and `items`. It is no general JSON Schema validator. One assertion in the suite fails when the schema uses a keyword that is neither handled nor pure annotation, as `format` is. | user-delegated | intent |
| D-5 | A trial of D-4 | It fits in 23 lines. The trial is a draft, not a proof. run: `a trial of the new lint on the 49 fixtures and this repo's config` → all 37 invalid ones exit 1, and 12 of the 13 valid ones pass. The refused one is most likely this repo's config: the trial lacked the constant of D-17, which only a config with a per-engineer file needs. | codebase-derived | fact |
| D-6 | An explicit null on an optional key | It reads as the key being absent, at each key that `properties` names. A null in a map or a list is still refused, as is a null on a required or an unknown key. This also covers `baseBranch`, `$schema`, `testSupport` and `timeoutSeconds`, which the old lint refused. | user-delegated | intent |
| D-7 | How `run.sh` reads such a null | As absent, so the null is no mistake for a run. run: `grep -n '^cfg()' plugins/dev-pipeline/skills/run/run.sh` → 289: the reader adds `// empty`. `testSupport` is read with `[]? \| strings`, and `timeoutSeconds` with `// $d`. | codebase-derived | fact |
| D-8 | What the schema must gain first | The old lint refuses an empty string where the schema allows one. Add `minLength: 1` to `lanes[].name`, `extraLanes[].name`, `reviewers.add[].name`, `design.liveRender.command`, and `start` and `readyUrl` of `servers[]`. | user-delegated | intent |
| D-9 | `extraLanes[].failureClass` | It leaves `required`. The key and its list of values stay, so a wrong value is still refused. Its description says that nothing reads it. Its exception in `check-dispatchers-and-readers.sh` stays, with a new reason: present configs carry it. | user-delegated | intent |
| D-10 | The message for an unknown or removed key | One message for both: `<path>: unknown key (docs/config-schema.md lists the keys, docs/migrations/v2-to-v3.md the removed ones)`. There is no list of removed keys in the code. A nested key under a removed block is covered by the line for the block. | user-delegated | intent |
| D-11 | Whether the migration page names each removed key | Yes, each key that the old lint sends to `v2-to-v3.md`. run: `grep -nE 'topology\|gates\|stageParams\|grillWaivers\|lintAutofixes\|tolerancePx\|liveRender.cwd\|reviewers.default\|pipelineStateDir\|tracker.bot\|runtimeData\|^### .*run' docs/migrations/v2-to-v3.md` → a heading or a table row for each | codebase-derived | fact |
| D-12 | A `configVersion` other than the current one | The current number comes from the schema's `const`. An older number gets the pointer to `docs/migrations/v2-to-v3.md`. A newer one gets the pointer to `docs/releasing.md`. The generic message for `const` does not appear beside it. This line comes first, because `doctor` prints ten lines only. The rest of the config is still checked. | user-delegated | intent |
| D-13 | The rules that stay in code | `tracker.labels` under Jira. `modelOverrides` against the dispatch models and the known tiers. The placeholders of `command` and `smokeCommand`. The rules on `testRunners[].command`. The `servers[]` rules: a duplicate name, `{port}`, `envTemplate` and `{envFile}` without `envFile`. The checks of the per-engineer file. | user-delegated | intent |
| D-14 | When these rules run | Only when the config matches the schema. So they need no type guards. A config with both kinds of mistake shows the second kind on the next run. The per-engineer file is always checked. | user-delegated | intent |
| D-15 | The rules on `testRunners[].command` and `servers[]` | Keep them with their messages, without the type guards. #1767 and #1769 delete them with their keys. run: `a trial of the new lint against the old one on the runner fixture, without its three shape errors` → the same 44 messages | codebase-derived | fact |
| D-16 | The names of the dispatch models | They come from the `tierMap` list in the schema, not from a second list in the code. The code between the lockstep markers `tier-alphabet-parse` and `sibling-plugin-root` stays as it is. | user-delegated | intent |
| D-17 | The per-engineer file | Its block stays as it is, with its message for `tracker.bot`. The constant that holds this text stays too, because only this block uses it afterwards. | user-delegated | intent |
| D-18 | The suite | `config-lint-selftest.sh` becomes a table: a change to a small valid config, and the exact line expected, or a pass. It has at least one row for each keyword of D-4, each rule of D-13, each removed key, the null cases of D-6 and OR-1. The cases for the tier document, the per-engineer file and the missing files stay. Aim for 200 lines. | user-delegated | intent |
| D-19 | The fixtures | All go except `valid-github-full.json` and `valid-jira-readonly.json`. Both stay as passing cases and as the worked examples that `docs/config-schema.md` links to. The other valid shapes become rows of the table. | user-delegated | intent |
| D-20 | `config-schema-parity-selftest.sh` | The whole file goes. The lint now reads the schema, so there is no copy to guard. Only the keyword assertion of D-4 is left of it. | user-delegated | intent |
| D-21 | The onboard step that downloads the lint | When dev-pipeline is not installed, onboard fetches the lint alone. It must also fetch the schema into the same folder. Take it from `schema/second-shift.config.schema.json`, at the same ref. The file is there at old releases too. run: `gh api repos/manoldonev/second-shift/contents/schema/second-shift.config.schema.json?ref=<tag>` → found at v2.1.6, v3.0.0 and v20.2.0. The build entry that onboard drafts loses its `failureClass`. | user-delegated | intent |
| D-22 | `check-dispatchers-and-readers.sh` | The schema copy under `plugins/` is no reader. Exclude its path beside `config-lint.sh`, or each key that its texts mention counts as read. Its suite extends the present case "config-lint naming a key is not a reader" to the copy. | user-delegated | intent |
| D-23 | Texts that follow | `docs/config-schema.md` (the lockstep sentence, the example link, `failureClass`). `docs/extending.md` (`failureClass`). `docs/testing.md` (both mentions of config-lint and the schema). The `failureClass` sentence in `v2-to-v3.md`. The sentences in `docs/migrations/README.md` and `docs/config-schema.md` that promise a message by name for each removed key. The schema's text on `modelOverrides`, if it no longer fits. | user-delegated | intent |
| D-24 | `tools/slow-suites.txt` | The lines of the parity suite and of `config-lint-selftest.sh` go. The new suite takes about 4 seconds, and the list starts at about ten. Changed in build: `tools/selftest-suite-timings.tsv` is no longer in the tree, and this list took its place. | user-delegated | intent |
| D-25 | The size of the lint | About 190 lines, of which about 35 are the runner rules that #1767 removes. The build stops and says so when it needs more than 230. | user-delegated | intent |
| D-26 | PR title and migration note | `feat(dev-pipeline,second-shift): config-lint checks a config against the schema itself`. Not breaking: a consumer has nothing to change. The `Changelog:` entry says that messages name the key and are shorter, and that `failureClass` is optional, with `Migration: none.` An older plugin still requires `failureClass`. | user-delegated | intent |
| D-27 | The value `false` in place of a list | Parked under OR-1. | deferred | open |

Options weighed:

- D-1: (a) the four items — about 1,800 lines and the double upkeep go; (b) keep the hand-written copy — each new key is written three times. The operator (user-answered) chose (a) because they approved the plan with two exceptions that are not in this ticket. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) the same call and exit codes — `doctor` and onboard need no change in how they call it; (b) a new flag for the schema path — one more input that no caller needs. The agent (user-delegated) chose (a) because the callers stay as they are.
- D-3: (a) a copy beside the lint and one `cmp` — works in an install and in the repo; (b) a symlink — the public address would serve the link text; (c) a download at run time — the lint then needs a network. The agent (user-delegated) chose (a) because the ticket names a copy and one check.
- D-4: (a) only the keywords in use, with one assertion — a new keyword goes red in the suite; (b) a full validator from outside — a new dependency for each consumer. The agent (user-delegated) chose (a) because the ticket asks for a small checker.
- D-6: (a) one rule for every optional key — four keys accept a null that a run reads as absent; (b) refuse a null as the schema does — configs that pass today fail; (c) a list of the four keys — a hand-written rule comes back. The agent (user-delegated) chose (a) because a run reads each of them as absent.
- D-8: (a) state the rule in the schema — editors show it too; (b) keep it in code — a second contract stays. The agent (user-delegated) chose (a) because the ticket makes the schema the only contract.
- D-9: (a) keep the list of values — what is refused today is still refused; (b) accept any text — a wrong value passes. The agent (user-delegated) chose (a) because it changes one line only.
- D-10: (a) one message that names both pages — nothing to update when a key goes; (b) a list of removed keys with one line for each — the list needs upkeep, and `doctor` holds another one until #1765. The agent (user-delegated) chose (a) because it covers each removed key, also a future one.
- D-12: (a) the version line and the rest of the findings — one run shows the whole upgrade; (b) stop at the version line — a second run is needed. The agent (user-delegated) chose (a) because it is what happens today.
- D-13: (a) keep each rule between keys or on placeholders — nothing that is refused today slips through; (b) keep only the four examples in the ticket — a wrong runner or server command shows up in the middle of a run. The agent (user-delegated) chose (a) because the ticket says that each kind of mistake is still refused.
- D-14: (a) shape first, then the other rules — short rules, sometimes a second run; (b) both at once — each rule needs type guards again. The agent (user-delegated) chose (a) because the guards are most of the old code.
- D-16: (a) read the list from the schema — one list; (b) keep the list in code — a copy to guard. The agent (user-delegated) chose (a) because the ticket removes copies.
- D-17: (a) leave the block alone — no change for engineers; (b) use the generic checker on it — it needs a second schema. The agent (user-delegated) chose (a) because the ticket keeps it.
- D-18: (a) one table with exact lines — short, and a wrong path fails; (b) derive the cases from the schema — the test then repeats the checker's own reading. The agent (user-delegated) chose (a) because the ticket names a table.
- D-19: (a) keep two full configs — the docs keep a worked example; (b) delete all — the docs lose it, and the table needs the same configs inline. The agent (user-delegated) chose (a) because the ticket removes the fixtures per case, and these two are not that.
- D-20: (a) delete the suite — 131 lines and 26 seconds go; (b) keep it — it compares the schema with itself. The agent (user-delegated) chose (a) because the copy is gone.
- D-21: (a) fetch the public schema — works at an older release too; (b) fetch the copy in the plugin — an older release has none. The agent (user-delegated) chose (a) because onboard can use any release.
- D-22: (a) exclude the copy — the check keeps its meaning; (b) leave it — a key without a reader looks read. The agent (user-delegated) chose (a) because the check would go blind.
- D-23: (a) correct only what becomes false — a small diff; (b) rewrite the pages — #1771 does that. The agent (user-delegated) chose (a) because each page gets its own ticket.
- D-24: (a) take both lines off the list — the sweep of a lane build runs the lint suite again; (b) keep the lint suite on it — only CI runs a suite that takes 4 seconds. The build chose (a) because the list is for suites of about ten seconds or more.
- D-25: (a) a line where the build stops — growth shows early; (b) no limit — the lint can grow back. The agent (user-delegated) chose (a) because the ticket is about less code.
- D-26: (a) `feat` without a breaking mark — a minor release; (b) `refactor` — a patch, although a required key became optional; (c) breaking — a consumer looks for an action that is not there. The agent (user-delegated) chose (a) because a config can now leave the key out.
- D-27: (a) refuse `false`, as the schema does — a config with `"lanes": false` passes today and would fail; (b) accept it for the four lists — a special case in code for a value that the schema refuses. The agent recommends (a) because the schema is the only contract.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The value `false` for `lanes`, `extraLanes`, `testRunners` or `servers`, which today's lint accepts and the schema refuses | reversible-default-and-flag |

OR-1 default: the lint refuses it with `<path>: must be array`. The agent chose this default. The PR body names it. To reverse it costs one condition in the checker.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-18 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `config-lint.sh`, called by `doctor`, onboard and two suites | contract (D-2) |
| S-2 | The message for an unknown or removed key | decided (D-10) |
| S-3 | The message for a wrong `configVersion` | decided (D-12) |
| S-4 | The public schema that editors read | decided (D-8) |
| S-5 | The onboard step that downloads the lint | decided (D-21) |
| S-6 | The config guide and the other pages | decided (D-23) |
| S-7 | The list of removed keys in `doctor.sh` | out-of-scope — #1765 removes it |

## Checks

- bash plugins/dev-pipeline/tools/config-lint.sh .claude/second-shift.config.json
- cmp schema/second-shift.config.schema.json plugins/dev-pipeline/tools/second-shift.config.schema.json

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with two blockers and eight gaps. D-13 and D-6 settle the blockers. D-3, D-4, D-8 to D-10, D-12 and D-19 to D-23 settle the gaps. No implementability-probe, because the ticket has no AC block.

Split: not split. One script, its schema, its suite and the texts that name them. They fit one build session.

Explore: done. Searched for every caller on main at `2f03eff5`. Wrote the new lint as a trial and ran it on each fixture. The wider comparison of both lints on derived configs did not run, because a permission check refused it. The builds that land first are not in that tree.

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
