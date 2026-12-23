# Decision record — #1617 Share repeated instructions inside a plugin instead of keeping copies

Receipt: v6

## Summary

Fourteen of the 20 same-plugin groups get one source. `run.sh` reads its shared rules out of the review and build skills of its own plugin. The design reviewers preload theirs from a skill. Six groups stay as copies, each with a reason. No rule changes its wording, except where a word such as "below" would point to the wrong place.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Copies inside one plugin | "Share within a plugin": one shared file where both users are in the same plugin, and the check stays for the rest. | user-answered | intent |
| D-2 | Where the text of the `dev-pipeline` groups lives | In the skill file that has it today: `skills/review/SKILL.md`, and `skills/build/SKILL.md` for `build-reply`. No new file. The interactive session then still has the text in the skill that it loads. | user-delegated | intent |
| D-3 | How `run.sh` gets it | A function `shared_text <skill file> <name>` prints the block between the two markers, without the markers and without their indentation. It is called at the place where the prompt has the block today. All eleven blocks in the two prompts come this way, and their here-documents go. The path is built from `$SKILL_DIR` inside the function calls, never in a new top-level variable: the replay kit runs these functions with its own `SKILL_DIR`. | user-delegated | intent |
| D-4 | Proof that the prompts stay the same | They are byte-identical in a trial. run: `cmp a.txt b.txt` → no difference over 68,516 bytes: build and review prompts of round 1 and round 3, from `build_prompt` and `review_prompt` of main and of a scratch copy with D-2, D-3 and D-5 | codebase-derived | fact |
| D-5 | `build-reply` in the build skill | Write it as one line. The skill wraps the text today and the prompt does not. One line keeps the prompt byte-identical. | user-delegated | intent |
| D-6 | Proof that an installed copy finds the text | It does, by the path beside `run.sh`. A trial suite ran the scratch copy from a folder `cache/second-shift/dev-pipeline/1.0.0`, with a line added to each block there. run: `bash run-shared-text-selftest.sh` → `approved` after two rounds, and the added lines of all eleven blocks were in the prompts | codebase-derived | fact |
| D-7 | Marker names | In the two `dev-pipeline` skills, a block with no copy left gets `<!-- SHARED-BEGIN <name> -->` and `<!-- SHARED-END <name> -->`. A block that review-toolkit also has keeps its `LOCKSTEP` markers. `shared_text` reads both kinds. No marker line reaches a prompt. The design skills get plain headings and no `SHARED` markers, because no script reads them. | user-delegated | intent |
| D-8 | Why the old marker name cannot stay | The check refuses a group with one site. run: `grep -n 'only ONE site' scripts/check-lockstep-pairs.sh` → `bad "$anchor: only ONE site` | codebase-derived | fact |
| D-9 | A block that cannot be read | A block is unreadable when its file, its begin line, its end line or its text is missing, or when it stands twice. `run.sh` checks all eleven before the claim. It ends with `env-shared-text`, exit 2, and names the block and the file. `--handoff` does the same. If a read fails later, no prompt goes out, and the run ends with the same slug. `build_prompt` can return 1 on a normal run today, so its present return code cannot carry the failure. `lane-review.sh` of the replay kit gets the same guard where it writes the review prompt. | user-delegated | intent |
| D-10 | The `run.sh` copy of three groups between plugins | It goes too: `verdict-style`, `review-dependency-read` and `kb-contributions`. The review skill keeps its copy, and the check still compares it with review-toolkit. Departs from the ticket's list "Stay as copies: 13 groups" as it was before this intake, which left all their copies in place. The ticket body now states this choice. | user-delegated | intent |
| D-11 | The prompt hash in the join's telemetry | `joined_post` also lists `skills/review/SKILL.md` in `prompts`. Otherwise a changed review rule would no longer change the hash `h`. Case (j1) of `run-joined-selftest.sh` names the three files of today and changes with it. run: `grep -n 'prompts: \[' plugins/dev-pipeline/skills/run/run.sh` → `run.sh`, the plain prompt and the pass-1 prompt | user-delegated | intent |
| D-12 | The five groups of the two plan reviewers | A new skill `plugins/design-toolkit/skills/translation-plan-review/SKILL.md` holds them. Both agents name it in `skills:`, before `reviewer-baseline`. It also holds the line of `provenance-enum-mirror`, under its present markers, so that group keeps two sites. | user-delegated | intent |
| D-13 | `fidelity-shared-severity` | It moves into `library-conformance` as a section of its own. Both fidelity reviewers preload that skill already. The skill's description and opening line then say that it also holds this rule. | user-delegated | intent |
| D-14 | What the agents say at the old places | One sentence names the shared section and the skill that is already loaded. The checks that only one agent has stay where they are. In the moved text, change only words that point to a place, such as "below". In the new skill, each block has its own heading, and the line with the provenance values comes right after the text that points to it. | user-delegated | intent |
| D-15 | Proof that a preloaded skill reaches the agent | Claude Code puts the whole text in before the agent's first turn. run: `jq -r 'select(.isMeta) \| .message.content[0].text' <transcript of a design fidelity reviewer>` → `library-conformance`, then `reviewer-baseline`, both from the installed plugin, under Claude Code 2.1.356, with the plain name in `skills:` | codebase-derived | fact |
| D-16 | A preloaded skill that is missing | Claude Code skips it without an error that the user sees. So `scripts/check-frontmatter.sh` gets a rule: each name in an agent's `skills:` line is a skill under `plugins/` that does not set `disable-model-invocation: true`. It reads the comma form that every agent here uses, and refuses any other form. | user-delegated | intent |
| D-17 | The three groups between the design skills | `plan-decision-ledger`, `plan-table-columns` and `plan-table-rule` stay as copies. Claude Code has no preload for a skill in the main session. A sentence that says to load another file leaves the choice to the session, which AC-3 forbids. | user-delegated | intent |
| D-18 | Why a command in the skill text is not safe | The documentation of Claude Code gives three ways in which the text is lost: the setting `disableSkillShellExecution` replaces the output, a refused permission stops the whole skill, and auto mode can leave the command to the session. run: `curl -sL https://code.claude.com/docs/en/skills.md \| grep -c disableSkillShellExecution` → 3 | codebase-derived | fact |
| D-19 | `receipt-versions` | It stays a copy. Code that reads the table out of the skill is about as long as the 12 lines it saves. It would also make the lint that runs before each claim depend on the layout of a document. | user-delegated | intent |
| D-20 | `exact-package-manager-pin` and `android-gradle-signal` | They stay as copies. Each is one line of shell. A shared file would add a file, two `source` lines and a new way to fail. | user-delegated | intent |
| D-21 | Where the reasons are recorded | In `docs/testing.md`, section "Lockstep blocks". It says when to share inside a plugin, how the `SHARED` markers and `shared_text` work, and why the six groups stay. A release clears the decision records, so a record alone does not last. | user-delegated | intent |
| D-22 | The numbers for the PR body | Before, on the tree after #1616: 33 groups, 320 lines beyond one copy of each block. After: 19 groups, 184 lines. The 14 groups hold 107 of these lines, and D-10 and D-12 save 29 more. The build counts again at its own head. The lines of a group are all its lines minus its longest copy. run: `bash scripts/check-lockstep-pairs.sh` → 35 anchors at `41b0dd22`, two of them in `audit-toolkit`; a count of the lines between the markers gives 336, of which 16 are in `audit-toolkit` | codebase-derived | fact |
| D-23 | Other texts | The design line of `plugins/second-shift/templates/consumer/SECOND-SHIFT.md` and the description in design-toolkit's `plugin.json` name the new skill. The comments in `run.sh` that say a text is "stated once here and once in" a skill go. | user-delegated | intent |
| D-24 | New suite for `run.sh` | `plugins/dev-pipeline/skills/run/run-shared-text-selftest.sh`. It copies the plugin into a folder shaped like the plugin cache, adds one line to each of the eleven blocks there, and runs that copy. One run has a later review. Other cases damage a block. When it takes 9 seconds or more, it gets a row in `tools/selftest-suite-timings.tsv`. The lane's sweep still runs it in this PR, because it is a changed suite. | user-delegated | intent |
| D-25 | Comparison at the build | The build compares the two prompts of its base with those of its head, for round 1 and a later round, and states the result in the PR body. The expected difference is none. | user-delegated | intent |
| D-26 | A criterion without a test | AC-6 is exempt. It is only the text of the PR body. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-27 | PR title and trailer | `refactor(dev-pipeline,design-toolkit): instructions used twice in a plugin have one source`. The body has a `Changelog:` trailer that names `env-shared-text`. Migration: none. | user-delegated | intent |
| D-28 | One ticket or two | One. The change touches about 15 files and removes more lines than it adds. | user-delegated | intent |
| D-29 | Order | The build starts after #1616 and #1611 are merged. #1616 changes a sentence of the build prompt, so D-25 compares with the base of this branch. PRs #1570 and #1573 also edit `run.sh` and must not build at the same time. | user-delegated | intent |

Options weighed:

- D-1: (a) share inside a plugin, keep the check for the rest — fewer copies, and each plugin still works alone; (b) keep all copies under the check — nothing moves, and every rule is edited twice. The operator chose (a).
- D-2: (a) the skill file — no new file, and the interactive session cannot miss the text; (b) new files that both read — the interactive session would have to open them by its own choice. The agent chose (a) because of AC-3.
- D-3: (a) one function that reads a marked block — about ten lines replace about a hundred; (b) No new mechanism: `cat` a whole file, as `run.sh` does for `pass-1-review.md` — it needs the text in files of its own, which D-2 rules out. The agent chose (a) because the text stays in the skill.
- D-5: (a) one line in the skill — the prompt does not change; (b) keep the wrapped text — the same words, but the prompt gets line breaks. The agent chose (a) because the comparison is then exact.
- D-7: (a) a second marker name — the check still refuses a lone copy; (b) let the check accept one site — it would no longer find a copy that lost its partner. The agent chose (a) because AC-4 keeps the check strict.
- D-9: (a) refuse before the claim — no ticket is claimed by a broken install; (b) send the prompt without the block — a review would lose a rule and nobody would see it. The agent chose (a) because a silent loss is the risk that the ticket names.
- D-10: (a) drop the second copy inside `dev-pipeline` — the operator's rule, and one way to build a prompt; (b) keep it, as the ticket's list says — 28 lines more, and two ways side by side in one function. The agent chose (a) because D-1 is about two users in one plugin.
- D-11: (a) add the file — the hash goes on naming the rules of the review; (b) leave it — two different sets of rules could have one hash. The agent chose (a) because the change itself causes the gap.
- D-12: (a) one new skill that both preload — the way that `library-conformance` works; (b) put the text into `library-conformance` — the plan reviewers would load a long procedure that they do not use; (c) No new mechanism: keep the copies — 63 lines stay double. The agent chose (a) because the text reaches the agent without a choice.
- D-13: (a) into `library-conformance` — no new file; (b) keep the copy — five lines stay double. The agent chose (a) because both agents load that skill already.
- D-14: (a) one sentence at each old place — the checklist keeps its order; (b) no sentence — a reader of the agent file sees a gap. The agent chose (a) because it costs one line.
- D-16: (a) a rule in the present check — a wrong name fails in CI; (b) No new mechanism: rely on review — a wrong name shows no error, and the agent works without the rules. The agent chose (a) because AC-3 depends on that name.
- D-17: (a) keep the copies — the text is always there, and the check holds it; (b) a third skill, loaded by a sentence — the session can skip it; (c) a command in the skill text — D-18 shows how it is lost. The agent chose (a) because the ticket says that a group with no safe way stays a copy.
- D-19: (a) keep the copy — the lint stays one file; (b) read the table from the skill — one source, but no fewer lines. The agent chose (a) because the gain is about nothing.
- D-20: (a) keep the copies — two lines in all; (b) a shared file — more lines than it saves. The agent chose (a) because of its size.
- D-21: (a) `docs/testing.md` — it already describes the check; (b) only this record — the next release deletes it. The agent chose (a) because AC-1 asks for a recorded reason.
- D-23: (a) name the skill where its sister skill is named — the lists stay complete; (b) leave them — the lists miss a skill. The agent chose (a) because both lists name `library-conformance`.
- D-24: (a) a new suite that changes a copy of the skill files — it fails without the change; (b) search today's prompts for the text — it passes without the change. The agent chose (a) because the lane needs a test that fails first.
- D-25: (a) compare and state it — AC-2 is proven at the head; (b) rely on D-4 — it was made on an older base. The agent chose (a) because #1616 changes the prompt first.
- D-26: (a) exempt — honest, and the review reads the text; (b) a test that searches the text — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-27: (a) `refactor` — nothing new for a user; (b) `feat` — no new capability. The agent chose (a) because it is the honest verb.
- D-28: (a) one build — small, and one check covers both parts; (b) two tickets, one per plugin — each is thin, and both edit `docs/testing.md`. The agent chose (a) because a second run costs more than it gives.
- D-29: (a) after both — no conflict in `run.sh`; (b) now — shared files conflict. The agent chose (a) because the ticket says so.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a line added to any of the eleven blocks in the review or build skill reaches the prompt that `run.sh` sends, with no second edit
AC-2: each of the eleven blocks reaches its prompt whole, once, at its present place, without a marker line or the skill's indentation; the block for later reviews is only in a later review, and `build-reply` only in a later build
AC-3: `check-frontmatter.sh` fails on an agent whose `skills:` names a skill that does not ship, or one that Claude Code may not preload, and it names the agent and the skill; the real tree passes
AC-4: in a copy of the real tree, `run.sh` is no site of any group and the check passes; a changed word in one remaining copy of `verdict-style` makes the check fail and name that group
AC-5: a run from a copy of the plugin in a folder shaped like the plugin cache reads the blocks of that copy; with a block whose end marker is gone, or a missing skill file, the run ends `env-shared-text` with exit 2, names the block, and leaves the ticket's labels as they were
AC-6: exempt — the text of the PR body (D-26)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The build and review prompts | decided (D-3) |
| S-2 | A run whose plugin copy is damaged | decided (D-9) |
| S-3 | The interactive review and build skills | decided (D-2) |
| S-4 | What the four design reviewers read | decided (D-12) |
| S-5 | The two design skills in the main session | decided (D-17) |
| S-6 | Output of the frontmatter check | decided (D-16) |
| S-7 | The rules themselves | out-of-scope — no rule changes. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`

## Intake steps

Requirements: a written ticket. This intake counted the groups again and wrote the result of each group into the body. spec-reviewer: no blocker. Its six gaps are in D-3, D-5, D-7, D-9, D-11 and D-25, and AC-1 now names the four second copies. implementability-probe: six criteria covered, none blocks the build. Its three guess-points are in D-3, D-7, D-9 and D-22.

Split: not split. D-28 gives the reason.

Explore: done. Counted all groups again at `41b0dd22`. Read both prompts of `run.sh`, the review and build skills, the six design files, the lint and the two onboard scripts. Built the `run.sh` part in a scratch copy and compared its prompts. Read the Claude Code documentation on preloaded skills and on commands in skills, and one transcript of a design reviewer. Read the records of #1616 and #1611.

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
