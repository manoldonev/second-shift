# Decision record — #1493 A test-exempt prose PR never converges in the lane: each review round finds a new imagined case

Receipt: v6

## Summary

From round 3 of a lane launch, today's rule turns a new finding on a freshly changed markdown line into a note. This ticket widens that rule. It then covers each line that changed since the PR's first or its last lane verdict. It also covers the findings of the blind review, which the join adds back today. The note names the tag that the finding had.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which mechanism makes a prose PR converge | From round 3 of a launch, a new judgment finding in a `.md` file is demoted when its line changed since the PR's first lane verdict. Rounds are not counted across launches. Rounds 1 and 2 of a relaunch gate as today. Departs from the ticket's original Acceptance: "a relaunch cannot restart the same divergence". Rounds 1 and 2 of a relaunch can still raise new blockers. | user-answered | intent |
| D-2 | Whether a finding of the blind review is demoted too | Yes. The later-round note names it as `blind <id>` before its first ` — `, one or several per note. The join leaves each named finding out. It removes each `blind <id>` from the note that it prints. So a carried note cannot hide a later finding with the same id. | user-answered | intent |
| D-3 | Which verdict is the first one after a relaunch | The PR's first lane verdict, from any `run.sh` launch on this machine. | user-answered | intent |
| D-4 | Where run.sh reads the first verdict | The saved `verdict-body-<attempt>.md` files. Take the oldest launch whose `verdict.tsv` URL is this PR, and its first usable body. Then try the next oldest. This launch's own bodies count too, and need no URL check. No new stored file. | user-answered | intent |
| D-5 | The fate of a demoted blind finding in the hidden machine line | A new value, `demoted`. The line stays v 6. The finding still counts in the `lane vs blind:` line, as a dropped one does. Inputs: none — the join sets it from D-9's match. Outputs: `"fate":"demoted"` on the finding's row. Errors: none — a reader with a fixed list sees one unknown value. | user-answered | intent |
| D-6 | How the review session's behavior is checked | PM-1 reads the next prose lane PR that reaches round 3. AC-1 and AC-7 stay in the ticket and are `unchecked`, because CI runs no model. | user-answered | intent |
| D-7 | The text of the ticket | The ticket body is replaced with the rewritten spec. | user-answered | intent |
| D-8 | Whether a demoted note shows its tag | Yes. The note ends `(a [blocker] on fix line <path:line>, demoted in round <n>)`, or `(a [note] on fix line …)`. The tag is the one that the finding had. A note for several findings shows the most severe tag. run: `sed -n 1512p plugins/dev-pipeline/skills/run/run.sh` → "(a finding on fix line <path:line>, demoted in round $ROUND)". From: F-25 | user-answered | intent |
| D-9 | How the join limits a demotion | run.sh passes the new flag `--demoted` when the review prompt carries the round-3 block. Without the flag, no later-round note takes a blind finding out. With it, a note takes out only a blind finding whose first path:line is in a `.md` file. Any other named finding joins as today. The join does not check the line set. run: `grep -c 'demoted' plugins/dev-pipeline/tools/verdict-join.sh` → 0. From: F-12, F-14, F-29. Inputs: `--demoted`, optional, no value. Outputs: the joined verdict without those findings, and without `blind <id>` in the later-round notes before their first ` — `. Errors: exit 2 on usage or an unreadable input, as today. | user-answered | intent |
| D-10 | Which line set the round-3 rule uses | Both sets together: a line that changed since the first verdict or since the last one. The other later-review rules and the join's `--changed` keep the set since the last verdict. run: `bash plugins/dev-pipeline/tools/changed-lines.sh --reviewed c76085996674453bcad85dfee4e7b7fc018c05e6 -C . 1492 2136edb7f9ca7678071c1b2a6493b986d1922bb2 out` → `split.md:46-53`, absent from the first verdict's set. From: F-21 | user-answered | intent |
| D-11 | A fixed defect that comes back in a `.md` file at round 3 | It gates. A finding that names the same defect as a `fixed` resolved line of the latest lane verdict is raised again, not new. Its resolved line goes. A line resolved by an accepted rebuttal or a ticket edit keeps today's rule (`run.sh:1501`). run: `sed -n 1514p plugins/dev-pipeline/skills/run/run.sh` → "names the same defect as a finding of the latest lane verdict is raised again". From: F-15 | user-answered | intent |
| D-12 | What the saved verdict bodies hold | A body whose `verdict-check-<attempt>.txt` is not empty was rejected and never posted, so it is not usable. File-name order is wrong: a glob lists `3.10` before `3.9`, and `1.1-retry1` before `1.1`. So order by round, then attempt, then retry. run: `echo *` → `verdict-body-1.1-retry1.md verdict-body-1.1.md … verdict-body-3.10.md verdict-body-3.9.md`. From: F-2, F-6 | codebase-derived | fact |
| D-13 | Where the prompt text goes | Inside the round-3 block, outside every `LOCKSTEP` pair. The block's override sentence must also name four texts it now contradicts: the three that say only a dropped or decided line takes a blind finding out, and the grammar's later-round note form. run: `grep -nE 'dropped (or\|and) decided lines? names?\|leaves out only the blind finding' plugins/dev-pipeline/skills/run/run.sh` → 1440, 1450, 1507 | codebase-derived | fact |

