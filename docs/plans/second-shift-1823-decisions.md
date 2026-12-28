# Decision record — #1823 A decision record can contradict its own ticket, and the run spends rounds on it

Receipt: v8

## Summary

A run can hold a check that no build can pass while it does what the ticket asks. Intake now looks for such a check before the receipt is done. A build that still meets one names both sides, and the run ends there once the scheduler has seen that check red. The build prompt also says that the ticket wins over a `user-delegated` row that differs from it without a word.

The evidence is wider than the ticket says. The check case is on three tickets, not one, and two more runs met it through a configured check (D-2). On two of the three tickets, the ticket or the operator's answer changed after the record was committed, so intake could not find the conflict. That is why the build needs the stop too.

**#1824 is merged. These things were checked on main at `6b802891`, and no decision changes:**

- `pause_detail` in `run.sh` has a branch for the first line `paused: partial` (`run.sh:506`), before the region branch. It returns early and does not cut the text. Put the new branch beside it.
- The build prompt has a paragraph that starts "Before your first edit, check whether a part of this ticket is left for later" (`run.sh:911`). It has one text for a run (`run.sh:913`) and one for a hand-off (`run.sh:915`). The new paragraph needs both too.
- In that paragraph the build stops before its first edit. The new stop is different: the build finishes the other work first (D-4). Put the new paragraph outside each `if` on open regions.
- The line that ends the run on any pause file (`run.sh:2294`) stands before the PR lookup and the checks (`run.sh:2332`). The new first line must pass that line and be read after the checks (D-5).
- The `build-paused` text in the run skill covers two reasons, in the exit table and in the slug list. Add the third in both places.
- `run-selftest-lib.sh` has the fake builds `build-pause` and `build-pause-partial`. `run-pause-selftest.sh` has cases up to `pa11`, so `pa12` is the next free name.
- `receipt.md` has a new paragraph near its start: a receipt covers its whole ticket. Its Checks note, where the rule of D-3 goes, is unchanged.
- The build skill has a new paragraph for a part that the operator postpones during a hand-off build. That stop comes before the PR is opened or pushed to. The new stop comes after it (D-4), so keep the two apart.
- `058b847b`, merged just before, changes no file that this build edits.

Open regions: none.

Provenance legend: `user-answered` = the operator made the choice. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

