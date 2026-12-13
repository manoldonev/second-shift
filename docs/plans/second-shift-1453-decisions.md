# Decision record — #1453 The frame comparison covers several widths, scroll, hover and focus

Receipt: v6

## Summary

Extends design-toolkit's `frame-compare` skill. Each frame renders at a mobile, a tablet and a desktop width, and at its own width, in an unscaled same-origin iframe laid over the page. Each node is scrolled into view, and hover and focus are reached with real input. A width with its own frame gets the full comparison. A width with no frame gets the width-independent values and a labeled judgment. An overflow check runs at every width. A control with no visible `:focus-visible` change is an accessibility finding. Claude in Chrome stays the one channel, and the Chrome DevTools MCP question moves to #1485.

Open regions: OR-1, the widths that hover and focus are read at: the frame's width only.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Browser channel, and how each width is reached | Claude in Chrome stays the one channel. Each width renders in an unscaled same-origin iframe of that size, laid over the page. The session reaches the state again inside the iframe. Crops add the iframe's box to the element's box. When the page refuses to be framed, the skill uses its shipped window-resize procedure and labels. Chrome DevTools MCP goes to #1485. From: F-11, F-27. Departs from the ticket's "Window size" bullet: "Scale it down for overview shots and keep it unscaled for 2x detail crops." Every width is unscaled, and there is no overview shot. Departs from the ticket's "Chrome DevTools MCP" bullet: "Probe it for this slice." The probe moves to #1485. | user-answered | intent |
| D-2 | Which widths are rendered | Mobile renders at 375 px. Tablet and desktop render at the lower edge of the breakpoints the session reads as tablet and desktop in the repo's theme at the PR head (MUI `breakpoints.values`, Tailwind screens or `@media` min-width rules). Under MUI defaults that is 600 and 900. With no breakpoints found, they are 768 and 1280. The frame's own width also renders. A width typed in the invocation replaces the width of its class, and the frame's width still renders. The report names the class mapping. | user-answered | intent |
| D-3 | What each width is compared against | Frames that map to the same page URL, or that the free text names together, are one screen. A width uses that screen's frame for its class and gets the full three-way comparison. A width with no frame compares the width-independent values (color, type, radius, border, component) with the nearest frame of the screen. Sizes, positions and wraps there are `not compared: no frame at <w>`. The session also judges how the screen should look there. Every finding at a width with no frame has the result `judgment` and names what it was judged against. | user-answered | intent |
| D-4 | Where hover and focus frames come from | From linked frames only. Where no linked frame draws a state, the report gives the rendered hover and focus values. No component-set variant is fetched, so no extra Figma call is spent. | user-answered | intent |
| D-5 | How hover and focus are reached and read | Hover only through a real pointer (Claude in Chrome's `hover` action), then `el.matches(':hover')` is checked. Focus is checked with `document.hasFocus()` and `el.matches(':focus-visible')` before the read. A failed check is `not compared: <state> not reached (<why>)`. The read waits for the element's own transitions with a timeout. Then it is `not compared: <state> did not settle`. run: `chrome --headless=new --dump-dom file://<scratchpad>/chk/fv-check.html` → hasFocus=false, and no button matches :focus-visible or changes a property. run: `chrome --headless=new --dump-dom file://<scratchpad>/probes-1453/states.html` → synthetic-mouseover :hover=false. run: `chrome --headless=new --dump-dom file://<scratchpad>/chk/ts.html` → immediate=rgb(255, 255, 255) after a class change to black with a 1 s transition. From: F-7, F-8, F-9, F-25 | codebase-derived | fact |
| D-6 | The `:focus-visible` accessibility rule | A control is an accessibility finding when its rendering does not change between its default and its `:focus-visible` rendering. The rule reads AC-3's properties (outline style, width and color, box-shadow, border color and background color) on the control, its `::before` and `::after`, and every element inside it, an element only one rendering holds included. A change counts only when it paints: an outline that is visible, a shadow that is not transparent and not 0 in size, a border color on a side wider than 0 px, a background that is not transparent in both renderings, or an element visible in one rendering only. A box-shadow ring counts as a change. The rule mirrors a11y-reviewer's focus-visibility rule, plugins/review-toolkit/agents/a11y-reviewer.md:111. From: F-28. Changed in build: the control's own six computed values missed a color change on a 0 px border, which paints nothing, and raised a false finding on a focus ring drawn by a child that focus adds; this adds no unit of mechanism. | user-delegated | intent |
| D-7 | Overflow check scope | Each compared frame's DOM subtree, at every width. Overflow is a box that passes an `overflow: hidden` or `clip` ancestor. Overlap is two sibling boxes in one flex or grid row that intersect. Excluded: `text-overflow: ellipsis`, `overflow: auto` or `scroll` containers, and visually hidden elements. The result is `layout defect`. | user-answered | intent |
| D-8 | What scrolling covers | Before each node's read and crop, at every width, the node is scrolled into view, inner scroll containers included. A node taller than the viewport gets a crop of its visible part, labeled partial. A fixed or sticky element that covers it is named in its row. | user-answered | intent |
| D-9 | Checks on a below-the-fold read | The skill scrolls with `scrollIntoView`, never `window.scrollTo`, because the document is not always the scroller. It tests `elementFromPoint` at the node's box for a covering element. It waits for lazy content before the read. A failure is `not compared: below the fold — <why>`. run: `chrome --headless=new --dump-dom file://<scratchpad>/chk/ts.html` → scrollY=0 app.scrollTop=0 after window.scrollTo(0,2500), and app.scrollTop=2662 after scrollIntoView. From: F-10 | codebase-derived | fact |
| D-10 | Report shape across widths and states | The Nodes table has one row per node and width. A new States table has one row per control and state, with rendered or compared values and the control's crop names. Differences carries the results `layout defect`, `accessibility` and `judgment`. Crops are named `<node id>-<width>[-<state>-<n>]-frame.png` and `-page.png`, where `<n>` is the control's place in document order among the controls of the node's subtree. Counts are given per width. Changed in build: two controls of one node shared a state crop name, so the second crop overwrote the first, and the States table had no crop cell to tell them apart. | user-delegated | intent |
| D-11 | One slice or a split | One slice. All of it edits sections 4 to 6 of one skill file, plus one line of `docs/privacy.md`. A split would give two thin PRs that collide on the same sections. | user-answered | intent |
| D-12 | AC ids in the ticket | The requirements are relabeled AC-1 to AC-6 in the body, with the operator's answers in them. Requirements 1 to 4 keep their positions. The Window size bullet becomes AC-5 and the Overflow bullet becomes AC-6. | user-answered | intent |
| D-13 | Tests | Prose only. No script and no selftest. Every AC is exempt because no test can prove a skill's prose, and PM-1 measures the skill. | user-answered | intent |
| D-14 | Measurement of this slice | A post-merge check, PM-1, run by the operator at the pre-fix commits of #1452's running-app dry-run cases. It reports whether each of the three width and state defects is found, and the count of wrong findings. From: F-23 | user-answered | intent |
| D-16 | Which elements get hover, focus and the `:focus-visible` rule | Every focusable or interactive element (links, buttons, inputs, `role=button`, `tabindex >= 0`) in each compared frame's DOM subtree. It is the same scope as the overflow check (D-7). | user-answered | intent |
| D-17 | The overlay's height, and a width wider than the window | The iframe takes the window's `innerHeight`, so the fold sits where it does on a real screen. When the iframe is wider than the window, the outer page scrolls sideways to bring the element on screen before its crop. | user-answered | intent |
| D-18 | How focus is reached | `el.focus({focusVisible: true})`, then D-5's check. When the check fails, the session presses Tab from the previous focusable element and checks again. When it still fails, the row is `not compared: focus not reached`. | user-answered | intent |
| D-15 | Shipped text the build changes | The build removes "Other widths are not part of this skill." and rewrites section 4's Width bullet. It updates the frontmatter description's "at the frame's width", line 10's allowance to include the overlay, section 5's origin math for the iframe box, and `docs/privacy.md`'s browser line. run: `grep -c "Other widths are not part of this skill" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1. run: `grep -n "reads, navigates and captures"` on that file → 10. run: `grep -c "Claude in Chrome, with its logins" docs/privacy.md` → 1. From: F-13, F-14 | codebase-derived | fact |
| D-19 | A width whose class frame has another width | A width compares with its class's frame and gets the full comparison. When that frame's width differs from the rendered width, each size, position, gap or wrap that stretches with the viewport is `not compared: window <w> px, frame <f> px`, the label the shipped fallback uses. A fixed size is still compared. Added in build: D-3 gives a class width the full comparison with its class's frame, so a 900 px render compared with a 1440 px frame would report each viewport-driven size as a false difference; this adds no unit of mechanism. | user-delegated | intent |
| D-20 | Frames of one screen that draw different states | Within a screen, frames are told apart by the page state they draw (the empty and the filled state, for example), from their names, the free text and what they draw. Each width renders each state and is compared only with frames of that state: its class's frame of that state for the full comparison, else the nearest frame of that state by width for the judgment. Added in build: D-3 joins every frame at one page URL into one screen, while the skill keeps empty and filled frames apart, so a filled page could be compared with the empty frame and give false differences; this adds no unit of mechanism. | user-delegated | intent |
| D-21 | Controls below the fold | Before a control's hover and focus reads, the control is brought into view the way D-8 and D-9 bring a node: `scrollIntoView`, the lazy-content wait and the `elementFromPoint` test. A control that does not come into view, or is covered, is `not compared: <state> not reached (<why>)`. Added in build: D-8 scrolls nodes only, so a control below the fold of a tall node got the pointer off screen and was never reached; this adds no unit of mechanism. | user-delegated | intent |
| D-22 | Which of the repo's breakpoints are tablet and desktop | The first source that applies, so every run maps a repo the same way. MUI, when the repo depends on `@mui/material`: `sm` and `md` of `breakpoints.values`, else MUI's defaults, 600 and 900. Tailwind, when the repo depends on `tailwindcss`: `md` and `lg`, from `theme.screens` or `theme.extend.screens` (v3) or `--breakpoint-md` and `--breakpoint-lg` (v4); a name the repo does not set keeps Tailwind's default, 768 and 1024, unless the repo replaces the whole set. Any other set (`@media` min-width rules, a theme with other names): tablet is the edge nearest 768, the lower one on a tie, and desktop is the next edge above it. A class no rule fills is 768 for tablet and 1280 for desktop. A library's defaults count as the repo's breakpoints. Added in build: D-2 named MUI's mapping only, so a Tailwind repo could render 640 and 768 in one run and 768 and 1024 in another, and a Tailwind v4 repo on its defaults, which writes no breakpoint, fell back to 1280; this adds no unit of mechanism. | user-delegated | intent |
| D-23 | A width the overlay does not lay out at | The scrollbar is measured with the iframe at the width, the iframe widens by it, and the layout width is checked. When the layout width is not the width, the width is not reached: only the values that do not depend on the width are compared, each size, position, gap and wrap is `not compared: layout <l> px, width <w> px`, and the overflow check and the state reads run at the layout width, which their rows name. Added in build: the overlay's width check had no outcome, so a missed width was compared under the label of the width it missed, where AC-4 lists it `not compared`; this adds no unit of mechanism. | user-delegated | intent |

Options weighed:

- D-1: (a) an unscaled iframe overlay for every width through Claude in Chrome, plus a separate DevTools ticket — one page script, the crop math adds the iframe offset, the state is reached again inside it; (b) resize_window only, the operator leaves full screen — the smallest change, likely loses mobile below Chrome's minimum window width; (c) Chrome DevTools MCP in this slice — a real viewport and file screenshots, but every operator installs it, turns on remote debugging and clicks Allow, and nobody has run it hands-on. No new mechanism: option (b). The operator chose (a) because it is the one mechanism that reaches mobile without a new dependency, and DevTools deserves its own research.
- D-2: (a) the repo's breakpoints, with a fixed fallback — one lookup per run; (b) a fixed set of 375, 768 and 1280 — predictable, may miss the repo's switch points; (c) every breakpoint edge — catches switch-point bugs best, costs the most renders. The operator chose (a) because layouts switch at breakpoints, and then stated the classes in their own words: mobile, tablet and desktop.
- D-3: (a) the overflow check plus width-independent values, with a full comparison where a frame exists at that width — catches both dry-run defects and responsive type steps; (b) the overflow check only — fewer reads, misses a token that changes at a breakpoint; (c) a full comparison at every width — buries findings under size rows that differ by definition. The operator chose (a) because their Figma files rarely cover every breakpoint, so a width without a frame needs a best-effort judgment.
- D-2: (a) mobile 375, tablet and desktop at the lower edge of their theme breakpoints, plus the frame's width — catches squeeze bugs at each class's narrow end, four renders for a desktop frame; (b) 375 plus every breakpoint's lower edge plus the frame's width — catches every switch, five to six renders; (c) device widths 375, 768 and 1280 — predictable, misses squeeze bugs from 900 to 1024 under MUI. The operator chose (a) because their repos use MUI, and overflow shows at a class's narrowest width.
- D-2: (a) a typed width replaces the width of its class — the frame's width and its full comparison stay; (b) only the typed widths render — fewer renders, drops the frame's width silently. The operator chose (a) because the full comparison is never lost by accident.
- D-3: (a) pair frames of one screen by page URL or free text — each width uses its class's frame; (b) each frame alone — double reports, judges a mobile render against the desktop frame. The operator chose (a) because a width should match an existing frame when one exists.
- D-3: (a) every finding at a width with no frame is a judgment — an intended responsive step is never a defect; (b) a width-independent difference is a difference at any width — stricter, turns responsive steps into false defects. The operator chose (a) because the comparison at a width with no frame is a best-effort guess.
- D-4: (a) linked frames only, with rendered values where no frame draws a state — no extra Figma calls, misses a variant drawn only in a component set; (b) also the component set's State variants — finds designed states, costs about two Figma calls per component. The operator chose (a) because it matches the ticket's "frame set" and spends no call budget.
- D-6: (a) count a change only when it paints, on the control, its pseudo-elements and every element inside it — a color change on a 0 px border is not a ring, a ring drawn by a child is seen, more reads per control; (b) the control's own six computed values — the fewest reads, a 0 px border-color change hides a missing ring and a child's ring raises a false finding; (c) compare the default and focus page crops — sees any painted change, needs an image diff the skill does not have, and judges nothing when no crop can be written. No new mechanism: option (b), the shipped rule at plugins/design-toolkit/skills/frame-compare/SKILL.md:128 at commit 54842f7e. The build chose (a) because AC-3 asks whether the control's rendering changes, and only painted values answer that.
- D-16: (a) every interactive element in each compared frame's subtree — catches an unmapped control, more reads; (b) elements that map to a frame node only — cheaper, can miss PM-1's back control. The operator chose (a) because it matches the overflow scope and catches PM-1's defect.
- D-17: (a) the window's height, and the outer page scrolls sideways for a wide iframe — the fold matches a real screen, desktop stays on a laptop; (b) a width wider than the window is not compared — simpler, loses desktop on a laptop. The operator chose (a) because desktop widths must stay comparable on a laptop.
- D-18: (a) programmatic focus, then Tab from the previous element — one step usually, real keyboard input as the fallback; (b) Tab only — always keyboard modality, slow on long pages; (c) programmatic focus only — fastest, more rows where focus is not reached. The operator chose (a) because it is fast and keeps a real keyboard fallback.
- D-7: (a) each compared frame's subtree with exclusions for intended clipping — matches the skill's frame scope; (b) the whole page — adds noise and defects the PR did not cause. The operator chose (a) because the skill compares the PR's frames.
- D-8: (a) each node scrolled into view, inner containers included — partial crops labeled, covering elements named; (b) a full-page sweep — catches defects outside the frame's nodes, several times the captures; (c) read off-screen and scroll only to crop — loses lazily rendered content. No new mechanism: option (c). The operator chose (a) because it compares lazily rendered content at little cost.
- D-10: (a) one row per node and width, a States table with crop cells, new results, crop names with width, state and the control's place in its node, counts per width — a longer report, and no crop overwrites another; (b) one row per node with widths in a cell — compact, hides which width failed; (c) crop names with width and state only — shorter names, and the second control of a node overwrites the first's state crop with no error. The operator chose the rows and the States table of (a) because each width's result stays visible, and the build chose (a) because a state crop must not be lost to another control's.
- D-11: (a) one slice — one PR on one file, risk of a long build; (b) split out hover and focus — two smaller PRs that collide on the same sections, one more run. The operator chose (a) because a split would make two thin, colliding PRs.
- D-12: (a) relabel AC-1 to AC-6 with the answers in them — the review grades against the amended body; (b) leave the body as is — every departure stays in the record and is flagged every round. The operator chose (a) because the review's first pass reads the body.
- D-13: (a) prose only, every AC exempt — nothing in CI guards the new rules; (b) extract the checks into a lib script with tests — testable, adds a script, a selftest and a page-script path. No new mechanism: option (a). The operator chose (a) because it matches #1452 and PM-1 measures the skill.
- D-14: (a) add PM-1 on the three width and state defects — measures what this slice adds, costs one operator session; (b) no post-merge check — #1452's PM-1 may never show these findings. The operator chose (a) because #1452's PM-1 does not credit findings that were not recorded.
- D-19: (a) the full comparison, with viewport-driven sizes not compared where the frame's width differs — no false size rows, fixed sizes still compared; (b) the full comparison of every value — a false difference for each stretched size at each class edge; (c) treat the width as one with no frame — loses the fixed-size checks and labels real differences as judgments. No new mechanism: option (a), which reuses the shipped `not compared: window <w> px, frame <f> px` label at plugins/design-toolkit/skills/frame-compare/SKILL.md:119. The build chose (a) because it keeps D-3's full comparison and adds no false size rows.
- D-20: (a) tell a screen's frames apart by state, and compare each width only with frames of the state it renders — no false rows from another state's frame, one state reached per frame state; (b) one screen of all frames at a URL, nearest frame by width — fewer renders, a tie between an empty and a filled frame compares the page with whichever state was reached. The build chose (a) because a page compared with another state's frame gives false differences and judgments.
- D-21: (a) bring each control into view before its hover and focus reads — a control below the fold of a tall node is reached; (b) scroll nodes only — fewer scrolls, a control below the fold is never reached and its state reads `not reached`. The build chose (a) because AC-2 and AC-3 want content below the fold compared.
- D-22: (a) a fixed order of sources, each library's names mapped and its defaults included, with a nearest-to-768 rule for any other set — the same widths in every run, Tailwind renders 768 and 1024; (b) leave the mapping to the session's reading — no added text, a Tailwind repo maps to 640 and 768 in one run and 768 and 1024 in another, and Tailwind v4 on its defaults falls back to 1280; (c) the nearest-to-768 rule for every set — one rule, but MUI's defaults map to 900 and 1200 instead of D-2's 600 and 900. No new mechanism: option (b), the shipped Widths bullet at plugins/design-toolkit/skills/frame-compare/SKILL.md:116 at commit 54842f7e. The build chose (a) because AC-1 asks for the repo's tablet and desktop edges, and only a fixed mapping gives the same ones in every run.
- D-23: (a) measure the scrollbar at the width, and on a miss compare the values that do not depend on the width and list each size `not compared: layout <l> px, width <w> px` — color, type and the overflow check stay at that width, no retry; (b) list the whole width `not compared` — the shortest text, loses color, type and the overflow check there; (c) on a miss, switch to the window procedure — a second path, and a full-screen window misses the width too. No new mechanism: option (a), which takes the outcome the shipped fallback gives a missed width at plugins/design-toolkit/skills/frame-compare/SKILL.md:119 at commit 54842f7e. The build chose (a) because AC-4 wants a missed width listed `not compared`, and the values that do not depend on the width are still right there.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The widths at which hover and focus are read | reversible-default-and-flag |

OR-1 default: hover and focus are read at the frame's width only. Other widths list them as `not compared: states read at <w> only`. The agent chose it, because frames draw states at one width and each width multiplies the reads. Reversing it costs one sentence of the skill.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — skill prose; no test can prove it; PM-1 measures it (D-13)
AC-2: exempt — skill prose; no test can prove it; PM-1 measures it (D-13)
AC-3: exempt — skill prose; no test can prove it; PM-1 measures it (D-13)
AC-4: exempt — skill prose; no test can prove it (D-13)
AC-5: exempt — skill prose; no test can prove it (D-13)
AC-6: exempt — skill prose; no test can prove it; PM-1 measures it (D-13)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `/design-toolkit:frame-compare` invocation | out-of-scope — the form is #1452's; typed widths travel in its existing free text. |
| S-2 | The Nodes table, one row per node and width | decided (D-10) |
| S-3 | The new States table for hover and focus | decided (D-10, D-4, D-16, D-18) |
| S-4 | The Differences results: layout defect, accessibility, judgment | decided (D-10, D-3, D-6, D-7) |
| S-5 | Crop file names in the scratchpad | decided (D-10) |
| S-6 | Counts per width | decided (D-10) |
| S-7 | "not compared" lines for widths, states and scroll | decided (D-3, D-5, D-9) |
| S-8 | The iframe overlay on the operator's page | decided (D-1, D-17) |
| S-9 | The fallback when the page refuses framing | decided (D-1) |
| S-10 | The operator's one-time browser question | out-of-scope — the overlay needs nothing new from the operator, so #1452's question stands. |
| S-11 | Code-only mode, with no running app | out-of-scope — the shipped code-only label already covers every page-side value, widths and states included. |
| S-12 | The `docs/privacy.md` browser line | decided (D-15) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: three blockers and nine gaps, all closed by the interview. The body was amended with the operator's answers and relabeled AC-1 to AC-6, with PM-1 added. The implementability probe raised 7 guess-points, and all 7 became the operator's rows (D-2, D-3, D-16, D-17, D-18). AC-1 was amended again to match D-2 and D-3.

Split: not triggered. No epic label and one deliverable: one skill file and one docs line (D-11).

Explore: done. Read frame-compare, #1452's record, pr-preflight, a11y-reviewer's focus rule, docs/privacy.md and docs/live-render.md. Read the Chrome DevTools MCP docs through a fetch.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC is observable only after the merge. PM-1 was added on the operator's yes (D-14).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: browser-channel-probe opus 6 · state-reachability opus 6 · shipped-skill-fit opus 6 · frame-set-and-budget opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 1 (D-14)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | browser-channel-probe | DevTools MCP uses its own profile; only --autoConnect reaches the signed-in Chrome (`advanced-usage.md:29-32, :115`) | already-had | already had — D-1 |
| F-2 | browser-channel-probe | DevTools `resize_page` works on a maximized or full-screen window (`changelog.md:1298`) | already-had | already had — D-1 |
| F-3 | browser-channel-probe | DevTools MCP has no tool that forces a pseudo-class (`toolref.md:152-164`) | already-had | already had — D-1 |
| F-4 | browser-channel-probe | DevTools `get_css_styles` shows the token behind a value (`toolref.md:443-459`) | already-had | already had — D-1 |
| F-5 | browser-channel-probe | DevTools snapshot uids may not reach inside an iframe (`toolref.md:596`) | already-had | already had — D-1 |
| F-6 | browser-channel-probe | Only Claude in Chrome carries the operator's logins today (`frame-compare/SKILL.md:67`) | already-had | already had — D-1 |
| F-7 | state-reachability | `:focus-visible` never matches while the document lacks focus (probe `cdp3.mjs`) | new | became D-5 |
| F-8 | state-reachability | Synthetic mouse events do not set `:hover`; a real pointer does (probe `cdp.mjs`) | new | became D-5 |
| F-9 | state-reachability | A read right after a state change returns the transition's start value (probe `cdp.mjs`) | new | became D-5 |
| F-10 | state-reachability | `window.scrollTo` is a no-op under an inner scroller; sticky headers cover targets (probe `cdp2.mjs`) | new | became D-9 |
| F-11 | state-reachability | A scaled iframe returns local coordinates, so a mapped hover misses (probe `cdp2.mjs`) | new | became D-1 |
| F-12 | state-reachability | DevTools MCP reaches states only by real input (its tool reference) | already-had | already had — D-1 |
| F-13 | shipped-skill-fit | Section 4, the description and privacy.md state one width (`frame-compare/SKILL.md:116, :3`) | new | became D-15 |
| F-14 | shipped-skill-fit | The crop origin math assumes the top viewport, unscaled (`frame-compare/SKILL.md:141`) | new | became D-15 |
| F-15 | shipped-skill-fit | The report shape and results hold one width and no state (`frame-compare/SKILL.md:160-171`) | already-had | already had — D-10 |
| F-16 | shipped-skill-fit | a11y-reviewer already owns a focus-visibility rule (`a11y-reviewer.md:109-113`) | already-had | already had — D-6 |
| F-17 | shipped-skill-fit | design-faithful-spec marks CSS-inferred hover states (`design-faithful-spec/SKILL.md:106`) | not material | not material — a precedent; no choice follows |
| F-18 | shipped-skill-fit | Adopting DevTools would contradict the one-browser rule (`docs/privacy.md:9`) | already-had | already had — D-1 |
| F-19 | frame-set-and-budget | Figma calls scale with nodes and states, not widths (`frame-compare/SKILL.md:108`) | not material | not material — extra widths cost no Figma call |
| F-20 | frame-set-and-budget | Figma docs list no variant or state field (Figma tools page) | already-had | already had — D-4 |
| F-21 | frame-set-and-budget | No consumer config key declares widths (`config-lint.sh:325`) | already-had | already had — D-2 |
| F-22 | frame-set-and-budget | Crop names and the widths cell collide across widths (`frame-compare/SKILL.md:137`) | already-had | already had — D-10 |
| F-23 | frame-set-and-budget | #1452's PM-1 would not credit the new width and state defects (#1452 body) | new | became D-14 |
| F-24 | frame-set-and-budget | docs/live-render.md defines overflow per element (`docs/live-render.md:64`) | already-had | already had — D-7 |
| F-25 | premortem | Page JavaScript alone cannot reach hover (probe `states.html`) | new | became D-5 |
| F-26 | premortem | The extra widths have no comparison target (`frame-compare/SKILL.md:116`) | already-had | already had — D-2 |
| F-27 | premortem | The iframe reloads the app and loses the reached state (probe `states.html`) | new | became D-1 |
| F-28 | premortem | An outline-only check flags a box-shadow focus ring (probe `fv.html`) | new | became D-6 |
| F-29 | premortem | Hover and focus designs usually live as component variants (`frame-compare/SKILL.md:73-82`) | already-had | already had — D-4 |
| F-30 | premortem | The DevTools probe can run apart from the signed-in Chrome (`configuration.md:73`) | already-had | already had — D-1 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Browser channel for widths, hover, focus (the Chrome DevTools MCP probe) | open — recommend: Claude in Chrome with the same-origin iframe overlay; DevTools settled from its docs at intake (own profile unless --autoConnect on Chrome 144+ with remote debugging and an Allow prompt; headed viewport behavior undocumented; not configured in this session) |
    | D-2 | Overlay vs the shipped resize_window procedure (SKILL.md:116, D-27) | open — recommend: the overlay renders every width, the frame's included; resize_window stays only as the fallback when the page refuses to be framed |
    | D-3 | Which extra widths | open — recommend: from the repo (breakpoints in the token tables or theme), one each side of the frame's, with a fixed fallback |
    | D-4 | What a width with no frame is compared against | open — recommend: overflow and overlap check, plus width-independent values; sizes and positions only where the frame set has a frame at that width |
    | D-5 | Hover and focus frames: fetch component-set variants or only linked frames | open — recommend: linked frames plus the State variants of the component a node instantiates, within the Figma call limit |
    | D-6 | :focus-visible accessibility rule | fact — mirror a11y-reviewer's Focus visibility: no visible change between default and focused rendering; focus reached with the Tab key; hover with the computer tool's hover action |
    | D-7 | Scroll scope | open — recommend: scroll each node into view (inner scroll containers included) before its read and crop, at every rendered width |
    | D-8 | Overflow check scope | open — recommend: compared frames' subtrees, every width; exclude ellipsis, scroll containers |
    | D-9 | Report shape and crop names across widths and states | open — recommend: a row per node and width; crop names carry width and state |
    | D-10 | Ticket body: number the Window size and Overflow bullets, relabel AC-n, prose-skill phrasing | receipt — amend the ticket |
    | D-11 | Size: one build session, or split overflow and focus-visible out | open — recommend: not split, one SKILL.md |
    
    Facts held: the skill is prose only, no selftest or eval names frame-compare (run: grep). Figma limit rule exists (SKILL.md section 4). Crops use screencapture -R origin math that assumes the page in the top window (SKILL.md:141). spec-reviewer: 3 blockers (extra widths' reference, overlay vs shipped procedure, DevTools probe as a pre-build decision) and 9 gaps (AC ids, report and crop naming, overlay details incl. X-Frame-Options, variant discovery, hover scope, focus-visible reading, scroll, overflow exclusions, size).

</details>
