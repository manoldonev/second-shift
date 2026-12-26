# Decision record — #1766 Intake: fewer receipt rules, one text of the contract, and no workflow for a single agent

Receipt: v8

## Summary

The receipt lint stops checking form that no script reads. `intake-review.mjs` goes, and intake starts its two agents with the Agent tool. The plan-mode hook no longer searches for a plan file. `interviewing-baseline` becomes the one text of the receipt contract, and the Product-Essence Brief goes. The build starts from a main that already holds #1755 to #1757 and #1760 to #1763. #1764 may merge while this builds. Find each place by its text, not by a line number. When an earlier ticket removed a place already, skip it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The five items under "What goes" go. `dup-scan.sh`, the fan-out with its lenses, the probe, and every rule on provenance, options and open regions stay. No new receipt version. | user-answered | intent |
| D-2 | What the lint still refuses in `## Fan-out` | A missing section. A section with no `F-n` row, no `Pool: empty` line, no skip and no `failed` line with a reason. A skip that does not name the operator. Unindented rows under `Snapshot`. In a section with no `Snapshot` sub-heading, unindented rows under any other sub-heading, and unindented `D-n`, `OR-n` or `S-n` rows before the first one. Every other check of the section goes: tally, links, tags, cells, and the `Lenses:`, `Refuter:` and `Snapshot` presence checks. Changed in build: without the heading check, a snapshot under another title was read as decisions of the receipt. | user-delegated | intent |
| D-3 | What the lint still refuses in `## Intake steps` | A missing section from v2. A step key with no line of the form `Key: outcome`, where the outcome is neither empty nor a single dash. A `Fan-out:` step line whose skip does not name the operator. Order, duplicates, bullets and sub-headings have no check of their own. Changed in build: the first form refused an outcome such as `✓`, which passes today. | user-delegated | intent |
| D-4 | The `Fan-out (v5 form)` row of the version table | It goes from both copies, because nothing reads it after D-2. The highest version stays 8. run: `ledger-lint.sh --receipt-version and check-lockstep-pairs.sh on the trial without the row` → 8, and 20 anchors, 0 failed | codebase-derived | fact |
| D-5 | Receipts that exist already | Each one that passes today passes after the change. run: `old and new lint with /bin/bash on 454 present receipts and records` → 258 pass both, 0 pass only the old one | codebase-derived | fact |
| D-6 | Rules that must keep biting | They hold. run: `trial lint on four broken copies of a real v8 receipt` → each refused with its message: no ledger rows, a delegated bullet that turns down the plain option, a decided surface that cites a row under pause-and-ask, a skip by the session | codebase-derived | fact |
| D-7 | A helper that must not go with the link checks | `row_index` stays, because the check of exempt, holds and unchecked lines calls it. `from_ids`, `link_of`, `check_fanout_links`, `check_fanout_tally` and their patterns go. run: `grep -c 'row_index "$d"' ledger-lint.sh on the trial` → 1, in `check_exemption_row` | codebase-derived | fact |
| D-8 | The command line of `ledger-lint.sh` | It does not change. Inputs: a path (required), `--receipt` (optional), `--receipt-version` or `--help` alone. Outputs: the count lines and `ledger-lint: OK`, or the version number, or the header. Errors: exit 1 with one line per violation on stderr. Exit 2 for a usage or read error. | user-delegated | intent |
| D-9 | The header of `ledger-lint.sh` | About 13 lines: what it checks, a pointer to `interviewing-baseline`, usage, the variables `SECOND_SHIFT_CONFIG` and `LEDGER_LINT_REPO_ROOT`, and the exit codes. `--help` still prints it. A rule that only the old header states moves to `interviewing-baseline`. The marked version table in the code stays. | user-delegated | intent |
| D-10 | What goes from `receipt.md` | Only text that `interviewing-baseline` also holds, about 65 lines net on the trial. One sentence points there. The gates, the template, the writing style, the choice of checks, the design-frame steps, the slice forms, the Java paragraph and "A test that no runner takes" stay. | user-delegated | intent |
| D-11 | The writing instructions for tally, links, tags and steps | They stay in `interviewing-baseline`, `explore.md` and `interview.md`. Only the sentences that say the lint checks them go, with the paragraph on receipts below v5. The baseline says in one sentence what the lint does not check. | user-delegated | intent |
| D-12 | How intake starts the two agents | `requirements.md` and `split.md` name `Task`, as they do today for a session without the Workflow tool. The staging block, its arguments and both `budgetExhausted` sentences go. The present rules for an agent that fails stay as they are. | user-delegated | intent |
| D-13 | Model settings for these two agents | `reviewers.modelOverrides` and `tierMap` no longer reach `spec-reviewer` and `codebase-explorer`. They run on the model in their agent file. The example in `model-tiering.md` names another reviewer. The migration notes and the trailer say it. | user-delegated | intent |
| D-14 | The two agent files | The section "Structured Output (intake Workflow)" goes from both. The last paragraph of `spec-reviewer.md`, on turn 10, stays: `check-emit-deadline.sh` asks for it. run: `check-emit-deadline.sh on the trial` → clean, 10 linted agents | codebase-derived | fact |
| D-15 | Other places that name `intake-review.mjs` | In `code-review.mjs` the `progressive-emit` markers go and the constant stays. The file leaves the loop, header, fixture and suite of `check-model-tiers.sh`, and `PARSE_CARRIERS` in `text-contract-selftest.sh`. Case A of the shim suite loses its entry. `doctor.sh` and its suite lose it when #1765 left it there. | user-delegated | intent |
| D-16 | The comparison of `validateShape` | It goes from `text-contract-selftest.sh`, with `VALIDATE_CARRIERS`, because one copy is left. The extraction and the behavior cases stay. | user-delegated | intent |
| D-17 | Texts that name `intake-review.mjs` | `docs/namespaces.md`, `model-tiering.md`, `reviewer-baseline`, and the comments in `check-emit-deadline.sh` and `intake-fanout.mjs` lose it. `docs/testing.md` changes only where a sentence is no longer true. | user-delegated | intent |
| D-18 | The hook at the end of plan mode | It lints `tool_input.plan`, else the file in `tool_input.planFilePath`. With neither it warns and exits 0. The search, `resolve_plans_dir` and `block_scan_error` go, with their part of the header. | user-answered | intent |
| D-19 | Whether Claude Code hands over the plan | Yes. run: `read of the recorded ExitPlanMode calls on this machine, Claude Code 2.1.353` → both carry `plan` and `planFilePath`, and the hook logged "OK (payload tool_input.plan)" | codebase-derived | fact |
| D-20 | What replaces Step 1 of Split | Two sentences, for every ticket that reaches Split. Each technical claim in an epic is a hypothesis to check against the code. The `AC-n` ids and the `## Post-merge checks` section are carried over word for word. | user-answered | intent |
| D-21 | Other places that name the brief | They lose it: `intake/SKILL.md`, `explore.md`, `interview.md`, the later steps of `split.md`, the author profile in `requirements.md`, two places in `interviewing-baseline`, `plan-interview` and `plan-reviewer.md`. The quarantine tags and derived ids go too. A slice body still carries guardrails that the operator stated. | user-delegated | intent |
| D-22 | Tests of the lint | The cases of the removed checks go: `ll-fo5`, `fo6`, `fo7`, `fo10`, `fo11`, all of `ll-f5`, and in the step cases order, duplicates, bullets and the sub-heading. The kept rules keep a case each. `valid-receipt-v5.md` goes, because no case reads it any more. run: `ledger-lint-selftest.sh on the trial` → 338 passed, 0 failed | codebase-derived | fact |
| D-23 | Tests of the hook | The cases of the search go. `t2c` expects the warning and exit 0 for a payload with no plan and no readable file. run: `exitplan-ledger-gate-selftest.sh on the trial` → 14 passed, 0 failed | codebase-derived | fact |
| D-24 | Size and stop | The trial removes about 1,600 lines and adds about 95. The build adds no new script, check or helper file. When a replacement needs more than this record names, the build stops and says so. | user-delegated | intent |
| D-25 | PR title and trailer | `chore(intake-toolkit,review-toolkit): fewer receipt rules, one text of the contract, and no workflow for a single agent`. No `!` and no `BREAKING CHANGE:` line. The `Changelog:` trailer has a `Migration:` line with D-13, and says to update all second-shift plugins together. | user-delegated | intent |
| D-26 | Migration note | One bullet in the v21.0.0 entry of `docs/migrations/README.md`, with the text of D-13. It goes before the first bullet of its list, because #1764 adds a bullet at the end at the same time. The bullet names the loss: the two settings do not reach the agents that intake starts with `Task`. Changed in build: the operator asked for this on the PR in place of "Nothing must be done". | user-delegated | intent |