The intake ran unattended. The agent chose under the standing order: the simplest option that is easy to undo. The operator then answered three questions, on D-4 and D-5.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Is the ticket's cause true? | Yes, with two corrections. A red check does not go to new builds without an end: the run stops at the third red one. The scheduler already stops on any pause file. Only the prompt limits it, to a region or to a part left for later. run: `git grep -c "Checks" origin/main -- plugins/intake-toolkit/agents/implementability-probe.md` → no match, so the probe's text does not name the section | codebase-derived | fact |
| D-2 | Does the check case recur? | Yes. In two consumer repos, 7 runs had a third red check in round 1. In 6 of them it was a check of the record. On 3 tickets the check forbade what the ticket or the operator's answer asked for. On 1 it needed an edit that only a person may make. On 2 a needed command was refused. run: `grep -l "^RED: " .claude/pipeline-state/run-*/*/checks-1.3.log` → 2 logs in one repo and 5 in the other. In this repo no check of a record stayed red, but a configured one did in two runs. One needed a person's edit. One called a script that the base had deleted during the run. From: F-14, F-15, F-22 | codebase-derived | fact |
| D-3 | How does intake find such a check? | The agent that writes the receipt compares each check that the build will get, the record's and the configured ones. It compares them with the ticket's text, the rows, and each edit that the record leaves to a person. A check is wrong when no build can make it green and also do what these ask for. Intake then narrows its own check, for example with an exclusion, or drops it. A configured check or the ticket's text on the wrong side is a question for the operator. The rule goes in the Checks note of `receipt.md`. It holds again after each later change of a check, a row or the ticket's text. One sentence in `implementability-probe` asks for the same comparison and reports a conflict as a guess-point. The lint gets no rule. From: F-17, F-29, F-30 | user-delegated | intent |
| D-4 | How does a build stop on such a check? | With the present pause file and the present slug. Inputs: the pause file `pause-and-ask.md` (required). Its first line is exactly `paused: check`. Then comes one line `- <command>` for each such check, copied exactly from the list in the prompt (required). Then comes the text that it conflicts with, where that text stands, and why no build can meet both (required). The check can be one of the record or a configured one. The build names a check only when it forbids what the ticket or a row of the operator asks for, when it needs an edit that only a person may make, or when it cannot run at any head of this branch because the base changed. These are no reasons: a hard, slow or flaky check, a fault of the build's own code, a refused command, a missing service or tool, and a conflict with a `user-delegated` row, which the build may change. The build does what the ticket asks, not what the check asks. It finishes, commits and pushes all other work and opens the draft PR first. It does not change the check. The prompt gives this rule in every round, with or without open regions. In a hand-off the build tells the operator instead. Outputs: after the scheduler's confirmation (D-5), `terminal: build-paused`, exit 1, no new build and no review. The detail line and the closing comment carry the text of the file, not cut, and the way on (D-5). Errors: when the confirmation fails, the run goes on as today (D-5). The other first lines keep their answers. The run skill describes the third reason. From: F-15, F-21, F-22, F-24 | user-answered | intent |
| D-5 | Who confirms the conflict, and what is the way on? | The scheduler confirms that the check is red, and the operator confirms the conflict. On `paused: check` the scheduler does not end the run at once. It goes on to the PR and to its usual checks at the pushed head. The run ends `build-paused` only when at least one check is red and the file names each red one. When all are green, the log says so and the run goes on to the review. When a red check is not named, that is a red attempt as today. The scheduler removes the file before each build, so an old one never counts. The detail says that the conflict is the build's claim, and names the ways on. The ticket is wrong: edit it, then `--resume`. A person's edit is missing: commit it on the branch, then `--review-only <pr>`. A configured check is wrong: correct the config, then `--resume`. A check of the record is wrong: an edit of it on the branch has no effect, because each launch reads the record's first commit. Then the operator runs `/dev-pipeline:review <pr>` in a fresh session and decides the merge with that check red. From: F-3, F-6, F-19, F-20, F-27 | user-answered | intent |
| D-6 | Which side wins when a row and the ticket differ? | The ticket's text wins over a `user-delegated` row that does not state its departure. The body wins over a comment. A row that only picks one reading of an unclear ticket text does not differ from it. The build prompt says so beside the sentence that calls the rows binding, in every round and in a hand-off. The build follows the ticket and must edit the row in the present `Changed in build:` form, so that the record stays true. This does not stop the run. Every other row stays binding: a `user-answered` row, and a row that states its departure. From: F-23 | user-delegated | intent |
| D-7 | Which tests prove this? | New cases in `run-pause-selftest.sh`, with a fake build that takes the file path and the first line from the prompt. Each uses a record with no open region. One: the named check is red. The run ends `build-paused` with exit 1 after one session and no review. Both sides are in the detail line and in the closing comment. Two: the named check is green. The run goes on to the review and ends `approved`. Three: another check is red than the named one. A new build starts, and it gets the red log. A present case that reads the build prompt also proves that the rule of D-6 is there. The present case that a build cannot change its checks stays green. The intake text, the probe's text and the run skill's text have no test, because they are only instruction text. | user-delegated | intent |

Options weighed:

- D-3: (a) a rule for the agent that writes the receipt, and one sentence for the probe — it covers a ticket with no AC block, which gets no probe, but it is only an instruction; (b) the probe alone — it reads cold, but it runs only on a ticket with an AC block, and three records of the evidence say that it did not run; (c) a lint rule that compares paths — a script can stop the launch, but the lint is offline, does not read the ticket and cannot know what a shell command means. The agent (user-delegated) chose (a) because it is the smallest one that runs on every intake.
- D-4: (a) No new mechanism: the present pause file with one more first line — one branch in `pause_detail`, but a script that reads only the slug cannot tell the reasons apart; (b) an own file and an own slug — a script can tell them apart, but each list of exits grows; (c) the scheduler stops when a build after a red check leaves the head as it was — no claim of the build is needed, but it costs one more build and one more pass of the checks, and it names neither side. The operator (user-answered) chose (a), which matches what #1824 does with the file. Operator: "Reuse (Recommended)"
- D-5: (a) No new mechanism: the checks pass that the scheduler already runs (`run_checks` in `run.sh`) shows the red, and the operator judges the conflict — a claim on a green check cannot end a run, but the stop costs one checks pass, and a hard check that is red can still be claimed; (b) the scheduler ends the run on the file alone, as for the other first lines — it is quicker, but a wrong claim ends an unattended run with all checks green; (c) a review session judges the claim before the stop — a second opinion, but each stop costs one more session, and the operator still decides; (d) a launch reads a corrected check from a later commit when the operator's words stand beside it — `--resume` can then go green, but the checks no longer come only from the first commit, and the ticket does not ask for it. The operator (user-answered) chose (a) for who confirms, and (a) again over (d) for a wrong check of the record. Operator: "Scheduler, then me (Recommended)" and "No new mechanism (Recommended)". A start from nothing also clears a wrong check, but it drops the pushed work, so the detail does not name it.
- D-6: (a) one rule in the prompt — the build does what the review already does, but it must see the difference itself; (b) stop the run on each such row — the operator sees each one, but the ticket already gives the answer; (c) change nothing — no new text, but such a row costs one more round, as it did once. The agent (user-delegated) chose (a) because it is one rule and the ticket asks for it.
- D-7: (a) scenario cases for the stop, one assertion on the prompt, none for the instruction text — each new case fails without the change; (b) also a search for the new words in the intake files — it proves only that the files hold words. The agent (user-delegated) chose (a) because this repo's test rules refuse (b).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has numbered requirements and no AC block. D-7 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The pause file and the `build-paused` detail line | contract (D-4) |
| S-2 | The build prompt: the stop, unattended and hand-off | decided (D-4) |
| S-3 | The build prompt: which side wins | decided (D-6) |
| S-4 | The closing comment on the ticket after the stop | decided (D-4) |
| S-5 | The scheduler's confirmation and the operator's way on | decided (D-5) |
| S-6 | The `## Checks` step of an intake, and the probe's report | decided (D-3) |
| S-7 | The exit table and the slug list in the run skill | decided (D-4) |
| S-8 | A configured check of the repo that conflicts with the ticket | decided (D-4) |
| S-9 | A `--review-only` run with such a check | out-of-scope — it starts no build, and it ends `checks-red-spent` at the first red check, as today |
| S-10 | A launch that reads a check corrected later on the branch | out-of-scope — it changes where the checks come from, and the ticket does not ask for that |
| S-11 | A check that needs a command the session was refused | out-of-scope — the ticket and the check agree there, and the missing permission is another problem |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: one blocker, the missing way on after a stop. D-5 settles it. D-3, D-4 and D-6 settle its other gaps. No probe ran, because the ticket has no AC block.

Split: not split. One branch in the scheduler and its confirmation after the checks, two texts in its build prompt and two intake texts, in one build session.

Explore: done. Read the build prompt, the pause handling, the checks and the record's first commit in `run.sh`, the run, build and review skills, the intake stage files, the probe, the lint and the pause suite. Read also the five sessions that the ticket names, and the logs of each run in two consumer repos whose record check stayed red. Read the code of #1824 on its branch, and again on main after its merge. Checked each claim of the pool from its pointer.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12. #1824 changes the same script and is merged.

Post-merge scan: no post-merge requirement

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: stop-and-recover-walk opus 6 · authority-text-collation opus 6 · real-record-check-replay opus 6 · legitimacy-boundary-cases opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 1 · questions added 0

