# Decision record — #1608 Decide and remove the parts of second-shift that nobody uses

Receipt: v6

## Summary

Every item on the clean-up list is decided. This ticket is the first of three parts. The release derivation clears finished records from `docs/plans/`, and a guide says how to find them again. The row ids go from the comments of `run.sh`. The test rules get narrower. A second run of a ticket reads the record of its own branch.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Old records in `docs/plans/` | "Delete, keep a guide". The old files go. Records of merged tickets are cleared at each release. A README in the folder gives the commands that find any past record. The operator asked about their value for "replay/sweeper sessions when we are trying to identify how good/bad a run was later". | user-answered | intent |
| D-2 | `audit-toolkit` | "Remove it". It is breaking, so the second part does it. Do not touch the plugin here. | user-answered | intent |
| D-3 | The `run` block and `paths.runtimeData` | "Remove both". The second part does it. Do not touch these keys here. | user-answered | intent |
| D-4 | The two test rules | "Only for behavior people notice". A change needs a test when it affects something that a user or a run would notice. Wording and small helper changes need none. | user-answered | intent |
| D-5 | Repeated instructions | "Share within a plugin". The third part does it. Keep every `LOCKSTEP` block as it is here. | user-answered | intent |
| D-6 | Six plugins or one | Later. The operator said: "1 but file a ticket to explore -- why would we merge them, why we had them separate at all?" #1615 is that ticket. | user-answered | intent |
| D-7 | The herdr adapter | It stays. The operator said: "remove from the cleanup the herdr adapter for the time being". | user-answered | intent |
| D-8 | `reviewers.add`, `reviewers.modelOverrides`, `reviewers.tierMap`, `paths.plansDir` | They stay. Two of the ten configs that were read set the first two. One sets another plans directory. `tierMap` is the switch that turns Fable off for a repo. | user-delegated | intent |
| D-9 | Split | Three parts, in order: this ticket, then the audit plugin with the unused config, then the copies. #1611 and the later parts each build alone, because all of them edit `run.sh`. | user-delegated | intent |
| D-10 | When the 265 old files go | On the first release PR after this merge. The clearing of D-12 removes them. This PR does not delete them. Its body states their number and their lines. | user-delegated | intent |
| D-11 | Why this PR does not delete them | A lane build is not allowed to. The operator's user settings deny `git rm`, and lane sessions load the user settings. The diff would also have more than 22,000 deleted lines. run: `grep -c 'setting-sources "user,project,local"' plugins/dev-pipeline/skills/run/run.sh` → `1`; `jq '.permissions.deny' ~/.claude/settings.json` → holds `Bash(git rm*)` | codebase-derived | fact |
| D-12 | Command line of `scripts/derive-release.sh` | `apply` also deletes the finished records from the working tree. Inputs: the mode (optional, default `manifest`) and `--tag <tag>` (optional). Outputs: as today; `apply` also deletes each tracked file directly in `docs/plans/` whose name ends in `-decisions.md` or `-plan.md`. The release body does not list them. `manifest` and `release-notes` delete nothing. `NOTHING_TO_RELEASE` deletes nothing. A second `apply` changes nothing more. Errors: a file that cannot be deleted ends `apply` with a non-zero exit and names the file; all other exit codes stay. | user-delegated | intent |
| D-13 | Records of open lane PRs | A release cannot delete them. The release branch is cut from main, and the record of an open PR is only on that PR's branch. One case is left: a second run of a ticket while the earlier record is still on main. Then its PR changes the file and the release deletes it. Git shows a conflict on that PR and loses nothing. Add no code for it. | user-delegated | intent |
| D-14 | How the release PR gets the deletions | The workflow already stages the whole tree. `release-pr.yml` does not change. run: `grep -n 'git add -A' .github/workflows/release-pr.yml` → one line, after `derive-release.sh apply` | codebase-derived | fact |
| D-15 | The sweep on the release PR | The `release-scope` job of `ci.yml` also accepts a file with status `removed` under `docs/plans/` that ends in `-decisions.md` or `-plan.md`. An added or changed file there still runs the sweep. A list of 300 or more files runs the sweep, because GitHub's compare call returns at most 300. The first clearing can reach that number, and one sweep is then correct. | user-delegated | intent |
| D-16 | How the test reaches that job | The case reads the job's own step text out of `ci.yml` with the YAML parser that `check-workflows-selftest.sh` already resolves. It runs that text with a fake `gh`. Do not copy the step into the test, and do not add a script. | user-delegated | intent |
| D-17 | The guide, `docs/plans/README.md` | Short. It says that a release clears the folder, that a full clone is needed, and gives the five commands listed under "Commands of the guide". It says that the squash commit holds only the last version of a record, and that the first version is the intake record. It says that the PR's comments hold the verdicts. | user-delegated | intent |
| D-18 | Whether those commands work | Yes. Each was run in a fresh clone. run: `git log --no-renames --diff-filter=A --format= --name-only -- docs/plans \| sort -u \| wc -l` → `796`; the number command for ticket 1146 → the commits that added and deleted its two files; the cleared-record command → its title line; the first-version command on the PRs 912, 1499 and 1609 → the sha of each PR body's `Record baseline:` line | codebase-derived | fact |
| D-19 | The second run of a ticket: is the defect real? | Yes. A scratch script on `run-selftest-lib.sh` showed both forms. run: `run.sh 42` → `terminal: approved` when an earlier record was added and then deleted on main, with the baseline on main's old commit and the old D-1 in the build prompt; the same with the earlier record still on main → `terminal: env-remote-unreadable` after the claim, no branch pushed | codebase-derived | fact |
| D-20 | Which commit is the record commit | The oldest commit of the branch that touches the record's path and that the base does not have: `origin/<base>..<tip>`. An add and an edit both count. `record_first_commit` uses this range wherever it is called, also in `rebase_onto_base` and in the preflight. A pushed branch whose range holds no commit with the lane's record subject, `docs: add the decision record`, uses the newest commit with that subject on its own first-parent line, when there is one. The new range alone does not see a missing parent below the base. So keep a separate check of the whole walk, and refuse a shallow history as today. The present `sg` cases stay as they are. Changed in build: after a merge commit or a fast-forward merge the base has the branch's record commit, so the range alone did not find it. | user-delegated | intent |
| D-21 | A branch with no record commit of its own | It gets one from the receipt, also when the base carries an earlier record at that path. The launch counts a pushed branch as "record already committed" only when the branch itself committed the record. The base is then known before that check. A history that cannot be walked still counts as committed there, as today, so phase 5 refuses it. | user-delegated | intent |
| D-22 | A receipt of an earlier, merged run | The run is refused before the claim with `env-receipt-invalid`, exit 3. The message says that the earlier run's record is already merged and to run intake again. Two receipts are refused: one that is the same as the base's record, and one that an earlier run was launched from before the base gained the ticket's record. The second holds also when that run's build edited the record, and after a release cleared it. The launch is read from the build prompts that each run already leaves in its state directory. A launch after the merge does not count, so a new receipt can be launched again. "The same" uses `record_shape`, so formatting does not count. No new slug. Changed in build: a merged record that a build edited is not the same as its receipt, so the comparison with the base alone let the old receipt through. | user-delegated | intent |
| D-23 | The review skill | Step 4 of `review/SKILL.md` computes `FIRST` over the same range, `origin/<base>..HEAD`, with an add or an edit. When that range holds no commit with the lane's record subject, it uses the same second lookup as D-20. It must not use `git merge-base`, because a deny rule blocks that command in sessions. Changed in build: the review and the scheduler must name the same commit on a branch whose earlier PR was merged. | user-delegated | intent |
| D-24 | `lane-review.sh` of the replay kit | Not changed. It has its own lookup because its checkout is shallow, and a comment there says so. Name it in the PR body as left. run: `grep -n 'not record_first_commit' plugins/review-toolkit/evals/review-replay-eval/lane-review.sh` → one line | codebase-derived | fact |
| D-25 | The row ids in `run.sh` | Remove each id, such as `row F3`, `(rows A1-A13, A19)` or a trailing `# C13`, from the comments. A comment that is only an id goes whole. The words that explain the code stay. Change no code line. | user-delegated | intent |
| D-26 | Whether the ids name anything here | No. The table is a file outside this repo. run: `sed -n 245,248p docs/testing.md` → "The row inventory lives outside this repo"; `grep -cE '#.*\b[A-K][0-9]{1,2}a?\b' plugins/dev-pipeline/skills/run/run.sh` → `54` lines, of which a few are other text | codebase-derived | fact |
| D-27 | Docs on the row ids | The `CLAUDE.md` paragraph keeps only the part on a suite's case labels and on the lint. The `docs/testing.md` paragraph loses its two sentences on contract rows and keeps the rest. Case labels such as `[F7]` stay: a test label names a case in the tree. | user-delegated | intent |
| D-28 | Text of the new test rule in `CLAUDE.md` | One rule replaces both. Something is noticed when it changes a result, an exit code or a slug, a message that someone acts on, a write to git or the tracker, or what a session may do or is told to do by the scheduler. For `run.sh`, such a change has a `run*-selftest.sh` case that fails without it. | user-delegated | intent |
| D-29 | Text around the old rule | "Every checked-in script is exercised by some selftest", the paragraph "coverage, not naming" and the list of exceptions go from `CLAUDE.md`. The rule that a failed session launch is fixed in `run.sh`, and not in a wrapper, stays. `docs/testing.md` changes its `run.sh` sentence and its mention of a coverage rule. Existing tests and the selftest discovery stay. | user-delegated | intent |
| D-30 | A lint that holds the old rule | There is none, so no script changes. run: `grep -rlE 'every checked-in\|exercised by some' scripts tools .github` → no output | codebase-derived | fact |
| D-31 | Two files a lane build cannot edit | `.claude/second-shift/review-context.md` and `.claude/skills/writing-tests/SKILL.md` state the old rule. The operator's session changes them by hand after the merge. The review does not hold this diff to those lines. run: `sed -n 17,21p plugins/dev-pipeline/tools/lane-permission-hook.sh` → files in a subdirectory of `.claude/` are denied | codebase-derived | fact |
| D-32 | A link to an old record | `discovery-recall-eval/README.md` names the record of ticket 908 as a path. It keeps the name and points at the guide for the way to read it. The grader's pattern `second-shift-908-decisions` stays. | user-delegated | intent |
| D-33 | Scripts that leave `docs/plans/` out of their walk | They stay as they are. The folder still holds records between two releases. | user-delegated | intent |
| D-34 | `docs/releasing.md` | Its steps say that the release PR also clears finished records, and that the guide finds them. | user-delegated | intent |
| D-35 | Consumers' records | Nothing clears them. `derive-release.sh` is a script of this repo and is not shipped. | user-delegated | intent |
| D-36 | Criteria without a test | AC-1, AC-2, AC-3, AC-4, AC-7 and AC-10 are exempt. Each is only a doc, a comment, a PR body or instruction text. The operator said for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-38 | An earlier plan file that is still on the base | The new record commit also removes the inherited `<repo>-<key>-plan.md`. A build that writes no plan is then red for a missing plan, as on a first run. | user-delegated | intent |
| D-39 | A branch of the earlier PR that is still on origin | It counts as the same run, as today, after a squash, a merge commit or a fast-forward. The run then reads that branch's record. When the base moved into the branch's files and already has the branch's record, the run merges the base into the branch and does not rebase. It ends `staleness-expired` when that merge conflicts, or when the base has deleted the record since. A branch cut by hand from a base that took the earlier PR by fast-forward looks the same in git, so it counts as the same run too. The migration text of the trailer says to delete the old branch before a second run. Changed in build: a rebase drops the record commit that the base already took, so the build adds a merge as a second way to bring the branch up to date. | user-delegated | intent |
| D-40 | What counts as the build's own work after the base was merged into the branch | Only the branch's own changes. The commit messages are read without the commits that the base has. The when-scoped lanes and the review input diff from the base when it was merged in after the record commit, and from the record commit otherwise, as today. The staleness check compares the base's new files with the files that the commits on the branch's own line touch. Step 5 of the review skill reads `origin/<base>...HEAD`. The fails-without-the-change check still starts from the record commit, because the branch counts as one run. Added in build: `FIRST..HEAD` also holds the base's commits after such a merge, so the build adds one helper function, `own_from`, that picks where the diff starts. | user-delegated | intent |
| D-41 | How `review-lead` finds the record of a second run | A record that the PR modifies counts when its name carries the referenced ticket's number. Any other modified record does not count, as today. It has no test, because it is instruction text. Added in build: a second run edits the earlier record while that one is still on the base, so a search for added files does not find it. | user-delegated | intent |
| D-37 | PR title and trailer | `fix(dev-pipeline): a second run of a ticket builds from its own record`. The `Changelog:` trailer states D-20 and D-22, and its `Migration:` line states D-39. No release file changes. | user-delegated | intent |

