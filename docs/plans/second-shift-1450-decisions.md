# Decision record — #1450 A review-lead review posted on a PR carries no internal telemetry and no ticket-paperwork findings

Receipt: v6

## Summary

The pending review that review-lead posts drops the run metadata and replaces it with one attribution line. `post-pending-review.sh` does this when it builds the body, and `report.md` and the terminal keep everything. Posted findings carry pillar tags instead of seat or pass tags. Paperwork findings appear only on a PR whose diff carries a committed decision record. Review-lead's own wording names no seat, pass or row.

Open regions: OR-1, repo-local reviewer tags are posted as written.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the posted review differs from the report | `post-pending-review.sh` builds the posted body and inline comments without the run metadata. `report.md`, the terminal output, `verdict-check.sh`, `verdict-join.sh` and the lane stay unchanged. | user-answered | intent |
| D-2 | Head lines, join lines and the machine line in the post | The posted body omits the `verdict:`, `reviewed:`, `reason:` and `reviewed-by:` lines, the `lane vs blind:` line, the `Joined review:` line and the `<!-- plain-vs-lane: -->` line. Its first line is one plain attribution line naming review-lead and the release from the `reviewed-by:` line. Departs from AC-1: the ticket said the post has no run metadata or internal ids. The post keeps one attribution line with the version. | user-answered | intent |
| D-3 | Reviewer tags and finding ids in posted findings | Posted findings and inline comments keep a pillar tag such as `[Security]` or `[Test Coverage]`. `[blind]` and `[lane+blind]` are dropped, and the underlying pillar tag stays. `[Scope completeness]` posts as `[Completeness]`. The ids `B<n>`/`N<n>` stay. Departs from AC-1: the ticket said the post has no internal ids. The finding ids stay. | user-answered | intent |
| D-4 | What the post keeps besides the findings | Only run metadata (D-2) is cut. `## Summary`, `## Findings` and `## Notes` are posted, the knowledge-base block included. | user-answered | intent |
| D-5 | Wording of the `Not reviewed:` Summary line | Review-lead writes each entry as the area and the reason in plain words, for example `security: not checked, the check did not finish`. The terminal and the post carry the same words. | user-answered | intent |
| D-6 | Which PRs get second-shift paperwork findings | Paperwork findings appear only when the PR carries a committed decision record (D-7). Departs from AC-2: the ticket said a PR "not built by the lane". The test is the committed record, not who built the PR. | user-answered | intent |
| D-7 | How review-lead finds a committed decision record | A record exists when `git diff --name-only --diff-filter=A origin/<base>...HEAD` lists a file matching `<plansDir>/*-decisions.md`. `<plansDir>` is the config's `paths.plansDir`, default `docs/plans`. A modified, renamed or deleted record does not count. With two or more added, the one whose name carries the referenced ticket's number is the record. With none matching, there is no record. This replaces model judgment in Process step 4. From: F-7, F-10 | user-answered | intent |
| D-8 | Completeness on a PR with no committed record | With a referenced ticket, a missing ticket requirement stays a blocker. Its Fix reads "implement it, or agree with the ticket owner that it is out of scope". It asks for no second-shift deferral form and no `Post-merge checks` heading. With no ticket referenced, the report says nothing about completeness. A PR with a record keeps today's behavior. From: F-30 | user-answered | intent |
| D-9 | How far the understandable-finding rule reaches | A review-lead SKILL.md rule outside the `verdict-style` lockstep block: a finding, Summary line or Notes line names no seat, pass, record row, `D-n` or `OR-n`. It states what breaks, where and for which input. Blind-pass findings and the lane stay unchanged. Departs from AC-3: the ticket said every finding. The blind pass's findings keep their own wording. | user-answered | intent |
| D-10 | AC ids on the ticket | The four numbered requirements are labeled AC-1 to AC-4 in the ticket body. | user-answered | intent |
| D-11 | Test form for AC-4 | `holds`. Its test asserts that `report.md` keeps its head lines and join lines after a post. | user-answered | intent |
| D-12 | Test form for AC-2 | `exempt`. AC-2 lives in review-lead SKILL.md and the scope seat's prompt. CI is model-free, and prose-presence guards are banned. | user-answered | intent |
| D-13 | The report keeps its head lines | `post-pending-review.sh` takes `commit_id` from line 2 and refuses a report without `reviewed-by:`, so `report.md` keeps them. run: `grep -c 'reviewed-by: second-shift review-lead' plugins/review-toolkit/scripts/post-pending-review.sh` → 2 | codebase-derived | fact |
| D-14 | Readers of the machine line in the repo | No script reads `<!-- plain-vs-lane: -->` from a posted review. Only its writer and two checkers name it. run: `grep -rln "plain-vs-lane" --include='*.sh' --include='*.mjs' --include='*.py' . \| grep -v selftest` → post-pending-review.sh, verdict-check.sh, verdict-join.sh | codebase-derived | fact |
| D-15 | Selftest cases that pin today's post | Cases (p2) and (p3) assert that the body keeps the head lines, the `lane vs blind:` line and the machine line. The build inverts them. run: `grep -n -o 'ok "(p[0-9]*)[^"]*' plugins/review-toolkit/scripts/post-pending-review-selftest.sh` → (p2) the body's verdict, reviewed and reviewed-by lines are the report's. (p3) the body keeps ... the lane vs blind line and the machine line | codebase-derived | fact |
| D-16 | The `post-pending-review.sh` interface | Unchanged. Inputs: `--check` (optional), `--repo <owner/name>` (optional), `--worktree <dir>` (optional), `<pr>` (required), `<report>` (required). Outputs: one pending review with the D-2 body and inline comments. Errors: exit 1 when refused or failed, exit 2 on bad usage or a report without its head lines. run: `grep -n '^usage()' plugins/review-toolkit/scripts/post-pending-review.sh` → usage: post-pending-review.sh [--check] [--repo <owner/name>] [--worktree <dir>] <pr> <report> | codebase-derived | fact |
| D-17 | What satisfies an unimplemented ticket item on a PR with no record | The ticket's own plain out-of-scope or later wording satisfies the item. No rationale or linked follow-up issue is required. A PR with a record keeps today's rule. The scope seat's prompt changes. | user-answered | intent |
| D-18 | A report that carries a `reason:` line | Review-lead writes one plain-words Summary line for the reason, for example "The linked ticket could not be read, so completeness was not checked." The terminal and the post carry the same line. | user-answered | intent |
| D-19 | The tag a finding names | A finding names its dimension, not its reviewer: Security, Performance, Maintainability, Complexity, Test coverage, Database, Pipeline, Accessibility, Test mutation, Design fidelity or Completeness. SKILL.md's Report format changes to say so. OR-1 covers repo-local reviewers. | user-answered | intent |
| D-20 | A `## Notes` heading left empty in the post | The post drops a `## Notes` heading that has nothing under it once the join lines are cut. cited (convention): plugins/review-toolkit/skills/review-lead/SKILL.md:753 | codebase-derived | fact |
| D-21 | The join's `Fix the [blind] … in Findings.` Summary line in the post | The post writes it as `Fix the blockers in Findings.` or `Fix the findings in Findings.`. The report keeps the line as the join wrote it. Added in build: D-3 drops the `[blind]` tag from the posted findings, so a Summary line that names the tag points at nothing; the change sits in the existing body rewrite and adds no unit of mechanism. | user-delegated | intent |
| D-22 | The Notes lines review-lead itself writes about the blind review's preflight and the design fidelity summary | When the blind review's preflight fails, review-lead writes `Joined review: the blind review did not run, <the error>.`, which the post leaves out like the join's own `Joined review:` line, and the report keeps it. The design fidelity summary is one Notes line that starts `design fidelity: ` and names no reviewer or seat; it is posted, since it says what the conformance check could not reach. Added in build: the two lines named a pass or a seat in the post; the change reuses the post's existing `Joined review:` drop and adds no unit of mechanism. | user-delegated | intent |

