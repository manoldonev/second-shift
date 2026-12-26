# Decision record — #1760 Second-shift runs no hook on ordinary commands in a consumer's session

Receipt: v8

## Summary

`dev-pipeline` and `review-toolkit` stop shipping hooks. The type-check commit gate, the reviewer registry gate, the scope reviewer's tool guard and the review-context linters go, with their tests. Two lints about this repo's own files move to `scripts/` and lose the code for consumers. `doctor` gets two short checks. #1757 may merge while this builds. Find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The six items under "What goes" of the ticket go. The parts under "What stays" stay. | user-answered | intent |
| D-2 | What takes the place of the removed checks | Only the two `doctor` checks of D-3 and D-4. The orphan, shadow, unknown-remove and name-prefix rules of `check-reviewer-references.sh` end, also for this repo's own panel. No note stands where a part was. | user-delegated | intent |
| D-3 | The `doctor` check for added reviewers | A FAIL for each `reviewers.add` name with no `.claude/agents/<name>.md` in the repo. The message names the entry, the file and the fix. The name is taken as written, so a name with a plugin prefix fails too. It stands beside the other config checks and runs without `dev-pipeline`. | user-delegated | intent |
| D-4 | The `doctor` check for `qa-context.md` | A WARN for each H2 heading outside a code fence that is not one of the six that shakedown reads: Sources, Targets, Domain coverage, Run channels, Read-back, Test data. The message lists the six. The list stands in `doctor.sh`. Empty sections and the other two context files are no longer checked. | user-delegated | intent |
| D-5 | `.known-sections` and `section:` lines in a consumer repo | Nothing reads them any more, and a leftover file does no harm. A heading listed there gets the warning of D-4 when it is in `qa-context.md`. run: `bash plugins/second-shift/skills/doctor/tools/check-extensions.sh x` → "check-extensions: clean", exit 0, with a `.known-sections` file in the test repo `x` | codebase-derived | fact |
| D-6 | Tests for the two `doctor` checks | Two scenarios in `doctor-selftest.sh` replace the section scenarios. One has the six headings, an H3, a fenced H2 and one wrong H2, and expects exactly one warning and exit 0. The other adds two reviewers, one with a file, and expects one FAIL, for the other. | user-delegated | intent |
| D-7 | `doctor --report` | #1763 merges first and removes `--report` whole, with its "context coverage" block and its cases. This build removes only what is left of it: the review-toolkit lookup in `doctor-selftest.sh`, if nothing else uses it. | user-delegated | intent |
| D-8 | `check-model-tiers.sh` in `scripts/` | It takes one optional argument, the plugins folder, and defaults to this repo's `plugins/`. Hook mode, the consumer root, config, `tierMap`, `modelOverrides`, the search for design-toolkit and its skip rule all go. The table, inline-map and alphabet rules stay with their messages. It reads no stdin. | user-delegated | intent |
| D-9 | Its suite and fixtures | Both move to `scripts/`, the fixtures to `scripts/fixtures/model-tiers/`, which already has the shape of a plugins folder. The hook, worktree, cache, config and override cases go. Missing table, missing agent file and missing alphabet become plain command-line cases. The case on the real tree stays: it is what CI and the sweep rely on. | user-delegated | intent |
| D-10 | A trial of D-8 | The script shrinks and stays right. run: `bash scripts/check-model-tiers.sh </dev/null; wc -l scripts/check-model-tiers.sh` → exit 0 on the real tree and on the moved fixtures, 297 lines in place of 499 before the header is shortened | codebase-derived | fact |
| D-11 | `check-emit-deadline.sh` in `scripts/` | With no argument it reads `plugins/*/agents` of the repo that holds it. The search of siblings and caches and the `EMIT_DEADLINE_JQ` seam go. Folders as arguments, the enrolled names and all rules stay. In the suite, cases B6 to B12 go, except one: a copy outside any repo fails because it read no agent file. run: `bash iso/scripts/check-emit-deadline.sh` → "read no agent file from them", rc 1, for a trial copy alone in the folder `iso` | codebase-derived | fact |
| D-12 | Lockstep markers | Remove the markers `jvm-call-pattern` in `doctor.sh` and `monorepo-probe` in `config-lint-selftest.sh`, with the words about a second copy. Their code stays. `tier-alphabet-parse` and `sibling-plugin-root` keep two sites each. run: `bash scripts/check-lockstep-pairs.sh` → on the trial, only those two fail with "only ONE site" | codebase-derived | fact |
| D-13 | Onboard | For `qa-context.md` it runs `doctor.sh` of its own plugin in place of the lint, and fixes each line that names that file within the rules it has. It may still offer to rename a wrong heading. After the `review-context.md` scaffold it runs no lint: the scaffold itself refuses empty bodies. The scaffold no longer writes "Lint: …" into the file, and its comments lose the name. | user-delegated | intent |
| D-14 | Texts that a search for script names misses | `README.md` (step 2, "What this adds to your sessions"), the hook lines in `SECOND-SHIFT.md` (the template and this repo's copy), the sentence on `executeRead` and a hook in the scope reviewer, and the `git -C` sentence in `design-faithful`. Shakedown's own hooks and the plan-mode hook stay in these texts. | user-delegated | intent |
| D-15 | The commit rule in `design-faithful` | "Do not use `git -C`" goes with its reason. The rule for a denied commit stays, because a repo can have its own git hook. | user-delegated | intent |
| D-16 | `docs/extension-points.md` | The sections on the two scripts, the catalog paragraphs and the `.known-sections` text go. What a consumer needs on `modelOverrides` and `tierMap` stays, under a heading that names the keys. The section names in the templates stay, with one sentence: a reader looks for exactly these names. | user-delegated | intent |
| D-17 | Release text | The "Section catalog" item goes from `derive-release.sh`, `docs/releasing.md` and the comment in `release-pr.yml`. The assertion on it in `derive-release-selftest.sh` uses the "Plugin renames" item instead. | user-delegated | intent |
| D-18 | Leftovers of other tickets | `SEAM_SCRUB` in `run.sh` keeps its names: #1768 removes those without a reader. `check-review-context.sh` and `_effective-registry.sh` change only in comments. #1761 has removed `tools/install-topology-selftest.sh`. | user-delegated | intent |
| D-19 | The list of slow suites | #1761 merges first and turns `tools/selftest-suite-timings.tsv` into `tools/slow-suites.txt`, one path on each line. The lines of the two deleted suites go. The line of `check-model-tiers-selftest.sh` gets its new path, or goes when the suite takes less than ten seconds. The count is from before #1761. run: `grep -c "review-toolkit/scripts/check-" tools/selftest-suite-timings.tsv` → 3 | codebase-derived | fact |
| D-20 | Migration notes | In the v21.0.0 entry of `docs/migrations/README.md`: no hook runs at a commit any more, so add your own git hook if you want the type-check there. A missing agent file of an added reviewer shows in `doctor`. `.known-sections` can be deleted. The inventory in `.claude/SECOND-SHIFT.md` is out of date until it is copied again. In `v2-to-v3.md` the two bullets about commit hooks go. | user-delegated | intent |
| D-21 | PR title and trailer | `feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands`. Breaking, because a repo that relied on a commit gate must add its own. The other touched plugins do not break, so the scope leaves them out. The `Changelog:` trailer also says that the scope reviewer's Jira tools are limited only by the user's own permissions. | user-delegated | intent |
| D-22 | `.claude/second-shift/review-context.md` of this repo | The build does not edit it, because a lane build cannot change a file in a subfolder of `.claude/`. The calling session commits the edit by hand on the branch after the build's first push. It takes the two mentions of the deleted linter and catalog out of lines 4 and 36. Until then the file is no finding. No other file in such a folder needs a change. | user-delegated | intent |
| D-23 | The frozen files guard and fixture manifests | `scripts/check-frozen-files.sh` reads the manifest and the stamp of `plugins/<name>/` only. A `plugin.json` or `release` file deeper in a plugin, such as a test fixture, is not release-owned. A real plugin's version and stamp stay frozen. Added in build: the guard rejected this PR, because it took four deleted fixture manifests for plugin manifests. | user-delegated | intent |
| D-24 | Where the check of D-4 stands in `doctor` | Before the lockfile check, which ends `doctor` when no valid lockfile exists. So onboard hears of a wrong heading in a repo without a lockfile too. Added in build: the place after the lockfile check gave no result there. | user-delegated | intent |

Options weighed:

- D-1: (a) all six items — nothing of these two plugins runs on ordinary commands; (b) a part of them — the rest keeps running in each session. The operator (user-answered) chose (a) because the hooks caught next to nothing. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) only what the ticket names — a wrong name in the panel shows at review time, and `check-model-tiers.sh` still finds a table row without an agent file; (b) a new repo lint for the panel — code for a mistake that no record shows. The agent (user-delegated) chose (a) because the ticket allows no other replacement.
- D-3: (a) FAIL — the same level as an unknown extension file, and the old gate refused the commit; (b) WARN — `doctor` exits 0 although the reviewer can never start. The agent (user-delegated) chose (a) because the entry is broken until someone edits it.
- D-4: (a) unknown headings of `qa-context.md` only — the one place where content is lost in silence; (b) also empty sections and the other files — most of the deleted linter comes back. The agent (user-delegated) chose (a) because the ticket names these headings and nothing else.
- D-6: (a) two scenarios in the present suite — each fails without its check; (b) a new suite — a second harness for the same script. The agent (user-delegated) chose (a) because the repo extends a present suite first.
- D-7: (a) clean up what is left after #1763 — no lookup stays without a reader; (b) leave it — dead test code. The agent (user-delegated) chose (a) because this ticket removes the reader of that lookup.
- D-8: (a) a folder argument — one line, and the fixtures fit as they are; (b) keep the environment overrides — three variables for one test. The agent (user-delegated) chose (a) because it is less code.
- D-9: (a) drop the cases of removed code and keep one for each rule that stays — the suite gets much shorter; (b) port all cases — tests of code that is gone. The agent (user-delegated) chose (a) because tests go with the code they test.
- D-13: (a) run `doctor.sh` — it holds the one check that is left; (b) no check at all — a new `qa-context.md` with a wrong heading leaves onboarding unseen. The agent (user-delegated) chose (a) because it adds no code.
- D-14: (a) correct each text — people read it before they trust the plugins; (b) leave it for #1771 — it lists hooks that do not exist until then. The agent (user-delegated) chose (a) because this change makes the text false.
- D-15: (a) remove one sentence — its reason is gone; (b) remove the denied-commit rule too — a repo's own hook then has no instruction. The agent (user-delegated) chose (a) because #1755 keeps that rule.
- D-16: (a) keep the parts about config keys — a consumer sets them; (b) delete both sections whole — the only full text on override values goes. The agent (user-delegated) chose (a) because the keys stay.
- D-17: (a) assert another item of the same list — the case still proves that the list is there; (b) delete the assertion — nothing proves it. The agent (user-delegated) chose (a) because it is one word.
- D-18: (a) leave them — each has its own ticket; (b) clean them here — the same lines change twice. The agent (user-delegated) chose (a) because the diff is already wide.
- D-20: (a) one line for each effect — a consumer sees what ended; (b) only the title — the end of a commit gate goes unseen. The agent (user-delegated) chose (a) because a silent end of a gate is the one real loss.
- D-21: (a) `feat` with `!` for the two plugins — majors that #1755 already brings to this release; (b) `refactor` without `!` — a patch that ends a gate. The agent (user-delegated) chose (a) because CLAUDE.md asks for the honest verb.
- D-22: (a) the calling session commits it — the file is right before the merge; (b) leave it as it is — it names two files that are gone. The agent (user-delegated) chose (a) because the build cannot write there.
- D-23: (a) match one folder level in the guard — any change to a nested fixture passes, and real plugins stay frozen; (b) let only a deleted nested manifest pass — an edit of a fixture's version still fails, although no release writes it. The agent (user-delegated) chose (a) because the release script writes no nested file.
- D-24: (a) move the check above the lockfile exit — the same code in another place; (b) a separate script that onboard calls — a second entry point for one check. The agent (user-delegated) chose (a) because it adds no code.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-6 holds the tests of the two new checks, D-9 and D-11 those of the two moved lints, and the checks below cover the removed hooks.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A `git commit` in a consumer's session | decided (D-1) |
| S-2 | `doctor` on an added reviewer without a file | decided (D-3) |
| S-3 | `doctor` on a wrong `qa-context.md` heading | decided (D-4) |
| S-4 | `doctor --report` | decided (D-7) |
| S-5 | Onboard writing `qa-context.md` or `review-context.md` | decided (D-13) |
| S-6 | The two moved lints on the command line | decided (D-8) |
| S-7 | The inventory in `SECOND-SHIFT.md` and `README.md` | decided (D-14) |
| S-8 | The release checklist | decided (D-17) |
| S-9 | `check-review-context.sh` before `review-lead` dispatches | out-of-scope — the ticket keeps it as it is |

## Checks

- test ! -e plugins/dev-pipeline/hooks && test ! -e plugins/review-toolkit/hooks
- test -z "$(git grep -lE 'pre-commit-typecheck|check-reviewer-references|check-review-context-sections|scope-reviewer-tool-guard|section-catalog|known-sections|EMIT_DEADLINE_JQ|review-toolkit/scripts/check-(model-tiers|emit-deadline)' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations' ':!.claude/second-shift' ':!plugins/intake-toolkit/skills/plan-interview/tools/dup-scan-fixtures')"
- bash scripts/check-lockstep-pairs.sh
- bash scripts/check-dispatchers-and-readers.sh

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs one more pass, on two missed callers and on the shape of the two checks. Intake settled that with D-2 to D-5 and D-13 to D-17. No implementability-probe, because the ticket has no AC block.

Split: not split. Six removals with one goal, one approval and one PR. They fit one build session.

Explore: done. Searched for callers on main at `2f03eff5`, by script name and by wording. Did the deletions, both moves and the two `doctor` checks on a trial copy. The changed `doctor` suite was green there.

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
