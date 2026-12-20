# Decision record — #1549 The replay kit serves installed-source and sibling-checkout reads, and tags cases

Receipt: v6

## Summary

The replay kit installs a case's dependencies and serves its sibling repos in the lane arm's checkout, so the lane review's dependency read can run inside a replay. A read outside the replay voids the run, and the void scan now covers paths and subagent transcripts. Cases carry tags, and `score` and `compare` run on a tag, with a gain test on the tagged cases. The ticket launches no scored run.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which session reads void a run | A tool call that names a path outside the run's work dir, `REPO/plugins/dev-pipeline/tools` and the plugin cache roots of D-20 voids the run. Paths resolve with realpath, relative ones against the session's cwd. D-17 says which inputs are paths, and D-18 how `~` and `$HOME` count. The scan reads each top-level transcript and each `<sid>/subagents/*.jsonl`. The transcript search honors `CLAUDE_CONFIG_DIR`. A session with no transcript found voids the run. Today's network and MCP matches still void, except as D-19 says. From: F-15, F-16, F-17, F-18 | user-answered | intent |
| D-2 | How a case installs its dependencies | An optional `install` argv in case.json. The kit runs it in each lane-arm checkout after the clone and before any session. The kit detects no package manager. | user-answered | intent |
| D-3 | What a failed install records | The run records status `install-failed` and counts as void. `score` counts it in `void`, and `compare` leaves it out of the share of runs graded. | user-answered | intent |
| D-4 | How a sibling's state as of the head date is fixed | The case pins it. Each `siblings` entry names `slug` (owner/repo), `store`, `default_branch` and `sha`. The author picks the sha as of the head date. `check` refuses a sha not held as `refs/keep/<sha>` in the store. | user-answered | intent |
| D-5 | How a sibling is served | A bare copy at `<work>/siblings/<owner>/<repo>.git` holds the default branch at the pinned sha, with HEAD set to that branch. A clone of it sits at `<work>/<repo>`, beside the checkout. Its origin URL is `https://github.com/<slug>`, with `url.<bare>.insteadOf` to the bare copy. The kit must set HEAD: a `git init --bare` repo points HEAD at master. run: `git init -q --bare b.git && git -C b.git symbolic-ref HEAD` → refs/heads/master. From: F-4, F-9 | user-answered | intent |
| D-6 | A case sibling the head's `## Sources` does not list | `check` refuses the case. It reads the head's `.claude/second-shift/qa-context.md` from the store and requires each sibling slug in its `## Sources`, matched as D-23 says. | user-answered | intent |
| D-7 | What `score` and `compare` report on a tag | `score --tag <t>` and `compare --tag <t>` run on the cases carrying t. `score.json` records each case's tags. Tags are a closed set: `library`, `cross-repo`. `compare --tag` adds an E gain test at the 5% upper tail of the same resampled null (D-22). Outputs go to tag-suffixed files (D-21). It is reported and does not change the exit code. A `score.json` without tags, or a tag no case carries, exits 2. From: F-19 | user-answered | intent |
| D-8 | A tagged subset emptied by voids | Under `--tag`, when fewer than 2 tagged cases keep 2 graded reviews in both batches, `compare` exits 2 and names the thin cases. A tagged case thin only in the new batch with at least 2 runs not void stays a coverage loss, exit 1, as today (replay.py:653). From: F-22, F-25 | user-answered | intent |
| D-9 | An unknown key in case.json | `check`, and `run` through it, refuses a case.json top-level key outside the documented set. From: F-24, F-30 | user-answered | intent |
| D-10 | An AC block on the ticket | AC-1 to AC-12 were added to #1549's body, under the four requirements, on the operator's yes. The requirements stay as written. | user-answered | intent |
| D-11 | How AC-12 is tested | Exempt. AC-12 is README and report prose, and no test can prove it. The review checks it from the diff. | user-answered | intent |
| D-12 | Model-billed runs in this ticket | None. The build launches no `run`, `grade` or `calibrate` batch, and no live proving run. Its checks are the kit's selftest with a fake claude. The end read under #1458 requirement 3 is the operator's. | user-answered | intent |
| D-13 | Which arms get the install and the siblings | The lane arm only. Only the lane review session works in the replay checkout and carries the dependency-read rule. Blind sessions read a `git archive` tree. run: `grep -c 'beside the main checkout' plugins/dev-pipeline/skills/run/run.sh plugins/dev-pipeline/skills/run/plain-review.md plugins/dev-pipeline/skills/run/pass-1-review.md` → 1, 0, 0 | codebase-derived | fact |
| D-14 | The review-lead half of the dependency read | Out of scope. The kit has no review-lead arm, so the end read judges the lane half only. run: `grep -n '^ARM_PROMPTS' plugins/review-toolkit/evals/review-replay-eval/replay.py` → 33: plain and blind prompts only | codebase-derived | fact |
| D-15 | The case.json fields this ticket adds | `install`, `siblings` and `tags`, each optional. Inputs: `install` (string array, optional); `siblings` (array of objects with `slug`, `store`, `default_branch`, `sha`, all required, optional array); `tags` (array drawn from `library` and `cross-repo`, optional). Outputs: `check` prints `ok` and exits 0 on a valid case. Errors: `check` prints one line per problem and exits 1 for a malformed field, an unknown top-level key, a sibling sha missing from its store, or a slug missing from the head's `## Sources`. | user-answered | intent |
| D-16 | The `--tag` option of `score` and `compare` | `--tag <t>` restricts each command to the cases carrying t. Inputs: `--tag` (string, optional, `library` or `cross-repo`). Outputs: `score-<t>.md` and `score-<t>.json` for the subset; `compare-<t>.md` and `compare-<t>.json` with the loss tests and the gain test on the subset; the whole-batch files are never overwritten; `score.json` carries each case's `tags`. Errors: `compare` exits 1 on a loss, including a tagged case thin only in new with 2 runs not void, and 0 otherwise. It exits 2 on a `score.json` without tags, a tag no case carries, or fewer than 2 tagged cases with 2 graded reviews in both batches. | user-answered | intent |
| D-17 | Which tool-call inputs the void scan reads as paths | `file_path`, `path`, `notebook_path`, an absolute Glob `pattern`, and each absolute or `../`-escaping token of a Bash command. `/dev/*` and the session's own `<sid>` directory under its config dir do not void. Agent prompts are not scanned. Their subagent's transcript is. | user-answered | intent |
| D-18 | How `~` and `$HOME` count in a Bash command | A token that starts with `~/` or `~user`, or holds `$HOME` or `${HOME}`, counts as outside. `HEAD~1` and `<sha>~2` pass. | user-answered | intent |
| D-19 | A served sibling's github URL in a session command | `github.com/<slug>` in a git command, for a slug the run serves, does not void. Any other github.com text still voids. curl, wget and `gh api` still void on their own words. | user-answered | intent |
| D-20 | The plugin cache root when `CLAUDE_CONFIG_DIR` is set | `plugins/cache` under every config dir the transcript search uses is allowed: `~/.claude*` and `$CLAUDE_CONFIG_DIR`. | user-answered | intent |
| D-21 | Where `--tag` output goes | `score --tag t` writes `score-t.md` and `score-t.json`. `compare --tag t` writes `compare-t.md` and `compare-t.json`. The whole-batch files are never overwritten. `compare --tag` reads the whole `score.json` and filters by tags. | user-answered | intent |
| D-22 | The gain test's tail under a non-default `--alpha` | Fixed at 5%, whatever `--alpha` is. `--alpha` stays the loss tests' knob. | user-answered | intent |
| D-23 | How `check` matches a slug in `## Sources` | Exact owner/repo tokens. Every owner/repo token in the section counts, and an HTTPS or SSH URL reduces to owner/repo, with or without `.git`. A substring does not match. | user-answered | intent |
| D-24 | `score --tag` on a tag no case carries | `score --tag t` exits 2 and writes no file when no case carries t, as `compare --tag` does. Added in build: D-16 names this refusal for `compare` only, and an empty `score-t.*` would read as a scored subset. | user-delegated | intent |
| D-25 | Where a served sibling's URL resolves | From any cwd of a lane session. The lane sessions get each served sibling's `url.<bare>.insteadOf` as git's environment config (`GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_n`, `GIT_CONFIG_VALUE_n`), after any the operator's environment already sets, for the HTTPS, `ssh://git@` and `git@` forms of the slug with and without `.git`. The sibling clone's own config carries the same forms. Added in build: D-19 exempts the URL from every git command because insteadOf serves it locally, but a clone-local insteadOf serves it only inside the clone, so a fetch from the checkout reached GitHub unvoided; the unit is a config key, the insteadOf, set in the sessions' environment. | user-delegated | intent |
| D-26 | A sibling whose clone name collides | `check` refuses a sibling whose `<repo>`, lower-cased, equals another sibling's or a work-dir entry of the run (`origin.git`, `checkout`, `siblings`, `gh`, `state`, `scratch`, `blind`, `blind-out`, `ticket.md`, `lane.log`, `lane.status`, `plain.log`, `install.log`). Added in build: a clone at `<work>/state` hides the lane's results and a clone at `<work>/checkout` fails every lane run, and D-15 lists no refusal for either. | user-delegated | intent |

