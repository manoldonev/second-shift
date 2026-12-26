# Decision record — #1765 Onboarding and doctor get much smaller

Receipt: v8

## Summary

Onboarding loses four grill proposals, the config diff guard, the pin question, and the two scripts that it copies into a repo. `doctor` loses the checks that the ticket lists. Onboarding runs each drafted check once and edits a present config key by key. About 3,900 lines go and about 150 come. The build starts from a main that holds #1755 to #1757 and #1760 to #1764. #1766 may merge while this builds. Find each place by its text, not by a line number. When an earlier ticket removed a place already, skip it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The six items under the ticket's "What goes" go. The parts under "What stays" stay. | user-answered | intent |
| D-2 | What leaves `config-grill.sh` | The proposals T2, T4, T5 and T8, the note on `readyProbe`, and the glob helpers. T6 and T7 stay whole. T6 still needs `is_watcher`, `MANIFEST` and `SCRIPTS`, so these move above it. | user-delegated | intent |
| D-3 | Whether that cut holds | Yes. run: `config-grill-selftest.sh on a trial cut of the script, 1226 to 625 lines` → each case of T6 and T7 passes. Outside the removed proposals only three cases fail, the "scoping" ones that use a T5 finding | codebase-derived | fact |
| D-4 | Tests of the grill | The cases of T2, T4, T5 and T8 go, also the block "an install step" in `config-grill-jvm-selftest.sh`. The "scoping" cases use the T7 finding on a tracked `pom.xml`, because #1767 removes T6. In `doctor-selftest.sh` the case that shows a grill finding uses T7 too. The case that shows a note uses a config with a second `commands` entry. | user-delegated | intent |
| D-5 | How onboard runs each drafted check | Before the review screen, it runs `lint`, `typecheck`, `test`, `format` and the drafted `build` command, one at a time, from the repo root. The limit is five minutes for each. A command that passes the limit is stopped. The screen shows each command that failed or was stopped, with the end of its output. A changed command runs again, the others do not. | user-delegated | intent |
| D-6 | What such a result means | It is shown and never blocks. A missing install or service is a possible cause, and the text says so. A script that detection marks with `--fix` or `--write` is not run until the human gives another command. | user-delegated | intent |
| D-7 | How a re-onboard changes the config | It keeps a copy outside the repo and never writes the whole file. The review screen lists each key that it wants to add, change or remove. It edits only the keys that the human accepts. It ends by showing a diff of the copy and the file. Step 3 and Step 4 of the skill draft and write a whole file only when no config exists. | user-delegated | intent |
| D-8 | A re-onboard of an old `configVersion` | The same way. The screen lists each key that the migration page removes, and one yes covers those. Onboard reads that page from the `stable` ref first, and removes no key when it cannot read it. Each value that the page gives a new place in the config moves there in the same edit, for example `stageParams.webComponentGlobs` and this repo's `baseBranch`. A value whose new place is outside the config is shown with that place, and the human moves it. The grill reads the present file first, and again after the edits. Changed in build: the row named one value that moves, and the page moves more, so the one yes could lose a live value. | user-delegated | intent |
| D-9 | Where the unclaim step reads the label names | From the committed config when the job runs. One `run:` step reads `tracker.labels.claimed` and `tracker.labels.queue` with `jq`, with `in-progress` and `ready-for-dev` as the defaults. The checkout and the permissions stay. | user-delegated | intent |
| D-10 | The interface of the unclaim step | Inputs: the number of the closed issue (required), and the two label names (optional). Outputs: one `gh issue edit` command for each label. The second runs also when the first fails. Errors: the step is red when one of the two commands fails. A label that the repo does not have is such a failure. | user-delegated | intent |
| D-11 | This repo's own unclaim workflow | `unclaim-on-close.yml` gets the same step in the same pull request, because it runs the script that goes. The three lockstep markers stay in both files, and the `env` block grows to hold the `run:` lines. | user-delegated | intent |
| D-12 | Test of the unclaim step | One case in `check-workflows-selftest.sh` takes the step out of the template and runs it with a fake `gh`. It shows the default names, names from a config, and a failed first command after which the second runs and the step is red. | user-delegated | intent |
| D-13 | A new onboard and the ref | It writes `stable` with `autoUpdate: true`, or `main` in this repo, and `latest` for each plugin in the lockfile. It asks nothing about it and does not call `pin-resolve.sh`. | user-delegated | intent |
| D-14 | A re-onboard of a pinned repo | The review screen proposes `stable` with auto-update as one more change. On a no, the ref, the lockfile and its versions stay as they are. The present warning of `doctor` sends people to this place, and its text does not change. | user-delegated | intent |
| D-15 | Which version checks leave `doctor` | The two branches that compare an install with an exact version in the lockfile. An installed plugin then gives `OK <plugin> @ <version> installed`. The comparison with the newest release stays, with `semver_lt` and `reinstall_fix`. The check that settings and lockfile name the same ref stays. So do the pin warning and the checks of the marketplace registration. | user-delegated | intent |
| D-16 | The fixtures of `doctor-selftest.sh` | The base fixtures stay a pinned repo, so no other scenario moves. Fixtures that no case reads any more go. | user-delegated | intent |
| D-17 | The three checks that inform or guard a finished migration | These are 3.5 (a review-toolkit from before the fan-out move), 4.1 (which file decides auto-update) and 6.7 (is the review status required). The scan for opted-out plugins stays. | user-delegated | intent |
| D-18 | Parts that later checks read | `REG_MOVES` stays for the comparison with the newest release. `rt_path` stays only when a later line still reads it after #1760 and #1763. `KNOWN_MARKETPLACES` and the temporary file with the plugin list go, because only removed code reads them. | user-delegated | intent |
| D-19 | Whether that cut of `doctor.sh` holds | Yes. run: `doctor-selftest.sh on a trial cut of doctor.sh, 741 to 496 lines` → 65 checks fail. Each is a case of a removed part, a case with the old words "(lockfile tracks latest)", or a grill case of D-4 | codebase-derived | fact |
| D-20 | The other removed checks in `doctor` | Section 7.1 goes whole, with its line on an old `configVersion`: `config-lint.sh` names both. The scan for retired CI files goes. `check-extensions.sh`, its suite and `extension-manifest.txt` go. A `.known-extensions` file in a repo is then without effect. | user-delegated | intent |
| D-21 | What replaces the warning about a stale project record | Two things that exist. `doctor` compares the record that loads with the newest release, and its fix moves a project record to user scope. The warning about plugins in the committed settings stays. A project record of the current version gets no warning. Neither does any project record in a pinned repo or on `main`, unless the settings list the plugin. | user-delegated | intent |
| D-22 | Test that `doctor` reads the record that loads | The scenario `shadowed-verdict` moves to a repo on `stable` with the fake newest release. The project record 2.0.1 beside a user record 2.1.0 must give the "is older than" warning with the move to user scope. | user-delegated | intent |
| D-23 | The other callers of `scope-shadows.sh` | `local-dev-refresh` moves each project record of the current repo with one command: uninstall at project scope, then install at user scope. It still says that this changes the committed settings. Onboard reads `claude plugin list --json` and says which plugins are installed at user scope already. The rows about a copy from another marketplace go everywhere. | user-delegated | intent |
| D-24 | The committed plugin list | Onboard still removes `true` entries of second-shift plugins from the settings on a re-onboard. The warning of `doctor` that stays sends people there. | user-delegated | intent |
| D-25 | The session-start command | One inline command in the settings block of the onboard skill, with no file in the repo. When the folder `cache/second-shift` is missing under the plugins folder, it prints one line: no second-shift plugin is installed here, see `.claude/SECOND-SHIFT.md`. It honors `CLAUDE_CODE_PLUGIN_CACHE_DIR` and `CLAUDE_CONFIG_DIR`, as the old script does. It always exits 0. | user-delegated | intent |
| D-26 | Whether such a command works | run: `the command in bash with CLAUDE_CONFIG_DIR on an empty folder, then on one with plugins/cache/second-shift` → one line in the first, none in the second, exit 0 in both | codebase-derived | fact |
| D-27 | Test of the session-start command | One case in `detect-selftest.sh` reads the hook block out of the onboard skill with `jq` and runs its command on both kinds of folder. | user-delegated | intent |
| D-28 | What the consent file must then say | `SECOND-SHIFT.md` gets one line with the install command, in the template and in this repo's copy, because the new message points there. Its text on the unclaim script follows D-9. | user-delegated | intent |
| D-29 | A re-onboard over the old scripts | It replaces the hook entry that calls `.claude/tools/second-shift-doctor.sh` and never adds a second one. When the human takes the unclaim workflow again, it replaces that file. Then it names the old scripts that can be deleted. Nothing forces this. | user-delegated | intent |
| D-30 | Whether an older copied script keeps working | Yes. Both read only files of their own repo and of the plugin cache, and the lockfile keeps its shape. run: `grep -nE "CLAUDE_PLUGIN_ROOT\|templates/" plugins/second-shift/templates/consumer/second-shift-doctor.sh plugins/second-shift/templates/consumer/second-shift-unclaim.sh` → no output | codebase-derived | fact |
| D-31 | The reminder about an own branch prefix | It goes with the script. Onboard writes no `{}` file any more, because only the reminder read it. When the human keeps the team's prefix, it writes no local file, and it deletes a present one that sets a prefix. Changed in build: a present file overrides the team's prefix, so the answer had no effect. | user-delegated | intent |
| D-32 | Lockstep markers | The markers `exact-package-manager-pin` leave `detect.sh`, and the variable stays. The entries on that block, on the grill's restated defaults and on the unclaim headers leave `docs/testing.md` or follow the change. | user-delegated | intent |
| D-33 | The docs on a pin | "Pinning a release" stays in `docs/onboarding.md` with its example, because `derive-release.sh` rewrites it. It says that a pin is set by hand and that `doctor` only warns. In `docs/team-rollout.md` and `docs/releasing.md`, each sentence that says `doctor` compares with a pin goes. | user-delegated | intent |
| D-34 | Other texts that become false | The build corrects each one. They are in `README.md`, both second-shift readmes, `docs/onboarding.md`, `docs/team-rollout.md`, `docs/config-schema.md`, `docs/extending.md`, `docs/extension-points.md`, `docs/live-render.md`, `docs/migrations/`, the three skills of the plugin, and a comment in `check-review-context.sh`. It shortens nothing else: #1771 does that. | user-delegated | intent |
| D-35 | Files in `.claude/` that the build leaves alone | `.claude/settings.json` and `.claude/tools/second-shift-doctor.sh`. The calling session commits both by hand after the build's first push: the hook gets the command of D-25 and the script goes. The old copy works until then. The PR body says so. | user-delegated | intent |
| D-36 | Proof of a first onboard and a re-onboard | The skill is instructions, and CI runs no model. The calling session tries both on a small Node repo with the branch's plugin before the merge, and writes the result on the pull request. The build states this in the PR body and does not try it. | user-delegated | intent |
| D-37 | PR title and trailer | `feat(second-shift): onboarding runs each drafted check once, and onboarding and doctor get much smaller`. Not breaking: no repo has to change anything. The `Changelog:` entry lists what `doctor` no longer reports. | user-delegated | intent |
| D-38 | Migration note | One bullet in the v21.0.0 entry of `docs/migrations/README.md`: nothing to do. After a re-onboard, `.claude/tools/second-shift-doctor.sh`, `.claude/tools/second-shift-unclaim.sh` and `.known-extensions` can be deleted. The step in `v2-to-v3.md` that copies the session-start script from the plugin becomes a re-onboard. | user-delegated | intent |
| D-39 | A limit on what comes | Outside tests and docs, at most 60 new lines. When it needs more, the build stops and says so in the PR body. | user-delegated | intent |
| D-40 | Which checks run on a re-onboard | Only the commands that the review screen proposes to add or change. A command that stays as it is does not run. Added in build: D-5 speaks of drafted checks, and a re-onboard drafts only its changes. | user-delegated | intent |
| D-41 | A re-onboard of a repo whose ref moves | It keeps the `ref` and the `autoUpdate` value of the present settings entry and asks nothing. Only an entry that `doctor` sends back to onboard gets the change to `stable` with auto-update on the review screen: one with neither a ref nor auto-update, and one without auto-update whose lockfile holds exact versions. Added in build: without this row, a repo on `main` without auto-update moved to `stable` with no yes, and the operator asked on the PR to fix that here. | user-delegated | intent |

