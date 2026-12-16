# Decision record — #1454 review-lead runs the frame comparison in its own pass when the ticket or PR links frames

Receipt: v6

## Summary

When a ticket or a PR links Figma frames, the reviewing session runs `frame-compare` itself and turns its results into findings. This covers `review-lead` and the manual `/dev-pipeline:review`. The skill gains one section that every review follows. A posted review carries each frame finding as an inline comment with a Figma picture and a page picture. `post-pending-review.sh` gains `--crops <dir>` for this. It also adds to a pending review that is already on the PR, where it refuses today.

Open regions: OR-1, a bare node id in a record row (default: the review resolves it and passes the frame URL). OR-2, the other pictures after one failed upload (default: each file is tried once). OR-3, the manual review's question when it cannot post pictures (now decided by D-32: it is asked, and only an unusable script stops it). OR-4, a report with pictures posted without `--crops` (default: a text in place of each picture). OR-5, a comment that cannot be added to an existing pending review (default: the finding goes into the added text).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `ticket-sourced` = the operator decided in a linked ticket comment.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who runs the comparison | The reviewing session itself, as a step of its own pass. It is never a dispatched seat. The operator's comment says so: https://github.com/manoldonev/second-shift/issues/1366#issuecomment-7629110167 | ticket-sourced | intent |
| D-2 | Which results become findings | A difference, a layout defect and an accessibility result. Every other result is only counted in `## Notes`, such as a judgment or a question for the designer. Departs from the ticket's results-to-verdict rule: the original said "Only a difference becomes a finding." | user-answered | intent |
| D-3 | Tag of a frame finding | Always `[blocker]`. The session does not judge the kind of each difference, and no frame finding is lost in a later round. | user-answered | intent |
| D-4 | A difference on a part that the PR did not change | It is counted in `## Notes`, and the chat report lists it. A finding needs a node whose code the diff changes, or something the ticket asks for that is missing. | user-answered | intent |
| D-5 | Who can accept a difference | The skill's rule stays as it is. A choice that the PR body states counts, and so does a comment or a record row of the designer or the operator. run: `grep -c "or a choice the PR body states" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1. From: F-27 | user-answered | intent |
| D-6 | What one finding is | One cause in the code, on the line that causes it. It gives the Figma value and the actual value. It names every node and width it affects. It names one crop pair, from the width where the difference is clearest. | user-answered | intent |
| D-7 | Where a missing comparison is said | `review-lead` uses the `Not reviewed:` line of `## Summary`, also for one whole frame. The manual and the lane review use the design-frames topic of `## Notes`. The caller's own reason stands where it has one. Departs from the ticket's results-to-verdict rule: the original put the "not reviewed" line in `## Notes` for every caller. | user-answered | intent |
| D-8 | Where the per-frame list goes | In the chat only. `## Notes` gets one line with totals over all widths, also when nothing differs, and the grouped "not compared" reasons. Each caller's step says that this topic stays although it changed no finding, as review-lead's Step 2b does for the seat line. The shared `verdict-style` block is not edited. run: `bash scripts/check-lockstep-pairs.sh` → verdict-style agrees in three files, run.sh included. From: F-23. Departs from the ticket's requirement 2: the original said "The comparison's per-frame list and findings are part of the review output." | user-answered | intent |
| D-9 | What starts the comparison | Any Figma frame link in the ticket, its comments, the PR body or the record, in both reviews. A record that says `Design: none` stops it, and `## Notes` gives that reason. The manual review no longer needs `RS-n` rows for the comparison. Its seat dispatch and render step still do. Departs from the ticket's requirement 1: the original had no exception for `Design: none`. | user-answered | intent |
| D-10 | Blind order in the manual review | Step 7 compares from the ticket, its comments and the record. It reads no PR body and no PR comment. Step 8 reads them as today. Then it marks accepted differences and compares each frame that only the PR links. | user-answered | intent |
| D-11 | An `RS-n` screen not compared on the running page, manual review | The session compares the rendered screen with its frame, as step 7 says today. The cases are code only, a View seat, the Figma call limit and the `claude-design` provider. | user-answered | intent |
| D-12 | How the pictures reach the PR | Each frame finding on a changed line is its own inline comment in the pending review. It holds the Figma crop and the page crop. They are uploaded only after the operator's yes. Departs from the ticket's crop question: the original put the single crop comment's question into the post dialogs. | user-answered | intent |
| D-13 | The single crop comment and the skill's section 7 | Outside a review only. When a review loads the skill, section 7's question is not asked and the skill posts nothing itself. Its data check still runs on each crop that a finding names. A review that cannot ask posts no picture. | user-answered | intent |
| D-14 | Pictures when `review-lead` makes no offer | Nothing is uploaded or posted. The session names the folder that holds the crops. This covers a void round, an unchecked format, no open PR, a headless session, a failed `--check` and `Do not post`. A pending review that already exists is not such a case: D-35 covers it. | user-answered | intent |
| D-15 | Interface of `post-pending-review.sh` | It gains `--crops <dir>` and `--skip <ids>`, accepts the manual review's report, and adds to an existing pending review. Inputs: `--crops <dir>` (optional), `--skip <ids>` (optional, finding ids separated by commas), and `--check`, `--repo`, `--worktree`, `<pr>` and `<report>` as today. A finding names its files on a continuation line as `![<alt>](./<file name>)`. Line 3 or 4 of the report is `reviewed-by: second-shift review-lead…` or `reviewed-by: second-shift review…`. Outputs: the new or extended pending review, with each named file's uploaded link, in the inline comment or in the text for a finding that is not inline. The attribution line names the report's own tool. With `--crops`, one more line gives the pictures uploaded and not uploaded. With `--check`, one line for each comment of an existing pending review, with its path, its line and its text. Without `--crops`, or with `--check`, nothing is uploaded. Errors: 0 when the review is posted or extended, a failed upload included. 1 when a check or the post fails, and no upload happens before every check passed. 2 on a usage error, a `--crops` value that is not a readable directory and a `--skip` id that the report lacks included, or a report without its head lines. | user-answered | intent |
| D-16 | A picture that cannot be posted | The review is still posted. The finding keeps both values and says in text why the picture is missing. This covers a failed upload, a file that is not there and a crop that the data check held back. | user-answered | intent |
| D-17 | The manual review's inline comments | Its last step is one question. On a yes, the frame findings go into a pending review under the operator's own `gh` login, with their pictures. The report for the script holds the frame findings only, with the ids they have in the verdict. The verdict itself names no local picture file. Departs from the ticket's crop question: the original named a post dialog that the manual review does not have. | user-answered | intent |
| D-18 | `review-lead` on a commit that is not the head of an open PR | No comparison. The `Not reviewed:` line says that the reviewed commit is not the head of an open PR. | user-answered | intent |
| D-19 | Later rounds | Each review keeps its own rule. `review-lead` compares the screens that the fix commits touch and those with earlier frame findings. The manual review compares all of them. | user-answered | intent |
| D-20 | When `review-lead` runs the comparison | Right after the plain review starts in the background, before the lead pass and the fan-out. The browser question then comes in the first minutes. run: `grep -c "ask the operator once which one is in front of them" plugins/design-toolkit/skills/frame-compare/SKILL.md` → 1. From: F-1, F-4 | user-answered | intent |
| D-21 | What the offer says | `review-lead`'s offer and the manual review's question give the number of pictures a yes uploads, and say that an uploaded picture cannot be deleted. They name each held-back crop with its reason, and say when a yes adds to an existing pending review. This follows the skill's own question. cited (convention): plugins/design-toolkit/skills/frame-compare/SKILL.md:220 | codebase-derived | fact |
| D-22 | The upload call | One `gh api` POST per file to the address that `gh pr comment --attach` itself calls. It returns JSON with `url`. The repository id is the numeric one of the PR's repo. GitHub does not document the address, so D-16 covers a change. run: `gh api --method POST "https://uploads.github.com/user-attachments/assets?name=blank-test.png&content_type=image%2Fpng&repository_id=<id>" -H 'Content-Type: application/octet-stream' --input blank-test.png` → rc=0, a JSON object whose `url` starts `https://github.com/user-attachments/assets/` | codebase-derived | fact |
| D-23 | The text form of a frame finding | `- [blocker] B<n> [Design fidelity] path:line — <defect>`. The node id and the width come after the dash. The post drops all text before the first dash, and an instance id such as `I12:34;56:78` before the site is read as the site. run: `grep -n "index(t, DASH)" plugins/review-toolkit/scripts/post-pending-review.sh` → 160. From: F-11 | codebase-derived | fact |
| D-24 | `design-toolkit` absent, or too old to have `frame-compare` | `review-lead` still looks for frame links itself, and the `Not reviewed:` line names what is missing. An armed record with a dark fidelity seat stays a void round. run: `grep -c "design-toolkit is not installed" plugins/review-toolkit/skills/review-lead/SKILL.md` → 1. From: F-19 | codebase-derived | fact |
| D-25 | Docs that the change makes wrong | docs/namespaces.md:9, docs/privacy.md:9, the consumer template SECOND-SHIFT.md:32 and figma-faithful-reviewer.md:41. run: `grep -c "qualified agent names only" docs/namespaces.md` → 1, and `grep -c "The only reader that can catch that" plugins/design-toolkit/agents/figma-faithful-reviewer.md` → 1. From: F-24 | codebase-derived | fact |
| D-26 | Which criteria get a test | Each script criterion gets a case in `post-pending-review-selftest.sh` that fails without the change: AC-6, AC-7, AC-8, AC-13 and AC-14. The cases (p8) and (p18) expect a refusal today, and D-35 changes them. The other criteria are skill and doc text, and they are exempt. | user-answered | intent |
| D-27 | The check after the merge | PM-1: one real `review-lead` round on a PR with frame links. Its frame findings are inline comments whose two pictures render. The manual review has no check of its own. | user-answered | intent |
| D-28 | One ticket or two | One. The pictures and the comparison ship together. | user-answered | intent |
| D-29 | Build order with #1519 | This ticket builds first. #1519 edits the same skill file, and its build keeps the new section. | user-answered | intent |
| D-30 | A bare node id in a record row | Parked under OR-1. Owner: the build, using the default. The operator may reverse it in review. From: F-22 | deferred | open |
| D-31 | The other pictures after one failed upload | Parked under OR-2. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |
| D-32 | The manual review's question with no picture to post, or no review-toolkit | With no picture to post, the question is still asked, and the findings are posted as text. This covers a comparison of the code only, and crops that the data check held back. The script then runs without `--crops` when no finding names a crop file. When the script is absent, too old or refuses the report, nothing can be posted: the session asks nothing, says why in one chat line and names the crops folder. Changed in build: AC-11 asks the question with no exception for a finding without a picture, and the default of OR-3 made one. | user-delegated | intent |
| D-33 | `review-lead` compared the code only and never saw the page | The `Not reviewed:` line says that the page was not checked against the frames, only the code, and why. The findings from the code count. An approve stays possible. | user-answered | intent |
| D-34 | The manual review's question when no commit status was posted | It is asked whenever a verdict was posted. The head may have moved, or the status script may have failed. | user-answered | intent |
| D-35 | A pending review of the operator's that is already on the PR | Both reviews add to it. Nothing is refused, submitted or deleted. run: `gh api graphql -f query='{ __type(name: "AddPullRequestReviewThreadInput") { inputFields { name } } }'` → `pullRequestReviewId`, `path`, `line`, `side` and `body` are there, and `updatePullRequestReview` takes the review's `body` | user-answered | intent |
| D-36 | The report's text when it is added to a pending review | A `review-lead` report goes below the operator's text, after a separator line: the attribution line, the Summary, the Notes and each finding that is not inline. The operator's text stays first and unchanged. A manual review's report adds inline comments only, because its verdict is on the PR. | user-answered | intent |
| D-37 | A finding that the pending review already states | It is not added, and no picture is uploaded for it. The session reads the pending comments from `--check` and decides which findings state the same problem on that line. It passes their ids with `--skip` and names them in the chat. A skipped blocker keeps its one pointer line in the added text. | user-answered | intent |
| D-38 | The blind order and the PR preflight | Step 7 also keeps the PR body out of the preflight. The preflight's step 1 requests `body`, and uses it to find a sibling PR. The new section says that a caller that may not read the body yet leaves out `body` and the sibling search until it may. run: `grep -c "changedFiles,body" plugins/review-toolkit/skills/pr-preflight/SKILL.md` → 1 | codebase-derived | fact |
| D-39 | How the manual review finds the script | By a search that works in the repo and in the versioned plugin cache, as intake finds a review-toolkit file. A fixed relative path does not work in the cache. cited (convention): plugins/intake-toolkit/skills/intake/split.md:138 | codebase-derived | fact |
| D-40 | What a toolkit file calls the manual review | Plain words, such as "the pipeline's manual review". CI refuses the `dev-pipeline:` token in the four toolkits. run: `grep -c "a toolkit references the dev-pipeline: namespace" .github/workflows/ci.yml` → 1 | codebase-derived | fact |
| D-41 | A report that names pictures, posted without `--crops` | Parked under OR-4. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |
| D-42 | A comment that cannot be added to an existing pending review | Parked under OR-5. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |
| D-43 | The pending review is submitted or deleted after the check | With `--skip` and no pending review, the script refuses with exit 1 and writes nothing, so no skipped finding is lost. It reads the pending review again just before it adds the text. When the review is no longer pending, the text is not added, the exit code is 1 and the output names the comments that were added. Added in build: no row says what `--skip` or the text does when the review is gone. | user-delegated | intent |
| D-44 | Which files a post uploads, and what the text in place of a picture holds | Only `.png` files, the one type `frame-compare` writes. A finding that names another type gets the reason as text. The text in place of a picture starts with its alt text, so the reader knows which side is missing. Added in build: the ticket says "picture file" and names no type, and the upload call needs one. | user-delegated | intent |
| D-45 | What the manual review says when a yes adds nothing to a pending review | `--check` names the findings of a manual review's report that would get no comment in the pending review, with the reason. It says `adds nothing to it` when none would get one. The question repeats that, gives the pictures that a yes does upload, and says that the operator can submit or delete the pending review first. After a post, the script says `nothing was added` when no comment was added, and the exit code stays 0. Added in build: D-42 sends those findings to the output, and no row says what the question and the success line say then. | user-delegated | intent |

