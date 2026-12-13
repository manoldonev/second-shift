# Decision record — #1466 run.sh starts the servers a render needs and stops only what it started

Receipt: v6

## Summary

On a ticket whose record has design frames, `run.sh` starts each server listed under `design.liveRender.servers`. It starts them once per run, before the first build, and stops their process groups at every exit. Before the smoke and the review, it checks that each server's port is held by the group it started. The reference consumer needs no change: its backend entry is configured on the fixed port its harness already calls.

Open regions: OR-1, a server is not restarted when the head moves within a run.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | When the servers start and stop | Once per run. They start before the first build, only when the record at its first commit has RS-n rows. They stay up through build, smoke and review in every round. They stop at every exit of the run. | user-answered | intent |
| D-2 | One server or a list, and what the head check checks | A list: `design.liveRender.servers[]`. Before the smoke and before each review spawn, each entry's port must be held by the process group `run.sh` started for it. The worktree must be at the head sha: `sync_to_remote` asserts it before the checks, and the same check runs again before the smoke and before each review spawn, ending the run `env-worktree-diverged` when it fails. A sibling backend is not checked against the PR head. Departs from AC-2: the ticket said "the server is checked to serve the PR head before it is used". Changed in build: a check, a smoke or a first review session can move HEAD after `sync_to_remote`, and a review re-spawn skips it, so AC-2's "before each use" needed the check at each use; it adds no new unit of mechanism. | user-delegated | intent |
| D-3 | What the interactive rule means for `run.sh` | `run.sh` starts servers only for sessions it spawns itself. A `--handoff` run that ends `build-handoff` starts no server. `/dev-pipeline:review` and the interactive skills do not change. | user-answered | intent |
| D-4 | How started servers are stopped | Each server starts in its own setsid process group. Its group id is recorded at the issue level, `run-<issue>/servers`, beside `red-tree`, because `$STATE` is per launch. Stop sends TERM to the group, then KILL after 10 s. It runs from `terminal()` and each HUP/INT/TERM trap, never an EXIT trap. After the claim, a live recorded group for this ticket is stopped first, under D-18 and D-19. run: `grep -n 'STATE="$LOG_DIR\|^RED_TREE_MARK' run.sh` → 318: STATE=.../run-$ISSUE/$RUN_ID; 726: RED_TREE_MARK=.../run-$ISSUE/red-tree. From: F-10, F-28 | user-answered | intent |
| D-5 | How a port is chosen and reaches its users | Each entry's `port` is one fixed port `N`; no range. `run.sh` substitutes it as `{port}` in that entry's `start` and `readyUrl`. A port another process holds ends the run `env-not-ready`, as D-8 says. The build and review prompts name each server's URL. No port environment variable is exported, because no present consumer reads one. The reference consumer configures its backend entry as `3000`, the port its harness calls, so it needs no change. From: F-5, F-26. Departs from AC-1: "a port placeholder or allowed range. A free port is picked where the consumer allows one". Changed in build: the operator answered review blocker B1 — a moved port never reached the render and smoke, and no consumer uses a range. | user-answered | intent |
| D-6 | Where the env file is configured and what `run.sh` does with it | `servers[].envFile`, plus an optional `servers[].envTemplate`, both in the committed config and resolved against the main checkout, never the worktree. `run.sh` substitutes `{envFile}` in `start`. In preflight, before the claim: a missing `envFile` with an existing `envTemplate` is copied from the template, and the copy is logged. With both missing, the run ends `env-not-ready`. An existing file is never overwritten. From: F-27 | user-answered | intent |
| D-7 | Where a start command runs, and who prepares the sibling checkout | The start command runs in the ticket worktree, like every lane. It creates any sibling worktree, installs, builds and picks the ref itself. `run.sh` only starts, probes, checks and stops the process group. What the command leaves on disk is the consumer's to clean up. | user-answered | intent |
| D-8 | What happens when a server fails to start | The run ends `env-not-ready` (exit 2, no round spent), naming the server and its log at `$STATE/server-<name>.log`. Each of these ends it: a start command that exits early, or a `readyUrl` not ready within `run.laneTimeoutSeconds`. So do no free port in the range, and a listener on the port outside the started group. Servers already started are stopped first. A foreign listener is never reused and never killed. | user-answered | intent |
| D-9 | What doctor and onboard do with the new keys | config-lint checks the shape: unique names, a valid port, `{port}` in `start` and `readyUrl`, and the new keys in its closed lists. doctor reports an `envFile` that is missing on the machine with no `envTemplate` to copy. onboard's grill notes `readyProbe` set with no `servers`: the operator starts that service. onboard's existing `design.liveRender` question also asks which servers the render needs that the harness does not boot, and drafts a `servers` entry for each; the grill's missing-`liveRender` advice names `servers`. The schema, `docs/config-schema.md` and `docs/live-render.md` document the keys. No `configVersion` bump. run: `grep -n -i "additive" docs/migrations/README.md` → 15: Additive, non-breaking schema changes do NOT bump configVersion. From: F-20. Changed in build: AC-5 asks that onboard be updated with the new keys, and the readyProbe note alone left onboard's draft and advice silent on `servers`; the change adds prose to an existing question, no new unit of mechanism. | user-delegated | intent |
| D-10 | AC ids for the ticket's requirements | Requirements 1–6 are labeled AC-1..AC-6 in the ticket body, in their order, with their text kept. | user-answered | intent |
| D-11 | Test form of AC-4 | AC-4 holds. A selftest case proves that a `--handoff` run starts no server. It is tagged on a test task and kept off the fails-without-the-change check. | user-answered | intent |
| D-12 | Test form of AC-6 | AC-6 is exempt. The run*-selftest cases that AC-1 to AC-3 name prove it. | user-answered | intent |
| D-13 | A consumer-side change | Out of scope, and not assumed anywhere. The design works with a consumer's harness as it stands, through a fixed-port entry (D-5). No consumer ticket is filed. | user-answered | intent |
| D-14 | How a selftest exercises a started server | A model-free case can start a stub server with `python3 -m http.server` on a random port, wait on a curl loop, and check the process afterward. The existing detach case checks only the run's own session, so a server in its own setsid group needs its own case. run: `grep -n "(y3)" run-claim-selftest.sh` → 299: expect env-not-ready "(y3) an HTTP 404 from the readyProbe is not ready". From: F-12, F-23 | codebase-derived | fact |
| D-15 | The `servers[]` config entry | Under `design.liveRender`. Inputs: `name` (string, required, unique), `start` (string, required, takes `{port}`, optional `{envFile}`), `port` (integer, required, one fixed port), `readyUrl` (string, required, takes `{port}`), `envFile` (string, optional, main-checkout-relative), `envTemplate` (string, optional, needs `envFile`). Outputs: a started server per entry, its URL named in the build and review prompts, and its group id recorded at `run-<issue>/servers`. Errors: config-lint refuses a missing required key, a duplicate name, an invalid range, or a missing `{port}`. `run.sh` ends `env-not-ready` on each start failure D-8 lists and on a missing env file D-6 names. It refuses `env-lsof` when `lsof` is missing (D-23). | user-answered | intent |
| D-16 | Where a new `design.liveRender` key must be registered | The schema object is closed, config-lint has a closed key list, and check-config-shadowing lists run.sh's liveRender reads. check-dispatchers-and-readers fails a schema key that nothing reads, and the schema-parity selftest derives its invalid cases from the schema. run: `grep -n "liveRender" plugins/dev-pipeline/tools/check-config-shadowing.sh plugins/dev-pipeline/tools/config-lint.sh` → shadowing:30-31; config-lint.sh:330 closed list. From: F-19 | codebase-derived | fact |
| D-17 | Every exit path of a claimed run | Every exit after the start goes through `terminal()` or a HUP/INT/TERM trap. The only EXIT trap is set and cleared inside the fails-without-the-change check. run: `grep -n "^trap \|trap .*EXIT\|trap - EXIT" run.sh` → 354-356 HUP/INT/TERM; 964 and 972 set EXIT; 984 `trap - EXIT` | codebase-derived | fact |
| D-18 | When a launch stops a live recorded group for its ticket | Only after this launch's claim succeeds, right before it starts its own servers. A launch refused before the claim never touches the ticket's servers. | user-answered | intent |
| D-19 | What a recorded group must show before it is signalled | The record holds the pgid, the group leader's start time and the start command. `run.sh` signals the group only when `ps` shows the same leader start time and command. On a mismatch it logs the mismatch, drops the record and kills nothing. | user-answered | intent |
| D-20 | What a `--handoff` launch does about servers | It skips the env-file check, the template copy and the stale-group stop, as well as the start. It writes nothing outside its worktree and signals nothing. | user-answered | intent |
| D-21 | Which URL the prompts name for each server | Each server line names its base URL `http://localhost:<port>` and its substituted `readyUrl`, each labeled. Only the build prompt and the review session's prompt carry the lines. The blind pass-1 and plain sessions do not. | user-answered | intent |
| D-22 | How the pre-claim env-file check decides that servers will start | It runs only when `servers` is set and the record read through `record_text` has RS-n rows. Before FIRST exists, `record_text` reads the pushed tip or the receipt, so a ticket with no frames is never refused over a missing env file. run: `grep -n "^record_text\|^FIRST=" run.sh` → 493: record_text reads the pushed tip or the receipt when FIRST is empty; 2125: FIRST is set after the claim | codebase-derived | fact |
| D-23 | What happens when the port-ownership reader is missing | The ownership check reads the listener with `lsof`. When servers will start and `lsof` is not on PATH, the run refuses before the claim with its own tool slug, `env-lsof`, as the two existing tool refusals do. run: `grep -n "env-perl\|env-hash-tool" run.sh` → 341: terminal env-perl; 2329: terminal env-hash-tool | codebase-derived | fact |

