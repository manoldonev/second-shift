# second-shift in this repo — what you're consenting to

This repo takes the [second-shift](https://github.com/manoldonev/second-shift) plugin
marketplace from `{{REF}}` (see `.claude/second-shift.lock.json`). When you trust this
workspace, Claude Code registers the marketplace; you then install these plugins at user scope. The trust
dialog says "arbitrary code with your privileges" — this file is the inventory of what
that actually is, so you can decide BEFORE the prompt.

The exact plugin→version set is owned by `.claude/second-shift.lock.json` (single source; this
repo enables {{PLUGIN_LIST}}) — `/second-shift:doctor` verifies the install against it.

## What each plugin installs and when its code runs

### dev-pipeline
- Skills: `run` (the lane's front door, invoked as `/dev-pipeline:run <ticket>`), `build` (the build in your own session, invoked as `/dev-pipeline:build <ticket>`: it makes the same claim, worktree and record-commit writes as `/dev-pipeline:run` below, posts a closing comment naming the handoff, then leaves the build, push and PR to your session), `review` (the manual review, invoked as `/dev-pipeline:review <pr>` from its own session) — loaded only when invoked.
- What `/dev-pipeline:run` does when you invoke it: its scheduler (`run.sh`) swaps the ticket's queue label for the claimed one and posts a claim comment, creates a git worktree beside this repo (`../<repo>-worktrees/<ticket>`), commits the ticket's intake record as the branch's first commit and pushes it, then runs rounds of fresh `claude -p` sessions — a BUILD session that edits code, pushes and opens a draft PR, then a REVIEW session that grades the PR against the record. Before the REVIEW session, each round runs two record-blind sessions side by side: pass 1 and a plain review, whose findings the REVIEW session is given and judges. Each is a read-only `claude -p` session over a copy of the tree without the record, handed the ticket body and the diff. No session posts: the scheduler joins the REVIEW and plain drafts into one verdict comment and posts it on the PR. The scheduler keeps the PR a draft for the whole run, approve included; you mark it ready for review. When that verdict binds to the head it names, the scheduler posts it as a `second-shift/review` commit status on that sha (`success` on approve, `failure` on needs-work, linking the verdict comment) — through the bot when one is configured; `/dev-pipeline:review` posts the same status. A push after the review leaves the new head without it. To make it binding, add `second-shift/review` to the required status checks of your default branch's protection (or a ruleset); second-shift never writes protection rules. Like the verdict comment it is tamper-evident, not proof: anyone holding the identity that posts it could post it. Sessions run with edits accepted, no permission prompts and an explicit tool allowlist derived from your config and the record. Between them the scheduler runs your configured checks (`commands.*`) and the record's `## Checks` in the worktree. Every session is bounded by wall-clock time, and every run by rounds, check reds and a cost ceiling (`run.*` in the config); the run's cost is posted in the PR body. It never merges.
- **Every decision names who made it.** The intake record is the build's binding input. A build that changes the decision of a row edits that row in place. It writes the new resolution and who decided (`user-delegated` when the agent decided under your standing delegation). It ends the cell with `Changed in build:` and the reason. The review's verdict lists that row as departed, with who decided. Code that contradicts a `user-answered` or `ticket-sourced` row without that edit is a finding and blocks approval.
- Hook: a PreToolUse gate on `git commit` commands (normal and bot-identity forms) that runs the repo's type-check when the working tree has a change, staged or not, to a JS, TS or JSON file or to `yarn.lock` that git does not ignore. It denies the commit when the type-check fails. A type-check over 120 seconds does not block the commit. The gate judges the checkout that holds the session's working directory, a linked worktree included, and runs the type-check at its root. The command comes from the first config that exists: `SECOND_SHIFT_CONFIG`, the checkout's own, the main checkout's. A commit into another directory (`cd <dir> && git commit`, `git -C <dir> commit`) is not judged there. When the type-check cannot run because the tool or the dependencies are not installed, the commit goes on and a message names the command and the directory.
- Shell tools (`run.sh`, `config-lint.sh`, `gh-bot.sh`, `bot-commit.sh`, `claim-issue.sh`…) run only when `/dev-pipeline:run`, `/dev-pipeline:build`, the lane's sessions or a `/second-shift:*` command invokes them; run logs live in `.claude/pipeline-state/`.

### review-toolkit
- Skills: `review-lead`, `mutation-review`, `reviewer-baseline`, `shakedown` (manual QA of a PR against the stack you run), `pr-preflight` (the PR-head preflight that shakedown and frame-compare load) — loaded only when invoked.
- Agents: the reviewer panel (scope-completeness, security, performance, maintainability, complexity, db, pipeline, a11y, test-coverage, unit-test-mutation, spec, plan reviewers, …) — dispatched only by review runs. The lane's review is one session that dispatches none of them, except a design-fidelity reviewer on a record with design frames; `/review-toolkit:review-lead` dispatches the panel when you run it yourself.
- Hooks: two PreToolUse gates on `git commit` commands — reviewer-reference drift check and model-tier lockstep check. Both judge the checkout that holds the session's working directory, a linked worktree included, and read `.claude/agents` only there. The config is the first that exists of `SECOND_SHIFT_CONFIG`, the checkout's own and the main checkout's; the reviewer-reference check reads the checkout's own first. A commit into another directory (`cd <dir> && git commit`, `git -C <dir> commit`) is not judged there. `shakedown` has hooks of its own. From its start until you answer yes to `Is the test run over?`, the session ends, or you type `/clear`, they check every tool call: they hold back changes until you approve the test plan, and they block a fixed list of commands and scripts that wipe data.

### intake-toolkit
- Skills: `intake` (the only way into intake — its stages are supporting files only it reads), `plan-interview` (plan-mode Decision Ledger), `grill-me`, `interviewing-baseline` — loaded only when invoked.
- Agent: `implementability-probe` — dispatched only by `/intake-toolkit:intake`, at its Receipt stage: one round, with the finished decision record and the ticket body.
- Hook: a PreToolUse gate on ExitPlanMode (checks a Decision Ledger exists when a plan is submitted).

### design-toolkit (only present if this repo enabled it)
- Skills: `design-faithful` / `design-faithful-spec`, `figma-faithful` / `figma-faithful-spec`, `figma-iterate`, `frame-compare` (compares Figma frames with the code and the running page, in your Chrome or in a headless browser that the caller names; `/review-toolkit:review-lead` and `/dev-pipeline:review` also run it when the ticket or the PR links frames, and upload its pictures only after your yes), and `library-conformance` (the shared library-conformance procedure the two design-fidelity reviewers load); seven design/figma reviewer + translation agents. The active provider is selected by this repo's config (`design.provider`: `figma` needs a Figma MCP connection; `claude-design` does not). No hooks.

### audit-toolkit
- Hooks: PostToolUse / PostToolUseFailure / SubagentStop / UserPromptExpansion → appends one JSONL line per tool call to the repo-local audit ledger (observability only; never blocks anything). Each row holds the tool name and its target: the file path for Read, Edit and Write, the name or the script path for Skill and Workflow, and the first line of the command, up to 200 characters, for Bash. A credential typed in that line is recorded. Command output and file content are not. The hook keeps the ledger out of git with a `.gitignore` in its directory, `.claude/audit/`.
- Skills: `audit`, `audit-history` for querying the ledger — loaded only when invoked.

### second-shift
- Skills: `onboard`, `doctor`, `local-dev-refresh`. Zero session hooks, zero agents — near-zero session cost.
- Optional committed CI workflow: a workflow under `.github/workflows/` that runs
  `second-shift-unclaim.sh` (onboard emits `second-shift-unclaim.yml` with its script under
  `.claude/tools/` only when you accept it). It runs in **GitHub Actions, not in a Claude
  session** (no session cost), and it **writes**: when
  an issue closes, the workflow removes the pipeline's two run-state labels (`tracker.labels.claimed` and
  `tracker.labels.queue`, resolved from your committed config) from that one issue. Never
  `tracker.labels.blockers` — those are permanent classifications, not run state. That is the
  entire `issues: write` grant, and it needs your repo's Actions workflow permissions set to
  read-and-write. Nothing else releases those labels, so without this a merged ticket stays
  labeled in-progress forever.

## Opting out (sanctioned, personal)

Put `"<plugin>@second-shift": false` in `.claude/settings.local.json` (NOT user settings —
project precedence wins; and never edit the shared `.claude/settings.json` for a personal
preference). The uninstall dialog's "disable for you alone" writes exactly this.
`/second-shift:doctor` will note what you gave up, once, and stop there.

Your own branch namespace goes in `.claude/second-shift.config.local.json`, kept out of git:
`{ "tracker": { "branchPrefix": "you/" } }`. Your runs use it instead of the committed
prefix. Besides the prefix it may hold only the bot's GitHub App keys
(`tracker.bot.app.clientId`, `appName`, `privateKeyFilename`, `installationId`).

## Support boundary

The full suite at `{{REF}}` is the supported artifact. A review-only subset
(review-toolkit alone) is documented but community-supported. Any other subset: possible
via `enabledPlugins: false`, yours to own.
