# Decision record — #1686 The review gives each pull request a risk level

Receipt: v7

## Summary

The review judges a risk level for each pull request: `high`, `normal` or `low`, with a reason. The lane writes the level to the pull request as a `second-shift/risk` commit status and a `risk:*` label. The manual review does the same. review-lead is not part of this ticket. Nothing refuses a merge.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What happens to a high-risk pull request | The level is assigned and shown. Nothing refuses a merge. The level must be on the pull request before the merge. Ticket #1688 holds the refusal. | user-answered | intent |
| D-2 | Who decides the level | The review session judges the level from the diff and gives a reason. There is no list of always-high paths. There is no config key. | user-answered | intent |
| D-3 | The levels | Three levels: `high`, `normal` and `low`. Nothing in this ticket treats `low` differently from `normal`. | user-answered | intent |
| D-4 | Lowering a level | Nobody lowers a level. The effective level of a pull request is the higher of its `risk:*` label and the level of the current review. An agent never removes a label in favor of a lower one. A person sets high with the `risk:high` label. | user-answered | intent |
| D-5 | Where the level is kept | A `second-shift/risk` commit status on the reviewed head sha holds the level that this review judged. The status never shows a level taken from the label. Its description reads `<level> — review: <reason>`, cut to 140 characters. The full reason stays in the verdict comment. | user-answered | intent |
| D-6 | The state of the status | The state is `success` for every level. The lane reads every status but its own as CI. run: `grep -n 'select(.name != $c)' plugins/dev-pipeline/skills/run/run.sh` → 2181: only `second-shift/review` is dropped. From: F-7 | user-answered | intent |
| D-7 | The labels | One label per level: `risk:high`, `risk:normal`, `risk:low`. The writer adds the label of the effective level and removes a lower `risk:*` label. The writer creates a missing label first. The label shows the highest level so far. The status shows the level that the review judged at its head, which can be lower than the label. run: `gh label list --limit 100 --json name --jq '[.[]\|select(.name\|startswith("risk"))]\|length'` → 0. From: F-5, F-8 | user-answered | intent |
| D-8 | Which reviews write the level | The lane writes the level when it posts its review status, on an approve and on a needs-work. `/dev-pipeline:review` does the same. review-lead writes no level, under D-9. | user-answered | intent |
| D-9 | review-lead and the pull request | review-lead is out of this ticket. It states no level, writes no status and writes no label. | user-answered | intent |
| D-10 | What the reviewer is told | Risk is what a change can break and how hard it is to undo, not its size. `high`: the change touches something that gates, grants or checks (CI, hooks, permissions, the review's own rules). `high` also covers a contract that other code or consumers read, a release step, and data that is hard to restore. A change that weakens tests is `high`. `low`: the change cannot change behavior (docs, comments, wording). `normal`: everything else. | user-answered | intent |
| D-11 | The build session | The build session sets no level. It gets no new grant. | user-answered | intent |
| D-12 | How the level leaves a review | The review writes one line in `## Notes` of its verdict: `- risk: <level> — <reason>`. Inputs: `<level>` (required, one of `high`, `normal`, `low`), `<reason>` (required, one line). Outputs: the scheduler and the manual review read the level and the reason from the draft, and the line stays in the posted comment. Errors: a missing line, a second line or another level value gives no level, under D-14. The Notes word count leaves the line out, as it does for the other judgment lines. run: `grep -c -- '- departed: \|- decided: \|- dropped: ' plugins/dev-pipeline/skills/review/SKILL.md` → 3 | codebase-derived | fact |
| D-13 | The script that writes the level | One new script in `plugins/dev-pipeline/tools`, with a sibling selftest. The lane and `/dev-pipeline:review` call it. Inputs: `--repo <owner/name>` (optional), `<pr>` (required), `<sha>` (required), `<level>` (required), `<reason>` (required), env `GH` (optional, default `gh`). Outputs: the status on `<sha>`, the label on `<pr>`, and one stdout line with the effective level. Errors: exit 0 written. Exit 2 on a usage error or an unknown level, and nothing is written. Exit 3 when the labels of the pull request cannot be read, and nothing is written. Exit 3 when a write failed. Exit 3 puts the error of `gh` on stderr. run: `grep -c 'usage: .*\[--repo <owner/name>\]' plugins/dev-pipeline/tools/post-review-status.sh plugins/dev-pipeline/tools/minimize-verdicts.sh` → both files match | codebase-derived | fact |
| D-14 | A level that is not written | A review with no usable risk line writes no level and changes no label. The same holds when the script exits 3. The lane adds a status note that starts `risk:` and goes on. The manual review says so in its session output. The verdict and the review status do not change, under D-1. run: `grep -c 'status: NOT posted' plugins/dev-pipeline/skills/run/run.sh` → 2 | codebase-derived | fact |
| D-15 | The lane's CI read and the risk status | The CI read of the lane drops `second-shift/risk` as it drops `second-shift/review`. Without that, a repo with no CI checks reads as green CI. run: `grep -c 'if length == 0 then "none"' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) a merge script refuses a high-risk pull request, with a guard that keeps sessions on the script — a session's mistaken merge is stopped; (b) assign and show the level only — nothing is stopped, and the level must be there before the merge. The operator (user-answered) chose (b) because the level is wanted first. Operator: "new idea let's for now just assign risk level, do not block anything -- this means we need it pre-merge"
- D-2: (a) the reviewer judges, with no list — no config setting, and nothing for a consumer to set up; (b) a path list plus the reviewer — fixed cases are marked without judgment, and a config key is needed; (c) a path list only — predictable, and a risky change outside the list shows as normal. No new mechanism: (a). The operator (user-answered) chose (a) because the list needs a setting that nobody asked for. Operator: "who authorized this, what is the meaning of it?"
- D-3: (a) two levels, `high` and `normal` — one status value per behavior; (b) three levels with `low` — matches most products, and `low` has no behavior of its own yet. The operator (user-answered) chose (b), and chose that `low` is a value for later.
- D-4: (a) nobody lowers — a mistaken agent high costs one look by the operator; (b) a fresh review may lower an agent's high — fewer highs, and a session can clear a level that it should not; (c) a person lowers in GitHub — an agent on the same account can make the same write. The operator (user-answered) chose (a) because nothing has to tell a person's write from an agent's.
- D-5: (a) a commit status plus a label — the level is bound to a sha, and the reason is capped at 140 characters; (b) a line in the verdict header plus a label — the closed verdict grammar must change; (c) an own comment plus a label — one more comment per head; (d) a label only — no reason and no setter. No new mechanism: (d) — loses the reason, the setter and staleness. The operator (user-answered) chose (a) because it copies how the review status binds to a sha.
- D-5: (a) the status shows the level that this review judged, also when the label is higher — the status means this commit, and the label means the highest so far; (b) the status shows the higher level with a note — the two always agree, and the text can be cut at 140 characters. The operator (user-answered) chose (a).
- D-6: (a) always `success` — the lane and CI readers are untouched, and no red mark shows; (b) high is `failure` — a red mark, and the lane reads it as red CI; (c) high is `pending` — a yellow dot, and the lane reads CI as not finished. The operator (user-answered) chose (a) because it needs no change to the CI read of the lane.
- D-7: (a) the status always, and a label on high only — high shows in the list; (b) a label for every level — every reviewed pull request shows its level in the list, and the lane swaps the label when the level rises; (c) the status only — the list shows nothing. The operator (user-answered) chose (b).
- D-8: (a) the lane, after its review — ships with the plugin, and a pull request with no lane review gets no level; (b) a CI job on every push — every pull request gets a level, and each consumer installs a workflow; (c) both — two writers of one status. The operator (user-answered) chose (a) and added the manual review and review-lead. Operator: "1 + review-lead"
- D-9: (a) only when the operator says post — nothing appears on a colleague's pull request by itself; (b) always, at once — a label appears on every reviewed pull request; (c) in the report only — review-lead never writes the level. The operator (user-answered) first chose (a). The pending review of review-lead is private until it is submitted, and a status and a label are public at once. Asked about that, the operator took review-lead out. Operator: "drop the review-lead case for now -- no status label"
- D-10: (a) the rule plus a short list of what is high and what is low — two reviews of one pull request agree more often; (b) the rule only — the shortest prompt, and levels vary more. The operator (user-answered) chose (a).
- D-11: (a) the reviewer only — the build needs no new permission; (b) the build may raise its pull request to high — a new label grant and one more case to test. No new mechanism: (a). The operator (user-answered) chose (a) because the reviewer judges every pull request anyway.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-4 AC-5 AC-6 AC-7

AC-1: the writer posts `second-shift/risk` on the given head with the level, the setter and the reason, and a pull request with a hand-added `risk:high` label keeps `high` as its effective level
AC-4: a review level below the current label of the pull request leaves that label in place, and the status carries the level that the review judged
AC-5: a review of a new head posts a new status on that head, and no status is copied from the earlier head
AC-6: after a lane review round, the pull request carries the label of the effective level and the status with the reason
AC-7: the `- risk:` line of the lane review's draft reaches the status of the reviewed head with its reason

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `second-shift/risk` check line on the pull request | decided (D-5) |
| S-2 | The `risk:*` label in the pull request list | decided (D-7) |
| S-3 | The `- risk:` line in the verdict comment | contract (D-12) |
| S-4 | The command line of the level-writing script | contract (D-13) |
| S-5 | The risk line in review-lead's report | out-of-scope — the operator took review-lead out of this ticket. |
| S-6 | The lane's status note when no level is written | decided (D-14) |
| S-7 | A pull request that only a person labeled high | decided (D-4) |
| S-8 | A pull request with no review | out-of-scope — it carries no level, and nothing in this ticket reads the absence. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the body of #1624 as written. spec-reviewer: needs another pass, with 1 blocker and 8 warnings. The interview resolved the blocker as D-4. The operator's change of scope moved the merge-script warnings to #1688. The implementability probe ran once. Its 3 blocking guess-points became D-5, D-7 and D-9, and 3 more became D-13, D-14 and D-15.

Split: split #1624. One slice remains, #1686, after the operator folded #1687 into it. #1688 is parked outside the split. This receipt is for #1686.

Explore: done. Read run.sh's review status and CI read, the verdict checker, the review skill, review-lead's tool lookup, the config schema and the rulesets.

Fan-out: ran once for the #1624 split — 8 items touch this slice

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: shared with the #1624 split — slices #1686, #1687; supersedes the pre-split run on #1624
Lenses: merge-route-inventory opus 6 · merged-pr-replay opus 6 · level-lifecycle-state-walk opus 6 · adopt-versus-build opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 1 (D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | level-lifecycle-state-walk | A commit status is keyed to a sha, and the newest entry of a context is the effective one (`plugins/dev-pipeline/tools/post-review-status.sh:69`). | already-had | already had — D-5 |
| F-2 | level-lifecycle-state-walk | A label is keyed to the pull request, has no sha and holds no reason (`gh api repos/manoldonev/second-shift/issues/1673/events`). | already-had | already had — D-5 |
| F-3 | level-lifecycle-state-walk | A reader of posted verdict comments treats a minimized or edited comment as absent (`plugins/dev-pipeline/skills/run/run.sh:2337-2340`). | not material | not material — the level is read from the draft before it is posted |
| F-4 | level-lifecycle-state-walk | Rule 2 and AC-4, AC-5 of #1624 answer "an agent lowers an agent's high" in two ways (`gh issue view 1624 --json body`). | already-had | already had — D-4 |
| F-5 | level-lifecycle-state-walk | #1624 leaves undefined what a stale level shows and which of two levels on one head counts (`gh issue view 1624 --json body`). | new | became D-7 |
| F-6 | adopt-versus-build | Under a jira tracker every mechanism still acts on the GitHub pull request (`plugins/dev-pipeline/tools/tracker/jira/README.md:49-50`). | not material | not material — the status and the label are code-host writes under both trackers |
| F-7 | premortem | The lane's CI read ignores only `second-shift/review`, so a `failure` or `pending` risk status reads as CI (`plugins/dev-pipeline/skills/run/run.sh:2177-2190`). | new | became D-6 |
| F-8 | premortem | A repo onboarded before this ships has no `risk:high` label, so the label cannot be set (`gh label list --limit 100 --json name`). | new | became D-7 |

### Snapshot

    # Snapshot — the #1624 split (#1686, #1687), before the fan-out pool is read

    ## Facts held (ticket, code, spec-reviewer, the impact map)

    - No merge tooling exists. `git grep -n "gh pr merge"` finds only the tracked settings comment and one claim selftest.
    - Nothing records a risk level. `git grep -il "riskPaths\|risk-level"` finds no file.
    - The verdict comment has a closed grammar (`plugins/dev-pipeline/tools/verdict-check.sh`). It is not changed.
    - The lane's approval signal is the `second-shift/review` commit status on the reviewed sha. 27 of the last 30 merged PRs carry it.
    - The `main-protection` ruleset requires three CI checks and 0 approvals. It has no bypass actors. The repo allows only squash merges, and auto-merge is on.
    - `reviewers` and `tracker.labels` in the config schema set `additionalProperties: false`. `config-lint.sh` holds its own key allowlist.
    - The dev-pipeline plugin ships one PreToolUse Bash hook, with `if` matchers on `git commit` (`plugins/dev-pipeline/hooks/hooks.json`).
    - In the lane, the review session posts nothing. The scheduler joins and posts. The build session has no label grant.
    - Agents write as the operator's account.
    - Backtest on the last 60 merged PRs: the shipped path list of #1089 matches 17. With the additions of #1089 for this repo it matches 39.

    ## Decision register

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Who may lower a level | nobody. Agents only raise, and the operator merges a high PR in person (operator) |
    | D-2 | Where the level is kept | a `second-shift/risk` commit status on the head sha, and a `risk:high` label for a person's high (operator) |
    | D-3 | Ships where | in the dev-pipeline plugin, with the path list as a config key (operator) |
    | D-4 | Split | two sequential slices, #1686 then #1687 (operator) |
    | D-5 | The levels | open — the ticket recommends `high` and `normal` |
    | D-6 | The path list: key, shipped defaults, this repo's additions | open |
    | D-7 | Which commit the path list is read from, and whether a change to the list is high | open |
    | D-8 | When the path assessment runs and who posts the status | open |
    | D-9 | The merge script's contract: verdict and CI checks, head pin, merge method, exit codes | open |
    | D-10 | What keeps a session on the merge script | open |
    | D-11 | Where the operator sees the waiting PRs | open |
    | D-12 | #1687: how the review's level leaves the review session | open |
    | D-13 | #1687: how a build session raises the level | open |
    | D-14 | #1687: path list and review disagree | follows D-1: the higher one counts |

</details>
