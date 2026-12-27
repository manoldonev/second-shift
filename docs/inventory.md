# What second-shift installs

Six plugins. Everything in them runs on your machine, inside Claude Code, with your privileges. A skill loads when you call it or when a session needs it. The skills start the agents. What each feature reads and sends is in [`privacy.md`](privacy.md).

| Plugin | Skills | Agents | Hooks |
| --- | --- | --- | --- |
| **dev-pipeline** | `run` (a ticket to a reviewed PR), `build` (the same build in your own session), `review` (the review by hand) | none | none in your own sessions. In a run, the build session always gets one. The review sessions get one only for Jira or Figma, see below |
| **review-toolkit** | `review-lead` (a review by several reviewers), `shakedown` (manual QA of a PR on your running stack), `pr-preflight` (the checks that `shakedown` and `frame-compare` start with), `reviewer-baseline` and `mutation-review` (rules that reviewers load) | the reviewers, for code, plans and specs. A code explorer and two agents for intake's research. A code reader for `shakedown`. One that turns a review's text into data | only while `shakedown` runs, see below |
| **intake-toolkit** | `intake` (the questions before the build), `plan-interview` (the same for a plan in plan mode), `grill-me` (questions on a plan or design), `interviewing-baseline` (the rules that these share) | `implementability-probe`: reads a finished record and names what a builder must guess | one check when a session leaves plan mode, see below |
| **design-toolkit**, for a repo with a UI | `design-faithful` and `figma-faithful` (build a screen from its frames), `design-faithful-spec` and `figma-faithful-spec` (write a spec from a design), `figma-iterate` (quick changes from Figma), `frame-compare` (compare the frames with the running page), `library-conformance` and `translation-plan-review` (rules that its reviewers load) | four design reviewers | none |
| **audit-toolkit**, optional and personal | `sweep` (reports how second-shift's skills ran in your sessions), `patterns` (looks for problems that the sweep does not name) | three, for `patterns`: a reader, a grouper and a checker | none |
| **second-shift** | `onboard` (sets up a repo), `doctor` (checks the setup), `local-dev-refresh` (updates the plugins on this machine) | none | one at each session start, see below |

Installing `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`. Installing `intake-toolkit` also installs `review-toolkit`.

## The hooks

- **Leaving plan mode** (intake-toolkit). The hook blocks a plan that has no valid `## Decision Ledger` section. It lets the plan through when it cannot check it. `PLAN_INTERVIEW_SKIP=1` turns it off.
- **`shakedown`** (review-toolkit). Its hooks start with the skill and check every tool call. They block changes such as starting the app or running a script until you say yes to the test plan. They block a fixed list of commands that wipe data, also after your yes. One exception: after the yes, one fixed command may apply a SQL file with such a command to the throwaway database container that this session started. They do not look inside a `*.spec.*` or `*.test.*` file outside the scratch folder. They ask you before some other commands. They stop when you answer yes to `Is the test run over?`, when a run without your yes to a plan ends, when the session ends, or when you type `/clear`.
- **The sessions of a run** (dev-pipeline). The build session gets a hook that answers permission requests: it allows a short list of files and commands and gives the reason for each denial. For Jira or Figma, the same hook also allows a fixed list of reads there. With a Jira ticket, every session of the run gets it for these reads. With a GitHub ticket that has Figma frames, the build and the review that sees the record get it, and the two blind reviews get no hook. With neither, no review session gets a hook. The blind sessions that `review` and `review-lead` start follow the same rule.
- **Old scratch folders** (second-shift). At each session start, in every project, the hook looks for folders in the scratchpads of Claude Code sessions that had no change for 7 days. It never deletes: at most once a day it gives their number and the command that lists them and deletes them after your yes. You can also tell a session to delete the folders of a list that it showed you ([how](../plugins/second-shift/README.md#old-scratch-folders)). The option `scratch_cleanup_days` in `/config` sets the window, and `0` turns the message off. A deleted git clone goes with its uncommitted work. A folder with a file named `.keep` stays. So does a registered git worktree with uncommitted work, a git worktree that was moved without `git worktree move`, and a folder whose checkout points to a git folder that cannot be reached. The log of deletions is `second-shift/scratch-cleanup.log` in the Claude directory.
- **Session start** (your repo, not a plugin). Onboard writes one command into `.claude/settings.json`. It prints a line when no second-shift plugin is installed on the machine.

The hooks guard against mistakes. They are no security boundary.

## What a run writes and starts

`/dev-pipeline:run <ticket>` starts only when you launch it. It writes as you, through your own `gh` and git login.

- **On the ticket (GitHub):** the claimed label in place of the queue label, a claim comment and a closing comment. Under Jira, nothing.
- **In git:** a worktree at `../<repo>-worktrees/<ticket>`, and a branch that it pushes. The first commit is the intake record. When the base branch moved, the run can rebase its own branch and force-push it. An approved run removes its worktree. Each launch also removes the worktrees of earlier runs whose PR is merged or closed, with the files in them that git ignores. It keeps one that holds unsaved work, and it never deletes a branch.
- **On the PR:** a draft PR, one verdict comment for each review, and a block in the PR body with the outcome, the cost and the decisions made for you. The build can answer a review in comments. After each new verdict, the run hides its earlier verdicts and those answers as outdated. It also writes two commit statuses: `second-shift/review` (success or failure) and `second-shift/risk` (always success).
- **Risk labels:** the PR gets one of `risk:high`, `risk:normal` and `risk:low`. The run creates each of the three that the repo does not have. It can raise the PR's label, and never lowers it.
- **On disk:** its logs, in `.claude/pipeline-state/`.
- **It starts** `claude -p` sessions: a build, two read-only reviews that do not see the record, and a review that does. No session asks you for permission: each one works within a fixed list of tools. Between them it runs your configured checks, the checks of the record, and the render command of a ticket with design frames.
- **It stops** at 3 rounds, 3 red results of the checks, 2 hours for a build, 1 hour for a review, or 100 USD of session cost. The first two red results each start a new build. None of them counts as a round. You can change each limit at the launch.

It never merges, and it leaves the PR a draft.

## The optional unclaim workflow

Onboard writes `.github/workflows/second-shift-unclaim.yml` only when you accept it. It runs in GitHub Actions, not in Claude Code. When an issue closes, it removes the claimed label and the queue label from that issue. That is all it does with its `issues: write` permission. It never touches the blocker labels.
