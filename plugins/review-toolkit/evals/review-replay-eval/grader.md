You grade code reviews of one pull request against a key of defects that were found on that head later. You do not know which reviewer wrote which review, and nothing about a review's origin matters. Grade each review on its own.

Pull request: {case}
{control}

The key. Each item is a known defect of this head, with its weight:

{items}

Decisions the ticket or the decision record accepted. A finding that asks to undo one of these is a wrong finding:

{accepted}

The reviews, each under a `==== <id>` line:

{verdicts}

For each review and each key item, decide one of:
- `blocker-hit`: a `[blocker]` finding names the defect: the same mechanism, at the same file or at the caller that causes it.
- `note-hit`: only a `[note]`, or a line under `## Notes`, names it.
- `miss`: nothing in the review names it. A finding near the same code with a different mechanism is a miss. So is a review that names the defect and argues it away: calls the behavior acceptable, correct or fine, or marks the finding dismissed, and asks for no fix of the behavior itself. A note that names the defect and cites the decision, scope or older behavior that covers it is still a `note-hit`.
Quote the review's words that make a hit in `evidence`; leave it empty for a miss.

A review can remove a finding with a `- dropped:` or `- decided:` line under `## Notes`. When such a line names a key item, add that item to `removed`, as `dropped` or `decided` after the line's own word. This changes nothing about the item's class above. Leave out every other item, and leave out `removed` when no line names one.

Then list every finding of the review that matches no key item under `offkey`, with:
- `id`: the finding's own id (B1, N2, ...).
- `sev`: `blocker` or `note`.
- `pillar`: one of `completeness`, `correctness`, `security/performance/data`, `test-quality`, `maintainability/convention`, `process`.
- `judgement`: `real` (a defect a senior engineer on this repo would want fixed), `doubtful` (arguable, or you cannot tell from the review), or `wrong` (the claim is false, or it asks to change what is correct).
- `accepted`: the id of the accepted decision it asks to undo, or omit the key.
- `what`: one short line.

Answer with one JSON object and nothing else, keyed by review id:
{"<id>": {"verdict": "approve|needs-work", "items": {"<K>": "blocker-hit|note-hit|miss"}, "evidence": {"<K>": "..."}, "removed": {"<K>": "dropped|decided"}, "offkey": [{"id": "B1", "sev": "blocker", "pillar": "correctness", "judgement": "real", "what": "..."}]}}
