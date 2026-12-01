# Decision record — #1401 Nothing checks a deleted or renamed path that other files still name

Receipt: v5

## Summary

Before the lane review, the scheduler fetches the base, lists the files that the pull request deletes or renames, and greps the head for each full path. The hits go to pass 2 as a new review-input section, with a rule for what a hit means. The hand review's step 5 gets the same item.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which review sessions get the hits | Pass 2 only, through a new `review_input` section. Pass 1 and the plain review stay blind: they get no scheduler input. | user-answered | intent |
| D-2 | Does the hand review check it too | Yes. `/dev-pipeline:review` step 5 gets two adjacent bullets. The first says how to list and grep: fetch `origin/<base>`, the range of D-8, the match rule of D-3, and the `plansDir` skip of D-5. The second is the hit rule of D-4, inside the lockstep block of D-15. The pass-2 prompt carries only the hit rule. Departs from the ticket's Scope: One item in `/dev-pipeline:review` step 5. | user-answered | intent |
| D-3 | Match rule | The full repo-relative path of each deleted file and of each rename's old path, searched in the tracked files at the head. A hit needs a path boundary on both sides. Path characters are `[A-Za-z0-9._/-]`. A `./` right before the path is also a boundary, when the `./` itself starts the line or follows a non-path character. So `../lib/a.sh` does not match a deleted `lib/a.sh`. A `.` right after the path is also a boundary when the line ends or whitespace follows. No basename matching. Files only: a removed directory is not grepped as a directory. run: `printf 'run: ./scripts/x.sh\n' \| awk <strict boundary>` → excluded under the strict set. From: F-28. Departs from the ticket's Behavior: A `./` right before the path ... also count as a boundary. | user-answered | intent |
| D-4 | What pass 2 does with a hit | Open each hit. A reference that still expects the old path is a `[blocker]` at that file:line. A hit that is history or prose is not a finding. A reference to the path in another repo (a consumer's file, a URL) is not a finding. The deleted path is in the diff, so the rule permits the read of the hit's file and a finding at a line the diff does not touch. run: `sed -n 1302p plugins/dev-pipeline/skills/run/run.sh` → "Every finding is relevant: something in the diff". From: F-14, F-24 | user-answered | intent |
| D-5 | Excluded files | The config's `plansDir`, by a `:(exclude)` pathspec. Nothing else is excluded. run: `git grep -l -F "plugins/dev-pipeline/skills/run/run.sh" HEAD -- . ':(exclude)docs/plans' \| wc -l` → 6 (64 without the exclusion) | user-answered | intent |
| D-6 | Output bounds | At most 20 hit lines per path, then `  (… N more)`. At most 200 hit lines in the section, then `(… N more hits in M paths)`. Each hit line's text is cut at 200 characters. The 200 counts listed hit lines only. N counts every hit not listed, including the hits a per-path `(… N more)` hid. M counts the paths with any unlisted hit. A path that the total cap cuts gets no line of its own. | user-answered | intent |
| D-7 | Boundary implementation | `git grep -F` for the candidate lines, then an awk check of the characters around each occurrence. No `git grep -P`, because a git without PCRE would make every run that deletes a file stop. | user-answered | intent |
| D-8 | Diff range for the deleted paths | Fetch `origin/<base>` right before the review input is written. Then list deletions and renames from `origin/<base>...HEAD`, the range the blind sessions read, with its `:(exclude)<plansDir>` pathspec. A deleted file inside `plansDir` is not grepped. A failed fetch stops the run with `env-remote-unreadable` and spawns no review. The section never reuses `review_input`'s `$FIRST..HEAD` name-status. run: `grep -n 'fetch -q origin "$BASE_NAME"' plugins/dev-pipeline/skills/run/run.sh` → 1571 only, inside `premise_holds`. From: F-2, F-5. Departs from the ticket's Behavior: lists each file that the pull request's own diff deletes. | user-answered | intent |
| D-9 | Tests for AC-8 and AC-9 | Exempt. Both are prompt or skill prose. The repo forbids prose-presence guards. The review reads the text. | user-answered | intent |
| D-10 | Test for AC-10 | `holds`: a negative assertion that the pass-1 and plain prompts carry no scheduler-input section. It passes without the change, so it stays off the fails-without-the-change check. run: `grep -rln 'Scheduler input' plugins/dev-pipeline/tools` → no output. From: F-18 | user-answered | intent |
| D-11 | Section shape | Contract: the new `review_input` section that pass 2 reads. Inputs: the deleted and renamed paths of D-8, the head's tracked files, the config's `plansDir`. Outputs: the heading `### Deleted or renamed paths still named at the head`. Under it, each path on its own line, and its hits indented two spaces as `<file>:<line>:<text>`. A path with no hit is left out. `(none)` when nothing is listed. The bounds of D-6 apply. The scheduler-input heading in the pass-2 prompt names the new section. Errors: a failed fetch stops the run with `env-remote-unreadable` (exit 2). A failed grep stops it with `env-worktree` (exit 2) and a message that names the grep. Neither spawns a review. The operator approved this shape as the ticket's Data Contracts. | user-answered | intent |
| D-12 | Selftest home | `plugins/dev-pipeline/skills/run/run-rows-selftest.sh`, beside the I10 cases, with its `rsec` helper. A build step in `run-selftest-lib.sh` makes the deletion. A git shim that fails one subcommand, as case J13 does, drives AC-7. run: `grep -n '^rsec()' plugins/dev-pipeline/skills/run/run-rows-selftest.sh` → 203. From: F-16, F-17 | codebase-derived | fact |
| D-13 | Telling "no hit" from a grep error | `git grep` exits 1 on no match and 128 on an error. Under `set -o pipefail`, a `git grep \| head` exits 141 when there are many hits. So the section checks `git grep`'s own exit code, never the pipeline's, and never turns an error into `(none)`. run: `bash -c 'set -uo pipefail; git grep -n -I -F -- echo HEAD \| head -n 20 >/dev/null; echo rc=$?'` → rc=141. From: F-10, F-25, F-26 | codebase-derived | fact |
| D-14 | Flags the git reads need | `-c core.quotePath=false` on the diff and on `git grep`, `-I` so a binary file gives no `Binary file X matches` line, and no revision prefix in the printed hit (grep the worktree at the head, or strip `HEAD:`). A path that holds a double quote stays C-quoted without `-z`. run: `git -C <probe repo> grep -n -F -e src/foo.ts -- blob.bin` → `Binary file blob.bin matches`. From: F-11, F-29, F-30 | codebase-derived | fact |
| D-15 | One text for the hit rule | The hit rule of D-4 is one `LOCKSTEP-BEGIN`/`LOCKSTEP-END` pair in `run.sh` (a quoted heredoc) and in `review/SKILL.md` step 5. The list bullet `- ` sits inside both blocks, or the check reports drift. run: `bash scripts/check-lockstep-pairs.sh <fixture a>` → PASS; `<fixture b>`, bullet outside the markdown block → DRIFTED. From: F-15 | codebase-derived | fact |

Options weighed:

- D-1: (a) Pass 2 only — one new section in an existing input; the blind sessions stay blind; (b) Pass 2 and both blind sessions — the plain session stops being a clean control; (c) The build, before review — a new check-to-build path and an extra round. The operator chose (a) because it adds no channel and keeps both blind sessions blind.
- D-2: (a) Add it to review step 5 — one prose bullet, parity with the scheduler input; (b) Lane only — the hand review drifts from the input it mirrors. The operator chose (a) because step 5 is defined as parity with the scheduler input. Shape, from the probe: (a) A grep bullet and a locked hit-rule bullet — two bullets, the pass-2 prompt carries only the hit rule; (b) The whole item in the lockstep block — pass 2 is told to grep again. The operator chose (a).
- D-3: (a) Full path, fixed string — lowest noise, misses relative references; (b) Full path and unique basename — more hits, short basenames still match prose; (c) Basename — high noise on common names. The operator chose (a) because it catches the cited path-filter case without basename noise. Path boundary: (a) Path boundary — removes `src/foo.tsx` and nested-path hits; (b) Plain substring — the review dismisses longer paths. The operator chose (a). Asked again with fan-out evidence: (a) Accept `./` and sentence-end `.` — catches `run: ./scripts/x.sh`; (b) Keep the strict boundary — misses that CI form. The operator chose (a) because the ticket's example class is CI files. From the probe: (a) The `./` must itself be bounded — `../lib/a.sh` is not a hit; (b) Any `./` is a boundary — `../` references become hits. The operator chose (a). Directories: (a) Files only — a directory glob is not caught; (b) Files and emptied directories — more hits, catches directory globs. The operator chose (a) because the cited miss named a file.
- D-4: (a) Open each hit; a live reference is a blocker — matches the existing-caller rule; (b) Trace each hit, else blocker — history mentions block the PR; (c) Context only, no rule — the reviewer can skip it. The operator chose (a) because a live stale reference is an existing caller that breaks. Other repos: (a) Not a finding, said in the rule — one sentence; (b) Leave it to the reviewer — correct consumer paths may block. The operator chose (a).
- D-5: (a) Exclude plansDir — 64 to 6 files for a busy path; (b) No exclusions — history drowns real hits; (c) plansDir, CHANGELOG.md and docs/ — a stale doc instruction is not listed. The operator chose (a) because it removes most of the noise.
- D-6: (a) 20 lines per path — reuses the existing cap form; (b) No cap — prompt bloat; (c) Files per path, no lines — the reviewer finds the line. The operator chose (a). Total: (a) 200 lines and 200 characters a line — protects the pass-2 budget; (b) Per-path cap only — a large deletion bloats the prompt; (c) Files only past a threshold — a second output form. The operator chose (a). Cap count, from the probe: (a) N counts every unlisted hit, M the paths with any — one line accounts for all; (b) Stop at whole paths only — the section can end below 200. The operator chose (a).
- D-7: (a) `git grep -F` and an awk boundary — works on any git; (b) `git grep -E` with an escaped path — an escaping bug misses or errors; (c) `git grep -P` — needs PCRE, else every run that deletes a file stops. The operator chose (a) because it needs no PCRE.
- D-8: (a) `origin/<base>...HEAD` — only the PR's own deletions; (b) `$FIRST..HEAD` — base deletions after a merge become blockers. The operator chose (a). Asked again with fan-out evidence: (a) Three-dot and fetch the base first — one fetch per review round; (b) Three-dot, no fetch — a stale base brings back the base's deletions; (c) `$FIRST..HEAD` — departs from AC-11. The operator chose (a) because the base is not fetched after a head move during the checks. Deletions inside plansDir, from the probe: (a) Drop them, like the blind diff — a link to a deleted plan file is missed; (b) Grep them outside plansDir — one more path class. The operator chose (a).
- D-9: (a) Exempt AC-8 and AC-9 — no test pins the wording; (b) Test both — a prose-presence guard the repo forbids. The operator chose (a).
- D-10: (a) holds, with a negative assertion — a later leak is caught; (b) Exempt — a later edit could leak the section unseen. The operator chose (a).
- D-11: The shape was put to the operator as the ticket body's Data Contracts, and the operator approved that body. The operator chose it as written.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14

AC-1: a PR that deletes a file that another tracked file names in full lists the path and that file:line in the new section
AC-2: a PR that renames a file lists the old path and the file:line that still names it
AC-3: a file under plansDir that names the deleted path is not listed
AC-4: a line that names only the basename, `src/foo.tsx` for a deleted `src/foo.ts`, or `plugins/x/lib/a.sh` for a deleted `lib/a.sh` is not listed
AC-5: a path named on 21 or more lines lists 20 of them, then `(… N more)` with the right N
AC-6: a PR that deletes nothing, or whose deleted path no file names, gives the section the single line `(none)`
AC-7: with a git shim that fails `git grep`, the run stops with env-worktree and no review is spawned
AC-8: exempt — pass-2 prompt prose; the review reads it
AC-9: exempt — /dev-pipeline:review skill prose; the review reads it
AC-10: holds — the pass-1 and plain prompts carry no scheduler-input section
AC-11: a file that a merge from the base deleted, and the PR did not, is not listed, after a head move during the checks
AC-12: more than 200 hit lines stop at 200, then `(… N more hits in M paths)`, N counting every unlisted hit and M the paths with one; a hit line longer than 200 characters is cut to 200
AC-13: a line that names the path as `./<path>`, or as `<path>.` at the line's end or before whitespace, is listed
AC-14: with a fetch of origin/<base> that fails, the run stops with env-remote-unreadable and no review is spawned

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The new review-input section, read by pass 2 | contract (D-11) |
| S-2 | run.sh stops on a failed fetch or grep | contract (D-11) |
| S-3 | The hit rule in the pass-2 prompt | decided (D-4) |
| S-4 | The scheduler-input heading in the pass-2 prompt | decided (D-11) |
| S-5 | The item in `/dev-pipeline:review` step 5 | decided (D-2) |
| S-6 | The pass-1 and plain review prompts | decided (D-1) |
| S-7 | The verdict grammar and `verdict-check.sh` | out-of-scope — a hit becomes an ordinary finding, and the grammar does not change. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: interviewed (feature) on a thin ticket with a key. spec-reviewer: ready after small edits, no blockers. The interview resolved its three warnings. The operator approved the assembled body, written to #1401. implementability-probe: no blocking guess-point; its four guess-points went to the operator and changed D-2, D-3, D-6 and D-8. The ticket body was amended for D-2, D-3 and D-8.

Split: not triggered. The ticket has no epic label and one deliverable. The register holds 11 operator decisions, all facets of one change to run.sh and one skill.

Explore: done. Read review_input, review_prompt, blind_inputs, premise_holds and the I10 selftests in run.sh and run-rows-selftest.sh, and review/SKILL.md step 5.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: diff-range-and-git-state opus 6 · match-rule-executable-spec opus 6 · reviewer-contract-and-lockstep opus 6 · historical-replay-signal-vs-noise opus 6 · premortem opus 6
Tally: rows added 6 · snapshot claims overturned 0 · questions added 4 (D-3, D-4, D-8, D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | diff-range-and-git-state | review_input reads `$FIRST..HEAD`; the blind sessions read `origin/<base>...HEAD` (`run.sh:1088`, `:1404`) | already-had | already had — D-8 |
| F-2 | diff-range-and-git-state | origin/<base> is fetched only in premise_holds, so it is stale after a head move during the checks (`run.sh:1571`) | already-had | became D-8 |
| F-3 | diff-range-and-git-state | A type change lists as T, a low-similarity rename as D plus A (probe repo dr1) | not material | not material — the old paths are listed either way |
| F-4 | diff-range-and-git-state | `--no-renames --diff-filter=D` lists the same old paths under any diff.renames setting (probe repo dr1) | not material | not material — R rows carry the old path too |
| F-5 | diff-range-and-git-state | A stale base makes a base deletion look like the PR's own (`run.sh:1404`, `:1540`) | already-had | became D-8 |
| F-6 | diff-range-and-git-state | The merge case had no probe in that lens (scratch repo dr1) | not material | not material — F-13 and F-27 probed a merge |
| F-7 | match-rule-executable-spec | awk, ERE and PCRE boundaries give the same hits on 31 fixtures (fanout-probes/matchrule) | already-had | already had — D-7 |
| F-8 | match-rule-executable-spec | The strict boundary excludes `./src/foo.ts` and `src/foo.ts.` (refs.txt L03, L07) | already-had | already had — D-3 |
| F-9 | match-rule-executable-spec | An unescaped path in an ERE gives a silent miss or exit 128 (`git grep -E -e 'x['`) | already-had | already had — D-7 |
| F-10 | match-rule-executable-spec | `git grep \| head` exits 141 under pipefail; review_input writes `(none)` on rc 128 (`run.sh:1098`) | new | became D-13 |
| F-11 | match-rule-executable-spec | Quoted names need -z; a binary file prints `Binary file X matches` (probe repo matchrule) | new | became D-14 |
| F-12 | match-rule-executable-spec | Reusing review_input's `$ns` breaks AC-11 (`run.sh:1088`) | already-had | already had — D-8 |
| F-13 | reviewer-contract-and-lockstep | step 5 reads `$FIRST..HEAD`, so its item needs its own range (`review/SKILL.md:133`) | already-had | already had — D-2 |
| F-14 | reviewer-contract-and-lockstep | The verdict grammar defines a finding as "something in the diff" (`run.sh:1302`) | new | became D-4 |
| F-15 | reviewer-contract-and-lockstep | A lockstep pair passes only with the bullet inside both blocks (`scripts/check-lockstep-pairs.sh`) | new | became D-15 |
| F-16 | reviewer-contract-and-lockstep | The section's test goes beside I10 with `rsec` (`run-rows-selftest.sh:203`) | new | became D-12 |
| F-17 | reviewer-contract-and-lockstep | AC-7 needs a git shim as in J13; `\|\| return 1` turns no-match into a stop (`run-rows-selftest.sh:262`) | new | became D-12 |
| F-18 | reviewer-contract-and-lockstep | AC-10 holds by construction, and no selftest guards it (`run.sh:1411`) | new | became D-10 |
| F-19 | historical-replay-signal-vs-noise | 46 delete/rename commits give 292 boundary hits outside plansDir, 2526 inside (fanout-probes/summary.txt) | already-had | already had — D-5 |
| F-20 | historical-replay-signal-vs-noise | The total cap never triggers; the 200-character cut hits 118 lines (fanout-probes/summary.txt) | already-had | already had — D-6 |
| F-21 | historical-replay-signal-vs-noise | Most hits are history or prose, CHANGELOG.md 53 of 292 (fanout-probes/summary.txt) | already-had | already had — D-4 |
| F-22 | historical-replay-signal-vs-noise | 4055f240 left `tools/mutation-sweep.sh:1114` naming a deleted file (`git show 4055f240:tools/mutation-sweep.sh`) | not material | not material — supports the ticket, changes no row |
| F-23 | historical-replay-signal-vs-noise | No CI path-filter miss occurs in this repo's 46 commits (`.github/workflows/install-topology.yml:55`) | not material | not material — the ticket's evidence is from consumer repos |
| F-24 | historical-replay-signal-vs-noise | Consumer-side paths give the largest hit lists, e.g. `verifyctl.sh:145` (fanout-probes/live-hits.txt) | new | became D-4 |
| F-25 | premortem | Under pipefail a capped grep exits 141 on many hits, 1 on none (`run.sh:95`) | new | became D-13 |
| F-26 | premortem | The sibling sections turn every grep error into `(none)` (`run.sh:1098`, `:2194`) | new | became D-13 |
| F-27 | premortem | review_input and step 5 both use `$FIRST..HEAD`, which lists base deletions (`run.sh:1088`) | already-had | already had — D-8 |
| F-28 | premortem | `run: ./src/foo.ts` and `see src/foo.ts.` are not hits under the strict boundary (fanout-probes/pm1) | already-had | became D-3 |
| F-29 | premortem | Without -F, -I and prefix stripping, hit lines break the contract (fanout-probes/pm1) | new | became D-14 |
| F-30 | premortem | Non-ASCII paths need quotePath=false on the diff and on git grep (`run.sh:1088`) | new | became D-14 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Which review sessions get the hits | Pass 2 only, through a new review_input section. Pass 1 and the plain review stay blind. |
    | D-2 | Manual review path | /dev-pipeline:review step 5 gets the same item. |
    | D-3 | Match rule | Full repo-relative path of each deleted file and each rename's old path, tracked files at the head, with a path boundary on both sides. |
    | D-4 | What the review does with a hit | Open each hit. A live reference to the old path is a [blocker] at file:line. History or prose is not a finding. |
    | D-5 | Directories | Files only. A removed directory is not grepped as a directory. |
    | D-6 | Exclusions | The config's plansDir. |
    | D-7 | Output bounds | 20 lines per path, then (… N more). 200 hit lines in total, then (… N more hits in M paths). Line text cut at 200 characters. |
    | D-8 | Diff range for the deleted paths | origin/<base>...HEAD, the PR's own changes. |
    | D-9 | AC-8 and AC-9 tests | Exempt: prompt and skill prose. |
    | D-10 | Selftest home | run-rows-selftest.sh, the I10 block and its rsec helper. |
    | D-11 | Grep failure | terminal env-worktree (exit 2), no review spawned. |
    | D-12 | Shared hit-rule text | A LOCKSTEP pair between run.sh and review/SKILL.md, checked by scripts/check-lockstep-pairs.sh. |
    | D-13 | Review-input section shape | `### Deleted or renamed paths still named at the head`, path line, hits indented as `file:line:text`, `(none)` when empty. |

    Facts held:
    - review_input (run.sh:1086) reads $FIRST..HEAD; its section goes only to pass 2 (run.sh:1353).
    - blind_inputs (run.sh:1401) hands pass 1 and plain the ticket and origin/<base>...HEAD diff, excluding plansDir.
    - plansDir defaults to docs/plans (run.sh:245). A busy path hits 64 files at HEAD, 6 outside docs/plans.
    - env-* terminals exit 2 (run.sh header).
    - git 2.50.1 here supports `git grep -P`; PCRE support on consumer git builds is not verified.
    - The spec-reviewer found no blockers; its warnings became D-3 (boundary), D-7 (total bound), D-8 (diff range), D-9/D-10 (selftest, exemptions).

</details>
