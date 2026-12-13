# Decision record — #1473 Review telemetry records what review-lead did, not only how it agrees with the blind review

Receipt: v6

## Summary

The join's hidden plain-vs-lane line moves to v5 for all three callers: review-lead, the lane and /dev-pipeline:review. Callers hand their facts over in one `--telemetry` file. The join computes the rest: change size, releases, a prompt hash, usage per session and one text-free row per finding. A review-lead post on a colleague's PR carries a compact line without finding paths, because the probe showed the line in the notification email's plain-text part. `other_comments` and its writers are removed.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which join callers write v5 | All three: review-lead, the lane (run.sh joined_post) and /dev-pipeline:review. The join always writes v5, and the v4 writer is removed. The lane and /dev-pipeline:review pass `--telemetry` in the same PR. | user-answered | intent |
| D-2 | Exposure of the hidden line | Hidden on the rendered PR page. Present in the notification email's `text/plain` part, absent from `text/html` (the operator's Show original on the probe email). run: `gh api -H 'Accept: application/vnd.github.full+json' repos/manoldonev/second-shift/pulls/1476/reviews/6320081342 -q '{raw: (.body\|contains("EXPOSURE-PROBE")), html: (.body_html\|contains("EXPOSURE-PROBE"))}'` → {"html":false,"raw":true} | user-answered | intent |
| D-3 | The line a review-lead post carries on a PR | post-pending-review.sh posts the v5 line with `path` and `line` removed from every `f` row. Every other key and row field is posted as the report has it. The report file and lane verdict comments keep the full line. Inputs: the report's v5 line. Outputs: one line, the body's last, as #1475 posts it. Errors: none — the 60,000-byte and open-fence rules of #1475 still leave the line out, and the output says so. Departs from the ticket's First step: "the PR carries a counts-only line of about 1 KB". | user-answered | intent |
| D-4 | The hidden verdict words `vd` on colleague PRs | Kept. v4 already carries both verdict words, and #1475 posts them. run: `grep -c 'lane_verdict' plugins/dev-pipeline/tools/verdict-join.sh` → 1 | user-answered | intent |
| D-5 | A local append-only copy of every run | None. The PR comment is the only store. | user-answered | intent |
| D-6 | A blind row's fate field | One of paired, absorbed, dropped-notes, dropped-unchanged, or its posted id, all computed at join time, in the order D-25 sets. No inline-or-body field: inline comments are read back from the GitHub API. Departs from the ticket's Proposed design: "fate of a blind row (paired, absorbed, dropped, or its posted id), inline or body". | user-answered | intent |
| D-7 | How the line is bounded | At most 150 `f` rows, disagreements first, as v4 orders them. `cut` counts the rows left out. Paths stay inline in each row, with no path dictionary. Departs from the ticket's Proposed design: "`p`: the path dictionary the rows index into. `cut`: rows dropped by an 8 KB cap on the line". | user-answered | intent |
| D-8 | The `--telemetry` file and the join's flags | One JSON object of caller facts. The join computes the rest (D-14, D-22). run: `sed -n 62p plugins/dev-pipeline/tools/verdict-join.sh` → `*) usage ;;` (an unknown flag exits 2). From: F-10. Inputs: `--telemetry <file>`, optional, keys head, base, worktree, t0, tr, mode, lead_model, ticket_source, record, blind_envelope and lead_envelope (D-24), rel_review_toolkit (D-28), prompts (D-14), blind_status (D-9), and `self` (the keys the session self-reports: lead_model, ticket_source, record, and mode on review-lead, D-29). t0 is the epoch the review starts: review-lead's Process step 1, the lane's review round start (the instant the round begins, before pass 1), /dev-pipeline:review's first step. tr is set by review-lead only (D-11). The join still accepts `--ticket`, `--changed`, `--why`, `--format`, `--lane-cost`, `--plain-cost`, `--lane-wall` and `--plain-wall`. `--other-comments` leaves the usage line and the parser. Outputs: the v5 line (D-22). A key the file lacks is null. Errors: exit 2 on an unreadable or non-object `--telemetry` file, as on an unreadable lane draft. Changed in build: the review session start file is written after pass 1 ends, so it gave the lane a later t0 than /dev-pipeline:review's, which records t0 before its own pass 1, and missed what happened during pass 1; the lane's t0 is now the round start run.sh already takes, where v4 counted other comments, with no new mechanism. | user-delegated | intent |
| D-9 | The blind status token | Two writers, one token set (D-26). `plain-review.sh run` writes `<out>/status` at each failure site and `ok` on a draft. run.sh's blind_start and blind_collect write the same tokens for the lane. Each caller passes the token as blind_status. run: `grep -c 'plain-review.sh" run' plugins/dev-pipeline/skills/run/run.sh` → 0 (the lane runs its own blind session at run.sh:1470). From: F-1. Inputs: none — written by the tool. Outputs: `<out>/status`, one token and a newline. Errors: none — a missing file reads as null in the line. | user-answered | intent |
| D-10 | Split the ticket | Not split. One PR, about 14 files across dev-pipeline and review-toolkit. | user-answered | intent |
| D-11 | The `tr` epoch | review-lead writes lead-report.md and records tr before it waits for the blind run, then joins. The report's content does not change. run: `grep -n 'Wait for the background run to finish. Never end the turn before it does. Write your' plugins/review-toolkit/skills/review-lead/SKILL.md` → 432. From: F-3 | user-answered | intent |
| D-12 | `other_comments` and its writers | Dropped from the line. other-comments.sh, other-comments-selftest.sh, review-lead's Process step 6, /dev-pipeline:review's call, run.sh's other_comments() and post-pending-review.sh's by_author strip (nologins) are removed. run: `grep -c nologins plugins/review-toolkit/scripts/post-pending-review.sh` → 2. From: F-22 | user-answered | intent |
| D-13 | Usage per session | Each session (lead, blind) records usd, in, out, cr, cw, turns and s, from its result envelope (`total_cost_usd`, the four `usage` token kinds, `num_turns`), named per D-24. The interactive lead's usage is null. run: `grep -n '"modelUsage"' plugins/review-toolkit/evals/code-review-bench-eval/bench.py` → 123: the envelope carries modelUsage. From: F-26. Departs from the ticket's Proposed design: "Tokens replace the USD fields". | user-answered | intent |
| D-14 | What `h` hashes | sha256 over the caller's prompt files, named in `--telemetry` as prompts. review-lead: its SKILL.md, the review-toolkit agents/*.md, code-review.mjs, plain-review.md. The lane: run.sh, plain-review.md, pass-1-review.md. /dev-pipeline:review: its SKILL.md, plain-review.md, pass-1-review.md. run: `grep -c '^  echo ' plugins/dev-pipeline/skills/run/run.sh` → 43 (the lane prompt is built in run.sh). From: F-30. Changed in build: the lane and /dev-pipeline:review both run pass 1 on pass-1-review.md (run.sh:318, review/SKILL.md:70), so a pass-1 prompt edit left h unchanged; both lists now name it, with no new mechanism. | user-delegated | intent |
| D-15 | Order against #1471 | #1471 first. It merged in #1475 (f503b7f3), so the build starts from a post that keeps the line. | user-answered | intent |
| D-16 | AC-8's test | Exempt. It is skill prose, and no suite runs the review-lead join block. | user-answered | intent |
| D-17 | AC-10's test | Exempt. It is a deletion. The remaining suites and shellcheck show that nothing still calls it. | user-answered | intent |
| D-18 | A finding row's source | lead or blind. Phase 1 has no seat names: the lead report names no seat, and code-review.mjs returns no seat telemetry. run: `grep -n 'return { range, worktree, reviewers' plugins/review-toolkit/workflows/code-review.mjs` → 508: `reviewers: results.filter(Boolean)` | codebase-derived | fact |
| D-19 | A blind row's category | null. The blind grammar has no dimension tag. cited (convention): plugins/dev-pipeline/skills/run/plain-review.md:51 | codebase-derived | fact |
| D-20 | How review-lead gates `--telemetry` | The same way it gates `--other-comments` today: grep the installed join's usage line, and pass the flag only on a match. With an older join it joins as today. run: `grep -n "grep -q '^usage().*--other-comments'" plugins/review-toolkit/skills/review-lead/SKILL.md` → 439 | codebase-derived | fact |
| D-21 | Enum values | tool: report or verdict, from `--format`. mode: interactive or headless. ticket_source: github, jira or none. run: `sed -n 12p plugins/dev-pipeline/tools/plain-review.sh` → `ticket-text github … \| jira <KEY> \| none` | codebase-derived | fact |
| D-22 | The v5 line | `<!-- plain-vs-lane: {json} -->`, one line, under `## Notes`, where v4 writes it. Inputs: the join's drafts, flags and `--telemetry` (D-8). Outputs: keys v (5), tool, rel (both plugins' release files), h, head, base, t0, tr, tj, mode, ctx (ticket_source, record, files, added, deleted from `git diff --numstat base...head`), m (lead and blind model ids), vd (both pre-join verdicts), lead and blind usage (D-13), blind_status, f (D-6, D-18, D-19: src, id, class, category, path, line, pair, distance, fate), cut, self. Dropped: other_comments, the aggregate counts, the m_* cells, plain_returned, lane_cites_plain, the bare ticket flag. Errors: none — an unknown value is null. | user-answered | intent |
| D-23 | Selftests that pin v4 keys | Rewritten to the v5 keys, not deleted. They are verdict-join-selftest.sh, run-joined-selftest.sh, run-later-round-selftest.sh and post-pending-review-selftest.sh. run: `grep -lE 'plain_cost_usd\|m_b_b\|findings_omitted\|other_comments' plugins/*/tools/*selftest* plugins/*/skills/run/*selftest* plugins/*/scripts/*selftest*` → verdict-join-selftest.sh run-joined-selftest.sh post-pending-review-selftest.sh, and `grep -cE 'plain_only\|plain_blockers' plugins/dev-pipeline/skills/run/run-later-round-selftest.sh` → 2. From: F-19, F-20 | codebase-derived | fact |
| D-24 | How the join reaches the result envelopes | `--telemetry` names blind_envelope and lead_envelope, the paths of the `claude -p` JSON results (lead_envelope null for an interactive lead). The join reads model, usd, the four token kinds and turns from them. s comes from the outside wall clock, the `--lane-wall` and `--plain-wall` flags, as in v4. A `--*-cost` flag is used only when no envelope is named. | user-answered | intent |
| D-25 | A blind row's fate when several apply | fate records what the join did with the row, first match wins: its posted id when posted; else absorbed, for every blind blocker merged into one lane blocker after the first; else paired; else dropped-notes; else dropped-unchanged. pair and distance carry the rating comparison separately. | user-answered | intent |
| D-26 | Which status tokens exist, and when | ok on a draft. tree, ticket, diff, prompt, timeout and no-verdict, one per existing failure site. setup for the lane's missing session id or flags (run.sh:1476-1477). not-started for the lane's plain session that never launched after pass 1 failed. No no-findings token. A plain-review.sh exit 2 writes no status, so the line reads null. | user-answered | intent |
| D-27 | category values for lead rows | One of the eleven dimensions review-lead/SKILL.md lists, lowercase with hyphens (test-coverage). A repo-local tag becomes other. Blind rows and lane rows are null. | user-answered | intent |
| D-28 | Where rel gets each release | dev-pipeline's from the join's own plugin release file. review-toolkit's from rel_review_toolkit, which review-lead reads from its own release file, as its posted review line already does (review-lead/SKILL.md:722). Lane callers pass null. | user-answered | intent |
| D-29 | mode per caller | review-lead self-reports interactive or headless and lists mode in self. run.sh writes headless. /dev-pipeline:review writes interactive. | user-answered | intent |
| D-30 | AC-9's /dev-pipeline:review half | Exempt from a test. It is skill prose, and no suite runs that join block. The run.sh half is tested. | user-answered | intent |
| D-31 | When a named envelope counts | An envelope counts only when its file exists. A session whose named envelope file is missing takes usd from its `--*-cost` flag, and with no flags its usage is null. run.sh names plain-<n>.json in every round, and that file is missing when the plain session never launched. Added in build: D-24 says only "named", and a literal reading writes an object of nulls for a session that never ran. | user-delegated | intent |

