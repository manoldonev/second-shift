# Decision record — #1679 frame-compare reads the page through the operator's own Chrome with Playwright MCP

Receipt: v7

## Summary

In a session with an operator, `frame-compare` drives the operator's Chrome through a Playwright MCP server named `playwright-extension`. Without that server it uses Claude in Chrome, as today. The widths need no iframe and no reload, and each page crop is one call. The lane review keeps its headless browser and its rules. The change is skill text and docs.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which browser an interactive session drives | Playwright MCP in `--extension` mode when its tools are present. Claude in Chrome when they are not. No Chrome DevTools MCP. https://github.com/manoldonev/second-shift/issues/1485#issuecomment-8036238473 | ticket-sourced | intent |
| D-2 | How the session finds the extension server | By its name. The tools are `mcp__playwright-extension__browser_*`, looked up also with a ToolSearch. A Playwright server under another name is not used, because it can be a headless browser or a browser without the operator's logins. A server that the caller names comes first, as today. | user-delegated | intent |
| D-3 | Whether tools or the page can tell the two servers apart | Not without setup. `browser_get_config` exists only with `--caps config`. run: `grep -n "Configuration (opt-in via --caps=config)" node_modules/@playwright/mcp/README.md` → in 0.0.88 line 1254, the group that holds the tool. The extension's README names its entry `playwright-extension`. | codebase-derived | fact |
| D-4 | A session that cannot ask | It never uses `playwright-extension` and never Claude in Chrome. It compares from code, as today, unless the caller names a server. A login token would let the extension connect with no operator present. | user-delegated | intent |
| D-5 | The browser question | It is not asked on the `playwright-extension` path. The server runs on the session's machine and starts the local Chrome, and the operator approves there. Unless the entry holds a token, a connect page opens there. Before the first browser call, one chat line asks the operator to approve the connect page in Chrome. | user-delegated | intent |
| D-6 | Where the Playwright rules live | In section 4, as one procedure that holds the five tool rules of today: widths, pointer, values, focus and hover. "Facts a caller gives" points to it. Both headings that `run.sh` quotes keep their names: "Facts a caller gives" and "When a review loads this skill". | user-delegated | intent |
| D-7 | Which rules of "Facts a caller gives" bind the `playwright-extension` path | Yes: the five tool rules of D-6, and the login-page and missing-data rule (D-11). No: the 150-call limit and its order, "cut no crop file", the one inline screenshot for each frame, the frame's picture as inline data, the absolute path under the scratch dir, `get_metadata` on frame nodes only, the page URL rules, the served-code check, the prior-art changes, and code-only without tools. The sections and the PR preflight answer those, as for Claude in Chrome. A rule that says "when the preflight is skipped" keeps that condition. | user-delegated | intent |
| D-8 | The page crop on the `playwright-extension` path | One `browser_take_screenshot` with the element as `target`, `scale: css` and no `filename`. The result holds the picture and a link to the file. The session moves the file to its section 5 name in the scratchpad. No region math and no `sips`. Departs from the ticket's "What changes": the ticket asked for a file name, and the row gives none, because a name outside the server's roots is refused (D-9). | user-delegated | intent |
| D-9 | Where the server writes a picture | A given name must be inside the workspace root or the output directory. run: `sed -n '/^async function checkFile/,/^}/p' node_modules/playwright-core/lib/coreBundle.js` → `File access denied: … is outside allowed roots`, the same in 0.0.88 and in the lane's 0.0.87. With no name the file goes to the output directory, by default `.playwright-mcp/` in the workspace, which gets a `.gitignore` of `*`. A scratch repo with such a directory showed an empty `git status --porcelain`, and a named file in its root showed as `??`. | codebase-derived | fact |
| D-10 | The file's path in the result | The setup entry passes `--file-paths absolute`, so the link is an absolute path. Without that option the link is relative to the server's workspace root, and the session reads it from its project directory. When no file is there, section 5's "A side with no file" applies. Nobody has run this in a real session. | user-delegated | intent |
| D-11 | A page that does not show the app | On the `playwright-extension` path a login page makes the session ask the operator once to log in in that tab. Then it reads the page again. When the login page is still there, or the data did not load, the two labels of "A page that does not show the app" apply. | user-delegated | intent |
| D-12 | The tab | The session opens the page in a tab of its own with `browser_tabs`, or uses the blank tab that the connection gives. It closes only that tab at the end. It never resizes, reloads or closes a tab that the operator picked. It never calls `browser_close`. | user-delegated | intent |
| D-13 | The extension does not connect | A connection that the operator declines or does not approve in time counts too. The session quotes the error's first line and points to the setup section. It goes to Claude in Chrome, whose browser question names the error and offers one more try. On macOS 27 "Playwright Extension not found" can also mean the missing Files & Folders grant, and the setup section says so. | user-delegated | intent |
| D-14 | The tab is lost during the run | The result then says `Current tab was closed`, or the call fails because its page was closed or detached, such as `Target page, context or browser has been closed`. The server then makes another open tab current, which can be the operator's. So the session never repeats the failed call first: its next browser call opens the page in a new tab. Then it reaches the state again. A later `Current tab was closed` for the same tab is not a second loss. When the tab is lost a second time, it reads the rest through Claude in Chrome with its question. Finished results stay, and the report says which browser read which width. Changed in build: a call that is running when the tab is lost returns only the bare error, and the server prints the closed-tab line in a later result. | user-delegated | intent |
| D-15 | Focus with Chrome behind another app | The server turns on focus emulation for each tab, so `document.hasFocus()` should be true. run: `grep -c "setFocusEmulationEnabled" node_modules/playwright-core/lib/coreBundle.js` → 1, in the setup of each main frame. Nobody has run it with Chrome behind another app. When the check fails, today's rule gives `not compared: focus not reached`. | codebase-derived | fact |
| D-16 | Crops of hover and focus states | The hover crop follows the hover read, before the next `browser_hover`. For the focus crop, one `browser_evaluate` focuses the control again and makes the focus and pointer checks. Then the screenshot is taken, and the focus is removed. A failed check gives no crop for that state. | user-delegated | intent |
| D-17 | A node taller than the viewport | The element screenshot holds the whole node, so its crop is not partial. run: `grep -c "captureBeyondViewport: !fitsViewport" node_modules/playwright-core/lib/coreBundle.js` → 1. A node that a scroll container cuts still gives its visible part, labeled partial. | codebase-derived | fact |
| D-18 | Crops in the lane review | None, as today. Its crop cells stay `no crop: headless browser`. An unattended review posts no picture, so nobody would read them, and each crop spends one of its 150 calls. | user-delegated | intent |
| D-19 | The version | The setup entry names `@playwright/mcp@0.0.88`, the version of the hands-on run. `LANE_BROWSER_PKG` in `run.sh` stays `0.0.87`: its comment asks for an own unattended probe for a new version. The skill checks no version. The README of both versions gives the same parameters for the tools that the skill calls. | user-delegated | intent |
| D-20 | Where the setup is written | A section "Your own Chrome for an interactive comparison" in `docs/live-render.md`. The design-toolkit row of the README links it. The skill's Readiness item links it only when the `playwright-extension` tools are absent, and D-13's error line links it too. The link is the full GitHub URL of that section, because an installed plugin has no `docs/`. No change in onboard. | user-delegated | intent |
| D-21 | What the setup section says | Install the Playwright Extension from the Chrome Web Store. Add the entry once per machine: `claude mcp add playwright-extension --scope user -- npx -y @playwright/mcp@0.0.88 --extension --file-paths absolute --cdp-timeout 120000`. The timeout gives two minutes to approve, not 30 seconds. `--profile-dir-name` for another profile. The macOS 27 grant: "Google Chrome" for the app that hosts the session, under Files & Folders. The token in `PLAYWRIGHT_MCP_EXTENSION_TOKEN` skips the approval, belongs to one profile and is a secret. A page with a frame of another extension can lose its tab. Claude in Chrome stays the choice with no setup. | user-delegated | intent |
| D-22 | What `docs/privacy.md` says | The frame-compare paragraph names the two browsers. For the extension: the connect page, that a token skips it, the tabs you pick and the tabs the session opens, and the browser-wide cookies that a client can read and the skill does not read. It names the page scripts, the resize, clicks, typing, hover and focus. Page snapshots and pictures go to the server's output directory, by default `.playwright-mcp/` in the repo. The session moves its crops to the scratchpad and leaves the rest there. The skill's section 6 sentence "Write no file outside the scratchpad" gets that one exception. | user-delegated | intent |
| D-23 | The report | Item 1 names the browser: the caller's server, `playwright-extension` or Claude in Chrome, and why an earlier choice did not work. Item 4 says that `browser_resize` set the widths, or that the overlay ran, or that the page refused to be framed. | user-delegated | intent |
| D-24 | The skill's own description | The frontmatter names the browser in one clause: the operator's Chrome through Playwright MCP or Claude in Chrome, or a headless browser that the caller names. The sentences elsewhere in the skill that say "Claude in Chrome" for every interactive run get the same correction. | user-delegated | intent |
| D-25 | Tests | None. The change is instruction text and docs, and the repo allows no test for the presence of prose. AC-1 to AC-9 are exempt. The operator allowed this for pure docs or instruction text ("Delegate wording-only skips"). | user-delegated | intent |
| D-26 | The check on a real app | `PM-1`, after the merge. It needs the operator's signed-in Chrome, and no diff can show it. | user-delegated | intent |
| D-27 | PR title | `feat(design-toolkit): frame-compare reads the page in your own Chrome through Playwright MCP`. The `Changelog:` trailer names the setup section and says that nothing changes without the server entry. | user-delegated | intent |

