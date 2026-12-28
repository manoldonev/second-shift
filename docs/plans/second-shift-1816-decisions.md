# Decision record — #1816 Review sessions are refused steps that their own prompt or skill asks for

Receipt: v8

## Summary

The two blind prompts tell a session what to do with a result that was cut. The blind sessions are kept out of the whole Claude directory. Two skills stage their workflow script with a command that Claude Code allows. The replay kit tells its review session what it cannot serve, and it reviews cases with a design frame table again.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the build chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What a blind session does with a result that was cut | Both blind prompts say that it is not complete, that the saved file cannot be opened, and that the session searches again in smaller parts until no result is cut. The deny rule stays. Departs from the ticket's requirement 1: it wanted that a session does not lose a result because of its size. Here the session must search again. | user-answered | intent |
| D-2 | How a session stages the workflow script | With `cat "<source>" > "<target>"`, as a command of its own, with both paths written out and no variable. The change is in `review-lead/SKILL.md` and in intake's `explore.md`. The search for the source in `explore.md` stays a command of its own before it. From: F-1, F-3, F-4, F-14. Departs from the ticket's requirement 2: it named only the review-lead session. Here the intake skill changes too. | user-answered | intent |
| D-3 | How a replayed review learns what the kit cannot serve | `lane-review.sh` adds its own lines at the end of the prompt file that it already writes. AC-4 gives their content. The kit's README names them. `run.sh` does not change for this. From: F-15. Departs from the ticket's requirement 3: it named only the render. Here the frames and the design reviewer are covered too. | user-answered | intent |
| D-4 | The crash on a record with a frame table | It is fixed in this ticket. `RUN_VARS` in `replay.py` takes `FRAMES_CELL_RULE` too. run: `bash call.sh rows` (the kit's extracted functions, a record with one frame row) → "FRAMES_CELL_RULE: unbound variable", exit 1. From: F-8. Departs from the ticket's problem 3: it did not name the crash. Here it is in scope. | user-answered | intent |
| D-5 | Which folders the blind sessions cannot read | Each Claude directory as a whole: `~/.claude`, each `~/.claude-*` and `$CLAUDE_CONFIG_DIR`, when it exists, with or without a `projects/` folder. The path is the physical one. When `projects/` is a link to a place outside, that place is denied too, as today. From: F-17. Departs from the ticket's requirement 1: it named the record, the plan and transcripts, not whole folders. Here the whole directory is denied. Changed in build: the row denied only a directory with a `projects/` folder, but AC-2 names each Claude directory, and one without that folder can hold a plan. | user-delegated | intent |
| D-6 | A test for AC-1, the text of the blind prompts | None. It is instruction text, and CI runs no model. PM-1 checks the effect. | user-answered | intent |
| D-7 | A test for AC-3, the copy command in the two skills | None. It is instruction text, and only a live session shows whether Claude Code allows it. PM-1 checks the effect. | user-answered | intent |
| D-8 | A check of the effect after the merge | PM-1 in the ticket. It needs no batch of its own. | user-answered | intent |
| D-9 | An empty render command is no sign of a replay | A real run can have one too, when its record has no frame table. So nothing may leave out the render rule because `RENDER_CMD` is empty. run: `sed -n 2322p plugins/dev-pipeline/skills/run/run.sh` → `env-smoke-unconfigured` stops only a run whose record declares frames | codebase-derived | fact |
| D-10 | Present tests that change | The three that name the `projects/` rule: p19 in `plain-review-selftest.sh`, j12 in `run-joined-selftest.sh` and p1 in `run-pass1-selftest.sh`. They then expect the whole directory. run: `grep -rln 'projects' plugins/dev-pipeline/tools/plain-review-selftest.sh plugins/dev-pipeline/skills/run/run-joined-selftest.sh plugins/dev-pipeline/skills/run/run-pass1-selftest.sh` → all three | codebase-derived | fact |
| D-11 | Whether the wider deny rule breaks a blind session | No. Its copy and its scratch folder are outside. run: `claude -p … --disallowedTools "Read(//<home>/.claude/**),Read(//<home>/.claude-personal/**)"` → the read of the copy ran, and a Grep in `file-history` and one in `plans` were refused | codebase-derived | fact |

Options weighed:

- D-1: (a) No new mechanism: say it in both blind prompts — a session can ignore the text, and only a later replay or sweep shows the effect; (b) a hook in place of the deny rule that opens the session's own saved results — when the hook fails, all transcripts are open; (c) both — the most to build, with the same risk. The operator (user-answered) chose (a) because it also reaches the sessions that never tried the file.
- D-2: (a) No new mechanism: `cat` in both skills — touches intake by two lines; (b) `cat` in review-lead only — the intake skill keeps a form that can be refused; (c) a `cp` with literal paths — refused from an installed plugin. The operator (user-answered) chose (a) because it ran in all five setups that allow Bash.
- D-3: (a) No new mechanism: the kit adds its own lines — the prompt says two things, and the last one must win; (b) a switch in `run.sh` — if it is ever set in a real run, a review can approve a screen that nobody rendered; (c) only the render — a case with frames can still end without a verdict. The operator (user-answered) chose (a) because the prompt of a real run then stays the same.
- D-4: (a) fix it here — a few more lines; (b) a ticket of its own — a second intake and run for a small change. The operator (user-answered) chose (a) because AC-4 cannot be tested on such a case without it.
- D-5: (a) No new mechanism: the present rule in `deny` (`plugins/dev-pipeline/tools/plain-review.sh:108`) for each Claude directory that exists — a `~/.claude-*` directory that is not Claude Code's own is denied too; (b) only a directory with a `projects/` folder — a plan in another one stays open, against AC-2; (c) add `file-history` only — plans and pasted text stay open; (d) leave it — a finding that came from the record looks like an independent one. The operator had chosen the whole directory with the condition of (b); the build chose (a) because AC-2 has no such condition and a blind session needs nothing there.
- D-6: (a) no test — a later edit can drop the sentences; (b) a test of the words — shows only that they are there. The operator (user-answered) chose (a) because the repo has no tests of prose.
- D-7: (a) no test — a later change in Claude Code can refuse this form; (b) a test of the words — cannot show that Claude Code allows it. The operator (user-answered) chose (a) because the repo has no tests of prose.
- D-8: (a) a post-merge check with the next replay — the operator must look at it once; (b) no check — nobody notices when the text has no effect. The operator (user-answered) chose (a) because no diff can show the effect.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — the text of two prompts; no test can prove its effect (D-6)
AC-2: the flags of a blind session deny each Claude directory that exists, as a whole, with or without a `projects/` folder, from `run.sh` and from `plain-review.sh run`
AC-3: exempt — the text of two skills; no test can prove that Claude Code allows the command (D-7)
AC-4: the prompt file of a replayed lane review ends with the lines that rule out the render, the frames and the design reviewer
AC-5: the review prompt that `run.sh` writes in a real run holds the render rule and none of the kit's lines
AC-6: a replay case whose record has a design frame row starts its review session

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The two blind prompts | decided (D-1) |
| S-2 | The deny list that `plain-review.sh deny` prints | decided (D-5) |
| S-3 | The staging step in two skills | decided (D-2) |
| S-4 | The prompt of a replayed lane review | decided (D-3) |
| S-5 | The command line and the exit codes of `plain-review.sh` and `replay.py` | out-of-scope — the ticket changes neither |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: one blocker, closed by D-3 and AC-5. The requirements became AC-1 to AC-6. The implementability probe ran on the finished record: no guess-points.

Split: not split. The changes are small and fit one PR. They do not depend on each other, except AC-4 and AC-6.

Explore: done. Read the blind session tool, the review prompt, the replay kit and the two skills. Counted the refusals in the replay sessions. Looked up the limits of tool results in the Claude Code docs.

Fan-out: ran — 18 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 added on the operator's word. No AC needs the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: blind-read-boundary failed · oversized-result-lifecycle failed · staging-permission-matrix opus 6 · prompt-versus-grant-audit opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 2 · questions added 2 (D-4, D-5)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | staging-permission-matrix | A literal `cp` runs in the replay setup, and one with a variable is refused | already-had | already had — D-2 |
| F-2 | staging-permission-matrix | The refusal of the variable form depends on `--plugin-dir` | not material | not material — `cat` avoids both |
| F-3 | staging-permission-matrix | From an installed plugin even a literal `cp` is refused, except in auto mode | overturned (Q-2: a `cp` alone with literal paths is enough) | became D-2 |
| F-4 | staging-permission-matrix | `cat` with a redirect ran in each mode that allows Bash | new | became D-2 |
| F-5 | staging-permission-matrix | All 42 refused copies had a variable and no command substitution | already-had | already had — D-2 |
| F-6 | staging-permission-matrix | The Workflow tool takes a script only from the working directory or an added one | not material | not material — the skill says so already |
| F-7 | prompt-versus-grant-audit | The render rule is in every review prompt, and the kit gives no grant (`run.sh:1001`) | already-had | already had — D-3 |
| F-8 | prompt-versus-grant-audit | The kit stops on a record with a frame table (`replay.py:56`) | new | became D-4 |
| F-9 | prompt-versus-grant-audit | A real run without a render command can reach the review too | already-had | already had — D-9 |
| F-10 | prompt-versus-grant-audit | The kit counts a `render-unavailable` verdict as a posted review | not material | not material — D-3 removes the cause |
| F-11 | prompt-versus-grant-audit | Two more design stops stay when only the render goes | already-had | already had — D-3 |
| F-12 | prompt-versus-grant-audit | Both blind prompts forbid opening anything outside the copy | already-had | already had — D-1 |
| F-13 | premortem | A grant for `cp` changes nothing, because Bash is granted | already-had | already had — D-2 |
| F-14 | premortem | A literal `cp` from the installed plugin is refused | overturned (Q-2: a `cp` alone with literal paths is enough) | became D-2 |
| F-15 | premortem | 54 of 493 replayed reviews ended `render-unavailable`, 44 of them with no frame table | new | became D-3 |
| F-16 | premortem | A comparison with `--lane-at` mixes old and new prompts | not material | not material — the ticket's note says it |
| F-17 | premortem | `file-history/` holds copies of records, and no rule denies it | new | became D-5 |
| F-18 | premortem | Most sessions with a saved result never tried to open it | already-had | already had — D-1 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | How a blind session keeps a large Grep result | Open. Lean: the blind prompts say to narrow the search, and that a saved result cannot be opened. Fact: 1127 results were saved to a file in the blind replay sessions, all from Grep. The sessions tried to open one 90 times, all refused. The deny rule covers all of `projects/**`, and a deny wins over any allow. |
    | Q-2 | The copy of the workflow script | Open. Lean: `review-lead/SKILL.md` says to run `cp` alone with literal paths. Fact: 46 of 46 copies with literal paths ran. Of the copies with shell variables 183 ran and 43 were refused, because the command needed approval as a whole. |
    | Q-3 | The same snippet in intake `explore.md` | Open. Lean: the same change there. |
    | Q-4 | The render request in a replay | Open. Lean: only the replay's prompt changes. A real run that cannot render a ticket's frames still cannot approve. |
    | Q-5 | The other two design stops in a replay, frames and design seat | Open. |
    | F-A | The kit has no prompt of its own | `lane-review.sh` calls `review_prompt` of `run.sh` with an empty `RENDER_CMD`. |
    | F-B | Real runs with an empty render command | A real run can have one too, so an empty value cannot be the signal of a replay. |

</details>
