---
name: run
description: 'The pipeline''s front door — one ticket in, a merge-ready PR out. Drives run.sh, a scheduler that claims the ticket, commits its intake record, and spawns fresh build and review sessions until a review approves the current head or a budget is spent; you author nothing. Expects a ticket with paid-off intake: an intake record, plus the queue label on GitHub (under jira there is no label to check, so launching is the operator''s attestation).'
---

# run

You drive `run.sh` (`R`, here — it sits beside this file, in this skill's base directory). It does
the whole lane: claim → worktree on the lane branch → the intake record committed as the branch's
first commit → up to `--max-rounds` rounds of a fresh BUILD session, the scheduler's own checks
(config lanes plus the record's `## Checks`, read from that first commit) and route smoke, then a
fresh REVIEW. A review round runs two sessions blind to the record side by side: pass 1, with the
prompt in `pass-1-review.md` beside `R`, and a plain review, with the prompt in `plain-review.md`.
When the diff shows a sign that the PR can change what an outsider can do, or what runs on a developer's machine or
in CI (a new package, an agent setting, a hook, an MCP server, a CI workflow), a third blind session runs beside
them, the outsider session, with the prompt in `outsider-review.md`. It runs once more when it fails, and a second failure ends the
run `outsider-unbound`. The join puts each blocker of it first, adds back each one that the REVIEW session neither lists nor
ends with the operator's own record row or a code quote, and writes the risk level `critical` while one is open.
The REVIEW session then runs pass 2 on the pass-1 findings. The scheduler joins its draft with pass 1's
and the plain review's and posts the one verdict, which ends with one `lane vs blind:` line and a hidden machine line.
The join adds back, as an open finding that gates, each pass-1 finding that the draft does not account for, a note too, on a changed or an unchanged line.
Once this launch has bound a verdict, or an earlier launch read one on the PR, each later review is told the head it reviewed: pass 2 and the join gate a
new finding only on a line changed since, except a new blocker that pass 1 or pass 2 raises, an open
finding of that verdict and a pass-1 finding that the join adds back. From round 3 of a launch, a new judgment finding in a `.md` file, the plain review's included,
does not gate either when it cites or names a line changed since the PR's first lane verdict or its last. The first is the
oldest one that any launch on this machine saved. The verdict lists the finding as a later-round note with its tag, the fix
line and the round. A finding that the latest verdict listed as fixed gates when it comes back.
A blocker that only the plain review raises on an unchanged line does not gate.
`bash R -h` prints the flags, the limits and the exit codes. This file is the manual.

## Checklist

1. **Route.** Launch from a checkout of the repo the ticket belongs to: the cwd picks the repo, and
   `R` resolves the config, the worktree root and the `commands` key from that repo's main
   checkout, even when launched from a linked worktree.
2. **Resolve the build model.** On GitHub, `R` reads the ticket's `opus` / `sonnet` label itself.
   No label, or under jira (there is no label to read), size it yourself and pass
   `--build-model <opus|sonnet> --model-basis 'sized-here: <one line>'` — that line is the whole
   record that the sizing was yours. Review runs on `opus`; a different `--review-model` needs
   `--review-model-basis`.
3. **Launch detached, then watch.** `bash R <issue> [--build-model <m> --model-basis <why>] --detach`.
   From an agent session `--detach` is the launch that works: a foreground call is reaped long
   before a run ends (a build session alone may take two hours). It prints
   `detached: pid <pid> · log <log>`. Watch with one `Bash` call under `run_in_background` whose
   whole command is this loop, the two values pasted in, and whose `timeout` is the maximum the
   `Bash` tool's description states (the default is minutes):

   ```bash
   until grep -q 'detached run exited rc=' '<log>' || { pgrep -g <pid> >/dev/null; [ $? -eq 1 ]; }; do sleep 30; done
   ```

   The printed pid is a small wrapper that leads the run's process group, and the run is its child,
   so the loop checks the group: `kill -0 <pid>` would call a live run dead once only the wrapper
   is killed. Only `pgrep`'s exit 1 means the group is gone. It exits 2 on a usage error (a pid
   pasted wrong), and `! pgrep` would read that as gone too and end the watch on a live run. Nothing follows `done`: a hook that rewrites a command can drop `run_in_background`,
   and a trailing `| tail` or `; grep` makes it that kind of command. A background call is stopped at its
   `timeout` too, so a run longer than that bound outlives the watch: that is the routine re-arm
   below, not a fault. Not a `Monitor`: it caps at 30 minutes, so it wakes the session several
   times as often. When the watch ends, read the log's last lines:
   - the `detached run exited rc=<n>` line is there → step 4;
   - no exit line and `pgrep -g <pid>` exits 0 → the watcher died, not the run: re-arm the
     same loop. A watch that ended is never the run's end;
   - no exit line and `pgrep -g <pid>` exits anything but 0 or 1 → the check itself failed: fix the
     pid from the detach line and re-arm. It says nothing about the run;
   - no exit line and `pgrep -g <pid>` exits 1 → the process group is gone: report the run as interrupted, citing any bare
     `terminal:` slug the log carries, and stop. The wrapper writes the exit line even on a
     forwarded TERM/INT/HUP, so only an uncatchable kill leaves it out, and that is a human's read.
     After such a kill a session can still run: it leads its own group, which `pgrep -g <pid>` does not check.
   The operator may have exported `RUN_WATCH_CMD` (e.g. `herdr-adapter.sh` beside `R`, a herdr workspace per ticket); its one `watch:` log line is never a signal to act on.
4. **Read the terminal and nothing else.** The log's `terminal: <slug>` line and `rc` are the whole
   signal, with one exception. Just before that line, the log can hold `withheld from the PR:` lines. Each
   one is about a leak that was there before the PR, on a repo that is not private. Report them to the
   operator in the chat, and put them in no comment, issue or PR. The slugs:

   | rc | slugs | what you do |
   | --- | --- | --- |
   | `0` | `approved` | Report the PR. Merging is a human's act. (`build-handoff` is `/dev-pipeline:build`'s stop, never a run's.) |
   | `1` | `build-no-pr`, `build-blocked`, `build-paused`, `no-progress`, `manual-edit-open`, `build-inflight(-unreadable)`, `pr-ambiguous`, `closeout-inflight(-unreadable)`, `staleness-unreadable`, `verdict-uncheckable`, `baseline-unwritten` | Stop and report the slug and its detail line; a human decides. Worktree and claim are left in place. On `build-paused` the detail line names the `pause-and-ask` region the build stopped on and its question: the requester answers it, never you. Or it names a red check that, by the build's claim, no build can pass while it does what the ticket asks, and the text that the check conflicts with: the operator judges the claim, never you, and takes the way on that the line gives for that case. On `no-progress` a later round's build left the head at the sha the last verdict reviewed; the detail line names that verdict's open findings, the failing CI checks and the recovery. On `manual-edit-open` the detail line names each file and the edit that a person commits on the PR branch; then the operator launches `bash R --review-only <pr>` (below). |
   | `2` | `usage-*`, `env-*` (among them `env-receipt-lint-unavailable`: no intake-toolkit lint this run can trust for the record; and, under jira, `env-jira-access`: no connected MCP server offers `getJiraIssue`, so the operator signs in with `/mcp` first), `claimed-elsewhere` | Fix what the detail line names and re-launch the same command. On `claimed-elsewhere`, stop: `--resume` takes over someone else's claim (or a `/dev-pipeline:build` handoff's), and that is the operator's call. |
   | `3` | `not-queued`, `env-no-record`, `env-receipt-invalid` | Resumable. Pay off intake (`/intake-toolkit:intake <issue>`, which writes the record — or rewrites one that fails `ledger-lint.sh --receipt`) and re-launch the same command. A run moves the receipt to `.claude/pipeline-state/run-<issue>/<run>/receipt.md` once its record is pushed. When a pull request of the ticket is merged, run a new intake, and never copy the old receipt back: it holds the decisions of the finished run. When none is merged, copy it back to the path that `env-no-record` names to start the ticket again from nothing. When the `env-receipt-invalid` detail names rows of the record on the branch, intake is not the remedy: those rows credit the operator with no pointer to their words. Ask the operator for the words. Add `Operator: "<exact words>"`, or the `https://` link of the comment that holds the answer, to each row's Resolution or its `- D-n:` bullet, push the branch and re-launch. Never write words that the operator did not say. |
   | `4` | `rounds-spent`, `checks-red-spent`, `cost-spent` | Stop. A spent budget is a human's read, never an automatic re-launch. An approve on a head with a failing CI check does not end the run `approved`: the next build gets the check and its log. In the last round the run ends `rounds-spent`, and the detail line names the check. |
   | `5` | `review-unbound`, `outsider-unbound` | Report it: a rebuild fixes nothing. The operator launches `bash R --review-only <pr>` (below), or runs `/dev-pipeline:review <pr>` by hand in a fresh session. |
   | `6` | `review-needs-work` | Only a `--review-only` run ends here. Report the verdict that the detail line names. No build was started. |
   | `7` | `ticket-closed`, `staleness-expired` | Closed: stop. Stale: the base moved into this branch's files and `R` could not rebase onto it (a conflict, or uncommitted work in the worktree) — rebase the branch, then re-launch; the claim marker lets it re-enter. A clean rebase is `R`'s own: it pushes it and moves the PR body's `Record baseline:` line, and the run goes on. |
   | `129` / `130` / `143` | interrupted | The claim is left in place; re-launch to re-enter. |

