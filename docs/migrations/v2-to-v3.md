# v2 → v3 — what was removed, and what to do

`/dev-pipeline:run` is one script now, and it runs your checks itself. The parts below are gone, and `configVersion` is `3`. `config-lint` and `/second-shift:doctor` name each old key that they find. A run stops with `env-config-stale` on a v2 config, before it writes anything. Some keys left later, with `configVersion` still at 3: a run ignores them and does not say so.

Delete each key that you have. The table says what else to do. `/second-shift:onboard` reads this page and proposes the changes.

| Removed | What to do |
| --- | --- |
| `configVersion: 2` | Write `3` when the other keys are gone. Point `$schema` at the ref that your repo follows: the old schema rejects the new file |
| `topology.type`, `topology.repos.<id>.ticketTag` | Nothing. Each repo has its own config |
| `topology.repos.<id>.path` | A config with one `commands` id needs nothing. **With several ids, one must equal the directory name of the main checkout, or no configured check runs.** Rename the entry of this repo, or move the others to the config of their own repo |
| `topology.repos.<id>.baseBranch` | Move the value of this repo to the top-level `baseBranch`. Without it, a run uses the default branch of the remote |
| `topology.repos.<id>.worktreesDir` | Set `RUN_WORKTREE_ROOT` in the shell that launches a run. The default is `<repo>-worktrees` beside the main checkout |
| `gates`, with `gates.mutation` | Nothing read it. For mutation tests, add your own tool under `commands.<id>.extraLanes` |
| `stageParams.webComponentGlobs` | Move the value to `reviewers.webComponentGlobs` |
| `stageParams.requiredLabels` | On GitHub, move the names to `tracker.labels`: `queue`, `claimed`, and `blockers` for the labels that keep a ticket out. Under Jira, nothing |
| `stageParams.planFilePattern` | Nothing. The record is always `<paths.plansDir>/<repo>-<key>-decisions.md` |
| `stageParams.formatGlob` | Nothing read it. The format check is `commands.<id>.format` |
| `stageParams.inertPattern` | Nothing. Every configured check runs after every build |
| `grillWaivers` | Nothing. Those findings are warnings now |
| `commands.<id>.lintAutofixes` | Set `lint` to a command that changes no file, such as `eslint .` without `--fix`. A red lint blocks |
| `design.liveRender.tolerancePx` | Set `design.liveRender.smokeCommand`, with `{route}` and `{mustShow}`. It must fail unless the route shows that value ([`live-render.md`](../live-render.md)) |
| `design.liveRender.cwd` | The render runs in the ticket's worktree. For a subdirectory, put the `cd` into the command. **When `cwd` named another repo, move the whole `design` block to the config of that repo, the one with the harness.** Left here, it asks every ticket of this repo for design frames |
| `reviewers.default` | Nothing read it. To run a reviewer that is not selected, name it when you call `/review-toolkit:review-lead` |
| `paths.pipelineStateDir` | Runs always use `.claude/pipeline-state`. Move the logs that you want to keep there, and keep that directory in `.gitignore` |
| `paths.runtimeData` | **Before you update, point your app at a directory outside the worktree.** An approve removes the worktree, and the files in it that git ignores are deleted with it |
| `tracker.bot`, in the config and in `.claude/second-shift.config.local.json` | **Let the runs in progress end before you update.** A run now writes with your own `gh` and git login. Log `gh` in as a user, not as an App. A ticket that the bot claimed ends `claimed-elsewhere`: launch it with `--resume`. On each machine, delete the wrapper `gh-as-bot.sh`, the App's private key beside it, the exported variable (`GH_BOT`, or the name in `envVar`), and the cache files `second-shift-bot-user-id` and `second-shift-bot-user-name` in the `.git` directory of the main checkout. Uninstall the App only when nothing else uses it |
| `gh-bot.sh`, `bot-commit.sh`, `install-gh-bot.sh`, `claim-issue.sh` | In a script or a permission rule of yours, use plain `gh` and `git commit` |
| `run.maxRounds` | Pass `--max-rounds <n>` at the launch. The default is 3 |
| `run.checksRedMax` | Set `RUN_CHECKS_RED_MAX`. The default is 3 |
| `run.buildTimeoutSeconds` | Set `RUN_BUILD_TIMEOUT`. The default is 7200 |
| `run.reviewTimeoutSeconds` | Set `RUN_REVIEW_TIMEOUT`. The default is 3600 |
| `run.laneTimeoutSeconds` | Set `RUN_LANE_TIMEOUT`. The default is 1800 |
| `run.costCeilingUsd` | Set `RUN_COST_CEILING`. The default is 100 |
| The `LANE_*` variables | They are ignored. `run.sh -h` lists the flags and the `RUN_*` limits. The build model comes from the ticket's `opus` or `sonnet` label, or from `--build-model` |
| The CI job that read the verdict record | Delete `.github/workflows/second-shift-ci.yml`, `.claude/tools/second-shift-ci-check.sh` and each `second-shift-delta-guard.*`. **Remove `second-shift evidence` from the required checks, and each `needs:` on `second-shift-delta-guard`.** Otherwise every pull request waits for a check that never reports. You can require `second-shift/review` instead ([what is a gate here](../team-rollout.md#what-is-a-gate-here)) |
| `.claude/lane-overrides.tsv` | Delete it. A design ticket that renders nothing says `Design: none — <reason>` in its record |
| `/dev-pipeline:pipeline-retro`, `/dev-pipeline:perf-retro` | Nothing replaces them |
| The old `audit-toolkit`, with its hook and its `audit` and `audit-history` skills | Delete its logs: `rm -r .claude/audit`. The plugin of that name is now a different one, with `/audit-toolkit:sweep`, and it is optional. To get it, run `claude plugin marketplace update second-shift` and `claude plugin install audit-toolkit@second-shift`, then restart Claude Code. When an old copy is installed, use `claude plugin update` in place of the install. Leave it out of `.claude/second-shift.lock.json`. When `.claude/tools/second-shift-doctor.sh` calls the plugin retired, run `/second-shift:onboard` again and delete that script |

Records of earlier runs under `docs/plans/` stay. Nothing rewrites them.
