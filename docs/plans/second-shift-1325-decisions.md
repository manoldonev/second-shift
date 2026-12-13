# Decision record — #1325 Design frames rows name a Figma node with no file key

Receipt: v6

## Summary

A Design frames row's `frame` cell may hold the screen's own figma.com node URL, and a bare node id stays legal. The figma-family build and review prompts, the manual review skill and figma-faithful step 1 learn to open a frame from that URL, or to resolve a bare id against the one design file the ticket links. When no single design file is found, or a frame cannot be opened, the review stops the run with a new `reason: frames-unlocatable`, and no round is spent. No lint rule changes, and the claude-design provider is out of scope.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where a Design frames row names its Figma file | The `frame` cell holds the screen's figma.com node URL, or a bare node id. Inputs: a `figma.com/design/<fileKey>/<name>?node-id=<a>-<b>` URL (a branch URL qualifies; other query parameters may follow), or a bare id `<a>:<b>`; required. Outputs: none to the scheduler, which reads the cell into a discarded field; the build and review sessions open the frame from it. Errors: ledger-lint refuses an empty cell and a cell with a pipe, escaped or not; nothing refuses a non-URL value. | user-answered | intent |
| D-2 | Provider scope | The figma family only. The claude-design gap (a screen name with no `projectId`) is its own issue, https://github.com/manoldonev/second-shift/issues/1480. | user-answered | intent |
| D-3 | Is the URL allowed or required | Allowed. The schema text and the intake guidance say to write it. ledger-lint check F stays a non-empty check, and the receipt version does not change. | user-answered | intent |
| D-4 | Which readers are told the cell holds a URL | The figma build sequence line and the figma review line in `run.sh`, and step 1 of `figma-faithful/SKILL.md`. In figma-faithful the ask for a selection URL stays as the fallback when no row gives one. | user-answered | intent |
| D-5 | What the build does with a bare node id | A bare id is a node of the one design file that the ticket or its comments link (D-11 counts the files). | user-answered | intent |
| D-6 | What the review does with a bare node id | The same rule as the build (D-5). | user-answered | intent |
| D-7 | What the review does when no single design file is found | It posts `verdict: needs-work` with line 3 `reason: frames-unlocatable`. Inputs: the verdict comment's line 3, exactly `reason: frames-unlocatable`; optional; only on a needs-work. Outputs: the scheduler stops the run as `env-not-ready`, spends no round, and its message tells the operator to add the file's URL and resume. Errors: verdict-check refuses an approve that carries it. The same words outside line 3 are prose, and the needs-work goes to a build. | user-answered | intent |
| D-8 | What the build does when no single design file is found | It goes on without the frames it cannot resolve and names them in the PR body (D-26 keeps the other rows). The review's stop (D-7) then ends the run. | user-answered | intent |
| D-9 | Does the manual review skill change too | Yes. Step 7 of `review/SKILL.md` carries the frame-cell sentence and the `frames-unlocatable` stop, and its verdict grammar lists the new reason. | user-answered | intent |
| D-10 | How the sentences say to open a cell URL | Open it with the Figma tools, by the Figma MCP server's URL rule, and add one clause: a branch URL's file is its branch. No site spells out the parsing. run: `grep -rn -c -e fileKey -e branchKey plugins/design-toolkit/skills/figma-faithful/SKILL.md plugins/dev-pipeline/skills/run/run.sh` → 0 and 0. From: F-17, F-28 | user-answered | intent |
| D-11 | What counts as the ticket's linked design file | The distinct file keys of `figma.com/design/`, `/file/` and `/proto/` links. Node ids do not count. `/board/`, `/make/` and `/slides/` links are ignored. A branch link is its own file. One file resolves a bare id; zero or several trigger D-7 and D-8. run: `grep -rln -e figma.com/proto -e figma.com/board plugins/dev-pipeline plugins/intake-toolkit docs` → no file. From: F-19, F-20, F-21, F-30 | user-answered | intent |
| D-12 | Which code parses the frame cell | Only ledger-lint check F (a non-empty test) and the route smoke, which discards it. A URL breaks neither. run: `grep -n "_frame must" plugins/dev-pipeline/skills/run/run.sh` → 1034: `while IFS='\|' read -r rs route state _frame must; do`. run: `grep -n "empty frame cell" plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh` → 867 | codebase-derived | fact |
| D-13 | The figma family | `design.provider` is `figma` or unset. run: `grep -n "^design_family()" plugins/dev-pipeline/skills/run/run.sh` → 1420: `[ "$DESIGN_PROVIDER" = claude-design ] && printf claude-design \|\| printf figma` | codebase-derived | fact |
| D-14 | Who can open a frame in review | The review session, which gets the Figma grants on a record with RS rows. The `figma-faithful-reviewer` seat cannot, so the new sentence goes to the session's own prompt. run: `grep -n "^tools:" plugins/design-toolkit/agents/figma-faithful-reviewer.md` → 4: `tools: Read, Grep, Glob, Bash` | codebase-derived | fact |
| D-15 | Where the review sentences go and how AC-6 is tested | The review's render line prints on every review, with no provider gate, so the new review sentences need a figma-family gate. Today only the build prompt is checked for figma text on a claude-design record, so the review prompt needs an exact-sentence absence check. run: `grep -c "grep -q 'figma' .*prompt-2" plugins/dev-pipeline/skills/run/run-rows-selftest.sh` → 0 (prompt-1: 1). run: `grep -n "If the ticket has design frames, render every screen" plugins/dev-pipeline/skills/run/run.sh` → 1284, a bare echo. From: F-3, F-25 | codebase-derived | fact |
| D-16 | verdict-check must accept the new reason | Its line-3 rule lists only three reasons, and the scheduler discards a verdict that fails the check. run: `grep -n "reason: (render-unavailable" plugins/dev-pipeline/tools/verdict-check.sh` → 114: `NR == 3 && $0 ~ /^reason: (render-unavailable\|ticket-unreadable\|seat-unavailable)$/` | codebase-derived | fact |
| D-17 | Which URL goes in a cell | The screen's own node link ("Copy link to selection"), one per row, never a section or DEV-READY link. figma-faithful refuses section links because they return sparse text. run: `grep -c "^Never accept a section" plugins/design-toolkit/skills/figma-faithful/SKILL.md` → 1. From: F-29 | codebase-derived | fact |
| D-18 | Which selftests the lane's test command skips | `run-rows-selftest.sh` and `run-verdict-selftest.sh` are slow suites, so the receipt's Checks list them. run: `awk -F'\t' '$1 ~ /run-(rows\|verdict)-selftest/ {print $2}' tools/selftest-suite-timings.tsv` → 252, 243 (threshold 9) | codebase-derived | fact |
| D-19 | Test for AC-1 | Exempt. Schema prose; only a banned prose-presence grep fits, so the review reads the diff. | user-answered | intent |
| D-20 | Test for AC-2 | Exempt. Intake guidance prose; the review reads the diff. | user-answered | intent |
| D-21 | Test for AC-3 | Exempt. Doc prose; the review reads the diff. | user-answered | intent |
| D-22 | Test for AC-9 | Exempt. Manual-review skill prose; run.sh and verdict-check.sh tests cover the behavior it describes. | user-answered | intent |
| D-23 | Test for AC-10 | Exempt. Skill prose; the review reads the diff. | user-answered | intent |
| D-24 | Test for AC-11 | Holds. Today's lint already accepts a URL cell. The build adds a `ledger-lint-selftest.sh` case with a URL cell beside the existing design-frames cases, and the checks at the head prove it. | user-answered | intent |
| D-25 | figma-faithful step 1 on a bare-id row | It resolves the bare id by the lane's rule (D-5, D-11), and asks the user only when no row gives a frame it can open. Departs from AC-10: the ticket said step 1 asks the user whenever no row gives a URL. | user-answered | intent |
| D-26 | A mixed record with unresolved bare-id rows | The build skips only the rows it cannot resolve. It still reads and compares every URL row and resolved row, and names the unresolved rows in the PR body. Departs from AC-4: the ticket said the build goes on without the frames. | user-answered | intent |
| D-27 | The file is known but a frame cannot be opened | The review posts the same `reason: frames-unlocatable` (no access, a deleted node, or no Figma server). The stop message names both causes. Departs from AC-5: the ticket defined the reason only by the file count of a bare id. | user-answered | intent |
| D-28 | The verdict grammar has two locked copies | The new reason goes into both copies byte for byte. `scripts/check-lockstep-pairs.sh` enforces the pair. run: `grep -n "LOCKSTEP-BEGIN verdict-grammar" plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/review/SKILL.md` → run.sh:1352, SKILL.md:261 | codebase-derived | fact |
| D-29 | Where the stop message sends the operator | To the ticket or a comment for the design file's link, or to the Figma access, then `--resume`. The scheduler reads the frames from the record's first commit, so a record edit cannot fix a resumed run. run: `grep -n "frames are read from its FIRST commit" plugins/dev-pipeline/skills/run/run.sh` → 68 | codebase-derived | fact |
| D-30 | Provider-neutral sites and the URL rule | The schema, the receipt guidance, live-render.md and review/SKILL.md step 7 state the rule for `figma` or no provider only, as step 7 already splits by provider. run: `grep -n "claude-design. picks" plugins/dev-pipeline/skills/review/SKILL.md` → 225 | codebase-derived | fact |

