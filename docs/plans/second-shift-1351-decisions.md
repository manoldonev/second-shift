# Decision record — #1351 The intake bot-wrapper recipe breaks when dev-pipeline is installed in several projects

Receipt: v6

## Summary

split.md's "Bot writes" recipe resolves dev-pipeline's install path from `claude plugin list --json` with no selection, so a machine with several dev-pipeline records gets several paths and every intake bot write fails. The fix makes the recipe pick the one record that loads at the main checkout: local, then project, then user. It also names the failure when no record or no gh-bot.sh is found, and presents the skipped writes. The resolver stays a prose jq one-liner in split.md, and receipt.md keeps pointing at it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which dev-pipeline record the recipe picks | The local-scope record whose projectPath is the main checkout, then the project-scope record there, then the user-scope record. Within a level the newest lastUpdated wins. The recipe prints at most one path. Departs from AC-1: it read "the project-scope record … Without one, it picks the user-scope record"; this adds local scope first and a tie-break. | user-answered | intent |
| D-2 | Whether a disabled record counts | A disabled record is never used. The recipe picks the record that wins by scope (D-1) first, and when that record has enabled false it prints no path, so the intake takes the no-record path of D-3. A disabled local or project record at the main checkout is an opt-out that shadows the lower scopes (docs/team-rollout.md, "Personal opt-out"), as doctor.sh:327-330 reads it: the lookup does not fall through to them. Departs from AC-1: It skips a record with `enabled: false`. Changed in build: the review showed that falling through past a disabled winning record returns an install that does not load, against AC-2. | user-delegated | intent |
| D-3 | No record, or no gh-bot.sh under the found path | The recipe checks for an empty install path before it runs find, and for an empty find result before any write. Either case names which lookup failed and makes no bot write. Each skipped write is printed as its exact gh command for the operator. The intake continues. | user-answered | intent |
| D-4 | Where the resolver lives | A corrected prose jq one-liner in split.md's "Bot writes" note. No new script and no selftest. | user-answered | intent |
| D-5 | Test for AC-1 | Exempt. The resolver is prose in split.md, and no test can prove it. Review checks the jq. | user-answered | intent |
| D-6 | Test for AC-2 | Exempt. The behavior is prose in split.md, and no test can prove it. Review checks it. | user-answered | intent |
| D-7 | Test for AC-3 | Exempt. It is a cross-reference in skill prose, and a grep over prose is a banned prose-presence guard. Review checks it. | user-answered | intent |
| D-8 | How the recipe gets the main checkout path | The parent of `git rev-parse --path-format=absolute --git-common-dir`, matched with jq `==` exactly against projectPath. That path is symlink-resolved, as projectPath is stored. A `cd … && pwd` form keeps /tmp and never matches /private/tmp. A prefix match would pick a sibling checkout such as second-shift-vnext. run: `cd /tmp/ss1351.x28Y/r && dirname "$(git rev-parse --path-format=absolute --git-common-dir)"; (cd "$(git rev-parse --git-common-dir)/.." && pwd)` → /private/tmp/ss1351.x28Y/r, then /tmp/ss1351.x28Y/r. From: F-9, F-10, F-16 | codebase-derived | fact |
| D-9 | Wording of the failure message | The prose must not contain the token `dev-pipeline:`. CI's rule-3 grep fails any toolkit file holding it. The id `dev-pipeline@second-shift` passes. run: `grep -n "dev-pipeline:" .github/workflows/ci.yml` → 122: `grep -rn 'dev-pipeline:'` over the four toolkits, exit 1 on a hit. From: F-21 | codebase-derived | fact |
| D-10 | The bot-disabled branch | Out of scope. On a repo with tracker.bot.enabled false, gh-bot.sh refuses every write; that gets its own ticket. This ticket changes no behavior for that case. run: `sed -n 136,141p plugins/dev-pipeline/tools/gh-bot.sh` → disabled: "writes should use plain gh", exit 1. From: F-18, F-30 | user-answered | intent |
| D-11 | How AC-3's one recipe holds | receipt.md's sizing step keeps pointing at split.md's "Bot writes" recipe and restates no jq. All four $GH_BOT_SH writes then use the corrected recipe. run: `grep -n 'GH_BOT_SH' plugins/intake-toolkit/skills/intake/*.md` → split.md:34,233,242,268 and receipt.md:324-325 only | codebase-derived | fact |
| D-12 | A skipped slice creation during a split | The session prints each `gh issue create` command and waits for the operator to paste back the slice numbers, as split.md's jira delta reads the operator's child keys. Then it goes on per slice. | user-answered | intent |

