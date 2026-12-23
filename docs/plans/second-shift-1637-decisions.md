# Decision record — #1637 Shakedown cannot test a merged pull request

Receipt: v6

## Summary

For a merged PR, shakedown's preflight accepts a checkout that contains the merge commit, or one that is still at the PR's head commit. Any other checkout stops the run with one command. The run tests the code as the checkout holds it, and the report names that commit and the later ones. The change is instruction text in `pr-preflight` and `shakedown`. The guard and `frame-compare` do not change.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which PRs take the new rule | A PR whose `state` is `MERGED` and whose `mergeCommit` is set. Step 1 of the preflight reads both fields. Squash, merge-commit and rebase merges count alike. An open PR and a PR closed without a merge keep today's rows. The state is read once. A PR that is merged during the run changes nothing, because the server still runs the approved code. | user-delegated | intent |
| D-2 | Which checkout of a merged PR passes | One whose HEAD contains the merge commit, on any branch: `git -C <checkout> merge-base --is-ancestor <merge commit> HEAD` exits 0. Every other exit code means that it does not contain it, also when the clone lacks the commit. These rows replace the four rows of step 4 that compare HEAD with `headRefOid` or fetch it. The rows for untracked files, a stale build, a stale server and stub files run as today. | user-delegated | intent |
| D-3 | A merged PR whose checkout is at `headRefOid` | It passes, as today. The chat report and the PR comment say that the PR head was tested and the merged state was not. Departs from AC-2: the ticket stopped each checkout without the merge commit. | user-delegated | intent |
| D-4 | The one command at the stop | First fetch the base branch, in place of the PR head: `git -C <checkout> fetch <matching remote> refs/heads/<baseRefName>`. The command is `git -C <checkout> pull` when the current branch tracks that base branch and HEAD is an ancestor of the fetched commit. Otherwise it is `git -C <checkout> switch --detach <fetched commit>`. With uncommitted edits, say that git can refuse it. When the fetch fails, or the fetched branch does not contain the merge commit, stop with the reason and no command. Departs from AC-2: the ticket gave a command at each such stop. | user-delegated | intent |
| D-5 | Which checkout step 3 picks when two or more have a listener | For a merged PR: the one that contains the merge commit, else the one at `headRefOid`, else any one. Name the others. A checkout that serves the start URL still comes first. | user-delegated | intent |
| D-6 | What the report says about the tested code | The tested commit, the merge commit, and the number of commits in `<merge commit>..HEAD`. It names each of those that touches a file of the PR, so that a revert or a later fix is visible. It names the commits that are not on the base branch, or says that this is not known when the fetch of the base branch fails. Preflight names all this before the plan. The run conditions and the PR comment say that later commits were part of the test. | user-delegated | intent |
| D-7 | What "the PR head" means after a pass by D-2 | The tested commit takes its place in the served-code check, the stub question, the boots and each check of the SHA. The served-code check tells HEAD apart from three older versions: the one before the newest change to a file that the server serves, the one before the merge, and the PR head. For each, it looks for a text that only HEAD has, or, when there is none, for the absence of a text that only the older version has. It names a version that it cannot rule out. The stub question names each hunk in a file that the PR changed, because the line numbers of the PR diff no longer match. The report lists the same hunks. It counts a PR line as not tested only when the hunk visibly replaces it. The PR's diff and file list stay the source of the scenarios. Changed in build: the check looked for any line that HEAD has, and code from before the merge can have that line too. | user-delegated | intent |
| D-8 | A defect that a later commit caused | Its origin is "a later commit", with the SHA. It is listed where a finding older than the PR is listed, and it does not count as a defect in this PR. A finding that reaches a customer keeps its place. | user-delegated | intent |
| D-9 | Which version of `qa-context.md`, and of a doc or script that the run follows, applies | For a merged PR, the file on disk, with no question. The change is already accepted on the base branch. The rule for a PR that changes such a file stays for a PR that is not merged. | user-delegated | intent |
| D-10 | Whether `frame-compare` takes the rule | No. The preflight text says that the merged-PR rule is for shakedown, and that another caller runs today's rows. `frame-compare` reads the code at `headRefOid`, so a page with later commits would show false differences. Its file does not change. | user-delegated | intent |
| D-11 | One build or two | Two. The container part would reverse an operator decision about migrations, so it waits for an answer in its own ticket. AC-4 and AC-5 leave this ticket. | user-delegated | intent |
| D-12 | Tests for AC-1, AC-2 and AC-3 | None. The diff is instruction text, and the repo forbids tests that check that a text contains words. The operator allowed it for such text: "Delegate wording-only skips", with each one listed in the report. | user-delegated | intent |
| D-13 | A live check | It is PM-1 in the ticket. No diff can show that a session follows the text. | user-delegated | intent |
| D-14 | A merged PR behind a ticket key that is not a number | Not in this ticket. Such a key still finds open PRs only. The operator gives the PR's number or URL. | user-delegated | intent |
| D-15 | Order, commit verb and trailer | The build starts after #1636 is merged, and keeps its text in sections 1, 2, 4 and 7. The PR title is `feat(review-toolkit):`. The commit has a `Changelog:` line and `Migration: none.` | user-delegated | intent |
| D-16 | Whether GitHub gives the merge commit | Yes. run: `gh pr view 1634 --json state,mergeCommit,headRefOid` → `MERGED`, merge commit 92f9fb2e, which is on main, and another head commit, 65bd81de | codebase-derived | fact |
| D-17 | Whether the guard lets the new reads through before the yes | Yes, with no change. A scratch copy of the guard got each command of D-1, D-2, D-4 and D-6 as text. run: `bash probe2.sh` → 7 of 7 `allow` | codebase-derived | fact |

