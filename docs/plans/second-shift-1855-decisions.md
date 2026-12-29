# Decision record — #1855 Review: one line per bug and per old leak, and clearer build texts

Receipt: v8

## Summary

The review gets two rules on how it writes its notes, in the lane review and in review-lead. One bug that two reviews report is listed once, and old leaks with one cause are one line. The pending review on someone else's PR leaves out the rejected findings. Each build keeps the open questions of the record in the PR body. The message of a paused build names the form that the record lint takes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

Words: a "plain finding" is a finding of the blind review. An "own finding" is one of the review session, also when it came from pass 1 or the outsider session.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What a posted review leaves out | Each `- dropped:` line of `## Notes` and the indented lines under it. The present filter in `post-pending-review.sh` does it. The report file and the chat keep them. The decided and old-leak lines are posted as today. From: F-10 | user-delegated | intent |
| D-2 | Whether an empty search needs a proof of reach | No text is added. No wrong drop was seen, and the dependency rule already asks for the installed line. `git grep --no-index` also prints nothing behind a symlinked package. From: F-11, F-15, F-20. Departs from AC-2: the ticket asked for a rule that an empty search counts only when it can reach the files. The criterion leaves the ticket. | user-answered | intent |
| D-3 | Where the build is told to keep the open questions | In the pause-and-ask part of the build prompt. Each round and a build by hand get that part, and only for a record with such a region. The text also says to remove the line of an answered region, although the later prompt says to keep every other line. The later prompt names that exception. The section goes when nothing is left in it. Item 3 of the first prompt stays. The build skill does not change. From: F-3, F-18, F-22 | user-delegated | intent |
| D-4 | Which forms the message of a paused build names | Two of the three forms that the lint takes: two lettered options, and `fact question — <answer>`. The third, `only viable option`, is left out, because a paused question has more than one answer. Only `pause_detail` changes. The hand-off prompt gives the lettered form in its general rule. From: F-4 | user-delegated | intent |
| D-5 | How old leaks with one cause look | One line for each cause, with every place in it. "One cause" means that one change would close them all. A path that stays open after that change keeps its own line. Each place has the marked id of its finding, and all of them stand before the first ` — `. The join withholds a dropped line only for an id that stands there. A later review names only the places that are still open. From: F-5, F-16, F-19. Departs from AC-5: the ticket asked for the number of paths and one example. Here the line names every place. | user-answered | intent |
| D-6 | How the review says that two findings are one defect | With a line in `## Notes`, and no code: `- dropped: <file:line> blind <id> — <the finding> — same defect as <own id>`. The join already takes out a finding that such a line names. A finding that no line names is still added. From: F-7, F-8, F-9, F-21. Departs from AC-6: the ticket said that a covered defect is not added a second time. Here that holds only for a finding that the review names. | user-answered | intent |
| D-7 | Whether instruction text gets a test | No, for AC-5 and AC-6. Both ask only for text that a review session reads. The operator decided earlier in this work that pure instruction text needs no test. The report of the work lists both criteria. CI runs no model. | user-delegated | intent |
| D-8 | Limits of the same-defect line | It needs no quote, because the finding is not disproved. It is allowed only when the `Fix:` line of the own finding also ends the plain one. A plain blocker is never marked as the same defect as an own note. The two places are in different files or more than 3 lines apart, because the join pairs nearer ones. The own finding can be an outsider blocker, and the rule that nothing else ends such a blocker names this exception. The line never names a finding of the outsider session. | user-delegated | intent |
| D-9 | Which review gets the new texts | Both. review-lead has its own copy of the rules on dropped lines and on old leaks. Its checklist repeats that an old hole gets one line, and those sentences change too. run: `grep -l -e "- old leak: <file:line>" plugins/dev-pipeline/skills/review/SKILL.md plugins/review-toolkit/skills/review-lead/SKILL.md \| wc -l` → 2 | codebase-derived | fact |
| D-10 | Whether the withholding works with several ids on one line | Yes, when they stand before the first ` — `. The present cases (o9) and (o10) hold two ids. run: `grep -c "^LEAK='- old leak: src/old.ts:3 outsider B1, blind B2" plugins/dev-pipeline/tools/verdict-join-selftest.sh` → 1 | codebase-derived | fact |
| D-11 | Whether the grader of the review replay changes | No. It will count a marked finding as removed, and that changes no score. A reader of a replay can see the words `same defect as`. | user-delegated | intent |

Options weighed:

