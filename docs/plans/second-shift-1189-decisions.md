# Decision record — #1189 Consumers follow the latest release through Claude Code's own marketplace auto-update

Receipt: v6

## Summary

Doctor gets two new checks for a repo that follows a moving ref. The first says whether auto-update is on for second-shift on this machine. The second compares the installed plugins with the newest release. The upgrade recipe in the release notes stops asking a following repo for an upgrade PR. No new line changes doctor's exit code.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What is left of the ticket | Three parts: the auto-update state, the installed versions, and the recipe text. Consumers follow the `stable` tag, so no `latest` branch is built. Departs from the ticket's Scope as first filed (the body is amended): it asked for a `latest` branch and for onboard's two modes. The `stable` tag and onboard already ship that. | user-delegated | intent |
| D-2 | Which source says that auto-update is on | The order in the Claude Code docs. The first of the local, project and user settings that has a second-shift entry is the deciding entry, whole. Its boolean `autoUpdate` decides. Without one, the `known_marketplaces.json` entry decides, and no `autoUpdate` there means off. The line names the deciding file. Departs from the ticket's Scope item 3 as first filed (the body is amended): it read `known_marketplaces.json` alone, which gives a false WARN where the project settings turn it on. | user-delegated | intent |
| D-3 | The documented order | Settings come before `known_marketplaces.json`, and the highest-precedence settings entry is used whole. run: `curl -sSL https://code.claude.com/docs/en/plugins/loading.md https://code.claude.com/docs/en/settings-reference.md \| grep -cE 'entry\*\* in a settings file\|inherits none of its fields'` → 2 | codebase-derived | fact |
| D-4 | Environment variables that turn auto-update off | `DISABLE_UPDATES` or `DISABLE_AUTOUPDATER` set to `1` means off. So does any non-empty value of `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `0` included, as the env vars page says. This holds whatever the files say, unless `FORCE_AUTOUPDATE_PLUGINS` is `1`. The WARN names the variable. It does not send the user to the toggle, because Claude Code hides the toggle then. | user-delegated | intent |
| D-5 | WARN or note | Off is a WARN. An older install is a WARN. An unknown state and a failed lookup are each one note. On and current are OK. Nothing here is a FAIL, so the exit code stays as today. The WARN for off says to commit the project settings when the toggle changes them. | user-delegated | intent |
| D-6 | When the state is unknown | The marketplace is registered, no settings entry decides, and `known_marketplaces.json` is absent, is not JSON, has no second-shift entry, or holds a non-boolean `autoUpdate`. Doctor prints a note with the reason and no WARN. A non-boolean value in a settings entry counts as none. | user-delegated | intent |
| D-7 | Where the files are | `known_marketplaces.json` is under `CLAUDE_CODE_PLUGIN_CACHE_DIR`, else `CLAUDE_CONFIG_DIR/plugins`, else `~/.claude/plugins`. The user settings are under `CLAUDE_CONFIG_DIR`, else `~/.claude`. That path also serves the opt-out checks, in every repo. `DOCTOR_USER_SETTINGS` still wins, and a new `DOCTOR_KNOWN_MARKETPLACES` override wins for the other file. | user-delegated | intent |
| D-8 | How doctor learns the newest release | It runs onboard's `pin-resolve.sh` once for the installed plugins whose lockfile value is `latest`. Inputs: the lockfile's marketplace repo (required), those plugin names (required), an optional environment override for the `gh` command, which doctor sets from `DOCTOR_GH`. Outputs: today's JSON with `ref`, `refSource` and `plugins`. Errors: today's exit 1 when it cannot resolve, and exit 3 on wrong usage. | user-delegated | intent |
| D-9 | What doctor does today for the newest release | Nothing: it never reads a tag or a release. run: `grep -cE 'releases/latest\|ls-remote\|pin-resolve\|/tags' plugins/second-shift/skills/doctor/tools/doctor.sh` → 0 | codebase-derived | fact |
| D-10 | The suite stays offline | Every scenario runs with a fake `gh` through `DOCTOR_GH` and with a fixture for `known_marketplaces.json`. The default fake is offline, so the scenarios of today keep their output. The suite clears `CLAUDE_CONFIG_DIR`, `CLAUDE_CODE_PLUGIN_CACHE_DIR` and the four update variables of the caller. | user-delegated | intent |
| D-11 | Which repos get the new lines | A repo whose settings are present and that doctor does not call pinned today. This is wider than doctor's `FOLLOW` variable. A repo with no ref and no `autoUpdate` keeps its FAIL and gets no new line. A repo on `main` without `"autoUpdate": true` gets no new line, because its engineers update by hand. A repo that gets no new line makes no release lookup. | user-delegated | intent |
| D-12 | A maintainer machine registered on `main` | In a consumer repo it keeps today's WARN about the ref and also gets the new lines. A version ahead of the newest release is not reported. | user-delegated | intent |
| D-13 | The fix in the older-install WARN | The same commands as the existing lockfile drift lines, by record scope: `claude plugin update` for a user record, uninstall and install for a project or local record. It ends with `/reload-plugins`, so it does not set doctor's restart note. It adds that a WARN that comes back means auto-update does not reach this machine. | user-delegated | intent |
| D-17 | A registration on a release tag or a sha, or none | It gets no auto-update line, and today's lines about it stay. The older-install WARN then starts its fix with `claude plugin marketplace add <repo>@<ref>`, because an update alone serves the same release again. | user-delegated | intent |
| D-18 | A failed lookup | One note: the newest release could not be read, check `gh auth status` and the network. One unreadable plugin gives the same note, and no version is compared. `pin-resolve.sh` hides the error of `gh`, so doctor does not claim a cause. | user-delegated | intent |
| D-14 | Does auto-update follow a moved tag | The docs do not answer it. They only say that the check looks for new commits and clones again. run: `curl -sSL https://code.claude.com/docs/en/plugins/loading.md https://code.claude.com/docs/en/plugins/host-marketplace.md \| grep -ciE '(moved\|moving\|force-pushed) tags?'` → 0. The older-install WARN reports the outcome in both cases. | codebase-derived | fact |
| D-15 | The criterion about the next release | It moves to the post-merge checks as PM-1, because no diff can show it. | user-delegated | intent |
| D-16 | The recipe text | The recipe starts with the following repo: no PR, the plugins update in the background, and `/reload-plugins` applies them. The bump of the `ref` and the lockfile stays under it, for a repo pinned to a release. | user-delegated | intent |