Options weighed:

- D-2: (a) the server's name — no call and no guess, and an entry under another name is not found; (b) any Playwright server, and judge by the page — a common plain `playwright` entry opens a browser with no logins; (c) `browser_get_config` — exact, but only with one more option in the entry; (d) ask the operator — one more question on each run. The agent (user-delegated) chose (a) because the extension's README already uses that name.
- D-4: (a) code-only — as today; (b) use the extension when a token is set — an unattended session would drive the operator's logged-in browser. The agent (user-delegated) chose (a) because the consent of the operator is the reason for this browser.
- D-5: (a) no question — the approval in Chrome answers it; (b) ask as for Claude in Chrome — a second question about the same thing. The agent (user-delegated) chose (a) because the connection is local.
- D-6: (a) one procedure in section 4 — one text to change later; (b) No new mechanism: leave the rules under "Facts a caller gives" and point to them — the interactive reader must sort them from the caller's rules; (c) a second copy — two texts drift. The agent (user-delegated) chose (a) because #1532 changes the same rules next.
- D-7: (a) bind only the tool rules and the page rule — the interactive run keeps its crops and its coverage; (b) bind all of them — no crops, and a stop at 150 calls. The agent (user-delegated) chose (a) because the other rules serve a review that nobody watches.
- D-8: (a) no file name, then move the file — works in each setup; (b) a name inside the repo — an untracked file that the head check then lists; (c) an absolute scratchpad path — refused; (d) `--output-dir` in the setup — the scratchpad differs for each session. The agent (user-delegated) chose (a) because the output directory ignores itself in git.
- D-10: (a) `--file-paths absolute` in the entry — the link is complete; (b) No new mechanism: the relative link alone — depends on the workspace root that the session declares. The agent (user-delegated) chose (a) because nobody has checked that root.
- D-11: (a) ask once to log in — the page side can still be read; (b) label at once — loses a page that the operator can open in seconds. The agent (user-delegated) chose (a) because the operator is there.
- D-12: (a) an own tab — the operator's tab keeps its state and size; (b) the tab that the operator picked — already in place, and the resize and clicks change it. The agent (user-delegated) chose (a) because cookies and local storage reach a new tab too.
- D-13: (a) Claude in Chrome, with one more try offered — no extra question; (b) code-only — loses the page side; (c) stop — loses the run. The agent (user-delegated) chose (a) because the ticket names that fallback.
- D-14: (a) one more try, then Claude in Chrome, after the closed-tab line or a call that fails with its page — a page with such a frame still gets read; (b) the same, after the closed-tab line alone — a repeated call can act on the operator's tab; (c) label the rest `not compared` — loses the page side. The build chose (a) because the iframe path does not use the debugger, and a call that fails with its page prints no closed-tab line.
- D-16: (a) focus again for each crop — one evaluation more per control; (b) no focus crops — the report loses pictures that it has today. The agent (user-delegated) chose (a) because section 5 asks for a pair for each reached state.
- D-18: (a) no crops in the lane — as today; (b) crops as in a session — files that no one reads. The agent (user-delegated) chose (a) because an unattended review posts no picture.
- D-19: (a) name 0.0.88 — the version that was run; (b) `@latest` — an untested version on each start; (c) one version for the lane and the session — needs an unattended probe of the lane first. The agent (user-delegated) chose (a) because only that version has evidence.
- D-20: (a) a section in `docs/live-render.md` — beside the lane's browser; (b) a new page — one more file for ten lines; (c) onboard asks about it — a question for each repo about one machine. The agent (user-delegated) chose (a) because it is the page about looking at the running app.
- D-21: (a) user scope with these options — one entry for all repos; (b) project scope — the profile and the token are personal. The agent (user-delegated) chose (a) because the browser belongs to the person.
- D-22: (a) leave the server's other files and name their place — nothing of the operator's is deleted by mistake; (b) delete them after the run — the directory can hold files of another session; (c) name only the extension — hides the files that stay. The agent (user-delegated) chose (a) because snapshots hold page text.
- D-23: (a) name the browser and the fallback's reason — the reader can judge the page side; (b) No new mechanism: only item 4's overlay line — hides which browser was used. The agent (user-delegated) chose (a) because there are now two.
- D-24: (a) correct each sentence — the text does not contradict itself; (b) only section 1 — a later section would send the session to the iframe. The agent (user-delegated) chose (a) because the skill is read as one text.
- D-25: (a) exempt — no test can prove wording; (b) a grep for the sentences — the repo forbids it. The agent (user-delegated) chose (a) because of that rule.
- D-26: (a) a post-merge check — the operator runs it once; (b) an acceptance criterion — fails each review, because no diff shows it. The agent (user-delegated) chose (a) because it needs a signed-in browser.
- D-27: (a) `feat` — a new way to read the page; (b) `docs` — hides it in a patch. The agent (user-delegated) chose (a) because the repo asks for the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: exempt — only instruction text of the skill about which browser it uses (D-25)
AC-2: exempt — only instruction text of the skill, moved into one procedure (D-25)
AC-3: exempt — only instruction text of the skill about which rules bind (D-25)
AC-4: exempt — only instruction text of the skill about page crops (D-25)
AC-5: exempt — only instruction text of the skill about a failed connection (D-25)
AC-6: exempt — only instruction text of the skill about its tab and a login page (D-25)
AC-7: exempt — only instruction text of the skill about its report (D-25)
AC-8: exempt — only text in `docs/privacy.md` (D-25)
AC-9: exempt — only text in `docs/live-render.md`, the README and the skill (D-25)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The chat line before the connect page | decided (D-5) |
| S-2 | The browser question after a failed connection | decided (D-13) |
| S-3 | A login page in the session's tab | decided (D-11) |
| S-4 | A tab that Chrome takes away | decided (D-14) |
| S-5 | The crop files in the scratchpad | decided (D-8) |
| S-6 | The Readiness and Widths items of the report | decided (D-23) |
| S-7 | The setup section and its link | decided (D-21) |
| S-8 | The privacy paragraph | decided (D-22) |
| S-9 | The lane review's comparison | out-of-scope — its browser, rules and prompt stay as they are |
| S-10 | The page facts in few calls and the token comparison | out-of-scope — #1532 owns them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Design frames

Design: none — the change is skill text and docs, and renders no screen.

## Intake steps

Requirements: the ticket had no acceptance criteria. The agent wrote AC-1 to AC-9 and PM-1 from its text and from the code. spec-reviewer ran once: one blocker and 5 gaps. D-16 already answered the blocker. The gaps changed D-5, D-13, D-21, D-22 and the ticket. The probe ran once on the finished record: no blocking guess-point. Its findings changed D-7, D-14, D-20 and D-22.

Split: not triggered. One skill file and three docs, one build session.

Explore: done. Read the skill whole, its callers, `run.sh`'s browser block and its suite, the privacy and live-render docs, and the records of #1663, #1664 and #1670. Read the source of `@playwright/mcp` 0.0.88 and 0.0.87 and the extension's README. No browser was driven.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 holds the run on a real signed-in page.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
