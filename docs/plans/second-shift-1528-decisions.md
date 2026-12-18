# Decision record — #1528 frame-compare's result labels need evidence, and its widths and overflow check are fixed

Receipt: v6

## Summary

frame-compare's held-back labels (`follows prior art`, `follows default`, `accepted`, `not compared: brand theme`) each need evidence that fits them. Held-back rows reach the review verdict as `- held back: ` lines, which dev-pipeline's `verdict-check.sh` and the three `verdict-style` prompt copies leave out of the Notes word count. The widths quote their source, and one overflow script in the skill runs at every width and at the tablet and desktop edges.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where held-back rows go in a review verdict | In the `### Design frames` topic of `## Notes`, one `- held back: ` line per row. `verdict-check.sh` leaves lines that start `- held back: ` out of the Notes word count, as it does `- departed: `. SKILL.md:138 "The verdict gets no per-frame list" is replaced for these lines. Inputs: the verdict body file, required, as today. Outputs: exit 0 when the counted Notes words stay under 150, however many `- held back: ` lines there are. Errors: exit 1 `Notes of 150 words or more` when the counted words reach 150. Exit 2 on a missing or unreadable file, as today. run: `grep -n 'nwords >= 150' plugins/dev-pipeline/tools/verdict-check.sh` → 103. Departs from AC-2: the ticket said "under its own heading"; the rows sit in the existing topic, because a new `##` heading fails verdict-check.sh:50. | user-answered | intent |
| D-2 | What a held-back row states | The frame value, the value the code uses at the head, and its source. The source is the library default's file and line, or each comparable component's file, line and value. The node's value at the base is not stated. Departs from AC-2: the ticket said "the base value"; the row states the frame and head values, because AC-1 rules out the base version. | user-answered | intent |
| D-3 | Is the ticket a source of `accepted` | Yes. The ticket and its comments join the record, a PR comment and the PR body. Before a review may read the PR account (SKILL.md:117), the record and the ticket count. run: `grep -n '^\| accepted \|' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 269. | user-answered | intent |
| D-4 | What AC-1 excludes from prior art | An element whose value-setting line the diff changes, and an element the ticket names as changing, by name or screen part, whatever its path. Other call sites of a shared component stay prior art when the diff leaves the value-setting line unchanged. run: `grep -n 'the same kind of component, in the same role' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 244. From: F-13, F-30. Departs from AC-1: the ticket excluded "a component whose path is in the PR's diff"; the row keys on the changed value line, because a path test over-excludes shared components and misses call-site changes. | user-answered | intent |
| D-5 | A token-bound value whose code uses the same theme token at the library value | The row stays a `difference`, as AC-3 says. Its Code line is the theme line that leaves the token at the library value. When the theme never sets that key, the Code line is the library default's file and line under `node_modules`, and the row names the theme file. A cause line outside the PR's diff is counted, not posted. run: `grep -n 'A finding needs a node whose code' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 121. From: F-14. | user-answered | intent |
| D-6 | What the accepting sentence must name | The property and its value, or the element as accepted as built. A sentence that names another property or element leaves the row a `difference`. run: `grep -n '^\| accepted \|' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 269. From: F-15. Departs from AC-4: the ticket said "names the property or the element and its value"; the row allows a whole-element acceptance with no value. | user-answered | intent |
| D-7 | What evidence `not compared: brand theme` needs | The theme line that sets the property, an expression that reads per-customer data included, or the computed value traced to a theme variable. A library default on a key the theme provider sets from customer data is still brand theme. A value fixed in code outside the theme is compared. A row without evidence goes through the normal result table, the default and prior-art check included. run: `grep -n 'brand-driven value' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 278. From: F-16, F-27. Departs from AC-5: the ticket said "a library default included, is not brand theme"; the row keeps a library default on a customer-set key as brand theme. | user-answered | intent |
| D-8 | How AC-6 establishes the tablet and desktop widths | Read from the code at the head. Each class width quotes a file and line: the breakpoint override of the theme that wraps the page's route, or else the installed library default. A width with no quoted source is labeled `widths assumed`. Code-only runs use the same rule. Departs from AC-6: the ticket said "breakpoints that the page itself applies" and named the run that assumes; the row scores the quoted source, because a run cannot detect its own assumption. | user-answered | intent |
| D-9 | Where the run reads a theme that imports its breakpoints from a package | It follows the import into `node_modules` and quotes the installed file and line, as SKILL.md:214 does for library defaults. When the installed version differs from the lockfile's, it reads the package source at that tag. run: `grep -n 'When the code relies on a library default, read the default from the installed build' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 214. From: F-28. | user-answered | intent |
| D-10 | Which breakpoint edges AC-7 adds | The tablet and desktop edges that D-8 picks, each at the edge and 1 px below it. That is up to four extra widths. Departs from AC-7: the ticket said "each breakpoint edge"; the row limits the set to the tablet and desktop edges. | user-answered | intent |
| D-11 | What runs at an edge width, and its place in the call budget | Only the overflow and overlap check runs, with no crops. It runs once for each state of the screen, reached again at that width. It scans the union of the DOM subtrees that the screen's frames map to. The report gives one line per edge width and state, `overflow: none` or the layout defect rows, and no Nodes or States rows. In the 150-call order the edge widths come after the frame widths and the class widths, and before hover and focus. A cut edge width reads `not compared: overflow check (review budget)`. run: `grep -n 'make at most 150 browser and Figma calls' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 104. From: F-5, F-8, F-9, F-29. | user-answered | intent |
| D-12 | The overflow result at a width the overlay or window cannot reach | `not compared: overflow check (width not reached: layout <l> px)`. It is never a match and never a defect. run: `grep -n 'Chrome does not narrow a window below its minimum' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 221. From: F-11, F-12. | user-answered | intent |
| D-13 | How fixed the overflow check is | SKILL.md carries one overflow-and-overlap script in a code block. Both paths run it as written at every width: `javascript_tool` in the iframe, `browser_evaluate` headless. It implements the exclusions and per-axis rules of SKILL.md:231-236. No new file. On the headless path the values `browser_evaluate` calls the script unchanged as its last step, so it adds no call. An edge width runs the script alone. | user-answered | intent |
| D-14 | Whether width sources reach the verdict | The `### Design frames` topic gains one counted line: each class width and its source, or `widths assumed`. A skipped overflow check joins the grouped not-compared reasons of SKILL.md:141. From: F-6. run: `grep -n 'The verdict gets no per-frame list' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 138. | user-answered | intent |
| D-15 | How AC-8 reads | Every new rule sits in a section that both browser paths follow, and "Facts a caller gives" adds no exception to it. The report names each width's layout width and viewport height. No AC claims equal results on both paths. From: F-10, F-11. run: `grep -n 'make at most 150 browser and Figma calls' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 104. Departs from AC-8: the ticket said both browsers "get the same results for the same page"; the row drops that claim, because no review or post-merge run checks it. | user-answered | intent |
| D-16 | What PM-1 passes on | Judged per run: no known defect held back, the 960–1174 px clip reported, wrong findings per case not above #1524's worst run for that model, and the report has the held-back lines, a source per width and a per-width overflow line. From: F-23. Departs from the ticket's PM-1: it gated only on held-back defects and the clip; the row adds the wrong-findings limit and the report lines. | user-answered | intent |
| D-17 | How each AC is proven | AC-2 gets a `verdict-check-selftest.sh` case. AC-1 and AC-3 to AC-8 are exempt: skill prose that no CI test can prove. PM-1 checks them. run: `grep -n 'No prose-presence guards' .claude/skills/writing-tests/SKILL.md` → 13. From: F-20, F-22. | user-answered | intent |
| D-18 | Which file states the review's Design frames topic | frame-compare's "When a review loads this skill" section. review-lead and the dev-pipeline review defer to it for the topic's content. run: `grep -n 'follow its section "When a review loads this skill"' plugins/review-toolkit/skills/review-lead/SKILL.md` → 510. | codebase-derived | fact |
| D-19 | The reviewing model's not-counted list for `## Notes` | All three copies of the `verdict-style` lockstep block add `- held back: ` lines to the list that the 150 words do not count. The copies are dev-pipeline `review/SKILL.md`, `run.sh` and review-lead `SKILL.md`. `scripts/check-lockstep-pairs.sh` keeps them equal. run: `grep -c 'departed, decided and dropped' plugins/dev-pipeline/skills/review/SKILL.md plugins/dev-pipeline/skills/run/run.sh plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 each. | user-answered | intent |
| D-20 | How many overflow rows one clip gives | One row per clipping ancestor and axis, whatever the elements that pass it. The row names the element with the largest overflow, its px is that overflow, and `under` counts the other elements that pass the ancestor. run: `grep -n 'One row per clip' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 240. Changed in build: the operator's rerun on the control case still gave 9 rows at 960 px, three sibling children per clipped card, so the operator chose one row per clipping ancestor. | user-answered | intent |
| D-21 | Which ancestors can clip an element in the overflow check | Only the ancestors on the element's containing-block chain, as the browser paints. A `position: fixed` element starts its chain at the nearest ancestor with a `transform`, `perspective`, `filter`, `backdrop-filter`, `contain` or `will-change` that holds fixed elements, else it has none. A `position: absolute` element starts it at the nearest ancestor that is positioned or holds fixed elements. Any other element starts it at its parent. run: `grep -n 'containing-block chain' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 235. Added in build: the PR review found that the script's parent walk reports a clip the browser does not paint for a fixed or absolute element, which posts a false `layout defect`. | user-delegated | intent |

