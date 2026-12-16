# Decision record — #1519 frame-compare: write crops through Chrome and Figma, post them to a pending review, and check defaults before suggesting

Receipt: v6

## Summary

frame-compare writes its page crops with Claude in Chrome's `zoom` and its frame crops from the `get_screenshot` URL. `screencapture` goes away. After the report, the operator chooses a PR comment, a pending review or no post. The pending review goes through review-toolkit's `post-pending-review.sh`, which #1454 extends first. A row that follows the library default or prior art stays in the chat report and is not posted, with the exceptions in D-2 and D-22.

Open regions: OR-4, the number of `get_screenshot` calls (default: one per top-level frame).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | `screencapture` in section 5 | Removed. The screen-origin math, the Figma web-app steps and the request to close the side panel and docked DevTools go with it. When a new route cannot write a file, the pair shows in the chat and is not posted. | user-answered | intent |
| D-2 | A row that follows the library default or prior art | It is held back when the code uses the library default, or when prior art agrees with the code. One condition is enough. It stays in the chat report under its own result, cites the library line or the prior-art file, and is not a crop row. Exception: it keeps its result when prior art sets the value the frame draws, or when the ticket, the spec or the decision record asks for that value. Working names: `follows default`, `follows prior art`. run: `sed -n 137,139p plugins/design-toolkit/skills/figma-faithful-spec/SKILL.md` → "Component defaults to override": a spec can require the override. From: F-19, F-27. Departs from the ticket's Requirements: the original said "In either case the difference is not suggested", with no exception. | user-answered | intent |
| D-3 | Where the check runs | In section 4, where a row gets its result, so the chat report, the counts and the post agree. Section 7 alone is too late. run: `grep -ci suggest plugins/design-toolkit/skills/frame-compare/SKILL.md` → 0: section 7 makes no suggestion, and section 6 has already listed and counted each row. From: F-22, F-28 | codebase-derived | fact |
| D-4 | Which results the check runs on | Differences and judgments. A layout defect, an accessibility finding and a question for the designer are never held back. From: F-20. Departs from the ticket's Requirements: the original named only "a frame difference". | user-answered | intent |
| D-5 | Where prior art is read | First the PR's own repo at the base branch, so the PR's own code never counts. Then each sibling repo that `qa-context.md` `## Sources` or the operator names, from its local checkout's default branch. With no sibling named or checked out, the own repo decides and the report says so. Section 1's `qa-context.md` item gains `## Sources`. run: `sed -n 51p plugins/design-toolkit/skills/frame-compare/SKILL.md \| grep -c Sources` → 0. From: F-18. Departs from the ticket's Requirements: the original named only "the sibling repos' prior art". | user-answered | intent |
| D-6 | The destination question, and no pending review | The question offers a PR comment, the pending review, or no post. With no pending review of the operator's on the PR, the script creates one, under the operator's `gh` login. The question gives the number of pictures, says that an upload cannot be deleted, and says whether the review is new. The skill never submits or deletes a review. Departs from the ticket's Requirements: the original named only an existing "operator's pending review". | user-answered | intent |
| D-7 | A row whose code line is not in the PR's diff | No comment and no upload. The chat lists the row with its file, line and crop paths. | user-answered | intent |
| D-8 | How rows are grouped into comments | One cause in the code is one comment, as in a review (#1454). It names every node and width it affects. It shows one crop pair, from the width where the difference is clearest. Departs from the ticket's Requirements: the original said "one inline thread per difference". | user-answered | intent |
| D-9 | Which rows get a comment | Every crop row, the same rows as the PR comment: a difference, a judgment, a layout defect, an accessibility finding and a question for the designer. Departs from the ticket's Requirements: the original named only a "difference". | user-answered | intent |
| D-10 | What goes in the pending review | Inline comments only. Each comment says what differs, shows the frame and the page side by side, and names the SHA compared. The text of an existing review is never changed. The counts and the table stay in the chat. | user-answered | intent |
| D-11 | A failed upload or comment | The script's rule stands. A picture that fails becomes a text reason, and the post goes on. The chat gives what the script printed, and lists each finding that did not become a comment with its crop paths. A comment call that returns no thread is a failure. run: `gh api graphql -f query='{__type(name:"AddPullRequestReviewThreadPayload"){fields{name type{kind}}}}'` → `thread` is OBJECT, not NON_NULL. From: F-8 | user-answered | intent |
| D-12 | A second run on the same pending review | The session reads the review's comments from the script's `--check`. It decides which findings a comment already states on that line, passes their ids with `--skip`, and names them in the chat. Nothing is uploaded for them. From: F-11, F-30 | user-answered | intent |
| D-13 | Scale of the two crops | Both at 1 px per CSS px. The page crop is resized with `sips` to the element's CSS size. The factor is read from the file and never assumed. run: `node ld.js` → with the extension's own sizing function, a 120x40 box at pixel ratio 2 saves as 240x80, and 1728x900 saves as 1512x788. From: F-2, F-5 | user-answered | intent |
| D-14 | How `zoom` takes its region and writes its file | The region is in the last screenshot's coordinate frame: CSS px times (screenshot width / `innerWidth`). A new screenshot comes first after a window change. A region past the viewport is refused, so section 5's cut to the viewport stays. The file lands in a temp directory under its own name and is copied to its section 5 name. Some sessions write no file. run: `python3 -I y.py` → extension 1.0.112 says "if the page or window changed, take a new screenshot first". run: `python3 -c "import os;print(open(os.path.expanduser('~/.local/share/claude/versions/2.1.347'),'rb').read().count('save_to_disk had no effect'.encode('utf-16le')))"` → 1. From: F-1, F-3, F-4 | codebase-derived | fact |
| D-15 | How the frame crop is cut | `get_screenshot` caps the longer edge at 1024 px unless `maxDimension` is set, and returns `width` and `original_width`. `maxDimension` goes up to 65536, so a long frame still renders unscaled. The two widths must be equal before the metadata geometry is used. `sips` crops from the center at offset `0 0`, and gives no error for a box past the edge. run: `sips -c 50 80 --cropOffset 280 350 src.png -o out.png; echo $?` → 0, on a 400x300 file, and the output is still 80x50. From: F-6 | codebase-derived | fact |
| D-16 | Who uploads | The script, with `--crops`. #1454 builds that upload. The skill makes no upload call of its own for the pending review. The upload needs write access, and the endpoint answers 404 without it. run: `gh api 'repos/cli/cli/contents/internal/attachments/client.go?ref=v2.107.0' -H 'Accept: application/vnd.github.raw' \| grep -c "READ and TRIAGE get a 404"` → 1. From: F-10 | codebase-derived | fact |
| D-17 | Other text that becomes false | In frame-compare: the description (3), 10, 67, 162 to 168, 176, and the data check's "Both crops are screen captures" (216). The data check itself stays. `docs/privacy.md:9` names `screencapture`, Figma's web app and only the PR comment. `docs/releasing.md:12` stays true: the `compared-by:` line is only on the PR comment. `docs/namespaces.md:15` names only the preflight for this arrow, so it gains the script. The header comment of `post-pending-review.sh` gains the third report. run: `grep -c screencapture docs/privacy.md` → 1. From: F-13, F-15 | codebase-derived | fact |
| D-18 | How the ticket is proven | AC-1 to AC-13 are exempt, because they are skill or doc prose that no test can prove. AC-14 gets cases in `post-pending-review-selftest.sh`. PM-1 checks the capture without Screen Recording permission. PM-2 checks a real pending review. | user-answered | intent |
| D-19 | Build order with #1454 | #1454 builds first. It is the duplicate scan's one candidate: the same files, distinct work. This ticket is queued when #1454 is closed. Its build keeps the skill's section "When a review loads this skill". The line numbers in this record are from before #1454. | user-answered | intent |
| D-20 | The PR moved, or the pending review sits on an older commit | The report holds a row only when its line is in the PR's current diff and reads the same as at the compared SHA. The others go to the chat list of D-7. The question says that the PR moved. From: F-12 | user-answered | intent |
| D-21 | A crop row with a crop file missing or held back | With one side, the comment shows it and gives the reason for the missing side in text. With no crop file, the row gets no comment and goes to the chat list of D-7. | user-answered | intent |
| D-22 | Split prior art | One comparable precedent that sets the frame's value keeps the row as it is, and the row cites both sides. With no such precedent, a library default is held back. Without a library default, split prior art is not agreement, and the row is posted. With no comparable component, only the library-default condition is judged. | user-answered | intent |
| D-23 | Number of `get_screenshot` calls | Parked under OR-4. Owner: the build, using the default. The operator may reverse it in review. | deferred | open |
| D-24 | The code line of a row | The line that sets the prop or the style. When no line sets it, the line that opens the component in the PR's code. The Differences table gains a `Code line` column with `path:line`, in the chat and in the PR comment. | user-answered | intent |
| D-26 | Held-back rows in the PR comment | Left out of the comment's table and counts. The chat report keeps them. All other rows stay in the comment's table as today. | user-answered | intent |
| D-27 | Which checkout of a sibling repo is read | The checkout that its running server uses, else the one the operator names, asked once. This is the PR preflight's rule for a sibling app. `## Sources` holds slugs, not paths. run: `sed -n 57p plugins/review-toolkit/skills/pr-preflight/SKILL.md \| grep -c "else the one that the operator names"` → 1 | codebase-derived | fact |
| D-28 | What "in the PR's diff" means | Any new-side line inside a hunk of `<base>...<sha>` with 3 context lines, as the script computes it. run: `grep -c -- "-M -U3" plugins/review-toolkit/scripts/post-pending-review.sh` → 1 | codebase-derived | fact |
| D-30 | How the skill posts to the pending review | Through `post-pending-review.sh`, which accepts a third report. Inputs: a report whose `reviewed-by:` line starts `reviewed-by: second-shift frame-compare` (required), the PR number (required), and `--crops`, `--skip`, `--check`, `--repo` and `--worktree` as #1454 leaves them (optional). Outputs: inline comments only, in a new or an existing pending review. A new review's body holds only the attribution line. An existing review's text is unchanged. A finding that is not inline is printed, and its pictures are not uploaded. Errors: 0 when the review is posted or extended, a failed picture included. 1 when a check or the post fails, with no upload before every check passed. 2 on a usage error or a report without its head lines. run: `bash plugins/review-toolkit/scripts/post-pending-review.sh --check --repo manoldonev/second-shift 1 r.md` → rc 2 today, "has no 'reviewed-by: second-shift review-lead' line". Departs from the ticket's Summary: the original described its own upload and thread calls. | user-answered | intent |
| D-31 | When the pending review is offered | Only when the script is found and its `--check` accepts the report. Without review-toolkit, or when `--check` fails, the question offers the PR comment or no post, and the chat says why. | user-answered | intent |
| D-32 | The form of the report | The verdict grammar that the script checks: `verdict: needs-work`, `reviewed: <compared sha>`, the `reviewed-by:` line, `## Summary` that starts `Not mergeable yet.`, `## Findings` and `## Notes`. Each finding is a `[blocker]`. The file stays in the scratchpad, and the verdict line and the tag are never posted. run: `bash plugins/dev-pipeline/tools/verdict-check.sh r.md` → rc 0 on a sample with that `reviewed-by:` line | codebase-derived | fact |
| D-33 | What the script does today when the PR has moved and a pending review exists | It adds no comment, because `reviewed:` is not the PR's head. D-20 stands: rows whose line is unchanged are still posted. So the build must make this case work for a frame-compare report. The line check of D-20 keeps a comment off the wrong line. run: `grep -c 'if \[ -n "$PID" \] && \[ "$SHA" != "$HEAD" \]; then inline=0' plugins/review-toolkit/scripts/post-pending-review.sh` → 1 | codebase-derived | fact |
| D-34 | How the line check of D-20 is made, and which commit a frame-compare comment sits on | The script makes the check, in `--check` and again in the post. The comments, and a new review's `commit_id`, are on the PR's head. A finding's line is followed from the compared SHA to its number on the head. A line that a later commit changed, or whose file was renamed, gets no comment. The skill removes each finding that `--check` names from the report, so D-20 stands. The other two reports keep their rules. Added in build: a line number from the compared SHA points at another line after a push above it, so the script gets one new unit, a second diff that follows the line. | user-delegated | intent |
| D-35 | A frame-compare report with no finding that can be inline, and no pending review on the PR | The script creates no review, uploads nothing, prints the findings and exits 0. `--check` says so, and the skill then does not offer the pending review. Added in build: D-30 gives a new review's body only the attribution line, so this review would be empty. | user-delegated | intent |

Options weighed:

- D-1: (a) remove it — one capture procedure, and a failed route shows the pair in the chat; (b) keep it as the fallback, labeled "No new mechanism" — saves a crop when a new route fails, with two procedures to keep correct. The operator chose (a) because both new routes worked with no setup and the old one failed.
- D-2: (a) keep the row in the report and do not post it — a forgotten override stays visible to the operator; (b) require both conditions — more noise, a default with no sibling is still posted; (c) question for the designer, labeled "No new mechanism" — still a crop row, so it is still posted; (d) drop the row — a forgotten override disappears. The operator chose (a) because it matches the ticket and hides nothing. Asked again after the fan-out, on the exception: (a) add it — one more sentence, the siblings' or the spec's choice wins; (b) keep the rule as it is — the operator must spot the case. The operator chose (a) because someone already chose the frame's value there.
- D-4: (a) differences and judgments — both compare the code with a frame; (b) differences only — the same default is posted as a judgment at 375 px. The operator chose (a) because a judgment rests on weaker evidence.
- D-5: (a) the own repo, then the siblings — a few more reads per difference; (b) the own repo only, labeled "No new mechanism" — loses the sibling grids that decided the run; (c) sibling repos only — misses precedents in the same repo. The operator chose (a) because it is what the run did.
- D-6: (a) offer it only when one exists — never blocks review-lead; (b) create one when missing — always there, and a later review-lead post is refused until the operator submits or deletes it. The operator chose (b) over the recommended (a), with the review-lead conflict stated in the question. No reason was given.
- D-7: (a) list it in the chat — manual work for those rows; (b) the nearest related diff line — the comment can sit in the wrong place; (c) a file-level thread — works only for a file in the PR. The operator chose (a) because an upload cannot be deleted and a comment on an unrelated line misleads.
- D-8: (a) one per cause in the code, as a review — one comment for one fix, the other widths have no picture; (b) one per node and code line — every width has its picture, three comments when a shared style affects three nodes; (c) one per crop pair and code line — up to four on one line; (d) one per difference — several with the same pictures. The operator first chose (c), then (b). They then asked for a recommendation and chose (a), because the author makes one fix and both tools look the same.
- D-9: (a) every crop row, labeled "No new mechanism" — the same rows as the PR comment; (b) differences only — a layout defect stays in the chat. The operator chose (a) because the destination then changes only where the rows go.
- D-10: (a) threads only — the counts and the table stay in the chat; (b) threads and a body section — edits the operator's own text, and a second run appends again. The operator chose (a) because the body is the operator's verdict.
- D-11: (a) the script's rule, a text reason in place of the picture — the post goes on; (b) stop, report and keep the threads — the rest is done by hand; (c) remove what the run added — loses good comments. The operator first chose (b). It was replaced by (a) with the choice of the script in D-30, because one tested path has one failure rule.
- D-12: (a) skip lines already covered — an outdated comment stays; (b) add them again, labeled "No new mechanism" — duplicates in the draft; (c) replace the old ones — can lose edited text. The operator chose (a). How a covered line is found was its own question: a hidden comment with the node id, or the picture's alt text. The operator chose the hidden comment, and D-30 then replaced it with the script's `--check` and `--skip`.
- D-13: (a) bring both to 1:1 — one `sips` command per crop, less sharp on Retina; (b) leave them as saved, labeled "No new mechanism" — the page side looks twice as big on Retina; (c) render the frame larger with `download_assets` — another Figma tool and a factor per pair. The operator chose (a) because it gives the 1:1 the ticket describes.
- D-18: (a) exempt, with post-merge checks — only a live run reaches Chrome, Figma and GitHub; (b) exempt, with none — a break shows only in use; (c) a posting script with a selftest — a new script and a larger build. The operator chose (a). The script of D-30 already has a selftest, so AC-14 is tested there.
- D-19: (a) record the order in the ticket and the record — nobody queues this ticket early; (b) leave this ticket as it is, labeled "No new mechanism" — the order is only in #1454, and this build can rewrite its section. The operator chose (a) because the build reads only its own ticket and record.
- D-20: (a) post only unchanged lines — one extra read per line, the rest go to the chat; (b) offer only the PR comment when the commits differ — any push takes the option away. The operator chose (a) because one unrelated push should not throw away a long run.
- D-21: (a) one side gets a thread, no picture goes to the chat — matches the PR comment; (b) a thread in both cases — a claim without evidence. The operator chose (a) because it matches the PR comment.
- D-22: (a) any precedent that matches the frame keeps the row — a library default is still held back when none matches; (b) the majority decides — precedents are counted, and a tie has no answer; (c) hold it back unless all prior art matches the frame — can hide a real difference. The operator chose (a) because the team has already built the frame's version somewhere.
- D-24: (a) the setting line, else the component's opening line — every kind of finding has a line, one more column; (b) the setting line only — most layout, focus and default rows go to the chat. The operator chose (a) because every kind of finding then has a line.
- D-26: (a) leave them out — the comment's counts differ from the chat's; (b) keep them in the table, labeled "No new mechanism" — noise about things nobody needs to change. The operator chose (a) because "not posted" then holds for both destinations.
- D-30: (a) use #1454's script — one tested path, and it needs review-toolkit and the format checker installed; (b) keep the steps in the skill, labeled "No new mechanism" in the script — a second, untested copy with other failure rules; (c) drop the pending review here — loses the ticket's second requirement. The operator chose (a) because one tested path replaces two.
- D-31: (a) offer it only when the script can take the report — without it only the PR comment is there; (b) keep a second path in the skill for that case — the copy that D-30 removes. The operator chose (a) as the stated cost of D-30.
- D-34: (a) the script follows the line with a second diff — one tested place, checked again at the post, and a push above the line loses no comment; (b) the session compares the line at both SHAs and writes the head's number in the report — no script code, but no test, and a push after the check puts the comment on the wrong line; (c) No new mechanism, the hunk check at `plugins/review-toolkit/scripts/post-pending-review.sh:148` with the report's own number — a comment lands on another line after any push above it; the build chose (a) because an uploaded picture on a wrong line cannot be taken back.
- D-35: (a) create no review — the PR stays as it was, and the chat has every finding; (b) create it with the attribution line alone — the operator must delete an empty review; the build chose (a) because an empty review tells nobody anything.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-4 | The number of `get_screenshot` calls per run | reversible-default-and-flag |

- OR-4 default: one call per top-level frame, with each node cut from that file. After a Figma call limit, the frame side of the rest is missing and the report says why. Intake chose it. Reversing it is one sentence.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14

AC-1: exempt — skill prose; no test can prove it; PM-1 checks a real capture (D-18)
AC-2: exempt — skill prose; no test can prove it; PM-1 checks a real capture (D-18)
AC-3: exempt — skill prose; no test can prove it; PM-1 checks a real capture (D-18)
AC-4: exempt — skill prose; no test can prove it; PM-1 checks a real capture (D-18)
AC-5: exempt — skill prose; no test can prove it (D-18)
AC-6: exempt — skill prose; no test can prove it (D-18)
AC-7: exempt — skill prose; no test can prove it (D-18)
AC-8: exempt — skill prose; no test can prove it; PM-2 checks a real pending review (D-18)
AC-9: exempt — skill prose; no test can prove it (D-18)
AC-10: exempt — skill prose; no test can prove it; PM-2 checks a real pending review (D-18)
AC-11: exempt — skill prose; no test can prove it (D-18)
AC-12: exempt — skill prose; no test can prove it (D-18)
AC-13: exempt — skill and doc prose; no test can prove it (D-18)
AC-14: a frame-compare report posts its findings as inline comments only, leaves an existing review's text unchanged, and uploads nothing for a finding that is not inline

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The destination question | decided (D-6) |
| S-2 | A pending review that the skill creates | decided (D-6) |
| S-3 | The inline comment in the pending review | decided (D-10) |
| S-4 | A comment that covers several nodes and widths | decided (D-8) |
| S-5 | A comment with one crop side missing | decided (D-21) |
| S-6 | The chat list of rows with no comment | decided (D-7) |
| S-7 | The chat message after the post, failures included | decided (D-11) |
| S-8 | The chat list of findings skipped on a second run | decided (D-12) |
| S-9 | The report's held-back rows and their counts | decided (D-2) |
| S-10 | The report's note when no sibling repo is read | decided (D-5) |
| S-11 | The crop files in the scratchpad | decided (D-13) |
| S-12 | The pair in the chat when no file is written | decided (D-1) |
| S-13 | The skill description and docs/privacy.md | decided (D-17) |
| S-14 | The PR comment's table and counts | decided (D-26) |
| S-17 | The `Code line` column in the report | decided (D-24) |
| S-18 | The PR comment's parts, posting and recovery | out-of-scope — they keep their rules. |
| S-19 | `post-pending-review.sh` with a frame-compare report | contract (D-30) |
| S-20 | The question when the pending review is not available | decided (D-31) |
| S-15 | What a review does with frame-compare | out-of-scope — #1454 decides it. |
| S-16 | An unattended run | out-of-scope — it cannot ask, so it posts nothing, and #1489 owns it. |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: not ready, 2 blockers. The interview resolved both. The ticket had no AC block. Intake added AC-1 to AC-14, PM-1, PM-2 and an out-of-scope list from the operator's answers. The implementability probe ran once, complete. It raised 8 guess-points and 2 departures. The operator answered 6 (D-20, D-21, D-22, D-24, D-26, and the thread mark that D-30 replaced). The code answered 3 (D-15, D-27, D-28). One was the time a review is created, which the script now decides. D-8, D-11, D-12, D-19 and D-30 to D-32 changed after the probe, when #1454's record was final. The probe did not read them.

Split: ran once, because each of the three requirements can ship alone: not split. codebase-explorer found one skill file and one doc, and three builds on one file would conflict.

Explore: done. Read frame-compare SKILL.md, the #1455 record, post-pending-review.sh, review-lead's offer, docs/privacy.md, gh's upload source, and the transcripts of two earlier runs for the real tool replies.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: one candidate at score 12, #1454. It overlaps and is distinct work. The two are in sequence (D-19).

Post-merge scan: no AC moved. The ticket had no AC block. PM-1 and PM-2 came from the interview (D-18).

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: capture-contract-probe opus 6 · pending-review-state-walk opus 6 · contract-ripple-inventory opus 6 · default-check-truth-table opus 6 · premortem opus 6
Tally: rows added 11 · snapshot claims overturned 0 · questions added 4 (D-4, D-12, D-13, D-20)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | capture-contract-probe | The zoom region is scaled by the last stored screenshot, so a window change needs a new screenshot (extension 1.0.112, `dL`). | new | became D-14 |
| F-2 | capture-contract-probe | The saved zoom is CSS px times the pixel ratio, then capped at 1568 px a side (extension 1.0.112, `Ld`). | new | became D-13 |
| F-3 | capture-contract-probe | A region past the viewport is refused, so a tall node still gives a partial crop (extension 1.0.112). | new | became D-14 |
| F-4 | capture-contract-probe | `save_to_disk` writes no file in some sessions (Claude Code 2.1.347 strings). | new | became D-14 |
| F-5 | capture-contract-probe | `download_assets` exports at up to 4x, and `get_screenshot` is 1x only (`SKILL.md:108`). | new | became D-13 |
| F-6 | capture-contract-probe | `sips` crops the center at offset `0 0` and gives no error past the image's edge (local probe). | new | became D-15 |
| F-7 | pending-review-state-walk | The ticket's route has no target when no pending review exists (`post-pending-review.sh:86-89`). | already-had | already had — D-6 |
| F-8 | pending-review-state-walk | A thread call can return no error and no thread (GraphQL payload schema). | new | became D-11 |
| F-9 | pending-review-state-walk | No report field holds a code line, and a line can be outside the diff (`SKILL.md:196`). | already-had | already had — D-7 |
| F-10 | pending-review-state-walk | The raw upload skips gh's permission and size checks, and answers 404 without write access (gh v2.107.0 `client.go`). | new | became D-16 |
| F-11 | pending-review-state-walk | A re-run would add a second set of threads to the same review (`SKILL.md:255`). | new | became D-12 |
| F-12 | pending-review-state-walk | The thread input has no commit field, and the review can sit on an older commit (GraphQL input schema). | new | became D-20 |
| F-13 | contract-ripple-inventory | The capture change makes lines 67, 162 to 168 and 216 false (`SKILL.md:162`). | new | became D-17 |
| F-14 | contract-ripple-inventory | Earlier records chose `screencapture` as an agent default (`second-shift-1452-decisions.md:95`). | not material | not material — history; D-1 replaces it |
| F-15 | contract-ripple-inventory | The pending review makes the "only a PR comment" sentences false (`SKILL.md:10`). | new | became D-17 |
| F-16 | contract-ripple-inventory | Most #1455 rows describe one PR comment only (`second-shift-1455-decisions.md:19-41`). | not material | not material — the PR comment keeps those rules |
| F-17 | contract-ripple-inventory | review-lead refuses to post when a pending review exists (`post-pending-review.sh:89`). | already-had | already had — D-6 |
| F-18 | contract-ripple-inventory | Section 1's `qa-context.md` list leaves out `## Sources`, where sibling repos are named (`SKILL.md:51`). | new | became D-5 |
| F-19 | default-check-truth-table | One condition alone holds back a row where every sibling overrides the default as the frame draws. | already-had | became D-2 |
| F-20 | default-check-truth-table | The ticket does not say whether the check runs on a judgment or a question (`SKILL.md:205`). | new | became D-4 |
| F-21 | default-check-truth-table | No step reads a sibling repo's code today (`SKILL.md:88`). | already-had | already had — D-5 |
| F-22 | default-check-truth-table | Section 7 makes no suggestion, so the rule has nothing to attach to there (`SKILL.md:144`). | new | became D-3 |
| F-23 | default-check-truth-table | No current result fits a held-back row (`SKILL.md:145`). | already-had | already had — D-2 |
| F-24 | default-check-truth-table | The ticket says sibling repos, and its evidence says sibling grids. | already-had | already had — D-5 |
| F-25 | premortem | A crop review created first blocks review-lead's post (`post-pending-review.sh:86-89`). | already-had | already had — D-6 |
| F-26 | premortem | Crops are uploaded for rows that have no line to attach to. | already-had | already had — D-7 |
| F-27 | premortem | The check hides a forgotten override that the spec asked for (`figma-faithful-spec/SKILL.md:137`). | already-had | became D-2 |
| F-28 | premortem | A check in section 7 leaves the false differences in the report and in review-lead's findings (`SKILL.md:199`). | new | became D-3 |
| F-29 | premortem | With `screencapture` removed, a session where `save_to_disk` does nothing writes no page crop. | already-had | already had — D-1 |
| F-30 | premortem | A failed or repeated run leaves duplicate threads in the operator's draft (`SKILL.md:253`). | new | became D-12 |

### Snapshot

    # Snapshot — #1519, before the fan-out pool is read

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | P-1 | screencapture: removed or fallback | open; lean: remove it with its origin math and the Figma web-app steps |
    | P-2 | A difference that is a library default, or that prior art agrees with | open; one condition is enough (ticket); lean: stays in the report with a result that is not a crop row |
    | P-3 | Where prior art is read | open; lean: the PR's repo first, then the sibling repos that qa-context.md declares |
    | P-4 | No pending review exists | open; lean: offer the pending review only when one exists, never create one |
    | P-5 | A difference whose code line is not in the PR's diff | open; lean: no upload for it, listed in the chat with its crop paths |
    | P-6 | Rows that share one crop pair | open; lean: one thread per crop pair and code line |
    | P-7 | What goes in the pending review besides the threads | open; lean: nothing, the review body stays the operator's |
    | P-8 | A failed upload or thread part way | open; lean: stop, report what was added, delete nothing |
    | P-9 | Acceptance criteria and their tests | open; the ticket has no AC block; lean: add AC-n, all exempt, plus PM-n |

    Facts held:

    - The one skill file is plugins/design-toolkit/skills/frame-compare/SKILL.md. Section 5 is lines 158-172, section 7 is lines 203-255.
    - docs/privacy.md:9 names `screencapture`, Figma's web app and the public PR comment. All three go stale.
    - The saved zoom file is CSS px times devicePixelRatio, not always 1:1. Two runs: 904 px at ratio 1, 840 px at ratio 2.
    - get_screenshot caps the longer edge at 1024 px by default (`maxDimension`) and returns width and original_width.
    - The zoom file lands in a temp directory under its own name, so it must be copied to the section 5 name.
    - The upload endpoint answers `{"url": …}`. It needs write access. gh's own client posts to the same endpoint.
    - addPullRequestReviewThread takes pullRequestReviewId, path, line, side and body. A pending review stayed PENDING after the threads were added.
    - post-pending-review.sh refuses when the caller already has a pending review.
    - The "Differences" table has no code path and line column.
    - qa-context.md `## Sources` has a `Sibling repos:` line. frame-compare does not read prior art today.
    - No selftest covers frame-compare.
    - #1454 wires the crop question into review-lead. #1485 may change the browser channel. #1489 owns the unattended run.

</details>
