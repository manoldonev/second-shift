# Decision record — #1275 The interviewing baseline assigns the zero-open-regions check to a reviewer that never sees the receipt, and names a pre-flight ledger nothing writes

Receipt: v6

## Summary

Three sentences of the interviewing baseline become true. The implementability probe, not spec-reviewer, is named as the check on over-claimed completeness. The rule about a pre-flight ledger goes. The baseline says that the scheduler reads the regions marked `pause-and-ask`. No script changes its behavior.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What happens to the zero-open-regions bullet of spec-reviewer | Delete it. spec-reviewer runs before a receipt exists, so the bullet has nothing to read there. The other bullets of its "Discovery Coverage" section stay as they are, also the one on declared regions, because the ticket names only this bullet. | user-delegated | intent |
| D-2 | What the baseline says about zero open regions | Zero open regions stays legal to the lint. The text names the `implementability-probe` of the Receipt stage as what catches over-claimed completeness. It says that the probe runs only when the ticket has an AC block. It says how: the probe reports each point where an implementer would have to guess, and each becomes a question, a row or a declared `OR-n`. It does not say that the probe judges the empty section itself. The reason that a script cannot judge scope stays. | user-delegated | intent |
| D-3 | What the comment in `ledger-lint.sh` says | Its last clause says that the Receipt stage's implementability probe catches over-claimed completeness. It does not say that the probe owns the judgment on an empty section. Only that comment changes in the file. | user-delegated | intent |
| D-4 | What replaces the pre-flight sentence | Nothing. The bullet keeps its label "Precedence when sources disagree", which `interview.md` cites, and starts with the rule on two comments that conflict. The rest of the bullet stays word for word. | user-delegated | intent |
| D-5 | What the baseline says the scheduler reads | It says that the scheduler reads the rows marked `pause-and-ask`, to put them in the build prompt and in the report of a paused run. The build and review sessions read the whole section from the record. The rule on an id and a disposition token for every region stays, with its reason. | user-delegated | intent |
| D-6 | Which scripts of the lane read the Open Regions rows | Only `run.sh`, in `pause_regions`. The ticket's comment also names `verdict-check.sh`, which no longer does. run: `git grep -lF pause_regions origin/main -- plugins` → `plugins/dev-pipeline/skills/run/run.sh`; `git grep -cE 'OR-\|pause-and-ask' origin/main -- plugins/dev-pipeline/tools/verdict-check.sh` → no match | codebase-derived | fact |
| D-7 | Whether a pre-flight ledger is named elsewhere | No. run: ``git grep -nF 'pre-flight `.claude' origin/main -- plugins`` → one line, in `interviewing-baseline/SKILL.md` | codebase-derived | fact |
| D-8 | Criteria without a test | AC-1, AC-2, AC-3 and AC-4 are exempt. The change is only instruction text and one code comment. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-9 | One build with #1333, or two | Two. #1333 edits `reviewer-baseline/SKILL.md`, which the running build of #1341 also edits. This ticket shares no file with it and can build now. | user-delegated | intent |
| D-10 | The line to #1270 | #1270 owns `scripts/no-archeology-baseline.tsv`, `scripts/check-no-archeology.sh` and the ids in selftest labels. This build edits none of them and adds no ticket id to a file. | user-delegated | intent |
| D-11 | Commit verb and trailer | `fix(intake-toolkit,review-toolkit):` in the PR title. The `Changelog:` trailer says that spec-reviewer no longer warns about zero open regions. `Migration: none.` | user-delegated | intent |

Options weighed:

- D-1: (a) delete it — spec-reviewer loses a check that it cannot make in intake; (b) point it at the probe — the agent reads a line that asks it to do nothing. The agent chose (a) because it leaves no dead text.
- D-2: (a) name the probe with its condition — the text stays true for a ticket without an AC block; (b) name the probe alone — it promises a check that such a ticket does not get. The agent chose (a) because the ticket is about text that promises too much.
- D-3: (a) name the probe — one clause changes; (b) delete the sentence — the comment no longer says who judges it. The agent chose (a) because AC-1 asks for it.
- D-4: (a) delete the sentence — the other rules stand alone; (b) rewrite it for a record of an earlier run — states a rule that no skill has. The agent chose (a) because AC-2 asks for it.
- D-5: (a) name the rows that it reads — true for `pause_regions`; (b) say that it reads the section — too broad, because it passes over the other rows. The agent chose (a) because it matches the code.
- D-8: (a) exempt all four — no test of prose; (b) search the text for words — the test rules of this repo exclude it. The agent chose (a) because the operator delegated this kind.
- D-9: (a) two builds — this one need not wait for #1341; (b) one build for both — it waits, for no shared text. The agent chose (a) because the two tickets share no file.
- D-10: (a) leave the baseline file alone — no conflict with the running build of #1616, which edits it; (b) lower rows on the way — work that nobody asked for here. The agent chose (a) because the ticket does not need it.
- D-11: (a) `fix` with a changelog line — the agent's output changes a little; (b) `docs` with `Changelog: none` — hides that. The agent chose (a) because both derive a patch and (a) says more.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — only instruction text of a skill and an agent, and one code comment (D-8)
AC-2: exempt — only instruction text of a skill (D-8)
AC-3: exempt — the change is wording only, so there is no gate to test (D-8)
AC-4: exempt — only instruction text of a skill (D-8)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The findings of spec-reviewer | decided (D-1) |
| S-2 | The Open Regions text of the interviewing baseline | decided (D-2) |
| S-3 | The precedence rule of the interviewing baseline | decided (D-4) |
| S-4 | What the baseline says the scheduler reads | decided (D-5) |
| S-5 | The output of `ledger-lint.sh` | out-of-scope — only a comment in the script changes. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket, amended: the note on PR #1269 went, and the point from its comment became AC-4. spec-reviewer: no blocker. Its two warnings are in D-1 and D-2. implementability-probe: one round, all four criteria covered, no blocking guess-point. Its one guess-point is in D-3.

Split: not triggered. One deliverable, in three files.

Explore: done. Read the interviewing baseline, `ledger-lint.sh`, spec-reviewer, the probe, the Requirements and Receipt stages, `pause_regions` in `run.sh`, `verdict-check.sh`, and the records and branches of #1341 and #1616.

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