Options weighed:

- D-1: (a) local, then project, then user record at the main checkout, newest lastUpdated breaks a tie — a small departure from AC-1, touches only intake; (b) AC-1 as written, project record else user — a repo served only by a local record lands on the no-record path although dev-pipeline loads; (c) mirror design-faithful's jq as is — its local clause can pick another repo's local record. The operator chose (a) because it keeps the ticket's rule and covers the local case.
- D-2: (a) pick the winning record by scope, then print nothing when it is disabled, as doctor.sh:327-330 does — a local or project opt-out leaves intake on the no-record path, touches only intake; (b) drop disabled records before the scope ladder, as run.sh:547 does — a disabled local record falls through to the project install, and intake makes bot writes from a plugin that does not load; (c) ignore the field, as design-faithful does — intake may run a helper from an install the operator disabled; the build chose (a) because only it reports "no record loads" when the record that wins at the main checkout is disabled, which is what AC-2 asks.
- D-3: (a) present and continue — name the failed lookup, no bot write, print each skipped write as its gh command; (b) stop the intake at that write — on a late write the operator re-runs intake for a label; (c) fall back to plain gh — the write skips the bot identity. The operator chose (a) because the receipt still lints, no write is lost, and split.md's jira delta already presents writes.
- D-4: (a) prose one-liner, No new mechanism: split.md:30-33 already holds the recipe — loses any test guard against regression; (b) a resolver script with a selftest — guards regression but adds a file, a suite and two call sites. The operator chose (a) because it is the smallest mechanism that meets AC-1 to AC-3.
- D-5: (a) exempt — review checks the jq, the coverage check skips AC-1; (b) not exempt — the build must name a failing-first test, which reopens D-4. The operator chose (a) because the resolver is prose.
- D-6: (a) exempt — review checks it; (b) not exempt — a failing-first test reopens D-4. The operator chose (a) because the behavior is prose.
- D-7: (a) exempt — review checks it; (b) not exempt — a grep over prose is a banned prose-presence guard. The operator chose (a) because it is a cross-reference in prose.
- D-10: (a) out of scope, file a ticket — #1351 stays small, the bot-off branch gets its own record; (b) out of scope, no ticket — bot-off consumers keep failing every intake label write; (c) fold it in via `gh-bot.sh --status` — adds an unasked behavior. The operator chose (a) because it keeps this ticket to its record-picking ACs.
- D-12: (a) wait for the slice keys — the session waits for the pasted slice numbers, then goes on per slice; (b) stop after printing — the operator re-runs intake on the parent and the restart path picks the slices up. The operator chose (a) because it reuses the jira delta's shape and the slices still get their receipts.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — the resolver is prose in split.md; no test can prove it
AC-2: exempt — the no-record and no-wrapper behavior is prose in split.md; no test can prove it
AC-3: exempt — a cross-reference in skill prose; no test can prove it

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | split.md "Bot writes" recipe output, one install path | decided (D-1) |
| S-2 | Record filter on enabled | decided (D-2) |
| S-3 | Message when no record or no gh-bot.sh is found | decided (D-3) |
| S-4 | Skipped writes printed as gh commands | decided (D-3) |
| S-5 | Main checkout path the recipe matches | decided (D-8) |
| S-6 | receipt.md sizing step's pointer to the recipe | decided (D-11) |
| S-7 | Bot-disabled repos (tracker.bot.enabled false) | out-of-scope — the operator moved it to its own ticket (D-10). |
| S-8 | doctor, run.sh, onboard and design-faithful resolvers | out-of-scope — each already prints one record, and the ticket fixes intake's recipe only. |
| S-9 | docs/namespaces.md and docs/onboarding.md mentions of installPath | out-of-scope — they describe the mechanism and select nothing. |
| S-10 | A skipped slice creation during a split | decided (D-12) |

