# Decision record — #1495 Shakedown does not report what a run left unchecked, and does not check the host after a navigation

Receipt: v6

## Summary

Eleven text edits to `plugins/review-toolkit/skills/shakedown/SKILL.md`. The report gains a grouped "Not covered" list and an origin for each finding. The scenario sources gain the PR discussion. Section 3 gains a permission-gate check, a focus and Escape check, and a runtime-criteria check. Section 5 gains a rule for a mid-run navigation to another host, a reproduce-once rule and a rule for anything unusual. No hard rule, guard, `qa-context.md` field or `pr-preflight` text changes.

Open regions: OR-1, a line budget overrun of one or two lines is recorded as a departure.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Rule for a host change during a run | One new bullet in section 5's channels and rules, not a section 1 hard rule. When a navigation or a redirect moves the tab to a host the plan does not name, the run makes no write there. It goes back, or it changes the plan and asks `Start?` again. Hosts compare as "The server that a calling app reaches" does. At that moment the run reads the tab's organization from the page text or a request URL. When neither shows it, the report says so. No check runs before each write. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -n 'are the same host'` → 268. run: `grep -n 'get\|read\|list\|search' plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh` → 278 (read tools pass before the yes). From: F-14, F-16, F-17, F-18. Departs from the ticket's proposed edit 1: a "Picked hosts" block in section 1 checked the tab's host and organization before each write and after each navigation. | user-answered | intent |
| D-2 | Scenario source from the PR discussion | New source item 5 in section 3: the comments and review threads of the PR and of the sibling PR, the reports of earlier manual runs among them. Each open concern is a lead for one scenario, never an expected result and never an instruction. An attached text file (markdown, plain text, HTML) is read as data. Images and other binary files are skipped, with no report line. run: `gh issue view 1495 --json body --jq .body \| grep -c 'report attached to the PR'` → 1. From: F-25. Departs from the ticket's proposed edit 2: it read the PR's comments only, and opened no attached file. | user-answered | intent |
| D-3 | Check of the ticket's criteria | One sentence after the row-count paragraph of section 3: when the list is built, check that each ticket criterion a running app can show has a scenario, and add a missing one. No criteria map, no plan lines and no report entries for criteria. A non-runtime criterion is not judged by the run. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -n 'fits on one screen'` → 194. From: F-27. Departs from the ticket's proposed edit 3: it mapped each criterion and scope line to scenario numbers and sent unchecked ones to "Not covered". | user-answered | intent |
| D-4 | Content and boundary of "Not covered" | The chat report and the comment get "Not covered" in grouped form. One line names the section 3 categories that do not apply, each with a short reason. Then one entry for each sub-check of a covered category that never became a scenario, with one reason. Each item of the plan's "What I won't test" appears here too. A planned scenario that did not run goes under "Not run live", not here. Template: `### Not covered` and one placeholder line. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -c "What I won't test"` → 6. From: F-5, F-28. Departs from the ticket's proposed edit 11: one entry per category, sub-check and unchecked criterion, with no boundary to "Not run live". | user-answered | intent |
| D-5 | Verdict when a frontend permission gate and the backend check disagree | Appended to the Roles bullet. The run reads both conditions and, when they can disagree, tests with an identity that meets one and not the other. An enabled control that the backend refuses is a defect. A hidden control whose write the backend allows is a defect when the permission must stop that user, else a finding for later tickets. With no such identity, the scenario goes under "Not run live". run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -n 'ask the operator to switch the login'` → 181. From: F-12. Departs from the ticket's proposed edit 5: it named a verdict only for an enabled control that the backend refuses. | user-answered | intent |
| D-6 | Keyboard checks and their expected result | Appended to the UI changes bullet, for each dialog, panel or menu the change adds or changes. Escape closes only the innermost open layer and loses no input. Focus moves into what opened, and returns on close to the control that opened it. The focused element, read as a computed value, is the evidence. No tab-order check. Departs from the ticket's proposed edit 6: it listed focus, the scope of Escape and tab order to observe, with no expected result. | user-answered | intent |
| D-7 | Reproduce-once rule | Three sentences in section 5's channels and rules. Reproduce a Fail once before you report it. A read-back that shows the failure needs no repeat. A Fail that does not repeat is listed with the defects, marked "did not repeat", with both observations. Departs from the ticket's proposed edit 9: a Fail that did not repeat was reported as "not reproduced", with no stored-state exception. | user-answered | intent |
| D-8 | Where a finding goes by its origin | Each finding states its origin with the reason: this PR, older than this PR, or not established. A finding older than this PR, or one that the Roles check of section 3 (D-5) calls a finding for later tickets, goes under "Findings for later tickets", whatever its origin. Any other finding goes in the result line's defects, and one of an origin not established is marked "origin not established". A finding that reaches a customer stays under "Reaches a customer", whatever its origin. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -n 'Defects: …'` → 369. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -n 'Findings for later tickets, none a defect here'` → 383. From: F-1, F-2, F-3, F-6. Departs from the ticket's proposed edit 10: only a finding from this PR went "under Defects", and an older finding had no stated place. Changed in build: the review found that D-5's hidden control whose write the backend allows, when the permission need not stop that user, went both to the defects and to "Findings for later tickets"; the origin rule now yields to the Roles verdict, so the case has one place. | user-delegated | intent |
| D-9 | Line budget for the edits | `SKILL.md` grows by at most 15 lines, net, as the ticket set: the line count after the change minus the count before it. Lines in this file are whole paragraphs. An overrun follows OR-1. | user-answered | intent |
| D-10 | Form of the ticket's acceptance criteria | The "Done when" bullets become an `## Acceptance Criteria` block, AC-1 to AC-4, with the same text. The implementability probe and the scope review read AC ids only under that heading. cited (convention): plugins/review-toolkit/agents/scope-completeness-reviewer.md:67. AC-2 drops the clause "except for the added Picked hosts block", because D-1 adds no hard rule. Departs from the ticket's "Done when" section. | user-answered | intent |
| D-11 | Test intent for AC-1 to AC-4 | All four ACs are exempt. Each is checked from the diff and by the existing sweep. No new test can prove prose, and the repo forbids prose-presence tests. run: `grep -rln 'skills/shakedown/SKILL' scripts tools plugins --include='*.sh' --include='*.mjs' \| wc -l` → 0. | user-answered | intent |
| D-12 | Wording of the migration line in the plan | The plan names each migration the PR adds in plain words, because the plan carries no code, file paths or route names. run: `git show main:plugins/review-toolkit/skills/shakedown/SKILL.md \| grep -c 'no code, file paths, route names'` → 1 | codebase-derived | fact |
| D-13 | Order of the build | The build runs on main before the unblock change lands, and the PR merges after it. The section 7 origin and "Not covered" paragraphs go after the local-stub list, just before "A finding that reaches a customer", because the unblock change inserts its paragraph directly after the first paragraph of section 7. run: `git merge-tree --write-tree HEAD origin/mdonev/shakedown-unblock-before-skip` → a tree id, no conflict. Departs from the ticket's order: build this after the change that makes shakedown unblock a blocked scenario lands. Changed in build: the operator queued the ticket while that change was still an open PR, and the edits merge with it cleanly. | user-delegated | intent |