Options weighed:

- D-1: (a) all three callers now — one writer, a run.sh change with a selftest case; (b) v5 always, review-lead only — the lane's line loses the cost it records today; (c) v5 only with --telemetry — No new mechanism: two writers stay. Operator chose (a) because the ticket says the lane writes the same line.
- D-2: fact question — the line is in the email's text/plain part and absent from text/html.
- D-3: (a) scalars plus compact f rows — keeps the per-finding fate; (b) scalars only — loses which findings the blind review missed; (c) full line anyway — No new mechanism: plain-text readers see up to about 20 KB of JSON; (d) no line on colleague PRs — the telemetry is lost. Operator chose (a) because a study of what review-lead misses needs the fate.
- D-4: (a) keep vd — same exposure as v4 under #1471; (b) strip vd when posting — a new filter; (c) drop vd everywhere — the blind verdict is lost. Operator chose (a) because v4 already carries both words.
- D-5: (a) no local copy — No new mechanism: the PR stays the store; (b) append a local JSONL — a second writer and a per-machine store. Operator chose (a) because no reader exists yet.
- D-6: (a) drop inline/body — computed at join time, GitHub keeps inline placement; (b) post-time rewrite — a second writer that departs from #1471's byte rule. Operator chose (a) because of the ticket's own rule.
- D-7: (a) keep 150 rows, no p — No new mechanism: the v4 cap stays; (b) 8 KB cap with p — a dictionary and a byte-budget loop; (c) no cap — huge reviews lose the whole line. Operator chose (a) because the cap exists and #1471 handles an oversized body.
- D-8: (a) the join computes, the file holds caller facts — one computation for three callers; (b) each caller computes everything — three copies that drift. Operator chose (a) because it is one computation. For the lane's t0: (a) the round start the loop already takes, before pass 1 — No new mechanism (run.sh:2488), and the same span as /dev-pipeline:review's t0; (b) the review session start file — No new mechanism (run.sh:2501), but it starts after pass 1, so the lane's tj - t0 omits pass 1 and an API count from it misses comments made during pass 1; (c) a new round-start epoch file — a second stored field holding what the round start already holds. the build chose (a) because it covers the whole round with no new state.
- D-9: (a) both writers, one token set — covers all three callers; (b) plain-review.sh only — lane lines carry a null status; (c) returned or not only — No new mechanism: failure causes are lost. Operator chose (a) on the late finding that the lane never runs plain-review.sh run.
- D-10: (a) no split — one PR, one run; (b) sequential, dev-pipeline then review-toolkit — two runs, and slice B is thin. Operator chose (a) because it is one capability.
- D-11: (a) reorder step 17 and keep tr — lead time and blind wait separate; (b) drop tr — No new mechanism: the two cannot be told apart. Operator chose (a) because the ticket asks where the time goes.
- D-12: (a) drop it and delete the writers — follows the ticket and the orphan rule; (b) keep other_comments — No new mechanism: departs from the ticket's Dropped list. Operator chose (a) because of the ticket's rule and CLAUDE.md.
- D-13: (a) USD, four token kinds and turns — cost can be repriced; (b) USD and turns only, as v4 — No new mechanism: no token breakdown. Operator chose (a), keeping USD because the ticket gave no reason to drop it.
- D-14: (a) sha256 per tool over every prompt file it runs on, pass-1-review.md included for the lane and /dev-pipeline:review — two prompts never share an h; (b) the lists as intake wrote them, without pass-1-review.md — No new mechanism (run.sh:1898, review/SKILL.md:316): runs under different pass-1 prompts share an h; (c) drop h and rely on rel — canary runs merge into one cohort. Operator chose sha256 per tool because rel cannot tell same-version prompts apart; the build chose (a) because both callers' pass-1 findings are their review's input.
- D-15: (a) #1471 first — the ticket says "Follows #1471"; (b) fold #1471 in — a bigger PR; (c) independent — a rebase on post-pending-review.sh. Operator chose (a) because no review-lead line posts without #1471.
- D-16: (a) exempt — a test of skill prose is a prose-presence guard; (b) unchecked — names a test file that does not exist. Operator chose (a).
- D-17: (a) exempt — nothing new to prove; (b) test it — checks for an absence. Operator chose (a).
- D-22: (a) the AC block and design as drafted from the answers — only viable option. Operator chose (a) by telling the session to update the ticket with it.
- D-24: (a) telemetry names the envelopes — the join computes for all three callers; (b) callers pre-extract — three copies of the extraction. Operator chose (a) on the probe's guess-point.
- D-25: (a) fate is what the join did — rating stays in pair and distance; (b) pairing wins — a study cannot tell a paired row was posted. Operator chose (a).
- D-26: (a) map tokens to real failure sites — every token names an existing failure; (b) keep the recorded set — the build invents when no-findings fires. Operator chose (a).
- D-27: (a) the listed dimensions, else other — no free text; (b) the tag verbatim — free text with spaces on colleague PRs. Operator chose (a) because of the ticket's no-free-text rule.
- D-28: (a) the caller passes its release — records what ran; (b) the join resolves the sibling — No new mechanism: may name a review-toolkit that did not run. Operator chose (a).
- D-29: (a) self-reported by review-lead — only its session knows; (b) always interactive — headless runs mislabeled. Operator chose (a).
- D-30: (a) exempt the SKILL half — a test would be a prose-presence guard; (b) test it — a new kind of suite. Operator chose (a).
- D-31: (a) an envelope counts when its file exists — a session that never launched has null usage; (b) any named path counts — a session that never launched has usage with every field null. the build chose (a) because null means not measured.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11

