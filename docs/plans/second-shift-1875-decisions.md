# Decision record — #1875 The replay kit installs no zod version with the open memory alert

Receipt: v8

## Summary

The replay kit gets an `overrides` entry that lifts `zod` to 4.6.6, and its lock file follows. The alert GHSA-mrhx-c7xc-m3w5 closes after the merge. The sandbox of the kit works as before.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a test, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the kit gets a fixed `zod` | The kit's `package.json` gets `"overrides": { "zod": "4.6.6" }` after `dependencies`. The version is exact, as for the sandbox package. 4.6.6 is the first fixed version. Accepted: the entry stays until a person removes it. | user-delegated | intent |
| D-2 | What changes in the lock file | Three lines of `node_modules/zod`. `version` is `4.6.6`. `resolved` is `https://registry.npmjs.org/zod/-/zod-4.6.6.tgz`. `integrity` is `sha512-4UmzQUF5fxvfcYHlbjBmejU+w+hbDnWFx4aS8kBx7nPBHcO2SqPbpAG8snbdg+Xse4pRefR98hgjFgIMCI/UhA==`. An edit by hand is enough, because a build session may not run `npm`. A lock file made from nothing is wrong: it also moves `node-forge`. run: `npm install --package-lock-only --ignore-scripts` → with D-1 in place and over the present lock file, these three lines differ alone, and `npm ci` then installs. From: F-16 | codebase-derived | fact |
| D-3 | Whether the sandbox works with 4.6.6 | Yes on macOS. The kit's own start test passes. Reads, writes, hosts and the exit code give the same output as with 3.25.76. The package imports only `zod/v3`, which 4.6.6 still has. Linux was not tried at intake. The trial script calls `check_sandbox` and `start_boxed` of `replay.py` for seven commands. run: `python3 -B box.py <kit folder>` → the same output for both installs | codebase-derived | fact |
| D-4 | What a checkout with an older install gets | No message. It keeps 3.25.76 until `npm ci` runs there again. The kit compares only the version of the sandbox package. Accepted, because the kit never runs the function that the alert names. From: F-13, F-26 | user-delegated | intent |
| D-5 | What proves the change | No new test. `npm ci` fails when the two files disagree. The suite of the sandbox runs with the real package in CI on Linux, and in the check below on the Mac of the run. The check also reads the installed version. From: F-16, F-19, F-21, F-27 | user-delegated | intent |
| D-6 | What the PR and the commit say | The PR body says that the sandbox loads only `zod/v3`, and that the fix is in the version 4 code. So the change closes the alert and changes no exposure. It also says to run `npm ci` in the kit again. The commit has `Changelog: none`. From: F-6 | user-delegated | intent |

Options weighed:

- D-1: (a) an exact `overrides` entry — the sandbox package gets a major version above the one that it asks for; (b) wait for a sandbox release that allows it — no release does, and the alert stays open; (c) `zod` as a direct dependency — the sandbox keeps its own 3.25.76, and one case of the suite turns red. The agent (user-delegated) chose (a) because the sandbox works with it.
- D-4: (a) No new mechanism: the install step that the README has (`plugins/review-toolkit/evals/review-replay-eval/README.md:18`) — an old install goes unnoticed; (b) the kit also compares the version of `zod` — one more stop for no gain in safety. The agent (user-delegated) chose (a) because the function of the alert never runs.
- D-5: (a) no new test — a later return to an old `zod` shows only as a GitHub alert; (b) one more condition in the version case of the suite (`replay-sandbox-selftest.sh:96`) — it repeats what `npm ci` refuses, and that case is about the sandbox package; (c) an alert check in CI — a new alert of any package then stops every PR. The agent (user-delegated) chose (a) because nobody meets a changed behavior.
- D-6: (a) say what the alert is about — one sentence more; (b) say only that the alert closes — a reader can think that the kit was exposed. The agent (user-delegated) chose (a) because the PR must not claim more than the change does.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: `npm ci` in the kit's folder succeeds and installs one `zod`, version 4.6.6, and the lock file differs from the base only in the `zod` entry
AC-2: after that install and with REPLAY_SANDBOX_REQUIRED=1, `replay-sandbox-selftest.sh` passes, its cases with the real package included

## Surface Inventory

No user-visible surface — this change renders nothing a user reads.

## Checks

- `npm ci --ignore-scripts --prefix plugins/review-toolkit/evals/review-replay-eval && grep -q '"version": "4.6.6"' plugins/review-toolkit/evals/review-replay-eval/node_modules/zod/package.json && env -u CLAUDE_CODE_SESSION_ID REPLAY_SANDBOX_REQUIRED=1 bash plugins/review-toolkit/evals/review-replay-eval/replay-sandbox-selftest.sh`

## Intake steps

Requirements: a ticket with no criteria. Intake wrote two criteria into it. spec-reviewer: no blocker and one warning, settled in AC-2. Plan questions: NONE. Probe: no guess-point, both criteria covered. Nobody could be asked in this intake.

Split: not triggered. The change is one entry and its lock file.

Explore: done. Read the kit's package files, its install test, its suite, both CI workflows and the advisory. Ran the sandbox with both versions.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The closing of the alert is PM-1.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: behavior-differential opus 6 · advisory-and-reachability opus 6 · install-state-walk opus 6 · proof-and-upkeep opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 1 · questions added 0

