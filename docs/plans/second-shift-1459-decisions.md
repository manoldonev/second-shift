# Decision record — #1459 The lane review stops grading record rows, and its review session judges the blind findings

Receipt: v6

## Summary

The lane review and `/dev-pipeline:review` stop scoring record rows. They read the record after the code review, list departures, and report code that contradicts a human-decided row as a finding. Both accepted-break exemptions go. The review session judges every pass-1 and blind finding before it writes its verdict, and the join adds only what the session did not drop. review-lead takes the same judging step, and the checker loses its record mode.

Open regions: OR-1, the wording inside the three new `## Notes` lines after their fixed starts. The build uses the stated default.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | One slice or two | One slice for the whole ticket. The operator kept it after the register passed 10 decisions. | user-answered | intent |
| D-2 | What changes in review-lead | Judging only. review-lead's lead judges each blind finding by AC-4's rule and writes the same `- dropped:` lines. The rule "Never edit, drop or soften a `[blind]` finding after the join" goes. Its row scoring through scope-completeness-reviewer stays. This closes #1343. | user-answered | intent |
| D-3 | What "one set of prompt files" means | The lockstep copies stay, and the build edits every copy. Nothing moves into shared files. review-lead keeps its own prompts. Departs from the ticket's Summary: it read "One set of prompt files for the lane review, `/dev-pipeline:review` and review-lead". | user-answered | intent |
| D-4 | Where departure, decided and dropped lines go | In `## Notes`, as lines that start `- departed:`, `- decided:` or `- dropped:`. verdict-check.sh leaves these lines out of its 150-word Notes count. Inputs: none — the review session writes the verdict. Outputs: line 1 `verdict:`, line 2 `reviewed:`, an optional `reason:` line, the `reviewed-by:` line, `## Summary`, `## Findings`, then `## Notes`. There is no `## Decision record rows` section. Errors: verdict-check.sh exits 1 and names each broken rule. run.sh then re-spawns the review once, as today. Departs from the ticket's "This is not a prompt-only change" list: it read "call `verdict-check.sh` in its existing no-record mode". | user-answered | intent |
| D-5 | The pause-and-ask rule | A prompt rule with no checker behind it. Both copies say this. A row is `deferred` under a `pause-and-ask` region at the first commit and `user-delegated` at the head. That row is a `[blocker]` that names the row. | user-answered | intent |
| D-6 | What keeps the caller look of row-reach | Row-reach stays as a look, without a score. It applies to `user-answered` and `ticket-sourced` rows only. When such a row says where a rule applies, the review reads every caller of the unit that holds the rule. A caller left outside the rule is a `[blocker]` at that caller's file:line. | user-answered | intent |
| D-7 | The deferred-cost row rule | The look stays and the score sentence goes. The review still states the worst-case bound for a row that names a deferred or unmeasured cost. A bound that breaks an existing caller or existing data is a `[blocker]`. A bound inside a risk that a `user-answered` or `ticket-sourced` row accepts is a `- decided:` line. | user-answered | intent |
| D-8 | Which sources make new behavior "decided" | Three sources count: the ticket text, a design frame, or a `user-answered` or `ticket-sourced` record row. `<where>` quotes the ticket line, or names the frame id or the row id. A test-intent exemption is such a row, so a missing-test finding on an exempt AC is a `- decided:` line. A mechanism that such a row prescribes is reported the same way. From: F-13. Departs from AC-3: it read "New behavior the ticket or a designer chose". | user-answered | intent |
| D-9 | How much of #1319 this ticket takes | Both of its criteria, and #1319 closes. Pass 1, plain-review.md and the review text say that items under the ticket's `## Post-merge checks` heading get no finding. intake's receipt.md, requirements.md and split.md name the lane review, not "the scope gate", as what carries them. | user-answered | intent |
| D-10 | When the replay read runs, and who runs it | The operator runs the first read before the merge. It runs the replay's lane arm on the PR head against the 2026-12-13 baseline. The operator merges only on no loss. The read is an operator step outside the diff. The second read, on the rebuilt record-row misses, is PM-1. Departs from the ticket's How it ships: it read "read on the first batch and again on the record-row misses under the current rules once their tickets are rebuilt". | user-answered | intent |
| D-11 | How the review session gets the blind findings | run.sh collects pass 1 and the blind run, then spawns the review session with both drafts in its prompt. When the blind run fails, the review runs on pass 1 alone, and `## Notes` says why, as today. `/dev-pipeline:review` waits for its blind run and reads that draft before it writes its verdict. | user-answered | intent |
| D-12 | Whether pass-1 findings are judged like blind ones | Yes. A pass-1 finding stays unless a code read or a command disproves it. A pass-1 finding the session drops gets the same `- dropped:` line. Departs from AC-4: it read "that session judges each blind finding". | user-answered | intent |
| D-13 | What the join does after the change | The join adds every blind finding on a changed line, except those that the lane draft lists. It skips only a blind finding that a `- dropped:` or `- decided:` line names by its marked id `blind <id>` (D-28). A line's site names no blind finding, so an unjudged blind finding beside a judged one still joins. An added finding still turns an approve into needs-work. The silent drop near a quoted `## Notes` line goes. Inputs: the lane draft and the plain draft or '' (required). Also `--why`, `--format`, `--changed`, `--telemetry` and the cost and wall flags (optional, unchanged). Outputs: the joined verdict on stdout. Errors: exit 2 on usage or an unreadable input, as today. Changed in build: the 3-line site rule removed every blind finding within 3 lines of a judged site, unjudged blockers included, against AC-4's "kept unless disproved"; the join now matches the marked id, a field every dropped and decided line that judges a finding now carries. | user-delegated | intent |
| D-14 | How one site rated two ways is listed | A blind blocker within 3 lines of a lane note tags that note and adds no finding. The form is `- [note] N1 [blind: blocker] path:line — …`. The lane's id and wording stay. The `lane vs blind` line counts the pair as rated differently. | user-answered | intent |
| D-15 | The hidden plain-vs-lane line | Version 6, with a fate for a judged-out finding. Inputs: none — verdict-join.sh writes it. Outputs: `<!-- plain-vs-lane: {...} -->` with `"v":6`. A blind row's fate is its posted id, `absorbed`, `paired`, `judged-out`, `decided` or `dropped-unchanged`. The `dropped-notes` fate is gone. Errors: none — a value the join cannot compute is null, as in v5. | user-answered | intent |
| D-16 | Who writes the departure lines | The review session, with nothing to check its list. It compares the record at its first commit with the record at the head. It writes one `- departed:` line for each row that the build edited, added or deleted, and names who decided. | user-answered | intent |
| D-17 | The checker's three-argument record mode | It is deleted, with its rules, selftest cases and fixtures. Every caller moves to the one-argument form. A verdict that still has a rows table now fails a `--recheck`. Inputs: one body file (required). Outputs: exit 0 when the body passes, and exit 1 with one line per broken rule. Errors: exit 2 on any other argument count or an unreadable file. run: `grep -rnE 'verdict-check\.sh.*(record-at-first\|"\$fr"\|<record at FIRST>\|"\$5")' plugins --include='*.sh' --include='*.md' --exclude='*selftest*' --exclude=verdict-check.sh` → post-review-status.sh:90, review/SKILL.md:349, run.sh:1486, run.sh:1923. From: F-26 | user-answered | intent |
| D-18 | How the replay scores a finding on an accepted break | Before the read, the operator removes from each case's `accepted` list every entry that is a break of existing data, existing callers or a security boundary. This happens in the strategy repo, outside the diff. The 2026-12-13 baseline is re-graded for those cases, with no new lane runs. From: F-4, F-20 | user-answered | intent |
| D-19 | Whether this PR changes the replay kit | Yes. `lane-review.sh` takes run.sh's new round order. The fixture's fake reviewer drops its rows table. The replay selftest is updated. From: F-3, F-28 | user-answered | intent |
| D-20 | AC ids on the ticket's requirements | The ticket's five numbered requirements now read AC-1 to AC-5, in place. Their text changed only where a departure row says so. The operator amended the body at intake. | user-answered | intent |
| D-21 | A test for AC-2 | AC-2 is exempt from a test. It is prompt text, and the repo bans prose-presence guards. The pre-merge replay read measures it. | user-answered | intent |
| D-22 | A test for AC-5 | AC-5 is exempt from a test. It is prompt and doc text, and the repo bans prose-presence guards. | user-answered | intent |
| D-23 | post-review-status.sh arguments | They stay as they are. Only its checker call drops the two record files: plan-coverage.sh still reads them. Inputs: `[--repo <owner/name>] <pr> <sha> <body-file> <record-at-head> <record-at-first> <target-url>`, or the `--recheck <comment-id>` form (required, unchanged). Outputs: the `second-shift/review` status. Errors: exit 1 when the body breaks a rule, 2 when it cannot be checked, 3 when the post fails, as today. run: `grep -n 'plan-coverage.sh" --head "\$4" "\$5"' plugins/dev-pipeline/tools/post-review-status.sh` → 104 | codebase-derived | fact |
| D-24 | Copies of the build's row clause | Two copies lose the clause "Fix each record row … violated or undeterminable". One is run.sh's build prompt. The other is build/SKILL.md, outside any lockstep marker. run: `grep -n 'record row.*violated or undeterminable\|record row scored' plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/build/SKILL.md` → run.sh:1335, build/SKILL.md:79 | codebase-derived | fact |
| D-25 | Lockstep groups the change edits | review-record-grounds, review-pause-and-ask, review-row-reach, review-later-round and verdict-grammar sit in run.sh and review/SKILL.md. verdict-style has a third copy in review-lead/SKILL.md. review-correctness pairs pass-1-review.md with the bench arm `arms/lane-review.md`. run: `grep -rl 'LOCKSTEP-BEGIN review-correctness' plugins` → pass-1-review.md, code-review-bench-eval/arms/lane-review.md, code-review-bench-eval/README.md | codebase-derived | fact |
| D-26 | Suites that pin today's behavior | These suites change with the code. run-selftest-lib.sh's `vbody` has a rows table and no Summary or reviewed-by line. run-verdict vc2 and vc3 test record-mode rules. run-joined j1 checks that the blind run still runs during the review, and j2 and j2n check the flip. verdict-join r6 and r14, and post-review-status p3, also change. A new case can show the order: its fake review session finds the blind draft already present when it starts. run: `grep -nE '^# \((j1\|j2\|j2n)\)' plugins/dev-pipeline/skills/run/run-joined-selftest.sh` → 19, 57, 73. From: F-7, F-9, F-22, F-23, F-24 | codebase-derived | fact |
| D-27 | When review-lead's lead judges the blind findings | Before the join. The lead waits for the blind run, reads its draft and writes `- dropped:` lines into its report. Then it runs the join. The rule at review-lead/SKILL.md:384, "Never open the files in it yourself", goes. | user-answered | intent |
| D-28 | How a line names the finding it judged | By a marked id: `blind <id>` for a blind finding, `pass-1 <id>` for a pass-1 finding. Every dropped or decided line that judges a finding carries it after its file:line, or alone in that slot when the finding has none: `- dropped: <file:line> <marked id> — <the finding> — <what disproved it>`. A decided line for a test-intent exemption carries none. The join reads only `blind <id>`. A bare id never names a finding, because all three reviews number theirs `B<n>` and `N<n>`. Changed in build: the marked id was only for a finding with no file:line and the join matched the rest by site, which removed unjudged findings beside a judged one; the marked id is now a field of every judging line, and this replaces OR-1's default form for dropped and decided lines. | user-delegated | intent |
| D-29 | A blind finding near both a lane finding and a `- dropped:` line | A dropped line that names the blind finding by its marked id wins. The lane finding gets no tag, and the blind row's fate is `judged-out`. A dropped line that does not name it leaves it to the pairing rules. Changed in build: a dropped line now names its finding by marked id (D-28), so being near a dropped line no longer judges a finding. | user-delegated | intent |
| D-30 | The split tag in a review-lead report | It goes after the dimension tag: `- [note] N1 [Maintainability] [blind: blocker] path:line`. post-pending-review.sh strips it from the posted review, with the other blind tags. | user-answered | intent |
| D-31 | What "a command" may be in AC-4 | The commands the review session may already run: git, jq and the gh reads. The review's grants and the rule against running the repo's checks stay. | user-answered | intent |
| D-32 | The round-3 demotion of `.md` findings | It stays as it is: it covers findings from pass 1 and from the session, not blind findings. | user-answered | intent |
| D-33 | A judged-out finding in the `lane vs blind` line | It is still counted, as the dropped findings are today: the join pairs every blind finding. run: `grep -n 'for (i = 1; i <= pt; i++) if (!puse\[i\]) row(0, i)' plugins/dev-pipeline/tools/verdict-join.sh` → 214 | codebase-derived | fact |
| D-34 | The grammar's Notes item for a ticket-accepted break | It goes with AC-2's exemption: the Notes item "a break that only the ticket text accepts" has no source left. run: `grep -n 'a break that only the ticket text accepts' plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/review/SKILL.md` → run.sh:1499, review/SKILL.md:268 | codebase-derived | fact |
| D-35 | A head that deletes its decision record | The run still stops at `verdict-uncheckable`, as it does today. run.sh's verdict check refuses before the checker runs when the record is missing at the head. The suites run-verdict vc6 and run-block b5 keep their expectations. Added in build: record mode was the only thing that stopped a run whose build deleted the record, and D-17 removes it; without a check, such a head binds an approve. | user-delegated | intent |

