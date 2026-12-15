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
  `record`).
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
- After the run, each session's transcript is scanned for web tools, MCP tools, `gh api`, `curl`, `wget` and
  `github.com`. A run with a hit is void and is not graded.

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
spreads, never one total.

## Did a change lose?

```
replay.py compare <old-out> <new-out> [--arm lane] [--alpha 0.05] [--trials 20000] [--seed 1]
```

The ship rule for a change that claims no loss. `old` is a fresh batch of today's arm and `new` a fresh batch of the
change, run in the same session window at the same effort, model and case set, 8 runs each. Never compare against a
stored batch. Both outs must be scored first. A loss is any one of:

1. E, the sum over key items of each item's mean score over its case's graded runs, drops below its bar. A case
   with fewer than 2 graded runs in either batch is left out of E in both.
2. Blockers on controls rise above their bar.
3. Wrong findings plus findings on accepted decisions rise above their bar.

Each bar is the `alpha`/3 tail of what two batches of an unchanged arm would show, simulated from the two batches
pooled: per item for E, as two Poisson counts for 2 and 3, with a rate of at least 0.5. So an unchanged arm is called
a loss about `alpha` of the time. A per-item rule ("an item worse than both baselines") calls an unchanged lane a
loss most of the time, and is never the rule.

`compare` writes `compare.md` and `compare.json` into `<new-out>`, prints the table, and exits 1 on a loss, 0
otherwise. Its power line names the smallest drop of E it catches about half the time: on an eight-case set, about 80%
of the lane's E at 4 runs a batch and 45% at 8. More runs narrow it; a looser `alpha` narrows it at the cost of
false losses.

## Calibrating the grader

```
JUDGE_MODEL=<m> replay.py calibrate <cases> <stored-grade-dir> <out>
```

Regrades stored blind verdicts (the `==== <id>` blocks of the dir's `*.md`, with its `mapping.json`, or with none
when each id is `<case>-<n>`) and compares
each item grade with the stored `*grades.json`: exact agreement and hit-or-miss agreement, then the findings each
side judged wrong, by finding id, with every disagreement listed.