Options weighed:

- D-1: (a) transform in post-pending-review.sh — the report, the terminal and the lane stay unchanged; (b) change the report format — the terminal loses the lines, and the shared checker must change; (c) the session writes a second file — a second writer and drift. No new mechanism: (a) reuses the script's existing body rewrite. The operator chose (a) because the script already rewrites the body.
- D-2: (a) omit all of them — any off-repo harvest of posted reviews loses its data; (b) omit them but keep the hidden machine line — cost data stays in the raw body; (c) omit them and keep a one-line attribution — the tool's name and version stay in the post. The operator chose (c), after asking why anything is removed.
- D-3: (a) pillar tags, keep the ids — needs a small mapping; (b) drop all tags, keep the ids — the pillar labeling is lost; (c) drop tags and ids — round references break. The operator chose (a), to match the epic's pillar labeling.
- D-4: (a) cut only run metadata — Notes and the KB block stay; (b) write the report for the reader from the start — a wording change everywhere; (c) remove all internal parts — the most removal. The operator chose (a).
- D-5: (a) the session writes plain words — a SKILL.md wording change; (b) the post script drops the line — the colleague is not told about unchecked areas; (c) keep it as it is — seat names reach colleagues. The operator chose (a).
- D-6: (a) no record means no paperwork — no new mechanism, departs from "built by the lane"; (b) a branch prefix match — the prefix is per engineer; (c) the PR author is the bot — repos without a bot never qualify. The operator chose (a).
- D-7: (a) a record file in the diff — deterministic, one config read run.sh already makes; (b) the PR body names decisions.md — the author can edit it; (c) model judgment — varies run to run. No new mechanism: (c) is today's Process step 4 and loses determinism. The operator chose (a). A follow-up question then weighed (a) only an added record, with one match by ticket number — a hand PR editing old records gets no paperwork; (b) any status — a cleanup PR is graded against stale or deleted rows. The operator chose (a).
- D-8: (a) drop the second-shift deferral form, keep the no-ticket statement; (b) as (a), and with no ticket say nothing about completeness; (c) no change to the ticket case. The operator chose (b).
- D-9: (a) a review-lead rule only — the lane stays untouched; (b) also the blind prompt — an unmeasured lane change; (c) also the lockstep block — widens into the lane's output. The operator chose (a), because #1459 owns the shared prompts.
- D-10: (a) label AC-1 to AC-4 — Test intent and the probe work; (b) leave them numbered — no test per requirement and no probe. The operator chose (a).
- D-11: (a) holds — a test that passes without the change guards the report; (b) exempt — an in-place edit of report.md goes unnoticed. The operator chose (a).
- D-12: (a) exempt — no automated proof of the record find; (b) script the record find — a new unit of mechanism. The operator chose (a).
- D-17: (a) relax the rule on no-record PRs — the ticket's plain wording counts; (b) keep the rule — the second-shift form still decides the verdict. The operator chose (a).
- D-18: (a) a plain Summary line per reason — a SKILL.md wording change; (b) post it as is — a needs-work with no stated reason can reach the colleague. The operator chose (a).
- D-19: (a) name the dimension — a SKILL.md wording change, matching line 299; (b) leave it — seat-named tags may post. The operator chose (a).
- D-21: (a) drop `[blind] ` from the line in the post — the action stays and names no pass; (b) post it as written — the line names a tag the post no longer shows; (c) drop the line — the Summary loses the one action the join added. No new mechanism: (a) is one more case in the body rewrite at plugins/review-toolkit/scripts/post-pending-review.sh:231. The build chose (a) because it keeps the action and removes the pass name.
- D-22: (a) write the preflight line under the `Joined review:` prefix the post already drops, and attribute the fidelity summary to its dimension — the colleague still learns what conformance could not check, and no tooling error is posted; (b) drop both lines from the post with a new prefix match — a second drop rule, and the colleague loses the fidelity gaps; (c) post both as written — a tooling error and a seat name reach the colleague. No new mechanism: (a) reuses the drop at plugins/review-toolkit/scripts/post-pending-review.sh:175. The build chose (a) because it removes the pass and seat names with no new rule and keeps the review content.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Tags of repo-local reviewers added through `reviewers.add` | reversible-default-and-flag |