## Review an open lane PR without a build

`bash R --review-only <pr> [--review-model <m> --review-model-basis <why>] --detach` gives the current
head of an open lane PR the checks, the review, the verdict and the `second-shift/review` status of a
run. It never builds, pushes, claims or writes to the ticket. Use it after `review-unbound`, for a PR
from `/dev-pipeline:build`, or after a person pushed a fix. The operator launches it, like any run.
Watch it as in step 3 and read its terminal as in step 4, with these differences:

- Launch it only when no run or build of the ticket is active. `R` does not detect one, and both
  would use the same worktree.
- The first red check ends it `checks-red-spent`. So does an approve on a head with a failing
  CI check.
- `env-pr-not-reviewable` (rc 2) means that the PR is not an open lane PR of this repo. The detail
  line names the reason.
- When another account than the one that runs `R` opened the PR or pushed to its branch, or when that
  cannot be read, the review that sees the record takes its permissions, plugins and rules from the base
  branch. `R` looks again at each head that it takes, so a push during the run counts too. A `review only:`
  line of the log gives the reason. The review loads no setting, hook, MCP server or instruction file of the PR. The
  repo's checks still run the PR's own code.
  - The config is the file that `SECOND_SHIFT_CONFIG` names, when git does not track it. Else it is the
    base branch's, or the main checkout's file when the base has none and git does not track that file.
    So the check commands are the base's too. When the PR changes them, the run block says so.
  - No git hook and no `core.fsmonitor` program runs, yours included. The checks keep your git settings.