Options weighed:

- D-1: (a) Narrow roots plus subagent transcripts — more false voids possible, all reported; (b) keep the first answer, whole kit checkout and Claude config dir — a second-shift case reads today's source of itself; (c) narrow roots only — a subagent's outside read goes unseen. No new mechanism: in the first round's options — loses requirement 4. The operator chose (a) because a fan-out finding showed the first answer let today's source through.
- D-2: (a) A case `install` argv — neutral to yarn, npm and pnpm, one install per lane run; (b) detect from the lockfile — the kit must know package-manager flags; (c) install once and copy per run — adds a cache and a stale-cache failure. The operator chose (a) because it stays neutral and the selftest fakes it with one command.
- D-3: (a) Count it as a void — a registry hiccup never reads as a loss; (b) keep build-failed — a random failure can read as a coverage loss; (c) refuse the batch — one bad case stops a batch. The operator chose (a) because README item 4 calls a void a limit of the kit.
- D-4: (a) The case pins a sha — reproducible and checkable, a manual date lookup; (b) the kit resolves by date — needs full history in a store that may be shallow; (c) date with a sha override — two code paths. The operator chose (a) because it matches the refs/keep convention.
- D-5: (a) Bare copy plus insteadOf — both remote views reduce to owner/repo and fetches stay local; (b) local-path remote only — a session may not match it to the slug. No new mechanism: none found — build() serves only the case's own origin (replay.py:171-175). The operator chose (a) because the rule finds siblings by a matching remote.
- D-6: (a) `check` refuses — faithful to the head; (b) the kit patches `## Sources` — the served tree differs from the head; (c) serve anyway — the case silently judges nothing. The operator chose (a) because a replay shows the head as its review saw it.
- D-7: (a) `--tag` plus a gain test — delivers #1458's seat rule now; (b) `--tag` with loss tests only — the smallest change; (c) always report per tag — small subsets detect little. The operator chose (a) because the ticket cites #1458's gain test.
- D-8: (a) Exit 2 under 2 cases — a tag read never passes on an emptied subset; (b) exit 2 on any void-thin case — one case blocks the tag read; (c) no new mechanism, today's Thin and Void lines — loses an exit 0 over an emptied tag. The operator chose (a) because it matches the existing nothing-to-compare refusal. On the probe's question, the operator kept today's exception for a case that fails thin in new.
- D-9: (a) Refuse unknown keys — catches a typo before a batch spends money; (b) unknown keys pass — a misspelled key silently drops the case from the tag read. The operator chose (a) because the tag read depends on cases being tagged.
- D-10: (a) Add an AC block — the review grades against named criteria, one ticket write; (b) keep requirements only — scored by position, no probe. The operator chose (a) because the body is the review's only channel for these choices.
- D-11: (a) Exempt — the review checks the prose from the diff; (b) keep it tested — needs a prose-presence guard that the writing-tests rules forbid. The operator chose (a) because no test can prove a README sentence.
- D-12: fact question — the operator's launch instruction, "having in mind what the board told you", binds #1458 requirement 3: no scored run in this ticket.
- D-15: fact question — the shape assembles the answers of D-2, D-4, D-6, D-7 and D-9, and the operator approved it as the text of AC-1, AC-3, AC-4 and AC-5.
- D-16: fact question — the shape assembles the answers of D-7 and D-8, and the operator approved it as the text of AC-6, AC-7 and AC-8.
- D-17: (a) path fields plus Bash tokens, exempting /dev and the session's own dir — a rare /usr/bin token voids; (b) the literal three roots — `2>/dev/null` and tool-results read-backs void many runs; (c) every string in the input — prompts and patterns quote paths, many false voids. The operator chose (a) because the literal rule voids routine runs unseen.
- D-18: (a) word-initial `~` and any `$HOME` form — `HEAD~1` passes; (b) any `~` or `$HOME` — every `HEAD~1` voids. The operator chose (a) because it is the evident intent.
- D-19: (a) exempt served slugs in git commands — no misfire on the served read, a little more scan logic; (b) no new mechanism, the literal github.com match — a typed served URL voids, rarely. The operator chose (a) because insteadOf serves that command locally.
- D-20: (a) the same config dirs as the transcript search — consistent with AC-10; (b) the literal `~/.claude*` only — a non-default config dir voids its cache reads. The operator chose (a) because both ACs should name the same dirs.
- D-21: (a) tag-suffixed files — whole-batch files never overwritten; (b) the same file names — a tagged read changes what the next untagged compare reads. The operator chose (a) because the end read runs both compares on the same outs.
- D-22: (a) fixed 5% — matches #1458's seat rule; (b) follows `--alpha` — one knob, the seat bar can move off 5%. The operator chose (a) because #1458 states about 5%.
- D-23: (a) exact owner/repo tokens — a few lines of parsing; (b) substring — acme/web passes for acme/web-admin. The operator chose (a) because a substring match admits the wrong repo.
- D-24: (a) exit 2 with no file — matches `compare --tag` and the kit's other refusals; (b) write empty `score-t.*` and exit 0 — a typo'd or unused tag reads as a scored subset with zero runs. The build chose (a) because it matches the refusal D-16 states for `compare`.
- D-25: (a) the insteadOf in the lane sessions' git environment config — a served URL reads the bare copy from any cwd, and a session that strips the environment runs a command that does not start with `git`, which still voids; (b) void a served URL outside the clone — needs the command's effective cwd, which `-C`, `cd` and subshells hide, so it misfires both ways; (c) no new mechanism, the clone-local insteadOf at plugins/review-toolkit/evals/review-replay-eval/replay.py:279 — a fetch of the served URL from the checkout reaches GitHub while the scan exempts it. The build chose (a) because it makes D-19's premise true wherever the session runs git.
- D-26: (a) `check` refuses the colliding name, case-insensitively — the author renames nothing, the case is simply not servable, caught before a batch spends money; (b) serve siblings under `<work>/siblings/` only — breaks the beside-the-checkout place that D-5 and AC-3 fix; (c) no new mechanism, today's `check` at plugins/review-toolkit/evals/review-replay-eval/replay.py:105 — a `state` sibling silently voids every lane run and a `checkout` one fails each build. The build chose (a) because it is the fix the review named and keeps D-5's layout.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10 AC-11 AC-12