## Checks

- ! grep -rn --include=*.md --include=*.mjs --include=*.sh --include=*.json dev-pipeline: plugins/review-toolkit plugins/intake-toolkit plugins/design-toolkit plugins/audit-toolkit

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable, no blockers. Its warnings became D-1, D-2, D-3 and D-4. The implementability probe ran on the finished record. Its one guess-point became D-12.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read split.md, receipt.md, gh-bot.sh, the four existing record resolvers, the CI rule-3 grep and the live plugin list.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: prior-art-resolvers opus 6 · checkout-identity opus 6 · call-site-failure-walk opus 6 · verifiability-and-boundaries opus 6 · premortem opus 6
Tally: rows added 3 · snapshot claims overturned 0 · questions added 1 (D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | prior-art-resolvers | Four resolvers pick one record, and split.md:31-33 is the only one with no selection (`split.md:31-33`). | already-had | already had — D-1 |
| F-2 | prior-art-resolvers | The resolvers share one shape: a project record at the root, else the newest user or local record (`doctor.sh:102-105`). | already-had | already had — D-1 |
| F-3 | prior-art-resolvers | The resolvers key on different roots: toplevel, main checkout, or worktree then main (`design-faithful/SKILL.md:155-156`). | already-had | already had — D-1 |
| F-4 | prior-art-resolvers | Only run.sh filters on enabled, and enabled is true on every live record (`run.sh:547`). | already-had | already had — D-2 |
| F-5 | prior-art-resolvers | No prior resolver stops on no record; design-faithful and onboard fall back to a non-bot path (`design-faithful/SKILL.md:164-165`). | already-had | already had — D-3 |
| F-6 | prior-art-resolvers | split.md's filter prints 35 paths here, and the other filters print one (`claude plugin list --json`). | already-had | already had — D-1 |
| F-7 | checkout-identity | No record has projectPath equal to the main checkout, so the user record applies here (`claude plugin list --json`). | already-had | already had — D-1 |
| F-8 | checkout-identity | Neither enabled nor projectEnabled marks the record that loads at a repo (`claude plugin list --json` from four cwds). | already-had | already had — D-2 |
| F-9 | checkout-identity | `--show-toplevel` gives a worktree path; the absolute common dir's parent gives the main checkout (`git rev-parse`). | new | became D-8 |
| F-10 | checkout-identity | projectPath is stored symlink-resolved (/private/tmp), and `cd … && pwd` keeps /tmp (`git rev-parse`, `pwd -P`). | new | became D-8 |
| F-11 | checkout-identity | run.sh keeps a project record without requiring its projectPath to equal the root (`run.sh:547-548`). | not material | not used — did not hold: run.sh:547 keeps project records only when projectPath equals $root |
| F-12 | checkout-identity | AC-1 leaves local scope and the synced scope unsettled (`split.md:29-36`). | already-had | already had — D-1 |
| F-13 | call-site-failure-walk | Four $GH_BOT_SH write sites exist, and receipt.md points back to split.md (`receipt.md:324-325`). | already-had | already had — D-11 |
| F-14 | call-site-failure-walk | Many paths, no path or no gh-bot.sh all end in `bash ""`, exit 127, with no message (`split.md:31-33`). | already-had | already had — D-3 |
| F-15 | call-site-failure-walk | A failed sizing write shows only when run.sh stops for a missing model label (`receipt.md:320-335`). | already-had | already had — D-3 |
| F-16 | call-site-failure-walk | The projectPath match must be exact, because second-shift-vnext holds a record (`claude plugin list --json`). | new | became D-8 |
| F-17 | call-site-failure-walk | enabled goes false for a plugin disabled at user scope, as figma shows (`claude plugin list --json`). | already-had | already had — D-2 |
| F-18 | call-site-failure-walk | gh-bot.sh refuses every write on a bot-disabled repo, and split.md has no plain-gh branch (`gh-bot.sh:136-141`). | new | became D-10 |
| F-19 | verifiability-and-boundaries | Prose in a markdown file gets no CI test, and prose greps are banned (`writing-tests/SKILL.md:13-16`). | already-had | already had — D-4 |
| F-20 | verifiability-and-boundaries | A resolver script in intake-toolkit with a selftest has precedent (`scope-shadows.sh:61-62`). | already-had | already had — D-4 |
| F-21 | verifiability-and-boundaries | CI's rule-3 grep fails any toolkit file holding the token `dev-pipeline:` (`ci.yml:120-124`). | new | became D-9 |
| F-22 | verifiability-and-boundaries | A resolver in dev-pipeline or second-shift crosses rule 3 or the one-way arrow (`docs/namespaces.md:16-23`). | already-had | already had — D-4 |
| F-23 | verifiability-and-boundaries | run.sh's resolver is tested, and a LOCKSTEP pair could hold a toolkit copy identical (`run-record-selftest.sh:125-158`). | already-had | already had — D-4 |
| F-24 | verifiability-and-boundaries | AC-3's one recipe already exists as text, and the ticket's receipt.md line cite drifted (`receipt.md:324-325`). | already-had | already had — D-11 |
| F-25 | premortem | An empty path passed unquoted to find searches the cwd and can pick a wrong wrapper (`find $E -name gh-bot.sh`). | already-had | already had — D-3 |
| F-26 | premortem | A worktree session could pick a record that differs from the one that loads (`design-faithful/SKILL.md:150-158`). | already-had | already had — D-1 |
| F-27 | premortem | An enabled==true filter removes nothing on today's list (`claude plugin list --json`). | already-had | already had — D-2 |
| F-28 | premortem | A filter with no `sort_by(.lastUpdated)\|last` step can still print two paths (`doctor.sh:102-104`). | already-had | already had — D-1 |
| F-29 | premortem | Three resolvers with different precedence exist, and the ticket names none to mirror (`run.sh:547-548`). | already-had | already had — D-1 |
| F-30 | premortem | The bot-disabled path has no branch, and the receipt.md line cite is stale (`gh-bot.sh:136-141`). | new | became D-10 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Which record the recipe picks | open — ticket AC-1 says main-checkout project record, else user record. Gaps: local scope, worktree, tie-break inside a level |
    | D-2 | Whether a disabled record counts | open — run.sh:547 filters enabled==true; design-faithful, onboard, doctor do not |
    | D-3 | What happens with no record, or no gh-bot.sh under the found path | open — AC-2 says "says so, no bot write"; the action (present / stop / plain gh) is unstated |
    | D-4 | Where the resolver lives | open — prose jq in split.md (as design-faithful, onboard) or a script with a selftest |
    | D-5 | Test intent for AC-1..3 | open — depends on D-4; prose in a skill file has no CI test (prose-presence guards banned) |
    | F-1 | Records on this machine | 35 dev-pipeline records: 34 project, 1 user, 0 local; all enabled:true, projectEnabled:false |
    | F-2 | Record fields | enabled, id, installPath, installedAt, lastUpdated, projectEnabled, scope, version (projectPath on project records) |
    | F-3 | Bot writes using $GH_BOT_SH | split.md:233 slice create, :242 epic label, :268 escalation label; receipt.md:324-325 sizing |
    | F-4 | AC-3 pointer | receipt.md:322-324 already points at split.md's "Bot writes" recipe; no second copy of the jq |
    | F-5 | Other resolvers | run.sh:547 (enabled, project or user/local), doctor.sh:102, onboard SKILL.md:342, design-faithful SKILL.md:146-158 (worktree, main, newest user-or-local) |
    | F-6 | design-faithful's local clause | matches any local record, not only this repo's — local records carry projectPath (scope-shadows-selftest.sh:41-48) |
    | F-7 | Local vs project | local scope is the per-developer override over project (scope-shadows.sh header, docs/team-rollout.md) |
    | F-8 | gh-bot.sh passthrough | exits 1 on status disabled / unset-var / missing-file / not-executable, telling to use plain gh when disabled |
    | F-9 | Namespace rule | toolkits never hard-path into dev-pipeline (docs/namespaces.md rule 3, split.md:30-31) |
    | F-10 | spec-reviewer | no blockers; warnings: local scope, worktree vs main, tie-break, enabled, AC-2 action + missing wrapper, verification rung, name a reference resolver |
    | F-11 | Knowledge source | none declared — no .claude/second-shift/intake-context.md |

</details>
