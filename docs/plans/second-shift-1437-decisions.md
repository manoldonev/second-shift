# Decision record — #1437 Shakedown calls a fresh build stale after a commit, and cannot apply a temporary stub

Receipt: v6

## Summary

A commit no longer makes a fresh build or a fresh server count as stale in `/review-toolkit:shakedown`. After a yes to a plan that shows the exact edit, the session can apply a temporary edit and undo it at the end. The operator does the restarts. The change edits `plugins/review-toolkit/skills/shakedown/SKILL.md` only.

Open regions: OR-1, which files the build reads when its configuration does not show it. Default: the file counts.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When a build is stale | Compare only files that the build reads and that differ from the code HEAD had at build time. The build is stale when one is newer than the build output. The stop names a clean build that removes the old output first. The in-process boot uses the same rule. Departs from the ticket's part 1: it said that any tracked source file newer than the build output makes it stale, and this row leaves out files that did not change since the build. | user-answered | intent |
| D-2 | When a server that does not reload on change is stale | The rule of D-1, with the process start time in place of the build time. When the server runs a build, it is also stale when it started before the build output was written. | user-answered | intent |
| D-3 | Who applies and restores a temporary edit | The session does both, after a yes to a plan that shows the exact edit. The operator does the restarts. | user-answered | intent |
| D-4 | Places that the session may edit | Tracked code of a picked checkout, `node_modules` and `.env`. Never a sibling app's checkout. In `.env`, the session adds one setting at the end and later deletes only that addition. It never reads or copies the file's content. | user-answered | intent |
| D-5 | Prompts for a planned edit | No prompt after the yes. The plan shows the exact patch. One Bash command applies it, and the reversed command restores it. The restore fails when the operator changed those lines. An edit that the plan does not show goes through the Edit tool, so the hook asks first. | user-answered | intent |
| D-6 | Edits that the operator made outside the tracked files of the picked checkouts | The report also names a sibling app's uncommitted edits. For `.env` and `node_modules` it names the session's edits and what the prompt says. Departs from the ticket's part 2: it said that a stub in `.env` or `node_modules` is missing from the report, and this row leaves out the operator's own ones unless the prompt names them. | user-answered | intent |
| D-7 | An applied edit when the session ends early | Before it applies an edit, the session prints the command that undoes it. Preflight gets no new check for a leftover. | user-answered | intent |
| D-8 | A source file that was deleted since the build | It makes the build stale. A rename counts as a deletion. Use `--name-status`, because `--name-only` hides the old name of a renamed file. run: `git diff --name-only HEAD@{<build time>}` in a consumer checkout → lists the files that changed since its build. From: F-2 | user-answered | intent |
| D-9 | The session's edits before a later `Start?` | The session restores them first, as part of the existing cleanup. After a new yes it applies them again, and the operator restarts again. run: `grep -n "git can refuse the pull" plugins/review-toolkit/skills/shakedown/SKILL.md` → 203. From: F-16, F-18 | user-answered | intent |
| D-10 | Proof that the server loaded an edit in `.env` or `node_modules` | After each such edit, the run asks for a restart. It goes on only when the process started after the edit. This also holds for a server that reloads on change. After the restore, the last line of the report asks for one more restart. run: `git check-ignore .env node_modules` in a consumer checkout → both ignored. From: F-21, F-30 | user-answered | intent |
| D-11 | Files that the build reads, when its configuration does not show it | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. | deferred | open |
| D-12 | Whether the hooks need a change | No. The new git command is a plain read, and a Bash edit after the yes runs with no question. run: `grep -n "yes) exit 0" plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh` → 125 | codebase-derived | fact |
| D-13 | How the results count while a session edit is in place | As with a local stub that the operator applied: the same "Not run live", report and PR comment rules. run: `grep -n "Edits that appear in a checkout" plugins/review-toolkit/skills/shakedown/SKILL.md` → 365 | codebase-derived | fact |
| D-14 | How the run tells when a file was deleted | It uses the modification time of the nearest folder above the file that still exists. Added in build: a deletion that is not committed stays in the diff of D-8, so the run would stop again after each clean build. | user-delegated | intent |
| D-15 | A build or a server that is older than the git log of HEAD in the checkout | It counts as stale. Added in build: git then compares with a later commit, which can hide changed code. | user-delegated | intent |
| D-16 | An edit in `.env` that the plan does not show | It needs a changed plan and a new `Start?`. Departs from D-5: "An edit that the plan does not show goes through the Edit tool". Added in build: the Edit tool reads the file, and D-4 forbids that. | user-delegated | intent |
| D-17 | Whether `docs/privacy.md` changes too | Yes. It says what the skill can edit after a yes, and which edits the hooks ask about. Added in build: the Summary names only the skill file, and the old text of the document was no longer true. | user-delegated | intent |