- `build-inflight` means that the lane worktree holds unsaved work, and nothing was reviewed.

## Which ticket text the sessions work from

Each session reads the ticket from the tracker. One case is different: a GitHub issue whose author is
no owner, member or collaborator of the repo and not the account that runs `R`. Its title and body
stay as they stood at the launch, and the sessions get them in their prompts.

- A later edit of the author does not count. A `ticket:` line of the log and the verdict's `## Notes`
  name it. Read the edit, and launch `R` again when it must count.
- A later edit of any other account counts from the next session on, as a whole.
- When the author edits again after such an edit and before the next session, both count only from the
  next launch on. To keep the other edit without the author's, undo the author's edit first.

Each launch takes the text as it stands then, `--resume`, `--review-only` and `--handoff` included.

## Who removes a worktree

An `approved` ending removes its own worktree. After any other ending the worktree stays, and the next
launch of `R` in the repo, for any ticket, removes it once its PR is merged or closed. The `sweep:` lines
of the log name each pipeline worktree with what happened to it, then the number that is left and their
disk.

- A worktree stays when its PR is open or could not be read, when it holds an uncommitted edit, an
  untracked file or a commit that the PR does not have, when its HEAD is detached, or when a run or a
  handed-over build uses it. The log gives the reason. To keep one on purpose, run
  `git worktree lock <path>`.
- Files that git ignores, such as installs, local env files and uploads, go with the worktree. Nothing
  can recover them.
- The branch always stays.
- To free the disk at the merge, run `git worktree remove <path>` as a step of the merge.

## What each exit slug means

The detail line above the slug names the file, the row or the command to fix.

**rc 0 and 1**

- `approved`: a review approved the current head, and no CI check on it was failing.
- `build-handoff`: `--handoff` stopped before the build, and the calling session builds.
- `build-no-pr`: the build session ended with no open PR on the branch.
- `build-blocked`: the build session ran past its time limit or ended with an error.
- `build-paused`: the build reached a `pause-and-ask` region of the record, or the build
  named a check that no build can pass while it does what the ticket asks, and the scheduler saw it red.
- `no-progress`: a later round's build pushed nothing.
- `manual-edit-open`: the review's only open findings are edits that a lane build may not make: a file in
  a subfolder of `.claude/`, `.claude/settings.json` or `.claude/settings.local.json`. The verdict is
  needs-work, and the PR stays a draft.
- `build-inflight`, `closeout-inflight`: the worktree holds work that nothing else has: an uncommitted
  edit, a file that git does not track, or an unpushed commit. The first comes before a review, the
  second after an approve. `--resume` hands the work to the next build. With `-unreadable`, that state
  could not be read.
- `pr-ambiguous`: more than one open PR on the branch.
- `staleness-unreadable`: the ticket or the base could not be read before a round.
- `verdict-uncheckable`: the verdict check itself could not run.
- `baseline-unwritten`: a clean rebase was pushed, but the PR body's `Record baseline:` line was not
  updated. Set it to the commit that the detail line names.

