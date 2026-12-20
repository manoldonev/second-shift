# Decision record — #1531 Each dropped finding quotes the line or output that disproves it

Receipt: v6

## Summary

Every `- dropped:` line a review writes ends with a quote of its evidence: the code line with its `file:line`, or the command and its output. The rule changes in the lane prompt (`run.sh`), its lockstep copies in `review/SKILL.md`, review-lead's step 17, and the dependency-read rule in its three lockstep copies. No checker enforces the quote. The change ships as built, and the post-merge end read of #1458 measures it (PM-1).

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Sites that state the drop template | review/SKILL.md:110 with run.sh:1448 (lockstep review-record-grounds), review/SKILL.md:301 with run.sh:1529 (lockstep verdict-grammar), and review-lead/SKILL.md:424. Each pair changes byte for byte. The verdict-join.sh:14 header names the template and changes with it. run: `grep -rln "what disproved it" plugins` → review/SKILL.md, run.sh, review-lead/SKILL.md, verdict-join.sh | codebase-derived | fact |
| D-2 | The quote's place and form in a `dropped:` line | The last segment becomes the quote: `- dropped: <file:line> <marked id> — <the finding> — <the quote>`. A code quote is `<file:line>` then the line in backticks. A command quote is the command in backticks, `→`, then its output lines in backticks. Multi-line output is cut to the disproving lines, joined on the one line. No continuation lines. Inputs: the line; `<file:line>` optional for a siteless finding; the marked id required. Outputs: verdict-join leaves out the finding the marked id names; verdict-check exempts the line from the Notes word limit. Errors: none — a missing quote is not checked; a line without a marked id removes nothing. | user-answered | intent |
| D-3 | Drops that dependency or sibling source disproves | They quote too. The review-dependency-read block (review/SKILL.md:117, run.sh:1457, lead-pass-checklist.md:203) changes in lockstep: the line quotes the installed `path:line`, or the sibling `path:line` at its sha, with that line. Departs from the ticket's requirement 2: "copied exactly from the file at the reviewed head or from the command output". Installed and sibling source now count. | user-answered | intent |
| D-4 | A run.sh selftest case | One `run*-selftest.sh` case asserts that pass 2 of the spawned review prompt and its Notes grammar carry the quote template, in the style of dr1 in run-dependency-read-selftest.sh. It fails without the change. | user-answered | intent |
| D-5 | The existing dr1 assertion on the dependency sentence | The build updates it to the new sentence. Today it greps the old one. run: `grep -n 'Its .- dropped:. line cites' plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh` → 18. From: F-26 | codebase-derived | fact |
| D-6 | Requirement 3 and requirement 4's second sentence | Moved, wording unchanged, under `## Post-merge checks` as PM-1 and PM-2. No PR has to meet them. The ticket body is amended. | user-answered | intent |
| D-7 | The quote when the disproof is an absence | The command and its empty result: `` `git grep -n old-flag docs/` → no output ``. The command definition stays git, jq or a gh read. run: `sed -n 1602p plugins/dev-pipeline/skills/run/run.sh` → allow="Read,Grep,Glob,Agent,Bash(jq *),...,Bash(git *),Bash(gh pr view*)...". From: F-13, F-17 | user-answered | intent |
| D-8 | Join and verdict-check behavior | Unchanged. The join reads the marked id only before the first ` — `, so a quote in the last segment is safe. verdict-check skips the dropped line in its word count. run: `sed -n '297p;344p' plugins/dev-pipeline/tools/verdict-join.sh` → `DASH = " — "`; `p = index(t, DASH); if (p) t = substr(t, 1, p - 1)` | codebase-derived | fact |

Options weighed:

- D-2: (a) replace the reason with the quote, one line — No new mechanism: the existing template, one slot redefined; loses the own-words reason; (b) quote as a fourth segment after the reason — longer lines, the reason can drift from the quote; (c) allow lines under it — counts toward the 150-word Notes limit, needs a verdict-check.sh change. user-answered chose (a) because no script changes and the line stays one line.
- D-3: (a) quote installed and sibling source too — 3 more lockstep sites, departs from requirement 2; (b) keep path:line for those — No new mechanism: today's cite-only rule; loses the quote on drops that read code outside the diff; (c) literal: they cannot drop — contradicts the dependency-read rule. user-answered chose (a) because one rule then covers every drop.
- D-4: (a) a spawned-prompt case in the dr1 style — one selftest file, meets the CLAUDE.md run.sh rule; (b) lockstep check only — No new mechanism: scripts/check-lockstep-pairs.sh; loses a guard that fails without the change. user-answered chose (a) because it follows CLAUDE.md and the latest precedent.
- D-6: (a) move to PM-1 and PM-2 — the lane review does not score them; (b) keep them as written — a lane review can flag them as unmet every round. user-answered chose (a) because it matches the 19 December plan: ships as built, one end read.
- D-7: (a) the command and `→ no output` — No new mechanism: the existing command definition; (b) absence cannot drop — more findings stay; (c) accept a Grep-tool result — widens the command definition, a reader cannot rerun it. user-answered chose (a) because a reader can rerun the command.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has numbered requirements and post-merge checks, and no AC block.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `dropped:` line that verdict-join and verdict-check parse | contract (D-2) |
| S-2 | Lane review prompt, pass 2 and Notes grammar | decided (D-1) |
| S-3 | review-lead Process step 17 | decided (D-1) |
| S-4 | The dependency-read rule, three copies | decided (D-3) |
| S-5 | `decided:` lines | out-of-scope — the ticket changes `dropped:` lines only. |
| S-6 | review-lead Synthesis dismissal rule (SKILL.md:671) | out-of-scope — the ticket names `dropped:` lines, and a dismissal is a separate rule. |
| S-7 | Replay drop and removal counts | out-of-scope — the post-merge end read under PM-1, and #1458 requirement 8 owns the count. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs-spec-work, small. Its one blocker, the site list, was resolved from the code, and the interview resolved its open gaps. No implementability probe: the ticket has no AC block.

Split: not triggered. The ticket has no epic label and one deliverable: one prompt rule across its lockstep copies.

Explore: done. Read the drop rule's copies in review/SKILL.md, run.sh, review-lead and lead-pass-checklist.md, plus verdict-join.sh, verdict-check.sh and the lockstep check.