Options weighed:

- D-1: (a) two slices, the subtraction first — each fits one build session and gets its own replay; (b) one slice, as written — one PR of about 25 files and one replay, a risk to the build cap; (c) two slices, the judging first — fixes the flipped approve first. The operator chose (b) because it keeps one change and one replay. Asked again at the size escalation: (a) keep one slice; (b) split now. The operator chose (a).
- D-2: (a) judging only — one join behavior, #1343 closes, unmeasured for review-lead; (b) nothing, lane only — one script with two behaviors; (c) judging and no row grading — one rule on all three surfaces, unmeasured. The operator chose (a) because the ticket's title scopes row grading to the lane.
- D-3: (a) No new mechanism: keep the copies — loses nothing the requirements ask for; (b) extract to files in this ticket — the move and the change are not separable; (c) extract later in its own ticket. The operator chose (a) because the ticket's work list edits both copies.
- D-4: (a) Notes, exempt — one small checker edit; (b) No new mechanism: Notes, counted — loses: a busy PR fails the word limit and re-spawns the review; (c) departures in Summary — capped at 8 lines; (d) new sections — every verdict reader must learn them. The operator chose (a) because later-round notes and resolved lines work that way.
- D-5: (a) a prompt rule only — nothing checks it; (b) keep the checker rule — new checker plumbing; (c) retire the rule — the human must catch it. The operator chose (a) because the epic adds no checker.
- D-6: (a) keep, for human-decided rows — rewording only; (b) keep, for every row — wider than AC-1; (c) No new mechanism: delete it — loses the per-row caller enumeration. The operator chose (a) because AC-1 makes those rows' contradictions findings.
- D-7: (a) keep the look; (b) delete the rule — loses the forced worst-case bound. The operator chose (a), the same choice as for row-reach.
- D-8: (a) ticket, frame and human rows; (b) also user-delegated rows — delegated choices never raised; (c) ticket and frames only — interview answers flagged as defects. The operator chose (a) because it is today's rule for who decided.
- D-9: (a) both criteria, and #1319 closes — intake-toolkit joins the PR; (b) AC-1 only — one more small ticket. The operator chose (a) because a separate run costs more than two doc sentences.
- D-10: (a) before the merge, run by the operator — the PR waits; (b) after the merge, as a post-merge check — main runs an unmeasured review in between. The operator chose (a) because a loss means the change does not ship.
- D-11: (a) run.sh waits for both — a later review start; (b) the review starts on pass 1 and reads the blind draft from a file — a late blind run is never judged. The operator chose (a) because the scheduler already has the collect step.
- D-12: (a) the same rule for pass 1 — fewer wrong findings, kept visible by the dropped line; (b) pass 1 stays fixed — a disproved pass-1 finding still gates. The operator chose (a), one rule for both.
- D-13: (a) the join adds all but the dropped findings — an unmentioned finding is kept; (b) the session writes everything — a missed finding no longer gates; (c) the session writes, unjudged findings only counted — a finding can vanish silently. The operator chose (a) because "kept unless disproved" keeps an unmentioned finding. In build, how the join finds the dropped findings: (a) No new mechanism: the 3-line site rule in `judged()` at plugins/dev-pipeline/tools/verdict-join.sh:188 — removes every unjudged blind finding within 3 lines of a judged site, a migration blocker beside a decided cache line included; (b) the exact file:line — a second finding on the same line still vanishes unjudged, and a line that cites a nearby line removes nothing; (c) the marked id `blind <id>` the line names — one more field per judging line, and a line written without it removes nothing, so a missed id keeps the finding. The build chose (c) because only the id names the one finding the session judged, and its failure keeps a finding instead of hiding one.
- D-14: (a) tag the lane note — the form #1404 built and checked; (b) take the blind severity — the lane id changes. The operator chose (a).
- D-15: (a) a new fate, v6; (b) a new fate, keep v5 — old and new rows mix; (c) No new mechanism: no fate — loses the count of what judging removes. The operator chose (a).
- D-16: (a) No new mechanism: the session writes them — loses today's guarantee; (b) the scheduler computes them — a new record-diff step; (c) the session lists, the checker verifies — a new checker rule. The operator chose (a) because the epic adds no checker.
- D-17: (a) delete record mode — old verdicts fail a recheck; (b) leave it unused — dead code; (c) tolerate old tables — a review-lead report with a table stops failing. The operator chose (a) because CLAUDE.md removes what a change orphans.
- D-18: (a) re-tag the cases — a case edit and a re-grade; (b) the kit counts them apart — a kit change; (c) score as today — the new lane is charged for AC-3. The operator chose (a) because the case files are the operator's.
- D-19: (a) yes, in this PR — the only way the read measures the change; (b) no, separately — CI goes red and the read measures today's lane. The operator chose (a).
- D-20: (a) label AC-1 to AC-5 — a test per AC and the probe; (b) leave them unnumbered — loses both. The operator chose (a).
- D-21: (a) exempt; (b) require a test — a banned grep guard. The operator chose (a).
- D-22: (a) exempt; (b) require a test — a banned grep guard. The operator chose (a).
- D-27: (a) before the join — one join rule serves both, counts stay right; (b) after the join — a stale fate and wrong counts. The operator chose (a).
- D-28: (a) No new mechanism: a marked id for a finding with no file:line only, the site for the rest, at plugins/dev-pipeline/tools/verdict-join.sh:319 — the join must match the rest by site and removes unjudged findings beside a judged one; (b) a marked id on every judging line — one more field per line, and it cannot collide; (c) a bare id — removes an unrelated finding of the same number. The operator chose a marked id over a bare id at intake; the build chose (b) because the site is what removed the unjudged findings.
- D-29: (a) the dropped line that names the finding wins; (b) any dropped line near the finding wins — an unjudged finding beside it vanishes; (c) pairing wins — the verdict shows a severity the session rejected. The build chose (a) because the explicit judgment is the point of AC-4, and being near a judged site is no judgment.
- D-30: (a) after the dimension tag, stripped on posting — post-pending-review.sh joins the PR; (b) after the tag, posted — lands raw in the defect text; (c) before the tag — the posted review loses its pillar. The operator chose (a) because a colleague's PR shows no internal tags.
- D-31: (a) today's grants; (b) widen the grants — a new grant for every consumer. The operator chose (a) because the scheduler already ran the checks.
- D-32: (a) keep as it is; (b) extend to blind findings — one more join rule. The operator chose (a).
- D-35: (a) keep the stop as a record-presence check in run.sh's verdict check — one git read, and the terminal and its suites stay; (b) No new mechanism: drop it with record mode, at run.sh's `verdict_check` — loses the stop, so a build that deletes its record binds an approve; (c) a rule in the review prompt — a session must notice the missing file. The build chose (a) because it keeps an existing guard at its existing exit.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Wording inside the three new Notes lines, after their fixed starts | reversible-default-and-flag |

