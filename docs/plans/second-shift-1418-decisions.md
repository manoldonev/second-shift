# Decision record — #1418 Shakedown stops on any uncommitted change, so a run that needs a local stub cannot start

Receipt: v6

## Summary

The change lets `/review-toolkit:shakedown` run on a checkout with a local stub that the operator confirms. Today its preflight stops on every uncommitted change. The report and the PR comment name the stub. The change edits `plugins/review-toolkit/skills/shakedown/SKILL.md` only.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | A stub hunk that edits a line the PR changed | Preflight accepts it. The stub question and the report name each such hunk. The PR line that it replaces counts as not tested. Departs from the ticket's third Expected bullet: it said that preflight refuses such a hunk, and this row accepts and names it. | user-answered | intent |
| D-2 | What the stub diff covers | The output of `git diff HEAD`: staged and unstaged edits. An untracked file stops the run, as now. The operator can run `git add -N` to include a new file. Departs from the ticket's second Expected bullet: it offered the question for any uncommitted change, and this row excludes untracked files. | user-answered | intent |
| D-3 | How the run notices a changed stub | Save the diff text in the scratchpad at preflight. Compare it before each area of scenarios and before the report. Departs from the ticket's fourth Expected bullet: it compared a hash only before the report, and this row also compares before each area. | user-answered | intent |
| D-4 | A server or a build that does not hold the stub | Extend the stale-server row and the stale-build row. Each row compares with the later of two times: the time HEAD last moved, and the newest modification time of a stub file. | user-answered | intent |
| D-5 | Position of the stub question in preflight | Last in the step 4 table, after the stale-build row. The question comes only when no other row stops the run. The PR-head fetch then runs before it. From: F-8, F-16 | user-answered | intent |
| D-6 | A server that still runs the stub after the operator removes it | The last line of a report with a stub names the stubbed files. It tells the operator to remove the stub and restart the server. Preflight gets no new check for this case. From: F-13, F-25 | user-answered | intent |
| D-7 | Which scenarios go under "Not run live" because of a stub | Only a scenario whose expected result is the behavior that the stub replaced. All other scenarios run and count. Departs from the ticket's fifth Expected bullet: it said "whose result the stubbed code decides", which also reads as every scenario that uses the stub. | user-answered | intent |
| D-8 | The stub in the PR comment | The "Run against" line says "at `<sha>` plus a local stub". One sentence after it names the stubbed files and what the stub bypassed. The comment does not carry the diff. | user-answered | intent |
| D-9 | A credential or an `.env` file in the stub diff | Hard rule 5 applies to the diff in preflight and in the report. A credential becomes `<redacted>`. An `.env` file is named without its content. run: `git grep -n "Never print a credential" origin/main -- plugins/review-toolkit/skills/shakedown/SKILL.md` → 26: Never print a credential or the content of an `.env` file | codebase-derived | fact |
| D-10 | A diff that the operator does not confirm as a stub | The current stop applies. run: `git grep -n "Uncommitted changes" origin/main -- plugins/review-toolkit/skills/shakedown/SKILL.md` → 98: Stop. Name the files. The operator decides. | codebase-derived | fact |
| D-11 | An `.env` file in the saved stub diff | The diff text in the scratchpad leaves out `.env` files. The comparison uses a hash of the full diff, so a change to an `.env` file is still noticed. Added in build: D-3 saves the diff text, and the skill never reads or copies the content of an `.env` file. | user-delegated | intent |
| D-12 | Edits that appear after a clean preflight | The run goes on and asks nothing. The edits count as a local stub from then on, so the report and the PR comment name them. Added in build: D-3 notices such edits, and no row says what the run does with them. | user-delegated | intent |

Options weighed:

- D-1: (a) allow it and name it — unblocks both runs that the ticket describes, whose stubs edited lines the PR added; a stub can hide a defect in the line it replaces; (b) refuse it, as the ticket says — both runs still stop, and the operator must stub shared code; (c) No new mechanism: no overlap check — loses the note that says which PR lines were replaced. The operator chose (a) because it unblocks both runs.
- D-2: (a) No new mechanism: untracked files stop, as now — loses a stub in a new file until the operator runs `git add -N`; (b) include untracked files in the stub — unrelated notes are printed in the report; (c) name them and go on — a new source file can change the result unseen. The operator chose (a) because no real stub needed a new file.
- D-3: (a) compare also before each area — one more git command per area; (b) two checks, as the ticket says — the report cannot say which scenarios are affected; (c) No new mechanism: no comparison — loses a stub that changes during the run. The operator chose (a) because it can say which areas ran on which state.
- D-4: (a) extend both stale rows to the stub files — one `stat` per stub file, and a stop that asks for a restart; (b) No new mechanism: keep the rows — loses a server that never loaded the stub. The operator chose (a) because the report must not name a stub that did not run.
- D-5: (a) last in the step 4 table — the fetch runs with uncommitted changes present; (b) No new mechanism: keep the row in its place — loses the single confirmation, because a later stop makes the operator confirm again. The operator chose (a) because the question comes only when nothing else stops the run.
- D-6: (a) a reminder as the last line of the report — the operator can ignore it; (b) preflight compares the process start with the files the PR changed — false stops, and it misses a stub in other files; (c) No new mechanism: no reminder — loses the warning, so a later run can report stubbed results as the PR's own. The operator chose (a) because it adds no check.
- D-7: (a) only the replaced behavior — a pass through the stub reads like a normal pass; (b) every scenario that uses the stub — almost nothing counts as run. The operator chose (a) because both real runs reported this way.
- D-8: (a) name it in the first line — a reviewer cannot read the exact stub; (b) add the full diff too — code that must not be committed stays on the PR page; (c) No new mechanism: keep the template — loses the stub at the top of the comment. The operator chose (a) because it is what the ticket asks.
- D-11: (a) leave `.env` files out of the saved text and compare a hash of the full diff — the report cannot show what changed in an `.env` file; (b) No new mechanism: save the full `git diff HEAD` text, as D-3 says (`docs/plans/second-shift-1418-decisions.md:23`) — the content of an `.env` file is copied to the scratchpad; (c) leave `.env` files out of the comparison too — a changed `.env` file is not noticed. The build chose (a) because it notices each change and copies no `.env` content.
- D-12: (a) go on and name the edits as a stub — the report can name an edit that the operator did not mean as a stub; (b) ask the stub question again in the middle of the run — a session that cannot ask stops and loses its results. The build chose (a) because the report shows the edits in full.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has no AC block, and its Expected bullets describe skill prose, which this repo does not test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Preflight question with the stub diff | decided (D-5) |
| S-2 | Note on stub hunks that edit PR lines | decided (D-1) |
| S-3 | Preflight stop for an untracked file | decided (D-2) |
| S-4 | Preflight stop for an unconfirmed diff | decided (D-10) |
| S-5 | Preflight stop for a server without the stub | decided (D-4) |
| S-6 | Report note on a stub that changed | decided (D-3) |
| S-7 | Redacted values in the stub diff | decided (D-9) |
| S-8 | "Not run live" rows for the stub | decided (D-7) |
| S-9 | Last line of a report with a stub | decided (D-6) |
| S-10 | Stub text in the PR comment | decided (D-8) |
| S-11 | `qa-context.md` sections | out-of-scope — a stub is specific to one run and is never declared there. |

## Checks

- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not implementable as written, with 2 blockers and 6 warnings. The interview resolved them. The implementability probe did not run, because the ticket has no AC block.

Split: not triggered. The work is one change to one skill file.

