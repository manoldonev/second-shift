# Decision record — #1490 The lane review's headless browser uses a stored login

Receipt: v6

## Summary

An optional `design.liveRender.storageState` key gives the lane review's headless browser a stored login. When the file exists, `run.sh` passes it to the pinned Playwright MCP server with `--storage-state`. When it is missing, the run logs one line and goes on. The key reaches config-lint, the schema, the doctor, onboard, the grill and the docs, as `servers` did.

The change ships on code review and the model-free selftests. No replay or scored run belongs to it. PM-1 stays a post-merge check that no PR must meet.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What binds "the session never reads the file" | A prompt promise. `run.sh` never puts the file's path or contents in the review prompt, and a selftest asserts it. No Read deny is added. Departs from AC-2: the AC said "The session never reads the file"; this binds the review prompt only. | user-answered | intent |
| D-2 | The review's browser MCP config and the missing-file check | Checked at each review spawn that writes `lane-browser.mcp.json`, only when `browser_armed` holds. A file restored mid-run takes effect at the next round. Inputs: the resolved storageState path (optional). Outputs: when the file exists, the server's args gain `--storage-state <absolute path>` beside `--headless`, `--isolated` and `--output-dir`. Errors: none — a missing file leaves the flag out, logs one line naming the path, and the run goes on. Departs from AC-3: the AC said "logs one line" without saying when; it logs one line per armed review spawn. | user-answered | intent |
| D-3 | Path form of `design.liveRender.storageState` | Relative or absolute. A value that starts with `/` is used as is. Any other value joins onto the main checkout, as `envFile` does. A `~` is not expanded. Inputs: `design.liveRender.storageState` (string, optional). Outputs: the absolute path that `run.sh` and the doctor check. Errors: config-lint refuses a non-string value; a missing file takes the D-2 and D-4 paths. From: F-27. Departs from AC-1: the AC said "resolved against the main checkout as `envFile` is"; an absolute path is now used as is. | user-answered | intent |
| D-4 | When the doctor warns | Whenever the key is set and the file is missing at the resolved path, as doctor section 7.2 warns about an envFile. No gate on `servers` or the provider. | user-answered | intent |
| D-5 | What onboard and the config grill add | Onboard's liveRender question also asks whether the frontend needs a login and where the harness keeps its storage-state file. The grill's missing-liveRender advice names `storageState?` beside `servers?`. No new grill row. | user-answered | intent |
| D-6 | A file that exists but is malformed, expired or for another origin | The existing outcome. No validity, expiry or origin check is added. A malformed file makes every browser tool error. An expired cookie or a wrong origin serves a login page, which frame-compare reports as a non-blocking `not reviewed` note. From: F-9, F-10, F-19, F-20, F-22, F-23, F-25, F-26 | user-answered | intent |
| D-7 | `docs/privacy.md`'s lane-browser bullet | Amended. It says that with `design.liveRender.storageState` set, the browser loads that stored login, cookies and local storage, at the start of each review. From: F-2. Departs from AC-6: the AC named only `docs/live-render.md`. | user-answered | intent |
| D-8 | The armed review's browser tool grant | Kept as `mcp__lane-browser__*`. A shrink would not close the path, since `browser_evaluate` stays and reads cookies and local storage. Credential handling by the session is out of scope. From: F-15, F-18 | user-answered | intent |
| D-9 | AC-6's test and where its text goes | AC-6 is exempt from a test, and the review reads the diff. The text goes in `docs/live-render.md`'s "The headless browser" bullet. Worktree trap 2 gains a pointer to the key. | user-answered | intent |
| D-10 | The pinned browser server takes the flag | `@playwright/mcp@0.0.87` stays pinned and takes `--storage-state` beside `--isolated`. No `--caps` is added. run: `npx -y @playwright/mcp@0.0.87 --help` → "--storage-state <path> path to the storage state file for isolated sessions." | codebase-derived | fact |
| D-11 | config-lint's liveRender key list | The literal key list refuses the key today, so it gains `storageState`, with a valid and an invalid fixture. run: `bash plugins/dev-pipeline/tools/config-lint.sh <valid-liverender-servers.json plus storageState>` → "✗ design.liveRender: unknown keys" | codebase-derived | fact |
| D-12 | The schema parity selftest | It walks the schema and needs no edit for a plain optional string. A green run is its share of AC-4. run: `sed -n 28,33p scripts/config-schema-parity-selftest.sh` → overrides only for `command`, `servers` start and readyUrl, and testRunners | codebase-derived | fact |
| D-13 | The config reader registry | `check-config-shadowing.sh` gains a run.sh reader row for `design.liveRender.storageState`, as `servers` has. run: `grep -n "design.liveRender.servers" plugins/dev-pipeline/tools/check-config-shadowing.sh` → 32: "skills/run/run.sh\|design.liveRender.servers\|the servers a render needs". From: F-1 | codebase-derived | fact |
| D-14 | configVersion and migration doc | No configVersion bump and no migration doc. A new optional key is not a removal. run: `bash scripts/check-configversion-migration-doc.sh` → "[configversion] unchanged (3) — no migration doc required. PASS." From: F-5 | codebase-derived | fact |
| D-15 | An empty-string `storageState` | An empty string means unset: no flag, no log line, no doctor warning. This mirrors the `envFile` guard in run.sh and the doctor. run: `grep -n '\[ -n "\$ef" \]' plugins/dev-pipeline/skills/run/run.sh` → 1090: `[ -n "$ef" ] && [ ! -f "$MAIN_ROOT/$ef" ] \|\| continue` | codebase-derived | fact |