- D-1: (a) the filter in the posting script; (b) review-lead writes no dropped line — the join then adds the finding back; (c) leave it — the reviewer deletes the lines by hand. The agent (user-delegated) chose (a) because the script already leaves out two lines of this kind.
- D-2: (a) drop the part — a wrong drop stays possible, and none was seen; (b) one sentence in both reviews — more text in every review, and the search that it names can also miss a package. The operator (user-answered) chose (a). Operator: "Yes, drop it (Recommended)"
- D-3: (a) one text in the pause-and-ask part — some builds get it that add nothing; (b) a text for later rounds alone — a build by hand never reads it; (c) the whole list of the first prompt in each round — a long text for each build. The agent (user-delegated) chose (a) because each build with an open question reads that part.
- D-4: (a) name two forms in the message; (b) let the lint take a plain bullet — the record then holds no options. The agent (user-delegated) chose (a) because the options are the reason for the rule.
- D-5: (a) one line per cause, with every place — long when there are many places; (b) one line per cause, with a count and one example — the places must be searched again, and an id that is left out puts its dropped line into a public verdict; (c) as today, one line per leak. The operator (user-answered) chose (a) because the leak can be filed from that line. Operator: "One line per cause, all places (Recommended)"
- D-6: (a) the review marks it, text only — when it is wrong, the second bug is only one line in the notes; (b) a marker on the own finding that the join reads — it keeps the text of the second finding, and it needs new code; (c) No new mechanism: leave it — the build gets the same bug twice. The operator (user-answered) chose (a) because the bug is then listed once with no new code. Operator: "Yes, the review marks it (Recommended)"
- D-7: (a) no test — a later edit can weaken the text with no red check; (b) a check for the words — the repo's test rules forbid a check on prose. The agent (user-delegated) chose (a) because the operator gave this rule for the whole work.
- D-8: (a) the limits as written; (b) also when the fix ends only a part of the plain finding — the rest is then lost. The agent (user-delegated) chose (a) because a true finding must not be lost.
- D-11: (a) leave it — the count of removed items rises a little; (b) a sentence in the grader — it changes the instrument for a count that no score uses. The agent (user-delegated) chose (a) because the ticket is about the review and build texts.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-3 AC-4 AC-5 AC-6

AC-1: a posted review holds no dropped line of the notes and no line that continues one, the notes heading goes when nothing else stood there, a decided line and an old-leak line stay, and the report file is unchanged
AC-3: with an open region in the record, the prompt of a later round and the prompt of a build by hand say to name the open regions in the PR body and to remove an answered one, and with no such region no prompt says it
AC-4: the message of a build that paused on a region names the lettered form and the fact form of the bullet
AC-5: exempt — instruction text for a session, and CI runs no model (D-7)
AC-6: exempt — instruction text for a session, and CI runs no model (D-7)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The pending review on someone else's PR | decided (D-1) |
| S-2 | The report file and the chat of review-lead | decided (D-1) |
| S-3 | The findings and notes of a verdict with one bug at two places | decided (D-6) |
| S-4 | The old-leak lines in the notes | decided (D-5) |
| S-5 | The withheld lines on a repo that is not private | decided (D-5) |
| S-6 | The build prompt | decided (D-3) |
| S-7 | The section on what to do before the merge | decided (D-3) |
| S-8 | The message of a paused build | decided (D-4) |
| S-9 | The output of the join | out-of-scope — its code does not change (D-6) |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: a written ticket. The new body corrects its claims and drops one criterion. spec-reviewer: ready, no blocker. Its six warnings are settled in D-3, D-5, D-8 and in the criteria. The implementability probe ran on the finished record. It found each criterion covered or dropped by the operator, and nothing that blocks. Its one guess-point is settled in D-9 and AC-5.

Split: not split. Five small text and script changes fit one build.

Explore: done. Read the posting script, the join, the lane review, review-lead, the build prompt, the record lint and their tests. Ran the posting script with a fake `gh`, the join on three stored replay drafts, the lint on four bullet forms, and the search on ignored and symlinked files.

