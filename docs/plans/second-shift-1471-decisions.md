# Decision record — #1471 A posted review-lead review keeps no telemetry anywhere, so review-lead cannot be studied later

Receipt: v6

## Summary

A posted review-lead review ends with the hidden `<!-- plain-vs-lane: {json} -->` line again, as its last line. The posted line drops the other commenters' logins (`other_comments.by_author`) and keeps every other byte of the report's line. A body that would pass 60,000 bytes posts without the line. The visible run metadata stays out of the post.

Open regions: OR-1, a body that ends inside an open code fence posts without the hidden line.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the hidden line goes in the post | The body's last line, after one blank line. It is added after the Notes cleanup, so a `## Notes` that only join lines filled is still dropped. No empty heading returns. | user-answered | intent |
| D-2 | What the posted hidden line carries | The report's line with the `,"by_author":{…}` member of `other_comments` removed. Every other byte stays the report's. `other_comments.at` and `.total` stay. Inputs: the report's `<!-- plain-vs-lane: ` line (optional). Outputs: that line, less `by_author`, as the body's last line. Errors: none — a report without the line posts without it, and the script's exit codes are unchanged. Departs from the ticket's Summary: it said the line posts byte for byte. The posted line drops the commenters' logins. | user-answered | intent |
| D-3 | `@`-mention backticking on the hidden line | The line skips `unmention()`, so an `@`-scoped path keeps its bytes. Every other line still goes through `out()`. run: `grep -n 'b\[++nb\] = unmention(s)' plugins/review-toolkit/scripts/post-pending-review.sh` → 172: out() backticks every line it keeps. From: F-4 | codebase-derived | fact |
| D-4 | A joined report whose blind review did not return | It holds a machine line with `"plain_returned":false`, so it posts the line. Selftest (p22) flips for the machine line. Only a report with no join has no line. run: `verdict-join.sh <lead> '' --format report --why 'the blind review did not return' \| tail -1 \| grep -o '"plain_returned":[a-z]*'` → "plain_returned":false. From: F-12, F-21, F-28 | codebase-derived | fact |
| D-5 | Lane readers of a PR review body | None. Nothing under `plugins/dev-pipeline/` changes. run.sh reads verdicts from issue comments only. run: `grep -c 'issues/\$PR/comments' plugins/dev-pipeline/skills/run/run.sh` → 1 | codebase-derived | fact |
| D-6 | Text that says the post leaves the hidden line out | The script header (lines 17-18) and SKILL.md:537 say the join's lines are left out. They are narrowed to the visible join lines, and say the post keeps the hidden line. SKILL.md:712 and :755 stay: they name run metadata, which the hidden line is not. Selftests (p3) and (p22) invert for it. run: `grep -n "join's lines are left out" plugins/review-toolkit/skills/review-lead/SKILL.md` → 537 | codebase-derived | fact |
| D-7 | Whether the hidden line renders on GitHub | It renders nothing. A paragraph followed by the line renders only the paragraph. run: `printf 'Para.\n\n<!-- plain-vs-lane: {} -->\n' \| jq -Rs '{text:.,mode:"gfm"}' \| gh api --method POST /markdown --input -` → `<p>Para.</p>`. From: F-15 | codebase-derived | fact |
| D-8 | Review-lead's own cost and wall time in the line | Not in scope. They stay null, because review-lead passes only the blind side's cost and time to the join. The field redesign is #1473. run: `grep -n 'plain-cost\|lane-cost' plugins/review-toolkit/skills/review-lead/SKILL.md` → 443: only `--plain-cost`. From: F-24 | codebase-derived | fact |
| D-9 | AC-3's Test intent | holds. Selftest (p25) keeps proving the report file is unchanged after a post. | user-answered | intent |
| D-10 | A body that would be too large with the line | When the body plus the line passes 60,000 bytes (`LC_ALL=C` count), the review posts without the line. The script prints one line saying the line was left out, and exits as before. A finding is never dropped for the line. From: F-17, F-27 | user-answered | intent |
| D-12 | A body that ends inside an open code fence | Parked under OR-1. | deferred | open |
| D-11 | AC-2's Test intent | holds. Selftest (p10) keeps proving a report with no machine line posts the same body. | user-answered | intent |

Options weighed:

- D-1: (a) last line, after the Notes cleanup — no empty heading, (p24) stays green, AC-1 holds; (b) in place, inside Notes — an empty visible `## Notes` heading returns when only join lines filled it. The operator chose (a) because it alone meets AC-1 and the no-empty-heading rule.
- D-2: (a) No new mechanism: the whole line, as written — every field kept, logins and cost visible in the raw body; (b) drop the commenters' logins — a JSON edit in the post script, and a study loses who else reviewed; (c) drop logins and cost — most cost data is lost. The operator chose (b) because the logins should not sit on a colleague's PR.
- D-9: (a) holds — (p25) keeps proving it, off the fails-without check; (b) exempt — no named proof. The operator chose (a) because the behavior already exists.
- D-10: (a) post without the line above 60,000 bytes — the review is never lost to the line; (b) no guard — an oversize body fails the whole post, inline comments included. The operator chose (a), approving the recommendation.
- D-11: (a) holds — (p10) keeps proving the no-line path; (b) exempt — nothing named proves it. The operator chose (a) because it guards the new tail logic.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | A body that ends inside an open code fence | reversible-default-and-flag |

OR-1 default: leave the hidden line out when the body ends inside an open fence, so it never renders as visible text, and print that it was left out. The agent chose it under standing delegation. Reversing it is a one-line change.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: a joined report whose line holds an `@`-scoped path and a `by_author` map posts with that line last, `by_author` removed, every other byte the report's, and no `## Notes` heading that only join lines filled
AC-2: holds — a report with no machine line posts the same body as before
AC-3: holds — the report file is unchanged after a post, and nothing under `plugins/dev-pipeline/` changes
AC-4: a report whose body plus line would pass 60,000 bytes posts without the line, and the output says the line was left out

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The posted review body, as rendered | decided (D-1) |
| S-2 | The hidden line, read by a later study | contract (D-2) |
| S-3 | The output line for an oversize body | decided (D-10) |
| S-4 | post-pending-review.sh arguments and exit codes | out-of-scope — unchanged; only the body and one output line change |
| S-5 | Inline review comments | out-of-scope — unchanged; the line goes only in the body |
| S-6 | The report file on disk | decided (D-9) |
| S-7 | The lane's verdict comments | decided (D-5) |
| S-8 | SKILL.md posting text and the script header | decided (D-6) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable, no blockers. Its gaps became D-1, D-2, D-3 and D-6. The probe ran on the finished record: two guess-points, one became D-6, one became OR-1.

Split: not triggered. One deliverable in one script, and no `epic` label.