Options weighed:

- D-1: (a) the full node URL in the `frame` cell — covers frames in several files, row stands alone, longer rows; (b) one `Figma file:` line under the section — cannot name frames from several files; (c) No new mechanism: one build-prompt sentence that the ids are nodes of the file linked in the ticket — loses the framing-only link and the multi-file case. The operator chose (a) because only it covers the multi-file failure.
- D-2: (a) figma only, and file the claude-design gap — the gap stays until that issue lands; (b) both providers here — a claude-design shape decided without a grounded URL format; (c) figma only, no follow-up — the gap stays unrecorded. The operator chose (a) because the claude-design URL format is not grounded in the repo.
- D-3: (a) No new mechanism: allowed, guidance only — a bare id still passes, so the fallback carries that case; (b) required from receipt v7 — a lint rule, a version bump in lockstep, selftests. The operator chose (a) because it matches the ticket's "may".
- D-4: (a) the review line in run.sh — without it the review has the build's gap; (b) figma-faithful step 1 — the step tells a lane session to ask the user, which it cannot do. The operator chose (a) and (b) (multi-select), beside the build line.
- D-5: (a) look in the ticket and its comments; with no link or several files, say so and do not guess — one sentence; (b) No new mechanism: no fallback — a bare-id receipt leaves the build without a file. The operator chose (a) because it keeps the ticket's option (c) for the case the URL does not cover.
- D-6: (a) the same fallback as the build — one clause; (b) the URL form only — a bare-id receipt leaves the review without a file. The operator chose (a) because otherwise the review keeps the gap the build loses.
- D-7: (a) a new line-3 reason that stops the run as env-not-ready, with no round spent — one case line, one prompt clause, one selftest; (b) No new mechanism: reuse `reason: render-unavailable` — the stop message sends the operator to the wrong fix; (c) a [blocker] finding — rounds are spent on a build that cannot fix the ticket; (d) a [note] that may approve — a design PR merges with no frame comparison. The operator chose (a) because a record or ticket defect is the env-not-ready class.
- D-8: (a) No new mechanism: continue, skip the comparison, name the missing file in the PR body — one build session works without the frames; (b) stop at once — a new pause form or terminal, a prompt sentence and a selftest. The operator chose (a) because it keeps the one stop at the review.
- D-9: (a) both copies: review/SKILL.md step 7 and its grammar — two prose edits; (b) No new mechanism: the lane prompt only — a manual review keeps the gap and its grammar omits a reason verdict-check accepts. The operator chose (a) because the two copies stay in step.
- D-10: (a) No new mechanism: defer to the Figma MCP URL rule, plus a branch clause — one clause per site; (b) spell out the parsing at each site — a second copy of the Figma rule that drifts; (c) say nothing about parsing — the branch URL stays a silent wrong-file risk. The operator chose (a) because the build and review sessions load that server.
- D-11: (a) distinct design file keys of /design, /file and /proto links; board, make and slides ignored; a branch link is its own file — resolves the common design-plus-prototype ticket; (b) any figma.com file key — a design file plus a FigJam flow stops every bare-id run; (c) No new mechanism: leave it to the session — the build and the review can count differently. The operator chose (a) because frames live in design files.
- D-19: (a) exempt — no test; the review reads the diff; (b) needs a test — only a banned prose-presence grep fits. The operator chose (a) because of the repo's no-prose-presence-guards rule.
- D-20: (a) exempt — the review reads the diff; (b) needs a test — only a banned prose-presence grep fits. The operator chose (a) for the same rule.
- D-21: (a) exempt — the review reads the diff; (b) needs a test — only a banned prose-presence grep fits. The operator chose (a) for the same rule.
- D-22: (a) exempt — the review reads the diff; (b) needs a test — only a banned prose-presence grep fits. The operator chose (a) for the same rule.
- D-23: (a) exempt — the review reads the diff; (b) needs a test — only a banned prose-presence grep fits. The operator chose (a) for the same rule.
- D-24: (a) holds — a ledger-lint-selftest case with a URL cell, kept off the fails-without check; (b) exempt — nothing guards a later lint change that refuses URL cells. The operator chose (a) because no fixture puts a URL in a frame cell today.