Explore: done. Read the skill at `origin/main`, its decision record, and the stub edits of the two runs that the ticket describes. Both stubs edited lines that the PR added.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: git-state-probe opus 6 · preflight-and-record-walk opus 6 · operator-timeline opus 6 · report-reader opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 2 (D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | git-state-probe | `git diff HEAD` omits an untracked file that `git status --porcelain` lists | already-had | already had — D-2 |
| F-2 | git-state-probe | A `git diff HEAD` hash misses an edit to an untracked stub file | already-had | already had — D-2 |
| F-3 | git-state-probe | Two checks miss a stub that is removed and restored during the run | already-had | already had — D-3 |
| F-4 | git-state-probe | Six overlap methods each miss a violation or refuse a harmless stub | not material | not material — D-1 refuses nothing, so a missed overlap stops no run |
| F-5 | git-state-probe | A two-dot diff from a moved base branch marks lines the PR did not change | not material | not material — D-1 refuses nothing, so a wrong overlap stops no run |
| F-6 | git-state-probe | A stub that replaces the new scope edits a line the PR added | already-had | already had — D-1 |
| F-7 | preflight-and-record-walk | Both stale-server rows pass when the server never loaded the stub (`plugins/review-toolkit/skills/shakedown/SKILL.md:102`) | already-had | already had — D-4 |
| F-8 | preflight-and-record-walk | The stub question comes before the behind-the-head stop (`plugins/review-toolkit/skills/shakedown/SKILL.md:98`) | new | became D-5 |
| F-9 | preflight-and-record-walk | An uncommitted edit to `qa-context.md` is in use before the stub question | not material | not material — it is the operator's own edit, and the diff shows it |
| F-10 | preflight-and-record-walk | `git diff` omits staged and untracked files | already-had | already had — D-2 |
| F-11 | preflight-and-record-walk | The full diff meets the rule that forbids printing a credential (`plugins/review-toolkit/skills/shakedown/SKILL.md:26`) | already-had | already had — D-9 |
| F-12 | preflight-and-record-walk | The refusal rule can refuse the case of the ticket | already-had | already had — D-1 |
| F-13 | operator-timeline | A server that still runs a removed stub passes the next preflight | new | became D-6 |
| F-14 | operator-timeline | Removing an undeployed scope edits a line the PR added | already-had | already had — D-1 |
| F-15 | operator-timeline | Two hash samples cannot place an edit between two scenarios | already-had | already had — D-3 |
| F-16 | operator-timeline | The operator confirms the stub, then `git pull` stops the run | new | became D-5 |
| F-17 | operator-timeline | A running sibling with no PR has no work-tree check (`plugins/review-toolkit/skills/shakedown/SKILL.md:89`) | not material | not material — the ticket covers only checkouts under test |
| F-18 | operator-timeline | A session that cannot ask has no way past the stop | not material | not material — the ticket keeps this stop |
| F-19 | report-reader | "Decides" in the ticket has two readings | already-had | already had — D-7 |
| F-20 | report-reader | The secret-name pattern would also hide harmless scope lines of the stub | already-had | already had — D-9 |
| F-21 | report-reader | Two hash readings cannot say which scenarios ran on which state | already-had | already had — D-3 |
| F-22 | report-reader | The report can name a stub that the server never loaded | already-had | already had — D-4 |
| F-23 | report-reader | The PR comment template has no place for a stub (`plugins/review-toolkit/skills/shakedown/SKILL.md:178`) | already-had | already had — D-8 |
| F-24 | report-reader | The comment can carry the diff or only a name | already-had | already had — D-8 |
| F-25 | premortem | The server runs stubbed code after the stub is removed from disk | new | became D-6 |
| F-26 | premortem | Plain `git diff` omits a stub in a new file | already-had | already had — D-2 |
| F-27 | premortem | The ticket does not say which lines the two stubs edited | already-had | already had — D-1 |
| F-28 | premortem | An authentication stub can hold a token that the report prints | already-had | already had — D-9 |
| F-29 | premortem | No selftest or script refers to the skill | not material | not material — this repo forbids tests of prose |
| F-30 | premortem | The ticket reopens an earlier recorded answer on a dirty checkout | not material | not material — the ticket states this change itself |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | R-1 | Stub hunk that touches a PR line | open. The ticket refuses it. In both motivating runs the stub edited lines that the PR added (scope constants in a new controller, new lines in scopes.ts), so the refusal blocks both. |
    | R-2 | What the stub diff covers | open. `git status --porcelain` lists untracked files, `git diff HEAD` omits them. Both motivating stubs were edits of tracked files. |
    | R-3 | Detecting a diff that changes during the run | open. Two checks (preflight, before the report) show that it changed, not when. |
    | R-4 | Does the running server hold the stub | open. The stale-server and stale-build rows compare with the time HEAD last moved. An edit does not move HEAD. |
    | R-5 | Which scenarios go under "Not run live" | open. Narrow reading (the replaced behavior) or wide reading (every scenario that passes the stub). |
    | R-6 | What the PR comment carries | open. The ticket: names the stub and what it bypassed. |
    | R-7 | A credential or an .env file in the diff | Hard rule 5 applies: redacted, or named without content. |
    | R-8 | The earlier decision this reverses | #1413 record, D-46: stop on uncommitted changes. The ticket changes it for a confirmed stub only. |
    | R-9 | Tests | Skill prose, no prose-presence tests. No selftest covers the shakedown text. |

</details>
