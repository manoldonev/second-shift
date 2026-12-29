# Config schema guide (static context)

Machine contract: [`schema/second-shift.config.schema.json`](../schema/second-shift.config.schema.json) (JSON Schema 2020-12), `configVersion: 3`. Enforcement the plugins actually run: [`config-lint.sh`](../plugins/dev-pipeline/tools/config-lint.sh) — shipped **inside the dev-pipeline plugin** (so installed-cache consumers can run it), invoked by `/second-shift:onboard` and `/second-shift:doctor` (the scheduler itself does not re-lint). It checks a config against a copy of the schema beside it, `second-shift.config.schema.json`, and adds only the rules that a schema cannot state. An edit of the schema goes into both files, which CI compares. Worked examples: [`valid-github-full.json`](../plugins/dev-pipeline/tools/config-lint-fixtures/valid-github-full.json) and [`valid-jira-readonly.json`](../plugins/dev-pipeline/tools/config-lint-fixtures/valid-jira-readonly.json). Upgrading from `configVersion: 2`: [`migrations/v2-to-v3.md`](migrations/v2-to-v3.md).

Required: `configVersion`, `tracker`, `commands`. Everything else is optional.

| Group | What goes here | Who reads it |
| --- | --- | --- |
| `tracker` | `type`: `github` or `jira`; `writes` (default true for github, false otherwise — under `false` the sessions start without Atlassian write tools; `true` under jira does not allow them either, only an allow rule for `mcp__<server>__<tool>` in the operator's Claude Code settings does; on github the scheduler still swaps the claim labels and posts the claim marker and the closing comment); `branchPrefix` (the work branch is `<branchPrefix><key>`, a jira key lowercased; a run with no prefix, here or in the per-engineer file, stops with `env-branch-prefix`); `keyPattern` (a key that does not match is refused); `labels` (github only: `queue`, `claimed`, `blockers` roles). The lane has no identity setting: it writes through the `gh` and git login of whoever launches it | `/dev-pipeline:run` (`run.sh`) |
| `commands` | The check truth table, a map keyed by an id. The scheduler uses the sole key, else the key equal to the main checkout's directory name (also from a linked worktree); the ids are not checked against anything. Per id: `lint`, `typecheck`, `test`, `format` (`null` = not available); `lanes` (SETUP-only steps, run first and fail-fast, each `cwd` a path under the worktree); `extraLanes` (additive checks, gated by `when` changed-file globs; `failureClass` is optional and changes nothing); `allowUnverified` (declares a repo with no check at all). `testRunners` and `testSupport` are ignored: delete them before v22.0.0, which refuses them | `/dev-pipeline:run` runs every configured check after every build, plus the ticket record's `## Checks`, and every one blocks. Lane commands run with `SECOND_SHIFT_CONFIG` and the other seam vars scrubbed from their environment |
| `reviewers` | Registry deltas (`add`/`remove`); `webComponentGlobs` (the paths that route `a11y-reviewer` and the design-fidelity dimension; default the repo-wide `**/*.{tsx,jsx,vue,svelte,css,scss,less}`; `[]` declares no web-component surface); `tierMap` (retarget an abstract model tier); per-agent `modelOverrides` (`haiku` \| `sonnet` \| `opus` \| `fable`, or a tier name; Fable also ships as the `cross` tier — see [`model-tiering.md`](../plugins/review-toolkit/model-tiering.md)). The lane's review is one session and reads none of these keys: it dispatches only a design-fidelity reviewer, on a record with design frames, picked by `design.provider` | the ad hoc `/review-toolkit:review-lead`; `/second-shift:doctor` (`add`) |
| `paths` | `plansDir` (default `docs/plans`: the committed intake record `<plansDir>/<repo>-<key>-decisions.md`, and the build's task plan beside it; the plan-mode plans directory is Claude Code's own `plansDirectory` setting, not this key) | `/dev-pipeline:run`; `/review-toolkit:shakedown` reads `plansDir` to find the record |
| `design` | `provider`: `figma` \| `claude-design` — the design-fidelity axis. The provider picks the design-fidelity reviewer, in `/dev-pipeline:run`'s review and in the ad hoc `/review-toolkit:review-lead` alike: `claude-design` picks `design-faithful-reviewer`, and `figma` or no provider picks `figma-faithful-reviewer`; a handoff URL in the record does not change the pick. Key absent = no provider declared, not off: `/dev-pipeline:run` requires no design section in the record, and review-lead still routes `figma-faithful-reviewer` on a diff that matches `reviewers.webComponentGlobs`; `webComponentGlobs: []` or `reviewers.remove` turns it off. Optional `liveRender` `{ command, smokeCommand?, readyProbe? }`: after every build the scheduler renders each `## Design frames` row of the record with `command` (`{route}`, `{state}`, `{out}`), then runs `smokeCommand` (`{route}`, `{mustShow}`, optional `{textScale}`), which must fail unless the route shows the row's must-show value; with `{textScale}` it runs at `1` and at `2` and must also fail when any text overflows or is clipped (without it, the run notes `scaled smoke: not configured`). `readyProbe` is curl-checked first. `servers` and `storageState` are ignored: delete them before v22.0.0, which refuses them. A provider repo's record carries frames rows or `Design: none — <reason>`. See [`live-render.md`](live-render.md) | `/dev-pipeline:run` (the route smoke); the build and review sessions (the review picks its design-fidelity reviewer by `provider`); the design-toolkit skills |
| *(launch only)* `--max-rounds` and the `RUN_*` limits | Per launch, never in the config: `--max-rounds` (3), `RUN_CHECKS_RED_MAX` (3), `RUN_BUILD_TIMEOUT` (7200 s), `RUN_REVIEW_TIMEOUT` (3600 s, the bound on each session of a review round: pass 1, the plain review, the outsider session of a flagged PR and the review session), `RUN_LANE_TIMEOUT` (1800 s, the bound on each setup lane, check and smoke command), `RUN_COST_CEILING` (100 USD) | `/dev-pipeline:run` |
| *(env only)* `RUN_WATCH_CMD`, `RUN_WATCH_EDITOR` | Per machine, never in the committed config: a way to watch a `--detach` run. `RUN_WATCH_CMD` (unset = off) is a path to an executable the detached run calls once, when its worktree is first ready, as `<cmd> <issue> <repo> <detach-log> <worktree>`, under a 10 s bound; whatever it does is one `watch:` line in the run log and changes no outcome. The bundled `skills/run/herdr-adapter.sh` opens a herdr workspace `<repo>#<issue>` with a tab per launch: the log live with a sidebar state, and the current BUILD/REVIEW session's transcript below it. `RUN_WATCH_EDITOR` (`code` \| `cursor`) makes the adapter open the worktree in that editor too | `/dev-pipeline:run --detach` |

Principles:

- **If two forks differed on a value, it's config.** If they differed on *behavior*, it's a config-selected adapter (`tracker`, or the `design` provider axis).
- **No domain knowledge in config.** Prose-shaped knowledge goes to extension files ([`extension-points.md`](extension-points.md)); config stays enumerable and lintable.
- **A published key has a reader.** [`check-dispatchers-and-readers.sh`](../scripts/check-dispatchers-and-readers.sh) fails when nothing under `plugins/` reads a key; a key nothing reads leaves the schema at the next major, with no `configVersion` bump, and config-lint rejects it as an unknown key, with the path of the key and the migration pointer.
- `configVersion` bumps only on breaking schema changes to keys that are read; plugins support one version per release. The migration contract and per-version upgrade docs live in [`migrations/`](migrations/README.md); config-lint fails older/newer configs with the pointer, never a bare "invalid".
- **The scheduler's environment knobs are spelled `RUN_*`:** `RUN_CLAUDE`, `RUN_GH` (alias `GH`), `RUN_WORKTREE_ROOT`, `RUN_BUILD_TIMEOUT`, `RUN_REVIEW_TIMEOUT`, `RUN_COST_CEILING`, `RUN_CHECKS_RED_MAX`, `RUN_LANE_TIMEOUT`, `RUN_WATCH_CMD`, `RUN_WATCH_EDITOR`. `run.sh -h` is the table of record.
- **The base branch is `baseBranch`, else the remote default branch** (the clone's `origin/HEAD`, else the default branch that the remote names, falling back to `origin/main`, then `origin/master`, when it names none). Set `baseBranch` (a bare name on origin, e.g. `"develop"`) when the repo integrates on a branch other than the host default: the lane forks from it, opens its PR against it and reviews against it, and a configured branch that does not resolve on origin refuses the run before the claim (`env-base-unreadable`) — never a silent fall back. With a branch other than the default, a merge does not close the GitHub ticket, because GitHub reads `Closes #<n>` only on a merge into the default branch: someone closes it by hand. The run-state labels go at the close only when the unclaim workflow is on the default branch; else remove them by hand.

## Result lines of a test command

A configured check, usually `test`, can print one line for each test file that it ran:
`file<TAB><passed|failed><TAB><path from the repo root>`. When the check is red, the scheduler leaves the
`passed` lines out of the excerpt that the next build gets, so that they do not push out the failure.
The lines decide nothing else: the exit code of the check counts, and each command of the record's
`## Checks` runs in every round.

## Per-engineer override

The config is committed, so its values are the team's. One value may be personal: the branch
namespace. It goes in `.claude/second-shift.config.local.json`, beside the config, and the file
stays out of git:

```json
{ "tracker": { "branchPrefix": "jdoe/" } }
```

- `/dev-pipeline:run` and `/dev-pipeline:build` use its `tracker.branchPrefix` in place of the
  committed one, and the run log names the override and the prefix it replaced. With
  `SECOND_SHIFT_CONFIG` set, the prefix is read from the `.local.json` beside that file.
- It may set that key and nothing else. A personal file must not change what the team's runs
  check or how they claim, so any other key is refused (`env-config-local`), as are an empty
  prefix, a file that is not a JSON object, and a file that is committed.
- `config-lint.sh` lints it beside the config, so doctor and onboard report the same problems
  before a run hits them.
- A cross-repo setup that finds one repo's branch by name from another (a UI CI looking for the
  backend branch) needs the same override in both repos.