The workflow ran in the top-level session of this intake. The rows added are rows that the pool changed. The line numbers in the claims are of main at `1afec3e6`, before #1824. Since then the prompt also names the pause file for a part left for later, in each unattended run (F-5, F-26).

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | stop-and-recover-walk | A check corrected on the branch, then `--resume`, runs the old check again (`run.sh:483-494`) | already-had | already had — D-5 |
| F-2 | stop-and-recover-walk | `--review-only` and `--handoff` use the old check too (`run.sh:2115`, `:2273`) | already-had | already had — D-5 |
| F-3 | stop-and-recover-walk | A start from nothing clears a wrong check but drops the pushed work (`run.sh:1902`, `:1914`) | new | became D-5 |
| F-4 | stop-and-recover-walk | A row edited on the branch in the right form binds the next build (`run.sh:928`) | already-had | already had — D-6 |
| F-5 | stop-and-recover-walk | The prompt names the pause file only when the record has a pause-and-ask region (`run.sh:907-913`) | already-had | already had — D-4 |
| F-6 | stop-and-recover-walk | A stop before the PR is looked up leaves no reason on the PR (`run.sh:2282`, `:133`) | new | became D-5 |
| F-7 | authority-text-collation | No build text says which side wins when a row silently contradicts the ticket (`run.sh:905`) | already-had | already had — D-6 |
| F-8 | authority-text-collation | Intake refuses a delegated row that states a departure, and the build may write one (`ledger-lint.sh:241`) | not material | not material — requirement 3 leaves a stated departure alone |
| F-9 | authority-text-collation | The lint passes a silent conflict and a check that no tree can pass (`ledger-lint.sh:672-692`) | already-had | already had — D-3 |
| F-10 | authority-text-collation | No intake, probe or review text covers a check against a criterion (`run.sh:973`) | already-had | already had — D-1 |
| F-11 | authority-text-collation | The sentence that calls rows binding has unmarked copies in several files (`receipt.md:8`) | not material | not material — the copies stay true, and the prompt holds the exception |
| F-12 | authority-text-collation | The baseline speaks of row scores, and the lane review gives none (`review/SKILL.md:137`) | not material | not material — an older mismatch that this ticket does not touch |
| F-13 | real-record-check-replay | 138 of 254 records here have checks, 8 of them on the scope of the diff (`run.sh:274`) | not material | not material — a count, and it decides no row |
| F-14 | real-record-check-replay | No record check stayed red in this repo's logs, over 94 merged tickets (`red2.py`) | new | became D-2 |
| F-15 | real-record-check-replay | A run spent builds on a configured check whose script the base had deleted (`run-1757`) | new | became D-2, D-4 |
| F-16 | real-record-check-replay | A check that is red on the base is often right, because the ticket asks for a removal (`run.py`) | not material | not material — no row uses the result on the base |
| F-17 | real-record-check-replay | An exclusion in a check often keeps it in line with the ticket, and intake can see both (`excl.py`) | new | became D-3 |
| F-18 | real-record-check-replay | 98 of 258 script checks run a script that the same PR edits (`cls.py`) | not material | not material — intake compares what a check forbids, not its result |
| F-19 | legitimacy-boundary-cases | On a first build no check has run when the pause file ends the run (`run.sh:2275-2320`) | new | became D-5 |
| F-20 | legitimacy-boundary-cases | Slow and flaky checks went green on the next pass with no code change (`run-1636`, `run-1391`, `run-1503`) | new | became D-5 |
| F-21 | legitimacy-boundary-cases | A log does not tell a missing service from a failed assertion (`run.sh:664`) | new | became D-4 |
| F-22 | legitimacy-boundary-cases | A configured check needed an edit that a lane build may not make, over three builds (`run-1755`) | new | became D-2, D-4 |
| F-23 | legitimacy-boundary-cases | A row can contradict the ticket or only pick a reading, and no script can tell (`ledger-lint.sh:241`) | new | became D-6 |
| F-24 | legitimacy-boundary-cases | A build solved a clash of a check with a delegated row by a row edit (`run-1611`, D-16) | new | became D-4 |
| F-25 | premortem | The stop works, and the repaired check is still not the one that runs (`run.sh:494`) | already-had | already had — D-5 |
| F-26 | premortem | Most builds never hear of the stop, because it stands inside the region text (`run.sh:906-913`) | already-had | already had — D-4 |
| F-27 | premortem | The file alone ends the run, also when the named check is green (`run.sh:2282`) | overturned (snapshot: "the operator" alone confirms) | became D-5 |
| F-28 | premortem | The build follows the ticket and leaves the row stale (`review/SKILL.md:137`) | already-had | already had — D-6 |
| F-29 | premortem | Intake compares only the record's checks, and the conflict comes from a configured one (`run.sh:640`) | new | became D-3 |
| F-30 | premortem | The probe skips a ticket with no AC block and runs once, before later edits (`receipt.md:180`, `:232`) | new | became D-3 |

### Snapshot

    # Snapshot — #1823 (internal)

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Is the ticket's cause true | yes, with two corrections |
    | D-2 | Does the check case recur | yes, three tickets |
    | D-3 | How intake finds a bad check | a rule in the Receipt and one line in the probe |
    | D-4 | How a build stops | the present pause file, first line paused: check |
    | D-5 | Who confirms, and the way on | the operator |
    | D-6 | Which side wins for an unmarked delegated row | the ticket |
    | D-7 | Tests | the pause suite and one prompt assertion |

</details>
