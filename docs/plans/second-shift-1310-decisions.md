# Decision record — #1310 The type-check commit gate skips git add && git commit, commit -a and commit <paths>

Receipt: v6

## Summary

The hook `pre-commit-typecheck.sh` decides from every change that a commit could include, not only from the staged files. A failing type-check really denies the commit, also when it prints errors. The hook description and the consent inventory state what is checked and that a timeout does not block. The same pull request closes #1314.

Open regions: none.

Provenance legend: `user-answered` = the operator answered a question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which files decide if the type-check runs | Each staged, unstaged, deleted or untracked file that git does not ignore, in the whole repo. The command text is not parsed for `-a`, paths or `git add`. `needs_typecheck` and its `.claude` carve-out stay as they are. | user-delegated | intent |
| D-2 | How the hook reads that list | One `git status` call at the repo root, in the porcelain form. It takes no optional locks, lists untracked files one by one and reports a rename as a deletion plus an addition. Paths are read unquoted, with the `-z` form. The type-check still runs in the hook's present working directory. Departs from the ticket's Operator decision: the original text named `git diff --name-only HEAD` plus untracked files. | user-delegated | intent |
| D-3 | A commit of docs only, beside unrelated type-script edits | The type-check runs. When the unrelated edits are broken, the commit is denied. When they are fine, the cost is one type-check, at most 120 seconds. Departs from the ticket's Operator decision: the original text named extra runs as the only cost. | user-delegated | intent |
| D-4 | Untracked files that git ignores | They do not count. A command that adds one with `git add -f` in the same call is not checked. After such a file is staged, it counts. | user-delegated | intent |
| D-5 | A repo with no commits | The hook works as in any other repo. `git status` needs no `HEAD`. | user-delegated | intent |
| D-6 | `git commit --amend` | No special case. A clean tree runs no type-check, because the amended files were judged when they were committed. A tree with changes is judged by D-1. | user-delegated | intent |
| D-7 | A deleted type-script file | It counts, staged or not. A deletion can break the files that import it. | user-delegated | intent |
| D-8 | `git status` itself fails | The type-check runs. A failed read is never taken as "nothing changed". Outside a git repo, or with no config or no type-check command, the hook allows the commit, as now. | user-delegated | intent |
| D-9 | The hook's output | Inputs: the PreToolUse event on stdin, with `cwd` and `tool_input.command`, both required. Outputs: on a failing type-check, stdout holds one JSON object with `permissionDecision: "deny"` and nothing else, and the type-check's own output goes to stderr. Otherwise stdout is empty. Errors: exit 0 in each case, except exit 1 when the hook cannot enter `cwd`, as now. | user-delegated | intent |
| D-10 | The deny reason | It names the configured type-check command, so that Claude can run it and read the errors. It says that the whole working tree is checked, so the errors can be in files that this commit does not include. | user-delegated | intent |
| D-11 | A type-check slower than the hook timeout | The gate keeps failing open. `timeout` stays 120 and `onFailure` stays unset. The description in `hooks.json` and both inventory copies say that a type-check over 120 seconds does not block the commit. | user-delegated | intent |
| D-12 | What the inventory line says | The hook runs the repo's type-check when the working tree has a change to JS, TS or JSON files or to `yarn.lock` that git does not ignore, staged or not. It denies the commit when the type-check fails. Both copies get the same text. The word "staged" as the present limit goes. | user-delegated | intent |
| D-13 | One pull request for both tickets | Yes. The PR body holds `Closes #1310` and `Closes #1314`. The criterion of #1314 is AC-3 here. | user-delegated | intent |
| D-14 | Tests for AC-2 and AC-3 | None. Both are statements in a description or a document, and the repo has no tests for the presence of prose. The review reads them. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |
| D-15 | How the selftest reads a deny | It parses the whole stdout as JSON, in the new cases and in the present `run_hook` and `deny_cmd` helpers. A search for the deny text passes on output that Claude Code ignores. The row of this suite in `scripts/fail-open-sites.tsv` changes or goes with it. | user-delegated | intent |
| D-16 | What Claude Code does with today's deny | The commit is made when the type-check prints a line. The probe ran the present hook on 2.1.355 with a staged `a.ts`. run: `claude -p "Run exactly this one Bash command: git commit -m x"` → with `typecheck` `echo a.ts: error; exit 1` the commit is made, with `exit 1` it is blocked | codebase-derived | fact |
| D-17 | What a hook timeout does | It lets the commit through, and the hook docs say the same. The probe ran the present hook on 2.1.355 with `timeout` 3 and `typecheck` `sleep 20; exit 1`. run: `claude -p "Run exactly this one Bash command: git commit -m x"` → the commit is made | codebase-derived | fact |
| D-18 | `git diff HEAD` with no commits | It fails in a repo with no commits, so a literal reading of the ticket's option would skip the first commit. run: `git diff --name-only HEAD` → rc 128 | codebase-derived | fact |
| D-19 | Untracked files from a subdirectory | `git ls-files -o` lists only files below the working directory. `git status --porcelain` lists the whole repo from the root. The probe had one untracked file `a b.ts` at the root. run: `cd sub; git ls-files -o --exclude-standard; git status --porcelain -z` → the first prints nothing, the second prints `?? a b.ts` | codebase-derived | fact |
| D-20 | Nested worktrees below `.claude/` | They do not trigger the type-check. The probe had a worktree at `.claude/worktrees/w`. run: `git status --porcelain -z --untracked-files=all` → one entry, `?? .claude/worktrees/w/` | codebase-derived | fact |
| D-21 | Acceptance criteria | AC-3 and AC-4 are added to the ticket, and AC-1 now defines "denied". They state D-1 to D-11, so that the test-first plan covers them. | user-delegated | intent |