Explore: done. Read post-pending-review.sh, its selftest, verdict-join.sh and review-lead SKILL.md posting text.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: byte-fidelity opus 6 · tail-placement opus 6 · exposure-and-limits opus 6 · contract-and-record-consistency opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 1 (D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | byte-fidelity | The line holds no finding text; only paths and other_comments carry free text (`verdict-join.sh:152-156`) | already-had | already had — D-2 |
| F-2 | byte-fidelity | At HEAD `joinline()` drops the line from the body (`post-pending-review.sh:175`, `:230`) | already-had | already had — D-1 |
| F-3 | byte-fidelity | Removing it from `joinline()` alone runs it through `unmention()`, which backticks `@` paths (`post-pending-review.sh:172`) | already-had | already had — D-3 |
| F-4 | byte-fidelity | Apart from `@` and CR, every byte of the line survives the post (`post-pending-review.sh:236-237`) | new | became D-3 |
| F-5 | byte-fidelity | A CRLF report loses the line's trailing CR (`post-pending-review.sh:198`) | not material | not material — verdict-join writes LF; no CRLF report reaches the post |
| F-6 | byte-fidelity | Changing only `joinline()` brings back an empty `## Notes` heading (`post-pending-review.sh:181-188`) | already-had | already had — D-1 |
| F-7 | tail-placement | The machine line is always the report's last line, under `## Notes` (`verdict-join.sh:270-271`) | already-had | already had — D-1 |
| F-8 | tail-placement | Today no joined variant posts the line, and a Notes heading only join lines filled is dropped (`post-pending-review.sh:230`) | already-had | already had — D-1 |
| F-9 | tail-placement | The naive edit keeps an empty Notes heading (`post-pending-review.sh:185`) | already-had | already had — D-1 |
| F-10 | tail-placement | Through `out()` an `@acme` path segment is backticked (`post-pending-review.sh:142-143`) | already-had | already had — D-3 |
| F-11 | tail-placement | Appending the raw line after the trim meets AC-1 in every variant (probe `tl/tail`) | already-had | already had — D-1 |
| F-12 | tail-placement | A blind-did-not-return report is still joined and holds the line (`verdict-join.sh:178`) | new | became D-4 |
| F-13 | exposure-and-limits | The raw body gains paths and the commenters' logins (`verdict-join.sh:70-71`) | already-had | already had — D-2 |
| F-14 | exposure-and-limits | `unmention()` rewrites an `@`-scoped path in the kept line (`post-pending-review.sh:133-148`) | already-had | already had — D-3 |
| F-15 | exposure-and-limits | GitHub's gfm renderer drops the whole hidden line (`gh api /markdown`) | new | became D-7 |
| F-16 | exposure-and-limits | Keeping the line under Notes defeats `dropnotes()` (`post-pending-review.sh:181-188`) | already-had | already had — D-1 |
| F-17 | exposure-and-limits | Long paths can push the line past 65,536 bytes and lose the whole review (`post-pending-review.sh:252-253`) | new | became D-10 |
| F-18 | exposure-and-limits | Whether an `@` inside a hidden comment notifies is not probed (`post-pending-review.sh:132`) | not material | not material — logins removed by D-2; lane posts carry the same paths |
| F-19 | contract-and-record-consistency | The script header and SKILL.md say the post leaves the line out (`post-pending-review.sh:17-18`) | already-had | already had — D-6 |
| F-20 | contract-and-record-consistency | Selftests (p3) and (p22) assert the line is dropped (`post-pending-review-selftest.sh:109-114`) | already-had | already had — D-6 |
| F-21 | contract-and-record-consistency | A machine line is not proof the blind review returned (`verdict-join.sh` with an empty plain draft) | new | became D-4 |
| F-22 | contract-and-record-consistency | Nothing in the lane reads a PR review body (`run.sh:1734-1741`) | already-had | already had — D-5 |
| F-23 | contract-and-record-consistency | Only `format` tells a review-lead line from a lane line (`verdict-join.sh:182`) | already-had | already had — D-5 |
| F-24 | contract-and-record-consistency | Review-lead's own cost and wall time are always null (`SKILL.md:440-444`) | new | became D-8 |
| F-25 | premortem | The likeliest failure is the naive edit corrupting `@` paths (`post-pending-review.sh:172`) | already-had | already had — D-3 |
| F-26 | premortem | The naive edit posts an empty Notes heading and reddens (p24) (`post-pending-review-selftest.sh:210-211`) | already-had | already had — D-1 |
| F-27 | premortem | The line can double the body near GitHub's limit (`verdict-join.sh:184`) | new | became D-10 |
| F-28 | premortem | A join without a blind review still writes the line, so (p22) flips (`post-pending-review-selftest.sh:183-191`) | new | became D-4 |
| F-29 | premortem | An inline comment drops the finding id, so a study matches by path and line (`post-pending-review.sh:155-162`) | not material | not material — a study of the data is out of scope |
| F-30 | premortem | The store relies on the reviewer submitting the pending review (`SKILL.md:492-505`) | not material | not material — submitting the review is the operator's normal flow |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Where the hidden line sits in the post | Last line of the body, after the Notes cleanup, so a `## Notes` that only join lines filled is still dropped |
    | D-2 | Byte for byte | The line skips the `@`-mention backticking, as before #1469 |
    | D-3 | Which hidden line | Only `<!-- plain-vs-lane: `. `lane vs blind:` and `Joined review:` stay out |
    | D-4 | Report with no machine line | Unchanged from #1469 |
    | D-5 | Report file and lane | Unchanged; post-pending-review.sh only |
    | D-6 | review-lead SKILL.md text | The posting paragraphs say the post keeps the hidden line |
    | D-7 | Selftest | (p3), (p22) invert for the machine line; new case for a Notes heading holding only join lines |

    Facts:
    - The machine line holds no finding text (verdict-join.sh:154-158).
    - `-->` cannot occur inside the line (verdict-join.sh:79-80).
    - The line carries "format":"report" for review-lead (verdict-join.sh:182).
    - Today the filter is joinline() in `## Notes` only (post-pending-review.sh:175, :230).
    - Knowledge source: none declared.

</details>
