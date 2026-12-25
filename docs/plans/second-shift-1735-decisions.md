# Decision record — #1735 The lane's block list does not know the write tools of Atlassian MCP version 2

Receipt: v7

## Summary

The lane denies Atlassian writes by verb and product, beside the 14 names of today. It also denies `executeWrite` and `executeDestructive`. The lane's hook and the scope reviewer's guard allow the version 2 names of the reads that they allow today. They allow `executeRead` only for those reads. The gap was not seen in a run, and no Atlassian server was called for this record.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a probe, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What stops a tool that the operator's settings allow | A deny rule or a `PreToolUse` hook that exits 2. A `PermissionRequest` hook is not asked, so the lane's hook cannot stop such a write. run: `claude -p` → on 2.1.358, with a local fake MCP server, `permissions.allow: ["mcp__acme"]` and a `PermissionRequest` hook that denies all: 10 of 11 tools ran, that hook was called 0 times, and the tool that a `PreToolUse` hook refused did not run. With no allow rule that hook was called for the other 10, and none ran | codebase-derived | fact |
| D-2 | Whether a deny rule takes a pattern in the tool part of the name | Yes. The matched tools are not in the session at all. run: `claude -p --disallowedTools "mcp__*__create*Confluence*,mcp__*__add*Jira*,mcp__*__executeWrite,mcp__*__executeDestructive"` → with the server and the allow rule of D-1, the init event lists neither `createConfluenceContent`, `addOrEditJiraIssueComment`, `addCommentToJiraIssue` nor the two execute tools, and it still lists `createNote`, `getJiraIssue` and `executeRead` | codebase-derived | fact |
| D-3 | The form of the block | Deny rules by verb and product: `mcp__*__<verb>*<product>*`. They go into `atlassian_writes` in `plain-review.sh`, so each session that has the list today gets them. The 14 names stay in the list as they are. | user-delegated | intent |
| D-4 | The verbs and the products | Products: `Jira`, `Confluence`, `Jsm`. Verbs: add, approve, archive, complete, convert, copy, create, decide, delete, disable, edit, enable, manage, move, remove, reopen, replace, restore, set, star, transition, unarchive, unstar, unwatch, update, upload, watch. Each verb goes with each product. `Jsm` is in because a request there is a Jira work item. | user-delegated | intent |
| D-5 | Whether the rules of D-4 cover Atlassian's list | Yes, for the published version 2 list of 25 December 2026. run: `<each tool name of the supported-tools page matched against the 81 patterns and the two execute names>` → 69 Jira, Confluence and Jira Service Management writes, 0 not matched. 171 read and search tools of all products, 0 matched | codebase-derived | fact |
| D-6 | `executeWrite` and `executeDestructive` | Denied by exact name on any server, in `atlassian_writes`. A tool with exactly this name on a server that is not Atlassian's is refused too. | user-delegated | intent |
| D-7 | `executeRead` in the block list | Not denied. A session reaches the remote links and the comments through it on the default version 2 address. Atlassian documents it for reads. It is not documented that the server refuses a write tool there. When the operator's settings allow the whole server, nothing in the lane looks at the call's `name`. | user-delegated | intent |
| D-8 | Which reads the default version 2 address does not list | `listJiraIssueRemoteIssueLinks` and `listJiraIssueComments`. `getJiraIssue`, `getAccessibleAtlassianResources`, `getConfluenceContent`, `discover` and the execute tools are listed. The page says that tools marked Primary are visible directly. run: `grep -n "(Primary)" <text of the supported-tools page>` → the five are marked, the two are not | codebase-derived | fact |
| D-9 | Where the `executeRead` call names its tool | In the top-level argument `name`, beside `cloudId` and `inputs`. This is from Atlassian's public skill files and was not checked on a server. run: ``gh api repos/atlassian/atlassian-mcp-server/contents/skills/teamwork-graph-context/adapters/claude.md`` → "run through `executeRead` … with the operation's `name`, `cloudId` and `inputs`" | codebase-derived | fact |
| D-10 | The reads that the lane's hook adds | In the jira family: `listJiraIssueRemoteIssueLinks`, `getConfluenceContent` and `discover`, under any server name. Also `executeRead`, only when `tool_input.name` is a string that equals one of the family's reads, `listJiraIssueComments` of #1716 included. `discover` and the execute tools do not count as such a read. In all other cases `executeRead` is treated as any tool that is not on the list. | user-delegated | intent |
| D-11 | The scope reviewer's guard | It has no write gap: it refuses each tool that it does not list. It gains `listJiraIssueRemoteIssueLinks`, `discover`, and `executeRead` when `tool_input.name` is exactly `listJiraIssueRemoteIssueLinks`. An `executeRead` with another name, with no name or with an input that cannot be read is refused with exit 2. It gains no Confluence read and no comment read, because it has none today. | user-delegated | intent |
| D-12 | How a session learns of `executeRead` | One sentence in each of the four Jira prompts: the build and the review in `run.sh`, and the shared ticket text in `plain-review.sh`. It says that a read which no server lists by its name can run through `executeRead` on a server that offers it, after `discover` finds it. It names `listJiraIssueComments` and `listJiraIssueRemoteIssueLinks`. It stands before the sentence of #1716 on what to do when the comments cannot be read, and that sentence then counts both ways as tried. | user-delegated | intent |
| D-13 | The scope reviewer's search query | `ATLASSIAN_MCP_TOOLSEARCH` in `code-review.mjs` and the query in the agent's text gain `listJiraIssueRemoteIssueLinks`, `discover` and `executeRead`. The agent's text says how to use the last two. | user-delegated | intent |
| D-14 | A lane that may write to the tracker | Nothing changes for its build and its review. The list is added only when `TRACKER_WRITES` is not true. Its prompts name no write tool. They ask for an edit of the ticket's description, and `createJiraIssue`, `editJiraIssue` and `transitionJiraIssue` have the same names on version 2. run: `grep -c '"$TRACKER_WRITES" = true \] \|\| DISALLOWED' plugins/dev-pipeline/skills/run/run.sh` → 1. run: `grep -nE "createJiraIssue\|editJiraIssue\|transitionJiraIssue" <text of the supported-tools page>` → all three are listed | codebase-derived | fact |
| D-15 | The code that this builds on | `main` after #1716 merged. #1724 and #1725 change other parts of `run.sh`, and #1725 changes a refusal text in the hook. No row here depends on them. The one that merges second keeps both texts in a conflict. | user-delegated | intent |
| D-16 | Where the tests go | Extend present cases. `plain-review-selftest.sh` p18: the rules against tables of version 2 writes, reads and other servers' tools, by pattern match, with the names of D-19; its count of 14 goes. `run-mcp-access-selftest.sh` ma1 and ma2: the sessions. `lane-permission-hook-selftest.sh` h9: the reads. `scope-reviewer-tool-guard-selftest.sh` and `runtime-shim-selftest.mjs` H2d: the scope reviewer. `run-claim-selftest.sh` v2 and `run-joined-selftest.sh` j8: the prompts. | user-delegated | intent |
| D-17 | The form of AC-6 | Exempt. The criterion is only docs and instruction text. The operator gave the agent the choice for such criteria. | user-delegated | intent |
| D-18 | PR title | `fix(dev-pipeline,review-toolkit): the lane blocks the write tools of Atlassian MCP version 2 and can use its reads`. The `Changelog:` trailer says that `executeWrite` and `executeDestructive` are denied on any server. | user-delegated | intent |
| D-19 | The version 2 names for the test tables | Real names from Atlassian's list. One write per verb: `addOrEditJiraIssueComment`, `approveJsmRequestResolverPlans`, `archiveConfluenceContent`, `completeConfluenceTask`, `convertJiraIssueHierarchy`, `copyConfluenceContent`, `createJiraIssue`, `decideJsmRequestApproval`, `deleteJiraIssue`, `disableConfluencePublicLink`, `editJiraIssue`, `enableConfluencePublicLink`, `manageJiraProjectVersion`, `moveConfluenceContent`, `removeConfluenceReaction`, `reopenConfluenceTask`, `replaceConfluenceContentPermissions`, `restoreConfluenceContentVersion`, `setConfluenceSpaceInstructions`, `starConfluenceContent`, `transitionJiraIssue`, `unarchiveConfluenceContent`, `unstarConfluenceContent`, `unwatchConfluenceContent`, `updateJiraProject`, `uploadAttachmentToJiraIssue`, `watchJiraIssue`. Reads: `getJiraIssue`, `listJiraIssueComments`, `listJiraIssueRemoteIssueLinks`, `listJiraIssueWorklogs`, `downloadJiraIssueAttachment`, `lookupJiraAccountId`, `searchJiraIssuesUsingJql`, `getJiraWorkflows`, `getConfluenceContent`, `listConfluenceComments`, `diffConfluenceContentVersions`, `exportConfluenceContent`, `resolveConfluenceContentMacros`, `searchConfluence`, `getJsmRequest`, `searchJsmRequests`. The version 1 reads are those that the hook allows today. run: `<the tool names of the supported-tools page, sorted by permission group>` → each name above is on it, the writes in a write, delete or manage group and the reads as reads | codebase-derived | fact |

