# Decision record — #1202 Lane sessions reach Jira and Figma under any MCP server name

Receipt: v6

## Summary

The lane stops naming Atlassian and Figma servers. The permission hook allows a short list of read tools by their bare names, on any server. The write tools are denied with a glob. A jira run first checks that some connected server offers `getJiraIssue`, and stops before the claim with one clear line when none does.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a test run, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a session may call a read tool on any server | `lane-permission-hook.sh` gets a leading option `--mcp <families>`, a comma list of `jira` and `figma`. Inputs: the option, then today's arguments `[<worktree> [<scratch> [<lane-file>...]]]`, all optional; the hook's JSON on stdin. Outputs: allow, when the part of `tool_name` after the last `__` is on a named family's list; else today's answer. Errors: none — input that it cannot read prints nothing, as today. The literal server names leave `MCP_ALLOW`, `design_grants()` and `JIRA_READ`. | user-delegated | intent |
| D-2 | The lists | `jira`: `getJiraIssue`, `getJiraIssueRemoteIssueLinks`, `getAccessibleAtlassianResources`, `getConfluencePage`. `figma`: `create_session`, `get_design_context`, `get_screenshot`, `get_metadata`, `get_variable_defs`, `get_code_connect_map`, `get_figjam`, `whoami`. Departs from AC-16: it had no `whoami`, but `frame-compare`, which the lane's review runs, calls it first; and it asked to edit three Figma skills, which already say that the server may have another name. | user-delegated | intent |
| D-3 | Whether the hook's allow is enough | Yes. Tried on 2.1.357 with a stub server `acme-tracker.v2`, a `PermissionRequest` hook in `s.json` that allows only `getJiraIssue`, and no allow rule. run: `claude -p --mcp-config mcp.json --settings s.json --permission-prompts none --disallowedTools 'mcp__*__editJiraIssue' <prompt>` → `getJiraIssue` ran, `searchJiraIssuesUsingJql` was denied, and `editJiraIssue` was not in the session's tool list | codebase-derived | fact |
| D-4 | The hook on the review and the record-blind sessions | They get the hook with `--mcp` and no worktree argument. Then it answers only for the listed MCP tools and stays silent on all else, so its Edit, Write and `chmod` allows never apply there. The build keeps its arguments and gets `--mcp` in front. | user-delegated | intent |
| D-5 | Which session gets which family | Under jira, every lane session gets `jira`. With Figma frames in the record, the build and the review also get `figma`. With neither, the review and the record-blind sessions get no hook, as today. A `claude-design` record keeps its `DesignSync` grant. | user-delegated | intent |
| D-6 | A server that is not Figma but has a tool such as `whoami` | Accepted. The hook sees only the tool's name. | user-delegated | intent |
| D-7 | The write deny | `atlassian_writes()` returns the same 14 tools as `mcp__*__<tool>`. Who gets the list does not change: the build and the review when `tracker.writes` is false, the record-blind sessions always. | user-delegated | intent |
| D-8 | `tracker.writes` true under jira | People notice this change. Today the grant of whole servers lets the build and the review write to Jira. After it, the lane does not deny the write tools and does not allow them either. Only an allow rule in the operator's own settings can allow them. No prompt asks an unattended session for a tracker write, but a consumer can rely on it through its own instructions. The description of `tracker.writes` in the config schema and in `docs/config-schema.md` says so. | user-delegated | intent |
| D-9 | The launch check | In the preflight of `run.sh`, after the checks of the record and before the claim. Only under jira. On every launch, `--resume` included. Not with `--handoff`, which starts no session. It starts one `claude -p --output-format stream-json --verbose --no-session-persistence` from the main checkout with the definitions of D-13 and the wait of D-11. It reads the first `system/init` event and then stops the process and its children. The whole check has a bound of 60 seconds. | user-delegated | intent |
| D-10 | What the check decides | Inputs: `mcp_servers` and `tools` of the init event (required). Outputs: go on in silence when any tool name ends in `__getJiraIssue`; go on with one line that names the pending servers when no such tool exists and a server is `pending`. Errors: otherwise `terminal: env-jira-access`, exit 2, before the claim. Its line names each `needs-auth` and `failed` server, those with `atlassian` or `jira` in the name first, and says to sign in with `/mcp` in an interactive session. With no such server it says that no Atlassian MCP is configured. When no init event came in time, it says that the server list could not be read. | user-delegated | intent |
| D-11 | The wait for the servers | `MCP_CONNECTION_NONBLOCKING=0` and `MCP_CONNECT_TIMEOUT_MS=30000`, in the `env` block of `--settings`, for the check and for each session that gets a family of D-5. The runs of D-12 used both ways to set them, and both waited. This also replaces the short wait that an allow rule with a server's name gives today. | user-delegated | intent |
| D-12 | Whether the check is safe without the wait | No. Read from the init event, without and with the two variables of D-11. run: `claude -p --output-format stream-json --verbose --max-turns 1 <prompt>` → 4 of 5 default starts did not show a working claude.ai connector as connected; with the two variables 11 of 11 starts listed every server with its final status, in 5 to 6 seconds, and a stub that needs 12 seconds was `connected` | codebase-derived | fact |
| D-13 | The main checkout's servers for the sessions | A new subcommand of `plain-review.sh`: `mcp-config <checkout> <out-file> [--no-project-file]`. Inputs: a path in any worktree of the repo and the output file (both required). Outputs: a file with `mcpServers`, mode 0600: the local-scope servers of the main checkout's entry in `.claude.json` under `$CLAUDE_CONFIG_DIR`, or in the home directory, and the servers of the main checkout's `.mcp.json`. Local scope wins on the same name. `${VAR}` stays as written, because Claude Code expands it. Paths follow D-25. Errors: a source that is missing or cannot be read adds no server; exit 1 when the file cannot be written. Then `run.sh` ends with `env-scratch-dir`, and `plain-review.sh run` writes the status `setup`. | user-delegated | intent |
| D-14 | Servers that the operator disabled | Left out. `disabledMcpServers` of the main checkout's entry removes a server by its name, from both sources of D-13. Its names also go into each jira session's `--settings` as `deniedMcpServers` entries (`{"serverName": <name>}`), so a user-scope server, a plugin's server or a claude.ai connector on that list stays out too. `disabledMcpjsonServers` of that entry, of the checkout's settings files and of the user's removes `.mcp.json` servers only. The Claude Code page on managed MCP says that a `deniedMcpServers` entry in `--settings` blocks the server and that `serverName` takes a connector's display name. It does not say that a plugin server's scoped name matches there, and no live session tried it. Changed in build: the first list applied to local-scope servers only, so a server from any other source that the operator disabled with `/mcp` still reached the record-blind sessions, against AC-10; the added unit is the `deniedMcpServers` entries in the session settings. | user-delegated | intent |
| D-15 | Who gets the file | Under jira: the launch check and each lane session, through `--mcp-config`. Also `plain-review.sh run --jira-key` for its own session. The review keeps its separate browser config as a second `--mcp-config`. A github run gets no such file, and its record-blind sessions keep `--strict-mcp-config`. | user-delegated | intent |
| D-16 | A PR that changes `.mcp.json` | The record-blind sessions then get the local-scope servers only. A PR must not start a program of its own in a session that reads its text. Departs from AC-10: it gave the `.mcp.json` servers in every case. | user-delegated | intent |
| D-17 | Where the file lives | In a private temp directory of its own, outside the worktree, the scratch directory and the exported trees. No session gets that directory. `run.sh` deletes it when it ends, also on a signal. `plain-review.sh run` deletes its own, also on a signal, after it stopped its session. The content is never in the arguments or in the log. | user-delegated | intent |
| D-18 | Whether `--mcp-config` works from such a place | Yes. Tried from a directory outside the repo. run: `claude -p --mcp-config <main checkout>/.mcp.json <prompt>` → the server connected and `${VAR}` and `${VAR:-default}` were expanded; the same server in local scope and in the file connected once; two `--mcp-config` flags both loaded | codebase-derived | fact |
| D-19 | A sign-in that is lost during the run | No new handling. The check runs once per launch. A session that cannot read its ticket keeps today's path. | user-delegated | intent |
| D-20 | Skill text | The two sentences that let the record-blind session call only `getJiraIssue` and `getAccessibleAtlassianResources` name the four tools of D-2. They are in `plugins/dev-pipeline/skills/review/SKILL.md` and `plugins/review-toolkit/skills/review-lead/SKILL.md`. | user-delegated | intent |
| D-21 | The two tracker READMEs | They say that any server that offers `getJiraIssue` works, and name the launch check. The lists of server names go. | user-delegated | intent |
| D-22 | Criteria without a test | AC-2 and AC-9 are exempt. Both only say what docs and instructions do not contain. The operator said for this batch: "Delegate wording-only skips". The repo guard of #1203 later fails when a file under `plugins/` names an Atlassian server. | user-delegated | intent |
| D-23 | Where the new cases go | A new suite `plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh` holds the launch check and the spawn arguments of a jira run. `run-selftest-lib.sh`: the fake `claude` answers the check with a connected Jira server unless a case says otherwise, and the answer takes no line of the fake's plan. A case must also fail with the old library, because the lane's check copies only the tagged suite. | user-delegated | intent |
| D-24 | Size and order | One build. It starts after #1616, #1611 and #1617 are merged, because all of them edit `run.sh`. #1570 is merged. The build may run while PR #1573, which also edits `run.sh`, is still open: that PR is merged as soon as its CI is green, and this branch then takes in its changes. The operator said: "Merge 1573 when green, proceed with 1202 and next in line now". #1203 follows. | user-answered | intent |
| D-25 | A server definition with a relative path | It must run the main checkout's file, never the reviewed PR's copy. A server with a `command` is written as `sh -c 'cd "$0" && exec "$@"' <main checkout> <command> <args...>`. A `headersHelper` gets a `cd` to the main checkout in front. | user-delegated | intent |
| D-26 | Whether D-25 is needed and works | Yes. Tried with a stub server with the argument `./stub.py`, from another directory. run: `claude -p --strict-mcp-config --mcp-config rel.json <prompt>` → `failed`; the same server written as D-25 says was `connected` and offered `getJiraIssue`. The `headersHelper` part was not tried; the Claude Code docs say that its path resolves against the session's directory | codebase-derived | fact |
| D-27 | A Jira server from a plugin that only the repo's settings enable | Each jira session also gets the main checkout's `enabledPlugins` in its `--settings`, from `.claude/settings.json` and `.claude/settings.local.json`, the second one winning. If the plugin still does not load, the record-blind session reports that it cannot read the ticket, as today. | user-delegated | intent |
| D-28 | Whether `--settings` can enable a plugin | Yes. Tried from a directory outside the repo, without the user's settings, with a Figma plugin that is installed but switched off. run: `claude -p --setting-sources project --settings '{"enabledPlugins":{"figma@claude-plugins-official":true}}' <prompt>` → `plugin:figma:figma` was in the server list, and without the setting it was not. Not tried: a plugin that is installed for one project only | codebase-derived | fact |
| D-29 | How the release tells people | The PR title is `feat(dev-pipeline)!: the lane reaches Jira and Figma under any MCP server name`. The `!` is right because a supported setting loses an effect and because a jira run without a usable server now stops. The scope names only dev-pipeline, because the change in review-toolkit is one sentence that breaks nothing. The `Changelog:` trailer names three changes: no Jira write is allowed by the lane, also with `tracker.writes` true; only the listed read tools of a Jira or a Figma server are allowed, not the whole server; a jira run ends with `env-jira-access` when no connected server offers `getJiraIssue`. Its `Migration:` says: to keep a write or another tool, add `mcp__<server>__<tool>` to `permissions.allow` in the Claude Code settings, and leave `tracker.writes` true for a write; sign in with `/mcp` before a jira run. | user-delegated | intent |
| D-30 | Where the shared session settings are built | In a second new subcommand of `plain-review.sh`: `mcp-settings <checkout> <families>`. Inputs: a path in any worktree of the repo and a comma list of `jira` and `figma` (both required). Outputs: one JSON object for `--settings`, with the wait of D-11, the hook of D-1 for the families and, with `jira`, the plugins of D-27 and the denied servers of D-14. Errors: a source file that is missing or cannot be read adds no plugin and no denied server; exit 2 on a wrong number of arguments. The launch check, the build, the review and the record-blind sessions all use it. Under jira, `plain-review.sh args` takes two more arguments: the checkout and the servers file. The launch check waits 45 seconds for the init event, so that it ends inside the 60 seconds of D-9, the stop included. Added in build: the `mcp-settings` subcommand, the two arguments of `args` and the 45-second wait. | user-delegated | intent |