OR-1 default: a tag that is not `[blind]`, `[lane+blind]` or `[Scope completeness]` is posted as written. The intake session chose it, because a repo-local tag names that repo's own concern. Reversing it costs one more mapping entry in `post-pending-review.sh`.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: a posted payload body has no `verdict:`, `reviewed:`, `reason:`, `reviewed-by:`, `lane vs blind:`, `Joined review:` or `<!-- plain-vs-lane:` line, starts with the attribution line, and keeps the `B<n>`/`N<n>` ids
AC-2: exempt — the rule lives in review-lead SKILL.md and the scope seat's prompt, and CI is model-free
AC-3: a finding tagged `[lane+blind] [Security]`, `[blind]` or `[Scope completeness]` posts as `[Security]`, with no tag, and as `[Completeness]`, in the body and in inline comments
AC-4: holds — `report.md` keeps its head lines, the `lane vs blind:` line and the machine line after a post

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Posted pending-review body | decided (D-2) |
| S-2 | Inline review comments | decided (D-3) |
| S-3 | Terminal report and `report.md` | decided (D-1) |
| S-4 | `post-pending-review.sh` command-line interface | contract (D-16) |
| S-5 | The `Not reviewed:` Summary line | decided (D-5) |
| S-6 | The scope blocker's Fix on a PR with no record | decided (D-8) |
| S-7 | Lane verdicts, `verdict-check.sh` and `verdict-join.sh` | out-of-scope — they are shared with the lane and stay unchanged under D-1. |
| S-8 | Blind-pass finding wording | decided (D-9) |
| S-9 | Off-repo readers of the machine line | decided (D-2) |
| S-10 | `## Notes` and the knowledge-base block in the post | decided (D-4) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs another pass, with two blockers that were operator decisions, settled in the interview. The operator approved labeling AC-1 to AC-4. implementability-probe: 5 guess-points. The operator answered 4 (D-7, D-17, D-18, D-19), and the code settled 1 (D-20).

