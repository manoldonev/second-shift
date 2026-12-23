# Decision record — #1642 A review reads a sibling repo at the branch its team integrates on

Receipt: v6

## Summary

The `Sibling repos:` line of `qa-context.md` can name a branch after a repo. A review then reads that sibling at that branch. A sibling with no named branch is read at its default branch, as today. The change is instruction text in four skill files, one documentation bullet and two selftests.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which branch a review reads | The branch that `## Sources` names for that repo, else the default branch. The review never guesses a branch. | user-delegated | intent |
| D-2 | The form in `qa-context.md` | `Sibling repos: <owner>/<repo> (branch: <name>)`. The branch belongs to the repo right before it. A repo without it is read as today. | user-delegated | intent |
| D-3 | Fetch or no fetch | Each text keeps its present rule. The `review-dependency-read` block fetches the branch into `FETCH_HEAD`. `reviewer-baseline` reads `<matching remote>/<branch>` as the clone has it and does not fetch. | user-delegated | intent |
| D-4 | The named branch does not exist | When the remote has no branch of that name, read the default branch by today's steps, and list the named branch on the `Not read:` line. The run does not stop. `reviewer-baseline` does not ask the remote. When the clone does not have the named branch, it reads the default branch and says so. | user-delegated | intent |
| D-5 | The fetch fails for another reason | As today: read `<matching remote>/<branch>` as the clone has it, and say so. When the clone does not have the named branch either, read the clone's copy of the default branch, and list the named branch on the `Not read:` line. This holds in `frame-compare` too. | user-delegated | intent |
| D-6 | Proof that a session can tell the two failures apart | Git names the missing branch. In a scratch clone, run: `git fetch origin gone` → `fatal: couldn't find remote ref gone`. With an unreachable remote it prints `Could not read from remote repository`, and `git show origin/develop:f` still works | codebase-derived | fact |
| D-7 | What a quote and the `Not read:` line name | A quote names the branch and the sha, for the default branch too. The `Not read:` template stays. The entry of a named branch that could not be read is `<owner>/<repo> at <branch>`. Every other entry is as today. Departs from the ticket's Proposal: "The quote line and the `Not read:` line name the branch beside the sha." The `Not read:` line has no sha today and gets none. | user-delegated | intent |
| D-8 | Whether a script reads the `Not read:` line | None does. run: `git grep -ln 'Not read: <dep' origin/main -- plugins tools scripts` → the three copies of the block and `run-dependency-read-selftest.sh` | codebase-derived | fact |
| D-9 | Who parses `Sibling repos:` | Only `replay.py` of the replay kit, and it does not change. Every skill reads the line as prose. run: `replay.source_slugs("## Sources\nSibling repos: acme/web (branch: develop)")` → `{'acme/web'}`. A branch such as `release/next` adds one more name to that set. The set only checks that a case's sibling is listed, so the extra name refuses nothing | codebase-derived | fact |
| D-10 | Which readers of `## Sources` learn the form | The `review-dependency-read` block, `reviewer-baseline` and `frame-compare`. `pr-preflight` and shakedown do not change: they use the repo name to find pull requests and servers. The count of commits behind a sibling's main branch in `pr-preflight` stays on the default branch. | user-delegated | intent |
| D-11 | `frame-compare` | Its prior-art rule reads a sibling at the named branch, else at the default branch. Both places change: "Prior art" in section 4, and "Prior art in sibling repos" for a caller's worktree. The fetch rule of each place stays. When the named branch does not exist, it reads the default branch and says so. | user-delegated | intent |
| D-12 | The hint about a newer checked-out branch | Dropped. No case needs it, and the review would have to compare branches in each clone. Departs from the ticket's Proposal: "it may print one line saying so, and still reads the default". No line is printed. | user-delegated | intent |
| D-13 | Which copies of the block exist | Three today, and two after #1617: `skills/review/SKILL.md` of dev-pipeline and `lead-pass-checklist.md`. `run.sh` then reads the first. The build changes every copy in the tree at its start. run: `grep -n 'review-dependency-read' .claude/pipeline-state/1617-ledger.md` → its row D-10 drops the `run.sh` copy | codebase-derived | fact |
| D-14 | Where the form is documented | One bullet under the template in `docs/extension-points.md`, section "Authoring the qa-context surface". It has an example with two repos. It says which readers use the branch, and that shakedown uses the repo name only. The template line does not change, because onboarding copies the template. | user-delegated | intent |
| D-15 | The test | Change case `(dr1)` of `run-dependency-read-selftest.sh` and case `(dq1)` of `run-drop-quote-selftest.sh`. Both read the prompt that `run.sh` really sends. The second one pins the sentence "at its sha", which D-7 changes. No new suite, and no check that searches a skill file. | user-delegated | intent |
| D-16 | Criteria without a test | AC-5 and AC-6 are exempt, and so is the `reviewer-baseline` part of AC-4. They are pure documentation and instruction text. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-17 | What AC-2 says | The steps for a sibling with no named branch are as today. Departs from AC-2: "With no branch named, the prompt and the behavior are as today." One fixed prompt holds both cases, so its text changes. A quote now also names the default branch, as AC-3 asks. | user-delegated | intent |
| D-18 | PR title | `feat(dev-pipeline,review-toolkit,design-toolkit): a review reads a sibling repo at the branch that qa-context.md names`. The body has a `Changelog:` trailer. Migration: none. | user-delegated | intent |

