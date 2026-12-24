# Decision record — #1203 Code review, the scope reviewer and intake reach Jira under any Atlassian server name

Receipt: v6

## Summary

The interactive surfaces stop naming four Atlassian servers. Code review and the scope reviewer find the Jira tools by their bare names. The scope reviewer has no list of tools any more, so a new hook allows it only the tools that it has today and denies all others. One repo guard replaces the old check on the four names.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a test run, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How `code-review.mjs` loads the Jira tools | The prompt tells the reviewer to call `ToolSearch` with the three bare names as the query and `max_results` 15. Then it calls the exact names that come back. The prompt names no server. `ATLASSIAN_MCP_TOOLSEARCH` holds the query, and its comment shrinks to the reason. | user-delegated | intent |
| D-2 | Whether a bare-name query finds a server under any name | Yes. Tried with a stub server `acme-tracker.v2` and a plugin agent that a Workflow starts. It calls `ToolSearch` with the query `getJiraIssue getAccessibleAtlassianResources getJiraIssueRemoteIssueLinks` and `max_results` 15. run: `claude -p --mcp-config mcp.json --plugin-dir plug <prompt>` → it returned the stub's two read tools, and the call of `getJiraIssue` worked | codebase-derived | fact |
| D-3 | How the scope reviewer gets a tool of an unknown server | Its frontmatter loses the `tools:` line and gets `disallowedTools: Edit, Write, NotebookEdit, Agent, Skill`. The hook of D-5 holds the limit for every other tool. | user-delegated | intent |
| D-4 | Whether frontmatter can do it alone | No. Neither field takes a glob for the server. Tried with two test agents. run: `claude -p --mcp-config mcp.json --plugin-dir plug <prompt>` → `tools: mcp__*__getJiraIssue` gave no Jira tool; `disallowedTools: Edit, Write, NotebookEdit, mcp__*__editJiraIssue` removed Edit and Write but not `editJiraIssue` | codebase-derived | fact |
| D-5 | What keeps today's tool limit of the scope reviewer | A new `PreToolUse` hook in review-toolkit's `hooks/hooks.json` runs `scripts/scope-reviewer-tool-guard.sh`. Its matcher is `^(?!(Read\|Grep\|Glob\|Bash\|WebFetch\|ToolSearch\|StructuredOutput\|Edit\|Write\|NotebookEdit\|Agent\|Task\|Skill)$)` (each `\|` is a plain pipe in the file), so the tools that every session uses most start no process. `Task` is on it because Claude Code also tests that older name for `Agent`. Inputs: the hook's JSON on stdin (required), with `tool_name` and `agent_type`. Outputs: for this agent, bare or with the prefix `review-toolkit:`, only `Read`, `Grep`, `Glob`, `Bash`, `WebFetch`, `ToolSearch`, `StructuredOutput` and the three reads of AC-11 on any MCP server pass. Each other tool is denied, also one that a later Claude Code release adds. For any other caller it prints nothing and exits 0. Errors: a deny is exit 2 with the tool's name on stderr. D-7 says what happens with bad input. | user-delegated | intent |
| D-6 | Whether such a hook sees the reviewer's calls | Yes, also for an agent that a Workflow starts. The test plugin has a `PreToolUse` hook that logs and denies. run: `claude -p --mcp-config mcp.json --plugin-dir plug <prompt>` → log `{"tool_name":"mcp__acme-tracker_v2__editJiraIssue","agent_type":"tplug:a-deny"}` and the call was blocked; the main session's own call had `agent_type` null and went through | codebase-derived | fact |
| D-7 | Input that the guard cannot read, or no `jq` | It fails closed for this agent only. The script first looks in the raw text for this agent's name in the `agent_type` field, without `jq`. No such text: exit 0, so no other caller is ever blocked. When the text is there and the JSON cannot be read, or `jq` is missing, it denies the call, a Jira read too. The review then ends as BLOCKED. One gap stays: when the hook does not run at all, as with a deleted script or a timeout, only `disallowedTools` and the session's own permission rules limit the agent. | user-delegated | intent |
| D-8 | Text of the scope reviewer | Step 1 says to find `getJiraIssue`, `getAccessibleAtlassianResources` and `getJiraIssueRemoteIssueLinks` with `ToolSearch` by bare name. The list of servers goes, and so does the name in the last section. The BLOCKED reason names the tool names searched for. It says whether no such tool was found, or the call failed with an error. When more than one server offers `getJiraIssue` and a call fails, the reviewer tries the next one. It returns BLOCKED only when none gives the ticket. | user-delegated | intent |
| D-9 | Text of intake | In `plugins/intake-toolkit/skills/intake/SKILL.md` the tracker delta keeps only the instruction to find each tool by its bare name. The four example names go. `requirements.md` does not change, because it names no server. | user-delegated | intent |
| D-10 | The repo guard | New `scripts/check-atlassian-server-names.sh [root]`. It fails when a file under `plugins/` matches `mcp__([A-Za-z0-9-]+_)*[A-Za-z0-9-]*atlassian` in any letter case, so the word counts only in the server's part of a name. It skips `*-selftest.sh` and `*-selftest.mjs`. Inputs: the root, optional, default the repo. Outputs: each `path:line`, or one OK line. Errors: exit 1 on a match, exit 2 when it scanned no file. `ci.yml` runs it as a step beside `check-frontmatter.sh`. | user-delegated | intent |
| D-11 | The old guard | Delete `plugins/review-toolkit/scripts/check-scope-tracker-namespaces.sh` and its selftest: a plain delete of the two files, then `git add` of the two paths. No other file calls it. | user-delegated | intent |
| D-12 | Names left over from #1202 | When the new guard finds a server name in a file of #1202, this build removes it there. It changes nothing else in those files. | user-delegated | intent |
| D-13 | Docs | Rule 4 of `docs/namespaces.md` says to find a tool by its bare name with `ToolSearch`, and no longer to probe each spelling. `docs/onboarding.md` does not change, because it names no server. | user-delegated | intent |
| D-14 | Criteria without a test | AC-13 and AC-15 are exempt. Both are only instruction text or docs. The operator said for this batch: "Delegate wording-only skips". The new guard still fails when such text under `plugins/` names a server. | user-delegated | intent |
| D-15 | The test of AC-11 | One case beside H2 in `plugins/review-toolkit/workflows/runtime-shim-selftest.mjs` reads the prompt that the real script sends. The live check of D-2 proves the reach itself. Departs from AC-11: it asked for a selftest that proves the reach with a name outside the known ones, and a fake `ToolSearch` would only test the fake. | user-delegated | intent |
| D-16 | The tests of AC-12 | New `plugins/review-toolkit/scripts/scope-reviewer-tool-guard-selftest.sh`. It drives the hook's matcher and command as `hooks.json` states them. It holds its own list of the 14 write names, copied from `atlassian_writes()` in `plain-review.sh`. It also checks that the reviewer's frontmatter has no `tools:` line and has the `disallowedTools` line of D-3. Departs from AC-12: it named only the edit tools and the 14 Atlassian write tools, and the hook denies every tool that the reviewer does not have today. | user-delegated | intent |
| D-17 | One build with #1202, or two | Two. The planned files of the two tickets overlap in no function. #1202 changes `run.sh` and dev-pipeline's tools. This ticket changes review-toolkit, intake-toolkit, `scripts/` and `docs/`. One PR would touch about 25 files. | user-delegated | intent |
| D-18 | Order | The build starts after #1202 is merged. Until then the new guard fails on `run.sh`, `plain-review.sh` and the two tracker READMEs, which name a server at `e33e9dbe`. | user-delegated | intent |
| D-19 | What `permissionMode: bypassPermissions` in the reviewer's frontmatter does | Nothing. The Claude Code page on subagents says that the field is ignored for an agent that a plugin ships, and that the agent then takes the main session's mode. Tried with a stub plugin agent that has the line, in a session with normal permission checks. run: `claude -p --setting-sources project --plugin-dir plug --permission-prompts none <prompt>` → the agent's `touch` was denied because it needs an approval. So the agent is as free as its session: in `acceptEdits`, auto or bypass mode the session's rules stop little. This build does not change the line | codebase-derived | fact |
| D-20 | What the reviewer gains without a list, and whether the guard stops it | It gains, among others, `CronCreate`, `RemoteTrigger`, `PushNotification`, `SendMessage`, `EnterWorktree`, `Monitor` and `WebSearch`. Tried with the prototype of the guard, in a stub plugin with the real agent name, in a session that allows the tools below. run: `claude -p --plugin-dir review-toolkit-stub --allowedTools 'CronList,Monitor,WebSearch,ListAgents,mcp__acme-tracker_v2__editJiraIssue' <prompt>` → the agent's `getJiraIssue` ran and its `editJiraIssue`, `CronList`, `ListAgents`, `WebSearch` and `Monitor` were denied; the main session's own `CronList` and `editJiraIssue` ran. The Claude Code page on permissions says that exit 2 stops a call before the permission rules are read | codebase-derived | fact |
| D-21 | Whether the consent doc names the new hook | Yes. The hook list of review-toolkit in `plugins/second-shift/templates/consumer/SECOND-SHIFT.md` and in this repo's `.claude/SECOND-SHIFT.md` gets two sentences: what starts the hook, and what it limits. Added in build: the doc is the inventory of the hooks that run, and D-5 adds a hook that starts in every session with the plugin. | user-delegated | intent |