**rc 2.** Most come before anything is spawned. A few, such as `env-not-ready`, `env-worktree*`,
`env-remote-unreadable` and `env-tracker-unreadable`, can also follow a paid session.

- `usage-*`: the arguments. `usage-key` is a ticket key of the wrong form, and `usage-model` is a ticket
  with no size label and no `--build-model`.
- `claimed-elsewhere`: another run or a `/dev-pipeline:build` session holds the ticket.
- `env-no-git-repo`, `env-git-common-dir`, `env-main-root`: the launch directory is not in a usable checkout.
- `env-config-*`, `env-tracker-type`, `env-branch-prefix`: a value in the config, in the per-engineer
  file or, for `env-config-run`, in a `RUN_*` limit.
- `env-tracker-unreadable`, `env-jira-access`, `env-claim-failed`: the tracker could not be read, or the
  claim could not be written.
- `env-ticket-closed`: the ticket is not open.
- `env-pr-not-reviewable`: the PR of `--review-only` is not an open lane PR.
- `env-fetch-refspec`, `env-base-unreadable`, `env-remote-unreadable`, `env-shallow-history`, `env-push`:
  a branch or its history could not be fetched, read or pushed.
- `env-branch-unpushed`: the lane branch is only on this machine.
- `env-worktree`, `env-worktree-mismatch`, `env-worktree-diverged`: the ticket's worktree is unreadable,
  on another branch or not at the pushed head.
- `env-record-commit`, `env-no-first-commit`: the record could not be committed, or has no commit of its
  own on the branch.
- `env-receipt-lint-unavailable`: no trusted lint for the record. `env-shared-text`: a text that the
  prompts take from a skill is missing. Update or reinstall the plugin.
- `env-no-checks`: `--handoff` found no configured check.
- `env-design-undeclared`, `env-design-unsaved`, `env-smoke-unconfigured`: the design section of the
  record, a frame file or the render commands are missing.
- `env-not-ready`: the `readyProbe` service, the render, the ticket or the design reviewer was not
  available. `env-perl`, `env-detach-perl`, `env-hash-tool`: a program is not installed.
- `env-state-dir`, `env-detach-log-dir`, `env-scratch-dir`, `env-session-settings`,
  `env-session-flags`, `env-session-id`: a file that the run needs could not be written or read.

**rc 3 to 7**

- `not-queued`: no queue label, or a blocker label. `env-no-record`: no receipt.
  `env-receipt-invalid`: the receipt fails its lint, or a row lacks the operator's words.
- `rounds-spent`, `checks-red-spent`, `cost-spent`: `--max-rounds`, `RUN_CHECKS_RED_MAX` or
  `RUN_COST_CEILING` is reached.
- `review-unbound`: two review attempts left no usable verdict on the current head.
- `outsider-unbound`: the outsider session of a flagged PR failed twice. Nothing was posted for the head.
- `review-needs-work`: a `--review-only` run posted a needs-work verdict.
- `ticket-closed`: the ticket closed during the run. `staleness-expired`: the base moved into this
  branch's files, and the rebase failed.

## The watch command and the handoff file

- **`RUN_WATCH_CMD`** is off when it is not set. A `--detach` run calls it once, when its worktree is first
  ready, from the main checkout, in its own process group and for at most 10 seconds:
  `<cmd> <issue> <repo> <detach-log> <worktree>`. Its output goes to `watch.out` in the run's folder, and
  it changes nothing else in the run. `RUN_WATCH_EDITOR=code|cursor` makes `herdr-adapter.sh` open the
  worktree in that editor too.
- **The handoff file.** On GitHub, the closing comment of a `/dev-pipeline:build` handoff holds the ticket.
  Under any other tracker, the file `.claude/pipeline-state/run-<issue>/handoff` in the main checkout
  does. While it exists, a run ends `claimed-elsewhere`. Only `--resume` without `--handoff` removes it. It
  holds this checkout only: a run in another clone or on another machine does not see it.

## Rules that are not negotiable

- **Never re-label a ticket to get past a reject.** A ticket the lane claimed re-enters on its own
  claim marker; a blocker label is someone's decision, not an obstacle.
- **You author nothing.** Claim, record commit, cost block, the `second-shift/review` commit
  status on each bound verdict's head, the `second-shift/risk` status and the PR's `risk:*` label, and closing comment are `R`'s writes, as the
  operator; code and PR are the build session's; the verdict is the review session's. A write of
  yours would be a third author in that record.
- **Never interpret a finding.** The terminal is the signal. Reading the verdict to decide what
  comes next is content judgment the lane does not ask of you.
- **Never resume a review context.** Every review is a fresh process; a round inheriting the last
  round's context is that round agreeing with itself.
