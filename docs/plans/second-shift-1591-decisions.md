# Decision record — #1591 The replay kit runs review-lead as an arm, so that a change to it can be measured

Receipt: v6

## Summary

The replay kit gets a built-in arm named `review-lead`. It runs the skill from this checkout or from the `--lane-at` commit, with the ticket, the PR and the installs that the case holds. Each run records whether the blind review, the join and the format check ran. The cost and the reach check cover the seats and the blind review. Cases can carry three new tags. Every other header arm gets the same installs, sibling repos and local `gh`.

Open regions: none.

Provenance legend: `user-answered` = the operator answered this question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the replays cover review-lead | Yes. The operator asked for review-lead replays on 2026-12-22 and added them to #1565. | user-answered | intent |
| D-2 | How the arm is named and pinned | A built-in arm `review-lead`. It uses `a.lane_repo`: this checkout, or the `--lane-at` worktree. No new flag. One worktree gives the old lane and the old review-lead. The run record's `upstream_sha` is that commit. The name is reserved, as `lane` is. | user-delegated | intent |
| D-3 | The run command's interface | `replay.py run <cases> <out> --arms review-lead [--lane-at <sha>]`. Inputs: cases and out (required), `--arms`, `--lane-at` and today's other flags (optional), REVIEWER_MODEL and an effort (required). Outputs: `runs/<case>-review-lead-<k>.json` with today's keys, plus `steps` (`blind`, `join`, `format`, each true or false), `seats` (a sorted list of agent types) and `unpriced` (session ids). Its `status` is `ok`, `incomplete`, `no-verdict`, `install-failed` or `build-failed`. Errors: exit 2 before any session on what `run` refuses today, and on an arm file named `review-lead`. | user-delegated | intent |
| D-4 | Where the prompt is, and what it says | `arms/review-lead.md`, a header arm file, always read from this checkout. It tells the session to run the skill `review-toolkit:review-lead` on PR `{pr}`, base `{base_branch}`, ticket `#{issue}`. It names `{scratch}` as `<scratch dir>`. It says that no person answers, that no Figma connector, browser or running app exists, and that files are written with the Write tool. It gives no review instruction. | user-delegated | intent |
| D-5 | Which tools and plugins the session gets | `allow: Read,Grep,Glob,Write,Edit,Skill,Agent,Workflow,Bash`. `--plugin-dir` twice: `plugins/review-toolkit` and `plugins/design-toolkit` of the pinned checkout. `AskUserQuestion` and the web tools stay off. `--max-turns 150` and the timeout stay. | user-delegated | intent |
| D-6 | Background tasks for this arm | On. The session's env drops `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and sets `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS` to the arm's timeout, so `-p` waits for the Workflow and the plain review. The other header arms keep today's setting. The value goes in `--settings`, where today's value is. | user-delegated | intent |
| D-7 | How the nested plain review is held inside the run | The session's env sets `PLAIN_CLAUDE` to the kit's shim, and `TMPDIR` and `CLAUDE_CODE_TMPDIR` to `<work>/tmp`, so the CLI's own task output files are inside the run too. It drops `SECOND_SHIFT_DEV_PIPELINE_ROOT`. The shim adds `--model $REPLAY_MODEL` to a call that names no model. The shim also adds a new `--session-id` to a call that has none, and appends that id to the file `$REPLAY_SESSIONS` names. The kit sets both variables for this arm only. `tmp` joins `WORK_ENTRIES`. | user-delegated | intent |
| D-8 | What `gh`, the ticket and the PR hold | The lane's local `gh`, through `write_gh`. The PR body stays empty and there are no comments, as in the lane arm. The issue number is the digits at the end of the case's `issue`, for each header arm. | user-delegated | intent |
| D-9 | What the kit changes in the checkout's config | For each header arm, when the checkout's `.claude/second-shift.config.json` names a tracker other than `github`, the kit sets its `tracker` to `{"type": "github"}` and marks the file `skip-worktree`. When the case has a record and the config's `paths.plansDir`, or its default `docs/plans`, is not the directory that the kit's `plans_dir` returns, the kit sets it the same way. So review-lead finds the record, and its blind review does not. A config file that the kit has to create goes in the checkout's `.git/info/exclude`. The diff under review is of commits, so it does not change. | user-delegated | intent |
| D-10 | The checkout of the review-lead arm | Installs and sibling repos are served as in the lane arm, and a failed install is a void. No stub record is committed, because review-lead has its own rules for a PR with no record. | user-delegated | intent |
| D-11 | Which file is the verdict | `<work>/scratch/report.md`, the file that review-lead's join writes and its checker reads. A void round writes none, so it is a `no-verdict` run. | user-delegated | intent |
| D-12 | How the steps are proven | `blind`: `status` in `<work>/tmp/plain-review-<head>` reads `ok`. `join`: `report.md` holds the hidden `<!-- plain-vs-lane:` line. `format`: a Bash call in the lead's transcript names both `verdict-check.sh` and the pinned checkout's path, and that checkout's `verdict-check.sh` exits 0 on `report.md` when the kit runs it. | user-delegated | intent |
| D-13 | What an incomplete run counts as | Status `incomplete`, with the missing steps in `detail`. The text is kept but not graded. It is no void, so it lowers `compare`'s share of runs graded. A blind review that timed out makes the run incomplete. `seats` lists each distinct `*-reviewer` agent type that has a transcript below `<sid>/subagents`, from its `agent-*.meta.json`. It makes no run incomplete, because a round may choose no seat. | user-delegated | intent |
| D-14 | What the reach check reads | For every arm: each `*.jsonl` below `<sid>/subagents`, at any depth. For this arm the `plugins/` directory of the pinned checkout is inside the replay, and the rest of that repo is not. | user-delegated | intent |
| D-15 | What counts as a network reach | For every arm: the tool's name, a `Monitor` socket, and the `command` of any tool that runs one, `Bash` and `Monitor` among them. The text that another tool carries no longer counts. The pattern argument of a search program (`grep`, `rg`, `awk`, `sed`, `perl`, `ruby`, a git search option) is no path, whatever word it holds. Its file arguments, its `-f` file and its redirects are. Any other absolute word in a shell command counts as a path only when its first directory exists at the root of the disk, or can once the shell expands it: brace lists are expanded first, and a glob or a variable there is matched against the root. A quoted glob is read as an unquoted one. A bare `/` still counts. The other path rules do not change. Changed in build: the scan gets a new abstraction, a table of search programs and the options that hold their patterns, because a pattern such as `//` or `/private/` names a directory that exists, `Monitor` runs shell commands too, and `ls /*` reads outside the replay although no directory has that name. | user-delegated | intent |
| D-16 | Which sessions the cost covers | The lead and the blind review, each from its result file under the work directory. The seats run inside the lead's process. `sessions` holds the lead's id, the ids in `$REPLAY_SESSIONS` and the ids of the result files, each once. An id with no result file is in `unpriced`, and its transcript is scanned. A lead that left no result file and no transcript is not in `sessions`. That run is `no-verdict` and not a void, so a version that fails at launch lowers the share graded. An id from `$REPLAY_SESSIONS` with no result file and no transcript is in `unpriced` and is no violation. Its run is `incomplete`. | user-delegated | intent |
| D-17 | A header session that runs past the timeout | The kit sends SIGTERM, waits up to 10 seconds, then kills. The CLI ends its own commands on SIGTERM, so the nested review does not run on. | user-delegated | intent |
| D-18 | Which tags are added | `naming`, `layout` and `comment`, in `TAGS`. The tags of #1565's candidate arms are not added, because that ticket leaves them to the operator. | user-delegated | intent |
| D-19 | How a `[note]` on a naming, layout or comment item scores | In full, when the item has weight 1. `item_score` and `grader.md` do not change. The README tells the author to give such an item weight 1. It also says not to list a name, a layout or a comment under `accepted`, since review-lead may report it although a decision fixed it. Changed in build: the row left out a comment, which AC-8 names. | user-delegated | intent |
| D-20 | Findings on a record-only decision | Counted against review-lead, as against the lane. `against` gets `sees_record` true for both arms. | user-delegated | intent |
| D-21 | The grader's input | No change. Both versions write the lane's verdict form, and `blind_text` drops the lines that name an arm. run: `git show aa6d41e1:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -c 'Line 1 is exactly .verdict: approve. or .verdict: needs-work.'` → 1, and 1 at main | codebase-derived | fact |
| D-22 | Whether the old review-lead fits | It does. run: `git show aa6d41e1:plugins/review-toolkit/skills/review-lead/SKILL.md \| grep -cE 'verdict-join.sh. "<scratch dir>/lead-report.md"\|verdict-check.sh" "<scratch dir>/report.md"'` → 1, and `git cat-file -e aa6d41e1:plugins/review-toolkit/evals/review-replay-eval/lane-review.sh` → exit 0 | codebase-derived | fact |
| D-23 | The Workflow tool under `claude -p` | It runs there when `Workflow` is allowed. The bench kit runs review-lead so. run: `grep -cE '^(allow:.*Workflow\|bgwait: 1)' plugins/review-toolkit/evals/code-review-bench-eval/arms/review-lead-standalone.md` → 2 | codebase-derived | fact |
| D-24 | Which copy of a plugin loads | The `--plugin-dir` copy replaces an installed plugin of the same name, unless managed settings lock it. The path test in D-12 catches a locked one. cited (convention): plugins/review-toolkit/evals/code-review-bench-eval/bench.py:210 | codebase-derived | fact |
| D-25 | Test intent of AC-8 | Exempt. It is README prose. The operator answered for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-26 | What only a real run can prove | Two post-merge checks, PM-1 and PM-2 in the ticket, one unscored run each. The build launches no real session. | user-delegated | intent |
| D-27 | Order with #1216 | None. #1216 edits `review-lead/SKILL.md` and its checklist, and this build edits only the kit. The step proofs use files that #1216 does not change. | user-delegated | intent |
| D-28 | What the other `spawn: claude` arms are served | The same as review-lead, through one path for the header kind: `install`, `siblings`, the git settings that serve a sibling's URL, and `write_gh`. A failed install is a void. No stub record is committed. The arm file needs no new key, and `arms/code-review.md` does not change. An arm that is to call `gh` names `Bash(gh *)` in its `allow`. The `plain`, `blind` and prompt-file arms get nothing new. | user-delegated | intent |
| D-29 | How `compare` tells served runs from older ones | Each header run records `served: true`, also when its status is `install-failed` or `build-failed`. Runs of one arm must agree on it in each out, and across the two outs when both name the same arm. A missing key is its own value, so two older outs still compare. Inputs: the two outs and arm names, as today. Outputs: today's report. Errors: exit 2 before any comparison on a mix, naming the arm and the out to run again. | user-delegated | intent |
| D-30 | Whether `sees_record` follows for a header arm that can open the record | No. It stays true for the lane and review-lead only. The kit does not point the other arms at the record or tell them that it binds. Their findings on a record-only decision stay in the `accepted_unseen` count, which `score` prints. | user-delegated | intent |