Options weighed:

- D-1: (a) only changed code counts — no hook change, and it misses a stub that was built and then removed, as today; (b) any newer source file, as the ticket says — it needs a hook change, and a branch switch and back can give a false stop; (c) No new mechanism: skip commits in the HEAD time — loses an edit made after the build and then committed. The operator chose (a) because it was recommended: a commit or a branch switch usually gives no false stop.
- D-2: (a) same rule plus a build check — one more sentence in the row; (b) same rule only — a server that started before its build finished passes; (c) No new mechanism: keep the row — loses the fix for a server that does not reload. The operator chose (a) because it was recommended: the run must not test old code.
- D-3: (a) the session applies and restores — a session that dies leaves the edit; (b) the session applies and the operator restores — the edit stays until the operator removes it; (c) No new mechanism: the operator does both — loses the hands-off run. The operator chose (a) because it was recommended: it matches the hand-written prompt.
- D-4: (a) code, `node_modules` and `.env` — one extra method for `.env`, and a leftover there is not in git status; (b) also the sibling's checkout — no past run needed it, and unrelated work can be there; (c) No new mechanism: tracked code only — loses the `.env` and `node_modules` edits of a recent run. The operator chose (a) because it was recommended: it covers every edit that a recent run needed.
- D-5: (a) a patch after one yes — no hook change, and it narrows an earlier choice; (b) No new mechanism: keep the prompts — loses the single approval; (c) the hook allows approved edits — new stored state and selftest cases. The operator chose (a) because it was recommended: one approval is enough.
- D-6: (a) add the sibling's diff — one git command per sibling; (b) also ask in each run — most runs have no such edit; (c) No new mechanism: session edits only — loses a sibling's stub in the report. The operator chose (a) because it was recommended: it needs no extra question.
- D-7: (a) print the undo command first — the operator must notice the leftover; (b) the next run looks for leftovers — a stored file that each run reads and deletes; (c) No new mechanism: nothing extra — loses the way back for an edit in `.env` or `node_modules`. The operator chose (a) because it was recommended: it adds no stored file.
- D-8: (a) a deletion counts — delete, build and then commit gives a false stop that a clean build clears; (b) No new mechanism: skip it — loses the stop after a pull that only deletes or renames files. The operator chose (a) because it was recommended: the run must not test deleted code.
- D-9: (a) restore first, as the cleanup does — one more restart when the run goes on; (b) keep the edits in place — after a `stop` the edit stays until the operator approves the undo. The operator chose (a) because it was recommended: a `stop` then leaves no edit. No new mechanism: option (a) extends the cleanup rule that exists.
- D-10: (a) compare the process start time — one `ps` command; (b) No new mechanism: trust the operator's word — loses the proof that the server loaded the edit. The operator chose (a) because it was recommended: a missed restart gives false results.
- D-14: (a) compare the folder's modification time — another change in that folder can give a false stop; (b) count each deletion — a stub that deletes a file stops every run; (c) skip a deletion that is not committed — misses one made after the build. The build chose (a) because a clean build then clears the stop.
- D-15: (a) count it as stale — a clean build or a restart clears the stop; (b) use the oldest entry of the log — can pass old code. The build chose (a) because the run must not test old code.
- D-16: (a) a changed plan and a new `Start?` — one more question; (b) the Edit tool — reads every credential in the file. The build chose (a) because D-4 forbids the read.
- D-17: (a) change the document — one more file in the PR; (b) leave it — a user reads a false statement about edits. The build chose (a) because the document must match the behavior.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Which files the build reads, when its configuration does not show it | reversible-default-and-flag |

OR-1 default: the run takes the files from the build's own configuration. A file that it cannot place counts as read. The intake chose this default, because a false stop is safer than a test of old code. Reversing it costs one sentence in the skill.

