# Decision record — #1770 One version for all plugins, and the changelog lives in the GitHub releases

Receipt: v8

## Summary

Each release writes the marketplace version into every `plugin.json`. The GitHub release carries the entries that `CHANGELOG.md` held, and that file goes. The release stamps, the bump check, the migration-document gate and the scope check of the release pull request go too. The earlier tickets of the epic merge first, so find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The four items under the ticket's "What goes" go. The items under "What stays" stay. Nothing beyond what the ticket names replaces them. | user-answered | intent |
| D-2 | How the release version is made | The highest level of the commits since the last tag that touch a plugin, applied to the marketplace version at that tag. A breaking commit is a major. `apply` writes the result into each `plugins/*/.claude-plugin/plugin.json` and into `marketplace.json`, also for a plugin that did not change. The max rule goes. Changed in build: the row said "all commits", and a commit that touches no plugin has no entry in the notes (D-6), so its level stays out as it does today. | user-delegated | intent |
| D-3 | Whether the first release lowers a plugin version | It does not. run: `jq -r .version plugins/*/.claude-plugin/plugin.json` → 8.1.1, 9.8.1, 20.2.1, 8.18.0, 12.19.2, 14.14.0, with the marketplace at 20.2.1. No plugin is above the marketplace, and the next marketplace version is higher than 20.2.1 | codebase-derived | fact |
| D-4 | Whether the smaller derive works | Yes. run: `a trial derive-release.sh of 340 lines in a scratch clone at v20.2.1, with one feat commit` → each plugin and the marketplace at 20.3.0, the pin example at v20.3.0, the entry in the notes, a second apply changes nothing, and NOTHING_TO_RELEASE after the tag | codebase-derived | fact |
| D-5 | What the release notes hold | `release-notes` prints "What breaks", then the upgrade recipe, then `## Changes`. That section has one heading for each touched plugin, and under it one entry for each commit that touched the plugin. The heading has the plugin's name and no version. It says `removed` when the plugin has no manifest any more. | user-delegated | intent |
| D-6 | Which commits get an entry | The same as today: each commit that touches a plugin, under each plugin that it touches. `Changelog: none` gives the subject only. A commit that touches no plugin gets no entry, also when it has a trailer. A plugin without a commit gets no heading. When no plugin changed, there is nothing to release. | user-delegated | intent |
| D-7 | Whether the entries are the same and fit | Yes. run: `old and new script on the commits of v18.0.0, v20.0.0 and v20.2.0` → the same number of bullets each time (78, 60, 20). The longest notes have 49,114 bytes. GitHub allows 125,000 characters in a release | codebase-derived | fact |
| D-8 | The scope of a breaking title | It no longer decides anything. The code for it goes, and so does the paragraph in `CLAUDE.md` and in `docs/releasing.md` that asks for it. The `**BREAKING:**` line shows in the entry of that commit under each plugin that it touches. | user-delegated | intent |
| D-9 | The text of the release pull request | One line replaces the version table: from, to and level. The preview of what breaks and the list of commits without a trailer stay. It does not hold the entries. The checklist says how to print them on `main`: `bash scripts/derive-release.sh release-notes`. | user-delegated | intent |
| D-10 | The checklist items | The migration item says: read the preview, and correct wrong text in the GitHub release after publishing. The comment about replaced human commits in `release-pr.yml` stays. The item on the migration document stays without "(CI gates this)". The other items stay as they are at that time. | user-delegated | intent |
| D-11 | The `manifest` mode | It stays, because the suite reads it. `plugins` becomes a list of the touched names, and `majorPlugins` goes. | user-delegated | intent |
| D-12 | The absorbed section | It goes whole, with `pr_covered` and the hand-written "(in progress)" form. | user-delegated | intent |
| D-13 | How the frozen-files check lets this pull request through | The rows for `CHANGELOG.md` and for the `release` stamps go, because nothing writes these files any more. The rows for the `plugin.json` versions and the marketplace version stay, with the pass for a whole deleted plugin. Changed in build: the workflow notice is not named any more, because an earlier merged change already removed it from the script. | user-delegated | intent |
| D-14 | Which copy of the check judges this pull request | Its own copy. run: `sed -n '/^  pr-gates:/,/check-frozen-files/p' .github/workflows/ci.yml` → a plain `actions/checkout@v5` and then `bash scripts/check-frozen-files.sh "origin/$BASE_REF"`, so the script comes from the merge of the pull request | codebase-derived | fact |
| D-15 | The readers of the stamp | Each reads `version` in the `plugin.json` of its own plugin: `run.sh`, `verdict-join.sh`, `review-lead` (two places), and the skills `review`, `shakedown` and `frame-compare`. The sentences for an absent stamp go. `run.sh` and `verdict-join.sh` still show no version when the file cannot be read. The lines that carry the version keep their form. | user-delegated | intent |
| D-16 | The test seam `RUN_RELEASE_FILE` | It goes. Case `(rel)` in `run-selftest.sh` expects the version of the real `plugin.json`. Case `(rel0)` goes. The telemetry case of `verdict-join-selftest.sh` reads `plugin.json` too. | user-delegated | intent |
| D-17 | What a lockfile and `doctor` compare | Each plugin with its own entry, by name. No code assumes that the numbers differ. run: `grep -nE 'plugin.json\?ref\|semver_lt "' plugins/second-shift/skills/onboard/tools/pin-resolve.sh plugins/second-shift/skills/doctor/tools/doctor.sh` → one read of `plugins/$p/.claude-plugin/plugin.json` at the release ref for each name, and two comparisons, each of one plugin's installed version with its own wanted version | codebase-derived | fact |
| D-18 | A lockfile that is pinned today | It stays right at its own tag. At the next upgrade each plugin gets the same number. Nothing in `doctor`, `onboard` or `pin-resolve.sh` changes. | user-delegated | intent |
| D-19 | Plugin dependencies | They carry no version. run: `jq -c .dependencies plugins/*/.claude-plugin/plugin.json` → names only, or null | codebase-derived | fact |
| D-20 | The release pull request in `ci.yml` | The jobs `release-scope` and `release-pr-gates` go. `selftests-ubuntu` skips on a pull request from `release/next` of this repo, and runs in each other case, a fork with that branch name included. `release-base-swept` runs exactly where the sweep skips. `lint-and-selftests` keeps its rule: a skipped sweep passes only when `release-base-swept` is green. | user-delegated | intent |
| D-21 | How `release-base-swept` finds its commit | It asks the compare API for the merge base of `main` and the head commit, as `release-scope` does today. It needs `contents: read` beside `actions: read`. The wait and its messages stay. | user-delegated | intent |
| D-22 | What is lost there | A hand edit on `release/next` merges without a sweep. The next derive erases such an edit anyway. | user-answered | intent |
| D-23 | The scripts that go | `check-plugin-version-bumps.sh` with its suite, and `check-configversion-migration-doc.sh` with its cases in `derive-release-selftest.sh`. | user-answered | intent |
| D-24 | The tests of the derive | The fixture starts with plugins of different versions, all at or below the marketplace. The suite proves: every plugin gets the release version, also one that did not change; feat, fix and breaking give their level; the notes have each entry; a removed plugin has its heading. Cases on absorbing, the max rule, scopes and stamps go. | user-delegated | intent |
| D-25 | The tests of the frozen-files check | A version edit alone is refused, also beside a workflow edit. The two stamp cases go. No case proves the deletion of `CHANGELOG.md`, because this pull request's own `pr-gates` job proves it once. | user-delegated | intent |
| D-26 | The tests of the workflow | The `release-scope` cases in `check-workflows-selftest.sh` go. One case runs the step of `release-base-swept` with a fake `gh`: a green run of `main` at the merge base passes, a red one fails. | user-delegated | intent |
| D-27 | The docs | `docs/releasing.md`, `CLAUDE.md`, `README.md`, `docs/team-rollout.md`, `docs/migrations/README.md`, `docs/testing.md` and the comments in `ci.yml`,  `release-pr.yml` and `check-changelog-trailer.sh` follow. Where a reader was sent to `CHANGELOG.md`, the text points to the GitHub releases. Pages of older releases show only what breaks. In `docs/migrations/README.md`, a sentence on a gate for the migration document goes too. The PR body names the last tag that holds the file. No doc does. | user-delegated | intent |
| D-28 | A release while this ticket is built | It changes `CHANGELOG.md` and the stamps on `main`, and a rebase then stops on files that the branch deleted. The answer to such a conflict is always the deletion. No version is edited by hand. | user-delegated | intent |
| D-29 | PR title and trailer | `feat: one version for all plugins, and the GitHub release lists every change`. Not breaking, because no consumer has to act. The `Changelog:` entry says that each plugin now has the release version, that the numbers jump once, and that `CHANGELOG.md` is replaced by the GitHub releases, with `Migration: none.` | user-delegated | intent |
| D-30 | `.claude/second-shift/review-context.md` of this repo | The build does not edit it, because a lane build cannot change a file in a subfolder of `.claude/`. The calling session commits the edit by hand after the build's first push. It drops the words "when the installed dev-pipeline carries a release stamp". The PR body says so. | user-delegated | intent |
| D-31 | The version that an install from `main` shows before the next release | The number that its `plugin.json` still has, for example 12.19.2 for review-toolkit. It is accepted. The next release corrects it. | user-delegated | intent |

