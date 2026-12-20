# Decision record — #1462 The review reads installed library source and sibling checkouts when the change relies on them

Receipt: v6

## Summary

The lane review session, `/dev-pipeline:review` and review-lead's lead pass gain one shared rule. When a diff calls into a dependency the repo does not own, the review reads that dependency's installed source, or a sibling repo's default branch. A defect found that way is an ordinary finding. A starting finding the source refutes is dropped with the installed line cited. A source that cannot be read gets one Notes line. The blind sessions, library-conformance and the replay kit do not change.

Open regions: OR-1, the wording of the not-read Notes line (default given below).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the rule lives | One LOCKSTEP block, held by `scripts/check-lockstep-pairs.sh`, in three places: `run.sh` `review_prompt`, `review/SKILL.md`, and `lead-pass-checklist.md` "Grounding". No new skill. library-conformance stays unchanged. | user-answered | intent |
| D-2 | What triggers a read | Each diff line that adds or changes a call into a dependency the repo does not own: an installed package, a host-shell-served module, or a sibling repo's API. Also each claim or starting finding that turns on its behavior. Reads are batched. Each file is opened once. An unread file at the deadline is a named gap. | user-answered | intent |
| D-3 | What the read produces, and its severity | A dependency-use defect is a finding at the usual severity rules: a break is a `[blocker]`. A starting finding the source refutes is dropped, and its dropped line cites the installed `path:line`. A claim without that line is `unable to verify — pointer needed`. | user-answered | intent |
| D-4 | How the end read can measure this change | A separate ticket, #1549, makes the replay kit install dependencies, serve sibling repos, tag cases and void local outside reads. This ticket ships without it. | user-answered | intent |
| D-5 | Which version the review reads | The installed `package.json` at the head. A skew with the head's lockfile follows D-15. A host-shell-served library uses the version the repo or `review-context.md` records, or the shell's checkout shows. With none, the served version is unverified. run: `grep -c "version tag the lockfile names" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1. From: F-9, F-28 | user-answered | intent |
| D-6 | Which sibling repos, at which ref | The repos `qa-context.md` `## Sources` names, found beside the main checkout by a matching remote. The review fetches the default branch into `FETCH_HEAD`, reads with `git show` and names the sha. On a failed fetch it reads `<matching remote>/<default>` as the clone has it, and says so (D-17). | user-answered | intent |
| D-7 | How a read that could not happen shows | One compact `## Notes` line, and one line in review-lead's report, lists each dependency or sibling not read and why. It is never a finding and does not change the verdict. It counts toward the Notes word limit. No script changes. | user-answered | intent |
| D-8 | Requirement 3, the end read | It is `## Post-merge checks` PM-1, outside the ACs. No PR can satisfy it. Departs from the ticket's Requirements: requirement 3 was a requirement; it is now PM-1. | user-answered | intent |
| D-9 | How the change is tested | One `run*-selftest.sh` scenario case: the recorded review prompt carries the new block, and the case fails without the change. The three copies carry LOCKSTEP markers. AC-2 to AC-6 are exempt from a test: a model follows prose, and no model-free test proves that. | user-answered | intent |
| D-10 | Is installed source on disk for the lane review | Yes, when the consumer configures setup lanes. They run in the worktree before the build and before each check run, and the review runs in that worktree. run: `grep -n "read installed sources" plugins/dev-pipeline/skills/run/run.sh` → 650 | codebase-derived | fact |
| D-11 | Can the lane review session read a sibling checkout | Yes. Its allowlist grants bare `Read`, `Grep` and `Glob`, and the permissions docs say a bare tool name pre-approves paths outside the working directories. No new grant is needed. run: `sed -n 1592p plugins/dev-pipeline/skills/run/run.sh \| grep -c 'allow="Read,Grep,Glob'` → 1 | codebase-derived | fact |
| D-12 | How the lane review session learns a version | Only from files. Its allowlist has no `node`, `npm` or `yarn` command, so it reads `package.json` and the lockfile. run: `sed -n 1592p plugins/dev-pipeline/skills/run/run.sh \| grep -c 'Bash(node'` → 0. From: F-1 | codebase-derived | fact |
| D-13 | Does a dropped line citing a `node_modules` path remove the blind finding | Yes. The join matches a dropped line by its marked id, not by its cited path. run: `grep -n 'match($0, /^- (dropped\|decided): /)' plugins/dev-pipeline/tools/verdict-join.sh` → 342. From: F-29 | codebase-derived | fact |
| D-14 | Which Notes lines count toward the 150-word limit | Prose lines count. Departed, decided, dropped, held-back and later-round lines do not. run: `grep -c 'nwords >= 150' plugins/dev-pipeline/tools/verdict-check.sh` → 1. From: F-24 | codebase-derived | fact |
| D-15 | What the review reads on a version skew | The installed copy. It names both versions and lists the head's version on the not-read line. A claim that turns on the head's version is `unable to verify`. No network clone of the package. Departs from the ticket's AC-3: it said the review reads the source at the lockfile's version tag. | user-answered | intent |
| D-16 | What a starting finding covers in review-lead | The blind draft's findings only. review-lead's own subagent findings keep Synthesis's dismissal, which cites an artifact. An installed `path:line` can be that artifact. review-lead's report gains no new line type. | user-answered | intent |
| D-17 | How the sibling's default branch is found, and which remote | `git ls-remote --symref <matching remote> HEAD`, never `gh api`, which the lane review cannot run. The fallback reads `<matching remote>/<default>`. run: `grep -c "ls-remote --symref <matching remote> HEAD" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1 | codebase-derived | fact |
| D-18 | Does the not-read line survive the verdict-style rules | Yes. The block says the line stays although it changed no finding, as the Design frames topic does. It is a bare line, not a `###` topic. run: `grep -n "although it changed no finding" plugins/dev-pipeline/skills/run/run.sh` → 1431 | codebase-derived | fact |
| D-19 | Where the lane writes `unable to verify` | A prose line in `## Notes`. The lane verdict grammar has no other slot. An unverifiable starting finding stays in `## Findings`, because only a disproving read drops it. run: `grep -c "unless a read of the code or a command disproves it" plugins/dev-pipeline/skills/run/run.sh` → 1 |codebase-derived | fact |