Options weighed:

- D-1: (a) once per run, triggered by RS-n rows — one boot, idle servers during builds; (b) around each render step — no idle servers, a 20–30 s boot per round, and no server for the build's own renders; (c) once per run, triggered by `design.provider` — boots on tickets that render nothing. The operator chose (a) because every render needs the server and the backend does not change with the head.
- D-2: (a) a list, each port checked against the started group — covers the frontend #1467 needs, more schema; (b) one backend server object — a later move to a list is a breaking config change; (c) No new mechanism: keep `readyProbe` (run.sh:1022) — loses the epic's goal, since the operator still starts the backend. The operator chose (a) because an array avoids a later schema break. For the head check: (a) rely on `sync_to_remote` (plugins/dev-pipeline/skills/run/run.sh:1714) alone — a HEAD moved by a check, the smoke or a first review session goes unseen, and a review re-spawn never re-syncs; (b) assert HEAD equals `HEAD_SHA` inside `servers_check`, before the smoke and each review spawn — one comparison, only when servers started; the build chose (b) because it puts the check at each use AC-2 names with the least code.
- D-3: (a) handoff starts nothing, proven by a selftest — the operator keeps starting servers for interactive work; (b) handoff starts servers and leaves them up — contradicts the rule and nothing stops them; (c) drop the rule — nothing catches a later regression. The operator chose (a) because it makes the rule testable.
- D-4: (a) process group plus an issue-level record, stale group stopped at launch — no orphan blocks the next run; (b) a stale group refuses the run — a manual kill after every killed run; (c) no record — a SIGKILL'd run orphans its server. The operator chose (a) because it reuses the existing setsid pattern.
- D-5: (a) range, first free port, `{port}` substituted, env vars exported — the consumer must read the env var; (b) fixed port only — no free port, departs from the free-port clause; (c) template placeholders `{port:<name>}` — sessions see the port only in their prompt. The operator first chose (a). Reopened once, because a consumer change is ruled out (D-13): (a) fixed port, no env export — works unchanged for the reference consumer; (b) fixed port, keep the env export — a mechanism with no reader; (c) reuse a foreign listener — departs from the ownership check. The operator chose (a) in the second question because it needs no consumer change. Reopened after review blocker B1, a moved port that the render and smoke never saw: (a) one fixed port, no range — a taken port ends `env-not-ready`, departs from AC-1's free-port clause, deletes the moving-port path; (b) add `{port}` to the render command, `smokeCommand` and `readyProbe` — keeps ranges, adds a placeholder to three commands for a feature no consumer uses; (c) accept the gap — the smoke can pass against the wrong server. No new mechanism: (a) removes one. The operator chose (a) because no consumer configures a range.
- D-6: (a) `envFile` plus `envTemplate`, copied by `run.sh` in preflight — keeps the key and the pre-claim check, writes one file into a sibling checkout; (b) the start command copies it — no key, no pre-claim check; (c) `envFile` only, doctor prints the copy command — the operator copies once by hand. The operator chose (a), which is the copy they suggested.
- D-7: (a) the command owns the checkout, the build and the ref — smallest; (b) `run.sh` makes and removes a sibling worktree — more keys and code; (c) run in the main checkout's parent — invites building under the operator's live server. No new mechanism: (a) is the existing lane cwd. The operator chose (a) because it is the smallest mechanism.
- D-8: (a) reuse `env-not-ready` — wrappers see no change; (b) a new slug `env-server-start` — easier to grep, touches the slug table; (c) spend a checks-red attempt — the build cannot fix the environment. The operator chose (a) because it reuses the existing environment refusal.
- D-9: (a) one check per tool, with onboard's draft silent on `servers` — leaves AC-5's "onboard … updated with the new keys" unmet, since only the grill note mentions them; (b) lint and docs only — departs from R5; (c) one check per tool, plus a `servers` line in onboard's existing `design.liveRender` question (plugins/second-shift/skills/onboard/SKILL.md:183) and in the grill's missing-`liveRender` advice (plugins/second-shift/skills/onboard/tools/config-grill.sh:227) — onboard drafts the entries it is told about, no new question or code path; (d) No new mechanism: keep the readyProbe note at plugins/second-shift/skills/onboard/tools/config-grill.sh:231 as onboard's only mention — an operator with a sibling backend and no readyProbe is never told the key exists; the build chose (c) because it meets AC-5 with prose in the question onboard already asks.
- D-10: (a) label AC-1..AC-6 — arms plan coverage and the fails-without check; (b) leave unlabeled — both checks not applicable. The operator chose (a).
- D-11: (a) AC-4 holds, AC-6 exempt — AC-4's case stays in the head checks; (b) behavior tests for both — AC-4's test passes without the change and reads red. The operator chose (a).
- D-12: (a) AC-4 holds, AC-6 exempt — the other ACs' cases prove AC-6; (b) behavior tests for both — AC-6 duplicates another case. The operator chose (a).
- D-15: shown inside the D-5 question. (a) entries with `name`, `start`, `ports` and `readyUrl`, `{port}` substituted — the shape this row holds; (b) one fixed port per entry; (c) `{port:<name>}` template placeholders. `envFile` and `envTemplate` come from D-6. The operator chose (a) in the D-5 and D-6 questions.
- D-18: (a) after the claim — a refused launch never touches another run's servers, an orphan waits for the next claiming launch; (b) at launch, before the claim — orphans clear sooner, a refused launch can kill a live run's servers. The operator chose (a).
- D-19: (a) pgid plus leader start time plus command — keeps AC-3 true when a pgid is reused; (b) pgid alone — a recycled pgid can kill an unrelated group. The operator chose (a).
- D-20: (a) handoff skips the env check, the copy and the stale stop — touches no server and writes nothing outside its worktree; (b) handoff runs both — can refuse over a server it never starts. The operator chose (a).
- D-21: (a) base URL and readyUrl, labeled, in the build and review prompts only — assumes localhost over http; (b) readyUrl only — a session may take a health endpoint for the app; (c) base URL in every session's prompt — more prompt surface for sessions that do not render. The operator chose (a).
- D-13: (a) scope-out plus an anonymous dependency line on #1466 and #1449; (b) the same plus a drafted consumer ticket; (c) scope-out only. The operator chose none of them: a consumer change is ruled out, and the design must work without one.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | A server is not restarted when the head moves within a run | reversible-default-and-flag |

