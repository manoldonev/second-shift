# Decision record — #1716 A blind review cannot read the comments of a Jira ticket, and does not say so

Receipt: v7

## Summary

The Jira sessions of a run may call one more read, `listJiraIssueComments`. The prompts of the build, the review, pass 1 and the blind review name it as the second way to read the ticket's comments. A blind session that could not read the comments adds a `ticket-unavailable` note. The review session writes one `Not read:` line, so the posted verdict says it too.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the change adds to the grants | One read, `listJiraIssueComments`, on a server that offers it. No write tool is added. The ticket states this. The renamed read for remote links in Atlassian's new tool list is not part of it. | user-delegated | intent |
| D-2 | Which sessions have the gap | All four: the build, the review, pass 1 and the blind review. They share the `READS` list of the hook. run: `echo '{"tool_name":"mcp__acme__listJiraIssueComments","cwd":"/"}' \| bash plugins/dev-pipeline/tools/lane-permission-hook.sh --mcp jira` → no output, which is a refusal; the same call with a worktree → "is not on this session's allowlist" | codebase-derived | fact |
| D-3 | Where the grant goes | The jira part of `READS` in `lane-permission-hook.sh`. Inputs: `--mcp jira` (required), a worktree (optional), the call's `tool_name` on stdin (required). Outputs: an allow for `mcp__<any server>__listJiraIssueComments`, as for the other Jira reads. Errors: none — the hook exits 0, and without the jira family it answers as it does for any other tool. `build_allowlist` in `run.sh` does not change. | user-delegated | intent |
| D-4 | How a session reads the comments | It first asks `getJiraIssue` for the `comment` field, as today. When the answer has no such field, or does not hold all the comments, it calls `listJiraIssueComments` and reads every page. When no server offers that tool, or the call fails, it reviews or builds with what it has, and D-7 and D-9 apply. | user-delegated | intent |
| D-5 | What the prompt says about the tool's parameters | The prompt gives no parameter name of `listJiraIssueComments`. The session passes the ticket key in the form that the tool's own schema asks for. No test or text states the shape of its answer. | user-delegated | intent |
| D-6 | What is known about the tool | Atlassian's public list names it and calls it paginated. Not verified: its parameters, its answer, and whether `getJiraIssue` still returns comments. run: `WebFetch https://developer.atlassian.com/cloud/rovo-mcp/guides/supported-tools/` → "Get paginated comments for a work item.", with no parameters listed | codebase-derived | fact |
| D-7 | How a blind session says that it read no comments | It reviews with the summary and the description. It adds `- [note] N0 ticket-unavailable — could not read the comments of <KEY>`. Comments that it read only in part count as not read. A ticket with no comments gets no note. A ticket that was not fetched gets only the note of today. | user-delegated | intent |
| D-8 | What the join does with that note | The join drops it, as it drops the note of today: no count, no row, no changed verdict. run: `grep -n "NOTICKET=" plugins/dev-pipeline/tools/verdict-join.sh` → line 165 matches any note that starts with `ticket-unavailable` | codebase-derived | fact |
| D-9 | How the posted verdict says it | The review session writes `Not read: the ticket's comments (<why>).` in `## Notes` when it could not read all of them itself. This holds for the review session of `run.sh` and for the interactive review skill. The line is not a finding and does not change the verdict. The reason `ticket-unreadable` stays for a ticket that cannot be read at all. | user-delegated | intent |
| D-10 | What the review session does with a `ticket-unavailable` note of a blind session | It is not a finding. The review session leaves it out of `## Findings`. It reads the ticket and its comments itself. This holds for the review session of `run.sh` and for the interactive review skill. | user-delegated | intent |
| D-11 | A server without `listJiraIssueComments` | The run starts as today. The check before the claim still asks only for `getJiraIssue`. | user-delegated | intent |
| D-12 | Where the prompt text lives | The present sentences are extended in place: `ticket_text` in `plain-review.sh`, `build_prompt` and `review_prompt` in `run.sh`, and step 1 of the review skill. No shared text block is added. | user-delegated | intent |
| D-13 | A test for AC-6 | None. AC-6 is only docs and instruction text. | user-delegated | intent |
| D-14 | Which docs and skills list the Jira reads | The two adapter docs, the interactive review skill, and the review-lead skill, which starts the same blind session. The change touches two plugins. run: `git grep -ln getJiraIssueRemoteIssueLinks -- plugins/dev-pipeline plugins/review-toolkit/skills` → `tools/tracker/jira/README.md`, `skills/review/SKILL.md` and `review-lead/SKILL.md` list them, and `tools/tracker/README.md` line 30 names the ticket fetch | codebase-derived | fact |

Options weighed:

- D-1: (a) add `listJiraIssueComments` alone — this is what the ticket asks for; (b) add the other renamed reads of Atlassian's new tool list too — no measured refusal shows a need. The agent (user-delegated) chose (a) because the ticket asks for one read.
- D-3: (a) add the name to `READS` — one word, and all four sessions get it; (b) allow every tool whose name starts with `list` or `get` — a new server tool passes with nobody's decision. The agent (user-delegated) chose (a) because the list stays exact. No new mechanism: (a) is that option, and it loses nothing.
- D-4: (a) `getJiraIssue` first, then the new tool — a server that returns the comments needs no second call; (b) the new tool first — each run makes one more call, and a server without the tool needs a fallback too. The agent (user-delegated) chose (a) because it works on both kinds of server and keeps what works today.
- D-5: (a) name no parameter — the session reads the tool's schema; (b) name `issueIdOrKey` and a page size — a wrong name makes the call fail, and the public docs do not give them. The agent (user-delegated) chose (a) because the parameters are not verified.
- D-7: (a) reuse the `ticket-unavailable` slug with another text — the join handles it with no change; (b) a new slug — the join would add it to the verdict and turn an approve into needs-work until its pattern also changes. The agent (user-delegated) chose (a) because the ticket asks for the way of today. A part that was not read can hold a requirement, so it counts as not read.
- D-9: (a) one `Not read:` line in `## Notes` — the operator sees it on the PR, in a form the review already uses; (b) No new mechanism: the blind note alone — the join drops it, so the posted verdict stays silent; (c) needs-work with `ticket-unreadable` — each run on such a server is blocked. The agent (user-delegated) chose (a) because the ticket says that nothing in the run tells it.
- D-10: (a) say that the note is no finding — an approve stays possible; (b) say nothing — the review session can copy the note as a finding, and that blocks the PR. The agent (user-delegated) chose (a) because no build can fix the note.
- D-11: (a) start the run — a server that returns the comments in `getJiraIssue` still works; (b) refuse the run — a server that works today stops working. The agent (user-delegated) chose (a) because the tool is only a second way to read.
- D-12: (a) extend the sentences in place — four small edits; (b) one shared text block — one copy, and a new marker pair with its check. The agent (user-delegated) chose (a) because the sentences differ and the edit is small.
- D-13: (a) no test — the change is text that no run reads as data; (b) a check that a doc names the tool — a guard on wording, which this repo does not keep. The agent (user-delegated) chose (a) because the repo keeps no such guard.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: with `--mcp jira`, the hook allows listJiraIssueComments under three server names, with and without a worktree. With only the figma family, and with no `--mcp`, it does not. A Jira write tool is still not allowed
AC-2: in a jira run of run.sh, the hook in the settings of the build, the review, pass 1 and the blind review allows listJiraIssueComments under a new server name, and none of that server's other tools
AC-3: in a jira run, the prompts of the build, the review, pass 1 and the blind review ask getJiraIssue for the comments, and name listJiraIssueComments for an answer that does not hold all of them
AC-4: the Jira ticket text of pass 1 and the blind review asks for a ticket-unavailable note with the ticket's key when the ticket was fetched and its comments could not be read, or only in part, and for no note when the ticket has no comments
AC-5: in a jira run, the review prompt asks for the `Not read:` line about the ticket's comments, and says that a ticket-unavailable note of pass 1 or the blind review is not a finding
AC-6: exempt — the docs and the interactive review skill are only docs and instruction text (D-13)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The hook's answer to a call | contract (D-3) |
| S-2 | The ticket text of the blind sessions | decided (D-4) |
| S-3 | The build and the review prompt | decided (D-4) |
| S-4 | The blind session's note | decided (D-7) |
| S-5 | The posted verdict when no comments were read | decided (D-9) |
| S-6 | A ticket with no comments | decided (D-7) |
| S-7 | A server without the new tool | decided (D-11) |
| S-8 | The tool list of the scope-completeness reviewer | out-of-scope — it reads no comments under either tracker, and the ticket does not name it. |
| S-9 | The build's allow-list for `gh` commands | out-of-scope — #1717 owns it. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-atlassian-server-names.sh`

## Intake steps

Requirements: a bug report, checked against the code. AC-1 to AC-6 were written into the ticket. No spec-reviewer, because the input is a bug report. The implementability probe found 3 guess-points, and D-4, D-7, D-9, D-10 and D-14 settle them. The operator had delegated the decisions, so nobody was asked.

Split: not triggered. One deliverable that fits one build session.

Explore: done. Read the hook, `plain-review.sh`, the prompts in `run.sh`, `verdict-join.sh`, their suites, the review skill and the Jira adapter's docs. Ran the hook on three tool names. Read Atlassian's public tool lists and upgrade guide.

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