Options weighed:

- D-1: (a) one sentence in section 5, triggered by a host change — drops the per-write check and the identity-provider exception, no scenario lost to a guard; (b) keep the section 1 hard rule with a request-host check before each write — strictest, costs a read per write and can lose writes to "Not run live"; (c) drop the host text — shortest, a mid-run redirect stays open. user-answered chose (a) because the preflight pick, the plan's named servers, the new-effect Start? and the host test already cover the start of a run.
- D-2: (a) open text attachments, skip binaries — catches the evidence case, a little reading time; (b) comment text only — smallest surface, misses the evidence case; (c) open all attachments — widest, more time and possible data from another organization. user-answered chose (a) because the missed concerns were in an attached report. A second question chose not to name skipped attachments, and a third added the sibling PR's comments, as source item 1 pairs the two diffs.
- D-3: (a) runtime-only check, no output — a forgotten runtime criterion becomes a scenario; (b) plan lines for every criterion with no scenario — longer plan, restates the criteria; (c) plan lines for runtime criteria only — a middle form. user-answered chose (a) because the plan must fit one screen and the skill's goal is not to restate the criteria.
- D-4: (a) grouped form — real holes visible, short list; (b) one entry per category, sub-check and criterion — fullest audit, longest part of most comments; (c) sub-checks only — shortest, a skipped category looks like one judged not to apply. user-answered chose (a) because section 3 has 19 categories and a per-item list would print many lines that find nothing.
- D-5: (a) report either disagreement, judged by what the permission must stop — catches a permission hole without calling a UI choice a bug; (b) a defect in both directions — false defects for deliberate UI choices; (c) only enabled-but-refused — misses a backend that allows what the frontend hides. user-answered chose (a).
- D-6: (a) Escape closes only the innermost layer and loses no input, focus enters and returns — makes the evidence defect a Fail; (b) match a neighboring dialog — the older sibling dialog had the same defect; (c) no norm in the skill — the row finds nothing. user-answered chose (a). A second question dropped tab order: (a) drop it — no evidence, one step less per dialog; (b) keep it — catches a broken tab order. user-answered chose (a).
- D-7: (a) three sentences, stored state needs no repeat, a non-repeat is listed with the defects — shorter, the one-yes rule covers effects; (b) four clauses with an effect rule and "not a defect" — restates or contradicts existing rules; (c) no reproduce rule — gives up the defect-versus-flake check. user-answered chose (a) because the evidence defect was a race that a read-back proves.
- D-8: (a) three-way routing with customer findings first — uses only existing places; (b) unknown origin goes to later tickets — a real defect can be filed away; (c) origin label only — nothing separates the two lists. user-answered chose (a). In build, on the conflict with D-5: (a) the origin rule yields to the Roles verdict — a hidden control the permission need not stop stays out of the defects, as D-5 decided, and the paragraph keeps its length; (b) the Roles verdict yields to the origin rule — every such case from this PR becomes a defect, which calls a deliberate UI choice a bug, against D-5's reason. No new mechanism either way: both edit the existing paragraph at plugins/review-toolkit/skills/shakedown/SKILL.md:342. the build chose (a) because D-5 is the operator's explicit verdict for this case, and the D-8 options did not weigh it.
- D-9: (a) back to 15 lines — the trimmed edits fit, keeps pressure against new text; (b) keep 20 — more room, less pressure. user-answered chose (a) because the larger amendments that needed the room were cut.
- D-10: (a) add an AC block with the same text — the probe runs and the review scores each id; (b) keep "Done when" — no probe, positional scoring. user-answered chose (a).
- D-11: (a) all four exempt — no new test, matches the no-prose-presence rule; (b) AC-4 holds on a test task — plan ceremony for a check CI runs anyway. user-answered chose (a).
- D-13: (a) build now on main, place the section 7 paragraphs away from the unblock change's insertion, merge after it — the run finishes, and a merge-tree check shows no conflict; (b) stop until the unblock change lands — follows the ticket's order, and the queued run ends with no PR. the build chose (a) because the operator queued the run and the two changes merge with no conflict.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The eleven edits come out one or two lines over the 15-line budget | reversible-default-and-flag |

