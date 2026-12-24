# v2 → v3 — the scheduler replaces the gates

`/dev-pipeline:run` is now one scheduler script: it claims the ticket, commits the intake record
as the branch's first commit, runs fresh build sessions, runs every configured check itself, runs
the route smoke for design tickets, and binds a fresh review session's verdict comment to the
current head. The gates, the committed verdict record, the render receipt and the lane-only tools
are gone, and so are the config keys only they read. `configVersion` is `3`; config-lint rejects a
`2` with a pointer here, and names every removed key it finds. `/dev-pipeline:run` refuses an
unmigrated config before it writes anything (`env-config-stale`, exit 2), naming the keys it found.

Part 1 is the config, field by field. Part 2 is what to delete from your repo outside the config.

## Part 1 — config

### `configVersion: 2` → `3`

Bump it once every key below is gone, and point `$schema` at the new release's schema (the ref your
settings pin moves to) — the old schema requires `topology` and `configVersion: 2`, so an editor
validating against it flags the migrated file. `/second-shift:onboard` writes the new shape,
`$schema` included; `/second-shift:doctor` names each stale key.

### `topology` (the whole block) → nothing

Nothing reads it. Delete the block, and move anything you still need to where it now lives:

| Key | Instead |
| --- | --- |
| `topology.type` | Nothing. Each repo is onboarded on its own, with its own config. |
| `topology.repos.<id>.path` | Nothing. Checks and the render run in the ticket's worktree of the repo the config lives in. |
| `topology.repos.<id>.baseBranch` | The top-level `baseBranch`; unset, the remote default branch (`git symbolic-ref --short refs/remotes/origin/HEAD`, falling back to `origin/main`, then `origin/master`). |
| `topology.repos.<id>.worktreesDir` | `export RUN_WORKTREE_ROOT=<dir>` when you launch. Default: `<parent of the main checkout>/<repo>-worktrees`. |
| `topology.repos.<id>.ticketTag` | Nothing routes on it. Say which repo the work is for in the ticket. |

`commands` keeps its shape — a map keyed by an id — but the ids are no longer checked against
anything. `/dev-pipeline:run` uses the sole key, else the key equal to the main checkout's
directory name (also when it runs from a linked worktree). A single-repo config keeps working unchanged.
A config with more than one `commands` key (a v2 `be-fe-pair` or `monorepo`) must resolve to this
repo's own entry, the id whose `topology.repos.<id>.path` was `"."`: move every other entry into
its own repo's config so that one is the sole key, or rename it to the main checkout's directory
name. Otherwise no key resolves: the configured checks and setup lanes do not run. A ticket whose
record declares no `## Checks` then goes red as "no check is configured" on every attempt until
`checks-red-spent`, and one that declares checks runs only those.

### `gates` (the whole block) → nothing

`gates.mutation` had no reader. Delete the block. For mutation coverage, add your own mutation
tool as an `extraLanes` check.

### `stageParams` (the whole block)

| Key | Instead |
| --- | --- |
| `stageParams.webComponentGlobs` | **Moves** to `reviewers.webComponentGlobs`, same value. review-lead reads it to route the a11y and design-fidelity reviewers. |
| `stageParams.requiredLabels` | GitHub: `tracker.labels` — `queue`, `claimed`, and `blockers` for the do-not-pick-up set. JIRA: delete the key; nothing replaces it (`tracker.labels` is github-only). |
| `stageParams.planFilePattern` | Nothing. The committed record is always `<paths.plansDir>/<repo>-<key>-decisions.md`. |
| `stageParams.formatGlob` | Nothing read it. The format check is `commands.<id>.format`. |
| `stageParams.inertPattern` | Nothing. Every configured check runs after every build, so there is no inert-diff classifier to override. |

### `grillWaivers` → nothing

config-grill findings are advisory now: `/second-shift:doctor` and `/second-shift:onboard` report
them as `WARN`, never `FAIL`, so there is nothing to waive. Delete the key.

### `commands.<id>.lintAutofixes` → nothing

The scheduler runs `lint` as a blocking check in the ticket's worktree after every build, and
nothing reads the flag. Configure `lint` as the non-mutating form (`eslint .`, not
`eslint --fix .`) and delete the key.

### `design.liveRender.tolerancePx` and `design.liveRender.cwd` → `design.liveRender.smokeCommand`

The pixel-tolerance compare is replaced by the route smoke: after every build, `/dev-pipeline:run`
renders each `## Design frames` row of the ticket record with `command`, then runs `smokeCommand`
(placeholders `{route}` and `{mustShow}`), which must exit non-zero unless the route shows the
row's must-show value — a data-test id or a copy string, one per row. A red smoke spends
one attempt on the checks-red counter (`RUN_CHECKS_RED_MAX`), never a round; its log goes to the
next build session. A record that declares design frames on a repo without both `command` and
`smokeCommand` stops the run as `env-smoke-unconfigured`.