Options weighed:

- D-1: (a) Build the three missing parts — small, and each one closes a gap of today; (b) Build the ticket as written — adds a second moving ref beside `stable`, which every consumer would have to move to; (c) Close the ticket — doctor stays silent on a machine that never updates. The agent chose (a) because the `stable` tag already does the job of the branch.
- D-2: (a) The documented order — a few more reads, and the answer agrees with Claude Code; (b) `known_marketplaces.json` alone — one read, and a false WARN on a machine that the project settings already turn on. The agent chose (a) because a false WARN sends every teammate to a toggle that is not needed.
- D-4: (a) Read the variables — one more condition; (b) Ignore them — doctor says OK on a machine where nothing updates. The agent chose (a) because the docs give them as an off switch for every marketplace.
- D-5: (a) WARN and note — the exit code stays a count of broken installs; (b) FAIL — a machine a few minutes behind a release makes doctor exit non-zero. The agent chose (a) because auto-update itself closes that gap in the background.
- D-6: (a) A note — says what is not known; (b) A WARN — claims a problem that nobody saw; (c) No line — hides that the check did not run. The agent chose (a) because the file is Claude Code's own and its shape can change.
- D-7: (a) Honor both variables — correct for a second account on one machine; (b) `~/.claude` only — reads the wrong account's state. The agent chose (a) because the docs define both variables.
- D-8: (a) No new mechanism: run `pin-resolve.sh` — needs `gh`, about 3 seconds, and loses the check when offline; (b) `git ls-remote` — needs no login, but a tag name does not give plugin versions; (c) Read the local marketplace clone — works offline, but the clone is as old as the install when auto-update is off. The agent chose (a) because it already returns each plugin's version at the newest release.
- D-10: (a) Reuse `DOCTOR_GH` — the suite's offline default covers the new call; (b) A `PATH` shim — a scenario that forgets it calls the network. The agent chose (a) because it is offline by default.
- D-11: (a) Following repos only — a pinned repo and a repo on `main` by choice see no change; (b) Every repo — a pinned repo would get a WARN for the version it chose. The agent chose (a) because the ticket says that pin mode behaves as today.
- D-12: (a) Keep today's WARN and add the new lines — an old install there is still found; (b) Skip the machine — a maintainer machine that stopped updating stays silent. The agent chose (a) because it needs no special case.
- D-13: (a) No new mechanism: the existing commands by scope — one more use of the same text; (b) Point to `/second-shift:local-dev-refresh` — shorter, but hides the commands when that plugin is the old one. The agent chose (a) because doctor prints exact commands.
- D-17: (a) Re-point first — the fix works; (b) The plain update commands — they change nothing on a tag. The agent chose (a) because doctor prints commands that work.
- D-18: (a) A generic note — no change to the error path of `pin-resolve.sh`; (b) Pass the `gh` error through — a more exact note, and a changed error text for onboard. The agent chose (a) because it is smaller and never names a wrong cause.
- D-15: (a) A post-merge check — the review does not score it; (b) A criterion — every review round would fail it. The agent chose (a) because it needs a real release.
- D-16: (a) Two cases in one recipe — each reader finds the case; (b) Remove the recipe — a pinned repo loses its steps. The agent chose (a) because pinned repos stay supported.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: a repo on `stable` whose deciding settings entry has no `autoUpdate`, with an entry without it in `known_marketplaces.json` gets a WARN with the toggle step, and doctor exits 0
AC-2: `true` in the project settings gives OK and names them although the machine's entry has no `autoUpdate`; `false` in the local settings gives the WARN and names that file; a local entry with no `autoUpdate` hides the `true` of the project settings; with no `autoUpdate` in the deciding entry, `true` in the machine's entry gives OK
AC-3: each of `DISABLE_UPDATES=1`, `DISABLE_AUTOUPDATER=1` and `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=0` gives a WARN that names it although the settings say `true`; with `FORCE_AUTOUPDATE_PLUGINS=1` as well, the line is OK
AC-4: with a registered marketplace and no deciding `autoUpdate` in the settings, an absent file, a file that is not JSON, a file with no second-shift entry and a string `autoUpdate` each give a note with the reason and no auto-update WARN
AC-5: doctor finds the file under `CLAUDE_CODE_PLUGIN_CACHE_DIR`, and under `CLAUDE_CONFIG_DIR/plugins` when only that is set; the user settings are read from `CLAUDE_CONFIG_DIR`, so an opt-out there is reported
AC-6: with a fake `gh` that serves a newer release, an old install gets a WARN with both versions, the tag and the update command, an equal or newer install keeps its OK line, a registration on a tag puts the re-point command first, and doctor exits 0
AC-7: with the offline fake `gh`, doctor prints one note that the newest release could not be read and says to check `gh auth status` and the network, keeps the "lockfile tracks latest" lines and exits 0
AC-8: the old install with auto-update off gives both WARNs in a repo on `stable`, and gives neither, with no release lookup, in a repo on a release tag and in a repo on `main` without `autoUpdate`
AC-9: `derive-release.sh release-notes` prints that a repo that follows `stable` needs no upgrade PR, and prints the `ref` and lockfile bump for a pinned repo

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Doctor line: auto-update on, off or unknown | decided (D-5) |
| S-2 | Doctor line: auto-update off by an environment variable | decided (D-4) |
| S-3 | Doctor line: an install older than the newest release | decided (D-13) |
| S-4 | Doctor line: the newest release could not be read | decided (D-18) |
| S-5 | Doctor output in a pinned repo | decided (D-11) |
| S-6 | `pin-resolve.sh`, called by doctor and onboard | contract (D-8) |
| S-7 | The upgrade recipe in a GitHub Release | decided (D-16) |
| S-8 | `docs/team-rollout.md`, "Upgrades" | decided (D-1) |
| S-9 | The session-start check in a consumer repo | out-of-scope — it stays an offline presence check. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body narrowed to what today's main lacks, then amended. spec-reviewer: no blockers. Its four warnings are resolved in D-2, D-6, D-17 and D-18. The probe found no blocking gap. Its three guess-points are resolved in D-4, D-13 and AC-1.

Split: not split. The register passes 10 rows, but they all shape two doctor checks and one text. The work fits one build session.

Explore: done. Read doctor, its suite and fixtures, onboard's `pin-resolve.sh`, the release scripts, the rollout docs and the current Claude Code plugin docs.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12.

Post-merge scan: moved one criterion to PM-1, the arrival of the next release on a machine.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