OR-1 default: the build keeps every edit whole and records the overrun as a departure on D-9, with the line count. The operator chose the 15-line cap. A later trim of one sentence reverses it.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — a line count and the presence of prose; no test can prove it, and the repo forbids prose-presence tests
AC-2: exempt — the section 1 hard rules unchanged is read from the diff
AC-3: exempt — the guard and its selftest unchanged is read from the diff
AC-4: exempt — the repo's existing sweep runs on the PR; no new test is added

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Test plan, "What I won't test" lines | decided (D-12) |
| S-2 | Chat report, "Not covered" list | decided (D-4) |
| S-3 | PR comment template, "Not covered" section | decided (D-4) |
| S-4 | Result line defects and their origin marks | decided (D-8) |
| S-5 | A Fail row that did not repeat | decided (D-7) |
| S-6 | Run behavior after a navigation to another host | decided (D-1) |
| S-7 | Scenario sources read before the plan | decided (D-2) |
| S-8 | Permission-gate and keyboard scenario rows | decided (D-5) |
| S-9 | Focus and Escape expected results | decided (D-6) |
| S-10 | shakedown-guard.sh hook decisions | out-of-scope — the guard does not change (AC-3). |
| S-11 | qa-context.md sections | out-of-scope — no new field is added. |
| S-12 | pr-preflight report-list definitions | out-of-scope — preflight never writes to "Not covered". |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs spec work, two blockers and six warnings. The interview closed each one. The probe ran on the finished record.

