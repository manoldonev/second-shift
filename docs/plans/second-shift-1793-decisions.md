# Decision record — #1793 A build skips the repo command that its ticket needs, such as an install that updates the lockfile

Receipt: v8

## Summary

An unattended build runs a command of the repo that its work needs from a script in its scratch directory. The build prompt says so before the first call. The denial of a command that is not on the allowlist says it too. The build commits the files that the command wrote and the change needs. No permission and no config key changes.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The new rule and its first place | A new line in `build_prompt` of `run.sh`, directly after the line that begins "Run a probe as a script in that directory". It stands only in the branch with a scratch directory. It says: when your work needs a command of the repo, such as a package install that updates the lockfile, a code generator or a formatter, run it the same way. Start the script with `cd <worktree> \|\| exit 1`, with the real path. The line "Run a probe as a script" does not change. | user-delegated | intent |
| D-2 | The prompt line that begins "A denied command is not a reason to end your turn" | With a scratch directory it says: when your work needs a command of the repo, and the denial says that it is not on the allowlist, run it from a script in the scratch directory, as said above. Skip each other denied command and name it in the PR body as skipped. A run of a single test file and a red command to reproduce stay named as cases that go in a script. A check of the list below still runs by its own script. The sentence on the push and the draft PR stays. | user-delegated | intent |
| D-3 | The last `decide deny` of `lane-permission-hook.sh` | It keeps "is not on this session's allowlist". Then it says: when your work needs the command, write it to a script in the scratch dir and run it as `bash <scratch>/<name>.sh`. It names the install, the code generator, the formatter, the single test file and the red command. It says to skip the command and name it in the PR body only when the work does not need it. Item 4 of the header says the same. | user-delegated | intent |
| D-4 | Commands that never go in a script | A `git` or `gh` command, a command that publishes or deploys, and a command that was denied for another reason than the allowlist. The prompt says so beside D-1 or D-2. The hook answers a command whose first word is `git` or `gh` with the present skip text of `not_granted`, which names no script. The denial in D-3 says that a command that publishes or deploys is skipped. A write to a `.claude/` file that sessions load (`settings.json`, `settings.local.json` or a file in a subdirectory, but not a lane file) and the build's own edit of a file never go in a script either. The hook answers a command that names such a `.claude/` path with a text that says to skip a write there. The same text sends a command that only reads or runs what is there to a script, as the prompt says. The denial in D-3 says to edit a file with the Edit or Write tool. The prompt names both cases. Changed in build: the review showed that the denial offered a script for a write that Edit and Write are refused, such as `cp notes.md .claude/agents/x.md`. | user-delegated | intent |
| D-5 | Files that the command wrote | The build commits those that its change needs, such as the lockfile. It undoes the other edits that the command made in the worktree. The line of D-1 says so. It also says that the rule "Edit files only with the Edit and Write tools" does not cover the files that such a command writes. That rule keeps its text. | user-delegated | intent |
| D-6 | A hand-off build, and a hook call with no scratch directory | Both keep their present texts. An operator is in the hand-off session and can answer its permission prompt. | user-delegated | intent |
| D-7 | The other denials of the hook | Their texts do not change: a path outside the worktree, a compound command, a read helper, a file in `.claude/` and a tool other than Bash. The compound denial tells the build to run each command alone. That call then gets the text of D-3. | user-delegated | intent |
| D-8 | Tests | Change (cs8) in `run-audit-selftest.sh`: the first prompt has the rule of D-1 with the worktree path, and the denied-command line sends a needed command to a script. Change (cs9): its pattern of absent text names the new rule in place of "one exception is a run". Change (h4d) in `lane-permission-hook-selftest.sh`: a refused `yarn install` gets the script form and "only when the work does not need it". Add one case there: a refused `gh pr merge 7` gets the skip text and no `<name>.sh`. (cs8), (h4d) and the new case fail without the change. (cs9) and (h4e) stay green. Four more cases there cover D-4: (h4g) writes to `.claude/` files that sessions load, (h4h) a `.claude/` file that they do not load, (h4i) a shell edit of a source file, and (h7h) a command on a lane file. Changed in build: D-4 has more excluded kinds, and each one needs a case. | user-delegated | intent |
| D-9 | Permission for the script | It is granted today, so no permission is added. run: `grep -c 'Bash(bash $SCRATCH/\*)' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-10 | A command that a deny rule refuses | The hook does not run for it, so the text of D-3 never reaches it. The session gets only "Permission to use Bash with command … has been denied." The probe session called `yarn why` and `yarn info` with a PermissionRequest hook that logs. run: `claude -p --permission-prompts none --disallowedTools "Bash(yarn why*)"` → the hook's log holds only `yarn info` | codebase-derived | fact |
| D-11 | The review session | It never gets this advice. It has its own prompt, and its hook has no worktree argument, so the hook gives no answer on a Bash call. Case (h9) "with no worktree" proves this today. run: `grep -n '^\[ -n "${1:-}" \]' plugins/dev-pipeline/tools/lane-permission-hook.sh` → one line, `exit 0` with no worktree, before each denial | codebase-derived | fact |
| D-12 | Other places that state the rule | None. No doc, skill, README or lockstep block states it, so no doc changes. run: `git grep -lE 'one exception is a run\|A denied command' -- plugins docs scripts tools ':!*selftest.sh'` → `run.sh` and `lane-permission-hook.sh` | codebase-derived | fact |

Options weighed:

- D-1: (a) a line of its own after the probe line — the build reads it before its first call, and it touches only unattended builds; (b) only the sentence on a denied command — shorter, but it comes after a refusal and the ticket asks for both; (c) allow the first word of each configured command again — no script, but it opens every subcommand, which v21.0.0 removed on purpose. The agent (user-delegated) chose (a) because the ticket recommends it.
- D-2: (a) a needed command goes in a script and each other one is skipped — one rule covers all cases; (b) a third exception beside the two — less text to change, but the next kind of command is skipped again. The agent (user-delegated) chose (a) because the ticket asks for the general rule.
- D-3: (a) one text with the rule and examples — it closes the form; (b) a list of known package managers — more precise, but each repo has other tools. The agent (user-delegated) chose (a) because a list is never complete.
- D-4: (a) name the excluded kinds, and let the hook check the first word for `git` and `gh` and each word for a `.claude/` path that sessions load, with one text for a write and for a read or a run — no script is offered for a write there, and a generator that lives in `.claude/skills/` can still run; (b) prompt text alone — less code, but the hook then offers a script for `gh pr merge` and for `cp notes.md .claude/agents/x.md`; (c) read each script before it runs — a new guard that the ticket does not ask for; (d) the plain skip text for each command that names such a path — shorter, but a build then skips a generator there that its work needs. The build chose (a) because it stops an honest mistake and does not bring back the ticket's failure.
- D-5: (a) commit what the change needs and undo the rest — the tree is clean and the diff stays small; (b) commit everything — a formatter can then change files that the ticket does not name. The agent (user-delegated) chose (a) because a tree that is not clean keeps the run from collecting the build.
- D-6: (a) keep the texts — no script directory exists there; (b) tell a hand-off to run the command in the worktree — clear, but nobody saw this failure there. The agent (user-delegated) chose (a) because the ticket is about unattended runs.
- D-7: (a) keep them — the ticket says so, and the next denial gives the rule; (b) also change the last clause of the compound denial, which says that a command that is still not granted is skipped — more consistent, but it changes a text that the ticket keeps. The agent (user-delegated) chose (a) because the ticket's outcome does not need (b).
- D-8: (a) change the present cases and add the others beside them — they run the real script and the real prompt; (b) a new suite — a second harness for the same texts. The build chose (a) because the ticket names these cases.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has no AC block. D-8 names the cases.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Build prompt with a scratch directory | decided (D-1) |
| S-2 | Prompt line on a denied command | decided (D-2) |
| S-3 | Denial of a command that is not granted | decided (D-3) |
| S-4 | Denial of a `git` or `gh` command | decided (D-4) |
| S-5 | Hand-off prompt | decided (D-6) |
| S-6 | Review session | decided (D-11) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable, with three warnings. D-5, D-7 and D-8 settle them. No probe, because the ticket has no AC block.

Split: not split. The work is two texts and their cases.

Explore: done. Read the build prompt, the allowlists, the session start, the hook, both selftests and the docs. Ran the hook on four commands, and ran one session with a deny rule.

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