`cwd` is gone with `topology`: the render runs in the ticket's worktree. In v2 it named the
topology repo that owned the harness, and only that repo's tickets armed the design check. If it
named a repo other than the one whose `path` was `"."`, move the whole `design` block (`provider`
and `liveRender`) into that repo's own config and delete it here; kept here, it arms every ticket
in this repo, and each must then declare design frames or `Design: none — <reason>`. If your
harness lives in a subdirectory of this repo, put the `cd` into the command itself.

### Checks now block

Nothing to change in the config, but know it: every configured check blocks. `lanes[]` setup
steps run first, then `lint`, `typecheck`, `test`, `format`, then every `extraLanes` entry whose
`when` globs match a changed file (or that has none), plus the ticket record's `## Checks`. The
old advisory status of `lint` and `test` is gone. `extraLanes[].failureClass` is still required
but no longer changes behavior. A setup lane's `cwd` is a path under the worktree.

### Before / after

```jsonc
// before (configVersion 2)
{
  "configVersion": 2,
  "tracker": { "type": "github", "branchPrefix": "claude/acme-" },
  "topology": {
    "type": "standalone",
    "repos": { "app": { "path": ".", "baseBranch": "main", "worktreesDir": "../acme-worktrees" } }
  },
  "commands": { "app": { "lint": "yarn lint", "test": "yarn test" } },
  "gates": { "mutation": false },
  "stageParams": {
    "webComponentGlobs": ["src/**/*.vue"],
    "requiredLabels": ["ready-for-dev", "in-progress"]
  },
  "grillWaivers": { "T2.formatGlob": "no formatter" },
  "design": {
    "provider": "figma",
    "liveRender": {
      "command": "yarn render:verify --route {route} --state {state} --out {out}",
      "cwd": "app",
      "tolerancePx": 2
    }
  }
}

// after (configVersion 3) — and `export RUN_WORKTREE_ROOT=../acme-worktrees` if you relied on worktreesDir
{
  "configVersion": 3,
  "tracker": { "type": "github", "branchPrefix": "claude/acme-" },
  "commands": { "app": { "lint": "yarn lint", "test": "yarn test" } },
  "reviewers": { "webComponentGlobs": ["src/**/*.vue"] },
  "design": {
    "provider": "figma",
    "liveRender": {
      "command": "yarn render:verify --route {route} --state {state} --out {out}",
      "smokeCommand": "yarn render:smoke --route {route} --expect {mustShow}"
    }
  }
}
```

### Dead-key removal — `reviewers.default`

Nothing read `reviewers.default`. The lane's review dispatches no reviewer panel, and
`/review-toolkit:review-lead` ignored the key. A major release removed it, and `configVersion`
stays 3. config-lint now rejects a config that carries the key, whatever its value, `[]`
included, and `/second-shift:doctor` reports it as a FAIL. Delete the key:

```jsonc
// before
"reviewers": { "default": ["security-reviewer"], "remove": ["db-reviewer"] }
// after
"reviewers": { "remove": ["db-reviewer"] }
```

To run a reviewer that routing does not select, name it when you invoke
`/review-toolkit:review-lead`.

### Dead-key removal — `paths.pipelineStateDir`

Only `/dev-pipeline:run` read `paths.pipelineStateDir`. The intake receipt's writer, the intake
stages and `/second-shift:doctor` always used `.claude/pipeline-state`, so a config that set the key
to another directory had its receipt written where the run did not look, and the run ended
`env-no-record`. A major release removed the key, and `configVersion` stays 3. The run now reads
the receipt and keeps its logs in `.claude/pipeline-state`, relative to the main checkout.
config-lint rejects a config that carries the key, whatever its value, and `/second-shift:doctor`
reports it as a FAIL. Delete the key:

```jsonc
// before
"paths": { "plansDir": "docs/plans", "pipelineStateDir": ".claude/pipeline-state" }
// after
"paths": { "plansDir": "docs/plans" }
```

If you had set it to another directory, move any run logs you want to keep into
`.claude/pipeline-state`, and keep that directory in `.gitignore`.

### Dead-key removal — `tracker.bot`

The lane no longer has an identity of its own. Every claim, commit, comment, verdict and commit
status is written through the `gh` and git login of whoever launches the run. A major release
removed the key, and `configVersion` stays 3. config-lint rejects a config that carries
`tracker.bot`, whatever its value, and `/second-shift:doctor` reports it as a FAIL. Delete the
block in both files:

```jsonc
// .claude/second-shift.config.json, before
"tracker": {
  "type": "github",
  "branchPrefix": "claude/acme-",
  "bot": { "enabled": true, "envVar": "GH_BOT", "wrapperPath": "~/.config/acme/gh-as-bot.sh" }
}
// after
"tracker": { "type": "github", "branchPrefix": "claude/acme-" }
```

```jsonc
// .claude/second-shift.config.local.json, before
{ "tracker": { "branchPrefix": "jdoe/", "bot": { "app": { "appName": "acme-dev-pipeline" } } } }
// after
{ "tracker": { "branchPrefix": "jdoe/" } }
```

`/dev-pipeline:run` does not wait for this. With the old block still in place it writes as the
operator and says nothing about it.

**Before you update,** let the runs in progress end. The lane recognizes only comments by the
account `gh` is logged in as, so it does not see a claim or a verdict that the bot posted:

- A plain launch on such a ticket ends `claimed-elsewhere`. Launch it with `--resume`, which posts
  a new claim marker and goes on. The bot's old verdicts stay expanded on the PR.
- The same holds between two engineers: the second one needs `--resume` to take over a run.
- `gh` must be logged in as a user, not as an App. An App's token cannot read `gh api user`, and
  the run then ends `env-tracker-unreadable` before it claims the ticket.

**What else changes:**

- The type-check hook now runs on the build's commits, because they are plain `git commit` calls.
  A commit whose type-check fails is denied.
- dev-pipeline no longer ships `gh-bot.sh`, `bot-commit.sh`, `install-gh-bot.sh` and
  `claim-issue.sh`. When a script or a permission rule of yours calls one, use plain `gh` instead,
  or plain `git commit` for `bot-commit.sh`.
- `/intake-toolkit:intake` writes to the tracker, and `design-toolkit:design-faithful` commits, as
  the operator.
- The commit hooks now see the commits of `design-faithful`. In a repo that configures a type-check,
  a red type-check denies the commit. The type-check judges the checkout of the session's current
  directory, as it does for every commit.
- The slug `env-bot` is gone. Remove it from a wrapper that reads the `terminal:` line.

**Delete by hand,** on each machine that had the bot:

- the wrapper script (`gh-as-bot.sh`, at `wrapperPath` or in `~/.config/<repo>/`) and the App's
  private key beside it
- the exported wrapper variable (`GH_BOT`, or the name in `envVar`), for example in the `env` block
  of `.claude/settings.local.json`
- the cache files `second-shift-bot-user-id` and `second-shift-bot-user-name` in the main
  checkout's `.git` directory

Uninstall the GitHub App only when nothing else uses it.

### Dead-key removal — `run`

A limit of a run is set when you launch it, not in the config. A major release removed the whole
`run` block, and `configVersion` stays 3. config-lint rejects a config that carries `run`, whatever
its value, and `/second-shift:doctor` reports it as a FAIL. Delete the block. If you had changed a
limit, set the variable in the shell that launches the run, or pass the flag:

| Key | Instead | Default |
| --- | --- | --- |
| `run.maxRounds` | `--max-rounds <n>` | 3 |
| `run.checksRedMax` | `RUN_CHECKS_RED_MAX` | 3 |
| `run.buildTimeoutSeconds` | `RUN_BUILD_TIMEOUT` | 7200 |
| `run.reviewTimeoutSeconds` | `RUN_REVIEW_TIMEOUT` | 3600 |
| `run.laneTimeoutSeconds` | `RUN_LANE_TIMEOUT` | 1800 |
| `run.costCeilingUsd` | `RUN_COST_CEILING` | 100 |

`/dev-pipeline:run` ignores an old `run` block and says nothing about it: the defaults apply until
you set the variable or the flag.

### Dead-key removal — `paths.runtimeData`

Close-out no longer keeps a worktree because of ignored data. After an approve it removes the
worktree, and `git worktree remove` deletes the ignored files in it. A major release removed the
key, and `configVersion` stays 3. config-lint rejects a config that carries it, whatever its value,
and `/second-shift:doctor` reports it as a FAIL. Delete the key:

```jsonc
// before
"paths": { "plansDir": "docs/plans", "runtimeData": ["apps/api/storage"] }
// after
"paths": { "plansDir": "docs/plans" }
```

**Before you update,** point the app at a directory outside the worktree for any data that must
survive a run. `/dev-pipeline:run` ignores an old key and says nothing about it, so the folders it
names are deleted with the worktree. Untracked files that git does not ignore are still archived
in the run's state directory first.