Fan-out: ran — 24 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: duplicate-text-readers opus 6 · script-probe failed · replay-history opus 6 · cold-session-reader opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 1 · questions added 0
The run was partial: `script-probe` failed after one retry. The intake session had run the scripts by hand before the pool came. That covers a part of this lens, and it was not a blind reading.
Ids: snapshot D-8 is ledger D-9. Snapshot D-9 is the `Split:` line.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | duplicate-text-readers | The filter of the posting script knows two line forms only, and no case holds a dropped line (`post-pending-review.sh:261`) | already-had | already had — D-1 |
| F-2 | duplicate-text-readers | The rule on an empty search stands in two copies (`review/SKILL.md:179`, `review-lead/SKILL.md:661`) | already-had | already had — D-2, D-9 |
| F-3 | duplicate-text-readers | The later prompt and the build skill both lack the rule on open regions (`run.sh:924`) | new | became D-3 |
| F-4 | duplicate-text-readers | The lint takes three forms of the bullet, not two (`ledger-lint.sh:217`) | overturned (snapshot: "The two forms of the lint") | became D-4 |
| F-5 | duplicate-text-readers | A grouped line with one id leaves the dropped lines of the other ids in a public verdict (`verdict-join.sh:401`) | new | became D-5 |
| F-6 | duplicate-text-readers | The join ignores a `[blind <id>]` marker, and a dropped line works (`verdict-join.sh:648`) | already-had | already had — D-6 |
| F-7 | replay-history | 6 of 304 lane verdicts on this repo's PRs hold a finding twice | new | became D-6 |
| F-8 | replay-history | 7 of 49 replay verdicts hold 8 added plain findings, 7 of them the same defect | new | became D-6 |
| F-9 | replay-history | The 14 pairs have no common distance, and 6 of them stand in two files | new | became D-6 |
| F-10 | replay-history | None of 9 review-lead reports holds a dropped line | new | became D-1 |
| F-11 | replay-history | Of 17 dropped lines, none rests on an empty `git grep` | new | became D-2 |
| F-12 | replay-history | The old-leak lines stand in the reviews of one repo and do not all have one cause | already-had | already had — D-5 |
| F-13 | cold-session-reader | A receipt edited as the message says fails the lint (`run.sh:527`) | already-had | already had — D-4 |
| F-14 | cold-session-reader | The message cuts the build's question at 400 characters, so its options can be missing (`run.sh:525`) | not material | not material — outside this ticket, told to the operator |
| F-15 | cold-session-reader | `git grep --no-index` prints nothing behind a symlink | new | became D-2 |
| F-16 | cold-session-reader | A dropped line of a grouped leak with no id stays in a public verdict | new | became D-5 |
| F-17 | cold-session-reader | The review session has no way to say that its finding covers a plain one (`run.sh:1044`) | already-had | already had — D-6 |
| F-18 | cold-session-reader | A build by hand never reads the later prompt (`build/SKILL.md:80`) | new | became D-3 |
| F-19 | premortem | After the grouping, a public verdict shows the other open paths | new | became D-5 |
| F-20 | premortem | The search that the ticket names can drop a true blocker with the skill's approval | new | became D-2 |
| F-21 | premortem | A `[blind <id>]` marker before a `[pass-1 <id>]` marker makes the join add a finding again (`verdict-join.sh:237`) | new | became D-6 |
| F-22 | premortem | The line of an answered region stays, because a later build keeps every other line (`run.sh:924`) | new | became D-3 |
| F-23 | premortem | A decided line in a posted review also has an internal id | already-had | already had — D-1 |
| F-24 | premortem | The hand-off prompt has the same sentence on the bullet (`run.sh:944`) | already-had | already had — D-4 |

### Snapshot

    # Snapshot — #1855, written before the fan-out pool was read

    ## Decision register

    | ID | Decision | Resolution as it stands | Whose |
    | --- | --- | --- | --- |
    | D-1 | What a posted review leaves out | Each `- dropped:` line of `## Notes` and its indented continuation lines, in `post-pending-review.sh`. The report file and the chat keep them. The decided and old-leak lines post as today | delegated |
    | D-2 | An empty search as the proof of a drop | Keep the part, or cut it because no wrong drop was seen | operator, open |
    | D-3 | A later build and an open pause-and-ask region | One sentence in the pause-and-ask part of the build prompt, for each build that does not get the first-round body text. Only a record with such a region prints it | delegated |
    | D-4 | The bullet form in the message of a paused build | The two forms of the lint, in `pause_detail` alone. The hand-off prompt has the form in its general rule | delegated |
    | D-5 | Old leaks with one cause | One line for each cause, with every place in it. A path that stays open after the cause is fixed keeps its own line | operator, open |
    | D-6 | A plain finding that the lane's own finding covers elsewhere | Text only: `- dropped: <file:line> blind <id> — <the finding> — same defect as B<n>`. No change of the join | operator, open |
    | D-7 | Exempt lines for the criteria that are prompt text (AC-2, AC-5, AC-6) | Asked with the others | operator, open |
    | D-8 | Whether review-lead gets the texts of D-2, D-5 and D-6 | Yes. It has its own copy of each rule | delegated |
    | D-9 | Split | No. One build | delegated |

    ## Facts held

    - `joinline` in post-pending-review.sh:261 matches two line starts. A probe with a fake gh posted a dropped line, its continuation, a decided line and an old-leak line word for word.
    - `git grep` in a throwaway repo: nothing on an ignored file (rc 1), the line with `--no-index`, and rc 128 with an error on a path that is not there.
    - run.sh:914 stands in the branch for a first round with no review. The other branch (run.sh:921-926) says to keep every other line, and adds to the section only for a gap or a request.
    - A plain bullet fails ledger-lint with "names 0 lettered option(s)". The fact form and two lettered options pass.
    - Old-leak lines: 9, 7, 13 and 13 in four reviews of two PRs of one repo. Two reviews of a third PR of that repo had 1 and 0. Words: 229 and 261 before, 521 and 516 after, on one PR.
    - Doubles: 4 of 23 verdicts. Three hold 4 blockers that repeat a lane blocker. One holds a note that repeats a blocker.
    - In one of them the review session wrote "The blind review's B1 is the same defect as B2." in Notes. The join reads no such line.
    - The join takes out a plain finding that a dropped or decided line names by `blind <id>`, at any distance. Re-runs of the three joins with such lines: 4, 4 and 2 blockers, checker clean. With one line of two, the other finding still joins.
    - The join pairs within 3 lines only. #1501 made a merged plain finding keep its text, because two defects can stand close together.
    - The person-edit rule has the form `- decided: <file:line> blind <id> — the missing edit — B<n>`.
    - dup-scan: exit 0, no candidates.
    - #1852 changes files of intake-toolkit only.

</details>
