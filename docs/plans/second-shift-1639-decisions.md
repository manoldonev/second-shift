# Decision record — #1639 Under jira, the PR body's `Closes [GH-<n>]` line links to an unrelated issue of the repo

Receipt: v6

## Summary

Under jira, the build prompt asks for the ticket line as a link: `Closes [KEY](<browse URL>)`. When the session has no address of the Jira site, it writes `Closes [KEY]` as inline code and guesses nothing. The build and review prompts ask for a link or inline code for every other Jira key. The PR-body check does not change.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, the docs or a trial, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The form of the ticket line | `Closes [KEY](<browse URL>)`. The key stays in plain square brackets directly after `Closes`, because every reader looks for that. The place of the line is the one that #1019 chose. The linked form also replaces the template's own ticket line there. | user-delegated | intent |
| D-2 | Where the browse URL comes from | It is `<site>/browse/<KEY>`. The site is one that a Jira tool returned in this session: the ticket's own web address, or the site URL that `getAccessibleAtlassianResources` lists for the ticket's cloudId. A link to this ticket in the ticket text also counts. An `api.atlassian.com` address is not a site. No config key is added. | user-delegated | intent |
| D-3 | When the session has no site address | It writes the line as inline code: a backtick, `Closes [KEY]`, a backtick. It never guesses a host, and it does not stop or name a skipped command for this. Departs from AC-1: Under `jira`, the build prompt asks for the linked form of the `Closes` line. The ticket body now states this choice. | user-delegated | intent |
| D-4 | Whether the forms avoid the wrong link | They do, rendered with this repo as the context. run: `gh api markdown --input <text>` → `Closes [GH-42]` links to number 42 here, the linked form links only to the Jira URL, the inline code links nowhere, and `acme-GH-42-decisions.md` links nowhere | codebase-derived | fact |
| D-5 | Whether the readers take the forms | The three forms of the rule in #1019 do. run: `/bin/bash readers.sh` → the check, the launcher and the review filter, under `jq` and `gh --jq`, find `GH-42` in the linked, the inline-code and the bare line, also as list items; a key in backticks inside the brackets is not found | codebase-derived | fact |
| D-6 | Whether a site address is available | Probably, through the cloudId lookup. The REST endpoint for that lookup returns each site's URL. The MCP tool itself was not tried. run: `curl -sL https://developer.atlassian.com/cloud/jira/platform/oauth-2-3lo-apps/ \| grep -o 'your-domain2.atlassian.net'` → the example response holds that host in its `url` field | codebase-derived | fact |
| D-7 | Where the prompt says it | Item 4 of the round 1 list names the linked form. One line under jira, outside the round 1 list, holds the rules of D-2, D-3 and D-8. So a later round that repairs the body follows them too. The first `Closes [KEY]` in the prompt stays readable for the fake session of the suites. | user-delegated | intent |
| D-8 | Other Jira keys | Under jira, `build_prompt` and `review_prompt` each get one sentence: write every Jira key in the PR body or in a PR comment as a link or as inline code. That includes this ticket's own key outside the `Closes` line. Each states the reason in a few words. The sentence is plain text in each place, with no `SHARED` or `LOCKSTEP` block. It holds for every key, so a custom autolink prefix is covered. It does not touch the ban on the key in the PR title and in commits. | user-delegated | intent |
| D-9 | The manual review | The tracker note at the top of `review/SKILL.md` gets the same sentence for the verdict comment. `/dev-pipeline:build` uses the build prompt, so `build/SKILL.md` does not change. | user-delegated | intent |
| D-10 | Whether the check refuses the bare form | No, also not for the prefix `GH`. The check and its finding text stay as #1019 leaves them. AC-2 keeps the bare form valid. | user-delegated | intent |
| D-11 | What GitHub documents | `GH-26` is a reference to issue or PR 26, and a reference adds a backlink by default. For closing keywords only the forms with `#` are listed. run: `gh api repos/github/docs/contents/content/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue.md --jq .content \| base64 -d \| grep 'KEYWORD #'` → `KEYWORD #ISSUE-NUMBER`, and no row with `GH-` | codebase-derived | fact |
| D-12 | The unproven part | Nobody tried whether `Closes [GH-n]` closes number n on merge. No row depends on the answer: the two new forms hold no GitHub reference in either case. | user-delegated | intent |
| D-13 | `post-pending-review.sh` | It does not change. It does not know the tracker. Under github a `GH-<n>` in a report can be a real reference. | user-delegated | intent |
| D-14 | Where the test cases go | New cases in `run-claim-selftest.sh`, beside the jira cases, prove all four criteria. `run-selftest-lib.sh` does not change. A body comes from a wrapper in the suite, set as `RUN_CLAUDE` after `fixture`, as #1019 does it. The plan tags only `run-claim-selftest.sh`. | user-delegated | intent |
| D-15 | Cases for the other readers | The body list in `herdr-adapter-selftest.sh`, which #1019 uses for the launcher and the review filter, gets the linked and the inline-code form. They pass without this change, so the plan does not tag that suite. If the filter that #1019 leaves refuses text after the key, this build repairs the filter. The same holds for the reader that #995 adds, `run.sh --review-only`: the build runs both forms through it and repairs it only if it refuses one. | user-delegated | intent |
| D-16 | Texts | `tools/tracker/README.md` and `tools/tracker/jira/README.md` name the linked form and the fallback where they name `Closes [<KEY>]`. | user-delegated | intent |
| D-17 | Order | The build starts after #1019 is merged, and so after #1616, #1611, #1617 and #995. It also follows #1202, which edits the jira lines of the same prompts and keeps `getAccessibleAtlassianResources` allowed. The build reads those merged changes first. | user-delegated | intent |
| D-18 | PR title and trailer | `fix(dev-pipeline): under jira the ticket line links to the Jira ticket`. The body has a `Changelog:` trailer. Migration: none. | user-delegated | intent |

