# review-replay eval

Replays past PRs at the head a review saw, with the ticket as it read then, reviews each with today's lane review,
with `/review-toolkit:review-lead` and with blind arms, grades every verdict blind against the defects found on that head
later, and scores per item.
A change to a review prompt ships on code review and the selftests, with no replay read of its own. One read at the end
of the prompt work compares the lane as of the last read with the final lane; see "The end read".

## Operator-run and model-billed. Never in CI.

Every session is `claude -p` on the operator's subscription. The operator launches every scored run, and estimates its
cost before each batch. CI runs `replay-selftest.sh`, `replay-arms-selftest.sh`, `replay-lead-selftest.sh` and
`replay-sandbox-selftest.sh` alone: the whole kit on a synthetic fixture with a fake `claude`, no model call.

## Install the sandbox once per checkout

```
npm ci --prefix plugins/review-toolkit/evals/review-replay-eval
```

Every review run runs inside `@anthropic-ai/sandbox-runtime`, at the version that `package.json` and the lockfile name. It
needs Node 22.12 or later. On Linux it also needs `bubblewrap`, `socat` and `ripgrep`, and Ubuntu 24.04 needs
`sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0`. Ubuntu 26.04 also needs
`sudo apparmor_parser -R /etc/apparmor.d/bwrap-userns-restrict`. Both loosen a protection of the whole machine until the next
restart.

Before the first session of each run, `run` tests the sandbox with that run's own settings: it tries to list each refused
folder that exists, to read a file that must be refused, and to reach a host that must be refused. An empty listing, or one that
shows only the way to a place that the run may read, counts as refused. When the package is missing or has another version, or
the sandbox does not start or lets something through, that run and each later one do not start. Runs that are already active
end normally and keep their records. Then `run` exits 2 with a message. A hole that this test does not try is not
found. `REPLAY_CLAUDE` names another `claude`.

`REPLAY_SANDBOX=<program>` puts a stand-in in place of the package, for the selftests. It isolates nothing: `run` prints a
warning, and each run record says `stand-in` under `sandbox`.

## Cases live outside this repo

A case names a real repo, PR and ticket, so the case set is kept with the operator's data, never here. One directory
per case:

