# Decision record — #1489 frame-compare runs unattended through a headless browser

Receipt: v6

## Summary

`frame-compare` gains a section "Facts a caller gives". With those facts, a session that cannot ask runs the same comparison through a headless Playwright MCP browser. There is no unattended mode. A missing fact follows the rule that the skill has today. The change is skill text and two short descriptions.

Open regions: OR-1, how an unattended session finds a sibling repo's checkout: from the config, else beside the main checkout. OR-2, page screenshots: one for each frame, at its own width.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How the skill knows that it runs unattended | No mode. The section lists facts that a caller's prompt may give. A given fact is used, and the step that finds it is skipped. Inputs: browser server name (optional), PR head SHA (optional), base branch (optional), worktree path (optional), decision record path (optional), ticket text already read (optional), base URL of each started server (optional), scratch dir (optional). Outputs: the results, through the skill's section for reviews. Errors: a missing fact follows today's rule, which is the preflight, a question, or code-only with the reason. The PR preflight is skipped when the head SHA and the worktree are given. Departs from AC-1: the original had a section "Unattended (lane review)" that applies when the session cannot ask. | user-answered | intent |
| D-2 | No page URL, or a login page | The frames are compared from code, labeled code-only. The report gives the reason. Only the page side is missing. Departs from AC-4: the original line was "not reviewed: design fidelity — no page URL", which means that nothing is compared. | user-answered | intent |
| D-3 | How the session keeps inside the review's budget | At most 150 browser and Figma calls. The order is each frame at its own width, then the other widths, then hover and focus. The rest is "not compared: review budget". Finished results stay. The limit applies only when the caller names a browser server. Departs from AC-8: the original said "when the review's turn or time budget runs short", and the session sees neither budget. | user-answered | intent |
| D-4 | Where the frame's values come from | From the same Figma tools as in section 4 of the skill, `get_design_context` and `get_variable_defs` included. AC-6 limits only the pictures. Departs from AC-6: the original said that the frame side comes from `get_metadata` and `get_screenshot`. | user-answered | intent |
| D-5 | Which target and which started server give the page | The session judges. It picks the frontend target that draws the frame's screen, and the started server that serves that app. It uses the names, the URLs and the `start` commands in the config. It then opens the page and checks that it is that screen. | user-answered | intent |
| D-6 | A value that is missing in the target's path | First a literal value from `## Test data`, and the record's route. When a value is still missing, the session opens the path before it and reaches the screen by navigation clicks. When that fails, the result is code-only with "no page URL". An `.env` file is never read. Departs from AC-4: the original replaced only the origin. | user-answered | intent |
| D-7 | Whether the page serves the PR's code | The session checks it from the page. It fetches a file the PR changed, from where the page loads it, and finds a line the PR added. Other code gives code-only. When the check cannot be made, the comparison goes on and the report says so. Departs from AC-3: the original replaced the preflight, which holds this check, with the caller's facts. | user-answered | intent |
| D-8 | A page whose data did not load | The page side of each node is "not compared: page did not load its data". The code is still compared. This applies when a request failed and the page does not show the frame's state. The probe on #1488 found an app that accepts only three ports for its API calls. From: F-27. Departs from AC-7: the original covered only a login page. | user-answered | intent |
| D-9 | Who runs the comparison, and on which model | The review session itself, on its own model. This ticket adds no agent and no model setting. | user-answered | intent |
| D-10 | Prior art in sibling repos | It is read. With a worktree from the caller, the default branch comes from `git ls-remote --symref`, not from `gh api`. With no sibling checkout found, the PR's own repo decides and the report says so. | user-answered | intent |
| D-11 | How the ticket is proven | Every criterion is exempt, because it is skill or description text that no test can prove. PM-1 checks the result on recorded cases. | user-answered | intent |
| D-12 | How the session sees the frame's picture without `curl` | `get_screenshot` with `enableBase64Response: true` returns the picture inline. run: `ToolSearch select:mcp__figma__get_screenshot` → "Set to true ONLY if the agent cannot fetch URLs (no shell access, no HTTP client, …)". With the review's allowlist, run: `claude -p "curl -sSf -o x.png <url>"` → denied. From: F-2 | codebase-derived | fact |
| D-13 | How a width is set | By the browser's resize tool, with no iframe overlay. The session checks `clientWidth` after it. On @playwright/mcp 0.0.87, headless, at 375, 600, 900, 1280 and 1440 px, run: `browser_resize` → `clientWidth` equal to each width | codebase-derived | fact |
| D-14 | How many page reads a width and a state need | One evaluation per width for all nodes. One evaluation for the focus of all controls, with `el.focus({focusVisible: true})`, and Tab only when that check fails. One hover call and one evaluation for each control, because a hover takes one target and no coordinates. The pointer leaves a control by a hover on another element. Each read waits for the transitions inside the evaluation. Over every button of a test page, run: `browser_evaluate` → focus and `:focus-visible` true for each in one call. run: `browser_hover {x:5,y:5}` → "Invalid input: expected string" at `target`. From: F-9, F-10, F-11 | codebase-derived | fact |
| D-15 | Where a named screenshot may go | Only inside the browser server's output dir or workspace root. The scratch dir that the caller names must be that output dir, as #1467 sets it. A screenshot with no file name comes back inline. run: `browser_take_screenshot {filename: <a path outside>}` → "File access denied: … is outside allowed roots". From: F-7 | codebase-derived | fact |
| D-16 | Other text that the change makes wrong | The skill's description and intro, the consumer template and the plugin description. run: `grep -c "interactive only" plugins/second-shift/templates/consumer/SECOND-SHIFT.md` → 1. run: `grep -c "an interactive comparison of Figma frames" plugins/design-toolkit/.claude-plugin/plugin.json` → 1. run: `grep -c "Interactive only" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1. `docs/privacy.md` belongs to #1467. | codebase-derived | fact |
| D-17 | What #1467 must give | Its AC-3 now lists the browser server's name, the base branch and the scratch dir. It also says that the design-frames topic stays although it changed no finding. The intake amended #1467. This build does not touch `run.sh`. run: `grep -c "Leave out a topic that changed no finding" plugins/dev-pipeline/skills/run/run.sh` → 1. From: F-15, F-24 | user-answered | intent |
| D-18 | Sonnet, and a separate agent for the comparison | Not in this ticket. #1524 measures frame-compare and shakedown on Sonnet against Opus. PM-1 runs on Opus only. | user-answered | intent |
| D-19 | What the verdict says about a whole frame with no result | The line of the skill's section for reviews: `not reviewed: design fidelity — <reason>` in the design-frames topic. A single node or width goes into the grouped reasons. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:73. From: F-21 | codebase-derived | fact |
| D-20 | How the PR's file list and the base version are read in the lane | With `git diff --name-only origin/<base>...<head>` and `git show origin/<base>:<path>`, one command each. The review may not run `gh api`. With the review's allowlist, run: `claude -p "gh api rate_limit"` → denied. run: `grep -c "The diff is origin/" plugins/dev-pipeline/skills/run/run.sh` → 1. From: F-16 | codebase-derived | fact |
| D-21 | Which checkout an unattended session uses for a sibling repo | Parked under OR-1. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |
| D-22 | The caller gives the worktree and the browser, but no started server fits the target | Code-only, with the reason "no page URL". The preflight does not run, and the declared URL is not opened, because it can be the operator's own server. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:134 | codebase-derived | fact |
| D-23 | The repo has no `qa-context.md`, or no target in it | The page starts at the base URL of the started server, and the session reaches the screen by the record's route or by clicks. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:37 | codebase-derived | fact |
| D-24 | Whether the lane prints the chat report | Yes, as in every review. The verdict gets only what the section for reviews gives it. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:68 | codebase-derived | fact |
| D-25 | The height of the page when a width is set | The height that the browser had before. Only the width changes. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:150 | codebase-derived | fact |
| D-26 | Whether the session also looks at a picture of the page | Parked under OR-2. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |

