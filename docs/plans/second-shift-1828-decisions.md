# Decision record — #1828 A build stops on a part left for later, on its own word and on tickets planned before the rule

Receipt: v8

## Summary

A build no longer looks for a part of its ticket that is left for later, and no run stops on one. The build skill keeps one sentence for a part that the operator postpones in a hand-off build (D-9). The intake half of `6b802891` stays: each part that is built apart gets its own ticket. The stop on a `pause-and-ask` region and the stop on `paused: check` do not change.

All facts were checked on main at `57d3f2fb`, which holds #1823. The ticket's claims about the code were true, with three corrections, which the ticket now holds:

- The trailer of this change cannot take the stop off the release page (D-7).
- The review does not catch each unbuilt part (D-5).
- The block of `pa10` holds a variable that a case of #1823 needs (D-4).

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

The intake ran unattended, under the standing order to take the option that a ticket recommends. The operator then answered one question, on D-9.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes, and what stays? | The build-time stop goes. The intake half stays. The build prompt loses the paragraph on a part left for later, in the run form and in both hand-off paragraphs. `pause_detail` loses its `paused: partial` branch. The run skill loses this reason in the exit table and in the slug list. No file under `plugins/intake-toolkit/` changes. The region stop and the `paused: check` stop keep their behavior and their cases. | user-answered | intent |
| D-2 | Does a build still say something when it meets such a part? | No. The build prompt and the PR body get no sentence about it. | user-delegated | intent |
| D-3 | What does a file with the first line `paused: partial` get after the cut? | The answer of any unknown first line. No prompt asks for such a file, so only a build that writes one on its own idea meets this. Inputs: the pause file `pause-and-ask.md` (optional), with any first line that is neither `paused: check` nor a `pause-and-ask` region of the record. Outputs: `terminal: build-paused`, exit 1, no review. The detail quotes the first line and at most 400 characters of the rest. Errors: none — an empty file gets the same stop, with `(nothing)` as its text. This is the state before `6b802891`. The function was run alone with the branch taken out. run: `pause_detail partial.md` → "its first line names no pause-and-ask region of the record ('paused: partial')" | codebase-derived | fact |
| D-4 | What happens to the parts of `6b802891` that the requirements do not name? | Remove by hand, and do not revert the commit. The split of the `ask` line in `pause_detail` stays, because the `paused: check` branch needs the text that is not cut. `LONG_PART` stays, because `pa12` reads it, and its comment then explains that use. `FAKE_PARTS` goes. The header sentence of `run-pause-selftest.sh` and the end of the comment on `pause_detail` lose the part left for later. In both places of the run skill, the text on the third reason joins the first one as a correct sentence. The record and the plan of #1824 stay as they are: they are history, and the release removes them. run: `git grep -c LONG_PART origin/main -- plugins` → 3 lines, one of them in `pa12`. The function was also run alone with the old `ask` line, on a file with a long command. run: `pause_detail check.md` → the last sentence of the text is lost. From: F-13, F-16 | codebase-derived | fact |
| D-5 | What catches an unbuilt part after the cut? | The same things as before `6b802891`. Intake splits the ticket, but only its text says so: the lint accepts a row that leaves a part to a later build. When only a row leaves the part out, the review keeps the finding. A ticket whose record was planned that way can then cost more rounds, because the row binds the build. When the ticket's own text gives the part to a later build, the review may drop the finding and approve. This change adds nothing for these cases. The lint was run on a record with such a row. run: `ledger-lint.sh --receipt <record>` → OK. The verdict scripts were run on an approve whose `- decided:` line drops such a finding. run: `verdict-check.sh <joined verdict>` → rc 0. From: F-1, F-3, F-4, F-5, F-20, F-28, F-29 | codebase-derived | fact |
| D-6 | What do the trailer and the PR title say? | The trailer has the intake half only, as the ticket asks: `Changelog: Intake splits a ticket that is to be built in parts, so that each part has its own ticket.` with `Migration: none`. The title says what the change does, with the verb `fix`: a build no longer stops on a part left for later. From: F-9, F-10 | user-delegated | intent |
| D-7 | What must a person do about the release page? | Edit the GitHub release by hand, right after it is published. It is no work for the build or the review of this change. The page is made from the commits, so the two lines of #1826 on the stop come back whatever this change writes. Take off the line of #1826 under What is new, its line under All changes and its migration row. Take off the line of this change under All changes too. The ticket states this as `PM-1`. Until the edit, the page shows the stop. Merge this change before the release. Verify: `gh release view <tag> --json body` names no stop on a part left for later. run: `bash scripts/derive-release.sh release-notes` → "A run no longer opens a PR that closes a ticket with work left for later. (#1826)". From: F-12 | codebase-derived | fact |
| D-8 | Which tests prove this? | `pa10`, `pa11`, the fake build `build-pause-partial` and the two hand-off assertions on this stop go. One case is new in `run-pause-selftest.sh`. The present fake `build-pause` writes a file with the first line `paused: partial`, on a record with an open region. The run ends `build-paused` with exit 1, and the detail says that the first line names no region and quotes it. The same case shows that the run's build prompt has no text on a part left for later. In `pa8` one assertion shows the same for the hand-off prompt. Each of these fails on today's main. The other cases stay as they are, `pa12` to `pa14` included. The skill texts have no test, because they are only instruction text. | user-delegated | intent |
| D-9 | What does a hand-off build do with a part that the operator postpones? | One sentence takes the place of the paragraph in step 3 of `plugins/dev-pipeline/skills/build/SKILL.md`. It says that the session asks whether the postponed part gets its own ticket, and files that ticket on the operator's yes, before it rewrites this ticket. It must not file a ticket without that yes. It must not ask for a stop or a pause file. After the answer the build goes on under the general rule on a steer. The sentence stands in the build skill only, never in the build prompt of `run.sh`. The last sentence of the old paragraph, on a part that is dropped for good, goes, because the general rule covers it. From: F-24, F-30. Departs from the ticket's requirement 3: the paragraph on a steer that leaves a part for a later build goes from the build skill. One sentence stays in its place. | user-answered | intent |