Options weighed:

- D-1: fact question — the operator said that the replays should cover review-lead, and chose to add it to #1565.
- D-2: (a) No new mechanism: a built-in arm on `--lane-at` — one command and one worktree for both arms; `--lane-at` also moves the lane when both arms are named; (b) an arm file with `plugin-dir` and `upstream` — a person makes each checkout and edits a sha by hand, and the kit still needs every fix below; (c) a new `--lead-at` flag — the two arms can differ in sha, but two outs already do that. The agent chose (a) because the kit already does this for the lane.
- D-3: (a) new keys and one new status — a reader of the old keys sees no change; (b) a second record file — two files for one run. The agent chose (a) because `score` already reads one file for each run.
- D-4: (a) a prompt file read from this checkout — both shas get the same words; (b) the prompt in `replay.py` — it is harder to read and to hash. The agent chose (a) because the run record already holds the hash of an arm file.
- D-5: (a) all of `Bash` — a denied command cannot weaken a review unseen, and the reach check still reads each command; (b) a list of commands — review-lead's blocks are compound and its seats write their own, so some would be denied. The agent chose (a) because the checkout is a throwaway and `gh` is local.
- D-6: (a) background on, with a wait ceiling — review-lead runs as written; (b) background off, as today — the skill's own `run_in_background` steps then cannot run as written. The agent chose (a) because the bench kit runs review-lead this way.
- D-7: (a) env values and one shim rule — no change to review-lead or dev-pipeline; (b) an `--out` flag in review-lead's block — it changes the skill under test and cannot reach the old sha. The agent chose (a) because the old version must run too.
- D-8: (a) the lane's local `gh` — one source for both arms; (b) paste the ticket in the prompt — the seat that fetches the ticket itself would fail. The agent chose (a) because that seat runs on each ticket.
- D-9: (a) rewrite the tracker in the checkout — every reader sees it, the seats too; (b) `SECOND_SHIFT_CONFIG` with a copy — the scope seat reads the file in the repo and would look for Jira; (c) a fake Jira connector — a new server to build. The agent chose (a) because it reaches every reader.
- D-10: (a) serve as the lane does, with no stub record — what a person's checkout has; (b) a bare checkout, as other header arms get — the installed-source check of the new version could not run. The agent chose (a) because that check is part of what is measured.
- D-11: (a) `report.md` itself — no copy step that can change it; (b) a copy to `{out}` — a session can rewrite it. The agent chose (a) because it needs no trust.
- D-12: (a) files, the transcript and a second run of the checker — no model words count; (b) read the report's own lines — a session can write them. The agent chose (a) because the ticket asks for evidence.
- D-13: (a) ungraded and counted — a version that skips a step more often shows a loss; (b) a void — the kit would hide it; (c) graded and marked — it is read as a weaker review. The agent chose (a) because the ticket excludes (c).
- D-14: (a) every depth — the seats are read; (b) today's one level — no seat of a Workflow is read. The agent chose (a) because seats have Bash.
- D-15: (a) a table of search programs that says which argument is the pattern — a pattern never voids a run and a file argument still does, but a program that is not in the table keeps the first-directory test; (b) No new mechanism: the first-directory test alone, `on_disk` at plugins/review-toolkit/evals/review-replay-eval/replay.py:633 — paid runs are lost for `grep '//'` or `awk '/private/'`; (c) a scan of the whole tool call, as before — paid runs are lost for a word in a report too; (d) count a word only when the whole path exists — `//` and `/private/` exist, so they still void. For a glob, a brace list or a variable in the first directory: (e) expand it against the root — `ls /*` voids and `/old*/` does not; (f) count every such word — a pattern such as `/old[0-9]+/` in a `node` call voids a paid run. the build chose (a) because it is the only one that tells a pattern from a file by its place and not by its text, and (e) because it keeps the first-directory test for them.
- D-16: (a) the result files, with the gaps named by the id that the shim gives — exact where a file exists; (b) sums from transcripts — new pricing code. The agent chose (a) because the kit already adds up result files.
- D-17: (a) SIGTERM first — a few lines; (b) kill at once, as today — the nested review can go on and spend. The agent chose (a) because this arm starts a second process.
- D-18: (a) three tags — the classes that #1216 targets; (b) also the three that #1565 names — it decides an open item of the operator. The agent chose (a) because (b) is one line later.
- D-19: (a) No new mechanism: weight 1 by an authoring rule — an author can forget it; (b) a per-item `note` flag — a new key field and a new scoring rule. The agent chose (a) because weight 1 already counts a note in full. For the `accepted` rule: (a) all three kinds — as AC-8 says; (b) a name and a layout only — a finding on a comment would count as a loss. The build chose (a) because AC-8 names all three.
- D-20: (a) treat review-lead as the lane — it reads the record; (b) leave it — its findings on accepted decisions would drop out of the loss test. The agent chose (a) because (b) hides a harm.
- D-25: (a) exempt — the review reads the README against the diff; (b) a selftest that greps the README — the repo forbids it. The agent chose (a) because the operator delegated wording-only skips.
- D-26: (a) two post-merge checks — the operator pays for two runs; (b) a real run in the build — a lane build cannot launch one. The agent chose (a) because the scored batch must not be the first real run.
- D-27: (a) any order — no shared file; (b) #1216 first — it delays the arm for no gain. The agent chose (a) because the arm runs any commit.
- D-28: (a) all header arms, on review-lead's path — less code than a special case, and one install more for each run; (b) an opt-in header key — a forgotten key gives an unfair read that no one sees; (c) No new mechanism: leave it — the lane alone reads installed source, so its gain on tagged cases is partly the kit's. The agent chose (a) because the read compares these arms with the lane.
- D-29: (a) a recorded key and a refusal — a stale out fails loudly; (b) a line in the report — easy to miss, and the loss test still runs; (c) No new mechanism: a README warning — nothing checks it. The agent chose (a) because `compare` already refuses a mix of efforts or models.
- D-30: (a) No new mechanism: count them apart, as today — the number is printed, and a loss test leaves it out; (b) count them against the arm — it is charged for a rule that no one gave it, and a seat in the lane would have the lane's judge filter them. The agent chose (a) because opening a file by chance is not being told that it binds.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: the arm runs review-lead's scripts from this checkout, and from the older commit with `--lane-at`; the run record holds that sha, and `compare --arm review-lead` accepts the two outs
AC-2: a run whose session skips the blind review, the join or the format check records that step false and the status `incomplete`, is not graded, and lowers the share of runs graded
AC-3: the cost is the sum of the lead's and the blind review's result files, a read outside the replay in a Workflow seat's transcript or in the blind review voids the run, a blind review killed before its result file is in `unpriced` and is scanned, a lead that dies at launch is `no-verdict` and no void, and a blind review that dies at launch makes the run `incomplete` and no void
AC-4: a case tagged `naming`, `layout` and `comment` passes `check`, and `score --tag naming` and `compare --tag naming` read it
AC-5: one run of the arm with the fake `claude` drives the pinned checkout's own plain review, join and checker to an `ok` run with three true steps
AC-6: on a Jira case the session's `gh issue view <number>` returns the case's ticket, its config reads `github`, the installs and siblings are on disk, a case whose record is outside the config's plans directory gets that directory in its config, a case with no record has no added commit, and a finding on a record-accepted decision counts against the arm
AC-7: a tool call whose text mentions `github.com` or whose Bash command holds a pattern such as `/old/` leaves the run clean, and a Bash `curl` or a read of a real path outside the replay voids it
AC-8: exempt — README prose only; the review reads the diff (D-25)
AC-9: the blind review's `claude` call carries `--model` with the reviewer model and the project setting sources, two runs of one case write two different blind directories, and the lead's session has background tasks on with a wait ceiling equal to the timeout
AC-10: a `spawn: claude` arm file's session starts with the installed packages in its checkout and the sibling clone beside it, its `gh issue view` returns the case's ticket, its run says `served: true`, a failed install is a void whose record says `served: true` too, `compare` exits 2 when one arm is served in one out and not in the other, and its finding on a record-only decision stays in `accepted_unseen`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `replay.py run --arms review-lead`, its record and exit codes | contract (D-3) |
| S-2 | The case `tags` field and the `--tag` values | decided (D-18) |
| S-3 | `arms/review-lead.md`, the prompt | decided (D-4) |
| S-4 | The run's printed line, with an incomplete run's missing steps | decided (D-13) |
| S-5 | The reach check's results for the other arms | decided (D-15) |
| S-6 | The kit's README | decided (D-19) |
| S-9 | What an arm file with `spawn: claude` finds in its checkout and `gh` | decided (D-28) |
| S-10 | `compare`'s refusal of a mix of served and older runs | contract (D-29) |
| S-7 | `compare`'s report | out-of-scope — it already prints the sha, the models and the share graded. |
| S-8 | The post of a review to a PR | out-of-scope — review-lead makes no offer when no person answers. |

## Checks

- `bash scripts/check-eval-model-identity.sh`

## Intake steps

Requirements: the ticket body, rewritten by this intake after a trace of a review-lead run through the kit. spec-reviewer: two blockers (no criterion for the nested model, the temp directory and the background setting; shell patterns that void a run) and three warnings, all folded into the ticket and the rows. implementability-probe: four guess-points (the id of a killed blind review, what `seats` counts, a lead that dies at launch, a bare `/`), all settled in D-7, D-13, D-15 and D-16. A second spec-reviewer pass on the text with AC-10: no blocker, three warnings, folded into D-9, D-16 and D-29.

Split: not triggered. One deliverable: one arm in one kit.

Explore: done. Read `replay.py`, the shim, the local `gh`, `lane-review.sh`, the fake `claude`, both suites, the bench kit's review-lead arm, `review-lead/SKILL.md` at `aa6d41e1` and at main, `plain-review.sh`, `plain-review-tools.sh`, the checker and the join, #1565 and the receipts of #1216, #1458 and #1549. Read the Claude Code docs on workflows, headless runs and plugin loading. Ran the kit's own path scan over the shell blocks of both review-lead versions, and its reach scan over recorded seat transcripts.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 and PM-2 added. No AC needed to move.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