AC-1: a case with an `install` argv gets it run in its lane-arm checkout before any session, and a plain or blind arm runs no install
AC-2: an install that exits non-zero records `install-failed`, which `score` counts as void and `compare` leaves out of the share graded
AC-3: in a served sibling clone, `git ls-remote --symref origin HEAD` names the default branch and `git fetch origin <default>` sets FETCH_HEAD to the pinned sha
AC-4: `check` refuses a case whose sibling sha is missing from its store, or whose slug is not an exact owner/repo token of the head's `## Sources`
AC-5: `check` refuses a tag outside `library` and `cross-repo`, and a case.json top-level key outside the documented set
AC-6: `score --tag t` and `compare --tag t` judge only the tagged cases into `score-t.*` and `compare-t.*`, leave the whole-batch files untouched, and `compare --tag` exits 2 on a pre-tag `score.json` or a tag no case carries
AC-7: `compare --tag` reports a gain when the tagged E rises past the 5% upper tail under any `--alpha`, and the gain leaves the exit code unchanged
AC-8: under `--tag`, fewer than 2 tagged cases with 2 graded reviews in both batches makes `compare` exit 2 and name the thin cases, while a tagged case thin only in new with 2 runs not void exits 1
AC-9: a run whose top-level or subagent transcript holds a read outside the allowed roots, through a path field, a Bash token, a word-initial `~`, `$HOME` or a symlink, is void, while `/dev/null`, its own `<sid>` dir and `HEAD~1` are not
AC-10: a run with a session whose transcript is not found under `CLAUDE_CONFIG_DIR` is void
AC-11: a run that reads the lane checkout's `node_modules`, a served sibling clone and `verdict-check.sh`, and names a served sibling's github URL in a git command, is not void
AC-12: exempt — README and report prose; no test can prove it

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | case.json `install`, `siblings`, `tags` fields | contract (D-15) |
| S-2 | `score --tag` and `compare --tag` options and exit codes | contract (D-16) |
| S-3 | A run record's `install-failed` status | decided (D-3) |
| S-4 | The served sibling clone and bare copy under the work dir | decided (D-5) |
| S-5 | The Void line and the void scan's verdict per run | decided (D-1) |
| S-6 | compare.md and compare.json gain test and tag refusals | decided (D-7) |
| S-10 | The tag-suffixed score and compare files | decided (D-21) |
| S-7 | The README's case fields and "Did a change lose?" item 4 | decided (D-10) |
| S-8 | Install and siblings in the plain and blind arms | decided (D-13) |
| S-9 | A review-lead arm in the kit | out-of-scope — the kit has no review-lead arm, and the ticket adds none. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with one blocker and five gaps, each settled in the interview. The interview added AC-1 to AC-12 to the body on the operator's yes. The probe named 8 guess-points and no absent or changed AC. The operator answered each one, and AC-4, AC-6 to AC-9 and AC-11 were rewritten in place to match. The board's testing plan (#1458 requirement 3) binds the record: no scored run.

Split: not triggered. No epic label, and one deliverable: the kit serves #1462's reads. The tags have no use until those cases exist.

Explore: done. Read replay.py, lane-review.sh, claude-shim.sh, the fake claude, the selftest, plain-review.sh, run.sh's review allowlist and dependency-read block, and #1458 and #1462.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: session-reach-walk opus 6 · as-of-fidelity opus 6 · void-scan-adversary opus 6 · tagged-subset-statistics opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 2 (D-8, D-9)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | session-reach-walk | Blind sessions read a `git archive` tree that holds no `node_modules` and no `.claude` (`plain-review.sh:61-66`). | already-had | already had — D-13 |
| F-2 | session-reach-walk | Only the lane review session's prompt holds the dependency-read block (`run.sh:1452-1460`). | already-had | already had — D-13 |
| F-3 | session-reach-walk | The lane review runs with cwd and MAIN_ROOT at the checkout, so beside it is the work dir (`lane-review.sh:27`). | already-had | already had — D-5 |
| F-4 | session-reach-walk | A bare origin built by `git init --bare` has HEAD at master, so `ls-remote --symref` prints nothing (`replay.py:171-175`). | new | became D-5 |
| F-5 | session-reach-walk | VIOLATION_RE misses local reads outside the replay (`replay.py:47`). | already-had | already had — D-1 |
| F-6 | session-reach-walk | `url.insteadOf` keeps a github remote URL while fetches resolve to a local bare copy (probe). | already-had | already had — D-5 |
| F-7 | as-of-fidelity | A case carries no date, and author and committer dates can differ (`replay.py:70`). | already-had | already had — D-4 |
| F-8 | as-of-fidelity | A dated pick in a shallow store returns nothing with exit 0 (probe). | already-had | already had — D-4 |
| F-9 | as-of-fidelity | Fetching the served branch pins FETCH_HEAD, but only when HEAD points at that branch (`run.sh:1456`). | new | became D-5 |
| F-10 | as-of-fidelity | `Bash(git *)` lets a fetch in the operator's real clone reach the network unseen (`run.sh:1602`). | already-had | already had — D-1 |
| F-11 | as-of-fidelity | `npm ci` needs a lockfile, scripts run by default, and the session has no npm grant (`run.sh:1602`). | already-had | already had — D-2 |
| F-12 | as-of-fidelity | The served sibling's place and remote are open, beside a checkout at `<work>/checkout` (`replay.py:171`). | already-had | already had — D-5 |
| F-13 | void-scan-adversary | A path-prefix rule with work-dir, cache and tools roots flags all nine outside shapes (probe `rule.py`). | already-had | already had — D-1 |
| F-14 | void-scan-adversary | The scan skips `<sid>/subagents/*.jsonl`, and the lane allows Agent (`replay.py:248`). | already-had | already had — D-1 |
| F-15 | void-scan-adversary | A missing transcript counts as clean, and the glob ignores CLAUDE_CONFIG_DIR (`replay.py:248-250`). | new | became D-1 |
| F-16 | void-scan-adversary | A node_modules symlink or a `$HOME` path escapes a lexical prefix rule (probe). | new | became D-1 |
| F-17 | void-scan-adversary | Allowing the whole kit checkout or `~/.claude` lets a second-shift case read today's source (`run.sh:1517`). | already-had | became D-1 |
| F-18 | void-scan-adversary | Recorded paths may carry `/tmp` or `/private/tmp` (`lane-review.sh:24-25`). | new | became D-1 |
| F-19 | tagged-subset-statistics | compare reads only score.json, which has no tags, and a pre-tag file needs a refusal (`replay.py:549-552`). | new | became D-7 |
| F-20 | tagged-subset-statistics | A tagged subset of 4 cases detects only a drop above 56% of E (probe `detect.py`). | not material | not material — shown in D-7's question; changes no rule |
| F-21 | tagged-subset-statistics | #1458's tagged rule is a gain test, and compare has loss tests only (`replay.py:656`). | already-had | already had — D-7 |
| F-22 | tagged-subset-statistics | The thin and exit-2 rules run over the whole case set, not a subset (`replay.py:650-654`). | new | became D-8 |
| F-23 | tagged-subset-statistics | On a subset with no control, the control-blocker test passes vacuously (`replay.py:516`). | not material | not material — the control test stays as is |
| F-24 | tagged-subset-statistics | `check` accepts any `tags` value today (`replay.py:68-89`). | new | became D-9 |
| F-25 | premortem | Tagged cases can vanish through voids while compare exits 0 (`replay.py:688-699`). | new | became D-8 |
| F-26 | premortem | The scan never opens subagent transcripts, and the selftest never runs it (`replay.py:245-250`). | already-had | already had — D-1 |
| F-27 | premortem | A local-path sibling remote matches no `## Sources` slug (`run.sh:1456`). | already-had | already had — D-5 |
| F-28 | premortem | A dated pick fails silently on a shallow store (`README.md:17-18`). | already-had | already had — D-4 |
| F-29 | premortem | An install per run against the live registry fails as build-failed, not void (`replay.py:268-280`). | already-had | already had — D-3 |
| F-30 | premortem | `check` ignores a misspelled new key (`replay.py:68-89`). | new | became D-9 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | Which reads void a run (req 4): roots inside the replay, tools scanned, global-install patterns | open — ask |
    | Q-2 | How a case installs its dependencies (req 1): case command vs lockfile detection; arms; caching | open — ask |
    | Q-3 | Status of a failed install (req 1) | open — ask; today build-failed counts as attempted, not void |
    | Q-4 | Sibling state (req 2): the case pins a sha, or the kit resolves by date | open — ask |
    | Q-5 | How a sibling is served (req 2): owner/repo remote via url.insteadOf vs a local-path remote | open — ask |
    | Q-6 | A head whose qa-context.md has no ## Sources for a case sibling | open — ask |
    | Q-7 | What score and compare report on a tag (req 3): --tag filter, loss vs gain test, closed vs free tags | open — ask |
    | Q-8 | Add an AC block to the ticket | open — ask |
    | Q-9 | Subagent transcripts in the void scan | open — ask |

    Facts held: the lane review allows Bash(git *); blind sessions read a git archive tree with no node_modules;
    violations() reads only <sid>.jsonl and subagent transcripts live under <sid>/subagents/; the fake claude writes
    no transcript; README item 4 and compare's Void line call a served read a void; siblings come from qa-context.md
    ## Sources, found beside MAIN_ROOT=$WT; the kit has no review-lead arm; no scored run in this ticket.

</details>