Options weighed:

- D-1: (a) no mode, facts from the caller — any caller can use it, and the reader checks each step for its input; (b) a mode set by the browser name — one section to read, and a second path that can drift; (c) a separate skill for the lane — short, and two copies of the comparison rules. No new mechanism: option (a), the skill already takes a start URL in place of a target. The operator chose (a) after they refused a first set of three modes.
- D-2: (a) compare from code — section 3's rule, and no computed value confirms a finding; (b) compare nothing — no wrong findings, and the code differences are lost; (c) code for a login page, nothing for no URL — two rules for one missing side. No new mechanism: option (a). The operator chose (a) because the other reviews do the same.
- D-3: (a) a fixed limit and an order — one number in the text that can need a change; (b) the caller states the limit — one more fact in #1467; (c) no new mechanism, the session judges — a large ticket can end with no verdict. The operator chose (a) because past reviews used at most 78 of 300 turns, so 150 calls leave a margin.
- D-4: (a) the tools of section 4 — more Figma calls for each frame; (b) only the two tools of AC-6 — every color and font is an estimate and is never raised. No new mechanism: option (a). The operator chose (a) because most design differences need those values.
- D-5: (a) the session judges, then proves it — a wrong pick costs a few calls; (b) the names must be equal — every consumer aligns two free-text names; (c) a `role` key in the config — a schema, lint and prompt change outside this ticket. No new mechanism: option (a). The operator chose (a) because it is the ticket's rule, made explicit.
- D-6: (a) open the app and click — a few calls for each screen; (b) code-only at once — the lane would rarely see a page in the reference consumer; (c) the caller resolves the value — env values in a prompt and a log. No new mechanism: option (a), the State rule allows navigation clicks. The operator chose (a) because it reaches more pages.
- D-7: (a) keep the check — about one call for each app; (b) trust the scheduler — blockers about code that is not in the PR; (c) keep it and stop when it cannot be made — built bundles never get a page comparison. No new mechanism: option (a). The operator chose (a) because it is the preflight's rule.
- D-8: (a) treat it like a login page — a real data bug of the PR is in Notes, not a frame finding; (b) compare it as it is — a setup problem gives false blockers. No new mechanism: option (b) — loses the protection from false blockers. The operator chose (a) because the build cannot fix a refused port.
- D-9: (a) the review session now, and a measurement of Sonnet — the Opus price until then; (b) a separate Sonnet agent now — cheapest, and its quality is not measured; (c) a separate Opus agent now — less re-reading at about twice the Sonnet price. No new mechanism: option (a). The operator chose (a) because nobody has measured Sonnet on this task.
- D-10: (a) read them with git — a few git calls for each sibling; (b) the PR's own repo only — blockers that an interactive run holds back. No new mechanism: option (b) — loses the sibling's evidence. The operator chose (a) because the lane then gives the same result as an interactive run.
- D-11: (a) all exempt, PM-1 measures — a wrong sentence shows only in a real run; (b) exempt, plus a script with a selftest — proves the reads only, and changes the interactive path. No new mechanism: option (a). The operator chose (a) because the three earlier slices did the same.
- D-17: (a) amend #1467 now — no code changes; (b) leave it and name it in the receipt — the lane can ship and never open a page. The operator chose (a) because a missing browser name makes the lane code-only.
- D-18: (a) all Sonnet runs in a new ticket for both skills — one place for the numbers; (b) frame-compare in PM-1 and shakedown in a new ticket — numbers in two places; (c) two new tickets — one more to track. The operator chose (a) because shakedown costs more than the comparison.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How an unattended session finds the checkout of a sibling repo for prior art | reversible-default-and-flag |
| OR-2 | Whether the session takes page screenshots beside the computed values | reversible-default-and-flag |