Options weighed:

- D-1: (a) prompt promise — no new mechanism; a selftest asserts the prompt; a session could still Read the file; (b) a Read deny in the review's settings — partial, since `Bash(jq *)` still reads it; (c) deny Read and narrow `Bash(jq *)` — risks the review's other jq reads; (d) drop the sentence — a departure with no code. The operator chose (a) because no reader of the file exists and a bypassable deny guards nothing.
- D-2: (a) per armed spawn — no new mechanism; one line per round; nothing on tickets without frames; (b) once at launch — misses a mid-run restore and logs on unarmed tickets; (c) once per run when armed — needs run-scoped state and ignores a restore. The operator chose (a) because the check sits where the flag is decided.
- D-3: (a) relative or absolute — one branch in run.sh and the doctor; a departure from AC-1; (b) relative only — no new mechanism; a pasted absolute path fails quietly; (c) relative plus a lint rule refusing absolute — blocks the documented absolute override. The operator first chose (b), then chose (a) after F-27 showed `docs/live-render.md` recommends an absolute override.
- D-4: (a) whenever the key is set — no new mechanism; mirrors section 7.2; warns on repos that never arm the browser; (b) only with servers and the figma family — a second copy of `browser_armed` in the doctor. The operator chose (a) because AC-4 points at the servers precedent.
- D-5: (a) the onboard question and the grill advice — no new grill row; mirrors 45583cd8; (b) also a note when servers has no storageState — noise for login-free frontends; (c) also a finding for a missing file — duplicates the doctor. The operator chose (a) because it mirrors the precedent.
- D-6: (a) the existing outcome — no new mechanism; a stale login can go unseen until the Notes or PM-1; (b) a jq validity check per spawn — catches only a malformed file; (c) validity plus a doctor expiry and origin warning — parses the file in two tools and still misses a localStorage token's expiry. The operator chose (a) because refreshing is out of scope.
- D-7: (a) amend the bullet — only viable option; one sentence; (b) leave it — the privacy statement stays false. The operator chose (a).
- D-8: (a) keep the full grant — no new mechanism; frame-compare's redaction rule guards accidents; (b) grant the named tools only — every armed review; a new frame-compare tool needs a run.sh edit; (c) named tools only when the flag is added — a second grant shape to test. The operator chose (a) because `browser_evaluate` stays either way.
- D-9: (a) exempt, in "The headless browser" bullet — no test; beside the browser that loads the file; (b) exempt, in "Reference harness shape" — further from the browser; (c) a grep test — a prose-presence guard the test rules forbid. The operator chose (a).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: config-lint accepts `design.liveRender.storageState` as a relative or an absolute string and refuses a non-string value, through a valid and an invalid fixture
AC-2: an armed review's written MCP config carries `--storage-state` with the absolute path when the file exists, for a relative and an absolute value, and the review prompt holds neither the path nor the contents
AC-3: with the file missing, the armed review's MCP config has no `--storage-state`, the run log holds one line naming the path for each armed review spawn, and the run reaches its verdict
AC-4: the doctor warns when the key is set and the file is missing, and the grill's missing-liveRender advice names `storageState`
AC-5: a `run*-selftest.sh` case that fails without the change shows the path in the written MCP config only when the file exists
AC-6: exempt — prose in `docs/live-render.md` and `docs/privacy.md`; the review reads the diff (D-9)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `design.liveRender.storageState` config key | contract (D-3) |
| S-2 | The review's `lane-browser.mcp.json` server args | contract (D-2) |
| S-3 | The run log line for a missing file | decided (D-2) |
| S-4 | The review prompt | decided (D-1) |
| S-5 | The doctor warning for a missing file | decided (D-4) |
| S-6 | config-lint messages and fixtures | decided (D-11) |
| S-7 | Onboard's liveRender question and the grill advice | decided (D-5) |
| S-8 | The review outcome with a bad or stale state | decided (D-6) |
| S-9 | `docs/privacy.md` lane-browser bullet | decided (D-7) |
| S-10 | `docs/live-render.md` text on the stored login | decided (D-9) |
| S-11 | `docs/config-schema.md` design row | decided (D-3) |
| S-12 | The armed review's browser tool grant | decided (D-8) |
| S-13 | Creating or refreshing the login | out-of-scope — the ticket's Out of scope section excludes it. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/second-shift/skills/doctor/tools/doctor-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: no blockers and five warnings. The interview closed them in D-1, D-2, D-3, D-5 and D-6. The implementability probe ran on the finished record: every AC covered, one guess-point, settled from the code in D-15.

