# Decision record — #1396 The ledger lint does not check the Options weighed list, and never lints the record at the head

Receipt: v5

## Summary

`ledger-lint.sh --receipt` gains a check on the `Options weighed:` list, mandated from a new receipt version v6. The build writes a bullet for each row it adds or changes. The scheduler lints the full record at the pushed head before every review, sends a violation back to the build, and stops when the lint cannot run.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which rows owe an Options weighed bullet | Every `intent` row with provenance `user-answered` or `user-delegated` owes a `- D-n:` bullet. A decision bullet names at least two lettered options. A fact answer passes with `- D-n: fact question — <answer>` and no letters. Inputs: `--receipt` (required) and the receipt path (required). Outputs: exit 0 and `ledger-lint: OK` when clean. Errors: exit 1 with one `VIOLATION:` line naming the row for each missing or short bullet. Exit 2 on a usage error or a missing file. Departs from the ticket's Proposal 1: `ledger-lint.sh --receipt` fails when a row with kind `intent` and provenance `user-answered` or `user-delegated` has no `- D-n:` bullet, and when a bullet names fewer than two lettered options. | user-answered | intent |
| D-2 | Rows the build adds or changes | The build writes a `- D-n:` bullet naming the options it weighed for each row it adds. It replaces the bullet of each row it changes. One sentence says so in the build prompt (run.sh:1162), in dev-pipeline's build/SKILL.md and in the baseline's Departures. | user-answered | intent |
| D-3 | Records written before this ships | A new receipt version v6 mandates the check. Receipts below v6 are not checked. Both lockstep version tables gain `\| Options weighed \| v6 \|`. run: `grep -c '^- D-[0-9]*:' plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-fixtures/valid-receipt*.md` → 0 in each of the three fixtures. Departs from the ticket's Proposal 1: `ledger-lint.sh --receipt` fails when a row with kind `intent` and provenance `user-answered` or `user-delegated` has no `- D-n:` bullet. From: F-3, F-15 | user-answered | intent |
| D-4 | A head-lint violation | It is a `red_attempt` named `record lint`. The violations go to the next build. It spends one checks-red attempt. It ends the run only as `checks-red-spent`, like the other pre-review checks. | user-answered | intent |
| D-5 | A question with one viable option | A bullet with one lettered option and the words `only viable option` passes without the two-option count. cited (convention): plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md:21. Departs from the ticket's Proposal 1: and when a bullet names fewer than two lettered options. From: F-10, F-29 | user-answered | intent |
| D-6 | Rows answered in a ticket comment | `ticket-sourced` rows owe no bullet. The cited comment already shows the question and its options. cited (convention): plugins/intake-toolkit/skills/intake/interview.md:111. From: F-8 | user-answered | intent |
| D-7 | What the scheduler lints at the head | The full `ledger-lint.sh --receipt`, on the record at the pushed head. run.sh writes that record to a `$STATE` file first, because the lint refuses a process substitution. run: `bash plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh --receipt <(cat plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-fixtures/valid-receipt-v5.md)` → plan file not found: /dev/fd/11. From: F-2, F-20, F-23 | user-answered | intent |
| D-8 | A head lint that cannot run | Terminal `env-receipt-lint-unavailable`. run.sh resolves the lint on every path, `--resume` included. Inputs: the record at the pushed head, as a `$STATE` file. Outputs: rc 0 goes on to the review. Errors: rc 1 is D-4's red attempt. A missing lint, a lint that knows fewer receipt versions than the record, or any other rc ends the run with exit 2 and `terminal: env-receipt-lint-unavailable`. | user-answered | intent |
| D-9 | An acceptance-criteria block for the ticket | Added to the ticket body as AC-1 to AC-8, drafted from these rows. Proposal was rewritten to the chosen behavior. Departs from the ticket's Open list: Does the head lint gate, or does it feed the review as an input? Rows hydrated from an older receipt version: grandfathered by receipt version, or backfilled? | user-answered | intent |
| D-10 | What counts as a lettered option | A distinct lowercase `(a)`, `(b)` marker in the bullet. Text outside a marker is not counted. #1397's unlettered `No new mechanism:` clause is therefore not counted. run: `grep -h '^- D-[0-9]*: (a)' docs/plans/second-shift-1383-decisions.md \| head -1 \| grep -o '([a-e])' \| sort -u \| wc -l` → 3. From: F-5 | codebase-derived | fact |
| D-11 | Where a bullet sits | A `- D-n:` line under the `Options weighed:` list, inside the Decision Ledger section, under the table. cited (convention): plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md:71 | codebase-derived | fact |
| D-12 | The tests that change | ledger-lint-selftest.sh takes the lint cases, and its ll-rv7 asserts that `--receipt-version` prints 5. run-record-selftest.sh takes the head-lint cases. The fake builds in run-selftest-lib.sh that edit the head record must write rows and bullets the head lint accepts. That moves vc3 (run-verdict-selftest.sh) and pa4 (run-pause-selftest.sh), which use them. run: `grep -n 'build-pr-add-row)' plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → 244: appends a 4-cell row with no Kind. From: F-14, F-16, F-24 | codebase-derived | fact |
| D-13 | Plan-mode ledgers | Out of scope. The ExitPlanMode hook runs the lint without `--receipt`, and the Kind cell exists only in receipt mode. run: `grep -n 'LINT" "$target"' plugins/intake-toolkit/hooks/exitplan-ledger-gate.sh` → 78: if out=$("$LINT" "$target" 2>&1); then | codebase-derived | fact |
| D-14 | The two version tables | ledger-lint.sh and interviewing-baseline both carry the receipt-versions block, held equal by check-lockstep-pairs.sh. run: `grep -c 'LOCKSTEP-BEGIN receipt-versions' plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md` → 1 and 1 | codebase-derived | fact |
| D-15 | The baseline paragraph shared with #1397 | No hard dependency. #1397 edits the same Options weighed paragraph. It keeps the `- D-n:` prefix and the lettered form, and adds no lint check. The second PR to merge rebases the paragraph. run: `grep -c 'D-20' .claude/pipeline-state/1397-ledger.md` → 3: its row, its bullet and its intake-steps mention | codebase-derived | fact |
| D-16 | How AC-6 is proven | Exempt. It is a sentence in the build prompt, and a grep for it is a banned prose-presence guard. AC-7's head lint enforces what it asks. | user-answered | intent |
| D-17 | The head lint when the build deleted the record | The head lint does not run when the head carries no record. The verdict check ends the run `verdict-uncheckable`, as vc6 tests today. run: `grep -n 'fixture vc6' plugins/dev-pipeline/skills/run/run-verdict-selftest.sh` → 119: build-pr-rm-record, expect verdict-uncheckable | user-answered | intent |
| D-18 | Where in the round the head lint runs | In the NEED_CHECKS block, after `sync_to_remote` and before `run_checks`. Every head that is reviewed is linted, a moved head included. A red record costs no check time. | user-answered | intent |
| D-19 | Which bullets the two-option count judges | Only the bullets of rows that owe one. The first `- D-n:` bullet for a row is the one judged. Extra bullets and bullets of rows that owe none are not checked. | user-answered | intent |
| D-20 | Where the lint reads bullets | Column-0 `- D-n:` lines between the Decision Ledger heading and the next heading. A bullet elsewhere does not count. The `Options weighed:` line itself is not required. | user-answered | intent |
| D-21 | When a resumed run resolves the lint | At launch, before the claim, on both record paths. The version comes from the committed record when one exists, because `receipt_version` reads the receipt on disk. The head lint keeps only the leg for an rc other than 0 or 1. cited (convention): plugins/dev-pipeline/skills/run/run.sh:1844 | user-answered | intent |
| D-22 | The receipt templates | Both `Receipt:` template lines move to v6. The v5 bump changed the same two files. run: `git show --stat 6c6b99dd \| grep -cE 'intake/receipt.md\|interviewing-baseline/SKILL.md'` → 2 | codebase-derived | fact |
| D-23 | A head record that lowers its receipt version | The head lint compares the `Receipt:` version at the head with the record's version at the first commit. A lower one, a deleted line included, is a `record lint` red attempt like D-4, and its log names both versions and asks the build to restore the line. The lint does not run on that head. Added in build: the lint gates its checks on the version the record declares, so a build could lower it and switch the bullet check off, as the review found. | user-delegated | intent |
| D-24 | The tree the head lint resolves contract citations against | The worktree at the pushed head. run.sh sets `LEDGER_LINT_REPO_ROOT` to it, and the lint resolves a contract row's `cited` paths there instead of in the checkout that holds the record copy. Unset, the lint keeps its old root. Added in build: the D-7 copy sits under the main checkout, so a file the build adds and cites failed the lint, as the review found. | user-delegated | intent |

Options weighed:

- D-1: (a) Bullet always, facts self-mark — every human row visible, a fact answer says so, a mislabel stays visible; (b) the ticket's rule as written — smallest, but intake invents options for fact answers; (c) a new Kind for fact answers — exact, but changes the Kind enum across three plugins. The operator (user-answered) chose (a) because every row a human settled stays visible.
- D-2: (a) The build writes the bullet — one line per departure, the review sees what the build compared; (b) exempt build rows — no prompt change, departures stay without visible options. The operator (user-answered) chose (a) because the ticket names unlinted build rows as the problem.
- D-3: (a) New v6, grandfathered below — one table row, ll-rv7 moves to 6, in-flight v5 runs unchecked; (b) backfill existing records — options re-invented after the interview, in-flight runs break; (c) all versions, no backfill — env-receipt-invalid on almost every pending receipt. The operator (user-answered) chose (a) because the version table is the existing mechanism.
- D-4: (a) Gate via red_attempt — no review spent on a malformed record, one checks-red attempt per red; (b) feed the review — a review round spent on a mechanical fix; (c) note only — nothing acts on it. The operator (user-answered) chose (a) because it matches the other pre-review checks.
- D-5: (a) A confirm form with no count — one more accepted form, visible to the review; (b) always two letters — the baseline's confirm path goes, or intake invents a (b). The operator (user-answered) chose (a) because the row stays honest.
- D-6: (a) No bullet, the comment shows the options — no cost; (b) bullet them too — consistent, a little more lint. The operator (user-answered) chose (a) because the cited comment already carries the options.
- D-7: (a) The full --receipt lint — catches arity, Kind and Test-intent breakage, more ways to go red; (b) only the bullet check — a second lint entry point, Kind breakage stays unlinted. The operator (user-answered) chose (a) because it is one lint with one reader.
- D-8: (a) Terminal, like launch — an old toolkit on resume refuses with an update message; (b) skip with a note — the check silently skips where it matters. The operator (user-answered) chose (a) because a check that cannot run has not passed.
- D-9: (a) Add ACs drawn from the rows — turns on plan coverage, fails-without-change and the probe, one ticket edit; (b) no ACs, amend the text only — no per-criterion test proof. The operator (user-answered) chose (a) because it arms the scheduler's test proofs.
- D-16: (a) Exempt AC-6 — no banned guard, checked only by the review; (b) test it anyway — a prose-presence guard that breaks on rewording. The operator (user-answered) chose (a) because AC-7 enforces the behavior.
- D-17: (a) Skip the lint, vc6 stays — one branch, the existing terminal keeps the case; (b) a red attempt so the build restores — vc6 changes to a retry; (c) terminal lint-unavailable — the slug misnames the cause. The operator (user-answered) chose (a) because the tested terminal already owns it.
- D-18: (a) NEED_CHECKS, before the checks — every reviewed head linted, no check time on a red record; (b) after pr_conventions — a moved head goes unlinted; (c) NEED_CHECKS, after the smoke — checks run on a record about to go red. The operator (user-answered) chose (a) because every reviewed head is linted.
- D-19: (a) Owing rows, first bullet — the narrowest reading, a stale extra bullet unflagged; (b) owing rows, every bullet — an appended bullet goes red; (c) every bullet in the list — a valid note on a non-owing row fails. The operator (user-answered) chose (a) because the ticket names two checks only.
- D-20: (a) Inside the Decision Ledger section — one section-bounds reader; (b) anywhere in the file — an unindented bullet in another section counts; (c) only after `Options weighed:` — new strictness beyond the ticket. The operator (user-answered) chose (a) because it matches where the baseline puts the list.
- D-21: (a) At launch, before the claim — refuses before any paid session; (b) lazily at the head lint — a resumed run pays for a build first. The operator (user-answered) chose (a) because the launch block refuses before it claims.
- D-23: (a) A red attempt naming both versions — the build restores the line, one checks-red attempt; (b) terminal stop — a human is called for a fix the build can make; (c) lint at the first commit's version — a second version input to the lint. Chosen (user-delegated): (a) because a lowered version is the build's own edit, like any other head-lint violation.
- D-24: (a) An env root the scheduler sets to the worktree — one optional input, unset callers keep their root; (b) copy the record into the worktree — the git common dir still names the main checkout; (c) skip citation paths at the head — a missing file goes unchecked. Chosen (user-delegated): (a) because it is the smallest change that checks the head's own tree.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: a v6 receipt with a `user-answered` intent row and no `- D-n:` bullet fails `ledger-lint.sh --receipt` with a violation naming the row
AC-2: a v6 bullet with one lettered option and neither passing form fails, and a bullet with two lettered options plus an unlettered clause passes
AC-3: a v6 bullet `- D-n: fact question — <answer>` passes for its row with no lettered option
AC-4: a v6 bullet with one lettered option and the words `only viable option` passes
AC-5: `--receipt-version` prints 6, and a v6 receipt whose only unbulleted rows are `ticket-sourced` intent, `fact` and `open` rows passes
AC-6: exempt — a sentence in the build prompt; a grep for it is a banned prose-presence guard, and AC-7 enforces the behavior
AC-7: a run whose build pushes a record with an unbulleted user-delegated intent row at the head goes back to the build with the lint violations and spends one checks-red attempt, before any review (a run-record-selftest case)
AC-8: a `--resume` of a committed record with no resolvable lint, or a lint that knows fewer versions than the record, ends `terminal: env-receipt-lint-unavailable` (a run-record-selftest case)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `ledger-lint.sh --receipt` verdict and violation lines | contract (D-1) |
| S-2 | `ledger-lint.sh --receipt-version` output | decided (D-3) |
| S-3 | run.sh head-lint exit and terminal slug | contract (D-8) |
| S-4 | The build prompt's departure instruction | decided (D-2) |
| S-5 | The next build's findings on a head-lint red | decided (D-4) |
| S-6 | Baseline Options weighed paragraph and receipt.md | decided (D-1) |
| S-7 | Plan-mode ExitPlanMode ledger gate | out-of-scope — the hook lints without `--receipt`, and the ticket names `--receipt` only. |
| S-8 | Bullets written under #1397's rule | decided (D-10) |

## Checks

- `bash plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh`
- `bash plugins/dev-pipeline/skills/run/run-record-selftest.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: three blockers and six warnings, all closed by interview rows. The body was amended on the operator's yes: Proposal rewritten, AC-1 to AC-8 added. The implementability probe found six guess-points: five became D-17 to D-21, and one became the fact row D-22. Knowledge source: none declared.