## Part 2 — outside the config

- **Delete the merge-boundary CI job.** It checked the committed verdict record, which the lane
  no longer writes, so it would red every PR. Remove `.github/workflows/second-shift-ci.yml`,
  `.claude/tools/second-shift-ci-check.sh`, and any `second-shift-delta-guard.*` you copied (the
  script and its workflow). Also drop `second-shift evidence` from the required status checks in
  branch protection, and any `needs:`/`if:` wiring to `second-shift-delta-guard` in your own
  workflows; otherwise every PR waits on a check that never reports. No consumer CI replaces
  them: never self-merging stays a human rule, and the review's verdict is a PR comment
  (`verdict: approve|needs-work`, `reviewed: <sha>`). The lane posts that bound verdict as the
  `second-shift/review` commit status on the reviewed sha, with no workflow file of yours. It is
  a different name from `second-shift evidence` on purpose, so a stale requirement is never
  quietly satisfied: to require the review at merge, add `second-shift/review` to the required
  checks (see [`team-rollout.md`](../team-rollout.md#what-is-a-gate-here)).
  `/second-shift:doctor` flags any of these that are still installed, and any `LANE_VERDICT_SUFFIX`
  reference under `.github/` or `.claude/`.
- **`/dev-pipeline:build` no longer drives the milestone gates.** `/dev-pipeline:run <ticket>`
  spawns the build sessions itself. `/dev-pipeline:build <ticket>` builds in your own session: it
  claims, cuts the worktree, commits the record and hands you the build prompt
  (`run.sh --handoff`); the scheduler's checks do not run on that path, so run them yourself, and
  review it with `/dev-pipeline:review <pr>`. `/dev-pipeline:run`, `/dev-pipeline:review`
  and `/intake-toolkit:plan-interview` keep their names. `/dev-pipeline:pipeline-retro` and
  `/dev-pipeline:perf-retro` are gone too.
- **`LANE_*` environment knobs are retired** and ignored if set (`LANE_ATTEND_MODE`,
  `LANE_GATE`, `LANE_OVERRIDE_TOOL`, `LANE_RUN_MODEL`, `LANE_SPAWN_*` and the rest). What
  survives, all read by `/dev-pipeline:run`:

  | Env | Default | What it sets |
  | --- | --- | --- |
  | `RUN_CLAUDE`, `RUN_GH` (alias `GH`) | `claude`, `gh` | the binaries |
  | `RUN_WORKTREE_ROOT` | `<parent>/<repo>-worktrees` | where worktrees go |
  | `RUN_BUILD_TIMEOUT`, `RUN_REVIEW_TIMEOUT` | 7200, 3600 | session ceilings, seconds |
  | `RUN_COST_CEILING` | 100 | USD, summed from each session's `total_cost_usd` |
  | `RUN_CHECKS_RED_MAX` | 3 | red check or smoke attempts |
  | `RUN_LANE_TIMEOUT` | 1800 | bound on each setup lane, check and smoke command, seconds |

  The build model comes from the ticket's
  `opus` / `sonnet` label; `--build-model` overrides it.
- **Delete `.claude/lane-overrides.tsv`** if you have one. The operator-override tool is gone: the
  queue label is the only go, and a design ticket that renders nothing says
  `Design: none — <reason>` in its record.
- **audit-toolkit is back, as a different plugin.** v20.0.0 removed it. It returns with one skill,
  `/audit-toolkit:sweep`, which reads your session transcripts and reports how second-shift's skills
  ran. Its old hook and the `/audit-toolkit:audit` and `/audit-toolkit:audit-history` skills are gone
  and do not return.

  1. The plugin is optional, and no other plugin needs it. To get it back on your machine, run
     `claude plugin marketplace update second-shift`, then
     `claude plugin install audit-toolkit@second-shift`, and restart Claude Code. When
     `claude plugin list` still shows an old copy, run
     `claude plugin update audit-toolkit@second-shift` instead of the install.
  2. Leave `audit-toolkit` out of `.claude/second-shift.lock.json`. A line there asks every teammate
     to install it.
  3. When your repo took its session-start check, `.claude/tools/second-shift-doctor.sh`, from
     v20.0.0, copy it again: that copy calls the plugin retired. Run `/second-shift:onboard`, or copy
     `templates/consumer/second-shift-doctor.sh` from the installed `second-shift` plugin over it, and
     commit the file.
  4. Delete the logs of the old hook: `rm -r .claude/audit`.
- **Committed records from earlier runs stay.** Verdict records, render receipts and progress
  files under `docs/plans/` are history; nothing reads or rewrites them.
