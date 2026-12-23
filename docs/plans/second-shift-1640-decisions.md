# Decision record — #1640 The type-check commit hook allows a commit silently on many paths, and its selftest cannot tell them apart

Receipt: v6

## Summary

The hook `pre-commit-typecheck.sh` can write down why it allowed a commit. It does so only when `PRE_COMMIT_TYPECHECK_LOG` names a file. Its selftest then checks the reason of every allowed case. What the hook blocks does not change.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.


## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the hook reports its reason | It appends to the file that `PRE_COMMIT_TYPECHECK_LOG` names. Inputs: `PRE_COMMIT_TYPECHECK_LOG` (optional), an absolute path outside the repo. Unset or empty means off. Outputs: one line per hook run that does not deny, and the line is only the reason from D-2. A denied commit writes no line. Errors: none — a file that cannot be written is ignored without a message, and stdout and the exit code stay as they are. | user-delegated | intent |
| D-2 | The reasons | `passed`, `not-a-commit`, `no-repo`, `no-config`, `no-commands-key`, `no-typecheck-command`, `no-relevant-change`, `input-unreadable`, `config-unreadable`, `cwd-missing`, `root-missing`, `could-not-run`. The table in the ticket maps each path to one. Both failed git reads give `no-repo`. | user-delegated | intent |
| D-3 | Allow paths that the ticket did not name | They get a reason too. `cwd-missing` keeps exit 1. `could-not-run` keeps its message. `input-unreadable` is for a failed read of the command, and `config-unreadable` is for a failed `jq` read of the config. Both exit 0 today under a wrong name. Departs from the ticket's Proposal: the helper wrote a line only "before it exits 0", and `cwd-missing` ends with exit 1. | user-delegated | intent |
| D-4 | Shape of the helper | Two functions after the sourcing guard. `note <reason>` appends the line. `skip <reason>` calls `note` and exits 0. The paths of `cwd-missing` and `could-not-run` call `note` and keep their own ending. | user-delegated | intent |
| D-5 | The variable cannot change what the hook blocks | It does not in a trial. The variable was set, unset, a path in a missing directory and a directory, under bash 3.2 and bash 5.3. run: `/bin/bash pre-commit-typecheck-selftest.sh` → 75 passed, 0 failed under each, in a scratch copy with the change, with the deny and every reason of D-2 the same each way | codebase-derived | fact |
| D-6 | How the existing cases change | `hook_out` empties a log file and sets the variable. `allow_hook`, `tree_allowed` and `told` also compare the whole log with the one line that they expect. | user-delegated | intent |
| D-7 | New cases | One helper runs a payload with the variable set, unset, and naming a file that cannot be written. It compares stdout and the exit code with the expected ones and with each other. It covers one deny and every reason of D-2. It clears an inherited `PRE_COMMIT_TYPECHECK_LOG` for the unset run. | user-delegated | intent |
| D-8 | Two paths that no real checkout reaches on demand | A small fake `git` on `PATH` makes `--git-common-dir` fail, or names a repo root that is gone. So no path stays untested. | user-delegated | intent |
| D-9 | The input case that works under both bash versions | A payload with a good `cwd` and a string as `tool_input`. Input that is not JSON ends at `input-unreadable` under bash 3.2 and at `cwd-missing` under bash 5.3, because `cd ""` differs. run: `printf garbage \| bash pre-commit-typecheck.sh` → `input-unreadable` with exit 0 under 3.2, `cwd-missing` with exit 1 under 5.3, in the scratch copy | codebase-derived | fact |
| D-10 | What the suite misses today | Nine silent allowed cases stay green when the hook never finds the config. The trial gave today's suite a hook that clears `CFG`. run: `PRE_COMMIT_TYPECHECK=mut.sh bash pre-commit-typecheck-selftest.sh` → `docs changes only -> allowed, empty stdout` and eight more pass. The trial suite fails there with `reason: no-config` | codebase-derived | fact |
| D-11 | The scrub list in `run.sh` | No entry. The list keeps out variables that change what a lane check does. This one changes no decision, and the suite sets or clears it itself. run: `grep -c PRE_COMMIT_TYPECHECK plugins/dev-pipeline/skills/run/run.sh` → 0, for the present override variable of the suite | user-delegated | intent |
| D-12 | Docs | No entry in `docs/privacy.md`, `SECOND-SHIFT.md` or the hook description. The hook writes nothing unless a person names a file, and a line holds no data of the repo. One comment at the helper says why it exists and that the path is absolute and outside the repo. | user-delegated | intent |
| D-13 | Why the path stays outside the repo | An untracked `.json` file in the repo is a change that needs a type check, so a log with that name would make the next commit run one. run: `. pre-commit-typecheck.sh; printf log.json \| needs_typecheck; echo $?` → 0, which means that the type check runs | codebase-derived | fact |
| D-14 | Other hooks with the same fault | Not in this ticket. They are named in the intake report. | user-delegated | intent |
| D-15 | PR title and trailer | `fix(dev-pipeline): the type-check hook can record why it allowed a commit`. The `Changelog:` trailer names the variable and says that it is off by default. Migration: none. | user-delegated | intent |
| D-16 | Files and order | Only `plugins/dev-pipeline/hooks/pre-commit-typecheck.sh` and `plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh` change. The build starts from a main that has PR #1635, which edits the header comment of that selftest. That PR is merged. | user-delegated | intent |