Options weighed:

- D-1: (a) delete the old ones, keep a guide, clear at each release — the folder stays small and the history finds the rest; (b) delete once — the pile grows back; (c) keep all — each decision stays searchable in the current files. The operator chose (a) because sessions that judge old runs still find the records.
- D-2: (a) remove — less to install and run; (b) keep it, off for new installs — still to maintain; (c) keep — the log stays for investigations. The operator chose (a) because nobody uses its commands.
- D-3: (a) keep both — a repo with slow tests may need them; (b) remove the limits only — the data protection stays; (c) remove both — the least code, but cleanup could delete an app's local data without a warning. The agent recommended (a). The operator chose (c) because no setup uses them.
- D-4: (a) a test only for behavior that people notice — small changes get cheaper, and some small breaks get through; (b) keep both rules — test code grows twice as fast as the runner; (c) drop both — quiet failures become likelier. The operator chose (a) because it was the recommended balance.
- D-5: (a) share within a plugin — fewer copies, and the check remains; (b) leave them — no risk; (c) remove all copies and the check — it needs one plugin first. The operator chose (a) because it was the recommended step.
- D-6: (a) not now, decide separately — nobody reinstalls; (b) one plugin — simpler releases, and each install breaks once; (c) two plugins — design stays optional, with the same break. The operator chose (a) because the reasons for the split must be found first.
- D-7: (a) keep it — only viable option. The operator had already decided it.
- D-8: (a) keep — they are in use, or are the only switch for a real need; (b) remove — it breaks two setups. The agent chose (a) because the ticket's claim that nobody sets them was wrong.
- D-9: (a) three parts — each fits one build and leaves a working product; (b) one PR — it mixes a breaking change, a rule change and a prompt change. The agent chose (a) because each part has another risk.
- D-10: (a) let the first release clear them — no large diff, and the new code does its real job once; (b) delete them in this PR — the build is denied the command, and the review gets 22,000 lines of deleted text; (c) the operator deletes them by hand — one more PR for the same result. The agent chose (a) because the release PR opens on the push that merges this ticket.
- D-12: (a) in `apply` — the release branch is made again from main on each push, so a deletion must be part of the derivation; (b) a separate workflow — a second writer to main; (c) by hand — it will be forgotten. No new mechanism: (a) adds one step to a present script. The agent chose (a) because it is the only place that lasts.
- D-13: (a) no code — git already shows the conflict; (b) ask GitHub for the open PRs — the derivation then needs the network. The agent chose (a) because the case is rare and loses nothing.
- D-15: (a) accept only deletions of records, and sweep at 300 files — a list that was cut short is never trusted; (b) accept the whole folder — an edited file would skip the sweep; (c) change nothing — each release runs a full sweep for deleted text. The agent chose (a) because it is the narrowest rule.
- D-16: (a) run the job's own text — the test fails when the workflow changes; (b) move the step to a script — the job then needs a checkout; (c) copy the step — the repo forbids a mirror. The agent chose (a) because it adds no file.
- D-17: (a) a short README with commands — it serves the sessions that look; (b) an index of all records — a list that a command can make. The agent chose (a) because the repo does not commit what a command gives.
- D-20: (a) the range from the base to the tip — it holds with a deleted, a kept and no earlier record; (b) take the newest add instead of the oldest — it fails when the record is still on the base, and when a build deletes and adds it. No new mechanism: (a) changes the range of a present lookup; (c) the range, then the lane's record subject on the branch's first-parent line — it also finds the record commit of a merged branch, and a branch cut after a merge commit still has none; (d) the whole history when the range is empty — a hand-made branch gets the earlier run's record, and a build's edit after the merge becomes the baseline. The build chose (c) because it holds for each merge style and also after new commits.
- D-21: (a) commit the new receipt over the old record — the run starts and the diff shows the change; (b) refuse while the old record is on the base — a ticket could not run again until the next release. The agent chose (a) because intake was done for this run.
- D-22: (a) No new mechanism: compare the receipt with the base's record and with the build prompts of earlier runs, which `run.sh` already writes at `plugins/dev-pipeline/skills/run/run.sh:2721` — it finds an edited record too, but only in the checkout that holds the earlier run's state; (b) compare with the base's record only — it misses each record that a build edited; (c) compare the receipt's file time with the merge — it refuses a new intake that was done before the merge; (d) read the first version from the earlier PR's commits — the launch then needs one more tracker read and a fetch; (e) use the merge point as the record commit — more cases for a rare state. The build chose (a) because the prompt holds the exact receipt, for a handed-off build too.
- D-23: (a) the same range — both readers find the same commit; (b) leave it — the review would score the old record; (c) the same range and the same second lookup — they also agree on a merged branch. The build chose (c) because the two must agree.
- D-25: (a) remove the ids and keep the words — the reasons survive; (b) bring the table into the repo — it describes a scheduler that is gone; (c) leave them — a reader cannot follow them. The agent chose (a) because two ids are not in the table and one has another meaning there.
- D-27: (a) keep the case labels — a selection of cases uses them; (b) rename them too — hundreds of edits with no gain. The agent chose (a) because they work as names.
- D-28: (a) one rule with a list of what is noticed — a build can apply it; (b) only the operator's sentence — each session draws its own line. The agent chose (a) because the review needs something to check.
- D-29: (a) remove the text that only serves the old rule — no orphan stays; (b) keep the exceptions list — it explains exceptions to a rule that is gone. The agent chose (a) because the change itself orphans it.
- D-32: (a) keep the name and point at the guide — the source of the answer key stays clear; (b) remove the sentence — the key loses its source. The agent chose (a) because it loses nothing.
- D-33: (a) leave them — records still pass through the folder; (b) remove the exclusions — the next record would turn them red. The agent chose (a) because (b) is broken.
- D-34: (a) one sentence in the present steps — the checklist stays complete; (b) only the README — the person who merges the release would be surprised. The agent chose (a) because that page is the checklist of record.
- D-35: (a) this repo only — it is what was asked; (b) a shipped tool for consumers — nobody asked. The agent chose (a) because the operator decided on this repo's folder.
- D-36: (a) exempt — honest, and the review reads the text; (b) tests that search the text — the repo forbids them. The agent chose (a) because of the operator's delegation.
- D-38: (a) remove it in the record commit — the present checks then work unchanged; (b) leave it — an old plan with the same AC ids could pass the coverage check; (c) check who changed the plan — a new rule in two places. The agent chose (a) because it needs no new check.
- D-39: (a) No new mechanism: always use the rebase of `rebase_onto_base` at `plugins/dev-pipeline/skills/run/run.sh:2042` — after a squash it drops the record commit, and the run stops; (b) look for a merged PR of the branch — a new read and a new refusal; (c) merge the base in when it already has the branch's record — the record commit and its sha stay, and a resume finds them, at the cost of one more git path. The build chose (c) because the ticket says that such a branch counts as the same run.
- D-40: (a) No new mechanism: use the range `origin/<base>...HEAD` of `path_refs` at `plugins/dev-pipeline/skills/run/run.sh:1410` for each check — it also holds the record commit, so a lane scoped to `docs/**` then runs on every PR; (b) move the record commit forward to the merge — the baseline in the PR body and the sha that a resume finds would change; (c) one helper that starts the diff at the base when it was merged in, and at the record commit otherwise — a run with no such merge stays as it is, at the cost of one more function. The build chose (c) because it changes only the runs that had the defect.
- D-41: (a) match a modified record by the ticket's number — a PR that edits the record of another ticket still has no record; (b) look for the lane's record commit in the PR's range — it fails after a merge commit or a fast-forward merge; (c) count every modified record — a PR that corrects an old record would be graded against it. The build chose (a) because `frame-compare` already finds the record by the ticket's key.
- D-37: (a) `fix` — the only change a consumer gets is the repaired second run; (b) `feat` — it would claim a new capability. The agent chose (a) because the repo asks for the honest verb.