Options weighed:

- D-1: (a) an option of the present hook — one script and one suite; (b) a second hook script for MCP — two places that decide; (c) No new mechanism: add server names to the allow lists — loses every name that nobody listed. The agent chose (a) because the ticket asks for any name.
- D-2: (a) add `whoami` — the design comparison works; (b) keep the ticket's list — `frame-compare` stops at its first call. The agent chose (a) because today's code needs it.
- D-4: (a) no worktree argument — the hook already treats that as "say nothing"; (b) a separate mode flag — one more switch. The agent chose (a) because it needs less code.
- D-5: (a) attach the hook only when a family applies — a github run without frames does not change; (b) always attach it — changes runs that need nothing. The agent chose (a) because AC-7 asks for it.
- D-6: (a) accept — these are reads or harmless; (b) drop the generic names — Figma's own flow breaks. The agent chose (a) because no other check is possible in the hook.
- D-7: (a) a glob for the server — 14 entries for any name; (b) No new mechanism: more literal names — loses every other server. The agent chose (a) because D-3 shows that it works.
- D-8: (a) reads only — as AC-1 says, and the settings can still allow a write; (b) also allow the 14 writes in the hook when `tracker.writes` is true — nothing changes for a consumer, but AC-1 asks for no other tool and an unattended session could change tickets under any server name. The agent chose (a) because the ticket asks for it and the way back is one settings line.
- D-9: (a) one short session that is stopped at its init event — it shows what a real session gets; (b) No new mechanism: `claude mcp list` — it lists servers but no tools, so nothing shows which server is Jira. The agent chose (a) because only the tool names tell that.
- D-10: (a) one slug and three texts — small, and the text says what to do; (b) a slug per case — more to document for the same action. The agent chose (a) because the operator always does the same thing next.
- D-11: (a) both variables — every start showed the true status; (b) No new mechanism: the default start — a false stop in most tries. The agent chose (a) because of D-12.
- D-13: (a) a subcommand of `plain-review.sh` — both callers already use that script; (b) a new script — one more file for the same code; (c) No new mechanism: none found — search `grep -rn 'mcpServers' plugins`, and only the browser config of `run.sh` is written. The agent chose (a) because it adds no file.
- D-14: (a) apply `disabledMcpServers` to both sources and pass its names as `deniedMcpServers` — a disabled server stays out whatever its source; (b) No new mechanism: the filter of the servers file, `mcp_config` in `plugins/dev-pipeline/tools/plain-review.sh:65` — a plugin's server, a user-scope server and a connector never pass through that file, so they still start; (c) `--strict-mcp-config` for the record-blind sessions — also drops the plugin servers and connectors that the operator uses; (d) a deny rule `mcp__<server>` for each name — the docs say only that it removes the tools, not that the server stays off; the build chose (a) because AC-10 leaves out every server that the operator disabled.
- D-15: (a) the check and all sessions — what the check sees is what the sessions get, also for a `.mcp.json` that is not committed; (b) only the record-blind sessions — the check could pass while the build has no Jira. The agent chose (a) because AC-4 must tell the truth.
- D-16: (a) leave the file out for these PRs — costs Jira access in a rare case; (b) always pass it — a PR could run a command. The agent chose (a) because that session reads untrusted text.
- D-17: (a) a directory of its own — no session is given it; (b) the scratch directory — sessions read it, and it is archived. The agent chose (a) because the file can hold a token.
- D-19: (a) today's path — it already reports the missing ticket; (b) check before each round — more sessions for a rare case. The agent chose (a) because the ticket asks for a check at launch.
- D-20: (a) change the two sentences — text and permission agree; (b) leave them — the session would refuse two tools it may use. The agent chose (a) because AC-1 names four tools.
- D-21: (a) describe the rule — stays true; (b) add names — goes stale. The agent chose (a) because AC-9 asks for it.
- D-22: (a) exempt both — no test of prose; (b) search the text for words — this repo does not allow such a test. The agent chose (a) because the operator delegated this kind.
- D-23: (a) a new small suite — the normal sweep runs it; (b) add to a slow suite — runs only in the long sweep. The agent chose (a) because the failure shows sooner.
- D-24: (a) one build after the three — one large change with one purpose; (b) split off the launch check — the first half would stop without saying why, and both edit the same lines of `run.sh`. The agent chose (a) because the parts need each other.
- D-25: (a) start it from the main checkout — works for every form of relative path; (b) copy it as written — the server fails, or runs a script from the PR; (c) No new mechanism: leave such servers out — Jira is lost there. The agent chose (a) because it is one wrapper.
- D-27: (a) pass the setting on — the plugin's server is there in every session; (b) accept the loss — the ticket promises a plugin's server to every session; (c) No new mechanism: none found — search `grep -rn 'enabledPlugins' plugins/dev-pipeline`, and nothing passes it to a session. The agent chose (a) because D-28 shows that it works.
- D-29: (a) a major release with `!` — a consumer that wrote to Jira sees it before the update; (b) a plain `feat` — the lost write would come as a surprise. The agent chose (a) because the change can break a working setup.
- D-30: (a) a subcommand of `plain-review.sh` — one source for four kinds of session; (b) No new mechanism: build the JSON with `jq` where each session's settings are written today, `spawn` in `plugins/dev-pipeline/skills/run/run.sh:2723` and `args` in `plugins/dev-pipeline/tools/plain-review.sh:160` — three copies with the launch check, and the check can then differ from the sessions; (c) wait the full 60 seconds — the stop of the process then goes past the bound; the build chose (a) because the check must show what the sessions get.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-9 AC-10 AC-16 AC-17