Options weighed:

- D-1: (a) a file that an environment variable names — off by default, and the hook's output stays the same; (b) a reason on stderr — it mixes with the output of the type check, and AC-1 forbids new output; (c) No new mechanism: compare stdout only, as today — the silent paths stay alike. The agent chose (a) because the ticket recommends it.
- D-2: (a) one fixed word per path — a case can compare the whole line; (b) a sentence per path — each rewording breaks a case. The agent chose (a) because AC-3 compares reasons.
- D-3: (a) name every path that lets a commit through — a wrong path cannot hide under another name; (b) only the paths in the ticket's first text — a config that cannot be read would report `no-commands-key`. The agent chose (a) because it costs a few words on lines that change anyway.
- D-4: (a) two short functions — the two paths with another ending stay as they are; (b) one function that always exits 0 — it cannot serve those two paths. The agent chose (a) because AC-1 keeps their endings.
- D-6: (a) change the shared helpers — every allowed case is covered at once; (b) add separate cases only — the present cases stay blind. The agent chose (a) because AC-3 says every case.
- D-7: (a) run each path several ways in one helper — the case fails without the change and also guards AC-1; (b) keep one old case without the variable — it covers one path. The agent chose (a) because AC-1 says every path.
- D-8: (a) a fake `git` — about eight lines, and both paths are tested; (b) leave both untested — AC-2 would need an exemption about behavior. The agent chose (a) because no exemption is then needed.
- D-11: (a) no entry — nothing that a lane decides depends on it; (b) an entry — `run.sh` changes, which other active builds edit. The agent chose (a) because the variable is harmless when it is inherited.
- D-12: (a) one comment in the hook — the one place where a person who debugs it looks; (b) a line in the docs — it presents a test seam as a feature. The agent chose (a) because the ticket calls it a debug and test seam.
- D-14: (a) report them — the operator decides; (b) fix them here — the ticket grows to two more plugins. The agent chose (a) because the ticket is about one hook.
- D-15: (a) `fix` — a patch for a seam that is off by default; (b) `feat` — a minor release for something that no user sees. The agent chose (a) because the fault is that the suite was blind.
- D-16: (a) after PR #1635 — no conflict in the selftest; (b) at the same time — a possible rebase by hand. The agent chose (a) because that PR merged during this intake.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: for a deny and for each allow path, the run without the variable gives the expected stdout and exit code, the same as the run that writes its one reason line
AC-2: with the variable set, each allow path writes exactly its own reason and nothing else, a deny writes nothing, and a file that cannot be written changes neither stdout nor the exit code
AC-3: each allowed case that exists today also fails when the log does not hold exactly the reason that the case expects
AC-4: the case "docs changes only" expects the reason `no-relevant-change`, so it fails when the hook reports `no-config` in its repo, which has a config

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `PRE_COMMIT_TYPECHECK_LOG` and the lines in its file | contract (D-1) |
| S-2 | The deny and the "did not run" message of the hook | out-of-scope — their text and their conditions do not change |
| S-3 | Hook text in `docs/privacy.md` and `SECOND-SHIFT.md` | decided (D-12) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket, amended. spec-reviewer: light revision, no blockers. Its four warnings are in the ticket body and in D-2, D-3, D-7 and D-8. implementability-probe: no guess-points, and all four criteria are covered.

Split: not triggered. One deliverable in two files.

Explore: done. Read the hook, its registration and its suite, and ran a scratch copy with the change under bash 3.2 and 5.3.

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