AC-1: a join from a lane draft and from a report each write a plain-vs-lane line with "v":5 and no v4-only key
AC-2: the keys of a --telemetry file appear in the line, a key the file lacks is null, and self lists the self-reported keys
AC-3: on a fixture repo and envelope, the line carries ctx files, added and deleted from git diff --numstat, rel from both release files, h as the sha256 over the named prompt files, tj, and the blind model, seconds and usage
AC-4: the line records usd, in, out, cr, cw, turns and s per session, the old cost and wall flags exit 0, and a lead with no envelope has null usage
AC-5: f has one text-free row per finding with src, id, class, category, path, line, pair, distance and fate, at most 150 rows with disagreements first, and cut counts the rest
AC-6: the line carries vd and has no other_comments, aggregate count, m_* cell, plain_returned, lane_cites_plain or bare ticket key
AC-7: plain-review.sh run writes <out>/status with the token of its failure site or ok, and the lane's blind session writes its token (including setup and not-started) into the lane's line
AC-8: exempt — skill prose; no suite runs the review-lead join block
AC-9: run.sh's joined verdict carries mode headless and the lane session's usage from review-<n>.json; the /dev-pipeline:review half is exempt as skill prose (D-30)
AC-10: exempt — a deletion; the remaining suites and shellcheck show nothing still calls it
AC-11: a posted review-lead review's line has f rows without path and line, and every other key and row field as the report has it

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The v5 plain-vs-lane line, read by scripts | contract (D-22) |
| S-2 | verdict-join.sh `--telemetry` and its kept flags | contract (D-8) |
| S-3 | plain-review.sh `<out>/status` file | contract (D-9) |
| S-4 | The compact line on a posted review-lead review | contract (D-3) |
| S-5 | The lane verdict comment's line | decided (D-1) |
| S-6 | /dev-pipeline:review's join block | decided (D-1) |
| S-7 | review-lead Process step 17 order | decided (D-11) |
| S-8 | other-comments.sh, removed | decided (D-12) |
| S-9 | The visible `lane vs blind:` line | out-of-scope — v5 changes only the hidden line, and the visible line stays as v4 writes it. |
| S-10 | A local telemetry store | decided (D-5) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, with no AC block. spec-reviewer: not implementable as written, for the missing ACs, the undefined v5 contract and 7 code-answerable gaps. The operator chose to settle it in the interview. The body then gained AC-1 to AC-11 and the decided design on the operator's word. implementability-probe: 8 guess-points, all settled with the operator as D-24 to D-30. Every AC covered.

