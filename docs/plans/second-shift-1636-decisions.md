# Decision record — #1636 A shakedown that changed nothing keeps its guards on until the operator answers a dialog

Receipt: v6

## Summary

A shakedown that never got a yes to `Start?` can end without a question. The session runs one fixed `echo` command, and the guard then turns its hooks off for the rest of the session. After a yes to `Start?`, only the operator's yes to `Is the test run over?` ends the run, as today. The change touches the guard script, its selftest, the shakedown skill text, `docs/privacy.md` and both copies of `SECOND-SHIFT.md`.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether a run that changed nothing waits for the operator | It does not wait. The operator's words, relayed by the session that hit it: "in autonomous work like this, it is inconvenient for shakedown to wait for my answer to the question 'Is the test run over'". | user-answered | intent |
| D-2 | How a run ends by itself | The session runs `echo shakedown ended without a test` as the whole command. The `PreToolUse` guard reads it and records `over`. Inputs: the Bash command text (required). Spaces around it, and one pair of quotes around the sentence, are allowed. Any other text around it makes it an ordinary command. Outputs: with no yes in the session, the call goes through and the hooks are off until the next shakedown or `Start?`. Errors: after a yes in the session, a `deny` whose reason says to clean up and then ask `Is the test run over?`. The recorded state does not change. | user-delegated | intent |
| D-3 | What the guard counts as a yes for D-2 | A yes, a `skip <numbers>` or an unreadable answer to `Start?`. The guard keeps this in a second file that is named by the session id, with no process id. A new shakedown, a `stop` and a resume do not remove it. Only a yes to `Is the test run over?` removes it. | user-delegated | intent |
| D-4 | A run with a yes whose cleanup is verified | It does not end by itself. The question stays after every yes, also when the run changed nothing or cleaned up. The hooks see calls, not test rows. | user-delegated | intent |
| D-5 | When the skill text tells the session to end the run | After a stop in preflight. After a plan that ends with no `Start?`, a session that cannot ask included. After a first `Start?` that gets `stop` or closes by itself. The session runs the command alone, as the last call before the report. It then does not ask `Is the test run over?`. | user-delegated | intent |
| D-6 | What the skill text says against skipping `Start?` | The command states that the run is over and that no test ran. Never run it to get past a block, or when a plan will still be shown. After it, going on with the test means starting shakedown again. A dialog reply that changes the plan does not end the run. | user-delegated | intent |
| D-7 | What the block message before the yes says | It keeps "The operator has not answered yes to the test plan. Show the plan and ask Start? first." Its last sentence now sends a finished run to section 7 of the shakedown skill. It does not print the `echo` command, so a blocked call does not offer a way around `Start?`. | user-delegated | intent |
| D-8 | Unrelated work during a run | Not in this ticket. The guard treats it as today. The hook input has no field that says which task a call belongs to. `agent_id` names the subagent, and a subagent of the test has one too. | user-delegated | intent |
| D-9 | Approval of a class of plans beforehand | Not in this ticket. "One yes is for one run of one plan" stays in the skill text. No other row depends on it. The question goes to the operator. | user-delegated | intent |
| D-10 | Which files change | `plugins/review-toolkit/skills/shakedown/SKILL.md`, `tools/shakedown-guard.sh` and `tools/shakedown-guard-selftest.sh` beside it, `docs/privacy.md`, `.claude/SECOND-SHIFT.md` and `plugins/second-shift/templates/consumer/SECOND-SHIFT.md`. The last three state when the hooks go off, and only that sentence changes. In the skill, section 7 holds the rule. The hooks paragraph of section 1 and the stops of sections 2 and 4 point to it. `pr-preflight` does not change, because frame-compare loads it too. | user-delegated | intent |
| D-11 | A live check | It is PM-1 in the ticket. The selftest feeds the hook input by hand, so only a live session shows that the model runs the command. | user-delegated | intent |
| D-12 | Commit verb and trailer | `fix(review-toolkit):` in the PR title, a `Changelog:` line and `Migration: none.` | user-delegated | intent |
| D-13 | What the guard does today with no recorded answer | It denies a change, and asks about an agent and about an edit. No state file means no yes. run: `git grep -cF 'say deny "The operator has not answered yes to the test plan.' origin/main -- plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh` → 1. run: `git grep -nF 'say ask "A subagent starts' origin/main -- plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh` → 1 line, with no check of the state before it | codebase-derived | fact |
| D-14 | Whether the mechanism works on the real guard | Yes. A scratch copy got D-2 and D-3 in about 8 lines, and the selftest got the cases for each criterion. run: `bash shakedown-guard-selftest.sh` → 387 passed, 0 failed with the change, and 379 passed, 8 failed without it | codebase-derived | fact |
| D-15 | Why the recorded state alone cannot answer D-3 | A new shakedown deletes the state file, so an earlier yes is lost while its test rows can still be there. run: `git grep -cF 'shakedown\|*:shakedown) forget' origin/main -- plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh` → 2 | codebase-derived | fact |