Options weighed:

- D-1: (a) a query of bare names — finds any server; (b) No new mechanism: add more server names to the `select:` list — loses every name that nobody listed. The agent chose (a) because the ticket asks for any name.
- D-3: (a) no `tools:` line, a short deny list and the hook — reaches any server; (b) No new mechanism: keep the list and add a pattern such as `mcp__*` — tried, and the agent then gets no Jira tool; (c) the orchestrator fetches the ticket and passes it on — breaks the rule that the reviewer fetches it itself. The agent chose (a) because only it meets AC-12.
- D-5: (a) a hook that allows today's tools and denies the rest — a new tool is denied without an edit; it costs one small process for each less common call of any session with the plugin; (b) No new mechanism: a longer `disallowedTools` — goes stale with each release, and cannot name an MCP tool on any server; (c) a hook only for MCP tools — the reviewer of untrusted text could schedule jobs or send messages. The agent chose (a) because it is the only one that keeps today's limit.
- D-7: (a) fail closed for this agent, found by its name in the raw text — no other caller is blocked; (b) print nothing — no hard limit is left when `jq` is missing; (c) deny every call that cannot be read — stops other sessions. The agent chose (a) because the guard replaces a hard list.
- D-8: (a) name the tool names and the kind of failure, and try each server — a reader sees which of two problems it is; (b) keep a list of servers — wrong as soon as a server has another name. The agent chose (a) because AC-13 asks for it.
- D-9: (a) delete the examples — the instruction stands alone; (b) keep them as examples — the guard of AC-14 fails. The agent chose (a) because of the guard.
- D-10: (a) one pattern for any name with `atlassian` in it — also catches a whole-server name in an allow list; (b) the four exact prefixes — a new spelling passes; (c) No new mechanism: change the old guard — it checks two named files for four names, the opposite of this rule. The agent chose (a) because it is short and catches more.
- D-11: (a) delete — the ticket asks for it; (b) keep both guards — they contradict each other. The agent chose (a) because only one can be green.
- D-12: (a) fix the leftover here — the guard can go green; (b) exempt the file in the guard — a hole that stays. The agent chose (a) because it is a small edit.
- D-13: (a) rewrite rule 4 — it matches the code; (b) leave it — it recommends what the guard refuses. The agent chose (a) because AC-15 asks for it.
- D-14: (a) exempt both — no test of prose; (b) search the text for words — this repo does not allow such a test. The agent chose (a) because the operator delegated this kind.
- D-15: (a) check the prompt — tests the real script; (b) a fake `ToolSearch` that finds the tool — tests the fake. The agent chose (a) because the repo's test rules exclude (b).
- D-16: (a) drive the command from `hooks.json` — also proves the wiring; (b) call only the script — a wrong path in `hooks.json` passes. The agent chose (a) because the wiring can break too.
- D-17: (a) two builds — each fits one session and is easy to review; (b) one build that closes both — about 25 files and 14 criteria. The agent chose (a) because no function is shared.
- D-18: (a) after #1202 — the guard is green on the first try; (b) before it, with exempt files — a second change to take them out. The agent chose (a) because it needs no exception.
- D-21: (a) name the hook in the template and in this repo's copy; (b) leave both, and the doc says that the plugin has only two gates and the hooks of shakedown. The build chose (a) because a reader consents on the basis of this list.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-11 AC-12 AC-13 AC-14 AC-15