Commands of the guide (`<path>` is `docs/plans/<file>`):

1. Every record that ever existed: `git log --no-renames --diff-filter=A --format= --name-only -- docs/plans | sort -u`
2. The records of ticket `<n>`, with each commit that added, changed or cleared them: `git log --no-renames --format='%h %cs %s' --name-status -- 'docs/plans/*-<n>-*'`
3. A record at the merge commit: `git show <merge sha>:<path>`
4. The last version of a cleared record: `git show "$(git log --no-renames --diff-filter=AM --format=%H -1 -- <path>)":<path>`
5. The first version, from the PR number at the end of the merge commit's subject: `git fetch origin refs/pull/<pr>/head`, then `git log --no-renames --format=%H origin/main..FETCH_HEAD -- <path> | tail -n 1`, then `git show <that sha>:<path>`

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8 AC-9 AC-10

AC-1: exempt — the ticket body holds the table of decisions; documentation only (D-36)
AC-2: exempt — comments and documentation only (D-36)
AC-3: exempt — the text of a commit trailer (D-36)
AC-4: exempt — the text of the PR body (D-36)
AC-5: `apply` deletes the tracked decision and plan files in the plans folder and keeps the README and any other file there; `manifest`, `release-notes` and a run with nothing to release delete none
AC-6: the release-scope step, run with a fake `gh`, skips the sweep for derivation files plus deleted records, and runs it for an added record, an edited record, any other file, and a list of 300 files
AC-7: exempt — documentation; every command was run at intake (D-36)
AC-8: a run on a ticket with an earlier merged record hands the build the new receipt and names the branch's own commit as the baseline, both when the earlier record is still on the base and when it was deleted from it; an earlier plan on the base does not count as the build's plan
AC-9: a run whose receipt equals the record on the base ends `env-receipt-invalid` with exit 3; the queue label is unchanged and nothing is written or spawned
AC-10: exempt — instruction text only (D-36)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Command line and effects of `derive-release.sh` | contract (D-12) |
| S-2 | The release PR's test sweep | decided (D-15) |
| S-3 | The guide in `docs/plans/README.md` | decided (D-17) |
| S-4 | The record a second run builds from | decided (D-20) |
| S-5 | Refusal of an unchanged receipt | decided (D-22) |
| S-6 | The test rule in `CLAUDE.md` and `docs/testing.md` | decided (D-28) |
| S-7 | Plans folders of consumer repos | out-of-scope — only this repo clears its folder. |
| S-8 | The audit plugin and the unused config keys | out-of-scope — the second part removes them. |
| S-9 | The repeated instruction blocks | out-of-scope — the third part shares them. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket, amended with the operator's answers and the split. spec-reviewer: not run; the first half of this intake checked each claim of the ticket against the code. implementability-probe: ten criteria covered, three guess-points. D-20 and D-21 settle the shallow history, D-39 the old branch and D-38 the old plan.

Split: split into three parts, in order. This receipt is for the first part, which keeps this ticket. The operator's session files the other two.

Explore: done. Read the readers of old records, the release derivation, its workflow and its CI job, `run.sh` from preflight to the rebase, and the test rules. Reproduced the second-run defect with the suites' fixture. Ran each command of the guide in a fresh clone. Built the release derivation with a plugin removed.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The first clearing happens on the next release PR, and AC-5 proves it with a fixture.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
