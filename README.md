<p align="center">
  <img src="docs/second-shift-hero-v5.png" alt="second-shift — the dev team that works while you’re away. It asks before it builds, and writes down who decided what." width="900">
</p>

# second-shift

> The dev team that works while you’re away.
>
> *It asks before it builds, and writes down who decided what.*

Hand it a ticket and go do something else. Before it writes a line, it asks you the open design questions and writes your answers down. Then it builds the change into a pull request, and a separate session, one that did not write the code, reviews it against your answers and leaves its verdict on the PR. You come back to a PR and a recommendation. Merging is still your call.

## Get started

Setup takes about 10 minutes on a JS repo, where your commands are detected, and a little longer on any other stack, where you type them in. Then a first ticket runs on its own while you do other work.

- **Your repo already uses second-shift** (`.claude/second-shift.config.json` is committed)? Start at [Joining a repo that already uses it](#joining-a-repo-that-already-uses-it).
- **Setting one up?** Start at step 1. Two repos (a backend and its frontend) or a monorepo take the same steps; [the section after step 8](#two-repos-or-a-monorepo) says what differs.

### Joining a repo that already uses it

A teammate already did steps 2 and 3. If the repo's CONTRIBUTING file has a "second-shift toolkit" section with a message to paste, follow that section: Claude Code shows you the install commands and runs them after your yes. The restart and the rest of the last step below are still yours. Without that message, do these steps by hand in each repo you work in:

- Read `.claude/SECOND-SHIFT.md` and the page it links to before you trust the folder. They say what installs and which hooks run, at the ref the repo follows.
- Run `claude` there and trust the folder: the repo's settings register the marketplace. Then install the plugins in `.claude/second-shift.lock.json` at user scope: `claude plugin install <plugin>@second-shift`. Never `--scope project`, which writes into the shared settings. Installing `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`, so those two need no command of their own.
- Run `claude plugin list` once more. A plugin in the lockfile can still be missing, for example when the repo is pinned to an older release. Install it with its own command, unless a settings file turns it off.
- Restart Claude Code, run `/second-shift:doctor` until it shows no FAIL, and pick up at [step 5](#5-pick-a-first-ticket). The tracker, commands and branch prefix come from the repo; `gh`, the tracker connection and Figma (step 1) are yours to set up. To branch under your own prefix instead of the team's, put `{ "tracker": { "branchPrefix": "you/" } }` in `.claude/second-shift.config.local.json`, which stays out of git.

To turn a plugin off for yourself, use `.claude/settings.local.json` (git ignores it), never the shared settings. Keep `review-toolkit` and `intake-toolkit` on wherever `dev-pipeline` is on, because it needs both. This README follows the newest release; the [GitHub releases](https://github.com/manoldonev/second-shift/releases) list what changed since your repo's `ref`.

### 1. Check the prerequisites

- [ ] Claude Code installed and logged in (`claude` opens a session)
- [ ] `gh auth status` is green, with write access to the repo
- [ ] `git`, `jq`, `bash` and `node` on your `PATH` (the review and intake workflows run under node; your stack does not have to be JS)
- [ ] A GitHub repo with Issues turned on, or a JIRA project with the Atlassian MCP connected in Claude Code ([the JIRA tracker README](plugins/dev-pipeline/tools/tracker/jira/README.md))
- [ ] If screens come from Figma: the Figma plugin, a Figma MCP server under any name, or the claude.ai Figma connector. The connector loads only under a claude.ai subscription login, never under an API key or a `claude setup-token` token. You also need a Dev or Full Figma seat, on a paid plan that owns the file: other seats get 6 MCP calls a month, too few to build one frame ([Figma's limits](https://developers.figma.com/docs/figma-mcp-server/rate-limits-access/))
- [ ] You know the repo's real install, lint, typecheck and test commands. Setup detects them for JS package managers and Makefiles; on any other stack you type them in.

### 2. Install

What this adds to your sessions: a check on plan-mode exits, and, only while `/review-toolkit:shakedown` runs, its checks on tool calls. The full list: [`inventory.md`](docs/inventory.md).

```bash
claude plugin marketplace add manoldonev/second-shift@stable
claude plugin install second-shift@second-shift     # once per machine
cd ~/code/your-repo
claude
```

In Claude Code, turn on auto-update for it: `/plugin` → Marketplaces → second-shift. A marketplace added from the command line does not update on its own.

### 3. Onboard the repo

```text
/second-shift:onboard
```

It detects your tracker and commands, asks its questions in one batch (the team's branch prefix and your own, creating the GitHub labels, design support if the repo has a UI, and a few optional extras), runs each check it drafted once, and shows you the whole config on one screen to accept or edit. Say yes to the labels, say yes to design support only if this repo renders a UI, and take the default on everything else. Then it writes:

- `.claude/second-shift.config.json`: your tracker and commands
- `.claude/settings.json` and `.claude/second-shift.lock.json`: the marketplace, following `stable` with auto-update, the plugin list, and a session-start line for teammates who have no second-shift plugin yet
- `.claude/SECOND-SHIFT.md`: a short note for whoever clones the repo next, with a link to what gets installed

It ends by printing one `claude plugin install <plugin>@second-shift` line (user scope) per plugin you still need, except for a plugin that another line brings in: `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`. Run them in your shell (or prefix each with `!` at the Claude prompt), then **restart Claude Code**: plugins load at session start.

Every run starts in a fresh checkout with no `node_modules` or `.venv`, so the config needs an install step. On the review screen it is a commented-out `lanes` line (for example `npm ci`): uncomment it before you accept. If your stack was not detected, the commands are all `null` too; fill them in. Both are a few lines: [onboarding.md → Finish the command table](docs/onboarding.md#finish-the-command-table-and-give-it-a-setup-step).

Commit the files it wrote in one PR, `.gitignore` included. Onboard added two lines there: `.claude/pipeline-state/`, where intake and the run keep their working files, and `.claude/second-shift.config.local.json`, the file that holds your own branch prefix. Never commit either of them. **Merge the PR before step 8.** Each run works in a fresh checkout of your base branch (`baseBranch` when set, else the default branch), so the plugin settings must already be there.

### 4. Check the install

```text
/second-shift:doctor
```

Every FAIL line prints the command that fixes it; run it again until there are none. WARN lines are advice.

### 5. Pick a first ticket

A small bug or feature already filed as a GitHub issue (on JIRA, a key such as `ABC-123`; read `42` as that key from here on): one or two files, covered by your existing tests, no new infrastructure, no migrations, no UI design. Adding input validation with a test, or fixing an off-by-one error, is the right size. Write it the way you would for a colleague: what happens now, what should happen, and where in the code.

### 6. Answer its open questions

```text
/intake-toolkit:intake 42
```

Intake reads the ticket and the code, then puts each open design decision to you as its own question: why it is asked, the options and what each one costs, usually with a recommended answer grounded in the code. Your answers become the **intake record** (`.claude/pipeline-state/42-ledger.md`): what was decided, and by whom. The build works from it and the review checks the code against it.

Before the questions, it offers an extra research pass that can take up to 30 minutes. On a first try, pick **Skip it for this ticket**.

### 7. Queue the ticket

Only you queue a ticket; intake does not. Add the `ready-for-dev` label, and optionally a sizing label that picks the build model (`sonnet` for routine work, `opus` for harder work; without one, the run picks and notes that the choice was its own):

```bash
gh issue edit 42 --add-label ready-for-dev --add-label sonnet
```

On JIRA there is no label to add: launching the run in step 8 is how you queue it.

### 8. Run it

```text
/dev-pipeline:run 42
```

The real run takes the ticket and works in a separate checkout at `../your-repo-worktrees/42`. Its first commit is your intake record, at `docs/plans/your-repo-42-decisions.md`. Each round, a fresh build session writes code and opens or updates a **draft** PR, second-shift runs your checks itself, and a fresh review session scores every decision in the record. By default a second review session runs beside it that never sees the record, only the ticket and the diff; second-shift joins the two reviews into one PR comment that starts with `verdict: approve` or `verdict: needs-work` and posts it. A `needs-work` verdict starts another round; an approve ends the run with the PR still a draft, for you to mark ready for review. Don't push to the run's branch while it works: a review only counts for the commit it read.

The build and review sessions run without permission prompts, inside that checkout, with a fixed tool list: file edits, `git`, a few `gh` PR and issue commands, and the program each of your check commands starts with (for `yarn test`, that is `yarn`). Those checks run on your machine, in the shell that launched the run, not in CI: a database or service they need has to be up before you launch.

By default a round's build is capped at 2 hours and its review at 1 hour. A run is capped at 3 rounds and 100 USD of session cost as Claude Code reports it; on a subscription that figure is accounting, not a bill (`--max-rounds` and variables such as `RUN_COST_CEILING` change the caps).

The run is detached: you can close Claude Code. It prints the path of its log, `.claude/pipeline-state/42-lean-run-<time>.log`. The log's `terminal: <reason>` line is the outcome, and `terminal: approved` means the PR is ready for you; the last line is `detached run exited rc=<n>`. Each session's own output is under `.claude/pipeline-state/run-42/`.

It never merges. That stays yours.

### Two repos or a monorepo

**A backend and its frontend in two repos.** Set up each one, backend first, with design support on the frontend only. The default `reviewers.webComponentGlobs`, `**/*.{tsx,jsx,vue,svelte,css,scss,less}`, matches a component or stylesheet at any depth, so the ad hoc `/review-toolkit:review-lead` routes its accessibility and design reviews on the frontend's UI files without config (the lane's review does not read the key: there the design review runs on a record with design frames); set the key when your components use another extension (for example `["src/app/**/*.{html,ts}"]` for Angular), or to `[]` when the repo has no UI surface. A feature that touches both repos is two tickets: name the frontend checkout in the backend ticket so intake's research reads it, put the API contract in the frontend ticket, and merge the backend first. More in [onboarding.md → Pair repos](docs/onboarding.md#pair-repos-befe-under-the-pipeline).

**A monorepo.** One config at the root: the root scripts are the checks, and the setup steps install (and, if the apps import built packages, build) the workspaces. More in [onboarding.md → Finish the command table](docs/onboarding.md#finish-the-command-table-and-give-it-a-setup-step).

### Prefer to steer it yourself?

Same steps 1–7, then build in your own session instead of an unattended one:

```text
/dev-pipeline:build 42
```

It does the same setup as a run (takes the ticket, cuts the worktree, commits your intake record), then hands you the build prompt the unattended session would have received. When it asks, type `/add-dir` with the worktree path it printed, so edits there don't prompt. You build and steer; if you change course from a recorded decision, that change is written into the record. When the PR is open, review it from a **fresh** session, so the reviewer isn't the session that wrote the code:

```text
/dev-pipeline:review <pr>
```

The same command takes any PR. A PR that second-shift built gets this review, against its decision record. Any other PR gets the review of `/review-toolkit:review-lead`.

An approve leaves the PR a draft; you mark it ready for review. What you give up: second-shift does not re-run your checks, apply its caps, or loop rounds on this path. Making the checks green is yours. To have second-shift run your checks at the PR's head and post its own verdict, you launch `run.sh --review-only <pr>` instead (`run.sh` sits beside the `/dev-pipeline:run` skill). It never builds.

### If something goes wrong

| You see | What it means | Fix |
| --- | --- | --- |
| `Unknown skill` | Plugins were installed mid-session | Restart Claude Code |
| `no second-shift plugin is installed here` at session start | This machine has none of the repo's plugins | Install the plugins in `.claude/second-shift.lock.json` at user scope (`claude plugin install <plugin>@second-shift`). Start with `dev-pipeline`: it also installs `review-toolkit` and `intake-toolkit` |
| `terminal: env-no-record` | No intake record for the ticket | `/intake-toolkit:intake 42` |
| `terminal: not-queued` | No `ready-for-dev` label (GitHub) | `gh issue edit 42 --add-label ready-for-dev` |
| `terminal: not-queued`, naming a blocker label such as `epic` | Someone marked the ticket not ready | Ask whoever added the label; don't just remove it |
| `terminal: env-branch-prefix` | No branch prefix is set, neither in the config nor in your own file | Set `tracker.branchPrefix` in `.claude/second-shift.config.json` (onboard normally does), or your own in `.claude/second-shift.config.local.json` |
| `terminal: env-fetch-refspec` | Your clone fetches only some branches, for example after `git clone --single-branch`, and not the ticket's branch or the base branch | Run the `git remote set-branches --add` command that the line above it gives, then re-launch |
| `terminal: env-config-local` | Your `.claude/second-shift.config.local.json` sets a key other than `tracker.branchPrefix`, is not valid JSON, or is committed | Keep only `tracker.branchPrefix` in it, and keep it gitignored |
| `terminal: env-design-undeclared` | Design support is on and the record lists no screens | Run intake again so the record says `Design: none — <reason>`, or drop `design.provider` from a repo without a UI |
| `terminal: env-design-unsaved` | A `frame` cell names no file committed on the base branch (on the ticket's branch, once a run committed the record) | Do what the line above it says: commit the file at the path that the cell names and push it, or correct the cell in the receipt. Once a run committed the record, commit the file on the ticket's branch and add `--resume` |
| `terminal: env-shallow-history` | Your checkout is a shallow clone, so the run cannot find the record's commit in the history as pushed | `git fetch --unshallow origin`, then re-launch |
| `terminal: checks-red-spent` | Your checks kept failing | Read the failing check's log under `.claude/pipeline-state/run-42/`. Usually a missing setup step (the install, or a monorepo's package build), a wrong command, every command still `null`, or a format check that also scans the committed record under `docs/plans/` |
| `terminal: review-unbound` | Twice, the review left no usable verdict: its pass 1 returned no findings, or its verdict did not back itself. The scheduler rejects such a verdict before posting it; the reasons are in the scheduler's terminal line and, on github, its closing comment on the issue | You launch `run.sh --review-only <pr>`, which reviews again without a build, or run `/dev-pipeline:review <pr>` from a fresh session |
| `terminal: outsider-unbound` | The diff shows that the PR can change what an outsider can do, or what runs on a developer's machine or in CI, and the session that checks this failed twice. No verdict was posted | You launch `run.sh --review-only <pr>`, which reviews again without a build, or run `/dev-pipeline:review <pr>` from a fresh session |
| `terminal: verdict-uncheckable` | A verdict was posted, but it could not be checked against the decision record (for example, the build deleted the record) | Read the detail line; restore the record, then you launch `run.sh --review-only <pr>`, or run `/dev-pipeline:review <pr>` from a fresh session |
| `terminal: claimed-elsewhere` | Someone else holds the ticket | Stop and ask who; `--resume` takes it over |

Any other stop explains itself on the line just above `terminal:`, and a claimed ticket gets the same reason as a comment.

## Plugins

| Plugin | What you get |
| --- | --- |
| **intake-toolkit** | `/intake-toolkit:intake`: the questions before the build, written into the intake record. |
| **dev-pipeline** | `/dev-pipeline:run`: a ticket to a reviewed PR. `/dev-pipeline:build`: the build by hand. `/dev-pipeline:review`: the review of any PR by hand; a PR that the lane did not build gets the `review-lead` review. Installing it also installs `review-toolkit` and `intake-toolkit`. |
| **review-toolkit** | The reviewers, and `/review-toolkit:review-lead` to run them on any PR. The lane's review is one session and runs none of them, except a design reviewer on a ticket with design frames. `/review-toolkit:shakedown` does manual QA of a PR against the stack you run. To set it up for a repo, ask `/second-shift:onboard` for `qa-context.md`. |
| **design-toolkit** | Builds screens faithful to a Claude Design or Figma handoff (Figma needs a Dev or Full seat). Offered when the repo has a UI. `/design-toolkit:frame-compare` compares the frames with the running page, and can [use your own Chrome](docs/live-render.md#your-own-chrome-for-an-interactive-comparison). |
| **audit-toolkit** | `/audit-toolkit:sweep`: reads your Claude Code session transcripts, rules on the problems it finds, and reports which are new, seen before, or back after a fix. `/audit-toolkit:patterns`: starts agents, after your yes, that find kinds of problems the sweep does not name: readers, one that groups their notes, and one that checks each pattern. Optional: `claude plugin install audit-toolkit@second-shift`. [What it reads and writes](docs/privacy.md). |
| **second-shift** | `/second-shift:onboard` and `/second-shift:doctor`. Installed once per machine. |

## Design principles

- **Runs on your subscription, on your machine.** Nothing needs API-billed cloud services.
- **The session that writes the code never reviews it.** The verdict comes from a fresh session, and nothing merges its own PR.
- **Checks are run, not reported.** second-shift runs your checks itself after every build.

## Docs

[`onboarding.md`](docs/onboarding.md) · [`inventory.md`](docs/inventory.md) · [`team-rollout.md`](docs/team-rollout.md) · [`config-schema.md`](docs/config-schema.md) · [`extension-points.md`](docs/extension-points.md) · [`migrations/`](docs/migrations/README.md) · [releases](https://github.com/manoldonev/second-shift/releases)

## License

MIT