OR-1 default: the checkout that a `servers` entry's `start` command names, else a directory beside the main checkout whose remote is the repo that `## Sources` names. With neither, the PR's own repo decides. The agent chose it, because the interactive rule needs the operator or a list of the listeners. To reverse it, change one sentence of the skill.

OR-2 default: one inline page screenshot for each frame, at the frame's own width, compared by eye with the frame's picture. It can show a missing or an extra element that the computed values do not show. Each one counts toward the 150 calls. The agent chose it. To reverse it, remove one sentence of the skill.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12

AC-1: exempt — skill and description text; no test can prove it (D-11)
AC-2: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-3: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-4: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-5: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-6: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-7: exempt — skill text; no test can prove it (D-11)
AC-8: exempt — skill text; no test can prove it (D-11)
AC-9: exempt — skill text; no test can prove it (D-11)
AC-10: exempt — skill text; no test can prove it (D-11)
AC-11: exempt — skill text; no test can prove it; PM-1 runs it (D-11)
AC-12: exempt — skill text; no test can prove it (D-11)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The facts that a caller's prompt gives the skill | contract (D-1) |
| S-2 | Report when no page was reached | decided (D-2) |
| S-3 | Report when the page is a login page | decided (D-2) |
| S-4 | Report when the page's data did not load | decided (D-8) |
| S-5 | Report when the page serves other code | decided (D-7) |
| S-6 | Report when the call limit is reached | decided (D-3) |
| S-7 | The verdict's line for a frame with no result | decided (D-19) |
| S-8 | The skill's description, the consumer template, the plugin description | decided (D-16) |
| S-9 | Crop pictures on the PR | out-of-scope — a review that cannot ask posts no picture. |
| S-10 | The lane's prompt and grants | out-of-scope — #1467 owns `run.sh`. |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with 3 blockers and 10 gaps. The interview and the code resolved them. The implementability probe covered every criterion and found no blocking point. Its 5 guess-points became D-22 to D-26.

