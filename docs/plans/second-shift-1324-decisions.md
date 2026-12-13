# Decision record — #1324 The lane grants Figma under two MCP namespaces and not the claude.ai connector's

Receipt: v6

## Summary

The lane grants the claude.ai Figma connector's server to the build and review sessions on a frames ticket. The three figma skills use Figma tools under any server prefix. The same fix adds the current claude.ai Atlassian connector name, `mcp__claude_ai_Atlassian`, wherever the Atlassian names are listed. The Figma grant stays a whole-server grant, as today.

Open regions: OR-1, the Figma connector's real name. The default is `mcp__claude_ai_Figma`, and PM-1 checks it.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Figma path for the claude.ai connector | Grant the connector. On a frames ticket, the build and review allowlists add the connector's server. The three figma skills use Figma tools under any server prefix. They stop only when no Figma tool is reachable. Departs from the ticket's option (a): it said add the connector namespace to the three skills. | user-answered | intent |
| D-2 | How the lane names a connector's server | Add the known names. `design_grants` adds `mcp__claude_ai_Figma`. Every Atlassian list adds `mcp__claude_ai_Atlassian` and keeps `mcp__claude_ai_Atlassian_Rovo`. Nobody checks the Figma name before the build. PM-1 checks it after the merge. | user-answered | intent |
| D-3 | Scope of the Atlassian connector name | Fold it into this ticket. The connector is now named `claude.ai Atlassian`, so its tools are `mcp__claude_ai_Atlassian__*`. The granted `mcp__claude_ai_Atlassian_Rovo` does not match them. run: `claude mcp list` → claude.ai Atlassian: https://mcp.atlassian.com/v2/mcp. Departs from the ticket's scope: the ticket covered only the Figma grants. | user-answered | intent |
| D-4 | Figma write tools | Keep the whole-server Figma grant, as today. No Figma write deny list is added for any of the three Figma names. | user-answered | intent |
| D-5 | Places that list the Atlassian names | Each one adds `mcp__claude_ai_Atlassian`: run.sh `MCP_ALLOW`, plain-review.sh `JIRA_READ` and `atlassian_writes`, code-review.mjs `ATLASSIAN_MCP_TOOLSEARCH`, the scope-completeness-reviewer `tools:` line and prose, check-scope-tracker-namespaces.sh `NAMESPACES`, the intake SKILL.md tracker delta, both tracker READMEs, and their selftests. run: `grep -rln claude_ai_Atlassian_Rovo plugins \| wc -l` → 12. From: F-10 | codebase-derived | fact |
| D-6 | Atlassian writes under the new name | Denied when tracker writes are off. `atlassian_writes` builds the deny list once per name, so the new name in its loop denies the 14 write tools under it. run: `sed -n 40p plugins/dev-pipeline/tools/plain-review.sh` → for n in mcp__atlassian__ mcp__plugin_atlassian_atlassian__ mcp__claude_ai_Atlassian_Rovo__ | codebase-derived | fact |
| D-7 | A consumer with both the Figma plugin and the connector | D-1 covers this case. In `claude -p`, a connector outranks a plugin server at the same URL, so the lane session sees the connector's names. run: `curl -sL https://code.claude.com/docs/en/mcp.md \| grep -n "connectors rank above"` → 932: In `claude -p`, Agent SDK, and VS Code sessions, connectors rank above plugin-provided servers. From: F-15 | codebase-derived | fact |
| D-8 | Selftest for the Figma grant | A run-rows-selftest case asserts the exact `mcp__claude_ai_Figma` token in both allowlists, under provider figma and under no provider. The claude-design and frames-less negatives also match the connector name. Today they match only lowercase `mcp__figma` and `mcp__plugin_figma`. run: `grep -n "! grep -q 'mcp__figma" plugins/dev-pipeline/skills/run/run-rows-selftest.sh` → lines 81, 100, 160 | codebase-derived | fact |
| D-9 | README.md Figma setup line | README.md:37 names the claude.ai connector as a third way, and says it needs a claude.ai subscription login. Connectors do not load under an API key or a `claude setup-token` token. run: `sed -n 37p README.md` → the Figma plugin, or a Figma MCP server named `figma`; a run's sessions see no other name. From: F-12, F-18 | codebase-derived | fact |
| D-10 | The design-fidelity reviewer agents | No change. Neither agent holds an MCP tool. The build and review sessions read Figma themselves. run: `grep -h '^tools:' plugins/design-toolkit/agents/figma-faithful-*.md` → tools: Read, Grep, Glob, Bash (twice) | codebase-derived | fact |
| D-11 | Sequencing against other run.sh work | None needed. #1209 is closed. Open PRs #1470 and #1477 do not touch run.sh line 437 or lines 1418-1442. run: `gh pr diff 1470` → run.sh hunks at 35, 149, 161, 248, 351, 1061, 1261, 1282, 2060, 2135, 2323, 2352 and 2417. run: `gh pr diff 1477` → one run.sh hunk at 1342. From: F-19 | codebase-derived | fact |
| D-12 | Test for AC-5 | Exempt. The skill text is prose, and the repo forbids prose-presence tests. The review reads the text in the diff. | user-answered | intent |
| D-13 | Test for AC-6 | Exempt. The README line is prose, and the repo forbids prose-presence tests. The review reads the text in the diff. | user-answered | intent |
| D-14 | Acceptance criteria on the ticket | Added to the ticket body at intake: AC-1 to AC-6 and PM-1. The scope review grades each AC. | user-answered | intent |
| D-15 | Selftest assertions on the new Atlassian name | Anchor each one on the exact token: `,mcp__claude_ai_Atlassian,` in an allowlist, or the `mcp__claude_ai_Atlassian__<tool>` form. The bare name is a prefix of the Rovo name, so an unanchored grep passes without the fix. run: `printf 'mcp__claude_ai_Atlassian_Rovo\n' \| grep -c 'mcp__claude_ai_Atlassian'` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) grant the connector — touches run.sh, its selftest and three design-toolkit skills; (b) document plugin or local only — no code change, connector-only consumers stay denied; (c) No new mechanism: leave as is, since user settings load in lane sessions — loses that nobody tells the consumer, and the skills still stop. The operator chose (a) because access the consumer legitimately has must be used with low friction and low effort.
- D-2: (a) add the known names — one line each, a rename is another one-line fix; (b) match Figma read tools by tool name through the lane permission hook — survives a rename, costs a new hook in the review session and more tests. The operator chose (a) because it is the smallest change and covers every name seen so far.
- D-3: (a) file it separately — keeps #1324 to the Figma files; (b) fold it into #1324 — roughly doubles the change and adds review-toolkit and intake-toolkit; (c) note it only — jira consumers with only the connector stay denied. The operator chose (b).
- D-4: (a) keep the whole-server grant — the connector gets what the plugin and local servers get today; (b) block Figma writes — a deny list to keep in step with Figma's tool set. The operator chose (a) because the ticket is about reach.
- D-12: (a) exempt AC-5 — no test, the review reads the diff; (b) require a test — it would be a prose-presence guard. The operator chose (a) because the repo rule forbids prose-presence tests.
- D-13: (a) exempt AC-6 — no test, the review reads the diff; (b) require a test — it would be a prose-presence guard. The operator chose (a) because the repo rule forbids prose-presence tests.
- D-14: (a) add the AC block — the review scores each AC, and the probe runs; (b) no ACs — the review grades against prose only. The operator chose (a) because the body no longer matched the scope.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The Figma connector's real server name on claude.ai | reversible-default-and-flag |

