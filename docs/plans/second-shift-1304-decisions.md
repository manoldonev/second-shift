# Decision record — #1304 namespaces.md says the toolkits never reference dev-pipeline; three resolve it at runtime

Receipt: v6

## Summary

Rule 3 of `docs/namespaces.md` says that the toolkits never reference dev-pipeline. Three toolkits find dev-pipeline's install at runtime and run its tools. The ticket corrects the rule and lists the three uses. It also states in `docs/onboarding.md` what a review-only install loses. No script, workflow or plugin file changes.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Correct the rule, or move the plain review out of dev-pipeline | Correct the rule. Rule 3 sanctions runtime resolution of dev-pipeline's install. The scripts stay where they are. This is the ticket's recommended option, and epic #1448 states the same. | user-delegated | intent |
| D-2 | What the corrected rule still forbids | A toolkit never uses the `dev-pipeline:` namespace. Toolkit content outside `scripts/` and `evals/` never hard-codes where dev-pipeline is. A toolkit may find the install at runtime and then run its tools by their known names. It must still work without dev-pipeline. The "one-directional" lead of the rule allows for this exception. | user-delegated | intent |
| D-3 | Which toolkit files find dev-pipeline at runtime | Three do the search: `plain-review-tools.sh`, `split.md` and `design-faithful/SKILL.md`. `review-lead` and `post-pending-review.sh` call the first one. The agent file `design-faithful.md` points at the skill. `audit-toolkit` has none. run: `grep -rlE 'plain-review-tools.sh\|DEV_PIPELINE_ROOT' plugins/{review,intake,design,audit}-toolkit --include='*.md' --include='*.sh' --include='*.mjs' --exclude-dir=evals \| grep -v selftest` → the three files, `review-lead/SKILL.md` and `post-pending-review.sh` | codebase-derived | fact |
| D-4 | How each one finds dev-pipeline | `plain-review-tools.sh` searches the marketplace repo and then the plugin cache, and takes the highest version. It does not read whether the plugin is enabled. The other two read `installPath` from `claude plugin list --json`. Only `split.md` keeps to enabled records. For all three, an install without the needed tool counts as absent. run: `grep -c 'claude plugin list\|enabled' plugins/review-toolkit/scripts/plain-review-tools.sh` → 0; `grep -c '.enabled == true' plugins/intake-toolkit/skills/intake/split.md plugins/design-toolkit/skills/design-faithful/SKILL.md` → 1 and 0 | codebase-derived | fact |
| D-5 | What `review-lead` loses without dev-pipeline | The blind review, the format check and the offer of a pending review. The report ends with a `## Notes` line about the first. A `Format not checked:` line stands above it. In a copy that holds review-toolkit alone, the search fails. run: `bash plugins/review-toolkit/scripts/plain-review-tools.sh` → exit 1, "the dev-pipeline plugin is not installed"; `grep -c 'Format not checked: <why>' plugins/review-toolkit/skills/review-lead/SKILL.md` → 1, followed by "offer no post" | codebase-derived | fact |
| D-6 | What the other two lose without dev-pipeline | `split.md` makes no bot write and prints each `gh` command for the operator. `design-faithful` makes a plain `git commit`. run: `grep -c 'as its exact .gh. command' plugins/intake-toolkit/skills/intake/split.md` → 1; `grep -c 'When dev-pipeline is not installed' plugins/design-toolkit/skills/design-faithful/SKILL.md` → 1 | codebase-derived | fact |
| D-7 | When the review-only loss applies | When the plugin cache holds no dev-pipeline. A copy in the cache that is turned off for the repo still runs the blind review (D-4). A clone of the marketplace does not count, because the installed script does not search it. `docs/onboarding.md` says both. | user-delegated | intent |
| D-8 | Whether the CI greps for rule 3 change | No. They refuse the namespace and the hard-coded locations that rule 3 names, and the corrected rule still forbids both. `ci.yml` is not edited. | user-delegated | intent |
| D-9 | What the CI greps do on the three uses today | They pass. Both were run over the four toolkits with the options of `ci.yml`. run: `grep -rn 'dev-pipeline:' plugins/*-toolkit` → no output; `grep -rnE 'dev-pipeline/(workflows\|model-tiering)\|\.\./dev-pipeline/' plugins/*-toolkit` → no output | codebase-derived | fact |
| D-10 | The list of arrows between toolkits | Not changed and not re-checked here. The operator can file it apart. `intake/requirements.md` runs two design-toolkit skills, and no listed arrow covers that. The PR body names it as left over. | user-delegated | intent |
| D-13 | The pending review of `frame-compare` | It needs dev-pipeline too, because it posts through `post-pending-review.sh`, which posts nothing without `verdict-check.sh`. It is not a fourth search. The rule names it in that script's entry. run: `grep -c 'has no verdict-check.sh; nothing posted' plugins/review-toolkit/scripts/post-pending-review.sh` → 1 | codebase-derived | fact |
| D-11 | How the ticket is proven | Every AC is exempt from a test, because each is documentation text. The repo forbids a test that greps for prose. The review reads the diff against the code. The build adds no guard and no selftest. | user-delegated | intent |
| D-12 | Order with #1203 | None. #1203 edits other lines of the same docs, and no build has claimed it. The ticket's "sequence after it" is removed. | user-delegated | intent |