Fan-out: ran — 29 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: requirement 3 and requirement 4's second sentence moved to PM-1 and PM-2 on the operator's yes (D-6).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: every-copy-of-the-drop-rule opus 6 · machine-readers-of-the-line opus 6 · what-the-dropper-can-quote opus 5 · can-the-end-read-see-it opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 1 (D-7)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | every-copy-of-the-drop-rule | The lane gets its drop rule from run.sh's prompt copy (`run.sh:1448`). | already-had | already had — D-1 |
| F-2 | every-copy-of-the-drop-rule | Three lockstep groups hold the drop wording (`run.sh:1448,1457,1529`). | already-had | already had — D-1 |
| F-3 | every-copy-of-the-drop-rule | lead-pass-checklist.md:203 is a third dependency-read copy. | already-had | already had — D-3 |
| F-4 | every-copy-of-the-drop-rule | The Synthesis dismissal rule asks a cited artifact, not a quote (`review-lead/SKILL.md:671`). | not material | not material — ticket scopes `dropped:` lines; listed as S-6 |
| F-5 | every-copy-of-the-drop-rule | Multi-line quotes count toward the Notes limit (`verdict-check.sh:98`). | already-had | already had — D-2 |
| F-6 | every-copy-of-the-drop-rule | Only the four named files tell a session how to drop (grep). | already-had | already had — D-1 |
| F-7 | machine-readers-of-the-line | A quote in the last segment leaves the join unaffected (`verdict-join.sh:344`). | already-had | already had — D-8 |
| F-8 | machine-readers-of-the-line | A quote before the marked id breaks the join (`verdict-join.sh:344`). | not material | not material — D-2 fixes the quote after the marked id |
| F-9 | machine-readers-of-the-line | Continuation lines fail verdict-check at 150 words (`verdict-check.sh:98`). | already-had | already had — D-2 |
| F-10 | machine-readers-of-the-line | Quoted output with a column-zero `## ` breaks both tools (`verdict-join.sh:340`). | not material | not material — D-2 keeps the quote on the dropped line |
| F-11 | machine-readers-of-the-line | The wording sits in two lockstep blocks across three files (`check-lockstep-pairs.sh`). | already-had | already had — D-1 |
| F-12 | machine-readers-of-the-line | No selftest feeds a quote with an em dash (`verdict-join-selftest.sh:275`). | not material | not material — parsers unchanged; F-7's probe shows the join holds |
| F-13 | what-the-dropper-can-quote | The lane pass-2 session runs only git, jq and gh reads (`run.sh:1602`). | new | became D-7 |
| F-14 | what-the-dropper-can-quote | The lane reads run.sh's copy, not review/SKILL.md (`run.sh:1445`). | already-had | already had — D-1 |
| F-15 | what-the-dropper-can-quote | review-lead may read an uncommitted working tree (`review-lead/SKILL.md:107`). | not material | not material — requirement 2 already binds the reviewed head |
| F-16 | what-the-dropper-can-quote | Only the dropped line itself is exempt from the word limit (`verdict-check.sh:98`). | already-had | already had — D-2 |
| F-17 | what-the-dropper-can-quote | A drop resting on an absence has no line to quote (`run.sh:1448`). | new | became D-7 |
| F-18 | can-the-end-read-see-it | The replay kit counts no `dropped:` lines (`review-replay-eval/`). | not material | not material — post-merge; #1458 requirement 8 owns the count |
| F-19 | can-the-end-read-see-it | `score` has no per-run drop field (`replay.py:529`). | not material | not material — post-merge; #1458 requirement 8 owns the count |
| F-20 | can-the-end-read-see-it | `compare` already tests key items, wrong findings and control blockers (`replay.py:606`). | not material | not material — post-merge end read under PM-1 |
| F-21 | can-the-end-read-see-it | The grader folds a drop into miss or note-hit (`grader.md:21`). | not material | not material — post-merge; #1458 requirement 8 owns the count |
| F-22 | can-the-end-read-see-it | A quote check would need a new parser in the kit (`replay.py:266`). | not material | not material — post-merge; PM-2 reads the verdict text |
| F-23 | can-the-end-read-see-it | Does the drop count include `decided:` lines (#1458 requirement 8)? | not material | not material — #1458 requirement 8 defines the count |
| F-24 | premortem | Output lines below the drop fail verdict-check (`verdict-check.sh:104`). | already-had | already had — D-2 |
| F-25 | premortem | run.sh is a lockstep copy and owes a selftest case (`run.sh:1445`). | already-had | already had — D-1, D-4 |
| F-26 | premortem | dr1 greps the dependency sentence's exact wording (`run-dependency-read-selftest.sh:18`). | new | became D-5 |
| F-27 | premortem | Nothing counts pass-1 drops at the head (`verdict-join.sh:343`). | not material | not material — post-merge end read under PM-1 |
| F-28 | premortem | review-lead is not a replay arm (`review-replay-eval/README.md:53`). | not material | not material — no pre-merge measurement; post-merge under PM-1 |
| F-29 | premortem | No grader or scorer looks at the quote (`grader.md:33`). | not material | not material — requirement 4: no checker; PM-2 reads verdict text |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Sites to edit | fact: review/SKILL.md:110 with run.sh:1448 (lockstep review-record-grounds), review/SKILL.md:301 with run.sh:1529 (lockstep verdict-grammar), review-lead/SKILL.md:424 (no pair); verdict-join.sh:14 header names the old template |
    | D-2 | The quote's line form | open: recommended one line, the quote replaces <what disproved it>, in backticks; multi-line output cut to the disproving line(s) on the one line (verdict-check.sh:98 exempts only lines starting `- dropped: ` from the 150-word Notes cap, :104) |
    | D-3 | Dependency-read drops (installed or sibling source, not the reviewed head) | open: recommended the quote extends to installed/sibling source, the review-dependency-read block (review/SKILL.md:117, run.sh:1457, lead-pass-checklist.md:203) joins the sites |
    | D-4 | run.sh selftest case | open: CLAUDE.md requires one for a run.sh behavior change; writing-tests forbids prose-presence guards; precedent run-dependency-read-selftest.sh greps the spawned prompt |
    | D-5 | Requirement 3 and requirement 4's second sentence | open: recommended moved to ## Post-merge checks; the review prompt treats a Post-merge item as no finding (review/SKILL.md:110) |
    | D-6 | Join and verdict-check behavior | fact: unchanged; join reads the marked id before the first " — " (verdict-join.sh:297, :342-345); verdict-check skips dropped lines (verdict-check.sh:98) |
    | D-7 | decided: lines | fact (ticket scope): unchanged; the ticket names dropped: lines only |
    | D-8 | Enforcement | fact (ticket req 4): no checker or gate; measurement is the post-merge end read of #1458 req 3, no pre-merge batch |
    | D-9 | review-lead/SKILL.md:818 and :825 | fact: mention dropped lines without the template; no edit needed |

</details>