Options weighed:

- D-3: (a) deny rules by verb and product — one function changes, a deny wins over each allow, and a new tool with a known verb is covered; a write with a new verb is not covered; (b) No new mechanism: add the version 2 names to the list in `plugins/dev-pipeline/tools/plain-review.sh` — 69 names today, and each new tool is a gap until someone adds it; (c) a `PreToolUse` hook that allows a few reads and refuses each other tool with `Jira` or `Confluence` in its name, the form of `scope-reviewer-tool-guard.sh` — it also covers a new verb, but it needs a new hook in each session, also under github, it must know whether the lane may write, a call passes when the hook times out, and it takes away reads that the operator's settings allow today; (d) deny each tool of the Atlassian server but the reads — a deny rule has no exception, and the server's name is free text. The agent (user-delegated) chose (a) because it needs no tool name, uses the list's present path into each session, and the guard is against accidents.
- D-4: (a) the 27 verbs of Atlassian's writes with three products — 81 short rules; (b) only the verbs that each product uses today — fewer rules, and a gap when a product gets a verb that another has; (c) also Bitbucket, Loom, Goals and the other products — names such as `createGoal` and `createProject` do not say Atlassian, and the ticket asks for Jira and Confluence. The agent (user-delegated) chose (a) because each rule still holds a product name that marks an Atlassian write.
- D-6: (a) deny the two exact names on any server — the 14 names work the same way, and another server's tool of the same name is lost to the lane; (b) deny them only on a server that also offers `getJiraIssue` — the launch check knows the servers only under jira, and a server that connects late is missed; (c) let a hook read the inner tool name — a write is a write whatever its name. The agent (user-delegated) chose (a) because no other server with these names is known and the cost is one refused tool.
- D-7: (a) do not deny it — the remote links stay readable on the default address; (b) deny it — no doubt about a write remains, but expected point 3 fails there, because a deny also wins over the hook's allow. The agent (user-delegated) chose (a) because Atlassian separates the three tools by risk, and the guard is against accidents.
- D-10: (a) the renamed reads, `discover`, and `executeRead` by its `name` — each read of today works on both kinds of address; (b) only `listJiraIssueRemoteIssueLinks` — it works only on the `?tools=all` address, and a linked page stays closed; (c) `executeRead` with any name — an unattended session could read all of Jira and Confluence. The agent (user-delegated) chose (a) because it opens no kind of read that the lane does not have today, except the search for a tool.
- D-11: (a) the same rule in the guard, for the one read that it has — a few more lines; (b) No new mechanism: add only `listJiraIssueRemoteIssueLinks` to the list in `plugins/review-toolkit/scripts/scope-reviewer-tool-guard.sh` — the read is lost on the default address. The agent (user-delegated) chose (a) because the reviewer uses the links as evidence of sibling PRs.
- D-12: (a) one sentence in the four prompts — a session uses the grant; (b) no text — the prompt of #1716 tells the session to give up when no server lists the comments tool. The agent (user-delegated) chose (a) because a grant that no text names is used by chance.
- D-13: (a) three more words in the query — the search finds the reads of both versions; (b) leave the query — on version 2 the reviewer does not load the tool. The agent (user-delegated) chose (a) because the tools are deferred in that session.
- D-15: (a) build after #1716 only — the ticket already says so; (b) wait for #1724 and #1725 too — nothing here needs them. The agent (user-delegated) chose (a) because the overlap is only nearby text.
- D-16: (a) extend present cases — each behavior has a suite today; (b) a new suite for the rules — a second place for the same list. The agent (user-delegated) chose (a) because the repo asks for it.
- D-17: (a) exempt — no test can prove instruction text; (b) search the texts for the names — the repo forbids it. The agent (user-delegated) chose (a) because the operator gave the agent the choice for such criteria.
- D-18: (a) `fix` — a block that exists misses new names; (b) `feat` — a minor release for no new ability. The agent (user-delegated) chose (a) because the ticket is a bug.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: with tracker writes off, the deny list of the build, the review and both blind sessions matches a version 2 write of each verb in Atlassian's list, `executeWrite`, `executeDestructive` and the 14 version 1 names on a server of any name, and it matches no read of either version, not `executeRead`, not `discover`, not `createNote` and not `createProject`
AC-2: with tracker writes on, both blind sessions are denied the version 2 writes and the two execute tools, and the build and the review are denied none of them
AC-3: with the jira family, the hook allows `listJiraIssueRemoteIssueLinks`, `getConfluenceContent`, `discover`, and `executeRead` whose `name` is an allowed read, on a server of any name; it gives no allow for `executeRead` with a write's name, another read's name, no name, or without the jira family
AC-4: the guard lets the scope reviewer call `listJiraIssueRemoteIssueLinks`, `discover` and `executeRead` with that name, and refuses `executeRead` with another name or none, `executeWrite` and `executeDestructive`; the dispatched search query names the version 2 reads
AC-5: under jira, each of the four prompts tells the session to find an unlisted read with `discover` and to run it with `executeRead`
AC-6: exempt — only docs and instruction text of the READMEs, the review skills and the agent (D-17)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The deny list of each lane session | decided (D-3) |
| S-2 | The generic tools of version 2 | decided (D-6) |
| S-3 | The reads that the lane's hook allows | decided (D-10) |
| S-4 | The scope reviewer's guard and its refusal | decided (D-11) |
| S-5 | The Jira prompts of the four sessions | decided (D-12) |
| S-6 | The scope reviewer's search query | decided (D-13) |
| S-7 | An interactive `/dev-pipeline:build` | out-of-scope — the operator attends it, and it keeps its tools today. |
| S-8 | The launch check for `getJiraIssue` | out-of-scope — the tool has the same name on version 2. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a bug ticket with evidence and no criteria. Wrote six criteria, the chosen form of the block and the scope limits into its body. No spec-reviewer pass, because the route for a bug has none. implementability-probe: 1 guess-point, on the names for the test tables. D-19 settles it.

Split: not triggered. One function, one hook, one guard and the texts beside them fit one build session.

Explore: done. Read the block list, the hook, the guard, their suites, the prompts, PR 1721 and the records of #1724 and #1725. Read the docs of Atlassian and Claude Code. Ran three probe sessions with a local fake server.

Fan-out: failed, see Fan-out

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
