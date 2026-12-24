# Decision record — #1532 frame-compare collects its facts in a few large steps, and the model only judges them

Receipt: v7

## Summary

`frame-compare` gets a script, `page-facts.js`. The session pastes it into the page once per page load. For each width and state of the screen, one call then returns the values of all mapped nodes, the comparison with the frame, the overflow result and the focus result. The script compares each value that the frame binds to a variable, so the session cannot hide a mismatch behind a label. The rules that the script carries out leave `SKILL.md`.

Open regions: none.

Provenance legend: `user-answered` = the operator answered this question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the frame facts are read | With the Figma MCP tools, as today. For each top-level frame: one `get_metadata`, one `get_design_context` and one `get_variable_defs`. No Figma REST call and no token. When a result fails or is cut short, repeat the read only for the missing part. Departs from AC-2: the ticket said "once per run", and the row allows that repeat. | user-delegated | intent |
| D-2 | Who writes the table of the frame facts | The session, one table for each frame, in the form of D-5. It copies the result of `get_variable_defs` unchanged into `vars`. A node's row names the variable, and the script takes the value from `vars`. No code parses the output of `get_design_context`. Each width loads the table of the frame that it is compared with, and a new `load` replaces the old table. After a page reload the session pastes the same table again and reads no frame again. | user-delegated | intent |
| D-3 | What the lane review can run | `jq`, `git`, `gh` reads, `verdict-check.sh`, the render command and the browser tools. No node, no python. run: `git show origin/main:plugins/dev-pipeline/skills/run/run.sh \| grep -c 'local allow="Read,Grep,Glob,Agent,Bash(jq \*),Bash(bash \*verdict-check.sh\*)'` → 1, in `review_allowlist` | codebase-derived | fact |
| D-4 | Where the code runs | In the page. The code ships as `plugins/design-toolkit/skills/frame-compare/page-facts.js`. The session reads the file and pastes it unchanged, once per page load. The file is one arrow function, so `browser_evaluate` takes it as it is. It puts one object on the window, so each later call is one short line. No new grant and no change in `run.sh`. | user-delegated | intent |
| D-5 | The interface of `page-facts.js` | The object `window.__frameCompare` has four functions. Inputs: `load(table)` takes `vars` (name to value, required) and `nodes` (required). A node has `id`, `sel`, `props` and an optional `state` (`hover` or `focus`). A prop has `var`, `value` or both. A `value` beside a `var` is for one part of a composite variable. `sel` is a CSS selector, or a list of selectors that steps into one open shadow root at each step. The props `space-x` and `space-y` take `to`, a second selector, and mean the distance between the two boxes. `read(options)` takes `width` (required), `frameWidth` (absent when no frame of the class exists), `win` (the iframe's window), `ids`, `overflowOnly` and `focus`, all optional. `focus: true` reads all controls. `focus: "held"` reads only the control that has the focus now, and does not move it. `aim(control, options)` scrolls one control into view. Its option `focus` puts the focus on the control (`self`) or on the one before it (`before`). `hovered(options)` takes `win`. Outputs: compact text, not JSON. `read` gives the layout width, the viewport height, one line per node with its box and values, one line per value that is not a match, the overflow rows, the focus rows and the variables that no node uses. The focus rows name each control with its number and a selector that matches only it. `aim` gives the control's center in the page and whether the focus check passed, and no computed value. `hovered` gives one line per control that the pointer reached. Errors: a call before `load`, or a table or option with a missing field, throws one sentence that names the problem. A selector that matches no element or several gives `not compared: selector matches <n>` for that node, and the other nodes are still read. | user-delegated | intent |
| D-6 | The comparison rule | The comparison is exact and uses the browser's own values. A color: the canvas of the browser gives both values back in one notation, and all channels must be equal. A color that the canvas gives in a notation other than sRGB, such as `oklch()`, is painted, and when it is within 1 of 255 but not equal it is `not compared`. A length: both in px, and they may differ by 0.1 px, but `letter-spacing` and `word-spacing` by only 0.01 px. A plain number from the frame counts as px. `normal` counts as 0 px for `letter-spacing` and for a gap. `font-weight`: equal numbers. `font-family`: the first family. When one name holds the other, or the page's name is generated by `next/font` or is a system font, it is `not compared`. `width` and `height`: the node's box. Everything else is `not compared: <why>` with both values: a percentage, a gradient, a shadow, another property, `line-height: normal`, a variable that is not in `vars`. The script holds no CSS parser. Changed in build: the first tolerances hid neighboring color tokens and small letter spacings, and a font that a build tool renames gave a wrong `difference`. | user-delegated | intent |
| D-7 | The results that the script gives | For a value with a variable: `difference`, `judgment`, or `not compared: <why>`. For a value without one: `differs`, which the session judges by today's table. Matches are only counted. The script compares `width` with the page's layout width. Not reached: each size, position, space and gap is `not compared: layout <l> px, width <w> px`, and so is the overflow check in its own words. No `frameWidth`: each of these is `not compared: no frame at <w>`, and any other bound mismatch is a `judgment`. A frame of another width in the class: a bound value is compared, because a token does not stretch with the window. Padding is not in this group. The session never replaces a `difference` or `judgment` of a bound value with `follows default` or `follows prior art`. A question for the designer can stand beside the row, never in its place. A `not compared` value is judged by the session under today's rules. When the session named the wrong element or the wrong property, for example `gap` where a margin makes the space, it corrects the node's entry and reads that node again. It never drops the row. Each unused variable is named in the report. Departs from AC-3: the ticket called each mismatch a `difference`. At a width with no frame of its class it stays a `judgment`, because the frame was drawn for another width. | user-delegated | intent |
| D-8 | A bound value that a sentence of the record accepts, or that the customer's theme sets | The row stays a `difference` with both values, and the proof stands beside it: the exact accepting sentence, or the theme line. A review with that proof lists it as a `- held back:` line in `## Notes` and does not block. Without the proof it blocks as today. One sentence changes in `plugins/dev-pipeline/skills/review/SKILL.md` and one in `plugins/review-toolkit/skills/review-lead/SKILL.md`. The operator answered "Yes, all as recommended" on 2026-12-24 to this question. | user-answered | intent |
| D-9 | Waiting, scrolling and the pointer | The script does it for all nodes in one call: scroll, wait for lazy content, the covering test and the pointer test. The nodes share the first half second of waiting. Only a node that still changes waits longer, up to today's 5 seconds. A failed test gives today's label for that node or control alone. A node that another element covers is still compared, and its line names that element. A control that another element covers has no state read. The session fixes the cause and reads only those again with `ids`. | user-delegated | intent |
| D-10 | Focus and hover | Focus: `read` does all controls in the same call, at the frame's own width, and applies today's `:focus-visible` rule. For a control whose focus check fails, the session calls `aim` with `focus: "before"`, presses Tab, and reads with `focus: "held"`. Hover: the script listens for the real pointer. When it enters a control, the script waits for the transitions, checks `:hover` and keeps the values. One `hovered` call returns them. A control that the pointer left too early is `not reached`. When a linked frame draws a state, the session loads that frame's table first, with `state` on its nodes. The script then compares these nodes in that state. Departs from AC-1: the ticket asked for one call per state, and hover needs the input calls and one read after them. | user-delegated | intent |
| D-11 | The three browser paths | The script and its results are the same on all three. A Playwright server that the caller names and `playwright-extension`: `browser_evaluate` on the page's window, and `browser_hover` with the control's selector. Claude in Chrome: `javascript_tool` on the top page with `win` set to the iframe's window, so the script survives each width. It hovers by coordinates, so each control needs one `aim` call first. When the page refuses to be framed, `win` is the page's window. When one long call times out, the session splits it with `ids`. A run that compares from code alone has no page value, and today's rules stand there. Nobody has run the script on any path, and the time limit of `javascript_tool` is not known. | user-delegated | intent |
| D-12 | The form of a result in `browser_evaluate` | Each call passes `format: "string"`. Without it, the server prints JSON with one array item per line. run: `grep -c 'text = JSON.stringify(evalResult.result, null, 2)' node_modules/playwright-core/lib/coreBundle.js` → 1. The lane's 0.0.87 and the setup's 0.0.88 both take `format`. The server also repeats the called code in each result, so the script is pasted once and not in each call. | codebase-derived | fact |
| D-13 | What leaves `SKILL.md` | The overflow script and the bullets that describe how it measures. The steps of scrolling, waiting, settling and the pointer checks, and the property list of the `:focus-visible` rule. `overflowCheck` moves into `page-facts.js` with its logic unchanged. What stays: which widths and states to read, how to reach them, the meaning of each result, the calls of D-5 and the retry of D-9. The headings that `run.sh` quotes keep their names. | user-delegated | intent |
| D-14 | The test of the script | One new suite, `plugins/design-toolkit/skills/frame-compare/page-facts-selftest.sh`. It runs node on the real `page-facts.js` with a small fake window. It fails when node is missing. It has a few cases: the table of one call, each comparison result, the three width cases of D-7, one overflow row and the collected hover values. No browser and no new package. | user-delegated | intent |
| D-15 | Criteria that no test can prove | AC-2 and AC-4 are exempt. Both are only instruction text of the skill. The operator allowed this for pure docs or instruction text ("Delegate wording-only skips"). | user-delegated | intent |
| D-16 | The cost measurement | It stays `PM-1`, which the operator runs after the merge. No session starts it. | user-delegated | intent |
| D-17 | Scope limits | No change to `pr-preflight`, to the way the code side is read, to the 150-call limit or to `run.sh`. The crops stay. Two of their steps change with the reads: the hover crop comes right after `browser_hover`, and it is discarded when `hovered` says that the control was not reached or did not settle. The focus crop comes after `aim` with `focus: "self"`. | user-delegated | intent |
| D-18 | PR title | `feat(design-toolkit): frame-compare reads the page facts in one call per width and compares token values in code`. It has a `Changelog:` trailer. | user-delegated | intent |
| D-19 | Calls that overlap or repeat | A `read` or `aim` stops an earlier `read` or `aim` that still runs in the page, because a call that timed out in the browser tool goes on there. `ids` takes node ids and control numbers, and a call with `ids` runs no overflow check: one `overflowOnly` call gives it. `hovered` needs a `read` of the same window first, and a new `load` or a full `read` drops the kept hover values. Added in build: the split of D-11 needs a rule for the call that timed out, so the script gets a run counter, which acts as a lock. | user-delegated | intent |
| D-20 | How two values are read before the comparison | The color channels are compared times alpha, so that all fully transparent colors are equal. A `value` beside a `var` is used only when the variable's own value is not comparable for that property, so it cannot replace a plain token. Added in build: D-6 and D-5 leave both points open, and each one can give a wrong result. Changed in build: an sRGB color is no longer read from a painted pixel, so the rounding error at low alpha is no longer the reason. | user-delegated | intent |
| D-21 | A token difference with its proof, outside a review | It stays a `difference` in the report and is not offered for posting, as an accepted difference is not. Added in build: D-8 covers only a review, and the question of section 7 needs the same rule. | user-delegated | intent |
| D-22 | A default-state node while a control has the focus | A `read` takes the focus off the page and waits for the transitions before it reads the nodes. A page can keep the focus on a control or give it back. Then a node that is the control, holds it, sits in it or sits beside it is `not compared: focus on the element`, and the other nodes are still compared. Added in build: D-9 has a test for the pointer and none for the focus, so a focus color gave a wrong `difference`; the unit is a focus guard, with the search for nearby controls split out of `controlFor`. | user-delegated | intent |
| D-23 | When the hovers run | At the frame's own width, right after its `read` and before the next width, `load` or full `read`. The call limit keeps its number, and its order now has the hovers before the other widths. Added in build: `hovered` needs the last `read` of the same width, and the old order put hover after all widths. | user-delegated | intent |
| D-24 | A result of the script for a node with a local stub | Section 3 of the skill comes first: the node is `not compared: local stub <file>`, and no result of the script stays when the head moved during the run. Added in build: D-7 lets no other result replace a `difference`, but such a page value does not come from the PR head. | user-delegated | intent |

Options weighed:

- D-1: (a) the Figma MCP tools — no setup, and the session copies the values; (b) the Figma REST API from a script — exact values, but each user needs a token and the lane review may not run it. The agent (user-delegated) chose (a) because it works in each session that can compare today.
- D-2: (a) one table for each frame, with rows that name the variable — a wrong mapping is possible, and unused variables show an omission; (b) one merged table for a screen — two frames can give one variable name two values; (c) a parser of the generated design code — no copying, but free text with new edge cases. The agent (user-delegated) chose (a) because each frame keeps its own values, and two recent parsers grew an edge case in each review.
- D-4: (a) a file that the session pastes once per page load — one more file to read; (b) No new mechanism: a code block in `SKILL.md`, as `overflowCheck` is today — each turn reads it, and a test cannot load it directly; (c) a node script beside the skill — the lane review may not run it; (d) `browser_run_code_unsafe` with a file name — no paste, but Claude in Chrome lacks it and the file must lie inside the server's roots. The agent (user-delegated) chose (a) because all three paths can run it.
- D-5: (a) four functions and a text table — short calls and small results; (b) one function with all inputs in each call — the frame table is pasted at each width; (c) JSON results — several times the size. The agent (user-delegated) chose (a) because the ticket is about the size of the context.
- D-6: (a) equal values match, and a pair that code cannot judge is `not compared` — some values stay with the session; (b) convert percentages, shadows and composite styles too — more tokens covered by a parser that grows; (c) one tolerance for all colors and lengths, and equal font names only — simpler, but it hides neighboring tokens and gives a wrong blocker for a renamed font. The build chose (a) because a hidden mismatch and a wrong blocker both break AC-3.
- D-7: (a) a result word that the session may not replace — the mapping can still be corrected; (b) only print both values and let the session name the result — the room for labels stays. The agent (user-delegated) chose (a) because the ticket asks for it.
- D-8: (a) keep the `difference` with its proof, and do not block — nothing is hidden, and an accepted value can pass; (b) always block — a run whose record accepts the value can never be approved; (c) today's labels `accepted` and `brand theme` — replaces the script's result, against AC-3. The operator chose (a).
- D-9: (a) one shared wait, then wait only for nodes that change — short calls; (b) No new mechanism: today's half second for each node — a screen with 60 nodes needs 30 seconds. The agent (user-delegated) chose (a) because one call now holds all nodes.
- D-10: (a) record during the hover, read once — half of today's hover calls; (b) No new mechanism: one read after each hover, as today — breaks AC-1. The agent (user-delegated) chose (a) because the ticket allows no read per node.
- D-11: (a) one script for all paths — one behavior; (b) only the Playwright paths, and Claude in Chrome keeps today's way — two texts in the skill. The agent (user-delegated) chose (a) because the script needs only a window.
- D-13: (a) move the measuring rules out — the text and the script cannot disagree; (b) keep them as an explanation — each turn reads them again. The agent (user-delegated) chose (a) because AC-4 asks for it.
- D-14: (a) node with a fake window — runs in CI and in the lane, and does not prove a real browser; (b) a headless Chrome in CI — a new dependency; (c) no test — a wrong comparison would be noticed only by a user. The agent (user-delegated) chose (a) because the comparison is behavior.
- D-15: (a) exempt — no test can prove wording; (b) a grep for the sentences — the repo forbids it. The agent (user-delegated) chose (a) because of that rule.
- D-16: (a) a post-merge check, as the ticket says — the operator runs it once; (b) a criterion of the PR — no diff shows it. The agent (user-delegated) chose (a) because the ticket already says so.
- D-17: (a) only what the ticket names, and the two crop steps that depend on it — the cost bar of `PM-1` can still be missed; (b) shrink the preflight and the code reads too — a second subject, and shakedown shares the preflight. The agent (user-delegated) chose (a) because the ticket puts that out of scope.
- D-18: (a) `feat` — a new way to collect and compare; (b) `refactor` — hides a changed result in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.
- D-19: (a) a run counter that stops the earlier call — a few lines, and two calls never move the focus at once; (b) No new mechanism: the deadlines at `plugins/design-toolkit/skills/frame-compare/page-facts.js:324` end the old call alone — it still scrolls and moves the focus during the retry, and spoils its values; (c) refuse a second call while one runs — the session waits for a call it cannot see. The build chose (a) because the retry is then right the first time.
- D-20: (a) compare the channels times alpha, and use the variable's own value when it can be compared — no false difference between two transparent colors, and a typed value cannot hide a mismatch; (b) compare the raw channels and trust the typed value — simpler, with a wrong blocker and a way around the comparison. The build chose (a) because a wrong mismatch is a wrong blocker.
- D-21: (a) in the report, not offered for posting — the same as an accepted difference; (b) offered as a finding — a comment on a value that the team accepted. The build chose (a) because the proof already answers the finding.
- D-22: (a) take the focus away, and guard the nodes where the page keeps it — one call is enough in the usual case, but a field that validates on blur can show its error state; (b) only the guard — nothing on the page changes, but each filled field needs a second call; (c) No new mechanism: `dropFocus` at `plugins/design-toolkit/skills/frame-compare/page-facts.js:393` before the nodes are read — a page that gives the focus back still gives a wrong `difference`. The build chose (a) because the focus reads and `aim` already take the focus away, and a wrong `difference` is a wrong blocker.
- D-23: (a) hover right after the `read` of the same width — no extra call, but a page with many controls leaves fewer calls for the other widths; (b) keep hover last, with a new `load` and `read` before it — the widths come first, but each frame is read twice, against AC-1; (c) keep the hover state for each width in the script — more state, and the window must still go back to that width. The build chose (a) because AC-1 allows one read per width and state.
- D-24: (a) the skill text lets section 3 win — one rule for all results; (b) the script takes a list of stubbed nodes — a new field for something that the session already knows. The build chose (a) because the page value is not the PR's.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: one `read` call returns a line for each mapped node with its values, the overflow result and the focus result, and one `hovered` call returns the values of every control that the pointer entered
AC-2: exempt — only instruction text of the skill about when it calls the Figma tools (D-15)
AC-3: a page value that differs from the frame's variable gives a `difference` row with the variable, its value and the page value, an equal color in another notation gives no row, and a value that code cannot judge gives `not compared` with both values
AC-4: exempt — only instruction text that leaves the skill (D-15)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The functions of `page-facts.js` | contract (D-5) |
| S-2 | A token mismatch in the Differences table | decided (D-7) |
| S-3 | A value that code cannot judge | decided (D-6) |
| S-4 | A selector that matches nothing or several elements | decided (D-5) |
| S-5 | Variables that no node uses, in the report | decided (D-7) |
| S-6 | A control whose hover or focus was not reached | decided (D-10) |
| S-7 | A page that reloads during the run | decided (D-2) |
| S-8 | A run that compares from code alone | out-of-scope — it has no page value, and today's rules stand |
| S-9 | Crops and their posting | out-of-scope — the ticket does not change them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Design frames

Design: none — the change is a skill, its page script and a test, and renders no screen of its own.

## Intake steps

Requirements: the ticket body, amended for D-1, D-7 and D-10 and for a stale word count. spec-reviewer: 4 blockers. D-1, D-4 and D-10 settle three, and D-8 the fourth. The probe ran once and found 6 blocking points. One is now D-8. The other five and three smaller ones changed D-2, D-5, D-7, D-9, D-10, D-11 and D-17.

Split: not triggered. One script, one suite and one skill file, one build session.

Explore: done. Read the skill whole on the tree after #1694, both review skills, the lane's allowlist and browser block, the record of #1679, the results of #1524, and the source of `@playwright/mcp` 0.0.87 and 0.0.88. No browser and no Figma tool ran.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none to move. PM-1 is already a post-merge check.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