Split: not triggered. No epic label and one deliverable in one skill file.

Explore: done. Read the skill, the PR preflight, the review prompt and grants in `run.sh`, the servers contract, the `qa-context.md` template and the probe result on #1488. Measured the turns of past reviews and the cost of past comparisons.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. PM-1 was already in its own section.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: lane-session-walkthrough opus 6 · browser-tool-contract opus 6 · caller-supplied-facts opus 6 · outcome-to-verdict-matrix opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 2 (D-8, D-17)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | lane-session-walkthrough | Four steps of the skill have no covering criterion (`SKILL.md:83,109,176,228`) | already-had | already had — D-6, D-10 |
| F-2 | lane-session-walkthrough | The review cannot run the `curl` that fetches the frame's picture (`SKILL.md:228`) | new | became D-12 |
| F-3 | lane-session-walkthrough | The `.env` question has no branch for a session that cannot ask (`SKILL.md:83`) | already-had | already had — D-6 |
| F-4 | lane-session-walkthrough | A started server has no role (`run.sh:1176`) | already-had | already had — D-5 |
| F-5 | lane-session-walkthrough | The overlay and pointer rules do not map to the browser's tools (`SKILL.md:150,155`) | already-had | already had — D-13 |
| F-6 | lane-session-walkthrough | The review prompt states no turn or time limit (`run.sh:2534,312`) | already-had | already had — D-3 |
| F-7 | browser-tool-contract | A named screenshot outside the output dir is refused (playwright-mcp 0.0.87 probe) | new | became D-15 |
| F-8 | browser-tool-contract | A headless resize gives the exact layout width at five widths (probe) | already-had | already had — D-13 |
| F-9 | browser-tool-contract | One hover call takes one target and no coordinates (probe) | new | became D-14 |
| F-10 | browser-tool-contract | One evaluation can focus and read every control (probe) | new | became D-14 |
| F-11 | browser-tool-contract | A read right after a hover returns the start value of the transition (probe) | new | became D-14 |
| F-12 | browser-tool-contract | A redirect to a login page shows in the navigation result (probe) | not material | not material — the session sees a login page when it checks the screen |
| F-13 | caller-supplied-facts | No producer gives a server's role, and config-lint refuses the key (`config-lint.sh:337`) | already-had | already had — D-5 |
| F-14 | caller-supplied-facts | Three example configurations give three outcomes for the page URL (`extension-points.md:270`) | already-had | already had — D-5, D-6 |
| F-15 | caller-supplied-facts | The browser server's name is in no prompt and not in #1467's list (`run.sh:1403`) | new | became D-17 |
| F-16 | caller-supplied-facts | The file list needs `gh api`, and the prompt gives a base branch instead (`SKILL.md:35`) | new | became D-20 |
| F-17 | caller-supplied-facts | The other two reviews pass none of the lane's facts (`review/SKILL.md:237`) | already-had | already had — D-1 |
| F-18 | caller-supplied-facts | The ticket's text on crops and widths is older than the skill (`SKILL.md:150,218`) | already-had | already had — D-13, D-16 |
| F-19 | outcome-to-verdict-matrix | An approve passes the checker although no frame was compared (`verdict-check.sh`) | not material | not material — #1467 AC-4 keeps the verdict contract unchanged |
| F-20 | outcome-to-verdict-matrix | A session past its limit ends with no verdict (`run.sh:2544`) | already-had | already had — D-3 |
| F-21 | outcome-to-verdict-matrix | Two texts give two lines for a whole frame with no result (`SKILL.md:71,73`) | new | became D-19 |
| F-22 | outcome-to-verdict-matrix | The ticket and the skill end differently with no page (`SKILL.md:89,132`) | already-had | already had — D-2 |
| F-23 | outcome-to-verdict-matrix | Figma and render failures end in different reasons (`run.sh:1412,1414`) | not material | not material — the caller's own reason stands, and #1467 keeps it |
| F-24 | outcome-to-verdict-matrix | The lane prompt drops a topic that changed no finding (`run.sh:1542`) | new | became D-17 |
| F-25 | premortem | Values read from a screenshot are never raised as differences (`SKILL.md:201`) | already-had | already had — D-4 |
| F-26 | premortem | A page can load its bundle from the operator's daily server (#1488, Ports) | already-had | already had — D-7 |
| F-27 | premortem | A page whose API calls failed gives false blockers (#1488, Ports) | new | became D-8 |
| F-28 | premortem | Two reviews past their limit end the run with no verdict (`run.sh:2571`) | already-had | already had — D-3 |
| F-29 | premortem | Every review can end with no page URL, hidden as a normal note (`extension-points.md:270`) | already-had | already had — D-5, D-6 |
| F-30 | premortem | The prior-art step needs `gh api`, which the review may not run (`SKILL.md:176`) | already-had | already had — D-10 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | P-1 | When the Unattended section applies | open; the ticket says "the session cannot ask"; lean: the caller names a browser server |
    | P-2 | Which Target and which started server give the page URL | open; a server entry has no role, a Target has a kind; lean: the session matches them by judgment |
    | P-3 | A Target path with a value the session does not have | open; the skill says ask the operator or use the start URL; lean: start from the app's origin and navigate by clicks |
    | P-4 | No page or a login page: compare the code, or compare nothing | open; AC-4 conflicts with section 3; lean: code-only |
    | P-5 | The review budget | open; the session sees neither the 300 turns nor the 3600 s; lean: a countable bound and an order of work |
    | P-6 | Where the frame's values come from | open; AC-6 names only get_metadata and get_screenshot; lean: section 4's tools stay |
    | P-7 | The served-code check | open; AC-3 drops the preflight that holds it; lean: keep it through a page fetch |
    | P-8 | Whether the lane prints the report of section 6 | open; the shared section prints it, AC-9 reads as no; lean: follow the shared section |
    | P-9 | Prior art in sibling repos | open; gh api and lsof are not granted to the review; lean: the PR's own repo only |
    | P-10 | How the ticket is proven | open; earlier slices exempt skill prose; lean: exempt, PM-1 measures it |

    Facts held before the pool:

    - The probe passed on @playwright/mcp 0.0.87: a direct resize gave an exact clientWidth at 375, 768 and 1280, so no iframe overlay is needed.
    - The probe measured 2 turns per width, 2 turns per hover and 41 turns for a Tab walk.
    - The skill sets focus with el.focus({focusVisible: true}) and uses Tab only when the check fails.
    - get_metadata on a page node passed the tool-result cap in the probe. Ask for frame nodes only.
    - browser_take_screenshot takes a target element, a filename and a css scale, so no cut is needed to see one element.
    - The review allowlist has no curl, no gh api and no lsof. It has git, jq and gh pr view.
    - The review prompt forbids pipes, so the skill's plansDir read cannot run as written. The caller gives the record's path.
    - Since the crop change the skill uses no screencapture and no Figma web app. AC-6 and the Why text are out of date there.
    - A started server's line holds its name, base URL and ready URL.
    - "interactive only" is also in the consumer template SECOND-SHIFT.md and in design-toolkit's plugin.json description.
    - An RS-n frame cell can hold a bare node id, which the lane prompt already explains.
    - The skill's section for reviews holds the rule for reading the PR body later and the rule that no picture is posted.
    - No knowledge source is declared in this repo.

</details>