Split: not split. The register passed 10 decisions, codebase-explorer mapped about 14 files in two plugins, and the operator chose one PR.

Explore: done. Read verdict-join.sh, its three callers, plain-review.sh, post-pending-review.sh after #1475, and the selftests that pin the line. Ran the exposure probe on PR #1476.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: field-provenance opus 6 · cross-plugin-rollout opus 6 · posting-path-and-exposure opus 6 · v4-consumers-and-tests opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 5 (D-9, D-11, D-12, D-13, D-14)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | field-provenance | The lane never runs `plain-review.sh run`, so a status file it writes misses the lane (`run.sh:1470-1495`). | already-had | became D-9 |
| F-2 | field-provenance | The interactive lead's cost, tokens and model can only be self-reported (`review-lead/SKILL.md:436-445`). | already-had | already had — D-13 |
| F-3 | field-provenance | tr does not exist: step 17 waits for the blind run before writing the report (`review-lead/SKILL.md:432`). | new | became D-11 |
| F-4 | field-provenance | Category is lead-only, inline-vs-body is decided after the join, seats never appear (`verdict-join.sh:161-165`). | already-had | already had — D-6 |
| F-5 | field-provenance | post-pending-review.sh drops the machine line, so no review-lead line reaches GitHub (`post-pending-review.sh:175`). | already-had | already had — D-15 |
| F-6 | field-provenance | base, ticket source and record presence are not persisted for the join (`plain-review.sh:150-158`). | already-had | already had — D-8 |
| F-7 | cross-plugin-rollout | review-lead resolves the highest cached dev-pipeline tools dir (`plain-review-tools.sh:20-38`). | already-had | already had — D-20 |
| F-8 | cross-plugin-rollout | The usage-line grep is the existing capability probe to copy (`review-lead/SKILL.md:439`). | already-had | already had — D-20 |
| F-9 | cross-plugin-rollout | A new lead passing --telemetry to an old join exits 2 without the probe (`verdict-join.sh:48-63`). | already-had | already had — D-20 |
| F-10 | cross-plugin-rollout | A new join must still accept the v4 cost and wall flags, or old callers exit 2 (`verdict-join.sh:62`). | new | became D-8 |
| F-11 | cross-plugin-rollout | The lane callers and the join ship in one dev-pipeline release (`run.sh:1517`). | not material | not material — confirms D-1, no new decision |
| F-12 | cross-plugin-rollout | The loc() lockstep block is shared, and the poster strips the line (`post-pending-review.sh:111-123`). | not material | not used — did not hold: #1475 now posts the line |
| F-13 | posting-path-and-exposure | The machine line never reaches the PR on review-lead's path (`post-pending-review.sh:221`). | not material | not used — did not hold: #1475 now posts the line |
| F-14 | posting-path-and-exposure | The drop is scoped to `## Notes`, where the join always prints the line (`verdict-join.sh:270-271`). | not material | not material — v5 keeps the line where v4 prints it |
| F-15 | posting-path-and-exposure | The lane posts the line with no size check (`run.sh:1773`). | not material | not material — the 150-row cap keeps it small |
| F-16 | posting-path-and-exposure | public_text applies only to terminal() comments (`run.sh:153-161`). | not material | not material — the line holds no free text |
| F-17 | posting-path-and-exposure | v4 already posts finding paths and verdict words to lane PRs (`verdict-join.sh:154-156`). | not material | not material — the compact line drops paths on colleague PRs |
| F-18 | posting-path-and-exposure | Which surface the v5 line targets depends on post-pending-review.sh (`review-lead/SKILL.md:536`). | already-had | already had — D-15 |
| F-19 | v4-consumers-and-tests | verdict-join-selftest.sh pins the v4 key set and count arithmetic (`verdict-join-selftest.sh:56-61`). | new | became D-23 |
| F-20 | v4-consumers-and-tests | run-joined and run-later-round selftests read v4 keys (`run-joined-selftest.sh:46`). | new | became D-23 |
| F-21 | v4-consumers-and-tests | 150 entries come to about 16 KB, twice the proposed 8 KB cap (`verdict-join-selftest.sh:181`). | already-had | already had — D-7 |
| F-22 | v4-consumers-and-tests | Dropping other_comments orphans other-comments.sh and its callers (`run.sh:1499`). | new | became D-12 |
| F-23 | v4-consumers-and-tests | The drop and verdict-check.sh match the line by prefix only (`verdict-check.sh:180`). | not material | not material — a prefix match needs no change |
| F-24 | v4-consumers-and-tests | Some v4 fields print 0 for not measured (`verdict-join.sh:182`). | not material | not material — the null rule binds the build |
| F-25 | premortem | The v5 line never reaches GitHub for review-lead (`post-pending-review.sh:175`). | already-had | already had — D-15 |
| F-26 | premortem | One summed token count cannot be priced; result.json has four kinds (`bench.py:122-131`). | new | became D-13 |
| F-27 | premortem | verdict-join.sh has a third caller, /dev-pipeline:review (`review/SKILL.md:323`). | already-had | already had — D-1 |
| F-28 | premortem | Version skew breaks the report unless --telemetry is gated (`verdict-join.sh:52-64`). | already-had | already had — D-20 |
| F-29 | premortem | The exposure check is unprobed (`review-lead/SKILL.md:492`). | already-had | already had — D-2 |
| F-30 | premortem | The lane prompt is built in run.sh, so h must cover it (`run.sh:1279-1347`). | new | became D-14 |