Options weighed:

- D-1: (a) correct the rule — two docs change, and review-toolkit keeps a runtime need for dev-pipeline; (b) move the plain review out of dev-pipeline — a review-only install gets the blind review, but `run.sh`, its suites and three scripts move or gain a copy. The agent chose (a) because the ticket recommends it and the epic decided it.
- D-2: (a) forbid the namespace and hard-coded locations in content, and allow an optional runtime search — it matches the code and the CI greps; (b) allow only the three named files — stricter, but no check enforces it and each new use needs a rule change. The agent chose (a) because it states the property that matters, and the list still names today's uses.
- D-7: (a) say that the plugin cache holds no copy, and that a cached copy is used — true for the path search, at the cost of one more sentence; (b) say "not installed or turned off" — shorter, but false for a copy that is only turned off. The agent chose (a) because (b) is wrong.
- D-8: (a) No new mechanism: keep both greps — nothing to maintain, and a new runtime use is not caught by CI; (b) add a list of allowed runtime uses to the grep — it catches a new use, but it needs an edit for each harmless mention. The agent chose (a) because the rule allows a runtime use, so there is nothing to catch.
- D-10: (a) leave the list alone and name the gap — the change stays with the dev-pipeline claim; (b) add the missing arrow — the list is complete, but it sanctions a dependency that nobody decided on. The agent chose (a) because a new sanction is the operator's call.
- D-11: (a) exempt all — honest, and only the review checks the text; (b) a script that greps the docs — it passes the harness check, but the repo forbids it and it proves nothing about truth. The agent chose (a) because no test can prove prose.
- D-12: (a) no order — both can go now, with a small chance of a text conflict; (b) wait for #1203 — no conflict, but the false rule stays until then. The agent chose (a) because the lines differ.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — it is documentation text; no test can prove it (D-11)
AC-2: exempt — it is documentation text; no test can prove it (D-11)
AC-3: exempt — it is documentation text; no test can prove it (D-11)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Rule 3 of `docs/namespaces.md` | decided (D-2) |
| S-2 | The review-only paragraph of `docs/onboarding.md` | decided (D-7) |
| S-3 | The support boundary in the consumer template `SECOND-SHIFT.md` | out-of-scope — it says that review-only is community-supported, which stays true. |
| S-4 | The error text of the CI step | out-of-scope — the greps do not change (D-8). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket, amended by this intake. It gained AC-1 to AC-3, and its stale claims were corrected. spec-reviewer: no blocker. Its three warnings and one note are closed in the ticket text, D-2, D-4 and D-13. implementability-probe: one round, no blocking guess-point, all three ACs covered. The code answered its two guess-points, now in D-4 and D-7.

Split: not triggered. One deliverable, in two docs.

Explore: done. Read rule 3, the CI step, the three resolvers and their callers, the review-only paragraph, the consumer template, the open PRs, #1203 and epic #1448. Searched the four toolkits for other uses.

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
