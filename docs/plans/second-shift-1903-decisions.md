# Decision record — #1903 A review by hand and onboarding keep their files in a folder that only the user can open

Receipt: v8

## Summary

`plain-review.sh out-dir` gives a folder inside a private folder of the user when the temp folder is not private. With a private temp folder, as on macOS, the path stays the same. The `onboard` skill keeps its temp files in one `mktemp -d` folder.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the default folder of a review by hand lies | In `<temp>/second-shift-<uid>/`, which `out-dir` makes with mode 0700. This holds only when the temp folder is not private. Private means: a folder that the user owns, whose own mode gives nothing to the group and to others. The parents of the temp folder do not count. A `TMPDIR` that is a link counts as the folder behind it. The last part stays `plain-review-<sha>`, so the `-pass-1` and `-outsider` folders lie there too. Folders of earlier reviews are not touched. From: F-8, F-27 | user-delegated | intent |
| D-2 | What happens when the name of the private folder is taken | There are ten fixed names, the plain one and then `.1` to `.9`. `out-dir` first takes the first one that is already private. Only when there is none, it takes the first one that it can make. So a name that becomes free in the middle of a review does not change the path. A link never counts as private here. A folder of the user with a wider mode counts as taken, and so does a private one that the user cannot write or enter. The mode of both stays. Fixed names let calls at the same time agree. When none can be had, `out-dir` prints the path of today, which is not private. This is the one case in which a later call can print another path: when one of the ten names becomes free in between. That is accepted, because a saved path or a stop would be the only ways out. From: F-21 | user-delegated | intent |
| D-3 | The command `out-dir` | `out-dir <head-sha>`. Inputs: the sha in hex, required. `TMPDIR`, optional, else `/tmp`. Outputs: one line with the path, and exit 0. New: it makes the temp folder when it is missing, as `run` does today, before it looks at the mode. Errors: 2 for a sha that is not hex, as today. No other error. When no folder can be made, `run` fails on the path with its present exit 2. From: F-5, F-19 | user-delegated | intent |
| D-4 | Readers that need no change | The review skills read the path from `out-dir`. The sweep accepts `plain-review-<sha>` at any depth. run: ``git grep -lE 'plain-review\.sh"? out-dir\|plain-review-\[0-9a-f' -- plugins ':!*selftest*'`` → `sweep.mjs`, both review `SKILL.md` files, `plain-review.sh` and the `fake-claude.sh` of the replay kit. run: `bash plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh` on a draft → exit 0. From: F-1, F-2 | codebase-derived | fact |
| D-5 | The replay kit | It spells the path itself and never calls `out-dir`. `start_boxed` in `replay.py` makes `<work>/tmp` with mode 0700, so that the path stays. No other edit in the kit. run: `bash replay-lead-selftest.sh` on a draft → exit 0, and 4 cases fail when this edit is left out. From: F-1, F-3, F-28 | user-delegated | intent |
| D-6 | Where onboarding keeps its temp files | In one folder from `mktemp -d`, made once in Step 0. The session writes the printed path in place of `<tmp>` in each command, because a shell variable does not last. The folder holds the copy of the present config, the draft of Step 3 and the three files of Step 5. The commands and the loop stay the same otherwise. From: F-13, F-14, F-15, F-16, F-17, F-24, F-30 | user-delegated | intent |
| D-7 | No test for the onboard criterion | AC-4 is exempt. It is only instruction text in `onboard/SKILL.md`, and the repo allows no test of the presence of prose. The review reads the diff. From: F-18 | user-delegated | intent |

Options weighed:

- D-1: (a) a private folder in the temp folder, only when that one is not private — one more folder level on a shared host, and no change on macOS; (b) the same folder always — one rule, but the path moves for everyone; (c) mode 0700 on the folder that `run` makes — fewer lines, but it does not answer a taken name; (d) a cache folder in the home — a session would read the instruction files above it. The agent (user-delegated) chose (a) because it covers the whole ticket and changes nothing where the temp folder is private.
- D-2: (a) ten fixed names — one loop, no saved state, and the path of today when none can be had; (b) a random name that later calls look up — always a free name, but in a draft calls at the same time got different folders; (c) stop with a message — the ticket rules it out. The agent (user-delegated) chose (a) because the sessions of one review start at the same time.
- D-3: (a) the exits and the one line stay — installed versions of `review-lead` go on; (b) a new exit when no private folder can be had — those versions would stop. The agent (user-delegated) chose (a) because the ticket allows no new stop.
- D-5: (a) the kit makes its temp folder private — one line, and old runs compare with new ones; (b) the kit asks `out-dir` for the path — more edits, and a run of an old commit needs the old path. The agent (user-delegated) chose (a) because it is the smaller edit.
- D-6: (a) one `mktemp -d` folder whose path the session carries — no script change; (b) a fixed private folder as in D-1 — a second place for the same rule; (c) also tie the run of the check to its fetch — the loop already waits for the line `config-lint: OK`, and a new folder holds no older file. The agent (user-delegated) chose (a) because no later session has to find the folder again.
- D-7: (a) exempt, the review reads the diff — no test; (b) a test that searches the skill text — the repo rules it out. The agent (user-delegated) chose (a) because only a real session could show the behavior.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: in a temp folder of mode 1777 and with no `--out`, `run` and a `-pass-1` run write their files below one folder of mode 0700. Several `out-dir` calls at the same time and a later one print that same path, which ends in `plain-review-<sha>`
AC-2: the same holds when a link to another folder has the first name. That folder stays empty. The path also stays the same when that link goes away before the last call. The link stands in for a name that another account holds. A folder of the user with a wider mode counts as taken too, and so does one of mode 0500. With that one in a shared temp folder that can be written, `run` still ends as it does today
AC-3: with a temp folder of mode 0700, `out-dir` prints the path of today. With one that cannot be made or written it prints the path of today and exits 0. A sha that is not hex gives exit 2
AC-4: exempt — instruction text in `onboard/SKILL.md`, which no test can prove (D-7)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `plain-review.sh out-dir`, called by the review skills | contract (D-3) |
| S-2 | The default folder of a review by hand | decided (D-1, D-2) |
| S-3 | The sweep and the replay kit, which know the path | decided (D-4, D-5) |
| S-4 | The temp files of onboarding | decided (D-6) |
| S-5 | `run` with its own `--out` folder | out-of-scope — it works as today |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID bash plugins/dev-pipeline/tools/plain-review-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID bash plugins/review-toolkit/evals/review-replay-eval/replay-lead-selftest.sh`

## Intake steps

Requirements: unattended. This intake rewrote the ticket text, which the orchestrating session had written, and added AC-1 to AC-4. spec-reviewer: no blocker, 5 warnings, all taken into the ticket text. One of them showed that calls at the same time disagreed in the first draft, and D-2 changed for it. Plan questions: NONE. implementability-probe: complete. 2 guess-points, on a name that becomes free and on a linked `TMPDIR`. Both are settled in favor of the ticket text, in D-2 and D-1.

Split: not split. The work fits one small PR.

Explore: done. Read `out-dir`, `run` and their readers, the replay kit, the sweep and the `onboard` skill at 07d8eec7. The ticket matches one way, data out, because the folder keeps another account of the machine out. The outsider questions were answered, and AC-2 states the refusal. A draft in a worktree adds 30 and removes 12 lines, and its tests add 15 and remove 1. In a Debian container with two accounts, the second account could not read or move the files. Twenty calls at the same time agreed, also with the first name taken. Not run: a real paid session, the replay kit with its real sandbox, and onboarding in a session.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: started by the orchestrating session, because this intake has no Workflow tool
Lenses: folder-name-readers opus 6 · second-account-probe opus 6 · onboard-as-executed opus 6 · private-place-options opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | folder-name-readers | `out-dir` has readers in both review skills, the sweep, the replay kit and three suites (`git grep out-dir`) | new | became D-4, D-5 |
| F-2 | folder-name-readers | The sweep knows a blind session by the path part `plain-review-<sha>`, at any depth (`sweep.mjs:734`) | new | became D-4 |
| F-3 | folder-name-readers | The replay kit spells `<work>/tmp/plain-review-<head>` itself (`replay.py:891`) | new | became D-5 |
| F-4 | folder-name-readers | `out-dir` only prints today. A change for the default folder alone leaves out the two sibling folders (`plain-review.sh:579`) | already-had | already had — D-1 |
| F-5 | folder-name-readers | Released versions of `review-lead` need one line and exit 0 from `out-dir` (`plain-review-tools.sh:36`) | new | became D-3 |
| F-6 | folder-name-readers | A plugin update between the start and the read of one review can change the path (`review-lead/SKILL.md:609`) | not material | not material — once, at the update, and only with a shared temp folder |
| F-7 | second-account-probe | The umask of the caller decides the mode of a new folder (`plain-review.sh:601`) | already-had | already had — D-1 |
| F-8 | second-account-probe | A folder that exists keeps its mode (`plain-review.sh:601`) | new | became D-1 |
| F-9 | second-account-probe | `run` uses a folder that exists, of whatever kind (`plain-review.sh:601`) | already-had | already had — D-2 |
| F-10 | second-account-probe | The join reads what lies in the default folder (`review/SKILL.md:694`) | not material | not a row — D-1 and D-2 cover the folder |
| F-11 | second-account-probe | The session reads its prompt and diff from the default folder (`plain-review.sh:622`) | not material | not a row — D-1 and D-2 cover the folder |
| F-12 | second-account-probe | What happens when the fixed name is already taken needs a decision (`plain-review.sh:579`) | already-had | already had — D-2 |
| F-13 | onboard-as-executed | Onboarding also names a draft config and a copy of the present config (`onboard/SKILL.md:58`, `:307`) | new | became D-6 |
| F-14 | onboard-as-executed | The onboard commands have no fallback for an unset `TMPDIR`, and then they fail (`onboard/SKILL.md:366`) | new | became D-6 |
| F-15 | onboard-as-executed | The onboard fetch and the run of the check are separate commands (`onboard/SKILL.md:366`) | new | became D-6 |
| F-16 | onboard-as-executed | A shell variable does not reach the next Bash call (`onboard/SKILL.md:366`) | new | became D-6 |
| F-17 | onboard-as-executed | The onboard files work from any one folder, with no change of a script (`config-lint.sh:14`) | new | became D-6 |
| F-18 | onboard-as-executed | No suite runs the onboard commands (`git grep TMPDIR/config-lint`) | new | became D-7 |
| F-19 | private-place-options | `run` already ends with exit 2 when it cannot make its folder (`plain-review.sh:601`) | new | became D-3 |
| F-20 | private-place-options | Option: a folder of the user with mode 0700 in the temp folder, made by `out-dir` (`plain-review.sh:579`) | already-had | already had — D-1 |
| F-21 | private-place-options | Option for a taken name: a fixed list of names needs no saved state (`plain-review.sh:595`) | new | became D-2 |
| F-22 | private-place-options | Option: a cache folder in the home adds failures of its own (`plain-review.sh:604`) | new | not a row — an option in D-1 |
| F-23 | private-place-options | Option: the runtime folder of the system is not always there (XDG base directory specification) | not material | not material — it needs the same fallback as D-1 |
| F-24 | private-place-options | The repo uses `mktemp -d` for private folders, and doctor tests owner and link (`doctor.sh:53`) | new | became D-6 |
| F-25 | premortem | The two sibling folders must be private too (`review-lead/SKILL.md:674`) | already-had | already had — D-1 |
| F-26 | premortem | A taken name leaves use, refusal or another name, and a refusal is ruled out (`plain-review.sh:601`) | already-had | already had — D-2 |
| F-27 | premortem | A later review of the same head would use its old folder again (`plain-review.sh:608`) | new | became D-1 |
| F-28 | premortem | Readers that spell the path themselves break when it moves (`replay.py:984`) | new | became D-5 |
| F-29 | premortem | A session under the home folder reads the instruction files above it (`review-replay-eval/README.md:219`) | new | not a row — an option in D-1, and a limit of the ticket |
| F-30 | premortem | Onboarding needs its folder to last from call to call, for all its files (`onboard/SKILL.md:307`) | new | became D-6 |

### Snapshot

    # Snapshot — #1903

    Written after the brief of the orchestrating session and the pool had been read in one step. It holds only what the ticket text and the code give.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where the default folder of a review lies | a folder of the user with mode 0700 in the temp folder, for the two sibling folders too |
    | D-2 | What happens when that name is taken | open: the ticket allows no new stop |
    | D-3 | Onboarding | one `mktemp -d` folder for the three files of Step 5 |

    Facts: `out-dir` prints one path from `TMPDIR` and the sha. `run` makes the folder with `mkdir -p`. Both review skills add a suffix to the path of `out-dir`.

</details>