AC-1: with `--mcp jira` the hook allows each of the four Jira reads under a manual, a plugin and a connector server name, and no other tool of those servers; without a worktree argument it prints nothing for a refused tool, an edit or a `chmod`
AC-2: exempt — only says what docs and instructions do not contain (D-22)
AC-3: in a jira run, the build, the review, the first pass and the plain review each start with the permission hook, and the command each one carries allows `getJiraIssue` under a name outside today's four and does not allow that server's other tools
AC-4: in a jira run the check ends the run with `env-jira-access` and exit 2, no claim and no session, for a server that needs a sign-in, for a failed one, for no server and for no init event, each with its own text and Atlassian-looking names first; a pending server lets the run start with one line; a connected one lets it start in silence, also under `--resume`; `--handoff` runs no check
AC-5: with `tracker.writes` false the build and the review deny each of the 14 tools as `mcp__*__<tool>`; with true they deny none of them; the plain review denies all 14 in both cases
AC-6: no allow or deny argument of any session in a jira run holds a server name with `atlassian` in it
AC-7: a github run starts no check and passes `jira` to no hook, and its record-blind sessions keep `--strict-mcp-config`
AC-9: exempt — only docs (D-22)
AC-10: `plain-review.sh run --jira-key`, started from a worktree, gives its session the hook and a config file with the main checkout's local-scope and `.mcp.json` servers, without a disabled one; a diff that changes `.mcp.json` leaves that file's servers out; the file has mode 0600, is in no directory that the session gets, and is gone after the run; a server with a relative path runs the main checkout's script, not the tree's; the session's settings hold the main checkout's `enabledPlugins`; in a jira run of `run.sh` the check and all sessions get the same servers
AC-16: with Figma frames the build's and the review's hook allows each of the eight Figma tools under an arbitrary server name and does not allow `use_figma`; the plain review's hook allows none of them; without frames no session does
AC-17: the check and each session that gets a family have the two wait variables with their values; the sessions of a github run without frames do not

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Arguments and answers of `lane-permission-hook.sh` | contract (D-1) |
| S-2 | The write deny list | decided (D-7) |
| S-3 | The launch check and its terminal line | contract (D-10) |
| S-4 | The `mcp-config` subcommand of `plain-review.sh` | contract (D-13) |
| S-14 | The `mcp-settings` subcommand of `plain-review.sh` | contract (D-30) |
| S-5 | The start of the build and the review | decided (D-5) |
| S-6 | The start of the record-blind sessions | decided (D-15) |
| S-7 | `/dev-pipeline:review` and `review-lead`, which call `plain-review.sh run` | decided (D-15) |
| S-8 | A repo with `tracker.writes` true under jira, and the release note | decided (D-8, D-29) |
| S-9 | A credential in a server definition | decided (D-17) |
| S-10 | A github run | decided (D-5) |
| S-11 | The skill text and the READMEs | decided (D-20) |
| S-12 | Jira servers with other tool names | out-of-scope — the ticket leaves them out. |
| S-13 | Code review, the scope reviewer and intake | out-of-scope — #1203. |

## Checks

- `bash scripts/check-no-archeology.sh`
- `bash scripts/check-lockstep-pairs.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-queue-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`

## Intake steps

Requirements: a written ticket. This intake corrected its stale parts: there are four Atlassian names and three Figma names now. It added the wait for the servers, because without it the launch check stops runs that would work. spec-reviewer: one blocker, that no criterion made the sessions wait. It is AC-17 and D-11 now. Its six warnings are in D-4, D-6, D-8, D-9, D-10, D-14, D-16 and D-17. implementability-probe: all eleven criteria covered. It found two points that blocked the build, a plugin that only the repo enables and a relative path. They are in D-25 and D-27 now, both tried. Its other four points are in D-11, D-13, D-14 and D-17.

Split: not split again. The ticket is a slice of #1201. D-24 gives the reason.

Explore: done. Read `run.sh`, `plain-review.sh`, the hook, their suites, the skills that call them and the Claude Code docs on MCP and hooks. Built the hook change in a scratch copy: its suite still passes, and the four name shapes answer as D-1 says. Ran short Claude Code 2.1.357 sessions with a stub Jira server. Not tried: a real Jira server or a real Figma server through the hook.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