Options weighed:

- D-1: (a) exempt line form — rows as `- held back: ` lines, verdict-check.sh leaves the prefix out of the count, a dev-pipeline change with a selftest case; (b) cap the list — first N rows with evidence, the rest counted, loses evidence past N; (c) No new mechanism — the chat report keeps the evidence, the verdict gets one path:line per row, loses the evidence in the posted verdict. user-answered chose (a) because the `- departed: ` precedent exists and AC-2 asks for the evidence in the verdict.
- D-2: (a) frame vs code values — frame value, head value and its source, fits AC-1; (b) node value at base — shows what changed, invites the reasoning AC-1 forbids. user-answered chose (a) because it is the evidence a reader needs.
- D-3: (a) add the ticket — record and ticket count before the PR account is readable, follows AC-4; (b) keep current sources — departs from AC-4. user-answered chose (a) because the issue text ranks first.
- D-4: (a) the changed value line — exclude elements whose value line the diff changes or that the ticket names, fixes both pool cases, departs from AC-1; (b) as written, paths — over-excludes shared components and misses call-site changes. user-answered chose (a).
- D-5: (a) difference on the theme line — counted, not posted, when the theme line is outside the diff; (b) as written — a blocker on every PR that touches the field; (c) exempt same-token rows — hides the theme gap and departs from AC-3. user-answered chose (a). The probe then asked what a theme with no such key cites: (d) the library default line — never in the diff, always counted; (e) the theme's palette block — can post a blocker for a gap the PR did not write. user-answered chose (d).
- D-6: (a) property and value, or whole element — keeps whole-element acceptance; (b) as written — ambiguous, whole-element acceptance may become blockers. user-answered chose (a).
- D-7: (a) the line that sets it from customer data — an expression counts, a customer-set key keeps the default as brand; (b) as written, strict — every runtime-themed value posts a blocker. user-answered chose (a).
- D-8: (a) quote a file:line — checkable from the report, works code-only; (b) measure on the page — not available code-only, more calls. user-answered chose (a).
- D-9: (a) installed package file — follow the import into `node_modules`, closes the miss path; (b) repo only — a package theme gives `widths assumed` and the clip can be missed again. user-answered chose (a).
- D-10: (a) tablet and desktop edges — up to 4 extra widths, catches the measured clip; (b) every theme edge above 0 — up to 8 widths, pushes hover and focus toward the budget cut. user-answered chose (a).
- D-11: (a) overflow only, before states — one resize and one evaluate per edge width, one report line; (b) full width — Nodes and States rows, about double the calls. user-answered chose (a). The probe raised three refinements. States: (c) every state, reached again — catches a clip one state shows, more calls; (d) only the state on screen — misses it. user-answered chose (c). Scope: (e) the union of the screen's frames — same scope as other widths; (f) the frames of the edge's class — narrower; (g) the whole document — noise rows. user-answered chose (e). Order: (h) after the class widths — a cut drops a 1-px-below width first; (i) before them — a cut drops a full comparison first. user-answered chose (h).
- D-12: (a) not compared — never a match, loses a real defect at the reached layout width; (b) run at the layout width — keeps the data, a reader can misread its width. user-answered chose (a).
- D-13: (a) one script in the skill — removes per-run variation, about 40 lines of JS that CI cannot run; (b) No new mechanism — keep the rule text and add the result lines, each run still writes its own script; (c) shipped .js file — same behavior, needs a selftest exception. user-answered chose (a). The probe then asked how it runs headless: (d) inside the values evaluate — no extra call; (e) its own evaluate — one more call per width. user-answered chose (d).
- D-14: (a) one widths line — about 15 counted words, a reader sees an assumed width; (b) chat report only — no word cost, the verdict hides an assumed width. user-answered chose (a).
- D-15: (a) reword to a text rule — scorable, drops the parity claim, departs from AC-8; (b) reword and equalize paths — closer parity, more rules nothing measures; (c) keep as written — not scorable. user-answered chose (a).
- D-16: (a) harm limit and report lines — catches the stale-frame blockers the label changes add; (b) harm limit only — a run can pass with a report line missing; (c) as written — a rise in wrong blockers passes. user-answered chose (a).
- D-17: (a) selftest for AC-2, rest exempt — follows the repo's precedent; (b) add an eval case — model-run, operator-only, a larger build. user-answered chose (a).
- D-19: (a) update all three copies — the model stops trimming the evidence, the PR touches review-toolkit and run.sh prompt text; (b) leave them — frame-compare contradicts the caller's instruction. user-answered chose (a).
- D-20: (a) one row per clipping ancestor and axis, with an `under` count — one clip gives one row, the count keeps the size of the defect; (b) outermost element per clipper and axis — siblings stay separate rows, 9 rows for three clipped cards; (c) No new mechanism — one row per element that passes a clipper (SKILL.md:239), one clip gives up to 87 rows and a model can report them as many findings or lose the defect. user-answered chose (a) because the rerun still gave three rows per card.
- D-21: (a) walk the containing-block chain — the script reports only clips the browser paints, and a fixed or absolute element clipped by its own containing block is still reported; (b) skip every fixed and absolute element — simpler, but misses a real clip by a positioned `overflow: hidden` wrapper; (c) keep the parent walk — a false `layout defect` blocker for every fixed or absolute element that extends past a wrapper it escapes. the build chose (a) because it matches what the browser paints in both directions.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-2: a `## Notes` whose `- held back: ` lines take it past 150 words passes `verdict-check.sh`, and the same words without the prefix fail with `Notes of 150 words or more`
AC-3: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-4: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-5: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-6: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-7: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)
AC-8: exempt — skill prose; no CI test runs a model; PM-1 checks it (D-17)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The verdict's `### Design frames` topic | decided (D-14) |
| S-2 | `verdict-check.sh` Notes word count for `- held back: ` lines | contract (D-1) |
| S-3 | A held-back row's evidence in the chat report | decided (D-2) |
| S-4 | The chat report's Widths item and `widths assumed` | decided (D-8) |
| S-5 | The per-width overflow result line | decided (D-11) |
| S-6 | The overflow result at a width not reached | decided (D-12) |
| S-7 | An `accepted` row's quoted sentence | decided (D-6) |
| S-8 | A `brand theme` row's evidence | decided (D-7) |
| S-9 | The overflow script in SKILL.md | decided (D-13) |
| S-10 | Width and viewport height named per width | decided (D-15) |
| S-13 | The reviewing model's Notes not-counted list | decided (D-19) |
| S-11 | The standalone PR comment's table and crops | out-of-scope — AC-2 names the review verdict, and SKILL.md:454 keeps held-back rows out of the comment. |
| S-12 | The pending review that post-pending-review.sh fills | out-of-scope — a frame report's review body is the attribution line alone (post-pending-review.sh:345). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs spec work, with 1 blocker (the verdict-check.sh word cap) and 8 gaps. The interview put each to the operator. Eight AC and PM lines were amended in place. implementability-probe: every AC covered, 6 guess-points, each answered by the operator into D-5, D-11, D-13 and D-19.