OR-1 default: servers start once per run (D-1) and are not restarted when a later round moves the head. A frontend dev server follows file changes, but not a dependency change. The intake agent chose this default without putting it to the operator. Reversing it costs one stop-and-start call at the head sync point.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a run whose record has RS-n rows starts each configured server with `{port}` and `{envFile}` substituted, copies `envTemplate` when `envFile` is missing, and refuses before the claim when both are missing (a run*-selftest case)
AC-2: a listener on a server's port outside the group `run.sh` started ends the run `env-not-ready` before the smoke, and that listener is neither reused nor killed (a run*-selftest case)
AC-3: a `terminal` exit and a TERM to the run each stop the started server's process group, while a pre-existing listener outside it stays up, and a recorded live group for the ticket whose leader start time and command match is stopped after the claim, while a mismatched one is left running (a run*-selftest case)
AC-4: holds — a `--handoff` run that ends `build-handoff` starts no server
AC-5: config-lint refuses a `servers` entry with no `{port}` in `start` or an invalid range, doctor reports a missing `envFile` with no `envTemplate`, and the grill notes `readyProbe` with no `servers`
AC-6: exempt — the run*-selftest cases of AC-1, AC-2 and AC-3 are the selftest the ticket asks for

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `design.liveRender.servers[]` config entry | contract (D-15) |
| S-2 | `env-not-ready` refusal on a failed start | decided (D-8) |
| S-3 | Server log at `$STATE/server-<name>.log` | decided (D-8) |
| S-4 | Server URL lines in the build and review prompts | decided (D-5) |
| S-5 | Group record at `run-<issue>/servers` | decided (D-4) |
| S-6 | Env file copied from its template, and its log line | decided (D-6) |
| S-7 | config-lint messages for a malformed entry | decided (D-9) |
| S-8 | doctor's missing-env-file line | decided (D-9) |
| S-9 | onboard grill note on readyProbe without servers | decided (D-9) |
| S-10 | `docs/live-render.md` and `docs/config-schema.md` sections | decided (D-9) |
| S-11 | `--handoff` run behavior | decided (D-3) |
| S-14 | `env-lsof` refusal when lsof is missing | decided (D-23) |
| S-12 | The review's frame comparison through a browser | out-of-scope — the sibling slice #1467 owns the review's capture channel. |
| S-13 | A consumer's render harness | out-of-scope — the operator ruled out any consumer change (D-13). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Design frames