Options weighed:

- D-2: (a) difference, layout defect and accessibility — measured on the page, changes the ticket's sentence and sets the lane's rule; (b) all five results — a guess makes the verdict needs-work; (c) only a difference — a review can approve clipped content. The operator chose (a) because those three are measured and a judgment is a best guess.
- D-3: (a) always `[blocker]` — one rule, a small gap error has the same tag as a crash; (b) by the kind of difference — the session judges each one, a late note does not gate; (c) always `[note]` — a missing state reads as a convention problem. The operator chose (a) because a design-fidelity finding already gates on any line.
- D-4: (a) count it in Notes — the session judges which side a node is on; (b) every difference is a finding — the author answers for code they never touched; (c) compare only changed nodes — an element the PR forgot can be skipped without a trace. The operator chose (a) because it keeps the two existing rules.
- D-5: (a) not the PR body alone — an author's claim stays a finding, some extra findings to close; (b) the PR body counts too, labeled "No new mechanism" — the author can clear their own mistake, which then shows only as a number. The operator chose (b), against the recommendation, and gave no reason.
- D-6: (a) one per cause in the code — one comment per fix, the other widths have no picture; (b) one per node and width — one token can give four or more comments on a line; (c) one per cause with all pairs — long comments and more uploads. The operator chose (a) because the author gets one comment per fix.
- D-7: (a) Summary in `review-lead`, Notes in the other two — one home for gaps; (b) Notes in all three — against #1366, easy to miss; (c) both places — the same fact twice. The operator chose (a) because #1366 asks for it.
- D-8: (a) list in the chat, totals in Notes — the PR author sees totals only; (b) one line per frame in Notes — many frames pass the word limit and the check refuses the report; (c) change the word limit — a checker change that the epic rules out. The operator chose (a) because it fits the limit.
- D-9: (a) any link, unless `Design: none` — the manual review compares more PRs than the lane; (b) any link, always — overrides a recorded decision; (c) `RS-n` rows only in the manual review, labeled "No new mechanism" — loses lane PRs whose ticket links a frame but whose record has no rows. The operator chose (a) because it follows requirement 1 and respects a recorded decision.
- D-10: (a) compare first, read later — two short steps more; (b) compare inside step 8 — the author's account is known before the screens are seen; (c) let step 7 read them — breaks the blind order. The operator chose (a) because it keeps the blind order.
- D-11: (a) keep today's comparison, labeled "No new mechanism" — two ways to compare in one step; (b) only a line in Notes — nobody compares the rendered pictures; (c) no approve without it — a new gate, which the epic rules out. The operator chose (a) because the screens are rendered anyway.
- D-12: (a) upload, then inline — stays private until the review is submitted, the upload address is not documented; (b) reuse #1455's uploads — the public comment stays and comes first; (c) text only, labeled "No new mechanism" — the author matches pictures to findings by hand. The operator chose (a) after asking for one inline comment per discrepancy.
- D-13: (a) only outside a review — two ways to post pictures exist; (b) inline everywhere — replaces #1455's comment, a ticket of its own; (c) keep both in a review — each pair can appear twice. The operator chose (a) because a run on its own has no review to put inline comments in.
- D-14: (a) pictures stay local — the review is run again to post them; (b) offer the single public comment then — the unwanted comment appears in exactly these cases. The operator chose (a) on the second asking. The first answer, to keep the offers separate, was about the single comment.
- D-15: (a) a `--crops <dir>` option — tested without a network; (b) the session uploads, labeled "No new mechanism" — no test covers the upload, and a picture can be skipped or mixed up. The operator chose (a) because a selftest covers it.
- D-16: (a) post as text and say why — some comments have pictures and some do not; (b) post nothing — with no write access a review with frame findings can never be posted. The operator chose (a) because #1366 asks for it.
- D-17: (a) inline, in a pending review — the finding's text is in the verdict and again inline; (b) the single comment there, labeled "No new mechanism" — the two reviews look different; (c) text in the verdict only — no pictures on a lane PR. The operator chose (a) because it looks the same as `review-lead`. The place was its own question: (a) last, after the status — the operator must still be there; (b) before the verdict — the verdict waits; (c) no question — the comparison runs twice. The operator chose (a) because the verdict does not depend on the pictures.
- D-18: (a) do not compare and say why — push and review again to get it; (b) compare the PR head anyway — a finding can be about code already fixed locally; (c) compare the local commit — a new input mode in the skill. The operator chose (a) because no finding is then about other code.
- D-19: (a) each review keeps its rule, labeled "No new mechanism" — the two differ; (b) always everything — the browser is busy for the full run each round; (c) only what changed, in both — a shared style can break a screen nobody compares again. The operator chose (a) because it adds no rule.
- D-20: (a) right after the start — the browser is busy early; (b) after the other reviewers — the question comes in the middle of a long run. The operator chose (a) because they are still there in the first minutes.
- D-26: (a) test the script and exempt the text — only a real run shows whether the text works; (b) add a wording check — against the repo's testing rules. The operator chose (a) because the three sibling tickets did the same.
- D-27: (a) one real `review-lead` run — a fault in the manual review shows up later; (b) both reviews — the ticket waits for a lane PR with frames; (c) no check — nobody has seen the pictures render in a pending review. The operator chose (a) because one run proves the new part.
- D-28: (a) one ticket — #1467 and #1489 wait for the picture part too; (b) split off the pictures — a second intake, build and review. The operator chose (a) because the script change is small.
- D-33: (a) name it in the Summary — each review without a running app carries the line; (b) only the count in Notes, labeled "No new mechanism" — the person who merges can miss that nobody saw the page. The operator chose (a) because an unseen page is a gap like the others on that line.
- D-34: (a) ask anyway — some comments can be about code that is already changed; (b) do not ask — a failed status also costs the pictures. The operator chose (a) because the verdict with the same findings is on the PR too.
- D-35: (a) no offer, labeled "No new mechanism" — today's refusal (`plugins/review-toolkit/scripts/post-pending-review.sh:89`), and the review is run again; (b) ask the operator to submit or delete it, then post — one more dialog; (c) append to the pending review — the script learns to add comments and text. The operator chose (c), in their own words, and corrected the earlier claim that they had chosen the refusal.
- D-36: (a) add it below the operator's text — an edit made in the browser at the same moment is lost; (b) inline comments only — a blocker with no line does not reach the PR. The operator chose (a) because nothing is lost.
- D-37: (a) skip what is already there — the session judges "the same problem", and the script needs `--skip`; (b) always add everything — a second run doubles each comment. The operator chose (a) because a second run then adds only what is new.
- D-43: (a) refuse, and leave a submitted review alone — the review is checked again to post it; (b) ignore `--skip` and create a new review — a submitted comment appears twice; (c) keep `--skip` and create a new review — a finding from a deleted review is lost. The build chose (a) because nothing is lost, doubled or edited in public.
- D-44: (a) `.png` only — a hand-made `.jpg` leaves its reason; (b) a list of image types — no caller writes another type. The build chose (a) because it covers the one caller that writes crops.
- D-32: (a) ask also when no finding has a picture — the comments hold text only; (b) ask nothing without a picture — a finding from the code is never offered, against AC-11. The build chose (a) because the script already posts a finding without a picture.
- D-45: (a) `--check` says what a post would add, and the question repeats it — two more output lines; (b) ask nothing when a yes adds nothing — against AC-11, which asks also when the head moved; (c) the session works it out from the diff — no test covers it, and the script can decide otherwise. The build chose (a) because the script already decides which findings get a comment, and a selftest covers it.
- D-29: (a) this ticket first — without Screen Recording permission a review posts text only until #1519 merges; (b) #1519 first — three tickets wait for an open intake; (c) no fixed order, labeled "No new mechanism" — a possible conflict in one long file. The operator chose (a) because #1467 and #1489 wait for this ticket.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | A bare node id in a record row, which `frame-compare` does not resolve | reversible-default-and-flag |
| OR-2 | The other pictures after one upload failed | reversible-default-and-flag |
| OR-3 | The manual review's question when no frame finding has a crop, or the script cannot take the report | reversible-default-and-flag |
| OR-4 | A report that names picture files, posted without `--crops` | reversible-default-and-flag |
| OR-5 | A comment that cannot be added to an existing pending review | reversible-default-and-flag |