Options weighed:

- D-1: (a) keep the intake half and cut the build stop — a part that intake misses is met only by the review; (b) revert all of `6b802891` — intake can again plan one ticket in several builds; (c) keep all of it — a build can end a run on its own word. The operator (user-answered) chose (a), which was recommended. Operator: "Keep the intake half and cut the build stop (my recommendation)"
- D-2: (a) No new mechanism: no text, and the review of `plugins/dev-pipeline/skills/run/pass-1-review.md:22` reports an unbuilt criterion — nothing is added, but D-5 names what it misses; (b) one sentence in the PR body — the person who merges sees the part, but each build prompt again carries an instruction, which this ticket removes. The agent (user-delegated) chose (a) because the ticket recommends it.
- D-6: (a) the intake half in the trailer, and the cut in the title — the title is true, and the page needs the hand edit of D-7; (b) `Changelog: none` — one line less on the page, but the ticket asks for the intake half, and What is new shows only the first sentence of #1826; (c) a trailer that announces the cut — the page then tells of a stop that no release had, and the ticket asks for the intake half only. The agent (user-delegated) chose (a) because it does what the ticket says.
- D-8: (a) one case and one assertion — they prove the new answer and both prompt forms, and they fail without the change; (b) only the removal of cases — less text, but this repo asks for a case that fails without a noticed change of `run.sh`; (c) also a search for words in the skill files — the test rules refuse it. The agent (user-delegated) chose (a) because it is the smallest one that the test rules accept.
- D-9: (a) keep one sentence, with no stop — the session asks whether the part gets its own ticket and files it on the operator's yes, before it rewrites this ticket. The part is not lost, but one instruction stays, and it departs from the ticket as written; (b) No new mechanism: cut the paragraph, and the general rule on a steer in `plugins/dev-pipeline/skills/build/SKILL.md:45` applies — no text is left, but the session rewrites the ticket, the PR closes it, and nothing says that the part needs a ticket. The operator (user-answered) chose (a), which was recommended because it keeps the rule that each part built apart gets its own ticket. The question said that no such case was seen. Operator: "Keep one sentence (Recommended)"

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has numbered requirements and no AC block. D-8 names the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The pause file and the `build-paused` detail line | contract (D-3) |
| S-2 | The build prompt, unattended and hand-off | decided (D-1) |
| S-3 | The exit table and the slug list in the run skill | decided (D-4) |
| S-4 | The steer rules in step 3 of the build skill | decided (D-9) |
| S-5 | The PR body of a build that meets such a part | decided (D-2) |
| S-6 | The release page | decided (D-7) |
| S-7 | A launch on a ticket that was planned in parts | decided (D-5) |
| S-8 | The intake text on parts and slices | out-of-scope — requirement 5 keeps it, and no line of it points at the build stop |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: one blocker, the release notes. D-6 and D-7 settle it. D-3, D-4 and D-8 settle its other gaps, and the operator settled the last one in D-9. Requirement 3 of the ticket is amended to match. No probe ran, because the ticket has no AC block.