- D-25: (a) apply the lane's rule, ask only when that fails — one clause; (b) No new mechanism: a bare-id row counts as no row, and the ask runs — the skill and the lane resolve one row differently. The operator chose (a) because one rule serves every reader of the cell.
- D-26: (a) skip only the unresolved rows — one clause; (b) skip every frame — usable frames go unused for that round. The operator chose (a) because the URL rows are fully usable and the work is kept for --resume.
- D-27: (a) also `frames-unlocatable`, with a message naming both causes — a wider message; (b) No new mechanism: reuse `render-unavailable` — points the operator at the wrong fix; (c) leave it open under a reversible default — the behavior is not fixed at intake. The operator chose (a) because both are defects the build cannot fix.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11

AC-1: exempt — schema prose; only a banned prose-presence grep fits, so the review reads the diff
AC-2: exempt — intake guidance prose; the review reads the diff
AC-3: exempt — doc prose; the review reads the diff
AC-4: on a figma-provider and an unset-provider record with RS rows, the build prompt carries the frame-cell sentence: the node URL by the Figma MCP rule, the branch clause, the bare-id rule with its file count, and the rule to skip only unresolved rows and name them in the PR body
AC-5: on the same records, the review prompt carries the frame-cell sentence and the instruction to post needs-work with line 3 `reason: frames-unlocatable` when no single design file is found or a frame cannot be opened
AC-6: one run-rows case asserts the AC-4 and AC-5 sentences on a figma record and their absence from both prompt-1 and prompt-2 on a claude-design record, so it fails without the change
AC-7: a review whose verdict line 3 is `reason: frames-unlocatable` ends the run as env-not-ready with no new build round, and the stop message names both causes and tells the operator to fix the ticket's link or the access, then `--resume`
AC-8: verdict-check passes a needs-work whose line 3 is `reason: frames-unlocatable` and fails an approve that carries it
AC-9: exempt — manual-review skill prose; the run.sh and verdict-check tests cover the behavior it describes
AC-10: exempt — skill prose; the review reads the diff
AC-11: holds — ledger-lint --receipt accepts a Design frames row with a figma.com node URL in its frame cell, and one with a bare node id

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `frame` cell of a Design frames row | contract (D-1) |
| S-2 | Verdict line 3 `reason: frames-unlocatable` | contract (D-7) |
| S-3 | The scheduler's stop message on that reason | decided (D-7) |
| S-4 | The build's PR-body note on a missing file | decided (D-8) |
| S-5 | The figma build sequence line in run.sh | decided (D-4) |
| S-6 | The figma review line in run.sh | decided (D-4) |
| S-7 | The claude-design build and review prompts | decided (D-2) |
| S-8 | Manual review skill step 7 and its grammar | decided (D-9) |
| S-9 | figma-faithful step 1 | decided (D-4) |
| S-10 | Schema text, receipt guidance and live-render doc | decided (D-17) |
| S-11 | The commit status posted on the needs-work | out-of-scope — every needs-work already posts a failure status, and this ticket does not change it. |
| S-12 | review-lead's design-fidelity dimension on foreign PRs | out-of-scope — it only dispatches the seat, which has no Figma access (D-14). |
| S-13 | Review pass 1 and the plain review | out-of-scope — they get no Figma tools and compare no frames. |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`

## Design frames

Design: none — `design.provider` is unset in this repo, and this change renders nothing.

## Intake steps

Requirements: interviewed (feature) from a thin ticket with a key. spec-reviewer: no blockers. Its four notes became body text, and its three warnings became questions. The operator approved writing the assembled body to #1325. implementability-probe: all 11 ACs covered, no blocking guess-point. Two guess-points became fact rows and three became operator questions (D-25 to D-27), which amended AC-4, AC-5, AC-7 and AC-10.

Split: returned from the Interview at 11 decisions. Not split. One capability with many readers. The docs-only part has no testable behavior and cannot earn its own run. codebase-explorer mapped 10 files in 4 modules.

Explore: done. Read the frame-cell parsers in run.sh and ledger-lint.sh, the build and review prompts, the reason case, verdict-check.sh, review/SKILL.md step 7, figma-faithful step 1 and the run selftests.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: every-reader-of-the-frame-cell opus 6 · url-through-the-parsers opus 6 · can-each-session-actually-do-it opus 6 · what-the-ticket-link-means opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 2 (D-10, D-11)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | every-reader-of-the-frame-cell | Today's lint accepts a URL frame cell, and the smoke discards the cell (`ledger-lint.sh:867`, `run.sh:1034`). | already-had | already had — D-12 |
| F-2 | every-reader-of-the-frame-cell | No selftest pins the figma step-1 line; the header and step 2 are pinned (`run-rows-selftest.sh:73`). | not material | not material — the build's own test run shows the pinned lines |
| F-3 | every-reader-of-the-frame-cell | The claude-design case checks only prompt-1 for figma text; prompt-2 needs an exact-sentence check (`run-rows-selftest.sh:79`). | new | became D-15 |
| F-4 | every-reader-of-the-frame-cell | review/SKILL.md step 7 restates the review's frame rules outside any lockstep block (`review/SKILL.md:221-231`). | already-had | already had — D-9 |
| F-5 | every-reader-of-the-frame-cell | Other files restate the row shape but not the cell's value form (`review-lead/SKILL.md:255`). | not material | not material — no listed file states the cell's value form |
| F-6 | every-reader-of-the-frame-cell | Fixtures and the claude-design line keep bare ids and "frame id" (`valid-receipt-design.md:31`). | not material | not material — bare ids stay legal, and claude-design is out of scope |
| F-7 | url-through-the-parsers | The lint accepts plain, branch, percent-encoded and mixed URL cells (`ledger-lint.sh:867`). | already-had | already had — D-12 |
| F-8 | url-through-the-parsers | The scheduler splits URL rows into the same five fields (`run.sh:525`, `run.sh:1034`). | already-had | already had — D-12 |
| F-9 | url-through-the-parsers | A pipe is the only special character; a raw or escaped pipe breaks the row (`ledger-lint.sh:851`). | not material | not material — the lint already refuses both pipe forms |
| F-10 | url-through-the-parsers | Nothing in run.sh puts a frame cell's value in a prompt or command (`run.sh:1034`). | already-had | already had — D-12 |
| F-11 | url-through-the-parsers | Prettier keeps the record shape on long URL cells (`run.sh` format_record). | not material | not material — the record shape stays equal |
| F-12 | url-through-the-parsers | A lint test for the URL cell passes before the change, so its AC must hold (`run.sh:1249`). | already-had | already had — D-24 |
| F-13 | can-each-session-actually-do-it | Only the build and the review get Figma grants, and nothing checks that a Figma server is configured (`run.sh:1421`). | not material | not material — the grant rule is unchanged and outside this ticket |
| F-14 | can-each-session-actually-do-it | The build and the review read the ticket with comments on both trackers (`run.sh:1173`). | already-had | already had — D-5 |
| F-15 | can-each-session-actually-do-it | Pass 1 and the plain review get no Figma tools (`plain-review.sh:104`). | not material | not material — they compare no frames |
| F-16 | can-each-session-actually-do-it | The figma-faithful-reviewer seat cannot open a frame (`figma-faithful-reviewer.md:4`). | already-had | already had — D-14 |
| F-17 | can-each-session-actually-do-it | No repo text maps a URL to fileKey and nodeId; the branch rule uses the branchKey (`run.sh:1258`). | new | became D-10 |
| F-18 | can-each-session-actually-do-it | figma-faithful step 1 asks the user, which a lane session cannot do (`figma-faithful/SKILL.md:75`). | already-had | already had — D-4 |
| F-19 | what-the-ticket-link-means | A branch link beside its main file counts as one or two files depending on the rule (Figma URL rule). | new | became D-11 |
| F-20 | what-the-ticket-link-means | Board, make, slides, proto and file links change the file count (probe of a sample link set). | new | became D-11 |
| F-21 | what-the-ticket-link-means | Several links to one design file give one answer only if a file means a file key (`figma-faithful/SKILL.md:72`). | new | became D-11 |
| F-22 | what-the-ticket-link-means | Intake looks for the link in the operator's framing too (`intake/SKILL.md:117`). | not material | not material — D-1 puts a framing-only link in the cells |
| F-23 | what-the-ticket-link-means | A `Handoff:` line inside the record is not a source in the ticket's wording (`run-rows-selftest.sh:97`). | not material | not used — did not hold: only a test fixture carries that line |
| F-24 | what-the-ticket-link-means | A Jira smart link may show no URL to the lane (`run.sh:1174`). | not material | not material — an unseen link ends in the D-7 stop |
| F-25 | premortem | The review sentence can leak into claude-design prompts with the suite green (`run.sh:1282`). | new | became D-15 |
| F-26 | premortem | The manual review copy drifts unless the scope names it (`review/SKILL.md:221`). | already-had | already had — D-9 |
| F-27 | premortem | A lint test for the URL cell is red unless its AC holds (`ledger-lint.sh:868`). | already-had | already had — D-24 |
| F-28 | premortem | A branch URL can open the main file with no error (Figma MCP URL rule). | new | became D-10 |
| F-29 | premortem | Intake can fill cells with a section link, which figma-faithful refuses (`figma-faithful/SKILL.md:72`). | new | became D-17 |
| F-30 | premortem | The file-count rule for a bare id is undecided (ticket Sad paths). | new | became D-11 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where a Design frames row names its Figma file | The frame cell may hold the full figma.com node URL. A bare node id stays legal (operator) |
    | D-2 | Provider scope | Figma family only. The claude-design projectId gap goes to its own issue, filed on the operator's yes (operator) |
    | D-3 | Allowed or required URL | Allowed. Guidance only: ledger-lint check F stays a non-empty check, no receipt version bump (operator) |
    | D-4 | Readers told the cell holds a URL | The figma build line, the figma review line, and figma-faithful step 1 (operator) |
    | D-5 | Build on a bare id | A bare id is a node of the figma.com file linked in the ticket or its comments. No link or several files: say so in the PR body, no guess (operator) |
    | D-6 | Review on a bare id | Same fallback as the build (operator) |
    | D-7 | What the review does when it cannot locate a frame's file | OPEN: blocker finding, note, or a new reason line that stops the run as env-not-ready (precedent run.sh:2410-2412) |
    | D-8 | What the build does when it cannot locate a frame's file | OPEN: continue without the frames, or stop |
    | D-9 | The frame cell parsers | ledger-lint check F tests non-empty only (ledger-lint.sh:867). route_smoke reads the cell as _frame and ignores it (run.sh:1034) |
    | D-10 | Figma family | design.provider figma or unset (run.sh:1420) |
    | D-11 | Who has Figma access in review | The review session (design_grants, run.sh:1439). The figma-faithful-reviewer seat has Read, Grep, Glob, Bash only (agents/figma-faithful-reviewer.md:4) |
    | D-12 | Build and review read the ticket with comments | gh issue view --json title,body,comments (run.sh:1173, 1277) |
    | D-13 | docs/live-render.md | Example row at line 116; lines 125-133 restate the build and review prompts |
    | D-14 | Mirror sites | ledger-lint header, exitplan hook, plan-reviewer do not restate the frame-cell form; no edit |
    | D-15 | Test homes | AC-4..6: prompt greps in run-rows-selftest.sh (cases rk*). AC-8 is existing behavior (check F accepts any non-empty cell): holds, or dropped. AC-1,2,3,7 are prose: the repo bans prose-presence guards (docs/testing.md) |

</details>