Options weighed:

- D-1: (a) lockstep prose in three places — No new mechanism, three copies held by `check-lockstep-pairs.sh`; (b) a new review-toolkit skill — one copy, plus a Skill grant in `review_allowlist` and a selftest; (c) rewrite library-conformance in place — breaks the optional design-toolkit arrow and risks the fidelity seat's summary lines. user-answered chose (a) because it reuses the lockstep pattern.
- D-2: (a) each new or changed dependency call, plus claims and starting findings — catches unseen misses, longer reviews; (b) claims and findings only — cheap, misses calls nobody questioned. Reading on every import was dropped as unbounded. user-answered chose (a) because a served-version mismatch is invisible otherwise.
- D-3: (a) findings at the usual severity plus cited drops; (b) the same capped at note — a missing callback can never block; (c) drops only — the praised-callback miss stays. user-answered chose (a) because a break is a finding whatever the record says.
- D-4: (a) a separate ticket under #1447 — this ticket stays on the prompts; (b) change `replay.py` here — widens the ticket into the eval kit; (c) accept a blind end read — the tagged-case report measures nothing. user-answered chose (a).
- D-5: (a) installed, then lockfile skew, then the recorded served version — no new config; (b) a new `review-context.md` section — a catalog section and a lint reader; (c) installed only — shell-served misses stay invisible. user-answered chose (a) because it adopts frame-compare's rule.
- D-6: (a) fetch the default branch and read it — writes `FETCH_HEAD` in the sibling clone; (b) `origin/<default>` without a fetch — can be days stale; (c) the working tree as is — may read an unmerged branch. user-answered chose (a) on pr-preflight's precedent.
- D-7: (a) one prose Notes line — No new mechanism, counts toward 150 words; (b) an exempt `- not read:` prefix — changes `verdict-check.sh` and `verdict-join.sh`; (c) nothing written — skipped looks like checked. user-answered chose (a).
- D-8: (a) PM-1 — the lane review never asks the build for it; (b) drop it from the ticket — the eval tickets own it. user-answered chose (a).
- D-15: (a) name the skew, no clone — no network, a head-version claim is unverified; (b) shallow-clone the tag — exact source, a third-party network clone, fails on private repos. user-answered chose (a) because setup lanes reinstall at the head before the lane review.
- D-16: (a) the blind draft only — no new line type; (b) subagent findings too — dropped lines with no marked id that the join ignores. user-answered chose (a) because the refuted blockers were blind findings.
- D-9: (a) a scenario case plus LOCKSTEP markers, behavior ACs exempt — meets the `run.sh` rule; (b) LOCKSTEP only — breaks the `run.sh` rule. user-answered chose (a).

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The wording of the not-read Notes line | reversible-default-and-flag |