Split: not split. Removals in one script, two skills and one suite, in one build session.

Explore: done. Read `6b802891`, the merged #1823, the pause handling and the build prompt in `run.sh`, the build, run and review skills, the review prompts, the intake stage files, the pause suite and the release scripts. Ran the present pause cases and `pause_detail` alone with the branch taken out.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC block. One sentence of "Watch out" can only be true after the release. The session that wrote the ticket agreed to move it to `## Post-merge checks` as PM-1. D-7 gives the edit to a person.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: net-without-the-stop opus 6 · release-text-derivation opus 6 · removal-boundary opus 6 · who-is-in-the-session opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 1 · questions added 1 (D-9)

The workflow ran in the top-level session of this intake. The rows added are rows that the pool changed or added. The text of the snapshot was complete before the pool arrived, and its file was saved just after.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | net-without-the-stop | The lane's net is the text of pass 1, the blind review and the record rules, not `scope-completeness-reviewer` (`run.sh:1063`) | new | became D-5 |
| F-2 | net-without-the-stop | When only a record row leaves the part out, the finding stays and the verdict is needs-work (`review/SKILL.md:137`) | already-had | already had — D-5 |
| F-3 | net-without-the-stop | When the ticket's text gives the part to a later build, pass 1 has no exemption, but pass 2 may move the finding out (`review/SKILL.md:137`) | overturned (snapshot: "It cannot flag a part that the ticket text itself gives to a later build") | became D-5 |
| F-4 | net-without-the-stop | One `- decided:` line takes such a finding out, and both verdict scripts accept the approve (`verdict-join.sh`, `verdict-check.sh`) | new | became D-5 |
| F-5 | net-without-the-stop | The receipt lint accepts a row that leaves a criterion to a later build (`ledger-lint.sh`) | new | became D-5 |
| F-6 | net-without-the-stop | Outside the lane, the outcome depends on where the deferral stands and on the record path (`scope-completeness-reviewer.md:111`) | not material | not material — this ticket does not change that review |
| F-7 | release-text-derivation | #1826 gives three lines of the next release page (`derive-release.sh:167`) | already-had | already had — D-7 |
| F-8 | release-text-derivation | No trailer on this change takes the lines of #1826 off the page (seven message forms tried) | already-had | already had — D-7 |
| F-9 | release-text-derivation | The verb of this change does not move the version, unless it is breaking (`derive-release.sh:110`) | new | became D-6 |
| F-10 | release-text-derivation | An identical migration gives one row, and a reworded one gives a second row (`derive-release.sh:156`) | new | became D-6 |
| F-11 | release-text-derivation | The one documented correction is a hand edit of the published release (`docs/releasing.md:56`) | already-had | already had — D-7 |
| F-12 | release-text-derivation | The page shows the old text until the edit, and no later job overwrites the edit (`release-publish.yml:46`) | new | became D-7 |
| F-13 | removal-boundary | The old `ask` line would cut the text of `paused: check` (`run.sh:513`, `:522`) | new | became D-4 |
| F-14 | removal-boundary | With the branch gone, the file gets the answer of any unknown first line (`pause_detail` run alone) | already-had | already had — D-3 |
| F-15 | removal-boundary | `pa12` reads `LONG_PART`, which was added for `pa10` (`run-pause-selftest.sh:46`, `:59`) | already-had | already had — D-4 |
| F-16 | removal-boundary | The requirements name five hunks of `6b802891` neither as cut nor as kept (`git show 6b802891`) | new | became D-4 |
| F-17 | removal-boundary | No lint, lockstep pair or other suite reads the text that goes (`check-lockstep-pairs.sh`) | already-had | already had — D-4 |
| F-18 | removal-boundary | A trailer on the intake half does not take the stop out of the notes (`docs/releasing.md:56`) | already-had | already had — D-7 |
| F-19 | who-is-in-the-session | After the cut, a postponed part in a hand-off becomes a row and a rewrite of the ticket (`build/SKILL.md:45`, `:57`) | already-had | already had — D-9 |
| F-20 | who-is-in-the-session | With an older record, the row keeps the part out and the review asks for it (`run.sh:923`, `review/SKILL.md:137`) | new | became D-5 |
| F-21 | who-is-in-the-session | An old pause file cannot stop a `--resume` (`run.sh:2090`) | not material | not material — each launch has its own scratch folder |
| F-22 | who-is-in-the-session | A build that still writes `paused: partial` ends `build-paused`, and the text is cut (`run.sh:2316`) | already-had | already had — D-3 |
| F-23 | who-is-in-the-session | The intake text names no place for a refused slice list and does not mention an older receipt (`split.md:176`) | not material | not material — requirement 5 keeps the intake text as it is |
| F-24 | who-is-in-the-session | Should the build skill keep one sentence that a postponed part gets its own ticket? (`build/SKILL.md:68`) | new | became D-9 |
| F-25 | premortem | The release page still announces the removed stop (`derive-release.sh release-notes`) | already-had | already had — D-7 |
| F-26 | premortem | A hand-off can close a ticket whose postponed part no ticket holds (`build/SKILL.md:68`) | already-had | already had — D-9 |
| F-27 | premortem | A removal of `LONG_PART` ends the suite at `pa12` under `set -u` (`run-pause-selftest.sh:59`) | already-had | already had — D-4 |
| F-28 | premortem | A ticket planned in parts before the rule can cost more sessions than the stop did (`run.sh:920`) | new | became D-5 |
| F-29 | premortem | After the cut, only instruction text holds the rule of one ticket for each part (`split.md`) | new | became D-5 |
| F-30 | premortem | The paragraph also holds a sentence on a part that is dropped for good (`build/SKILL.md:71`) | new | became D-9 |