Options weighed:

- D-1: (a) read the state and the merge commit — two more fields; (b) take each PR that is not open — a closed PR has no merge commit. The agent chose (a) because (b) breaks on a closed PR.
- D-2: (a) any branch that contains the merge commit — work of the operator's next branch can be part of the test, and the report names it; (b) only commits on the base branch — an operator who already works on the next branch must switch first. The agent chose (a) because the ticket says that a checkout with the merge commit passes. No new mechanism: compare with the PR head, as today — loses the whole ticket.
- D-3: (a) keep the pass — the report must say what was not tested; (b) stop — a run that works today, right after a merge, starts to fail. The agent chose (a) because it takes nothing away.
- D-4: (a) `pull` or a detached switch to the fetched commit — the operator may need a branch later; (b) `git switch <base branch>` — it can pick a fork's branch of the same name, can stay behind, and fails when another worktree holds that branch; (c) `gh pr checkout` — it checks out the PR head, not the merged state. The agent chose (a) because it reaches the merged state in one command.
- D-5: (a) prefer the checkout with the merge commit — one more test per checkout; (b) today's order — it can pick a checkout that stops while a good one runs. The agent chose (a) because it avoids a needless stop.
- D-6: (a) a count, plus the commits that touch the PR's files — two more reads; (b) only the tested commit — a reverted PR looks broken with no reason given. The agent chose (a) because the ticket asks for later commits to be named.
- D-7: for the term: (a) one sentence that swaps it — the reader must carry it; (b) edit each sentence that says "PR head" — a large diff. The agent chose (a) because it is the smaller change. For the served-code check: (c) any line that HEAD has — it passes on a server with old code; (d) a line that the PR added — a later commit can have removed it, and it does not show the later commits; (e) a text that tells HEAD apart from each older version — a few more reads. The build chose (e) because only it fails on older code, also after a revert.
- D-8: (a) a fourth origin — one more word in the report; (b) "not established" — it counts as a defect in this PR. The agent chose (a) because (b) blames the wrong PR.
- D-9: (a) the file on disk — no question; (b) today's rule — a session that cannot ask uses the file from before the merge. The agent chose (a) because the change is already on the base branch.
- D-10: (a) shakedown only — frame-compare still stops on such a checkout and compares from code; (b) both — its code reads, its report and its post all need a second SHA. The agent chose (a) because nobody asked for it there.
- D-11: (a) split — two builds in the same skill, one after the other; (b) one build — the merged-PR part waits for the answer. The agent chose (a) because this part needs no answer.
- D-12: (a) no test — only the review reads the text; (b) a test that greps the text — the `writing-tests` skill forbids it. The agent chose (a) because no script changes.
- D-13: (a) a post-merge check — the change merges before a live run proves it; (b) an acceptance criterion — no diff can satisfy it. The agent chose (a) because the record of #1438 did the same.
- D-14: (a) leave it out — a Jira key stops with a request for the PR; (b) search merged PRs too — old PRs of the key match, and the run must ask which one. The agent chose (a) because the operator can type the PR.
- D-15: (a) `feat` — a minor release; (b) `fix` — hides a new ability as a patch. The agent chose (a) because shakedown accepts an input that it refused before.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — instruction text only, and no script changes (D-12)
AC-2: exempt — instruction text only, and no script changes (D-12)
AC-3: exempt — instruction text only, and no script changes (D-12)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | A merged PR with a checkout that contains the merge commit | decided (D-2) |
| S-2 | A merged PR with a checkout at the PR head | decided (D-3) |
| S-3 | The stop for any other checkout, and its command | decided (D-4) |
| S-4 | The preflight part and the run conditions of the report | decided (D-6) |
| S-5 | The PR comment's run line | decided (D-6) |
| S-6 | The origin of a finding | decided (D-8) |
| S-7 | The question about a changed `qa-context.md` | decided (D-9) |
| S-8 | A merged PR in frame-compare | decided (D-10) |
| S-9 | The test plan and the `Start?` dialog | out-of-scope — they do not change. |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. spec-reviewer: needs revision, one blocker and seven warnings. The blocker is settled in D-3, and the warnings in D-1, D-2, D-4, D-6, D-7, D-9, D-10 and D-14. implementability-probe: one round, no blocking guess-point. Its two findings on the report text are in D-3 and D-7.

Split: split in two. This receipt is for the merged PR. The container part gets its own ticket, which the calling session files.

Explore: done. Read both skills, the guard and its selftest, `frame-compare`, and the records of #1423, #1425 and #1636. Two git experiments were refused by a permission rule on `git merge*`, and were not repeated.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 was added for the live run (D-13).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
