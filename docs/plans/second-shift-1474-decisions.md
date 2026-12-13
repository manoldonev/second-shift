# Decision record — #1474 Lane review does not converge on prose-only changes: each fix opens new lines for a new blocker

Receipt: v6

## Summary

From round 3 of a lane launch, a new judgment finding in a markdown file stops gating when its cited line, or a line its text names, is one of the last fix's lines. The verdict lists it as a later-round note that names that fix line and the round. The rule is one conditional block of review-prompt text in `run.sh`, outside every lockstep pair. The manual review, the blind join and record-row scoring do not change.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Mechanism that lets a prose PR converge | From a later round, a new judgment finding on a markdown fix line becomes a non-gating later-round note. It reuses the existing later-round note, and the human still sees each item. | user-answered | intent |
| D-2 | From which round the demotion applies | From launch `ROUND` 3, counted per launch. Rounds 1 and 2 gate as today. Under `--max-rounds` 1 or 2 the rule never fires. | user-answered | intent |
| D-3 | What makes a finding prose | Per finding: its cited file is a `.md` file, whatever else the PR changes. | user-answered | intent |
| D-4 | Which findings count as on a fix line | The cited line, or a file:line written in the finding's text, is in the changed-lines set (`$CHANGED_SEEN`, head lines within 3 lines of a hunk since the last reviewed head). run: `cat .claude/pipeline-state/run-1452/*/changed-lines-3.3.txt` → no round-3 cited line in its set; L2-L4 name in-set lines. From: F-20, F-21, F-22, F-23, F-25 | user-answered | intent |
| D-5 | The blind join | Unchanged. A blind blocker or blind note on a fix line can still flip the verdict until #1459 replaces the flip. run: `grep -o '"plain_only":[0-9]*' <#1468 verdicts>` → 0 in all four round-3 verdicts. From: F-14, F-26 | user-answered | intent |
| D-6 | Form of a demoted finding | `- later-round note: <file:line> — <defect> (a finding on fix line <path:line>, demoted in round <n>)`. `<path:line>` is the in-set line. No checker verifies it. From: F-29 | user-answered | intent |
| D-7 | Where the rule lives, and the manual review | Lane only. One block in `run.sh`, emitted after the `review-later-round` text inside the `PRIOR_SHA` branch, outside every `LOCKSTEP` pair. It overrides, for the findings it covers, every frozen sentence that says otherwise: `review-later-round`'s blocker and unchanged-line note rules, the `review-record-grounds` list, `verdict-grammar`'s later-round note definition and gating sentence, and pass 1's "A note gates like a blocker". The manual review is unchanged. From: F-1, F-2, F-3, F-4, F-5, F-18 | user-answered | intent |
| D-8 | Round fixed or configurable | Fixed at round 3 in `run.sh`. No config key. | user-answered | intent |
| D-9 | Which finding sources can be demoted | Judgment findings only, from pass 1 or the review session. Rule-raised blockers gate at every round: row-reach at an untouched caller, an untraced test-expectation change, design fidelity, a deleted-path hit, and an untraced review-policy edit. | user-answered | intent |
| D-10 | How the review-session ACs are verified | AC-1, AC-3 and AC-4 are `unchecked`, because model-free CI runs no review session. The operator replays #1468's four round-3 reviews before the merge, asked in the PR body's `## Before you merge`. | user-answered | intent |
| D-11 | A relaunch after a round-3 needs-work | Accepted: a relaunch's round 1 is a full review and can raise a demoted item again as a blocker. Counting across launches is the deferred follow-up. | user-answered | intent |
| D-12 | Which tags the demotion covers | Both `[blocker]` and `[note]`. The line and the round decide, not the tag. | user-answered | intent |
| D-13 | Record-row scores | Unchanged. A `violated` or `undeterminable` row gates at every round. | user-answered | intent |
| D-14 | The operator doc of later reviews | `plugins/dev-pipeline/skills/run/SKILL.md:16` gains one clause stating the round-3 demotion. | user-answered | intent |
| D-15 | Test of AC-5 | Exempt. "Every lockstep block unchanged" is a property of the diff, read at review. | user-answered | intent |
| D-16 | Test of AC-6 | Holds. Case (l2) of `verdict-check-selftest.sh` gains one marked later-round note, and the approve still passes. | user-answered | intent |
| D-17 | Source of the round number | `$ROUND`, a launch-wide global set before the review prompt is built. Never parse it from the attempt id, which counts attempts across the launch. run: `grep -n 'ROUND=$((ROUND+1))\|A="$ROUND.$ATTEMPT"' plugins/dev-pipeline/skills/run/run.sh` → 2250, 2258. From: F-8 | codebase-derived | fact |
| D-18 | Where the AC-2 selftest row goes | Case lr1 of `run-later-round-selftest.sh`: `prompt-6.txt` is round 3, `prompt-2.txt` and `prompt-4.txt` are rounds 1 and 2. A new fixture block must reset `FAKE_PLAIN_PLAN`, which `fixture()` does not. run: `grep -n 'FAKE_PLAIN_PLAN' plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → read at :150, never reset in fixture(). From: F-12 | codebase-derived | fact |
| D-19 | A new finding against a finding raised again | A finding that names the same defect as a finding of the latest lane verdict is raised again. An incomplete fix of that defect gates in any file and round. A different defect on the same lines is new. cited (convention): plugins/dev-pipeline/skills/run/run.sh:1293 | codebase-derived | fact |
| D-20 | Where the motivating PR's state lives | #1468's lane state is under `.claude/pipeline-state/run-1452/` on the operator's machine, one directory per launch. run: `ls .claude/pipeline-state/run-1452/` → 4 lane launches with round-3 state, 2 later manual runs | codebase-derived | fact |
| D-21 | The pre-merge replay input | Each launch's saved `review-3.3.prompt` with the new block added, on that launch's round-3 head. Expected: launch 1's crop-formula blocker gates, and the other three become marked notes. run: `ls .claude/pipeline-state/run-1452/*/review-3.3.prompt` → 4 files. From: F-28 | codebase-derived | fact |
| D-22 | A new note that neither cites nor names a fix line | It stays under the existing rule: a new `[note]` on an unchanged line is a plain later-round note, at every round. The block overrides that rule only for the findings it covers. cited (convention): plugins/dev-pipeline/skills/run/run.sh:1337 | codebase-derived | fact |

Options weighed:

- D-1: (a) demote after round N — reuses the later-round note, a fix-line defect ships ungated but listed; (b) must cite the ticket or record — filters about 1 of 16 on #1468; (c) No new mechanism: keep the rounds budget (run.sh:2250) — the PR never approves, about $40 burned each time; (d) stop as converging — a new terminal outcome, still no approve. The operator chose (a) because it reuses an existing mechanism and the plain shadow raised no late blockers.
- D-2: (a) per launch, from round 3 — fires under the default budget, a real round-3 defect becomes a note; (b) per launch, from round 2 — converges fastest, the first fix is never re-gated; (c) across launches, from the 4th review — needs cross-launch state and a resumed launch's later review. The operator chose (a) because it is the only option that fires under the default budget without new state. An earlier answer, from the 4th review counted across launches, rested on a review count run.sh does not have.
- D-3: (a) per finding, its file is `.md` — matches #1468, code-file findings keep gating; (b) the whole diff is `.md` — fails #1468, which also changed plugin.json; (c) the whole diff has no code — needs a code-extension list. The operator chose (a) because the ticket's reason is per file.
- D-4: (a) cited line or any named line in the set — on #1468 L1R3 gates, L2-L4 R3 demote; (b) cited line only — demotes nothing on #1468; (c) a `.md` file the fix touched — demotes two of four, coarser; (d) any `.md` line — also demotes the real L1R3 defect. No new mechanism: (b) reuses the set as it is — loses every #1468 case. The operator chose (a) on the re-ask, after the cited-line answer was shown to demote nothing.
- D-5: (a) leave the join to #1459 — a blind fix-line finding can still flip, 0 times at round 3 on #1468; (b) the join keeps the anchor — closes the gap, collides with #1459. No new mechanism: (a) — loses the flip guard until #1459. The operator chose (a), first and on the re-ask after blind notes were shown to flip too.
- D-6: (a) name the fix line, no checker — auditable by the human and the replay; (b) name it and verify in verdict-check — law in the harness, a new checker; (c) No new mechanism: the marker without a line — the demotion cannot be audited. The operator chose (a) because the overhaul adds no new checker unasked. An earlier answer chose the marker without a line.
- D-7: (a) lane only, a conditional block outside the lockstep pairs — the manual review gates as today; (b) manual too — trusts verdict comments the build can post. The operator chose (a) because the manual review has no trusted round count.
- D-8: (a) fixed at round 3 — no schema, lint or docs; (b) a config key — more surface for a number nobody asked to tune. The operator chose (a).
- D-9: (a) judgment findings only — rule-raised blockers keep gating; (b) every source — a broken deleted-path reference can merge as a note. The operator chose (a) because a rule-raised blocker rests on a mechanical check.
- D-10: (a) a replay before merge — about four reviews, catches an ignored rule; (b) a post-merge read — shows only after shipping; (c) exempt — nothing confirms the rule works. The operator chose (a), after the rule to replay a reviewer-prompt fix before shipping.
- D-11: (a) accept the side effect — only viable option without cross-launch state; (b) reopen cross-launch counting — a larger change. The operator chose (a).
- D-12: (a) both tags — the goal holds whichever tag the reviewer picks; (b) blockers only — a note-tagged edge case still gates. The operator chose (a).
- D-13: (a) row scoring unchanged — rows keep gating, #1459 removes the route; (b) demote row violations too — softens the record's binding rows. The operator chose (a).
- D-14: (a) add one clause — the operator doc stays true; (b) leave the doc — it misstates later-review gating. The operator chose (a).
- D-15: (a) exempt — the review reads the diff; (b) holds via check-lockstep-pairs — proves agreement, not "unchanged". The operator chose (a).
- D-16: (a) holds, extend case (l2) — guards the prescribed format; (b) exempt — a tightened pattern goes uncaught. The operator chose (a).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: unchecked — review-session behavior; model-free CI runs no review session, so the operator replays #1468's round-3 reviews before the merge
AC-2: run-later-round-selftest lr1: the round-3 review prompt carries the demotion block with its round number, and the round-1 and round-2 prompts do not
AC-3: unchecked — review-session behavior; model-free CI runs no review session, so the operator replays #1468's round-3 reviews before the merge
AC-4: unchecked — review-session behavior; model-free CI runs no review session, so the operator replays #1468's round-3 reviews before the merge
AC-5: exempt — a property of the diff, read at review
AC-6: holds — verdict-check accepts an approve whose Notes hold a marked later-round note

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Round-3 review prompt text emitted by run.sh | decided (D-7) |
| S-2 | Marked later-round note line read by verdict-check | decided (D-6) |
| S-3 | Rounds 1 and 2 review prompts | decided (D-2) |
| S-4 | Manual `/dev-pipeline:review` prompt | decided (D-7) |
| S-5 | Joined verdict from verdict-join.sh | decided (D-5) |
| S-6 | Operator doc, run/SKILL.md later-review sentence | decided (D-14) |
| S-7 | PR body `## Before you merge` replay line | decided (D-10) |
| S-8 | Commit status and minimize-verdicts | out-of-scope — both read only line 1 of the verdict, which this change does not alter. |
| S-9 | Build prompt for the next round | out-of-scope — it already calls a later-round note optional to fix. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: interviewed (feature) on a thin ticket with a key. spec-reviewer: two loops; the first found one blocker, folded; the second found none, two gaps folded. The interview resolved 16 decisions. implementability-probe: one guess-point, settled from the code as D-22.

Split: not split. One rule in one prompt block of run.sh; the register passed 10 rows, and Split re-read it as facets of that one rule, not separate deliverables.

Explore: done. Read run.sh's later-review, grounds, grammar and round loop, verdict-check, verdict-join, the lockstep check, the later-round selftest, and #1468's 12 verdicts and saved run state.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: assembled-prompt-coherence opus 6 · launch-round-state opus 6 · downstream-readers opus 6 · motivating-history-replay opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 3 (D-4, D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | assembled-prompt-coherence | The block lands after both overridden sentences and before the grammar (`run.sh:1344-1345`) | new | became D-7 |
| F-2 | assembled-prompt-coherence | The grounds sentence adds two later-review grounds the override did not name (`run.sh:1293`) | new | became D-7 |
| F-3 | assembled-prompt-coherence | The grammar's Notes line defines a later-round note narrowly and is emitted after the block (`run.sh:1360`) | new | became D-7 |
| F-4 | assembled-prompt-coherence | The unchanged-line note rule and the grammar's gating sentence also contradict the block (`run.sh:1337`, `:1366`) | new | became D-7 |
| F-5 | assembled-prompt-coherence | Pass 1 says a note gates like a blocker, and only pass 2 can demote (`pass-1-review.md:29`) | new | became D-7 |
| F-6 | assembled-prompt-coherence | The prompt states no round number, and a changed-lines failure emits no block (`run.sh:1510-1515`) | not material | not material — no set means nothing to demote |
| F-7 | launch-round-state | ROUND is set before the review prompt is built (`run.sh:150`, `:2250`) | already-had | already had — D-2 |
| F-8 | launch-round-state | The round must come from `$ROUND`, never the attempt id (`run.sh:2258`) | new | became D-17 |
| F-9 | launch-round-state | A resumed launch's round 1 is a full review (`run.sh:152`) | already-had | already had — D-11 |
| F-10 | launch-round-state | PRIOR_SHA can be empty at round 3 when changed-lines.sh fails (`run.sh:1509-1515`) | not material | not material — a full review has no fix lines |
| F-11 | launch-round-state | Case lr1 already captures round 1-3 review prompts (`run-later-round-selftest.sh:72-75`) | already-had | already had — D-18 |
| F-12 | launch-round-state | A new fixture inherits lr1's `FAKE_PLAIN_PLAN` (`run-selftest-lib.sh:150`) | new | became D-18 |
| F-13 | downstream-readers | verdict-check already accepts the marked form by prefix (`verdict-check.sh:180`) | already-had | already had — D-16 |
| F-14 | downstream-readers | The join also flips on a blind note at a demoted fix line (`verdict-join.sh:248`) | already-had | became D-5 |
| F-15 | downstream-readers | Minimize and the commit status read only line 1 (`post-review-status.sh:90-99`) | not material | not material — no reader of Notes |
| F-16 | downstream-readers | Terminal details read only Findings lines (`run.sh:2414`) | not material | not material — demoted notes need no terminal line |
| F-17 | downstream-readers | Carried notes act only under `--max-rounds` 4 or more (`run.sh:1327-1343`) | already-had | already had — D-11 |
| F-18 | downstream-readers | The frozen grammar, emitted last, excludes the new note (`run.sh:1352-1369`) | new | became D-7 |
| F-19 | motivating-history-replay | #1468 holds 12 lane verdicts and 16 lane blockers over 4 launches (PR comments) | already-had | already had — D-1 |
| F-20 | motivating-history-replay | No round-3 blocker's cited line is in its changed-lines set (`changed-lines.sh:71-80`) | already-had | became D-4 |
| F-21 | motivating-history-replay | L1's round-3 fix touched only shakedown, so its blocker gates (`git diff f35edf3c 49f0f1e9`) | already-had | became D-4 |
| F-22 | motivating-history-replay | L2-L4 round-3 blockers name an in-set supporting line (verdict comments on #1468) | already-had | became D-4 |
| F-23 | motivating-history-replay | The ticket's examples fall in round 2 or a full review (`frame-compare/SKILL.md:80`) | already-had | became D-4 |
| F-24 | motivating-history-replay | All 16 blockers are new defects, two classifications borderline (`run.sh:1336`) | already-had | already had — D-19 |
| F-25 | premortem | On #1468 the rule as first decided would demote nothing (`changed-lines-3.3.txt`) | already-had | became D-4 |
| F-26 | premortem | Demotion removes the anchor the join merges a blind note into (`verdict-join.sh:238-247`) | already-had | became D-5 |
| F-27 | premortem | Under defaults the rule acts only in a launch's last review (`run.sh:304`) | already-had | already had — D-11 |
| F-28 | premortem | No tool supports the replay; the saved round-3 prompts could be its input (`run.sh:2355`) | new | became D-21 |
| F-29 | premortem | No model-free check tells a valid demotion from an invalid one (`verdict-check.sh:180`) | already-had | became D-6 |
| F-30 | premortem | The same-or-new call is unrecorded and decides whether the rule fires (PR #1468 verdicts) | not material | not material — the marker's fix line makes it auditable |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Mechanism | From a later round, a new finding on a prose fix line becomes a non-gating later-round note (ticket candidate 2) |
    | D-2 | From which round | Per launch, from ROUND 3 |
    | D-3 | What is prose | Per finding: the finding's file is a .md file |
    | D-4 | Fix lines | The existing changed-lines set ($CHANGED_SEEN, within 3 lines of a hunk) |
    | D-5 | Blind join | Unchanged; left to #1459 |
    | D-6 | Note form | Existing later-round note prefix plus a marker naming the demotion and its round |
    | D-7 | Manual review | Unchanged; the rule is a conditional block outside every LOCKSTEP pair |
    | D-8 | Round configurable | Fixed at 3, no config key |
    | D-9 | Sources covered | Judgment findings only (pass 1, review session); rule-raised blockers gate |
    | D-10 | Verification | AC-1/3/4 unchecked in CI; operator replays #1468's four round-3 heads before merge |
    | D-11 | Relaunch side effect | Accepted: a relaunch's full first review can re-gate a demoted item |
    | D-12 | Tags covered | Both [blocker] and [note] |
    | D-13 | Row scores | Unchanged; violated/undeterminable rows gate every round |

    Facts:
    - run.sh:1339 "A new [blocker] gates on any line"; the changed-lines set only demotes new notes on unchanged lines (:1337) and limits the blind join.
    - ROUND resets per launch (run.sh:150), default maxRounds 3 (:304); each launch's first review is a full review (later_review, :1505).
    - verdict-check.sh:180 skips lines starting "- later-round note: "; approve gates only on Findings tags and rows.
    - Lockstep pairs are discovered from markers (scripts/check-lockstep-pairs.sh); verdict-grammar and review-later-round each pair run.sh with review/SKILL.md.
    - run-later-round-selftest.sh captures prompt-2/4/6 for rounds 1/2/3; verdict-check-selftest.sh (l2) approves with later-round notes.
    - #1468: 4 launches, 12 rounds, 16 lane blockers; 15 cite an AC or D-row; plain shadow agreed on 1, 0 blockers rounds 4-12; rows violated only in round 1.

</details>