- OR-1 default: the review resolves the id by the rule that step 7 of the manual review already states, and passes the frame URL to the skill. The skill takes frame URLs as input. Chosen by intake. Reversing it is one sentence.
- OR-2 default: the script tries each file once, also after another file failed, and never retries. Chosen by intake. Reversing it is one line in the script and one selftest line.
- OR-3 default: the session first runs the script with `--check --crops`. When no finding has a crop, review-toolkit is absent or too old, or that check fails, it asks nothing, says why in one chat line and names the crops folder. The findings are already in the verdict. Chosen by intake. Reversing it is one sentence. The build reversed the part about a finding without a crop: D-32 holds the rule now.
- OR-4 default: the script puts `picture not uploaded` in the place of each picture, so no broken image is posted. Chosen by intake. Reversing it is one line in the script and one selftest line.
- OR-5 default: the script adds the comments first and the text last. A new comment has no commit field, so it lands on the PR's current diff. When the PR has moved on since the review, or GitHub refuses a comment, that finding goes into the added text in full. For a manual review's report, the script prints it instead. The exit code is 1 only when the text cannot be added, and the output names what was added. Chosen by intake. Reversing it is a few lines in the script and one selftest case.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14

AC-1: exempt — skill text; no test can prove it; PM-1 checks a real run (D-26)
AC-2: exempt — skill text; no test can prove it; PM-1 checks a real run (D-26)
AC-3: exempt — skill text; no test can prove it (D-26)
AC-4: exempt — skill text; no test can prove it (D-26)
AC-5: exempt — skill text; no test can prove it (D-26)
AC-6: with `--crops`, each picture file that a finding names is uploaded once, and the posted inline comment or body holds the returned link in place of the file name; `--check` and a run without `--crops` make no upload call
AC-7: when an upload fails or a named file is absent, the review is still created, the finding holds the reason as text, the script prints the uploaded and not-uploaded counts, and it exits 0
AC-8: a report whose line 3 is `reviewed-by: second-shift review (v9)` is accepted and posted, and the body opens with `Reviewed by second-shift review (v9).`
AC-9: exempt — skill text; no test can prove it; PM-1 checks a real run (D-26)
AC-10: exempt — skill text; no test can prove it (D-26)
AC-11: exempt — skill text; no test can prove it (D-26)
AC-12: exempt — doc text; no test can prove it (D-26)
AC-13: with a pending review of the caller's on the PR, each finding on a changed line is added to that review as a new inline comment, the rest of a review-lead report follows the review's own unchanged text, a manual review's report leaves that text alone, and no review is created, submitted or deleted
AC-14: `--check` prints each comment of the pending review with its path, line and text; a finding named in `--skip` is neither added as a comment nor uploaded for

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `post-pending-review.sh`, called by two review skills | contract (D-15) |
| S-2 | A frame finding in the verdict | decided (D-23) |
| S-3 | The inline comment with its two pictures | decided (D-12) |
| S-4 | An inline comment with a missing picture | decided (D-16) |
| S-5 | `review-lead`'s offer dialog | decided (D-21) |
| S-6 | The session's last words when there is no offer | decided (D-14) |
| S-7 | The manual review's question after the status | decided (D-17) |
| S-8 | The design-frames topic in `## Notes` | decided (D-8) |
| S-9 | The `Not reviewed:` line for design fidelity | decided (D-7) |
| S-10 | A PR with frame links and no finding | decided (D-8) |
| S-11 | A record that says `Design: none` | decided (D-9) |
| S-12 | A review before the PR is open | decided (D-18) |
| S-13 | The browser question during `review-lead` | decided (D-20) |
| S-14 | The chat report of `frame-compare` | decided (D-8) |
| S-18 | The pending review that is already there | decided (D-35) |
| S-19 | The report's text below the operator's own | decided (D-36) |
| S-20 | Findings left out as already stated | decided (D-37) |
| S-21 | A review that compared the code only | decided (D-33) |
| S-15 | The four doc texts | decided (D-25) |
| S-16 | The lane review's verdict | out-of-scope — #1467 wires the lane to the new section. |
| S-17 | What a `frame-compare` run on its own posts | out-of-scope — #1519 decides it. |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the written ticket, through spec-reviewer once: needs work, 4 blockers and 8 warnings. The interview resolved them. The body was then rewritten with AC ids on the operator's yes. The implementability probe found 12 criteria covered and raised 6 guess-points: the operator answered 2 (D-33, D-34, D-35), 3 are facts (D-38, D-39, D-40) and 1 is OR-4. The answer on D-35 added AC-13 and AC-14.

