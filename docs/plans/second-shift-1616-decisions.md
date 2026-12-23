# Decision record — #1616 Remove audit-toolkit, the run limits and paths.runtimeData

Receipt: v6

## Summary

The plugin `audit-toolkit` goes, and its marketplace entry becomes a removal note that Claude Code acts on. The config keys `run` and `paths.runtimeData` go. The limits keep their defaults, their environment variables and the flag. Doctor, onboard, the release derivation and the frozen-files check learn to handle a removed plugin or key.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The audit plugin | "Remove it". Delete `plugins/audit-toolkit/` whole. | user-answered | intent |
| D-2 | The `run` block and `paths.runtimeData` | "Remove both". The defaults stay in use, and so do the environment variables and the flag `--max-rounds`. | user-answered | intent |
| D-3 | A run whose config still has a removed key | "Ignore the old setting". The run goes on with the defaults and says nothing, also when the config names data folders. Only config-lint, doctor and onboard report the key. The migration note names the lost protection. | user-answered | intent |
| D-4 | Whether the rejection by config-lint can stop a run | No. `run.sh` never runs config-lint. run: `grep -n 'config-lint' plugins/dev-pipeline/skills/run/run.sh` → comments only, no call | codebase-derived | fact |
| D-5 | The per-engineer file | No change. `run` or `paths` in `second-shift.config.local.json` was never valid, and a run still refuses it with `env-config-local`. run: `grep -n 'run.maxRounds: the per-engineer file' plugins/dev-pipeline/tools/config-lint-selftest.sh` → one case, which stays green | codebase-derived | fact |
| D-6 | Reads in `run.sh` | Delete `RUNTIME_DATA`, `runtime_data_held` and the config argument of `cap`. The call of `cap` for `MAX_ROUNDS` goes, and `MAX_ROUNDS_SET` with it. The defaults stay: 3 rounds, 3 red checks, 7200, 3600 and 1800 seconds, 100 USD. | user-delegated | intent |
| D-7 | Close-out without the key | A worktree that holds no unsaved work is removed with its ignored files. `quarantine_untracked` archives every untracked file. It no longer leaves out the files under a named data folder. | user-delegated | intent |
| D-8 | Messages of `run.sh` that name a config key | Each names the environment variable instead. A bad value still ends `env-config-run` with exit 2, before the claim. The slug stays. Example: `RUN_BUILD_TIMEOUT must be a positive integer, got '1.5'`. The messages on the lane time limit name `RUN_LANE_TIMEOUT`, in the build prompt too. | user-delegated | intent |
| D-9 | config-lint on a removed key | It rejects `run` and `paths.runtimeData` by name, whatever the value, `null` included. The message for `run` names the five variables and `--max-rounds`. The message for `paths.runtimeData` says that close-out no longer keeps a worktree for ignored data. Both say to delete the key and name `docs/migrations/v2-to-v3.md`. No second "unknown keys" line appears for the same key. | user-delegated | intent |
| D-10 | `configVersion` | It stays 3. Each key gets a `Dead-key removal` section in `docs/migrations/v2-to-v3.md`, and its name in the list of `docs/migrations/README.md`. | user-delegated | intent |
| D-11 | Onboard on an old config | `retired` in `config-diff-guard.sh` also lists `run` and `paths.runtimeData`. Their leaves go to `retired[]` and block nothing. A sibling such as `paths.plansDir` is still protected. The header comment of the script names both keys. | user-delegated | intent |
| D-12 | What Claude Code does with an enabled plugin that left its marketplace | It depends on the `renames` map. Without an entry, the plugin shows `failed to load` and the setting stays. With `null`, it shows `disabled` without an error, and the setting goes from the user and the project settings. In both cases the installed copy stays, `update` and `install` fail, and `claude plugin uninstall` works. The trial used a separate config directory and a local marketplace with a plugin `gone`. run: `claude plugin list` → `failed to load` without the entry, `disabled` with `"renames": {"gone": null}` | codebase-derived | fact |
| D-13 | What the marketplace file says | Delete the entry of the plugin. Add the top-level map `"renames": {"audit-toolkit": null}`. Do not set `forceRemoveDeletedPlugins`. | user-delegated | intent |
| D-14 | Doctor on a repo that still names the plugin | One WARN per run says that `audit-toolkit` is retired. The lockfile, a settings file or an installed record is each enough for it, also alone. It gives only the steps that apply: delete the line from the lockfile, delete the key from each settings file that has it, run `claude plugin uninstall audit-toolkit@second-shift --scope <scope>` for an installed record. The exit code does not change. No line of the output tells the reader to install or update it. | user-delegated | intent |
| D-15 | The other checks of doctor | They skip a retired plugin: both loops over the lockfile (the install state and the shadow scan), the comparison with the newest release, the list of enabled plugins, the list of turned-off plugins and the duplicate-record warnings. The names stand in one variable of `doctor.sh`. | user-delegated | intent |
| D-16 | Why the newest-release comparison must skip it | Otherwise no plugin is compared. `pin-resolve.sh` ends with exit 1 when one plugin has no manifest at the release. run: `grep -n 'cannot read plugins/' plugins/second-shift/skills/onboard/tools/pin-resolve.sh` → `exit 1` on the first unreadable plugin | codebase-derived | fact |
| D-17 | The doctor script that consumers copy | Not in this PR. A small PR by hand follows after the merge and before the release. It changes the template, this repo's copy and the suite together. The script then skips a retired plugin in its "missing" list and prints one line with the lockfile step. Here the build only replaces the plugin name in the fixtures of `second-shift-doctor-selftest.sh`. Departs from the ticket's Scope: the ticket put this script in the same change. | user-delegated | intent |
| D-18 | Why it cannot be in this PR | The lane may not edit `.claude/tools/`, and a test keeps the two copies equal. `lane-permission-hook.sh` answers `deny` to an Edit of `.claude/tools/second-shift-doctor.sh`. run: `grep -n 'canary copy matches the template' plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh` → one check with `cmp` | codebase-derived | fact |
| D-19 | Command line of `scripts/derive-release.sh` | A plugin that was in the last release and has no manifest now is a removed plugin. Inputs: the mode (optional, default `manifest`) and `--tag <tag>` (optional), as today. Outputs: `manifest` leaves it out of `plugins`, and `prs[]` still names it. `apply` gives it no version, no file and no row in the version table. The changelog gets the section "`<name>` removed", with the entries of the commits that touched it. Its commits still count for the level of the release. A plugin that was added and removed since the last tag counts as no change. If nothing else changed, the answer is `NOTHING_TO_RELEASE`. Errors: exit 2 on wrong usage or without a tag, as today, and no `jq` error. | user-delegated | intent |
| D-20 | `scripts/check-frozen-files.sh` on a removed plugin | It accepts the deleted version and the deleted release stamp when no file is left under `plugins/<name>/` at the head. It refuses every other change of the two, also a deletion of only one of them. | user-delegated | intent |
| D-21 | Why that script must change | It refuses the deletion today. run: `sed -n '/for manifest in/,/^done/p' scripts/check-frozen-files.sh` → the check fails when the old version is not empty and the new one differs, and a deleted file gives an empty version | codebase-derived | fact |
| D-22 | Mentions of the plugin in docs and text | Delete them in `README.md` (the table row, the sentence on the log of tool calls, the `.gitignore` advice), `docs/onboarding.md`, `docs/namespaces.md`, `docs/privacy.md`, `docs/releasing.md`, both `SECOND-SHIFT.md` copies and onboard's `SKILL.md`. Delete also the comments in intake's `requirements.md` and `split.md`. | user-delegated | intent |
| D-23 | Text that means the log without the plugin's name | Delete it too: the bullet on the third copy in `docs/testing.md`, the audit logs in `docs/context-model.md`, and the two sentences in `docs/pipeline-manifesto.md`. "Four toolkits" becomes three in `docs/namespaces.md` and `ci.yml`. | user-delegated | intent |
| D-24 | Files that keep the plugin's name or the log directory | `.gitignore`, `check-fail-open-shapes.sh` and the walk of `doctor.sh` keep `.claude/audit/`. Old records and `CHANGELOG.md` keep the name. | user-delegated | intent |
| D-25 | This repo's own files | Delete the plugin from the array in `ci.yml`, from `.claude/second-shift.lock.json` and from `no-archeology-baseline.tsv`. | user-delegated | intent |
| D-26 | Doctor's fixtures | Delete the plugin from the fixtures that do not need it. Move the cases on a turned-off plugin and on an unreadable release to a plugin that still ships. Only the new case on a retired plugin names it. | user-delegated | intent |
| D-27 | Test cases on the old keys | rt1 and q7 turn around: the key is ignored. rt2, ar11b and r4 go. rt3 stays. The seven rows on the two keys in `check-config-shadowing.sh` go. The fixtures of config-lint on valid or malformed values go, and one invalid fixture per key replaces them. The labels and texts in `run-judge-selftest.sh`, `run-pass1-selftest.sh` and `run-servers-selftest.sh` follow D-8. | user-delegated | intent |
| D-28 | Text on the keys in other places | The descriptions in the schema, `docs/config-schema.md`, `docs/live-render.md`, `docs/extending.md`, `README.md`, the header of `run.sh` and the run skill name the variable or the flag. The table of variables in `v2-to-v3.md` also gets `RUN_LANE_TIMEOUT`, and its sentence on the order goes. The eval case `receipt-provenance-eval` and the made-up schema in `check-dispatchers-and-readers-selftest.sh` stay. | user-delegated | intent |
| D-29 | The migration note for the plugin | A section in Part 2 of `docs/migrations/v2-to-v3.md`. It says that Claude Code drops the setting by itself (D-12), and that a dropped key in a committed settings file must be committed. It gives the uninstall command, the lockfile line to delete, and `rm -r .claude/audit` for the old logs. It says that the copied doctor script goes on asking for an install until the lockfile line is gone. | user-delegated | intent |
| D-30 | The migration note for the keys | For each of the six limits it names the variable or the flag and the default. For the data folders it says that close-out now deletes ignored files, and that such data must live outside the worktree. It says that a run does not report an old key. | user-delegated | intent |
| D-31 | PR title and trailers | `feat(dev-pipeline)!: audit-toolkit, the run limits and paths.runtimeData are gone`. The body has a `BREAKING CHANGE:` line, a `Changelog:` trailer with a `Migration:` line that names the note, and the line count before and after. No version file and no `CHANGELOG.md` change, except the deleted plugin's own files. | user-delegated | intent |
| D-32 | One build or two | One. If the build reaches its time limit, `--resume` goes on from the worktree. The launch can also set `RUN_BUILD_TIMEOUT=10800`. | user-delegated | intent |
| D-33 | Order | The build starts after PR #1620 is merged, because both edit `run.sh`, `derive-release.sh` and its suite. #1611 builds after this one. PRs #1570 and #1573 also edit `run.sh` and must not build at the same time. | user-delegated | intent |
| D-34 | Criteria without a test | AC-7 and AC-8 are exempt. One is only a doc and the other is only the text of a PR body. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-36 | How doctor reports the two removed keys | Through config-lint only, as it does for `tracker.bot`. Its own list of removed keys does not grow. | user-delegated | intent |
| D-37 | `/second-shift:local-dev-refresh` | No change. It reports a failed update of a leftover copy and goes on. Doctor gives the uninstall command. | user-delegated | intent |
| D-35 | How the files are deleted | With plain `rm`, then `git add` of the exact paths. The lane denies `git rm`. | user-delegated | intent |