Split: not triggered. No epic label. The lint rule and the head lint are one capability, and the head lint enforces the same rule.

Explore: done. Read ledger-lint.sh's receipt mode and version table, run.sh's launch lint, checks phase, red_attempt and build prompt, the baseline's Options weighed and Departures rules, and the committed records' bullet forms.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: corpus-calibration opus 6 · spec-vs-predicate opus 6 · cross-plugin-contract opus 6 · head-record-lifecycle opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 2 (D-5, D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | corpus-calibration | With `--receipt`, every v2–v5 committed record passes except 1374, and several v1 records fail (`docs/plans/*-decisions.md`). | not material | not material — a corpus baseline no row depends on |
| F-2 | corpus-calibration | The committed 1374 record fails the current lint, and the scheduler never re-lints a committed record (run.sh:1860-1863). | new | became D-7 |
| F-3 | corpus-calibration | Ungated, the rule fails most committed records and the three valid receipt fixtures (`ledger-lint-fixtures/valid-receipt*.md`). | new | became D-3 |
| F-4 | corpus-calibration | The receipt version does not mark the lettered form: v5 records exist both with and without letters (1367, 1383). | already-had | already had — D-3 |
| F-5 | corpus-calibration | Lettered bullets use lowercase `(a)` markers with 2 to 5 letters, and 377 of 378 bullets start `- D-n: ` (1383:36). | new | became D-10 |
| F-6 | corpus-calibration | Most unbulleted rows are build-added user-delegated intent rows (1374:40-43). | already-had | already had — D-2 |
| F-7 | spec-vs-predicate | A fact-question answer is user-answered intent, so the rule demands a bullet the baseline denies (SKILL.md:18, :71). | already-had | already had — D-1 |
| F-8 | spec-vs-predicate | A decision answered in a ticket comment is ticket-sourced intent, which the ticket's rule leaves out (interview.md:111-113). | new | became D-6 |
| F-9 | spec-vs-predicate | Build rows take user-delegated or user-answered and show no options (run.sh:1162, build/SKILL.md:49-51). | already-had | already had — D-2 |
| F-10 | spec-vs-predicate | The baseline allows a one-option confirmation question, which a two-option count fails (SKILL.md:21). | new | became D-5 |
| F-11 | spec-vs-predicate | The version table names only sections, so it cannot gate a list (ledger-lint.sh:147-158). | not material | not used — did not hold: `Fan-out (v5 form)` gates a form |
| F-12 | spec-vs-predicate | The lint has no Options weighed check, and run.sh lints only at launch (run.sh:1859-1864). | already-had | already had — D-7 |
| F-13 | cross-plugin-contract | Only run.sh and the ExitPlanMode hook call the lint, the hook without `--receipt` (exitplan-ledger-gate.sh:78). | already-had | already had — D-13 |
| F-14 | cross-plugin-contract | A v6 row moves ll-rv7, which asserts `--receipt-version` prints 5 (ledger-lint-selftest.sh:1234). | new | became D-12 |
| F-15 | cross-plugin-contract | Ungated, the fixtures and the shared run-selftest receipt turn red (run-selftest-lib.sh:363). | new | became D-3 |
| F-16 | cross-plugin-contract | Fake builds edit the head record with a 4-cell row and unbulleted intent rows (run-selftest-lib.sh:244-258). | new | became D-12 |
| F-17 | cross-plugin-contract | The rule keys on Kind and Provenance while the baseline keys on decision questions (SKILL.md:71). | already-had | already had — D-1 |
| F-18 | cross-plugin-contract | 40 of 76 records with human intent rows have no bullet, and 1022 writes options inline (1022:16). | not material | not material — pre-v6 records are grandfathered by D-3 |
| F-19 | cross-plugin-contract | The head record is RECORD_REL, written first by the scheduler and then only by the build (run.sh:289). | already-had | already had — D-7 |
| F-20 | head-record-lifecycle | 26 of 78 records fail today, 1374 on a build-relabeled D-14 row (1374 D-14). | new | became D-7 |
| F-21 | head-record-lifecycle | 74 of 82 build rows have no bullet, and no build text mentions Options weighed (run.sh, build/SKILL.md). | already-had | already had — D-2 |
| F-22 | head-record-lifecycle | The hook point is the NEED_CHECKS block, whose reds use red_attempt (run.sh:2137-2160). | already-had | already had — D-4 |
| F-23 | head-record-lifecycle | The lint refuses a process substitution, so the head record must be a file (ledger-lint.sh:178). | new | became D-7 |
| F-24 | head-record-lifecycle | run-record-selftest.sh holds the receipt-lint cases and is the place for head-lint cases (run-record-selftest.sh:3-4). | new | became D-12 |
| F-25 | premortem | Build rows are user-delegated and never put to the user, so a head lint demands bullets (run.sh:1162). | already-had | already had — D-2 |
| F-26 | premortem | Ungated, a queued receipt written before the change stops at launch (run.sh:1861-1863). | already-had | already had — D-3 |
| F-27 | premortem | 68 of 78 committed records and 107 of 136 local receipts miss a bullet somewhere (`docs/plans`, `.claude/pipeline-state`). | not material | not material — pre-v6 records are grandfathered by D-3 |
| F-28 | premortem | A head lint is the first lint ever applied to in-flight records an older intake wrote (run.sh:1841, :1848-1850). | already-had | already had — D-7 |
| F-29 | premortem | The two-option count rejects the baseline's single-option confirmation (SKILL.md:21, :30). | new | became D-5 |
| F-30 | premortem | No fixture models an older or build-added record, so selftests miss real-data failures (valid-receipt.md:28-29). | not material | not material — Test intent names those cases |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Which ledger rows the lint requires a bullet for, given that a user's answer to a fact question is also an intent/user-answered row | open — ask (recommend: every user-* intent row carries a bullet; a decision bullet has ≥2 lettered options; a fact-question bullet declares itself) |
    | D-2 | Build-added or build-changed rows (user-delegated, `Added in build:`/`Changed in build:`) under the head lint | open — ask (recommend: the build writes a bullet for the options it weighed; build prompt and baseline Departures say so) |
    | D-3 | Older receipts and in-flight records without lettered bullets | open — ask (recommend: new receipt version v6, grandfathered below it) |
    | D-4 | Head-lint red: gate via red_attempt, or input to the review | open — ask (recommend: red_attempt) |
    | D-5 | Head lint scope: the full --receipt lint, or only the new Options check | open — ask (recommend: the full lint) |
    | D-6 | Head lint cannot run (lint missing, too old for the record, rc 2) | open — ask (recommend: terminal env-receipt-lint-unavailable) |
    | D-7 | Where in the round the head lint runs | open — ask (recommend: after PR conventions, before run_checks) |
    | D-8 | Bullet checks beyond the ticket's two | open — ask (recommend: only the ticket's two) |
    | D-9 | What counts as a lettered option and where the bullet sits | fact: `(a)`, `(b)` markers per the baseline form line; `- D-n:` lines under `Options weighed:` in the Decision Ledger section |
    | D-10 | Plan-mode (non-receipt) ledgers | out of scope: the ticket names `--receipt` only; the Kind cell exists only in receipt mode |
    | D-11 | Lint version table must stay equal to the baseline's | fact: check-lockstep-pairs.sh holds the receipt-versions block equal in ledger-lint.sh and interviewing-baseline |

    Facts held:
    - "Options weighed" occurs nowhere in ledger-lint.sh.
    - run.sh lints only a receipt read from disk (run.sh:1850-1865); a committed record is not re-linted on purpose (run.sh:1847-1849); resolve_intake_lint is called only there (run.sh:1852).
    - red_attempt (run.sh:1969) spends CHECKS_RED (default max 3), hands the log to the next build; PR conventions, checks, plan coverage, fails-without-change and smoke all use it.
    - Build prompt (run.sh:1162) tells the build to set user-delegated on changed/added rows with `Changed in build:`/`Added in build:`; it says nothing about bullets.
    - v4 and v5 committed records (e.g. docs/plans/second-shift-1367-decisions.md, v5) have bullets with no lettered options; the lettered form shipped in #1368.
    - Fact-kind rows allow only codebase-derived|ticket-sourced (ledger-lint.sh:195), so a user-answered fact-question row is Kind intent.
    - Selftests: ledger-lint-selftest.sh; launch lint covered by run-record-selftest.sh and run-claim-selftest.sh.
    - spec-reviewer: three blockers (rule vs baseline mismatch on fact questions; build rows; legacy undecided), warnings on Q1 vs Proposal 2, head-lint placement/unavailability/resume, lint scope, bullet edge cases, no ACs, plan mode.
    - Peer #1397 relies on the `- D-n:` prefix and `(letter)` markers; it adds no lint check and no version bump.

</details>