Options weighed:

- D-1: (a) all six items — onboarding and `doctor` lose their rarely used parts; (b) a part of them — the rest keeps its upkeep. The operator (user-answered) chose (a) because they approved the plan with two exceptions that are not in this ticket. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) keep T6 whole until its own ticket — nothing changes for it here; (b) trim T6 now — #1767 deletes it anyway. The agent (user-delegated) chose (a) because the ticket gives T6 to another ticket.
- D-4: (a) move the shared cases to T7 — they survive #1767; (b) move them to T6 — they break again two tickets later. The agent (user-delegated) chose (a) because it is one edit in place of two.
- D-5: (a) five minutes for each command — a watcher shows, and a long suite is reported as not finished; (b) the lane's limit of 30 minutes — one watcher holds the onboard for half an hour. The agent (user-delegated) chose (a) because the human is waiting.
- D-6: (a) show and go on — a fresh clone without its packages can still be onboarded; (b) refuse a config with a red check — a repo whose tests are red today cannot be onboarded. The agent (user-delegated) chose (a) because the ticket says that onboard shows what fails.
- D-7: (a) diff against a copy — shows only what onboard changed, also in a file that git does not know; (b) `git diff` — mixes in edits from before. The agent (user-delegated) chose (a) because it costs one line.
- D-8: (a) one yes for the removed keys, and each value moves to the place that the migration page gives — the page stays the one list; (b) one yes, with the moves listed in the skill — a second list that can drift from the page; (c) a yes for each key — up to nine questions about dead keys; the build chose (a) because the human sees the list and no value gets lost.
- D-9: (a) read the names at run time — a repo that renames a label needs no new workflow; (b) write the names in at the onboard — no checkout, but a renamed label is never removed. The agent (user-delegated) chose (a) because the keys stay in the config and today's script does this.
- D-10: (a) red on a missing label — says that the config or the repo is wrong; (b) ignore it — a wrong name then stays unseen. The agent (user-delegated) chose (a) because the ticket wants two plain commands.
- D-11: (a) keep the markers and widen one — the two steps cannot drift apart; (b) drop them — nothing compares two copies of the same lines. The agent (user-delegated) chose (a) because it adds no code.
- D-12: (a) one case in the present suite — it runs what a repo gets; (b) no test — a wrong step shows only when an issue closes. The agent (user-delegated) chose (a) because the step writes to the tracker.
- D-13: (a) no call and no question — the versions are always `latest`; (b) keep the call to show the newest release — a network read that decides nothing. The agent (user-delegated) chose (a) because the question goes.
- D-14: (a) propose the change on the screen — the present warning stays true; (b) leave a pinned repo alone — the warning then names a way that does not exist. The agent (user-delegated) chose (a) because a re-onboard asks before each change.
- D-15: (a) only the two branches — a repo that follows a ref is checked as today; (b) also the check of settings against lockfile — a half-done change of the ref goes unseen. The agent (user-delegated) chose (a) because the ticket names version drift only.
- D-16: (a) leave the base fixtures — they carry a pinned repo, which is still legal; (b) move them to a repo on `stable` — about 40 scenarios change for nothing. The agent (user-delegated) chose (a) because the trial shows that they pass.
- D-17: (a) 3.5, 4.1 and 6.7 — the three that the approved study names; (b) the opt-out scan in place of 4.1 — it tells of a plugin that another one needs. The agent (user-delegated) chose (a) because the study is what the operator approved.
- D-18: (a) delete what lost its reader — no dead code; (b) keep all of it — the next reader looks for its use. The agent (user-delegated) chose (a) because CLAUDE.md asks for it.
- D-20: (a) the whole section with the `configVersion` line — the lint says the same with the same page; (b) keep that line — a second place for one rule. The agent (user-delegated) chose (a) because without `dev-pipeline` nothing reads the config.
- D-21: (a) the two present checks — a record that falls behind is named with its fix; (b) a new line for each project record — the warning that the ticket removes comes back. The agent (user-delegated) chose (a) because a record of the current version does no harm yet.
- D-22: (a) keep the case in a repo on `stable` — it guards which record is judged; (b) drop it — a wrong choice there would pass. The agent (user-delegated) chose (a) because that code stays.
- D-23: (a) always uninstall and install — right with and without a user record; (b) ask first which record exists — two paths for one result. The agent (user-delegated) chose (a) because the skill itself says that an install does nothing when the plugin is there.
- D-24: (a) keep the clean-up — it is what the warning promises; (b) drop it — the warning never goes away. The agent (user-delegated) chose (a) because the ticket keeps the warning.
- D-25: (a) look for the plugins folder — no process, no parser; (b) ask `claude plugin list` — starts a second Claude at each session start. The agent (user-delegated) chose (a) because an uninstalled plugin that leaves its folder behind is a small loss.
- D-27: (a) run the command out of the skill — it tests what a repo gets; (b) no test — a quoting mistake reaches each repo. The agent (user-delegated) chose (a) because teammates act on the line.
- D-28: (a) one line in the file — the message leads to an answer; (b) the command in the message — it is long, and the file explains more. The agent (user-delegated) chose (a) because the ticket asks for one line that says where to look.
- D-29: (a) replace the entry — one message at a session start; (b) leave the old one — a repo with both prints twice. The agent (user-delegated) chose (a) because the merge rule of today only adds.
- D-31: (a) no file, and a present one that sets a prefix is deleted — the lane reads a missing file as "use the team's prefix"; (b) write `{}` over a present file — it leaves a file that says nothing; (c) leave a present file — runs keep the old prefix against the answer; the build chose (a) because the answer then takes effect and no empty file stays.
- D-32: (a) remove the marker — one copy is left; (b) keep it — the lockstep check goes red. The agent (user-delegated) chose (a) because only that passes.
- D-33: (a) keep the example — the release script needs no change; (b) remove the section — a team that pins by hand finds nothing. The agent (user-delegated) chose (a) because a pinned repo stays legal.
- D-34: (a) only sentences that this change makes false — a small diff; (b) shorten the pages now — #1771 edits them again. The agent (user-delegated) chose (a) because the epic has a ticket for the docs.
- D-35: (a) a commit by hand — the review sees the whole change; (b) the build tries — it cannot write there, and the run goes red. The agent (user-delegated) chose (a) because only that works.
- D-36: (a) a trial by the calling session — it shows the result that the ticket asks for; (b) the unit suites only — they do not run the skill. The agent (user-delegated) chose (a) because no suite can show it.
- D-37: (a) `feat` — onboard does something new; (b) `refactor` — a patch for a visible change; (c) a breaking title — no consumer has to act. The agent (user-delegated) chose (a) because CLAUDE.md asks for the honest verb.
- D-38: (a) one bullet — leftovers can be deleted with a clear mind; (b) none — the old step in `v2-to-v3.md` names a file that is gone. The agent (user-delegated) chose (a) because that step would fail.
- D-39: (a) a limit — a growing replacement shows early; (b) none — a parser can grow back. The agent (user-delegated) chose (a) because the ticket is about less code.
- D-40: (a) only the proposed commands — a re-onboard for one key is quick, and a kept command that is red stays unseen; (b) every command in the config — a red one shows, and each re-onboard can take 25 minutes; the build chose (a) because the lane runs the kept commands in every round already.
- D-41: (a) keep both values, and propose the change only where `doctor` sends people to onboard — a supported setup stays, and the text of `doctor` stays true; (b) propose `stable` with auto-update to each repo without auto-update — a repo on `main` by choice must say no at each re-onboard; the build chose (a) because the operator asked that a re-onboard keep what the repo has.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-4, D-12, D-22 and D-27 name the tests. D-36 covers the first line of "Done when", and D-30 the second.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The review screen of a first onboard | decided (D-5) |
| S-2 | The review screen of a re-onboard | decided (D-7) |
| S-3 | The unclaim workflow that a repo gets | contract (D-10) |
| S-4 | This repo's unclaim workflow | decided (D-11) |
| S-5 | The line at a session start | decided (D-25) |
| S-6 | `doctor` on a repo that follows a ref | decided (D-15) |
| S-7 | `doctor` on a pinned repo | decided (D-15) |
| S-8 | `doctor` on a project-scope record | decided (D-21) |
| S-9 | `local-dev-refresh`, its step on project records | decided (D-23) |
| S-10 | Repos that hold the older scripts | decided (D-30) |
| S-11 | The lockfile and its shape | out-of-scope — it stays as it is |
| S-12 | The test-runner proposal and the Java proposal | out-of-scope — the ticket keeps both here |
| S-13 | `detect.sh`, `pin-resolve.sh` and the `review-context.md` scaffold | out-of-scope — the ticket keeps them |

## Checks

- test -z "$(git grep -lE 'config-diff-guard|scope-shadows|check-extensions|extension-manifest|known-extensions|templates/consumer/second-shift-(doctor|unclaim)(-selftest)?[.]sh' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations' ':!.claude/tools')"
- test -z "$(git ls-files 'plugins/second-shift/templates/consumer/*.sh' 'plugins/second-shift/skills/doctor/tools/check-extensions*' 'plugins/second-shift/skills/doctor/tools/scope-shadows*' 'plugins/second-shift/skills/onboard/tools/config-diff-guard*')"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs a short edit, with four points to settle and seven warnings. D-9, D-15, D-17 and D-23 settle the points. D-6, D-7, D-8, D-14, D-29, D-31 and D-33 settle warnings. No implementability-probe, because the ticket has no AC block.

Split: not split. Almost all of the change is deletion, both large scripts were cut on trial, and the parts share the onboard skill and one suite. If the build finds that it does not fit, the seam is items 1, 2, 3 and 5 first, then items 4 and 6.

Explore: done. Searched for every caller on main at `2bb588a8`. Cut `config-grill.sh` and `doctor.sh` on a trial copy and ran their suites. Ran the session-start command on two kinds of folder. The builds that land first are not in that tree.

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