Split: ran once, when the register passed 10 rows: not split. codebase-explorer found three skills and two docs. The register then grew by a script change, and the operator kept one ticket (D-28).

Explore: done. Read frame-compare, review-lead, the manual review, post-pending-review.sh and its selftest, verdict-check.sh, the sibling records, and gh's attachment source at v2.107.0.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12. #1519 touches the same skill file and is distinct work (D-29).

Post-merge scan: no AC moved. PM-1 was added in the interview (D-27).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: session-timeline opus 6 · output-grammar-probe opus 6 · crop-question-state-table opus 6 · environment-matrix opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 2 (D-5, D-20)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | session-timeline | review-lead has no step that looks for frame links, and its plain review runs beside steps 6 to 16 (review-lead/SKILL.md:114) | new | became D-20 |
| F-2 | session-timeline | The manual review's step 7 runs before the PR description may be read (review/SKILL.md:39, 213-233) | already-had | already had — D-10 |
| F-3 | session-timeline | frame-compare reads the PR body and comments, which step 7 forbids (frame-compare/SKILL.md:75-76, 145) | already-had | already had — D-10 |
| F-4 | session-timeline | Loading frame-compare puts the browser question in the middle of a review (frame-compare/SKILL.md:67) | new | became D-20 |
| F-5 | session-timeline | review-lead reviews local HEAD, and frame-compare reads the PR head (frame-compare/SKILL.md:88) | already-had | already had — D-18 |
| F-6 | session-timeline | The ticket asks for the per-frame list in the output and also keeps it out of the verdict | already-had | already had — D-8 |
| F-7 | output-grammar-probe | verdict-check.sh has one mode, and review-lead still says "no-record mode" (review-lead/SKILL.md:483) | not material | not material — stale wording that was there before |
| F-8 | output-grammar-probe | verdict-check.sh does not know the frame-compare results, so only skill text keeps one out of Findings | not material | not material — the epic rules out a checker change |
| F-9 | output-grammar-probe | A full counts block uses most of the 150-word limit of Notes (verdict-check.sh:103) | already-had | already had — D-8 |
| F-10 | output-grammar-probe | An approve with a "not reviewed" line in Notes passes the checker | already-had | already had — D-7 |
| F-11 | output-grammar-probe | The post drops a node id and a width that stand before the first dash (post-pending-review.sh:158-160) | new | became D-23 |
| F-12 | output-grammar-probe | verdict-join.sh pairs findings by site, so a frame blocker can absorb an unrelated blind blocker within 3 lines | not material | not material — existing join rule, out of scope, reported to the operator |
| F-13 | crop-question-state-table | The manual review has no post dialog | already-had | already had — D-17 |
| F-14 | crop-question-state-table | review-lead's text says nothing about crops in its no-offer cases (review-lead/SKILL.md:506-556) | already-had | already had — D-14 |
| F-15 | crop-question-state-table | In the manual review the crop question would come before the verdict exists | already-had | already had — D-17 |
| F-16 | crop-question-state-table | No script hides or counts an earlier crop comment (minimize-verdicts.sh:41-47) | not material | not material — a review posts no crop comment |
| F-17 | crop-question-state-table | A pending review of the operator blocks the next offer (post-pending-review.sh:89) | already-had | already had — D-35 |
| F-18 | crop-question-state-table | Twelve crop cells are silent or contradict each other across the two reviews | already-had | already had — D-14 |
| F-19 | environment-matrix | No "not reviewed" wording exists for an absent design-toolkit with a frame link (review-lead/SKILL.md:697-699) | new | became D-24 |
| F-20 | environment-matrix | Under claude-design, frame-compare compares nothing, so the manual step would lose its comparison (frame-compare/SKILL.md:57-63) | already-had | already had — D-11 |
| F-21 | environment-matrix | frame-compare at step 7 reads sources that the review forbids until step 8 | already-had | already had — D-10 |
| F-22 | environment-matrix | The manual review accepts a bare node id and a branch link, and frame-compare states no rule for them (review/SKILL.md:224-231) | new | became D-30 |
| F-23 | environment-matrix | The shared style block drops a Notes topic that changed no finding (review-lead/SKILL.md:795) | new | became D-8 |
| F-24 | environment-matrix | Four shipped texts say that only the pipeline review compares frames, or that frame-compare is chat only | new | became D-25 |
| F-25 | premortem | A review approves clipped content, because a layout defect is not a "difference" (frame-compare/SKILL.md:144-150) | already-had | already had — D-2 |
| F-26 | premortem | A PR is approved although no frame was compared, and the line is easy to miss | already-had | already had — D-7 |
| F-27 | premortem | An author's claim in the PR body clears a difference (frame-compare/SKILL.md:145) | new | became D-5 |
| F-28 | premortem | The manual review waits for an answer before its status is posted | already-had | already had — D-17 |
| F-29 | premortem | A ticket with frame links but no RS-n rows gets no comparison in the manual review (review/SKILL.md:213) | already-had | already had — D-9 |
| F-30 | premortem | A review before the PR is open has no PR to compare | already-had | already had — D-18 |

