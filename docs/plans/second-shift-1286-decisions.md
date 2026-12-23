# Decision record — #1286 Under jira nothing stops a run from building into a worktree a build handoff still holds

Receipt: v6

## Summary

When the tracker is not github, `run.sh --handoff` writes a marker file before it hands the build to the calling session. A later run of that ticket in the same checkout refuses with `claimed-elsewhere` until the operator passes `--resume`. On github nothing changes: the closing comment stays the only signal.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Add a guard, or document that jira has none | Add a guard: a marker file on this machine. The worktree is local too, so the file covers the same risk. | user-delegated | intent |
| D-2 | Which trackers use the marker | Only a tracker that is not github. A github run neither writes nor reads the file, so the comment and the marker can never disagree. run: the existing `run-selftest.sh` on a scratch copy whose marker applied to every tracker → FAIL "(ho) a later closing comment ends the handoff's hold", got claimed-elsewhere. Departs from AC-1: the ticket said that the marker is written and refuses "under any tracker"; the row limits it to trackers other than github. | user-delegated | intent |
| D-3 | Where the marker lives | `$LOG_DIR/run-$ISSUE/handoff`, in the main checkout. It sits beside the two marks that also outlive a run, not in `$STATE`, which is one run's directory. run: `grep -n '_MARK="' plugins/dev-pipeline/skills/run/run.sh` → RED_TREE_MARK and SERVERS_MARK, both under $LOG_DIR/run-$ISSUE | user-delegated | intent |
| D-4 | When the marker is written | Directly before the `terminal build-handoff` call, so after the setup lanes and the prompt. A failed write ends `env-state-dir` and no handoff happens. A crash before the write prints no `build-handoff`, so no session builds. A crash after it leaves a hold that is too strict, never too weak. | user-delegated | intent |
| D-5 | Who removes the marker | Only a run with `--resume` and without `--handoff`. It removes the file in the claim phase, after every preflight check. A preflight refusal keeps the hold. A failed removal ends `env-state-dir`. | user-delegated | intent |
| D-6 | A second `--handoff` while the marker exists | Not refused. It writes the marker again with its own run id. With `--resume` too, it does the same and never removes the file first. This matches github, where a second handoff re-enters its own claim. run: `grep -n 'handoff_holds; then' plugins/dev-pipeline/skills/run/run.sh` → the guard needs HANDOFF to be 0 | user-delegated | intent |
| D-7 | A stale marker: a merged PR, a finished ticket, or a removed worktree or session | The marker still holds. The run does not check whether the worktree, the session or the PR exists. The refusal gives the way out (D-8). Github holds the same way until a later closing comment. | user-delegated | intent |
| D-8 | What the refusal says | The detail line names the ticket, the run id of the handoff, whose first part is its time, and the worktree. It says that an in-session build may still be writing there. It says: when that session is finished or its worktree is gone, pass `--resume` to hand the ticket back to the lane. | user-delegated | intent |
| D-9 | What the marker holds | One line with the run id of the handoff and the worktree path, for the refusal and for a person who opens the file. The guard tests only that the file exists. An empty or unreadable file still holds. | user-delegated | intent |
| D-10 | A handoff on another machine or in another clone | Not seen. The run there builds in its own worktree, so the two do not write to one tree. They still push to one branch. The docs state this limit. | user-delegated | intent |
| D-11 | A second run while the first unattended run is active | Out of scope and unchanged: no tracker refuses it today. Only a `--handoff` writes the marker. Each run keeps its own directory under `run-<ticket>/`. run: `grep -cE 'flock\|run\.pid' plugins/dev-pipeline/skills/run/run.sh` → 0 | user-delegated | intent |
| D-12 | `--dry-run` | Not applicable. The option no longer exists. run: `grep -n -- '--dry-run was removed' plugins/dev-pipeline/skills/run/run.sh` → the parse arm refuses it as usage-dry-run | codebase-derived | fact |
| D-13 | Which docs change | The `run.sh` header, the end of step 5 in `skills/build/SKILL.md`, and the jira claim cell in `tools/tracker/README.md`. `skills/run/SKILL.md` does not change: its `claimed-elsewhere` row names no tracker and becomes true. | user-delegated | intent |
| D-14 | How AC-4 is proven | It is exempt from a test. It is documentation text only, and the review reads it. The operator answered for the later tickets of this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-15 | Where the tests go | New cases in `run-selftest.sh`, beside the `(ho)` handoff cases. The existing `(ho)` cases stay unedited and prove the rest of AC-2. | user-delegated | intent |
| D-16 | The scheduler's interface when the tracker is not github | Inputs: the ticket key (required), `--build-model` (required without `--handoff`), `--handoff` and `--resume` (optional). Outputs: `terminal: build-handoff` with exit 0 after the marker is written. Errors: `claimed-elsewhere`, exit 2, when the marker exists and neither option is given; `env-state-dir`, exit 2, when the file cannot be written or removed. No slug or exit code is new. | user-delegated | intent |

