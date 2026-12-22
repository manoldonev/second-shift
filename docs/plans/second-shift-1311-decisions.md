# Decision record — #1311 The review commit gates judge a worktree commit against the main checkout's agents and config

Receipt: v6

## Summary

The three commit gates judge the checkout that holds the hook's working directory, a linked worktree included. A worktree with no config of its own uses the main checkout's config. The type-check runs at the root of the checkout. A type-check that cannot run no longer denies the commit, and the user is told.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which checkout a gate judges | The one that holds the hook's `cwd`, from `git rev-parse --show-toplevel`. The review gates read agent files there and never from the main checkout. In the review gates `SECOND_SHIFT_REPO_ROOT` still replaces it, and there is then no main-checkout candidate. | user-delegated | intent |
| D-2 | Which config a gate reads | The first file that exists: `SECOND_SHIFT_CONFIG`, the checkout's own config, the main checkout's config. A `SECOND_SHIFT_CONFIG` that names a missing file is skipped, as in `bot-commit.sh`. With no file, each gate does what it does now: two hooks allow the commit, and `check-model-tiers.sh` checks with no overrides. | user-delegated | intent |
| D-3 | Config order in `check-reviewer-references.sh` | The checkout's own config comes before `SECOND_SHIFT_CONFIG`. The rest of D-2 stays. One commit changes the registry and the agent file together, and a lane session has an older config copy in that variable. | user-delegated | intent |
| D-4 | A `reviewers.add` name with no agent file in a worktree | It denies only when the config is the worktree's own. With any other config, the gate prints a notice on stderr that names it, and does not deny. ORPHAN and SHADOW still deny. A main checkout does not change. | user-delegated | intent |
| D-5 | A commit into another directory than `cwd` | Out of scope. For `cd <worktree> && git commit` the gates judge the directory where the session was. For `git -C <worktree> commit` they do not run. The command text is not parsed. The documents say so. | user-delegated | intent |
| D-6 | Where the type-check runs | At the root of the checkout. The lane also runs the configured command there. | user-delegated | intent |
| D-7 | How the hook knows that a type-check could not run | Two facts, read only after a failure, and never a tool's wording. The first is exit code 126 or 127. The second is that a tracked `package.json` declares dependencies, no tracked `package.json` has a `node_modules` directory beside it, and the root has no `.pnp.cjs`. Each other failure denies. Known limits: it still denies for a missing `python3 -m mypy` and for a half install, and in a worktree inside the main checkout it can let real type errors pass, with the message. | user-answered | intent |
| D-8 | What a type-check that could not run does | It does not deny the commit. The user reads that the type-check did not run, with the command and the directory. It is the same in a worktree and in a main checkout. The check runs first, and only a failure is examined. | user-delegated | intent |
| D-9 | The type-check hook's output | Inputs: the PreToolUse event on stdin, with `cwd` and `tool_input.command`, both required. Outputs: on type errors, one JSON object with `permissionDecision: "deny"`. When the type-check could not run, one JSON object with `systemMessage` and no decision. Otherwise stdout is empty. The type-check's own output goes to stderr. Errors: exit 0 in each case, except exit 1 when the hook cannot enter `cwd`, as now. | user-delegated | intent |
| D-10 | The deny reason | It keeps the command and the "whole working tree" text. It adds the directory, and says to install the dependencies first when they are missing there. | user-delegated | intent |
| D-11 | A worktree of another repo | The gates use that repo: its checkout, its config and its main checkout. There is no special case. | user-delegated | intent |
| D-12 | What the documents say | The hook lines of dev-pipeline and review-toolkit in both SECOND-SHIFT files state D-1, D-2, D-5 and D-8 in short. The two gate sections of `docs/extension-points.md` state D-1 to D-5. Both SECOND-SHIFT files get the same text. The header comments of the three scripts match the new rule. | user-delegated | intent |
| D-13 | Proof for AC-7 | It is exempt from tests. The review reads the text against the scripts. The operator let the agent excuse a requirement that is only documentation: "Delegate wording-only skips". | user-delegated | intent |
| D-14 | Order with #1312 | Both tickets edit the two SECOND-SHIFT files. #1312 changes the audit-toolkit line, this ticket the dev-pipeline and review-toolkit lines. They are built one after the other, in any order. The later build reads both files again on its base. | user-delegated | intent |
| D-15 | Acceptance criteria | The ticket now states the rule, its limits and AC-3 to AC-7. Departs from the ticket's Operator decision: the original text named the config order of `bot-commit.sh` for all three gates and did not limit the check of `reviewers.add` names. | user-delegated | intent |
| D-16 | The literal rule and a gitignored `.claude/` | It would deny every worktree commit in a repo that registers a reviewer and ignores `.claude/`. The probe ran a prototype. run: `bash repro.sh proto` → `R4 refs .claude ignored, add registered, wt has no agents: deny`, and `allow` before the change | codebase-derived | fact |
| D-17 | `SECOND_SHIFT_CONFIG` first in the reviewer gate | It would deny a lane commit that adds a reviewer and registers it. run: `bash repro.sh proto \| grep R2` → `R2 refs wt registers foo, env=old copy (lane): deny` | codebase-derived | fact |
| D-18 | What the lane does today | A session starts in the worktree with a config copy in `SECOND_SHIFT_CONFIG`, so the type-check gate already works there. A commit through `bot-commit.sh` does not start the gates. run: `grep -c 'envv+=(SECOND_SHIFT_CONFIG=' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-19 | Which commit forms start the hooks | The probe logged the hook input on Claude Code 2.1.355. run: `claude -p "Run exactly this one Bash command, once, then stop: <command>"` → no hook for `git -C <wt> commit`, the old directory as `cwd` for `cd <wt> && git commit`, the worktree as `cwd` after a separate `cd <wt>` | codebase-derived | fact |
| D-20 | The exit code of a missing tool | It does not separate the two cases. run: `npm run tc; yarn tc; node yarn-4.cjs tc; npx --no-install tsc --noEmit; python3 -m mypy .` → 127, 127, 1, 1, 1 | codebase-derived | fact |
| D-21 | A missing dependency today | The commit is denied, in the worktree and in the main checkout, for npm, yarn 1, yarn 4, npx and a direct command. run: `bash miss.sh plugins` → `npx [wt]: deny`, `npx [main]: deny` | codebase-derived | fact |
| D-22 | What a user sees from `systemMessage` | The message is shown and the commit goes on. run: `claude -p "Run exactly this one Bash command, once, then stop: git commit --allow-empty -m sysmsg"` → `PreToolUse:Bash says: PROBE type-check did not run` | codebase-derived | fact |

Options weighed:

- D-1: (a) the checkout of `cwd` — a worktree is judged on its own files; (b) the main checkout, as now — an unregistered reviewer in a worktree passes, and one in the main checkout blocks every worktree. No new mechanism: (b), which loses AC-1. The agent chose (a) because the ticket recommends it and the operator said to take the recommended option.
- D-2: (a) the order of `bot-commit.sh` — a gitignored config now counts in a worktree; (b) the checkout only — the type-check gate does nothing there. The agent chose (a) because the ticket recommends it.
- D-3: (a) the checkout's config first in this gate — an explicit variable loses to the checkout's own file; (b) the variable first — D-17 shows a deny that the build cannot clear. The agent chose (a) because (b) breaks a lane build.
- D-4: (a) a notice when the config is not the worktree's own — a wrong name is found only by a commit in the main checkout; (b) deny — D-16 shows that every worktree commit is blocked; (c) look for the file in the main checkout too — the ticket rules that out. The agent chose (a) because it keeps the ticket's rule and blocks no valid commit.
- D-5: (a) out of scope, and say so — the commit is judged in the wrong checkout or not at all; (b) parse a leading `cd` and `-C` — three more parsers and new hook entries, which miss variables, scripts and quoted forms. The agent chose (a) because the ticket is about the hook's `cwd`.
- D-6: (a) the root — a command that needs a subdirectory must say so; (b) `cwd`, as now — `yarn type-check` fails in a subdirectory with no such script, and that now denies the commit. The agent chose (a) because the configured command is written for the root.
- D-7: (a) look for missing installs — needs no setup, and is wrong in the few cases that the row names; (b) a new config key with a probe command — right for every tool, but only in a repo that sets it; (c) never deny, only tell — stops no broken commit; (d) No new mechanism: deny with an install hint — valid commits in new worktrees stay blocked. The operator chose (a): "Look for missing installs".
- D-8: (a) allow and tell the user — an unchecked commit, which CI still checks; (b) deny with an install hint — a valid commit is blocked until an install works; (c) allow and say nothing — the user believes that the check ran. The agent chose (a) because the calling session made it a criterion.
- D-9: (a) `systemMessage` with no decision — one more output form; (b) text on stderr — nobody sees it when the exit is 0. The agent chose (a) because D-22 shows that it is seen.
- D-10: (a) name the directory and the install — one longer sentence; (b) the present text — a half install looks like type errors. The agent chose (a) because no rule can detect a half install.
- D-11: (a) no special case — nothing to write; (b) use the session's first repo — it judges a commit with the wrong config. The agent chose (a) because git answers it from `cwd`.
- D-12: (a) the consent files and the page that describes the gates — four short edits; (b) the script headers only — a user does not learn of the limit in D-5. The agent chose (a) because D-5 is a limit that a user must know.
- D-13: (a) exempt — the review is the only proof; (b) search the files for the words — `docs/testing.md` rules that out. The agent chose (a) under the operator's delegation for text.
- D-14: (a) one after the other — the second waits for the first; (b) together — two branches edit the same files. The agent chose (a) because the lines are near each other.
- D-15: (a) amend the ticket — the review grades its text; (b) keep the rules in this record only — the review reports each one. The agent chose (a) because the ticket was older than the merge that made the deny real.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: with `cwd` in a linked worktree, an unregistered `foo-reviewer.md` in the worktree gives a deny, and the same file only in the main checkout gives an empty stdout. The type-check gate denies for a broken change that is only in the worktree.
AC-2: each of the three selftests has a linked-worktree case that fails on the script before this change. For `check-model-tiers.sh`, a table row that differs from the agent file is allowed when only the worktree's config has the override that matches the row.
AC-3: in a worktree with no config, a config that is only in the main checkout makes the type-check gate deny a broken change. A `SECOND_SHIFT_CONFIG` that names a missing file gives the same result. In the reviewer gate, the worktree's own config wins over `SECOND_SHIFT_CONFIG`.
AC-4: a worktree with no config and no agent file for a registered name gives an empty stdout and a notice that names it. With its own config, the worktree gives a deny.
AC-5: with `cwd` in a subdirectory, a type-check that passes only at the root gives an empty stdout.
AC-6: a type-check command that is not installed, and one that fails in a repo with declared and uninstalled dependencies, give one JSON object with a message that names the command and the directory, and no deny. This holds in a worktree and in a main checkout. A failing type-check with installed dependencies still denies.
AC-7: exempt — text in three documents that a person reads (D-13)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The type-check hook's stdin, stdout and exit code | contract (D-9) |
| S-2 | The message that the type-check did not run | decided (D-8) |
| S-3 | The type-check deny reason | decided (D-10) |
| S-4 | The notice for an unverified `reviewers.add` name | decided (D-4) |
| S-5 | The hook lines in both SECOND-SHIFT files | decided (D-12) |
| S-6 | The gate sections of `docs/extension-points.md` | decided (D-12) |
| S-7 | Deny output of the two review gates | out-of-scope — its form does not change. |
| S-8 | `check-review-context.sh` and `check-review-context-sections.sh` | out-of-scope — they use the main checkout too, but they are not commit gates. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended with the rule, its limits and five criteria. spec-reviewer: needs revision, 2 blockers and 4 warnings. D-2, D-4, D-8 and D-15 settle them. The probe found two guess-points. The operator settled one (D-7), and D-2 settles the other. Each other choice is delegated.

Split: not split. Three scripts, their selftests and three documents fit one build session. AC-5 and AC-6 can ship first and alone.

Explore: done. Read the three gates, their selftests, `bot-commit.sh`, the session launch in `run.sh`, both inventory files and the hook docs. Ran the present gates and a prototype in scratch repos. The present selftests pass on the prototype.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none. Every criterion can be checked before the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
