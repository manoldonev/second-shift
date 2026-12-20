# review-replay eval

Replays past PRs at the head a review saw, with the ticket as it read then, reviews each with today's lane review
and with blind arms, grades every verdict blind against the defects found on that head later, and scores per item.
A change to a review prompt or seat is measured here before it ships.

## Operator-run and model-billed. Never in CI.

Every session is `claude -p` on the operator's subscription. CI runs `replay-selftest.sh` alone: the whole kit on a
synthetic fixture with a fake `claude`, no model call.

## Cases live outside this repo

A case names a real repo, PR and ticket, so the case set is kept with the operator's data, never here. One directory
per case:

- `case.json`: `id`, `store` (a bare git repo, absolute or relative to the case dir, holding `refs/keep/<sha>` for
  the head and the base; it may be shallow), `head`, `base` (the base commit the review diffed against),
  `base_branch`, `branch`, `issue`, `pr`, `pr_title`, `record` (the decision record's path at the head, or null),
  optional `plans_dir`, `control` (true for a healthy PR), `items` (the key: `id`, `weight` 1 or 3, `defect`; none on
  a control) and `accepted` (decisions the ticket or record accepted: `id`, `what`, and `source`, `ticket` or
  `record`). Three optional fields serve a review that reads installed source or sibling repos:
  - `install`: an argv, such as `["npm", "ci", "--ignore-scripts"]`. The kit runs it in each lane-arm checkout after
    the clone and before any session, so `node_modules` is on disk there. It detects no package manager. A plain or
    blind arm runs no install. An install that exits non-zero records the run as `install-failed`, a void.
  - `siblings`: a list of `{slug, store, default_branch, sha}`. `slug` is owner/repo, `store` a bare repo like the
    case's own, and `sha` the sibling's commit as of the head date, which the author picks. In the lane arm the kit
    makes a bare copy at `<work>/siblings/<owner>/<repo>.git` that holds only the default branch at that sha, and a
    clone of it at `<work>/<repo>`, beside the checkout. The clone's origin is `https://github.com/<slug>`, read
    through `url.<bare>.insteadOf`, so its fetches stay local. The lane sessions get the same insteadOf through
    git's environment config, for the HTTPS and SSH forms with or without `.git`, so a git command that names a
    served URL reads the bare copy from any directory.
  - `tags`: a list drawn from `library` and `cross-repo`, for `score --tag` and `compare --tag`.

  `check` refuses a top-level key outside this list, a sibling sha not held as `refs/keep/<sha>` in its store, a
  slug that is not an exact owner/repo token of `## Sources` in the head's `.claude/second-shift/qa-context.md`, and
  a sibling whose `<repo>`, in any letter case, names another sibling's clone or one of the run's own work-dir entries
  (`checkout`, `state`, `siblings` and the like). An HTTPS or SSH URL in `## Sources` counts as its owner/repo.
- `ticket.md`: `# <title>`, a blank line, then the body as it read at the reviewed head. Today's tracker text can
  state the later fix.

`replay.py check <cases>` validates them. `fixture/` is a two-case example.

## Arms

- `lane`: today's lane review, from the `run.sh` of the checkout the kit runs in. Pass 1 and the plain review run
  side by side, the review session runs on pass 1's findings, then the join and its verdict check. A miss is run
  again once, as `run.sh` does. `lane-review.sh` sources `run.sh`'s own functions and copies only the order of the
  calls; the gates before a review are not run. A case with no record gets a stub record commit.
- `plain`: the plain review, through `plain-review.sh run`.
- `blind`: pass 1 alone, through `plain-review.sh run --prompt pass-1-review.md`.
- a path to a `.md` prompt file: that prompt through `plain-review.sh run --prompt`, the candidate-prompt arm.

## What a session can reach

- `claude-shim.sh` runs every session with `--setting-sources project` (`REPLAY_SETTING_SOURCES` overrides it) and
  no MCP server. Under user settings a session takes the operator's effort level, model and plugins, and a tracker
  connector can read today's ticket. The one user setting kept is `effortLevel`, the effort the lane runs at: the kit
  reads it and passes it as `--effort` to every session, grader included, and records it per run. `REPLAY_EFFORT`
  overrides it. Compare only runs made at the same effort.
- The lane's `gh` is `./gh`, which answers from local files. The checkout's origin is a bare repo holding only the
  branch and the base.
- After the run, each session's transcript and each of its subagents' transcripts (`<sid>/subagents/*.jsonl`) are
  scanned, under every `~/.claude*` and `$CLAUDE_CONFIG_DIR`. A hit is a web tool, an MCP tool, `gh api`, `curl`,
  `wget`, `github.com` (except a served sibling's URL in a git command), or a path outside the run's work dir,
  `plugins/dev-pipeline/tools` and `plugins/cache` under those config dirs. The paths are `file_path`, `path`,
  `notebook_path`, an absolute Glob `pattern`, and each absolute or `../` Bash token, resolved with realpath against
  the session's cwd. A Bash token that starts with `~` or holds `$HOME` is outside. `/dev/*` and the session's own
  `<sid>` dir are not. A session whose transcript is not found is a hit too. A run with a hit is void and is not
  graded.

## Run, grade, score

```
REVIEWER_MODEL=<m> replay.py run <cases> <out> --arms lane,plain,blind --runs 8 [--only id,...] [--jobs 3]
JUDGE_MODEL=<m> replay.py grade <cases> <out>
replay.py score <cases> <out>
```

Both models are the operator's to name, an alias or an id; the kit has no default and refuses a missing one. Each run
records the models the CLI resolved.

`<out>` must sit outside any git work tree and below no `CLAUDE.md`, `CLAUDE.local.md` or `AGENTS.md`, as the lane's
blind sessions under `$TMPDIR` do: a session reads its enclosing repo's git status and its ancestors' instruction
files, so an out dir inside a notes repo hands the reviewer that repo's recent commits. `run` refuses one that does not.

`run` writes `<out>/runs/<case>-<arm>-<run>.json` (verdict text, resolved models, CLI version, setting sources,
cost, wall time, session ids, violations) and `<out>/batch-<time>.json`.

`grade` gives each case's verdicts blind ids (`<case>-Z01`, ...), drops the record-row table and the lines that name
an arm, and has one `JUDGE_MODEL` session grade them all against the key: `grades/<case>/verdicts-blind.md`, `mapping.json`
and `grades.json`, the October kit's format. Per verdict and key item: `blocker-hit`, `note-hit` or `miss`, with
evidence; every other finding under `offkey` with `sev`, `pillar`, `judgement` (`real`, `doubtful`, `wrong`) and
`accepted` when it asks to undo an accepted decision.

`score` writes `score.md` and `score.json`: per item, the blocker and note hits of each arm over its runs, and per
arm the spread of per-run scores and the findings against it. A known defect raised as a blocker counts its weight;
a weight-3 item raised only as a note counts half; a weight-1 item counts in full either way. Against an arm:
findings judged wrong, findings that undo an accepted decision, and every blocker on a control. A finding on a
decision only the record accepts is counted apart for an arm that never sees the record (every arm but `lane`):
compare "on accepted decisions" only between arms that see what accepted it. Wrong findings of
the advisory pass (`test-quality`, `maintainability/convention`) are counted on their own. Read per-item counts and
spreads, never one total. `score.json` records each case's tags. `score --tag <t>` scores only the cases tagged t
into `score-<t>.md` and `score-<t>.json`, and leaves the whole-batch files as they are.

## Did a change lose?

```
replay.py compare <old-out> <new-out> [--arm lane] [--alpha 0.05] [--trials 4000] [--seed 1] [--tag library|cross-repo]
```

The ship rule. `old` is a fresh batch of today's arm and `new` a fresh batch of the change, run in the same session
window at the same effort, model and case set, 8 runs each. Never compare against a stored batch. Both outs must be
scored first, by this version of `score`: it keeps each graded review's score and findings, which `compare` resamples.
A loss is any one of:

1. E, the sum over cases of the mean graded review's score, drops below its bar.
2. Blockers on controls, per graded review, rise above their bar.
3. Wrong findings plus findings on accepted decisions, per graded review, rise above their bar.
4. The share of runs that reached a graded verdict, out of the runs the kit did not void, drops below its bar; or a
   case has fewer than 2 graded reviews in the new batch only, with at least 2 runs not void. A change that makes
   reviews fail or time out loses here, even when the verdicts it does post score well. A void is a failed install or
   a read outside the replay, such as the operator's own checkout of another repo or a global `node_modules`: a limit
   of the kit, so it is counted and reported, never a loss. The lane checkout's installed source and the served
   sibling clones are inside the replay, so a read of them is no void.

A case with fewer than 2 graded reviews in either batch is left out of 1 to 3, and the report names it. Each bar is the
`alpha`/4 tail of what two batches of an unchanged arm show, drawn by resampling whole graded reviews case by case out
of both batches pooled. Items that move together in one review and findings that come in clumps keep their spread;
nothing assumes independent items or Poisson counts.

`compare` writes `compare.md` and `compare.json` into `<new-out>`, prints the table, and exits 1 on a loss, 0
otherwise, 2 on batches of different case sets, on batches where no case has 2 graded reviews in both, or on a
`score.json` written before per-review scores. Its Detectable line
names, for these batches, the smallest drop of E it catches about half the time and the rise each count test needs.
More runs narrow every bar. The bars do not cover grader drift: the two batches are graded in separate judge sessions,
so grade both with the same `JUDGE_MODEL` and grader.

`compare --tag <t>` reads the whole `score.json` of each out and judges only the cases tagged t, into
`compare-<t>.md` and `compare-<t>.json`; the whole-batch files stay as they are. It runs the four loss tests on those
cases and adds a gain test: a gain when E on them rises above the 5% upper tail of the same resampled null, whatever
`--alpha` is. The gain is reported and does not change the exit code. It exits 2 on a `score.json` written before
tags, on a tag no case carries, and when fewer than 2 tagged cases have 2 graded reviews in both batches; the report
names the thin cases. A tagged case thin only in the new batch with at least 2 runs not void is still a loss, exit 1.
A tagged subset is small, so its bars are wide.

## Calibrating the grader

```
JUDGE_MODEL=<m> replay.py calibrate <cases> <stored-grade-dir> <out>
```

Regrades stored blind verdicts (the `==== <id>` blocks of the dir's `*.md`, with its `mapping.json`, or with none
when each id is `<case>-<n>`) and compares
each item grade with the stored `*grades.json`: exact agreement and hit-or-miss agreement, then the findings each
side judged wrong, by finding id, with every disagreement listed.