Options weighed:

- D-1: (a) all changes in the tree — some commits run a type-check that they do not need; (b) parse the command — it misses aliases, scripts and quoted forms. No new mechanism: in the question text — keeping `git diff --cached` loses AC-1. The agent chose (a) because the ticket recommends it and the operator said to take the recommended option.
- D-2: (a) one `git status` call — one command and one exit code, and it works with no commits; (b) `git diff --name-only HEAD` plus `git ls-files` — it fails with no commits, lists a subdirectory only, and needs two checks for errors. The agent chose (a) because D-18 and D-19 show that (b) needs repairs.
- D-3: (a) accept the run and the deny — a user with broken edits has to fix or stash them, or commit outside Claude; (b) skip when the staged files are docs only — `git add a.ts && git commit` after staged docs passes unchecked. The agent chose (a) because (b) opens the hole again.
- D-4: (a) ignored files do not count — a forced add in the same call is missed; (b) count them — build output and `node_modules` run the type-check on every commit. The agent chose (a) because forced adds are rare.
- D-5: (a) the same rule — nothing to write; (b) skip with no commits — a first commit that is checked today would pass. The agent chose (a) because it costs nothing.
- D-6: (a) no special case — a clean amend is not checked, as now; (b) also read the files of the last commit — every change of a message runs the type-check. The agent chose (a) because the content was judged before.
- D-7: (a) count deletions — one more type-check; (b) ignore them — a removed module that is still imported passes. The agent chose (a) because the staged form counts today.
- D-8: (a) run the type-check — one run in a rare case; (b) allow the commit — a failed read looks like an empty one. The agent chose (a) because it hides nothing.
- D-9: (a) JSON on stdout and output on stderr — Claude does not see the errors in the deny; (b) exit code 2 with the reason on stderr — it differs from the two sibling gates; (c) put the output in the reason — it needs a cut, and a background process that holds the pipe can stop the hook. The agent chose (a) because it is one redirect.
- D-10: (a) name the command and the scope — Claude runs it once more to read the errors; (b) the present text — a deny of a docs commit looks like a defect. The agent chose (a) because D-3 makes such a deny possible.
- D-11: (a) keep failing open and say so — a slow type-check does not block; (b) `onFailure: "block"` — a type-check over 120 seconds blocks every commit; (c) a timeout in the script — more code, with the same block. No new mechanism: (a). The agent chose (a) because #1314 recommends it.
- D-12: (a) say what is checked and what a failure does — a longer line; (b) remove only the word "staged" — a reader does not learn about the deny. The agent chose (a) because the file exists to state what a user agrees to.
- D-13: (a) one pull request — two tickets in one review; (b) two — the second conflicts with the first in the same lines. The agent chose (a) because the files are the same.
- D-14: (a) no test — the review checks the text; (b) search the files for the words — `docs/testing.md` rules that out. The operator approved (a), which the agent proposed because of that rule.
- D-15: (a) parse all of stdout — two helpers change; (b) parse it in the new cases only — the present cases keep passing on a deny that has no effect. The agent chose (a) because D-16 shows that this hid the defect.
- D-21: (a) amend the ticket — the review grades the ticket's text; (b) keep the rules in this record only — the test-first plan misses them. The agent chose (a) because the plan covers criteria only.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: with an unstaged broken `a.ts` and a type-check that prints a line and fails, `git add a.ts && git commit -m x`, `git commit -am x` and `git commit a.ts -m x` each give a stdout that parses as one JSON object with a deny. Its reason names the type-check command and the whole working tree.
AC-2: exempt — a statement in two documents. No test can prove prose.
AC-3: exempt — a statement in the hook description and two documents. The hook's behavior on a timeout does not change.
AC-4: the hook denies for a deleted `a.ts`, for an untracked root file when `cwd` is a subdirectory, in a repo with no commits, and with an unreadable git index. It gives an empty stdout for a clean tree, for changed docs only, and for an ignored `.ts` file.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The hook's stdin, stdout and exit code | contract (D-9) |
| S-2 | The deny reason that Claude and the user read | decided (D-10) |
| S-3 | The hook description in `hooks.json` | decided (D-11) |
| S-4 | The dev-pipeline hook line in both inventory copies | decided (D-12) |
| S-5 | A timeout in a Code Mode session | out-of-scope — Code Mode is experimental and off by default. There an unset `onFailure` refuses the commit. |
| S-6 | A file that the same command creates before the commit | out-of-scope — it does not exist when the hook runs. |
| S-7 | Config and checkout for a linked worktree | out-of-scope — #1311 decides that for all three commit gates. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended with two criteria. spec-reviewer: 1 blocker and 2 warnings. D-9, D-3, D-2 and D-18 settle them. A run of Claude Code confirmed the blocker. The probe found no guess-points. The operator was not present, so each choice is delegated.

Split: not triggered. One hook, its selftest and three lines of text.

Explore: done. Read the hook, its selftest, `hooks.json`, both inventory copies, the two sibling gates and the current hook docs. Ran the present hook and a prototype on 15 cases in scratch repos.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none. Every criterion can be judged before the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