Split: not triggered. The ticket has no epic label and one deliverable, and the register holds nine intent decisions.

Explore: done. Read run.sh's lane-browser spawn and review allowlist, config-lint, the schema, the doctor, the grill, the parity selftest and the pinned server's `--help`.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 was already a post-merge check.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: servers-parity-trace opus 6 · upstream-flag-semantics opus 6 · session-secret-boundary opus 6 · origin-and-lifecycle opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 2 (D-7, D-8)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | servers-parity-trace | The servers precedent also touched `check-config-shadowing.sh`, onboard SKILL.md and three selftests (`git show --stat 45583cd8`) | new | became D-13 |
| F-2 | servers-parity-trace | `docs/privacy.md:10` says the lane browser runs with none of the user's logins | new | became D-7 |
| F-3 | servers-parity-trace | The parity selftest stays green with the key in the schema only (`scripts/config-schema-parity-selftest.sh:28-33`) | already-had | already had — D-12 |
| F-4 | servers-parity-trace | config-lint refuses the key today (`config-lint.sh:330`) | already-had | already had — D-11 |
| F-5 | servers-parity-trace | A new optional key needs no configVersion bump or migration doc (`scripts/check-configversion-migration-doc.sh`) | new | became D-14 |
| F-6 | servers-parity-trace | The flag applies only when `browser_armed` holds (`run.sh:1586`) | already-had | already had — D-2, D-4 |
| F-7 | upstream-flag-semantics | The pinned README documents `--storage-state` for isolated sessions (`README.md:460`) | already-had | already had — D-10 |
| F-8 | upstream-flag-semantics | The server reads the file lazily, at the first tool call of each session (`lib/coreBundle.js`) | already-had | already had — D-2 |
| F-9 | upstream-flag-semantics | A malformed or missing file makes every tool call error for the session (probe `malformed.json`) | new | became D-6 |
| F-10 | upstream-flag-semantics | Expired cookies drop silently and wrong-origin storage loads without error (probe `dump.json`) | new | became D-6 |
| F-11 | upstream-flag-semantics | The server never writes back to the storage-state file (`stat` before and after) | not material | not material — no decision moves; the lane writes nothing |
| F-12 | upstream-flag-semantics | 0.0.88 has the same flag, and a CLI path is not resolved by the server (`npm view`) | not material | not material — AC-2 already passes an absolute path |
| F-13 | session-secret-boundary | Nothing stops the review from reading the file; Read has no path limit (`run.sh:1602`) | already-had | already had — D-1 |
| F-14 | session-secret-boundary | A Read deny could be asserted by a selftest (`plain-review.sh:46-55`) | already-had | already had — D-1 |
| F-15 | session-secret-boundary | Browser tools can read the login whatever Read allows (`run.sh:1605`, README core tools) | new | became D-8 |
| F-16 | session-secret-boundary | Screenshots of logged-in pages persist in the run's `scratch.tar` (`run.sh:188`) | not material | not material — stays local under the gitignored state dir |
| F-17 | session-secret-boundary | Only frame-compare's redaction rule guards the posted verdict (`frame-compare/SKILL.md:41`) | not material | not material — the existing rule covers accidents; unattended frame-compare posts nothing |
| F-18 | session-secret-boundary | The browser grant could shrink to the tools frame-compare names (`frame-compare/SKILL.md:89-102`) | new | became D-8 |
| F-19 | origin-and-lifecycle | The lane frontend's origin is `http://localhost:<port>`, which can differ from the harness port (`run.sh:1184`) | new | became D-6 |
| F-20 | origin-and-lifecycle | localStorage applies only to its exact origin; a mismatch is silent (probe `probe.cjs`) | new | became D-6 |
| F-21 | origin-and-lifecycle | A launch-only check can pass while a later round finds the file gone (`run.sh:2446-2450`) | already-had | already had — D-2 |
| F-22 | origin-and-lifecycle | Expired and wrong-origin states give the same non-blocking note (`frame-compare/SKILL.md:86`) | new | became D-6 |
| F-23 | origin-and-lifecycle | A doctor or run.sh check could compare origins and expiry with the servers (`doctor.sh:518-530`) | new | became D-6 |
| F-24 | origin-and-lifecycle | The browser's storage tools are opt-in, but Read is unlimited (`run.sh:1602`) | already-had | already had — D-1 |
| F-25 | premortem | An expired login goes unseen across runs while lanes approve (probe `origin-probe.mjs`) | new | became D-6 |
| F-26 | premortem | A state minted on another port shows a login page on the first run (`docs/live-render.md:120-124`) | new | became D-6 |
| F-27 | premortem | An absolute path, which `docs/live-render.md:244-246` recommends, resolves as missing (`run.sh:1090`) | already-had | became D-3 |
| F-28 | premortem | AC-2's "never reads" is unenforced; a Read deny is an option (`run.sh:437-447`) | already-had | already had — D-1 |
| F-29 | premortem | The key is accepted where the browser is never armed (`run.sh:1083`) | already-had | already had — D-4 |
| F-30 | premortem | The pinned server supports the flag with `--isolated` (`run.sh:1584-1585`) | already-had | already had — D-10 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | What "the session never reads the file" binds | open: a prompt promise (path and contents never in the prompt) vs a Read deny rule; review allowlist has bare Read and Bash(jq *) (run.sh:1601) |
    | D-2 | When the missing-file line is logged | open: per review spawn when the browser is armed vs once per run at launch |
    | D-3 | Path form | open: relative to the main checkout only, joined as $MAIN_ROOT/$p like envFile (run.sh:1090) vs absolute also accepted vs a lint rule refusing absolute |
    | D-4 | Doctor warning gating | open: whenever the key is set and the file is missing (mirrors section 7.2, doctor.sh:518-530) vs only with servers |
    | D-5 | What the grill and onboard add | open: advice text and onboard question only (as servers did, 45583cd8) vs a new grill note |
    | D-6 | A file that exists but is invalid or expired | open: the existing outcome (frame-compare `not compared: login page served`, a non-blocking `not reviewed` line) vs a jq validity check |
    | F | Pinned @playwright/mcp 0.0.87 takes --storage-state for isolated sessions | run: `npx -y @playwright/mcp@0.0.87 --help` → "--storage-state <path> path to the storage state file for isolated sessions" |
    | F | The browser MCP config is written on every review spawn, only when browser_armed | run.sh:2446-2450, browser_armed at run.sh:1586; one review spawn per round (run.sh:2575) |
    | F | config-lint keeps an explicit liveRender key list; the schema's liveRender is additionalProperties false | config-lint.sh:331; schema liveRender object |
    | F | The parity selftest walks the schema; a plain optional string needs no override | scripts/config-schema-parity-selftest.sh:27-45 |
    | F | Testing plan: ships on code review and model-free selftests; PM-1 stays post-merge; no replay or scored run | operator, #1458 requirement 3 |
    | F | spec-reviewer: no blockers; five warnings (D-1, D-2, D-3, D-5, D-6) |  |

</details>
