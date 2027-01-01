# jira tracker adapter

Active when config `tracker.type: jira`. The read-only model: the
operator supplies a JIRA key, and the pipeline treats the tracker as **read-only**
(`tracker.writes: false`). It fetches the ticket via the Atlassian MCP and never
transitions or comments — the run’s audit trail is the PR: the run block the scheduler
posts on it and the review's verdict comment.

> **The "No JIRA writes" principle.** Nothing in the lane calls an Atlassian write tool
> (`transitionJiraIssue`, `addCommentToJiraIssue`, `editJiraIssue`, …). This keeps a run
> to a single outward-facing write — the PR — and avoids a redundant approval gate.
> **What enforces it:** under `tracker.writes: false`, `/dev-pipeline:run` starts every BUILD
> and REVIEW session without the Atlassian write tools (the scheduler's `--disallowedTools`
> list, on any server); the read tools stay. The list denies each tool whose name starts with a write
> verb and holds `Jira`, `Confluence` or `Jsm`, for example `mcp__*__create*Jira*`. It also denies the
> other write tools of version 1 of the Atlassian MCP server by name, and `executeWrite` and
> `executeDestructive` of version 2. `executeRead` is not on the list. The lane allows only the reads of
> **Prerequisite**, so with `tracker.writes: true` a session can write only when the operator's
> Claude Code settings allow `mcp__<server>__<tool>`. **Where it stops:** a
> `/dev-pipeline:review` or `/dev-pipeline:build` the operator invokes directly is
> operator-attended and keeps whatever tools that session has; the build skill tells the session
> to make no Jira write.

The table below is this adapter's operation contract.

> **A draft until the operator says otherwise.** Under both trackers the build opens a draft PR and
> the scheduler keeps it one — turning a ready PR back into a draft — for the whole run, approve
> included. The operator marks it ready for review.

## Prerequisite

An MCP server that offers `getJiraIssue` must be connected: the ticket is fetched through it. Its
name does not matter, and neither does where it comes from: a configured server, a plugin or a
claude.ai connector. Call whichever `getJiraIssue` the session exposes (`ToolSearch` to discover it
when it is a deferred tool).

`/dev-pipeline:run` allows its sessions these reads on any server:

| Read | Version 1 of the Atlassian MCP server | Version 2 |
| --- | --- | --- |
| the ticket | `getJiraIssue` | `getJiraIssue` |
| its comments | in the answer of `getJiraIssue` | `listJiraIssueComments` |
| its remote links | `getJiraIssueRemoteIssueLinks` | `listJiraIssueRemoteIssueLinks` |
| a linked page | `getConfluencePage` | `getConfluenceContent` |
| the cloudId | `getAccessibleAtlassianResources` | `getAccessibleAtlassianResources` |

The default version 2 address does not list all of these by name. There a session finds the read with
`discover` and runs it through `executeRead`. The lane allows `executeRead` only when the call's `name`
is a read of this table.

Before the claim it starts one short session in the main checkout to see whether a connected server offers
`getJiraIssue`. When none does, the run ends with `env-jira-access` and names the servers that need a
sign-in or failed. Sign in with `/mcp` in an interactive session, then launch the run again. A server
that is still connecting does not stop the run.

The sessions of the run then start without each connector of your claude.ai account that this session
shows as connected and that offers none of their reads: those of the table, `discover`, and for the
build and the review of a ticket with Figma frames the Figma reads. A connector that is not connected
stays, and so does every other MCP server. No setting brings such a connector back. When a run needs
its service, add the service as an MCP server of your own.

## Operations (all read-only on the tracker)

| Operation | jira implementation |
| --- | --- |
| **pickup** | Operator supplies the JIRA key on invocation (`/dev-pipeline:run PROJ-540 --build-model sonnet` — there is no sizing label to read). No queue, no claim, no label mutation. |
| **fetch-ticket** | `getJiraIssue` for the body and the comments; `listJiraIssueComments` when its answer does not hold all the comments; `getJiraIssueRemoteIssueLinks` → `getConfluencePage` for linked design/spec pages, or their version 2 names — on whichever server offers them (see **Prerequisite**). |
| **sequential ordering** (`sub-issues-sequential`) | **Operator-enforced:** the ordered sub-ticket specs presented at decomposition carry the `Predecessor:` / `Successor:` trailers and the "start this only once `<predecessor>` is done" note, and the operator honors that sequence when supplying the next key. |
| **create-sub-tickets** (`sub-issues` verdict) | Present the recommended sub-ticket specs to the operator; make **no** JIRA writes. The operator creates and re-queues them. |
| **close-out** | *no-op.* |
| **branch name** | `<branchPrefix><key-lowercased>`; `branchPrefix` is a per-user identifier + `/` (e.g. `jdoe/` → `jdoe/proj-540`). |
| **PR ticket reference** | The line `Closes [<KEY>](<browse URL>)` where the repo’s `pull_request_template.md` asks for the ticket, under any heading or none. The site in the URL comes from what the session’s Jira tools returned or from a link to the ticket in its text. With no site address, the line is `Closes [<KEY>]` as inline code. When the template does not ask, or there is none, the line goes under a `### Jira Items` heading. The branch/PR are still on GitHub (`gh pr create --draft` — see **A draft until the operator says otherwise** above). |

## Setting `branchPrefix` (the user identifier)

With JIRA the branch prefix is typically a per-user short name, not the git username.
The committed config is shared, so commit a team prefix there and let each engineer put their
own in a gitignored `.claude/second-shift.config.local.json` (`{"tracker":{"branchPrefix":"jdoe/"}}`),
which wins over the committed value for that engineer's runs and may set nothing else. When neither
file sets it, the scheduler stops with `env-branch-prefix` (exit 2). It never prompts, because spawned lane
sessions cannot ask.

## One repo per run

The scheduler works exactly one repo's worktree. A consumer whose work spans two repos runs the
lane once per repo, and the split happens at intake: one ticket per target repo.

## Config

```jsonc
"tracker": {
  "type": "jira",
  "writes": false,
  "keyPattern": "[A-Z]+-[0-9]+",
  "branchPrefix": "jdoe/"
}
```

Source control is GitHub under this adapter too: the build's commits, the review's verdict comment
and the run block on the PR are GitHub writes, and they land as the operator.
