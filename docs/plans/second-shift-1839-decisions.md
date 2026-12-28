# Decision record — #1839 One command reviews any pull request: /dev-pipeline:review hands a PR that the lane did not build to review-lead

Receipt: v8

## Summary

`/dev-pipeline:review <pr>` no longer refuses a PR that the lane did not build. It says so in one line, checks the PR out and runs `review-lead` on it. A lane PR gets the lane review as today. The test for a lane PR gets stricter: the body must also have the `Record baseline:` line.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | One command for both kinds of PR | Yes. On a lane PR, `/dev-pipeline:review` gives the lane review. On any other PR it gives what `review-lead` does. | user-answered | intent |
| D-2 | What marks a lane PR | The PR body names a decision record and also has a line `Record baseline: <sha>`. A body that only mentions a record is not a lane PR. From: F-11, F-12. Departs from the ticket's Watch out, as first written: "How the test for is this a lane PR reads the PR body stays as it is." Here the test gets stricter. | user-answered | intent |
| D-3 | How the session hands over | It says in one line that this is not a lane PR and that it gets the `review-lead` review. After the checkout of D-4, it loads `review-toolkit:review-lead` with the Skill tool. That load is the last thing that the lane skill asks for on such a PR. The text there says three things. No other step or rule of the lane skill applies any more, its reading and dispatch bans included. The session posts no verdict comment, sets no status or label, and collapses no earlier verdict. After a compaction it reads the `review-lead` file again and goes on with it. From: F-21 | user-delegated | intent |
| D-4 | How `review-lead` gets the right diff | Before the load, the session runs `gh pr checkout <pr>` without `--detach`, so the PR's branch is the current branch. It confirms two things: HEAD is the PR's `headRefOid`, and `gh pr view` with no number names this PR. With the load it gives `review-lead` the PR and the PR's own base branch, in words such as "PR <n>, base branch <b>". It never gives a bare number, because `review-lead` reads that as the ticket. When the checkout or a check fails, it gives the reason and ends the turn. | user-delegated | intent |
| D-5 | A lane PR whose body lost the mark | It is handed over like any other PR. The one line names the two things that a lane PR's body holds, the record and the `Record baseline:` line, so the operator can repair the body and run the command again. There is no separate stop. From: F-10 | user-delegated | intent |
| D-6 | The skill description that every session loads | It says that the command reviews any PR, and which review each kind gets. It is no longer than today. | user-answered | intent |
| D-7 | Tests | None for the hand-over and the docs, so AC-1, AC-2, AC-5, AC-6, AC-7 and AC-8 have no test. The first real use shows the hand-over. The stricter test of D-2 does get a case, which fails without it. It goes in `herdr-adapter-selftest.sh`, which already reads the filter from the skill. From: F-18 | user-answered | intent |
| D-8 | Why the refusal exists | The command was run by mistake on a PR that no lane built. It posted a lane verdict and a status there. D-3 keeps that protection. run: `gh pr view 1151 --json body --jq .body` → "posted a verdict and a commit status on someone else's PR" | codebase-derived | fact |
| D-9 | What `review-lead` writes on GitHub | Only a pending review, and only after a yes to its offer. run: `grep -c "Nothing is posted without the reviewer's yes" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-10 | Why the checkout is needed, by branch | `review-lead` has no input for a PR number. It diffs the HEAD of the checkout. It finds the ticket, the frames and the PR to post on from the current branch. A detached checkout breaks all of these. In a detached worktree, run: `gh pr view --json number` → could not determine current branch: not on any branch | codebase-derived | fact |
| D-11 | Whether a skill can load a skill of another plugin | Yes. The lane review itself does it for the frame comparison. run: `grep -n "frame-compare. with the Skill tool" plugins/dev-pipeline/skills/review/SKILL.md` → 294 | codebase-derived | fact |
| D-12 | Whether `review-lead` could be the one command instead | No. It would have to load a skill of dev-pipeline, and the repo forbids that direction. cited (convention): docs/namespaces.md:7 | codebase-derived | fact |
| D-13 | A session that cannot run `review-lead` | No new check. Without a Workflow tool, `review-lead` prints the reason and stops. Without review-toolkit, the Skill tool fails, and the session gives that reason. An older `review-lead` still gives its own review. run: `grep -c "The review did not run. This session has no Workflow tool" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-14 | Whether `review-lead` or `run.sh` changes | Neither. `run.sh` copies only marked blocks of the review skill, and the refusal is outside them. `review-lead` takes a base that the person names, and each of its diffs uses that one base, so passing it is enough. run: `grep -c "= the user's specified base if given" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-15 | Which docs become false | The opening of the review skill, `README.md` (the manual review and the plugin table), `docs/onboarding.md` (the reviewers section), `docs/inventory.md` (the dev-pipeline row) and the `description` in dev-pipeline's `plugin.json`. The description of `review-lead` stays true and is not changed. The version field stays. run: `git grep -ln "the manual review\|the review by hand\|run when you run ./review-toolkit:review-lead. yourself\|the build and the review by hand" -- README.md docs/onboarding.md docs/inventory.md plugins/dev-pipeline/.claude-plugin/plugin.json` → 4 files | codebase-derived | fact |
| D-16 | What the build checks on main when it starts | Two merged PRs, #1834 and #1838, changed the same skill file. The build confirms that the refusal is still in step 1, outside the shared blocks. It confirms that the filter is still on one line, because a suite reads it by that form. The new filter was tried at intake: on the 359 PRs since the refusal it named exactly the 202 lane PRs. run: `grep -c "gh pr view <pr> --json body --jq '" plugins/dev-pipeline/skills/review/SKILL.md` → 1 | codebase-derived | fact |
| D-17 | A repo that requires the `second-shift/review` status | The docs page that explains the required status, `docs/team-rollout.md`, gets one sentence: only a lane PR gets this status. A PR that the lane did not build never gets it, today or after this change. From: F-17 | user-delegated | intent |
| D-18 | How the stricter test is applied | The filter of step 1 prints the record's path only when the body also has the `Record baseline:` line. The rule in the skill stays: no `decisions.md` token means no lane PR. The filter stays on one line, holds no single quote and no lookaround, because `gh` and the suite read it. | user-delegated | intent |

Options weighed:

- D-1: (a) `/dev-pipeline:review` takes any PR, with the lane review on a lane PR and what `review-lead` does on any other — one command, for one new ticket; (b) leave two commands — nothing changes. The operator (user-answered) chose (a) because one command must cover both. Operator: "File it as its own ticket."
- D-2: (a) Stricter test: the PR text names a decision record and has the line every lane build writes — checked on 359 PRs, wrong on none; (b) keep today's test: the PR text names a decision record — wrong on 6 of the 359, hand-made PRs that would get a lane verdict by mistake. The operator (user-answered) chose (a) because it is wrong on none. Operator: "Stricter test (Recommended)"
- D-3: (a) load the skill in this session — both texts stay in the context, and a mix of the two is possible; (b) print the two commands to type, the checkout and `/review-toolkit:review-lead` — less text and no mix, but the operator still needs two commands. The agent (user-delegated) chose (a) because the operator asked for one command.
- D-4: (a) `gh pr checkout` in this checkout — it changes the operator's branch, as the lane review does; (b) a separate worktree — the checkout is not touched, but someone must remove the worktree; (c) `review-lead` learns to take a PR number — it also helps a direct call, but it changes each PR read of a skill that the ticket leaves as it is. The agent (user-delegated) chose (a) because `review-lead` names the same command and needs no change.
- D-5: (a) hand over and name the two things that the body must hold — a broken lane PR gets no lane verdict until its body is repaired; (b) stop when the branch has the lane's prefix — 65 hand-made PRs here had the same prefix and a closing line, and the prefix differs per machine. The agent (user-delegated) chose (a) because no lane PR since the refusal lacked its lines.
- D-6: (a) yes, the line is true and no longer than today — sessions may pick the command a little more often; (b) docs only — only the docs say it, and the description stays wrong. The operator (user-answered) chose (a) because the line is then true. Operator: "Yes (Recommended)"
- D-7: (a) build it with no automatic test of the hand-over — the first real use shows it; (b) hold — the ticket waits. The operator (user-answered) chose (a) because the build is mostly skill text. The question said that no automatic test can cover the hand-over. Operator: "Build, merge when green (Recommended)"
- D-17: (a) one sentence in the docs — a team that requires the status reads it before it turns the rule on; (b) nothing — the team finds out on its first hand-made PR; (c) a status on such a PR — the ticket forbids it. The agent (user-delegated) chose (a) because nothing changes for the PR itself.
- D-18: (a) the filter applies both conditions — a case can run it and fails without the change; (b) the skill text names both tokens — the filter stays as it is, and no test can show the rule. The agent (user-delegated) chose (a) because the operator's answer needs a case that fails without the stricter test.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9

AC-1: exempt — the hand-over is instruction text, and CI runs no model (D-7)
AC-2: exempt — the list of what is not written is instruction text (D-7)
AC-3: the filter that the skill gives still prints the ticket, the record and the `Record baseline:` line of a lane body
AC-4: `review-lead` called directly reviews as today, because the change edits none of its files
AC-5: exempt — the sentence that tells the session to give the reason is instruction text (D-7)
AC-6: exempt — docs and descriptions are wording (D-7)
AC-7: exempt — the checkout and the base are instruction text for the session (D-7)
AC-8: exempt — what the one line names is instruction text (D-7)
AC-9: the filter that the skill gives prints no `decisions.md` path for a body that names a record and has no `Record baseline:` line

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The review of a PR that the lane did not build | decided (D-3) |
| S-2 | The review of a lane PR | decided (D-1) |
| S-3 | A lane PR with a broken body | decided (D-5) |
| S-4 | A checkout that fails | decided (D-4) |
| S-5 | A session that cannot run `review-lead` | decided (D-13) |
| S-6 | `review-lead` called directly | decided (D-14) |
| S-7 | How a PR is recognized as a lane PR | decided (D-2) |
| S-8 | The skill description | decided (D-6) |
| S-9 | The docs | decided (D-15) |
| S-10 | The herdr launcher's `review <pr>` | out-of-scope — it opens a tab for a PR that closes one ticket, and it refuses any other PR as today |
| S-12 | The required `second-shift/review` status | decided (D-17) |
| S-11 | `run.sh --review-only` | out-of-scope — the ticket leaves it as it is |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with six requirements, now AC-1 to AC-6. spec-reviewer: two blockers, now AC-7 and AC-8, settled in D-4 and D-5. Its five gaps are settled in D-3, D-7, D-13, D-15 and S-10. The implementability probe ran on the finished record. It found nine guess-points. One is settled in D-4, five on tests in D-7, one in D-2, and two are settled by the operator in D-2 and D-6. The probe then read the updated record and found no open point.

Split: not triggered. No epic label and one deliverable. It is one build.

Explore: done. Read both review skills, the commit and the PR of the refusal, the plugin dependencies, the launcher and the bodies of all 1006 PRs.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: contract-seam opus 6 · pr-population opus 6 · caller-and-reader-trace opus 6 · session-mechanics opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | contract-seam | At the refusal, the PR is not checked out, and `review-lead` reads only the current branch | already-had | already had — D-4 |
| F-2 | contract-seam | A detached checkout passes the lane's check and breaks each PR read of `review-lead` | already-had | already had — D-10 |
| F-3 | contract-seam | `review-lead` never takes the base from the PR, so a stacked PR gets a larger diff | already-had | already had — D-4 |
| F-4 | contract-seam | The lane filter and `review-lead` find the ticket by different rules | not material | not material — `review-lead` finds the ticket itself |
| F-5 | contract-seam | Both skills write a file `t0`, and each has its own base directory | not material | not material — `review-lead` writes its own `t0` later |
| F-6 | contract-seam | No text says who checks out the PR and what happens when that fails | already-had | already had — D-4 |
| F-7 | pr-population | The body filter says lane PR for 9 of 1006 PRs that add no record | already-had | already had — D-2 |
| F-8 | pr-population | On the newest 150 PRs the filter and the diff agree | already-had | already had — D-2 |
| F-9 | pr-population | 65 hand-made PRs have the lane's prefix and a closing line | already-had | already had — D-5 |
| F-10 | pr-population | The lane's prefix differs per engineer and machine | new | became D-5 |
| F-11 | pr-population | The filter and `run.sh --review-only` disagree in both directions on made-up bodies | new | became D-2 |
| F-12 | pr-population | The body path, the diff and the branch can disagree on one PR | new | became D-2 |
| F-13 | caller-and-reader-trace | `review-lead` takes no PR number and reviews HEAD | already-had | already had — D-10 |
| F-14 | caller-and-reader-trace | Any path that ends in `decisions.md` makes a lane PR | already-had | already had — D-2 |
| F-15 | caller-and-reader-trace | The herdr launcher opens only a PR that closes one ticket | already-had | already had — S-10 |
| F-16 | caller-and-reader-trace | A lane verdict reader does not see a `review-lead` post | new | not material — a later lane review is then a full one, which is right |
| F-17 | caller-and-reader-trace | A required `second-shift/review` status stays unmet on such a PR | new | became D-17 |
| F-18 | caller-and-reader-trace | No test covers the refusal or the record token | new | became D-7 |
| F-19 | session-mechanics | Shipped skills already load a skill of another plugin | already-had | already had — D-11 |
| F-20 | session-mechanics | After the load, the session holds both skill texts | already-had | already had — D-3 |
| F-21 | session-mechanics | After a compaction only the head of each skill comes back | new | became D-3 |
| F-22 | session-mechanics | `review-lead` has no checkout step | already-had | already had — D-10 |
| F-23 | session-mechanics | The dependency has no version, and a subagent has no Workflow tool | already-had | already had — D-13 |
| F-24 | session-mechanics | The herdr launcher opens nothing for a PR with no ticket or several | already-had | already had — S-10 |
| F-25 | premortem | The review from main looks at an empty or a wrong diff | already-had | already had — D-4 |
| F-26 | premortem | A checkout by sha loses the ticket, the frames and the offer | already-had | already had — D-10 |
| F-27 | premortem | A stop on the lane's prefix refuses the operator's own hand-made PR | already-had | already had — D-5 |
| F-28 | premortem | A PR that mentions an ADR file gets a lane verdict and a status | already-had | already had — D-2 |
| F-29 | premortem | The session follows a mix of both skills | already-had | already had — D-3 |
| F-30 | premortem | A stacked PR gets findings on its base branch | already-had | already had — D-4 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | Q-1 | One command for both kinds of PR | Settled by the operator: a lane PR gets the lane review, any other PR gets what review-lead does. |
    | Q-2 | How the session hands over | It loads review-lead with the Skill tool. The rest of the lane skill then no longer applies. |
    | Q-3 | How review-lead gets the right diff | `gh pr checkout <pr>` first, then the PR's base branch goes to review-lead. |
    | Q-4 | What marks a lane PR | Open, for the operator. Lean: the `Record baseline:` line, not any `decisions.md` path. |
    | Q-5 | A lane PR with a broken body | Lean: hand over, and say which line is missing. No such PR was found. |
    | Q-6 | The skill description | Open, for the operator. Lean: change it in place, no longer than today. |
    | Q-7 | Tests | Lean: the instruction text gets none. The filter that finds the mark can be tested. |

    Facts held:
    - The refusal came after a mistaken command posted a lane verdict and a status on a PR that no lane built.
    - review-lead reviews the checkout's HEAD, not a PR number. It finds the PR from the current branch.
    - review-lead writes to GitHub only a pending review, and only after a yes. It stops by itself without a Workflow tool.
    - dev-pipeline depends on review-toolkit, with no version. A toolkit may not use the dev-pipeline namespace.
    - Shipped skills already load a skill of another plugin with the Skill tool.
    - Of the last 400 PRs of this repo, 217 have a lane branch name. All 217 have the record path and the baseline line. Of the other 183, 8 name a record path and none has a baseline line.
    - run.sh takes only marked shared blocks from the review skill. The refusal is outside them.
    - The herdr launcher opens a review only for a PR that closes one ticket.

</details>