AC-11: under jira, the prompt that `code-review.mjs` sends to the scope reviewer has a `ToolSearch` query with the three bare tool names, and the whole prompt holds no `mcp__` server name
AC-12: for the scope reviewer, under its bare and its qualified name, the hook that `hooks.json` wires passes the three reads under a manual, a plugin and a connector server name, and denies each of the 14 Atlassian write tools, any other MCP tool, `CronCreate`, `SendMessage`, `Monitor`, `WebSearch` and a tool name that does not exist; with broken JSON or without `jq` it denies this agent and still passes the main session and another agent; the matcher skips the common tools that it names; the frontmatter names no tool list and disallows Edit, Write, NotebookEdit, Agent and Skill
AC-13: exempt — only instruction text of a skill and an agent (D-14)
AC-14: `check-atlassian-server-names.sh` fails with the path and the line on a planted `mcp__atlassian__getJiraIssue` and on a planted whole-server name such as `mcp__claude_ai_Atlassian_Rovo`; it passes on the same text in a selftest file, on `mcp__acme__getAccessibleAtlassianResources` and on the real tree
AC-15: exempt — only docs (D-14)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The scope reviewer's prompt under jira | decided (D-1) |
| S-2 | The tools that the scope reviewer has | decided (D-3) |
| S-3 | The guard hook on the reviewer's tools | contract (D-5) |
| S-4 | The BLOCKED reason of the scope reviewer | decided (D-8) |
| S-5 | Intake's text on Jira tools | decided (D-9) |
| S-6 | The repo guard `check-atlassian-server-names.sh` | contract (D-10) |
| S-7 | Rule 4 of `docs/namespaces.md` | decided (D-13) |
| S-8 | Jira servers with other tool names | out-of-scope — the ticket leaves them out. |

## Checks

- `bash scripts/check-atlassian-server-names.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-dispatchers-and-readers.sh`
- `bash scripts/check-no-archeology.sh`
- `node plugins/review-toolkit/workflows/runtime-shim-selftest.mjs`

## Intake steps

Requirements: a written ticket. This intake corrected its stale parts: there are four server names now, and the second old guard is gone. spec-reviewer: no blocker. Its five warnings are in D-5, D-7, D-8, D-15 and D-16. implementability-probe: all five criteria covered, none blocks the build. Its two guess-points are in D-8 and D-16. It also found the wider pattern and the two tools that read MCP resources. They are in D-10 and D-5.

Split: not split again. The ticket is a slice of #1201. D-17 says why it is not one build with #1202.

Explore: done. Read the reviewer, `code-review.mjs`, the hooks of review-toolkit, the old guard, the intake text, the docs and the shim suite. Tried a test plugin with a stub Jira server in short Claude Code 2.1.357 sessions. Not tried: a real Jira server.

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
