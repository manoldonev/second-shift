# Decision record — #1312 The audit ledger is called gitignored in consumer repos, and nothing ignores it

Receipt: v6

## Summary

The audit hook writes `.claude/audit/.gitignore` with `*` when that file is missing, so git ignores the ledger in a repo with no rule of its own. The consent inventory and the privacy page say what the ledger records from a Bash command. The setup page says how the ignore works and what to do with a ledger that was committed earlier.

Open regions: none.

Provenance legend: `user-answered` = the operator answered a question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What makes git ignore the ledger | Option (a) of the ticket. `audit-tool-calls.sh` writes `.gitignore` with the one line `*` in the ledger directory. Onboard, doctor and the consumer's own `.gitignore` do not change. | user-delegated | intent |
| D-2 | When the hook writes the file | On each call that finds no `.gitignore` in the ledger directory, before it appends the row. So a directory that exists already gets the file on its next tool call. Departs from the ticket's option (a): the original text was "when it creates the directory". | user-delegated | intent |
| D-3 | A `.gitignore` that is already there | The hook never changes it, whatever it holds. The write is create-only (`set -C` in a subshell), so concurrent calls cannot truncate or double the file. A link with no target counts as already there. | user-delegated | intent |
| D-4 | A hook that cannot write the file | It goes on: the row is still written, nothing is printed, and the exit is 0. There is no warning. `SETUP.md` gives `git check-ignore` as the way to verify. | user-delegated | intent |
| D-5 | A ledger file that is already committed | The hook does not touch the index. The file stays tracked, and new ledgers are ignored. `SETUP.md` gives `git rm -r --cached .claude/audit`, and says that this does not remove the file from history. | user-delegated | intent |
| D-6 | What the disclosure says | The audit-toolkit hook line in both SECOND-SHIFT files, and "The audit log" in `docs/privacy.md`, say these facts. Each row holds the tool name and its target. For Read, Edit and Write the target is the file path. For Skill and Workflow it is the name or the script path. For Bash it is the first line of the command, up to 200 characters. A credential typed in that line is recorded. Command output and file content are not. The hook keeps the ledger out of git with a `.gitignore` in its directory. | user-delegated | intent |
| D-7 | The manual step in the root `README.md` | It stays. A root rule is still valid, and the same sentence covers `.claude/pipeline-state/`, which no hook ignores. | user-delegated | intent |
| D-8 | Repos that already have a copy of SECOND-SHIFT.md | They get the ignore with the plugin update, but not the new disclosure text. The `Changelog:` trailer says both, and says that a re-run of onboard rewrites the copy. No tool edits the copy. | user-delegated | intent |
| D-9 | How the selftest proves the ignore | The fixture repo drops its `.claude/` rule. The git calls that check the ignore run with `core.excludesFile` set to `/dev/null`, so that the machine's own ignore file cannot make them pass. The first commit that the linked worktree needs stays. | user-delegated | intent |
| D-10 | Proof for the documentation criteria | AC-2 and AC-6 are exempt from tests. The review reads the text against the hook. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |
| D-11 | Acceptance criteria | AC-1 and AC-2 are made exact, AC-4 to AC-6 are added, and the "Operator decision needed" text now states the decision. Departs from AC-1: the original text named a fresh consumer repo only. | user-delegated | intent |
| D-12 | What the hook records from a Bash call | The first line of `tool_input.command`, cut to 200 characters, and no output. run: `grep -c 'split("\\n")\[0\] \| .\[0:200\]' plugins/audit-toolkit/hooks/audit-tool-calls.sh` → 1 | codebase-derived | fact |
| D-13 | Where the ledger of a linked worktree is | In the main checkout. The new file goes into `$AUDIT_DIR`, after that is resolved. The `audit-ledger-dir` block stays as it is, because `audit-history.sh` holds an identical copy. run: `grep -l "LOCKSTEP-BEGIN audit-ledger-dir" plugins/audit-toolkit/hooks/*.sh plugins/audit-toolkit/scripts/*.sh` → `audit-tool-calls.sh` and `audit-history.sh` | codebase-derived | fact |
| D-14 | What a nested `.gitignore` does | Its patterns win over those of higher files. `*` matches every name in the directory, the `.gitignore` too. Tracked files are not affected. run: `git help gitignore` → "patterns in the higher level files being overridden by those in lower level files", "Files already tracked by Git are not affected" | codebase-derived | fact |
| D-15 | Readers of the ledger directory | They select `*.jsonl` only, so the new file changes no report. run: `grep -n "jsonl" plugins/audit-toolkit/scripts/audit-history.sh plugins/audit-toolkit/skills/audit/SKILL.md` → `-name '*.jsonl'` and `ls -t "$AUDIT_DIR"/*.jsonl` | codebase-derived | fact |