Options weighed:

- D-1: (a) one version and no changelog file — a number no longer says which plugin changed, and each release downloads each plugin again; (b) keep both — six numbers that nothing reads. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) no max rule, and the level of the commits that touch a plugin, as today — each level has an entry in the notes that explains it; (b) no max rule, and the level of all commits — a breaking change to CI alone makes a major release whose notes do not show it; (c) keep the max rule — about 15 lines for a case that cannot occur. The agent (user-delegated) chose (a) because D-3 holds after each release too, and D-6 gives no entry to a commit that touches no plugin.
- D-5: (a) the entries last — the parts that a reader acts on stay on top; (b) the entries first — the recipe sits below a long list. The agent (user-delegated) chose (a) because the ticket says "in addition to what breaks".
- D-6: (a) the same commits as today — the ticket asks for the same entries; (b) also commits outside the plugins — the notes grow with changes that no consumer gets. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-8: (a) show the line under each touched plugin — one entry has one text; (b) keep the scope rule for the line only — a naming rule that no version needs. The agent (user-delegated) chose (a) because the line itself says what broke.
- D-9: (a) leave the entries out — a long release cannot pass the size limit of a pull request; (b) put them in — more to read before a merge, and 49,114 of 65,536 characters were used once. The agent (user-delegated) chose (a) because one command prints them.
- D-10: (a) correct the release text after publishing — it works today; (b) edit on the release branch — nothing reads that edit any more. The agent (user-delegated) chose (a) because the notes come from the commits.
- D-11: (a) keep it smaller — the suite needs it; (b) remove it — the suite must parse text. The agent (user-delegated) chose (a) because the ticket does not name it.
- D-12: (a) remove it — only the file used it; (b) keep the hand-written form — there is no place to write it. The agent (user-delegated) chose (a) because the ticket names it.
- D-13: (a) drop the rows and leave the workflow notice out — the check for `CHANGELOG.md` is part of what goes; (b) allow only the deletion — a rule that guards a file that is gone; (c) write the workflow notice again — it brings back what another change removed. The agent (user-delegated) chose (a) because a file added again would have no reader.
- D-15: (a) read `plugin.json` — it is in each installed plugin; (b) keep the stamps — a second copy of one number. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-16: (a) the real file — no seam; (b) a new seam for `plugin.json` — a setting for one test. The agent (user-delegated) chose (a) because the case needs no other value.
- D-18: (a) leave the lockfile alone — its shape still fits; (b) one number in the lockfile — each pinned repo must change its file. The agent (user-delegated) chose (a) because nothing breaks.
- D-20: (a) one condition on the branch and the repo — it is the condition of `pr-gates`; (b) keep a job that decides it — it is what the ticket removes. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-21: (a) ask for the merge base — it is the commit that the branch was cut from; (b) take the base commit of the event — it can be a later commit of `main`. The agent (user-delegated) chose (a) because today's check does the same.
- D-22: (a) skip always — a hand edit is not tested; (b) skip only for derived changes — it needs the scope check. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-23: (a) remove both — the checklist asks for the migration document, and a changed plugin always gets a new version; (b) keep them — neither was red in the last 300 red runs for a fault that can still occur. The operator (user-answered) chose (a) because the plan was accepted. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-24: (a) one fixture with the cases that are left — less test code; (b) turn the old cases around — they would guard rules that are gone. The agent (user-delegated) chose (a) because tests go with the code they test.
- D-25: (a) no case for the deletion — it happens once; (b) a case for it — it guards a file that is gone. The agent (user-delegated) chose (a) because CI shows it on this pull request.
- D-26: (a) one case for the step — its commit now comes from its own call; (b) no case — a fault shows first on a release pull request. The agent (user-delegated) chose (a) because a wrong answer lets an untested release through or blocks it.
- D-27: (a) change the texts here — no text names a file that is gone; (b) leave them to the docs ticket — the pages are wrong until then. The agent (user-delegated) chose (a) because `docs/releasing.md` stays after that ticket.
- D-28: (a) say how to resolve it — one sentence; (b) forbid releases during the build — the operator may need one. The agent (user-delegated) chose (a) because it costs nothing.
- D-29: (a) `feat` — a consumer sees new version numbers and fuller notes; (b) `chore` — it hides that change in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.
- D-30: (a) a commit by hand — the only way for that file; (b) leave it — the text names a stamp that is gone. The agent (user-delegated) chose (a) because other tickets of the epic do the same.
- D-31: (a) accept it — it lasts until one release; (b) read the marketplace version — it is not in an installed plugin. The agent (user-delegated) chose (a) because only an install from `main` shows it.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-16, D-24, D-25 and D-26 name the tests. D-24 proves the first two lines of "Done when". The first check below and the `pr-gates` job prove the third.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The version of each plugin in `claude plugin list` | decided (D-2) |
| S-2 | The GitHub release page | decided (D-5) |
| S-3 | The release pull request and its checklist | decided (D-9) |
| S-4 | The version in the `built-by`, `reviewed-by`, `verified-by` and `compared-by` lines | decided (D-15) |
| S-5 | The messages of the frozen-files check | decided (D-13) |
| S-6 | The checks on the release pull request | decided (D-20) |
| S-7 | A consumer's lockfile and `doctor` | decided (D-18) |
| S-8 | Links and texts that sent a reader to `CHANGELOG.md` | decided (D-27) |

## Checks

- test -z "$(git ls-files CHANGELOG.md 'plugins/*/.claude-plugin/release')"
- test -z "$(git grep -lE 'CHANGELOG[.]md|claude-plugin/release|check-plugin-version-bumps|check-configversion-migration-doc|release-scope|release-pr-gates|RUN_RELEASE_FILE|majorPlugins' -- . ':!docs/plans')"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs one more pass, with one blocker and nine gaps. D-13 settles the blocker. D-5, D-6, D-8 to D-10, D-15, D-20, D-21, D-27, D-30 and D-31 settle the gaps. The ticket calls `stable` a branch, and it is a tag. No implementability-probe, because the ticket has no AC block.

Split: not split. The four removals change the same script, its suite, one workflow and one doc, and nearly all of it is deletion.

Explore: done. Read the derive script, its suite, the frozen-files check, the three workflow files, each reader of the stamp, `doctor.sh` and `pin-resolve.sh` on main at `2bb588a8`. Ran a trial of the smaller script in a scratch clone.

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