Split: not triggered at first: no epic label and one deliverable. The register passed 10 decisions and went back to Split. codebase-explorer mapped two text blocks in one file. The operator chose no split.

Explore: done. Read frame-compare's SKILL.md, verdict-check.sh, post-pending-review.sh, the review-lead and dev-pipeline review callers, and the writing-tests rules.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: AC-8's equal-results sentence could only be seen in runs. D-15 drops it. No AC moved.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: caller-contract opus 6 · headless-parity-budget opus 6 · harm-side opus 6 · verification-path opus 6 · premortem opus 6
Tally: rows added 11 · snapshot claims overturned 0 · questions added 9 (D-4, D-5, D-6, D-7, D-9, D-11, D-12, D-14, D-17)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | caller-contract | A new `##` heading fails verdict-check.sh (`verdict-check.sh:50`, `:65`). | already-had | already had — D-1 |
| F-2 | caller-contract | A `###` topic under Notes counts toward the 150-word cap (`verdict-check.sh:97-103`). | already-had | already had — D-1 |
| F-3 | caller-contract | Both reviews defer the Design frames topic to the skill (`review-lead/SKILL.md:510`). | already-had | already had — D-18 |
| F-4 | caller-contract | Both posting paths drop held-back rows (`post-pending-review.sh:345`, `SKILL.md:454`). | not material | not material — AC-2 scopes the review verdict; S-11, S-12 out of scope |
| F-5 | caller-contract | The edge widths have no place in the report (`SKILL.md:219`, `:224`, `:321`). | new | became D-11 |
| F-6 | caller-contract | `widths assumed` does not reach the verdict (`SKILL.md:315`, `:140`). | new | became D-14 |
| F-7 | headless-parity-budget | AC-7 does not say which edges, 6 or 10 widths (`SKILL.md:218`). | already-had | already had — D-10 |
| F-8 | headless-parity-budget | Added widths cost calls against the 150 cap before hover and focus (`SKILL.md:104`). | new | became D-11 |
| F-9 | headless-parity-budget | The Chrome path has no cap and crops grow with widths (`SKILL.md:286`). | new | became D-11 |
| F-10 | headless-parity-budget | The two paths treat a classic scrollbar gap differently (`SKILL.md:91`, `:220`). | new | became D-15 |
| F-11 | headless-parity-budget | Chrome's minimum width and the unfixed height split the paths (`SKILL.md:221`). | new | became D-12, D-15 |
| F-12 | headless-parity-budget | The overflow rule at a width not reached is unstated (`SKILL.md:220`). | new | became D-12 |
| F-13 | harm-side | A path test makes a shared component's loose frame a blocker (`SKILL.md:244`). | new | became D-4 |
| F-14 | harm-side | A same-token row at the library value becomes a blocker (`SKILL.md:255`). | new | became D-5 |
| F-15 | harm-side | AC-4 refuses a whole-element acceptance with no value (`SKILL.md:269`). | new | became D-6 |
| F-16 | harm-side | AC-5 compares runtime brand colors and posts them (`SKILL.md:278`). | new | became D-7 |
| F-17 | harm-side | AC-2's heading conflicts with the verdict grammar (`SKILL.md:138`). | already-had | already had — D-1 |
| F-18 | harm-side | The edge set is undefined and costs the budget (`SKILL.md:104`, `:218`). | already-had | already had — D-10 |
| F-19 | verification-path | No in-repo check reads frame-compare's labels (`git grep 'follows prior art'`). | already-had | already had — D-17 |
| F-20 | verification-path | The test rules forbid a prose grep of SKILL.md (`writing-tests/SKILL.md:13`). | new | became D-17 |
| F-21 | verification-path | post-pending-review.sh runs verdict-check.sh before it posts (`post-pending-review.sh:96-101`). | already-had | already had — D-1 |
| F-22 | verification-path | Earlier frame-compare tickets made skill prose exempt (`second-shift-1519-decisions.md:36`). | new | became D-17 |
| F-23 | verification-path | PM-1 checks none of the new report lines (ticket PM-1). | new | became D-16 |
| F-24 | verification-path | Nothing checks AC-8's equal-results claim (`SKILL.md:89`). | already-had | already had — D-15 |
| F-25 | premortem | The verdict checker fails or trims AC-2's rows (`verdict-check.sh:103`). | already-had | already had — D-1 |
| F-26 | premortem | PM-1 passes while wrong blockers rise (`SKILL.md:122`). | already-had | already had — D-16 |
| F-27 | premortem | A runtime theme gives no theme line or CSS variable (`SKILL.md:278`). | new | became D-7 |
| F-28 | premortem | A theme in an installed package is never read (`SKILL.md:190`, `:214`). | new | became D-9 |
| F-29 | premortem | The budget can end before the md edge is checked (`SKILL.md:104`). | new | became D-11 |
| F-30 | premortem | A call-site change keeps the shared file as prior art (`SKILL.md:244-245`). | new | became D-4 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where held-back rows and their evidence go in a review verdict | open. verdict-check.sh:50 allows four ## sections; every ### line under ## Notes counts toward the 150-word cap (:98, :103). Candidate: an excluded marked line form, as `- departed:` is |
    | D-2 | What "the base value" of a held-back row is | open. Candidates: the value the code uses at head plus its source, or the node's value at baseRefOid |
    | D-3 | Is the ticket a source of `accepted` | open. SKILL.md:269 names record, PR comment, PR body; :117 limits to the record before the PR account is readable; AC-4 adds the ticket |
    | D-4 | How AC-6 establishes the widths the page applies, and how `widths assumed` is scored | open. Candidate: each class width quotes a file:line (theme override, else installed library default); no quote = widths assumed |
    | D-5 | Which breakpoint edges AC-7's extra widths cover | open. Candidates: tablet and desktop edges only, or every theme edge; headless cap 150 calls (SKILL.md:104) |
    | D-6 | Overflow check: fixed script in the skill, or rule text plus per-width result line | open |
    | D-7 | AC-8's second sentence cannot be checked at review time | open. Candidate: reword to a text-checkable rule, move the parity claim to PM |
    | D-8 | AC-3 scope: any bound variable, or a subset | open |
    | D-9 | PM-1 limit on wrong findings | open |

    Facts held:
    - The change edits plugins/design-toolkit/skills/frame-compare/SKILL.md; the skill has no other file.
    - No selftest reads frame-compare's SKILL.md; only post-pending-review-selftest.sh names frame-compare (the reviewed-by attribution).
    - review-lead (SKILL.md ~515) and dev-pipeline review (SKILL.md ~247) defer to frame-compare's "When a review loads this skill" for the ### Design frames topic.
    - SKILL.md:138 says the verdict gets no per-frame list; :140 gives the totals line.
    - CI is model-free: every AC is checked by reading the prompt text.
    - Knowledge source: none declared. Split: not triggered (one deliverable, no epic label).

</details>