Split: not triggered. The ticket has no epic label, and its four requirements change one surface, the posted review.

Explore: done. Read review-lead SKILL.md, post-pending-review.sh and its selftest, verdict-join.sh, verdict-check.sh, scope-completeness-reviewer.md, plain-review.md and run.sh's branch and record paths.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: posted-bytes-inventory opus 6 · lane-provenance-signal opus 6 · shared-grammar-blast-radius opus 6 · outsider-reader-test opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 1 · questions added 1 (D-7)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | posted-bytes-inventory | The posted body carries the head lines, the KB block, `lane vs blind:` and the machine line (probe of `post-pending-review.sh`) | already-had | already had — D-2 |
| F-2 | posted-bytes-inventory | Each non-finding line comes from the report format, `verdict-join.sh:178-186` or `post-pending-review.sh:167,171` | already-had | already had — D-2 |
| F-3 | posted-bytes-inventory | Ids and seat tags reach GitHub in the body and inline (`post-pending-review.sh:148-152`) | already-had | already had — D-3 |
| F-4 | posted-bytes-inventory | Removing the head lines from `report.md` breaks posting (`post-pending-review.sh:42-48`) | already-had | already had — D-1 |
| F-5 | posted-bytes-inventory | The scope seat and the `Not reviewed:` line emit paperwork on any PR (SKILL.md:591,596) | already-had | already had — D-8 |
| F-6 | posted-bytes-inventory | Is the KB block internal, and does the sha stay (SKILL.md:686,760) | already-had | already had — D-4 |
| F-7 | lane-provenance-signal | The only lane-PR test is a `decisions.md` token in the PR body (dev-pipeline review/SKILL.md:30-33) | new | became D-7 |
| F-8 | lane-provenance-signal | The `built-by:` PR-body line marks lane PRs (run.sh:198) | not material | not material — PR body text is author-editable, the record decides |
| F-9 | lane-provenance-signal | The branch prefix cannot tell lane PRs from hand PRs (branch-prefix.sh:11-14) | already-had | already had — D-6 |
| F-10 | lane-provenance-signal | review-lead never says how a committed record is found (SKILL.md:110,154) | overturned (snapshot: "review-lead finds a committed record in Process step 4") | became D-7 |
| F-11 | lane-provenance-signal | Six paths emit paperwork, the scope seat and the Not reviewed line among them (SKILL.md:228,592,596) | already-had | already had — D-8 |
| F-12 | lane-provenance-signal | One report text conflicts with keeping telemetry in chat (SKILL.md:686) | already-had | already had — D-1 |
| F-13 | shared-grammar-blast-radius | The machine line is posted byte for byte, and (p3) pins it (`post-pending-review.sh:19`) | already-had | already had — D-2 |
| F-14 | shared-grammar-blast-radius | `verdict-check.sh` and the post script refuse a report without head lines (`verdict-check.sh:195`) | already-had | already had — D-13 |
| F-15 | shared-grammar-blast-radius | Dropping only the join lines breaks no grammar check (`verdict-check.sh:180`) | already-had | already had — D-1 |
| F-16 | shared-grammar-blast-radius | The grammar puts seat and pass tags on every finding (SKILL.md:705-706) | already-had | already had — D-3 |
| F-17 | shared-grammar-blast-radius | No reader in the tree parses a posted review-lead review (`bench.py:78-84`) | already-had | already had — D-14 |
| F-18 | shared-grammar-blast-radius | Keeping telemetry in chat needs a second text or a post-time transform (SKILL.md:686-687) | already-had | already had — D-1 |
| F-19 | outsider-reader-test | `verdict-check.sh` accepts a finding without a seat tag (`verdict-check.sh:166-173`) | not material | not material — the transform runs after the check |
| F-20 | outsider-reader-test | SKILL.md requires a reviewer tag on every finding (SKILL.md:707-710) | already-had | already had — D-3 |
| F-21 | outsider-reader-test | Selftest (p2)/(p3) pin the head lines and the machine line (selftest:104-111) | already-had | already had — D-15 |
| F-22 | outsider-reader-test | `Not reviewed:` entries use seat and failure names (SKILL.md:700-705) | already-had | already had — D-5 |
| F-23 | outsider-reader-test | SKILL.md has no lane-built vs foreign-PR branch (SKILL.md:228,589) | already-had | already had — D-6 |
| F-24 | outsider-reader-test | The checker's real fixtures are lane verdicts full of internal tokens (pr983-round1.md:7-58) | not material | not material — lane verdict fixtures, not review-lead posts |
| F-25 | premortem | A prose-only fix leaves the script-added block in the post (`post-pending-review.sh:167`) | already-had | already had — D-1 |
| F-26 | premortem | Stripping `report.md` itself stops posting (`post-pending-review.sh:42-49`) | already-had | already had — D-1 |
| F-27 | premortem | Inline comments keep seat tags against AC-3 (`post-pending-review.sh:148-149`) | already-had | already had — D-3 |
| F-28 | premortem | A branch-prefix lane test misclassifies PRs, and the record separates them (run.sh:275-289) | already-had | already had — D-6 |
| F-29 | premortem | A paperwork-shaped blind blocker reaches the colleague unfiltered (SKILL.md:430-435) | not material | not used — did not hold: blind sees no record, join consumes ticket-unavailable |
| F-30 | premortem | The scope blocker asks colleagues for second-shift deferral language (scope-completeness-reviewer.md:180) | new | became D-8 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q1 | Where the posted rendering differs from the report | open — rec: transform in post-pending-review.sh |
    | Q2 | Head lines, join lines, machine line in the post | open — rec: strip all |
    | Q3 | Reviewer tags and finding ids in the post | open — rec: keep pillar tags, drop pass/seat tags, keep ids |
    | Q4 | `## Notes` in the post | open — rec: drop |
    | Q5 | `Not reviewed:` line wording | open |
    | Q6 | Test for "not built by the lane" | open — rec: no committed record found |
    | Q7 | Which findings count as paperwork | open |
    | Q8 | R3 enforcement scope (review-lead prompt vs shared plain prompt) | open |
    | Q9 | AC ids for the ticket | open |

    Facts held: the post is the report minus inline findings. The post script reads line 2 and keeps the machine line.
    verdict-check.sh requires the head lines. No in-repo reader of the posted machine line. Paperwork comes from the
    scope seat's record-row scoring and the no-issue Not reviewed entry. Lane marks: the branch prefix (run.sh:275) and
    the record at docs/plans/<slug>-<issue>-decisions.md (run.sh:289). review-lead finds a committed record in Process
    step 4. Siblings: #1464 decides the PR kind, #1459 removes record-row grading.

</details>
