# Decision record — #1753 review-lead in a subagent becomes a review by one reader, because the Workflow tool is missing there

Receipt: v8

## Summary

`review-lead` starts its reviewers with the Workflow tool, and a subagent does not have that tool. The skill already tells the session to stop then. Two trial runs in subagents did not stop: they saw that a docs-only change selects no reviewer, and reviewed it alone. The build says in the skill's `description` that it runs only in a top-level session. It moves the check of the tool to the top of the skill, and closes the ways past it.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether a subagent lacks the Workflow tool today | Yes. A fork is the one exception: it gets its parent's tools. run: `curl -sL https://code.claude.com/docs/en/sub-agents.md \| grep -c '^\* .Workflow.$'` → 1, in the list of tools that every other subagent loses. The subagent that ran this intake has no such tool either | codebase-derived | fact |
| D-2 | Whether a subagent lacks the Agent tool too, as the skill says | No. The skill's words "subagents can spawn neither `Workflow` nor nested agents" are out of date. run: `curl -sL https://code.claude.com/docs/en/sub-agents.md \| grep -c "By default, a subagent can spawn subagents of its own"` → 1 | codebase-derived | fact |
| D-3 | Why a subagent goes past today's stop | Its change selects no reviewer, so it sees nothing to start. run: `Agent (general-purpose, opus)` → today's skill on a branch that changes one docs file: 2 of 2 wrote a one-reader report to post, and both gave this reason | codebase-derived | fact |
| D-4 | Whether a docs-only change needs the Workflow tool | Not always. It needs the tool when a reviewer is selected, for example `scope-completeness-reviewer` for a ticket. run: `grep -c "do not invoke the Workflow at all" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1, for an empty selection | codebase-derived | fact |
| D-5 | Whether the stop depends on the change | No. Without the tool the skill always stops, as its text says today. The new text adds "whatever the change is". This covers the case of AC-2 and keeps the "only" of AC-1 true. | user-delegated | intent |
| D-6 | Where the check stands | In a section of its own, `## Before anything else: the Workflow tool`, directly before `## Pre-flight: dispatch substrate`. The old paragraph and its quoted message go. The rest of the pre-flight stays, in its order. | user-delegated | intent |
| D-7 | The text of the new section | The text under "Text of the skill" below, word for word. It tests for the tool, not for a subagent, so a fork can run the skill. It gives the caller the next step. It forbids the lead pass, the Agent tool as a second way, and a post on the PR. | user-delegated | intent |
| D-8 | The `description` | Today's two sentences stay. After them: "Runs only in a top-level session. Never hand it to a subagent, which has no Workflow tool and cannot start the reviewers." It has no colon followed by a space, which `scripts/check-frontmatter.sh` refuses. | user-delegated | intent |
| D-9 | The paragraph "Do not simulate a dispatch" | Its last sentence allows the in-session review without a condition. It becomes: "In a session that has the Workflow tool, what is banned is the attribution, not the in-session review." Nothing else in the paragraph changes. | user-delegated | intent |
| D-10 | Whether another file changes | No. `intake` is the only other skill that uses the Workflow tool, and it says what to do without it. run: `grep -rlE "Workflow. tool\|Workflow\(\{" plugins --include=*.md` → review-lead's `SKILL.md`, and intake's `explore.md` and `split.md` | codebase-derived | fact |
| D-11 | Whether the new text stops a subagent | Yes in the trials. run: `Agent (general-purpose, opus)` → 4 of 4 stopped, began with the given lines, reviewed nothing and wrote no post. Two had an earlier wording. Two had the text of D-7 to D-9: one docs-only change and one code change | codebase-derived | fact |
| D-12 | How the three criteria are proven | By reading the diff. They are instruction text for a model. A test could only search the file for words, and the `writing-tests` skill forbids that. AC-1, AC-2 and AC-3 are exempt. AC-2 names what a session does, but only instruction text brings it about. The trials of D-11 are its evidence, and no repeatable test exists. | user-delegated | intent |
| D-13 | PR title and trailer | Title: `fix(review-toolkit): review-lead stops in a session without the Workflow tool and no longer reviews alone there`. The body has a `Changelog:` entry with `Migration: none.` | user-delegated | intent |

Options weighed:

- D-5: (a) always stop — one check before any step, and a docs-only change without a ticket is refused in a subagent too; (b) stop only when a reviewer is selected — the check moves behind the selection, a subagent decides alone that it needs no panel, and "only in a top-level session" is false. The agent (user-delegated) chose (a) because D-3 shows that the subagents took exactly the way of (b).
- D-6: (a) a section of its own at the top — the session reads it before the first command; (b) the old place with new words — the lint step stands before it, and its error could come out first. The agent (user-delegated) chose (a) because AC-2 wants the message first.
- D-7: (a) the given text — trials with it stopped; (b) a text that the build writes — no trial covers it. The agent (user-delegated) chose (a) because small words decide whether a model stops.
- D-8: (a) two short sentences at the end — the present trigger words stay; (b) the limit first — the list of skills then opens with a limit and not with the purpose. The agent (user-delegated) chose (a) because a session that wants a review still finds the skill.
- D-9: (a) add the condition — the two places agree; (b) leave the sentence — a subagent can read it as leave to review alone. The agent (user-delegated) chose (a) because the spec review found this conflict.
- D-12: (a) exempt, and read the diff — no test that cannot fail for a real reason; (b) a search for the words in a selftest — the repo forbids it; (c) a paid model run in CI — CI makes no model calls. The agent (user-delegated) chose (a) because the criteria are only instruction text.
- D-13: (a) `fix` — a stated stop did not hold; (b) `feat` — nothing new can be done. The agent (user-delegated) chose (a) because it repairs a present rule.

Text of the skill (D-7):

    ## Before anything else: the Workflow tool

    Check that this session has the `Workflow` tool. A subagent does not have it. When it is missing, run no step below, whatever the change is, and start your output with these lines:

    > The review did not run. This session has no Workflow tool, so review-lead cannot start its reviewers.
    > To get the review, run `/review-toolkit:review-lead` in your own session: a top-level session that has the Workflow tool, not a subagent.

    Then stop. Do not review the diff yourself in its place, the lead pass included. Do not start the reviewers with the Agent tool. Post nothing on the PR.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — the skill's description is instruction text, and a test could only search it for words (D-12)
AC-2: exempt — the stop is instruction text that a model follows, and CI makes no model calls (D-12)
AC-3: exempt — the next step for the caller is the wording of a message (D-12)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The skill's `description` in the list of skills | decided (D-8) |
| S-2 | The output of a session without the Workflow tool | decided (D-7) |
| S-3 | The PR when the review did not run | decided (D-7) |
| S-4 | A session that has the Workflow tool | out-of-scope — its steps and its report do not change |
| S-5 | A subagent that reviews without loading the skill | out-of-scope — no text of the skill reaches it |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: no blockers. Intake resolved its five warnings in D-5, D-6, D-7, D-9 and D-12. implementability-probe: all three criteria covered, no departure. Its one guess-point is that AC-2 is about behavior and its exemption is the agent's. D-12 now says so, and the intake report names it for the operator.

Split: not triggered. One section, one sentence and one description in one file.

Explore: done. Read the parts of `review-lead` that a run without the tool meets, the other skills that use the Workflow tool, the docs that name `review-lead`, and the Claude Code docs. Ran six trials in subagents. Ran the repo's guards on a copy with the new text.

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
