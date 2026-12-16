# Decision record — #1455 Expected-versus-actual crops can be attached to the PR after the operator says yes

Receipt: v6

## Summary

After its chat report, frame-compare asks the operator whether to post the crop pairs of its crop rows to the PR. On a yes it posts them under the operator's `gh` login with `gh pr comment --attach`. The comment carries a marker line, the SHA compared, the Counts block, the Differences table and one section per crop pair. The report's Differences table gains a State column. docs/privacy.md and docs/releasing.md change to match.

Open regions: OR-1, the SHA line when no single head was tested (default: the report's SHA facts, both SHAs when the head moved). OR-2, a comment body over GitHub's size limit (default: stop before any upload).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who posts the crop comment | The operator's own `gh` login, as shakedown's comment and review-lead's review do. The bot's right to attach is probed in #1489 and #1467. Departs from the ticket's Notes: the original body said "Whether a bot token may attach is undocumented; probe it." This ticket runs no probe. | user-answered | intent |
| D-2 | Which crop pairs go on the PR | Only the pairs of crop rows: a difference, a judgment, a layout defect, an accessibility finding or a question for the designer. A match, an accepted difference and an estimate get no pair. Departs from the ticket's Summary: the original said "the frame comparison's crop pairs are attached", with no limit to findings. | user-answered | intent |
| D-3 | What the comment's text holds | Line 1 is `compared-by: second-shift frame-compare (v<release>)`. Then one `Compared at <sha>` line per picked checkout or target, with "plus a local stub" where it applies. Then report item 9's Counts block, verbatim. Then the Differences table. The node and state tables stay in the chat. | user-answered | intent |
| D-4 | Comment layout | The Differences table comes first. Below it, one section per distinct crop pair, in report order, headed `<node id> · <width> px[ · <state> #<n>]`. Each section lists the rows the pair backs, then the frame and page images inline. Each pair is attached once. | user-answered | intent |
| D-5 | More than 50 files | The crops go out in several comments of at most 50 files each, in report order. Each comment carries the marker line and `part k of m`. | user-answered | intent |
| D-6 | What each part carries | Part 1 carries the marker line, `part 1 of m`, the SHA line, the Counts block, the whole table and the first pair sections. Part k carries the marker line, `part k of m`, the SHA line and its own pair sections. A pair never splits across parts. | user-answered | intent |
| D-7 | The data check before attaching | The session views each crop it would attach, frame and page alike. It holds back a crop that shows a credential, a token, a real person's name or avatar, a notification banner, or a real person's or customer's data. A Figma collaborator's cursor label or comment pin counts as a real name. A placeholder name in a mock and the `qa-context.md` test data are allowed. The comment's text is not checked. The question names each held-back crop and why. run: `grep -c 'screencapture -R' plugins/design-toolkit/skills/frame-compare/SKILL.md` → 2: both crops are screen-rectangle captures. From: F-15 | user-answered | intent |
| D-8 | Attach failure | This covers a `gh` with no `--attach`, no push access and a failed upload. No further part is posted. The session reports the error's first line, the `gh` version, the parts posted and the crop files' scratchpad paths. gh posts a part when only some of its crops uploaded, prints its URL and exits non-zero. The session deletes that comment by its URL before it stops. run: `curl -s https://raw.githubusercontent.com/cli/cli/v2.100.0/pkg/cmd/pr/shared/commentable.go \| grep -n "uploaded == 0"` → 357: it posts unless zero files uploaded. From: F-8, F-28 | user-answered | intent |
| D-9 | When the operator is asked | After the chat report, on every run where at least one crop row has a crop file the report cites. One `AskUserQuestion` with `yes` and `no` names the PR and says the comment is public. Only an explicit yes posts. A free-text request to post does not replace the question. | user-answered | intent |
| D-10 | Which callers make the offer | Wherever frame-compare runs in a session that can ask. A session that cannot ask, such as an unattended run, posts nothing. | user-answered | intent |
| D-11 | Who wires the offer into review-lead | #1454 does. This ticket edits frame-compare, docs/privacy.md and docs/releasing.md only. #1454's body says its build adds the question to the review dialogs and decides each no-offer case. | user-answered | intent |
| D-12 | Earlier crop comments on a re-run | They are left as they are. A re-run posts a new comment. An earlier comment is not minimized, because its differences may still stand. | user-answered | intent |
| D-13 | How the ticket is proven | Every AC is exempt, because it is skill or doc prose that no test can prove. PM-1 checks the first real post after the merge. | user-answered | intent |
| D-14 | A crop row whose pair has one side missing | The side that exists is attached. The missing side shows, in text, the reason the report gives for that side, or `held back: <reason>`. A held-back crop does not stop the other side. A page crop the report discarded is a missing side. run: `grep -n "say why in the report" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 164: the page side's reason has no named cell. From: F-5 | user-answered | intent |
| D-15 | The PR moved after the report | The comment is posted anyway. Just before the question, the session reads the PR's head again. When it moved, the question and the SHA line add "The PR has moved to <sha> since this comparison." The comment still names the SHA tested. | user-answered | intent |
| D-16 | Source of `<release>` | The content of `<this skill's base directory>/../../.claude-plugin/release`, as shakedown reads its own (shakedown/SKILL.md:375). Without that file, line 1 is `compared-by: second-shift frame-compare`. run: `cat plugins/design-toolkit/.claude-plugin/release` → 19.9.0 | codebase-derived | fact |
| D-17 | How the crops appear inline | gh runs from the scratchpad with `--attach './<file name>'` and no `#` part. The body references each file as `![<alt text>](./<file name>)`, and gh rewrites that reference to the upload. A file the body does not reference is appended at the end. The alt text is `<node id> <width> px[ <state> #<n>] frame` or `page`. run: `gh pr comment --help \| grep -c "reference is rewritten"` → 1. From: F-26 | codebase-derived | fact |
| D-18 | Sentences that say frame-compare posts nothing | frame-compare/SKILL.md lines 3, 10 and 176, and docs/privacy.md:9. Each says instead that the crop comment posts only after a yes. Line 176's "write no file outside the scratchpad" stays. run: `grep -ciE "posts? nothing" plugins/design-toolkit/skills/frame-compare/SKILL.md docs/privacy.md` → 3 and 1 | codebase-derived | fact |
| D-19 | A free-text request not to post | It is honored. The session asks no question and posts nothing, as shakedown does. | user-answered | intent |
| D-20 | docs/releasing.md | Line 12 lists each line stamped from a plugin's `release` file. It names frame-compare's `compared-by:` line too, on the crop comment it posts after a yes. run: `grep -c "verified-by:" docs/releasing.md` → 1: only shakedown's marker is listed. From: F-20 | codebase-derived | fact |
| D-21 | Where a row's state and its pair come from | Report item 7, the Differences table, gains a State column in the chat report itself. It holds `<state> #<n>` for a hover or focus row, `focus #<n>` for an accessibility row, and `—` for a node row, a layout defect included. A row's pair is the crop cells of its Nodes or States row. run: `sed -n 196p plugins/design-toolkit/skills/frame-compare/SKILL.md` → no State column and no crop column. From: F-1, F-2, F-3, F-17, F-25 | user-answered | intent |
| D-22 | Every cited crop is held back | The session asks no question and posts nothing. The chat names each held-back crop and why. A comment without pictures never reaches the PR. | user-answered | intent |
| D-23 | The SHA line when no single head was tested | The SHA line opens with `Code compared at <sha>`, the preflight's step-1 `headRefOid` the code was read at, on every path, and report item 3 names that SHA on every path too. Then it copies the report's SHA facts for each checkout or target: `<target>: SHA not verified`, or both SHAs and no page side kept when the head moved during the run. D-15's moved check compares the re-read head with that code SHA, never with a checkout's or a server's SHA. Changed in build: the review showed a code-only run's comment named no SHA and a checkout at another commit read as a move; no new mechanism unit, one sentence in report item 3 and two in section 7. | user-delegated | intent |
| D-24 | A comment body over GitHub's 65,536-character limit | Parked under OR-2. Owner: the build, using the OR-2 default; the operator may reverse it in review. | deferred | open |

Options weighed:

- D-1: (a) the operator's gh, with the bot probe moved to #1489 — matches every other interactive post, nothing new built; (b) the operator's gh, and the build probes the bot on a throwaway PR — needs bot credentials and adds an outward write; (c) post through the bot — departs from review-lead's never-gh-bot rule and rests on the unprobed right. The operator chose (a) because it matches every other interactive post.
- D-2: (a) only rows with a finding — small comment, each picture backs something to act on; (b) every pair written — often 100+ files, noisy thread; (c) the operator picks rows each run — free-text row ids every run. The operator chose (a) because it is the ticket's aim, "so the author sees the difference".
- D-3: (a) marker, SHA, Counts and the Differences table — mirrors shakedown, node and state tables stay in the chat; (b) the whole chat report — long, with preflight internals; (c) crops only with alt text — the author maps pictures to findings alone. The operator chose (a) because it mirrors shakedown's comment and puts each finding beside its picture.
- D-4: (a) the table, then one section per pair — each pair shown once beside its rows; (b) crop columns in the table — 10 columns, hard to read; (c) one section per finding, no table — a pair repeated per property. The operator chose (a) because each pair is shown once, next to the rows it backs.
- D-5: (a) several comments of 50 files — nothing dropped, more comments; (b) one comment with the first 50 files, labeled "No new mechanism" — loses the pictures past 25 findings; (c) ask the operator to narrow — an extra round on big runs. The operator chose (a) because nothing is dropped and each comment stays readable.
- D-6: (a) part 1 holds the table, later parts their own sections — each part reads on its own; (b) every part repeats the table — the table is posted m times; (c) each part has its own rows — the picture splits across comments. The operator chose (a) because the table is not posted twice.
- D-7: (a) the session views both crops of each pair — one more image read per pair; (b) both crops and the text — a little more work; (c) keep page crops only — a frame crop with a name label goes out unchecked. The operator chose (a) on the second asking, after the fan-out showed both crops are screen captures. The first answer was page crops only. On the probe's question whose names count: (a) real people only — placeholders and test users allowed, the session judges; (b) any name or avatar — most user-facing crops never post. The operator chose (a) because the risk is a real person's identity.
- D-8: (a) delete the partly posted comment, then stop — restores the earlier choice; (b) edit it to name the missing crops — the uploaded crops stay; (c) leave it, labeled "No new mechanism" — broken image links stay. The operator chose (a) on the second asking, because it restores the first answer: stop, report and keep the files.
- D-9: (a) ask every run, after the report — the yes comes after the crops exist and were checked; (b) a request in the invocation is the yes — the yes comes before anyone saw the crops. The operator chose (a) because the ticket says "a yes each time".
- D-10: (a) wherever the skill can ask — one rule in one place, the lane posts nothing; (b) the standalone skill only — a reviewed PR gets crops only from a separate run. The operator chose (a) because it is one rule in one place.
- D-11: (a) #1454 wires it — the review-lead edit has nothing to call until #1454 lands; (b) this ticket edits review-lead too — dead text until #1454. The operator chose (a) because review-lead does not load frame-compare yet.
- D-12: (a) minimize earlier comments as OUTDATED — one more write, a clean thread; (b) leave them, labeled "No new mechanism" — old crops stay beside new ones. The operator chose (b) because an earlier comment's differences may not have been addressed.
- D-13: (a) exempt, plus a post-merge check — matches the two earlier slices, PM-1 reaches the real upload; (b) exempt with no post-merge check — a broken attach shows only when used; (c) a helper script with a selftest — proves the split, not the upload. The operator chose (a) because the attach right is the one thing no offline test reaches.
- D-14: (a) attach the side there is and name the missing side's reason; (b) only complete pairs — the frame crop is lost to the author; (c) a held-back crop drops the pair. The operator chose (a) because the author still sees what exists and the gap is named.
- D-15: (a) post and name the move — mirrors review-lead, the crops stay true for their SHA; (b) post nothing for a stale comparison — a one-line push throws away a long run. The operator chose (a) because it mirrors review-lead's moved-on line.
- D-19: (a) honored, with no question and no post — matches shakedown; (b) ask anyway — overrides an answer already given. The operator chose (a) because a "no" given up front cannot leak anything.
- D-22: (a) no question and nothing posted — no picture-less comment reaches the PR; (b) ask and post the text-only comment — findings without the evidence. The operator chose (a) because D-8 already rules out a comment with no pictures.
- D-21: (a) report item 7 gains the State column — the chat and the comment agree; (b) joined at post time — a guess when two controls differ on one property; (c) sections follow the Nodes and States tables — state rows cannot be told apart. The operator chose (a) because each row then names its own pair.
- D-23: (a) the OR-1 default as written, no new mechanism — the SHA line copies report item 3 (`plugins/design-toolkit/skills/frame-compare/SKILL.md:180`), so a code-only run names no SHA and a checkout at another commit reads as a move; (b) the code SHA, step 1's `headRefOid`, in report item 3 and first on the SHA line, and the moved check against it — every path names the SHA the code was compared at, and a move means only the PR's head moved; the build chose (b) because it is the only option under which AC-9 holds on every path.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The SHA line when a target is `SHA not verified` or the head moved during the run | reversible-default-and-flag |
| OR-2 | A comment body over GitHub's 65,536-character limit | reversible-default-and-flag |

- OR-1 default: the SHA line copies the report's SHA facts for each checkout or target. A `SHA not verified` target reads `<target>: SHA not verified`. A head that moved during the run gives both SHAs and says no page side was kept. D-15's moved check compares with the last SHA the report names. Chosen by intake, on a non-blocking probe guess-point. Reversing it is one template sentence.
- OR-2 default: the session measures each part's body before any upload. A body over 65,536 characters stops the run before posting, by D-8's failure path. Chosen by intake, on a non-blocking probe guess-point. Reversing it is one sentence.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: exempt — skill prose; no test can prove it; PM-1 checks the first real post (D-13)
AC-2: exempt — skill prose; no test can prove it; PM-1 checks the first real post (D-13)
AC-3: exempt — skill prose; no test can prove it; PM-1 checks the first real post (D-13)
AC-4: exempt — skill prose; no test can prove it (D-13)
AC-5: exempt — skill prose; no test can prove it (D-13)
AC-6: exempt — skill prose; no test can prove it (D-13)
AC-7: exempt — skill prose; no test can prove it (D-13)
AC-8: exempt — skill prose; no test can prove it (D-13)
AC-9: exempt — skill prose; no test can prove it (D-13)
AC-10: exempt — doc and skill prose; no test can prove it (D-13)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The yes-or-no post question | decided (D-9) |
| S-2 | The question's held-back crops and moved-PR line | decided (D-7) |
| S-3 | The posted crop comment | decided (D-4) |
| S-4 | A comment split into parts | decided (D-6) |
| S-5 | A pair with one side missing | decided (D-14) |
| S-6 | The session's message after a failed attach | decided (D-8) |
| S-14 | Every cited crop held back | decided (D-22) |
| S-15 | SHA line for an unverified or moved head | decided (D-23) |
| S-7 | The chat report's Differences table with its State column | decided (D-21) |
| S-8 | The skill description and the posts-nothing sentences | decided (D-18) |
| S-9 | docs/privacy.md frame-compare sentence | decided (D-18) |
| S-10 | docs/releasing.md release-stamp list | decided (D-20) |
| S-11 | The marker line `compared-by:` | decided (D-3) |
| S-12 | review-lead and manual review post dialogs | out-of-scope — #1454 wires the question into them (D-11). |
| S-13 | A post from the unattended lane | out-of-scope — an unattended run cannot ask, so it posts nothing (D-10). |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: interviewed (feature) on the thin ticket. #1455's body was replaced with the assembled body on the operator's yes, then amended with the late answers. spec-reviewer: 2 blockers on the first pass, clean after one loop. The implementability probe found every AC covered and raised 4 guess-points: 2 answered by the operator (D-7, D-22), 2 declared as OR-1 and OR-2.

Split: ran once, when the register passed 10 rows: not split. codebase-explorer found one capability in design-toolkit plus two docs. The register later grew to 21 rows of comment format, and Split does not run twice.

Explore: done. Read frame-compare SKILL.md sections 4 to 6, shakedown section 7, review-lead's offer, pr-preflight, docs/privacy.md, docs/releasing.md and gh's `--attach` help and v2.100 source.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 was set in the Requirements interview.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: report-to-comment-derivability opus 6 · gh-attach-contract opus 6 · disclosure-surface opus 6 · sibling-and-caller-contract opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 3 (D-7, D-8, D-21)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | report-to-comment-derivability | The Differences table has no crop or State column, so a row's pair needs an undefined join (`SKILL.md:196`). | new | became D-21 |
| F-2 | report-to-comment-derivability | No Differences field marks a state row; `<state> #<n>` lives only in the States table (`SKILL.md:193`). | new | became D-21 |
| F-3 | report-to-comment-derivability | A layout defect or accessibility row has no stated pair (`SKILL.md:128`, `:134`). | new | became D-21 |
| F-4 | report-to-comment-derivability | A row can carry two widths, and the crop name holds one (`SKILL.md:116`, `:160`). | not material | not material — the crop name holds the rendered width (`SKILL.md:160`) |
| F-5 | report-to-comment-derivability | A missing page crop's reason goes "in the report", in no named cell (`SKILL.md:164`). | new | became D-14 |
| F-6 | report-to-comment-derivability | The release file, Head item and Counts block exist as comment sources (`SKILL.md:180`, `:201`). | already-had | already had — D-16 |
| F-7 | gh-attach-contract | gh matches a body reference to an attach path by absolute path (`internal/attachments/references.go`). | already-had | already had — D-17 |
| F-8 | gh-attach-contract | A partial upload still posts the comment with broken references and exits 1 (`commentable.go:357`). | already-had | became D-8 |
| F-9 | gh-attach-contract | The 50-file and per-file checks run before any upload (`internal/attachments/flags.go`). | already-had | already had — D-8 |
| F-10 | gh-attach-contract | A body path with `:` might parse as a URL scheme (`references.go` isRemoteDestination). | not material | not used — did not hold: the `./` prefix keeps it a path |
| F-11 | gh-attach-contract | gh refuses an attach without write access, on GHES and for some token types (`client.go`). | not material | not material — refusals precede upload; D-8 covers them |
| F-12 | gh-attach-contract | `--attach` first shipped in gh v2.99.0 (release notes). | already-had | already had — D-8 |
| F-13 | disclosure-surface | Four sentences say frame-compare posts nothing (`SKILL.md:3`, `:10`, `:176`, `privacy.md:9`). | already-had | already had — D-18 |
| F-14 | disclosure-surface | No other disclosure says frame-compare does not post (`docs/privacy.md:8`). | not material | not material — nothing else to change |
| F-15 | disclosure-surface | A frame crop is a screen capture and can hold name labels or banners (`SKILL.md:162`). | already-had | became D-7 |
| F-16 | disclosure-surface | The posted table text is not screened for personal data (`SKILL.md:192-195`). | not material | not used — the operator left the text unchecked (D-7) |
| F-17 | disclosure-surface | Picking files to attach needs a join the report lacks (`SKILL.md:184`, `:190`). | new | became D-21 |
| F-18 | disclosure-surface | A reference that matches no attached file is appended silently (`gh pr comment --help`). | already-had | already had — D-17 |
| F-19 | sibling-and-caller-contract | Shakedown skips its question on a prior ask; the ticket does not (`shakedown/SKILL.md:369`). | already-had | already had — D-19 |
| F-20 | sibling-and-caller-contract | docs/releasing.md:12 lists release-stamped marker lines and names only shakedown's. | new | became D-20 |
| F-21 | sibling-and-caller-contract | No caller loads frame-compare, and run.sh disallows AskUserQuestion (`run.sh:438`). | already-had | already had — D-10 |
| F-22 | sibling-and-caller-contract | Shakedown's guard lets a `gh pr comment --attach` through (`shakedown-guard.sh:117`). | not material | not material — frame-compare starts no shakedown hooks (`SKILL.md:31`) |
| F-23 | sibling-and-caller-contract | A later shakedown reads the crop comment as a lead and skips images (`shakedown/SKILL.md:158`). | not material | not material — shakedown's rule 5 stays as is |
| F-24 | sibling-and-caller-contract | The head re-read has no script, unlike review-lead's check (`review-lead/SKILL.md:518`). | not material | not material — `gh pr view --json headRefOid` is enough |
| F-25 | premortem | A state finding's pair would be guessed, showing another control's crop (`SKILL.md:184-199`). | new | became D-21 |
| F-26 | premortem | The template's image path and step 4's `./` name disagree (ticket body). | new | became D-17 |
| F-27 | premortem | gh resolves a PR URL from the scratchpad, outside a git repo (`gh pr view`). | already-had | already had — D-17 |
| F-28 | premortem | gh's help says nothing on partial upload failure (`gh pr comment --help`). | already-had | became D-8 |
| F-29 | premortem | "posts nothing" sits only at the four scoped lines (grep). | already-had | already had — D-18 |
| F-30 | premortem | A shared dev and staging database can put real data in page crops (`SKILL.md:51`). | not material | not material — D-7's check holds such a crop back |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Who posts the crop comment | The operator's own gh login. The bot probe moves to #1489 and #1467. |
    | D-2 | Which crop pairs go on the PR | Only crop rows: difference, judgment, layout defect, accessibility, question for the designer. |
    | D-3 | Comment body content | Marker line `compared-by: second-shift frame-compare (v<release>)`, a Compared-at SHA line, the Counts block, the Differences table. |
    | D-4 | Comment layout | Differences table with a State column, then one section per distinct crop pair, images inline via `![alt](./file)`. Each pair attached once. |
    | D-5 | More than 50 files | Several comments of at most 50 files, in report order, with `part n of m`. |
    | D-6 | What each part carries | Part 1 the table and first sections. Part k its own sections. No pair splits across parts. |
    | D-7 | Data check before attaching | The session views each page crop and holds back any with a credential, token or real person's or customer's data. Frame crops unchecked. |
    | D-8 | Attach failure | Post no further part. Report error first line, gh version, parts posted, crop paths. |
    | D-9 | When the operator is asked | Every run after the report when a cited crop exists. A free-text request to post does not replace the question. |
    | D-10 | Which callers make the offer | Wherever the skill runs in a session that can ask. An unattended run posts nothing. |
    | D-11 | Who wires review-lead's dialog | #1454. This ticket edits frame-compare and docs/privacy.md only. |
    | D-12 | Earlier crop comments on a re-run | Left as they are. |
    | D-13 | How the ticket is proven | ACs exempt as skill prose. PM-1 checks the first real post. |
    | D-14 | A pair with one side missing | Attach the side that exists. The missing side shows its reason. A held-back page crop keeps its frame crop. |
    | D-15 | PR moved after the report | Post. The question and the SHA line name the move. |
    | D-16 | `<release>` source | `plugins/design-toolkit/.claude-plugin/release`, as shakedown reads its own (shakedown/SKILL.md:375). |
    | D-17 | Inline image mechanics | gh rewrites a body reference that names the attached path; run from the scratchpad with `./<file>`; no `#alt` on `--attach`. |
    | D-18 | Files that change | frame-compare/SKILL.md lines 3, 10, 176 and a new offer in section 6; docs/privacy.md:9. |
    | D-19 | A free-text request not to post | Open: not yet asked. Proposed: honored, no question and no post, as shakedown/SKILL.md:369. |

    Facts held: gh 2.100 local, `--attach` since 2.99 (GitHub changelog 2026-09-01), push access needed, 50 files per command, 10 MB per image. Crop files `<node id>-<width>[-<state>-<n>]-{frame,page}.png` (frame-compare/SKILL.md:160). Moved head during the run keeps no page-side result (SKILL.md:94). review-lead offer and no-offer cases (review-lead/SKILL.md:501-529). Shakedown hard rule 5 (shakedown/SKILL.md:47) unchanged. Knowledge source: none declared.

</details>