OR-1 default: `- departed: D-n — <what changed> — decided by <who> (<provenance>)`, `- decided: <file:line> — <the behavior> — <where>`, and `- dropped: <file:line> — <the finding> — <what disproved it>`. A finding with no file:line takes its marked id in the file:line slot (D-28). The intake agent drafted it from AC-1, AC-3 and AC-4. Reversing it costs a prompt edit and the join's line match.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: run.sh binds a lane verdict that has no `## Decision record rows` section and posts its status
AC-2: exempt — prompt text; the repo bans prose-presence guards, and the pre-merge replay read measures it
AC-3: verdict-check.sh passes a `## Notes` section that `- decided:` lines take past 150 words, and fails the same words written as prose
AC-4: run.sh's review prompt carries the blind run's draft, because the blind run is collected before the review session starts
AC-5: exempt — prompt and doc text; the repo bans prose-presence guards

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The lane verdict comment's grammar | contract (D-4) |
| S-2 | `verdict-check.sh` arguments and exit codes | contract (D-17) |
| S-3 | `verdict-join.sh` arguments and joined output | contract (D-13) |
| S-4 | The hidden plain-vs-lane telemetry line | contract (D-15) |
| S-5 | `post-review-status.sh` arguments and exit codes | contract (D-23) |
| S-6 | run.sh's review round order | decided (D-11) |
| S-7 | A blind run that fails or times out | decided (D-11) |
| S-8 | The review prompt's judging and departure text | decided (D-12) |
| S-9 | Two findings at one site, rated differently | decided (D-14) |
| S-10 | The build prompt's row clause | decided (D-24) |
| S-11 | The manual `/dev-pipeline:review` flow | decided (D-11) |
| S-12 | review-lead's report and join step | decided (D-2) |
| S-13 | The replay kit's lane arm and fixture | decided (D-19) |
| S-14 | intake's post-merge wording in three docs | decided (D-9) |
| S-15 | Rechecking an old verdict that has a rows table | decided (D-17) |
| S-16 | The bench arm's review-correctness copy | decided (D-25) |
| S-17 | Replay case `accepted` lists | out-of-scope — the cases live in the operator's strategy repo, outside this diff |
| S-18 | review-lead's posted review on a colleague's PR | decided (D-30) |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not implementable as written, with two gaps for the operator: the join after the change and review-lead's scope. The interview settled both, and resolved its warnings from the code or by asking. The operator labeled the requirements AC-1 to AC-5 at the Receipt. implementability-probe: one round, two blocking guess-points and four more, all answered by the operator (D-27 to D-32). It reported every AC covered.

