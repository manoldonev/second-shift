# Onboarding a repo

The [README's Get started](../README.md#get-started) is the first-run path. This page is the
detail behind it: what `/second-shift:onboard` writes and why, the config you may still need to
finish, and the manual path at the end.

## What onboard writes

`/second-shift:onboard` detects what git, `gh` and your package files can prove, asks the rest in
one batch, shows one accept-or-edit screen, and validates the config before anything lands. It
writes:

- `.claude/second-shift.config.json`: tracker and commands. Its first key, `$schema`, points
  at the pinned release, so editors validate it as you type.
- `.claude/settings.json`: the marketplace, following the `stable` tag with auto-update by default
  or pinned to a release tag (merged into your existing settings). It lists no plugins: each
  engineer installs them at user scope. Following `stable`, every teammate gets each release within
  minutes.
- `.claude/second-shift.lock.json`: the plugin versions `/second-shift:doctor` checks against.
- `.claude/tools/second-shift-doctor.sh`, wired as a SessionStart hook: on each session start it
  prints a "you're missing your accelerators" line and the install command if a pinned plugin is
  not installed. It never blocks.
- `.claude/SECOND-SHIFT.md`: what installs and which hooks run, so a teammate reads it before the
  trust prompt.
- On request (GitHub tracker): `.github/workflows/second-shift-unclaim.yml` and
  `.claude/tools/second-shift-unclaim.sh`, which remove the run-state labels when an issue closes
  ([team-rollout.md](team-rollout.md) has the permission it needs).

Commit those five files, plus the two unclaim files if you took them, in one PR, and merge it
before the first run: a run's sessions read the plugin settings from the base branch (`baseBranch` when set, else
the default branch). The two unclaim files must also be on the default branch, because GitHub runs
an `issues` workflow only from there. Onboard also
prints a CONTRIBUTING snippet to paste; it does not write it.

If the settings write is blocked, the merged document goes to
`.claude/settings.json.second-shift-proposed` with instructions to apply it.

## Finish the command table and give it a setup step