### Snapshot

    # Snapshot — #1828 (internal)

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | What goes and what stays | the build stop goes, for a run and for a hand-off; the intake half stays |
    | D-2 | Does a build still say something | no |
    | D-3 | What a `paused: partial` file gets after the cut | `build-paused` with the answer of any unknown first line, cut at 400 characters |
    | D-4 | Tests | one case on the unknown first line and the run prompt, one assertion on the hand-off prompt |
    | D-5 | Leftovers that the ticket does not list | `LONG_PART` stays because `pa12` reads it; three comments and a sentence join change |
    | D-6 | The trailer | the intake half only, `Migration: none` |
    | D-7 | The release page | the entry of #1826 stays on it; a person corrects it after the release is published |

    Facts held:

    - #1823 is merged as `57d3f2fb`. Its prompt text and its rows do not lean on the removed stop. Its case `pa12` reads `LONG_PART`, which the block of `pa10` defines.
    - The scheduler ends the run on any pause file but `paused: check`, before the PR lookup and the checks.
    - No line of the intake files points at the build stop. No doc outside the named files mentions it.
    - Pass 1 of the review flags a stated requirement that the diff does not implement. It cannot flag a part that the ticket text itself gives to a later build.
    - After the cut, a hand-off steer that postpones a part becomes a row and a ticket edit, as before #1824.
    - `6b802891` is in no release tag. The release page is made from the commits.

</details>
