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
`bash R -h` prints the header: usage,
env, phases and the exit table. It is the truth; this file only says what is yours to do.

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
   signal:

   | rc | slugs | what you do |
   | --- | --- | --- |
   | `0` | `approved` | Report the PR. Merging is a human's act. When the detail line names a red CI check, report the check and its reason too: `R` restarts the failed GitHub Actions jobs of an approved head once, and ends the run `approved` when it cannot restart them or they do not finish in time. The restart needs `Actions: write` on the token `gh` uses, or the `repo` scope on a classic token. (`build-handoff` is `/dev-pipeline:build`'s stop, never a run's.) |
   | `1` | `build-no-pr`, `build-blocked`, `build-paused`, `no-progress`, `build-inflight(-unreadable)`, `pr-ambiguous`, `closeout-inflight(-unreadable)`, `staleness-unreadable`, `verdict-uncheckable`, `plan-coverage-uncheckable`, `baseline-unwritten` | Stop and report the slug and its detail line; a human decides. Worktree and claim are left in place. On `build-paused` the detail line names the `pause-and-ask` region the build stopped on and its question: the requester answers it, never you. On `no-progress` a later round's build left the head at the sha the last verdict reviewed; the detail line names that verdict's open findings, the failing CI checks and the recovery. |
   | `2` | `usage-*`, `env-*` (among them `env-receipt-lint-unavailable`: no intake-toolkit lint this run can trust for the record; and, under jira, `env-jira-access`: no connected MCP server offers `getJiraIssue`, so the operator signs in with `/mcp` first), `claimed-elsewhere` | Fix what the detail line names and re-launch the same command. On `claimed-elsewhere`, stop: `--resume` takes over someone else's claim (or a `/dev-pipeline:build` handoff's), and that is the operator's call. |
   | `3` | `not-queued`, `env-no-record`, `env-receipt-invalid` | Resumable. Pay off intake (`/intake-toolkit:intake <issue>`, which writes the record — or rewrites one that fails `ledger-lint.sh --receipt` or belongs to an earlier run whose record is already merged) and re-launch the same command. When the `env-receipt-invalid` detail names rows of the record on the branch, intake is not the remedy: those rows credit the operator with no pointer to their words. Ask the operator for the words. Add `Operator: "<exact words>"`, or the `https://` link of the comment that holds the answer, to each row's Resolution or its `- D-n:` bullet, push the branch and re-launch. Never write words that the operator did not say. |
   | `4` | `rounds-spent`, `checks-red-spent`, `cost-spent` | Stop. A spent budget is a human's read, never an automatic re-launch. An approve on a head whose CI check fails again after a restart does not end the run `approved`: in the last round it ends `rounds-spent`, and the detail line names the check. |
   | `5` | `review-unbound` | Report it: a rebuild fixes nothing. The operator launches `bash R --review-only <pr>` (below), or runs `/dev-pipeline:review <pr>` by hand in a fresh session. |
   | `6` | `review-needs-work` | Only a `--review-only` run ends here. Report the verdict that the detail line names. No build was started. |
   | `7` | `ticket-closed`, `staleness-expired` | Closed: stop. Stale: the base moved into this branch's files and `R` could not rebase onto it (a conflict, or uncommitted work in the worktree) — rebase the branch, then re-launch; the claim marker lets it re-enter. A clean rebase is `R`'s own: it pushes it and moves the PR body's `Record baseline:` line, and the run goes on. When the base already has this branch's record, `R` merges the base instead. If the terminal says to merge by hand or to delete the branch, do that. |
   | `129` / `130` / `143` | interrupted | The claim is left in place; re-launch to re-enter. |

## Review an open lane PR without a build

`bash R --review-only <pr> [--review-model <m> --review-model-basis <why>] --detach` gives the current
head of an open lane PR the checks, the review, the verdict and the `second-shift/review` status of a
run. It never builds, pushes, claims or writes to the ticket. Use it after `review-unbound`, for a PR
from `/dev-pipeline:build`, or after a person pushed a fix. The operator launches it, like any run.
Watch it as in step 3 and read its terminal as in step 4, with these differences:

- Launch it only when no run or build of the ticket is active. `R` does not detect one, and both
  would use the same worktree.
- The first red check ends it `checks-red-spent`. So does an approve on a head whose CI check fails
  again after a restart.
- `env-pr-not-reviewable` (rc 2) means that the PR is not an open lane PR of this repo. The detail
  line names the reason.
- `build-inflight` means that the lane worktree holds unsaved work, and nothing was reviewed.

## Rules that are not negotiable

- **Never re-label a ticket to get past a reject.** A ticket the lane claimed re-enters on its own
  claim marker; a blocker label is someone's decision, not an obstacle.
- **You author nothing.** Claim, record commit, cost block, the `second-shift/review` commit
  status on each bound verdict's head, the `second-shift/risk` status and the PR's `risk:*` label, the restart of an approved head's failed CI jobs, and closing comment are `R`'s writes, as the
  operator; code and PR are the build session's; the verdict is the review session's. A write of
  yours would be a third author in that record.
- **Never interpret a finding.** The terminal is the signal. Reading the verdict to decide what
  comes next is content judgment the lane does not ask of you.
- **Never resume a review context.** Every review is a fresh process; a round inheriting the last
  round's context is that round agreeing with itself.
