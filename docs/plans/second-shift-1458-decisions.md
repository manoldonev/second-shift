# Decision record — #1458 Review arms are files, and one registered read at the end judges the changes

Receipt: v6

## Summary

All build work lands in the replay kit, `plugins/review-toolkit/evals/review-replay-eval/`. Arm files gain a header, a verified third-party pin and a shipped `/code-review` arm. The grader marks key items that a `- dropped:` or `- decided:` line removed, and score and compare report the counts. `compare` gains an arm pair, a seat verdict, a batch-parity refusal and an anonymized changelog row. `run` gains `--lane-at <sha>` for the end read's baseline. The README states the end-read policy. The build launches no scored or model-billed run.

Open regions: OR-1, the level the `/code-review` arm types (default: the run's effort). OR-2, the result row's format (default: the bench's `k=v` row). OR-3, the shape of the grader's `removed` field (default: a map beside `items`). OR-4, where a relative `plugin-dir:` resolves (default: beside the arm file).

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which kit hosts the arm files | The replay kit, review-replay-eval. The public bench kit stays an outside reference and is not changed. | user-answered | intent |
| D-2 | Split the ticket at about 12 decisions | One ticket and one PR for all of it. | user-answered | intent |
| D-3 | How the kit learns a removal line names a key item | The grader adds an optional per-item `removed: dropped\|decided` beside the unchanged class. `item_score`, E and `calibrate` do not change. `replay.py` counts the line totals by prefix from the verdict text. | user-answered | intent |
| D-4 | Where removal counts land, and whether compare reads them | `score.json` per verdict and per arm, and a `score.md` column, summed over runs. `score --tag` carries them. `compare` prints old and new per graded review. They add no loss test and change no exit code. | user-answered | intent |
| D-5 | How the end read runs the lane as of the last read | A kit option `run --lane-at <sha>`. Today's kit builds a worktree of this repo at that sha. It runs that worktree's own `lane-review.sh`, so the step order, `run.sh`, `plain-review.sh`, the arm prompts and the lane tools all come from that sha. A sha with no `lane-review.sh` is refused before any session. `replay.py`, grading and scoring stay today's. The worktree's tools dir is an allowed root of the void scan. `run_sh` in the batch file names the sha run.sh was read from. Installs and served siblings stay as today. From: F-25 | user-answered | intent |
| D-6 | What the README states | It replaces the per-change read (its opening line and "Did a change lose?") with requirement 3's end-read policy. It adds requirements 2, 4, 5 and 6 as operator rules. No code serves those four. | user-answered | intent |
| D-7 | How a third-party skill arm runs and holds its sha pin | The kit checks the checkout's HEAD against the header's sha before any session, then runs the arm with `--plugin-dir`. The plugin-dir is an allowed root of the void scan. Inputs: header keys `spawn: claude` (required, D-25), `allow: <tools>` (optional, D-27), `plugin-dir: <path>` and `upstream: <repo> @ <sha>` (both required for a third-party arm); then `---` and the prompt (required), which may use `{checkout}`, `{base}`, `{head}`, `{out}`, `{ticket}` and `{effort}`. Outputs: runs as an arm named by its stem, with its upstream sha in each run record. Errors: `run` exits 2 before any session when `git -C <path> rev-parse HEAD` is not the sha, the path is not a git checkout, or only one of `plugin-dir` and `upstream` is given. From: F-10 | user-answered | intent |
| D-8 | Output form of a non-lane arm | The same session runs the skill or command. It then writes its findings in the lane's verdict form: `verdict:`, `## Findings` with `[blocker]`/`[note]` tags, and `## Notes`. One grader grades every arm. Where the form is written is D-28. | user-answered | intent |
| D-9 | Arm identity and what a run records | Names stay the file stem. `run` refuses an arm named `lane`, `plain` or `blind`, and two arms of one run with one name. Each run records the arm file's path, sha256 and upstream sha. From: F-7, F-8, F-27 | user-answered | intent |
| D-10 | Where result rows land and who writes them | A new `changelog.md` in the replay kit. `compare` appends one anonymized row unless `--no-record`. The row holds no case id, repo, PR, ticket key or path. Departs from the ticket's requirement 7: "Result rows land in the bench changelog". The rows land in the replay kit's own changelog. From: F-23, F-24 | user-answered | intent |
| D-11 | The candidate-arm seat rule in compare | `compare --old-arm <a> --new-arm <b>`, both defaulting to `--arm`. With `--tag`, compare also runs the four loss tests on the whole batch. It prints SEAT only on a tagged gain with no whole-batch loss. Widening the tag list stays with #1457. From: F-2, F-3 | user-answered | intent |
| D-12 | What "no loss" means in the ticket, README and row | "No loss" means no drop was caught. A drop of the reported detectable size is caught about half the time. Compare's statistics do not change. Departs from the ticket's requirement 3: "no drop larger than the reported detectable size happened". The text now states the half-the-time bound. From: F-1, F-29 | user-answered | intent |
| D-13 | Batch parity at read time | `compare` exits 2 when the two batches' effort differs or is missing. It prints both CLI versions and run.sh shas in the report and the row. `run` refuses to start with no effort set. The model check is D-29. The batch files it reads are D-30. From: F-11, F-12, F-26 | user-answered | intent |
| D-14 | An AC-n block in the ticket body | Added on the operator's yes: AC-1 to AC-15 under `## Acceptance Criteria`, assembled from these rows. The requirements stay as written apart from the D-10 and D-12 amendments. | user-answered | intent |
| D-15 | How the built-in `/code-review` arm runs | A shipped arm file `arms/code-review.md` types `/code-review <level>` on the replay diff, then transcribes per D-8. Each run records the typed level and the CLI version. The level is under OR-1. Its live behavior is first seen in the operator's read. From: F-11 | user-answered | intent |
| D-16 | Which cases are "the dev cases" of requirement 2 | The replay case set as it stands. A held-out set is new cases kept apart once a finalist exists. README text only, with no set key in the kit. From: F-20 | user-answered | intent |
| D-17 | Test intent for the README criterion | AC-15 is exempt. It is README prose, and the repo forbids prose-presence guards. The review checks it against the diff. | user-answered | intent |
| D-18 | Today's removal accounting | No code in the kit reads or counts removal lines. run: ``grep -c -- "- dropped:\|- decided:" plugins/review-toolkit/evals/review-replay-eval/replay.py plugins/review-toolkit/evals/review-replay-eval/grader.md`` → 0 and 0 | codebase-derived | fact |
| D-19 | Model-billed runs in the build | None. Every test drives the kit with the fake claude in `fixture/fake-claude.sh`. cited (convention): CLAUDE.md:130 | codebase-derived | fact |
| D-20 | Whether an older lane replays through today's `lane-review.sh` | Not safely. The step order changed at 9390d5f4, where `review_prompt` gained the blind draft as its 4th argument. An older run.sh takes the failed rules there. run: `git show bd4f720a:plugins/dev-pipeline/skills/run/run.sh \| grep -n '^review_prompt()'` → 1401: `<pass-1 draft> [<the previous verdict's failed rules, on a re-spawn>]` | codebase-derived | fact |
| D-21 | The level the `/code-review` arm types | Default: the run's effort, through a placeholder in the arm file. Parked under OR-1. Owner: the operator, at the first read with the arm. | deferred | open |
| D-22 | `replay.py run` interface | The current flags plus `--lane-at`, and header arms as `--arms` entries. Inputs: cases, out (required); `--arms` (optional: lane, plain, blind, a prompt `.md`, a header arm); `--lane-at <sha>` (optional); `--runs`, `--start`, `--only`, `--jobs`, `--timeout` as today; REVIEWER_MODEL and an effort, from REPLAY_EFFORT or the user effortLevel (required). Outputs: `runs/<case>-<arm>-<k>.json` with the arm path, sha256, upstream sha and the typed level of the code-review arm; `batch-<time>.json` whose `run_sh` is the sha run.sh was read from. Errors: exit 2 before any session on a reserved or duplicate arm name, an upstream sha mismatch, no effort, no model, or a `--lane-at` sha with no `lane-review.sh` or a run.sh the kit cannot read. | user-answered | intent |
| D-23 | `replay.py compare` interface | The current command plus an arm pair, a seat line, parity and a row. Inputs: old, new (required); `--arm`, `--old-arm`, `--new-arm`, `--tag`, `--no-record`, `--alpha`, `--trials`, `--seed` (optional). Outputs: `compare[-<tag>].md` and `.json` with the removal counts, both CLI versions, run.sh shas and resolved model ids, and under `--tag` both loss-test sets and SEAT or no seat; one row appended to the kit's `changelog.md` on exit 0 or 1 unless `--no-record`. Errors: exit 1 on a loss, under `--tag` in either test set; exit 2 on an effort or `reviewer_model` mismatch or a missing batch file, different case sets, no case graded twice, a `score.json` that predates the counts, or a missing arm; exit 2 appends no row. | user-answered | intent |
| D-24 | Grader output and `score.json` shape | One optional field per item, and counts per verdict and per arm. Inputs: the grader's JSON per review id, with `items` classes and an optional `removed` per item, `dropped` or `decided`. Outputs: per verdict `removed`, `dropped_lines`, `decided_lines`; per arm their sums; a `score.md` column. Errors: `grade` reports a grade problem and exits 1 on a `removed` value other than `dropped` or `decided`. | user-answered | intent |
| D-25 | What routes a file to the header-arm spawn | A header with `spawn: claude`. Any other file stays a prompt arm through `plain-review.sh`, `ticket-only:` headers included. | user-answered | intent |
| D-26 | Whether a header arm's session gets the case's ticket | Yes. The case's `ticket.md` is copied into the work dir and offered as `{ticket}`. | user-answered | intent |
| D-27 | Which tools a header arm's session gets | A per-arm `allow:` key. Its default is `Read,Grep,Glob,Write,Skill,Bash(git *)`. The void scan applies as to every arm. | user-answered | intent |
| D-28 | Where a header arm's verdict comes from | A file at `{out}` that the session writes. No file, or no `verdict:` line in it, records `no-verdict`. | user-answered | intent |
| D-29 | What the model check of D-13 compares | The batch files' `reviewer_model`, the name the operator gave. A difference or a missing value exits 2. Both arms' resolved id sets are printed in the report and the row. A difference between them is a warning. | user-answered | intent |
| D-30 | Which batch files compare reads | Every batch file whose `arms` lists the compared arm. They must agree on effort and `reviewer_model`, within the out and across the pair, or compare exits 2. The row lists each distinct CLI version and run.sh sha. | user-answered | intent |
| D-31 | A whole-batch loss under `--tag` | It exits 1 and withholds SEAT, as a tagged loss does. Both test sets go into `compare-<tag>.md` and `.json`. `compare.md` and `compare.json` stay as they were. | user-answered | intent |
| D-32 | The result row's format, and what cost and case count mean | Parked under OR-2. Owner: the operator, at the first end read. | deferred | open |
| D-33 | The JSON shape of the grader's `removed` field | Parked under OR-3. Owner: the operator, at review. | deferred | open |
| D-34 | Where a relative `plugin-dir:` resolves | Parked under OR-4. Owner: the operator, at review. | deferred | open |
| D-35 | How a header arm's finding on a record-only decision counts | Apart, as "on record-only decisions it never saw", as for every arm but the lane today. The checkout holds the record, but the kit does not point the arm at it. The README says so. Added in build: a header arm is the first arm outside the lane whose session can reach the record. | user-delegated | intent |

Options weighed:

- D-1: (a) replay kit — header arms join run and compare; new spawn path; likely one PR; bench untouched; (b) bench kit — extend the header and add /code-review in bench.py; arms cannot join the end read; two PRs; (c) both kits — one format read by both runners; about 10 files; (d) no new mechanism — keep the bare prompt arm; loses the sha pin and skill or /code-review arms. user-answered chose (a) because the end read and candidate arms run on replay.
- D-2: (a) two slices, counts first — two runs, each one session; (b) one ticket — one run of about 8–10 files, long interview; (c) two slices, arms first — counts land later; (d) counts only now, arms deferred — candidate skill arms wait. user-answered chose (b), against the recommendation (a).
- D-3: (a) grader field — class, E and calibrate unchanged; touches grader.md, grade_problems, tally, the fake grader; (b) fourth class — changes CLASSES, item_score, E, compare and calibrate; (c) no new mechanism — line totals only; loses the key-item count. user-answered chose (a) because E and the October calibration stay comparable.
- D-4: (a) score and compare, report only — no loss test or exit change; (b) score only — the operator diffs two score.md files; (c) score and compare as a loss test — a fifth bar; departs from requirement 3. user-answered chose (a) because it meets requirement 8 and #1531's PM-1 without a gate.
- D-5: (a) `--lane-at <sha>` — kit and environment constant; new flag, test and README; a function mismatch fails loudly; (b) README recipe — no code; a pre-#1556 baseline runs without installs and siblings; (c) recipe that copies today's kit in — the same effect by hand, unrecorded. user-answered first chose (b); asked again with F-25, chose (a) because only the lane then differs. A later question settled the step order: (d) run the old commit's `lane-review.sh` — order, prompts and tools from one commit; relies on its 9 arguments; (e) refuse a sha whose script differs — refuses harmless differences too; (f) no new mechanism — a README line to compare by hand; a skipped check wastes the read. user-answered chose (d) because everything of the lane then comes from one commit.
- D-6: (a) README states the rules — rewrite the two passages and add requirements 2, 4, 5, 6 as operator rules; (b) fix the contradiction only; (c) also build a cost preflight — a new flag or prompt; (d) no new mechanism — leave the README; it keeps telling the operator to read per change. user-answered chose (a) because the README is what the operator reads at launch.
- D-7: (a) local checkout with the sha checked — pin verified, kit stays offline, `--plugin-dir` as the bench does; (b) kit clones at the sha — a network fetch in the kit; (c) record-only pin — unchecked, needs user settings the shim turns off; (d) no new mechanism — inline the skill into a prompt; loses its files, subagents and phases. user-answered chose (a) because the pin is verified offline.
- D-8: (a) the same session transcribes into the verdict form — one grader; (b) the kit parses each tool's native output — a parser per tool; (c) the grader reads native output — blocker vs note becomes a guess and E moves. user-answered chose (a) because the bench's review-lead arm already does this.
- D-9: (a) stem names with refusals and a recorded hash — smallest fix for the probed collisions; (b) a header `name:` key — one more key in every arm file; (c) no new mechanism — overwrites and the lane.md hijack stay. user-answered chose (a) because it closes the collisions the probe found.
- D-10: (a) a replay changelog that compare appends — mirrors bench.py's append unless `--no-record`; (b) the bench changelog with its own row shape — two schemas in one file; (c) compare prints a row to paste — nothing written unless remembered; (d) no new mechanism — hand copy; can leak case ids. user-answered chose (a) because it mirrors bench.py and keeps the bench's schema clean.
- D-11: (a) arm pair plus a seat verdict — one printed verdict applies the ticket's rule; (b) arm pair only — two compares, the operator can misread; (c) out of scope — no seating until a candidate ticket. user-answered chose (a) because it closes the misreading the probe showed.
- D-12: (a) reword the ticket and README — no code, a recorded departure; (b) add a 90%-power figure — a new simulation in compare; (c) leave as written — the overstated bound stays. user-answered chose (a) because the compare itself stays unchanged.
- D-13: (a) refuse effort or model mismatch, report the CLI — enforces the README's stated rule; (b) report only — never refuses; (c) no new mechanism — README prose only; a mismatched pair reads as a lane change. user-answered chose (a) because it enforces the rule and requirement 1's effort.
- D-14: (a) add ACs from the rows — the probe runs and each build outcome gets a test id; a tracker write; (b) record only — no probe and no per-criterion test check. user-answered chose (a) because a large one-ticket record needs the cold read.
- D-15: (a) an arm file that types the command — fits the arm file and transcription; live behavior unproven until the first read; (b) defer the /code-review arm — a departure from requirement 1. user-answered chose (a) because the typed level is the ticket's "typed on every run".
- D-16: (a) today's replay cases — README text only; (b) the bench's 10 dev PRs — needs a bench arm file too; (c) a case-set key in the kit — new mechanism before any held-out case. user-answered chose (a) because requirement 4 adds the held-out set later.
- D-17: (a) exempt — the review checks the README diff; (b) test it anyway — a prose-presence guard the repo forbids. user-answered chose (a) because the repo forbids prose-presence guards.
- D-22: (a) the `run` shape above — flags named in the D-5, D-9, D-13 options; only viable option, assembled from those answers. user-answered chose (a) through D-5, D-9 and D-13.
- D-23: (a) the `compare` shape above — flags named in the D-10, D-11, D-13, D-29, D-30, D-31 options; only viable option, assembled from those answers. user-answered chose (a) through D-4, D-10, D-11, D-13, D-29, D-30 and D-31.
- D-24: (a) the grader and score shape above — the field named in the D-3 option; only viable option, assembled from that answer. user-answered chose (a) through D-3 and D-4.
- D-25: (a) a `spawn:` key routes — mirrors the bench; one more key; existing prompt files keep their route; (b) by shape — a prompt copied from plain-review.md changes route; (c) by directory — a header arm outside `arms/` runs on the wrong spawn. user-answered chose (a) because every existing prompt file stays a prompt arm.
- D-26: (a) ticket given — as the plain arm gets it; (b) no ticket — a completeness candidate cannot run. user-answered chose (a) because requirement 3 names a completeness candidate.
- D-27: (a) a per-arm `allow:` key — one optional key; (b) a fixed list — an arm that needs another tool cannot run. user-answered chose (a) because each arm's needs differ.
- D-28: (a) a file at `{out}` — no file or no verdict line is no-verdict; (b) the session's result text — a skill's text can hold a stray verdict line. user-answered chose (a) because no-verdict is then exact.
- D-29: (a) refuse on the named model, print resolved ids — alias drift shows as a warning; (b) refuse on id sets — refuses arm pairs with other subagent models; (c) refuse on the main id — needs a heuristic to find it. user-answered chose (a) because it does not block seat reads.
- D-30: (a) batches holding the arm — checks exactly the compared runs; (b) all batches in the out — a later candidate batch can block a lane read; (c) the latest batch — earlier runs go unchecked. user-answered chose (a) because it checks the compared runs only.
- D-31: (a) exit 1, inside compare-<tag>.* — one meaning for exit 1, no overwrite; (b) SEAT only, exit as today — a script sees 0 on a whole-batch loss; (c) exit 1 and write compare.* too — overwrites a separate plain read. user-answered chose (a) because exit 1 keeps one meaning.
- D-35: (a) count it apart, as `against()` in replay.py does for every arm but the lane — no new code; an arm that opens the record on its own is not charged for ignoring it; (b) count it as accepted, as for the lane — charges an arm that was never told of the record; (c) strip the record from the checkout — a new step, and the history still holds it. The build chose (a) because the arm is not told of the record.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The level the `/code-review` arm types | reversible-default-and-flag |
| OR-2 | The result row's format, cost and case count | reversible-default-and-flag |
| OR-3 | The JSON shape of the grader's `removed` field | reversible-default-and-flag |
| OR-4 | Where a relative `plugin-dir:` resolves | reversible-default-and-flag |

OR-1 default: the run's effort, through the `{effort}` placeholder in `arms/code-review.md`. The agent chose it beside the operator's D-15 answer. Reversing it costs one line of the arm file.

OR-2 default: the timestamp plus `k=v` segments of `agent-eval-kit/run-eval.py`'s `changelog_row`, under a short header paragraph. Cost is the sum over both compared arms' runs. Case count is the cases compared. The agent chose it from the bench's precedent. Reversing it costs one function; rows already written keep the old form.

OR-3 default: a map beside `items` and `evidence`, `"removed": {"<K>": "dropped"}`. The agent chose it because `items` then keeps its shape for `grade_problems` and `calibrate`. Reversing it costs one grader line and one reader.

OR-4 default: relative to the arm file. The agent chose it because an arm file can live outside the repo. Reversing it costs one line.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12 AC-13 AC-14 AC-15

AC-1: an arm file with `spawn: claude` runs through the header-arm spawn with its `allow` list and `{ticket}`; a prompt file with a `ticket-only:` header still runs through `plain-review.sh`
AC-2: `run` with an arm named `plain`, or two arms with one name, exits 2 and writes no run record
AC-3: a run record holds the arm file's path, its sha256 and the upstream sha
AC-4: a skill arm whose plugin-dir HEAD is not the upstream sha is refused before any session; a matching one runs with `--plugin-dir` and Skill allowed
AC-5: a header arm's verdict-form file at `{out}` is graded; no file, or no `verdict:` line in it, records `no-verdict`
AC-6: the code-review arm's prompt types `/code-review <the run's effort>`, and its run record holds the level and the CLI version
AC-7: a grade with `removed: dropped` keeps the item's class and score; any other `removed` value is a grade problem
AC-8: `score.json` and `score.md` show the removed items and the dropped and decided line totals per arm, and `score --tag` carries them
AC-9: compare prints old and new removal counts per graded review, and its exit code is unchanged by them
AC-10: `run --lane-at <sha>` runs the `lane-review.sh`, run.sh, prompts and tools of a worktree at that sha, where that script's step order differs from today's; it still installs and serves siblings, records that sha as `run_sh`, voids no run for reading the worktree's tools, and fails before any session on a sha with no `lane-review.sh` or a run.sh it cannot read
AC-11: `compare --old-arm lane --new-arm <b>` reads lane from the old out and b from the new out
AC-12: under `--tag`, a tagged gain with a blocker on an untagged control exits 1, prints no SEAT and leaves `compare.md` untouched; a tagged gain with no whole-batch loss prints SEAT
AC-13: compare exits 2 on a different or missing effort or `reviewer_model` in the batches that hold the arm, warns on different resolved ids, and prints both CLI versions and run.sh shas; `run` with no effort exits 2
AC-14: compare appends one row with the listed fields and no case id, repo, PR, ticket key or path; `--no-record` appends none
AC-15: exempt — README prose; the repo forbids prose-presence guards (D-17)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `replay.py run` flags and exit codes | contract (D-22) |
| S-2 | `replay.py compare` flags, exit codes and report | contract (D-23) |
| S-3 | Grader JSON output and `score.json` | contract (D-24) |
| S-4 | Arm file header format | contract (D-7) |
| S-5 | `score.md` removal columns | decided (D-4) |
| S-6 | `compare.md` removal counts, SEAT line, CLI and run.sh lines | decided (D-11) |
| S-7 | The kit's new `changelog.md` rows | decided (D-10) |
| S-8 | The kit's README | decided (D-6) |
| S-9 | The shipped `arms/code-review.md` | decided (D-15) |
| S-10 | The typed `/code-review` level | decided (D-21) |
| S-11 | `replay.py calibrate` | out-of-scope — classes are unchanged, and stored grades lack the optional field. |
| S-12 | The public bench kit | out-of-scope — D-1 keeps it an outside reference. |
| S-13 | The replay row of `docs/testing.md` | out-of-scope — its one-line description stays true. |

## Checks

- `bash scripts/check-eval-model-identity.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: two blockers (which kit; requirement 8's output) and eight warnings, closed by the operator's answers. On the operator's yes, the ticket gained AC-1 to AC-15 and the D-10 and D-12 amendments. The implementability probe ran once: 11 guess-points. The operator answered 5 of them in 7 rows (D-25 to D-31). 3 are folded into D-5 and D-7, and 3 are parked as OR-2 to OR-4.

Split: triggered by two deliverables (arm files, removal counts). codebase-explorer mapped both kits. Not split after D-1 put all work in one kit. At about 12 decisions the operator kept one ticket (D-2).

Explore: done. Read replay.py, grader.md, the kit README, claude-shim.sh, plain-review.sh, fake-claude.sh, the selftest, the bench kit and #1531. Compared run.sh and lane-review.sh at three older shas.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: decision-rule-vs-compare opus 6 · arm-provenance opus 6 · judge-removal-accounting opus 6 · operator-surface-and-ledger opus 6 · premortem opus 6
Tally: rows added 8 · snapshot claims overturned 0 · questions added 4 (D-9, D-12, D-13, D-16)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | decision-rule-vs-compare | The Detectable line states a 50%-power drop, and no code writes a result row (`replay.py:966-970`). | new | became D-12 |
| F-2 | decision-rule-vs-compare | The gain test is reported only and turns into no seat outcome (`replay.py:906-909, :993`). | new | became D-11 |
| F-3 | decision-rule-vs-compare | Under `--tag`, untagged controls drop out, so GAIN reads beside a whole-batch loss (`replay.py:837-841`). | new | became D-11 |
| F-4 | decision-rule-vs-compare | `compare` reads one arm name from both outs (`replay.py:982`). | already-had | already had — D-11 |
| F-5 | decision-rule-vs-compare | No code gates more runs on a loss (`replay.py:970`, README:136). | already-had | already had — D-6 |
| F-6 | decision-rule-vs-compare | The README still describes a per-change read (README:5, :112-114). | already-had | already had — D-6 |
| F-7 | arm-provenance | A run record holds no arm path, content hash or arm sha (`replay.py:472-473`). | new | became D-9 |
| F-8 | arm-provenance | Arm names are stems, so `/tmp/plain.md` and `lane.md` collide with built-ins (`replay.py:349-350`). | new | became D-9 |
| F-9 | arm-provenance | The `--prompt` path allows only Read,Grep,Glob and loads no plugin (`plain-review.sh:111-118`). | already-had | already had — D-7 |
| F-10 | arm-provenance | The bench's `upstream` sha is read by no code (`bench.py:67-76`). | new | became D-7 |
| F-11 | arm-provenance | `/code-review` is refused, and an unset effort runs unrecorded (`replay.py:340-346, :473`). | new | became D-13, D-15 |
| F-12 | arm-provenance | `compare` never reads the batch files, so provenance parity is unchecked (`replay.py:980-993`). | new | became D-13 |
| F-13 | judge-removal-accounting | `blind_text` keeps the `## Notes` removal lines for the grader (`replay.py:608-621`). | not material | not material — confirms D-3 works; changes no decision |
| F-14 | judge-removal-accounting | Only the grader can tie a removal line to a key item (`grader.md:19-23`). | already-had | already had — D-3 |
| F-15 | judge-removal-accounting | Each arm kind writes different removal lines (`pass-1-review.md:39`, `run.sh:1450`). | not material | not material — an arm that writes none reports zero |
| F-16 | judge-removal-accounting | Test-intent `- decided:` lines remove no finding (`run.sh:1531`). | not material | not material — the ticket counts every line |
| F-17 | judge-removal-accounting | The fake grader cannot express a removal yet (`fixture/fake-claude.sh:41-50`). | not material | not material — build detail under AC-7's test |
| F-18 | judge-removal-accounting | The hidden plain-vs-lane JSON gives finding fates (`verdict-join.sh:342-346`). | not material | not material — it maps to blind ids, not key items |
| F-19 | operator-surface-and-ledger | The only changelog is the bench's, written by bench.py (`bench.py:457-467`). | already-had | already had — D-10 |
| F-20 | operator-surface-and-ledger | The replay kit has no case-set notion (`replay.py:49-52`). | new | became D-16 |
| F-21 | operator-surface-and-ledger | Neither kit estimates cost before a batch (`replay.py:1076-1088`). | already-had | already had — D-6 |
| F-22 | operator-surface-and-ledger | Neither kit has a license field (`grep -rni license plugins/review-toolkit/evals/`). | already-had | already had — D-6 |
| F-23 | operator-surface-and-ledger | Case and run outputs name the consumer if copied (`replay.py:968-973`, case.json). | new | became D-10 |
| F-24 | operator-surface-and-ledger | The model-id lint exempts only `changelog.md` and `BASELINE.md` (`check-eval-model-identity.sh:55-63`). | new | became D-10 |
| F-25 | premortem | An old kit at `c6fd46df` lacks install and sibling handling (`git show c6fd46df:…/replay.py`). | already-had | became D-5 |
| F-26 | premortem | `compare` accepts batches of different CLI, effort or model (`replay.py:869-871`). | new | became D-13 |
| F-27 | premortem | Two `SKILL.md` arms share the name `SKILL` and overwrite runs (`replay.py:350`). | new | became D-9 |
| F-28 | premortem | A candidate cannot be seated with today's compare and tags (`replay.py:52, :982`). | already-had | already had — D-11 |
| F-29 | premortem | "No loss" in requirement 3 overstates the 50%-power Detectable line (`replay.py:968`). | new | became D-12 |
| F-30 | premortem | Requirement 8 needs a grader change (`grader.md:21, :32`). | already-had | already had — D-3 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Which kit hosts the arm files | The replay kit, review-replay-eval. The bench stays an outside reference (operator, this session) |
    | D-2 | Arm-file format in the replay kit | open: a header then `---` then the prompt, as the bench's arms/*.md; keys to decide |
    | D-3 | How a third-party skill arm runs, and how its sha pin is held | open: today a prompt arm runs through plain-review.sh with Read,Grep,Glob, project settings, no plugins |
    | D-4 | Output contract of a non-lane arm, so grader.md can grade it | open: grader keys on `[blocker]`, `[note]`, `## Notes` |
    | D-5 | The built-in /code-review arm: invocation, effort level typed, CLI version | open: CLI version and effort are already recorded per run (replay.py:472) |
    | D-6 | Requirement 8 mechanism | open: grader per-item field, or a fourth class; dropped/decided totals parsed by replay.py |
    | D-7 | Where removal counts land, and whether compare reads them | open |
    | D-8 | Which dropped/decided lines count (test-intent decided lines name no finding) | open |
    | D-9 | How the end read pins "the lane as of the last read" | open: the lane arm runs the kit checkout's own run.sh; batch meta records run_sh sha |
    | D-10 | README passages that state a read per change (README:5, "Did a change lose?") | open: requirement 3 contradicts them |
    | D-11 | Result rows (requirement 7): which file, who writes, what is anonymized | open: only changelog is the bench's, written by bench.py |
    | D-12 | Candidate-arm seat rule: compare reads one arm name in both outs; tags are library, cross-repo only | open |
    | D-13 | Requirements 2, 4, 5, 6 | open: read as operator process, nothing to build |

    Facts held:
    - No code in replay.py or grader.md reads or counts `- dropped:` or `- decided:` lines. `score` keeps per verdict only score and against.
    - grader.md:21 grades an argued-away line as miss and a Notes line naming the defect as note-hit.
    - bench.py records no CLI version or effort.
    - The ticket has no AC-n block. No knowledge source is declared.
    - spec-reviewer: two blockers (kit per requirement; requirement 8 undefined output), warnings on README contradiction, baseline pin, compare arm names, changelog anonymization.
    - The build launches no scored run; checks are replay-selftest.sh with fakes (operator, 2026-12-19, requirement 3).

</details>
