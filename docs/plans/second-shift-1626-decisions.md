# Decision record — #1626 Remove a permission setting from 20 agents that Claude Code ignores for plugins

Receipt: v6

## Summary

The line `permissionMode: bypassPermissions` goes from the 20 shipped agents that have it. Claude Code ignores that field in an agent that a plugin ships, so no agent behaves differently. `scripts/check-frontmatter.sh` then refuses the field in a shipped agent.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which lines go | The `permissionMode` line of each agent under `plugins/*/agents/`, found by pattern and not by line number. Nothing else in these files changes. run: `git grep -l '^permissionMode: bypassPermissions' origin/main -- 'plugins/*/agents/*'` → 20 files at `92f9fb2e`: 17 in review-toolkit, 2 in design-toolkit, 1 in intake-toolkit | user-delegated | intent |
| D-2 | The rule in `check-frontmatter.sh` | It refuses `permissionMode` with any value in the frontmatter of an agent. Inputs: the root, optional, as today. Outputs: one line that names the file, the field and the reason: Claude Code ignores it in an agent that a plugin ships. Errors: exit 1 on such an agent, exit 2 on an empty scan, as today. The header comment lists the rule under the next free number. The rule of #1617 stays as it is. | user-delegated | intent |
| D-3 | Whether Claude Code still ignores the field | Yes. The page gives the reason "for security reasons". run: `curl -sL https://code.claude.com/docs/en/sub-agents.md \| grep -n permissionMode` → "plugin subagents don't support the `hooks`, `mcpServers`, or `permissionMode` frontmatter fields. These fields are ignored when loading agents from a plugin" | codebase-derived | fact |
| D-4 | Whether anything in the repo reads the field | No. run: `git grep -niE 'permissionMode\|bypassPermissions' origin/main` → the 20 agents, two rows of an old decision record, a command flag in `bench.py` and a hook payload in `shakedown-guard-selftest.sh`. None of the others is about the field of an agent. The project ships no agent of its own under `.claude/agents/` | codebase-derived | fact |
| D-5 | Whether an agent used outside a plugin loses something | Not in this repo: no script copies or starts an agent file as a project agent. The evals load the plugin itself with `--plugin-dir`. In a copy that a person makes under `.claude/agents/`, the field would work. Without the line, such a copy takes the mode of its session. The repo refuses a copy with the shipped name. run: `grep -n 'SHADOW: consumer' plugins/review-toolkit/scripts/check-reviewer-references.sh` → "shadows plugin-shipped agent" | codebase-derived | fact |
| D-6 | The other two ignored fields, `hooks` and `mcpServers` | Not part of this ticket. No shipped agent has one. run: a count of `^(hooks\|mcpServers):` in the frontmatter of the 20 agents → 0 in each | user-delegated | intent |
| D-7 | Tests | `scripts/check-frontmatter-selftest.sh` gets two cases. A planted agent with the field fails, and the output names the file and the reason. The same text in the body of an agent passes. The present case "the real tree passes" proves AC-1 under the new rule. | user-delegated | intent |
| D-8 | Proof that the change works | Tried in a scratch copy of `92f9fb2e`. run: `bash scripts/check-frontmatter.sh` → 20 lines with the rule alone, "46 files ok" after the removal. The selftest and the lockstep, dispatcher, archeology, model-tier, emit-deadline and reviewer-reference checks passed too | codebase-derived | fact |
| D-9 | Order | The build starts after #1617 and #1203 are merged. #1617 adds a rule to the same script and selftest and edits the two design reviewers. #1203 edits the frontmatter of `scope-completeness-reviewer.md`. The build lists the files with the field again on its own base. | user-delegated | intent |
| D-10 | PR title and trailer | `chore(review-toolkit,design-toolkit,intake-toolkit): shipped agents no longer set permissionMode, which Claude Code ignores`. The trailer is `Changelog: none`, because no installed agent behaves differently. | user-delegated | intent |

Options weighed:

- D-1: (a) remove the line — the file says what is true; (b) No new mechanism: keep it with a note — 20 notes about a line that does nothing. The agent chose (a) because the ticket asks for it.
- D-2: (a) one rule in the present check, for any value — every value is ignored; (b) refuse only `bypassPermissions` — another value would mislead in the same way; (c) No new mechanism: rely on review — the line can come back with the next copied agent. The agent chose (a) because the ticket asks for it.
- D-6: (a) leave them out — the ticket names one field; (b) refuse all three — two more words in the rule, for a case that nobody has seen. The agent chose (a) because no agent has them.
- D-7: (a) two cases in the present suite — the lane sweep runs it already; (b) a new suite — one more file for one rule. The agent chose (a) because it is smaller.
- D-9: (a) after both — no conflict in the script or the agent files; (b) now — conflicts with both. The agent chose (a) because the ticket says so.
- D-10: (a) `chore` and no changelog entry — nothing changes for a user; (b) `fix` with an entry — the same version step, and it announces a change that nobody can see. The agent chose (a) because it is the honest form.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: the real tree passes `check-frontmatter.sh` with the rule in place, so no agent under `plugins/` has a `permissionMode` line
AC-2: `check-frontmatter.sh` exits 1 on a planted agent with `permissionMode`, and its output names the file and the reason; the same text in the agent's body passes

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Output and exit codes of `check-frontmatter.sh` | contract (D-2) |
| S-2 | The permissions of the 20 agents in a session | out-of-scope — they do not change. |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. spec-reviewer: no blocker and no warning. The Order section of the body is corrected, because #1341 is merged. implementability-probe: one round, both criteria covered, no guess-point.

Split: not triggered. One deliverable.

Explore: done. Read the check, its selftest, the Claude Code page on subagents, every place that names the field, and the records of #1617, #1203, #1202, #995 and #1019. Tried the change in a scratch copy.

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