Options weighed:

- D-1: fact question — the operator said it before the ticket was written, and the ticket's Summary quotes it.
- D-2: (a) a fixed `echo` command that the guard reads — one branch in the guard, and the session must remember to run it; (b) a `Stop` hook that ends the run when the turn ends — a turn also ends when the session waits for the operator before `Start?`, so the guard would go off in the middle of a run; (c) run the guard script with an `end` argument — a permission prompt can stop an autonomous session, and the script needs the session id; (d) No new mechanism: keep the question — loses the whole ticket. The agent chose (a) because it needs no answer from a person, and its text is a claim that a session does not write by accident.
- D-3: (a) a second file for the session — two lines, and it holds across a new shakedown and a resume; (b) No new mechanism: read only the recorded state — loses the yes when shakedown starts again, so a second run that stops in preflight turns the guard off over the rows of the first. The agent chose (a) because AC-3 fails in that sequence with (b).
- D-4: (a) always ask after a yes — a run that cleaned up still waits for a person; (b) the session says that the cleanup is done — nothing checks the claim, and rows can stay unseen; (c) the guard compares ids of rows — it needs access to each app's data. No new mechanism: option (a) adds none. The agent chose (a) because it is the simplest option that never hides a leftover.
- D-5: (a) each stop with no yes — one rule for all; (b) only a stop in preflight — a run that ends after its plan still waits. The agent chose (a) because AC-1 names both.
- D-6: (a) text beside the command — the model can ignore it; (b) a guard that checks for a finished report — a hook that runs for each tool call does not see the report. The agent chose (a) because the guard stops honest mistakes, not a hostile session.
- D-7: (a) point to section 7 — the session reads one section more; (b) print the command in the message — each blocked call then shows how to turn the guard off; (c) keep the text — it asks for the dialog that this ticket removes. The agent chose (a) because a block must not advertise its own way out.
- D-8: (a) leave it out — an agent for another ticket still asks during a run; (b) let the prompt of an agent decide — the text is the model's own claim, and the hooks may not see what the agent does. The agent chose (a) because no input tells the two apart.
- D-9: (a) leave it out — an autonomous session still stops at `Start?`; (b) build an approved class of plans here — it changes an operator decision with no word from the operator. The agent chose (a) because nothing else depends on it.
- D-10: (a) six files — the PR touches a second plugin, and `pr-preflight` stays shared text; (b) also `pr-preflight` — frame-compare has no guard to end. The agent chose (a) because shakedown already says that each preflight stop ends its run.
- D-11: (a) a post-merge check — the fix merges before a live run proves it; (b) an acceptance criterion — no diff can show it. The agent chose (a) because the record of #1438 did the same.
- D-12: (a) `fix` — a patch, for a labeled bug; (b) `feat` — a minor for a small command. The agent chose (a) because the ticket reports a defect.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: after a new shakedown, and also after a `Start?` that gets `stop`, the end command of D-2 goes through. Then a script, an agent and an edit outside the scratch folder pass with no question and no block, and no dialog was answered with a yes
AC-2: before a yes, a change is blocked, also when the end command stands beside it in one call, and the call after that is still blocked. The block message sends a finished run to section 7
AC-3: after a yes to `Start?`, the end command is blocked with a reason that names `Is the test run over?`, and a wipe form stays blocked. It is still blocked after a new shakedown and under another process id. A yes to the question turns the hooks off
AC-4: after a run that the end command ended, a new shakedown blocks a change until its own yes, and so does a new `Start?`
AC-5: the cases for AC-1 to AC-4 are in `shakedown-guard-selftest.sh`, and the AC-1 cases fail on the unchanged guard

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The end command that the guard reads | contract (D-2) |
| S-2 | The end command after a yes | decided (D-3) |
| S-3 | The block message before the yes | decided (D-7) |
| S-4 | The dialog `Is the test run over?` after a yes | decided (D-4) |
| S-5 | The end of a run after a first `stop` | decided (D-5) |
| S-6 | The hooks text in `docs/privacy.md` and both `SECOND-SHIFT.md` files | decided (D-10) |
| S-7 | The questions about an agent and an edit before the yes | out-of-scope — they stay as today (AC-2). |
| S-8 | The `Start?` dialog | out-of-scope — it does not change (D-9). |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. spec-reviewer: needs revision, no blockers. Its open cases are settled in D-3, D-5 and D-7. The ticket now has a table of how each run ends. implementability-probe: one round, no blocking guess-point. Its one finding, the two `SECOND-SHIFT.md` files, is in D-10.

Split: not triggered. One deliverable, in one skill and its docs.

Explore: done. Read the guard, its selftest, the skill, `pr-preflight`, the hooks docs and the records of #1425, #1427 and #1438. Tried the mechanism in a scratch copy.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 was added for the live session (D-11).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
