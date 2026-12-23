# Decision record — #1316 Intake documents a pinned base-branch read surface that nothing creates

Receipt: v6

## Summary

Intake stops describing a pinned read surface that no step creates. The `readRoot` parameter leaves `intake-review.mjs` and `intake-fanout.mjs`, and the intake text says that the agents read the session's current checkout. The fan-out tells every agent that the ticket's repo is the checkout of its working directory. `probeDir` stays, and `explore.md` defines it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Restore the pin or retire it | Retire it. No intake step creates, refreshes or removes a worktree. `split.md`, `explore.md` and the args comments of both workflows say that the agents read the session's current checkout, with its branch and its uncommitted changes. | user-delegated | intent |
| D-2 | Does the `readRoot` parameter stay in the two workflows | No. It leaves `intake-review.mjs` and `intake-fanout.mjs`. The pinned-read-surface preamble of `intake-review.mjs` goes with it, and that workflow gets no new prompt line. A caller that still passes `readRoot` gets no error: the workflow ignores it. | user-delegated | intent |
| D-3 | Who passes `readRoot` | Only the two intake stage files. No eval, script or agent names it. run: `grep -rlE 'readRoot' plugins` → split.md, explore.md, intake-fanout.mjs, intake-review.mjs, runtime-shim-selftest.mjs | codebase-derived | fact |
| D-4 | What the fan-out agents are told about the ticket's repo | Two lines, always sent, with or without `checkouts`. The first says that the repo the ticket targets is the checkout of the agent's working directory. The second is the existing "Read code ONLY in those checkouts. Never modify them." | user-delegated | intent |
| D-5 | What happens to `probeDir` | It stays, and `explore.md` defines it, so agents can keep testing claims by running something. `intake-fanout.mjs` keeps the parameter, its comment and its prompt line unchanged. Departs from the ticket's recommended option: the ticket said to keep `probeDir` undocumented; the row documents it. | user-answered | intent |
| D-6 | Does intake report a checkout that is behind or has local changes | No. This ticket adds no notice and no fetch. | user-delegated | intent |
| D-7 | How each AC is proven | AC-3 gets assertions in fan-out case FO B2 of `runtime-shim-selftest.mjs`, one dispatch with `checkouts` and one without. AC-1 and AC-2 are exempt from a test. The two commands under Checks prove their removals, and the review reads the new sentences. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |
| D-8 | What happens to the existing `readRoot` cases | Case P (P1 to P4) is deleted. FO B2 stops passing `readRoot`, and its other assertions stay. No assertion checked the `readRoot` line of the fan-out before. run: `grep -n 'readRoot' plugins/review-toolkit/workflows/runtime-shim-selftest.mjs` → the Case P call, the P4 title and the FO B2 call | codebase-derived | fact |
| D-9 | The args of `intake-review.mjs` after the change | Unchanged but for `readRoot`. Inputs: issue (required), issueBody (required), referencedDocs, agents, config (optional). Outputs: `specReview` and `codebaseExplorer`, as today. Errors: it throws on a missing issue, a missing issueBody, an empty agents list or a list with no known agent. run: `grep -c 'throw new Error' plugins/review-toolkit/workflows/intake-review.mjs` → 4 | codebase-derived | fact |
| D-10 | The args of `intake-fanout.mjs` after the change | Unchanged but for `readRoot`. Inputs: issue (required), issueBody (required), knowledgeSource, checkouts, protocol, probeDir, config, ceilingMs (optional). Outputs: issue, status, reason, lenses, pool and events, as today. Errors: it throws on a missing issue or a missing issueBody. run: `grep -c 'throw new Error' plugins/review-toolkit/workflows/intake-fanout.mjs` → 2 | codebase-derived | fact |
| D-11 | How `explore.md` defines `probeDir` | An optional absolute path of a scratch directory outside the repo, where agents may write probe files. Unset, agents write no files. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: retire the pin — a text and prompt change, and intake keeps reading a checkout that can differ from the base the lane builds from; (b) restore a pin step — intake reads the base branch, but every exit owes a teardown, and it edits the files that #1203 owns. user-delegated chose (a) because the ticket recommends it, and the operator said to take the recommended option.
- D-2: (a) remove the parameter — no unused code, and the prompt can no longer contradict itself; (b) keep it unset and fix the comments — smaller diff, but this change removes its only caller, and a session that passes its own checkout is told both to read there and to stay out of it. user-delegated chose (a) because CLAUDE.md says to remove what a change orphans.
- D-4: (a) always send both lines — keeps the grounding that sessions get today by passing their checkout as `readRoot`; (b) drop both with the parameter — with `checkouts` set, an agent sees only the other repos named and no rule against changing them. user-delegated chose (a) because the spec review showed the loss.
- D-5: (a) keep it and document it — one sentence says what it is, agents can keep testing claims by running something, and it departs from the ticket; (b) stop mentioning it, as the ticket recommends — agents write no probe files, and most past launches used them. user-answered chose (a).
- D-6: (a) No new mechanism: no notice — loses an early sign that intake read stale code; (b) a fetch and one printed line before the first read — it edits the `SKILL.md` that #1203 owns, and it reports on the checkout at every intake. user-delegated chose (a) because the ticket does not ask for it, and the operator's standing rule is that intake does not flag the state of the local checkout.
- D-7: (a) a test for the prompt line, a command for each removal — each proof fails without the change; (b) a committed test that greps the markdown — `writing-tests` forbids prose-presence guards; (c) a test that passes the removed parameter — it guards an interface that no longer exists. The operator approved (a), which the agent proposed.
- D-11: (a) optional, outside the repo, no files when unset — matches the prompt that `intake-fanout.mjs` already sends, and keeps the operator's checkout clean; (b) required on every launch — a caller with no scratch directory cannot launch, and the workflow needs a new error. user-delegated chose (a) because it changes no behavior.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — skill prose; no test can prove it. The second command under Checks shows the removals, and the review reads the `probeDir` definition (D-7)
AC-2: exempt — a removal and a comment; the first command under Checks shows the removals (D-7)
AC-3: the lens writer and every lens get the working-directory line and the read-only line, once with `checkouts` and once without

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Args of `intake-review.mjs`, passed by the Split stage | contract (D-9) |
| S-2 | Args of `intake-fanout.mjs`, passed by the Explore stage | contract (D-10) |
| S-3 | Prompts that the fan-out agents read | decided (D-4) |
| S-4 | A stale or changed checkout at intake | decided (D-6) |
| S-5 | The `probeDir` entry in `explore.md` | decided (D-11) |

## Checks

- `! grep -rnE 'readRoot|PINNED READ SURFACE|main (repo )?checkout' plugins/review-toolkit/workflows`
- `! grep -rnE 'readRoot|detached' plugins/intake-toolkit/skills/intake`

## Intake steps

Requirements: a thin ticket. The body was rewritten with a scope and 3 ACs. spec-reviewer: implementable, with 1 warning, folded into D-4 and AC-3. implementability-probe: every AC covered, no guess-points. After the probe, the operator changed D-5, which added D-11 and changed AC-1.

Split: not triggered. One deliverable, no epic label and fewer than 10 decisions.

Explore: done. Read both workflows, the shim cases, the intake stage files, the scheduler's check and coverage code, and the args of past intake launches.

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
