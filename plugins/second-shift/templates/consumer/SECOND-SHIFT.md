# second-shift in this repo — what you're consenting to

This repo takes the [second-shift](https://github.com/manoldonev/second-shift) plugin
marketplace from `{{REF}}` (see `.claude/second-shift.lock.json`). When you trust this
workspace, Claude Code registers the marketplace; you then install these plugins at user scope. The trust
dialog says "arbitrary code with your privileges" — this file is the inventory of what
that actually is, so you can decide BEFORE the prompt. Installing `dev-pipeline` also installs
`review-toolkit` and `intake-toolkit`.

The exact plugin→version set is owned by `.claude/second-shift.lock.json` (single source; this
repo enables {{PLUGIN_LIST}}) — `/second-shift:doctor` verifies the install against it.

## What each plugin installs and when its code runs

### dev-pipeline
- Skills: `run` (the lane's front door, invoked as `/dev-pipeline:run <ticket>`), `build` (the build in your own session, invoked as `/dev-pipeline:build <ticket>`: it makes the same claim, worktree and record-commit writes as `/dev-pipeline:run` below, posts a closing comment naming the handoff, then leaves the build, push and PR to your session), `review` (the manual review, invoked as `/dev-pipeline:review <pr>` from its own session) — loaded only when invoked.
- What `/dev-pipeline:run` does when you invoke it: its scheduler (`run.sh`) swaps the ticket's queue label for the claimed one and posts a claim comment, creates a git worktree beside this repo (`../<repo>-worktrees/<ticket>`), commits the ticket's intake record as the branch's first commit and pushes it, then runs rounds of fresh `claude -p` sessions — a BUILD session that edits code, pushes and opens a draft PR, then a REVIEW session that grades the PR against the record. Before the REVIEW session, each round runs two record-blind sessions side by side: pass 1 and a plain review, whose findings the REVIEW session is given and judges. Each is a read-only `claude -p` session over a copy of the tree without the record, handed the ticket body and the diff. No session posts: the scheduler joins the REVIEW and plain drafts into one verdict comment and posts it on the PR. The scheduler keeps the PR a draft for the whole run, approve included; you mark it ready for review. When that verdict binds to the head it names, the scheduler posts it as a `second-shift/review` commit status on that sha (`success` on approve, `failure` on needs-work, linking the verdict comment); `/dev-pipeline:review` posts the same status. Both also write the risk level that the review judged: a `second-shift/risk` commit status, always `success`, and a `risk:high`, `risk:normal` or `risk:low` label on the PR, which they create in the repo when it is missing. The level blocks nothing. Every write goes out as you, through your own `gh` and git login. A push after the review leaves the new head without it. To make it binding, add `second-shift/review` to the required status checks of your default branch's protection (or a ruleset); second-shift never writes protection rules. Like the verdict comment it is tamper-evident, not proof: anyone holding the identity that posts it could post it. Sessions run with edits accepted, no permission prompts and an explicit tool allowlist derived from your config and the record. Between them the scheduler runs your configured checks (`commands.*`) and the record's `## Checks` in the worktree. Every session is bounded by wall-clock time, and every run by rounds, check reds and a cost ceiling (`--max-rounds` and the `RUN_*` variables); the run's cost is posted in the PR body. It never merges.
- **Every decision names who made it.** The intake record is the build's binding input. A build that changes the decision of a row edits that row in place. It writes the new resolution and who decided (`user-delegated` when the agent decided under your standing delegation). It ends the cell with `Changed in build:` and the reason. The review's verdict lists that row as departed, with who decided. Code that contradicts a `user-answered` or `ticket-sourced` row without that edit is a finding and blocks approval.
- Hook: a PreToolUse gate on `git commit` commands (the plain and `git -c` forms) that runs the repo's type-check when the working tree has a change, staged or not, to a JS, TS or JSON file or to `yarn.lock` that git does not ignore. When the type-check command itself calls Maven or Gradle (`mvn`, `mvnw`, `gradle`, `gradlew`), a change to a Java, Kotlin or Groovy file, or to a Maven or Gradle build file (`pom.xml`, `*.gradle`, `*.gradle.kts`, `gradle.properties`, `*.versions.toml`), runs it too. With any other command, `make` or a script included, such a change runs nothing, because the hook cannot see what that command runs. It denies the commit when the type-check fails. A type-check over 120 seconds does not block the commit. The gate judges the checkout that holds the session's working directory, a linked worktree included, and runs the type-check at its root. The command comes from the first config that exists: `SECOND_SHIFT_CONFIG`, the checkout's own, the main checkout's. A commit into another directory (`cd <dir> && git commit`, `git -C <dir> commit`) is not judged there. When the type-check cannot run because the tool or the dependencies are not installed, or because Maven or Gradle finds no Java, the commit goes on and a message names the command and the directory.
- Shell tools (`run.sh`, `config-lint.sh`…) run only when `/dev-pipeline:run`, `/dev-pipeline:build`, the lane's sessions or a `/second-shift:*` command invokes them; run logs live in `.claude/pipeline-state/`.

### review-toolkit
- Skills: `review-lead`, `mutation-review`, `reviewer-baseline`, `shakedown` (manual QA of a PR against the stack you run), `pr-preflight` (the PR-head preflight that shakedown and frame-compare load) — loaded only when invoked.
- Agents: the reviewer panel (scope-completeness, security, performance, maintainability, complexity, db, pipeline, a11y, test-coverage, unit-test-mutation, spec, plan reviewers, …) — dispatched only by review runs. The lane's review is one session that dispatches none of them, except a design-fidelity reviewer on a record with design frames; `/review-toolkit:review-lead` dispatches the panel when you run it yourself.
- Hooks: two PreToolUse gates on `git commit` commands — reviewer-reference drift check and model-tier lockstep check. Both judge the checkout that holds the session's working directory, a linked worktree included, and read `.claude/agents` only there. The config is the first that exists of `SECOND_SHIFT_CONFIG`, the checkout's own and the main checkout's; the reviewer-reference check reads the checkout's own first. A commit into another directory (`cd <dir> && git commit`, `git -C <dir> commit`) is not judged there. A third PreToolUse hook starts a small script on every tool call except the most common tools, such as Read, Edit and Bash. It limits the scope-completeness reviewer to read tools and three Jira reads, and lets every other caller through. `shakedown` has hooks of its own. From its start until you answer yes to `Is the test run over?`, a run whose test plan never got your yes ends by itself, the session ends, or you type `/clear`, they check every tool call: they hold back changes until you approve the test plan, and they block a fixed list of commands and scripts that wipe data.

### intake-toolkit
- Skills: `intake` (the only way into intake — its stages are supporting files only it reads), `plan-interview` (plan-mode Decision Ledger), `grill-me`, `interviewing-baseline` — loaded only when invoked.
- Agent: `implementability-probe` — dispatched only by `/intake-toolkit:intake`, at its Receipt stage: one round, with the finished decision record and the ticket body.
- Hook: a PreToolUse gate on ExitPlanMode (checks a Decision Ledger exists when a plan is submitted).

### design-toolkit (only present if this repo enabled it)
- Skills: `design-faithful` / `design-faithful-spec`, `figma-faithful` / `figma-faithful-spec`, `figma-iterate`, `frame-compare` (compares Figma frames with the code and the running page, in your Chrome or in a headless browser that the caller names; `/review-toolkit:review-lead` and `/dev-pipeline:review` also run it when the ticket or the PR links frames, and upload its pictures only after your yes), `library-conformance` (the shared library-conformance procedure the two design-fidelity reviewers load), and `translation-plan-review` (the shared checks the two translation-plan reviewers load); seven design/figma reviewer + translation agents. The active provider is selected by this repo's config (`design.provider`: `figma` needs a Figma MCP connection; `claude-design` does not). No hooks.

### second-shift
- Skills: `onboard`, `doctor`, `local-dev-refresh`. Zero session hooks, zero agents — near-zero session cost.
- Optional committed CI workflow: a workflow under `.github/workflows/` that runs
  `second-shift-unclaim.sh` (onboard emits `second-shift-unclaim.yml` with its script under
  `.claude/tools/` only when you accept it). It runs in **GitHub Actions, not in a Claude
  session** (no session cost), and it **writes**: when
  an issue closes, the workflow removes the pipeline's two run-state labels (`tracker.labels.claimed` and
  `tracker.labels.queue`, resolved from your committed config) from that one issue. Never
  `tracker.labels.blockers` — those are permanent classifications, not run state. That is the
  entire `issues: write` grant. The workflow's own `permissions:` block gives it, also when your
  repo's default is read-only, so no repo setting has to change. Nothing else releases those labels, so without this a merged ticket stays
  labeled in-progress forever.

## Opting out (sanctioned, personal)

Put `"<plugin>@second-shift": false` in `.claude/settings.local.json` (NOT user settings —
project precedence wins; and never edit the shared `.claude/settings.json` for a personal
preference). The uninstall dialog's "disable for you alone" writes exactly this.
`/second-shift:doctor` will note what you gave up, once, and stop there.

Keep `review-toolkit` and `intake-toolkit` on wherever `dev-pipeline` is on: it needs both, and Claude
Code reports a dependency error on it when one is off. `intake-toolkit` needs `review-toolkit` in the
same way. To turn `review-toolkit` off, turn the other two off as well.

Your own branch namespace goes in `.claude/second-shift.config.local.json`, kept out of git:
`{ "tracker": { "branchPrefix": "you/" } }`. Your runs use it instead of the committed
prefix. It may hold nothing else.

## Support boundary

The full suite at `{{REF}}` is the supported artifact. A review-only subset
(review-toolkit alone) is documented but community-supported. Any other subset: possible
via `enabledPlugins: false`, yours to own, but `dev-pipeline` needs both `review-toolkit` and
`intake-toolkit`.