Design: none — this repo sets no design provider, and the change renders nothing a user reads.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not ready, with 3 blockers and 11 warnings, each a question the interview settled. The ticket body was amended with AC-1..AC-6 labels and the AC-2 departure. implementability-probe: 5 guess-points. The operator answered 3, the code settled 2, and every AC is covered.

Split: not triggered. No epic label and one deliverable. The register reached 13 decisions, all on one capability, so it did not return to Split.

Explore: done. Read run.sh's config reads, route smoke, exits, traps and process groups, the config schema, lint, doctor and grill, docs/live-render.md, and the reference consumer's render harness and backend env template.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Checkouts: the reference consumer's frontend and its sibling backend, read-only.

Lenses: consumer-contract-trace opus 6 · process-ownership-lifecycle opus 6 · head-freshness opus 6 · config-surface-and-selftest-seam opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 1 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | consumer-contract-trace | The consumer harness fixes the backend origin at localhost:3000, with no override (consumer render config :57, :118). | already-had | already had — D-5 |
| F-2 | consumer-contract-trace | The consumer's frontend render ports are fixed at 5174 and 5176 under strictPort (consumer render config :33, :56). | not material | not material — frontend capture ports belong to #1467 |
| F-3 | consumer-contract-trace | The backend reads its port inside a library not installed here (consumer backend main.ts:57). | not material | not material — the #1465 probe showed PORT works |
| F-4 | consumer-contract-trace | run.sh substitutes no port into render or smoke commands (run.sh:1037). | already-had | already had — D-5 |
| F-5 | consumer-contract-trace | The review prompt names no URL or port (run.sh:1284). | new | became D-5 |
| F-6 | consumer-contract-trace | A free port reaches the render only if the consumer harness reads it (consumer render config :57). | already-had | already had — D-5 |
| F-7 | process-ownership-lifecycle | `terminal()` never calls `reap`, and reap knows only three pids (run.sh:163, :348). | already-had | already had — D-4 |
| F-8 | process-ownership-lifecycle | lane() leaves a command's group running after a clean exit, with no pgid kept (run.sh:381, :710). | not material | not material — lane commands are not started servers |
| F-9 | process-ownership-lifecycle | Loop-back paths rerun the smoke, so a server must live from smoke through every review re-spawn (run.sh:2140). | already-had | already had — D-1 |
| F-10 | process-ownership-lifecycle | `$STATE` is per RUN_ID, and only `red-tree` sits at the issue level (run.sh:318, :726). | new | became D-4 |
| F-11 | process-ownership-lifecycle | readyProbe proves that something answers, not who answers (run.sh:1022). | already-had | already had — D-2 |
| F-12 | process-ownership-lifecycle | The detach selftest would not catch a server leaked in its own setsid group (run-detach-selftest.sh:104). | new | became D-14 |
| F-13 | head-freshness | No step ties a running process to HEAD_SHA (run.sh:1604). | already-had | already had — D-2 |
| F-14 | head-freshness | readyProbe reads only the status class (run.sh:1018). | already-had | already had — D-2 |
| F-15 | head-freshness | The backend serves no commit identifier (consumer backend api.module.ts:59). | already-had | already had — D-2 |
| F-16 | head-freshness | The frontend serves the head through the harness booted in the worktree (consumer render config :103). | already-had | already had — D-2 |
| F-17 | head-freshness | A backend on a free port is not the one the harness reaches (consumer render config :56). | already-had | already had — D-5 |
| F-18 | head-freshness | The PR head check cannot apply to a sibling backend (ticket requirement 2). | already-had | already had — D-2 |
| F-19 | config-surface-and-selftest-seam | A new liveRender key must be registered in schema, lint, shadowing and readers checks (config-lint.sh:330). | new | became D-16 |
| F-20 | config-surface-and-selftest-seam | An additive key needs no configVersion bump or migration doc (docs/migrations). | new | became D-9 |
| F-21 | config-surface-and-selftest-seam | The ready check runs once per check pass, after the checks (run.sh:2326). | already-had | already had — D-1 |
| F-22 | config-surface-and-selftest-seam | The only mode split in run.sh is `--handoff` (run.sh:2266). | already-had | already had — D-3 |
| F-23 | config-surface-and-selftest-seam | Selftest case y3 starts and stops a stub http.server (run-claim-selftest.sh:296). | new | became D-14 |
| F-24 | config-surface-and-selftest-seam | The operator's own backend on 3000 would pass the probe and serve the render (docs/live-render.md:162). | already-had | already had — D-5 |
| F-25 | premortem | The started backend on a free port is never touched by the render (consumer render config :57). | already-had | already had — D-5 |
| F-26 | premortem | The backend's env pins CURRENT_ENV_URL, CORS origins and LOCAL_VIEWS_ROOT to fixed ports (consumer backend env template :5, :54, :66). | new | became D-5 |
| F-27 | premortem | The backend checkout on this machine has no env file, only its template. | new | became D-6 |
| F-28 | premortem | An EXIT trap is set and cleared inside the fails-without check (run.sh:964, :984). | overturned (snapshot: "no EXIT trap") | became D-4 |
| F-29 | premortem | A server stopped after the smoke leaves the review render-unavailable (run.sh:2410). | already-had | already had — D-1 |
| F-30 | premortem | "Serves the PR head" has no meaning for a sibling backend (consumer render config :106). | already-had | already had — D-2 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | When the servers start and stop, and on which trigger | open — rec: once per run, before the first build, only when the record at FIRST has RS-n rows; kept through build, smoke, review; stopped at every exit |
    | D-2 | One server or a list; what "serves the PR head" checks | open — sibling BE cannot serve the PR head; FE dev server from the worktree can; review (#1467) drives a browser itself, so nothing boots the FE for it |
    | D-3 | Port mechanism: fixed, free, range; how the port reaches commands and sessions | open — consumer harness fixes BE :3000 and admin CORS 5173-5175 |
    | D-4 | Env-file path: where configured, resolved against what, what run.sh does with it | open — local.json allows only branchPrefix + bot keys |
    | D-5 | Who creates the sibling checkout/worktree and picks its ref; cwd of the start command | open — rec: the consumer's start command |
    | D-6 | Start failure: slug, readiness bound, round accounting, log path | open |
    | D-7 | Stop: process group; stale server after a killed run on --resume | open |
    | D-8 | Interactive rule (R4): build-handoff and /dev-pipeline:review | open |
    | D-9 | What doctor and onboard do with the new keys | open |

    Facts held:
    - Every run.sh exit goes through terminal() (run.sh:163-173) or the HUP/INT/TERM traps (run.sh:354-356); no EXIT trap; usage_refusal and --detach/-h exit before any start.
    - A setsid process-group pattern exists: reap() + CHILD_GROUP (run.sh:346-353), lane setsid (run.sh:717).
    - route_smoke probes readyProbe 3 tries (~12 s) and returns 3 → terminal env-not-ready (run.sh:1022-1028, 2328).
    - Renders happen in the build prompt (run.sh:1262), the smoke (run.sh:2326) and the review prompt (run.sh:1284); render-unavailable → env-not-ready (run.sh:2410).
    - route_smoke returns early when the record has no RS rows (run.sh:1020).
    - Config: design.liveRender {command, smokeCommand, readyProbe}; schema additionalProperties false; config-lint unknown-keys list (config-lint.sh:330); check-config-shadowing reader rows (lines 30-31); config-grill T4 (212-227); doctor removed-keys (499-507).
    - docs/live-render.md: BE "probed, not booted (its lifecycle belongs to the operator — a sibling-relative path breaks inside worktrees)".
    - Consumer harness: public page origin fixed at localhost:3000, public dev server 5176; admin --port must stay CORS-allowlisted 5173-5175.
    - Probe (#1465): BE worktree + install + build + `PORT=3100 node --env-file=<checkout>/.env dist/main` healthy in 7 s; operator's 3000 instance unaffected; no app-mode var = API only.
    - This repo's own config has no design key.
    - spec-reviewer: not ready; blockers = lifetime, head check, port contract; warnings = count, scope after #1467, failure, stop paths, env file, cwd, trigger, R4 testability, R5 artifacts, no AC ids, port race.

</details>