Options weighed:

- D-1: (a) remove — less to install and run; (b) keep it, off for new installs — still to maintain; (c) keep — the log stays for investigations. The operator chose (a) because nobody uses its commands.
- D-2: (a) keep both — a repo with slow tests may need them; (b) remove the limits only — the data protection stays; (c) remove both — the least code, but cleanup could delete an app's local data without a warning. The operator chose (c) because no setup uses them.
- D-3: (a) stop before the claim — nobody loses data without knowing; (b) warn and go on — one log line shows it; (c) ignore the old setting — the way other dead keys work. The operator chose (c).
- D-6: (a) delete the reads and what they leave unused — no dead code stays; (b) keep `cap` with an empty config key — an argument with no meaning. The agent chose (a) because the change itself orphans them.
- D-7: (a) No new mechanism: treat every file as today without the key — one path for all repos; (b) keep the folders of the quarantine — half of a protection that was removed. The agent chose (a) because D-2 removes the protection.
- D-8: (a) name the variable, keep the slug — the reader can act on it, and wrappers still work; (b) a new slug — it breaks wrappers for a better name; (c) keep the key's name — it names a thing that is gone. The agent chose (a) because only a variable can now be wrong.
- D-9: (a) reject by name — the rule for every removed key; (b) reject as an unknown key — it does not say what to do. The agent chose (a) because AC-4 asks for it.
- D-10: (a) stay at 3 — only repos with a key must edit their config; (b) 4 — every consumer's runs stop until they edit the version. The agent chose (a) because `docs/migrations/README.md` states the rule.
- D-11: (a) extend the present list — `tracker.bot` left the same way; (b) leave it — onboard would block on a key that its own lint rejects. The agent chose (a) because (b) is broken.
- D-13: (a) a `renames` entry with `null` — the official way, and the hooks stop by themselves; (b) that and `forceRemoveDeletedPlugins` — it also uninstalls the copy, but for every plugin that this repo ever removes; (c) no entry — an error on every machine that had the plugin. The agent chose (a) because it is the smallest one without an error.
- D-14: (a) WARN — nothing is broken, and one step cleans it; (b) FAIL — a repo is red for a line that does nothing; (c) a note — easy to miss. The agent chose (a) because runs work without the plugin.
- D-15: (a) skip it in each check — no wrong advice; (b) only add the WARN — other lines would still advise an install. The agent chose (a) because AC-2 asks for it.
- D-17: (a) a PR by hand after the merge — the two copies change together; (b) a PR by hand before it — the script would call a plugin retired that still ships; (c) weaken the test on equal copies — the copies then drift again. The agent chose (a) because the lane cannot edit one of the two files.
- D-19: (a) a "removed" section with the entries — the changelog tells the reader; (b) drop the plugin silently — a commit that touches only that plugin would lose its text; (c) keep a version — a version of nothing. The agent chose (a) because no text is lost.
- D-20: (a) accept only a whole deletion — a version edit cannot hide in it; (b) a flag or a label to skip the check — a second way around it. The agent chose (a) because the tree itself shows the case.
- D-22: (a) delete — the feature is gone; (b) say "removed" in each place — history in guides. The agent chose (a) because the migration note holds the history.
- D-23: (a) delete — the text describes a thing that is gone; (b) leave it — the search for the name does not find it, but it is wrong. The agent chose (a) because the docs must be true.
- D-24: (a) keep — old logs stay on people's machines; (b) remove — old logs would show in `git status` and in lints. The agent chose (a) because the ticket says so.
- D-25: (a) in this PR — the sessions of this repo would else ask for a plugin that is gone; (b) later — a red check in between. The agent chose (a) because these files are within reach of the build.
- D-26: (a) clean the fixtures — each case tests one thing; (b) leave them — every case would print the new WARN. The agent chose (a) because (b) hides what a case is about.
- D-27: (a) name the cases — the review can trace each one; (b) leave it to the build — untraced test changes are a finding. The agent chose (a) because the list is short.
- D-28: (a) change text that a reader acts on, keep made-up examples — the diff stays small; (b) change every hit — it edits an eval whose result is recorded. The agent chose (a) because the examples do not describe the product.
- D-29: (a) Part 2 of the present note — config-lint and the docs already point there; (b) a new file — its name follows `configVersion`, which does not change. The agent chose (a) because it is the rule.
- D-30: (a) one table row per limit — the reader finds the replacement at once; (b) one sentence for all — it leaves the search to the reader. The agent chose (a) because AC-7 asks for each.
- D-31: (a) `feat` with the breaking mark and the scope `dev-pipeline` — the plugin that loses keys gets the major version; (b) also the scope `second-shift` — nothing breaks in it. The agent chose (a) because the title must scope only what breaks.
- D-32: (a) one build — one review and one release note, and about 40 of the 85 files are small deletions or a changed name; (b) two builds, the plugin and the keys — less risk with the time limit, but one more ticket and run. The agent chose (a) because a past build with 51 files took 73 of its 120 minutes, and a timeout loses no work.
- D-33: (a) one after the other — no conflict in `run.sh`; (b) at the same time — shared files conflict. The agent chose (a) because the ticket says so.
- D-34: (a) exempt — honest, and the review reads the text; (b) a test that searches the text — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-36: (a) config-lint only — one place says it; (b) also a line of its own — two failures for one key. The agent chose (a) because the newest removal did so.
- D-37: (a) leave it — it already skips a failure; (b) teach it the retired names — a second list to maintain. The agent chose (a) because one uninstall ends the case.
- D-35: (a) plain `rm` and `git add` — only viable option.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: `committed-config-selftest.sh` checks that the marketplace list and the directories under `plugins/` name the same plugins, that `renames` maps `audit-toolkit` to `null`, and that this repo's lockfile names only plugins of the marketplace; the first line of `## Checks` proves the rest of the criterion
AC-2: doctor on a repo whose lockfile, committed settings and local settings name `audit-toolkit`, once with an installed record and once without, and on a machine where only the installed record is left, prints one retired WARN with the steps that apply, no line that tells to install or update it, and exits 0; the other plugins are still compared with the newest release
AC-3: after a commit that deletes one plugin and edits another, `manifest` and `apply` succeed without a `jq` error; the deleted plugin has no version anywhere, and its changelog section says "removed" and holds the commit's text; a commit that deletes only a plugin works too; the frozen-files check accepts a whole deletion and refuses the deletion of only the manifest or only the stamp
AC-4: the schema has neither key; config-lint rejects a config with `run` and one with `paths.runtimeData`, each by name with the migration step, for a normal value and for `null`; onboard's comparison lists the dropped keys as retired and blocks on none
AC-5: a run whose config still has a `run` block with one round, a cost limit of 0.5, one red check, short times and a value that is no number uses the defaults and does not name the block; an environment variable or `--max-rounds` still changes a limit, and a bad variable is refused by its own name
AC-6: a run whose config has no `paths.runtimeData` removes the worktree with its ignored files at close-out, as before; a run whose config still names that key now ends the same way and says nothing about it
AC-7: exempt — documentation only (D-34)
AC-8: exempt — the text of the PR body (D-34)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A run with an old config | decided (D-3) |
| S-2 | Close-out of a run | decided (D-7) |
| S-3 | Messages and slug on a bad limit | decided (D-8) |
| S-4 | config-lint messages | decided (D-9) |
| S-5 | Onboard on an old config | decided (D-11) |
| S-6 | Claude Code on a machine with the plugin | decided (D-13) |
| S-7 | Doctor output | decided (D-14) |
| S-8 | Command line of `derive-release.sh` | contract (D-19) |
| S-9 | The frozen-files check | decided (D-20) |
| S-10 | The migration note | decided (D-29) |
| S-11 | The doctor script in consumer repos | out-of-scope — a PR by hand after the merge changes it. |
| S-12 | Audit logs on people's machines | out-of-scope — the note says how to delete them. |

## Checks

- `test -z "$(git grep -l audit-toolkit -- ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations' ':!plugins/second-shift/skills/doctor/tools/doctor*' ':!.claude-plugin/marketplace.json' ':!scripts/committed-config-selftest.sh')"`
- `bash scripts/check-frozen-files.sh origin/main`
- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-dispatchers-and-readers.sh`
- `bash plugins/dev-pipeline/tools/check-config-shadowing.sh`
- `bash scripts/check-no-archeology.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-selftest.sh`

## Intake steps

Requirements: a written ticket with the operator's answers, amended with the findings of this intake. spec-reviewer: not run; this intake checked each claim of the ticket against the code. implementability-probe: eight criteria covered, five guess-points. D-14, D-15, D-19, D-36 and D-37 settle them.

Split: not split. D-32 gives the reason and the way out.

Explore: done. Read every reader of the two keys in `run.sh`, config-lint, onboard and the suites, and each file that names the plugin. Read doctor, the copied doctor script, the release derivation, the frozen-files check and `gh pr diff 1620`. Tried a removed plugin in Claude Code with a separate config directory and a local marketplace, without a login or a model call. Not tried: a marketplace on GitHub.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. D-17 is a step by hand after the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