OR-1 default: `mcp__claude_ai_Figma`, from the naming rule that `claude mcp list` shows (`claude.ai <Name>` gives `mcp__claude_ai_<Name>`). The operator chose it (D-2). A different name costs a one-line change in run.sh and its selftest. PM-1 finds out.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: on a frames ticket under provider figma and under no provider, both sessions' allowlists hold `mcp__claude_ai_Figma` beside the two existing Figma names (a run-rows-selftest case)
AC-2: under provider claude-design, and on a frames-less ticket, neither session's allowlist holds any Figma name, `mcp__claude_ai_Figma` included (run-rows-selftest negatives)
AC-3: run.sh `MCP_ALLOW`, the plain-review read list, the code-review.mjs ToolSearch select and the scope reviewer's tools line hold `mcp__claude_ai_Atlassian` (run-queue, plain-review and check-scope-tracker-namespaces selftests, each assertion anchored on the exact token)
AC-4: with tracker writes off, the disallowed list holds every Atlassian write tool under `mcp__claude_ai_Atlassian__` (plain-review and run-joined selftests)
AC-5: exempt — the three skills' capability text is prose, and the repo forbids prose-presence tests
AC-6: exempt — the README setup line is prose, and the repo forbids prose-presence tests

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Build session allowlist on a frames ticket | decided (D-1) |
| S-2 | Review session allowlist on a frames ticket | decided (D-1) |
| S-3 | The claude-design and frames-less allowlists | decided (D-8) |
| S-4 | Session allowlists under a jira tracker | decided (D-5) |
| S-5 | Disallowed Atlassian write tools | decided (D-6) |
| S-6 | The three figma skills' capability sections | decided (D-1) |
| S-7 | README.md Figma setup line | decided (D-9) |
| S-8 | Tracker READMEs and the intake skill's Atlassian names | decided (D-5) |
| S-9 | The design-fidelity reviewer agents | decided (D-10) |
| S-10 | Figma write tools | decided (D-4) |
| S-11 | A static lint for the Figma names | out-of-scope — the run-rows selftest guards the grant, and no reviewer agent reads Figma. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs spec work, with one blocker: the open (a)/(b) decision, which the interview settled. The interview added an AC block and PM-1 to the body. The implementability probe ran: no guess-points, and all six ACs covered.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read run.sh's grants and allowlists, run-rows-selftest.sh, the three figma skills, the reviewer agents, plain-review.sh and the MCP docs. Ran `claude mcp list`.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. PM-1 went into the body with the AC block.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: namespace-ground-truth opus 6 · parallel-path-inventory opus 6 · grant-mechanics opus 6 · sequencing-and-test-contract opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | namespace-ground-truth | A local `figma` server at the connector's URL hides the connector on this machine (`~/.claude-personal/.claude.json`). | already-had | already had — D-2 |
| F-2 | namespace-ground-truth | Connector tools are named `mcp__claude_ai_<display name>__`, spaces as `_` (transcript grep). | already-had | already had — D-2 |
| F-3 | namespace-ground-truth | No seat here ever connected a claude.ai Figma connector (`claudeAiMcpEverConnected`). | already-had | already had — D-2 |
| F-4 | namespace-ground-truth | The docs give the `claude_ai_<Name>` rule for resource references only (`mcp.md`). | not material | not material — the naming rule was already held |
| F-5 | namespace-ground-truth | The Atlassian connector appears under two names, Rovo and plain (`mcp-needs-auth-cache.json`). | already-had | already had — D-3 |
| F-6 | namespace-ground-truth | The Figma connector's exact display name is unobserved (`run.sh:1421`). | already-had | already had — D-2 |
| F-7 | parallel-path-inventory | Figma grants have no write deny, Atlassian grants do (`run.sh:432-437`). | already-had | already had — D-4 |
| F-8 | parallel-path-inventory | The skills accept two namespaces, and the reviewer agents hold no MCP tools (`figma-faithful/SKILL.md:29-34`). | already-had | already had — D-10 |
| F-9 | parallel-path-inventory | The selftest pins the Figma string as a substring, and its negatives miss the connector (`run-rows-selftest.sh:75`). | already-had | already had — D-8 |
| F-10 | parallel-path-inventory | Only Atlassian has a namespace lint, over the scope reviewer and code-review.mjs (`check-scope-tracker-namespaces.sh:42`). | new | became D-5 |
| F-11 | parallel-path-inventory | `claude mcp list` shows `claude.ai Atlassian`, not Rovo (`claude mcp list`). | already-had | already had — D-3 |
| F-12 | parallel-path-inventory | README says a run sees only a server named `figma` (`README.md:37`). | new | became D-9 |
| F-13 | grant-mechanics | The Figma grant comes only from `--allowedTools` on a frames ticket (`run.sh:1428`). | already-had | already had — D-1 |
| F-14 | grant-mechanics | A server-level allow matches only its own server name (`permissions.md`). | already-had | already had — D-1 |
| F-15 | grant-mechanics | In `claude -p`, a connector outranks a plugin server at the same URL (`mcp.md:932`). | new | became D-7 |
| F-16 | grant-mechanics | The build session calls Figma itself, and its plan reviewer has no MCP (`run.sh:1257-1261`). | already-had | already had — D-10 |
| F-17 | grant-mechanics | The review session calls Figma itself, and its reviewer has no MCP (`run.sh:1313`). | already-had | already had — D-10 |
| F-18 | grant-mechanics | Connectors do not load under an API key or a `claude setup-token` token (`mcp.md:1470-1476`). | new | became D-9 |
| F-19 | sequencing-and-test-contract | #1209 is closed, and open PRs do not touch the grant lines (`gh pr diff 1470`). | new | became D-11 |
| F-20 | sequencing-and-test-contract | A new selftest case fails on the current `design_grants` (`run.sh:1421`). | already-had | already had — D-8 |
| F-21 | sequencing-and-test-contract | The lowercase negatives would miss a connector leak (`run-rows-selftest.sh:81`). | already-had | already had — D-8 |
| F-22 | sequencing-and-test-contract | Option (b) would mean aligning README and docs prose only (`README.md:37`). | not material | not material — the operator chose option (a) |
| F-23 | sequencing-and-test-contract | Atlassian reaches more surfaces, and a Figma lint is a scope question (`check-scope-tracker-namespaces.sh`). | not material | not material — no lint added, the selftest guards the grant |
| F-24 | sequencing-and-test-contract | The connector's namespace could not be verified here (`claude mcp list`). | already-had | already had — D-2 |
| F-25 | premortem | A guessed name can miss accounts whose display name differs (`run.sh:437`). | already-had | already had — D-2 |
| F-26 | premortem | Model-free CI cannot prove the real namespace (`run-rows-selftest.sh:75`). | already-had | already had — D-2 |
| F-27 | premortem | The canary machine cannot reproduce the gap, since its settings allow `mcp__figma` reads (`settings.json`). | not material | not material — PM-1 already names a consumer run |
| F-28 | premortem | A denied Figma call makes the build skip and name it in the PR body (`lane-permission-hook.sh:67`). | not material | not material — PM-1 checks the real name |
| F-29 | premortem | The design-fidelity reviewer never reads Figma (`figma-faithful-reviewer.md:4`). | already-had | already had — D-10 |
| F-30 | premortem | The whole-server grant includes Figma write tools (`run.sh:1421`). | already-had | already had — D-4 |