The caller ran the workflow once and passed the pool on, because a subagent has no Workflow tool. The snapshot holds what the caller measured itself. It was written down after the pool was in.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | behavior-differential | The sandbox package imports only `zod/v3`, which 4.6.6 still has (`dist/sandbox/sandbox-config.js:10`) | already-had | already had — D-3 |
| F-2 | behavior-differential | 36 settings files give the same result with both versions (`dist/utils/config-loader.js:57`) | not material | supports D-3 |
| F-3 | behavior-differential | A real start on macOS behaves the same with both versions (`replay.py:625`) | already-had | already had — D-3 |
| F-4 | behavior-differential | The fix is in the version 4 code and not in `zod/v3` | already-had | already had — D-6 |
| F-5 | behavior-differential | Two parts of the package that use `zod` were not run (`dist/cli.js:264`) | not material | the kit starts neither part |
| F-6 | behavior-differential | Is the change done when the alert closes, although the loaded code has no fix? | new | became D-6 |
| F-7 | advisory-and-reachability | The alert goes by version, and 4.6.6 is the first fixed one | already-had | already had — D-1 |
| F-8 | advisory-and-reachability | The fix touches only `zod/v4`, and the sandbox loads only `zod/v3` | already-had | already had — D-6 |
| F-9 | advisory-and-reachability | The sandbox's config loader treats a huge invalid list the same with both versions | not material | the kit writes its settings itself |
| F-10 | advisory-and-reachability | One input reaches a `zod` schema: the settings that the kit writes (`replay.py:642`) | not material | nothing for the build |
| F-11 | advisory-and-reachability | The settings file is in a folder that a run may write (`replay.py:607`) | not material | the kit writes it again before each start |
| F-12 | advisory-and-reachability | The sandbox starts on macOS with the v3 files of 4.6.6 | already-had | already had — D-3 |
| F-13 | install-state-walk | The version check of the kit passes an old install (`replay.py:474`) | new | became D-4 |
| F-14 | install-state-walk | `npm audit` is clean on an old install, and `npm ls zod` is not | not material | the PR body names `npm ci` |
| F-15 | install-state-walk | A fresh `npm ci` with the entry installs one `zod`, 4.6.6 | already-had | already had — D-2 |
| F-16 | install-state-walk | A half change makes `npm ci` fail, and a lock file made from nothing moves `node-forge` too | overturned (snapshot: "changes nothing else in it") | became D-2, D-5 |
| F-17 | install-state-walk | The alert clears by version, and the loaded code stays as it was | already-had | already had — D-6 |
| F-18 | install-state-walk | The sandbox refuses an invalid config with the same text in both versions | not material | supports D-3 |
| F-19 | proof-and-upkeep | A PR tests the real package on Ubuntu alone (`.github/workflows/nightly-guards.yml:3`) | new | became D-5 |
| F-20 | proof-and-upkeep | No test turns red when the lock file goes back to an affected `zod` | not material | weighed in D-5 |
| F-21 | proof-and-upkeep | A local run of the suite without a new `npm ci` proves nothing (`replay-sandbox-selftest.sh:190`) | new | became D-5 |
| F-22 | proof-and-upkeep | The sandbox loads only `zod/v3`, and the function of the advisory is in `zod/v4/core` | already-had | already had — D-6 |
| F-23 | proof-and-upkeep | No published sandbox version allows `zod` 4 | already-had | already had — D-1 |
| F-24 | proof-and-upkeep | Nothing proposes the next bump, and a direct dependency breaks a case (`replay-sandbox-selftest.sh:235`) | not material | weighed in D-1 |
| F-25 | premortem | The alert closes, and the loaded parser did not change | already-had | already had — D-6 |
| F-26 | premortem | The operator's checkout keeps 3.25.76, and nothing says so (`replay.py:468`) | new | became D-4 |
| F-27 | premortem | The PR is green, and macOS never ran the sandbox with the new `zod` (`ci.yml:138`) | new | became D-5 |
| F-28 | premortem | The lock file was made from nothing, and another package moved | not material | the same as F-16 |
| F-29 | premortem | `zod` became a direct dependency, and the suite turned red (`replay-sandbox-selftest.sh:235`) | not material | weighed in D-1 |
| F-30 | premortem | The sandbox refuses to start on invalid settings, so a misread cannot open it (`dist/cli.js:313`) | not material | supports D-3 |

### Snapshot

    - On main at 98de2064 the kit's lock file holds zod 3.25.76 through @anthropic-ai/sandbox-runtime 0.0.84, which asks for ^3.25.0. 0.0.84 is the newest version.
    - With "overrides": {"zod": "4.6.6"} in the kit's package.json, npm install writes a lock file with zod 4.6.6 and changes nothing else in it (12 lines).
    - The sandbox package imports zod/v3 only. zod 4.6.6 still ships that path.
    - replay-sandbox-selftest.sh with REPLAY_SANDBOX_REQUIRED=1 and the real package, on macOS: 59 passed, 0 failed with 3.25.76 and with 4.6.6.
    - Not tried: Linux. CI installs the kit's packages.
    - The advisory: first fixed version 4.6.6, range < 4.6.6. It is about the array parser of version 4, and the package uses the v3 path.

</details>