Detection covers JS package managers, Maven and Gradle (below), plus a Makefile fallback. On any
other stack (Python, Go, Rust, bun) onboard does not guess: every command under `commands.<id>` is
`null`. Fill in your repo's real commands. After each build, second-shift runs every configured check itself, and each
one blocks; a round with no check configured anywhere (config or the intake record's `## Checks`)
is red, not green. If verifying nothing is genuinely intended, for example in a docs-only repo, set
`commands.<id>.allowUnverified: true`.

Then add a setup step, on every stack: onboard never writes one, it only shows a commented-out
line on the review screen. Each run works in a fresh `git worktree` with no `node_modules` and no
`.venv`, so checks that need dependencies fail unless an install runs first. That is
`commands.<id>.lanes[]`: steps that run in order before the first build and again before the
checks, stopping at the first failure. A Python service, for example:

```json
{
  "configVersion": 3,
  "tracker": { "type": "github", "branchPrefix": "claude/" },
  "commands": {
    "app": {
      "lint": "poetry run ruff check .",
      "typecheck": "poetry run mypy .",
      "test": "poetry run pytest",
      "format": null,
      "lanes": [{ "name": "install", "commands": ["poetry install"] }]
    }
  }
}
```

The JS equivalent of the setup step is `[{ "name": "install", "commands": ["npm ci"] }]`. A
`null` or absent `format` simply runs no format check. `commands` is keyed by an id you choose;
with several keys the run uses the one equal to the main checkout's directory name. A workspaces
monorepo is still one entry: put the root scripts that cover every package in
`lint`/`typecheck`/`test`, give a per-package setup step its own `cwd` under `lanes`, and scope a
one-package check with an `extraLanes` entry and its `when` globs. A repo with a frontend in a
subdirectory and no root scripts is one entry too: onboard drafts its checks
([below](#a-frontend-in-a-subdirectory)), and each directory needs its own install step, such as
`{ "name": "install-frontend", "cwd": "frontend", "commands": ["npm ci"] }`. Every field is in [`config-schema.md`](config-schema.md).

Three monorepo traps:

- `when` globs are shell patterns matched against each changed path from the repo root: `*`
  crosses directory separators, and a brace set such as `*.{ts,tsx}` never matches, so a lane
  written that way silently never runs. (`reviewers.webComponentGlobs` does take brace globs.)
- `design` applies to the whole repo: once `design.provider` is set, an API-only ticket's record
  also has to say `Design: none — <reason>`.
- The run commits the intake record under `docs/plans/` as the branch's first commit, unformatted.
  A format check that scans every `*.md` fails on it before the build has done anything: add the
  plans directory to `.prettierignore` (or your formatter's ignore file).

The run does not lint the config at startup, so after editing it by hand run
`/second-shift:doctor`.

### A frontend in a subdirectory

Onboard reads the `package.json` of each immediate subdirectory when the root has none, or when the
root one declares no `workspaces` and has no `lint`, `typecheck`, `test`, `build` or `format`
script. Otherwise it reads the root one alone. It skips a hidden directory, one that git ignores,
and one with a test-only name such as `e2e/`. The topology line on the review screen names each
`package.json` that it did not read, except the hidden and ignored ones.

The directory's own lockfile picks the package manager, npm when it has none. Every command runs
from the repo root: `npm --prefix frontend run test`, `yarn --cwd web test`, `pnpm -C ui test`.

Corepack picks the version at the repo root, where the command starts, and not in the directory. So
when a yarn or pnpm directory pins an exact version in `packageManager`, and Corepack is installed,
the command names the pin: `corepack yarn@4.10.3 --cwd web test`, `corepack pnpm@9.12.3 -C ui test`.
Each machine that runs such a command needs Corepack; without it the check fails with "command not
found". The command holds a copy of the pin, so change it when the pin changes: until then the old
version runs, and the grill warns about it in onboard and in doctor. A pin that is no exact version
or that names another manager than the lockfile, and a machine without Corepack, keep the plain
command, and the provenance says why the pin is not used.

Several directories are joined with `&&` in directory order, after the Maven or Gradle command when
there is one: `backend/gradlew -p backend test && npm --prefix frontend run test`. A root Makefile
target keeps its check when no Maven or Gradle command fills it, and the provenance names the
script left out. When onboard finds no backend build, not even one that it drafts nothing for, the
review screen says so: add the backend's commands yourself.

### Java: Maven and Gradle

Onboard looks for `pom.xml`, `build.gradle(.kts)` or `settings.gradle(.kts)` at any depth, in files
that git does not ignore. A folder below a found build is a module of it and gets no commands of its
own. More than one folder down, a path through a test-only folder such as `e2e/` does not count. A
Gradle build that applies the Android Gradle plugin (a React Native, Capacitor or Flutter `android/`,
say) is not a JVM build: onboard leaves it and its modules alone.

It drafts the checked-in wrapper (`./mvnw`, `./gradlew`), and a subdirectory build runs from the repo
root through its own wrapper (`backend/mvnw -f backend/pom.xml`, `backend/gradlew -p backend`), else
through the one at the root (`./mvnw -f apps/api/pom.xml`). With neither, it drafts the system `mvn`
or `gradle` at the root and one folder down, and the provenance says "no wrapper". For a deeper build
it then drafts nothing, and the review screen and the grill name the build. It also drafts the system
`mvn` for a subdirectory wrapper older than maven-wrapper 3.1.1, which looks for `.mvn/` in the
working directory and so cannot run from the repo root. A Makefile target still fills a check the JVM
build drafts nothing for; where both have one, the JVM command is drafted and the provenance names
the target.

| Check | Maven | Gradle |
| --- | --- | --- |
| `test` | `-B -ntp test` | `test` |
| `typecheck` | `-B -ntp test-compile` | `compileJava compileTestJava` |
| `format` | `-B -ntp spotless:check`, when the pom declares Spotless | `spotlessCheck`, when the build applies Spotless |
| `lint` | `-B -ntp checkstyle:check`, when the pom declares Checkstyle | `checkstyleMain`, when the build applies Checkstyle |
| `build` (an `extraLanes` entry) | `-B -ntp -DskipTests package` | `assemble` |

A plugin the build file itself does not declare (one in a parent pom or a convention plugin, say)
leaves its check `null`: fill it in. Integration tests (Failsafe, or a Gradle `integrationTest`
task) are named in the provenance and never drafted, because they usually need Docker.

The drafted test runner cannot run a class that a Gradle build excludes from its `test` task. The
grill names each Gradle build file that mentions an exclusion (`exclude`, `excludes` or `setExcludes`
with a quoted pattern on the same line, or `excludeTestsMatching`). It does not work out which classes
that is, so read the file: the note can also be about a jar. JUnit tags, `include` lists, convention
plugins, variables and a pattern on another line than its `exclude` get no note. A Maven runner runs
each class, because `-Dtest` overrides the excludes of the pom.

When the build sits beside a root `package.json`, as when the frontend is built into the Spring Boot
jar, each check runs the JVM command first and then the `package.json` script, joined with `&&`.
When a root build already runs the npm tests in its own test phase (frontend-maven-plugin bound to
`test`, or a node-gradle test task, such as `npm_run_test` or an `NpmTask`, hooked to the `test`
task on one line), the npm test is left out so the frontend tests run once, and the provenance says
so. That holds for a subdirectory's npm test too, when only one subdirectory has a `test` script. In
any other case the npm test stays. In the same way, the npm part of `build` is left out when
frontend-maven-plugin in the root pom runs the `build` script of the same `package.json` during
`package`, with exactly `build`, `run build` or `run-script build` as its arguments. A plugin in a
Maven profile does not count, because the profile may be off, and neither does one with a `<skip>` or
a property such as `skip.npm`. When the pom uses the plugin in any other way, both parts stay and the
provenance asks you to check `pom.xml`. Gradle keeps both parts.

The grill warns, in onboard and in doctor, about each tracked build that no `lint`, `typecheck`,
`test` or `format` command calls. A command calls a build below the root when one of its parts, cut at
`&&`, `||`, `;`, `|` and line breaks, calls Maven or Gradle and names the build's folder, in an option
such as `-f` or `-p` or in the path of the wrapper. When a check runs `make` or a script, or calls Maven
or Gradle beside a `cd`, a variable or a parenthesis, the grill reports those builds as not evaluated.

## GitHub: labels

Onboard offers to create the labels. If you skipped that, create them now:

```bash
for l in ready-for-dev in-progress opus sonnet needs-spec-work needs-plan-review needs-intake-review epic; do
  gh label create "$l" || true
done
```

- `ready-for-dev` queues a ticket. You add it; nothing else does for a ticket you filed.
- `in-progress` is the claimed label: the run swaps the queue label for it when it takes a
  ticket.
- `opus` or `sonnet` picks the build model. Add it with the queue label; without one,
  `/dev-pipeline:run` sizes the ticket itself and records that the choice was its own. Only
  tickets that intake splits out of an epic get both labels automatically.
- `epic`, `needs-spec-work`, `needs-plan-review` and `needs-intake-review` block a run.

The queue, claimed and blocker labels can be renamed under `tracker.labels`; `opus` and `sonnet`
are fixed names.

The run writes its claim, commits, comments and PR as you, through your own `gh` and git login.
Log `gh` in as a user, not as a GitHub App: the run reads the login to recognize its own comments.

On JIRA there are no labels: intake and the run's sessions read tickets through the Atlassian
MCP, and since there is no sizing label `/dev-pipeline:run` sizes the ticket itself and notes that
the choice was its own (`--build-model` overrides). See
[the JIRA tracker README](../plugins/dev-pipeline/tools/tracker/jira/README.md).

## Reviewers and `review-context.md`

The lane's review is one session. It reviews the diff itself against the ticket and the intake
record, and it reads `review-context.md` when present. It dispatches one reviewer only: a
design-fidelity reviewer, on a record with design frames, picked by the handoff host or
`design.provider`. The other reviewers run when you run `/review-toolkit:review-lead` yourself, on
any PR. That ad hoc review reads `reviewers.add` (repo-local agents in `.claude/agents/`),
`reviewers.remove`, `reviewers.webComponentGlobs` and the per-reviewer files under
`review-context/`. Other files the reviewers read when present are listed in [`extension-points.md`](extension-points.md).

### Your first `review-context.md`

The one extension file worth writing early. Without it, the lane's review session and every
reviewer guess your stack and maturity from the diff and lower their confidence. With it, they key
on the sections you declare. Write only the sections that are true (all optional), using the exact names from
[extension-points.md → Authoring the review-context surface](extension-points.md#authoring-the-review-context-surface):

```markdown
# Review context — <your repo>

## Stack
Web framework + rendering model, job/queue system, data store(s), service languages.

## Maturity stage
E.g. "pre-auth MVP: no ownership parameter or tenant guards exist yet."
```

Two rules keep it honest: use the catalog's heading names exactly (a near-miss is flagged with
the rename), and never leave a heading with an empty or TODO body, since reviewers would quote it
back as policy. Onboard offers to scaffold this file from your answers.
`check-review-context-sections.sh --report` (review-toolkit `scripts/`) prints which reviewers are
running without context.

## Verify

`/second-shift:doctor` checks the installed plugins against the lockfile, the settings pin, the
config, and extension file names under `.claude/second-shift/`. It warns about headings in the context
files there that their readers miss. Every FAIL prints its fix, and the exit code is the FAIL count. Run it after cloning, after upgrades, and whenever the toolkit seems
missing.

Rolling out to the rest of the team, upgrades and rollback: [`team-rollout.md`](team-rollout.md).

## Reference

### Pair repos (BE/FE) under the pipeline

`/dev-pipeline:run` works on the checkout it is launched from; nothing fans a run out across
repos. A backend/frontend pair is two repos that each onboard on their own: `cd` into each and run
`/second-shift:onboard` there, for two configs and two separate runs. A ticket runs from the repo
that owns it. Intake records one repo's decisions; it does not split a ticket across repos.

**One feature across both repos.** Do it as two tickets, one per repo. Intake the backend one
first, and name the frontend checkout in the ticket or the backend's `CLAUDE.md` so the research
pass reads it. Put the API contract in the frontend ticket's body (the merged backend record under
`docs/plans/` is the written source). Run and merge the backend, then intake and run the frontend
ticket.

Give design support to the frontend only. When `reviewers.webComponentGlobs` is absent, the
default, `**/*.{tsx,jsx,vue,svelte,css,scss,less}`, matches a component or stylesheet at any
depth, so the ad hoc `/review-toolkit:review-lead` routes its accessibility and design reviews on
the frontend's UI files. The lane's review does not read the key: there the design review runs on a
record with design frames. Set the key when your components use another extension (for example
`["src/app/**/*.{html,ts}"]` for Angular) or when you want a narrower surface. A configured key
always wins. Set it to `[]` when the repo has no UI surface at all; then on an unarmed diff the ad
hoc review routes neither review, and config-grill reports the key as declared.

### Manual install

What onboard automates. In the repo's `.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "second-shift": {
      "source": { "source": "github", "repo": "manoldonev/second-shift", "ref": "stable" },
      "autoUpdate": true
    }
  }
}
```

The settings list no plugins. Each engineer installs `second-shift` and `dev-pipeline` at user scope,
never with `--scope project`:

```bash
claude plugin install second-shift@second-shift
claude plugin install dev-pipeline@second-shift
```

The second command also installs `review-toolkit` and `intake-toolkit`. An older release, such as
`v20.0.0`, does not bring them in. So run `claude plugin list` afterwards, and install each toolkit
that is still missing with its own command, unless a settings file turns it off:

```bash
claude plugin install review-toolkit@second-shift
claude plugin install intake-toolkit@second-shift
```

Add `design-toolkit` for a repo that renders a UI ([`live-render.md`](live-render.md)
covers its optional render check). Once `design.provider` is set, every ticket in that repo must
list its screens or say `Design: none — <reason>`, or the run stops with `env-design-undeclared`.

`audit-toolkit` is optional and personal: `/audit-toolkit:sweep` reads the session transcripts on
your machine and reports how second-shift's skills ran ([what it reads](privacy.md)). After a sweep,
`/audit-toolkit:patterns` looks for kinds of problems that the sweep does not name. Install it with
`claude plugin install audit-toolkit@second-shift`, and leave it out of the repo's lockfile.

A minimal config:

```json
{
  "configVersion": 3,
  "tracker": { "type": "github", "branchPrefix": "claude/your-repo-" },
  "commands": { "app": { "lint": "yarn lint", "typecheck": "yarn tsc --noEmit", "test": "yarn test" } }
}
```

Set `tracker.branchPrefix`, and in a shared repo make it a team prefix: the config is committed.
An engineer who wants their own namespace overrides it for their runs only, in a gitignored
`.claude/second-shift.config.local.json` (see [Per-engineer override](config-schema.md#per-engineer-override)).
Without it the run borrows the prefix most of the remote's `<prefix>/<key>` branches already use,
usually one person's; with nothing to derive from, or a tie, every run stops
with `env-branch-prefix`. The base branch
is `baseBranch` when set, else the remote's default branch. With a `baseBranch` other than the default
branch, a merge does not close the GitHub ticket: someone closes it by hand. The run-state labels go
at the close only when the unclaim workflow is on the default branch; else remove them by hand.

**The supported install is the full suite following `stable`**, which is what onboard writes.
The one documented downgrade is review-only: install just `review-toolkit`, and turn the others
off for the repo with `false` entries under `enabledPlugins`. It is not CI-tested.
`design-toolkit` can be turned off the same way; doctor notes it as a warning. Keep `review-toolkit`
and `intake-toolkit` on wherever `dev-pipeline` is on, because it needs both.

When the plugin cache holds no `dev-pipeline`, `/review-toolkit:review-lead` still reviews, but it loses
three things:

- the second, blind review: the report ends with a `## Notes` line that says it did not run;
- the format check of the report: a `Format not checked:` line above the report says so;
- the offer to post the report as a pending review on the PR.

A `dev-pipeline` that is turned off for the repo but still in the plugin cache is used. A clone of the
marketplace does not count: the installed review-toolkit does not search it.

### Pinning a release

The opt-out from following `stable`: doctor warns on a pin, because teammates stay on that release
until someone opens an upgrade PR. Plugins install at user scope, so a pin holds per machine, not per repo: one machine has one copy of each plugin, and two repos pinned to different releases cannot both match it. Point the marketplace at a release tag so the
catalog cannot drift:

```json
{
  "extraKnownMarketplaces": {
    "second-shift": {
      "source": { "source": "github", "repo": "manoldonev/second-shift", "ref": "v20.1.0" }
    }
  }
}
```

The lockfile carries the same `ref`; an upgrade bumps both in one PR. Recipe:
[team-rollout.md → Upgrades](team-rollout.md#upgrades). Breaking changes carry a migration doc in
[`migrations/`](migrations/README.md).