Options weighed:

- D-1: (a) a marker file — one new local file, one write site and one read site, and the documents become true; (b) No new mechanism: document that jira has no guard — loses the protection, and a run can still build into a worktree that a session is writing to. user-delegated chose (a) because the ticket recommends it, and the operator said to take the recommended option.
- D-2: (a) only when the tracker is not github — github stays unchanged by construction; (b) every tracker, as AC-1 said — it breaks an existing github case, and a hold ended by a later comment would come back. user-delegated chose (a) because AC-1 as written contradicts AC-2.
- D-3: (a) `run-<ticket>/handoff` — beside the existing marks, found by every later run; (b) the per-run directory — a later run has another directory and would not find it. user-delegated chose (a) because the repo already keeps such marks there.
- D-4: (a) directly before the terminal — the calling session acts only on `build-handoff`, so the marker always exists first; (b) after the terminal line — a crash between the two leaves a build without a guard. user-delegated chose (a) because every crash then errs to the safe side.
- D-5: (a) in the claim phase, after preflight — a refused launch does not drop the hold; (b) at argument parsing — a launch that then refuses has already dropped it. user-delegated chose (a) because github honors `--resume` in the same phase.
- D-6: (a) let it through and write the marker again — as github does, and `skills/build/SKILL.md` promises it; (b) refuse it — a relaunch of the same handoff would need `--resume`. user-delegated chose (a) because it matches github.
- D-7: (a) hold until `--resume` — one extra option on a rare relaunch; (b) ignore the marker when the worktree is gone — one more condition, and a changed worktree root would read as gone. user-delegated chose (a) because it is simpler and matches github.
- D-8: (a) name the run, the worktree and `--resume` — the operator can check the session and knows the way out; (b) only name `--resume` — the operator cannot see which handoff holds. user-delegated chose (a) because the operator must judge whether the session is finished.
- D-9: (a) one line, tested only for existence — nothing to parse, and damage cannot open the guard; (b) a structured file — a parser and its failure cases for no reader. user-delegated chose (a) because it is smaller.
- D-10: (a) document the limit — no tracker write under jira; (b) a comment on the ticket — it breaks the read-only jira contract. user-delegated chose (a) because the operator's brief asks that the docs say it.
- D-11: (a) leave it — the ticket is about a handoff; (b) add a lock for each run — a new unit of mechanism for a failure nobody reported here. user-delegated chose (a) because no caller needs it.
- D-13: (a) the three files that describe the mechanism — each names a comment that jira never has, or lists what differs by tracker; (b) also `skills/run/SKILL.md` — its row is already correct after the change, and two open pull requests edit that table. user-delegated chose (a) because the row needs no edit.
- D-14: (a) exempt — the review reads the sentences; (b) a test that greps the documents — the `writing-tests` skill forbids it. user-delegated chose (a) because the operator delegated wording-only skips.
- D-15: (a) `run-selftest.sh` — the handoff cases live there, and no open pull request edits it; (b) `run-pause-selftest.sh` — it has a jira handoff fixture, but its subject is the pause. user-delegated chose (a) because the cases stay together.
- D-16: (a) reuse the two existing slugs — callers already route on them; (b) a new slug — the exit table and `skills/run/SKILL.md` would grow. user-delegated chose (a) because the meaning is the same as on github.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: under jira, after a `--handoff`, a plain run ends `claimed-elsewhere` with exit 2 and spawns no session; a second `--handoff` ends `build-handoff`; `--resume` goes on to `approved` and the marker file is gone
AC-2: the same marker file refuses a jira run and does not refuse a github run, and a github `--handoff` leaves no marker file
AC-3: the jira refusal case fails on the `run.sh` of the record commit, where the plain run ends `approved`
AC-4: exempt — documentation text only; the review reads it (D-14)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `run.sh` exit slugs and codes when the tracker is not github | contract (D-16) |
| S-2 | The refusal's detail line | decided (D-8) |
| S-3 | The marker file | decided (D-9) |
| S-4 | A stale marker | decided (D-7) |
| S-5 | The documents that describe the hold | decided (D-13) |
| S-6 | `run.sh` on github | decided (D-2) |
| S-7 | The review skill's note on the handoff path | out-of-scope — it recognizes a handoff by a github comment, which this ticket does not touch |

## Checks

- `SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`

## Intake steps

Requirements: the ticket body, amended. spec-reviewer: 2 blockers. The open choice is D-1 and the clash of AC-1 with AC-2 is D-2. AC-4 is new, because the ticket complains about the documents and no criterion covered them. implementability-probe: every AC covered, no guess-points.

Split: not split. The register passed 10 rows, but every row settles one small guard with one write site and one read site. A slice would have nothing to ship alone.

Explore: done. Read the claim phase, the handoff exit, the terminal, the existing marks, the handoff cases, the skills, the tracker README and the two open pull requests on `run.sh`. A scratch prototype passed the suite, and the new cases failed on today's `run.sh`.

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
