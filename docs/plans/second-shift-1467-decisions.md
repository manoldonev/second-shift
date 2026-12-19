# Decision record — #1467 The lane review runs frame-compare in a headless browser

Receipt: v6

## Summary

On a lane ticket with design frames, the figma design family and servers that `run.sh` starts, the review spawn gets a pinned headless Playwright MCP server through `--mcp-config`. It also gets the grants for that server and for `design-toolkit:frame-compare`. The review prompt then tells the session to load the skill and follow its sections "Facts a caller gives" and "When a review loads this skill", and gives it those facts. The verdict contract does not change: a comparison that could not run is reported in words.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The capture channel of the lane review | Playwright MCP, run headless. The consumer's render harness cannot capture widths, hover, focus or computed styles. Claude in Chrome needs an operator. | user-answered | intent |
| D-2 | How the browser reaches the review session | `run.sh` writes an MCP config file into `$SCRATCH` before each review spawn and passes it as `--mcp-config`. The build gets none. Pass 1 and the plain review spawn through `plain-review.sh` and get none. `--strict-mcp-config` is not passed, so the Figma servers the review loads today still load. Inputs: the run's scratch dir, the server name and the pin of D-21. Outputs: a JSON file with one `mcpServers` entry `lane-browser`, command `npx` with args `-y @playwright/mcp@0.0.87 --headless --isolated --output-dir <$SCRATCH>`, passed to the review spawn only. Errors: a failed write of the file ends the run as `env-scratch-dir`, as the config copy beside it does. A server that fails to start leaves the review without browser tools, and the skill reports that in words. run: `grep -c -- '--mcp-config' plugins/dev-pipeline/skills/run/run.sh` → 0; `grep -n 'terminal env-scratch-dir' plugins/dev-pipeline/skills/run/run.sh` → the config-copy write in `spawn()` | user-delegated | intent |
| D-3 | What arms the browser | All three of these: the record has `RS-n` rows, the design family is `figma`, and `servers_wanted` holds. A frame link in the ticket alone arms nothing. Once armed, the skill reads frames from the record and the ticket alike. | user-delegated | intent |
| D-4 | The review grants | Under the D-3 condition, `review_allowlist` adds `mcp__lane-browser__*`, `Skill(design-toolkit:frame-compare)` and `Skill(design-toolkit:frame-compare *)`. The build allowlist and the Figma grants are unchanged. The `[F20]` case still passes, because it matches a bare `,Skill,`. run: `gh issue view 1488 --json comments` → the probe ran with these grants and `permission_denials` was empty in all three runs | user-delegated | intent |
| D-5 | The review prompt's frame sentence | Under the D-3 condition, only the middle sentence "Compare each screen with its frame." of the echo at `run.sh:1420` changes. It becomes an instruction to load `design-toolkit:frame-compare` with the Skill tool and follow its sections "Facts a caller gives" and "When a review loads this skill". The prompt gives the browser server's name `lane-browser`, the PR head, the base branch, the worktree path, the record's path, each started server's base URL, the scratch dir and the ticket `$ISSUE` as the ticket the review read. It adds the sentences of D-19, D-20 and D-23. It says that the `### Design frames` topic of `## Notes` stays although it changed no finding. Without the D-3 condition, the old sentence stays. The render-command sentence with `render-unavailable` and the `frames-unlocatable` sentences stay word for word. `run.sh` holds no copy of the skill's results-to-verdict rule. run: `git show origin/main:plugins/design-toolkit/skills/frame-compare/SKILL.md \| grep -n '^## '` → 45: Facts a caller gives, 113: When a review loads this skill. From: F-19 | user-delegated | intent |
| D-6 | The verdict contract | Unchanged. The four line-3 reasons of `verdict-check.sh` and the reason handling of `run.sh` stay. A comparison that could not run is a "not reviewed: design fidelity — <reason>" line in the `### Design frames` topic of `## Notes`, which an approve may carry. A design-toolkit without `frame-compare` is such a reason. No design-toolkit at all already fails the seat dispatch as `seat-unavailable`. On an `RS-n` ticket, no Figma tool or a frame that cannot be opened stays `frames-unlocatable`. run: `grep -n 'frames-unlocatable' plugins/dev-pipeline/tools/verdict-check.sh` → 60: one of the four reasons | user-delegated | intent |
| D-7 | The docs | `docs/live-render.md` gains the frontend `servers` entry of D-24, says the review gets a headless browser on the started servers, and corrects each statement that AC-2 and AC-3 make untrue, such as the tool grants at line 183. `docs/privacy.md` names the pinned headless Playwright MCP browser, fetched from the npm registry by `npx`, and its isolated temporary profile. It says the browser drives the installed Google Chrome. It says that screenshots and snapshots go to the run's scratch dir, which the run archives into its state dir. run: `grep -n 'scratch.tar' plugins/dev-pipeline/skills/run/run.sh` → the scratch dir is archived to `$STATE/scratch.tar` at every exit. From: F-23, F-24 | user-delegated | intent |
| D-8 | The version pin | 0.0.87, the version #1488 passed with. A newer version needs its own probe run first. run: `gh issue view 1488 --json comments --jq '.comments[-1].body'` → `version: 0.0.87` | user-delegated | intent |
| D-9 | A browser left running after a killed review | `reap` stays as it is. #1488 killed the review the way `reap` does and found no headless Chrome left. run: `gh issue view 1488 --json comments --jq '.comments[-1].body'` → `leftover-after-kill: no`; TERM to claude and its one direct child, then the KILL check after 10 s | user-delegated | intent |
| D-10 | The scope of this slice | Out: the stored login (#1490), arming on a ticket-only frame link, removing the render-command step, the design-fidelity reviewer seat, the manual `/dev-pipeline:review` and review-lead (#1454), and crops (#1455). #1489 and #1454 are closed. | user-delegated | intent |
| D-11 | The wait for the browser server to start | No change: `MCP_TIMEOUT` is not set. #1488 measured a 2 s cold start with an empty npm cache, under the 30 s default. run: `gh issue view 1488 --json comments --jq '.comments[-1].body'` → `cold-start: 2` | user-delegated | intent |
| D-12 | Which started server is the page | The prompt gives each started server's name and base URL, as the server lines already do. The skill's "The page URL" rule picks the page's server. A `servers` entry gains no role field. run: `grep -n 'base URL http://localhost' plugins/dev-pipeline/skills/run/run.sh` → `SERVER_LINES` holds `- $n: base URL http://localhost:$port; ready URL $ready` | user-delegated | intent |
| D-13 | The review's time and turn caps | Unchanged: 3600 s and 300 turns. The skill stops at 150 browser and Figma calls and reports the rest as "not compared: review budget". #1488's normal run took 66 turns. run: `grep -n 'reviewTimeoutSeconds' plugins/dev-pipeline/skills/run/run.sh` → `.run.reviewTimeoutSeconds 3600` | user-delegated | intent |
| D-14 | The suite that holds the new case | `run-servers-selftest.sh` builds configs with the figma provider, `servers` and a render command, which the armed case needs. Its fake claude records each spawn's args and copies a handed config file, so the MCP config file needs the same copy to check its content. run: `grep -n 'config-seen' plugins/dev-pipeline/skills/run/run-selftest-lib.sh` → the fake copies `$SECOND_SHIFT_CONFIG` to `config-seen-$n.json` | codebase-derived | fact |
| D-15 | The test form of AC-4 | holds. The existing `verdict-check` and run-verdict selftests keep passing. The words reported in `## Notes` are session prose that no bash test proves. | user-answered | intent |
| D-16 | The test form of AC-6 | exempt. AC-6 is docs prose, and the repo's no-prose-presence-guards rule forbids a grep test. | user-answered | intent |
| D-19 | The PR account during the comparison | The prompt says the review may not read the PR body and the PR's comments yet, as `run.sh:1471` orders. The skill then names no sibling PR and counts a difference as accepted only from the ticket or the record. run: `git show origin/main:plugins/design-toolkit/skills/frame-compare/SKILL.md \| sed -n 117p` → a caller can say that it may not read the PR body and the PR's comments yet | user-answered | intent |
| D-20 | The verdict effect in the prompt | The prompt says that a comparison that could not run is a "not reviewed: design fidelity — <reason>" line and does not block an approve by itself. It says `render-unavailable` is only for the render command, and a frame finding is a `[blocker]`. | user-answered | intent |
| D-21 | Where the pin and the server name live | One `run.sh` constant holds `@playwright/mcp@0.0.87` and the name `lane-browser`. No config key is added. | user-answered | intent |
| D-22 | A machine without Google Chrome | The server uses its default browser, the installed Google Chrome. No `--browser` flag is passed. Without Chrome, the browser calls fail and the skill compares from code only, with its reason in the verdict. D-7 documents the dependency. run: `gh issue view 1488 --json comments --jq '.comments[-1].body'` → 0.0.87 drives the installed Google Chrome by default | user-answered | intent |
| D-23 | The 150-word cap on `## Notes` | Accepted as it is. The prompt tells the review to write the `### Design frames` topic compactly, counts without prose. `verdict-check.sh` is unchanged. PM-1 shows the real size. | user-answered | intent |
| D-24 | The frontend server's port | The frontend `servers` entry takes the fixed port its backend allows, which can be the harness's own `webServer` port. The harness then does not run during a lane run. Its `start` command points it at the backend entry's port. The run already refuses a port another process holds. Departs from AC-6: "Its port differs from the harness's own `webServer` port and from the operator's daily dev port, and it calls the lane's backend." The operator's consumer repos use fixed ports. | user-answered | intent |

Options weighed:

- D-1: (a) Playwright MCP, headless — no telemetry, loads a stored login, run by `run.sh`; touches #1485, which now weighs its `--extension` mode; (b) Playwright MCP for the lane, #1485 unchanged — two browser tools in one skill if #1485 picks DevTools; (c) Chrome DevTools MCP for both — no stored-login import, usage statistics on by default; (d) wait for #1485 — the unattended work waits on an interactive research ticket. The operator chose (a) because one tool for both paths stays possible.
- D-2: (a) `run.sh` writes `--mcp-config` for the review spawn — one tested path that owns the version and the flags; (b) the consumer's project `.mcp.json` — nothing proves it is there; (c) a design-toolkit plugin `.mcp.json` — it starts in every session, interactive ones included. No new mechanism: none found — `grep -c -- '--mcp-config' run.sh` → 0, and `plain-review.sh` passes only `--strict-mcp-config`. The agent, on the operator's delegation, chose (a) because only it gives the review alone a pinned browser.
- D-3: (a) RS rows, the figma family and `servers_wanted` — no Jira read by `run.sh`, no boot for a ticket that only links a frame; (b) `run.sh` parses the ticket for frame links — impossible under jira, and it arms a ticket whose record disarmed it; (c) the Figma grant keys on the provider — it grants on records that disarm the ticket. The agent, on the operator's delegation, chose (a) because the record is already the arming switch under a provider.
- D-4: (a) the server prefix and both Skill forms — the skill is called with a PR argument; (b) the exact Skill form only — denied when the skill gets an argument. The agent, on the operator's delegation, chose (a) because `Skill(name)` is an exact match.
- D-5: (a) switch the sentence only under the arming condition — the prompt never names a skill the session cannot load; (b) switch it for every ticket — claude-design, no-servers and ticket-only cases are told to load a skill they have no grant for; (c) copy the results-to-verdict rule into `run.sh` — two copies drift. The agent, on the operator's delegation, chose (a) because the grants and the sentence then share one condition.
- D-6: (a) all four reasons and their triggers stay; every other case is words — no new verdict rule; (b) no browser or no app maps to `render-unavailable` — a new stop under an old name; (c) drop `render-unavailable` and `frames-unlocatable` — breaks the ticket's AC-3. The agent, on the operator's delegation, chose (a) because the operator ruled no new verdict rule.
- D-7: (a) document the frontend entry and the browser in the two docs, and correct the statements the change makes untrue — the docs match the run; (b) document only what AC-6 names — line 183's grant statement stays untrue. No new mechanism: (a) is the existing `servers` contract, at `docs/live-render.md` "Servers the run starts". The agent, on the operator's delegation, chose (a) because a doc the change makes false is a defect.
- D-8: (a) the version #1488 passed with — the lane runs what was probed; (b) the latest at build time — unprobed. The agent, on the operator's delegation, chose (a) because a probe pass is the only evidence the version works unattended.
- D-9: (a) follow #1488's killed run — no change unless measured; (b) a process-group kill of every review spawn now — a new mechanism for an unmeasured failure, which would not reach Chrome's own group anyway. No new mechanism: `reap` at `run.sh:354-358`. The agent, on the operator's delegation, chose (a) because the probe measured the exact kill sequence and found no leftover.
- D-10: (a) the scope as listed — one run.sh slice that fits one build session; (b) fold the login or the manual review in — overruns one session. The agent, on the operator's delegation, chose (a) because each excluded part has its own ticket.
- D-11: (a) follow #1488's cold start, and set `MCP_TIMEOUT` only when it exceeds 30 s — no change unless measured; (b) set `MCP_TIMEOUT` now — a timeout for an unmeasured delay; (c) pre-warm `npx` in `run.sh` before the review — a second writer of the npx cache. No new mechanism: the default 30 s wait of `--mcp-config` under `-p`. The agent, on the operator's delegation, chose (a) because the probe measured 2 s.
- D-12: (a) the existing server lines, with the pick in the skill — no config change; (b) a role field on `servers` entries — a new config key; (c) `run.sh` guesses the frontend by name — fragile. No new mechanism: the server lines in `SERVER_LINES`. The agent, on the operator's delegation, chose (a) because the skill can test each base URL for the app page.
- D-13: (a) caps unchanged, the skill reports frames past the budget — no new knob; (b) raise the caps when the browser is armed — a new option on unmeasured cost. No new mechanism: `run.reviewTimeoutSeconds` already exists for an operator who needs more. The agent, on the operator's delegation, chose (a) because #1488 measured 66 turns.
- D-15: (a) holds — the existing selftests keep proving the contract; (b) a behavior test — none can fail without the change for an AC that forbids change; (c) exempt — nothing re-proves the contract. The operator chose (a) because the contract must stay proven.
- D-16: (a) exempt — docs prose; (b) a grep guard — the writing-tests rule forbids it. The operator chose (a) because the rule forbids prose-presence guards.
- D-19: (a) the prompt withholds the PR account — the skill's own switch, run.sh's reading order holds, only the review prompt changes; (b) let the skill read it — the author's framing reaches pass 2, against `run.sh:1471`. No new mechanism: (a) uses the switch at SKILL.md:117. The operator chose (a) because it keeps run.sh's reading order.
- D-20: (a) add one sentence on the verdict effect — AC-4 becomes words the session reads, one echo, covered by AC-5's prompt case; (b) leave it to the skill — the render-unavailable sentence beside it can turn a dead page into needs-work and `env-not-ready`. The operator chose (a) because it makes AC-4 visible to the session.
- D-21: (a) a `run.sh` constant — no consumer config change, a new version is a PR with its own probe; (b) a config key — a schema entry, a lint and a reader, and consumers could pin an untested version. No new mechanism: (a). The operator chose (a) because no present caller needs another version.
- D-22: (a) the default Chrome, documented — no extra install, a missing Chrome is reported in words; (b) pin bundled Chromium with `--browser chromium` — a new install prerequisite of about 150 MB on every lane machine, never probed. No new mechanism: (a). The operator chose (a) because the reference machine has Chrome and the failure is already reported.
- D-23: (a) accept the cap, and the prompt asks for a compact topic — no new mechanism, a long review may retry once and end review-unbound; (b) exempt the topic in `verdict-check.sh` — departs from AC-4 and changes the contract for every review; (c) drop the always-keep sentence — departs from AC-3 and loses a clean comparison's counts. No new mechanism: (a). The operator chose (a) because it keeps AC-4's frozen contract.
- D-24: (a) any free port, which may reuse the harness's port — departs from AC-6, docs only, works on the reference consumer; (b) keep AC-6 as written — the reference consumer must change its backend's CORS list first. The operator chose (a), adding that their consumer repos use fixed ports, so AC-6's separate-port rule is moot.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: with frames, the figma family and servers, the review spawn's args carry `--mcp-config`, and the file names one server `lane-browser` running `npx -y @playwright/mcp@0.0.87 --headless --isolated --output-dir <scratch>`; the build's, pass 1's and the plain review's args carry none
AC-2: under the same condition the review allowlist carries `mcp__lane-browser__*` and both `Skill(design-toolkit:frame-compare)` forms, and the build allowlist carries none of them
AC-3: under the same condition the review prompt carries the load-the-skill sentence naming "Facts a caller gives" and "When a review loads this skill", the facts of D-5 and the sentences of D-19, D-20 and D-23, in place of "Compare each screen with its frame."; with claude-design, no frames or no servers it keeps the old sentence; the `render-unavailable` and `frames-unlocatable` sentences are unchanged
AC-4: holds — the existing `verdict-check` and run-verdict selftests keep passing, so the four reasons and their terminals are unchanged
AC-5: the run-servers case that proves AC-1 to AC-3 fails at the record commit and passes at the head
AC-6: exempt — docs prose; the no-prose-presence-guards rule forbids a grep test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The MCP config file handed to the review | contract (D-2) |
| S-2 | The review allowlist | decided (D-4) |
| S-3 | The review prompt's frame sentence and facts | decided (D-5) |
| S-4 | The verdict's not-reviewed line in Notes | decided (D-6) |
| S-5 | run.sh terminals and exit codes | decided (D-6) |
| S-6 | The frontend `servers` guidance in live-render.md | decided (D-24) |
| S-7 | The browser lines in privacy.md | decided (D-7) |
| S-8 | The build session's args and prompt | decided (D-2) |
| S-9 | Headless Chrome left after a review | decided (D-9) |
| S-10 | Pass 1 and the plain review sessions | decided (D-2) |
| S-11 | The config schema | out-of-scope — this slice adds no key; the login key is #1490. |
| S-12 | The `### Design frames` topic against the Notes cap | decided (D-23) |
| S-13 | A lane machine without Google Chrome | decided (D-22) |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-servers-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`

## Intake steps

Requirements: the ticket body as written. This is a re-intake of the 14 December record, which predated the ticket's 17 December rewrite and #1488's results. spec-reviewer: no blockers, five warnings. Its warnings became D-19 to D-24 and the facts of D-5 and D-21. The implementability probe ran on the finished record.

Split: not triggered. The ticket is already a slice of the #1449 split, carries no epic label and has one deliverable.

Explore: done. Read the review spawn, `review_allowlist`, the review prompt, `reap` and `servers_wanted` in run.sh, plus frame-compare's caller sections, verdict-check.sh, live-render.md, privacy.md and #1488's results comment.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC is post-merge only. PM-1 and PM-2 were already under the body's Post-merge checks.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: spawn-wiring-and-test-seam opus 6 · external-tool-contracts opus 6 · process-lifecycle opus 6 · prompt-skill-handshake opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | spawn-wiring-and-test-seam | Only the build and review go through `spawn()`, so a review-only flag joins `extra` (`run.sh:2397-2401`). | already-had | already had — D-2 |
| F-2 | spawn-wiring-and-test-seam | Pass 1 and the plain review take argv from `plain-review.sh args` with `--strict-mcp-config` (`plain-review.sh:113`). | already-had | already had — D-2 |
| F-3 | spawn-wiring-and-test-seam | The arming condition can be evaluated at the review spawn; no Skill grant exists today (`run.sh:1083,1579`). | already-had | already had — D-3 |
| F-4 | spawn-wiring-and-test-seam | `spawn()` rewrites the config copy in `$SCRATCH` before every spawn (`run.sh:2416-2422`). | already-had | already had — D-2 |
| F-5 | spawn-wiring-and-test-seam | The fake claude records args per spawn but not an MCP config file's content (`run-selftest-lib.sh:170-176`). | already-had | already had — D-14 |
| F-6 | spawn-wiring-and-test-seam | "Compare each screen with its frame." is the middle sentence of one echo (`run.sh:1420`). | already-had | already had — D-5 |
| F-7 | external-tool-contracts | Without `--strict-mcp-config`, `--mcp-config` servers load beside every other scope (docs `cli-reference.md`). | not material | not material — intended, so the Figma servers still load |
| F-8 | external-tool-contracts | A same-named user-scope server could shadow the browser server (docs `mcp.md`). | not material | not material — `lane-browser` is run.sh's own distinctive name |
| F-9 | external-tool-contracts | `mcp__<name>__*` and both Skill forms are the documented grant syntax (docs `permissions.md:234`). | already-had | already had — D-4 |
| F-10 | external-tool-contracts | A named screenshot may land in the worktree, not `--output-dir` (0.0.87 README). | not material | not used — did not hold: #1488 wrote screenshots under `--output-dir`, checkout clean |
| F-11 | external-tool-contracts | 0.0.87 defaults to the installed Chrome channel and ships no browser (`coreBundle.js`). | already-had | already had — D-22 |
| F-12 | external-tool-contracts | Under `-p`, a server slower than `MCP_TIMEOUT` is lost silently (docs `cli-reference.md`). | already-had | already had — D-11 |
| F-13 | process-lifecycle | A normal review exit leaves closing the browser to claude and Playwright (`run.sh:365,375`). | already-had | already had — D-9 |
| F-14 | process-lifecycle | `reap` signals only claude's direct children; KILL on npx never reaches Chrome (`run.sh:354-358`). | already-had | already had — D-9 |
| F-15 | process-lifecycle | Playwright puts Chrome in its own process group; only its signal handlers close it (`coreBundle.js`). | already-had | already had — D-9 |
| F-16 | process-lifecycle | A trap can archive the scratch dir while the browser still shuts down (`run.sh:360-362`). | not material | not material — partial files in an archived scratch dir harm nothing |
| F-17 | process-lifecycle | A Chrome leaked by a SIGKILLed run is never swept, unlike the run's servers (`run.sh:1169-1176`). | not material | not material — only an uncatchable kill of run.sh leaks it |
| F-18 | process-lifecycle | Review screenshots build up in `$SCRATCH` and a later build can read them (`run.sh:2401`). | not material | not used — did not hold: with a named server the skill cuts no crop files |
| F-19 | prompt-skill-handshake | The skill's "ticket text the caller already read" fact has no supplier in the prompt (SKILL.md:56). | new | became D-5 |
| F-20 | prompt-skill-handshake | The prompt omits the skill's switch that withholds the PR account (SKILL.md:117). | already-had | already had — D-19 |
| F-21 | prompt-skill-handshake | verdict-check passes an approve with a not-reviewed Notes line (`verdict-check.sh:60,88-90`). | already-had | already had — D-6 |
| F-22 | prompt-skill-handshake | The `### Design frames` topic counts against the 150-word Notes cap (`verdict-check.sh:97-104`). | already-had | already had — D-23 |
| F-23 | prompt-skill-handshake | AC-2 and AC-6 make several live-render.md statements untrue, the grant line 183 among them (`docs/live-render.md:183`). | new | became D-7 |
| F-24 | prompt-skill-handshake | privacy.md names no npx registry fetch, headless profile or scratch.tar (`docs/privacy.md:9`). | new | became D-7 |
| F-25 | premortem | Screens behind a login compare from code only until the stored login lands (SKILL.md:84). | not material | not material — the stored login is #1490, out of scope |
| F-26 | premortem | The pinned version downloads at connect time and needs Chrome installed (`~/.npm/_npx`). | already-had | already had — D-22 |
| F-27 | premortem | A review killed at its bound may leave Chrome running (`run.sh:354-376`). | already-had | already had — D-9 |
| F-28 | premortem | 150 browser calls on top of a normal review may hit the 300-turn cap (`run.sh:2546`). | already-had | already had — D-13 |
| F-29 | premortem | The AC-5 selftest proves the grant strings, not that the calls are allowed (`run-selftest-lib.sh:170`). | not material | not used — did not hold: #1488 ran these grants with no denials |
| F-30 | premortem | A frontend entry on a held port ends the run `env-not-ready` before the build (`run.sh:1164`). | already-had | already had — D-24 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Capture channel | Playwright MCP headless (carried: user-answered 12-14); the ticket body now states it |
    | D-2 | How the browser reaches the review | run.sh writes an MCP config into $SCRATCH before each review spawn, passes --mcp-config; one server; no --strict-mcp-config; build, pass 1 and plain review get none (carried) |
    | D-3 | What arms it | RS rows AND figma family AND servers_wanted (servers set, not --handoff); ticket-only links do not arm (carried) |
    | D-4 | Grants | review allowlist adds mcp__<name>__*, both Skill forms; build and Figma grants unchanged (carried) |
    | D-5 | Prompt | REWRITE: section names "Facts a caller gives" + "When a review loads this skill"; facts: server name, head, base, worktree, record path, server base URLs, scratch dir; Design frames topic stays; old sentence otherwise. OPEN: PR-account switch, verdict-effect sentence |
    | D-6 | Verdict contract | unchanged (carried) |
    | D-7 | Frontend server + docs | OPEN: AC-6 port rule vs #1488 ports departure; how FE points at BE; Chrome dependency in privacy text |
    | D-8 | Pin | FACT now: 0.0.87 (#1488 comment). OPEN: where it lives (run.sh constant vs config key) |
    | D-9 | Leftover browser | FACT now: leftover-after-kill no, so reap unchanged |
    | D-10 | Scope | carried; #1489 and #1454 closed |
    | D-11 | MCP_TIMEOUT | FACT now: cold-start 2 s, so no change |
    | D-12 | Page server pick | carried; the skill's "The page URL" owns it |
    | D-13 | Caps | carried; the skill's 150-call limit and not compared: review budget |
    | D-14 | Suite | run-servers-selftest.sh (carried fact) |
    | D-15 | AC-4 test form | holds (carried) |
    | D-16 | AC-6 test form | exempt (carried) |
    | D-17/D-18 | #1488 waits | RETIRED: #1488 closed with results |
    | new | Notes 150-word cap vs Design frames topic | OPEN |
    | new | Chrome dependency (no Chrome on the machine) | OPEN |

</details>