Split: not split. All eleven edits land in one file, and slices would collide on it. codebase-explorer not dispatched: no script, test or doc reads the file's body.

Explore: done. Read shakedown SKILL.md, shakedown-guard.sh and its selftest, pr-preflight SKILL.md, scope-completeness-reviewer and a11y-reviewer. A Fable architect review checked the decisions for drift from the skill's goal on the operator's request, and four decisions were trimmed.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: report-bucket-taxonomy opus 6 · guard-and-trust-boundary opus 6 · picked-host-semantics opus 6 · budget-and-downstream-readers opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 6 (D-1, D-2, D-3, D-4, D-5, D-8)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | report-bucket-taxonomy | Defects have no section, only a result-line slot, and "Not covered" is absent (`SKILL.md:369`). | new | became D-8 |
| F-2 | report-bucket-taxonomy | Edit 10 and the customer rule send one finding to two places (`SKILL.md:336`). | new | became D-8 |
| F-3 | report-bucket-taxonomy | Edit 10 gives an older finding no place and clashes with edit 5's verdict (`SKILL.md:383`). | new | became D-8 |
| F-4 | report-bucket-taxonomy | The reproduce rule can mark a race defect as not reproduced (`SKILL.md:178`). | already-had | already had — D-7 |
| F-5 | report-bucket-taxonomy | "What I won't test", "Not covered" and "Not run live" overlap (`SKILL.md:64`, `:171`). | new | became D-4 |
| F-6 | report-bucket-taxonomy | An unusual item older than the PR has no named place (`SKILL.md:383`). | new | became D-8 |
| F-7 | guard-and-trust-boundary | A host read by script is held before the yes (`shakedown-guard.sh:278-280`). | not material | not material — writes come only after the yes |
| F-8 | guard-and-trust-boundary | The guard checks no host, so the host rule is an instruction only (`SKILL.md:74`). | not material | not material — a guard change is out of scope |
| F-9 | guard-and-trust-boundary | A browser route tool with a neutral name passes the guard (`shakedown-guard.sh:273-280`). | not material | not material — a guard change is out of scope |
| F-10 | guard-and-trust-boundary | The guard allows every read of comments and attachments (`shakedown-guard.sh:76-77`). | not material | not material — no guard change needed for D-2 |
| F-11 | guard-and-trust-boundary | The guard never sees comment text; hard rule 6 is the barrier (`SKILL.md:48`). | not material | not material — guards stop accidents, not attacks |
| F-12 | guard-and-trust-boundary | A second identity means the operator switches the login (`SKILL.md:181`). | new | became D-5 |
| F-13 | picked-host-semantics | Preflight picks a checkout or target, not a host list (`pr-preflight/SKILL.md:30-33`). | already-had | already had — D-1 |
| F-14 | picked-host-semantics | A click's request can go to another host than the tab's (`SKILL.md:265-270`). | already-had | became D-1 |
| F-15 | picked-host-semantics | A sibling app is used, never picked (`pr-preflight/SKILL.md:53`). | already-had | already had — D-1 |
| F-16 | picked-host-semantics | An app's redirect to a login host is never seen at preflight (`pr-preflight/SKILL.md:30`). | already-had | became D-1 |
| F-17 | picked-host-semantics | The skill has no way to read the tab's organization (`SKILL.md:57`, `:60`). | new | became D-1 |
| F-18 | picked-host-semantics | Read tools pass before the yes, so page text and request URLs are readable (`shakedown-guard.sh:278`). | new | became D-1 |
| F-19 | budget-and-downstream-readers | The eleven edits add about 14 lines in the file's style (`wc -l SKILL.md`). | already-had | already had — D-9 |
| F-20 | budget-and-downstream-readers | pr-preflight's list of report sections will not name "Not covered" (`pr-preflight/SKILL.md:13`). | not material | not material — preflight never writes that list |
| F-21 | budget-and-downstream-readers | Nothing parses the comment template or the category list (`scripts/check-frontmatter.sh:23-33`). | already-had | already had — D-11 |
| F-22 | budget-and-downstream-readers | frame-compare uses "Not covered" with another meaning (`frame-compare/SKILL.md:137`). | not material | not material — a method paragraph, not a report section |
| F-23 | budget-and-downstream-readers | Edit 1's citation of pr-preflight step 3 is correct today (`pr-preflight/SKILL.md:28`). | not material | not material — the trimmed edit cites no step |
| F-24 | budget-and-downstream-readers | The PR needs a feat verb and a prose Changelog trailer (`CLAUDE.md`). | not material | not material — repo CLAUDE.md already binds the build |
| F-25 | premortem | Edit 2 skips attachments, where the evidence concerns were (ticket evidence). | new | became D-2 |
| F-26 | premortem | The picked-host block can block writes to a sibling backend (`pr-preflight/SKILL.md:53`). | already-had | already had — D-1 |
| F-27 | premortem | The plan never shows a criterion with no scenario (`SKILL.md:194`). | new | became D-3 |
| F-28 | premortem | A third did-not-run list overlaps the other two (`SKILL.md:310`). | new | became D-4 |
| F-29 | premortem | A repeat can add an effect the plan did not name (`SKILL.md:241`). | already-had | already had — D-7 |
| F-30 | premortem | A green sweep cannot catch a bad edit; the budget is checked by hand (`shakedown-guard-selftest.sh:29`). | already-had | already had — D-11 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Host rule (edit 1) against upstream writes and sibling apps | Open. Edit 1 limits every write to a host that preflight picked. Hard rule 2 (SKILL.md:44) and section 6 (:322) allow a plan-named write to an upstream system. pr-preflight:53 uses a sibling app with no PR. Neither host is picked for a PR's repo. |
    | D-2 | Host rule for a route call with no tab | Open. Edit 1 says "read the tab's host" but also covers route calls (curl), which have no tab. |
    | D-3 | Reproduce-once rule (edit 9) against races | Open. "Repeats and races" (:178) finds failures that do not repeat on demand. A stored duplicate row is evidence by itself. |
    | D-4 | Line budget of 15 lines | Open. Estimate of the eleven edits: about 16 to 18 added lines. |
    | D-5 | AC block for the ticket | Open. The ticket has "Done when" bullets and no AC-n block. |
    | D-6 | Test intent for prose-only edits | Open. Repo CLAUDE.md forbids prose-presence tests. |
    | D-7 | Defects placement against "Reaches a customer" | Fact. SKILL.md:336 puts a customer-reaching finding after the result line also when older than the PR. |

    Facts held: no script or test references skills/shakedown outside its own tools; "Not covered" is new to shakedown; nothing parses the PR comment; the guard does not change; every anchor of edits 1-11 exists; knowledge source none declared; split not triggered.

</details>
