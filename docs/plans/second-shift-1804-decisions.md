# Decision record — #1804 A proof that a test fails without the fix can run broken code on the real machine

Receipt: v8

## Summary

The build and the review sessions get one rule about a proof that a test fails without the change. The proof is a reading, or a run that something outside the code under test holds inside the test's own temp folder. The review accepts a reading for code that deletes, moves, overwrites or sends. `docs/testing.md` names the same rule for suites of deleting scripts.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the rule says | The rule has three statements. (1) A proof that a test fails without the change is a reading, or a held run. In a held run, something outside the code under test keeps every write and deletion of that code inside the test's own temp folder. Every send goes to a stand-in. Stand-in commands first in `PATH` are the example. They hold a run only when they cover each command by which the code writes, deletes or sends. (2) The second statement covers a change in code that deletes or moves files, or that sends something out (a git push, a tracker write, the network). Code that only writes or overwrites files is not covered, and an ordinary first red run of a new test for such code stays allowed. Covered code is judged by what it can reach when it is broken, so a deletion that is meant to stay inside the working tree or a temp folder is not exempt. The session does not run covered code without the change, in a copy or in place, unless the run is held. "Without the change" means removed, broken on purpose or not written yet. (3) Otherwise the proof is a reading. It names the lines and says why the case would fail. Operator, asked on 2026-12-27 which code the rule covers: "Narrow (Recommended)". The option read: "Code that deletes or moves files, or sends something out (git push, tracker write, network), judged by what it can reach when it is broken. Ordinary red-first test runs stay as they are. Not covered: a broken script that only overwrites a real file." The other option was the wide form that the build had reached: any code that writes a file, and the first red run of every new test. | user-answered | intent |
| D-2 | Where the rule lives | One new `SHARED` block in `plugins/dev-pipeline/skills/review/SKILL.md`, directly after the `review-criterion-tests` block. `build_prompt` and `review_prompt` both read it with `shared_text`. `shared_texts_readable` lists it. There is no second copy, so no `LOCKSTEP` marker. The build picks the name of the block. | user-delegated | intent |
| D-3 | Which build prompts carry the rule | Every one: the first round, each later round and `--handoff`. The block stands with the other rules about tests, before the text that differs by round. It has no condition. | user-delegated | intent |
| D-4 | What the criteria step of the review says | The `review-criterion-tests` block gets one sentence. For code that statement (2) of D-1 covers, the review accepts a reading as the proof, and the criterion line says that the proof is a reading. The form of the `- criterion:` line does not change. | user-delegated | intent |
| D-5 | Where a session writes its reading | The build writes it in the `## Checks` section of the PR body. The review writes it in the `- criterion:` line. The shared block of D-2 says so, because every round reads it. The rule asks for no new section. It does not make a build owe a proof that nothing asked for. | user-delegated | intent |
| D-6 | What `docs/testing.md` says | "The rules" gets the rule for suites of scripts that delete: the guard is outside the code under test. It describes the model in words (stand-in commands first in `PATH` that refuse a path outside the suite's temp folder) and names no file, because the tree holds no such helper now. The present bullet "See each new guard fail once" gets the limit of D-1, in its narrow form. Without it, that bullet orders the run that the rule forbids. Changed after the review: the helper that this row named was removed from the tree by another change, and the limit follows the operator's answer in D-1. | user-delegated | intent |
| D-7 | Test for the `docs/testing.md` criterion | None. The criterion is documentation, so no test can prove it. The review reads the text. | user-delegated | intent |
| D-8 | Which texts stay as they are | The change covers the text of D-2, D-3, D-4 and D-6 only. `CLAUDE.md`, the `writing-tests` skill, the pass-1 prompt and the other test suites do not change. A sandbox for build sessions is out of scope, as the ticket says. | user-delegated | intent |
| D-9 | What the build and the review of this ticket may run | Never run `plugins/second-shift/hooks/scratch-cleanup.sh`, `scratch-cleanup-selftest.sh` or `doctor-selftest.sh` from a commit older than `origin/main`. Never run them with a line removed or broken. Run no script that deletes files outside a temp folder of the session. Reading code is always allowed. The proof that this ticket's own cases fail without the change is a reading. | user-delegated | intent |
| D-10 | Precedent for one block in both prompts | `build_prompt` already reads the `frame-scope` block from the review skill, and `review_prompt` reads the same block. run: `git grep -c 'shared_text .* frame-scope' origin/main -- plugins/dev-pipeline/skills/run/run.sh` → 2 | codebase-derived | fact |
| D-11 | Which present suite proves the prompt text | `run-shared-text-selftest.sh` runs two rounds and compares each block with the prompts that the sessions got. It also damages each block and expects `env-shared-text` before the claim. Extend it: add the block to `REVIEW_BLOCKS`, and check it in build prompts 1 and 3 and in the review prompts. Correct the neighbor lines that the new block moves. run: `git grep -c 'prompt-3.txt" build-reply' origin/main -- plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) keep the general first statement, and ban unheld runs of all code that deletes, moves, overwrites or sends — more red-first runs become readings, but tests of code with no write, deletion or send still run; (b) the same, with the ban only for deletions and moves outside the working tree and for sends — more red-first runs stay, but broken code can still overwrite a real file; (c) one rule for dangerous code only — shorter, and it drops the ticket's first point for all other code. The build (user-delegated) chose (a) because it is the scope that the ticket states.
- D-2: (a) one `SHARED` block that both prompts read — one text, and one more name in the list of blocks and in its suite; (b) a line in `run.sh` for the build and a sentence in the review skill — fewer edits, but two texts of one rule that can drift. The agent (user-delegated) chose (a) because the ticket wants one rule in both texts and `docs/testing.md` says to share text inside one plugin.
- D-3: (a) every build prompt — a fix round gets the rule too, and each prompt is some lines longer; (b) the first round only — a later round, where a review can ask for the proof, has no rule. The agent (user-delegated) chose (a) because each round is a new session.
- D-4: (a) one sentence in the present block — the lane and the manual review both get it; (b) a new form of the criterion line — the verdict grammar and its readers change too. The agent (user-delegated) chose (a) because the third field of the line already takes free text.
- D-5: (a) the present `## Checks` section and the criterion line — no new section; (b) no stated place — the build guesses, and the review can miss the reading; (c) a new PR section — the fixed order of the PR body changes. The agent (user-delegated) chose (a) because the section already reports the results of tests.
- D-6: (a) add the rule and limit the present bullet — one document, one meaning; (b) add the rule only — the present bullet still says to break the thing and watch it fail. The agent (user-delegated) chose (a) because (b) leaves two rules that contradict each other.
- D-7: (a) exempt — the review reads the text; (b) a search for the words in the file — it proves only that the file holds words. The agent (user-delegated) chose (a) because this repo's test rules refuse (b).
- D-8: (a) only the texts that the criteria name — one small change; (b) also `CLAUDE.md` and the `writing-tests` skill — a person must edit the skill, and the prompt already carries the rule. The agent (user-delegated) chose (a) because the build and the review get the rule from their prompts.
- D-9: (a) forbid those runs and accept a reading — nothing on the machine is at risk; (b) allow them in a copy — this is how the folders were deleted. The agent (user-delegated) chose (a) because the ticket exists to prevent (b).

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: the first build prompt and the build prompt of a later round each hold the rule's block whole and once, as the installed skill has it. A damaged block ends the launch with `env-shared-text` before the claim.
AC-2: each review prompt holds the rule's block and the `review-criterion-tests` block whole and once, as the installed skill has them.
AC-3: exempt — the rule in `docs/testing.md` is documentation, and no test can prove it (D-7)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Build prompt, every round and `--handoff` | decided (D-3) |
| S-2 | Review prompt of the lane | decided (D-2) |
| S-3 | Review skill, run by hand | decided (D-4) |
| S-4 | `## Checks` section of the PR body | decided (D-5) |
| S-5 | `- criterion:` line of a verdict | decided (D-4) |
| S-6 | Refusal of a launch with a damaged block | decided (D-11) |
| S-7 | "The rules" in `docs/testing.md` | decided (D-6) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. The three criteria have no ids, so AC-1 to AC-3 number them in order. spec-reviewer: no blockers and eight gaps. D-1 to D-7 settle them. The probe gave two guess-points, and D-1 and D-5 settle them. It found all three criteria covered.

Split: not split. The work is one rule in one skill, two prompt reads, one doc and one suite.

Explore: done. Read the build and review prompts in `run.sh`, the review and build skills, the pass-1 prompt, `verdict-check.sh`, `docs/testing.md`, the `writing-tests` skill, `selftest-guard.sh` and the prompt cases of the run suites.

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