Options weighed:

- D-1: (a) all five items — the lint, the script and two copies of the contract shrink; (b) a part of them — the rest keeps its upkeep. The operator (user-answered) chose (a) because they approved the plan with two exceptions, and one of them is the duplicate scan. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) only the refusals that the ticket lists after "It still refuses", with an empty section counted as missing, and the snapshot rows found also when the `Snapshot` heading is missing — a wrong tag or an empty cell passes; (b) keep the checks of tags, cells and `Lenses:` too — about 50 lines for form that no script reads; (c) look for snapshot rows only under a heading titled `Snapshot` — a snapshot under another title binds the build; (d) refuse a table under every sub-heading, also beside a `Snapshot` — a receipt that passes today can fail. The build chose (a) because the ticket keeps the refusal of unindented snapshot rows and lets each receipt that passes today pass.
- D-3: (a) each step still needs its line, with the outcomes that pass today — a step that nobody ran shows; (b) only the section must be there — six of seven steps can be missing unseen; (c) keep the bullet and duplicate checks — more form that no script reads; (d) an outcome needs a letter or a digit — a receipt with `✓` stops passing. The build chose (a) because the ticket removes the order, not the steps, and a receipt that passes today passes.
- D-8: (a) no change — `run.sh` and the hook call it as before; (b) a new flag for the dropped checks — nobody asked for it. The agent (user-delegated) chose (a) because the ticket removes checks only.
- D-9: (a) a short header with the two variables — `--help` stays useful; (b) no header — `--help` prints nothing. The agent (user-delegated) chose (a) because no other text names `LEDGER_LINT_REPO_ROOT`.
- D-10: (a) cut only what is in both files — no instruction is lost; (b) cut to about 25 lines — the Java and no-runner paragraphs would go, and no other file has them. The agent (user-delegated) chose (a) because the ticket names only the repeated grammar.
- D-11: (a) keep the instructions — new receipts also pass an older installed lint; (b) remove them — an older lint refuses a new v8 receipt. The agent (user-delegated) chose (a) because the ticket removes the lint's checks and allows no new version.
- D-12: (a) the present text for `Task` — a dead `spec-reviewer` stops intake and asks, as today without the Workflow tool; (b) add a rule to start it once more — new text that the ticket does not name. The agent (user-delegated) chose (a) because the ticket says "as it does already".
- D-13: (a) the setting ends for these two agents — a repo that set it gets the agent file's model; (b) the stage reads the config and passes a model — a replacement that the ticket does not name. The agent (user-delegated) chose (a) because the ticket allows no such replacement.
- D-15: (a) remove each mention with the script — the checks stay green; (b) leave a stub file — a tombstone. The agent (user-delegated) chose (a) because the ticket wants no tombstones.
- D-16: (a) remove the comparison — it would compare a text with itself; (b) keep it with one name — a check that cannot fail. The agent (user-delegated) chose (a) because it guards nothing.
- D-17: (a) correct only false sentences — #1771 rewrites the docs later; (b) rewrite the sections — work that is done twice. The agent (user-delegated) chose (a) because it is the smaller change.
- D-18: (a) payload only, else warn and allow — a plan that is not in the payload passes unchecked; (b) keep the search — 80 lines that guess by file birth time. The operator (user-answered) chose (a) because it is item 3 of the approved ticket.
- D-20: (a) two sentences — no brief file and no tags; (b) keep the step — 34 lines that most intakes skip. The operator (user-answered) chose (a) because it is item 5 of the approved ticket.
- D-21: (a) remove every reader — no text points at a file that nobody writes; (b) keep the optional input of `plan-reviewer` — it asks for a file that no longer exists. The agent (user-delegated) chose (a) because tests and texts go with what they describe.
- D-24: (a) a stop rule — the change stays a removal; (b) no rule — new machinery can grow in review rounds. The agent (user-delegated) chose (a) because the epic is about fewer lines.
- D-25: (a) `chore`, not breaking — no config, receipt or run that works today is refused; (b) a breaking title — a major for a model setting of two agents. The agent (user-delegated) chose (a) because no consumer must act.
- D-26: (a) one bullet that names the loss — a repo that set the override learns why the model changed; (b) the trailer alone — easy to miss in a major release; (c) one bullet with "Nothing must be done" — a repo without that model class expects no effect. The build chose (a) because the operator asked for it on the PR.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. `ledger-lint-selftest.sh` proves both of its points, on its present fixtures. D-5 is the proof on real receipts.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `ledger-lint.sh` command line | contract (D-8) |
| S-2 | The lint's messages on Fan-out and Intake steps | decided (D-2, D-3) |
| S-3 | The hook's warning when the payload has no plan | decided (D-18) |
| S-4 | The receipt that intake writes | decided (D-11) |
| S-5 | How intake starts its two agents | decided (D-12) |
| S-6 | `reviewers.modelOverrides` for these agents | decided (D-13) |
| S-7 | An old `<issue>-brief.md` file | out-of-scope — nothing reads it any more, and it does no harm |

## Checks

- test -z "$(git grep -lE 'intake-review[.]mjs|INTAKE_MODEL|Product-Essence|-brief[.]md|newermB|block_scan_error|check_fanout_|Fan-out [(]v5 form[)]' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations')"
- bash scripts/check-lockstep-pairs.sh

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with no blocker and 7 warnings. D-2, D-3 and D-9 to D-21 settle them. No implementability-probe, because the ticket has no AC block.

Split: not split. Five removals in one area with one approval, and they fit one build session.

Explore: done. Searched for callers on main at `2bb588a8`. Made the changes to the lint, the hook, the script and the stage files on a trial copy. The suites of the lint, the hook, the shim and the text contract were green there.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