Options weighed:

- D-1: (a) the named branch, else the default — the team states the fact once; (b) guess from names or dates — a wrong guess reads wrong code and nobody sees it. The agent chose (a) because the ticket excludes a guess.
- D-2: (a) a note in brackets on the present line — old files keep their meaning; (b) a second line such as `Sibling branches:` — two lists that can disagree. The agent chose (a) because it is the ticket's form.
- D-3: (a) keep each rule — the seats stay cheap and one lead pass fetches; (b) make both fetch — parallel seats would write one `FETCH_HEAD`. The agent chose (a) because #1341 already decided the seats' rule for that reason.
- D-4: (a) read the default and list the named branch — the review keeps today's evidence, and the gap is visible; (b) stop — one old line in a file would block every review; (c) read nothing of that sibling — less than today. The agent chose (a) because it is the first option of the ticket and nothing gets worse than today.
- D-5: (a) keep today's fallback, and the default when the clone lacks the branch — the same end as D-4; (b) go to the default at once — it would read the wrong line when the network fails; (c) read nothing when the clone lacks the branch — less than today. The agent chose (a) because the clone's copy of the right branch is closer.
- D-7: (a) the branch in every sibling quote — AC-3 as written; (b) only when a branch is named — the reader cannot see which branch the default was. The agent chose (a) because AC-3 asks for it.
- D-10: (a) the three texts that read a sibling's code for a review — one branch for one sibling; (b) also `pr-preflight` and shakedown — they test what runs, not a branch, and #1637 changes both files. The agent chose (a) because no failure was seen there.
- D-11: (a) change it too — a design review and a code review of one PR read the same branch; (b) leave it — two branches of one sibling in one review. The agent chose (a) because it costs a few words in two places.
- D-12: (a) no hint — nothing new to run; (b) one line of output — noise on each clone that somebody left on a feature branch. The agent chose (a) because the ticket calls it optional.
- D-14: (a) a bullet — a copied template stays right; (b) the form in the template line — a team without such a branch would copy a placeholder. The agent chose (a) because the form is the exception.
- D-15: (a) the present cases — they already pin this rule in the real prompt; (b) a new suite — the same check twice. The agent chose (a) because it is the smallest test that fails first.
- D-16: (a) exempt — the review reads the text; (b) a search in the files — the repo forbids such a test. The agent chose (a) because of the operator's delegation.
- D-17: (a) state the behavior — it can be met; (b) keep the sentence — it contradicts AC-3, and no diff can meet both. The agent chose (a) because the review grades the ticket text.
- D-18: (a) `feat` — a team can write something new; (b) `fix` — hides the new form. The agent chose (a) because it is the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: pass 2 of the review prompt that `run.sh` sends tells the session to read a sibling at the branch that `## Sources` names for it, in the form `(branch: <name>)`
AC-2: the same prompt ties the default-branch lookup with `git ls-remote --symref <matching remote> HEAD` to a sibling with no named branch, and one fetch rule serves both cases
AC-3: the same prompt tells the session to name the branch and the sha of a sibling read, and its `- dropped:` line quotes the sibling `path:line` at its branch and sha
AC-4: the suite fails on a prompt without the new wording, the fallback for a named branch that the remote does not have included; the part about `reviewer-baseline` has no test (D-16)
AC-5: exempt — a documentation bullet (D-16)
AC-6: exempt — instruction text of a skill that no script reads (D-16)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `Sibling repos:` line that a team writes | decided (D-2) |
| S-2 | The lane review, the manual review and review-lead | decided (D-1) |
| S-3 | A reviewer seat that reads another service | decided (D-3) |
| S-4 | A named branch that does not exist | decided (D-4) |
| S-5 | Quotes and the `Not read:` line in a verdict | decided (D-7) |
| S-6 | Prior art in a frame comparison | decided (D-11) |
| S-7 | Shakedown and its preflight | out-of-scope — they use the repo name only. |
| S-8 | The replay kit | out-of-scope — its parser still finds the repo name. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. spec-reviewer: no blocker. Its three warnings are in D-2, D-4 and D-17. implementability-probe: six criteria covered, none blocks the build. Its two guess-points are in D-5 and D-15.

Split: not split. The change is a few sentences in about seven files.

Explore: done. Read every reader of `## Sources`, the three copies of the block, the replay kit's parser and the present selftest at `92f9fb2e`. Ran the parser and the git fetch cases in a scratch copy. Read the records of #1617 and #1637, and searched those of the other tickets that build first.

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
