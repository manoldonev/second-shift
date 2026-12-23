# Decision record — #1625 Evaluation tools: an overwritten script, unread reviewer sessions and a wrong source on a rescored row

Receipt: v6

## Summary

Three defects in the evaluation tools of review-toolkit go. `replay.py run-functions` refuses to overwrite a file that git tracks. The bench's blindness scan also reads the sessions that a Workflow started. A rescored bench row names the source that was stored, or `unrecorded`.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The interface of `replay.py run-functions` | The call stays as it is, with one path. Inputs: the output path (required). Outputs: the functions of this checkout's `run.sh` in that file, its session flags in `<path>.flags`, and exit 0. An existing untracked file is overwritten, as today. Errors: exit 2 when the output file or its `.flags` file is tracked by git. The message on stderr names the tracked file, and neither file is written. Every other error stays as it is. | user-delegated | intent |
| D-2 | Which repository answers whether a file is tracked | The one that holds the file, after symlinks are resolved. A path in another worktree or clone is refused too. The path is a literal name, never a git pattern. A path outside any repository counts as not tracked, and so does any other git error. | user-delegated | intent |
| D-3 | Where the check sits | In `write_functions`, before its first write. The batch run calls it too, and it notices nothing, because `run` already refuses an out dir inside a git work tree. | user-delegated | intent |
| D-4 | What the help says | The usage text and `run-functions --help` name the argument `out-file`. Both say that it is the file to write and that `run.sh` is the source. | user-delegated | intent |
| D-5 | That the first defect is real | It is. Tried in a scratch repository with a copy of the tree. run: `python3 -I replay.py run-functions <copy>/plugins/dev-pipeline/skills/run/run.sh` → exit 0, `run.sh` went from 2867 to 2030 lines, and `run.sh.flags` appeared | codebase-derived | fact |
| D-6 | Which transcripts the bench scans | Every `*.jsonl` at any depth below `<session>/subagents/`, as `violations` in `replay.py` does. A Workflow's `journal.jsonl` is opened too and is harmless. The rules for a violation do not change. run: a count of the local transcripts by depth → 4968 files below `subagents/workflows/<run>/`, which the bench never opens, and 1457 directly in `subagents/` | user-delegated | intent |
| D-7 | More voided review-lead runs | They are accepted. The scan counts an attempted command, also when it was refused. So a review-lead run can now be void that passed before, also on a rescore. The build does not loosen the scan. | user-delegated | intent |
| D-8 | How the source is stored | The file that the bench writes before the judge runs holds `src` for each arm. The value comes from the same rule as the row's value, so `--installed` counts. | user-delegated | intent |
| D-9 | A results file with no stored source | The row says `src=unrecorded`, for every arm. The value is never taken from today's arm file. It is the word that `plain-review=unrecorded` already uses. | user-delegated | intent |
| D-10 | What the bench README says | Its Blindness part says that the scan reads subagents at every depth, a Workflow's agents included. Its text on a rescored row says that `src=` is the stored source, or `src=unrecorded`. | user-delegated | intent |
| D-11 | Where the cases go | The cases of AC-1 to AC-3 go into `replay-selftest.sh`. The cases of AC-4 to AC-6 go into `bench-arms-selftest.sh`, through the bench's own `main` and its fake `claude`. The build starts no real session, no scored replay and no bench run. | user-delegated | intent |
| D-12 | How the test of the refusal protects the real `run.sh` | It copies `replay.py` and `run.sh` into a throwaway repository under the suite's temporary directory, at the same relative paths, and names only files there. It never names a file of the checkout. The lane runs each new test without the fix, and there the command overwrites the file that it is given. | user-delegated | intent |
| D-13 | How AC-3 is tested | In the repository where the tracked path is refused, an untracked existing file beside it is overwritten. One case asserts both. So the case shows that the check tells the two apart, and it fails without the change. | user-delegated | intent |
| D-14 | A bench session with no transcript | Not in this ticket. The bench still reads it as clean, and the replay kit reads it as a violation. | user-delegated | intent |
| D-15 | Commit verb and trailer | `fix(review-toolkit):` in the PR title, and a `Changelog:` trailer that names the three changes, with `Migration: none.` | user-delegated | intent |

Options weighed:

- D-1: (a) refuse a tracked output — it stops the accident that happened, and every present call still works; (b) refuse every file that exists — it also stops the overwrite of a scratch file, which AC-3 keeps; (c) a new `--force` flag — one more flag that no caller needs. The agent chose (a) because the ticket asks for it.
- D-2: (a) the repository of the output file — it covers every worktree; (b) the kit's own repository — a path in another worktree reads as not tracked and is overwritten. The agent chose (a) because several worktrees are normal here.
- D-3: (a) in `write_functions` — one place for both callers; (b) in the subcommand only — a later caller goes unprotected. The agent chose (a) because it is the same size.
- D-4: (a) a new label for the argument — the call does not change; (b) a named option such as `--out` — it breaks the documented call. The agent chose (a) because later tickets use these tools as documented.
- D-6: (a) every depth, "No new mechanism" — the replay kit does it already; (b) add only the workflow directory — a deeper session is missed again. The agent chose (a) because the ticket asks for every depth.
- D-7: (a) accept them — one hit voids a run is the bench's rule; (b) ignore refused commands — it needs a second pass over the results, and the ticket does not ask for it. The agent chose (a) because the rule stays the same for every arm.
- D-8: (a) the same rule in both places — the stored value and the row cannot differ; (b) take the source from the arm file at the rescore — an edited arm file or `--installed` makes it wrong. The agent chose (a) because the ticket asks for the stored value.
- D-9: (a) `unrecorded` for every arm — it says what is known; (b) `installed` for an arm with no `plugin-dir` — likely right, but AC-6 forbids it. The agent chose (a) because the ticket asks for it.
- D-10: (a) the two passages in the bench README — both become false without it; (b) the replay README too — it does not mention the command. The agent chose (a) because only those passages change.
- D-11: (a) the two present suites — their fixtures already do most of the work; (b) a new suite — one more file for a few cases. The agent chose (a) because no new file is needed.
- D-12: (a) a throwaway repository — a failing test destroys only a copy; (b) the checkout's own `run.sh` with a restore after it — a killed test leaves the damage. The agent chose (a) because this accident happened once already.
- D-13: (a) one case for the refused and the allowed path — it proves the difference that this ticket adds; (b) a `holds` line for the allowed path alone — it passes without the change and shows less. The agent chose (a) because a check that refuses everything must fail a test.
- D-14: (a) leave it — the ticket does not name it; (b) fix it here — it changes when a run is void for a second reason. The agent chose (a) because it is a separate defect.
- D-15: (a) `fix` with a trailer — a person who runs the kits sees the change; (b) `Changelog: none` — it hides a new refusal and a new row value. The agent chose (a) because a row and an exit code change.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: `run-functions --help` and the usage text of `replay.py --help` say that the argument is the file to write and that `run.sh` is the source
AC-2: with a tracked `run.sh` as the output path, or a path whose `.flags` file is tracked, the command exits 2, names the tracked file, changes no tracked file and writes neither output file
AC-3: in the repository where the tracked path is refused, an existing untracked file gets the functions, and its `.flags` file is written
AC-4: a read of the answer key in a transcript below `subagents/workflows/<run>/` voids the run, and the bench names that transcript
AC-5: a rescore of the results file that was written before the judge ran says `src=checkout` for the arm that ran from a checkout
AC-6: a rescore of a results file with no stored source says `src=unrecorded`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The command `replay.py run-functions` | contract (D-1) |
| S-2 | Its help and the kit's usage text | decided (D-4) |
| S-3 | The violations and the `voided=` count of a bench run | decided (D-6) |
| S-4 | The `src=` field of a rescored row | decided (D-9) |
| S-5 | The bench README | decided (D-10) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket. Its claims hold on today's main. spec-reviewer: implementable, no blocker. Its four warnings are settled in D-2, D-1, D-9 and D-11, and the ticket body now says so. implementability-probe: one round, all six criteria covered, no guess-point. Its one side question, a git error, is in D-2.

Split: not triggered. Three small fixes in two neighboring directories fit one build session.

Explore: done. Read both kits, their READMEs and their selftests. Reproduced the three defects in a scratch copy. Built the change and its cases there, and ran the new cases with and without the fix. Compared the files with the active builds of #1270 and #1611. No file is shared.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