Split: triggered by two deliverables, the record subtraction and the judging step. codebase-explorer mapped about 25 files in two plugins. The operator chose one slice, and kept it when the register passed 10 decisions.

Explore: done. Read run.sh's review prompt and round order, verdict-check.sh, verdict-join.sh, post-review-status.sh, the review and review-lead skills, the replay kit's lane script, and plan v9 in the strategy repo.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: the ticket had no AC block. On the operator's answer, the second replay read moved to `## Post-merge checks` as PM-1 (D-10).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: verdict-consumer-inventory opus 6 · review-round-control-flow opus 6 · finding-removal-paths opus 6 · ship-gate-and-guards opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 2 (D-18, D-19)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | verdict-consumer-inventory | The review prompt's self-check and the manual skill also call the checker in record mode (`run.sh:1486`, `review/SKILL.md:349`) | already-had | already had — D-17 |
| F-2 | verdict-consumer-inventory | No-record mode drops the pause-and-ask check and requires reviewed-by and Summary (`verdict-check.sh:57-75`) | already-had | already had — D-5 |
| F-3 | verdict-consumer-inventory | The replay kit copies the old order and its fake reviewer writes a rows table (`fixture/fake-claude.sh:43`) | new | became D-19 |
| F-4 | verdict-consumer-inventory | The replay grader charges a finding on an accepted decision against the arm (`replay.py:509`) | new | became D-18 |
| F-5 | verdict-consumer-inventory | build/SKILL.md:79 holds an unguarded second copy of the build row clause | already-had | already had — D-24 |
| F-6 | verdict-consumer-inventory | review-lead still scores rows through scope-completeness-reviewer (`review-lead/SKILL.md:621`) | already-had | already had — D-2 |
| F-7 | review-round-control-flow | The reorder moves the blind collect before the spawn, and case j1 inverts (`run-joined-selftest.sh:22`) | new | became D-26 |
| F-8 | review-round-control-flow | The blind run's failure paths and the retry path under the new order (`run.sh:2523-2561`) | already-had | already had — D-11 |
| F-9 | review-round-control-flow | The `vbody` fixture fails no-record mode on three rules (`run-selftest-lib.sh:196`) | new | became D-26 |
| F-10 | review-round-control-flow | Matching a blind blocker to any lane finding lists the r14 pair once (`verdict-join.sh:303`) | already-had | already had — D-14 |
| F-11 | review-round-control-flow | The retry prompt and later-round text mention the join (`run.sh:1474`, `run.sh:1551`) | not material | not material — the wording follows D-13 |
| F-12 | review-round-control-flow | Collecting the blind run first adds up to one review timeout per attempt (`run.sh:2530`) | already-had | already had — D-11 |
| F-13 | finding-removal-paths | The grounds text holds five removal grounds, and the ticket names one (`run.sh:1425`) | new | became D-8 |
| F-14 | finding-removal-paths | Rebuttals, round-3 demotion and pass 1's ticket-prescribed mechanism also remove findings (`pass-1-review.md:26`) | not material | not material — AC-3 already reports a ticket-chosen mechanism as decided |
| F-15 | finding-removal-paths | review-correctness pairs pass-1-review.md with the bench arm, not the review skill | already-had | already had — D-25 |
| F-16 | finding-removal-paths | The join silently drops a blind note near a quoted Notes line (`verdict-join.sh:308`) | already-had | already had — D-13 |
| F-17 | finding-removal-paths | Six dropped lines push Notes past the checker's 150 words (`verdict-check.sh:176`) | already-had | already had — D-4 |
| F-18 | finding-removal-paths | Row clauses and the review-lead flip sit outside the lockstep blocks (`build/SKILL.md:79`) | already-had | already had — D-24 |
| F-19 | ship-gate-and-guards | The replay grades hits and cannot see whether a session read the defect's line (`replay.py:399`) | not material | not material — D-6 keeps the look whatever the read shows |
| F-20 | ship-gate-and-guards | AC-3's intended findings would count as harm on a case's accepted break (`replay.py:501`) | new | became D-18 |
| F-21 | ship-gate-and-guards | Before-and-after needs two checkouts and two runs (`review-replay-eval/README.md`) | not material | not material — the 2026-12-13 baseline exists, so one PR-head run |
| F-22 | ship-gate-and-guards | Every run.sh scenario posts `vbody`, which no-record mode rejects, and vc2 and vc3 cannot pass | new | became D-26 |
| F-23 | ship-gate-and-guards | verdict-join r6 and r14 and run-joined j2 and j2n pin the flip (`verdict-join-selftest.sh:126`) | new | became D-26 |
| F-24 | ship-gate-and-guards | A case whose fake review finds the blind draft present at start fails on today's run.sh | new | became D-26 |
| F-25 | premortem | No-record mode drops the only harness check of a pause-and-ask region (`verdict-check.sh:157`) | already-had | already had — D-5 |
| F-26 | premortem | No-record mode refuses a `--recheck` of an old verdict with a rows table (`verdict-check.sh:119`) | new | became D-17 |
| F-27 | premortem | The near-a-quoted-Notes-line drop would swallow a blind note beside a decided line (`verdict-join.sh:300`) | already-had | already had — D-13 |
| F-28 | premortem | The replay kit measures the old order and grammar unless it changes too (`lane-review.sh:48-63`) | new | became D-19 |
| F-29 | premortem | Waiting for the blind run bounds the review start by one timeout, and v5 has no judged-out fate | already-had | already had — D-15 |
| F-30 | premortem | review-lead runs the same join, and the two plugins can be installed at different versions (`review-lead/SKILL.md:434`) | already-had | already had — D-2 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | One slice or two | One slice, as written. The operator chose it over a subtraction slice and a judging slice |
    | D-2 | What changes in review-lead | Judging only: its lead judges each blind finding, the never-edit rule goes, #1343 closes. Its row scoring stays |
    | D-3 | What "one set of prompt files" means here | The lockstep copies stay and both are edited. No extraction to shared files |
    | D-4 | Where departures, "decided:" lines and dropped blind findings go in the verdict | open: to ask. No-record mode fails any section but Summary, Findings, Panel and Notes, and fails Notes at 150 words |
    | D-5 | The pause-and-ask rule | open: to ask. Its only mechanical check is verdict-check's record mode, which the lane stops using |
    | D-6 | What carries the caller look that row-reach forced | open: to ask. The ticket says the look must not vanish |
    | D-7 | The deferred-cost row rule | open: to ask |
    | D-8 | Which rows make new behavior "decided" | open: to ask. Today a row names who decided only when user-answered or ticket-sourced |
    | D-9 | How far requirement 5 goes into #1319 | open: to ask. #1319 AC-1 is the review prompts, AC-2 is three intake docs |
    | D-10 | When the replay runs and who runs it | open: to ask. #1458 says the operator launches scored runs |
    | D-11 | How the review session gets the blind findings | open: to ask. Today plain is collected after the review session ends |
    | D-12 | Whether a pass-1 finding is judged like a blind one | open: to ask. Today no code read drops a pass-1 finding |
    | D-13 | What the join does after the change | open: to ask. Today it adds every unpaired blind finding and flips an approve |
    | D-14 | The form of a severity split at one site | open: to ask after D-13. The closed PR used a `[blind: blocker]` tag on the lane note |
    | D-15 | The telemetry line after the change | open: to ask after D-13. v5 has no fate for a finding the session dropped |

</details>