### Snapshot

    # Snapshot — #1324 (written before the pool was read)
    
    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Figma path for the claude.ai connector | open — (a) grant the connector namespace, (b) document plugin/local only, or leave as is (user settings allow rules already apply under --setting-sources user,project,local) |
    | D-2 | How the unverified connector namespace is settled | open — build on the naming rule (`claude.ai <Display Name>` → `mcp__claude_ai_<Display_Name>`) plus a post-merge check, or the operator verifies before build |
    | D-3 | How the three skills name the Figma tools | open — list three namespaces, or name tools by bare name whatever their prefix (precedent: run.sh:1174 "under whichever Atlassian namespace this session exposes") |
    | D-4 | Figma write tools under the server-level grant | open — out of scope (today's posture), or add a write deny list |
    | D-5 | Selftest coverage | run-rows-selftest pins `,mcp__figma,mcp__plugin_figma_figma` in 4 positive asserts; the claude-design and no-frames negatives grep `mcp__figma\|mcp__plugin_figma` and would miss `mcp__claude_ai_Figma` |
    | D-6 | The Atlassian connector namespace drift | open — this account's connector is `claude.ai Atlassian` (tools `mcp__claude_ai_Atlassian__*`); run.sh:437 grants `mcp__claude_ai_Atlassian_Rovo`; fold in or file separately |
    | D-7 | AC block on the ticket | open — the ticket has none |
    | D-8 | Dependency on #1209 | met — #1209 closed 2026-11-16 |
    
    Facts held:
    - run.sh:1421 design_grants prints `,mcp__figma,mcp__plugin_figma_figma`; used by the build (1428) and review (1439) allowlists on a frames ticket only.
    - run.sh:441 SPAWN_COMMON has `--permission-prompts none` and `--setting-sources user,project,local`.
    - figma-faithful/SKILL.md:30-34, figma-faithful-spec/SKILL.md:30-33, figma-iterate/SKILL.md:76-78 tolerate two namespaces and stop when neither is reachable.
    - The docs: allow rules need a glob-free server segment (`mcp__claude_ai_*` is skipped); a local server at the same URL hides the connector.
    - `claude mcp list` → connectors are named `claude.ai <Name>`; tools in session are `mcp__claude_ai_<Name with _>__*` (Google Drive → mcp__claude_ai_Google_Drive). No Figma connector on this account.
    - The two figma reviewer agents have no MCP tools; no change needed.
    - spec-reviewer: needs spec work — open (a)/(b) decision, unverified name, no ACs, negatives miss the new name, write-tool posture unstated.

</details>