- `case.json`: `id`, `store` (a bare git repo, absolute or relative to the case dir, holding `refs/keep/<sha>` for
  the head and the base; it may be shallow), `head`, `base` (the base commit the review diffed against),
  `base_branch`, `branch`, `issue`, `pr`, `pr_title`, `record` (the decision record's path at the head, or null),
  optional `plans_dir` (name it when the record is not in the directory the head's config names), `control` (true for a
  healthy PR), `items` (the key: `id`, `weight` 1 or 3, `defect`; none on a control) and `accepted` (decisions the ticket or record accepted: `id`, `what`, and `source`, `ticket` or
  `record`). Three optional fields serve a review that reads installed source or sibling repos:
  - `install`: an argv, such as `["npm", "ci", "--ignore-scripts"]`. The kit runs it in each checkout of the lane and
    of a header arm, after the clone and before any session, so `node_modules` is on disk there. It detects no package manager. A plain, blind or
    prompt-file arm runs no install. An install that exits non-zero records the run as `install-failed`, a void.
  - `siblings`: a list of `{slug, store, default_branch, sha}`. `slug` is owner/repo, `store` a bare repo like the
    case's own, and `sha` the sibling's commit as of the head date, which the author picks. In the lane arm
    and in a header arm the kit makes a bare copy at `<work>/siblings/<owner>/<repo>.git` that holds only the default branch at that sha, and a
    clone of it at `<work>/<repo>`, beside the checkout. The clone's origin is `https://github.com/<slug>`, read
    through `url.<bare>.insteadOf`, so its fetches stay local. The sessions of these arms get the same insteadOf through
    git's environment config, for the HTTPS and SSH forms with or without `.git`, so a git command that names a
    served URL reads the bare copy from any directory.
  - `tags`: a list drawn from `library`, `cross-repo`, `naming`, `layout`, `comment` and `outsider`, for `score --tag` and
    `compare --tag`. `outsider` also says that the change needs the outsider session: a `review-lead` run of the case
    without that session is `incomplete`. Tag each case whose change is critical, which means that it changes what an
    outsider can do, before a replay of `review-lead`. `naming`, `layout` and `comment` mark a case whose key has an item on a name, on where code sits, or on a comment.
    Give such an item weight 1, so that a `[note]` on it counts in full. Never list a name, a layout or a
    comment under `accepted`: review-lead may report one although a decision fixed it.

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
  calls; the gates before a review are not run. A case with no record gets a stub record commit. The kit serves no
  render, no Figma and no design reviewer, so `lane-review.sh` adds its own lines at the end of the review prompt: they
  say so, tell the session to review the code, and rule out the reasons `render-unavailable`, `frames-unlocatable` and
  `seat-unavailable`.
  On a head that `outsider-signals.sh` flags, the outsider session runs beside the two others, as in `run.sh`, and its
  draft goes to the review session and to the join. When it fails, it alone runs once more. When it fails again, the run
  stops: it posts nothing, starts no second round, and `lane.status` and the record's `detail` start with
  `miss: outsider-unbound`. The local `gh` says that the repo is private, so the verdict keeps its lines about old leaks.
  `cost_usd` and `sessions` hold each try that left a result file. A session that was killed left no price. The run record
  then names it under `unpriced`, such as `outsider-1`, and `cost_usd` is a lower bound.
- `review-lead`: `/review-toolkit:review-lead` as a person starts it, below.
- `plain`: the plain review, through `plain-review.sh run`.
- `blind`: pass 1 alone, through `plain-review.sh run --prompt pass-1-review.md`.
- a path to a `.md` file whose header says `spawn: claude`: a header arm, below.
- a path to any other `.md` file: that prompt through `plain-review.sh run --prompt`, the candidate-prompt arm.

An arm file's name is its stem. `run` refuses one named `lane`, `review-lead`, `plain` or `blind`, and two arms of one name.
Each run record holds the file's path (`arm_file`), its `arm_sha256` and, for a third-party arm and for `review-lead`, the
`upstream_sha`.

`run --lane-at <sha>` runs the lane arm from a worktree of this repo at that commit: its own `lane-review.sh`, and so its
step order, `run.sh`, `plain-review.sh`, prompts and lane tools. It runs the `review-lead` arm from the same worktree.
Installs, served siblings, grading and scoring stay this checkout's, and so do the other arms. The batch file's `run_sh` is that sha. The worktree sits in `<out>` and is removed
when the batch ends. `run` refuses a commit with no `lane-review.sh`, or with a `run.sh` this kit cannot read.
The lane arm of a commit whose `lane-review.sh` does not name the outsider session runs without it. These are the commits
from before that session, and those from 4887749e, which gave it to `run.sh`, up to the one that gave it to this kit. So such
a commit from 4887749e on replays without a session that its own lane runs had.
Both sides run in the sandbox. A lane from a commit with no `reach.md` beside its `lane-review.sh` does not get the lines
that say what the session cannot reach, so its sessions can lose turns on refused searches.

### Header arms

`key: value` lines, a `---` line, then the prompt:

- `spawn: claude` (required): one `claude -p` session in a fresh checkout of the head.
- `allow: <tools>`: its `--allowedTools`. The default is `Read,Grep,Glob,Write,Skill,Bash(git *)`.
- `plugin-dir: <path>` and `upstream: <repo> @ <full sha>`: both, for a third-party arm. The path is relative to the arm
  file. `run` refuses the arm before any session when the checkout there is not at that sha. The session gets
  `--plugin-dir <path>` and the Skill tool, and may read that dir.

Each header arm is served what the lane is: the case's `install` and `siblings`, and the local `gh`. No stub record is
committed. `gh issue view` answers for the digits the case's `issue` ends in, so a Jira case is read through it too. An arm
that is to call `gh` names `Bash(gh *)` in its `allow`. In the checkout's `.claude/second-shift.config.json` the kit turns
another tracker into `github`, and names the record's directory (`plans_dir`) as `paths.plansDir`. git reports neither as a
change. A failed install is a void. Each run record says `served: true`; one written before header arms were served has
no such key, and `compare` refuses to mix the two.

The prompt may use `{checkout}`, `{base}`, `{head}`, `{effort}`, `{ticket}` (the path of a copy of `ticket.md`), `{out}`,
`{pr}`, `{issue}` (the number `gh` answers for), `{base_branch}` and `{scratch}`. The session writes its verdict to the
file `{out}`, in the lane's form: a `verdict:` line, `## Findings` with `[blocker]` and `[note]` tags, `## Notes`. No file, or one with no `verdict:` line, is a `no-verdict` run. The checkout holds the
PR's decision record when it has one, but the kit does not point the arm at it, so its findings on a record-only decision
are counted apart, as the plain arm's are.

`arms/code-review.md` runs the built-in `/code-review` at the run's effort, then transcribes its findings into that form.
It is not pinned to a sha: each run records the CLI version (`cli`) and the typed level (`code_review_level`).

### The review-lead arm

```
REVIEWER_MODEL=<m> replay.py run <cases> <old-out> --arms lane,review-lead --lane-at <old sha> --runs 8
REVIEWER_MODEL=<m> replay.py run <cases> <new-out> --arms lane,review-lead --runs 8
replay.py compare <old-out> <new-out> --arm review-lead
```

One session runs the skill from this checkout, or from the `--lane-at` commit, which the record names in `upstream_sha`.
review-toolkit, design-toolkit and dev-pipeline all come from that commit. `arms/review-lead.md`, always this checkout's,
gives it the PR, the base branch and the ticket, and four facts of the replay; it does not say how to review. Background
tasks are on, and the session waits for them up to the run's timeout. The blind review it starts runs through
`claude-shim.sh` on `REVIEWER_MODEL`, and writes to the run's own `<work>/tmp`. The skill makes no offer to post, and
its frame comparison reports what it could not compare.

The verdict is `<work>/scratch/report.md`, the report the skill's join writes. The run record adds:

- `steps`: whether the `blind` review, the `join` and the `format` check ran, read from files and the transcript. The blind
  review ran when its `status` file reads `ok`, the join when the report holds the join's hidden line, and the check
  when the session called the checker of the pinned commit and the report passes it. `outsider` is there in two cases: the
  case has the tag `outsider` and a file of the commit's review-lead skill names `outsider-review.md`, or the review started
  the session. It ran when `status` in `<work>/tmp/plain-review-<head>-outsider` reads `ok` and `verdict.md` there has a
  `## Findings` line.
- `seats`: the reviewer types that ran. No seat is required.
- `unpriced`: the sessions with no result file, such as a killed blind review, or the first try of an outsider session that
  ran twice, because the second try clears its folder. Their cost is missing from `cost_usd`, which sums the lead, its
  seats and the blind sessions.

A run with a report and a step that did not run, or with a session that left neither a result file nor a transcript, is
`incomplete`: its `detail` names the gap, it is not graded, and it lowers the share of runs graded. A round that writes no
report is `no-verdict`.

### Candidate arms

A whole-replacement arm is screened once, on the dev cases: the replay case set as it stands. A held-out set, new cases
kept apart, and repeated finals are added only when a whole-replacement finalist exists. A CC-BY-SA or unlicensed winner
stays bench-only until the operator rules.

## What a session can reach

- `claude-shim.sh` runs every session with `--setting-sources project` (`REPLAY_SETTING_SOURCES` overrides it),
  no MCP server or connector, no web search and no web fetch. Under user settings a session takes the operator's effort level, model and plugins, and a tracker
  connector can read today's ticket. The one user setting kept is `effortLevel`, the effort the lane runs at: the kit
  reads it and passes it as `--effort` to every session, grader included, and records it per run. `REPLAY_EFFORT`
  overrides it. `run` refuses to start when neither sets one, and `compare` refuses batches of different efforts.
- The `gh` of the lane and of a header arm is `./gh`, which answers from local files. The checkout's origin is a bare
  repo holding only the branch and the base.
- One sandbox holds the whole run with all its sessions, the same for every arm and for both sides. The case's `install`
  runs before it, outside. The system refuses these reads, for every tool: the home folder, this checkout, `<out>` with the
  other runs and the folder that holds `<out>`, the cases and their stores, the shared temp folders, the global
  `node_modules`, and the Claude configuration folder. Readable are the run's folder, the scripts and plugins that the arm
  runs from, the programs, the parts of the configuration folder below and, on macOS, `~/Library/Keychains`, which holds
  the login. The rest of the disk, such as `/usr`, stays readable.
- The folder that holds `<out>` stays readable when it is `/` or when a program of the run is in it, such as
  `/usr/local`: the sessions could not start that program. Then a run can read what stands beside its `<out>`.
- In the configuration folder a run can open the state file `.claude.json` with its copies, the transcripts of its own
  sessions, but not those of an earlier attempt, and a fixed list of names: `CLAUDE_WRITES` and `CLAUDE_READS` in
  `replay.py`. The file history, the plans and the prompt history are refused, and so is each name that a later Claude Code adds. When
  sessions fail after an update of Claude Code, look there first for a missing name.
- A run may write its own folder, its transcripts, the state file and the names in `CLAUDE_WRITES`. On macOS a `mktemp`
  with no template fails, because it ignores `$TMPDIR`.
- Only `api.anthropic.com`, the host of the model, and `platform.claude.com`, which renews the login, can be reached.
- The prompts of the lane's review session and of each header arm with `Bash` in its `allow` hold `reach.md`: what is not
  in the run cannot be reached, and the session is not to search for it. A case gives a review its packages and sibling repos
  through `install` and `siblings`.
- When a run ends, also on an error, its timeout, Ctrl-C or TERM, the kit ends every process whose working folder is in the
  run's folder. That includes a shell of yours that is open there. After a kill of the kit, the next `run` on the same
  `<out>` does it first. A process that moved to a folder outside the run is not looked for. While one kit works on an
  `<out>`, a second `run` on it exits 2.

The kit does not judge or record which outside places a session tried to read. A new run is void only when its `install`
failed. A stored record that lists `violations`, from a batch before the sandbox, stays void.

## Run, grade, score

```
REVIEWER_MODEL=<m> replay.py run <cases> <out> --arms lane,plain,blind,<arm.md> --runs 8 [--lane-at <sha>] [--only id,...] [--jobs 3]
JUDGE_MODEL=<m> replay.py grade <cases> <out>
replay.py score <cases> <out>
```

Both models are the operator's to name, an alias or an id; the kit has no default and refuses a missing one. Each run
records the models the CLI resolved.

`<out>` must sit outside any git work tree and below no `CLAUDE.md`, `CLAUDE.local.md` or `AGENTS.md`, as the lane's
blind sessions under `$TMPDIR` do: a session reads its enclosing repo's git status and its ancestors' instruction
files, so an out dir inside a notes repo hands the reviewer that repo's recent commits. `run` refuses one that does not.
Claude Code cuts the name of a transcript folder at 200 characters, so `run` also refuses an `<out>` and case id whose run folder
(on Linux, whose session folder) has a longer path.

`run` writes `<out>/runs/<case>-<arm>-<run>.json` (verdict text, resolved models, CLI version, setting sources,
cost, wall time, session ids, the sandbox's version) and `<out>/batch-<time>.json`. A run that Ctrl-C or TERM cut off gets no record.

`grade` gives each case's verdicts blind ids (`<case>-Z01`, ...), drops the record-row table and the lines that name
an arm, and has one `JUDGE_MODEL` session grade them all against the key: `grades/<case>/verdicts-blind.md`, `mapping.json`
and `grades.json`, the October kit's format. Per verdict and key item: `blocker-hit`, `note-hit` or `miss`, with
evidence; every other finding under `offkey` with `sev`, `pillar`, `judgement` (`real`, `doubtful`, `wrong`) and
`accepted` when it asks to undo an accepted decision. An item that a `- dropped:` or `- decided:` line under `## Notes`
names also gets `removed: {"<K>": "dropped"}` or `"decided"`. Its class does not change. `grade` exits 1 on any other
value.

`score` writes `score.md` and `score.json`: per item, the blocker and note hits of each arm over its runs, and per
arm the spread of per-run scores and the findings against it. A known defect raised as a blocker counts its weight;
a weight-3 item raised only as a note counts half; a weight-1 item counts in full either way. Against an arm:
findings judged wrong, findings that undo an accepted decision, and every blocker on a control. A finding on a
decision only the record accepts is counted apart for an arm that never sees the record (every arm but `lane` and `review-lead`):
compare "on accepted decisions" only between arms that see what accepted it. Wrong findings of
the advisory pass (`test-quality`, `maintainability/convention`) are counted on their own. Read per-item counts and
spreads, never one total. Each arm also gets the key items its judge step removed and its `- dropped:` and `- decided:`
lines, summed over its runs, so an item that was seen and then removed does not read as never seen. They change no score.
`score.json` records each case's tags. `score --tag <t>` scores only the cases tagged t
into `score-<t>.md` and `score-<t>.json`, and leaves the whole-batch files as they are.

## The end read

```
REVIEWER_MODEL=<m> replay.py run <cases> <old-out> --arms lane --lane-at <sha of the last read's lane> --runs 8
REVIEWER_MODEL=<m> replay.py run <cases> <new-out> --arms lane --runs 8
replay.py compare <old-out> <new-out> [--arm lane] [--old-arm <a>] [--new-arm <b>] [--tag <tag>]
                  [--no-record] [--alpha 0.05] [--trials 4000] [--seed 1]
```

One read at the end of the prompt work: two batches of 8 runs, about $200. `old` is the lane as of the last read, the
`run_sh` sha of that read's row in `changelog.md`, and `new` is the final lane. Run both fresh, in the same session window
at the same effort, model and case set. Never compare against a stored batch. Grade and score both outs before the
compare. Spend more runs only when the read shows a loss, to find the change that caused it.

"No loss" means only that no drop was caught. A drop of the size on the Detectable line is caught about half the time. The
result row states that size.

A candidate arm (more merged blind runs, an adopted skill, a completeness candidate) runs in the end read only when the
operator adds it, at about $100 a batch. It takes a seat on a gain: `compare --old-arm lane --new-arm <candidate> --tag <t>`
prints SEAT when E on the tagged cases rises above the bar that an unchanged arm crosses about 5% of the time, and no loss
test fails, on the tagged cases or on the whole batch. A gain inside the run-to-run spread takes no seat.

Both outs must be scored first, by this version of `score`: it keeps each graded review's score, findings and removals.
A loss is any one of:

1. E, the sum over cases of the mean graded review's score, drops below its bar.
2. Blockers on controls, per graded review, rise above their bar.
3. Wrong findings plus findings on accepted decisions, per graded review, rise above their bar.
4. The share of runs that reached a graded verdict, out of the runs the kit did not void, drops below its bar; or a
   case has fewer than 2 graded reviews in the new batch only, with at least 2 runs not void. A change that makes
   reviews fail or time out loses here, even when the verdicts it does post score well. A void is a failed install
   or a stored record that lists `violations`: a fault of the kit, so it is counted and reported, never a loss.

A case with fewer than 2 graded reviews in either batch is left out of 1 to 3, and the report names it. Each bar is the
`alpha`/4 tail of what two batches of an unchanged arm show, drawn by resampling whole graded reviews case by case out
of both batches pooled. Items that move together in one review and findings that come in clumps keep their spread;
nothing assumes independent items or Poisson counts.

`compare` writes `compare.md` and `compare.json` into `<new-out>`, prints the table, and exits 1 on a loss, 0
otherwise, 2 on batches of different case sets, on batches where no case has 2 graded reviews in both, or on a
`score.json` written before per-review scores or removal counts. It reads every batch file of each out that lists the
compared arm, and exits 2 when there is none or when their effort or `reviewer_model` differs or is missing. It exits 2 as
well when an arm's runs are partly `served` and partly not, in one out or, for one arm, across the two. The report
gives both sides' CLI versions, `run.sh` shas and resolved models, with a warning when the models differ, and the removals
per graded review, which are no loss test. Its Detectable line
names, for these batches, the smallest drop of E it catches about half the time and the rise each count test needs.
More runs narrow every bar. The bars do not cover grader drift: the two batches are graded in separate judge sessions,
so grade both with the same `JUDGE_MODEL` and grader.

On exit 0 or 1 `compare` appends one row to this kit's `changelog.md`, unless `--no-record` is given; commit it. The row
names no case, repo, PR, ticket or path. An arm's name is in it, so give a candidate's file a name that is fit to publish.

`compare --tag <t>` runs the four loss tests on the cases tagged t and again on the whole batch, into `compare-<t>.md` and
`compare-<t>.json`; `compare.md` and `compare.json` stay as they are. A loss in either set exits 1. On the tagged cases it
adds a gain test: a gain when E on them rises above the 5% upper tail of the same resampled null, whatever `--alpha` is.
The gain does not change the exit code. It exits 2 on a `score.json` written before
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