### Snapshot

    # Snapshot — #1454, before the pool was read

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | P-1 | Who runs the comparison | The reviewing session itself, never a dispatched seat. The operator's comment on #1366 says so. |
    | P-2 | Which frame-compare results become findings | Open. The ticket says only a difference. Layout defect, accessibility, judgment and question are separate results. |
    | P-3 | Tag of a frame finding | Open. Blocker or note by review-lead's tag rule. |
    | P-4 | A difference on a screen the diff does not touch | Open. review-lead leaves pre-existing gaps out. |
    | P-5 | Where "not reviewed: design fidelity" goes in review-lead | Open. The ticket says Notes. review-lead and #1366 say the Not reviewed line of Summary. |
    | P-6 | The counts line | Open. The skill's Counts block at four widths is about 133 words, and Notes fails at 150. |
    | P-7 | What starts the comparison in the manual review | Open. RS-n rows, or any frame link. |
    | P-8 | Blind order in the manual review | Open. The skill reads the PR body and comments. Step 8 reads them last. |
    | P-9 | An RS-n ticket with a code-only or a missing comparison | Open. Approve possible or not. |
    | P-10 | claude-design in the manual review | Keep "Compare each screen with its frame.", as #1467 AC-3 does for the lane. |
    | P-11 | Crop question in review-lead | Open. With the pending-review offer, or after it. |
    | P-12 | Crop question in the manual review | Open. The manual review has no dialog today. |
    | P-13 | Crop question in the no-offer cases | Open. Headless: never asked (skill section 7). No PR: no comparison. |
    | P-14 | review-lead with no PR, or HEAD that is not the PR head | Open. The skill needs a PR and reads at headRefOid. |
    | P-15 | Where the per-frame list is shown | Open. Chat only, the verdict carries counts. |
    | P-16 | AC ids, tests, post-merge check | Open. Siblings: AC-n relabel, exempt prose, a PM-1. |
    | P-17 | Later rounds | Open. Re-run in full or not. |
    | P-18 | Docs | docs/namespaces.md sanctions agent names only for review-toolkit to design-toolkit. It must also sanction the skill. |
    | P-19 | Void rule when the fidelity seat is dark on an armed record | Unchanged. The epic adds no verdict rule. |

</details>