Options weighed:

- D-1: (a) key in brackets, then the URL — a normal link, and all readers find it; (b) the whole phrase as the link text — the readers do not find the key. The agent chose (a) because of D-5.
- D-2: (a) No new mechanism: what the session's tools returned — nothing to configure; (b) a config key for the Jira host — always there, but each jira repo must set it. The agent chose (a) because the operator chose no settings for this line in #1019.
- D-3: (a) inline code — no wrong link, and the check passes; (b) the bare form — the wrong link stays for the prefix `GH`; (c) stop the build — a missing address would cost a run. The agent chose (a) because it is safe in every case.
- D-7: (a) form in item 4, rules in every round — a repaired body keeps the link; (b) all in item 4 — a later round never sees it. The agent chose (a) because the check sends a missing line back in a later round.
- D-8: (a) both prompts, in plain text — the PR body, replies and verdict are covered; (b) only the build prompt — the verdict keeps the wrong link; (c) a shared block — `run.sh` would have one more block to check before each claim, for one sentence. The agent chose (a) because it costs one sentence.
- D-9: (a) one sentence — the manual verdict has the same fault; (b) leave it — the note would still say that nothing else differs under jira. The agent chose (a) because it is instruction text only.
- D-10: (a) no refusal — present bodies keep passing; (b) refuse the bare form for `GH` — it forces the link, but a body can then fail over a missing address. The agent chose (a) because the ticket asks for it in AC-2.
- D-12: (a) leave it unproven — nothing waits; (b) a merge in a scratch repo — a proof that changes no decision. The agent chose (a) because the calling session ruled out a new repo.
- D-13: (a) no change — no new input; (b) wrap `GH-<n>` there — it needs the tracker from each caller and can break a real reference. The agent chose (a) because no such report is known.
- D-14: (a) the present suite — the jira cases stand there; (b) a new suite — one more file for four cases. The agent chose (a) because it is smaller.
- D-15: (a) two more bodies in the present list — the readers stay pinned; (b) none — a later edit of the filter could lose the ticket unseen. The agent chose (a) because the filter of today refuses the linked form.
- D-16: (a) the lines that name the form — they would be wrong; (b) leave them — two texts disagree with the prompt. The agent chose (a) because it is three lines.
- D-17: (a) after #1019 and #1202 — no conflict; (b) before them — the filter of today would lose the ticket on every new PR. The agent chose (a) because of that filter.
- D-18: (a) `fix` — a wrong link goes away; (b) `feat` — no new capability is added. The agent chose (a) because it is the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: the first build prompt of a jira run asks for `Closes [KEY](` with a browse URL, names the allowed sources of the site address, and gives the inline-code line for the case without one
AC-2: a jira run whose session writes the linked line that its prompt names, with a URL filled in, ends `approved`; so does a run with the inline-code line and one with the bare line
AC-3: in a jira run with a second build round, both build prompts and the review prompt ask for a link or inline code for every Jira key outside the `Closes` line, this ticket's own key included
AC-4: the build and review prompts of a github run hold neither the linked form nor the sentence on Jira keys, while those of a jira run in the same suite hold both, and the github line stays `Closes #N`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The ticket line in a jira PR body | decided (D-1) |
| S-2 | The ticket line without a site address | decided (D-3) |
| S-3 | The build prompt under jira | decided (D-7) |
| S-4 | The review prompt under jira | decided (D-8) |
| S-5 | The manual review skill | decided (D-9) |
| S-6 | The PR-body check and its finding | decided (D-10) |
| S-7 | The review filter, the herdr launcher and `--review-only` | decided (D-15) |
| S-8 | A pending review from `post-pending-review.sh` | decided (D-13) |
| S-9 | Findings and record rows that the scheduler copies | out-of-scope — a prompt sentence does not reach text that a script copies. |
| S-10 | PR bodies under the github tracker | out-of-scope — AC-4 keeps them as they are. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket, amended. spec-reviewer: one blocker, that the review filter of today refuses the linked form. D-15 and D-17 answer it. Its gaps are in D-2, D-3, D-7, D-8, D-10 and D-13. implementability-probe: one round, no blocking guess-point. Its three are settled in D-8 and D-15.

Split: not split. A few lines in one script, one skill note, two READMEs and two suites.

Explore: done. Read both prompts, the check, each reader of the ticket line, the jira cases of the suites, and the records of #1019, #1202, #1617 and #995. Rendered the forms through GitHub's markdown API. Read GitHub's and Atlassian's public docs.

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