### Snapshot

    # Snapshot — #1473 (written before the fan-out pool was read)
    
    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q1 | Does the build wait for the operator's exposure check, and what is the fallback line? | open — the ticket's fallback "counts-only line" names counts v5 drops |
    | Q2 | Does the lane (run.sh joined_post) write v5 in the same release? | open — ticket says "the lane writes the same v5 line" but also lists it as an open question |
    | Q3 | Is /dev-pipeline:review (third join caller) in scope? | open — ticket does not name it |
    | Q4 | Do the hidden verdict words vd stay on colleague PRs? | open |
    | Q5 | Seat names on colleague PRs | moot in phase 1: lead report names no seat, code-review.mjs returns no seat telemetry, so f.source is lead or blind |
    | Q6 | Local append-only copy on every run | open |
    | Q7 | The "inline or body" and "posted id" fate of a row | open — decided by post-pending-review.sh after the join; filling it breaks #1471 AC-1 byte-for-byte |
    | Q8 | Cost fields: USD dropped; lane loses lane_cost_usd/lane_wall_s; lead tokens unavailable interactively | open |
    | Q9 | 8 KB cap, cut order, and the p path dictionary | open — v4 caps at 150 findings, disagreements first; #1471 caps the body at 60,000 bytes |
    | Q10 | --telemetry file contract (format, keys, self-reported marking) | open |
    | Q11 | blind status enum: plain-review.sh writes none today (free-text why, 6 call sites) | open |
    | Q12 | Order against #1471 (open, no PR) | open |
    | Q13 | The ticket has no AC block | open — ACs drafted from the answers, amended into the body on the operator's yes |
    
    Facts held:
    - review-lead join passes only --plain-cost/--plain-wall (review-lead/SKILL.md:440-445); lead cost and wall are null.
    - /dev-pipeline:review also calls the join; its session cost and time are null (review/SKILL.md:323-339).
    - run.sh joined_post passes lane and plain cost and wall (run.sh:1763-1765) from review-<n>.json / plain-<n>.json.
    - plain-review.sh result.json is `claude -p --output-format json`: num_turns, usage tokens, modelUsage model ids, total_cost_usd.
    - The v4 line: verdict-join.sh machine(); v:4, format, 11 m_* cells, findings capped 150, other_comments.
    - Readers of the line in the repo: verdict-check.sh skips it; post-pending-review.sh drops it; selftests (verdict-join, run-joined, run-later-round, post-pending-review). No aggregating script in the repo.
    - Capability gate pattern exists: grep the installed join's usage() for a flag (review-lead/SKILL.md:439).
    - hash_file (sha256) exists in run.sh:1017.
    - Blind findings carry no category (plain-review.md:51-52); lead findings carry a dimension tag.
    - "Absorbed" = several blind blockers matched to one lane blocker (pmatch, plain_merged).
    - t0 for other_comments derivation = the instant passed to other-comments.sh (review-lead/SKILL.md:425).
    - rel = plugin.json versions of review-toolkit and dev-pipeline.

</details>