Options weighed:

- D-1: (a) the hook writes the file — one small write in the hook, and it reaches every repo with the plugin; (b) onboard appends a rule and doctor checks it — an onboarded repo stays open until someone re-runs onboard; (c) docs only — the risk stays. No new mechanism: in the question text — loses AC-1, because the README step is manual. The agent chose (a) because the ticket recommends it and the operator said to take the recommended option.
- D-2: (a) whenever the file is missing — one file test for each tool call; (b) only when the hook creates the directory — every onboarded repo stays open. The agent chose (a) because the ticket's reason for the option is to cover onboarded repos.
- D-3: (a) create-only — a file that ignores nothing is respected; (b) rewrite or append until `*` is there — changes a file that the user owns. The agent chose (a) because a person who put a file there decided it.
- D-4: (a) silent — an unprotected ledger is seen only with `git check-ignore`; (b) print a warning — noise on every tool call; (c) write no row — the audit goes blind. The agent chose (a) because the audit must never block or break a tool call.
- D-5: (a) document the command — a person must run it; (b) the hook runs `git rm --cached` — it stages a deletion in the user's index without a question. The agent chose (a) because the index belongs to the user.
- D-6: (a) name the target of each tool and the credential case — two or three sentences in each file; (b) only "command lines are recorded" — hides the credential case. The agent chose (a) because the note exists so that a person can consent.
- D-7: (a) keep the step — one redundant path; (b) remove the path, as spec-reviewer proposed — a change that no criterion needs. The agent chose (a) because it is the surgical option.
- D-8: (a) say it in the changelog — a repo that skips it keeps the old note; (b) doctor compares the copy with the template — a new check that no criterion needs. The agent chose (a) because it adds no mechanism.
- D-9: (a) drop the rule and neutralize the machine's ignore file — one git option in the checks; (b) drop the rule only — a machine that ignores `.claude/` passes without the hook change. The agent chose (a) because the ticket is about a test that hid the gap.
- D-10: (a) exempt — the review is the only proof; (b) a selftest that greps the sentences — proves only that the words are there. The operator approved (a), which the agent proposed because the repo forbids tests that check only that prose is present.
- D-11: (a) amend the ticket — the review grades the ticket's text; (b) keep the rules in this record only — the test-first plan misses them. The agent chose (a) because the plan covers criteria only.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: in a repo with no ignore rule, `git check-ignore` accepts the ledger file after one hook call, and `git add -A` stages nothing from `.claude/audit/`. The same holds when the directory existed without a `.gitignore`, and for a call from a linked worktree.
AC-2: exempt — the disclosure is prose that a person reads (D-10)
AC-3: the suite's fixture repo has no rule for `.claude/`, and its ignore case fails when the hook does not write the file.
AC-4: a `.gitignore` with other content in the ledger directory is byte-identical after a hook call.
AC-5: when the file cannot be created, for example because a link with no target has its name, the row is in the ledger, the hook prints nothing, and the exit is 0.
AC-6: exempt — the setup page is prose that a person reads (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `.claude/audit/.gitignore` in the consumer repo | decided (D-2) |
| S-2 | audit-toolkit hook line in both SECOND-SHIFT files | decided (D-6) |
| S-3 | "The audit log" in `docs/privacy.md` | decided (D-6) |
| S-4 | Ledger and Verify parts of `SETUP.md` | decided (D-5) |
| S-5 | Hook output when the file cannot be written | decided (D-4) |
| S-6 | Ledger row format | out-of-scope — the row does not change. |
| S-7 | The type-check hook line in both SECOND-SHIFT files | out-of-scope — #1310 and #1314 change it. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended. spec-reviewer: needs revision, 1 blocker and 3 warnings. D-2, D-6, D-7 and D-9 settle them. The operator was not present, so each choice is delegated. The probe found no guess-point and every criterion covered.

Split: not triggered. One hook, its selftest and four documentation files.

Explore: done. Read the hook, its selftest, `audit-history.sh`, the audit skill files, both SECOND-SHIFT files, `docs/privacy.md` and the README. #1310 and #1314 edit the same two SECOND-SHIFT files in the dev-pipeline section. The ticket that builds later re-reads both files on its base first. The probe ran the create-only write of D-3 in bash 3.2 on macOS: it creates the file, and it fails on a link with no target. Nobody ran it on Linux or with concurrent calls.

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