## Test intent

ACs: none — the ticket has no AC block, and its text describes skill prose, which this repo does not test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Preflight stop for a stale build | decided (D-1) |
| S-2 | Preflight stop for a stale server | decided (D-2) |
| S-3 | The exact edit, shown with the test plan | decided (D-5) |
| S-4 | The undo command, printed before an edit | decided (D-7) |
| S-5 | The request to restart after an edit | decided (D-10) |
| S-6 | Report section on temporary edits | decided (D-6) |
| S-7 | Last line of the report | decided (D-10) |
| S-8 | Stub text in the PR comment | decided (D-13) |
| S-9 | `qa-context.md` sections | out-of-scope — a temporary edit belongs to one run and is never declared there. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs another pass, with 2 blockers. The code resolved one and the interview resolved the other. The interview amended the ticket body in two places. The implementability probe did not run, because the ticket has no AC block.

Split: not split. The ticket has two parts, so Split ran. Both parts change one skill file. codebase-explorer ran once and recommended two tickets. Part 1 alone is too small for its own run.

Explore: done. Read the skill, its hook and the earlier records, and tested the build output that a consumer declares.

Fan-out: ran — 30 items, see Fan-out. The spec review had also raised D-8, D-9 and D-10, and the snapshot left them out.

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: git-clock-lab opus 6 · real-build-inputs opus 6 · edit-lifecycle-replay opus 6 · edit-visibility-inventory opus 6 · premortem opus 6
Tally: rows added 3 · snapshot claims overturned 0 · questions added 3 (D-8, D-9, D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | git-clock-lab | The current rule calls 10 of 33 ordinary states stale although the build holds the code (`SKILL.md:205`). | already-had | already had — D-1 |
| F-2 | git-clock-lab | The ticket's proposed fix passes an old build after a source file is only deleted or renamed (lab cases 5, 15, 20, 21, 23). | new | became D-8 |
| F-3 | git-clock-lab | After a backup is moved back with `mv`, no time-based rule sees that the build still holds the stub (`SKILL.md:385`). | already-had | already had — D-1 |
| F-4 | git-clock-lab | In the consumer checkout, the only tracked files newer than the build are two files under `.claude/`. | already-had | already had — D-1 |
| F-5 | git-clock-lab | A repeated build does not rewrite the declared build output when no source text changed. | already-had | already had — D-1 |
| F-6 | git-clock-lab | A comparison with the source folder and its directories catches the deletions and the `mv` restores. | not material | not material — D-8 covers the deletions |
| F-7 | real-build-inputs | Only 279 of the consumer's 614 tracked files are read by its build. | already-had | already had — D-1 |
| F-8 | real-build-inputs | Both candidate rules call the consumer's build stale now, because of two files that the build does not read. | already-had | already had — D-1 |
| F-9 | real-build-inputs | The watch build rewrites its output only when the content of a source file changes. | already-had | already had — D-1 |
| F-10 | real-build-inputs | A file with a new time and the same content stays newer than the output after a restart of the watch build. | already-had | already had — D-1 |
| F-11 | real-build-inputs | The template asks for a file that every build rewrites, and the consumer's declared file is not one (`docs/extension-points.md:281`). | not material | not material — the clean build of D-1 clears the stop |
| F-12 | real-build-inputs | About half of the consumer's recent commits change no file that its build reads. | already-had | already had — D-1 |
| F-13 | edit-lifecycle-replay | After the yes, the hook asks about an edit with Edit or Write, and not about one with Bash (`shakedown-guard.sh:223`). | already-had | already had — D-5 |
| F-14 | edit-lifecycle-replay | After a second `Start?` or a `stop`, each restore asks the operator or is denied (`SKILL.md:306`). | already-had | already had — D-9 |
| F-15 | edit-lifecycle-replay | An edit in `.env` or `node_modules` that a dead session left shows in no preflight read (`SKILL.md:208`). | already-had | already had — D-7 |
| F-16 | edit-lifecycle-replay | `git pull` refuses while an edit is in place, and a whole-file restore removes new PR code (`SKILL.md:203`). | new | became D-9 |
| F-17 | edit-lifecycle-replay | The wipe-form check can deny a `cp` of a source file, and it allows `git apply -R`. | already-had | already had — D-5 |
| F-18 | edit-lifecycle-replay | No sentence of the skill says what happens to a session's edit at a second `Start?` or after a `stop` (`SKILL.md:306`). | new | became D-9 |
| F-19 | edit-visibility-inventory | An edit in `.env`, `node_modules` or the build folder leaves no trace in the git commands of preflight. | already-had | already had — D-6 |
| F-20 | edit-visibility-inventory | The same git commands show a tracked edit in a sibling app's checkout (`SKILL.md:185`). | already-had | already had — D-6 |
| F-21 | edit-visibility-inventory | A server that reloads on source changes does not load a changed `.env` (`SKILL.md:204`). | new | became D-10 |
| F-22 | edit-visibility-inventory | A full backup of `.env` holds every credential in plain text. | already-had | already had — D-4 |
| F-23 | edit-visibility-inventory | The saved diff of a tracked stub is not redacted in the scratchpad (`SKILL.md:208`). | not material | not material — existing behavior, outside this ticket |
| F-24 | edit-visibility-inventory | The hook does not stop a read of `.env` (`shakedown-guard.sh:210`). | not material | not material — existing behavior, outside this ticket |
| F-25 | premortem | The session reads "tracked source file" as any tracked file, and the false stop stays. | already-had | already had — D-1 |
| F-26 | premortem | The operator builds again, and the next run stops again, because the output was not rewritten. | already-had | already had — D-1 |
| F-27 | premortem | A server that started before the build finished passes the new comparison (`SKILL.md:204`). | already-had | already had — D-2 |
| F-28 | premortem | After a `stop`, the hooks deny a restore with `mv` and ask about the others (`SKILL.md:306`). | already-had | already had — D-9 |
| F-29 | premortem | After the yes, the hooks do not compare a Bash edit with the plan (`shakedown-guard.sh:125`). | already-had | already had — D-5 |
| F-30 | premortem | The `.env` setting is restored, the server is not restarted, and the next run uses the old setting. | new | became D-10 |

### Snapshot

    # Snapshot — #1437, before the pool

    ## Register

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | R-1 | What makes a build stale | open. Candidates: any tracked source file newer than the build; only files that differ from the code HEAD had at build time; skip commit entries in the reflog. |
    | R-2 | Whether the stale-server row changes the same way | open. If it does, a server that started before the last build must still count as stale. |
    | R-3 | Whether the session may apply and restore a temporary edit after a yes to a plan that shows it | open. The ticket leaves it to intake. |
    | R-4 | Which places such an edit may touch | open. Tracked files, `.env`, `node_modules`, a sibling app's checkout. Waits for R-3. |
    | R-5 | Whether the hook keeps asking for each edit | open. Waits for R-3. |
    | R-6 | How the run learns of operator edits in `.env`, `node_modules` and a sibling checkout | open. |
    | R-7 | Who restores the edit when the run ends early | open. Waits for R-3. |

    ## Facts

    - Both stale rows and the in-process boot compare with the time HEAD last moved (SKILL.md:204, 205, 316).
    - The consumer's declared build output is a `tsbuildinfo` file. `tsc` 5.9.3 does not rewrite it when no content changed, also after a `touch`. So "build again" does not clear a false stop.
    - In that consumer now, the only tracked files newer than the build are under `.claude/`. A rule over all tracked files gives a false stop there.
    - `git diff --name-only HEAD@{<build time>}` in that consumer lists the same two `.claude/` files.
    - All three local consumer files declare that the server reloads on change, so the stale-server row does not run for them.
    - The hook does not list `find -newer` as a plain read, so it asks the operator. `git diff --name-only` and `stat -f` are plain reads.
    - The hook asks before each Edit or Write outside the scratchpad, with or without a yes. After a yes, a `cp` or `sed -i` in Bash runs with no question.
    - After a `stop`, the hook blocks `mv` and `rm` and asks about `cp`.
    - The skill never reads or copies the content of an `.env` file (hard rule 5, an earlier record).
    - The test plan has no code and no file paths, so it cannot hold the exact edit.
    - The saved diff and its hash cover tracked files of the picked checkouts only.
    - A sibling app with no PR never stops the run. `git diff HEAD` works in its checkout.

</details>