OR-1 default: `Not read: <dependency or repo> (<why>); <next> (<why>).` on one line. Intake chose it under D-7. Reversing it is a one-line edit in the lockstep block.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a run-selftest scenario case finds the new rule in the review prompt the fake session recorded, and fails without the change; `check-lockstep-pairs.sh` holds the three copies
AC-2: exempt — a prose rule a model follows; no model-free test proves it (D-9)
AC-3: exempt — a prose rule a model follows; no model-free test proves it (D-9)
AC-4: exempt — a prose rule a model follows; no model-free test proves it (D-9)
AC-5: exempt — a prose rule a model follows; no model-free test proves it (D-9)
AC-6: exempt — a prose rule a model follows; no model-free test proves it (D-9)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The lane review prompt, `run.sh` `review_prompt` | decided (D-1) |
| S-2 | The manual review, `review/SKILL.md` | decided (D-1) |
| S-3 | review-lead's lead pass, `lead-pass-checklist.md` | decided (D-1) |
| S-4 | The not-read line in the lane verdict's Notes | decided (D-7) |
| S-5 | The not-read line in review-lead's report | decided (D-7) |
| S-6 | A dropped line that cites installed source | decided (D-13) |
| S-7 | `FETCH_HEAD` in a sibling clone | decided (D-6) |
| S-8 | The blind sessions and `plain-review.sh` | out-of-scope — their tree has no `node_modules` and no sibling checkout. |
| S-9 | library-conformance and the design-fidelity reviewers | out-of-scope — the ticket's Out of scope list keeps them unchanged. |
| S-10 | The replay kit | out-of-scope — #1549 owns it. |
| S-11 | The build prompt's UI-library sentence, `run.sh` build prompt | out-of-scope — this ticket changes the review side only. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: three blockers, all the operator's to close, and the interview closed them. The ticket had no AC block; AC-1 to AC-6 were assembled from the answers and written into the body. Knowledge source: none declared. The implementability probe found every AC covered and raised five guess-points: two became D-15 and D-16 on the operator's answers, three became fact rows D-17 to D-19. AC-3 and AC-4 were amended in the body.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the lane review prompt, `review/SKILL.md`, review-lead and its lead-pass checklist, library-conformance, frame-compare, pr-preflight, the replay kit, and the hole analysis.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: requirement 3 moved to PM-1 (D-8)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: session-reach opus 6 · installed-version-resolution opus 6 · conformance-generalization opus 6 · observability-for-end-read opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 1 (D-5)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | session-reach | The lane review allowlist has no node or npm command, so versions come from files (`run.sh:1592`). | new | became D-12 |
| F-2 | session-reach | Setup lanes install into the worktree before the build (`run.sh:650`). | already-had | already had — D-10 |
| F-3 | session-reach | A sibling checkout lies outside every `--add-dir` grant; whether bare Read reaches it was not probed (`run.sh:447`). | already-had | already had — D-11 |
| F-4 | session-reach | No config key names sibling repos (`schema/second-shift.config.schema.json`). | already-had | already had — D-6 |
| F-5 | session-reach | review-lead's subagents get no sibling or dependency path (`code-review.mjs:410`). | not material | not material — the rule sits in review-lead's own pass (D-1) |
| F-6 | session-reach | library-conformance is the model, and blind trees never hold `node_modules` (`plain-review.sh:65`). | already-had | already had — D-1 |
| F-7 | installed-version-resolution | Without configured setup lanes the worktree has no `node_modules` (`run.sh:2305`). | already-had | already had — D-10 |
| F-8 | installed-version-resolution | The blind run's tree is a `git archive` with nothing installed (`plain-review.sh:62`). | not material | not material — the ticket's requirement 1 states it |
| F-9 | installed-version-resolution | review-lead's checkout may hold `node_modules` from another lockfile (`review-lead/SKILL.md:37`). | new | became D-5 |
| F-10 | installed-version-resolution | pnpm and Yarn PnP lay out installed source differently, or not on disk. | not material | not material — an unreadable layout gets the D-7 line |
| F-11 | installed-version-resolution | The reviewer runs `node --version` for the host runtime (`run.sh`). | not material | not used — did not hold: the lane review has no node grant |
| F-12 | installed-version-resolution | The sibling read needs a discovery rule (`library-conformance/SKILL.md`). | already-had | already had — D-6 |
| F-13 | conformance-generalization | library-conformance mixes general rules with UI-only rules (`library-conformance/SKILL.md:8-105`). | already-had | already had — D-1 |
| F-14 | conformance-generalization | Only the fidelity seats load library-conformance (`review-lead/SKILL.md:659`). | already-had | already had — D-7 |
| F-15 | conformance-generalization | A new skill in the lane needs a Skill grant in `review_allowlist` (`run.sh:1590`). | already-had | already had — D-1 |
| F-16 | conformance-generalization | Dispatcher lints check agents and config keys, not skills (`check-dispatchers-and-readers.sh`). | not material | not material — no new skill or agent (D-1) |
| F-17 | conformance-generalization | The drop ground does not say installed source counts as a read (`run.sh:1447`). | already-had | already had — D-3 |
| F-18 | conformance-generalization | Sibling reach under bare Read was not probed (`run.sh:2413`). | already-had | already had — D-11 |
| F-19 | observability-for-end-read | The replay kit has no case tag field (`replay.py:56`). | already-had | already had — D-4 |
| F-20 | observability-for-end-read | The void scan misses local reads outside the replay (`replay.py:245`). | already-had | already had — D-4 |
| F-21 | observability-for-end-read | The verdict has no slot for a skipped read (`run.sh:1519`). | already-had | already had — D-7 |
| F-22 | observability-for-end-read | Denied reads show only as a count in the run block (`run.sh:2095`). | already-had | already had — D-7 |
| F-23 | observability-for-end-read | Skipped-read lines exist only on the design-fidelity path (`review-lead/SKILL.md:659`). | already-had | already had — D-7 |
| F-24 | observability-for-end-read | A new Notes line counts toward the 150-word limit (`verdict-check.sh:104`). | new | became D-14 |
| F-25 | premortem | The shell serves a library as an external, so the worktree copy can be the wrong version (a consumer's host-shell bundler config). | already-had | already had — D-5 |
| F-26 | premortem | A sibling working tree can sit on any branch (`run.sh:1592`). | already-had | already had — D-6 |
| F-27 | premortem | An unbounded read exhausts the review's turns (`library-conformance/SKILL.md:31`). | already-had | already had — D-2 |
| F-28 | premortem | frame-compare reads the source at the lockfile's tag on skew (`frame-compare/SKILL.md:153`). | new | became D-5 |
| F-29 | premortem | A dropped line must name the marked id, or the blind blocker stays (`run.sh:1448`). | new | became D-13 |
| F-30 | premortem | No case carries a library or cross-repo tag (`plugins/review-toolkit/evals`). | already-had | already had — D-4 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where the procedure lives | open — ask: a review-toolkit skill / lockstep prose in three places / rewrite library-conformance |
    | D-2 | What triggers a read | open — ask: every new dependency call / only claims and starting findings |
    | D-3 | What the read produces and its severity | open — ask: findings at the usual severity, drops cite installed path:line / Warning cap |
    | D-4 | Version the host serves | open — ask: what the repo records, else installed / a new review-context section / installed only |
    | D-5 | Sibling discovery and ref | open — frame-compare prior art: beside the main checkout, remote matching `## Sources` |
    | D-6 | Source absent | open — a Notes line, never a finding |
    | D-7 | Replay kit cannot serve the reads | open — ask: in scope / separate ticket / blind end read |
    | D-8 | Acceptance criteria | open — none in the ticket; assemble from the answers |

    Facts: setup lanes install into the worktree (run.sh:650). The allowlist grants bare Read, Grep, Glob and git (run.sh:1592). The blind copy has no node_modules. Grep and Glob skip gitignored node_modules. A run.sh prompt change needs a run*-selftest case.

</details>