Options weighed:

- D-1: (a) lines since the first verdict — all three replayed PRs approve at round 3, more real defects become notes; (b) count rounds across launches — approves at rounds 4 to 5, still a second launch; (c) a blocker must cite an AC or a PM case — filters about 1 of 16 on #1468; (d) No new mechanism: the shipped rule, close the ticket — loses the approve inside one launch. The operator chose (a) because only it approves inside one launch in the replay.
- D-2: (a) the note names the id — the join reads it as it reads dropped lines; (b) the join decides by line — a new flag, and it drops repeated findings too; (c) No new mechanism: blind findings keep gating — loses convergence on PRs like #1487. The operator chose (a) because the join already works that way for dropped and decided lines.
- D-3: (a) the PR's first verdict — a relaunch covers every earlier fix, long-lived PRs gate little prose at round 3; (b) No new mechanism: this launch's first — loses 2 of 13 replayed approves. The operator chose (a) because a relaunch then covers what earlier launches fixed.
- D-4: (a) No new mechanism: the verdict-body files — works on launches already on disk, loses nothing, relies on the order of file names; (b) a new first-verdict file — a simpler read, a new stored file. The operator chose (a) because the files exist.
- D-5: (a) a new value `demoted` — the rule's effect can be counted; (b) No new mechanism: reuse `decided` — loses the count. The operator chose (a) because it keeps the count.
- D-6: (a) a post-merge check — no extra cost, a misread rule shows on a real PR; (b) a replay before the merge — about $1 for each review, holds the merge; (c) exempt — nobody is asked to look. The operator chose (a) because review changes ship as built.
- D-7: (a) replace the body — the review grades the new criteria; (b) keep the old text below — old levers can read as requirements; (c) no edit — the operator pastes it. The operator chose (a) because the old body has no criteria.
- D-8: (a) name the tag — the human sees which notes matter; (b) No new mechanism: today's form — loses the difference between a blocker and a remark. The operator chose (a) because #1557 merged with a demoted blocker that read as a plain note. For a note with mixed tags: (c) the most severe tag — a blocker always shows, a note can look too serious; (d) the session's tag — a blind blocker can show as a note. The operator chose (c).
- D-9: (a) a flag from run.sh, and `.md` only — a code blocker cannot vanish by mistake, one flag to test; (b) No new mechanism: the prompt alone — loses that guard and reaches the manual review and review-lead. The operator chose (a) because it stops that mistake and leaves the other callers alone.
- D-10: (a) both sets — never covers less than today; (b) since the first verdict only — restored text gates again. The operator chose (a) because the rule never gets narrower.
- D-11: (a) it gates — a known defect blocks, two fixes that undo each other can spend the rounds; (b) it becomes a note — always converges, a broken fix can merge. The operator chose (a) because it is a known defect, not a new imagined case.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: unchecked — review-session behavior. CI runs no model. PM-1 checks it (D-6)
AC-2: the round-3 review prompt names a set that holds the lines changed since the first verdict and since the last one; the prompts of rounds 1 and 2 have no such block; the join's `--changed` file holds only the lines changed since the last verdict
AC-3: a relaunch whose earlier launch saved two or more verdicts takes the first one's head, not the last one's; a body of another PR, one with a `reason:` line, a rejected one and one whose head is absent are skipped; so is a launch whose `verdict.tsv` is empty; the log names the launch and the head
AC-4: with the flag, an approve draft whose later-round notes name blind findings in `.md` files, one per line and two on one line, joins as an approve without them, and their fate is `demoted`; run.sh passes the flag at round 3 and not at round 2
AC-5: with the flag, the joined verdict's later-round notes hold no `blind <id>` before the first ` — `
AC-6: with the flag, a named blind finding in a file that is not markdown is added and flips the approve; without the flag, a named finding in a `.md` file is added too
AC-7: unchecked — review-session behavior. CI runs no model. PM-1 checks it (D-6)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A demoted note in the posted verdict | decided (D-8) |
| S-2 | The posted verdict's note for a blind finding | decided (D-2) |
| S-3 | A returning defect in the posted verdict | decided (D-11) |
| S-4 | `verdict-join.sh`, called by run.sh and two review skills | contract (D-9) |
| S-5 | The hidden machine line's `fate` | contract (D-5) |
| S-6 | The run log line that names the first verdict | decided (D-3) |
| S-7 | The later-review sentences in `run/SKILL.md` | decided (D-1) |
| S-8 | The verdict of a manual review or of review-lead | out-of-scope — without the flag, the join behaves as today. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: interviewed (feature). The ticket had a key and no acceptance criteria. spec-reviewer: 1 blocker, resolved by D-4. The ticket body is replaced on the operator's yes. The probe found 4 guess-points, all resolved in D-8, D-11, D-13 and AC-7.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read run.sh's review prompt, its verdict and later-review functions, the join, the line-set tool, and the verdicts of #1487, #1468 and #1557.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. PM-1 was added on the operator's answer (D-6).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: launch-history-forensics opus 6 · join-black-box opus 6 · literal-reader-lifecycle opus 6 · line-set-measurement opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 4 (D-8, D-9, D-10, D-11)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | launch-history-forensics | `verdict.tsv` holds a launch's last verdict, and the per-round bodies survive (`run.sh:1939`) | already-had | already had — D-4 |
| F-2 | launch-history-forensics | A body is written before the post, so a rejected draft leaves one too (`run.sh:1967`) | new | became D-12 |
| F-3 | launch-history-forensics | One real launch has a posted verdict and no `verdict.tsv` (`run-1453/20261214T044006Z-79880`) | not material | not material — five older launches hold the first verdict |
| F-4 | launch-history-forensics | All 118 saved bodies name a head that still resolves (`.claude/pipeline-state`) | not material | not material — AC-3 keeps the skip |
| F-5 | launch-history-forensics | A verdict body names no PR (`verdict-body-1.1.md`) | already-had | already had — D-4 |
| F-6 | launch-history-forensics | File-name order puts attempt 10 before 9 and a retry before its attempt (`run.sh:2526`) | new | became D-12 |
| F-7 | join-black-box | The join ignores later-round notes today and flips the approve (`verdict-join.sh:342`) | already-had | already had — D-2 |
| F-8 | join-black-box | The parser reads only the first `blind <id>` on a line (`verdict-join.sh:346`) | already-had | already had — D-2 |
| F-9 | join-black-box | A misspelled id is missed without a message (`verdict-join.sh:346`) | not material | not material — the finding then gates, the safe side |
| F-10 | join-black-box | The join matches by id alone, so a stale id hides another finding (`verdict-join.sh:346`) | already-had | already had — D-2 |
| F-11 | join-black-box | A demoted blind finding has no fate value (`verdict-join.sh:63`) | already-had | already had — D-5 |
| F-12 | join-black-box | Three callers share the join, so a change reaches the manual review (`review/SKILL.md:354`) | new | became D-9 |
| F-13 | literal-reader-lifecycle | The ticket draft gave two answers for a repeated demoted note in a relaunch's round 1 (`run.sh:1513`) | already-had | already had — D-1 |
| F-14 | literal-reader-lifecycle | The join knows neither the round nor the wider set (`verdict-join.sh` usage) | new | became D-9 |
| F-15 | literal-reader-lifecycle | A returning fixed defect reads as new and is demoted (`run.sh:1514`) | new | became D-11 |
| F-16 | literal-reader-lifecycle | A blind blocker on a line unchanged since the last verdict is left out today (`run/SKILL.md:20`) | not material | not material — the ticket text now says so |
| F-17 | literal-reader-lifecycle | The ticket draft gave two answers for a finding that only names a changed line (`run.sh:1514`) | not material | not material — the ticket text now matches the prompt |
| F-18 | literal-reader-lifecycle | The style rules do not all exempt later-round notes (`run.sh:1566`) | not material | not material — the later-round rule requires each note |
| F-19 | line-set-measurement | All 23 findings of the 13 round-3 needs-work reviews hit the first set | already-had | already had — D-1 |
| F-20 | line-set-measurement | The first set covers up to 82% of #1487's added skill lines | not material | not material — the ticket states it as an accepted risk |
| F-21 | line-set-measurement | The first set can lack a line that changed since the last verdict (#1492 `split.md:50`) | new | became D-10 |
| F-22 | line-set-measurement | Renames, deletions and a moved base behave as today (`changed-lines.sh`) | not material | not material — the tool does not change |
| F-23 | line-set-measurement | On four other PRs the first set changes no round-3 outcome | not material | not material — it agrees with the choice |
| F-24 | line-set-measurement | The blind review's own findings are in 6 of 8 round-3 reviews of #1487, not 5 | not material | not material — the ticket text is corrected |
| F-25 | premortem | A demoted blocker reads the same as a minor note (`run.sh:1512`) | new | became D-8 |
| F-26 | premortem | The first set covers 70 to 83% of added lines on late launches | not material | not material — the ticket states it as an accepted risk |
| F-27 | premortem | A one-verdict fixture would hide a wrong first verdict (`run.sh:1939`) | already-had | already had — D-4 |
| F-28 | premortem | A relaunch's round 1 can gate a repeated demoted note (`run.sh:1510`) | already-had | already had — D-1 |
| F-29 | premortem | A note can hide a blind blocker in a code file (`verdict-join.sh:342`) | new | became D-9 |
| F-30 | premortem | The ticket draft gave no form for several ids in one note (`verdict-join.sh:346`) | already-had | already had — D-2 |

### Snapshot

    Snapshot of #1493 before the pool was read.
    
    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Mechanism | operator: from round 3 of a launch, demote a new .md finding on a line changed since the PR's FIRST lane verdict |
    | D-2 | Blind findings | operator: covered; the later-round note names `blind <id>` and the join leaves it out; a carried note loses the id |
    | D-3 | Which first verdict | operator: the PR's, across launches |
    | D-4 | Where the first verdict is read | open: recommended the saved `verdict-body-<attempt>.md` files of a run dir whose verdict.tsv URL is the PR's |
    | D-5 | Fate value of a demoted blind finding in the machine line | open: recommended `demoted`, v stays 6 |
    | D-6 | How AC-1 and AC-7 are verified | open: recommended a post-merge check |
    | D-7 | Ticket body rewrite | open: needs the operator's yes |
    
    Facts held:
    - #1487's 26 lane rounds ran on v19.5.0; #1477 and #1484 first shipped in v19.9.0.
    - verdict.tsv keeps only a launch's last verdict (run.sh:1939); verdict-body-<attempt>.md keeps each (run.sh:1949).
    - The join drops a blind finding only for a dropped or decided line, first id only (verdict-join.sh:342-346).
    - The join strips nothing from Notes; a later review copies open later-round notes verbatim (run.sh:1503).
    - The round-3 block sits outside the LOCKSTEP pairs (run.sh:1510-1516).
    - A machine-line fate is read by selftests only, by no production script.
    - replay-eval's lane-review.sh runs later_review in a fresh state dir, so no launch reaches round 3 there.
    - Replay by line number: with PR-first lines and blind covered, all 13 round-3 lane reviews of #1487, #1468, #1557 approve.

</details>
