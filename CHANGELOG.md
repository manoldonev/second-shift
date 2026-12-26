# Changelog

All notable changes to the second-shift marketplace. Versions are per-plugin (`plugins/*/.claude-plugin/plugin.json`);
this file tracks the marketplace release. `configVersion` stays `const 1` — v2 is fully backward-compatible for a
consumer with an empty config; the migration notes below are only for consumers using the changed features.

## v21.0.0

### `design-toolkit` 9.8.1 → 10.0.0

- **feat(review-toolkit,design-toolkit,dev-pipeline)!: the doc-updater agent, two design wrapper agents and the guessed branch prefix are gone** (#1758)
  the doc-updater agent, the design-faithful and design-faithful-spec
  agents and the guessed branch prefix are removed.
  Migration: doc-updater has no replacement; delete .claude/second-shift/doc-routing.md or keep it.
  Migration: load the design-faithful or design-faithful-spec skill instead of the agent of the same name.
  Migration: set tracker.branchPrefix; to keep the branch names, use the prefix that the runs borrowed.
- **feat(dev-pipeline,intake-toolkit,design-toolkit)!: a design frame is always a file in the repo, and a stale frame is no fault** (#1777)
  under `design.provider: "claude-design"`, a `frame` cell always
  names a file committed in the repo. Intake no longer saves the screens of a
  Claude Design. `design-faithful-spec` has a procedure that exports a design
  into the repo, and intake offers it when a ticket has a design link and no
  committed file. An element that only the frame or only the app has is no
  finding, no question and no reason to stop, under both design providers.
  Migration: the `Design source:` line and the saved-file lines of an older
  receipt or record are ignored. A cell that names a saved screen stops the
  run with `env-design-unsaved`, unless the repo has a file at that path. When
  no run has started, commit the files and name them in the cells. When the
  record is already on the ticket's branch, commit each file on that branch at
  the path that the cell names, then `--resume`, or start over. An old
  `.claude/pipeline-state/<issue>-design/` directory can be deleted.
  **BREAKING:** a frame cell that names a saved screen of a Claude Design stops the run.
- **feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands** (#1780)
  second-shift no longer runs a hook when you commit or call a tool in
  an ordinary session. The type-check and the two reviewer checks at a commit
  are gone. The check on plan-mode exits stays, and so do shakedown's own hooks
  while it runs. The Jira tools of the scope-completeness reviewer are now
  limited only by your own permissions. /second-shift:doctor fails on a
  reviewers.add entry without an agent file, and warns about a qa-context.md
  heading that shakedown does not read.
  Migration: add your own git hook if you want the type-check at a commit. You
  can delete .claude/second-shift/.known-sections. The list of hooks in your
  .claude/SECOND-SHIFT.md is out of date until you copy the file again.
  doctor warns about a wrong heading in qa-context.md also in a
  repo without a valid lockfile.
  Migration: none.

### `dev-pipeline` 20.2.1 → 21.0.0

- **feat(review-toolkit,design-toolkit,dev-pipeline)!: the doc-updater agent, two design wrapper agents and the guessed branch prefix are gone** (#1758)
  the doc-updater agent, the design-faithful and design-faithful-spec
  agents and the guessed branch prefix are removed.
  Migration: doc-updater has no replacement; delete .claude/second-shift/doc-routing.md or keep it.
  Migration: load the design-faithful or design-faithful-spec skill instead of the agent of the same name.
  Migration: set tracker.branchPrefix; to keep the branch names, use the prefix that the runs borrowed.
- **chore(dev-pipeline,intake-toolkit,review-toolkit): remove docs, checks and an eval that no longer have a subject** (#1773)
  config-lint refuses the keys of a version 1 config with its general
  "unknown keys" message, which names docs/config-schema.md, and
  check-config-shadowing.sh is gone.
  Migration: none.
- **refactor: a small selftest runner, macOS tests at night only, and no install-topology check** (#1774)
- **chore(dev-pipeline,intake-toolkit,review-toolkit,second-shift): remove the review benchmark, two intake evals and the issue forms** (#1779)
  `doctor --report` is gone, and a bug report is now a blank issue.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit,design-toolkit)!: a design frame is always a file in the repo, and a stale frame is no fault** (#1777)
  under `design.provider: "claude-design"`, a `frame` cell always
  names a file committed in the repo. Intake no longer saves the screens of a
  Claude Design. `design-faithful-spec` has a procedure that exports a design
  into the repo, and intake offers it when a ticket has a design link and no
  committed file. An element that only the frame or only the app has is no
  finding, no question and no reason to stop, under both design providers.
  Migration: the `Design source:` line and the saved-file lines of an older
  receipt or record are ignored. A cell that names a saved screen stops the
  run with `env-design-unsaved`, unless the repo has a file at that path. When
  no run has started, commit the files and name them in the cells. When the
  record is already on the ticket's branch, commit each file on that branch at
  the path that the cell names, then `--resume`, or start over. An old
  `.claude/pipeline-state/<issue>-design/` directory can be deleted.
  **BREAKING:** a frame cell that names a saved screen of a Claude Design stops the run.
- **feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands** (#1780)
  second-shift no longer runs a hook when you commit or call a tool in
  an ordinary session. The type-check and the two reviewer checks at a commit
  are gone. The check on plan-mode exits stays, and so do shakedown's own hooks
  while it runs. The Jira tools of the scope-completeness reviewer are now
  limited only by your own permissions. /second-shift:doctor fails on a
  reviewers.add entry without an agent file, and warns about a qa-context.md
  heading that shakedown does not read.
  Migration: add your own git hook if you want the type-check at a commit. You
  can delete .claude/second-shift/.known-sections. The list of hooks in your
  .claude/SECOND-SHIFT.md is out of date until you copy the file again.
  doctor warns about a wrong heading in qa-context.md also in a
  repo without a valid lockfile.
  Migration: none.

### `intake-toolkit` 8.18.0 → 9.0.0

- **chore(dev-pipeline,intake-toolkit,review-toolkit): remove docs, checks and an eval that no longer have a subject** (#1773)
  config-lint refuses the keys of a version 1 config with its general
  "unknown keys" message, which names docs/config-schema.md, and
  check-config-shadowing.sh is gone.
  Migration: none.
- **feat(intake-toolkit,review-toolkit): intake and plan review name a standard practice that is absent** (#1778)
  intake and the plan interview check for a standard practice that is
  absent and for configuration by hand that no file records, so an intake can
  ask one more question. "Not now" is always an option. plan-reviewer reports
  the same gap as a Warning when neither the plan nor the repo holds a decision.
  Migration: none.
- **chore(dev-pipeline,intake-toolkit,review-toolkit,second-shift): remove the review benchmark, two intake evals and the issue forms** (#1779)
  `doctor --report` is gone, and a bug report is now a blank issue.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit,design-toolkit)!: a design frame is always a file in the repo, and a stale frame is no fault** (#1777)
  under `design.provider: "claude-design"`, a `frame` cell always
  names a file committed in the repo. Intake no longer saves the screens of a
  Claude Design. `design-faithful-spec` has a procedure that exports a design
  into the repo, and intake offers it when a ticket has a design link and no
  committed file. An element that only the frame or only the app has is no
  finding, no question and no reason to stop, under both design providers.
  Migration: the `Design source:` line and the saved-file lines of an older
  receipt or record are ignored. A cell that names a saved screen stops the
  run with `env-design-unsaved`, unless the repo has a file at that path. When
  no run has started, commit the files and name them in the cells. When the
  record is already on the ticket's branch, commit each file on that branch at
  the path that the cell names, then `--resume`, or start over. An old
  `.claude/pipeline-state/<issue>-design/` directory can be deleted.
  **BREAKING:** a frame cell that names a saved screen of a Claude Design stops the run.
- **feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands** (#1780)
  second-shift no longer runs a hook when you commit or call a tool in
  an ordinary session. The type-check and the two reviewer checks at a commit
  are gone. The check on plan-mode exits stays, and so do shakedown's own hooks
  while it runs. The Jira tools of the scope-completeness reviewer are now
  limited only by your own permissions. /second-shift:doctor fails on a
  reviewers.add entry without an agent file, and warns about a qa-context.md
  heading that shakedown does not read.
  Migration: add your own git hook if you want the type-check at a commit. You
  can delete .claude/second-shift/.known-sections. The list of hooks in your
  .claude/SECOND-SHIFT.md is out of date until you copy the file again.
  doctor warns about a wrong heading in qa-context.md also in a
  repo without a valid lockfile.
  Migration: none.

### `review-toolkit` 12.19.2 → 13.0.0

- **feat(review-toolkit,design-toolkit,dev-pipeline)!: the doc-updater agent, two design wrapper agents and the guessed branch prefix are gone** (#1758)
  the doc-updater agent, the design-faithful and design-faithful-spec
  agents and the guessed branch prefix are removed.
  Migration: doc-updater has no replacement; delete .claude/second-shift/doc-routing.md or keep it.
  Migration: load the design-faithful or design-faithful-spec skill instead of the agent of the same name.
  Migration: set tracker.branchPrefix; to keep the branch names, use the prefix that the runs borrowed.
- **chore(dev-pipeline,intake-toolkit,review-toolkit): remove docs, checks and an eval that no longer have a subject** (#1773)
  config-lint refuses the keys of a version 1 config with its general
  "unknown keys" message, which names docs/config-schema.md, and
  check-config-shadowing.sh is gone.
  Migration: none.
- **refactor: a small selftest runner, macOS tests at night only, and no install-topology check** (#1774)
- **chore: drop the checks on our own bash and prose that only caught test code** (#1775)
- **feat(intake-toolkit,review-toolkit): intake and plan review name a standard practice that is absent** (#1778)
  intake and the plan interview check for a standard practice that is
  absent and for configuration by hand that no file records, so an intake can
  ask one more question. "Not now" is always an option. plan-reviewer reports
  the same gap as a Warning when neither the plan nor the repo holds a decision.
  Migration: none.
- **chore(dev-pipeline,intake-toolkit,review-toolkit,second-shift): remove the review benchmark, two intake evals and the issue forms** (#1779)
  `doctor --report` is gone, and a bug report is now a blank issue.
  Migration: none.
- **feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands** (#1780)
  second-shift no longer runs a hook when you commit or call a tool in
  an ordinary session. The type-check and the two reviewer checks at a commit
  are gone. The check on plan-mode exits stays, and so do shakedown's own hooks
  while it runs. The Jira tools of the scope-completeness reviewer are now
  limited only by your own permissions. /second-shift:doctor fails on a
  reviewers.add entry without an agent file, and warns about a qa-context.md
  heading that shakedown does not read.
  Migration: add your own git hook if you want the type-check at a commit. You
  can delete .claude/second-shift/.known-sections. The list of hooks in your
  .claude/SECOND-SHIFT.md is out of date until you copy the file again.
  doctor warns about a wrong heading in qa-context.md also in a
  repo without a valid lockfile.
  Migration: none.

### `second-shift` 14.14.0 → 14.15.0

- **feat(review-toolkit,design-toolkit,dev-pipeline)!: the doc-updater agent, two design wrapper agents and the guessed branch prefix are gone** (#1758)
  the doc-updater agent, the design-faithful and design-faithful-spec
  agents and the guessed branch prefix are removed.
  Migration: doc-updater has no replacement; delete .claude/second-shift/doc-routing.md or keep it.
  Migration: load the design-faithful or design-faithful-spec skill instead of the agent of the same name.
  Migration: set tracker.branchPrefix; to keep the branch names, use the prefix that the runs borrowed.
- **chore(dev-pipeline,intake-toolkit,review-toolkit,second-shift): remove the review benchmark, two intake evals and the issue forms** (#1779)
  `doctor --report` is gone, and a bug report is now a blank issue.
  Migration: none.
- **feat(dev-pipeline,review-toolkit)!: second-shift runs no hook on ordinary commands** (#1780)
  second-shift no longer runs a hook when you commit or call a tool in
  an ordinary session. The type-check and the two reviewer checks at a commit
  are gone. The check on plan-mode exits stays, and so do shakedown's own hooks
  while it runs. The Jira tools of the scope-completeness reviewer are now
  limited only by your own permissions. /second-shift:doctor fails on a
  reviewers.add entry without an agent file, and warns about a qa-context.md
  heading that shakedown does not read.
  Migration: add your own git hook if you want the type-check at a commit. You
  can delete .claude/second-shift/.known-sections. The list of hooks in your
  .claude/SECOND-SHIFT.md is out of date until you copy the file again.
  doctor warns about a wrong heading in qa-context.md also in a
  repo without a valid lockfile.
  Migration: none.

## v20.2.1

### `audit-toolkit` 8.1.0 → 8.1.1

- **test(audit-toolkit,design-toolkit): two suites no longer fail by chance, and a red suite in the install-topology check shows its whole log** (#1750)

### `design-toolkit` 9.8.0 → 9.8.1

- **test(audit-toolkit,design-toolkit): two suites no longer fail by chance, and a red suite in the install-topology check shows its whole log** (#1750)

### `dev-pipeline` 20.2.0 → 20.2.1

- **fix(dev-pipeline,review-toolkit): checks no longer pass or fail for the wrong reason, and the server suite stops its servers** (#1752)
  check-model-tiers.sh and check-reviewer-references.sh stop at a config
  file that is not a JSON object. The command line names the file and exits 1. The
  commit hook lets the commit through and shows a message, instead of silence or a
  false ORPHAN denial.
  Migration: none.
  the code-review bench gives a run whose transcript is missing the status
  no-transcript and does not judge it. A rescore keeps a voided run voided while the
  transcript that proves it is missing.
  Migration: none.
  run.sh removes RUN_BUILD_TIMEOUT, RUN_REVIEW_TIMEOUT, RUN_LANE_TIMEOUT,
  RUN_COST_CEILING and RUN_CHECKS_RED_MAX from the environment of each check, server
  and session that it starts. The limits still bound the run itself.
  Migration: none.

### `review-toolkit` 12.19.1 → 12.19.2

- **fix(dev-pipeline,review-toolkit): checks no longer pass or fail for the wrong reason, and the server suite stops its servers** (#1752)
  check-model-tiers.sh and check-reviewer-references.sh stop at a config
  file that is not a JSON object. The command line names the file and exits 1. The
  commit hook lets the commit through and shows a message, instead of silence or a
  false ORPHAN denial.
  Migration: none.
  the code-review bench gives a run whose transcript is missing the status
  no-transcript and does not judge it. A rescore keeps a voided run voided while the
  transcript that proves it is missing.
  Migration: none.
  run.sh removes RUN_BUILD_TIMEOUT, RUN_REVIEW_TIMEOUT, RUN_LANE_TIMEOUT,
  RUN_COST_CEILING and RUN_CHECKS_RED_MAX from the environment of each check, server
  and session that it starts. The limits still bound the run itself.
  Migration: none.
- **fix(review-toolkit): review-lead stops in a session without the Workflow tool and no longer reviews alone there** (#1754)
  review-lead checks for the Workflow tool before any other step. Without
  the tool, for example in a subagent, it says that the review did not run and what
  the caller does instead. It does not review the diff alone, and it posts nothing
  on the PR. Its description says that it runs only in a top-level session.
  Migration: none.

## v20.2.0

### `audit-toolkit` 8.0.0 → 8.1.0

- **feat(audit-toolkit): the session sweep judges its leads and remembers known problems** (#1722)
  /audit-toolkit:sweep now rules on each problem it finds, and its
  report says which problems are new, seen before, or back after a fix. A local
  history in second-shift/sweeps/history.json keeps the rulings, and the sweep
  reads the state of linked second-shift issues through gh.
  Migration: none.
- **feat(audit-toolkit): the session sweep reports leaked secrets, unasked writes and destructive commands** (#1739)
  `/audit-toolkit:sweep` now also reports secrets that a session printed
  or sent, text that the shell ran by accident, credential reads, writes that
  leave the machine, destructive commands, and consumer names in a second-shift
  text. The report shows a severity and lists the secrets to rotate. The value of
  a secret is never written.
  Migration: none. The first sweep after the update asks for more rulings.
- **feat(audit-toolkit): the session sweep reports stuck reviews, unbacked claims, repeated requests and unasked answers** (#1742)
  /audit-toolkit:sweep reports four more kinds of problem: reviews
  that do not converge, claims with no call behind them, repeated requests,
  and user-answered rows with no answer. For the first kind it also reads the
  run logs of the run.sh launches that the sessions of the period name.
  Migration: none.
  the new claim and repeat detectors of the session sweep no longer
  report the noun "pass", a created file, a ticket edited through a tool, or a
  request of fewer than 5 words.
  Migration: none.
- **feat(audit-toolkit): /audit-toolkit:patterns finds problems in a sweep that no detector names** (#1743)
  new command /audit-toolkit:patterns [sessions]. It looks for kinds
  of problems that no detector of the sweep names, asks before it spends
  tokens, and files nothing. The sweep now also leaves out sessions that ran
  only this command, and its report counts patterns apart.
  Migration: none.

### `design-toolkit` 9.7.0 → 9.8.0

- **feat(intake-toolkit,dev-pipeline,design-toolkit): a design frame can be any file committed in the repo** (#1748)
  under `design.provider: "claude-design"`, a `frame` cell can name any
  file committed in the repo, such as an HTML screen or a picture. Saved screens
  of a Claude Design and the `Design source:` line are optional. The line rules
  of the design section no longer refuse receipts below v8. A run whose frame is
  neither a saved screen nor committed on the base branch stops before the claim
  with `env-design-unsaved`, and the message names the row and the fix.
  Migration: none.
  from receipt v8 the intake lint refuses a saved-file line of the design
  section with a wrong or missing `project/`, `sha256` or hash part. Prose bullets pass.
  Migration: none.
  a resumed run finds a design frame that was pushed to the ticket's
  branch from another clone, and a frame cell that names a directory stops the
  run with env-design-unsaved.
  Migration: none.
  the review no longer reports a blocker for the commit that adds a
  missing design frame to the ticket's branch. A later edit or deletion of that
  frame still gets one.
  Migration: none.

### `dev-pipeline` 20.1.0 → 20.2.0

- **fix(dev-pipeline): a build session may run gh pr list** (#1720)
  a build session of /dev-pipeline:run may run gh pr list, so its
  lookup of the branch's open PR is no longer refused.
  Migration: none.
- **feat(dev-pipeline): a run says when the merge leaves its ticket open, and stops early in a single-branch clone** (#1731)
  with a baseBranch other than the default branch, the closing comment
  on the GitHub ticket says that the merge does not close the ticket and that
  someone must close it by hand. A run in a clone that fetches only some
  branches, such as a single-branch clone, stops before the claim with the new
  slug env-fetch-refspec (exit 2) and gives the git command that fixes the clone.
  Migration: none.
  with no `baseBranch`, a clone that has no local `origin/HEAD` now
  uses the default branch that the remote names, not `origin/main`. When that
  branch cannot be fetched, the run ends `env-base-unreadable` before the claim.
  Migration: none.
- **fix(dev-pipeline,review-toolkit): the sessions of a Jira run can read the ticket's comments, and say when they could not** (#1721)
  under a Jira tracker, the build and review sessions may call
  listJiraIssueComments when getJiraIssue does not return all the comments.
  A review that could not read them says so with a `Not read:` line in the
  verdict's Notes.
  Migration: none.
- **fix(dev-pipeline,review-toolkit): the lane blocks the write tools of Atlassian MCP version 2 and can use its reads** (#1737)
  the lane denies the Jira, Confluence and Jira Service Management
  write tools of Atlassian MCP version 2, also when the operator's settings
  allow the whole server. executeWrite and executeDestructive are denied on
  any server. The sessions of a Jira run and the scope reviewer can use the
  version 2 reads, directly or through executeRead.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit): a changed decision row names its reason or the operator's words** (#1733)
  a run sends a decision row that a build changed, added or deleted
  without a reason back to the build, before the review. A launch stops with
  env-receipt-invalid when a changed user-answered row on the branch has no
  quote and no link.
  Migration: on that stop, add Operator: "<exact words>", or the https:// link
  of the comment that holds the answer, to the row's Resolution or its
  "- D-n:" bullet. Then push the branch and launch again.
- **fix(dev-pipeline): a lane session may run what its prompt tells it to run, and a relaunched build gets the last review** (#1741)
  a lane build may run a bash script in its scratch directory, and its
  prompt says to run a configured check that holds cd, && or a pipe as written.
  The first build after a relaunch gets the findings of the last review and the
  CI checks that were red before a rebase. Each build prompt shows what changed
  in the decision record since its first commit. The review prompt names the
  search tools, and the refusal for a session's own saved output names the Grep
  and Read tools.
  Migration: none.
- **feat(dev-pipeline): each review gives its pull request a risk level** (#1740)
  each lane review and `/dev-pipeline:review` now gives the pull
  request a risk level, `high`, `normal` or `low`, with a reason. It shows as
  the `second-shift/risk` commit status, always `success`, and as a `risk:*`
  label, which is created when the repo lacks it. A later review never lowers
  the label. Nothing is blocked.
  Migration: none.
  a review creates each of the `risk:high`, `risk:normal` and
  `risk:low` labels that the repo lacks, so a person can always add
  `risk:high`.
  Migration: none.
- **fix(dev-pipeline): a clock step or a failed ps no longer cuts a stop short** (#1745)
  a run that stops a session, a server or a check past its limit gives
  it at least 10 seconds before KILL, also when the clock steps forward or ps
  fails. A stop now also ends when ps never works. When a session or a server
  gets KILL, the run's log says so in one line.
  Migration: none.
- **feat(intake-toolkit,dev-pipeline,design-toolkit): a design frame can be any file committed in the repo** (#1748)
  under `design.provider: "claude-design"`, a `frame` cell can name any
  file committed in the repo, such as an HTML screen or a picture. Saved screens
  of a Claude Design and the `Design source:` line are optional. The line rules
  of the design section no longer refuse receipts below v8. A run whose frame is
  neither a saved screen nor committed on the base branch stops before the claim
  with `env-design-unsaved`, and the message names the row and the fix.
  Migration: none.
  from receipt v8 the intake lint refuses a saved-file line of the design
  section with a wrong or missing `project/`, `sha256` or hash part. Prose bullets pass.
  Migration: none.
  a resumed run finds a design frame that was pushed to the ticket's
  branch from another clone, and a frame cell that names a directory stops the
  run with env-design-unsaved.
  Migration: none.
  the review no longer reports a blocker for the commit that adds a
  missing design frame to the ticket's branch. A later edit or deletion of that
  frame still gets one.
  Migration: none.

### `intake-toolkit` 8.17.0 → 8.18.0

- **feat(intake-toolkit): the ledger lint refuses a delegated row that turns down the plain option** (#1730)
  intake writes receipts at v8. The receipt lint refuses a
  `user-delegated` row that turns down the "No new mechanism" option or
  departs from the ticket, a `fact` row with lettered options, and a
  `ticket-sourced` choice with no link to a comment. When the operator says
  "your call" on such a question, intake asks it once more. An unattended
  intake takes the plain option or leaves the question open for the operator.
  Migration: none. Receipts up to v7 lint as before.
- **feat(dev-pipeline,intake-toolkit): a changed decision row names its reason or the operator's words** (#1733)
  a run sends a decision row that a build changed, added or deleted
  without a reason back to the build, before the review. A launch stops with
  env-receipt-invalid when a changed user-answered row on the branch has no
  quote and no link.
  Migration: on that stop, add Operator: "<exact words>", or the https:// link
  of the comment that holds the answer, to the row's Resolution or its
  "- D-n:" bullet. Then push the branch and launch again.
- **feat(intake-toolkit,dev-pipeline,design-toolkit): a design frame can be any file committed in the repo** (#1748)
  under `design.provider: "claude-design"`, a `frame` cell can name any
  file committed in the repo, such as an HTML screen or a picture. Saved screens
  of a Claude Design and the `Design source:` line are optional. The line rules
  of the design section no longer refuse receipts below v8. A run whose frame is
  neither a saved screen nor committed on the base branch stops before the claim
  with `env-design-unsaved`, and the message names the row and the fix.
  Migration: none.
  from receipt v8 the intake lint refuses a saved-file line of the design
  section with a wrong or missing `project/`, `sha256` or hash part. Prose bullets pass.
  Migration: none.
  a resumed run finds a design frame that was pushed to the ticket's
  branch from another clone, and a frame cell that names a directory stops the
  run with env-design-unsaved.
  Migration: none.
  the review no longer reports a blocker for the commit that adds a
  missing design frame to the ticket's branch. A later edit or deletion of that
  frame still gets one.
  Migration: none.

### `review-toolkit` 12.19.0 → 12.19.1

- **fix(dev-pipeline,review-toolkit): the sessions of a Jira run can read the ticket's comments, and say when they could not** (#1721)
  under a Jira tracker, the build and review sessions may call
  listJiraIssueComments when getJiraIssue does not return all the comments.
  A review that could not read them says so with a `Not read:` line in the
  verdict's Notes.
  Migration: none.
- **fix(dev-pipeline,review-toolkit): the lane blocks the write tools of Atlassian MCP version 2 and can use its reads** (#1737)
  the lane denies the Jira, Confluence and Jira Service Management
  write tools of Atlassian MCP version 2, also when the operator's settings
  allow the whole server. executeWrite and executeDestructive are denied on
  any server. The sessions of a Jira run and the scope reviewer can use the
  version 2 reads, directly or through executeRead.
  Migration: none.

### `second-shift` 14.13.0 → 14.14.0

- **feat(dev-pipeline): each review gives its pull request a risk level** (#1740)
  each lane review and `/dev-pipeline:review` now gives the pull
  request a risk level, `high`, `normal` or `low`, with a reason. It shows as
  the `second-shift/risk` commit status, always `success`, and as a `risk:*`
  label, which is created when the repo lacks it. A later review never lowers
  the label. Nothing is blocked.
  Migration: none.
  a review creates each of the `risk:high`, `risk:normal` and
  `risk:low` labels that the repo lacks, so a person can always add
  `risk:high`.
  Migration: none.

## v20.1.0

### `audit-toolkit` (new) → 8.0.0

- **feat(audit-toolkit,second-shift): audit-toolkit returns with a sweep of the session transcripts** (#1711)
  audit-toolkit is back as an optional plugin with one skill,
  /audit-toolkit:sweep, which reports how second-shift's skills ran on your
  machine. The old audit hook and the two old skills do not return, and doctor no
  longer calls the plugin retired.
  Migration: optional. To get it, run claude plugin install
  audit-toolkit@second-shift. A repo whose session-start check comes from v20.0.0
  copies it again (docs/migrations/v2-to-v3.md).

### `design-toolkit` 9.6.0 → 9.7.0

- **feat(intake-toolkit,design-toolkit): intake saves the screens of a design artifact** (#1672)
  on a `claude-design` repo, intake reads a Claude Design artifact
  (`claude.ai/artifact/<id>`), saves the picked screens in
  `.claude/pipeline-state/<issue>-design/`, and lists the source, the version
  and the hash of each file in the receipt. The receipt lint checks these lines.
  `design-faithful` and `design-faithful-spec` read the saved copy.
  The code that used the closed `DesignSync` tool is gone.
  Migration: an older `claude-design` receipt with frames rows is refused; run
  intake again. The push of a design system from `design-faithful` is removed;
  use Claude Code's `/design-sync`.
  the saved-screen rules of the receipt lint do not apply to a record
  that a branch already carries, so an open `claude-design` pull request keeps
  passing the record lint.
  Migration: none.
- **feat(design-toolkit): frame-compare reads the page in your own Chrome through Playwright MCP** (#1694)
  in a session with an operator, frame-compare reads the page in
  your own Chrome through a Playwright MCP server named
  playwright-extension. It sets each width with no iframe and no reload,
  and takes each page crop with one call. Without that server entry
  nothing changes: it uses Claude in Chrome. The setup is the section
  "Your own Chrome for an interactive comparison" in docs/live-render.md.
  Migration: none.
- **feat(design-toolkit): frame-compare reads the page facts in one call per width and compares token values in code** (#1702)
  frame-compare reads all nodes of a width in one browser call, and
  compares each value that the frame binds to a variable in code. Such a
  mismatch is always a `difference` row, or a `judgment` at a width with no
  frame of its class. A label such as `follows prior art` no longer holds it
  back. In a review, a sentence that accepts the value, or the customer's theme
  line, makes it a `- held back:` line that does not block.
  Migration: none.

### `dev-pipeline` 20.0.0 → 20.1.0

- **test(dev-pipeline,second-shift): the last 13 selftests carry no ticket ids** (#1668)
- **feat(intake-toolkit,design-toolkit): intake saves the screens of a design artifact** (#1672)
  on a `claude-design` repo, intake reads a Claude Design artifact
  (`claude.ai/artifact/<id>`), saves the picked screens in
  `.claude/pipeline-state/<issue>-design/`, and lists the source, the version
  and the hash of each file in the receipt. The receipt lint checks these lines.
  `design-faithful` and `design-faithful-spec` read the saved copy.
  The code that used the closed `DesignSync` tool is gone.
  Migration: an older `claude-design` receipt with frames rows is refused; run
  intake again. The push of a design system from `design-faithful` is removed;
  use Claude Code's `/design-sync`.
  the saved-screen rules of the receipt lint do not apply to a record
  that a branch already carries, so an open `claude-design` pull request keeps
  passing the record lint.
  Migration: none.
- **test: the selftest runner starts the longest suites first and names a slow suite with no row** (#1690)
- **feat(dev-pipeline): a claude-design run builds and reviews from the screens that intake saved** (#1692)
  a run with design.provider claude-design and design frames builds and
  reviews from the screens that intake saved, never from claude.ai. The run stops
  with the new slug env-design-unsaved (exit 2) when a saved file is missing or is
  not the one that the decision record names.
  Migration: a claude-design ticket whose intake saved no screens needs a new
  /intake-toolkit:intake before its next run.
  when no machine has the saved screens of a committed record any
  more, `env-design-unsaved` also says how to start over.
  Migration: none.
  /dev-pipeline:review can approve a claude-design PR whose screens load
  an uploaded image or font, which intake does not save.
  Migration: none.
- **feat(second-shift,dev-pipeline,intake-toolkit): doctor and the commit hook know Java** (#1693)
  doctor warns when a configured command, a `design.liveRender` command
  or a server start calls Maven or Gradle and no Java runs on this machine. The
  warning says to ignore it when the command finds its own Java. The commit hook
  runs the type-check on Java, Kotlin, Groovy, Maven and Gradle changes when the
  `typecheck` command calls Maven or Gradle. It denies the commit when that build
  ran and failed, and allows it with a message when the tool reports that Java is
  missing. The texts about the unclaim workflow no longer ask for read-and-write
  workflow permissions: its `permissions:` block is enough. Onboard names a new
  config entry after the repo on the remote, adds `.claude/pipeline-state/` to
  `.gitignore`, and formats only the files that the format check names. Intake
  says how to word a Java criterion.
  Migration: none.
- **feat(dev-pipeline): a lane round runs each test file once** (#1695)
  with a testRunners entry of the exit or cases format, a build session
  runs the test files that it changed with that entry's command, and leaves
  commands.<id>.test to the scheduler, which runs it in every round. The session
  is granted each such command as it is typed, also one that starts with
  `NAME={cases}`, and nothing for its first word alone. A `{file}` that is itself
  the program is listed and granted as `./{file}`. A test command can print
  `file<TAB><passed|failed><TAB><path>` lines; the scheduler then does not run
  such a file again from the record's `## Checks`.
  Migration: none.
- **feat(design-toolkit): frame-compare reads the page facts in one call per width and compares token values in code** (#1702)
  frame-compare reads all nodes of a width in one browser call, and
  compares each value that the frame binds to a variable in code. Such a
  mismatch is always a `difference` row, or a `judgment` at a width with no
  frame of its class. A label such as `follows prior art` no longer holds it
  back. In a review, a sentence that accepts the value, or the customer's theme
  line, makes it a `- held back:` line that does not block.
  Migration: none.
- **fix(dev-pipeline): a second stop signal leaves no process of a session alive** (#1704)
  a second stop signal to a run, such as a second Ctrl-C, no longer
  cuts short the time that its session has to end its own commands. On macOS
  such a command could stay alive after the run.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit,second-shift): installing dev-pipeline also installs the plugins it needs** (#1703)
  installing dev-pipeline also installs review-toolkit and
  intake-toolkit, and installing intake-toolkit also installs review-toolkit, so
  onboard prints fewer install commands. dev-pipeline now needs both toolkits
  turned on, and intake-toolkit needs review-toolkit turned on. doctor names
  this when one of them is off.
  Migration: only if you turned one of the two toolkits off and kept
  dev-pipeline on. Remove the `"<plugin>@second-shift": false` entry from your
  settings, or turn dev-pipeline off too. Otherwise Claude Code reports a
  dependency error on dev-pipeline.
- **feat(dev-pipeline,intake-toolkit): a present test can prove a criterion** (#1707)
  the build prompt, the intake texts and pass 1 of the review say that
  a present test can prove an acceptance criterion, and that the wording of a
  message needs no test.
  Migration: none.
- **test(intake-toolkit,dev-pipeline): the suites keep only the cases that guard something** (#1705)
- **test(dev-pipeline): the suites keep only the cases that guard something** (#1710)

### `intake-toolkit` 8.16.0 → 8.17.0

- **feat(intake-toolkit): recommendations follow the repo's nearest example** (#1669)
  when an interview recommends a write path, error semantics, a data
  shape or where code lives, it names the repo's nearest example of that kind
  of change, and follows it or says why it differs.
  Migration: none.
- **feat(intake-toolkit,design-toolkit): intake saves the screens of a design artifact** (#1672)
  on a `claude-design` repo, intake reads a Claude Design artifact
  (`claude.ai/artifact/<id>`), saves the picked screens in
  `.claude/pipeline-state/<issue>-design/`, and lists the source, the version
  and the hash of each file in the receipt. The receipt lint checks these lines.
  `design-faithful` and `design-faithful-spec` read the saved copy.
  The code that used the closed `DesignSync` tool is gone.
  Migration: an older `claude-design` receipt with frames rows is refused; run
  intake again. The push of a design system from `design-faithful` is removed;
  use Claude Code's `/design-sync`.
  the saved-screen rules of the receipt lint do not apply to a record
  that a branch already carries, so an open `claude-design` pull request keeps
  passing the record lint.
  Migration: none.
- **feat(second-shift,dev-pipeline,intake-toolkit): doctor and the commit hook know Java** (#1693)
  doctor warns when a configured command, a `design.liveRender` command
  or a server start calls Maven or Gradle and no Java runs on this machine. The
  warning says to ignore it when the command finds its own Java. The commit hook
  runs the type-check on Java, Kotlin, Groovy, Maven and Gradle changes when the
  `typecheck` command calls Maven or Gradle. It denies the commit when that build
  ran and failed, and allows it with a message when the tool reports that Java is
  missing. The texts about the unclaim workflow no longer ask for read-and-write
  workflow permissions: its `permissions:` block is enough. Onboard names a new
  config entry after the repo on the remote, adds `.claude/pipeline-state/` to
  `.gitignore`, and formats only the files that the format check names. Intake
  says how to word a Java criterion.
  Migration: none.
- **feat(dev-pipeline): a lane round runs each test file once** (#1695)
  with a testRunners entry of the exit or cases format, a build session
  runs the test files that it changed with that entry's command, and leaves
  commands.<id>.test to the scheduler, which runs it in every round. The session
  is granted each such command as it is typed, also one that starts with
  `NAME={cases}`, and nothing for its first word alone. A `{file}` that is itself
  the program is listed and granted as `./{file}`. A test command can print
  `file<TAB><passed|failed><TAB><path>` lines; the scheduler then does not run
  such a file again from the record's `## Checks`.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit,second-shift): installing dev-pipeline also installs the plugins it needs** (#1703)
  installing dev-pipeline also installs review-toolkit and
  intake-toolkit, and installing intake-toolkit also installs review-toolkit, so
  onboard prints fewer install commands. dev-pipeline now needs both toolkits
  turned on, and intake-toolkit needs review-toolkit turned on. doctor names
  this when one of them is off.
  Migration: only if you turned one of the two toolkits off and kept
  dev-pipeline on. Remove the `"<plugin>@second-shift": false` entry from your
  settings, or turn dev-pipeline off too. Otherwise Claude Code reports a
  dependency error on dev-pipeline.
- **feat(dev-pipeline,intake-toolkit): a present test can prove a criterion** (#1707)
  the build prompt, the intake texts and pass 1 of the review say that
  a present test can prove an acceptance criterion, and that the wording of a
  message needs no test.
  Migration: none.
- **test(intake-toolkit,dev-pipeline): the suites keep only the cases that guard something** (#1705)

### `review-toolkit` 12.18.0 → 12.19.0

- **fix(review-toolkit): the code-review bench records an unresolved model instead of the requested one** (#1666)
  code-review-bench-eval writes `unresolved` in `model=` and `judge=`
  when the CLI reports no model usage, and its family gate refuses an arm when
  one side has no resolved id, unless `--allow-same-family` is given. A judge
  verdict with an unresolved model is not cached.
  Migration: none.
  the family gate and the `judge=` field of code-review-bench-eval use
  the judge sessions that scored the arm, and `model=` never names a requested
  id that the CLI's usage does not hold.
  Migration: none.
  when a review ran on another model than the requested one, the
  code-review bench records the reported model with the highest cost, so a
  subagent's model no longer reaches the row or the family gate.
  Migration: none.
  code-review-bench-eval refuses an arm before its judge calls when the
  reviewer has no resolved id, or when the calibration's judge is of the
  reviewer's family. The arm's own judge ids are still checked afterwards.
  Migration: none.
- **feat(design-toolkit): frame-compare reads the page facts in one call per width and compares token values in code** (#1702)
  frame-compare reads all nodes of a width in one browser call, and
  compares each value that the frame binds to a variable in code. Such a
  mismatch is always a `difference` row, or a `judgment` at a width with no
  frame of its class. A label such as `follows prior art` no longer holds it
  back. In a review, a sentence that accepts the value, or the customer's theme
  line, makes it a `- held back:` line that does not block.
  Migration: none.
- **test(review-toolkit): the suites keep only the cases that guard something** (#1706)

### `second-shift` 14.12.0 → 14.13.0

- **fix(second-shift): the session-start check reads the Claude directories that are in use** (#1662)
  the session-start check finds the plugin cache and the user settings
  when CLAUDE_CONFIG_DIR or CLAUDE_CODE_PLUGIN_CACHE_DIR is set.
  Migration: a repo keeps its old copy of the check until
  /second-shift:onboard runs there again.
- **test(dev-pipeline,second-shift): the last 13 selftests carry no ticket ids** (#1668)
- **feat(second-shift): onboarding finds Maven and Gradle builds at any depth** (#1673)
  onboarding finds a Maven or Gradle build at any folder depth. The
  grill names each build that no check calls, one by one, so a repo with a
  second build can get a new warning. When a check calls Maven or Gradle beside
  a `cd`, a variable or a parenthesis, a build that it may not reach is reported
  as not evaluated. The grill names each Gradle build file that mentions a class
  exclusion, because the drafted runner cannot run a test class that the file
  excludes from the test task. The drafted build command leaves out an npm build
  that the root pom plainly runs; when the pom uses frontend-maven-plugin in
  another way, both parts stay and the provenance names pom.xml as the file to
  check. A plain install step such as npm ci gets no report line.
  Migration: none.
- **feat(second-shift,dev-pipeline,intake-toolkit): doctor and the commit hook know Java** (#1693)
  doctor warns when a configured command, a `design.liveRender` command
  or a server start calls Maven or Gradle and no Java runs on this machine. The
  warning says to ignore it when the command finds its own Java. The commit hook
  runs the type-check on Java, Kotlin, Groovy, Maven and Gradle changes when the
  `typecheck` command calls Maven or Gradle. It denies the commit when that build
  ran and failed, and allows it with a message when the tool reports that Java is
  missing. The texts about the unclaim workflow no longer ask for read-and-write
  workflow permissions: its `permissions:` block is enough. Onboard names a new
  config entry after the repo on the remote, adds `.claude/pipeline-state/` to
  `.gitignore`, and formats only the files that the format check names. Intake
  says how to word a Java criterion.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit,second-shift): installing dev-pipeline also installs the plugins it needs** (#1703)
  installing dev-pipeline also installs review-toolkit and
  intake-toolkit, and installing intake-toolkit also installs review-toolkit, so
  onboard prints fewer install commands. dev-pipeline now needs both toolkits
  turned on, and intake-toolkit needs review-toolkit turned on. doctor names
  this when one of them is off.
  Migration: only if you turned one of the two toolkits off and kept
  dev-pipeline on. Remove the `"<plugin>@second-shift": false` entry from your
  settings, or turn dev-pipeline off too. Otherwise Claude Code reports a
  dependency error on dev-pipeline.
- **test(second-shift): the suites keep only the cases that guard something** (#1709)
- **feat(audit-toolkit,second-shift): audit-toolkit returns with a sweep of the session transcripts** (#1711)
  audit-toolkit is back as an optional plugin with one skill,
  /audit-toolkit:sweep, which reports how second-shift's skills ran on your
  machine. The old audit hook and the two old skills do not return, and doctor no
  longer calls the plugin retired.
  Migration: optional. To get it, run claude plugin install
  audit-toolkit@second-shift. A repo whose session-start check comes from v20.0.0
  copies it again (docs/migrations/v2-to-v3.md).
- **fix(second-shift): the session-start check no longer calls audit-toolkit retired** (#1715)
  the session-start check no longer calls audit-toolkit retired. When
  the lockfile pins it and it is missing, the check names it with the install
  command.
  Migration: a repo whose session-start check comes from v20.0.0 copies it again
  (docs/migrations/v2-to-v3.md).

## v20.0.0

### `design-toolkit` 9.5.1 → 9.6.0

- **refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator** (#1621)
  dev-pipeline no longer ships gh-bot.sh, bot-commit.sh,
  install-gh-bot.sh and claim-issue.sh. Intake writes to the tracker, and
  design-faithful commits, as the operator.
  Migration: use plain gh, or plain git commit, where a script or a permission
  rule calls one of the four. The commit hooks now see the commits of
  design-faithful, so a red type-check denies them. See the tracker.bot section
  of docs/migrations/v2-to-v3.md.
- **refactor(dev-pipeline,design-toolkit): instructions used twice in a plugin have one source** (#1648)
  the build and review prompts of a run take their shared text from the
  installed build and review skills. A run whose copy of these skills has a
  missing or damaged block ends as env-shared-text (exit 2) before it claims a
  ticket. The two translation-plan reviewers load their shared checks from the new
  design-toolkit skill translation-plan-review.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit): a review reads a sibling repo at the branch that qa-context.md names** (#1650)
  the `Sibling repos:` line of qa-context.md can name a branch after a
  repo, as in `acme/api (branch: develop), acme/web`. The code reviews and
  frame-compare read that sibling at that branch. A sibling with no named
  branch is read at its default branch, as before. When the named branch cannot
  be read, the review reads the default branch and says so. A quote from a
  sibling now names the branch beside the sha.
  Migration: none.
- **chore(review-toolkit,design-toolkit,intake-toolkit): shipped agents no longer set permissionMode, which Claude Code ignores** (#1656)

### `dev-pipeline` 19.11.0 → 20.0.0

- **feat(dev-pipeline)!: the lane writes as the operator, and tracker.bot is gone** (#1618)
  the lane writes its claim, commits, comments and statuses as the
  operator. The config key tracker.bot and the terminal slug env-bot are gone.
  Migration: delete the tracker.bot block from the config and from the local
  file, and re-launch an in-progress run with --resume. See
  docs/migrations/v2-to-v3.md.
  a run whose gh login is a GitHub App token is refused before the
  claim (env-tracker-unreadable), and a re-onboard no longer asks to restore a
  dropped tracker.bot.
  Migration: log gh in as a user.
  **BREAKING:** the config key tracker.bot is removed and config-lint fails on it.
- **refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator** (#1621)
  dev-pipeline no longer ships gh-bot.sh, bot-commit.sh,
  install-gh-bot.sh and claim-issue.sh. Intake writes to the tracker, and
  design-faithful commits, as the operator.
  Migration: use plain gh, or plain git commit, where a script or a permission
  rule calls one of the four. The commit hooks now see the commits of
  design-faithful, so a red type-check denies them. See the tracker.bot section
  of docs/migrations/v2-to-v3.md.
  **BREAKING:** dev-pipeline no longer ships gh-bot.sh, bot-commit.sh, install-gh-bot.sh and claim-issue.sh.
- **fix(dev-pipeline): a second run of a ticket builds from its own record** (#1620)
  a second run of a ticket builds from its own intake record. The
  record commit is the oldest commit of the branch that adds or edits the
  record and that the base does not have, so an earlier merged record is never
  the baseline, whether it is still on the base or was deleted from it. The
  record commit also removes the earlier run's plan. A receipt that is the same
  as the record on the base is refused before the claim with
  `env-receipt-invalid` (exit 3): run intake again.
  Migration: a branch of the earlier PR that is still on origin counts as the
  same run. Delete it before you start a second run of the ticket.
  a second run of a ticket refuses the receipt of an earlier, merged
  run before the claim with `env-receipt-invalid` (exit 3), also when that
  run's build edited the record or a later commit deleted it from the base.
  Run intake again.
  Migration: none.
  a pushed branch whose earlier PR was merged counts as the same run
  after a squash, a merge commit or a fast-forward. When the base moved into
  its files, the run merges the base into the branch and does not rebase it.
  Migration: none.
  after a run merges the base into its branch, the commit message
  check, the when-scoped lanes, the review input and the staleness check read
  only the branch's own changes. `review-lead` finds the decision record of a
  second run, which the PR modifies and does not add.
  Migration: none.
- **feat(dev-pipeline)!: audit-toolkit, the run limits and paths.runtimeData are gone** (#1629)
  audit-toolkit is retired, and the config keys `run` and
  `paths.runtimeData` are gone. Set a run's limits with `--max-rounds` or the
  `RUN_*` variables. Close-out no longer keeps a worktree for ignored data.
  Migration: follow docs/migrations/v2-to-v3.md: delete both keys, move data that
  must survive a run out of the worktree, and uninstall audit-toolkit.
  **BREAKING:** the config keys run and paths.runtimeData are removed, and close-out deletes ignored files together with the worktree. The audit-toolkit plugin no longer ships.
- **test(dev-pipeline,intake-toolkit,review-toolkit,second-shift): 17 selftests carry no ticket ids in labels and comments** (#1635)
- **feat(dev-pipeline): from round 3, a new markdown finding on a line changed since the first verdict is a note** (#1570)
  from round 3 of a lane launch, a new review finding in a
  markdown file does not gate when its line changed since the PR's first or
  its last lane verdict, whichever review raised it. The verdict lists it as
  a later-round note with its tag. A finding that the latest verdict listed
  as fixed gates when it comes back.
  Migration: none.
- **fix(dev-pipeline): stopping a run leaves no process of its session's group** (#1638)
  stopping a run (INT, TERM or HUP) or reaching a session's time limit
  now ends every process of that session's group. The run waits up to 10
  seconds for the session to end, so a stop can take a few seconds longer.
  Migration: none.
- **fix(dev-pipeline): the type-check hook can record why it allowed a commit** (#1646)
  the pre-commit type-check hook appends the reason it allowed a
  commit to the file that PRE_COMMIT_TYPECHECK_LOG names. It is off by
  default, and what the hook blocks does not change.
  Migration: none.
- **refactor(dev-pipeline,design-toolkit): instructions used twice in a plugin have one source** (#1648)
  the build and review prompts of a run take their shared text from the
  installed build and review skills. A run whose copy of these skills has a
  missing or damaged block ends as env-shared-text (exit 2) before it claims a
  ticket. The two translation-plan reviewers load their shared checks from the new
  design-toolkit skill translation-plan-review.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit): a review reads a sibling repo at the branch that qa-context.md names** (#1650)
  the `Sibling repos:` line of qa-context.md can name a branch after a
  repo, as in `acme/api (branch: develop), acme/web`. The code reviews and
  frame-compare read that sibling at that branch. A sibling with no named
  branch is read at its default branch, as before. When the named branch cannot
  be read, the review reads the default branch and says so. A quote from a
  sibling now names the branch beside the sha.
  Migration: none.
- **feat(dev-pipeline): a check red only in CI reaches the build and holds back an approve** (#1573)
  a check that fails only in CI now reaches the build, with its link
  and its log. An approve on a head with a failing CI check no longer ends the
  run `approved`: the next round's build gets the check, and with no round left
  the run ends `rounds-spent`. The run never waits for CI.
  Migration: none. A failing optional check also holds an approve back.
  with gh 2.96.0 or older, a check red only in CI also reaches the
  build with the end of its log and the full log's path.
  Migration: none.
- **feat(dev-pipeline)!: the lane reaches Jira and Figma under any MCP server name** (#1653)
  the lane reaches Jira and Figma under any MCP server name. Three
  things change. The lane allows no Jira write, also with `tracker.writes` true.
  Only the listed read tools of a Jira or a Figma server are allowed, not the
  whole server. A jira run ends with `env-jira-access` when no connected server
  offers `getJiraIssue`.
  Migration: to keep a write or another tool, add `mcp__<server>__<tool>` to
  `permissions.allow` in the Claude Code settings, and leave `tracker.writes`
  true for a write. Sign in with `/mcp` before a jira run.
- **feat(dev-pipeline): an approve held by a red CI check restarts the failed jobs once before it costs a build** (#1655)
  an approve on a head with a failing CI check no longer starts a build at once.
  The scheduler restarts the failed GitHub Actions jobs of that head once and waits
  for their workflow run, for at most RUN_LANE_TIMEOUT. Green ends the run approved. A second
  failure goes to the next build with its log. When the restart is refused, impossible or not
  finished in time, the run ends approved and names the red check. The restart needs
  Actions: write, or the repo scope on a classic token.
  Migration: none.
- **feat(dev-pipeline): run.sh --review-only reviews an open lane PR without a build** (#1657)
  run.sh takes --review-only <pr>, which reviews the head of an open
  lane PR with the scheduler's checks and verdict and never builds. A
  needs-work ends it review-needs-work, with the new exit code 6. A PR that it
  cannot review ends it env-pr-not-reviewable, with exit code 2.
  Migration: none.
- **feat(dev-pipeline): under jira the ticket line goes where the repo's PR template asks** (#1658)
  under jira, a build puts `Closes [KEY]` where the repo's PR
  template asks for the ticket, and under `### Jira Items` when the template
  does not ask. The PR check, /dev-pipeline:review, --review-only and the
  herdr launcher find the line under any heading or none.
  Migration: none.
  under jira, `herdr-adapter.sh review` opens a PR whose run block
  quotes another ticket's `Closes [KEY]` line.
  Migration: none.
- **fix(dev-pipeline): under jira the ticket line links to the Jira ticket** (#1659)
  under jira, a build writes the PR's ticket line as a link to the
  Jira ticket, or as inline code when it has no address of the Jira site. The
  build and the review write every other Jira key in the PR body and in PR
  comments as a link or as inline code. A bare `Closes [KEY]` still passes the
  PR check.
  Migration: none.
- **feat(intake-toolkit,dev-pipeline): intake settles unrunnable tests and human setup, and quotes the operator's conditions** (#1661)
  intake asks about a criterion whose test no configured test
  runner takes, before the launch. It records what a person must set up as a
  row with a `Verify:` sentence, and the build lists those rows under
  "Before you merge" and keeps them out of its task plan. An answer that adds
  a condition keeps the operator's exact words, redacted, in the
  "Options weighed" list.
  Migration: none.
- **test(dev-pipeline): the shared-text suite passes with the sed of macOS 15** (#1660)

### `intake-toolkit` 8.15.0 → 8.16.0

- **refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator** (#1621)
  dev-pipeline no longer ships gh-bot.sh, bot-commit.sh,
  install-gh-bot.sh and claim-issue.sh. Intake writes to the tracker, and
  design-faithful commits, as the operator.
  Migration: use plain gh, or plain git commit, where a script or a permission
  rule calls one of the four. The commit hooks now see the commits of
  design-faithful, so a red type-check denies them. See the tracker.bot section
  of docs/migrations/v2-to-v3.md.
- **fix(dev-pipeline): a second run of a ticket builds from its own record** (#1620)
  a second run of a ticket builds from its own intake record. The
  record commit is the oldest commit of the branch that adds or edits the
  record and that the base does not have, so an earlier merged record is never
  the baseline, whether it is still on the base or was deleted from it. The
  record commit also removes the earlier run's plan. A receipt that is the same
  as the record on the base is refused before the claim with
  `env-receipt-invalid` (exit 3): run intake again.
  Migration: a branch of the earlier PR that is still on origin counts as the
  same run. Delete it before you start a second run of the ticket.
  a second run of a ticket refuses the receipt of an earlier, merged
  run before the claim with `env-receipt-invalid` (exit 3), also when that
  run's build edited the record or a later commit deleted it from the base.
  Run intake again.
  Migration: none.
  a pushed branch whose earlier PR was merged counts as the same run
  after a squash, a merge commit or a fast-forward. When the base moved into
  its files, the run merges the base into the branch and does not rebase it.
  Migration: none.
  after a run merges the base into its branch, the commit message
  check, the when-scoped lanes, the review input and the staleness check read
  only the branch's own changes. `review-lead` finds the decision record of a
  second run, which the PR modifies and does not add.
  Migration: none.
- **fix(intake-toolkit,review-toolkit): the interviewing baseline names the probe that checks the finished receipt** (#1630)
  spec-reviewer no longer warns about zero open regions, because it
  runs before a receipt exists. The interviewing baseline names the
  implementability probe as the check on over-claimed completeness.
  Migration: none.
- **feat(dev-pipeline)!: audit-toolkit, the run limits and paths.runtimeData are gone** (#1629)
  audit-toolkit is retired, and the config keys `run` and
  `paths.runtimeData` are gone. Set a run's limits with `--max-rounds` or the
  `RUN_*` variables. Close-out no longer keeps a worktree for ignored data.
  Migration: follow docs/migrations/v2-to-v3.md: delete both keys, move data that
  must survive a run out of the worktree, and uninstall audit-toolkit.
- **test(dev-pipeline,intake-toolkit,review-toolkit,second-shift): 17 selftests carry no ticket ids in labels and comments** (#1635)
- **feat(review-toolkit,intake-toolkit): code review and intake reach Jira under any MCP server name** (#1654)
  code review, the scope-completeness reviewer and intake read Jira
  through an Atlassian MCP server with any name. A new review-toolkit hook
  limits the scope-completeness reviewer to its read tools and three Jira
  reads. It lets every other caller through.
  Migration: none.
- **feat(intake-toolkit,dev-pipeline): intake settles unrunnable tests and human setup, and quotes the operator's conditions** (#1661)
  intake asks about a criterion whose test no configured test
  runner takes, before the launch. It records what a person must set up as a
  row with a `Verify:` sentence, and the build lists those rows under
  "Before you merge" and keeps them out of its task plan. An answer that adds
  a condition keeps the operator's exact words, redacted, in the
  "Options weighed" list.
  Migration: none.
- **chore(review-toolkit,design-toolkit,intake-toolkit): shipped agents no longer set permissionMode, which Claude Code ignores** (#1656)

### `review-toolkit` 12.17.0 → 12.18.0

- **feat(dev-pipeline)!: the lane writes as the operator, and tracker.bot is gone** (#1618)
  the lane writes its claim, commits, comments and statuses as the
  operator. The config key tracker.bot and the terminal slug env-bot are gone.
  Migration: delete the tracker.bot block from the config and from the local
  file, and re-launch an in-progress run with --resume. See
  docs/migrations/v2-to-v3.md.
  a run whose gh login is a GitHub App token is refused before the
  claim (env-tracker-unreadable), and a re-onboard no longer asks to restore a
  dropped tracker.bot.
  Migration: log gh in as a user.
- **refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator** (#1621)
  dev-pipeline no longer ships gh-bot.sh, bot-commit.sh,
  install-gh-bot.sh and claim-issue.sh. Intake writes to the tracker, and
  design-faithful commits, as the operator.
  Migration: use plain gh, or plain git commit, where a script or a permission
  rule calls one of the four. The commit hooks now see the commits of
  design-faithful, so a red type-check denies them. See the tracker.bot section
  of docs/migrations/v2-to-v3.md.
- **fix(dev-pipeline): a second run of a ticket builds from its own record** (#1620)
  a second run of a ticket builds from its own intake record. The
  record commit is the oldest commit of the branch that adds or edits the
  record and that the base does not have, so an earlier merged record is never
  the baseline, whether it is still on the base or was deleted from it. The
  record commit also removes the earlier run's plan. A receipt that is the same
  as the record on the base is refused before the claim with
  `env-receipt-invalid` (exit 3): run intake again.
  Migration: a branch of the earlier PR that is still on origin counts as the
  same run. Delete it before you start a second run of the ticket.
  a second run of a ticket refuses the receipt of an earlier, merged
  run before the claim with `env-receipt-invalid` (exit 3), also when that
  run's build edited the record or a later commit deleted it from the base.
  Run intake again.
  Migration: none.
  a pushed branch whose earlier PR was merged counts as the same run
  after a squash, a merge commit or a fast-forward. When the base moved into
  its files, the run merges the base into the branch and does not rebase it.
  Migration: none.
  after a run merges the base into its branch, the commit message
  check, the when-scoped lanes, the review input and the staleness check read
  only the branch's own changes. `review-lead` finds the decision record of a
  second run, which the PR modifies and does not add.
  Migration: none.
- **fix(review-toolkit): the review-lead bench arm says that it runs without the plain review** (#1628)
  the code-review bench runs its review-lead-standalone arm with the plain review
  off, and each row of that arm says `plain-review=off`. A row rescored from an older
  results file says `plain-review=unrecorded`.
  Migration: none.
- **feat(review-toolkit): review-lead has new parsers measured, and seats read a named sibling before a pointer** (#1627)
  review-lead dispatches `performance-reviewer` when the diff adds
  parsing, sanitizing or pattern matching of user-controlled input that a
  request handler or a worker reaches. The seat runs the worst admitted input
  and reports the time. A case that it cannot measure is a `[note]`, so the
  verdict is `needs-work`. Reviewer seats read the default branch of a sibling
  checkout that CLAUDE.md or `## Sources` in `qa-context.md` names before they
  write `unable to verify`, and a finding that rests on a version number says so.
  Migration: none. A repo that removes `performance-reviewer` keeps the
  estimate of the lead pass.
  performance-reviewer runs a measured parser in a child process that
  its parent kills at the limit, and keeps all runs under 5 minutes.
  Migration: none.
- **fix(intake-toolkit,review-toolkit): the interviewing baseline names the probe that checks the finished receipt** (#1630)
  spec-reviewer no longer warns about zero open regions, because it
  runs before a receipt exists. The interviewing baseline names the
  implementability probe as the check on over-claimed completeness.
  Migration: none.
- **fix(review-toolkit): the reviewer baseline scopes its result-block rules to code review** (#1631)
  the shared reviewer baseline says that its result-block mapping
  and suppressed[] rule are for a code review. An intake reviewer fills the
  fields that its dispatch prompt names and leaves out findings below the
  confidence threshold.
  Migration: none.
- **fix(review-toolkit): review-lead reports a named cost risk that performance-reviewer found to be small** (#1634)
  when performance-reviewer shows that a cost risk named by the
  decision record is small, review-lead now reports it in one Notes line. It
  was left out of the report before. The verdict does not change.
  Migration: none.
- **test(dev-pipeline,intake-toolkit,review-toolkit,second-shift): 17 selftests carry no ticket ids in labels and comments** (#1635)
- **fix(review-toolkit): a shakedown with no yes to its test plan ends without a question** (#1644)
  a shakedown whose test plan never got a yes ends by itself, so its
  hooks no longer block or question later work in the session. After a yes,
  the operator still answers "Is the test run over?".
  Migration: none.
- **fix(dev-pipeline): stopping a run leaves no process of its session's group** (#1638)
  stopping a run (INT, TERM or HUP) or reaching a session's time limit
  now ends every process of that session's group. The run waits up to 10
  seconds for the session to end, so a stop can take a few seconds longer.
  Migration: none.
- **feat(review-toolkit): shakedown tests a merged pull request** (#1647)
  shakedown can test a merged pull request. A checkout that contains
  the merge commit passes preflight, on any branch, and so does a checkout at
  the PR's head commit. Any other checkout stops the run with the one command
  that brings it to the base branch. The report names the tested commit, the
  later commits that touch the PR's files and the commits that are not on the
  base branch. A defect that a later commit caused is not a defect in the PR.
  Migration: none.
  for a merged pull request, shakedown confirms that the server runs
  the tested commit and not older code, and names an older version that it
  cannot rule out.
  Migration: none.
- **fix(review-toolkit): the evaluation tools keep a tracked file, read a Workflow's agents and store the source** (#1645)
  three fixes in the review evaluation tools. replay.py run-functions
  exits 2 when git tracks its output file or the .flags file beside it. The
  bench's blindness scan also reads the agents that a Workflow started, so a
  review-lead run that passed before can now be void. A rescored bench row
  shows the stored source, or src=unrecorded when the results file has none.
  Migration: none.
- **refactor(dev-pipeline,design-toolkit): instructions used twice in a plugin have one source** (#1648)
  the build and review prompts of a run take their shared text from the
  installed build and review skills. A run whose copy of these skills has a
  missing or damaged block ends as env-shared-text (exit 2) before it claims a
  ticket. The two translation-plan reviewers load their shared checks from the new
  design-toolkit skill translation-plan-review.
  Migration: none.
- **feat(review-toolkit): shakedown can test migrations on a throwaway database container** (#1649)
  a shakedown run can start its own Postgres, MySQL or MariaDB
  container and apply the repo's SQL migrations to it, in a repo whose tests
  start such a container. The hooks allow this only through one fixed
  command, after the yes to the test plan.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit): a review reads a sibling repo at the branch that qa-context.md names** (#1650)
  the `Sibling repos:` line of qa-context.md can name a branch after a
  repo, as in `acme/api (branch: develop), acme/web`. The code reviews and
  frame-compare read that sibling at that branch. A sibling with no named
  branch is read at its default branch, as before. When the named branch cannot
  be read, the review reads the default branch and says so. A quote from a
  sibling now names the branch beside the sha.
  Migration: none.
- **feat(review-toolkit): shakedown stops early on a PR with nothing to run, and a read-only agent reads the code** (#1652)
  shakedown stops right after it finds a PR that changes only comments,
  types, docs or tests, and stops before the plan when the PR's server is down or
  the hooks refuse a preflight check. A prompt with "without the server" still
  runs what a boot can run. A new agent with only read tools reads the code for
  the test plan, so a run asks one more permission question. "Findings for later
  tickets" is one line in the PR comment, and the chat report keeps the details.
  Migration: none.
  the stop for a down server applies only when the PR's repo has a
  server to start. A worker-only repo goes on with its in-process boot scenarios.
  Migration: none.
  shakedown on a ticket key stops early when each of its repos that
  has a server to start has that server down, also when another of its repos
  has no server.
  Migration: none.
  shakedown no longer reads an empty diff for a PR that is too large
  for gh pr diff when the clone lacks the base or the head commit.
  Migration: none.
- **feat(dev-pipeline)!: the lane reaches Jira and Figma under any MCP server name** (#1653)
  the lane reaches Jira and Figma under any MCP server name. Three
  things change. The lane allows no Jira write, also with `tracker.writes` true.
  Only the listed read tools of a Jira or a Figma server are allowed, not the
  whole server. A jira run ends with `env-jira-access` when no connected server
  offers `getJiraIssue`.
  Migration: to keep a write or another tool, add `mcp__<server>__<tool>` to
  `permissions.allow` in the Claude Code settings, and leave `tracker.writes`
  true for a write. Sign in with `/mcp` before a jira run.
- **feat(review-toolkit,intake-toolkit): code review and intake reach Jira under any MCP server name** (#1654)
  code review, the scope-completeness reviewer and intake read Jira
  through an Atlassian MCP server with any name. A new review-toolkit hook
  limits the scope-completeness reviewer to its read tools and three Jira
  reads. It lets every other caller through.
  Migration: none.
- **chore(review-toolkit,design-toolkit,intake-toolkit): shipped agents no longer set permissionMode, which Claude Code ignores** (#1656)

### `second-shift` 14.11.0 → 14.12.0

- **feat(dev-pipeline)!: the lane writes as the operator, and tracker.bot is gone** (#1618)
  the lane writes its claim, commits, comments and statuses as the
  operator. The config key tracker.bot and the terminal slug env-bot are gone.
  Migration: delete the tracker.bot block from the config and from the local
  file, and re-launch an in-progress run with --resume. See
  docs/migrations/v2-to-v3.md.
  a run whose gh login is a GitHub App token is refused before the
  claim (env-tracker-unreadable), and a re-onboard no longer asks to restore a
  dropped tracker.bot.
  Migration: log gh in as a user.
- **refactor(dev-pipeline)!: the bot tools are gone, and intake and design-faithful write as the operator** (#1621)
  dev-pipeline no longer ships gh-bot.sh, bot-commit.sh,
  install-gh-bot.sh and claim-issue.sh. Intake writes to the tracker, and
  design-faithful commits, as the operator.
  Migration: use plain gh, or plain git commit, where a script or a permission
  rule calls one of the four. The commit hooks now see the commits of
  design-faithful, so a red type-check denies them. See the tracker.bot section
  of docs/migrations/v2-to-v3.md.
- **docs(second-shift): the plugin directory is no longer described as an install route** (#1622)
- **feat(dev-pipeline)!: audit-toolkit, the run limits and paths.runtimeData are gone** (#1629)
  audit-toolkit is retired, and the config keys `run` and
  `paths.runtimeData` are gone. Set a run's limits with `--max-rounds` or the
  `RUN_*` variables. Close-out no longer keeps a worktree for ignored data.
  Migration: follow docs/migrations/v2-to-v3.md: delete both keys, move data that
  must survive a run out of the worktree, and uninstall audit-toolkit.
- **fix(second-shift): the copied session-start check says that audit-toolkit is retired** (#1633)
  the session-start check, .claude/tools/second-shift-doctor.sh, no
  longer asks for audit-toolkit. It says to delete its line from the lockfile.
  Migration: re-run /second-shift:onboard to get the new copy of the script, or
  delete the audit-toolkit line from .claude/second-shift.lock.json.
- **test(dev-pipeline,intake-toolkit,review-toolkit,second-shift): 17 selftests carry no ticket ids in labels and comments** (#1635)
- **fix(review-toolkit): a shakedown with no yes to its test plan ends without a question** (#1644)
  a shakedown whose test plan never got a yes ends by itself, so its
  hooks no longer block or question later work in the session. After a yes,
  the operator still answers "Is the test run over?".
  Migration: none.
- **refactor(dev-pipeline,design-toolkit): instructions used twice in a plugin have one source** (#1648)
  the build and review prompts of a run take their shared text from the
  installed build and review skills. A run whose copy of these skills has a
  missing or damaged block ends as env-shared-text (exit 2) before it claims a
  ticket. The two translation-plan reviewers load their shared checks from the new
  design-toolkit skill translation-plan-review.
  Migration: none.
- **feat(review-toolkit,intake-toolkit): code review and intake reach Jira under any MCP server name** (#1654)
  code review, the scope-completeness reviewer and intake read Jira
  through an Atlassian MCP server with any name. A new review-toolkit hook
  limits the scope-completeness reviewer to its read tools and three Jira
  reads. It lets every other caller through.
  Migration: none.

### `audit-toolkit` removed

- **feat(dev-pipeline)!: audit-toolkit, the run limits and paths.runtimeData are gone** (#1629)
  audit-toolkit is retired, and the config keys `run` and
  `paths.runtimeData` are gone. Set a run's limits with `--max-rounds` or the
  `RUN_*` variables. Close-out no longer keeps a worktree for ignored data.
  Migration: follow docs/migrations/v2-to-v3.md: delete both keys, move data that
  must survive a run out of the worktree, and uninstall audit-toolkit.

## v19.17.0

### `audit-toolkit` 7.0.1 → 7.0.2

- **fix(audit-toolkit,second-shift): the audit hook keeps its ledger out of git** (#1600)
  the audit hook writes `.claude/audit/.gitignore`, so git ignores
  the ledger in a repo with no rule of its own, also when the directory
  already exists. The consent note and the privacy page now say that the
  ledger records the first line of each Bash command, up to 200 characters,
  and a credential typed there.
  Migration: the ignore comes with the plugin update. An existing
  `.claude/SECOND-SHIFT.md` keeps its old text until you run onboard again,
  which rewrites it. A ledger that was committed earlier stays tracked:
  run `git rm -r --cached .claude/audit`.

### `design-toolkit` 9.5.0 → 9.5.1

- **fix(design-toolkit): the faithful skills write a Decision Ledger in the translation plan** (#1588)
  figma-faithful and design-faithful now write a Decision Ledger
  section in the translation plan, so the plan reviewers no longer block a
  plan for a missing ledger. On a block verdict, both skills fix what each
  Blocker names. The figma-iterate plan carries no ledger.
  Migration: none.
  the figma-faithful and design-faithful translation plans carry a
  ledger row for every spec Open Question they rely on, also when the code
  settles it.
  Migration: none.
- **fix(design-toolkit): the handoff sanitizer leaves no active content and every ci job states its token permissions** (#1606)
  the design handoff sanitizer now removes nested script tags and
  handlers, script end tags with extra text, handlers after a quote or a slash,
  and `vbscript:` URLs. Text in the form of a handler inside an attribute value,
  such as `title="once=1"`, is removed too.
  Migration: none.

### `dev-pipeline` 19.10.0 → 19.11.0

- **fix(dev-pipeline): the review blocks a pause-and-ask region that the build settles in any row or in the code** (#1571)
  a lane review files one blocker for each pause-and-ask region whose
  question the build settled without the requester's answer: in an added or
  edited record row, in the code, or by changing the parked row. A region whose
  condition did not occur gets none. The build prompt has the same rule, and
  the PR body lists each region that is still to decide. The stop message of a
  paused run says to add a user-answered row when no deferred row cites the
  region, and names the Kind cell and the options bullet the record lint needs.
  Migration: none.
- **feat(dev-pipeline): the join adds back a pass-1 finding the review verdict leaves out** (#1569)
  a pass-1 finding that a review leaves out of its verdict without
  saying so now comes back as an open `[pass-1]` finding, and an approve
  becomes a needs-work. A verdict marks each open pass-1 finding with
  `[pass-1 <id>]` and names each other one by its id in `## Notes`.
  Migration: a direct call of `verdict-join.sh` in the verdict format must
  pass `--pass1 <file>`; without it the join exits 2.
  `verdict-join.sh` exits 2 when the `--pass1` draft is empty or has
  no `## Findings` line, so a failed pass 1 never joins as a clean one.
  Migration: none.
- **feat(dev-pipeline): the review input lists JVM build files and @Ignore** (#1574)
  the review input lists an edit to a Maven, Gradle or Checkstyle
  file under "CI or check configuration edited", and an added `@Ignore`
  annotation under "Added skips / forced-green lines". Both stay advisory.
  Migration: none.
- **feat(dev-pipeline): the fails-without-the-change check judges JUnit tests by method** (#1575)
  `testRunners` takes a new format, `junit-xml`, for JUnit through
  Maven. The command selects tests with `-Dtest={classes}`, and a plan names
  a test as `FooTest.java::method`, or with `Inner > method` in backticks
  for a `@Nested` class. config-lint names each required flag that is
  missing. Gradle and Kotlin stay on `exit`.
  Migration: none.
- **feat(dev-pipeline): the junit-xml runner format judges Gradle tests** (#1576)
  a testRunners entry with format junit-xml can run Gradle:
  ./gradlew test --rerun {classes} --continue. The scheduler reads
  build/test-results/test in each module, and the plan names a test with a
  display name by that text. Maven entries behave as before.
  Migration: none.
- **test(dev-pipeline): the server suites choose a base port that is free** (#1582)
- **fix(dev-pipeline,second-shift): a check whose path holds a space keeps its whole path in the grant** (#1587)
  a check that starts with a path holding a space, such as
  "my api/gradlew" -p "my api" test, is granted by its whole path. Onboard
  drafts a directory name that needs quoting in double quotes, not with
  backslashes, unless it holds $, a backquote, ", \ or a control character.
  Migration: none.
- **fix(dev-pipeline,second-shift): the type-check commit gate judges every change in the tree** (#1589)
  the type-check gate on `git commit` now checks every change in the
  working tree that git does not ignore, staged or not, and its deny also blocks
  the commit when the type-check prints errors. A commit of docs only is denied
  when unrelated changes in the tree break the type-check. The hook description
  and the consent inventory state that a type-check over 120 seconds does not
  block the commit.
  Migration: none.
- **fix(dev-pipeline,review-toolkit,second-shift): the commit gates judge the checkout where the session works** (#1594)
  the reviewer-reference, model-tier and type-check commit gates judge
  the checkout that holds the session's working directory, a linked worktree
  included. A worktree with no config of its own uses the main checkout's
  config. The type-check runs at the root of the checkout. A type-check that
  cannot run, because the tool or the dependencies are not installed, no longer
  denies the commit: a message says that it did not run.
  Migration: none.
- **feat(dev-pipeline): cap the fails-without-the-change check and run it in CI mode** (#1595)
  all calls of one fails-without-the-change check now share a cap,
  run.laneTimeoutSeconds (default 1800). Past it no further call starts, and
  each test that did not run is red and goes to the next build. Every call
  runs with CI=1, so vitest and jest no longer write a missing snapshot
  there. Tagged and testSupport paths are read literally. run.sh notices the
  end of a short session sooner.
  Migration: a repo with snapshots lists its .snap files in
  commands.<id>.testSupport. A test runner that must not see CI=1 starts its
  command with `env -u CI`.
- **fix(dev-pipeline): under jira a run refuses a ticket that a build handoff still holds** (#1599)
  under jira, a ticket handed to /dev-pipeline:build now stops a later
  /dev-pipeline:run in the same checkout with claimed-elsewhere, until --resume
  gives the ticket back to the lane. Another clone or machine does not see the
  hold. github is unchanged.
  Migration: none.
- **fix: the no-archeology lint reads plugin markdown, the schema and workflow templates** (#1601)
- **fix(dev-pipeline): the lane review treats an expired calibration claim as absent** (#1604)
  the lane review ignores a calibration claim in `review-context.md`
  that is past its `reverify-by` date, or that has no date in the form
  YYYY-MM-DD. A finding that such a claim used to lower or drop now stays.
  Migration: renew the `reverify-by` date of each claim that still holds, and
  add a date to each claim that has none.
- **fix(second-shift,dev-pipeline): checks report only what they established** (#1614)
  the config grill reads a root script call in every part of an `&&`
  chain. It reports a call that can run something else, and a lane command that
  runs in another directory, as a note and not as a missing script. The review
  recognizes a PR of the handoff path under every tracker, by the missing run
  block. Its list of changed expectations no longer mixes test files whose path
  holds glob characters.
  Migration: none.
  the config grill reports a missing script again when only a later
  program in the command has an option, as in `npm run lint | tee -a log`.
  Migration: none.

### `intake-toolkit` 8.14.1 → 8.15.0

- **feat(dev-pipeline): the fails-without-the-change check judges JUnit tests by method** (#1575)
  `testRunners` takes a new format, `junit-xml`, for JUnit through
  Maven. The command selects tests with `-Dtest={classes}`, and a plan names
  a test as `FooTest.java::method`, or with `Inner > method` in backticks
  for a `@Nested` class. config-lint names each required flag that is
  missing. Gradle and Kotlin stay on `exit`.
  Migration: none.
- **fix(intake-toolkit): the plan gate says when it cannot tie a plan to the session** (#1592)
  where `find` has no `-newermB` (GNU find on Linux), the ExitPlanMode
  plan gate no longer searches the plans directory by modification time. It
  warns that the plan cannot be tied to the session, and allows.
  Migration: none.
- **fix(intake-toolkit,review-toolkit): intake reads the session's current checkout** (#1598)
  intake no longer describes a pinned base-branch worktree. Its
  agents read the session's current checkout, with its branch and its
  uncommitted changes. The intake workflows ignore a `readRoot` argument.
  Migration: none.
- **fix: the no-archeology lint reads plugin markdown, the schema and workflow templates** (#1601)
- **feat(intake-toolkit,review-toolkit): test exemptions cite a decision, and review severity and toolkit rules agree** (#1609)
  intake writes receipts at v7. The receipt lint refuses an `exempt`,
  `holds` or `unchecked` line that cites no `D-n` row of Kind `intent`. An
  unattended intake may exempt a docs-only criterion, and lists it in its
  report. A design handoff takes the rough-input route when design-toolkit is
  not installed.
  Migration: none. Receipts below v7 lint as before.
  review-lead and performance-reviewer report N+1 access, a missing
  index, an unbounded result set or O(n²) work as Critical only when it hurts
  at today's data size, otherwise as a Warning. A missing test for new public
  behavior, background work or a correctness-bearing computation stays
  Critical.
  Migration: none.
  a v7 receipt's exempt, holds or unchecked line needs a reason
  beside its citation. A review keeps a missing test Critical for changed
  shared code, background work and correctness-bearing computation, and for
  a unit that is only partly tested.
  Migration: none.
  a review reports a cost risk that the decision record names even
  when nothing fails today. The implementability probe asks the operator about
  a test exemption of behavior whose cited row decides something else.
  Migration: none.
  intake tells the operator to settle an open question about a test
  exemption in the receipt before the launch.
  Migration: none.

### `review-toolkit` 12.16.0 → 12.17.0

- **fix(review-toolkit): the replay kit checks its out dir before it reads the arms** (#1567)
- **fix(review-toolkit): cap naming, dead code and long signatures at Warning** (#1590)
  unclear naming, dead code and long function signatures are now
  Warnings at most in review-lead and maintainability-reviewer, unless the
  repo's own review rules make them Critical. For every reviewer that loads
  reviewer-baseline, a rule that names no severity is Critical only when the
  violation has a concrete failure, exploit or breach today. An unlabeled
  convention rule, such as the id strategy in db-reviewer, drops to Warning
  when nothing fails today. A repo-local reviewer with unlabeled rules is
  affected the same way.
  Migration: label a repo-local rule Critical if a violation must stay
  Critical without a failure today.
- **fix(dev-pipeline,review-toolkit,second-shift): the commit gates judge the checkout where the session works** (#1594)
  the reviewer-reference, model-tier and type-check commit gates judge
  the checkout that holds the session's working directory, a linked worktree
  included. A worktree with no config of its own uses the main checkout's
  config. The type-check runs at the root of the checkout. A type-check that
  cannot run, because the tool or the dependencies are not installed, no longer
  denies the commit: a message says that it did not run.
  Migration: none.
- **fix(intake-toolkit,review-toolkit): intake reads the session's current checkout** (#1598)
  intake no longer describes a pinned base-branch worktree. Its
  agents read the session's current checkout, with its branch and its
  uncommitted changes. The intake workflows ignore a `readRoot` argument.
  Migration: none.
- **feat(review-toolkit): review-lead judges the code before it reads the plan** (#1596)
  review-lead runs its lead pass before it reads the decision
  record, a plan or an OpenSpec change. It compares each new prop, component,
  exported name and layout with the closest existing one, checks the comments
  that the diff can make false, and no longer lets the PR's own record or plan
  excuse a name, a structure, a layout or a comment. The new findings are
  notes, and a note makes the verdict needs-work.
  Migration: none.
  when no security-reviewer is dispatched, review-lead checks the
  plan files that a PR adds for committed secrets after its lead pass.
  Migration: none.
- **fix: the no-archeology lint reads plugin markdown, the schema and workflow templates** (#1601)
- **feat(review-toolkit): the replay kit runs review-lead as an arm** (#1597)
  the review replay kit runs `/review-toolkit:review-lead` as the built-in arm
  `review-lead`, at this checkout or at the `--lane-at` commit. A run that skips the blind
  review, the join or the format check is `incomplete` and is not graded. Every
  `spawn: claude` arm now gets the case's installs, sibling repos and a local `gh`. Cases
  can carry the tags `naming`, `layout` and `comment`. The reach check reads a Workflow's
  agents too, and no longer voids a run for text that only names a URL or for a shell
  search pattern.
  Migration: `compare` refuses to mix a `spawn: claude` arm's runs from before this change
  with new ones. Run that arm again in the older out. Rename an arm file named
  `review-lead.md`.
  the replay kit voids a run for a network command or an outside path
  in a Monitor call, and no longer for a search pattern such as `//`.
  Migration: none.
  the replay kit voids a run that reads outside the replay through a
  glob, a brace list or a variable, such as `ls /*`.
  Migration: none.
- **feat(intake-toolkit,review-toolkit): test exemptions cite a decision, and review severity and toolkit rules agree** (#1609)
  intake writes receipts at v7. The receipt lint refuses an `exempt`,
  `holds` or `unchecked` line that cites no `D-n` row of Kind `intent`. An
  unattended intake may exempt a docs-only criterion, and lists it in its
  report. A design handoff takes the rough-input route when design-toolkit is
  not installed.
  Migration: none. Receipts below v7 lint as before.
  review-lead and performance-reviewer report N+1 access, a missing
  index, an unbounded result set or O(n²) work as Critical only when it hurts
  at today's data size, otherwise as a Warning. A missing test for new public
  behavior, background work or a correctness-bearing computation stays
  Critical.
  Migration: none.
  a v7 receipt's exempt, holds or unchecked line needs a reason
  beside its citation. A review keeps a missing test Critical for changed
  shared code, background work and correctness-bearing computation, and for
  a unit that is only partly tested.
  Migration: none.
  a review reports a cost risk that the decision record names even
  when nothing fails today. The implementability probe asks the operator about
  a test exemption of behavior whose cited row decides something else.
  Migration: none.
  intake tells the operator to settle an open question about a test
  exemption in the receipt before the launch.
  Migration: none.

### `second-shift` 14.10.1 → 14.11.0

- **feat(second-shift): onboard drafts the checks of a frontend in a subdirectory** (#1572)
  onboard reads the package.json of each immediate subdirectory when
  the root one gives it nothing. It drafts their scripts through npm --prefix,
  yarn --cwd or pnpm -C, after the Maven or Gradle command, and lists each
  directory as a js entry in the detected stacks.
  Migration: none.
  onboard escapes a directory name that needs shell quoting in the
  Maven and Gradle commands it drafts, as it does for npm, yarn and pnpm.
  Migration: none.
- **feat(second-shift): the config grill proposes test runners for JVM builds and subdirectory frontends** (#1577)
  onboard drafts a testRunners entry for each Maven or Gradle
  build with Java tests and for each vitest or jest frontend in a
  subdirectory, and doctor names the ones that are missing. A configured
  test command that joins several commands no longer gets the runner's
  flags appended.
  Migration: none.
  the config grill holds back its test runner entries when a jest
  package below a root vitest, or a JVM source set such as integrationTest, has
  tests that no proposed entry matches.
  Migration: none.
  the config grill holds back its test runner entries when a package has
  tests that its runner's default file pattern does not match, such as
  test/foo_test.ts.
  Migration: none.
- **feat(second-shift): the config grill checks the scripts a command calls in a subdirectory** (#1583)
  the config grill, in onboard and doctor, warns when a configured
  command calls a watch-mode or missing script in a subdirectory through
  `npm --prefix`, `yarn --cwd` or `pnpm -C`, also as one part of a command
  joined with `&&`. The findings for root scripts do not change.
  Migration: none.
- **fix(dev-pipeline,second-shift): a check whose path holds a space keeps its whole path in the grant** (#1587)
  a check that starts with a path holding a space, such as
  "my api/gradlew" -p "my api" test, is granted by its whole path. Onboard
  drafts a directory name that needs quoting in double quotes, not with
  backslashes, unless it holds $, a backquote, ", \ or a control character.
  Migration: none.
- **fix(dev-pipeline,second-shift): the type-check commit gate judges every change in the tree** (#1589)
  the type-check gate on `git commit` now checks every change in the
  working tree that git does not ignore, staged or not, and its deny also blocks
  the commit when the type-check prints errors. A commit of docs only is denied
  when unrelated changes in the tree break the type-check. The hook description
  and the consent inventory state that a type-check over 120 seconds does not
  block the commit.
  Migration: none.
- **fix(dev-pipeline,review-toolkit,second-shift): the commit gates judge the checkout where the session works** (#1594)
  the reviewer-reference, model-tier and type-check commit gates judge
  the checkout that holds the session's working directory, a linked worktree
  included. A worktree with no config of its own uses the main checkout's
  config. The type-check runs at the root of the checkout. A type-check that
  cannot run, because the tool or the dependencies are not installed, no longer
  denies the commit: a message says that it did not run.
  Migration: none.
- **feat(second-shift): onboarding drafts the Yarn or pnpm version that a subdirectory pins** (#1593)
  onboarding drafts `corepack <pin> …` for a yarn or pnpm subdirectory that pins an exact
  version in `packageManager`, so its checks run under that version from the repo root. Each machine
  that runs them needs Corepack. The config grill, in onboard and in doctor, warns when a configured
  `corepack` command names another version than the directory pins.
  Migration: none.
  onboarding names a yarn or pnpm version that a subdirectory
  pins beside an npm lockfile, and says why the pin is not used.
  Migration: none.
- **fix(audit-toolkit,second-shift): the audit hook keeps its ledger out of git** (#1600)
  the audit hook writes `.claude/audit/.gitignore`, so git ignores
  the ledger in a repo with no rule of its own, also when the directory
  already exists. The consent note and the privacy page now say that the
  ledger records the first line of each Bash command, up to 200 characters,
  and a credential typed there.
  Migration: the ignore comes with the plugin update. An existing
  `.claude/SECOND-SHIFT.md` keeps its old text until you run onboard again,
  which rewrites it. A ledger that was committed earlier stays tracked:
  run `git rm -r --cached .claude/audit`.
- **fix: the no-archeology lint reads plugin markdown, the schema and workflow templates** (#1601)
- **feat(second-shift): doctor reports the auto-update state and installs older than the newest release** (#1602)
  in a repo that follows `stable`, /second-shift:doctor reports
  whether marketplace auto-update is on for this machine, and warns about
  each installed plugin older than the newest release with the commands that
  update it. Doctor reads the user settings under CLAUDE_CONFIG_DIR when it
  is set. A pinned repo sees no new lines.
  Migration: none.
- **feat(second-shift): onboard's CONTRIBUTING snippet carries a message a new teammate pastes** (#1605)
  the CONTRIBUTING snippet that `/second-shift:onboard` prints now
  holds one message that a new teammate pastes into Claude Code to install the
  repo's plugins.
  Migration: none. To get the message in a repo that is already onboarded,
  re-run onboard and replace the `## second-shift toolkit` section.
- **fix(second-shift,dev-pipeline): checks report only what they established** (#1614)
  the config grill reads a root script call in every part of an `&&`
  chain. It reports a call that can run something else, and a lane command that
  runs in another directory, as a note and not as a missing script. The review
  recognizes a PR of the handoff path under every tracker, by the missing run
  block. Its list of changed expectations no longer mixes test files whose path
  holds glob characters.
  Migration: none.
  the config grill reports a missing script again when only a later
  program in the command has an option, as in `npm run lint | tee -a log`.
  Migration: none.

## v19.16.0

### `review-toolkit` 12.15.0 → 12.16.0

- **feat(review-toolkit): review-lead checks OpenSpec PRs and finds the ticket key on the PR** (#1557)
  review-lead reads an OpenSpec change (`openspec/changes/<slug>/`,
  archive excluded) as the plan, after the ticket's acceptance criteria; the
  ticket wins where they disagree. With no ticket in the invocation it takes
  the key from the PR body (with its link verb), then the title, then the
  branch name. Every PR with no ticket now reports
  `completeness: not checked, no ticket is referenced` on its `Not reviewed:`
  line, a PR with no decision record included.
  Migration: none.
  review-lead no longer reads a stray number or key-shaped word
  in a PR title or branch name (`fix/v2-cleanup`, `UTF-8`) as the ticket.
  Migration: none.
  review-lead reads a ticket key from the head branch only when the
  branch follows the configured tracker.branchPrefix; with no prefix
  configured, the branch carries no key.
  Migration: none.
  review-lead no longer reads an issue URL or `owner/repo#N` that
  points at another repository as the PR's ticket key, so a workaround link
  no longer grades or blocks on an unrelated issue.
  Migration: none.
- **feat(review-toolkit): review arms are files, and one registered read at the end judges the changes** (#1566)
  the review replay kit reads an arm from a file with a header (spawn, allow,
  plugin-dir, upstream), refuses a plugin checkout that is not at its pinned sha, and
  ships a /code-review arm. `run --lane-at <sha>` replays the lane of an older commit.
  score and compare report the key items a review's judge step removed. compare takes an
  arm pair, refuses batches of different effort or reviewer model, prints SEAT for a
  tagged gain with no loss, and appends an anonymized row to changelog.md.
  Migration: run score again on an out scored earlier before comparing it, and set
  REPLAY_EFFORT or effortLevel before a run.

### `second-shift` 14.10.0 → 14.10.1

- **fix(second-shift): the consent template fits the canary without hand edits** (#1559)
  the onboard consent doc describes the unclaim workflow as any
  workflow under .github/workflows/ that runs second-shift-unclaim.sh.
  Migration: none.
- **fix(second-shift): pin the unclaim workflow's checkout to a commit SHA** (#1562)
  the unclaim workflow onboard writes pins actions/checkout to a
  commit SHA (v7.0.1), so repos that require SHA-pinned actions need no hand
  edit after onboarding.
  Migration: none; re-run /second-shift:onboard to refresh an existing copy.
- **fix(second-shift): onboard formats the files it writes** (#1563)
  onboard runs the repo's formatter in write mode on the files it
  wrote, then the format check, so the onboarding PR passes a format-checked
  CI without a hand fix.
  Migration: none.

## v19.15.0

### `dev-pipeline` 19.9.0 → 19.10.0

- **feat(dev-pipeline,review-toolkit): the review reads installed dependency source and sibling checkouts** (#1550)
  the lane review, /dev-pipeline:review and review-lead now read
  a dependency's installed source (node_modules at the head) or a sibling
  repo's default branch when the diff calls into it, drop a starting
  finding the source refutes with the installed path:line cited, and list
  what they could not read on one `Not read:` Notes line.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): each dropped review finding quotes its evidence** (#1552)
  a review that drops a blind or pass-1 finding now quotes the
  code line or the command output that disproves it, copied exactly, in
  the `- dropped:` line. A drop with no quote does not happen, and the
  finding stays. No checker enforces the quote.
  Migration: none.
- **feat(dev-pipeline,second-shift): the review's headless browser loads a stored login** (#1553)
  design.liveRender.storageState gives the lane review's
  headless browser a stored login: /dev-pipeline:run passes the file to
  the browser with --storage-state at each review spawn when it exists,
  and logs one line when it is missing; doctor warns when it is missing;
  onboard asks for it.
  Migration: none.

### `review-toolkit` 12.14.0 → 12.15.0

- **feat(dev-pipeline,review-toolkit): the review reads installed dependency source and sibling checkouts** (#1550)
  the lane review, /dev-pipeline:review and review-lead now read
  a dependency's installed source (node_modules at the head) or a sibling
  repo's default branch when the diff calls into it, drop a starting
  finding the source refutes with the installed path:line cited, and list
  what they could not read on one `Not read:` Notes line.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): each dropped review finding quotes its evidence** (#1552)
  a review that drops a blind or pass-1 finding now quotes the
  code line or the command output that disproves it, copied exactly, in
  the `- dropped:` line. A drop with no quote does not happen, and the
  finding stays. No checker enforces the quote.
  Migration: none.
- **feat(review-toolkit): the replay kit serves installed source and sibling repos, and tags cases** (#1556)
  the review-replay eval kit serves a case's installed dependencies
  and sibling repos to the lane arm, voids runs that read outside the replay
  by path, and scores and compares a tagged subset with a gain test.
  Migration: run score again before compare --tag on an older out.

### `second-shift` 14.9.0 → 14.10.0

- **feat(dev-pipeline,second-shift): the review's headless browser loads a stored login** (#1553)
  design.liveRender.storageState gives the lane review's
  headless browser a stored login: /dev-pipeline:run passes the file to
  the browser with --storage-state at each review spawn when it exists,
  and logs one line when it is missing; doctor warns when it is missing;
  onboard asks for it.
  Migration: none.
- **feat(second-shift): follow stable with auto-update, install at user scope** (#1555)
  onboard keeps an existing auto-updating marketplace entry (a moving
  tag such as stable, or no ref) instead of replacing it with a release pin,
  and doctor accepts that install.
  Migration: none.
  onboard recommends following the stable tag with auto-update, so
  releases reach teammates without upgrade PRs; a release pin stays available.
  Re-onboarding a pinned repo recommends the switch, and doctor warns on a pin.
  Migration: none required; re-run /second-shift:onboard to switch a pinned repo.
  second-shift installs at user scope. Onboard no longer commits an
  enabledPlugins list (a re-onboard removes it, keeping opt-outs) and prints
  `claude plugin install <plugin>@second-shift` per plugin; doctor warns on a
  committed list.
  Migration: re-run /second-shift:onboard, then install each plugin at user scope.

## v19.14.0

### `dev-pipeline` 19.8.0 → 19.9.0

- **feat(dev-pipeline): the lane review compares frames in a headless browser** (#1547)
  on a ticket with design frames, the figma family and started
  servers, the lane review loads design-toolkit:frame-compare and compares
  each screen through a pinned headless Playwright MCP browser
  (npx @playwright/mcp, isolated profile, the installed Google Chrome).
  A comparison that could not run is a "not reviewed: design fidelity"
  line in Notes.
  Migration: none. To give the review a page, declare the frontend dev
  server as a design.liveRender.servers entry (docs/live-render.md).

### `review-toolkit` 12.13.0 → 12.14.0

- **feat(dev-pipeline): the lane review compares frames in a headless browser** (#1547)
  on a ticket with design frames, the figma family and started
  servers, the lane review loads design-toolkit:frame-compare and compares
  each screen through a pinned headless Playwright MCP browser
  (npx @playwright/mcp, isolated profile, the installed Google Chrome).
  A comparison that could not run is a "not reviewed: design fidelity"
  line in Notes.
  Migration: none. To give the review a page, declare the frontend dev
  server as a design.liveRender.servers entry (docs/live-render.md).

## v19.13.0

### `dev-pipeline` 19.7.0 → 19.8.0

- **fix(dev-pipeline): the review join keeps every plain finding beside a lane finding or a lane dismissal** (#1539)
  the joined review no longer loses a plain-review blocker that sits
  beside a lane blocker (its text follows the lane finding) or a plain note that
  sits beside a lane dismissal (it is added and gates the verdict).
  Migration: none.
  a plain-review blocker beside a lane note now keeps its text under
  the [blind: blocker] note in the joined review.
  Migration: none.
  the joined review is never an approve while a plain-review blocker
  merged into a lane finding, and a plain blocker's text under a full lane note
  no longer runs into the note's Fix line.
  Migration: none.
- **feat(second-shift): onboarding detects Maven and Gradle builds and names a JVM build no check runs** (#1545)
  /second-shift:onboard detects Maven and Gradle builds (root or
  an immediate subdirectory, wrapper preferred) and drafts their test,
  typecheck, lint, format and build commands, joined with a root
  package.json's scripts by `&&`. Detection output gains `stacks`. The
  config grill, in onboard and doctor, warns when a repo tracks a JVM
  build that no configured check runs.
  Migration: none.
- **fix(dev-pipeline): a failed claim write names its cause, and --resume posts a missing claim marker** (#1544)
  env-claim-failed now says why the tracker write failed (the first
  line of its error output), and a --resume run posts the lane claim marker
  when it is missing, so the next plain launch re-enters the ticket. A --resume
  run that cannot read the ticket's comments stops as env-tracker-unreadable.
  Migration: none.

### `intake-toolkit` 8.14.0 → 8.14.1

- **fix(intake-toolkit): intake writes use plain gh when the bot is disabled** (#1541)
  on a repo whose config sets tracker.bot.enabled to false,
  intake's slice creation and its epic, escalation and sizing labels are
  written with plain gh instead of failing through the bot wrapper. A
  wrapper that fails for any other reason still fails.
  Migration: none.
- **fix(intake-toolkit,review-toolkit): Requirements passes the reviewers config to its spec-reviewer dispatch** (#1542)
  intake's Requirements stage passes the consumer's reviewers
  config when it dispatches spec-reviewer through intake-review.mjs, so a
  reviewers.modelOverrides or tierMap entry for spec-reviewer now applies there.
  Migration: none.
- **fix(intake-toolkit): the ledger lint refuses a decided surface that cites a pause-and-ask row** (#1538)
  ledger-lint now rejects a Surface Inventory row marked
  `decided (D-n)` when D-n is an open row parked under a `pause-and-ask`
  region; an open row under a `reversible-default-and-flag` region still
  counts as deciding the surface. Migration: a receipt with a decided surface
  waiting on a pause-and-ask question fails the lint; answer it and cite the
  answering row, or scope the surface out.

### `review-toolkit` 12.12.0 → 12.13.0

- **fix(review-toolkit): the review bench credits each comment to at most one known bug** (#1537)
  the code-review bench credits each review comment to at most one
  known bug, so a broad comment no longer scores several true positives.
  Rows recorded before this change read higher on tp, precision and recall.
  Migration: none.
- **fix(dev-pipeline): the review join keeps every plain finding beside a lane finding or a lane dismissal** (#1539)
  the joined review no longer loses a plain-review blocker that sits
  beside a lane blocker (its text follows the lane finding) or a plain note that
  sits beside a lane dismissal (it is added and gates the verdict).
  Migration: none.
  a plain-review blocker beside a lane note now keeps its text under
  the [blind: blocker] note in the joined review.
  Migration: none.
  the joined review is never an approve while a plain-review blocker
  merged into a lane finding, and a plain blocker's text under a full lane note
  no longer runs into the note's Fix line.
  Migration: none.
- **feat(review-toolkit): the replay kit's compare command decides whether a change lost** (#1518)
  the review-replay eval gains `compare`, a calibrated
  no-loss read of two scored batches, and `run` defaults to 8 runs.
  Migration: none.
  the review-replay eval's compare resamples whole reviews,
  reports and tests the share of runs graded, and refuses batches with
  nothing to compare. Migration: run score again on a batch scored
  before this change.
- **fix(intake-toolkit,review-toolkit): Requirements passes the reviewers config to its spec-reviewer dispatch** (#1542)
  intake's Requirements stage passes the consumer's reviewers
  config when it dispatches spec-reviewer through intake-review.mjs, so a
  reviewers.modelOverrides or tierMap entry for spec-reviewer now applies there.
  Migration: none.
- **fix(review-toolkit): a committed credential is a Critical security finding** (#1543)
  review-lead flags a diff that commits a live-looking
  credential in source or config as Critical, from the security reviewer
  and from the lead pass alike.
  Migration: none.
  the security reviewer and the lead pass rate a diff that only
  leaves a .env un-ignored, with no .env committed, as a Warning.
  Migration: none.

### `second-shift` 14.8.0 → 14.9.0

- **feat(second-shift): onboarding detects Maven and Gradle builds and names a JVM build no check runs** (#1545)
  /second-shift:onboard detects Maven and Gradle builds (root or
  an immediate subdirectory, wrapper preferred) and drafts their test,
  typecheck, lint, format and build commands, joined with a root
  package.json's scripts by `&&`. Detection output gains `stacks`. The
  config grill, in onboard and doctor, warns when a repo tracks a JVM
  build that no configured check runs.
  Migration: none.
- **fix(second-shift): a behind project-scope record is realigned with plugin update --scope project** (#1546)
  /second-shift:doctor and /second-shift:local-dev-refresh realign a behind
  project-scope record with `claude plugin update <plugin>@second-shift --scope project`
  instead of uninstall then install. /second-shift:local-dev-refresh now moves a
  project-scope record the project settings do not enable to user scope, matching
  /second-shift:doctor.
  Migration: none.

## v19.12.0

### `design-toolkit` 9.4.0 → 9.5.0

- **feat(design-toolkit,second-shift): frame-compare runs unattended through a headless browser** (#1526)
  frame-compare accepts facts from its caller, such as the PR head, the
  worktree, the started servers and a headless Playwright MCP browser. With them
  it compares Figma frames in a session that cannot ask. Without them it works
  as before.
  Migration: none.
- **feat(design-toolkit,dev-pipeline,review-toolkit): frame-compare's result labels need evidence, and its widths and overflow check are fixed** (#1529)
  frame-compare needs evidence before it holds a row back as follows
  default, follows prior art, accepted or brand theme, quotes the source of
  each width, and runs one overflow script at every width and at the tablet
  and desktop breakpoint edges. Review verdicts list held-back rows as
  `- held back: ` lines that the Notes word limit does not count.
  Migration: none.
  frame-compare's overflow script reports only the outermost
  element that passes a clipping ancestor on an axis; the elements under
  it are counted on that row, and its px is the largest of them.
  Migration: none.
  frame-compare no longer holds back a token-bound library
  default as `follows prior art` when comparable components share it.
  Migration: none.
  frame-compare's overflow check no longer reports a false layout
  defect for a fixed or absolute element that its wrapper does not clip.
  Migration: none.
  frame-compare's overflow script merges every element that
  passes one clipping container on one axis into a single row, which
  names the element with the largest overflow and counts the others.
  Migration: none.

### `dev-pipeline` 19.6.0 → 19.7.0

- **feat(design-toolkit,dev-pipeline,review-toolkit): frame-compare's result labels need evidence, and its widths and overflow check are fixed** (#1529)
  frame-compare needs evidence before it holds a row back as follows
  default, follows prior art, accepted or brand theme, quotes the source of
  each width, and runs one overflow script at every width and at the tablet
  and desktop breakpoint edges. Review verdicts list held-back rows as
  `- held back: ` lines that the Notes word limit does not count.
  Migration: none.
  frame-compare's overflow script reports only the outermost
  element that passes a clipping ancestor on an axis; the elements under
  it are counted on that row, and its px is the largest of them.
  Migration: none.
  frame-compare no longer holds back a token-bound library
  default as `follows prior art` when comparable components share it.
  Migration: none.
  frame-compare's overflow check no longer reports a false layout
  defect for a fixed or absolute element that its wrapper does not clip.
  Migration: none.
  frame-compare's overflow script merges every element that
  passes one clipping container on one axis into a single row, which
  names the element with the largest overflow and counts the others.
  Migration: none.

### `review-toolkit` 12.11.0 → 12.12.0

- **feat(design-toolkit,dev-pipeline,review-toolkit): frame-compare's result labels need evidence, and its widths and overflow check are fixed** (#1529)
  frame-compare needs evidence before it holds a row back as follows
  default, follows prior art, accepted or brand theme, quotes the source of
  each width, and runs one overflow script at every width and at the tablet
  and desktop breakpoint edges. Review verdicts list held-back rows as
  `- held back: ` lines that the Notes word limit does not count.
  Migration: none.
  frame-compare's overflow script reports only the outermost
  element that passes a clipping ancestor on an axis; the elements under
  it are counted on that row, and its px is the largest of them.
  Migration: none.
  frame-compare no longer holds back a token-bound library
  default as `follows prior art` when comparable components share it.
  Migration: none.
  frame-compare's overflow check no longer reports a false layout
  defect for a fixed or absolute element that its wrapper does not clip.
  Migration: none.
  frame-compare's overflow script merges every element that
  passes one clipping container on one axis into a single row, which
  names the element with the largest overflow and counts the others.
  Migration: none.

### `second-shift` 14.7.0 → 14.8.0

- **feat(design-toolkit,second-shift): frame-compare runs unattended through a headless browser** (#1526)
  frame-compare accepts facts from its caller, such as the PR head, the
  worktree, the started servers and a headless Playwright MCP browser. With them
  it compares Figma frames in a session that cannot ask. Without them it works
  as before.
  Migration: none.

## v19.11.0

### `design-toolkit` 9.3.0 → 9.4.0

- **feat(review-toolkit,dev-pipeline,design-toolkit): reviews compare the linked Figma frames and post the pictures inline** (#1520)
  post-pending-review.sh uploads the pictures that a finding names
  (--crops) and adds to a pending review that is already on the PR.
  Migration: none.
  review-lead and /dev-pipeline:review run the Figma frame comparison
  when the ticket or the PR links frames, and report each difference as a
  finding. After a yes, each finding on a changed line is an inline comment
  with a Figma picture and a page picture.
  Migration: none.
  the manual review offers its frame findings also without pictures,
  and the offer and the post say when nothing is added to a pending review.
  Migration: none.
- **feat(design-toolkit,review-toolkit): frame-compare writes its crops without screen capture and can post them to a pending review** (#1522)
  frame-compare no longer needs the macOS Screen Recording permission.
  After its report it asks where the crops go: a PR comment, your pending
  review, or nowhere. A difference that follows the UI library's default or your
  prior art stays in the chat report and is not posted, unless a comparable
  component, the ticket, the spec or the decision record sets the frame's value.
  Migration: none. The pending review needs a review-toolkit of the same release.

### `dev-pipeline` 19.5.0 → 19.6.0

- **feat(review-toolkit,dev-pipeline,design-toolkit): reviews compare the linked Figma frames and post the pictures inline** (#1520)
  post-pending-review.sh uploads the pictures that a finding names
  (--crops) and adds to a pending review that is already on the PR.
  Migration: none.
  review-lead and /dev-pipeline:review run the Figma frame comparison
  when the ticket or the PR links frames, and report each difference as a
  finding. After a yes, each finding on a changed line is an inline comment
  with a Figma picture and a page picture.
  Migration: none.
  the manual review offers its frame findings also without pictures,
  and the offer and the post say when nothing is added to a pending review.
  Migration: none.
- **fix(dev-pipeline): the pause-and-ask review rule covers a deleted or non-answered parked row** (#1506)
  a lane review that scores a pause-and-ask row departed or honored
  after the build deleted it, or turned it codebase-derived or ticket-sourced,
  no longer binds; the verdict check names the rule "pause-and-ask row not
  scored violated".
  Migration: none.
- **fix(dev-pipeline): the pass-2 review prompt names the head it is checked out at** (#1515)
  the lane's review session is told its worktree is already at the
  reviewed head, with the sha and a rev-parse to confirm it, instead of being
  asked to check the PR head out.
  Migration: none.
- **fix(dev-pipeline): the blind prompts say the harness saves the review, and the draft drops trailing prose** (#1516)
  blind and pass-1 review sessions no longer try to write their verdict file, and prose a
  session writes after its verdict is left out of the draft.
  Migration: none.
- **fix(dev-pipeline): a run killed while it records its server no longer leaves that server running** (#1523)
  a lane run killed while its render server is starting keeps that
  server's record, so the next launch stops the server instead of leaving it
  running.
  Migration: none.

### `review-toolkit` 12.10.0 → 12.11.0

- **feat(review-toolkit,dev-pipeline,design-toolkit): reviews compare the linked Figma frames and post the pictures inline** (#1520)
  post-pending-review.sh uploads the pictures that a finding names
  (--crops) and adds to a pending review that is already on the PR.
  Migration: none.
  review-lead and /dev-pipeline:review run the Figma frame comparison
  when the ticket or the PR links frames, and report each difference as a
  finding. After a yes, each finding on a changed line is an inline comment
  with a Figma picture and a page picture.
  Migration: none.
  the manual review offers its frame findings also without pictures,
  and the offer and the post say when nothing is added to a pending review.
  Migration: none.
- **feat(design-toolkit,review-toolkit): frame-compare writes its crops without screen capture and can post them to a pending review** (#1522)
  frame-compare no longer needs the macOS Screen Recording permission.
  After its report it asks where the crops go: a PR comment, your pending
  review, or nowhere. A difference that follows the UI library's default or your
  prior art stays in the chat report and is not posted, unless a comparable
  component, the ticket, the spec or the decision record sets the frame's value.
  Migration: none. The pending review needs a review-toolkit of the same release.

### `second-shift` 14.6.0 → 14.7.0

- **feat(review-toolkit,dev-pipeline,design-toolkit): reviews compare the linked Figma frames and post the pictures inline** (#1520)
  post-pending-review.sh uploads the pictures that a finding names
  (--crops) and adds to a pending review that is already on the PR.
  Migration: none.
  review-lead and /dev-pipeline:review run the Figma frame comparison
  when the ticket or the PR links frames, and report each difference as a
  finding. After a yes, each finding on a changed line is an inline comment
  with a Figma picture and a page picture.
  Migration: none.
  the manual review offers its frame findings also without pictures,
  and the offer and the post say when nothing is added to a pending review.
  Migration: none.

## v19.10.0

### `design-toolkit` 9.2.0 → 9.3.0

- **feat(design-toolkit): frame-compare posts its crop pairs to the PR after a yes** (#1504)
  frame-compare can post the expected-versus-actual crop pairs
  of its findings as a PR comment, under your own gh login, after you
  answer yes. It holds back a crop that shows a credential or a real
  person's data. The Differences table of its report gains a State column.
  Posting needs gh 2.99 or later and push access to the repo.
  Migration: none.

### `dev-pipeline` 19.4.0 → 19.5.0

- **feat(dev-pipeline,review-toolkit,intake-toolkit,second-shift): the lane review judges the blind findings and scores no record row** (#1499)
  the lane review judges the blind review's findings with pass
  1's and writes no Decision record rows section. A disproved finding is a
  `- dropped:` line that the join leaves out. A finding that disputes a
  decided behavior is a `- decided:` line. A row the build edited is a
  `- departed:` line. These three kinds of Notes line do not count toward the
  150-word limit. verdict-check.sh takes one argument: the verdict.
  review-lead judges its blind findings the same way. The intake docs name
  the lane review.
  Migration: an old verdict with a rows table now fails a --recheck, and a
  three-argument verdict-check.sh call is a usage error.
  a `- dropped:` or `- decided:` line names the blind finding it
  judged as `blind <id>`, and the join leaves out only that finding; an
  unjudged blind finding beside a judged site still joins and gates.
  Migration: none.
- **fix(dev-pipeline): the manual review names its ancestry check command** (#1514)
  /dev-pipeline:review tests the record baseline's ancestry with
  git rev-list instead of leaving the command open, and reports when the
  check cannot run.
  Migration: none.
- **fix(dev-pipeline,review-toolkit): the blind diff leaves out every path the blind tree leaves out** (#1517)
  the blind pass 1 and the plain review never see a decision
  record kept under .claude/, and no longer see the PR's .claude/,
  .mcp.json or CLAUDE.local.md changes, which their tree already hid.
  Migration: none.

### `intake-toolkit` 8.13.0 → 8.14.0

- **feat(dev-pipeline,review-toolkit,intake-toolkit,second-shift): the lane review judges the blind findings and scores no record row** (#1499)
  the lane review judges the blind review's findings with pass
  1's and writes no Decision record rows section. A disproved finding is a
  `- dropped:` line that the join leaves out. A finding that disputes a
  decided behavior is a `- decided:` line. A row the build edited is a
  `- departed:` line. These three kinds of Notes line do not count toward the
  150-word limit. verdict-check.sh takes one argument: the verdict.
  review-lead judges its blind findings the same way. The intake docs name
  the lane review.
  Migration: an old verdict with a rows table now fails a --recheck, and a
  three-argument verdict-check.sh call is a usage error.
  a `- dropped:` or `- decided:` line names the blind finding it
  judged as `blind <id>`, and the join leaves out only that finding; an
  unjudged blind finding beside a judged site still joins and gates.
  Migration: none.

### `review-toolkit` 12.9.0 → 12.10.0

- **fix(review-toolkit): shakedown unblocks a blocked scenario instead of skipping it** (#1496)
  shakedown finds environment blockers before its plan and proposes
  an allowed unblock instead of moving the scenario to "Not run live"; its
  result line counts every planned scenario, the unrun ones included.
  Migration: none.
- **feat(review-toolkit): shakedown reports what it left unchecked and stops writing after a move to another host** (#1497)
  a shakedown report now lists what the run did not cover and
  why, and states where each finding comes from. The run reads the PR's
  comments and text attachments as scenario leads, checks permission
  gates against the backend, checks Escape and focus in dialogs, makes
  no write after a navigation to a host the plan does not name, and
  reproduces a Fail once before it reports it.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,intake-toolkit,second-shift): the lane review judges the blind findings and scores no record row** (#1499)
  the lane review judges the blind review's findings with pass
  1's and writes no Decision record rows section. A disproved finding is a
  `- dropped:` line that the join leaves out. A finding that disputes a
  decided behavior is a `- decided:` line. A row the build edited is a
  `- departed:` line. These three kinds of Notes line do not count toward the
  150-word limit. verdict-check.sh takes one argument: the verdict.
  review-lead judges its blind findings the same way. The intake docs name
  the lane review.
  Migration: an old verdict with a rows table now fails a --recheck, and a
  three-argument verdict-check.sh call is a usage error.
  a `- dropped:` or `- decided:` line names the blind finding it
  judged as `blind <id>`, and the join leaves out only that finding; an
  unjudged blind finding beside a judged site still joins and gates.
  Migration: none.
- **fix(dev-pipeline,review-toolkit): the blind diff leaves out every path the blind tree leaves out** (#1517)
  the blind pass 1 and the plain review never see a decision
  record kept under .claude/, and no longer see the PR's .claude/,
  .mcp.json or CLAUDE.local.md changes, which their tree already hid.
  Migration: none.

### `second-shift` 14.5.0 → 14.6.0

- **feat(dev-pipeline,review-toolkit,intake-toolkit,second-shift): the lane review judges the blind findings and scores no record row** (#1499)
  the lane review judges the blind review's findings with pass
  1's and writes no Decision record rows section. A disproved finding is a
  `- dropped:` line that the join leaves out. A finding that disputes a
  decided behavior is a `- decided:` line. A row the build edited is a
  `- departed:` line. These three kinds of Notes line do not count toward the
  150-word limit. verdict-check.sh takes one argument: the verdict.
  review-lead judges its blind findings the same way. The intake docs name
  the lane review.
  Migration: an old verdict with a rows table now fails a --recheck, and a
  three-argument verdict-check.sh call is a usage error.
  a `- dropped:` or `- decided:` line names the blind finding it
  judged as `blind <id>`, and the join leaves out only that finding; an
  unjudged blind finding beside a judged site still joins and gates.
  Migration: none.

## v19.9.0

### `design-toolkit` 9.1.0 → 9.2.0

- **feat(design-toolkit,review-toolkit): a frame-compare skill compares Figma frames with the code and the running page** (#1468)
  design-toolkit adds /design-toolkit:frame-compare <PR or ticket>
  [frame URL ...] [start URL] [free text]. It reports readiness and the Figma
  seat, collects frame links from the ticket, PR and decision record, checks
  that the server serves the PR head, and compares each frame node with the
  code and the computed style on the page through Claude in Chrome. Crop pairs
  go to the session scratchpad; nothing is posted. Shakedown now confirms that
  a running server's code is the PR head, also when the server reloads on
  change, and stops when it cannot.
  Migration: none.
  frame-compare compares width-dependent values only at the
  frame's width and writes both crops of a pair to the scratchpad;
  shakedown's served-code check no longer stops a run it cannot probe.
  Migration: none.
  shakedown's served-code check now stops and names the restart
  when the server serves code other than the PR head, and goes on, noting
  it in preflight, when the session cannot make the check.
  Migration: none.
  frame-compare's page crops land on the element on a Retina
  display and below the browser's tab strip and toolbar.
  Migration: none.
  frame-compare reads at the frame's width when the window has
  a side panel or docked DevTools, and asks to close them before writing
  page crops instead of cropping beside the element.
  Migration: none.
  frame-compare reads the ticket of a PR input, keeps no page
  result when the checkout's head moves during a run, and lists a choice
  the PR body states as accepted instead of as a difference.
  Migration: none.
  shakedown's preflight is now the pr-preflight skill, which
  frame-compare loads too; the served-code check accepts a server running the
  PR head plus an approved local stub.
  Migration: none.
  frame-compare now masks credentials and honours a PR's own
  qa-context.md change during its preflight, and finds the decision record
  under a custom paths.plansDir.
  Migration: none.
  frame-compare's report names the preflight's findings and an
  unverified target, and a run whose input resolves to no single PR stops
  with a request for the PR instead of comparing from code.
  Migration: none.
  frame-compare reads the code side and the decision record at
  the PR head's commit in every mode, so a code-only comparison describes
  the PR even when the checkout is on another branch.
  Migration: none.
  frame-compare has a defined run without review-toolkit: it
  resolves the PR and reads at its head itself, or compares code-only.
  Migration: none.
  frame-compare writes a frame crop only when it shows the node,
  and its preflight without review-toolkit picks the same PR and files as
  the shared one.
  Migration: none.
- **feat(dev-pipeline,design-toolkit,intake-toolkit): a Design frames row names its frame by figma.com node URL** (#1482)
  a Design frames row's frame cell may hold the screen's
  figma.com node URL, so a lane build and review open each frame without
  asking. A bare id resolves against the one design file the ticket
  links. A review that cannot locate or open a frame posts
  `reason: frames-unlocatable`, and the run stops as env-not-ready.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit,intake-toolkit): grant the claude.ai Figma and Atlassian connectors** (#1481)
  a consumer whose only Figma or Jira access is a claude.ai
  connector can now read its frames and tickets in a lane run. The Figma
  connector's name, mcp__claude_ai_Figma, follows the connector naming rule
  and is unverified until a consumer run uses it.
  Migration: none.
- **feat(design-toolkit): frame-compare covers several widths, scroll, hover and focus** (#1487)
  /design-toolkit:frame-compare now compares each frame at a
  mobile, a tablet and a desktop width and at the frame's own width,
  scrolls each node into view, reads hover and focus, reports overflow and
  overlap as layout defects, and flags a control with no visible keyboard
  focus. Crop files are named by node, width and state.
  Migration: none.
  frame-compare reads the focus rendering with the pointer away
  from the control, applies the scroll-container exclusion per axis,
  compares each width with frames of the state it renders, scrolls each
  control into view, and names state crops per control.
  Migration: none.
  frame-compare no longer misses a focus ring drawn by a child or
  counts a color change on a 0 px border as one, lists a width the overlay
  could not lay out at as not compared, and maps Tailwind's breakpoints to
  tablet and desktop the same way in every run.
  Migration: none.
  frame-compare no longer double-counts an element drawn in two
  frames of one screen, waits for a focus ring that fades in on a
  pseudo-element, sees a border that thickens on focus, names no frame
  that does not exist in a fallback label, and writes no frame crop for a
  state that no frame draws.
  Migration: none.
  frame-compare no longer reports a missing focus ring when a
  parent, sibling or wrapper draws it, no longer reports a positioned
  dropdown as clipped by a static card, reads hover and focus on a page
  that refuses to be framed, and maps a MUI theme with custom breakpoint
  names to its own edges.
  Migration: none.
  frame-compare no longer reports a library's absolute layer (an
  outlined TextField's fieldset, a ripple span) as an overlap, no longer
  takes an ancestor's hover style for a focus ring, and pairs each width with
  the same frame of its class in every run, its own frame first.
  Migration: none.
  frame-compare names a page dialog or popover that covers the
  overlay instead of sending input to it, and reads a control's default
  rendering after its transitions settle, so an ancestor's hover fade no
  longer hides a missing focus ring.
  Migration: none.
  frame-compare finds a missing focus ring on a visually hidden
  input that a sibling draws, reaches focus when the browser starts in the
  background, reports two fields whose inputs spill into each other as an
  overlap, and no longer reports an avatar stack as one.
  Migration: none.
  frame-compare reaches hover on controls inside shadow roots and
  no longer reports a translated progress bar or a carousel's waiting
  slides as a layout defect.
  Migration: none.
  frame-compare no longer reports a row overlap for the content
  of an open absolute panel, and reports a layout overflow under a resting
  identity transform such as Tailwind v3's `transform` utility.
  Migration: none.
  frame-compare crops the visible part of a node larger than the
  viewport, no longer names a non-fixed element as covering a node, and
  reports a translated tooltip that its card clips.
  Migration: none.
  frame-compare's narrow-width crops no longer show the page
  below through a page with no background, and a line-clamped
  description is no longer reported as a layout overflow.
  Migration: none.
  frame-compare reads hover and focus and judges the
  `:focus-visible` rule at every rendered width, so a control shown only at
  a narrow width gets its accessibility finding, and a transform no longer
  hides an overflow on the axis it does not move.
  Migration: none.
  the frame comparison no longer raises an accessibility finding on a
  hidden helper input outside the tab order, and a repo with both MUI and
  Tailwind renders the tablet and desktop edges of the library its screen's
  layout uses.
  Migration: none.
  frame-compare presses Shift+Tab from the next control when no
  control comes before the one it focuses, so the first control of a page
  gets its focus judged, and it counts a screen's plain `@media` width
  queries next to MUI and Tailwind uses, so a MUI screen laid out in CSS
  renders the widths its layout switches at.
  Migration: none.
  frame-compare lists a disabled or non-focusable control as
  outside the tab order instead of a failed focus reach, counts any
  painted focus change (an underline or a text color) as a visible focus,
  and sets an overflow: hidden ancestor's scroll back after scrollIntoView,
  so a clipped card is read and cropped as the user sees it.
  Migration: none.
  frame-compare's focus rule no longer reads a pinging, pulsing
  or spinning animation as a focus change, its scroll restore keeps the
  scroll of a container's user-scrollable axis, and the offsets of
  overflow-hidden ancestors are set back after the focus step as well.
  Migration: none.
  frame-compare no longer reads a hover style on a control's
  ancestor, such as a `group-hover` row, as part of both focus renderings,
  so a control that only appears on focus is no longer a false
  accessibility finding.
  Migration: none.
  frame-compare converts an em or rem breakpoint edge to pixels at
  16 px each, and when the repo's edges or the fallback would put desktop at or
  below tablet, it sorts two edges or gives a lone edge to the class whose
  fallback it is nearer, so every rendered width keeps its class.
  Migration: none.
  frame-compare's overflow check reads the `translate`, `rotate`
  and `scale` properties as it reads `transform`: each value but `none`
  makes a containing block, and a scale or rotation excuses content that it
  carries past a clipping ancestor, so a `scale: 1.1` image zoom in its card
  is no longer a false layout defect.
  Migration: none.
  frame-compare reads hover and focus on menu items, listbox
  options, tree items and grid cells with a negative tabindex, and lists
  them as not compared when a state is not reached.
  Migration: none.
  frame-compare judges keyboard focus on a page that loads a
  cross-origin stylesheet, at a full-width render and when the page
  refuses to be framed, instead of reporting focus not reached.
  Migration: none.
  frame-compare no longer reads a node, a crop or the overflow
  check while a control it reached keeps the focus or the pointer.
  Migration: none.
  frame-compare compares a frame state that needs the focus or
  the pointer, such as an open suggestion list, instead of closing it
  before the node reads.
  Migration: none.
  frame-compare compares the hover and focus a frame draws on the
  links of a hover-opened menu or the options of a combobox's list, and names
  the closing state as the cause when a step closes that part.
  Migration: none.

### `dev-pipeline` 19.3.1 → 19.4.0

- **feat(dev-pipeline,second-shift): run.sh starts the servers a render needs and stops only what it started** (#1470)
  on a ticket with design frames, /dev-pipeline:run starts each
  design.liveRender.servers entry once per run, checks it still holds its
  port before the smoke and the review, and stops only the servers it
  started at every exit. doctor warns when an envFile is missing with no
  envTemplate; config-grill notes a readyProbe with no servers.
  Migration: none.
  a run killed while a started server is still coming up no
  longer orphans it; the next launch stops that server.
  Migration: none.
  onboard asks for the servers a render needs and drafts a
  design.liveRender.servers entry for each; config-grill's advice for a
  missing liveRender names the key.
  Migration: none.
  a run that starts servers ends env-worktree-diverged when the
  worktree is off the PR head before the smoke or a review; doctor reads
  a server's env files from the main checkout; config-lint refuses
  {envFile} in start without envFile.
  Migration: none.
  a design.liveRender.servers entry takes one fixed `port`
  (an integer) instead of a `ports` range; a port another process holds
  ends the run env-not-ready before the server starts.
  Migration: none — the key has not been released.
  run.sh no longer signals a server's process group id after that group
  has exited, and accepts a server port written as 3000.0.
  Migration: none.
- **feat(dev-pipeline): from round 3, a fix-line finding in a markdown file becomes a later-round note** (#1477)
  from round 3 of a lane launch, a new review finding in a
  markdown file that cites or names a line the last fix changed no longer
  gates; the verdict lists it as a later-round note naming that fix line and
  the round, so a prose-only PR can reach an approve.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): the plain-vs-lane line records v5 review telemetry** (#1483)
  the hidden plain-vs-lane line is v5 for review-lead, the lane
  and /dev-pipeline:review. It records the reviewed head and base, the
  start, report and join times, the mode, the change size, both releases,
  a prompt hash, the model ids, both verdicts, each session's usage with
  its four token kinds, the blind review's status, and one text-free row
  per finding with its category, pair distance and fate. A review-lead
  post carries the line without finding paths and lines. other-comments.sh
  and the line's other_comments count are removed.
  Migration: a script that reads the v4 keys of the line reads the v5 keys.
- **feat(dev-pipeline,design-toolkit,intake-toolkit): a Design frames row names its frame by figma.com node URL** (#1482)
  a Design frames row's frame cell may hold the screen's
  figma.com node URL, so a lane build and review open each frame without
  asking. A bare id resolves against the one design file the ticket
  links. A review that cannot locate or open a frame posts
  `reason: frames-unlocatable`, and the run stops as env-not-ready.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit,intake-toolkit): grant the claude.ai Figma and Atlassian connectors** (#1481)
  a consumer whose only Figma or Jira access is a claude.ai
  connector can now read its frames and tickets in a lane run. The Figma
  connector's name, mcp__claude_ai_Figma, follows the connector naming rule
  and is unverified until a consumer run uses it.
  Migration: none.
- **feat(dev-pipeline): a launch's first review starts from the verdict an earlier launch read** (#1484)
  a resumed or relaunched run.sh launch reviews its first round as
  a later review from the head the last verdict an earlier launch read
  reviewed, instead of a full review that re-raises accepted findings.
  Migration: none.

### `intake-toolkit` 8.12.0 → 8.13.0

- **test(intake-toolkit): an eval of the receipt's provenance labels** (#1373)
- **test(intake-toolkit): the implementability-probe eval runs under the plugin eval runner, with a no-plugin arm** (#1372)
- **feat(intake-toolkit): add an eval that measures how many code facts plan-interview finds** (#1370)
  intake-toolkit ships an operator-run eval, discovery-recall-eval,
  that measures how many of the code facts that change a ticket a
  plan-interview session finds before it asks its questions.
  Migration: none.
  the discovery-recall eval discards a run that reads the live
  clone's scheduler, CLAUDE.md or CHANGELOG.md, and its held-out recipe says
  which graders to rewrite for a consumer.
  Migration: none.
- **feat(dev-pipeline,design-toolkit,intake-toolkit): a Design frames row names its frame by figma.com node URL** (#1482)
  a Design frames row's frame cell may hold the screen's
  figma.com node URL, so a lane build and review open each frame without
  asking. A bare id resolves against the one design file the ticket
  links. A review that cannot locate or open a frame posts
  `reason: frames-unlocatable`, and the run stops as env-not-ready.
  Migration: none.
- **feat(dev-pipeline,review-toolkit,design-toolkit,intake-toolkit): grant the claude.ai Figma and Atlassian connectors** (#1481)
  a consumer whose only Figma or Jira access is a claude.ai
  connector can now read its frames and tickets in a lane run. The Figma
  connector's name, mcp__claude_ai_Figma, follows the connector naming rule
  and is unverified until a consumer run uses it.
  Migration: none.
- **fix(intake-toolkit): the bot-writes recipe picks the one dev-pipeline record that loads** (#1492)
  intake's bot writes (slice creation, epic, escalation and sizing
  labels) work on a machine with dev-pipeline installed in several projects;
  with no dev-pipeline record or wrapper, intake names the failed lookup and
  prints the skipped gh commands instead of failing silently.
  Migration: none.
  intake's bot-writes recipe treats a disabled local or project
  dev-pipeline record at the repo as an opt-out: it reports that no record
  loads instead of using a lower-scope install.
  Migration: none.

### `review-toolkit` 12.8.0 → 12.9.0

- **feat(review-toolkit): a posted review-lead review carries no run metadata and no paperwork findings** (#1469)
  a review-lead review posted on a PR no longer carries the
  verdict, reviewed, reason and reviewed-by lines, the lane vs blind line or
  the machine line; it opens with one "Reviewed by second-shift review-lead"
  line, and findings carry pillar tags. On a PR whose diff adds no decision
  record, review-lead raises no second-shift paperwork findings.
  Migration: none.
  review-lead asks a PR with no committed decision record for no
  deferral language or Post-merge checks section, and tags a cross-cutting
  finding with its dimension.
  Migration: none.
  on a PR with no committed decision record, an item the ticket
  itself calls out of scope or later no longer fails completeness, and a
  review with no referenced ticket says nothing about completeness.
  Migration: none.
  on a PR with no committed decision record, review-lead lists the
  ticket items the ticket itself leaves for later in one Summary line, and a
  Fix line that cites a requirement quotes its words instead of a row id.
  Migration: none.
  a review-lead review posted on a PR no longer shows the blind
  review's tooling error when that review could not run, and its design
  fidelity summary names the dimension instead of a reviewer.
  Migration: none.
- **feat(review-toolkit): a posted review-lead review keeps its hidden plain-vs-lane line** (#1475)
  a review-lead review posted with post-pending-review.sh keeps the
  hidden `<!-- plain-vs-lane: -->` line as its last line, less
  `other_comments.by_author`, so its telemetry stays on the PR. Visible run
  metadata stays out of the post.
  Migration: none.
- **feat(design-toolkit,review-toolkit): a frame-compare skill compares Figma frames with the code and the running page** (#1468)
  design-toolkit adds /design-toolkit:frame-compare <PR or ticket>
  [frame URL ...] [start URL] [free text]. It reports readiness and the Figma
  seat, collects frame links from the ticket, PR and decision record, checks
  that the server serves the PR head, and compares each frame node with the
  code and the computed style on the page through Claude in Chrome. Crop pairs
  go to the session scratchpad; nothing is posted. Shakedown now confirms that
  a running server's code is the PR head, also when the server reloads on
  change, and stops when it cannot.
  Migration: none.
  frame-compare compares width-dependent values only at the
  frame's width and writes both crops of a pair to the scratchpad;
  shakedown's served-code check no longer stops a run it cannot probe.
  Migration: none.
  shakedown's served-code check now stops and names the restart
  when the server serves code other than the PR head, and goes on, noting
  it in preflight, when the session cannot make the check.
  Migration: none.
  frame-compare's page crops land on the element on a Retina
  display and below the browser's tab strip and toolbar.
  Migration: none.
  frame-compare reads at the frame's width when the window has
  a side panel or docked DevTools, and asks to close them before writing
  page crops instead of cropping beside the element.
  Migration: none.
  frame-compare reads the ticket of a PR input, keeps no page
  result when the checkout's head moves during a run, and lists a choice
  the PR body states as accepted instead of as a difference.
  Migration: none.
  shakedown's preflight is now the pr-preflight skill, which
  frame-compare loads too; the served-code check accepts a server running the
  PR head plus an approved local stub.
  Migration: none.
  frame-compare now masks credentials and honours a PR's own
  qa-context.md change during its preflight, and finds the decision record
  under a custom paths.plansDir.
  Migration: none.
  frame-compare's report names the preflight's findings and an
  unverified target, and a run whose input resolves to no single PR stops
  with a request for the PR instead of comparing from code.
  Migration: none.
  frame-compare reads the code side and the decision record at
  the PR head's commit in every mode, so a code-only comparison describes
  the PR even when the checkout is on another branch.
  Migration: none.
  frame-compare has a defined run without review-toolkit: it
  resolves the PR and reads at its head itself, or compares code-only.
  Migration: none.
  frame-compare writes a frame crop only when it shows the node,
  and its preflight without review-toolkit picks the same PR and files as
  the shared one.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): the plain-vs-lane line records v5 review telemetry** (#1483)
  the hidden plain-vs-lane line is v5 for review-lead, the lane
  and /dev-pipeline:review. It records the reviewed head and base, the
  start, report and join times, the mode, the change size, both releases,
  a prompt hash, the model ids, both verdicts, each session's usage with
  its four token kinds, the blind review's status, and one text-free row
  per finding with its category, pair distance and fate. A review-lead
  post carries the line without finding paths and lines. other-comments.sh
  and the line's other_comments count are removed.
  Migration: a script that reads the v4 keys of the line reads the v5 keys.
- **feat(dev-pipeline,review-toolkit,design-toolkit,intake-toolkit): grant the claude.ai Figma and Atlassian connectors** (#1481)
  a consumer whose only Figma or Jira access is a claude.ai
  connector can now read its frames and tickets in a lane run. The Figma
  connector's name, mcp__claude_ai_Figma, follows the connector naming rule
  and is unverified until a consumer run uses it.
  Migration: none.
- **feat(review-toolkit): a replay eval runs today's lane review and blind arms on past PRs, with a blind grader** (#1479)
  review-toolkit ships an operator-run replay eval (evals/review-replay-eval) that measures a review
  change on past PRs before it ships.
  Migration: none.
- **feat(dev-pipeline): a launch's first review starts from the verdict an earlier launch read** (#1484)
  a resumed or relaunched run.sh launch reviews its first round as
  a later review from the head the last verdict an earlier launch read
  reviewed, instead of a full review that re-raises accepted findings.
  Migration: none.
- **fix(review-toolkit): the replay selftest skips its run cases where it is installed** (#1494)

### `second-shift` 14.4.0 → 14.5.0

- **feat(design-toolkit,review-toolkit): a frame-compare skill compares Figma frames with the code and the running page** (#1468)
  design-toolkit adds /design-toolkit:frame-compare <PR or ticket>
  [frame URL ...] [start URL] [free text]. It reports readiness and the Figma
  seat, collects frame links from the ticket, PR and decision record, checks
  that the server serves the PR head, and compares each frame node with the
  code and the computed style on the page through Claude in Chrome. Crop pairs
  go to the session scratchpad; nothing is posted. Shakedown now confirms that
  a running server's code is the PR head, also when the server reloads on
  change, and stops when it cannot.
  Migration: none.
  frame-compare compares width-dependent values only at the
  frame's width and writes both crops of a pair to the scratchpad;
  shakedown's served-code check no longer stops a run it cannot probe.
  Migration: none.
  shakedown's served-code check now stops and names the restart
  when the server serves code other than the PR head, and goes on, noting
  it in preflight, when the session cannot make the check.
  Migration: none.
  frame-compare's page crops land on the element on a Retina
  display and below the browser's tab strip and toolbar.
  Migration: none.
  frame-compare reads at the frame's width when the window has
  a side panel or docked DevTools, and asks to close them before writing
  page crops instead of cropping beside the element.
  Migration: none.
  frame-compare reads the ticket of a PR input, keeps no page
  result when the checkout's head moves during a run, and lists a choice
  the PR body states as accepted instead of as a difference.
  Migration: none.
  shakedown's preflight is now the pr-preflight skill, which
  frame-compare loads too; the served-code check accepts a server running the
  PR head plus an approved local stub.
  Migration: none.
  frame-compare now masks credentials and honours a PR's own
  qa-context.md change during its preflight, and finds the decision record
  under a custom paths.plansDir.
  Migration: none.
  frame-compare's report names the preflight's findings and an
  unverified target, and a run whose input resolves to no single PR stops
  with a request for the PR instead of comparing from code.
  Migration: none.
  frame-compare reads the code side and the decision record at
  the PR head's commit in every mode, so a code-only comparison describes
  the PR even when the checkout is on another branch.
  Migration: none.
  frame-compare has a defined run without review-toolkit: it
  resolves the PR and reads at its head itself, or compares code-only.
  Migration: none.
  frame-compare writes a frame crop only when it shows the node,
  and its preflight without review-toolkit picks the same PR and files as
  the shared one.
  Migration: none.
- **feat(dev-pipeline,second-shift): run.sh starts the servers a render needs and stops only what it started** (#1470)
  on a ticket with design frames, /dev-pipeline:run starts each
  design.liveRender.servers entry once per run, checks it still holds its
  port before the smoke and the review, and stops only the servers it
  started at every exit. doctor warns when an envFile is missing with no
  envTemplate; config-grill notes a readyProbe with no servers.
  Migration: none.
  a run killed while a started server is still coming up no
  longer orphans it; the next launch stops that server.
  Migration: none.
  onboard asks for the servers a render needs and drafts a
  design.liveRender.servers entry for each; config-grill's advice for a
  missing liveRender names the key.
  Migration: none.
  a run that starts servers ends env-worktree-diverged when the
  worktree is off the PR head before the smoke or a review; doctor reads
  a server's env files from the main checkout; config-lint refuses
  {envFile} in start without envFile.
  Migration: none.
  a design.liveRender.servers entry takes one fixed `port`
  (an integer) instead of a `ports` range; a port another process holds
  ends the run env-not-ready before the server starts.
  Migration: none — the key has not been released.
  run.sh no longer signals a server's process group id after that group
  has exited, and accepts a server port written as 3000.0.
  Migration: none.

## v19.8.0

### `review-toolkit` 12.7.0 → 12.8.0

- **fix(review-toolkit): shakedown no longer asks about harmless commands before the test plan** (#1442)
  before the yes to the test plan, shakedown's hooks no longer ask
  about each command that they do not know. Scripts, app starts and curl changes
  stay blocked until the yes, and the listed wipes stay blocked always. The block
  now also covers a script after `timeout` or in a shell loop, and a script in a
  browser batch.
  Migration: none.
- **feat(review-toolkit): shakedown reads test data before the plan, and reports customer impact first** (#1444)
  shakedown can run the read-back command of `qa-context.md` before the
  yes to the test plan, when the script is the same on the base branch. Its hooks
  no longer block a read whose quoted text looks like a command. A finding that
  reaches a customer, such as a wrong amount, is traced during the run and comes
  first in the report. The report also says when the run created more test rows
  than the plan said.
  Migration: none.
  each shakedown finding names the ticket that covers it already, or
  the tracker searches that found none.
  Migration: none.
  the read-back command of `qa-context.md` can run before the yes to the
  test plan when it starts with `node`, `python`, `ruby`, `bash` or `sh` and a
  script of the repo.
  Migration: none.
- **feat(review-toolkit): shakedown's hooks end with the test run, and stop blocking harmless work** (#1445)
  at the end of a test run, shakedown asks whether the run is over, and a yes
  turns its hooks off for other work in the session. After a stop, cleanup commands ask
  instead of being blocked. Test runners, plain reads and commits of test files are no
  longer taken for a data wipe. New questions come before a bulk delete or update, and
  before a git command that discards uncommitted work.
  Migration: none.

### `second-shift` 14.3.0 → 14.4.0

- **feat(review-toolkit): shakedown's hooks end with the test run, and stop blocking harmless work** (#1445)
  at the end of a test run, shakedown asks whether the run is over, and a yes
  turns its hooks off for other work in the session. After a stop, cleanup commands ask
  instead of being blocked. Test runners, plain reads and commits of test files are no
  longer taken for a data wipe. New questions come before a bulk delete or update, and
  before a git command that discards uncommitted work.
  Migration: none.

## v19.7.0

### `review-toolkit` 12.6.0 → 12.7.0

- **fix(review-toolkit): shakedown keeps the yes to Start?** (#1439)
  shakedown runs the changes of the test plan after you answer yes
  to `Start?`. Before, its hooks blocked each change even after the yes.
  Migration: none.
- **feat(review-toolkit): shakedown accepts a fresh build after a commit, and applies temporary edits** (#1440)
  `/review-toolkit:shakedown` no longer calls a build or a server stale
  after a commit that changed no file. After your yes to the exact patch, it can
  apply a temporary edit to the code, node_modules or .env, and undo it at the end.
  You do the builds and the restarts. Migration: none.

## v19.6.0

### `intake-toolkit` 8.11.0 → 8.12.0

- **feat(intake-toolkit): intake asks about the ticket's architecture and what a retry gets after each failure** (#1431)
  intake asks about four kinds of architecture that a ticket states
  (what starts the work, sync or async, which process runs it, one route that
  does two jobs), even when an ADR or the ticket says it is decided. The
  contract row of a route that calls an external system or takes a claim or
  lease states what a retry gets after each failure, and intake asks about a
  status that invites a retry which is then refused.
  Migration: none.

### `review-toolkit` 12.5.0 → 12.6.0

- **feat(review-toolkit): shakedown runs on a checkout with a confirmed local stub** (#1420)
  /review-toolkit:shakedown shows the uncommitted edits of a checkout
  under test and asks once whether they are a local stub for the run. After a
  yes the run goes on, and the report and the PR comment name the stub. An
  untracked file still stops the run, and so does a session that cannot ask.
  Migration: none.
- **feat(review-toolkit): shakedown reaches a state that depends on time through the app's own code** (#1421)
  /review-toolkit:shakedown can test a state that depends on time,
  such as an expired lease, when qa-context.md declares an in-process boot.
  Its report lists each leftover test row with its id.
  Migration: none.
- **feat(review-toolkit): shakedown takes what it needs from the prompt, qa-context.md, then the repo** (#1424)
  /review-toolkit:shakedown no longer needs qa-context.md to boot the
  app in process, read stored records back, or run when no server is up. It
  takes free text in the prompt, and it runs old-record scenarios on a throwaway
  database when the repo's tests already use one. A boot that qa-context.md
  declares must now start no consumer on a shared queue and no scheduler, and
  create no database index.
  Migration: none.
  shakedown finds the code that serves a typed start URL, and checks
  that an in-process boot uses the running server's database before it writes.
  Migration: none.
  shakedown checks the checkout behind a local proxy, tells the app
  from another program on its port, and reports no false defect for an index
  that the PR adds and the database does not have yet.
  Migration: none.
  shakedown tests a backend that it can reach only through a frontend's
  dev server, and no longer tests another program that holds the port of a typed
  local start URL.
  Migration: none.
- **feat(review-toolkit): shakedown shows a plain-language test plan and waits for approval** (#1432)
  /review-toolkit:shakedown shows a test plan in plain language and
  waits for your yes before it changes anything. Hooks hold back changes until
  then, and block a fixed list of commands and scripts that wipe data.
  Migration: `Cleanup:` in qa-context.md names an app action that deletes one
  row, not a script. `Upstream restore:` and the operator's prompt no longer
  permit direct writes to another system; the yes to the plan does.
- **feat(review-toolkit): shakedown tests a PR together with another repo's app** (#1433)
  /review-toolkit:shakedown can test a PR whose caller or callee is
  another repo's app. It can replace a service with a fake, read a second app's
  database and stored files, and it names the branch and the age of each
  sibling app. A PR that only mentions the ticket no longer counts as its PR.
  Migration: none.
- **feat(review-toolkit): shakedown uses one test organization and messages only allowed recipients** (#1434)
  /review-toolkit:shakedown reads and writes the data of one test
  organization, and sends messages only to addresses that you allow. Declare
  both on the `Organization:` and `Recipients:` lines under `## Test data` in
  qa-context.md, or type them in the prompt. Otherwise the run asks once.
  Migration: none.
- **feat(review-toolkit,second-shift): qa-context.md gets a lint and a guided setup** (#1435)
  the section lint checks the headings of qa-context.md, and
  /second-shift:doctor warns about old, empty or unknown headings in the context
  files. Ask /second-shift:onboard for qa-context.md to build or complete that
  file. /review-toolkit:shakedown ends its report with lines to paste into it.
  Migration: none. A heading in qa-context.md that is not one of the six sections
  now fails the lint's --preflight; rename it or list it in .known-sections.

### `second-shift` 14.2.0 → 14.3.0

- **feat(review-toolkit): shakedown shows a plain-language test plan and waits for approval** (#1432)
  /review-toolkit:shakedown shows a test plan in plain language and
  waits for your yes before it changes anything. Hooks hold back changes until
  then, and block a fixed list of commands and scripts that wipe data.
  Migration: `Cleanup:` in qa-context.md names an app action that deletes one
  row, not a script. `Upstream restore:` and the operator's prompt no longer
  permit direct writes to another system; the yes to the plan does.
- **feat(review-toolkit,second-shift): qa-context.md gets a lint and a guided setup** (#1435)
  the section lint checks the headings of qa-context.md, and
  /second-shift:doctor warns about old, empty or unknown headings in the context
  files. Ask /second-shift:onboard for qa-context.md to build or complete that
  file. /review-toolkit:shakedown ends its report with lines to paste into it.
  Migration: none. A heading in qa-context.md that is not one of the six sections
  now fails the lint's --preflight; rename it or list it in .known-sections.

## v19.5.0

### `dev-pipeline` 19.3.0 → 19.3.1

- **fix(dev-pipeline): the CI word leaves out the run's own review status** (#1416)
  the run report's CI word no longer counts the run's own
  second-shift/review status. A needs-work run no longer reads CI red, and
  an approved run with no other check reads CI none, not CI green.
  Migration: none.

### `review-toolkit` 12.4.0 → 12.5.0

- **feat(review-toolkit,second-shift): ship the shakedown skill for manual QA of a PR against a running stack** (#1414)
  review-toolkit ships /review-toolkit:shakedown, manual QA of a
  PR against the stack you run. It checks that each running server
  serves the PR head, builds and runs a scenario list, reads results
  back from the source of truth, and reports in the chat. Product
  targets, helpers and test data come from the new optional extension
  file .claude/second-shift/qa-context.md, which doctor now accepts.
  Migration: none.
  the shakedown preflight no longer stops on a container-served
  backend or on a second checkout, detects a checkout behind the PR head,
  and cleans quoted or CRLF `.env` values.
  Migration: none.
  /review-toolkit:shakedown no longer reads DB_PASS, JWT_KEY or
  a DATABASE_URL with credentials, finds a fork checkout through its
  upstream remote, and gives git pull only to a checkout that is behind.
  Migration: none.
  /review-toolkit:shakedown tests a checkout detached at the PR
  head instead of stopping it, and reads the same .env value the app loads.
  Migration: none.
  the shakedown skill no longer accepts a checkout on a same-named
  base branch as the PR branch, and asks which backend .env to read when two
  checkouts declare a backend target.
  Migration: none.

### `second-shift` 14.1.0 → 14.2.0

- **feat(review-toolkit,second-shift): ship the shakedown skill for manual QA of a PR against a running stack** (#1414)
  review-toolkit ships /review-toolkit:shakedown, manual QA of a
  PR against the stack you run. It checks that each running server
  serves the PR head, builds and runs a scenario list, reads results
  back from the source of truth, and reports in the chat. Product
  targets, helpers and test data come from the new optional extension
  file .claude/second-shift/qa-context.md, which doctor now accepts.
  Migration: none.
  the shakedown preflight no longer stops on a container-served
  backend or on a second checkout, detects a checkout behind the PR head,
  and cleans quoted or CRLF `.env` values.
  Migration: none.
  /review-toolkit:shakedown no longer reads DB_PASS, JWT_KEY or
  a DATABASE_URL with credentials, finds a fork checkout through its
  upstream remote, and gives git pull only to a checkout that is behind.
  Migration: none.
  /review-toolkit:shakedown tests a checkout detached at the PR
  head instead of stopping it, and reads the same .env value the app loads.
  Migration: none.
  the shakedown skill no longer accepts a checkout on a same-named
  base branch as the PR branch, and asks which backend .env to read when two
  checkouts declare a backend target.
  Migration: none.

## v19.4.0

### `dev-pipeline` 19.2.0 → 19.3.0

- **feat(intake-toolkit,dev-pipeline): lint the Options weighed list and the record at every pushed head** (#1406)
  intake receipts move to v6, and from v6 the lint checks the
  Options weighed list. The scheduler lints the record at every pushed head
  before the checks; a violation goes back to the build on the checks-red
  counter, and a resume refuses before the claim when the lint cannot run.
  Migration: a committed record that fails the current lint now goes red at
  the head until the build fixes it; receipts below v6 skip the bullet check.
  a resumed run whose tip record lowered its receipt version is
  refused before the claim when the lint cannot check the first commit's
  version, and the build writes a bullet for a changed row that had none.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): the build sizes its own mechanism choices and a review Fix line offers "accept the gap"** (#1407)
  a build-time choice now takes the smallest mechanism that
  delivers the outcome; a build row that adds a unit of mechanism lists
  its options with "No new mechanism" at path:line, and the PR body's
  decisions table marks it "Added in build:" or "Changed in build:".
  Review Fix lines (lane, manual review, review-lead and the blind
  review) state the outcome and offer "accept the gap, or add <unit> —
  the requester chooses" instead of prescribing new mechanism; the
  build may answer with a reply plus a Before-you-merge line, which the
  next review accepts. The plain-review.sh default prompt changed: pass
  the old file with --prompt to compare with earlier scores.
  Migration: none.
  a blind-review finding that offers "accept the gap" can be
  answered with a reply and a "## Before you merge" line, the same as a
  lane finding's Fix: line.
  Migration: none.
  a review Fix line offers "accept the gap" only for a unit no
  requirement names; a unit the ticket or a record row requires is named
  with that requirement. A build-time options bullet ends with "the build
  chose" or "the operator chose".
  Migration: none.
- **feat(dev-pipeline): the scheduler writes the changed-row table, and a lane review diffs from the verdict its launch bound** (#1409)
  the PR body's '## Decisions made for you' table is written by
  the scheduler inside the run block, from the record diff, instead of by
  the build. A lane review takes its prior reviewed head from the verdict
  its own launch bound, never from PR comments, so the first review of a
  resumed launch is a full review. changed-lines.sh gains an optional
  --reviewed <sha> flag; the manual /dev-pipeline:review is unchanged.
  Migration: none.
  a PR built through /dev-pipeline:build --handoff still gets
  its "## Decisions made for you" table, written by the build.
  Migration: none.
  a lane run on a PR whose build wrote its own
  "## Decisions made for you" table replaces it with the derived one,
  instead of leaving two tables in the body.
  Migration: none.
  a PR built through /dev-pipeline:build --handoff has no
  "## Decisions made for you" table; the build no longer writes one.
  A lane resume of that PR writes the derived table.
  Migration: none.
- **fix(dev-pipeline): the build is granted only the bot wrapper's reply, and no session may edit or delete the last comment** (#1410)
  with the bot on, a lane build can no longer run any bot
  wrapper command other than the review reply, and no lane session can
  edit or delete the last PR comment (the verdict) with
  `gh pr comment --edit-last` or `--delete-last`.
  Migration: none.
- **feat(dev-pipeline): pass 2 is given the deleted or renamed paths that the head still names** (#1411)
  the lane review now sees each path that a PR deletes or renames
  and that another tracked file still names, and treats a live reference as a
  blocker. A run whose fetch of the base or whose grep fails stops before the
  review instead of reviewing without the list.
  Migration: none.
- **fix(dev-pipeline): the review sessions read the ticket's comments** (#1412)
  the build, the review and both blind review sessions now read the ticket's comments, under jira and under github.
  under jira, the build, review and blind review sessions read
  the ticket's comments through getJiraIssue; under github, the blind
  sessions no longer see an earlier run's closing comment.
  Migration: none.
  the blind review sessions of /dev-pipeline:review and review-lead now read the ticket's
  comments under github too, and where a comment and the ticket body disagree, the body wins. Intake
  writes an operator's departure from a comment into the ticket body.
  Migration: none.
  a pause answer or build-time row that departs from a ticket comment now amends the
  ticket body, so the blind review passes do not block on the comment.
  Migration: none.

### `intake-toolkit` 8.10.0 → 8.11.0

- **feat(intake-toolkit): intake shows the option that adds no new mechanism** (#1402)
  intake and plan-interview ask about every new unit of mechanism
  (a cache, timeout, flag, config key, control and the like) and show a
  "No new mechanism" option that names what the repo already has; placement
  of a new file is asked unless two examples or a convention settle it.
  Migration: none.
- **feat(intake-toolkit,dev-pipeline): lint the Options weighed list and the record at every pushed head** (#1406)
  intake receipts move to v6, and from v6 the lint checks the
  Options weighed list. The scheduler lints the record at every pushed head
  before the checks; a violation goes back to the build on the checks-red
  counter, and a resume refuses before the claim when the lint cannot run.
  Migration: a committed record that fails the current lint now goes red at
  the head until the build fixes it; receipts below v6 skip the bullet check.
  a resumed run whose tip record lowered its receipt version is
  refused before the claim when the lint cannot check the first commit's
  version, and the build writes a bullet for a changed row that had none.
  Migration: none.
- **fix(dev-pipeline): the review sessions read the ticket's comments** (#1412)
  the build, the review and both blind review sessions now read the ticket's comments, under jira and under github.
  under jira, the build, review and blind review sessions read
  the ticket's comments through getJiraIssue; under github, the blind
  sessions no longer see an earlier run's closing comment.
  Migration: none.
  the blind review sessions of /dev-pipeline:review and review-lead now read the ticket's
  comments under github too, and where a comment and the ticket body disagree, the body wins. Intake
  writes an operator's departure from a comment into the ticket body.
  Migration: none.
  a pause answer or build-time row that departs from a ticket comment now amends the
  ticket body, so the blind review passes do not block on the comment.
  Migration: none.

### `review-toolkit` 12.3.0 → 12.4.0

- **feat(dev-pipeline,review-toolkit): the build sizes its own mechanism choices and a review Fix line offers "accept the gap"** (#1407)
  a build-time choice now takes the smallest mechanism that
  delivers the outcome; a build row that adds a unit of mechanism lists
  its options with "No new mechanism" at path:line, and the PR body's
  decisions table marks it "Added in build:" or "Changed in build:".
  Review Fix lines (lane, manual review, review-lead and the blind
  review) state the outcome and offer "accept the gap, or add <unit> —
  the requester chooses" instead of prescribing new mechanism; the
  build may answer with a reply plus a Before-you-merge line, which the
  next review accepts. The plain-review.sh default prompt changed: pass
  the old file with --prompt to compare with earlier scores.
  Migration: none.
  a blind-review finding that offers "accept the gap" can be
  answered with a reply and a "## Before you merge" line, the same as a
  lane finding's Fix: line.
  Migration: none.
  a review Fix line offers "accept the gap" only for a unit no
  requirement names; a unit the ticket or a record row requires is named
  with that requirement. A build-time options bullet ends with "the build
  chose" or "the operator chose".
  Migration: none.
- **fix(dev-pipeline): the review sessions read the ticket's comments** (#1412)
  the build, the review and both blind review sessions now read the ticket's comments, under jira and under github.
  under jira, the build, review and blind review sessions read
  the ticket's comments through getJiraIssue; under github, the blind
  sessions no longer see an earlier run's closing comment.
  Migration: none.
  the blind review sessions of /dev-pipeline:review and review-lead now read the ticket's
  comments under github too, and where a comment and the ticket body disagree, the body wins. Intake
  writes an operator's departure from a comment into the ticket body.
  Migration: none.
  a pause answer or build-time row that departs from a ticket comment now amends the
  ticket body, so the blind review passes do not block on the comment.
  Migration: none.

## v19.3.0

### `dev-pipeline` 19.1.0 → 19.2.0

- **feat(dev-pipeline): a later review verdict lists the findings it saw resolved** (#1380)
  the final lane verdict now lists every finding the earlier
  review rounds raised that is resolved, in a folded `<n> resolved` list in
  `## Notes`, and an empty `## Findings` reads `None open. <n> resolved` in
  place of a bare `None.`.
  Migration: none.
  a later review lists a later-round note as resolved when the
  build fixed it, rebutted it with a rebuttal the review accepts, or
  turned it into a ticket edit, the same as a finding.
  Migration: none.
- **feat(dev-pipeline): stop a run on an unchanged head, and amend the ticket on a build-time departure** (#1384)
  a later round whose build pushes nothing now stops with
  `terminal: no-progress` (rc 1) instead of paying for a review of the same
  head; the detail line lists the open findings and the recovery. The
  interactive build amends the ticket when the operator steers a departure
  from it, and the build-paused detail asks the operator to do so.
  Migration: a wrapper that routes on rc 1 needs no change; one that lists
  slugs adds `no-progress`.
- **fix(dev-pipeline): a lane build's index-only exec bit no longer stops the run** (#1386)
  a lane build that sets a script's exec bit only in git's index no
  longer ends the run as build-inflight; the scheduler sets the committed bit
  on disk and the run goes on to the review.
  Migration: none.

### `review-toolkit` 12.2.0 → 12.3.0

- **feat(dev-pipeline): a later review verdict lists the findings it saw resolved** (#1380)
  the final lane verdict now lists every finding the earlier
  review rounds raised that is resolved, in a folded `<n> resolved` list in
  `## Notes`, and an empty `## Findings` reads `None open. <n> resolved` in
  place of a bare `None.`.
  Migration: none.
  a later review lists a later-round note as resolved when the
  build fixed it, rebutted it with a rebuttal the review accepts, or
  turned it into a ticket edit, the same as a finding.
  Migration: none.

## v19.2.0

### `dev-pipeline` 19.0.0 → 19.1.0

- **feat(dev-pipeline): build replies are minimized with the earlier verdicts** (#1377)
  once a verdict binds, the build's earlier reply comments are
  collapsed as outdated with the earlier verdicts, so an approved PR shows
  no stale rebuttals. Later build rounds mark each reply `build: reply`,
  post it through the bot when it is on, and copy each request to the
  operator into `## Before you merge`.
  Migration: none. Replies posted before this release carry no marker and
  stay expanded.
- **feat(dev-pipeline): a later review gates only what changed since the last reviewed head** (#1376)
  a review of a PR that already has a lane verdict gates only
  new findings on lines changed since that verdict's head, a new blocker,
  and an open finding of that verdict. A new note on unchanged code goes
  to ## Notes as a later-round note for the merger and does not gate.
  The join's machine line is now version 4, with plain_unchanged_dropped.
  Migration: none.

### `review-toolkit` 12.1.0 → 12.2.0

- **feat(dev-pipeline): a later review gates only what changed since the last reviewed head** (#1376)
  a review of a PR that already has a lane verdict gates only
  new findings on lines changed since that verdict's head, a new blocker,
  and an open finding of that verdict. A new note on unchanged code goes
  to ## Notes as a later-round note for the merger and does not gate.
  The join's machine line is now version 4, with plain_unchanged_dropped.
  Migration: none.

## v19.1.0

### `design-toolkit` 9.0.0 → 9.1.0

- **feat(intake-toolkit): decision questions carry each option's cost, graded by an eval** (#1368)
  interview decision questions now state why they are asked, each
  option's consequence and a recommendation, and an interview turn may ask
  every decision that does not wait on another answer. intake-toolkit ships an
  operator-run decision-questions eval for claude plugin eval.
  Migration: none.
  none
  (the rule changes ship with this PR's own entry)
  none
  (the rule changes ship with this PR's own entry)

### `intake-toolkit` 8.9.0 → 8.10.0

- **fix(intake-toolkit): intake amends the ticket body for a departure the operator chose** (#1364)
  intake now rewrites the ticket text that an operator-chosen
  departure departs from, so the lane review grades the chosen behavior
  instead of blocking on the original text every round.
  Migration: none.
- **feat(intake-toolkit): decision questions carry each option's cost, graded by an eval** (#1368)
  interview decision questions now state why they are asked, each
  option's consequence and a recommendation, and an interview turn may ask
  every decision that does not wait on another answer. intake-toolkit ships an
  operator-run decision-questions eval for claude plugin eval.
  Migration: none.
  none
  (the rule changes ship with this PR's own entry)
  none
  (the rule changes ship with this PR's own entry)

## v19.0.0

### `dev-pipeline` 18.0.0 → 19.0.0

- **feat(intake-toolkit,review-toolkit,dev-pipeline): fan-out without refuters, an interview that starts while it runs, and a checked v5 Fan-out section** (#1358)
  the intake fan-out no longer refutes claims: all lenses run
  on the reasoning tier and every claim reaches the interview unverified,
  for the interviewer to check from its pointer. The interview starts
  while the fan-out runs. Receipt v5's Fan-out section has no Refuter
  line; ledger-lint.sh --receipt checks its tally and the From: F-n links
  on rows, and --receipt-version prints 5.
  Migration: update all second-shift plugins together. A
  reviewers.modelOverrides.intake-refuter key is now ignored without a
  warning; remove it. Receipts at v1 to v4 lint as before.
- **feat(dev-pipeline,review-toolkit): every relevant review finding gates, a note the same as a blocker** (#1355)
  a review approve now carries no finding. A [note] gates like a
  [blocker], so the next build round fixes or rebuts it. Each finding ends
  with a Fix line. A stale PR text, a break only the ticket accepts and a
  test-intent exemption are one line in ## Notes, never a finding.
  verdict-check.sh prints "approve with a note" and "needs-work with no
  finding" (was "needs-work with no blocker"). The joined verdict adds
  blind-only notes; its plain_only counts them, and plain_notes_dropped is 0
  under --format verdict.
  Migration: a script that matches the old "needs-work with no blocker" rule
  name matches "needs-work with no finding" instead.
  a review no longer gates on an over-engineering note for a mechanism
  that the ticket or an operator-answered record row prescribes, or on a cost
  bound within a risk that such a row accepts: each is one Notes line, and the
  joined review drops the blind note at that site.
  Migration: none.
  a blind note near a lane Notes line that quotes no decision,
  such as a mutation inventory item, is now added to the joined verdict
  and gates it, instead of being dropped.
  Migration: none.
- **feat(dev-pipeline)!: pass 1 of the review runs as its own blind session, and the plain review always runs** (#1362)
  each review round runs pass 1 as its own record-blind session beside
  the plain review, and the review session runs pass 2 on its findings;
  /dev-pipeline:review runs pass 1 the same way through the new
  `plain-review.sh run --prompt`. The plain review always runs: the
  `run.joinedReview` key, `RUN_JOINED_REVIEW` and `plain-review.sh enabled` are
  removed. The planted mode of code-review-bench-eval is deleted.
  Migration: delete `run.joinedReview` from the config if it is set; config-lint
  now reports it as an unknown `run` key.
  /dev-pipeline:review's blind pass 1 can read the code it reviews,
  and plain-review.sh run exits 2 on an out dir under a denied path.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): one short verdict format for review-lead and the lane** (#1363)
  review-lead and the lane write one short verdict format. The
  lane vs blind fold becomes one line; verdict-check.sh enforces the
  Summary, Notes and note length limits and gains a no-record mode; the
  posted review-lead body leaves out the findings posted inline.
  Migration: posting a review-lead report needs the dev-pipeline of this
  release; an older verdict-check.sh has no one-argument mode, so the
  report shows "Format not checked" and is not posted.
  the join keeps an added [blind] note within the four-line note
  limit, so a long blind note no longer fails the joined verdict.
  Migration: none.

### `intake-toolkit` 8.8.0 → 8.9.0

- **feat(intake-toolkit): the implementability probe runs once on the record, with 30 turns and resumes** (#1357)
  the intake's implementability probe runs one round, on the
  finished record, with a 30-turn cap. A report that ends partial is
  resumed up to two times before the operator is asked, and unchecked
  items are marked unverified instead of [human].
  Migration: none.
  a resumed implementability probe whose report the harness cut
  at its turn cap finishes the whole report, instead of returning the same
  cut report; an AC missing from an accepted partial report is a
  pause-and-ask open region.
  Migration: none.
- **feat(intake-toolkit,review-toolkit,dev-pipeline): fan-out without refuters, an interview that starts while it runs, and a checked v5 Fan-out section** (#1358)
  the intake fan-out no longer refutes claims: all lenses run
  on the reasoning tier and every claim reaches the interview unverified,
  for the interviewer to check from its pointer. The interview starts
  while the fan-out runs. Receipt v5's Fan-out section has no Refuter
  line; ledger-lint.sh --receipt checks its tally and the From: F-n links
  on rows, and --receipt-version prints 5.
  Migration: update all second-shift plugins together. A
  reviewers.modelOverrides.intake-refuter key is now ignored without a
  warning; remove it. Receipts at v1 to v4 lint as before.

### `review-toolkit` 12.0.0 → 12.1.0

- **feat(intake-toolkit,review-toolkit,dev-pipeline): fan-out without refuters, an interview that starts while it runs, and a checked v5 Fan-out section** (#1358)
  the intake fan-out no longer refutes claims: all lenses run
  on the reasoning tier and every claim reaches the interview unverified,
  for the interviewer to check from its pointer. The interview starts
  while the fan-out runs. Receipt v5's Fan-out section has no Refuter
  line; ledger-lint.sh --receipt checks its tally and the From: F-n links
  on rows, and --receipt-version prints 5.
  Migration: update all second-shift plugins together. A
  reviewers.modelOverrides.intake-refuter key is now ignored without a
  warning; remove it. Receipts at v1 to v4 lint as before.
- **feat(dev-pipeline,review-toolkit): every relevant review finding gates, a note the same as a blocker** (#1355)
  a review approve now carries no finding. A [note] gates like a
  [blocker], so the next build round fixes or rebuts it. Each finding ends
  with a Fix line. A stale PR text, a break only the ticket accepts and a
  test-intent exemption are one line in ## Notes, never a finding.
  verdict-check.sh prints "approve with a note" and "needs-work with no
  finding" (was "needs-work with no blocker"). The joined verdict adds
  blind-only notes; its plain_only counts them, and plain_notes_dropped is 0
  under --format verdict.
  Migration: a script that matches the old "needs-work with no blocker" rule
  name matches "needs-work with no finding" instead.
  a review no longer gates on an over-engineering note for a mechanism
  that the ticket or an operator-answered record row prescribes, or on a cost
  bound within a risk that such a row accepts: each is one Notes line, and the
  joined review drops the blind note at that site.
  Migration: none.
  a blind note near a lane Notes line that quotes no decision,
  such as a mutation inventory item, is now added to the joined verdict
  and gates it, instead of being dropped.
  Migration: none.
- **feat(dev-pipeline)!: pass 1 of the review runs as its own blind session, and the plain review always runs** (#1362)
  each review round runs pass 1 as its own record-blind session beside
  the plain review, and the review session runs pass 2 on its findings;
  /dev-pipeline:review runs pass 1 the same way through the new
  `plain-review.sh run --prompt`. The plain review always runs: the
  `run.joinedReview` key, `RUN_JOINED_REVIEW` and `plain-review.sh enabled` are
  removed. The planted mode of code-review-bench-eval is deleted.
  Migration: delete `run.joinedReview` from the config if it is set; config-lint
  now reports it as an unknown `run` key.
  /dev-pipeline:review's blind pass 1 can read the code it reviews,
  and plain-review.sh run exits 2 on an out dir under a denied path.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): one short verdict format for review-lead and the lane** (#1363)
  review-lead and the lane write one short verdict format. The
  lane vs blind fold becomes one line; verdict-check.sh enforces the
  Summary, Notes and note length limits and gains a no-record mode; the
  posted review-lead body leaves out the findings posted inline.
  Migration: posting a review-lead report needs the dev-pipeline of this
  release; an older verdict-check.sh has no one-argument mode, so the
  report shows "Format not checked" and is not posted.
  the join keeps an added [blind] note within the four-line note
  limit, so a long blind note no longer fails the joined verdict.
  Migration: none.

### `second-shift` 14.0.0 → 14.1.0

- **feat(intake-toolkit): the implementability probe runs once on the record, with 30 turns and resumes** (#1357)
  the intake's implementability probe runs one round, on the
  finished record, with a 30-turn cap. A report that ends partial is
  resumed up to two times before the operator is asked, and unchecked
  items are marked unverified instead of [human].
  Migration: none.
  a resumed implementability probe whose report the harness cut
  at its turn cap finishes the whole report, instead of returning the same
  cut report; an AC missing from an accepted partial report is a
  pause-and-ask open region.
  Migration: none.
- **feat(dev-pipeline)!: pass 1 of the review runs as its own blind session, and the plain review always runs** (#1362)
  each review round runs pass 1 as its own record-blind session beside
  the plain review, and the review session runs pass 2 on its findings;
  /dev-pipeline:review runs pass 1 the same way through the new
  `plain-review.sh run --prompt`. The plain review always runs: the
  `run.joinedReview` key, `RUN_JOINED_REVIEW` and `plain-review.sh enabled` are
  removed. The planted mode of code-review-bench-eval is deleted.
  Migration: delete `run.joinedReview` from the config if it is set; config-lint
  now reports it as an unknown `run` key.
  /dev-pipeline:review's blind pass 1 can read the code it reviews,
  and plain-review.sh run exits 2 on an out dir under a denied path.
  Migration: none.

## v18.0.0

### `audit-toolkit` 7.0.0 → 7.0.1

- **chore(review-toolkit)!: remove the retired plan archive, the ablation evidence and the evals that cannot run** (#1222)
  review-toolkit no longer ships the review-lead-synth agent or the
  plan-reviewer, review-lead and security-reviewer evals, and intake-toolkit no
  longer ships the intake-orchestrator eval; none of them could run as shipped.
  review-lead drops synthesis-only mode and always runs its own reviewer
  fan-out. The planted code-review bench drops the blind-prove arm and its
  probe, bound-probe and compare subcommands.
  Migration: a caller that handed review-lead pre-dispatched findings invokes
  review-lead normally instead and lets it dispatch the reviewers.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.

### `design-toolkit` 8.3.0 → 9.0.0

- **chore(review-toolkit)!: remove the retired plan archive, the ablation evidence and the evals that cannot run** (#1222)
  review-toolkit no longer ships the review-lead-synth agent or the
  plan-reviewer, review-lead and security-reviewer evals, and intake-toolkit no
  longer ships the intake-orchestrator eval; none of them could run as shipped.
  review-lead drops synthesis-only mode and always runs its own reviewer
  fan-out. The planted code-review bench drops the blind-prove arm and its
  probe, bound-probe and compare subcommands.
  Migration: a caller that handed review-lead pre-dispatched findings invokes
  review-lead normally instead and lets it dispatch the reviewers.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.
- **chore: strip origin stories and ticket ids from runtime script comments** (#1226)
- **chore(review-toolkit,design-toolkit)!: remove the eval kit's mock runner and the design-toolkit evals** (#1245)
  review-toolkit's agent-eval-kit is now a helper library for
  the code-review bench; run-eval.py no longer runs an eval and the
  fake-gh shim is gone. design-toolkit no longer ships evals/.
  Migration: none in the repo. An out-of-tree eval that invoked
  run-eval.py as a runner must keep its own copy from an earlier release.
  **BREAKING:** run-eval.py is no longer a runnable eval harness, the fake-gh shim is removed, and plugins/design-toolkit/evals/ is deleted.
- **fix(design-toolkit): one severity for the shared fidelity defects, and spec-fed figma-faithful keeps its token table** (#1259)
  design-faithful-reviewer files logical-versus-physical,
  arbitrary-value and hand-rolled-primitive defects as Warnings, as
  figma-faithful-reviewer does, instead of blocking merge on them.
  figma-faithful in spec-fed mode still builds the token table, the
  layout context and the step-7 plan. An absent design key is documented
  as no provider declared, not design fidelity off.
  Migration: none.
- **chore(design-toolkit)!: remove the figma spec reviewer that nothing dispatches** (#1289)
  design-toolkit no longer ships figma-faithful-spec-reviewer,
  an agent nothing dispatched; figma-faithful-spec's step-7 self-check is
  the check on a figma spec.
  Migration: if you dispatched the agent by hand, review a figma spec with
  the figma-faithful-spec skill's step-7 self-check instead.
  **BREAKING:** the design-toolkit:figma-faithful-spec-reviewer agent is removed.
- **chore: a lint enforces the no-archeology rule, and a first sweep lands it green** (#1269)
  check-emit-deadline's red message no longer cites an issue number.
  Migration: none.
  run.sh's --max-continuations refusal and its must-show smoke
  message no longer cite an issue number or a decision id.
  Migration: none.
- **fix(design-toolkit): design-faithful commits through dev-pipeline's bot-commit.sh** (#1309)
  design-faithful commits through dev-pipeline's bot-commit.sh, so
  its commits carry the configured bot identity instead of a hand-typed one.
  Migration: none.

### `dev-pipeline` 17.13.1 → 18.0.0

- **feat(dev-pipeline): the verdict's machine line lists each finding and counts other reviewers' comments** (#1210)
  the joined verdict's plain-vs-lane machine line is now v3. It lists
  each finding of both reviews, capped at 150, and records other_comments: the
  comments other reviewers had on the PR when the review started, read by the
  new tools/other-comments.sh. Route paths such as app/users/[id]/page.tsx are
  read whole, so two route files at one line no longer pair.
  Migration: none. Every v2 field keeps its name and meaning.
- **feat(review-toolkit): review-lead offers to post its report on the PR as a pending review** (#1213)
  review-lead writes `reviewed: <sha>` as line 2 of its report and,
  after a review of a branch with an open PR, offers to post the report on that
  PR as a pending review under your own gh account. A void round no longer runs
  the join; it shows the blind review alone.
  Migration: none.
  review-lead checks the PR head and commits before it offers to
  post a report, and a PR with more than 250 commits can take a review of
  its head.
  Migration: none.
- **chore(dev-pipeline): remove tools with no caller, the unused selftest pass cache and two prose lints** (#1221)
  dev-pipeline no longer ships tools/predecessor-gate.sh,
  tools/checked-call.sh or hooks.md, and review-toolkit no longer ships
  workflows/tool-discipline-probe.mjs. No skill, agent or lane step called
  any of them. The hooks.json description now states which commit commands
  each matcher catches.
  Migration: a consumer script that calls predecessor-gate.sh or sources
  checked-call.sh must keep its own copy; no other action.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.
- **chore: strip origin stories and ticket ids from runtime script comments** (#1226)
- **feat(dev-pipeline)!: remove the reviewers.default config key** (#1243)
  reviewers.default is removed. config-lint and doctor reject a
  config that carries it, and the config grill no longer reports it.
  Migration: delete reviewers.default from .claude/second-shift.config.json
  (docs/migrations/v2-to-v3.md, "Dead-key removal").
  **BREAKING:** a config that sets reviewers.default now fails config-lint and /second-shift:doctor.
- **feat(dev-pipeline,intake-toolkit): the build and intake follow design.provider** (#1246)
  on a `design.provider: "claude-design"` repo, a build on a ticket
  with design frames follows the design-faithful sequence, and the build and
  review sessions are granted DesignSync, not the Figma MCP servers. Intake
  runs `figma-faithful-spec` when a figma.com link is the input on a
  `design.provider: "figma"` repo.
  Migration: none.
- **fix(dev-pipeline): config-lint names a non-object group instead of printing OK** (#1250)
  config-lint (run by doctor and onboard) rejects configs it
  used to pass: a non-object group, list entries of the wrong type, an
  empty commands map, unknown keys in reviewers.add items, a liveRender
  command without {out} and a smokeCommand without {route} and
  {mustShow}. /dev-pipeline:run refuses a configVersion newer than 3.
  Migration: a config that linted OK may now fail. Run doctor or
  config-lint.sh on your .claude/second-shift.config.json and fix each
  line it names; the schema shows the expected shape.
- **feat(dev-pipeline,second-shift)!: retire paths.pipelineStateDir, and the plan-mode hook reads Claude Code's plans directory** (#1261)
  paths.pipelineStateDir is removed; the run always reads the
  intake receipt and writes its logs under .claude/pipeline-state, and
  config-lint and doctor reject a config that carries the key. The
  plan-mode ledger gate scans Claude Code's plansDirectory (default
  ~/.claude/plans) instead of paths.plansDir, and reads the injected
  planFilePath.
  Migration: delete paths.pipelineStateDir from
  .claude/second-shift.config.json (docs/migrations/v2-to-v3.md,
  "Dead-key removal"); if it pointed elsewhere, move any run logs you keep
  into .claude/pipeline-state. If you set paths.plansDir so the plan-mode
  gate would find your plan files, set Claude Code's plansDirectory
  instead.
  **BREAKING:** a config that sets paths.pipelineStateDir now fails config-lint and /second-shift:doctor, and /dev-pipeline:run ignores it.
- **fix(dev-pipeline): the lane stops on a pause-and-ask region** (#1262)
  a lane build no longer decides a row parked under a
  pause-and-ask open region. It stops, and the run ends with the new
  terminal build-paused (exit 1) naming the region and the build's
  question. A review that scores a user-delegated edit of such a row
  anything but violated does not bind. The review input lists edits to
  the session files the review loads from the head (.claude/settings*.json,
  .mcp.json, CLAUDE.md, .claude/rules, agents, skills, commands,
  output-styles and hooks), and the review asks for the row or criterion
  that authorized each.
  Migration: a queued ticket whose record parks a row under a
  pause-and-ask region used to run to a PR and may now stop. Answer the
  region at intake before launching, or after a build-paused stop write
  the answer into the row with provenance user-answered on the lane
  branch and re-launch with --resume. A wrapper that routes on the slug
  needs a build-paused arm; exit 1 already means stopped for a human.
- **fix(dev-pipeline): the lane review picks its design-fidelity reviewer by the rule the build follows** (#1265)
  the lane review now dispatches the same design-fidelity reviewer
  family as the build follows: an unset design.provider gets
  figma-faithful-reviewer (it got design-faithful-reviewer), and a handoff
  URL in the record no longer overrides the configured provider.
  Migration: none for a repo with design.provider set and a matching handoff
  URL. A repo with no provider that wants design-faithful-reviewer sets
  design.provider to claude-design.
- **fix(dev-pipeline): the joined verdict drops the question mark from a blind blocker's "Ready to merge?"** (#1306)
  a blind blocker that quotes "Ready to merge?" no longer makes the
  joined verdict fail the verdict grammar and respawn the review.
  Migration: none.
- **docs(dev-pipeline,review-toolkit): four doc sentences say what the scheduler and the bench do** (#1290)
  the tracker adapter README now says that tracker.writes: false only
  withholds the Atlassian write tools, not the github claim and comments.
  Migration: none.
- **refactor(dev-pipeline): drop branch-prefix.sh's unused sourced API** (#1296)
- **fix(dev-pipeline): the lane reads the record commit as pushed, whatever replace ref the checkout carries** (#1294)
  the lane, the review skill and the blind review read commits
  with replace refs off, so a replace ref in the lane worktree or its main
  checkout no longer changes the record, the changed-file list or the
  review diffs read from the record's first commit.
  Migration: none.
- **chore: a lint enforces the no-archeology rule, and a first sweep lands it green** (#1269)
  check-emit-deadline's red message no longer cites an issue number.
  Migration: none.
  run.sh's --max-continuations refusal and its must-show smoke
  message no longer cite an issue number or a decision id.
  Migration: none.
- **chore(dev-pipeline,review-toolkit): the files held back for open pull requests lose their ticket ids** (#1340)
- **fix(dev-pipeline): the type-check commit gate skips commands that are not a git commit** (#1321)
  the pre-commit type-check hook no longer runs the type-check, or
  denies, on Bash commands that do not invoke git commit.
  Migration: none.
- **fix(dev-pipeline): the lane finds the record commit in the history as pushed, whatever shallow or grafts file the checkout holds** (#1339)
  a shallow fetch or an info/grafts file in the lane checkout no
  longer changes which commit the run reads as the record; a shallow clone
  whose history below the record commit is not local stops the run with
  env-shallow-history, fixed by git fetch --unshallow.
  Migration: none.
- **fix(dev-pipeline): claim-issue rolls back the claimed label when the queue-label removal fails** (#1300)
  a claim whose queue-label removal fails now rolls back the claimed
  label and stops the run, instead of reporting success with both labels on the issue.
  Migration: none.
- **fix(dev-pipeline): run.sh tells handoff and joined-review sessions what is true on their paths** (#1338)
  a /dev-pipeline:build handoff prompt tells the session to run each
  command from the worktree, a re-entered handoff gates on the committed
  record's checks, and a joined-review re-spawn is told its draft was never
  posted.
  Migration: none.

### `intake-toolkit` 8.7.1 → 8.8.0

- **chore(review-toolkit)!: remove the retired plan archive, the ablation evidence and the evals that cannot run** (#1222)
  review-toolkit no longer ships the review-lead-synth agent or the
  plan-reviewer, review-lead and security-reviewer evals, and intake-toolkit no
  longer ships the intake-orchestrator eval; none of them could run as shipped.
  review-lead drops synthesis-only mode and always runs its own reviewer
  fan-out. The planted code-review bench drops the blind-prove arm and its
  probe, bound-probe and compare subcommands.
  Migration: a caller that handed review-lead pre-dispatched findings invokes
  review-lead normally instead and lets it dispatch the reviewers.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.
- **fix(intake-toolkit): accept a ticket-sourced answer on an intent row** (#1249)
  a receipt row of kind `intent` may now carry `ticket-sourced`
  provenance, so an answer the operator gave in a ticket comment passes
  `ledger-lint.sh --receipt` without being relabeled. The row must still cite
  the comment by URL.
  Migration: none.
- **feat(dev-pipeline,intake-toolkit): the build and intake follow design.provider** (#1246)
  on a `design.provider: "claude-design"` repo, a build on a ticket
  with design frames follows the design-faithful sequence, and the build and
  review sessions are granted DesignSync, not the Figma MCP servers. Intake
  runs `figma-faithful-spec` when a figma.com link is the input on a
  `design.provider: "figma"` repo.
  Migration: none.
- **feat(dev-pipeline,second-shift)!: retire paths.pipelineStateDir, and the plan-mode hook reads Claude Code's plans directory** (#1261)
  paths.pipelineStateDir is removed; the run always reads the
  intake receipt and writes its logs under .claude/pipeline-state, and
  config-lint and doctor reject a config that carries the key. The
  plan-mode ledger gate scans Claude Code's plansDirectory (default
  ~/.claude/plans) instead of paths.plansDir, and reads the injected
  planFilePath.
  Migration: delete paths.pipelineStateDir from
  .claude/second-shift.config.json (docs/migrations/v2-to-v3.md,
  "Dead-key removal"); if it pointed elsewhere, move any run logs you keep
  into .claude/pipeline-state. If you set paths.plansDir so the plan-mode
  gate would find your plan files, set Claude Code's plansDirectory
  instead.
- **chore: a lint enforces the no-archeology rule, and a first sweep lands it green** (#1269)
  check-emit-deadline's red message no longer cites an issue number.
  Migration: none.
  run.sh's --max-continuations refusal and its must-show smoke
  message no longer cite an issue number or a decision id.
  Migration: none.
- **feat(intake-toolkit): the last implementability-probe round reads the finished record and checks it against the ticket's criteria** (#1348)
  the implementability probe's last round at intake exit reads
  the finished decision record with the ticket body, and reports each
  ticket acceptance criterion as covered, departed or absent, plus any
  AC-n whose meaning differs from the ticket's. Gaps become operator
  questions or declared open regions before the lint.
  Migration: none.
- **feat(intake-toolkit): under a jira tracker, intake reads the story's parent and its sibling stories as context** (#1349)
  under a jira tracker, intake reads the issue's parent ticket and
  its sibling stories as context, and asks the operator where a decision
  contradicts the parent's text.
  Migration: none.
- **fix(intake-toolkit): dup-scan's verdicts no longer tell intake to queue the ticket** (#1334)
  dup-scan's candidate report no longer says "queue it"; its
  three verdicts are ledger outcomes, and queueing follows the intake
  receipt's rule.
  Migration: none.
- **feat(intake-toolkit): a caller-facing surface is a contract whose row states its inputs, outputs and errors** (#1353)
  an intake receipt can mark a caller-facing surface `contract (D-n)`;
  ledger-lint.sh --receipt then requires the cited row to state Inputs:,
  Outputs: and Errors:, refuses an open cited row, and checks that each
  `cited (convention|adr)` path in it exists in the repo.
  Migration: none. Existing receipts carry no contract row and lint as before.

### `review-toolkit` 11.9.0 → 12.0.0

- **feat(dev-pipeline): the verdict's machine line lists each finding and counts other reviewers' comments** (#1210)
  the joined verdict's plain-vs-lane machine line is now v3. It lists
  each finding of both reviews, capped at 150, and records other_comments: the
  comments other reviewers had on the PR when the review started, read by the
  new tools/other-comments.sh. Route paths such as app/users/[id]/page.tsx are
  read whole, so two route files at one line no longer pair.
  Migration: none. Every v2 field keeps its name and meaning.
- **feat(review-toolkit): review-lead offers to post its report on the PR as a pending review** (#1213)
  review-lead writes `reviewed: <sha>` as line 2 of its report and,
  after a review of a branch with an open PR, offers to post the report on that
  PR as a pending review under your own gh account. A void round no longer runs
  the join; it shows the blind review alone.
  Migration: none.
  review-lead checks the PR head and commits before it offers to
  post a report, and a PR with more than 250 commits can take a review of
  its head.
  Migration: none.
- **chore(dev-pipeline): remove tools with no caller, the unused selftest pass cache and two prose lints** (#1221)
  dev-pipeline no longer ships tools/predecessor-gate.sh,
  tools/checked-call.sh or hooks.md, and review-toolkit no longer ships
  workflows/tool-discipline-probe.mjs. No skill, agent or lane step called
  any of them. The hooks.json description now states which commit commands
  each matcher catches.
  Migration: a consumer script that calls predecessor-gate.sh or sources
  checked-call.sh must keep its own copy; no other action.
- **chore(review-toolkit)!: remove the retired plan archive, the ablation evidence and the evals that cannot run** (#1222)
  review-toolkit no longer ships the review-lead-synth agent or the
  plan-reviewer, review-lead and security-reviewer evals, and intake-toolkit no
  longer ships the intake-orchestrator eval; none of them could run as shipped.
  review-lead drops synthesis-only mode and always runs its own reviewer
  fan-out. The planted code-review bench drops the blind-prove arm and its
  probe, bound-probe and compare subcommands.
  Migration: a caller that handed review-lead pre-dispatched findings invokes
  review-lead normally instead and lets it dispatch the reviewers.
  **BREAKING:** review-toolkit no longer ships the review-lead-synth agent, and review-lead no longer has synthesis-only mode. A caller that handed review-lead pre-dispatched findings invokes it normally instead.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.
- **chore: strip origin stories and ticket ids from runtime script comments** (#1226)
- **feat(dev-pipeline)!: remove the reviewers.default config key** (#1243)
  reviewers.default is removed. config-lint and doctor reject a
  config that carries it, and the config grill no longer reports it.
  Migration: delete reviewers.default from .claude/second-shift.config.json
  (docs/migrations/v2-to-v3.md, "Dead-key removal").
- **chore(review-toolkit,design-toolkit)!: remove the eval kit's mock runner and the design-toolkit evals** (#1245)
  review-toolkit's agent-eval-kit is now a helper library for
  the code-review bench; run-eval.py no longer runs an eval and the
  fake-gh shim is gone. design-toolkit no longer ships evals/.
  Migration: none in the repo. An out-of-tree eval that invoked
  run-eval.py as a runner must keep its own copy from an earlier release.
  **BREAKING:** run-eval.py is no longer a runnable eval harness, the fake-gh shim is removed, and plugins/design-toolkit/evals/ is deleted.
- **chore(review-toolkit)!: remove the substantial panel and the pipeline default panel** (#1248)
  the review fan-out (`code-review.mjs`) no longer takes `panel`
  or `requiredSeats` and always returns `reviewers[]`; `/review-toolkit:review-lead`
  no longer has a pipeline default panel, so its routing table applies to
  every invocation.
  Migration: a caller of `code-review.mjs` that passed `requiredSeats` adds
  those names to `reviewers`, drops `panel`, and reads `reviewers[]` where
  it read `seats[]`. A `/review-toolkit:review-lead` invocation that
  declared the pipeline default panel drops the declaration and its opt-in
  and decline names.
  **BREAKING:** code-review.mjs ignores `panel` and `requiredSeats` and never returns `seats[]`; review-lead ignores a declared pipeline default panel.
- **fix(intake-toolkit): accept a ticket-sourced answer on an intent row** (#1249)
  a receipt row of kind `intent` may now carry `ticket-sourced`
  provenance, so an answer the operator gave in a ticket comment passes
  `ledger-lint.sh --receipt` without being relabeled. The row must still cite
  the comment by URL.
  Migration: none.
- **fix(review-toolkit): the scope-completeness reviewer scores an intent row answered in a ticket comment** (#1255)
  the scope-completeness reviewer scores every intent row of a
  decision record, including one whose provenance is ticket-sourced.
  Migration: none.
- **fix(review-toolkit): the planted bench's jest overlay passes config-lint, and the corpus check lints every overlay** (#1257)
- **chore(review-toolkit)!: remove unit-test-plan-reviewer and stall-probe, and reduce mutation-review to advisory** (#1258)
  review-toolkit no longer ships the unit-test-plan-reviewer
  agent or the stall-probe workflow. unit-test-mutation-reviewer has one
  mode, advisory, and no longer documents the propose-only output; the
  mutation-review skill no longer describes a propose and execute protocol.
  doc-updater is dispatched as an agent; there is no slash command.
  Migration: a caller that dispatched unit-test-plan-reviewer runs
  plan-reviewer instead; a caller that requested propose-only mutation
  output reads the advisory verdict and findings.
  **BREAKING:** review-toolkit no longer ships the unit-test-plan-reviewer agent or the stall-probe workflow, and unit-test-mutation-reviewer drops propose-only mode.
- **fix(review-toolkit): planted overlays name test scripts their bases define** (#1260)
- **fix(review-toolkit): the planted bench's lane render names a run id in the lane's form** (#1263)
- **fix(review-toolkit): review-lead passes the reviewers and tracker config to the reviewer fan-out** (#1256)
  review-lead now passes the consumer config's reviewers and tracker groups
  to the reviewer fan-out, so configured reviewers.modelOverrides and reviewers.tierMap
  start applying to ad hoc reviews, and under tracker.type jira the scope-completeness
  reviewer is told to fetch a JIRA ticket through the Atlassian MCP instead of a GitHub
  issue through gh.
  Migration: none. A repo whose overrides name a costlier model will see ad hoc
  reviews run on it from this release.
- **fix(design-toolkit): one severity for the shared fidelity defects, and spec-fed figma-faithful keeps its token table** (#1259)
  design-faithful-reviewer files logical-versus-physical,
  arbitrary-value and hand-rolled-primitive defects as Warnings, as
  figma-faithful-reviewer does, instead of blocking merge on them.
  figma-faithful in spec-fed mode still builds the token table, the
  layout context and the step-7 plan. An absent design key is documented
  as no provider declared, not design fidelity off.
  Migration: none.
- **fix(review-toolkit): review-lead picks the design-fidelity reviewer by the rule the lane review follows** (#1288)
  the ad hoc review-lead picks its design-fidelity reviewer by
  design.provider alone, as the pipeline review does: claude-design picks
  design-faithful-reviewer, and figma or no provider picks
  figma-faithful-reviewer. A repo with no design.provider now gets
  figma-faithful-reviewer on a web-component diff where it got
  design-faithful-reviewer. A handoff URL in a decision record no longer
  changes the pick, so a record with a Claude Design URL in a repo that is
  not set to claude-design now gets figma-faithful-reviewer. A repo that sets
  design.provider: figma sees no change on a web-component diff.
  Migration: none for most repos. To keep design-faithful-reviewer, set
  design.provider to claude-design. A repo with no provider that names
  design-faithful-reviewer in reviewers.remove or reviewers.modelOverrides
  names figma-faithful-reviewer there instead.
- **docs(dev-pipeline,review-toolkit): four doc sentences say what the scheduler and the bench do** (#1290)
  the tracker adapter README now says that tracker.writes: false only
  withholds the Atlassian write tools, not the github claim and comments.
  Migration: none.
- **fix(review-toolkit): reviewer-baseline scopes its severity mapping to code-review dispatches** (#1332)
  reviewer-baseline no longer steers intake reviewers toward severity
  values the intake review workflow rejects.
  Migration: none.
- **chore: a lint enforces the no-archeology rule, and a first sweep lands it green** (#1269)
  check-emit-deadline's red message no longer cites an issue number.
  Migration: none.
  run.sh's --max-continuations refusal and its must-show smoke
  message no longer cite an issue number or a decision id.
  Migration: none.
- **chore(dev-pipeline,review-toolkit): the files held back for open pull requests lose their ticket ids** (#1340)
- **fix(review-toolkit): the lead pass reads security-rules.md, and the tier docs match the dispatch** (#1297)
  review-lead's lead pass now reads .claude/second-shift/security-rules.md
  when it owns the security dimension, and the file's presence selects
  security-reviewer; the docs now say a repo-local reviewer runs at the code
  tier unless reviewers.modelOverrides names it.
  Migration: none.
  review-lead's lead pass reads `.claude/second-shift/security-rules.md`
  when it owns the security dimension.
  Migration: none.

### `second-shift` 13.6.3 → 14.0.0

- **chore(dev-pipeline): remove tools with no caller, the unused selftest pass cache and two prose lints** (#1221)
  dev-pipeline no longer ships tools/predecessor-gate.sh,
  tools/checked-call.sh or hooks.md, and review-toolkit no longer ships
  workflows/tool-discipline-probe.mjs. No skill, agent or lane step called
  any of them. The hooks.json description now states which commit commands
  each matcher catches.
  Migration: a consumer script that calls predecessor-gate.sh or sources
  checked-call.sh must keep its own copy; no other action.
- **chore(review-toolkit)!: remove the retired plan archive, the ablation evidence and the evals that cannot run** (#1222)
  review-toolkit no longer ships the review-lead-synth agent or the
  plan-reviewer, review-lead and security-reviewer evals, and intake-toolkit no
  longer ships the intake-orchestrator eval; none of them could run as shipped.
  review-lead drops synthesis-only mode and always runs its own reviewer
  fan-out. The planted code-review bench drops the blind-prove arm and its
  probe, bound-probe and compare subcommands.
  Migration: a caller that handed review-lead pre-dispatched findings invokes
  review-lead normally instead and lets it dispatch the reviewers.
- **fix: correct wrong and duplicated instructions in shipped prompts** (#1225)
  reviewers stop being told to call StructuredOutput, and
  over-engineering findings are capped at Warning in the lead pass and
  in complexity-reviewer. The audit-toolkit settings template
  (templates/settings.audit-template.json) is removed; the plugin's
  hooks.json already wires the same hook.
  Migration: none.
- **feat(dev-pipeline)!: remove the reviewers.default config key** (#1243)
  reviewers.default is removed. config-lint and doctor reject a
  config that carries it, and the config grill no longer reports it.
  Migration: delete reviewers.default from .claude/second-shift.config.json
  (docs/migrations/v2-to-v3.md, "Dead-key removal").
- **fix(second-shift): one remedy per record scope, and the canary copies match their templates** (#1247)
  doctor prints one remedy for a drifted project- or local-scope
  record (uninstall then install), and a project-scope remedy only for a
  plugin your committed settings enable. The consent doc template names the
  bot App keys the per-engineer config file may hold.
  Migration: optional — re-render `.claude/SECOND-SHIFT.md` from the template
  to pick up the corrected per-engineer-file sentence. The doctor shim and
  unclaim script need no re-copy (the unclaim change is comments only).
- **feat(dev-pipeline,second-shift)!: retire paths.pipelineStateDir, and the plan-mode hook reads Claude Code's plans directory** (#1261)
  paths.pipelineStateDir is removed; the run always reads the
  intake receipt and writes its logs under .claude/pipeline-state, and
  config-lint and doctor reject a config that carries the key. The
  plan-mode ledger gate scans Claude Code's plansDirectory (default
  ~/.claude/plans) instead of paths.plansDir, and reads the injected
  planFilePath.
  Migration: delete paths.pipelineStateDir from
  .claude/second-shift.config.json (docs/migrations/v2-to-v3.md,
  "Dead-key removal"); if it pointed elsewhere, move any run logs you keep
  into .claude/pipeline-state. If you set paths.plansDir so the plan-mode
  gate would find your plan files, set Claude Code's plansDirectory
  instead.
  **BREAKING:** a config that sets paths.pipelineStateDir now fails config-lint and /second-shift:doctor, and /dev-pipeline:run ignores it.
- **fix(design-toolkit): one severity for the shared fidelity defects, and spec-fed figma-faithful keeps its token table** (#1259)
  design-faithful-reviewer files logical-versus-physical,
  arbitrary-value and hand-rolled-primitive defects as Warnings, as
  figma-faithful-reviewer does, instead of blocking merge on them.
  figma-faithful in spec-fed mode still builds the token table, the
  layout context and the step-7 plan. An absent design key is documented
  as no provider declared, not design fidelity off.
  Migration: none.
- **fix(review-toolkit): review-lead picks the design-fidelity reviewer by the rule the lane review follows** (#1288)
  the ad hoc review-lead picks its design-fidelity reviewer by
  design.provider alone, as the pipeline review does: claude-design picks
  design-faithful-reviewer, and figma or no provider picks
  figma-faithful-reviewer. A repo with no design.provider now gets
  figma-faithful-reviewer on a web-component diff where it got
  design-faithful-reviewer. A handoff URL in a decision record no longer
  changes the pick, so a record with a Claude Design URL in a repo that is
  not set to claude-design now gets figma-faithful-reviewer. A repo that sets
  design.provider: figma sees no change on a web-component diff.
  Migration: none for most repos. To keep design-faithful-reviewer, set
  design.provider to claude-design. A repo with no provider that names
  design-faithful-reviewer in reviewers.remove or reviewers.modelOverrides
  names figma-faithful-reviewer there instead.
- **fix(second-shift): the re-onboard diff guard retires lintAutofixes, reviewers.default and paths.pipelineStateDir** (#1299)
  re-onboarding a configVersion 2 config no longer blocks on
  commands.<id>.lintAutofixes, reviewers.default or paths.pipelineStateDir;
  they are listed as retired keys instead of deltas to restore.
  Migration: none.
- **docs(second-shift): the consent inventory names the plain review, the intake probe and library-conformance** (#1322)
  the consent inventory (SECOND-SHIFT.md) names the record-blind plain
  review session and the scheduler's joined verdict post, the intake-toolkit
  implementability-probe agent and the design-toolkit library-conformance skill.
  Migration: none.
- **chore: a lint enforces the no-archeology rule, and a first sweep lands it green** (#1269)
  check-emit-deadline's red message no longer cites an issue number.
  Migration: none.
  run.sh's --max-continuations refusal and its must-show smoke
  message no longer cite an issue number or a decision id.
  Migration: none.
- **feat(intake-toolkit): the last implementability-probe round reads the finished record and checks it against the ticket's criteria** (#1348)
  the implementability probe's last round at intake exit reads
  the finished decision record with the ticket body, and reports each
  ticket acceptance criterion as covered, departed or absent, plus any
  AC-n whose meaning differs from the ticket's. Gaps become operator
  questions or declared open regions before the lint.
  Migration: none.
- **fix(second-shift): the unclaim step releases the run-state labels on github whatever tracker.writes says** (#1336)
  the unclaim-on-close step now releases the claimed and queue labels on a github tracker with `tracker.writes: false`, instead of exiting as a no-op and leaving the claimed label on every closed issue.
  Migration: a github repo with `tracker.writes: false` that took the unclaim workflow re-copies `templates/consumer/second-shift-unclaim.sh` to `.claude/tools/second-shift-unclaim.sh`; every other repo needs nothing.
- **fix(second-shift): onboard drafts a non-rewriting format check and resolves config-lint from this repo's install record** (#1305)
  onboard no longer drafts a rewriting format script as a blocking check, and
  onboard's config-lint step and doctor --report read the plugin install that loads in this
  repo rather than whichever record was updated last.
  Migration: none.

## v17.14.1

### `dev-pipeline` 17.13.0 → 17.13.1

- **fix(dev-pipeline): an approve leaves the PR a draft for the operator (#1207)** (#1207)
  an approving review no longer marks the lane PR ready for
  review; it stays a draft until the operator marks it ready.
  Migration: mark an approved lane PR ready by hand before merging.

### `second-shift` 13.6.2 → 13.6.3

- **fix(dev-pipeline): an approve leaves the PR a draft for the operator (#1207)** (#1207)
  an approving review no longer marks the lane PR ready for
  review; it stays a draft until the operator marks it ready.
  Migration: mark an approved lane PR ready by hand before merging.

## v17.14.0

### `dev-pipeline` 17.12.0 → 17.13.0

- **fix(review): a structure the ticket prescribes is not a requirement, and over-engineering is always a finding (#1193)** (#1193)
  reviews no longer flag a missing internal structure that a
  ticket's scope or prose prescribed, and raise over-engineering as a
  finding instead of a prose remark: in the plain review, the lane
  verdict, review-lead's report and scope-completeness-reviewer.
  Acceptance criteria stay binding.
  Migration: none.
- **feat: review verdicts and reports name the release that reviewed them (#1195)** (#1195)
  pipeline verdicts and standalone review-lead reports carry a
  'reviewed-by:' line naming the second-shift release, e.g.
  'reviewed-by: second-shift run <id> (v17.13.0)'. A plugin installed before
  release stamps existed writes the line without a version.
  Migration: none.
- **fix(dev-pipeline): grant a check led by NAME=value words as it is typed (#1200)** (#1200)
  a configured check that starts with `NAME=value` assignments is now granted to the BUILD session as typed, so the build can run it instead of being denied.
  Migration: none.
- **fix(dev-pipeline): format the decision record before its first commit (#1199)** (#1199)
  the decision record's first commit is formatted by the consumer's locally installed prettier when the main checkout has one, so a format gate over changed files no longer fails on the record. With no local prettier the record is committed as before.
  Migration: none.
- **fix(dev-pipeline): an exit-format runner that cannot start is red (#1198)** (#1198)
  under a `format: exit` test runner, fails-without-the-change reds on exit 126 or 127 and names the runner and the code, instead of counting a runner that never started as a failing test. A tagged test that itself runs something the change adds must fail on the record commit's tree with another exit code.
  Migration: none.

### `intake-toolkit` 8.7.0 → 8.7.1

- **fix(intake): stage files and the interview protocol are read whole (#1196)** (#1196)
  /intake-toolkit:intake now tells the agent to read each stage
  file and the plan-interview protocol whole with the Read tool, never
  through a sed script or other command-string read.
  Migration: none.

### `review-toolkit` 11.8.0 → 11.9.0

- **fix(review): a structure the ticket prescribes is not a requirement, and over-engineering is always a finding (#1193)** (#1193)
  reviews no longer flag a missing internal structure that a
  ticket's scope or prose prescribed, and raise over-engineering as a
  finding instead of a prose remark: in the plain review, the lane
  verdict, review-lead's report and scope-completeness-reviewer.
  Acceptance criteria stay binding.
  Migration: none.
- **feat: review verdicts and reports name the release that reviewed them (#1195)** (#1195)
  pipeline verdicts and standalone review-lead reports carry a
  'reviewed-by:' line naming the second-shift release, e.g.
  'reviewed-by: second-shift run <id> (v17.13.0)'. A plugin installed before
  release stamps existed writes the line without a version.
  Migration: none.
- **fix(review-toolkit): the planted corpus check rejects two cases on one instance (#1197)** (#1197)

## v17.13.0

### `dev-pipeline` 17.11.2 → 17.12.0

- **feat: built-by names its release; intake and the blind review guard against over-engineering (#1188)** (#1188)
  a pipeline PR's built-by line names the second-shift release its
  dev-pipeline shipped in, e.g. 'built-by: second-shift run <id> (v17.13.0)'.
  A plugin installed before this release carries no stamp and keeps the bare line.
  Migration: none.
  the blind review flags over-engineering the change introduced, and
  intake (spec review and the interview) recommends against refactors and
  abstractions no present caller or requirement needs.
  Migration: none.
  the verdict comment's lane vs blind block groups its pairs under one
  line per outcome, each pair on a single line that starts with its site.
  Migration: none.
  the verdict comment no longer quotes a blind review that found nothing.
  Migration: none.
  an abstraction, layer, option or generalization no present caller
  needs is flagged even when the ticket or the decision record prescribes it,
  with the prescribing decision quoted, on lane and ad hoc reviews alike.
  Migration: none.
  the over-engineering rule no longer flags a surface the ticket
  requires, such as a config key a consumer repo uses, for lacking a caller
  in the checkout.
  Migration: none.

### `intake-toolkit` 8.6.0 → 8.7.0

- **feat: built-by names its release; intake and the blind review guard against over-engineering (#1188)** (#1188)
  a pipeline PR's built-by line names the second-shift release its
  dev-pipeline shipped in, e.g. 'built-by: second-shift run <id> (v17.13.0)'.
  A plugin installed before this release carries no stamp and keeps the bare line.
  Migration: none.
  the blind review flags over-engineering the change introduced, and
  intake (spec review and the interview) recommends against refactors and
  abstractions no present caller or requirement needs.
  Migration: none.
  the verdict comment's lane vs blind block groups its pairs under one
  line per outcome, each pair on a single line that starts with its site.
  Migration: none.
  the verdict comment no longer quotes a blind review that found nothing.
  Migration: none.
  an abstraction, layer, option or generalization no present caller
  needs is flagged even when the ticket or the decision record prescribes it,
  with the prescribing decision quoted, on lane and ad hoc reviews alike.
  Migration: none.
  the over-engineering rule no longer flags a surface the ticket
  requires, such as a config key a consumer repo uses, for lacking a caller
  in the checkout.
  Migration: none.

### `review-toolkit` 11.7.1 → 11.8.0

- **feat: built-by names its release; intake and the blind review guard against over-engineering (#1188)** (#1188)
  a pipeline PR's built-by line names the second-shift release its
  dev-pipeline shipped in, e.g. 'built-by: second-shift run <id> (v17.13.0)'.
  A plugin installed before this release carries no stamp and keeps the bare line.
  Migration: none.
  the blind review flags over-engineering the change introduced, and
  intake (spec review and the interview) recommends against refactors and
  abstractions no present caller or requirement needs.
  Migration: none.
  the verdict comment's lane vs blind block groups its pairs under one
  line per outcome, each pair on a single line that starts with its site.
  Migration: none.
  the verdict comment no longer quotes a blind review that found nothing.
  Migration: none.
  an abstraction, layer, option or generalization no present caller
  needs is flagged even when the ticket or the decision record prescribes it,
  with the prescribing decision quoted, on lane and ad hoc reviews alike.
  Migration: none.
  the over-engineering rule no longer flags a surface the ticket
  requires, such as a config key a consumer repo uses, for lacking a caller
  in the checkout.
  Migration: none.

## v17.12.2

### `dev-pipeline` 17.11.1 → 17.11.2

- **fix(dev-pipeline): the lane vs blind block lists each pair instead of a table (#1186)** (#1186)
  the verdict comment's folded lane vs blind block lists each paired finding on its own
  lines instead of a four-column table that GitHub squeezed into one-word columns.
  Migration: none.

## v17.12.1

### `dev-pipeline` 17.11.0 → 17.11.1

- **fix(dev-pipeline): let the plain review look up the Jira cloudId it needs (#1183)** (#1183)
  a plain review started with --jira-key can now fetch its ticket; it was denied the
  getAccessibleAtlassianResources cloudId lookup and always reviewed without the ticket.
  Migration: none.

### `review-toolkit` 11.7.0 → 11.7.1

- **fix(dev-pipeline): let the plain review look up the Jira cloudId it needs (#1183)** (#1183)
  a plain review started with --jira-key can now fetch its ticket; it was denied the
  getAccessibleAtlassianResources cloudId lookup and always reviewed without the ticket.
  Migration: none.
- **fix(review-toolkit): hold the scope gate to what the PR claims of its ticket (#1184)** (#1184)
  the scope-completeness gate no longer blocks a PR that links its ticket without a
  closing keyword (Relates to, Part of) on ticket items the PR does not attempt; it lists them as
  not delivered by this PR. Closing PRs keep the whole-ticket gate.
  Migration: none.

## v17.12.0

### `dev-pipeline` 17.10.0 → 17.11.0

- **feat(dev-pipeline): the lane vs blind block compares every finding side by side (#1181)** (#1181)
  the joined verdict and review-lead report call the record-blind
  review "blind" ([blind], [lane+blind], `dev: lane vs blind`), and the folded
  block compares every finding of both reviews in a table (outcome, site, both
  texts), quotes the blind review's draft, and adds an outcome matrix to its
  plain-vs-lane machine line; a located ticket-unavailable note is now read as
  a review without the ticket.
  Migration: none. Scripts reading the machine line keep every existing key;
  scripts matching the [plain] tags, the block's old bullet lines or its
  summary must match [blind] and the prefix `dev: lane vs blind`.

### `review-toolkit` 11.6.0 → 11.7.0

- **feat(dev-pipeline): the lane vs blind block compares every finding side by side (#1181)** (#1181)
  the joined verdict and review-lead report call the record-blind
  review "blind" ([blind], [lane+blind], `dev: lane vs blind`), and the folded
  block compares every finding of both reviews in a table (outcome, site, both
  texts), quotes the blind review's draft, and adds an outcome matrix to its
  plain-vs-lane machine line; a located ticket-unavailable note is now read as
  a review without the ticket.
  Migration: none. Scripts reading the machine line keep every existing key;
  scripts matching the [plain] tags, the block's old bullet lines or its
  summary must match [blind] and the prefix `dev: lane vs blind`.

## v17.11.0

### `dev-pipeline` 17.9.0 → 17.10.0

- **feat(dev-pipeline): the lane review runs a record-blind plain review beside it and posts one joined verdict (#1177)** (#1177)
  /dev-pipeline:run's review is now joined by default. A plain
  review, blind to the decision record, runs in parallel with the lane
  review. The scheduler posts one verdict that merges their blockers and ends
  with a folded lane-vs-plain summary. Each review spends one more session,
  about +1 plain review's cost, with no added wall time beyond the longer of
  the two. verdict-check.sh rejects a verdict that repeats a finding id.
  Under tracker.type jira the joined review stays off.
  Migration: to keep the lane-only review, set `"run": { "joinedReview": false }`
  in .claude/second-shift.config.json (or RUN_JOINED_REVIEW=false).
  the joined review is no longer off under tracker.type jira. With
  no ticket body to hand it, the plain review reviews the diff alone, and the
  verdict's lane-vs-plain block says so.
  Migration: none.
  under tracker.type jira, the joined review's plain session reads
  the ticket itself through the read-only getJiraIssue tool instead of
  reviewing the diff alone.
  Migration: none.
  the joined review's plain session is always denied Atlassian
  write tools and reads of Claude Code transcripts, and it no longer loads
  the PR's own .claude/, .mcp.json or CLAUDE.local.md. A plain blocker no
  longer reuses a lane blocker's id.
  Migration: none.
  the joined review merges a lane and a plain blocker on an
  extensionless file (Makefile:12, Dockerfile:3) into one finding.
  Migration: none.
- **feat(review): review-lead and /dev-pipeline:review run the plain review beside them (#1178)** (#1178)
  /review-toolkit:review-lead and /dev-pipeline:review run a
  record-blind plain review in parallel and join its blockers into the report
  or verdict, with a folded dev: lane vs plain block, on by default.
  review-lead needs the dev-pipeline plugin installed for it; without it the
  report says so and stands alone.
  Migration: set "run": { "joinedReview": false } in
  .claude/second-shift.config.json to keep both skills as they were.
  the review skills' plain review obeys RUN_JOINED_REVIEW like the
  lane, and its dev block reports an unknown wall time as "? s".
  Migration: none.
  /review-toolkit:review-lead and /dev-pipeline:review now really
  run their plain review: the skills' steps no longer depend on shell
  variables, which the Bash tool does not keep between calls. Their plain
  session is denied the Atlassian write tools and Claude transcript dirs, and
  never loads the PR's own .claude/, .mcp.json or CLAUDE.local.md.
  Migration: none.

### `review-toolkit` 11.5.0 → 11.6.0

- **feat(dev-pipeline): the lane review runs a record-blind plain review beside it and posts one joined verdict (#1177)** (#1177)
  /dev-pipeline:run's review is now joined by default. A plain
  review, blind to the decision record, runs in parallel with the lane
  review. The scheduler posts one verdict that merges their blockers and ends
  with a folded lane-vs-plain summary. Each review spends one more session,
  about +1 plain review's cost, with no added wall time beyond the longer of
  the two. verdict-check.sh rejects a verdict that repeats a finding id.
  Under tracker.type jira the joined review stays off.
  Migration: to keep the lane-only review, set `"run": { "joinedReview": false }`
  in .claude/second-shift.config.json (or RUN_JOINED_REVIEW=false).
  the joined review is no longer off under tracker.type jira. With
  no ticket body to hand it, the plain review reviews the diff alone, and the
  verdict's lane-vs-plain block says so.
  Migration: none.
  under tracker.type jira, the joined review's plain session reads
  the ticket itself through the read-only getJiraIssue tool instead of
  reviewing the diff alone.
  Migration: none.
  the joined review's plain session is always denied Atlassian
  write tools and reads of Claude Code transcripts, and it no longer loads
  the PR's own .claude/, .mcp.json or CLAUDE.local.md. A plain blocker no
  longer reuses a lane blocker's id.
  Migration: none.
  the joined review merges a lane and a plain blocker on an
  extensionless file (Makefile:12, Dockerfile:3) into one finding.
  Migration: none.
- **feat(review): review-lead and /dev-pipeline:review run the plain review beside them (#1178)** (#1178)
  /review-toolkit:review-lead and /dev-pipeline:review run a
  record-blind plain review in parallel and join its blockers into the report
  or verdict, with a folded dev: lane vs plain block, on by default.
  review-lead needs the dev-pipeline plugin installed for it; without it the
  report says so and stands alone.
  Migration: set "run": { "joinedReview": false } in
  .claude/second-shift.config.json to keep both skills as they were.
  the review skills' plain review obeys RUN_JOINED_REVIEW like the
  lane, and its dev block reports an unknown wall time as "? s".
  Migration: none.
  /review-toolkit:review-lead and /dev-pipeline:review now really
  run their plain review: the skills' steps no longer depend on shell
  variables, which the Bash tool does not keep between calls. Their plain
  session is denied the Atlassian write tools and Claude transcript dirs, and
  never loads the PR's own .claude/, .mcp.json or CLAUDE.local.md.
  Migration: none.

## v17.10.2

### `second-shift` 13.6.1 → 13.6.2

- **chore(second-shift): listing fields and links for the plugin directory (#1173)** (#1173)
  the second-shift plugin's description is rewritten in plain words,
  and it now declares a display name, keywords and homepage, repository,
  documentation and support links.
  Migration: none.

## v17.10.1

### `second-shift` 13.6.0 → 13.6.1

- **chore(second-shift): ready the directory listing — icon and credential-hold fixes (#1171)** (#1171)
  the second-shift plugin ships an icon.
  Migration: none.

## v17.10.0

### `intake-toolkit` 8.5.0 → 8.6.0

- **feat(second-shift): ready the second-shift plugin for Anthropic's plugin directory (#1169)** (#1169)
  each plugin ships a README and declares its MIT license in
  plugin.json; a `stable` tag now marks the latest release.
  Migration: none.

### `second-shift` 13.5.0 → 13.6.0

- **feat(second-shift): ready the second-shift plugin for Anthropic's plugin directory (#1169)** (#1169)
  each plugin ships a README and declares its MIT license in
  plugin.json; a `stable` tag now marks the latest release.
  Migration: none.

## v17.9.0

### `dev-pipeline` 17.8.0 → 17.9.0

- **fix(dev-pipeline): review refuses a PR that names no decision record (#1151)** (#1151)
  /dev-pipeline:review refuses a PR whose body names no
  decision record (not a lane PR), in one line, and does nothing else.
  Migration: none.
- **feat(dev-pipeline): the lane review scores a where-the-rule-applies row against every caller (#1156)** (#1156)
  the lane review scores a record row that says where a rule
  applies against every caller in the repository at the head. A caller left
  outside the rule makes the row violated and files a blocker at that caller.
  Migration: none.
- **test(dev-pipeline): run-rows-selftest no longer re-runs the repo-only lockstep checker (#1168)** (#1168)

### `review-toolkit` 11.4.0 → 11.5.0

- **feat(review-toolkit): the planted bench probes a case's code before and after its change (#1150)** (#1150)
  `planted.py probe <case> --cmd '<bash>'` runs a command in a planted
  case's code before and after its change and reports DIFFERS, SAME or UNPROVEN.
  Migration: none.
- **feat(review-toolkit): the planted bench runs a three-stage blind-prove review arm (#1153)** (#1153)
  the planted bench gains a blind-prove arm: `planted.py run
  --arm blind-prove` runs hunt, prove, the probes and intent per case-run,
  with a $3 cost cap that --max-cost overrides, and writes its own
  changelog row with each stage's model.
  Migration: planted/run.sh no longer requires REVIEWER_MODEL; the plain
  and lane arms still refuse to run without it.
- **feat(review-toolkit): the blind-prove arm blocks an unexcused proven difference, and planted.py compare sets it beside plain (#1154)** (#1154)
  the planted bench's blind-prove arm turns a proven difference or a
  removed test expectation that intent does not ground into a blocker, and
  `planted.py compare` reads the arm beside plain's and the lane's stored runs.
  Migration: none.
- **chore(review-toolkit): record the blind-prove planted row (#1155)** (#1155)
- **chore(review-toolkit): record the lane planted row after the caller-reach clause (#1157)** (#1157)
- **chore(review-toolkit): record the full lane planted row after the caller-reach clause (#1164)** (#1164)

### `second-shift` 13.4.0 → 13.5.0

- **feat(second-shift): onboard and doctor hand a directory copy off to the marketplace copy (#1167)** (#1167)
  a second-shift installed from Anthropic's plugin directory
  (second-shift@claude-plugins-official) is now visible. Doctor WARNs on it
  beside the marketplace copy and prints its uninstall line; with only the
  directory copy installed, doctor's FAIL says to install the marketplace
  copy at user scope first, then uninstall the directory copy. Onboard's
  hand-off prints the same lines.
  Migration: none.

## v17.8.0

### `dev-pipeline` 17.7.0 → 17.8.0

- **feat(dev-pipeline): fold the lane PR body's pipeline sections and the verdict's rows table (#1149)** (#1149)
  a lane PR body shows the repo's PR template first, with every
  pipeline section and the run report in one collapsed second-shift fold
  whose summary states the outcome. A verdict may fold its rows table under
  a "<N> rows: <k> honored, ..." count that verdict-check.sh verifies.
  post-review-status.sh --recheck <comment-id> re-checks an edited verdict
  and posts error on the sha when it fails.
  Migration: none. A body written before the change keeps its lines; the
  next run folds only its own block. Verdicts with a bare table still pass.
  the agent-eval-kit's run-eval.py loads under Python 3.9.
  Migration: none.

### `review-toolkit` 11.3.0 → 11.4.0

- **feat(review-toolkit): the planted recipe stops on a failed judge call and re-judges stored reviews (#1132)** (#1132)
  `planted.py run` stops without writing a row when a judge call
  returns no verdict, instead of scoring the finding as a miss, and prints
  the command that re-judges the kept reviews. `run --rescore <results.json>`
  re-judges a prior run's reviews without spawning any; results files now
  record the reviewed sha (`--sha` for older files).
  Migration: none.
- **feat(review-toolkit): the planted corpus gains 32 pilot-only P4 candidates, a plain pilot run and a per-case report (#1136)** (#1136)
  the planted eval carries 32 pilot-only P4 candidates, a plain-only
  `planted.py run --pilot` that writes no changelog row, and a model-free
  `planted.py cases <results.json>` per-case report.
  Migration: none.
- **feat(review-toolkit): the planted corpus promotes six pilot candidates a plain review gets wrong (#1137)** (#1137)
  the planted corpus scores 49 cases, with six former pilot
  candidates that a plain review got wrong; the other 26 candidates are
  gone, and `run --pilot` refuses to start while PILOT is empty.
  Migration: none.
- **chore(review-toolkit): record the planted run on the six promoted P4 cases (#1138)** (#1138)
- **fix(review-toolkit): the planted plain arm knows the committed plan file is the build's own (#1141)** (#1141)
  the planted recipe's plain arm no longer reads the committed task
  plan as a stray docs page, so its verdict on a case does not turn on where
  the harness commits that plan.
  Migration: none.
- **chore(review-toolkit): record the full planted row on 49 cases (#1142)** (#1142)
- **feat(dev-pipeline): fold the lane PR body's pipeline sections and the verdict's rows table (#1149)** (#1149)
  a lane PR body shows the repo's PR template first, with every
  pipeline section and the run report in one collapsed second-shift fold
  whose summary states the outcome. A verdict may fold its rows table under
  a "<N> rows: <k> honored, ..." count that verdict-check.sh verifies.
  post-review-status.sh --recheck <comment-id> re-checks an edited verdict
  and posts error on the sha when it fails.
  Migration: none. A body written before the change keeps its lines; the
  next run folds only its own block. Verdicts with a bare table still pass.
  the agent-eval-kit's run-eval.py loads under Python 3.9.
  Migration: none.
- **fix(review-toolkit): two planted truths name the mechanism the judge matches on (#1144)** (#1144)

## v17.7.0

### `dev-pipeline` 17.6.0 → 17.7.0

- **feat(dev-pipeline): the lane review reviews the diff itself, in one session (#1108)** (#1108)
  the lane's review session reviews the PR diff itself, in one
  session, against the ticket and the decision record, instead of running
  review-lead and its reviewer panel. It reads the ticket itself, writes the
  knowledge-base contributions block itself, and dispatches only the
  design-fidelity reviewer on a record with design frames. A review that
  cannot read the ticket or dispatch that reviewer ends the run as
  env-not-ready (reason: ticket-unreadable, reason: seat-unavailable). The
  code-review bench gains a lane-review arm, and the release checklist names it.
  Migration: on the lane, the config keys reviewers.add, reviewers.remove,
  reviewers.default and reviewers.webComponentGlobs become no-ops; the ad hoc
  /review-toolkit:review-lead still reads them. Per-reviewer files under
  .claude/second-shift/review-context/ are not read on the lane.
- **feat: deprecate reviewers.default and describe the one-session lane review (#1110)** (#1110)
  reviewers.default is deprecated. The config grill warns, in
  /second-shift:doctor and /second-shift:onboard, when a config sets it,
  and the commit hook no longer rejects an unknown name in it. Intake no
  longer asks for a review panel record row. Doctor's upgrade-skew check
  fails on a review-toolkit that lacks workflows/intake-fanout.mjs or
  workflows/intake-review.mjs while intake-toolkit is enabled, and no
  longer requires workflows/code-review.mjs. The docs describe the lane's
  review as one session.
  Migration: delete reviewers.default from the config; it is still valid
  and nothing reads it.
- **fix(dev-pipeline): an AC with no proving test is a completeness finding that can block (#1112)** (#1112)
  the lane review treats an acceptance criterion with no proving test
  as a completeness finding that can block the merge, not as a test-coverage
  note.
  Migration: none.
- **feat(dev-pipeline): the build's permission hook allows chmod +x on worktree files (#1114)** (#1114)
  a lane build can make a file it adds executable with `chmod +x`,
  and the run reaches the review instead of stopping at build-inflight.
  Migration: none.
- **feat(dev-pipeline): the lane review reads the record after its code review and blocks on breaks of existing callers or data (#1129)** (#1129)
  the lane review reviews the code from the ticket alone before it
  opens the decision record. A record row no longer dismisses or downgrades
  a code finding, and a finding that breaks an existing caller or existing
  data is a blocker unless the ticket or a user-answered row accepts that
  exact case. The review also reports maintainability, test-coverage and
  convention notes. Planted-corpus lane rows recorded before this change
  used the one-pass prompt.
  Migration: none.

### `intake-toolkit` 8.4.1 → 8.5.0

- **feat: deprecate reviewers.default and describe the one-session lane review (#1110)** (#1110)
  reviewers.default is deprecated. The config grill warns, in
  /second-shift:doctor and /second-shift:onboard, when a config sets it,
  and the commit hook no longer rejects an unknown name in it. Intake no
  longer asks for a review panel record row. Doctor's upgrade-skew check
  fails on a review-toolkit that lacks workflows/intake-fanout.mjs or
  workflows/intake-review.mjs while intake-toolkit is enabled, and no
  longer requires workflows/code-review.mjs. The docs describe the lane's
  review as one session.
  Migration: delete reviewers.default from the config; it is still valid
  and nothing reads it.

### `review-toolkit` 11.2.0 → 11.3.0

- **feat(review-toolkit): a rerunnable code-review benchmark (#1100)** (#1100)
  review-toolkit ships code-review-bench-eval, an operator-run harness
  that scores a reviewer on a vendored public PR set with known bugs and appends
  precision/recall/F1 rows to its changelog; the release checklist asks for a
  row before a model default changes. Migration: none.
  a code-review-bench arm can measure the checkout's own plugin
  (`plugin-dir`); the row records `src=checkout|installed`. Migration: none.
  code-review-bench's blindness scan no longer voids a run for the
  content of a file the reviewer wrote; `--rescore <results-*.json>` re-judges
  a prior run without new reviews. Migration: none.
  code-review-bench treats a judge call without a verdict as a failed
  run, never as a miss. Migration: none.
  code-review-bench takes `--installed` to measure the installed
  plugin with an arm that otherwise loads the checkout. Migration: none.
- **feat(dev-pipeline): the lane review reviews the diff itself, in one session (#1108)** (#1108)
  the lane's review session reviews the PR diff itself, in one
  session, against the ticket and the decision record, instead of running
  review-lead and its reviewer panel. It reads the ticket itself, writes the
  knowledge-base contributions block itself, and dispatches only the
  design-fidelity reviewer on a record with design frames. A review that
  cannot read the ticket or dispatch that reviewer ends the run as
  env-not-ready (reason: ticket-unreadable, reason: seat-unavailable). The
  code-review bench gains a lane-review arm, and the release checklist names it.
  Migration: on the lane, the config keys reviewers.add, reviewers.remove,
  reviewers.default and reviewers.webComponentGlobs become no-ops; the ad hoc
  /review-toolkit:review-lead still reads them. Per-reviewer files under
  .claude/second-shift/review-context/ are not read on the lane.
- **feat: deprecate reviewers.default and describe the one-session lane review (#1110)** (#1110)
  reviewers.default is deprecated. The config grill warns, in
  /second-shift:doctor and /second-shift:onboard, when a config sets it,
  and the commit hook no longer rejects an unknown name in it. Intake no
  longer asks for a review panel record row. Doctor's upgrade-skew check
  fails on a review-toolkit that lacks workflows/intake-fanout.mjs or
  workflows/intake-review.mjs while intake-toolkit is enabled, and no
  longer requires workflows/code-review.mjs. The docs describe the lane's
  review as one session.
  Migration: delete reviewers.default from the config; it is still valid
  and nothing reads it.
- **feat(review-toolkit): a planted-defect corpus measures the lane review against a plain review (#1113)** (#1113)
  the code-review bench gains a planted mode
  (evals/code-review-bench-eval/planted/): 25 planted-defect cases on real
  upstream fixes and an operator-run recipe that scores the lane's review
  against a plain review with the ticket. CI runs only its model-free
  selftests.
  Migration: none.
- **chore(review-toolkit): record the first planted-corpus baseline rows (#1116)** (#1116)
- **fix(review-toolkit): the planted corpus judges path-only findings and drops its unclean controls (#1117)** (#1117)
  the planted mode of the code-review bench judges a path-only finding against a
  path-level truth location, replaces two unclean controls, adds four P1 cases, and keeps each
  review session's stdout and stderr under its run directory.
  Migration: none.
- **chore(review-toolkit): record the planted-corpus rerun rows (#1118)** (#1118)
- **fix(review-toolkit): the planted recipe gives each session its prompt as a file, and replaces an unclean control (#1120)** (#1120)
  the planted mode of the code-review bench gives each review session its prompt as a
  stdin file, so no session starts without one, and replaces a control whose fix had a defect.
  Migration: none.
- **feat(review-toolkit): the planted corpus gains six hard P4 cases and checks their size, distraction and pattern (#1123)** (#1123)
  the planted corpus holds ten P4 cases across four caller-breakage
  patterns, and `planted.py check` enforces a size floor, a distraction and a
  `truth.pattern` on every case outside the 29 frozen ids.
  Migration: none.
- **feat(review-toolkit): the planted corpus gains review-hard and runner P1 cases and caps each upstream at 40% (#1125)** (#1125)
  the planted bench corpus grows to 43 cases with eight P1 cases,
  four of them runner cases that exercise the lane's fails-without-the-change
  gate; `planted.py check` caps every upstream at 40% of the corpus and checks
  each runner case's jest-json runner, and `planted.py verify` installs a
  runner case's dependencies with npm and passes it only on its expected stop.
  Migration: none.
- **feat(dev-pipeline): the lane review reads the record after its code review and blocks on breaks of existing callers or data (#1129)** (#1129)
  the lane review reviews the code from the ticket alone before it
  opens the decision record. A record row no longer dismisses or downgrades
  a code finding, and a finding that breaks an existing caller or existing
  data is a blocker unless the ticket or a user-answered row accepts that
  exact case. The review also reports maintainability, test-coverage and
  convention notes. Planted-corpus lane rows recorded before this change
  used the one-pass prompt.
  Migration: none.
- **chore(review-toolkit): record the planted-corpus rerun on the 43-case corpus (#1130)** (#1130)
- **fix(review-toolkit): the planted selftests skip their lane assertions where dev-pipeline is not beside review-toolkit (#1131)** (#1131)
  the planted bench's selftests run every assertion that needs no
  dev-pipeline, then exit 77 with a SKIP line when dev-pipeline's run.sh and
  tools are not beside review-toolkit, as in an installed plugin cache.
  `planted.py check` skips the runner cases' plan-tag rule there and says so.
  Migration: none.

### `second-shift` 13.3.0 → 13.4.0

- **feat: deprecate reviewers.default and describe the one-session lane review (#1110)** (#1110)
  reviewers.default is deprecated. The config grill warns, in
  /second-shift:doctor and /second-shift:onboard, when a config sets it,
  and the commit hook no longer rejects an unknown name in it. Intake no
  longer asks for a review panel record row. Doctor's upgrade-skew check
  fails on a review-toolkit that lacks workflows/intake-fanout.mjs or
  workflows/intake-review.mjs while intake-toolkit is enabled, and no
  longer requires workflows/code-review.mjs. The docs describe the lane's
  review as one session.
  Migration: delete reviewers.default from the config; it is still valid
  and nothing reads it.

## v17.6.0

### `design-toolkit` 8.2.0 → 8.3.0

- **feat(design-toolkit): the design-fidelity seats check overrides and justification comments against the installed library (#1082)** (#1082)
  figma-faithful-reviewer and design-faithful-reviewer check each
  sx/style override, nested library selector, style-only wrapper, wrapper
  prop and justification comment against the installed UI library source and
  cite the installed path:line. A redundant override or a false comment is a
  Warning; a dropped or misrouted wrapper prop is Critical. A named, commented
  constant no longer waives a value the library already applies. With
  reviewers.webComponentGlobs absent, the default is now
  **/*.{tsx,jsx,vue,svelte,css,scss,less} (was apps/web/**/*.{tsx,jsx}), so
  a11y-reviewer and the design-fidelity dimension route on UI files at any
  depth. The lane's build prompt and the figma-faithful and design-faithful
  skills ask a build to open the installed source before it writes a comment
  about what a UI library does.
  Migration: a repo that relied on the old default to keep the web reviewers
  off its UI files sets reviewers.webComponentGlobs explicitly.
  design-faithful-reviewer ends with a REVIEW_RESULT block that
  carries summary, so its library-conformance lines reach review-lead.
  Migration: none.
  the Review Summary now shows a fidelity seat's source-absent, gap and per-override
  lines; an explicit empty reviewers.webComponentGlobs is documented as "no web-component
  surface" on an unarmed diff. Migration: none.
  reviewers.webComponentGlobs set to [] declares that a repo has no web-component
  surface; config-grill reports it as declared instead of proposing a glob. Migration: none.
  library conformance is one shared skill both fidelity reviewers load; a dropped
  or misrouted wrapper prop is now a Warning, not a Critical; design-faithful-reviewer
  carries a turn-10 deadline. Migration: none.
  the figma-faithful-reviewer eval adds a must-not-flag fixture for a size-keyed
  theme value, and every eval changelog row records max/mean turns. Migration: none.

### `dev-pipeline` 17.5.1 → 17.6.0

- **feat(design-toolkit): the design-fidelity seats check overrides and justification comments against the installed library (#1082)** (#1082)
  figma-faithful-reviewer and design-faithful-reviewer check each
  sx/style override, nested library selector, style-only wrapper, wrapper
  prop and justification comment against the installed UI library source and
  cite the installed path:line. A redundant override or a false comment is a
  Warning; a dropped or misrouted wrapper prop is Critical. A named, commented
  constant no longer waives a value the library already applies. With
  reviewers.webComponentGlobs absent, the default is now
  **/*.{tsx,jsx,vue,svelte,css,scss,less} (was apps/web/**/*.{tsx,jsx}), so
  a11y-reviewer and the design-fidelity dimension route on UI files at any
  depth. The lane's build prompt and the figma-faithful and design-faithful
  skills ask a build to open the installed source before it writes a comment
  about what a UI library does.
  Migration: a repo that relied on the old default to keep the web reviewers
  off its UI files sets reviewers.webComponentGlobs explicitly.
  design-faithful-reviewer ends with a REVIEW_RESULT block that
  carries summary, so its library-conformance lines reach review-lead.
  Migration: none.
  the Review Summary now shows a fidelity seat's source-absent, gap and per-override
  lines; an explicit empty reviewers.webComponentGlobs is documented as "no web-component
  surface" on an unarmed diff. Migration: none.
  reviewers.webComponentGlobs set to [] declares that a repo has no web-component
  surface; config-grill reports it as declared instead of proposing a glob. Migration: none.
  library conformance is one shared skill both fidelity reviewers load; a dropped
  or misrouted wrapper prop is now a Warning, not a Critical; design-faithful-reviewer
  carries a turn-10 deadline. Migration: none.
  the figma-faithful-reviewer eval adds a must-not-flag fixture for a size-keyed
  theme value, and every eval changelog row records max/mean turns. Migration: none.
- **fix(dev-pipeline): keep ticket keys out of lane PR titles and commits (#1094)** (#1094)
  lane PRs no longer carry the ticket key outside the body's Closes line.
  The record commit's subject is `docs: add the decision record`, and the
  conventions check returns a PR title or a post-record commit that names the
  key to the build as a finding.
  Migration: none.
- **test(dev-pipeline): scope the run suites' leaked-session check to their own fixture (#1095)** (#1095)
- **feat(dev-pipeline): the bot-id cache follows appName and never caches a 404 (#1092)** (#1092)
  bot-commit.sh looks the bot user id up again when
  tracker.bot.app.appName changes, instead of reusing the id cached for the
  old name. A lookup that returns no numeric id (for example GitHub's 404
  JSON) is never cached; the commit falls back to the repo default identity
  with a WARN. A failed cache read or write warns and no longer aborts the
  commit. The github tracker README says how to rename an App.
  Migration: after you rename the GitHub App, set tracker.bot.app.appName to
  the new name. The first commit after the upgrade looks the id up once.
- **fix(dev-pipeline): run the setup lanes before the first build (#1096)** (#1096)
  the scheduler runs `commands.<id>.lanes[]` once before the first
  build, not only before its own checks, so the build can run its checks and
  read installed library sources. A red setup is reported in the first build
  prompt and the run goes on; the checks still re-run the setup lanes and gate the head.
  Migration: none.
  /dev-pipeline:build launches `run.sh --handoff` as a background
  Bash call writing to a log, since the launch now runs the setup lanes.
  Migration: none.
- **feat(dev-pipeline): bound every lane command in time (#1097)** (#1097)
  setup lanes, checks and smoke commands are bounded by
  `run.laneTimeoutSeconds` (env `RUN_LANE_TIMEOUT`, default 1800). A command
  past it is killed with its children and is red. The scheduler now refuses
  to launch without perl (`env-perl`), before anything is spawned.
  Migration: raise `run.laneTimeoutSeconds` if a single check runs longer
  than 30 minutes.

### `review-toolkit` 11.1.0 → 11.2.0

- **feat(design-toolkit): the design-fidelity seats check overrides and justification comments against the installed library (#1082)** (#1082)
  figma-faithful-reviewer and design-faithful-reviewer check each
  sx/style override, nested library selector, style-only wrapper, wrapper
  prop and justification comment against the installed UI library source and
  cite the installed path:line. A redundant override or a false comment is a
  Warning; a dropped or misrouted wrapper prop is Critical. A named, commented
  constant no longer waives a value the library already applies. With
  reviewers.webComponentGlobs absent, the default is now
  **/*.{tsx,jsx,vue,svelte,css,scss,less} (was apps/web/**/*.{tsx,jsx}), so
  a11y-reviewer and the design-fidelity dimension route on UI files at any
  depth. The lane's build prompt and the figma-faithful and design-faithful
  skills ask a build to open the installed source before it writes a comment
  about what a UI library does.
  Migration: a repo that relied on the old default to keep the web reviewers
  off its UI files sets reviewers.webComponentGlobs explicitly.
  design-faithful-reviewer ends with a REVIEW_RESULT block that
  carries summary, so its library-conformance lines reach review-lead.
  Migration: none.
  the Review Summary now shows a fidelity seat's source-absent, gap and per-override
  lines; an explicit empty reviewers.webComponentGlobs is documented as "no web-component
  surface" on an unarmed diff. Migration: none.
  reviewers.webComponentGlobs set to [] declares that a repo has no web-component
  surface; config-grill reports it as declared instead of proposing a glob. Migration: none.
  library conformance is one shared skill both fidelity reviewers load; a dropped
  or misrouted wrapper prop is now a Warning, not a Critical; design-faithful-reviewer
  carries a turn-10 deadline. Migration: none.
  the figma-faithful-reviewer eval adds a must-not-flag fixture for a size-keyed
  theme value, and every eval changelog row records max/mean turns. Migration: none.

### `second-shift` 13.2.1 → 13.3.0

- **feat(design-toolkit): the design-fidelity seats check overrides and justification comments against the installed library (#1082)** (#1082)
  figma-faithful-reviewer and design-faithful-reviewer check each
  sx/style override, nested library selector, style-only wrapper, wrapper
  prop and justification comment against the installed UI library source and
  cite the installed path:line. A redundant override or a false comment is a
  Warning; a dropped or misrouted wrapper prop is Critical. A named, commented
  constant no longer waives a value the library already applies. With
  reviewers.webComponentGlobs absent, the default is now
  **/*.{tsx,jsx,vue,svelte,css,scss,less} (was apps/web/**/*.{tsx,jsx}), so
  a11y-reviewer and the design-fidelity dimension route on UI files at any
  depth. The lane's build prompt and the figma-faithful and design-faithful
  skills ask a build to open the installed source before it writes a comment
  about what a UI library does.
  Migration: a repo that relied on the old default to keep the web reviewers
  off its UI files sets reviewers.webComponentGlobs explicitly.
  design-faithful-reviewer ends with a REVIEW_RESULT block that
  carries summary, so its library-conformance lines reach review-lead.
  Migration: none.
  the Review Summary now shows a fidelity seat's source-absent, gap and per-override
  lines; an explicit empty reviewers.webComponentGlobs is documented as "no web-component
  surface" on an unarmed diff. Migration: none.
  reviewers.webComponentGlobs set to [] declares that a repo has no web-component
  surface; config-grill reports it as declared instead of proposing a glob. Migration: none.
  library conformance is one shared skill both fidelity reviewers load; a dropped
  or misrouted wrapper prop is now a Warning, not a Critical; design-faithful-reviewer
  carries a turn-10 deadline. Migration: none.
  the figma-faithful-reviewer eval adds a must-not-flag fixture for a size-keyed
  theme value, and every eval changelog row records max/mean turns. Migration: none.

## v17.5.2

### `dev-pipeline` 17.5.0 → 17.5.1

- **fix(dev-pipeline): plan coverage admits an AC added at the head under a recorded departure (#1086)** (#1086)
  plan-coverage.sh accepts `--head <record-at-head>`, and
  post-review-status.sh and run.sh pass it: an AC the operator added after
  the record's first commit, under a Decision Ledger row with user-answered
  or user-delegated provenance, is covered instead of red, so an approve on
  such a head posts its `second-shift/review` status. Baseline ACs are still
  governed by the baseline. Migration: none.

### `intake-toolkit` 8.4.0 → 8.4.1

- **fix(dev-pipeline): plan coverage admits an AC added at the head under a recorded departure (#1086)** (#1086)
  plan-coverage.sh accepts `--head <record-at-head>`, and
  post-review-status.sh and run.sh pass it: an AC the operator added after
  the record's first commit, under a Decision Ledger row with user-answered
  or user-delegated provenance, is covered instead of red, so an approve on
  such a head posts its `second-shift/review` status. Baseline ACs are still
  governed by the baseline. Migration: none.

## v17.5.1

### `second-shift` 13.2.0 → 13.2.1

- **test(second-shift): the config-grill selftest finds config-lint in an install cache (#1083)** (#1083)

## v17.5.0

### `design-toolkit` 8.1.0 → 8.2.0

- **feat(design-toolkit): library-conformance fixtures in the figma-faithful-reviewer eval (#1079)** (#1079)
  the figma-faithful-reviewer eval gains seven library-conformance
  fixtures on a versioned acme-ui stand-in, a rubric and fixture set at v2, and
  a model-free check that every disproving citation resolves. The v1 baseline is
  superseded; the operator records the v2 baseline before #1076.
  Migration: none.

### `dev-pipeline` 17.4.0 → 17.5.0

- **feat(dev-pipeline): this repo commits its config; the bot's app keys may live in the per-engineer local file (#1073)** (#1073)
  .claude/second-shift.config.local.json may now carry the bot's
  GitHub App keys (tracker.bot.app.*) beside tracker.branchPrefix.
  bot-commit.sh, /dev-pipeline:run and install-gh-bot.sh read them from the
  main checkout's local file, so a repo can commit its config without the
  app's ids. /dev-pipeline:run warns at launch when the bot is enabled and
  no appName resolves. A local file that sets a key to false or null is now
  refused like any other key.
  Migration: none.
- **fix(dev-pipeline): let a lane build write the record and the plan when plansDir is under .claude/ (#1081)** (#1081)
  a lane build can write its task plan and edit the decision record when
  paths.plansDir sits under .claude/ (e.g. .claude/plans); before, the lane hook
  denied both and the run ended checks-red-spent on plan coverage.
  Migration: none.

### `second-shift` 13.1.0 → 13.2.0

- **feat(dev-pipeline): this repo commits its config; the bot's app keys may live in the per-engineer local file (#1073)** (#1073)
  .claude/second-shift.config.local.json may now carry the bot's
  GitHub App keys (tracker.bot.app.*) beside tracker.branchPrefix.
  bot-commit.sh, /dev-pipeline:run and install-gh-bot.sh read them from the
  main checkout's local file, so a repo can commit its config without the
  app's ids. /dev-pipeline:run warns at launch when the bot is enabled and
  no appName resolves. A local file that sets a key to false or null is now
  refused like any other key.
  Migration: none.

## v17.4.0

### `dev-pipeline` 17.3.0 → 17.4.0

- **fix(dev-pipeline): a head that moves before the review binds is checked again, not reviewed blind (#1070)** (#1070)
  a run no longer ends review-unbound when the PR head moves
  while the checks run (for example GitHub's "Update branch"): the checks
  run again on the new head, and its review binds.
  Migration: none.
- **feat(dev-pipeline): the fails-without-the-change check judges each named test, running a runner's files in one batch (#1067)** (#1067)
  the fails-without-the-change check judges each named test
  (file::case) by the status its runner reports, instead of the whole file by
  its exit code. testRunners[].format picks exit (the default, unchanged),
  cases, vitest-json or jest-json; the json formats run every tagged file of
  the runner in one call. commands.<id>.testSupport brings helper files from
  the head onto the record commit's tree. plan-coverage.sh --files now emits
  tab-separated kind, AC, file and case.
  Migration: none for an exit runner. To judge per test, set a runner's format
  and its placeholders and flags (config-lint names what is missing), and name
  tests as file::case in the plan.

### `intake-toolkit` 8.3.0 → 8.4.0

- **feat(dev-pipeline): the fails-without-the-change check judges each named test, running a runner's files in one batch (#1067)** (#1067)
  the fails-without-the-change check judges each named test
  (file::case) by the status its runner reports, instead of the whole file by
  its exit code. testRunners[].format picks exit (the default, unchanged),
  cases, vitest-json or jest-json; the json formats run every tagged file of
  the runner in one call. commands.<id>.testSupport brings helper files from
  the head onto the record commit's tree. plan-coverage.sh --files now emits
  tab-separated kind, AC, file and case.
  Migration: none for an exit runner. To judge per test, set a runner's format
  and its placeholders and flags (config-lint names what is missing), and name
  tests as file::case in the plan.

## v17.3.0

### `design-toolkit` 8.0.0 → 8.1.0

- **feat(intake-toolkit): plain-English empty forms in the decision record (#1060)** (#1060)
  the decision record's empty forms read in plain English (for example, "No open
  regions. Every decision in scope is settled."). ledger-lint accepts the old and the new wording.
  Migration: none. Existing records stay valid.

### `dev-pipeline` 17.2.0 → 17.3.0

- **feat: lane documents put the reader's decision first, in plain technical English (#1057)** (#1057)
  the decision record, PR body, run block and review verdict are shorter to scan.
  Each one starts with what the reader must decide. Long tables fold, and the agents write in
  plain technical English (ASD-STE100 style).
  Migration: none. Existing records and verdicts stay valid.
- **fix(dev-pipeline): verdict-check owes a score to a ledger row with any cell padding (#1058)** (#1058)
  a review verdict must now score every decision record row, including a row
  written with extra or no spaces around its id. Before, an approve could skip such a row.
  Migration: none.
- **feat(dev-pipeline): a review verdict opens with a Summary that says what to do (#1061)** (#1061)
  a review verdict now opens with a short Summary: whether the PR is mergeable, every
  row not honored, and what the human must do. The 24-row table follows it.
  Migration: none. A verdict without a Summary still binds.
- **fix(dev-pipeline): the build and review prompts in plain technical English (#1062)** (#1062)
  /dev-pipeline:review states its checklist in short, plain
  sentences that match the lane's review prompt. No rule changed.
  Migration: none.

### `intake-toolkit` 8.2.0 → 8.3.0

- **feat: lane documents put the reader's decision first, in plain technical English (#1057)** (#1057)
  the decision record, PR body, run block and review verdict are shorter to scan.
  Each one starts with what the reader must decide. Long tables fold, and the agents write in
  plain technical English (ASD-STE100 style).
  Migration: none. Existing records and verdicts stay valid.
- **feat(intake-toolkit): plain-English empty forms in the decision record (#1060)** (#1060)
  the decision record's empty forms read in plain English (for example, "No open
  regions. Every decision in scope is settled."). ledger-lint accepts the old and the new wording.
  Migration: none. Existing records stay valid.

### `review-toolkit` 11.0.0 → 11.1.0

- **feat: lane documents put the reader's decision first, in plain technical English (#1057)** (#1057)
  the decision record, PR body, run block and review verdict are shorter to scan.
  Each one starts with what the reader must decide. Long tables fold, and the agents write in
  plain technical English (ASD-STE100 style).
  Migration: none. Existing records and verdicts stay valid.
- **feat(intake-toolkit): plain-English empty forms in the decision record (#1060)** (#1060)
  the decision record's empty forms read in plain English (for example, "No open
  regions. Every decision in scope is settled."). ledger-lint accepts the old and the new wording.
  Migration: none. Existing records stay valid.
- **fix(dev-pipeline): the build and review prompts in plain technical English (#1062)** (#1062)
  /dev-pipeline:review states its checklist in short, plain
  sentences that match the lane's review prompt. No rule changed.
  Migration: none.

### `second-shift` 13.0.0 → 13.1.0

- **feat: lane documents put the reader's decision first, in plain technical English (#1057)** (#1057)
  the decision record, PR body, run block and review verdict are shorter to scan.
  Each one starts with what the reader must decide. Long tables fold, and the agents write in
  plain technical English (ASD-STE100 style).
  Migration: none. Existing records and verdicts stay valid.

## v17.2.0

### `dev-pipeline` 17.1.0 → 17.2.0

- **feat(dev-pipeline): a lane build gets Grep/Glob, xargs-run check tools and a PermissionRequest hook that names why a call is denied (#1051)** (#1051)
  a lane build session can use the Grep and Glob tools, run the tool a configured
  check's xargs segment runs on its own, and edit its PR body with --body-file; a call its
  allowlist denies now comes back with a reason naming the form to use instead, and Edit/Write
  to a file directly in the worktree's .claude/ (never settings.json, settings.local.json or a
  subdirectory) is allowed. An xargs check segment whose `-n 1`-style option value hid an rm
  or a shell no longer grants it.
  Migration: none.
- **fix(dev-pipeline): a stale PR title or description never blocks a review verdict (#1055)** (#1055)
  the review verdict no longer treats an out-of-date PR title or
  description as a blocker; it is at most a note, so a clean diff can be
  approved without a description edit.
  Migration: none.
- **feat(dev-pipeline): the scheduler proves each tagged test fails without the change (#1050)** (#1050)
  /dev-pipeline:run proves each test the plan tags on an
  acceptance criterion fails without the change: with the new optional
  commands.<id>.testRunners config key, the head's tagged test files run on
  the record commit's tree and each must fail there. The receipt's Test
  intent gains `AC-n: holds — <behavior>` (existing behavior, kept off the
  check) and `AC-n: unchecked — <tier and reason>` (noted, not run), and a
  plan task that tags an AC must name its test files in its parenthetical.
  Migration: none — without testRunners the check is not-applicable; add the
  key by hand from docs/config-schema.md to turn it on. A plan whose tagged
  task names no test file is now red.
  commands.<id>.testRunners[] takes an optional timeoutSeconds (default
  600). A tagged file that has not finished within it on the record commit's tree
  is red, and its whole process group is killed.
  Migration: none.

### `intake-toolkit` 8.1.0 → 8.2.0

- **feat(dev-pipeline): the scheduler proves each tagged test fails without the change (#1050)** (#1050)
  /dev-pipeline:run proves each test the plan tags on an
  acceptance criterion fails without the change: with the new optional
  commands.<id>.testRunners config key, the head's tagged test files run on
  the record commit's tree and each must fail there. The receipt's Test
  intent gains `AC-n: holds — <behavior>` (existing behavior, kept off the
  check) and `AC-n: unchecked — <tier and reason>` (noted, not run), and a
  plan task that tags an AC must name its test files in its parenthetical.
  Migration: none — without testRunners the check is not-applicable; add the
  key by hand from docs/config-schema.md to turn it on. A plan whose tagged
  task names no test file is now red.
  commands.<id>.testRunners[] takes an optional timeoutSeconds (default
  600). A tagged file that has not finished within it on the record commit's tree
  is red, and its whole process group is killed.
  Migration: none.

## v17.1.0

### `dev-pipeline` 17.0.0 → 17.1.0

- **feat(dev-pipeline): the harness checks a test-first plan covers every acceptance criterion (#1046)** (#1046)
  intake receipts move to v4 with a mandated `## Test intent`
  section, and the lane holds the build's test-first plan to its AC ids:
  run.sh checks tools/plan-coverage.sh after the configured checks (a red
  spends a checks-red attempt; a new terminal plan-coverage-uncheckable stops
  on a record whose AC set cannot be read), and post-review-status.sh refuses
  an approving second-shift/review status while the coverage is red.
  Migration: none — v1-v3 receipts keep linting clean and run as
  not-applicable; re-run intake to write a v4 receipt.

### `intake-toolkit` 8.0.0 → 8.1.0

- **feat(dev-pipeline): the harness checks a test-first plan covers every acceptance criterion (#1046)** (#1046)
  intake receipts move to v4 with a mandated `## Test intent`
  section, and the lane holds the build's test-first plan to its AC ids:
  run.sh checks tools/plan-coverage.sh after the configured checks (a red
  spends a checks-red attempt; a new terminal plan-coverage-uncheckable stops
  on a record whose AC set cannot be read), and post-review-status.sh refuses
  an approving second-shift/review status while the coverage is red.
  Migration: none — v1-v3 receipts keep linting clean and run as
  not-applicable; re-run intake to write a v4 receipt.

## v17.0.0

### `audit-toolkit` 6.0.0 → 7.0.0

- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.

### `design-toolkit` 7.0.0 → 8.0.0

- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.

### `dev-pipeline` 16.6.0 → 17.0.0

- **feat(intake-toolkit): the receipt records every intake step and run.sh lints it at launch (#1025)** (#1025)
  run.sh refuses to launch on a receipt that fails
  `ledger-lint.sh --receipt` (env-receipt-invalid, exit 3) or when it cannot
  trust the enabled intake-toolkit's lint (env-receipt-lint-unavailable, exit 2).
  Receipts carry a `Receipt: v<N>` line; v2 mandates `## Intake steps`, which
  plan-interview pre-flight writes. The lint refuses a section title used twice.
  Migration: a receipt on disk that fails the lint (including ones written by
  intake-orchestrator or intake-interviewer) must be re-made with
  /intake-toolkit:plan-interview <issue> before launch; records already
  committed on a lane branch are not affected.
- **fix(dev-pipeline): a stale remote ref never stands in for the committed record (#1026)** (#1026)
  run.sh asks origin whether a lane branch already carries the
  decision record: a branch deleted upstream now reads the receipt and is
  cut fresh from the base instead of resuming from a stale tracking ref,
  an unreachable origin refuses (env-remote-unreadable) before the claim,
  and a local branch or worktree origin does not have refuses under the
  new env-branch-unpushed, naming how to push or remove it.
  Migration: none.
- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.
- **feat(dev-pipeline): run.sh rebases a branch the base moved under when git can, instead of stopping (#1029)** (#1029)
  a run no longer stops with staleness-expired when main moved into
  the branch's files but the rebase onto it is clean: run.sh rebases, pushes
  with a lease, and rewrites the PR body's 'Record baseline:' line. A
  conflicting rebase still stops the run, now naming the conflicting files. A
  new rc 1 slug, baseline-unwritten, means the rebase was pushed but the PR
  body could not be updated.
  Migration: none.
- **feat(intake-toolkit): intake consults a consumer-declared knowledge source (#1036)** (#1036)
  /intake-toolkit:intake dispatches a knowledge provider a consumer
  declares in .claude/second-shift/intake-context.md and records its whole
  answer in the receipt's new `## Knowledge source` section (receipt v3);
  receipt rows may cite `cited (kb): <kb-page>`. check-review-context-sections
  lints intake-context.md, the fan-out's lens writer sees the answer, and the
  build prompt treats the section as context, not binding.
  Migration: none — v1 and v2 receipts still lint; a repo with no
  intake-context.md records `Knowledge source: none declared`.
- **ci: shard the selftest sweep across runners and split the run.sh scenario (#1038)** (#1038)
- **feat(review-toolkit): performance becomes an opt-in seat, and a record-named cost risk is required review work (#1037)** (#1037)
  under the pipeline default panel, `performance` is a fourth opt-in
  reviewer (a `review panel` row, `reviewers.default[]`, or the reviewing
  session's call on a new entry point), and a decision-record row naming a
  cost, load or performance risk now requires the review to dispatch the
  performance seat or decline it with a reason — and to state the worst-case
  bound as a finding. The performance rules gain "Amplification through a new
  entry point", and new callers on an expensive unchanged path are no longer
  classed as pre-existing. plan-interview asks for a `review panel` row when a
  recorded risk sits in a specialist's dimension.
  Migration: none.
- **feat(dev-pipeline): the review proposes knowledge-base contributions (#1041)** (#1041)
  a consumer can declare `## Knowledge-base contributions` (target,
  inclusion test, optional format) in .claude/second-shift/review-context.md;
  review-lead then proposes knowledge-base additions in its report, and every
  lane and manual verdict carries them in `## Notes` under the lead line
  `Knowledge-base contributions:` as drafts the operator files. The section
  catalog gains the row, so a review-context.md without it reports review-lead
  among the degraded readers.
  Migration: none — without the section nothing changes.
- **fix(dev-pipeline): a lane session can no longer rewrite the config or $STATE that run.sh reads (#1044)** (#1044)
  a lane run no longer lets its build or review session write the
  main checkout's .claude/ (the config, the run's state, other tickets'
  receipts). Sessions read the config from a copy in the run's scratch dir, and
  the run holds the config it launched with for its whole length.
  Migration: none.
- **feat(dev-pipeline): a lane build runs the checks its change touches; the scheduler's pass is the whole-list authority (#1045)** (#1045)
  a /dev-pipeline:run build is no longer told to run every listed
  check before pushing: it runs the checks that cover its change, and the
  scheduler's pass at the pushed head stays the authority (a red spends a
  checks-red attempt, run.checksRedMax). The interactive /dev-pipeline:build
  still runs every listed check.
  Migration: none.

### `intake-toolkit` 7.1.0 → 8.0.0

- **feat(intake-toolkit): the receipt records every intake step and run.sh lints it at launch (#1025)** (#1025)
  run.sh refuses to launch on a receipt that fails
  `ledger-lint.sh --receipt` (env-receipt-invalid, exit 3) or when it cannot
  trust the enabled intake-toolkit's lint (env-receipt-lint-unavailable, exit 2).
  Receipts carry a `Receipt: v<N>` line; v2 mandates `## Intake steps`, which
  plan-interview pre-flight writes. The lint refuses a section title used twice.
  Migration: a receipt on disk that fails the lint (including ones written by
  intake-orchestrator or intake-interviewer) must be re-made with
  /intake-toolkit:plan-interview <issue> before launch; records already
  committed on a lane branch are not affected.
- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.
- **feat(intake-toolkit): intake consults a consumer-declared knowledge source (#1036)** (#1036)
  /intake-toolkit:intake dispatches a knowledge provider a consumer
  declares in .claude/second-shift/intake-context.md and records its whole
  answer in the receipt's new `## Knowledge source` section (receipt v3);
  receipt rows may cite `cited (kb): <kb-page>`. check-review-context-sections
  lints intake-context.md, the fan-out's lens writer sees the answer, and the
  build prompt treats the section as context, not binding.
  Migration: none — v1 and v2 receipts still lint; a repo with no
  intake-context.md records `Knowledge source: none declared`.
- **feat(review-toolkit): performance becomes an opt-in seat, and a record-named cost risk is required review work (#1037)** (#1037)
  under the pipeline default panel, `performance` is a fourth opt-in
  reviewer (a `review panel` row, `reviewers.default[]`, or the reviewing
  session's call on a new entry point), and a decision-record row naming a
  cost, load or performance risk now requires the review to dispatch the
  performance seat or decline it with a reason — and to state the worst-case
  bound as a finding. The performance rules gain "Amplification through a new
  entry point", and new callers on an expensive unchanged path are no longer
  classed as pre-existing. plan-interview asks for a `review panel` row when a
  recorded risk sits in a specialist's dimension.
  Migration: none.

### `review-toolkit` 10.3.0 → 11.0.0

- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.
- **feat(intake-toolkit): intake consults a consumer-declared knowledge source (#1036)** (#1036)
  /intake-toolkit:intake dispatches a knowledge provider a consumer
  declares in .claude/second-shift/intake-context.md and records its whole
  answer in the receipt's new `## Knowledge source` section (receipt v3);
  receipt rows may cite `cited (kb): <kb-page>`. check-review-context-sections
  lints intake-context.md, the fan-out's lens writer sees the answer, and the
  build prompt treats the section as context, not binding.
  Migration: none — v1 and v2 receipts still lint; a repo with no
  intake-context.md records `Knowledge source: none declared`.
- **feat(review-toolkit): performance becomes an opt-in seat, and a record-named cost risk is required review work (#1037)** (#1037)
  under the pipeline default panel, `performance` is a fourth opt-in
  reviewer (a `review panel` row, `reviewers.default[]`, or the reviewing
  session's call on a new entry point), and a decision-record row naming a
  cost, load or performance risk now requires the review to dispatch the
  performance seat or decline it with a reason — and to state the worst-case
  bound as a finding. The performance rules gain "Amplification through a new
  entry point", and new callers on an expensive unchanged path are no longer
  classed as pre-existing. plan-interview asks for a `review panel` row when a
  recorded risk sits in a specialist's dimension.
  Migration: none.
- **feat(dev-pipeline): the review proposes knowledge-base contributions (#1041)** (#1041)
  a consumer can declare `## Knowledge-base contributions` (target,
  inclusion test, optional format) in .claude/second-shift/review-context.md;
  review-lead then proposes knowledge-base additions in its report, and every
  lane and manual verdict carries them in `## Notes` under the lead line
  `Knowledge-base contributions:` as drafts the operator files. The section
  catalog gains the row, so a review-context.md without it reports review-lead
  among the degraded readers.
  Migration: none — without the section nothing changes.

### `second-shift` 12.1.1 → 13.0.0

- **feat(intake-toolkit)!: /intake is the only way in — one sequence, one receipt writer (#1028)** (#1028)
  /intake-toolkit:intake is the only way into intake. It runs one
  sequence (Requirements, Split, Explore, Interview, Receipt) with one receipt
  writer and each gate once; slices are queued only after their receipt lints
  clean. The receipt lint refuses a fan-out skip that does not name the
  operator, and run.sh's refusals name /intake-toolkit:intake <issue>.
  Migration: /intake-toolkit:plan-interview <issue>, /intake-toolkit:intake-orchestrator,
  /intake-toolkit:intake-interviewer and /intake-toolkit:decomposition-reviewer
  are gone — enter a ticket with /intake-toolkit:intake <issue>; plan-interview
  remains for plan mode only. A receipt whose Fan-out section reads
  'skipped — by intake-orchestrator' or 'by intake-interviewer' no longer lints:
  re-run /intake-toolkit:intake <issue>.
  a Fan-out line under a receipt's Intake steps that records a skip
  must name the operator, like the Fan-out section; a ticket the Interview
  sends back to Split gets the split's one fan-out, on the parent plus the
  slice list.
  Migration: none.
  **BREAKING:** the /plan-interview <issue>, /intake-orchestrator, /intake-interviewer and /decomposition-reviewer entries are removed; a ticket enters intake only by /intake-toolkit:intake <issue>. ledger-lint.sh --receipt refuses a Fan-out skip that does not name the operator.
- **feat(intake-toolkit): intake consults a consumer-declared knowledge source (#1036)** (#1036)
  /intake-toolkit:intake dispatches a knowledge provider a consumer
  declares in .claude/second-shift/intake-context.md and records its whole
  answer in the receipt's new `## Knowledge source` section (receipt v3);
  receipt rows may cite `cited (kb): <kb-page>`. check-review-context-sections
  lints intake-context.md, the fan-out's lens writer sees the answer, and the
  build prompt treats the section as context, not binding.
  Migration: none — v1 and v2 receipts still lint; a repo with no
  intake-context.md records `Knowledge source: none declared`.

## v16.7.0

### `dev-pipeline` 16.5.2 → 16.6.0

- **fix(dev-pipeline): needs-work builds act on blockers and bad rows, not notes; findings carry their confidence (#1012)** (#1012)
  a needs-work round's build is told to fix or rebut each [blocker]
  and fix each violated or undeterminable record row; [note] findings require
  nothing and are never rebutted. Verdict findings from review-lead now carry
  `[Reviewer] file:line (confidence: N)` after their id (asked, not enforced).
  Migration: none.
- **feat(dev-pipeline): a PR's edits to its own review policy are surfaced in the scheduler's review input (#1013)** (#1013)
  the lane's review input names a PR's head-side edits to its own review policy
  (the second-shift config, `.claude/second-shift/**`, and repo-local `reviewers.add[]` agents),
  and the review must trace each one to the ticket or a record row, or post a [blocker].
  Migration: none.
- **fix(dev-pipeline): the review input's test sections see non-ASCII paths and this repo's selftests (#1015)** (#1015)
  the scheduler's review input no longer prints (none) for a modified
  or deleted test at a non-ASCII path, a deleted test whose path holds a space,
  or a modified *-selftest.* file, and a when-scoped lane whose glob names a
  non-ASCII path now runs instead of being skipped.
  Migration: none.

## v16.6.1

### `dev-pipeline` 16.5.1 → 16.5.2

- **fix(dev-pipeline): lane sessions are granted every command of a configured check, their own scripts and read-only helpers (#1007)** (#1007)
  lane sessions are allowed every command of a piped or chained check
  (each by its own text), may run their worktree's scripts (build) and jq and
  shasum (review), and are told to read comments without gh api and stage the
  review Workflow with Read and Write, removing the denials that made a lane
  build skip a configured lint.
  Migration: none.

## v16.6.0

### `dev-pipeline` 16.5.0 → 16.5.1

- **fix(dev-pipeline): a review verdict binds only when its own comment backs it (#1000)** (#1000)
  a dev-pipeline review verdict now binds only when its own comment
  backs its verdict line, on the lane and on /dev-pipeline:review alike.
  Migration: the dev-pipeline verdict comment has a fixed shape (lines 1-2,
  `## Decision record rows` holding only the row table, `## Findings` as
  `- [blocker] B<n>` / `- [note] N<n>` lines or `None.`, optional `## Panel`
  and `## Notes`), and an inconsistent verdict no longer binds or sets the
  `second-shift/review` status. A new terminal, `verdict-uncheckable`, exits 1.
- **fix(dev-pipeline): the detached-run watch treats only pgrep's exit 1 as a gone group (#1005)** (#1005)
  `/dev-pipeline:run`'s detached-run watch no longer reports a live
  run as interrupted when its pgrep check fails with a usage error.
  Migration: none.

### `review-toolkit` 10.2.0 → 10.3.0

- **feat(review-toolkit): the review fan-out takes required seats and refutes their findings (#1001)** (#1001)
  code-review.mjs gains a substantial panel (`panel: 'substantial'`,
  `requiredSeats`) and a refute-only mode (`refute`). On those paths every
  blocker/major finding is checked by the new finding-refuter agent on the
  other model family, and each records reproduced, refuted or unverified.
  performance-reviewer and complexity-reviewer now carry a turn-10 emit deadline.
  Migration: none. A call without `panel` or `refute` dispatches and returns
  exactly as before.
- **refactor(review-toolkit): remove the review fan-out's refuter before it ships (#1006)** (#1006)
  the review fan-out's Refute phase, refute-only mode (`refute`) and
  the finding-refuter agent, added earlier in this release cycle, are removed
  before release. `panel: 'substantial'` and `requiredSeats` remain; substantial
  seats return their findings without refute outcomes.
  Migration: none. Nothing released ever carried the refuter.

## v16.5.0

### `dev-pipeline` 16.4.0 → 16.5.0

- **fix(dev-pipeline): stack-neutral review-input detectors and a skipped-lanes section (#968)** (#968)
  the review input a lane hands its review session now catches
  deleted tests, added skips and check-config edits on non-JavaScript stacks,
  and names every when-scoped lane that did not run on the diff.
  Migration: none.
- **feat(dev-pipeline): list changed test and snapshot expectations in the review input (#971)** (#971)
  a lane review now sees the old expectations of every existing
  test or snapshot file a build modified, and traces each to an acceptance
  criterion or a decision-record row (an untraced one is a Warning). The
  manual /dev-pipeline:review step 4 asks the same.
  Migration: none.
- **feat(review-toolkit,dev-pipeline): a test double of an unowned dependency is not its defining artifact (#975)** (#975)
  lead-pass Grounding now says the defining artifact of a dependency the repo does not own is its types, docs or a recorded response, never a test double; the build prompt asks error/empty doubles of such a dependency to cite their source.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): opting a reviewer in is the expected call on a touched surface, and a decline carries a reason (#969)** (#969)
  the pipeline review session is told that opting security, a11y or
  unit-test-mutation back in is the expected call whenever the diff touches
  that surface, that its lead pass does not stand in for the specialist, and
  that declining one on a touched surface is passed to review-lead with a
  reason; review-lead's panel line records the decline, or that no reason was
  given. Migration: none.
- **feat(dev-pipeline): lane runs end with zero ERROR lines in the transcript (#967)** (#967)
  lane sessions get a per-run scratch directory (archived into the run's state dir at exit) and prompt lines that avoid the permission denials seen in lane transcripts; the review session no longer gets the state dir; the run block counts each session's permission denials; the herdr transcript pane tags only permission denials as ERROR.
  Migration: none.
  none
  (refines the unreleased per-session denials column in this branch)
- **feat(dev-pipeline): a build that commits but does not push is re-spawned to push, not stopped (#980)** (#980)
  a lane BUILD that commits but ends its turn without pushing (for
  example after one permission denial) is re-spawned to push and open the
  draft PR, spending the checks-red counter, instead of stopping the run as
  build-inflight; a build-inflight stop on a dirty tree now cites the build's
  denials file, and the build prompt says a denied command is not a stop.
  Migration: none.
- **fix(dev-pipeline): a lane build may call the bot-commit helper through bash (#986)** (#986)
  a lane build that commits through `bash <tools>/bot-commit.sh` is
  no longer denied, and the build prompt names the exact bot-commit call.
  Migration: none.
- **fix(dev-pipeline): the run skill names how to watch a detached run (#983)** (#983)
  /dev-pipeline:run names the primitive that watches a detached
  run, and re-arms a watch that ends without the run's exit line instead
  of reading the dead watcher as the run's end.
  Migration: none.

### `intake-toolkit` 7.0.2 → 7.1.0

- **feat(intake-toolkit,review-toolkit): ask the data-provenance question at plan and spec time (#954)** (#954)
  plan-interview, plan-reviewer and spec-reviewer now ask where a
  stored field the change newly reads is persisted, who writes it, and whether
  existing records carry it, so a missing persistence path surfaces as a plan
  line instead of a review finding. plan-reviewer applies the round-trip traps
  from the shared review-context.md Database stack section.
  Migration: none.
  plan-reviewer's newly-read-stored-field check also runs on
  feature-add plans, not only behavior-change and refactor plans.
  Migration: none.
- **feat(intake-toolkit): plan-interview pre-flight labels the ticket opus or sonnet (#981)** (#981)
  plan-interview's pipeline pre-flight exit labels the ticket `opus`
  or `sonnet` (the sizing label the scheduler reads), as intake-orchestrator
  already does for its slices; it never applies the queue label.
  Migration: none.
- **feat(intake-toolkit,review-toolkit): post-merge checks get their own marked form (#984)** (#984)
  a ticket can carry checks that only make sense after the merge under a
  `## Post-merge checks` section (PM-n). The scope gate lists them as carried
  instead of failing the PR on them; intake asks about them, spec-reviewer warns
  when one is written as an ordinary AC, and plan-interview pre-flight offers to
  move one out of a hand-written ticket's ACs.
  Migration: none — an existing post-merge AC still fails the gate until it is
  moved under the new heading.
- **fix(review-toolkit,intake-toolkit): the AC-ID heading rule accepts a bare ## Acceptance (#989)** (#989)
  the scope-completeness reviewer numbers acceptance criteria under a
  bare '## Acceptance' heading as well as '## Acceptance Criteria', and
  intake-orchestrator's clean-marker skip accepts either heading.
  Migration: none.
- **feat(intake-toolkit): a receipt's codebase-derived row states its evidence (#999)** (#999)
  a receipt's codebase-derived row states its evidence as run: (command + output) or cited (convention|adr): path:line; ledger-lint --receipt rejects an unmarked row.
  Migration: none for committed receipts; a consumer intake written after upgrading uses the forms.

### `review-toolkit` 10.1.0 → 10.2.0

- **feat(intake-toolkit,review-toolkit): ask the data-provenance question at plan and spec time (#954)** (#954)
  plan-interview, plan-reviewer and spec-reviewer now ask where a
  stored field the change newly reads is persisted, who writes it, and whether
  existing records carry it, so a missing persistence path surfaces as a plan
  line instead of a review finding. plan-reviewer applies the round-trip traps
  from the shared review-context.md Database stack section.
  Migration: none.
  plan-reviewer's newly-read-stored-field check also runs on
  feature-add plans, not only behavior-change and refactor plans.
  Migration: none.
- **feat(review-toolkit): flag a new delivery source around a write the store does not deduplicate (#965)** (#965)
  review-lead's lead pass flags a change that adds a delivery source
  or a concurrent writer (retry wrapper, attempts or delivery-semantics change,
  new writing event or webhook handler, second consumer registration or
  enqueue/schedule site, raised worker concurrency) around a write the store
  does not deduplicate, and a new write inside an already-redelivered handler.
  Only commit-point dedup clears it; producer- or broker-side dedup does not.
  Warning by default, Critical when the duplicated effect is cross-tenant or
  money/quota. pipeline-reviewer checks idempotency on an attempts or
  delivery-semantics change instead of excluding it as operational.
  rule-4 findings (a defect the diff is the first to depend on,
  #951) are no longer re-downgraded at synthesis by citing a sibling, and
  sibling consistency at Pre-Emit Gate 3 no longer demotes them.
  Migration: the review-context section catalog gains an active
  `## Async processing` section (readers: all) — declare the delivery model
  (at-least-once / at-most-once, retries) and the repo's registration,
  enqueue and schedule vocabulary there. A consumer heading spelled exactly
  `## Async processing` stops being an off-catalog WARN; no existing heading
  newly flags. Remove an `Async processing` line from .known-sections if one
  was added to silence it.
- **feat(review-toolkit): ask about items in flight when a boundary field changes shape (#966)** (#966)
  review now flags a queue-payload or stored field that a PR
  renames, removes or retypes without the new reader accepting items already
  written in the old shape (or a named drain step); a base-branch reader
  cited as intolerant of the new shape is flagged for the rolling-deploy
  window. An expand/contract shim with a named removal step is no longer a
  complexity Warning, and a coordinated rename (reader updated in the same
  diff) is no longer a pipeline-reviewer Critical.
  Migration: none.
- **fix(review-toolkit): make the test-coverage reviewer's review-context section declarable (#970)** (#970)
  the section catalog gains an active `## Test coverage` section (reader: test-coverage-reviewer), with a template in docs/extension-points.md; the reviewer now names it exactly.
  Migration: a consumer holding test-coverage content under an off-catalog heading or in .known-sections can rename it to `## Test coverage`; nothing newly fails.
- **feat(review-toolkit): check a constraint's scope against a new identity-path lookup (#972)** (#972)
  db-reviewer flags a new identity-path lookup or upsert whose
  predicate is narrower or wider than the unique constraint it relies on
  (key columns, partial/filtered index, ORM-only uniqueness), and review-lead
  routes db-reviewer on such a lookup. Consumers may list their lookup and
  upsert verbs under review-context ## Database stack.
  Migration: none.
- **feat(review-toolkit,dev-pipeline): a test double of an unowned dependency is not its defining artifact (#975)** (#975)
  lead-pass Grounding now says the defining artifact of a dependency the repo does not own is its types, docs or a recorded response, never a test double; the build prompt asks error/empty doubles of such a dependency to cite their source.
  Migration: none.
- **feat(dev-pipeline,review-toolkit): opting a reviewer in is the expected call on a touched surface, and a decline carries a reason (#969)** (#969)
  the pipeline review session is told that opting security, a11y or
  unit-test-mutation back in is the expected call whenever the diff touches
  that surface, that its lead pass does not stand in for the specialist, and
  that declining one on a touched surface is passed to review-lead with a
  reason; review-lead's panel line records the decline, or that no reason was
  given. Migration: none.
- **feat(intake-toolkit,review-toolkit): post-merge checks get their own marked form (#984)** (#984)
  a ticket can carry checks that only make sense after the merge under a
  `## Post-merge checks` section (PM-n). The scope gate lists them as carried
  instead of failing the PR on them; intake asks about them, spec-reviewer warns
  when one is written as an ordinary AC, and plan-interview pre-flight offers to
  move one out of a hand-written ticket's ACs.
  Migration: none — an existing post-merge AC still fails the gate until it is
  moved under the new heading.
- **fix(review-toolkit,intake-toolkit): the AC-ID heading rule accepts a bare ## Acceptance (#989)** (#989)
  the scope-completeness reviewer numbers acceptance criteria under a
  bare '## Acceptance' heading as well as '## Acceptance Criteria', and
  intake-orchestrator's clean-marker skip accepts either heading.
  Migration: none.

## v16.4.0

### `dev-pipeline` 16.3.0 → 16.4.0

- **feat(review-toolkit): catch a change that makes a latent persistence defect load-bearing (#951)** (#951)
  review-lead catches a diff that newly depends on a stored field its schema never
  persists: db-reviewer gains a consumed-field persistence check (standalone routing arm),
  the lead pass emits a ## Data provenance section (unverified critical-path row = Warning
  >= 80), a defect the diff is first to depend on is new, fixture-shape survivors are
  warnings, dismissals must cite an artifact, and the verdict's reserved wording separates
  executed from statically traced. The dev-pipeline build prompt requires a round-trip test
  through the real schema for such fields. docs/extension-points.md suggests listing the
  stack's round-trip traps under Database stack.
  Migration: none.
  the review lead's Pre-Emit Gate (and security-reviewer's) no longer
  drops or demotes a finding on a defect in unchanged code that the diff is
  the first to depend on.
  Migration: none.

### `review-toolkit` 10.0.0 → 10.1.0

- **feat(review-toolkit): catch a change that makes a latent persistence defect load-bearing (#951)** (#951)
  review-lead catches a diff that newly depends on a stored field its schema never
  persists: db-reviewer gains a consumed-field persistence check (standalone routing arm),
  the lead pass emits a ## Data provenance section (unverified critical-path row = Warning
  >= 80), a defect the diff is first to depend on is new, fixture-shape survivors are
  warnings, dismissals must cite an artifact, and the verdict's reserved wording separates
  executed from statically traced. The dev-pipeline build prompt requires a round-trip test
  through the real schema for such fields. docs/extension-points.md suggests listing the
  stack's round-trip traps under Database stack.
  Migration: none.
  the review lead's Pre-Emit Gate (and security-reviewer's) no longer
  drops or demotes a finding on a defect in unchanged code that the diff is
  the first to depend on.
  Migration: none.

## v16.3.0

### `dev-pipeline` 16.2.1 → 16.3.0

- **feat(dev-pipeline): herdr launcher for parallel interactive builds (#947)** (#947)
  `herdr-adapter.sh build <ticket>...` opens one herdr workspace
  per ticket running your interactive `/dev-pipeline:build` session with the
  worktree already added (and, with RUN_WATCH_EDITOR, the worktree in your
  editor once it exists); `herdr-adapter.sh review <pr>` opens a fresh
  review session in a `review` tab of that ticket's workspace. GitHub and
  Jira repos both supported.
  Migration: none.
- **feat(dev-pipeline): minimize earlier verdict comments as outdated; retire the admission rule (#949)** (#949)
  after a later verdict binds, the PR's earlier verdict comments are
  collapsed as "outdated" so only the binding one shows expanded — in lane runs
  and after a manual /dev-pipeline:review. Notices and other people's comments
  are never touched; a failed minimize is reported and changes no outcome.
  Migration: none (a bot's GitHub App needs the permission to minimize PR
  comments; without it the run block reports the refusal).

## v16.2.1

### `dev-pipeline` 16.2.0 → 16.2.1

- **refactor(dev-pipeline): remove --dry-run (#943)** (#943)
  `/dev-pipeline:run --dry-run` is removed. The run makes the same
  checks before it claims the ticket and stops on the first one that fails.
  Passing the flag now stops with `usage-dry-run` (exit 2).
  Migration: drop `--dry-run` from any saved launch command.

### `second-shift` 12.1.0 → 12.1.1

- **refactor(dev-pipeline): remove --dry-run (#943)** (#943)
  `/dev-pipeline:run --dry-run` is removed. The run makes the same
  checks before it claims the ticket and stops on the first one that fails.
  Passing the flag now stops with `usage-dry-run` (exit 2).
  Migration: drop `--dry-run` from any saved launch command.

## v16.2.0

### `dev-pipeline` 16.1.0 → 16.2.0

- **feat(dev-pipeline): optional herdr workspace for every detached run (#941)** (#941)
  a detached run can be watched: export RUN_WATCH_CMD (the bundled
  skills/run/herdr-adapter.sh opens a herdr workspace per ticket with the live log, a
  sidebar state and the current session's transcript; RUN_WATCH_EDITOR=code|cursor opens
  the worktree). Every BUILD/REVIEW session is now named and carries a session id, so it
  is listed in 'claude agents'. A TERM, INT or HUP to a detached run's printed pid or its
  process group now stops the run through its trap and the log still ends with its exit
  line; HUP exits 129.
  Migration: none.

## v16.1.1

### `intake-toolkit` 7.0.1 → 7.0.2

- **fix(intake-toolkit): a sequential split is a chain of use cases, not of layers (#938)** (#938)
  intake-orchestrator now cuts a sequential split by end-to-end use case
  rather than by layer; items that carry one use case through its layers stay in
  one slice.
  Migration: none.

## v16.1.0

### `dev-pipeline` 16.0.0 → 16.1.0

- **feat(dev-pipeline): per-engineer branch prefix in a gitignored config.local.json (#935)** (#935)
  an engineer can override tracker.branchPrefix for their own runs
  in a gitignored .claude/second-shift.config.local.json
  ({"tracker":{"branchPrefix":"you/"}}). It may set nothing else; run.sh
  stops with env-config-local otherwise, and config-lint checks it.
  Migration: none. To use it, add .claude/second-shift.config.local.json
  to the repo's .gitignore.
  /second-shift:onboard asks for your own branch prefix and writes
  it to the gitignored .claude/second-shift.config.local.json; the
  session-start check reminds teammates without one, and flags the file
  when it is not gitignored.
  Migration: re-copy templates/consumer/second-shift-doctor.sh to
  .claude/tools/second-shift-doctor.sh to get the reminder in an
  already-onboarded repo.

### `second-shift` 12.0.1 → 12.1.0

- **feat(dev-pipeline): per-engineer branch prefix in a gitignored config.local.json (#935)** (#935)
  an engineer can override tracker.branchPrefix for their own runs
  in a gitignored .claude/second-shift.config.local.json
  ({"tracker":{"branchPrefix":"you/"}}). It may set nothing else; run.sh
  stops with env-config-local otherwise, and config-lint checks it.
  Migration: none. To use it, add .claude/second-shift.config.local.json
  to the repo's .gitignore.
  /second-shift:onboard asks for your own branch prefix and writes
  it to the gitignored .claude/second-shift.config.local.json; the
  session-start check reminds teammates without one, and flags the file
  when it is not gitignored.
  Migration: re-copy templates/consumer/second-shift-doctor.sh to
  .claude/tools/second-shift-doctor.sh to get the reminder in an
  already-onboarded repo.

## v16.0.1

### `intake-toolkit` 7.0.0 → 7.0.1

- **fix(second-shift): a first-run path a newcomer can follow without guessing (#932)** (#932)
  /second-shift:onboard ends with the real first-run order (merge
  the onboarding PR, intake, add ready-for-dev yourself, then dry-run and
  run) instead of a dry run that failed before intake and a claim that
  intake queues the ticket. The README's Get started is rewritten as a
  numbered first-run path with a troubleshooting table.
  Migration: none.
  intake-orchestrator's text now says a no-split ticket comes back
  without the queue label (the operator adds ready-for-dev; intake only
  labels the slices it creates), matching what it does.
  Migration: none.

### `second-shift` 12.0.0 → 12.0.1

- **fix(second-shift): a first-run path a newcomer can follow without guessing (#932)** (#932)
  /second-shift:onboard ends with the real first-run order (merge
  the onboarding PR, intake, add ready-for-dev yourself, then dry-run and
  run) instead of a dry run that failed before intake and a claim that
  intake queues the ticket. The README's Get started is rewritten as a
  numbered first-run path with a troubleshooting table.
  Migration: none.
  intake-orchestrator's text now says a no-split ticket comes back
  without the queue label (the operator adds ready-for-dev; intake only
  labels the slices it creates), matching what it does.
  Migration: none.

## v16.0.0

### `design-toolkit` 6.1.0 → 7.0.0

- **fix(dev-pipeline)!: drop pr-revision, keep review findings on a red retry, quote cut-off descriptions (#930)** (#930)
  dev-pipeline drops the pr-revision skill. A build retried after a red check in
  round 2+ now keeps the review's findings and gets the red log as a red check, not as a review
  finding. design-toolkit and dev-pipeline:run descriptions are no longer cut off in the skill
  listing, and intake-toolkit:grill-me's description now names the Decision Ledger.
  Migration: address PR review comments in your own session or with /dev-pipeline:build;
  remove any reference to /dev-pipeline:pr-revision.
  **BREAKING:** the dev-pipeline:pr-revision skill is removed.

### `dev-pipeline` 15.5.0 → 16.0.0

- **fix(dev-pipeline)!: drop pr-revision, keep review findings on a red retry, quote cut-off descriptions (#930)** (#930)
  dev-pipeline drops the pr-revision skill. A build retried after a red check in
  round 2+ now keeps the review's findings and gets the red log as a red check, not as a review
  finding. design-toolkit and dev-pipeline:run descriptions are no longer cut off in the skill
  listing, and intake-toolkit:grill-me's description now names the Decision Ledger.
  Migration: address PR review comments in your own session or with /dev-pipeline:build;
  remove any reference to /dev-pipeline:pr-revision.
  **BREAKING:** the dev-pipeline:pr-revision skill is removed.

### `intake-toolkit` 6.2.0 → 7.0.0

- **fix(dev-pipeline)!: drop pr-revision, keep review findings on a red retry, quote cut-off descriptions (#930)** (#930)
  dev-pipeline drops the pr-revision skill. A build retried after a red check in
  round 2+ now keeps the review's findings and gets the red log as a red check, not as a review
  finding. design-toolkit and dev-pipeline:run descriptions are no longer cut off in the skill
  listing, and intake-toolkit:grill-me's description now names the Decision Ledger.
  Migration: address PR review comments in your own session or with /dev-pipeline:build;
  remove any reference to /dev-pipeline:pr-revision.
  **BREAKING:** the dev-pipeline:pr-revision skill is removed.

### `review-toolkit` 9.2.0 → 10.0.0

- **fix(dev-pipeline)!: drop pr-revision, keep review findings on a red retry, quote cut-off descriptions (#930)** (#930)
  dev-pipeline drops the pr-revision skill. A build retried after a red check in
  round 2+ now keeps the review's findings and gets the red log as a red check, not as a review
  finding. design-toolkit and dev-pipeline:run descriptions are no longer cut off in the skill
  listing, and intake-toolkit:grill-me's description now names the Decision Ledger.
  Migration: address PR review comments in your own session or with /dev-pipeline:build;
  remove any reference to /dev-pipeline:pr-revision.
  **BREAKING:** the dev-pipeline:pr-revision skill is removed.

### `second-shift` 11.4.0 → 12.0.0

- **fix(dev-pipeline)!: drop pr-revision, keep review findings on a red retry, quote cut-off descriptions (#930)** (#930)
  dev-pipeline drops the pr-revision skill. A build retried after a red check in
  round 2+ now keeps the review's findings and gets the red log as a red check, not as a review
  finding. design-toolkit and dev-pipeline:run descriptions are no longer cut off in the skill
  listing, and intake-toolkit:grill-me's description now names the Decision Ledger.
  Migration: address PR review comments in your own session or with /dev-pipeline:build;
  remove any reference to /dev-pipeline:pr-revision.
  **BREAKING:** the dev-pipeline:pr-revision skill is removed.

## v15.5.0

### `dev-pipeline` 15.4.0 → 15.5.0

- **feat(dev-pipeline): lane PRs stay drafts until a review approves their head (#925)** (#925)
  lane PRs open as drafts and stay drafts until a review approves
  their head; the scheduler (or /dev-pipeline:review) then marks them ready
  for review. A draft PR is no longer a PR-conventions finding.
  Migration: none.
- **feat(dev-pipeline): route smoke at enlarged text scale via a {textScale} placeholder (#923)** (#923)
  an opt-in `{textScale}` placeholder in
  design.liveRender.smokeCommand makes the route smoke run each render state at
  text scale 1 and 2, so the consumer's command can fail on text that
  overflows or is clipped at 200% text size; without it the run notes
  `scaled smoke: not configured`. Render and smoke commands no longer read the
  row list on stdin, so a stdin-reading command can't skip rows any more.
  Migration: none (opt in by adding `{textScale}` to smokeCommand).
- **fix(dev-pipeline): hand session prompts over on stdin and cap red-check findings (#929)** (#929)
  a red check that writes megabytes no longer stops the run as
  build-blocked (rc 126, "Argument list too long"): session prompts go in
  on stdin, and the next build reads each red check's last 150 lines plus
  the path of the full log instead of the whole log.
  Migration: none.

### `intake-toolkit` 6.1.0 → 6.2.0

- **feat(dev-pipeline): route smoke at enlarged text scale via a {textScale} placeholder (#923)** (#923)
  an opt-in `{textScale}` placeholder in
  design.liveRender.smokeCommand makes the route smoke run each render state at
  text scale 1 and 2, so the consumer's command can fail on text that
  overflows or is clipped at 200% text size; without it the run notes
  `scaled smoke: not configured`. Render and smoke commands no longer read the
  row list on stdin, so a stdin-reading command can't skip rows any more.
  Migration: none (opt in by adding `{textScale}` to smokeCommand).

### `second-shift` 11.3.0 → 11.4.0

- **feat(dev-pipeline): lane PRs stay drafts until a review approves their head (#925)** (#925)
  lane PRs open as drafts and stay drafts until a review approves
  their head; the scheduler (or /dev-pipeline:review) then marks them ready
  for review. A draft PR is no longer a PR-conventions finding.
  Migration: none.
- **feat(dev-pipeline): route smoke at enlarged text scale via a {textScale} placeholder (#923)** (#923)
  an opt-in `{textScale}` placeholder in
  design.liveRender.smokeCommand makes the route smoke run each render state at
  text scale 1 and 2, so the consumer's command can fail on text that
  overflows or is clipped at 200% text size; without it the run notes
  `scaled smoke: not configured`. Render and smoke commands no longer read the
  row list on stdin, so a stdin-reading command can't skip rows any more.
  Migration: none (opt in by adding `{textScale}` to smokeCommand).

## v15.4.0

### `dev-pipeline` 15.3.0 → 15.4.0

- **feat(dev-pipeline): the review reads the build's own account last (#922)** (#922)
  the pipeline review reads the PR description and the build's
  comments only after scoring the record and writing its findings, and names
  any score or finding that reading changed ("revised after reading the
  build's account: ...").
  Migration: none.
- **fix(dev-pipeline): archive untracked leftovers instead of stopping at build-inflight (#927)** (#927)
  a run no longer stops at build-inflight or closeout-inflight over
  untracked files alone; they are archived under the run's state dir, named in
  the log and the review input, and the build is told to delete its probes.
  Migration: none.

## v15.3.0

### `dev-pipeline` 15.2.1 → 15.3.0

- **fix(dev-pipeline): the run's tracker comment never carries a local path (#917)** (#917)
  the scheduler's closing comment on the ticket no longer carries
  local filesystem paths (worktree, checkout, home directory); the full
  detail stays in the local run log.
  Migration: none. Earlier comments are not rewritten; delete or redact them
  by hand.
- **feat(dev-pipeline): post the bound verdict as the second-shift/review commit status (#919)** (#919)
  /dev-pipeline:run and /dev-pipeline:review post each bound verdict
  as the `second-shift/review` commit status on the reviewed sha; a push after
  the review leaves the new head without it. Require it in branch protection to
  make it binding. Doctor reports whether the default branch requires it.
  Migration: a configured bot's GitHub App needs "Commit statuses: write".

### `intake-toolkit` 6.0.1 → 6.1.0

- **feat(intake-toolkit): intake fan-out at plan-interview pre-flight, with a per-receipt value section (#918)** (#918)
  plan-interview pre-flight now runs an intake fan-out before the
  first question and records what it added over plain intake in a new
  mandated `## Fan-out` receipt section (tally, tagged evidence, snapshot).
  Migration: none. Receipts are linted only where they are written; existing
  receipts are not re-checked.
  plan-interview pre-flight's intake fan-out runs its lenses
  alternating opus and fable and refutes each claim on the other family, as
  measured; without Fable access it runs on opus and says so in the receipt.
  The receipt's `## Fan-out` gains an Angle column and a `Lenses:` line.
  Fable is no longer override-only: it ships as the `cross` tier where the
  dispatcher degrades to opus.
  Migration: none.
  lane pre-flight opens with a notice that the intake fan-out runs
  by default, what it does and costs, and an opt-out for the ticket; an
  opt-out is recorded in the receipt's `## Fan-out`.
  Migration: none.

### `review-toolkit` 9.1.0 → 9.2.0

- **feat(intake-toolkit): intake fan-out at plan-interview pre-flight, with a per-receipt value section (#918)** (#918)
  plan-interview pre-flight now runs an intake fan-out before the
  first question and records what it added over plain intake in a new
  mandated `## Fan-out` receipt section (tally, tagged evidence, snapshot).
  Migration: none. Receipts are linted only where they are written; existing
  receipts are not re-checked.
  plan-interview pre-flight's intake fan-out runs its lenses
  alternating opus and fable and refutes each claim on the other family, as
  measured; without Fable access it runs on opus and says so in the receipt.
  The receipt's `## Fan-out` gains an Angle column and a `Lenses:` line.
  Fable is no longer override-only: it ships as the `cross` tier where the
  dispatcher degrades to opus.
  Migration: none.
  lane pre-flight opens with a notice that the intake fan-out runs
  by default, what it does and costs, and an opt-out for the ticket; an
  opt-out is recorded in the receipt's `## Fan-out`.
  Migration: none.

### `second-shift` 11.2.0 → 11.3.0

- **feat(dev-pipeline): post the bound verdict as the second-shift/review commit status (#919)** (#919)
  /dev-pipeline:run and /dev-pipeline:review post each bound verdict
  as the `second-shift/review` commit status on the reviewed sha; a push after
  the review leaves the new head without it. Require it in branch protection to
  make it binding. Doctor reports whether the default branch requires it.
  Migration: a configured bot's GitHub App needs "Commit statuses: write".

## v15.2.1

### `dev-pipeline` 15.2.0 → 15.2.1

- **fix(dev-pipeline): close-out keeps a worktree that holds declared runtime data (#909)** (#909)
  new optional config key `paths.runtimeData` (git pathspecs). When a
  declared path holds gitignored data at close-out, /dev-pipeline:run keeps the
  worktree instead of removing it, and says which paths blocked removal.
  Migration: none — key absent keeps today's behavior.
- **fix(dev-pipeline): lane sessions keep long work alive under -p (#912)** (#912)
  the build session now runs long checks in the foreground instead of
  ending its run on a backgrounded one.
  Migration: none.
  lane BUILD sessions run long checks in the foreground (background
  tasks off, Bash timeouts just inside the build bound) instead of ending
  the run on a backgrounded check; REVIEW waits up to just inside its bound
  for a background review panel instead of 10 minutes; the env is applied
  through --settings so a repo's own settings cannot undo it. plan-interview
  now weighs replacing the primitive a root cause lives in, not only the
  ticket's candidate fixes.
  Migration: a fractional run.maxRounds, run.checksRedMax,
  run.buildTimeoutSeconds, run.reviewTimeoutSeconds or matching RUN_* value
  is now refused as env-config-run; use a whole number.

### `intake-toolkit` 6.0.0 → 6.0.1

- **fix(dev-pipeline): lane sessions keep long work alive under -p (#912)** (#912)
  the build session now runs long checks in the foreground instead of
  ending its run on a backgrounded one.
  Migration: none.
  lane BUILD sessions run long checks in the foreground (background
  tasks off, Bash timeouts just inside the build bound) instead of ending
  the run on a backgrounded check; REVIEW waits up to just inside its bound
  for a background review panel instead of 10 minutes; the env is applied
  through --settings so a repo's own settings cannot undo it. plan-interview
  now weighs replacing the primitive a root cause lives in, not only the
  ticket's candidate fixes.
  Migration: a fractional run.maxRounds, run.checksRedMax,
  run.buildTimeoutSeconds, run.reviewTimeoutSeconds or matching RUN_* value
  is now refused as env-config-run; use a whole number.

## v15.2.0

### `dev-pipeline` 15.1.0 → 15.2.0

- **fix(dev-pipeline): report run cost to two decimals (#903)** (#903)
  /dev-pipeline:run reports every cost to two decimals: the PR's
  run block, its session rows, the closing comment's cost_usd, and the
  terminal messages. Migration: none.
- **feat(dev-pipeline): restore /dev-pipeline:build as the in-session build (#905)** (#905)
  /dev-pipeline:build <ticket> is back as the interactive build: it
  claims the ticket, cuts the worktree, commits the intake record and hands
  the build prompt to your session (run.sh --handoff, terminal build-handoff)
  instead of spawning an unattended build; review the PR with
  /dev-pipeline:review. It no longer drives the retired milestone gates.
  Migration: none.
  /dev-pipeline:run no longer re-enters a ticket handed to
  /dev-pipeline:build while that handoff is the latest run comment — it
  stops with claimed-elsewhere; --resume hands the ticket back to the lane.
  Migration: none.
  /dev-pipeline:build refuses a ticket with no configured checks
  (env-no-checks) unless allowUnverified, and pins the record baseline sha in
  its prompt and the PR body, which /dev-pipeline:review checks. Run costs
  always print with a dot decimal, whatever the locale, and a cost-spent
  refusal rounds its figure up. Migration: none.
  /dev-pipeline:run no longer stops with a false cost-spent on a
  machine whose locale uses a comma decimal separator. Migration: none.

### `second-shift` 11.1.0 → 11.2.0

- **feat(dev-pipeline): restore /dev-pipeline:build as the in-session build (#905)** (#905)
  /dev-pipeline:build <ticket> is back as the interactive build: it
  claims the ticket, cuts the worktree, commits the intake record and hands
  the build prompt to your session (run.sh --handoff, terminal build-handoff)
  instead of spawning an unattended build; review the PR with
  /dev-pipeline:review. It no longer drives the retired milestone gates.
  Migration: none.
  /dev-pipeline:run no longer re-enters a ticket handed to
  /dev-pipeline:build while that handoff is the latest run comment — it
  stops with claimed-elsewhere; --resume hands the ticket back to the lane.
  Migration: none.
  /dev-pipeline:build refuses a ticket with no configured checks
  (env-no-checks) unless allowUnverified, and pins the record baseline sha in
  its prompt and the PR body, which /dev-pipeline:review checks. Run costs
  always print with a dot decimal, whatever the locale, and a cost-spent
  refusal rounds its figure up. Migration: none.
  /dev-pipeline:run no longer stops with a false cost-spent on a
  machine whose locale uses a comma decimal separator. Migration: none.

## v15.1.0

### `design-toolkit` 6.0.0 → 6.1.0

- **feat(dev-pipeline): a configurable base branch (#901)** (#901)
  new optional top-level `baseBranch` config key — the branch /dev-pipeline:run
  forks from, opens its PR against and reviews against; unset keeps the remote default branch.
  A configured branch that does not resolve on origin refuses the run before the claim
  (env-base-unreadable). The build's PR now always passes --base.
  Migration: none.

### `dev-pipeline` 15.0.0 → 15.1.0

- **feat(dev-pipeline): a configurable base branch (#901)** (#901)
  new optional top-level `baseBranch` config key — the branch /dev-pipeline:run
  forks from, opens its PR against and reviews against; unset keeps the remote default branch.
  A configured branch that does not resolve on origin refuses the run before the claim
  (env-base-unreadable). The build's PR now always passes --base.
  Migration: none.

### `review-toolkit` 9.0.0 → 9.1.0

- **feat(dev-pipeline): a configurable base branch (#901)** (#901)
  new optional top-level `baseBranch` config key — the branch /dev-pipeline:run
  forks from, opens its PR against and reviews against; unset keeps the remote default branch.
  A configured branch that does not resolve on origin refuses the run before the claim
  (env-base-unreadable). The build's PR now always passes --base.
  Migration: none.

### `second-shift` 11.0.0 → 11.1.0

- **feat(dev-pipeline): a configurable base branch (#901)** (#901)
  new optional top-level `baseBranch` config key — the branch /dev-pipeline:run
  forks from, opens its PR against and reviews against; unset keeps the remote default branch.
  A configured branch that does not resolve on origin refuses the run before the claim
  (env-base-unreadable). The build's PR now always passes --base.
  Migration: none.

## v15.0.0

### `audit-toolkit` 5.0.1 → 6.0.0

- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).

### `design-toolkit` 5.0.2 → 6.0.0

- **figma-faithful: the live-render verify is mandatory, not conditional (#884)** (#884)
  figma-faithful's step 9 live-render check is mandatory, not
  conditional on a reachable dev server; the output contract gains a fifth
  item (render evidence per screen, or an explicit could-not-render line).
  Migration: none.
  figma-faithful's Hard rules section no longer implies the
  live-render check is optional when no dev server is reachable; the
  unreachable case is handled by step 9's explicit output-contract line,
  not by exempting the rule. Migration: none.
- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).
- **review-toolkit ships its own reviewer fan-out, so the review-only install works (#894)** (#894)
  review-toolkit ships its own reviewer fan-out (code-review.mjs,
  intake-review.mjs, the tier alphabet), so review-lead works without
  dev-pipeline installed; its commit hooks no longer fail open without
  dev-pipeline and skip design-toolkit rows when design-toolkit is absent.
  /second-shift:doctor now flags unknown file names under
  .claude/second-shift/ and a review-toolkit older than the other plugins.
  Migration: update all second-shift plugins together
  (/second-shift:local-dev-refresh); doctor names a review-toolkit left behind.

### `dev-pipeline` 14.0.4 → 15.0.0

- **fix(dev-pipeline): the milestone gate accepts an operator-named lane branch (#879)** (#879)
  /dev-pipeline:build and /dev-pipeline:review work on a branch the
  operator named. Run `entry <issue> --branch <name>` on the build side (an
  open PR from the checkout that closes the issue is adopted without it), and
  pass the PR's headRefName as `--branch` to `delta`/`verdict` on the review
  side. Migration: none.
- **fix(second-shift): retire config-grill checks graded against a mutation sweep no repo runs (#880)** (#880)
  config-grill no longer FAILs a repo for a mutation sweep no second-shift gate
  executes; the grill's unadopted[] severity is retired with its only producer
  (T1.mutation-sweep). gates.mutation is unaffected as a config key — still accepted, just
  read by nothing until the next batched major removes it from the schema.
  Migration: none.
- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).
- **config-lint selftest reads violation lines, not the fixture's path (#893)** (#893)
- **review-toolkit ships its own reviewer fan-out, so the review-only install works (#894)** (#894)
  review-toolkit ships its own reviewer fan-out (code-review.mjs,
  intake-review.mjs, the tier alphabet), so review-lead works without
  dev-pipeline installed; its commit hooks no longer fail open without
  dev-pipeline and skip design-toolkit rows when design-toolkit is absent.
  /second-shift:doctor now flags unknown file names under
  .claude/second-shift/ and a review-toolkit older than the other plugins.
  Migration: update all second-shift plugins together
  (/second-shift:local-dev-refresh); doctor names a review-toolkit left behind.
- **feat(dev-pipeline): the review session picks reviewers on judgment; prune dead conventions (#899)** (#899)
  on a pipeline round the review session may now opt security,
  a11y or unit-test-mutation review back in on its own judgment, with a
  stated reason; the trimmed panel stays the default.
  Migration: none.

### `intake-toolkit` 5.0.2 → 6.0.0

- **The intake receipt carries the checks and the design frames the scheduler reads (#887)** (#887)
  `ledger-lint.sh --receipt` requires a `## Checks` section and, when
  design.provider is configured, a `## Design frames` section whose rows carry
  a `must-show` value; plan-interview elicits both.
  Migration: an existing pre-flight receipt without `## Checks` fails the lint
  until it gains the section — the empty form is `No ticket-specific checks —
  the configured lanes cover this change.`
  the intake receipt lint refuses a Checks line the scheduler would run
  but is not '- cmd' ('---', '-cmd'), and a design frames row carrying '\|'.
  Migration: none.
  the intake receipt lint refuses a design disarm that is only a dash
  ('Design: none —'); the reason must be stated.
  Migration: none.
- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).
- **review-toolkit ships its own reviewer fan-out, so the review-only install works (#894)** (#894)
  review-toolkit ships its own reviewer fan-out (code-review.mjs,
  intake-review.mjs, the tier alphabet), so review-lead works without
  dev-pipeline installed; its commit hooks no longer fail open without
  dev-pipeline and skip design-toolkit rows when design-toolkit is absent.
  /second-shift:doctor now flags unknown file names under
  .claude/second-shift/ and a review-toolkit older than the other plugins.
  Migration: update all second-shift plugins together
  (/second-shift:local-dev-refresh); doctor names a review-toolkit left behind.

### `review-toolkit` 8.0.5 → 9.0.0

- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).
- **review-toolkit ships its own reviewer fan-out, so the review-only install works (#894)** (#894)
  review-toolkit ships its own reviewer fan-out (code-review.mjs,
  intake-review.mjs, the tier alphabet), so review-lead works without
  dev-pipeline installed; its commit hooks no longer fail open without
  dev-pipeline and skip design-toolkit rows when design-toolkit is absent.
  /second-shift:doctor now flags unknown file names under
  .claude/second-shift/ and a review-toolkit older than the other plugins.
  Migration: update all second-shift plugins together
  (/second-shift:local-dev-refresh); doctor names a review-toolkit left behind.
- **feat(dev-pipeline): the review session picks reviewers on judgment; prune dead conventions (#899)** (#899)
  on a pipeline round the review session may now opt security,
  a11y or unit-test-mutation review back in on its own judgment, with a
  stated reason; the trimmed panel stays the default.
  Migration: none.
- **fix(review-toolkit): drop the (AC-n) test-title convention (#897)** (#897)
  mutation-review no longer asks for an (AC-n) token in test
  titles or comments.
  Migration: none.

### `second-shift` 10.0.2 → 11.0.0

- **fix(second-shift): retire config-grill checks graded against a mutation sweep no repo runs (#880)** (#880)
  config-grill no longer FAILs a repo for a mutation sweep no second-shift gate
  executes; the grill's unadopted[] severity is retired with its only producer
  (T1.mutation-sweep). gates.mutation is unaffected as a config key — still accepted, just
  read by nothing until the next batched major removes it from the schema.
  Migration: none.
- **/dev-pipeline:run drives run.sh; the milestone lane is deleted (#889)** (#889)
  none — not yet wired to /dev-pipeline:run; nothing consumer-visible until #881 lands.
  none (the scheduler is not yet what /dev-pipeline:run drives)
  /dev-pipeline:run is a single scheduler (run.sh) over fresh build
  and review sessions; it runs the checks itself, reads the decision record from
  the branch's first commit, and accepts only a verdict PR comment posted inside
  the review window, unedited, naming the current head. The milestone gates,
  committed verdict and render-receipt records, retros, operator-override and
  the consumer merge-boundary CI are removed.
  Migration: follow docs/migrations/v2-to-v3.md — bump configVersion to 3;
  delete topology, gates, stageParams, grillWaivers,
  design.liveRender.tolerancePx and design.liveRender.cwd; move
  stageParams.webComponentGlobs to reviewers.webComponentGlobs. Delete
  .github/workflows/second-shift-ci.yml, .claude/tools/second-shift-ci-check.sh
  and any second-shift-delta-guard.* you copied, and drop their required status
  check from branch protection. Replace /dev-pipeline:build with
  /dev-pipeline:run; LANE_* knobs are retired. Run /second-shift:doctor to find
  what is left.
  /dev-pipeline:run's review session now runs review-lead's reviewer
  panel; before, its permissions denied the fan-out and only the review
  session itself graded the PR.
  Migration: none.
  /dev-pipeline:run accepts a verdict comment only from a Bot or the
  account the scheduler writes with; a review that cannot render stops the run
  as env-not-ready without spending a round; a session killed at its time bound
  is reported unpriced instead of $0; an unmigrated configVersion 2 config is
  refused (env-config-stale). commands.<id>.lintAutofixes is removed.
  Migration: configure `lint` as a non-mutating command (e.g. `eslint .`) and
  delete lintAutofixes (docs/migrations/v2-to-v3.md).
  **BREAKING:** /dev-pipeline:build, pipeline-retro and perf-retro are gone; /dev-pipeline:run now drives run.sh and /dev-pipeline:review is the manual form of its review session. configVersion 3 is required (docs/migrations/v2-to-v3.md).
- **review-toolkit ships its own reviewer fan-out, so the review-only install works (#894)** (#894)
  review-toolkit ships its own reviewer fan-out (code-review.mjs,
  intake-review.mjs, the tier alphabet), so review-lead works without
  dev-pipeline installed; its commit hooks no longer fail open without
  dev-pipeline and skip design-toolkit rows when design-toolkit is absent.
  /second-shift:doctor now flags unknown file names under
  .claude/second-shift/ and a review-toolkit older than the other plugins.
  Migration: update all second-shift plugins together
  (/second-shift:local-dev-refresh); doctor names a review-toolkit left behind.

## v14.0.4

### `design-toolkit` 5.0.1 → 5.0.2

- **First-impression docs and onboard match the reworked lane (#875)** (#875)
  /second-shift:onboard drafts `tracker.bot.enabled: true` when you
  choose a GitHub bot identity, and its first-run instructions run
  /intake-toolkit:intake before /dev-pipeline:run. Its review screen explains
  `tracker.writes: false` and the pipeline's default review panel, and its CI
  offer names the merge-boundary evidence check it installs.
  Migration: a github repo onboarded with a bot but without
  `tracker.bot.enabled: true` adds that key to its config.

### `dev-pipeline` 14.0.3 → 14.0.4

- **First-impression docs and onboard match the reworked lane (#875)** (#875)
  /second-shift:onboard drafts `tracker.bot.enabled: true` when you
  choose a GitHub bot identity, and its first-run instructions run
  /intake-toolkit:intake before /dev-pipeline:run. Its review screen explains
  `tracker.writes: false` and the pipeline's default review panel, and its CI
  offer names the merge-boundary evidence check it installs.
  Migration: a github repo onboarded with a bot but without
  `tracker.bot.enabled: true` adds that key to its config.

### `review-toolkit` 8.0.4 → 8.0.5

- **First-impression docs and onboard match the reworked lane (#875)** (#875)
  /second-shift:onboard drafts `tracker.bot.enabled: true` when you
  choose a GitHub bot identity, and its first-run instructions run
  /intake-toolkit:intake before /dev-pipeline:run. Its review screen explains
  `tracker.writes: false` and the pipeline's default review panel, and its CI
  offer names the merge-boundary evidence check it installs.
  Migration: a github repo onboarded with a bot but without
  `tracker.bot.enabled: true` adds that key to its config.

### `second-shift` 10.0.1 → 10.0.2

- **First-impression docs and onboard match the reworked lane (#875)** (#875)
  /second-shift:onboard drafts `tracker.bot.enabled: true` when you
  choose a GitHub bot identity, and its first-run instructions run
  /intake-toolkit:intake before /dev-pipeline:run. Its review screen explains
  `tracker.writes: false` and the pipeline's default review panel, and its CI
  offer names the merge-boundary evidence check it installs.
  Migration: a github repo onboarded with a bot but without
  `tracker.bot.enabled: true` adds that key to its config.

## v14.0.3

### `dev-pipeline` 14.0.2 → 14.0.3

- **Record-form defects must not cost a review round (#870)** (#870)
  `mark` refuses a stale render receipt on an armed ticket before the handoff; an
  intent-gap record can be ratified by the build under a standing delegation committed to the
  consumer's CLAUDE.md, cited by blob permalink in `ratified_by:`, and a pending ratification is
  no longer a review finding.
  Migration: to let builds ratify, commit a delegation line to CLAUDE.md (see SECOND-SHIFT.md).
  Installing second-shift-ci.yml as a required check is recommended: its freshness arm is what
  refuses a head that moved after its verdict.
- **Record who decided instead of waiting for a signature (#872)** (#872)
  the lane no longer waits for a ratification signature. An
  intent-gap record names who decided, including the agent acting under
  standing delegation; review no longer withholds a verdict to hand the round
  back, and the `review-paused` state is gone.
  Migration: a record with no `decided_by:` key that carries `ratified: yes`
  with its `ratified_by:` URL still counts as decided, until the next major
  removes the legacy read; any other record needs `decided_by:`
  (`user-answered` or `user-delegated`) before it merges at a boundary that
  checks it, and a pause-and-ask region needs `user-answered`, a comment
  naming it, or an operator override.
- **Review scores the code against the decision record (#873)** (#873)
  review scores every decision-record intent row of the lane spec
  (honored / violated / departed / undeterminable) in a `## Decision scorecard`,
  and the verdict writer and merge boundary refuse an approve beside a violated,
  undeterminable or undecided departed row. Specs with no intent rows keep the
  `## AC scorecard`. The scope reviewer grades only ticket items no row covers;
  where the ticket and the record disagree, the record governs.
  Migration: an approved-but-unmerged PR whose spec declares intent rows and
  whose verdict carries only an AC scorecard goes red at the merge boundary and
  takes one fresh review round under the new skill.
- **A read-only tracker's lane sessions start without Atlassian write tools (#874)** (#874)
  under `tracker.writes: false`, sessions `/dev-pipeline:run`
  spawns can no longer call Atlassian write tools (JIRA or Confluence),
  so a lane cannot edit the ticket it is graded against. Read tools stay.
  Migration: none.

### `intake-toolkit` 5.0.1 → 5.0.2

- **Record-form defects must not cost a review round (#870)** (#870)
  `mark` refuses a stale render receipt on an armed ticket before the handoff; an
  intent-gap record can be ratified by the build under a standing delegation committed to the
  consumer's CLAUDE.md, cited by blob permalink in `ratified_by:`, and a pending ratification is
  no longer a review finding.
  Migration: to let builds ratify, commit a delegation line to CLAUDE.md (see SECOND-SHIFT.md).
  Installing second-shift-ci.yml as a required check is recommended: its freshness arm is what
  refuses a head that moved after its verdict.
- **Record who decided instead of waiting for a signature (#872)** (#872)
  the lane no longer waits for a ratification signature. An
  intent-gap record names who decided, including the agent acting under
  standing delegation; review no longer withholds a verdict to hand the round
  back, and the `review-paused` state is gone.
  Migration: a record with no `decided_by:` key that carries `ratified: yes`
  with its `ratified_by:` URL still counts as decided, until the next major
  removes the legacy read; any other record needs `decided_by:`
  (`user-answered` or `user-delegated`) before it merges at a boundary that
  checks it, and a pause-and-ask region needs `user-answered`, a comment
  naming it, or an operator override.

### `review-toolkit` 8.0.3 → 8.0.4

- **Record who decided instead of waiting for a signature (#872)** (#872)
  the lane no longer waits for a ratification signature. An
  intent-gap record names who decided, including the agent acting under
  standing delegation; review no longer withholds a verdict to hand the round
  back, and the `review-paused` state is gone.
  Migration: a record with no `decided_by:` key that carries `ratified: yes`
  with its `ratified_by:` URL still counts as decided, until the next major
  removes the legacy read; any other record needs `decided_by:`
  (`user-answered` or `user-delegated`) before it merges at a boundary that
  checks it, and a pause-and-ask region needs `user-answered`, a comment
  naming it, or an operator override.
- **Review scores the code against the decision record (#873)** (#873)
  review scores every decision-record intent row of the lane spec
  (honored / violated / departed / undeterminable) in a `## Decision scorecard`,
  and the verdict writer and merge boundary refuse an approve beside a violated,
  undeterminable or undecided departed row. Specs with no intent rows keep the
  `## AC scorecard`. The scope reviewer grades only ticket items no row covers;
  where the ticket and the record disagree, the record governs.
  Migration: an approved-but-unmerged PR whose spec declares intent rows and
  whose verdict carries only an AC scorecard goes red at the merge boundary and
  takes one fresh review round under the new skill.

### `second-shift` 10.0.0 → 10.0.1

- **Record-form defects must not cost a review round (#870)** (#870)
  `mark` refuses a stale render receipt on an armed ticket before the handoff; an
  intent-gap record can be ratified by the build under a standing delegation committed to the
  consumer's CLAUDE.md, cited by blob permalink in `ratified_by:`, and a pending ratification is
  no longer a review finding.
  Migration: to let builds ratify, commit a delegation line to CLAUDE.md (see SECOND-SHIFT.md).
  Installing second-shift-ci.yml as a required check is recommended: its freshness arm is what
  refuses a head that moved after its verdict.
- **Record who decided instead of waiting for a signature (#872)** (#872)
  the lane no longer waits for a ratification signature. An
  intent-gap record names who decided, including the agent acting under
  standing delegation; review no longer withholds a verdict to hand the round
  back, and the `review-paused` state is gone.
  Migration: a record with no `decided_by:` key that carries `ratified: yes`
  with its `ratified_by:` URL still counts as decided, until the next major
  removes the legacy read; any other record needs `decided_by:`
  (`user-answered` or `user-delegated`) before it merges at a boundary that
  checks it, and a pause-and-ask region needs `user-answered`, a comment
  naming it, or an operator override.

## v14.0.2

### `audit-toolkit` 5.0.0 → 5.0.1

- **docs: describe what ships — ask, build, review (#862)** (#862)
  the README, marketplace description and three skill sentences
  now describe what ships (ask, build, review) instead of a merge-boundary
  proof and a mutation figure. No behavior change.
  Migration: none.

### `dev-pipeline` 14.0.1 → 14.0.2

- **docs: describe what ships — ask, build, review (#862)** (#862)
  the README, marketplace description and three skill sentences
  now describe what ships (ask, build, review) instead of a merge-boundary
  proof and a mutation figure. No behavior change.
  Migration: none.

### `review-toolkit` 8.0.2 → 8.0.3

- **docs: describe what ships — ask, build, review (#862)** (#862)
  the README, marketplace description and three skill sentences
  now describe what ships (ask, build, review) instead of a merge-boundary
  proof and a mutation figure. No behavior change.
  Migration: none.

## v14.0.1

### `design-toolkit` 5.0.0 → 5.0.1

- **fix(review-toolkit,design-toolkit,dev-pipeline): escalate the retry, and hold figma-faithful-reviewer to an emit deadline (#856)** (#856)
  The review fan-out no longer retries a dead reviewer bit-identically
  — an attempt that returns empty text is retried with an escalating "stop
  exploring and emit now" mandate, which is what a turn-cap death needs and a
  verbatim repeat cannot give it. figma-faithful-reviewer gains a turn-numbered
  emit deadline and is enrolled in the emit-deadline lint.

### `dev-pipeline` 14.0.0 → 14.0.1

- **fix(review-toolkit,design-toolkit,dev-pipeline): escalate the retry, and hold figma-faithful-reviewer to an emit deadline (#856)** (#856)
  The review fan-out no longer retries a dead reviewer bit-identically
  — an attempt that returns empty text is retried with an escalating "stop
  exploring and emit now" mandate, which is what a turn-cap death needs and a
  verbatim repeat cannot give it. figma-faithful-reviewer gains a turn-numbered
  emit deadline and is enrolled in the emit-deadline lint.

### `review-toolkit` 8.0.1 → 8.0.2

- **fix(review-toolkit,design-toolkit,dev-pipeline): escalate the retry, and hold figma-faithful-reviewer to an emit deadline (#856)** (#856)
  The review fan-out no longer retries a dead reviewer bit-identically
  — an attempt that returns empty text is retried with an escalating "stop
  exploring and emit now" mandate, which is what a turn-cap death needs and a
  verbatim repeat cannot give it. figma-faithful-reviewer gains a turn-numbered
  emit deadline and is enrolled in the emit-deadline lint.

## v14.0.0

### `dev-pipeline` 13.1.0 → 14.0.0

- **The lane-env load failure is executed, and refuses as an environment error (#852)** (#852)
  the eight pipeline guards that load lane-env.sh now exit 2, not 1, when the
  library cannot be loaded — the same code each already uses for a usage or environment
  error. A caller keying on rc 1 for that case sees 2.
  Migration: none.
- **The retired LEAN_ spellings and the lean-overrides path are removed at the next major (#854)** (#854)
  the LANE_/LEAN_ compatibility layer is removed. Migration: export LANE_* instead
  of any LEAN_* knob; rename .claude/lean-overrides.tsv to .claude/lane-overrides.tsv if you
  carry one; export SECOND_SHIFT_BOUNDARY_EVIDENCE instead of SECOND_SHIFT_LEAN_EVIDENCE;
  and re-copy second-shift-ci-check.sh into your repo. A retired spelling left in place is
  now inert rather than an error.
  **BREAKING:** the retired LEAN_* environment spellings, the .claude/lean-overrides.tsv register path, and the SECOND_SHIFT_LEAN_EVIDENCE seam no longer resolve. They are ignored silently, so a stale export produces an unoverridden run rather than an error.

### `second-shift` 9.0.0 → 10.0.0

- **The retired LEAN_ spellings and the lean-overrides path are removed at the next major (#854)** (#854)
  the LANE_/LEAN_ compatibility layer is removed. Migration: export LANE_* instead
  of any LEAN_* knob; rename .claude/lean-overrides.tsv to .claude/lane-overrides.tsv if you
  carry one; export SECOND_SHIFT_BOUNDARY_EVIDENCE instead of SECOND_SHIFT_LEAN_EVIDENCE;
  and re-copy second-shift-ci-check.sh into your repo. A retired spelling left in place is
  now inert rather than an error.
  **BREAKING:** the retired LEAN_* environment spellings, the .claude/lean-overrides.tsv register path, and the SECOND_SHIFT_LEAN_EVIDENCE seam no longer resolve. They are ignored silently, so a stale export produces an unoverridden run rather than an error.

## v13.1.0

### `dev-pipeline` 13.0.1 → 13.1.0

- **feat(dev-pipeline): runs launch detached and never park on worktree prompts (#849)** (#849)
  /dev-pipeline:run no longer ends a run as build-session-failed
  when the BUILD session tries to enter its lane worktree with the harness
  worktree tool; spawned sessions are denied EnterWorktree/ExitWorktree.
  Migration: none.
  /dev-pipeline:run launches with `orchestrate.sh --detach`, which
  returns at once and logs the run to <pipelineStateDir>/<issue>-lean-run-*.log,
  ending with `detached run exited rc=<n>`.
  Migration: none.

## v13.0.1

### `dev-pipeline` 13.0.0 → 13.0.1

- **fix(review-toolkit): stage workflow scripts before dispatching them (#846)** (#846)
  review-lead, pr-revision, decomposition-reviewer and intake-orchestrator now stage their Workflow script into the session scratchpad before dispatching it; the previously documented bare-filename and plugin-cache paths were both refused by the Workflow tool.

### `intake-toolkit` 5.0.0 → 5.0.1

- **fix(review-toolkit): stage workflow scripts before dispatching them (#846)** (#846)
  review-lead, pr-revision, decomposition-reviewer and intake-orchestrator now stage their Workflow script into the session scratchpad before dispatching it; the previously documented bare-filename and plugin-cache paths were both refused by the Workflow tool.

### `review-toolkit` 8.0.0 → 8.0.1

- **fix(review-toolkit): stage workflow scripts before dispatching them (#846)** (#846)
  review-lead, pr-revision, decomposition-reviewer and intake-orchestrator now stage their Workflow script into the session scratchpad before dispatching it; the previously documented bare-filename and plugin-cache paths were both refused by the Workflow tool.

## v13.0.0

### `audit-toolkit` 4.0.1 → 5.0.0

- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.

### `design-toolkit` 4.0.6 → 5.0.0

- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.

### `dev-pipeline` 12.5.1 → 13.0.0

- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.
- **fix(dev-pipeline): P9 is a gate — a departure from a ratified intent row needs an intent-gap record (#840)** (#840)
  milestone 1 refuses a spec that departs from a user-answered or
  user-delegated receipt row without an intent-gap record on the branch (P9);
  `lean-gate.sh verdict --hand-back ratification` writes that record from the
  review side with no verdict, milestone 4 returns the new exit 11 on it, and
  the scheduler's new `review-paused` terminal stops the lane for an operator
  ruling instead of spending rounds. Migration: a spec that already carries a
  `DEPARTURE — <reason>` row against an intent row now needs the record before
  milestone 1 clears; `tools/lane-bench-classes.tsv` maps `review-paused` to
  `paused`.
- **review-lead's default panel on the pipeline path: scope-completeness only, the rest opt-in (#841)** (#841)
  /dev-pipeline:review now fans out to scope-completeness-reviewer by
  default; security-reviewer, a11y-reviewer and unit-test-mutation-reviewer are
  opt-in, selected by a `review panel` Decision Ledger row in the ticket's spec
  or by the new `reviewers.default[]` config key. Every other invocation path is
  unchanged, as are db/pipeline/repo-local reviewers and design fidelity.
  Migration: none — a repo that wants one of the three on every pipeline round
  adds it to `reviewers.default[]`.
  the review-lead panel docs illustrate the per-ticket opt-in row with
  the 4-column committed-spec arity instead of the 5-column receipt arity, so an
  operator copying it no longer trips the spec's ledger lint.
  Migration: none.
- **fix(dev-pipeline): the readyProbe retries, reports what it saw, and charges nothing (#845)** (#845)
  The armed render's readyProbe now takes three readings instead of one, reports the HTTP status or curl exit it actually saw, and no longer spends a milestone-3 fix attempt when the prerequisite is unreachable.

### `intake-toolkit` 4.3.0 → 5.0.0

- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.
- **fix(dev-pipeline): P9 is a gate — a departure from a ratified intent row needs an intent-gap record (#840)** (#840)
  milestone 1 refuses a spec that departs from a user-answered or
  user-delegated receipt row without an intent-gap record on the branch (P9);
  `lean-gate.sh verdict --hand-back ratification` writes that record from the
  review side with no verdict, milestone 4 returns the new exit 11 on it, and
  the scheduler's new `review-paused` terminal stops the lane for an operator
  ruling instead of spending rounds. Migration: a spec that already carries a
  `DEPARTURE — <reason>` row against an intent row now needs the record before
  milestone 1 clears; `tools/lane-bench-classes.tsv` maps `review-paused` to
  `paused`.

### `review-toolkit` 7.3.0 → 8.0.0

- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.
- **review-lead's default panel on the pipeline path: scope-completeness only, the rest opt-in (#841)** (#841)
  /dev-pipeline:review now fans out to scope-completeness-reviewer by
  default; security-reviewer, a11y-reviewer and unit-test-mutation-reviewer are
  opt-in, selected by a `review panel` Decision Ledger row in the ticket's spec
  or by the new `reviewers.default[]` config key. Every other invocation path is
  unchanged, as are db/pipeline/repo-local reviewers and design fidelity.
  Migration: none — a repo that wants one of the three on every pipeline round
  adds it to `reviewers.default[]`.
  the review-lead panel docs illustrate the per-ticket opt-in row with
  the 4-column committed-spec arity instead of the 5-column receipt arity, so an
  operator copying it no longer trips the spec's ledger lint.
  Migration: none.

### `second-shift` 8.1.0 → 9.0.0

- **The shipped pointers name the current pipeline skills (#834)** (#834)
  the shipped consumer template, the config schema's ticketTag
  description and the pipeline-aborted issue form now name /dev-pipeline:run,
  /dev-pipeline:build and /dev-pipeline:review instead of the deprecated -lean
  aliases. A repo onboarded from here on is pointed at the current spelling.
  Migration: none — the -lean aliases still resolve, so an already-copied
  template keeps working.
- **The pipeline's guards and LEAN_ identifiers drop the lean name (#839)** (#839)
  the pipeline's guards are renamed — `lean-gate.sh` is `milestone-gate.sh`,
  `lean-evidence.sh` is `boundary-evidence.sh`, `lean-reconcile.sh` is `reconcile.sh`,
  `orchestrate-lean.sh` is `orchestrate.sh`, `check-lean-chain.sh` is `check-lane-chain.sh`,
  and `.claude/lean-overrides.tsv` is `.claude/lane-overrides.tsv`. `LEAN_*` environment
  knobs are `LANE_*`; the old spelling still resolves with a one-time stderr notice and is
  removed at the next major.
  Migration: (1) re-copy `plugins/second-shift/templates/consumer/second-shift-ci-check.sh`
  into your repo — an existing copy fetches `lean-evidence.sh` by literal path at your
  pinned ref and its CI breaks the moment you bump the pin to this release; (2) rename
  `.claude/lean-overrides.tsv` to `.claude/lane-overrides.tsv` when you carry one;
  (3) `/dev-pipeline:build-lean`, `:review-lean` and `:run-lean` no longer resolve — use
  `/dev-pipeline:build`, `:review` and `:run`.
  **BREAKING:** `second-shift-ci-check.sh` must be re-copied into every onboarded repo, and the three `-lean` skill aliases are removed.
- **review-lead's default panel on the pipeline path: scope-completeness only, the rest opt-in (#841)** (#841)
  /dev-pipeline:review now fans out to scope-completeness-reviewer by
  default; security-reviewer, a11y-reviewer and unit-test-mutation-reviewer are
  opt-in, selected by a `review panel` Decision Ledger row in the ticket's spec
  or by the new `reviewers.default[]` config key. Every other invocation path is
  unchanged, as are db/pipeline/repo-local reviewers and design fidelity.
  Migration: none — a repo that wants one of the three on every pipeline round
  adds it to `reviewers.default[]`.
  the review-lead panel docs illustrate the per-ticket opt-in row with
  the 4-column committed-spec arity instead of the 5-column receipt arity, so an
  operator copying it no longer trips the spec's ledger lint.
  Migration: none.

## v12.5.1

### `dev-pipeline` 12.5.0 → 12.5.1

- **fix(dev-pipeline): the scheduler's transcript readers follow CLAUDE_CONFIG_DIR (#835)** (#835)
  the scheduler resolves payload transcripts through CLAUDE_CONFIG_DIR,
  so a machine with a relocated Claude home no longer ends every finished BUILD as
  build-session-failed with an empty transcript to diagnose it from.
  Migration: none.

## v12.5.0

### `dev-pipeline` 12.4.4 → 12.5.0

- **feat(dev-pipeline): the pipeline drops its "lean" name (#829)** (#829)
  the pipeline's three skills are renamed to /dev-pipeline:run, /dev-pipeline:build
  and /dev-pipeline:review. The -lean spellings still resolve as deprecated aliases for one
  minor and are removed in the next major. The staged lane's merge-boundary gate
  (scripts/check-pipeline-chain.sh) is deleted, so a hand-cut branch carrying no committed
  spec is now claimed by no chain gate.
  Migration: a consumer that advances its second-shift pin past this release must also refresh
  its vendored second-shift-ci-check.sh (re-run /second-shift:onboard), because that copy
  fetches lean-evidence.sh by its pre-move path and a moved path is reported as drift.

### `intake-toolkit` 4.2.1 → 4.3.0

- **feat(dev-pipeline): the pipeline drops its "lean" name (#829)** (#829)
  the pipeline's three skills are renamed to /dev-pipeline:run, /dev-pipeline:build
  and /dev-pipeline:review. The -lean spellings still resolve as deprecated aliases for one
  minor and are removed in the next major. The staged lane's merge-boundary gate
  (scripts/check-pipeline-chain.sh) is deleted, so a hand-cut branch carrying no committed
  spec is now claimed by no chain gate.
  Migration: a consumer that advances its second-shift pin past this release must also refresh
  its vendored second-shift-ci-check.sh (re-run /second-shift:onboard), because that copy
  fetches lean-evidence.sh by its pre-move path and a moved path is reported as drift.

### `second-shift` 8.0.4 → 8.1.0

- **feat(dev-pipeline): the pipeline drops its "lean" name (#829)** (#829)
  the pipeline's three skills are renamed to /dev-pipeline:run, /dev-pipeline:build
  and /dev-pipeline:review. The -lean spellings still resolve as deprecated aliases for one
  minor and are removed in the next major. The staged lane's merge-boundary gate
  (scripts/check-pipeline-chain.sh) is deleted, so a hand-cut branch carrying no committed
  spec is now claimed by no chain gate.
  Migration: a consumer that advances its second-shift pin past this release must also refresh
  its vendored second-shift-ci-check.sh (re-run /second-shift:onboard), because that copy
  fetches lean-evidence.sh by its pre-move path and a moved path is reported as drift.

## v12.4.5

### `dev-pipeline` 12.4.3 → 12.4.4

- **fix(dev-pipeline): run-lean reads the transcript before believing blocked or working (#819)** (#819)
  run-lean no longer ends a lane build-session-failed, or waits
  out the session ceiling, on a BUILD session that has already signed off
  — the transcript's own end-of-turn is read before the agent view's word.
  Migration: none.
- **test(dev-pipeline): the scheduler's signal traps get the two cases that kill their mutants (#824)** (#824)
- **fix(dev-pipeline): the verdict gate refuses an empty panel (review-lean 5c) (#826)** (#826)
  `lean-gate.sh verdict` refuses a `--panel` that names no reviewer — empty,
  `none`, or only separators — and writes no record, so review-lean 5c's hand-back is a
  gate condition rather than prose and a lane with no reviewer available terminates
  `review-dark` instead of `approved`. `--panel` is now required on every ticket, not
  only an armed one.
  Migration: none — verdict records written before this are read unchanged.
- **fix(dev-pipeline): run-lean stops a session it settled as done (#828)** (#828)
  run-lean stops each supervised session as it settles `done`, instead
  of leaving the finished session's process resident until something else reaps
  it. Migration: none.

## v12.4.4

### `dev-pipeline` 12.4.2 → 12.4.3

- **fix(dev-pipeline): execute arm 2b's cut list for review-lean (#807)** (#807)
  none. The R-4 bullet's operative clause was already carried
- **The lean scheduler spawns claude --bg and reads a real session state (#810)** (#810)
  run-lean spawns each payload with `claude --bg` and polls
  `claude agents --json --all` for a documented state instead of reading a
  print-mode exit code. A payload waiting on its own background work is no
  longer cut off by the wait ceiling; one that ends its turn with nothing in
  flight is detected and stopped; one that asks a question ends the run as
  `build-blocked`/`review-blocked` rather than as a silent exit 0 with no PR.
  Exit 7 now stops the live session instead of bounding damage at one spawn,
  and every spawn's id reaches the log with `claude attach <id>` beside it.
  Migration: none — `LEAN_SPAWN_BG_WAIT_CEILING_MS` is retired and replaced by
  `LEAN_SPAWN_IDLE_CEILING_MS`; `LEAN_SPAWN_POLL_SECS` is new.
  the lean scheduler's supervised-session transport lands narrowed to the operator's
  ratified fallback, and its stop messages now name a session id that resolves and a payload
  transcript that is not empty.
  Migration: none.
  the lean scheduler no longer reports a session the supervisor already
  ended as "still in flight", and no longer stops it a second time.
  Migration: none.
  the lean scheduler's session ceiling bounds a whole session rather
  than a silence and defaults above the measured BUILD duration, so a healthy
  long-running session is no longer stopped mid-work; an unreadable premise now
  fails closed DURING a live session as it already did before one, on its own
  interval rather than every poll tick; every spawn's ledger row is closed
  whichever way the phase ended; and the payload's environment travels by file
  rather than on the command line.
  Migration: none — LEAN_SPAWN_IDLE_CEILING_MS was never released, and is
  LEAN_SPAWN_SESSION_CEILING_MS on this branch.
  the lean scheduler now forwards SECOND_SHIFT_CONFIG to each spawned
  payload, so a run launched with an alternate config reaches the gate instead of
  silently falling back to the committed one and targeting the wrong base branch.
  Migration: none — pass an absolute path, since the value travels verbatim.
- **fix(dev-pipeline): the bg spawn reads the id column, not the name (#816)** (#816)
  run-lean no longer dies `spawn-unreadable` roughly ninety seconds into every
  run — the session id was parsed out of the wrong column of the dispatch line, so each
  poll and each stop addressed a handle the agent listing does not carry.
  Migration: none.

## v12.4.3

### `dev-pipeline` 12.4.1 → 12.4.2

- **fix(run-lean): raise the spawned payload's background-wait ceiling above a plan-stage reviewer (#793)** (#793)
  run-lean now spawns every payload with a 30-minute background-task wait ceiling instead of the harness default of 600s, so a milestone that must dispatch an agent — an armed milestone 3's plan review — no longer ends its turn mid-dispatch and strands the run with no PR. Set LEAN_SPAWN_BG_WAIT_CEILING_MS to override.

## v12.4.2

### `second-shift` 8.0.3 → 8.0.4

- **fix(doctor): the design grill asks a root for a render harness only if it renders anything (#790)** (#790)
  doctor no longer FAILs a repo with no tracked rendering surface for a
  missing `design.liveRender`. On a be-fe-pair, `design.provider` in the shared
  config produced a FAIL at the backend root that only a waiver could clear; the
  check is now reported as not-evaluated there, the way the other
  rendering-surface checks already were. A repo that does own the surface, and any
  root outside a readable work tree, is unaffected.
  Migration: a `grillWaivers` entry added only to silence this FAIL on a
  non-rendering root can be dropped.

## v12.4.1

### `dev-pipeline` 12.4.0 → 12.4.1

- **fix(build-lean): the design lane arms only the repo that owns the render harness (#788)** (#788)
  on a multi-repo topology, `design.provider` arms only the repo named
  by `design.liveRender.cwd`. A consumer whose render harness lives in a sibling
  repo is no longer asked for a `## Design` section or a `design-disarm`
  override on the other repo's tickets. A `liveRender.cwd` naming no topology
  repo is now a milestone-1 error rather than a milestone-3 one.
  Migration: none.

## v12.4.0

### `dev-pipeline` 12.3.0 → 12.4.0

- **fix(dev-pipeline): delete the amended-spec blocker's second clause (#776)** (#776)
  none — deletes dead prose and reconciles a triage record; no
  consumer-visible behavior change.
- **refactor(tools): delete the fixture reaper and the shared-tmpdir condition it existed for (#784)** (#784)
- **feat(build-lean): mark asserts step 7's PR-body obligations itself (#785)** (#785)
  `bash G mark <issue>` now refuses (rc=1) a PR whose body is
  missing checklist step 7's obligations — draft state, `Closes #<issue>`,
  or the committed spec link — instead of surfacing the same gap only at
  close-out after a review round is spent. No progress-file row is written
  and no fix-budget attempt is charged; re-run mark once the body is fixed.
  Migration: none.

## v12.3.0

### `dev-pipeline` 12.2.4 → 12.3.0

- **feat(dev-pipeline): cost per merged PR is a committed number (#754)** (#754)
  lean-gate.sh close-out publishes a cost_usd: <amount|unavailable>
  key on the closing comment (a bullet, every closed-out run) and the PR
  description (inside the cost block, whenever one is published), and
  plugins/dev-pipeline/cost-tracking-setup.md documents a recipe to read it
  back — with legacy-PR fallback — across the last 10 merged PRs.
  Migration: none.
- **a guard's paired suite never invoked the scorecard entry point (#764)** (#764)
- **BOUNDED_EXPLORATION gets the numbered emit deadline its own root-cause note prescribes (#770)** (#770)
  Reviewers dispatched on code-review's generic branch now carry a numbered
  emit deadline, so a reviewer that would have spent its whole turn budget grounding
  emits a usable verdict instead of dying dark at the cap. Affects every reviewer
  except scope-completeness and unit-test-mutation, which already carried the
  equivalent emit-as-you-go nudge.
  Migration: none.
- **review-lead's round-2 panel narrowing defers to the lean lane's inheritance contract (#730)** (#730)
  review-lead's round-2 "reduce reviewer lineup" rule now defers to a
  caller-supplied inheritance contract (the lean lane's), so a fix that breaks
  a criterion nobody flagged in round 1 is still re-scored. Migration: none.
- **the milestone-3 kill guard waits for the lane it is about to kill (#772)** (#772)
- **feat(review-toolkit): Step 4b mandates the re-dispatch that recovers a dark reviewer (#773)** (#773)
  review-lead now re-dispatches a reviewer that went dark before
  recording a coverage gap, and a reviewer still dark afterwards escalates by
  a declared set — a hard "Ready to merge? = No" for security-reviewer and
  scope-completeness-reviewer, a voided round for design fidelity on an armed
  spec, a visibility note for the rest. review-lean's --panel key now counts a
  reviewer the re-dispatch recovered.
  Migration: none.

### `review-toolkit` 7.2.3 → 7.3.0

- **fix(review-toolkit): spec-reviewer dispatches on Opus again (#767)** (#767)
  spec-reviewer no longer dies on an Opus safeguard, so intake's spec
  review stops going silently dark on its default dispatch. The rationale
  field's contract is unchanged.
  Migration: none.
- **review-lead's round-2 panel narrowing defers to the lean lane's inheritance contract (#730)** (#730)
  review-lead's round-2 "reduce reviewer lineup" rule now defers to a
  caller-supplied inheritance contract (the lean lane's), so a fix that breaks
  a criterion nobody flagged in round 1 is still re-scored. Migration: none.
- **feat(review-toolkit): Step 4b mandates the re-dispatch that recovers a dark reviewer (#773)** (#773)
  review-lead now re-dispatches a reviewer that went dark before
  recording a coverage gap, and a reviewer still dark afterwards escalates by
  a declared set — a hard "Ready to merge? = No" for security-reviewer and
  scope-completeness-reviewer, a voided round for design fidelity on an armed
  spec, a visibility note for the rest. review-lean's --panel key now counts a
  reviewer the re-dispatch recovered.
  Migration: none.

## v12.2.4

### `design-toolkit` 4.0.5 → 4.0.6

- **An armed claude-design run has no plan-stage reviewer, so its translation plan is still graded by nobody (#750)** (#750)
  an armed claude-design lean run now has a plan-stage reviewer.
  Milestone 3 refuses to render until design-faithful-plan-reviewer's verdict is
  committed, the same mandate the figma family has carried since #710, and the
  design-faithful skill gained the translation-plan step that produces the
  artifact it grades. Migration: none — a claude-design ticket that was armed
  before this now owes one dispatch and one 'lean-gate.sh plan-review' record.
  an armed claude-design run's translation-plan step now documents the `node`, `RS` and
  `px` columns milestone 3 asserts on the dimensions table, so a plan written to the step passes
  the gate instead of spending a fix attempt on a column the step never named.
  Migration: none.

### `dev-pipeline` 12.2.3 → 12.2.4

- **An armed claude-design run has no plan-stage reviewer, so its translation plan is still graded by nobody (#750)** (#750)
  an armed claude-design lean run now has a plan-stage reviewer.
  Milestone 3 refuses to render until design-faithful-plan-reviewer's verdict is
  committed, the same mandate the figma family has carried since #710, and the
  design-faithful skill gained the translation-plan step that produces the
  artifact it grades. Migration: none — a claude-design ticket that was armed
  before this now owes one dispatch and one 'lean-gate.sh plan-review' record.
  an armed claude-design run's translation-plan step now documents the `node`, `RS` and
  `px` columns milestone 3 asserts on the dimensions table, so a plan written to the step passes
  the gate instead of spending a fix attempt on a column the step never named.
  Migration: none.

## v12.2.3

### `dev-pipeline` 12.2.2 → 12.2.3

- **The reviewer's unmet-AC blocker becomes a per-AC scorecard the gate can refuse (#755)** (#755)
  a lean review verdict now carries a machine-readable `## AC scorecard`
  over `satisfied` / `unsatisfied` / `divergent-inert` / `undeterminable`, with
  one row per AC-n the committed spec declares. `lean-gate.sh verdict` refuses to
  write an `approve` that scores its own criterion unsatisfied or undeterminable,
  or is silent about one the spec declares, and `lean-evidence.sh` refuses the
  same record at the merge boundary — so a hand-written record answers to it too.
  A `divergent-inert` row must cite both an impact measurement and a filed
  follow-up.
  Migration: fail-closed from this release, with no grace window. Only the record
  at the boundary is ever re-read and merged records are never re-graded, so an
  in-flight PR is fixed by one re-run of `lean-gate.sh verdict` with the section
  in `--summary-file`.

## v12.2.2

### `design-toolkit` 4.0.4 → 4.0.5

- **No gate reads a rendered measurement against the plan's design dimensions (#744)** (#744)
  `lean-gate.sh` milestone 3 compares rendered sizes against the translation
  plan. The plan's sized-node table now declares `node`, `RS` and `px` (`<w>×<h>`, integer
  or `-` per axis) beside the prose `dimensions` cell, and `design-toolkit:figma-faithful`
  step 7 emits them. New optional config `design.liveRender.tolerancePx` (non-negative
  integer, default 2) is the pixel tolerance both new reds are expressed in.
  Migration: a consumer whose spec arms the design lane must have its live-render harness
  emit `{out}.rects.json` — a JSON object keyed by the plan's node names carrying rendered
  CSS `width`/`height`, `{}` when a state has nothing to report — or milestone 3 reds. An
  armed run already in flight re-emits its plan with the three new columns.

### `dev-pipeline` 12.2.1 → 12.2.2

- **No gate reads a rendered measurement against the plan's design dimensions (#744)** (#744)
  `lean-gate.sh` milestone 3 compares rendered sizes against the translation
  plan. The plan's sized-node table now declares `node`, `RS` and `px` (`<w>×<h>`, integer
  or `-` per axis) beside the prose `dimensions` cell, and `design-toolkit:figma-faithful`
  step 7 emits them. New optional config `design.liveRender.tolerancePx` (non-negative
  integer, default 2) is the pixel tolerance both new reds are expressed in.
  Migration: a consumer whose spec arms the design lane must have its live-render harness
  emit `{out}.rects.json` — a JSON object keyed by the plan's node names carrying rendered
  CSS `width`/`height`, `{}` when a state has nothing to report — or milestone 3 reds. An
  armed run already in flight re-emits its plan with the three new columns.

## v12.2.1

### `design-toolkit` 4.0.3 → 4.0.4

- **design-toolkit gets evals: three fixture sets, three recorded baselines, one prompt fix (#713)** (#713)
  design-toolkit ships evals for figma-faithful-reviewer,
  figma-faithful-plan-reviewer and figma-faithful-spec-reviewer —
  four labeled fixtures and a locked 3-dimension rubric each, run with
  the agent-eval-kit loop. Operator-run and model-billed; never in CI.
  Migration: none.
  each design-toolkit eval dir now carries a CLOSEOUT-BASELINE.md
  recording its measured pre-edit pass rates, per-fixture and
  per-dimension, with the provenance a later run needs to compare
  against it. Migration: none.
  figma-faithful-spec-reviewer now reviews a lean-lane spec
  instead of returning `N/A` on it — the `N/A` condition is narrowed to
  an input that is not a design artifact at all, and a design artifact
  missing sections is reviewed with the un-runnable checks named.
  figma-faithful-plan-reviewer's deferrals to it are corrected in step.
  Migration: none.
- **The translation plan is asserted for shape and graded by nobody (#741)** (#741)
  on an armed lean run, milestone 3 now refuses to render until the
  provider's translation-plan reviewer's verdict is committed at
  `<plansDir>/<key>-lean-plan-review.md`. The build session dispatches the
  reviewer and writes the record with `lean-gate.sh plan-review <issue>
  --verdict <pass|fix-and-go|block> --summary-file <findings> --model <m>`;
  `block` reds the milestone quoting the first finding, `pass` and `fix-and-go`
  proceed. A design family with no plan-stage reviewer agent is declared
  unreviewed instead of blocked.
  Migration: none — the artifact is required only on a ticket whose committed
  spec arms the design lane against a figma handoff.

### `dev-pipeline` 12.2.0 → 12.2.1

- **pipeline-doctor-selftest's sibling arm asks resolve_sibling, not the monorepo path (#706)** (#706)
  pipeline-doctor-selftest's sibling-delegation check resolves through the
  real resolve_sibling ladder instead of a monorepo path join, so it no longer reports
  every sibling selftest as deleted when the plugin runs from an install cache; and a
  red from install-topology-selftest now quotes the failing suite's own FAIL line
  rather than the first line that merely contains the word 'failed'.
  Migration: none.
  a red from install-topology-selftest now reports a signal-killed suite as
  infra with its signal number, instead of quoting the last line it happened to print —
  which for a suite killed mid-run is a passing assertion.
  Migration: none.
- **An unrunnable-pair red names its failing cases, and lean-gate's mutation coverage comes back (#715)** (#715)
  an `unrunnable pair` red now names the paired suite's failing case(s)
  instead of printing a blind tail of its log, and says so explicitly when the
  suite failed without naming one.
  Migration: none.
  the shipped lean-gate selftest no longer fails when its own scratch
  directory path contains the word "mutation" — #580's assertions read the gate's
  words rather than the fixture's path — and its dangling-symlink never-clobber
  case now fires under GNU cp as well as BSD cp.
  Migration: none.
- **design-toolkit gets evals: three fixture sets, three recorded baselines, one prompt fix (#713)** (#713)
  design-toolkit ships evals for figma-faithful-reviewer,
  figma-faithful-plan-reviewer and figma-faithful-spec-reviewer —
  four labeled fixtures and a locked 3-dimension rubric each, run with
  the agent-eval-kit loop. Operator-run and model-billed; never in CI.
  Migration: none.
  each design-toolkit eval dir now carries a CLOSEOUT-BASELINE.md
  recording its measured pre-edit pass rates, per-fixture and
  per-dimension, with the provenance a later run needs to compare
  against it. Migration: none.
  figma-faithful-spec-reviewer now reviews a lean-lane spec
  instead of returning `N/A` on it — the `N/A` condition is narrowed to
  an input that is not a design artifact at all, and a design artifact
  missing sections is reviewed with the un-runnable checks named.
  figma-faithful-plan-reviewer's deferrals to it are corrected in step.
  Migration: none.
- **Telemetry that is on but exporting nowhere costs a whole run before anyone finds out (#727)** (#727)
  run-lean's preflight now reports whether a run's spend will be
  priceable, naming `OTEL_METRICS_EXPORTER` when telemetry is enabled with no
  exporter configured — before any session is spawned, rather than as a
  `totalUsd: null` cost block hours later. Advisory only; no exit code changes.
  Migration: none.
- **Milestone 1 reads the open-region shapes tickets actually use, and refuses the ones it cannot (#716)** (#716)
  build-lean's milestone 1 now reads a bullet-form `## Open regions` section — including
  a disposition token on a bullet's continuation line — and a section heading carrying trailing
  text, in both the issue body and the pre-flight ledger. A section that declares regions in no
  recognized shape, or an `OR-n` with no recognizable disposition, is now refused as an
  environment error naming every affected source and region, where it previously passed the gate
  silently. The refusal spends no fix attempt. Migration: a ticket whose open-regions section is
  prose without `OR-n` ids, or whose disposition is stated without its token, will now stop
  milestone 1 — rewrite the section as a table row or an id-bearing bullet. The accepted shapes
  are documented in intake-toolkit's interviewing-baseline skill.
- **close-out's merged-PR reachability, and the seven sites stating its rule wrongly (#728)** (#728)
  close-out now completes when an operator merges the PR before the run
  reaches milestone 5. Previously the identity stamp still required an open PR, so
  the run's cost-log row was never written and its PR kept a stale cost block. The
  claimed label's release is unchanged — the unclaim workflow still fires on the
  tracker item's close.
  Migration: none.
- **check-guard-budget.sh and the Guard-mass trailer are deleted (#732)** (#732)
  none (repo CI only). Migration: drop Guard-mass: trailers.
- **The provider's fidelity reviewer is mandatory on an armed run, and the verdict names who reviewed (#729)** (#729)
  on an armed design ticket the provider's fidelity reviewer is now
  dispatched unconditionally rather than on a path-glob judgment, a round that
  loses it to a dark reviewer is voided instead of recorded, and the verdict
  record carries a new `panel:` header naming the reviewers the round got a
  result back from. `bash G verdict` requires `--panel` on an armed spec and
  refuses one omitting the reviewer the handoff host implies; milestone 4 and
  the merge boundary's evidence arm 8 assert the same. The reviewer family comes
  from the `## Design` handoff link's host (a figma.com URL, or claude.ai under
  /design), never from config, and milestone 1 refuses an armed spec whose
  handoff host is unrecognisable or disagrees with `design.provider`.
  Migration: none. No repo in this marketplace arms a design lane today, and
  consumers fetch the merge boundary at their own pinned ref, so nothing in
  flight turns red until a consumer bumps.
- **The continuation stack is deleted: one BUILD spawn, then a human (#734)** (#734)
  `/dev-pipeline:run-lean` spawns BUILD once per round. A build session
  that ends without an open PR, or with one and uncommitted or unpushed work in
  its lane worktree, now stops the run for a human to read rather than being
  re-spawned on a budget. `lean-gate.sh progress <issue>` requires `--satisfied`
  or `--obligations`; the bare form and `--infra` are removed.
  Migration: `--max-continuations` is removed and refuses with a message naming
  the removal. A lane that relied on the recovery spawn pushes from the lane
  worktree by hand and re-launches.
- **`Design: none` on a provider repo needs a gate-visible design-disarm override (#736)** (#736)
  on a repo configured with design.provider, a spec that disarms the design render
  lane with `Design: none — <reason>` now requires a gate-visible `design-disarm` operator
  override (`operator-override.sh record --gate design-disarm --scope design-disarm --issue <n>
  …`) — milestone 1 reds naming the exact command until one is recorded. The committed verdict
  on a disarmed, overridden ticket carries `fidelity: not-applicable (override: <ref>)`, and the
  merge boundary refuses a PR whose cited ref does not resolve to a real record.
  Migration: none — a repo with no design.provider configured is unaffected, and an already-armed
  or already-unarmed ticket is unaffected.
- **refactor(dev-pipeline): milestone 4 stops re-checking what the merge boundary already checks (#738)** (#738)
  milestone 4 no longer re-checks the verdict record's reconciliation keys
  or its patch freshness; lean-evidence.sh at the merge boundary remains the check of
  record for both. A commit pushed after an approve now leaves `bash G 4` green and
  reds the PR instead, so land fixes before the handoff.
  Migration: none.
- **The enforced mutation sweep moves off the nightly cron onto the merge, and a red becomes a filed issue (#740)** (#740)
  the mutation sweep's enforced tier moves off the nightly cron onto a
  merge-time, diff-scoped run with deferral disabled (MUTATION_SWEEP_NO_DEFER),
  and a red merge-time or monthly-audit run now files a deduplicated GitHub
  issue carrying the survivor ids instead of reddening a cron dashboard. The PR
  lane's deferral decisions and report enum are unchanged.
  Migration: none.
- **The translation plan is asserted for shape and graded by nobody (#741)** (#741)
  on an armed lean run, milestone 3 now refuses to render until the
  provider's translation-plan reviewer's verdict is committed at
  `<plansDir>/<key>-lean-plan-review.md`. The build session dispatches the
  reviewer and writes the record with `lean-gate.sh plan-review <issue>
  --verdict <pass|fix-and-go|block> --summary-file <findings> --model <m>`;
  `block` reds the milestone quoting the first finding, `pass` and `fix-and-go`
  proceed. A design family with no plan-stage reviewer agent is declared
  unreviewed instead of blocked.
  Migration: none — the artifact is required only on a ticket whose committed
  spec arms the design lane against a figma handoff.

### `intake-toolkit` 4.2.0 → 4.2.1

- **Milestone 1 reads the open-region shapes tickets actually use, and refuses the ones it cannot (#716)** (#716)
  build-lean's milestone 1 now reads a bullet-form `## Open regions` section — including
  a disposition token on a bullet's continuation line — and a section heading carrying trailing
  text, in both the issue body and the pre-flight ledger. A section that declares regions in no
  recognized shape, or an `OR-n` with no recognizable disposition, is now refused as an
  environment error naming every affected source and region, where it previously passed the gate
  silently. The refusal spends no fix attempt. Migration: a ticket whose open-regions section is
  prose without `OR-n` ids, or whose disposition is stated without its token, will now stop
  milestone 1 — rewrite the section as a table row or an id-bearing bullet. The accepted shapes
  are documented in intake-toolkit's interviewing-baseline skill.

### `review-toolkit` 7.2.2 → 7.2.3

- **The provider's fidelity reviewer is mandatory on an armed run, and the verdict names who reviewed (#729)** (#729)
  on an armed design ticket the provider's fidelity reviewer is now
  dispatched unconditionally rather than on a path-glob judgment, a round that
  loses it to a dark reviewer is voided instead of recorded, and the verdict
  record carries a new `panel:` header naming the reviewers the round got a
  result back from. `bash G verdict` requires `--panel` on an armed spec and
  refuses one omitting the reviewer the handoff host implies; milestone 4 and
  the merge boundary's evidence arm 8 assert the same. The reviewer family comes
  from the `## Design` handoff link's host (a figma.com URL, or claude.ai under
  /design), never from config, and milestone 1 refuses an armed spec whose
  handoff host is unrecognisable or disagrees with `design.provider`.
  Migration: none. No repo in this marketplace arms a design lane today, and
  consumers fetch the merge boundary at their own pinned ref, so nothing in
  flight turns red until a consumer bumps.
- **review-lead's always-spawn core becomes a checklist-structured lead pass, and security-reviewer spawns on surface triggers (#733)** (#733)
  review-lead no longer spawns performance-reviewer, maintainability-reviewer,
  complexity-reviewer or test-coverage-reviewer; those four dimensions are now reviewed
  in-session by the review-lead pass, and security-reviewer spawns only on a security
  surface in the diff or when the repo carries a security-reviewer review-context file.
  Every reviewer remains registered and spawnable, so no config change is required.
  Consumers carrying `.claude/second-shift/review-context/<reviewer>.md` files for the
  four collapsed reviewers should know the lead pass now reads them itself — those files
  keep working and need no edit. Migration: none.

### `second-shift` 8.0.2 → 8.0.3

- **chore(docs): retire the spec and intent-gap records of closed lean runs from docs/plans (#725)** (#725)
- **close-out's merged-PR reachability, and the seven sites stating its rule wrongly (#728)** (#728)
  close-out now completes when an operator merges the PR before the run
  reaches milestone 5. Previously the identity stamp still required an open PR, so
  the run's cost-log row was never written and its PR kept a stale cost block. The
  claimed label's release is unchanged — the unclaim workflow still fires on the
  tracker item's close.
  Migration: none.

## v12.2.0

### `design-toolkit` 4.0.2 → 4.0.3

- **`fidelity: pass` must cite evidence, not assert it (#696)** (#696)
  an armed `--fidelity pass` verdict write is refused unless its
  summary carries a `## Design fidelity evidence` table scoring every declared
  render state — six named columns, every cell populated, and any deviation
  citing an AC-n or D-n the spec declares. The grammar is published in
  review-lean step 5b. This is tamper-evidence, not fidelity: it makes the
  claim falsifiable by a human reader and verifies nothing against the design.
  Already-committed verdict records are unaffected. Migration: a design-armed
  consumer must emit the table from its next review round onward.
- **The translation plan becomes an artifact milestone 3 asserts (#701)** (#701)
  an armed design ticket now owes a committed translation plan at
  `<plansDir>/<key>-lean-plan.md` — a `planned_from:` header the gate stamps, a
  `why this component` table and a `dimensions` table, every cell filled.
  Milestone 3 refuses without it, before the render pass. The figma-faithful
  plan reviewer now owns component-resolution suitability and blocks a
  control-bearing screen whose plan records no dimension row at all.
  Migration: none — unarmed and non-figma tickets are unaffected.

### `dev-pipeline` 12.1.0 → 12.2.0

- **Recover a cost block from the session transcript (#697)** (#697)
  a cost block is now recovered from the session transcript when the
  local OTel metrics file has no rows for the run — tokens, tiers, duration
  and cache-hit rate, with no USD (the transcript carries none). cost-log rows
  gain `source` and `tokens`; `totalUsd` is null on transcript-sourced rows,
  so a spend report should filter on `source == "otel"`.
  Migration: none.
- **`fidelity: pass` must cite evidence, not assert it (#696)** (#696)
  an armed `--fidelity pass` verdict write is refused unless its
  summary carries a `## Design fidelity evidence` table scoring every declared
  render state — six named columns, every cell populated, and any deviation
  citing an AC-n or D-n the spec declares. The grammar is published in
  review-lean step 5b. This is tamper-evidence, not fidelity: it makes the
  claim falsifiable by a human reader and verifies nothing against the design.
  Already-committed verdict records are unaffected. Migration: a design-armed
  consumer must emit the table from its next review round onward.
- **feat(dev-pipeline): price the transcript fallback from the session's cost-state record (#699)** (#699)
  the cost block's transcript fallback now carries the run's USD when every
  session in the set wrote a cost-state record; otherwise it states how many did.
  Migration: none.
- **The translation plan becomes an artifact milestone 3 asserts (#701)** (#701)
  an armed design ticket now owes a committed translation plan at
  `<plansDir>/<key>-lean-plan.md` — a `planned_from:` header the gate stamps, a
  `why this component` table and a `dimensions` table, every cell filled.
  Milestone 3 refuses without it, before the render pass. The figma-faithful
  plan reviewer now owns component-resolution suitability and blocks a
  control-bearing screen whose plan records no dimension row at all.
  Migration: none — unarmed and non-figma tickets are unaffected.

## v12.1.0

### `dev-pipeline` 12.0.0 → 12.1.0

- **feat(dev-pipeline): gate the scheduler's own overhead, and stop spending a round on a policy CI red (#690)** (#690)
  adds `tools/lane-latency.sh`, which measures how much of a lean run's wall-clock the
  scheduler itself is responsible for and fails above a ceiling; the launch ledger now closes every
  spawn with a `spawn-end` row so a payload's duration is derivable. review-lean records a red
  policy CI check (guard-budget, changelog trailer, frozen files) instead of blocking on it — a red
  correctness lane still blocks. Migration: ledgers written before this cannot be measured and are
  reported as such, never scored.

## v12.0.0

### `dev-pipeline` 11.0.0 → 12.0.0

- **feat(dev-pipeline): P4/P5 get a mechanical counterpart, and 180 measurement rows retire (#648)** (#648)
  `scripts/check-guard-budget.sh` reds a PR whose guard/test shell mass grows with no
  `Guard-mass: +<n> <reason>` commit trailer, replacing PR #645's abandoned committed-ceiling
  design. `.claude/prose-budget.baseline.tsv`, `.claude/prose-budget-shell.baseline.tsv`,
  `tools/selftest-slow-suites.tsv`, `tools/mutation-slow-suites.tsv`,
  `tools/selftest-sweep-baseline.tsv`, and `tools/install-topology-known-red.tsv` are deleted;
  the three suite-timing files are replaced by `tools/selftest-suite-timings.tsv`.
  `prose-budget.sh --update-baseline` is now an accepted no-op. Migration: none — no consumer
  reads the deleted files directly.
- **The campaign's instruments: per-launch spawn evidence, a mid-run staleness re-check, and variant (c) (#653)** (#653)
  run-lean's payload transcripts are now stamped with a per-launch
  token, so re-launching a ticket no longer truncates the previous launch's
  transcript, and a <issue>-lean-launches.tsv beside them enumerates every
  launch with its spawns and its terminal outcome.
  Migration: none - transcript names gain a field and still match the
  <issue>-lean-spawn-*.log glob every shipped reader uses.
  lean-gate.sh's 'mark' now refuses with exit 7 when the ticket
  closed under the run, so a build session whose premise expired mid-flight
  stops before the handoff instead of costing a review round. An unreadable
  tracker refuses with exit 2 (fail closed). Milestone 5 and close-out are
  unaffected: a ticket that closes mid-review still lands its PR.
  Migration: none.
  run-lean gains --attended, an operator-driven drive-mode that
  runs every check as a direct gate call, spawns nothing, and hands each
  model turn to the operator (exit 9 = your turn). Built as the measured
  third arm of #643's drive-mode campaign; the default behaviour of
  run-lean is unchanged.
  Migration: none - the flag is opt-in and the existing loop is untouched.
- **The lane worktree inherits the operator's Claude settings, so a build session no longer gambles on the permission classifier (#657)** (#657)
  a lean lane worktree now inherits the operator's Claude settings
  from the checkout it was cut from, so a build session launched with the
  worktree as its cwd runs under the posture the operator consented to instead
  of falling through to the permission classifier. Copied, never symlinked, and
  never over a file the worktree already carries.
  Migration: none — consumers gain the behavior with no action. An operator who
  keeps a hand-written settings file inside a lane worktree keeps it: an
  existing destination is left alone.
  `lean-gate.sh entry` no longer copies the checkout's Claude settings into a
  lane worktree when the destination path is not covered by an ignore rule — it says
  which `.gitignore` line would earn the copy instead. Without this, the copy left the
  worktree permanently unclean, which stopped the entry sweep from ever reaping it.
  Migration: none — a consumer wanting the copy adds `.claude/settings.local.json` to
  their `.gitignore`; until then the gate declines and says so.
- **The lane's gate stops refusing what it cannot change (#660)** (#660)
  milestone 3's lint, test and extraLanes lanes now REPORT a red instead of refusing
  — they record a `| milestone-3 | advisory |` row, charge no fix attempt, and the milestone
  exits 0; the merge boundary is what blocks on them. Six announcement-class refusals across
  milestones 4 and 5 moved to the `absent` verb and no longer charge the fix budget. Milestone
  5 now accepts a MERGED pull request as satisfying the same obligation an open one does, so
  `close-out` stays reachable after a merge. A verdict record carrying no `reviewed_patch_id`
  is now refused at milestone 4 instead of falling through to a SHA-keyed comparison the merge
  boundary rejected anyway.
  Migration: a consumer whose verify lane relies on milestone 3 refusing must move that
  enforcement to its own CI, or configure the lane under `typecheck`, which still blocks.
  the lean gate's `close-out` no longer charges a fix attempt when the lane has no open
  or merged PR, or when an earlier milestone left no satisfied record — both announce that a
  checklist step has not happened yet, and both already behaved this way at milestone 5.
  Migration: none.
- **A review session cites a matching CI run instead of re-executing an oracle AC (#683)** (#683)
  a review session verifying an oracle AC may now cite a CI run (job, head SHA,
  conclusion) instead of re-executing the sweep, when the run's command and head both match
  the reviewed commit. Migration: none.
  none. Round-3 review fixes only: the Command-differs worked example named an AC
  shape (#650's --full assertion) that both CI selftest lanes actually satisfy, and instead
  points at a shape they genuinely don't cover (an AC asserting
  tools/install-topology-selftest.sh is green, which both lanes exclude). Also clarifies the
  gh pr checks / gh run view citation split (the former has no head-SHA field) and replaces a
  coined term ('the PR recipe') with the doc's established 'PR lane', narrowing an over-general
  claim about when the PR lane itself catches an under-declared cache-input row.
- **Milestone 3's terminal line states its advisory count (#685)** (#685)
  milestone 3's terminal line now reads "green gate (2 advisory)" when demoted lanes
  reported red, instead of an unqualified green. No rc, verdict or consumer change.
  Migration: none.
- **Lane latency: measure it, remove the human from the recovery, delete arm c (#689)** (#689)
  the `--attended` drive-mode and its exit code 9 are removed from run-lean's
  orchestrator. It shipped as a measured spike under #650 and the campaign's frozen criterion
  cannot select it. Drive the lane by hand with build-lean and review-lean directly, which is
  unchanged. Migration: drop `--attended` from any wrapper; nothing returns exit 9 any more.
  run-lean now recovers a BUILD session that exits 0 leaving uncollected work in the
  lane worktree — it re-spawns BUILD once to collect it instead of stopping the run and asking
  for a manual push. A second identical answer still stops, unchanged. Migration: none.
  run-lean's launch ledger now records WHY a launch ended, not just its outcome slug and
  exit code — a rejected or hard-stopped launch can be classified from the ledger alone instead of
  from a terminal that has scrolled away. Adds docs/lane-latency.md, the ledger-derived account of
  where a run's wall-clock actually goes. Migration: none; existing ledger rows keep parsing, the
  reason is appended inside the existing final column.
  **BREAKING:** `orchestrate-lean.sh --attended` is removed, along with its exit code 9. A wrapper that passed the flag now gets the ordinary usage refusal (exit 2), and no path returns 9. The manual two-terminal lane — invoking build-lean and review-lean directly — is unchanged and remains the supported way to drive the lane by hand.

### `intake-toolkit` 4.1.2 → 4.2.0

- **feat(dev-pipeline): P4/P5 get a mechanical counterpart, and 180 measurement rows retire (#648)** (#648)
  `scripts/check-guard-budget.sh` reds a PR whose guard/test shell mass grows with no
  `Guard-mass: +<n> <reason>` commit trailer, replacing PR #645's abandoned committed-ceiling
  design. `.claude/prose-budget.baseline.tsv`, `.claude/prose-budget-shell.baseline.tsv`,
  `tools/selftest-slow-suites.tsv`, `tools/mutation-slow-suites.tsv`,
  `tools/selftest-sweep-baseline.tsv`, and `tools/install-topology-known-red.tsv` are deleted;
  the three suite-timing files are replaced by `tools/selftest-suite-timings.tsv`.
  `prose-budget.sh --update-baseline` is now an accepted no-op. Migration: none — no consumer
  reads the deleted files directly.

### `review-toolkit` 7.2.1 → 7.2.2

- **Three consecutive rounds of panel reviews yielded zero blockers while a third of the panel goes dark (#679)** (#679)
  test-coverage-reviewer and maintainability-reviewer now carry a turn-10 write-by
  deadline, so a dispatch that would have died at the cap emits a partial review naming what it
  could not verify instead of returning nothing. Migration: none.

## v11.0.0

### `design-toolkit` 4.0.1 → 4.0.2

- **Every prose blocking construct now carries a disposition (#625)** (#625)
  prose blockers that only restated a gate's refusal are gone from
  seventeen skills' SKILL.md — the gates are unchanged, and each deletion names
  the gate that already enforced it in docs/prose-blocker-triage.tsv. Four
  copies of the dup-scan rc-2 rule are now one contract held by a LOCKSTEP
  anchor. Migration: none.
  the dup-scan rc-2 guidance no longer tells intake-interviewer to hand nothing
  off while its next line hands the draft over; the shared line now pins only the
  hard-stop and the rc report, and each skill states what does or does not go out.
  Migration: none.

### `dev-pipeline` 10.0.1 → 11.0.0

- **The lean cost block derives its own time fence and session set (#615)** (#615)
  `pipeline-cost-block.sh` gains `--issue <n>`, which derives the time fence
  (first to last timestamped progress row) and the session set (`build_session_set`
  UNION the verdict record's session) rather than taking either from the caller;
  `--start`, `--end` and `--sessions` remain as individual overrides, and an
  underivable fence is a named refusal instead of a plausible default. A set that
  counts the review session retitles its total row "Run total (build + review)".
  `--close-out` writes one `cost-log.jsonl` row per run again, keyed on (ticketKey,
  runId) so a re-entered close-out replaces its own row while a retry under a new run
  id appends; the row carries `byTier` where staged-era rows carried `byLabel`, and no
  row is written on any skip verdict.
  Migration: none. build-lean step 7 now passes `--issue <issue>`, and step 9
  re-computes with `--close-out` and replaces the snapshot in the PR body.
- **build-lean refuses a ticket argument it cannot resolve (#616)** (#616)
  build-lean refuses to start a run on a ticket its caller did not name.
  `entry`/`claim` exit 10 on an absent, malformed, nonexistent or closed ticket,
  on an unreadable tracker, or when a lane-branch checkout names a different one
  (`mark`/`teardown` get that last arm too). Milestone calls are unchanged.
  Migration: none.
- **The Decision Ledger carry-forward is a projection, not a retype (#620)** (#620)
  build-lean's milestone-1 step now names ledger-carry-forward.sh as
  the route for carrying a pre-flight receipt's Decision Ledger into the
  committed spec, instead of leaving the rows to be retyped between two arities
  the lint enforces exactly. ledger-lint.sh is unchanged apart from lockstep
  markers over the empty-form literal the new helper must emit.
  Migration: none.
- **The close-out is a gate command, not a third model session (#627)** (#627)
  the lean lane closes a run out with a gate command instead of a third
  model session. The close-out re-computes the published cost block, writes its
  cross-run corpus row, replaces the stale block in the PR description and posts
  the closing comment, each recorded as its own milestone-5 obligation and
  degrading to met-with-the-skip-named on a host with no telemetry collector.
  `bash G 5` is unchanged and stays a pure verifier.
  Migration: none.
- **An attended session may pause and ask, and a recorded operator answer is what yields (#626)** (#626)
  a gate that exists only because nobody is assumed to be watching can
  now yield to an operator who is. An operator-minted attendance token unlocks
  the affordance to pause and ask instead of reject; the yield itself needs a
  committed per-decision override record quoting the operator's answer, which
  the merge boundary validates. Two consumers ship wired: the scheduler's
  unintaken-ticket reject (now the distinguishable resumable exit 3, and
  acceptable on a recorded override with no re-labelling) and the spec gate's
  unresolved pause-and-ask region.
  Migration: none. Headless behavior is unchanged on both consumers, except that
  the unintaken-ticket preflight reject now exits 3 rather than 2.
  `operator-override.sh record` no longer writes a record it is about
  to refuse — a bad --issue or --gate now leaves the tree untouched.
  Migration: none.
  an attended session refusing on two open regions now prints the
  record command for both, not just the first.
  Migration: none.
- **milestone 3 stops running the full sweep locally, and the supervision stratum goes with it (#621)** (#621)
  milestone 3 now runs its verify lanes inline instead of spawning a detached
  runner, and defers the suites listed in tools/selftest-slow-suites.tsv to CI. The lane
  registry and job ceiling are removed. Migration: a consumer whose test command reads
  LEAN_JOB_CEILING should drop it — the variable is no longer exported. Repos that want a
  bounded local sweep add rows to tools/selftest-slow-suites.tsv; pass --full to
  run-selftests.sh anywhere the whole suite set must run.
  tools/selftest-slow-suites.tsv defers every selftest measured at or above 9s from
  the local milestone-3 check; CI still runs all of them. Migration: none.
  gate-ablation.sh no longer reads a lane registry to exclude in-flight
  runs from the corpus — that registry was retired with milestone 3's supervision
  stratum, and the read had become a permanent silent no-op. --exclude is the
  single exclusion source; name every live lane when you re-cut the pin.
  Migration: an operator regenerating docs/gate-ablation-manifest.tsv must pass
  every in-flight issue id to --exclude. A lane left unnamed is not silently
  absorbed — the next 'gate-ablation.sh emit' exits 3 naming its drifted record.
  **BREAKING:** lean-gate.sh no longer accepts the m3-run subcommand or --m3-token, and LEAN_GATE_M3_NEW_SESSION, LEAN_LANE_REGISTRY, LEAN_LANE_PID, LEAN_JOB_CEILING and LEAN_GATE_WAIT_CEILING_SECS are no longer read. A consumer mapping LEAN_JOB_CEILING onto its own test command's concurrency flag will stop receiving it.
- **fix(dev-pipeline): the override record's issue key is the tracker's shape, not github's (#634)** (#634)
  `operator-override.sh record` and `check` now accept a tracker key of any
  alphanumeric/`.`/`_`/`-` shape, not just digits — so an attended session under a
  non-numeric tracker can resolve a pause-and-ask Open Region with the command the gate
  prints, instead of that command failing as malformed. Migration: none.
- **fix(dev-pipeline): the cost block's issue key is the tracker's shape, not github's (#635)** (#635)
  `pipeline-cost-block.sh --issue` now accepts a tracker key of any
  alphanumeric/`.`/`_`/`-` shape, not just digits — so the lean lane's close-out can publish
  a cost figure under a non-numeric tracker instead of hard-stopping with milestone 5's
  cost-block obligation unmet. Migration: none.
- **Every prose blocking construct now carries a disposition (#625)** (#625)
  prose blockers that only restated a gate's refusal are gone from
  seventeen skills' SKILL.md — the gates are unchanged, and each deletion names
  the gate that already enforced it in docs/prose-blocker-triage.tsv. Four
  copies of the dup-scan rc-2 rule are now one contract held by a LOCKSTEP
  anchor. Migration: none.
  the dup-scan rc-2 guidance no longer tells intake-interviewer to hand nothing
  off while its next line hands the draft over; the shared line now pins only the
  hard-stop and the rc report, and each skill states what does or does not go out.
  Migration: none.

### `intake-toolkit` 4.1.1 → 4.1.2

- **The Decision Ledger carry-forward is a projection, not a retype (#620)** (#620)
  build-lean's milestone-1 step now names ledger-carry-forward.sh as
  the route for carrying a pre-flight receipt's Decision Ledger into the
  committed spec, instead of leaving the rows to be retyped between two arities
  the lint enforces exactly. ledger-lint.sh is unchanged apart from lockstep
  markers over the empty-form literal the new helper must emit.
  Migration: none.
- **fix(intake-toolkit): dup-scan's not-applicable arm is reachable from --issue (#630)** (#630)
  dup-scan.sh under `tracker.type: jira` now exits 0 with its not-applicable
  line when the subject is supplied as `--issue <key>`, instead of failing with
  "--issue takes a number" (rc 2) — which callers read as a hard-stop. Migration: none.
- **Every prose blocking construct now carries a disposition (#625)** (#625)
  prose blockers that only restated a gate's refusal are gone from
  seventeen skills' SKILL.md — the gates are unchanged, and each deletion names
  the gate that already enforced it in docs/prose-blocker-triage.tsv. Four
  copies of the dup-scan rc-2 rule are now one contract held by a LOCKSTEP
  anchor. Migration: none.
  the dup-scan rc-2 guidance no longer tells intake-interviewer to hand nothing
  off while its next line hands the draft over; the shared line now pins only the
  hard-stop and the rc report, and each skill states what does or does not go out.
  Migration: none.

### `second-shift` 8.0.1 → 8.0.2

- **Every prose blocking construct now carries a disposition (#625)** (#625)
  prose blockers that only restated a gate's refusal are gone from
  seventeen skills' SKILL.md — the gates are unchanged, and each deletion names
  the gate that already enforced it in docs/prose-blocker-triage.tsv. Four
  copies of the dup-scan rc-2 rule are now one contract held by a LOCKSTEP
  anchor. Migration: none.
  the dup-scan rc-2 guidance no longer tells intake-interviewer to hand nothing
  off while its next line hands the draft over; the shared line now pins only the
  hard-stop and the rc report, and each skill states what does or does not go out.
  Migration: none.

## v10.0.1

### `audit-toolkit` 4.0.0 → 4.0.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

### `design-toolkit` 4.0.0 → 4.0.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

### `dev-pipeline` 10.0.0 → 10.0.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

### `intake-toolkit` 4.1.0 → 4.1.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

### `review-toolkit` 7.2.0 → 7.2.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

### `second-shift` 8.0.0 → 8.0.1

- **Lockstep pairs are discovered from their markers, not declared twice (#606)** (#606)
  lockstep contract blocks are now discovered from their LOCKSTEP markers
  rather than listed in scripts/lockstep-manifest.tsv, which is deleted. An anchor
  with only one site is now a failure. A marker must occupy its whole line, and a
  subset-of relation is declared on the marker as `superset`/`subset`.
  Migration: none for consumers — the checker is repo-level and ships in no plugin.
  check-lockstep-pairs.sh now refuses loudly when it cannot resolve its own
  directory or its repo root, instead of walking nowhere and reporting a green check.
  Migration: none.

## v10.0.0

### `dev-pipeline` 9.0.1 → 10.0.0

- **feat(dev-pipeline): reconcile the committed lean spec against the pre-flight Decision Ledger at milestone 1 (#592)** (#592)
  milestone 1 now refuses a committed lean spec that drops a pre-flight
  Decision Ledger row whose provenance is `user-answered` or `user-delegated`, or that
  re-decides one without a `DEPARTURE — <reason>` marker carrying a reason. It runs in
  the observe pass, is inert when the ticket has no `<issue>-ledger.md`, spends a fix
  attempt on a refusal and an envfail (never budget) on a receipt it cannot read.
  Migration: a run on a ticket that HAS a pre-flight receipt must carry its
  `user-answered`/`user-delegated` rows into a `## Decision Ledger` table row with the
  same `D-n` id and Resolution text, or mark the row `DEPARTURE — <reason>`. Measured
  over the 27 receipt/spec pairs on disk in this repo, 1 passes as written.
  milestone 1's receipt-reconciliation disclosure is no longer dropped when the
  design lane is armed or disarmed — consumers with a `design.provider` configured now
  see the carry-forward counts on the pass line in every design state.
  Migration: none.
- **feat(dev-pipeline)!: milestone 3 no longer runs the diff-scoped mutation sweep PR CI already runs (#595)** (#595)
  milestone 3 no longer runs a repo-carried tools/mutation-sweep.sh.
  The lane made the identical diff-scoped invocation a PR CI job already makes,
  so it was duplicated work blocking an interactive build session. `gates.mutation`
  is unchanged and still declares intent for config-grill/doctor advisories.
  Migration: a consumer repo carrying its own tools/mutation-sweep.sh must wire
  its own nightly or PR sweep; the shipped gate no longer runs one.
  **BREAKING:** lean-gate.sh milestone 3 no longer executes a repo-carried tools/mutation-sweep.sh, and no longer emits the "mutation sweep SKIPPED" notice or its progress row.
- **feat(dev-pipeline): resolve model tiers through config instead of vendor tokens (#596)** (#596)
  model tiers are now vendor-neutral. Dispatch sites name a tier and
  reviewers.tierMap resolves it, so a repo whose subscription lacks a model class
  retargets it in one config line instead of forking the plugin; reviewers.modelOverrides
  additionally accepts a tier name, and the structured-emitter sink is overridable for
  the first time. Defaults are unchanged - every tier resolves to the model dispatched
  before this change. Migration: none, configVersion stays 2.
- **fix(dev-pipeline): lean-gate refuses to grade a tree that is not the lane's (#599)** (#599)
  lean-gate.sh's milestone (`1`-`5`, `all`) and review-role (`delta`,
  `verdict`) subcommands now refuse with exit 9 when the checkout they run in is
  not on the run's lane branch, instead of grading whatever tree they landed in
  and reporting a confident verdict about it. A detached HEAD refuses on the same
  path. `LEAN_GATE_ANY_TREE=1` disarms the assertion and announces that it did.
  Migration: none — the main-checkout roles are unguarded, so no scheduler or
  operator call site changes; a manual `bash G <n> <issue>` typed from the shared
  checkout, which used to answer about `main`, now says so.
- **A base advance no longer voids a verdict whose reviewed lines never moved (#601)** (#601)
  a base merge that alters none of the PR's own added or removed lines
  no longer invalidates its approve verdict — milestone 4 and pr-gates both say
  which of the branch's lines they judged, and let the verdict stand when they
  cannot name one. run-lean no longer spawns a review round against an unmoved
  head after its own close-out tore the lane worktree down.
  Migration: none — no verdict-record key changes and no record needs a re-stamp.
- **perf-retro: derive the lean timing profile from milestone timestamps (#603)** (#603)
  `retro-corpus.sh timing` derives a per-run timing profile from the lean
  progress records, and perf-retro now produces a populated profile on a lean-only
  corpus instead of triaging on fields no run writes.
  Migration: none.

### `intake-toolkit` 4.0.0 → 4.1.0

- **feat(dev-pipeline): reconcile the committed lean spec against the pre-flight Decision Ledger at milestone 1 (#592)** (#592)
  milestone 1 now refuses a committed lean spec that drops a pre-flight
  Decision Ledger row whose provenance is `user-answered` or `user-delegated`, or that
  re-decides one without a `DEPARTURE — <reason>` marker carrying a reason. It runs in
  the observe pass, is inert when the ticket has no `<issue>-ledger.md`, spends a fix
  attempt on a refusal and an envfail (never budget) on a receipt it cannot read.
  Migration: a run on a ticket that HAS a pre-flight receipt must carry its
  `user-answered`/`user-delegated` rows into a `## Decision Ledger` table row with the
  same `D-n` id and Resolution text, or mark the row `DEPARTURE — <reason>`. Measured
  over the 27 receipt/spec pairs on disk in this repo, 1 passes as written.
  milestone 1's receipt-reconciliation disclosure is no longer dropped when the
  design lane is armed or disarmed — consumers with a `design.provider` configured now
  see the carry-forward counts on the pass line in every design state.
  Migration: none.

### `review-toolkit` 7.1.0 → 7.2.0

- **feat(dev-pipeline): resolve model tiers through config instead of vendor tokens (#596)** (#596)
  model tiers are now vendor-neutral. Dispatch sites name a tier and
  reviewers.tierMap resolves it, so a repo whose subscription lacks a model class
  retargets it in one config line instead of forking the plugin; reviewers.modelOverrides
  additionally accepts a tier name, and the structured-emitter sink is overridable for
  the first time. Defaults are unchanged - every tier resolves to the model dispatched
  before this change. Migration: none, configVersion stays 2.

### `second-shift` 7.0.1 → 8.0.0

- **feat(dev-pipeline)!: milestone 3 no longer runs the diff-scoped mutation sweep PR CI already runs (#595)** (#595)
  milestone 3 no longer runs a repo-carried tools/mutation-sweep.sh.
  The lane made the identical diff-scoped invocation a PR CI job already makes,
  so it was duplicated work blocking an interactive build session. `gates.mutation`
  is unchanged and still declares intent for config-grill/doctor advisories.
  Migration: a consumer repo carrying its own tools/mutation-sweep.sh must wire
  its own nightly or PR sweep; the shipped gate no longer runs one.
  **BREAKING:** lean-gate.sh milestone 3 no longer executes a repo-carried tools/mutation-sweep.sh, and no longer emits the "mutation sweep SKIPPED" notice or its progress row.
- **feat(dev-pipeline): resolve model tiers through config instead of vendor tokens (#596)** (#596)
  model tiers are now vendor-neutral. Dispatch sites name a tier and
  reviewers.tierMap resolves it, so a repo whose subscription lacks a model class
  retargets it in one config line instead of forking the plugin; reviewers.modelOverrides
  additionally accepts a tier name, and the structured-emitter sink is overridable for
  the first time. Defaults are unchanged - every tier resolves to the model dispatched
  before this change. Migration: none, configVersion stays 2.

## v9.1.0

### `dev-pipeline` 9.0.0 → 9.0.1

- **fix(second-shift): close every live cause of the nightly sweep's redness, at the site (#588)** (#588)
  the shipped doctor selftest's lean-progress newest-file case no
  longer passes when the selection is inverted, and run-lean's terminal-taxonomy
  comment no longer registers as a mutation site for two operators.
  Migration: none.

### `review-toolkit` 7.0.0 → 7.1.0

- **feat(second-shift): comment lines stop enumerating as mutation sites (#589)** (#589)

### `second-shift` 7.0.0 → 7.0.1

- **fix(second-shift): close every live cause of the nightly sweep's redness, at the site (#588)** (#588)
  the shipped doctor selftest's lean-progress newest-file case no
  longer passes when the selection is inverted, and run-lean's terminal-taxonomy
  comment no longer registers as a mutation site for two operators.
  Migration: none.

## v9.0.0

### `design-toolkit` 3.0.0 → 4.0.0

- **feat(dev-pipeline)!: retire the five #348-stranded engines and the config keys they read (#584)** (#584)
  the four #348-stranded Workflow engines (design-sync, figma, mutation-gate,
  unit-tests) and pipeline-cost-block.sh's unreachable stateful branch are removed; the
  design-faithful/figma-faithful skills and the advisory unit-test-mutation-reviewer
  are unaffected.
  Migration: delete commands.<repo>.unitTestScope and commands.<repo>.testFile from
  your config — config-lint now rejects both by name (docs/migrations/v1-to-v2.md,
  'Dead-key removal (#574)'). gates.mutation and the repo-carried tools/mutation-sweep.sh
  seam are unchanged.
  BREAKING — the config keys commands.<repo>.unitTestScope and
  commands.<repo>.testFile are removed; config-lint now rejects each by name
  with a pointer to docs/migrations/v1-to-v2.md (fail closed). Their only
  functional reader, the co-located unit-test mutation engine
  (workflows/mutation-gate.mjs), lost its dispatcher when #348 deleted the
  staged lane, so a configured unitTestScope armed nothing — the same
  silently-disarmed-gate class as the #569 retirement.
  Migration: delete unitTestScope and testFile from
  .claude/second-shift.config.json. No configVersion bump, and no drop-in
  replacement: the mutation seam is repo-carried — ship an executable
  tools/mutation-sweep.sh at your repo root and lean-gate milestone 3 runs it;
  gates.mutation remains the declared intent and is unchanged. testFile was the
  retired engine's per-spec runner template; a repo-carried sweep invokes its
  own runner however it chooses.
  **BREAKING:** commands.<repo>.unitTestScope and commands.<repo>.testFile are removed from the config schema and rejected by name; the four Workflow engines and the pipeline-cost-block.sh stateful mode (positional-issue invocation) are removed from the shipped plugin.

### `dev-pipeline` 8.0.0 → 9.0.0

- **feat(dev-pipeline)!: retire the five #348-stranded engines and the config keys they read (#584)** (#584)
  the four #348-stranded Workflow engines (design-sync, figma, mutation-gate,
  unit-tests) and pipeline-cost-block.sh's unreachable stateful branch are removed; the
  design-faithful/figma-faithful skills and the advisory unit-test-mutation-reviewer
  are unaffected.
  Migration: delete commands.<repo>.unitTestScope and commands.<repo>.testFile from
  your config — config-lint now rejects both by name (docs/migrations/v1-to-v2.md,
  'Dead-key removal (#574)'). gates.mutation and the repo-carried tools/mutation-sweep.sh
  seam are unchanged.
  BREAKING — the config keys commands.<repo>.unitTestScope and
  commands.<repo>.testFile are removed; config-lint now rejects each by name
  with a pointer to docs/migrations/v1-to-v2.md (fail closed). Their only
  functional reader, the co-located unit-test mutation engine
  (workflows/mutation-gate.mjs), lost its dispatcher when #348 deleted the
  staged lane, so a configured unitTestScope armed nothing — the same
  silently-disarmed-gate class as the #569 retirement.
  Migration: delete unitTestScope and testFile from
  .claude/second-shift.config.json. No configVersion bump, and no drop-in
  replacement: the mutation seam is repo-carried — ship an executable
  tools/mutation-sweep.sh at your repo root and lean-gate milestone 3 runs it;
  gates.mutation remains the declared intent and is unchanged. testFile was the
  retired engine's per-spec runner template; a repo-carried sweep invokes its
  own runner however it chooses.
  **BREAKING:** commands.<repo>.unitTestScope and commands.<repo>.testFile are removed from the config schema and rejected by name; the four Workflow engines and the pipeline-cost-block.sh stateful mode (positional-issue invocation) are removed from the shipped plugin.
- **feat(dev-pipeline): milestone 3 hands its lane commands the selftest pass cache (#586)** (#586)
  `lean-gate.sh` milestone 3 exports `LEAN_SELFTEST_CACHE_DIR`, and
  `tools/run-selftests.sh` activates #448's pass cache from it, so a milestone re-evaluated on
  an unchanged head serves every declared-inputs suite instead of re-running it. Argv
  `--cache-dir` still wins and an unset variable changes nothing, so both CI lanes and the
  nightly leg are unaffected; `LEAN_SELFTEST_CACHE=0` runs the lane cold. Migration: none.

### `review-toolkit` 6.0.0 → 7.0.0

- **feat(dev-pipeline)!: retire the five #348-stranded engines and the config keys they read (#584)** (#584)
  the four #348-stranded Workflow engines (design-sync, figma, mutation-gate,
  unit-tests) and pipeline-cost-block.sh's unreachable stateful branch are removed; the
  design-faithful/figma-faithful skills and the advisory unit-test-mutation-reviewer
  are unaffected.
  Migration: delete commands.<repo>.unitTestScope and commands.<repo>.testFile from
  your config — config-lint now rejects both by name (docs/migrations/v1-to-v2.md,
  'Dead-key removal (#574)'). gates.mutation and the repo-carried tools/mutation-sweep.sh
  seam are unchanged.
  BREAKING — the config keys commands.<repo>.unitTestScope and
  commands.<repo>.testFile are removed; config-lint now rejects each by name
  with a pointer to docs/migrations/v1-to-v2.md (fail closed). Their only
  functional reader, the co-located unit-test mutation engine
  (workflows/mutation-gate.mjs), lost its dispatcher when #348 deleted the
  staged lane, so a configured unitTestScope armed nothing — the same
  silently-disarmed-gate class as the #569 retirement.
  Migration: delete unitTestScope and testFile from
  .claude/second-shift.config.json. No configVersion bump, and no drop-in
  replacement: the mutation seam is repo-carried — ship an executable
  tools/mutation-sweep.sh at your repo root and lean-gate milestone 3 runs it;
  gates.mutation remains the declared intent and is unchanged. testFile was the
  retired engine's per-spec runner template; a repo-carried sweep invokes its
  own runner however it chooses.
  **BREAKING:** commands.<repo>.unitTestScope and commands.<repo>.testFile are removed from the config schema and rejected by name; the four Workflow engines and the pipeline-cost-block.sh stateful mode (positional-issue invocation) are removed from the shipped plugin.

### `second-shift` 6.0.0 → 7.0.0

- **feat(dev-pipeline)!: retire the five #348-stranded engines and the config keys they read (#584)** (#584)
  the four #348-stranded Workflow engines (design-sync, figma, mutation-gate,
  unit-tests) and pipeline-cost-block.sh's unreachable stateful branch are removed; the
  design-faithful/figma-faithful skills and the advisory unit-test-mutation-reviewer
  are unaffected.
  Migration: delete commands.<repo>.unitTestScope and commands.<repo>.testFile from
  your config — config-lint now rejects both by name (docs/migrations/v1-to-v2.md,
  'Dead-key removal (#574)'). gates.mutation and the repo-carried tools/mutation-sweep.sh
  seam are unchanged.
  BREAKING — the config keys commands.<repo>.unitTestScope and
  commands.<repo>.testFile are removed; config-lint now rejects each by name
  with a pointer to docs/migrations/v1-to-v2.md (fail closed). Their only
  functional reader, the co-located unit-test mutation engine
  (workflows/mutation-gate.mjs), lost its dispatcher when #348 deleted the
  staged lane, so a configured unitTestScope armed nothing — the same
  silently-disarmed-gate class as the #569 retirement.
  Migration: delete unitTestScope and testFile from
  .claude/second-shift.config.json. No configVersion bump, and no drop-in
  replacement: the mutation seam is repo-carried — ship an executable
  tools/mutation-sweep.sh at your repo root and lean-gate milestone 3 runs it;
  gates.mutation remains the declared intent and is unchanged. testFile was the
  retired engine's per-spec runner template; a repo-carried sweep invokes its
  own runner however it chooses.
  **BREAKING:** commands.<repo>.unitTestScope and commands.<repo>.testFile are removed from the config schema and rejected by name; the four Workflow engines and the pipeline-cost-block.sh stateful mode (positional-issue invocation) are removed from the shipped plugin.

## v8.0.0

### `audit-toolkit` 3.0.0 → 4.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.

### `design-toolkit` 2.2.1 → 3.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.

### `dev-pipeline` 7.0.0 → 8.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.
- **feat(second-shift): delta-aware consumer CI guard — the verdict-record push re-runs the whole lane, and can cancel the code commit's run (#576)** (#576)
  /second-shift:onboard now emits a third optional CI pair —
  .github/workflows/second-shift-delta-guard.yml plus
  .claude/tools/second-shift-delta-guard.sh — which lets a consumer skip its
  heavy jobs on the lean lane's docs-only verdict-record commit, but only
  against a completed successful run on the parent SHA. Read-only, and inert
  until the consumer wires its own jobs to the guard's skip output. Onboarding
  guidance also now states the pull_request concurrency rule: do not key
  cancel-in-progress: true bare on the ref.
  Migration: none — existing consumers are unaffected until they re-run
  /second-shift:onboard or copy the pair by hand.
- **feat(dev-pipeline): lint the committed Decision Ledger's provenance at milestone 1 (#573)** (#573)
  lean-gate.sh milestone 1 now lints a committed spec's Decision
  Ledger provenance column against the interviewing-baseline enum when the
  section is present, refusing an invented value (e.g. "issue-specified")
  that previously reached a committed artifact undetected. Reuses
  intake-toolkit's ledger-lint.sh; no new artifact, no schema change.
  Migration: none.
  none — the trailer on 0c09b21 already carries this PR's consumer-visible
  change; this commit only discharges round 1's review blockers on it.
  none — round-1 blocker follow-through on 0c09b21's consumer-visible
  change; this commit only re-greens the guard accounting 813a275 disturbed.

### `intake-toolkit` 3.0.0 → 4.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.

### `review-toolkit` 5.0.0 → 6.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.

### `second-shift` 5.0.0 → 6.0.0

- **fix(dev-pipeline)!: delete the staged-lane residue #348 left behind, and the dead checks that outlived it (#577)** (#577)
  pipeline-doctor no longer reports a permanent FAIL for the retired plan-lint
  gate, and no longer probes for the retired visual-capture substrate; preflight no longer
  emits an unreachable-lane warning for an inert lane the lean gate does not have.
  intake-orchestrator no longer promises an automatic promotion reminder that nothing
  writes.
  Migration: the staged-run readers `tools/stage-times.sh` and `tools/stage-envelopes.sh`
  and the `state-schema.md` reference are removed, along with perf-retro's per-stage timing
  profile. They only ever read staged-lane state files, which no lane has written since
  #348.
  docs/extending.md no longer claims preflight.sh reads
  stageParams.inertPattern — it does not, and the key cannot cause a verify-lane skip
  under the lean gate. pipeline-doctor's selftest now asserts its
  every-delegate-exists invariant over all three of the doctor's delegation forms, so
  a deleted suite behind a $PLUGIN_DIR invocation is caught rather than shipped as a
  permanent FAIL.
  Migration: none.
  docs/extending.md and is-inert-diff.sh now state that
  stageParams.inertPattern has no runtime consumer, instead of naming callers that
  do not read it. pipeline-doctor's every-delegate-exists invariant now also fails
  when a delegation form has no arm, or when an arm is dropped, so the guard cannot
  silently narrow.
  Migration: none.
  **BREAKING:** `plugins/dev-pipeline/state-schema.md`, `tools/stage-times.sh` and `tools/stage-envelopes.sh` are removed from the shipped plugin, and perf-retro no longer produces a per-stage timing profile.
- **feat(second-shift): delta-aware consumer CI guard — the verdict-record push re-runs the whole lane, and can cancel the code commit's run (#576)** (#576)
  /second-shift:onboard now emits a third optional CI pair —
  .github/workflows/second-shift-delta-guard.yml plus
  .claude/tools/second-shift-delta-guard.sh — which lets a consumer skip its
  heavy jobs on the lean lane's docs-only verdict-record commit, but only
  against a completed successful run on the parent SHA. Read-only, and inert
  until the consumer wires its own jobs to the guard's skip output. Onboarding
  guidance also now states the pull_request concurrency rule: do not key
  cancel-in-progress: true bare on the ref.
  Migration: none — existing consumers are unaffected until they re-run
  /second-shift:onboard or copy the pair by hand.

## v7.0.0

### `dev-pipeline` 6.0.0 → 7.0.0

- **feat(dev-pipeline)!: retire the EP-6/EP-7/EP-8 config keys — a kept dead key silently disarms a consumer's blocking gate (#571)** (#571)
  the config keys stageWorkflows (EP-6), implementDelegates (EP-7) and
  planGates (EP-8) are removed; config-lint now rejects each by name.
  check-extensions.sh no longer reads the consumer config at all — its EP-3
  manifest lint is unchanged — and /second-shift:onboard no longer raises the
  T1.extension-points grill row.
  Migration: delete stageWorkflows, implementDelegates and planGates from
  .claude/second-shift.config.json. No configVersion bump. There is no drop-in
  replacement: a blocking check of your own is commands.<repo>.extraLanes; a
  plan gate has no lean equivalent. See docs/migrations/v1-to-v2.md.

### `second-shift` 4.0.0 → 5.0.0

- **feat(dev-pipeline)!: retire the EP-6/EP-7/EP-8 config keys — a kept dead key silently disarms a consumer's blocking gate (#571)** (#571)
  the config keys stageWorkflows (EP-6), implementDelegates (EP-7) and
  planGates (EP-8) are removed; config-lint now rejects each by name.
  check-extensions.sh no longer reads the consumer config at all — its EP-3
  manifest lint is unchanged — and /second-shift:onboard no longer raises the
  T1.extension-points grill row.
  Migration: delete stageWorkflows, implementDelegates and planGates from
  .claude/second-shift.config.json. No configVersion bump. There is no drop-in
  replacement: a blocking check of your own is commands.<repo>.extraLanes; a
  plan gate has no lean equivalent. See docs/migrations/v1-to-v2.md.

## v6.0.0

### `audit-toolkit` 2.1.2 → 3.0.0

- **feat(dev-pipeline)!: delete stage choreography from main (#568)** (#568)
  the staged `run` lane and its stage choreography are removed; the lean
  lane (`/dev-pipeline:run-lean`) is the only lane. Shared tooling moved out of
  `skills/run/` to the plugin root: `tools/*` and `workflows/*`.
  Migration: consumers still running the staged lane pin the marketplace to
  **v5.2.2**, the last stage-carrying release (re-confirm at merge that no later
  release has landed — the pin must be the last release preceding this one).
  Consumers whose CI hardcodes the config-lint path must re-point
  `plugins/dev-pipeline/skills/run/tools/config-lint.sh` to
  `plugins/dev-pipeline/tools/config-lint.sh`; the shipped consumer CI template
  (`second-shift-ci-check.sh`) treats a moved linter path as drift by design.
  /second-shift:doctor --report now carries the lean lane's progress-record
  tail in its pipeline-state excerpt, so the abort issue form's bundle claim holds; a
  pre-lean JSON state file is still projected as before. The config schema and the
  extending/config-schema guides now name each key's real reader instead of a deleted
  stage, and the three inert extension points say so in the schema a consumer's editor
  renders. Migration: none.
  **BREAKING:** the staged `run` lane is deleted. `/dev-pipeline:run` no longer exists, and every tool shipped under `plugins/dev-pipeline/skills/run/` has moved to `plugins/dev-pipeline/{tools,workflows}/`. Consumers that pinned the lane keep it via the marketplace pin named below.

### `dev-pipeline` 5.2.2 → 6.0.0

- **feat(dev-pipeline)!: delete stage choreography from main (#568)** (#568)
  the staged `run` lane and its stage choreography are removed; the lean
  lane (`/dev-pipeline:run-lean`) is the only lane. Shared tooling moved out of
  `skills/run/` to the plugin root: `tools/*` and `workflows/*`.
  Migration: consumers still running the staged lane pin the marketplace to
  **v5.2.2**, the last stage-carrying release (re-confirm at merge that no later
  release has landed — the pin must be the last release preceding this one).
  Consumers whose CI hardcodes the config-lint path must re-point
  `plugins/dev-pipeline/skills/run/tools/config-lint.sh` to
  `plugins/dev-pipeline/tools/config-lint.sh`; the shipped consumer CI template
  (`second-shift-ci-check.sh`) treats a moved linter path as drift by design.
  /second-shift:doctor --report now carries the lean lane's progress-record
  tail in its pipeline-state excerpt, so the abort issue form's bundle claim holds; a
  pre-lean JSON state file is still projected as before. The config schema and the
  extending/config-schema guides now name each key's real reader instead of a deleted
  stage, and the three inert extension points say so in the schema a consumer's editor
  renders. Migration: none.
  **BREAKING:** the staged `run` lane is deleted. `/dev-pipeline:run` no longer exists, and every tool shipped under `plugins/dev-pipeline/skills/run/` has moved to `plugins/dev-pipeline/{tools,workflows}/`. Consumers that pinned the lane keep it via the marketplace pin named below.

### `intake-toolkit` 2.3.5 → 3.0.0

- **feat(dev-pipeline)!: delete stage choreography from main (#568)** (#568)
  the staged `run` lane and its stage choreography are removed; the lean
  lane (`/dev-pipeline:run-lean`) is the only lane. Shared tooling moved out of
  `skills/run/` to the plugin root: `tools/*` and `workflows/*`.
  Migration: consumers still running the staged lane pin the marketplace to
  **v5.2.2**, the last stage-carrying release (re-confirm at merge that no later
  release has landed — the pin must be the last release preceding this one).
  Consumers whose CI hardcodes the config-lint path must re-point
  `plugins/dev-pipeline/skills/run/tools/config-lint.sh` to
  `plugins/dev-pipeline/tools/config-lint.sh`; the shipped consumer CI template
  (`second-shift-ci-check.sh`) treats a moved linter path as drift by design.
  /second-shift:doctor --report now carries the lean lane's progress-record
  tail in its pipeline-state excerpt, so the abort issue form's bundle claim holds; a
  pre-lean JSON state file is still projected as before. The config schema and the
  extending/config-schema guides now name each key's real reader instead of a deleted
  stage, and the three inert extension points say so in the schema a consumer's editor
  renders. Migration: none.
  **BREAKING:** the staged `run` lane is deleted. `/dev-pipeline:run` no longer exists, and every tool shipped under `plugins/dev-pipeline/skills/run/` has moved to `plugins/dev-pipeline/{tools,workflows}/`. Consumers that pinned the lane keep it via the marketplace pin named below.

### `review-toolkit` 4.2.1 → 5.0.0

- **feat(dev-pipeline)!: delete stage choreography from main (#568)** (#568)
  the staged `run` lane and its stage choreography are removed; the lean
  lane (`/dev-pipeline:run-lean`) is the only lane. Shared tooling moved out of
  `skills/run/` to the plugin root: `tools/*` and `workflows/*`.
  Migration: consumers still running the staged lane pin the marketplace to
  **v5.2.2**, the last stage-carrying release (re-confirm at merge that no later
  release has landed — the pin must be the last release preceding this one).
  Consumers whose CI hardcodes the config-lint path must re-point
  `plugins/dev-pipeline/skills/run/tools/config-lint.sh` to
  `plugins/dev-pipeline/tools/config-lint.sh`; the shipped consumer CI template
  (`second-shift-ci-check.sh`) treats a moved linter path as drift by design.
  /second-shift:doctor --report now carries the lean lane's progress-record
  tail in its pipeline-state excerpt, so the abort issue form's bundle claim holds; a
  pre-lean JSON state file is still projected as before. The config schema and the
  extending/config-schema guides now name each key's real reader instead of a deleted
  stage, and the three inert extension points say so in the schema a consumer's editor
  renders. Migration: none.
  **BREAKING:** the staged `run` lane is deleted. `/dev-pipeline:run` no longer exists, and every tool shipped under `plugins/dev-pipeline/skills/run/` has moved to `plugins/dev-pipeline/{tools,workflows}/`. Consumers that pinned the lane keep it via the marketplace pin named below.

### `second-shift` 3.1.6 → 4.0.0

- **feat(dev-pipeline)!: delete stage choreography from main (#568)** (#568)
  the staged `run` lane and its stage choreography are removed; the lean
  lane (`/dev-pipeline:run-lean`) is the only lane. Shared tooling moved out of
  `skills/run/` to the plugin root: `tools/*` and `workflows/*`.
  Migration: consumers still running the staged lane pin the marketplace to
  **v5.2.2**, the last stage-carrying release (re-confirm at merge that no later
  release has landed — the pin must be the last release preceding this one).
  Consumers whose CI hardcodes the config-lint path must re-point
  `plugins/dev-pipeline/skills/run/tools/config-lint.sh` to
  `plugins/dev-pipeline/tools/config-lint.sh`; the shipped consumer CI template
  (`second-shift-ci-check.sh`) treats a moved linter path as drift by design.
  /second-shift:doctor --report now carries the lean lane's progress-record
  tail in its pipeline-state excerpt, so the abort issue form's bundle claim holds; a
  pre-lean JSON state file is still projected as before. The config schema and the
  extending/config-schema guides now name each key's real reader instead of a deleted
  stage, and the three inert extension points say so in the schema a consumer's editor
  renders. Migration: none.
  **BREAKING:** the staged `run` lane is deleted. `/dev-pipeline:run` no longer exists, and every tool shipped under `plugins/dev-pipeline/skills/run/` has moved to `plugins/dev-pipeline/{tools,workflows}/`. Consumers that pinned the lane keep it via the marketplace pin named below.

## v5.2.2

### `dev-pipeline` 5.2.1 → 5.2.2

- **fix(dev-pipeline): the pause-and-ask guard reads the pre-flight ledger too (#556)** (#556)
  milestone 1's pause-and-ask guard now also reads the pre-flight
  ledger's Open Regions table (in addition to the issue body), and is now
  reachable under tracker.type: jira via the ledger. New seam: --ledger-file.
  Migration: none.
- **Teardown and inflight account for every worktree on the lane branch (#559)** (#559)
  cmd_teardown and cmd_inflight in the lean-gate now account for every
  worktree registered on the lane branch instead of only the first
  git-worktree-list match, so a review session's own checkout no longer orphans
  the build tree (or vice versa) and no longer hides in-flight work behind a
  clean sibling. Migration: none.
- **prose-budget.sh measures shell comment density, so the lane's guards stop growing unwatched (#561)** (#561)
  prose-budget.sh now ratchets shell comment density alongside markdown
  size, with its own baseline at .claude/prose-budget-shell.baseline.tsv, a
  PROSE_SHELL_TOLERANCE_PP tolerance in percentage points, and a nightly
  prose-budget job. pipeline-doctor.sh gains an arm per shell failure state.
  Migration: run 'prose-budget.sh --update-baseline' once per repo to snapshot
  the shell baseline; without it every shell file reports NEW and warns.
  pipeline-doctor no longer reports "prose-budget: nothing to measure" in a repo
  where the shell ratchet did measure files — the shape of every consumer whose skills and
  agents come from the plugin cache.
  Migration: none.

## v5.2.1

### `dev-pipeline` 5.2.0 → 5.2.1

- **Every phase boundary infers completion from exit 0 instead of asserting terminal state (#548)** (#548)
  the lean scheduler now names each terminal state with a stable slug, refuses to
  hand a review a PR whose remote head is missing work the build session left behind,
  continues a partially finished close-out once, and skips the review on a head that
  already carries an approve. Milestone 5 reports the closing comment and the exit
  artifacts as separate obligations, and teardown records its own outcome.
  Migration: none.

### `intake-toolkit` 2.3.4 → 2.3.5

- **intake: plan-interview elicits the product surface, and the receipt proves it (#507)** (#507)
  plan-interview leads its materiality list with product/UX
  categories and enumerates the surfaces a ticket implies, each decided or
  explicitly scoped out. Intake receipts carry a mandated
  `## Surface Inventory` section, enforced by `ledger-lint.sh --receipt`;
  in-plan Decision Ledgers are unaffected. Batch-blessing is named as a
  prohibited interview move, and design-handoff presence is checked before
  the intake router dispatches.
  Migration: an existing intake receipt needs a `## Surface Inventory`
  section — rows, or the empty form
  `No user-visible surface — this change renders nothing a user reads.`
  `intake-orchestrator` and `intake-interviewer` now describe the intake
  receipt's mandated `## Surface Inventory` section, so `intake-orchestrator`'s Receipt
  Exit Gate passes on the shape it prescribes.
  Migration: none.

## v5.2.0

### `dev-pipeline` 5.1.0 → 5.2.0

- **feat(dev-pipeline): signal-killed suites no longer orphan their fixtures, and same-issue progress writes are atomic (#540)** (#540)
  milestone-3 sweeps no longer red on fixture litter left by a
  signal-killed suite, and concurrent same-issue gate calls no longer write
  duplicate satisfied rows. lean-gate.sh now announces its resolved config
  path on stderr for every subcommand except progress.
  Migration: none.
  the lean gate's fixture reaper no longer deletes a running suite's working
  directory on platforms whose `ps` renders start times without trailing padding, and a
  concurrent same-issue progress write can no longer drop a recorded fix attempt.
  Migration: none.
  the mutation sweep's warning summary no longer tells you to shrink
  the baseline when the warning was not about the baseline.
  Migration: none.
- **An infrastructure kill is told apart from an idle session (#545)** (#545)
  a lean run whose milestone-3 sweep is killed by infrastructure no longer
  stops with its continuations unspent, and no longer spends a fix attempt on a
  verdict nothing produced. tools/run-selftests.sh exits 3 when every failing suite
  died without writing a verdict; lean-gate.sh milestone 3 reads that from any verify
  lane as 'nothing was evaluated'.
  Migration: a consumer whose lint/typecheck/test/extraLanes command already exits 3
  for a genuine failure should change it to any other non-zero code — see
  docs/config-schema.md.
- **The milestone-3 runner can outlive the turn that launched it (#547)** (#547)
  milestone 3's detached evaluation can now be spawned in its own
  session, behind `LEAN_GATE_M3_NEW_SESSION=1`, so it survives the turn boundary
  that used to kill it in a headless build child; teardown reaps that runner, and
  the infrastructure-death read counts a surviving one as recoverable.
  Migration: none — unset, the seam leaves the shipped shape unchanged. A
  scheduler comparing the `progress --infra` token across a gate upgrade will see
  the token space move from `m3infra-v1:` to `m3infra-v2:` once and route that
  spawn as an infrastructure death.

## v5.1.0

### `audit-toolkit` 2.1.1 → 2.1.2

- **fix: assertion pipelines read a matching grep as a miss under pipefail (#522)** (#522)
  gate, hook and lint predicates no longer read a matching `grep -q` as a
  miss when the producing `printf` takes SIGPIPE under `pipefail`, which could flip
  a verdict or skip a check at random.
  Migration: none.

### `dev-pipeline` 5.0.0 → 5.1.0

- **fix: assertion pipelines read a matching grep as a miss under pipefail (#522)** (#522)
  gate, hook and lint predicates no longer read a matching `grep -q` as a
  miss when the producing `printf` takes SIGPIPE under `pipefail`, which could flip
  a verdict or skip a check at random.
  Migration: none.
- **The lean scheduler's re-entry admission, composed to a terminal write (#521)** (#521)
  the shipped liveness suite now composes the lean lane's scheduler end
  to end, so a regression in preflight's re-entry admission fails a scenario
  rather than only a component checked against itself.
  Migration: none.
- **The lean lane re-checks its own premise before every build spawn (#534)** (#534)
  /dev-pipeline:run-lean now stops a run whose premise expired while it was
  in flight — exit 7, distinct from a phase failure's 1 — when the ticket has closed or
  the base has moved into files the branch is also editing. Detection only: nothing is
  rebased or reverted, and the worktree and claim are left in place.
  Migration: none.
- **The green gate outlives the turn that started it (#535)** (#535)
  build-lean's milestone-3 green gate now runs as a detached process the
  gate call blocks on, so a reaped or timed-out call rejoins the same evaluation
  instead of abandoning it or starting a second. New exit code 7 means the
  evaluation did not complete (dead runner, or the 3600s
  LEAN_GATE_WAIT_CEILING_SECS ceiling) — it charges no fix attempt and the remedy
  is to re-invoke. Migration: none.
  a milestone-3 call that joins a running evaluation can no longer be ended by
  an exit code some earlier evaluation stamped, which on a reused pid returned a stale
  verdict instantly; and a completed evaluation no longer leaves its pid record behind.
  Migration: none.
  a milestone-3 call no longer joins a runner whose own evaluation has
  already finished — after a ceiling breach or a reaped waiter, the leftover pid
  record and the marker that launch stamped share a token, and joining them
  returned a previous evaluation's exit code instantly on a reused pid. Such a
  call now re-evaluates the tree instead.
  Migration: none.
- **feat(dev-pipeline): a lean lane sizes its milestone-3 sweep to its share of the machine (#536)** (#536)
  concurrent lean lanes no longer each size their verification sweep to
  the whole machine. The build gate now counts live lanes and hands each one a
  job ceiling, announced on milestone-3 output. A consumer whose test command
  reads LEAN_JOB_CEILING gets the benefit; one that ignores it is unaffected.
  Migration: none.
- **A dead call stops reading as a negative result (#538)** (#538)
  a failed shell call is no longer reported as a genuine negative result.
  `detect.sh` leaves the tracker ambiguous when `claude mcp list` cannot be read
  instead of electing github; `pipeline-doctor.sh` reports an unprobeable gh or MCP as
  UNKNOWN rather than absent; and lean-gate's milestone 1 treats an unreadable issue as
  an environment error (rc 2) that spends no fix budget, where it used to charge a fix
  attempt. Migration: none.

### `intake-toolkit` 2.3.3 → 2.3.4

- **fix: assertion pipelines read a matching grep as a miss under pipefail (#522)** (#522)
  gate, hook and lint predicates no longer read a matching `grep -q` as a
  miss when the producing `printf` takes SIGPIPE under `pipefail`, which could flip
  a verdict or skip a check at random.
  Migration: none.
- **Intake scans for duplicates before a ticket becomes eligible to run (#523)** (#523)
  every intake exit now scans a new ticket against the open queue —
  including tickets already claimed for a build — and reports likely duplicates
  for the operator to judge. A scan that cannot run (unauthenticated, offline)
  hard-stops intake instead of labeling the ticket.
  Migration: none.
  intake's duplicate scan now runs on each sub-issue a decomposition
  creates, not only on the parent it strips the queue label from — so a slice
  can no longer reach the queue unscanned.
  Migration: none.

### `review-toolkit` 4.2.0 → 4.2.1

- **fix: assertion pipelines read a matching grep as a miss under pipefail (#522)** (#522)
  gate, hook and lint predicates no longer read a matching `grep -q` as a
  miss when the producing `printf` takes SIGPIPE under `pipefail`, which could flip
  a verdict or skip a check at random.
  Migration: none.

### `second-shift` 3.1.5 → 3.1.6

- **fix: assertion pipelines read a matching grep as a miss under pipefail (#522)** (#522)
  gate, hook and lint predicates no longer read a matching `grep -q` as a
  miss when the producing `printf` takes SIGPIPE under `pipefail`, which could flip
  a verdict or skip a check at random.
  Migration: none.
- **A dead call stops reading as a negative result (#538)** (#538)
  a failed shell call is no longer reported as a genuine negative result.
  `detect.sh` leaves the tracker ambiguous when `claude mcp list` cannot be read
  instead of electing github; `pipeline-doctor.sh` reports an unprobeable gh or MCP as
  UNKNOWN rather than absent; and lean-gate's milestone 1 treats an unreadable issue as
  an environment error (rc 2) that spends no fix budget, where it used to charge a fix
  attempt. Migration: none.

## v5.0.0

### `dev-pipeline` 4.2.2 → 5.0.0

- **the lean scheduler stops asking the operator to attest intake (#518)** (#518)
  `--intake-attested` is retired. Under a tracker with no queue label the
  scheduler now states that intake is not gated and proceeds, matching what
  lean-gate.sh already does for the same condition; under github the flag's refusal
  arm is gone with it.
  Migration: drop `--intake-attested` from any lean invocation — it is now an
  unknown option and exits 2.
  **BREAKING:** `--intake-attested` is no longer accepted.
- **test(dev-pipeline): cover the state-dir derivation the STATECTL_STATE_DIR override bypasses (#520)** (#520)

## v4.2.2

### `dev-pipeline` 4.2.1 → 4.2.2

- **The lane re-enters a run it stopped itself (#510)** (#510)
  a stopped lean run can be re-launched. `run-lean` preflight now
  accepts a ticket already claimed by a run it stopped — the claimed label plus
  the lane's own bot-authored `lean-claimed` marker — so recovery needs no
  tracker write and no re-labelling. `--intake-attested` is refused under
  `tracker.type: github`, where it was the only way past the old reject.
  Migration: none. Operators who were passing `--intake-attested` on a github
  ticket should drop the flag; a genuinely unintaken ticket still rejects.
- **A gate evaluation that begins leaves a trace before it can be cut off (#512)** (#512)
  an interrupted lean-gate milestone is now visible in the progress record — a
  `started` row with no `concluded` — instead of being indistinguishable from a milestone
  that was never run. Repeated interruption of one milestone hard-stops at 5.
  Migration: none.

## v4.2.1

### `dev-pipeline` 4.2.0 → 4.2.1

- **The verdict gate's rc carries a taxonomy, and the scheduler routes on it (#508)** (#508)
  the lean scheduler tells a dark or build-authored review apart from a
  review that found problems. A review producing no usable record re-spawns
  REVIEW once instead of spending a round on a BUILD session with nothing to fix,
  and a P10 authorship refusal stops the run naming the violation instead of
  being retried. orchestrate-lean.sh gains exit codes 5 and 6; lean-gate.sh's
  milestone 4 gains the matching 5/6 alongside its existing 0/1/2/4.
  Migration: none.

## v4.2.0

### `dev-pipeline` 4.1.5 → 4.2.0

- **feat(dev-pipeline): a downgraded review model now costs a stated reason (#491)** (#491)
  --review-model-basis makes a downgraded --review-model in the lean
  lane's scheduler a stated decision instead of a silent one — a value other
  than the shipped default now requires a reason via the new flag, or the run
  refuses before spawning anything. Migration: none; the shipped default keeps
  working unchanged.
- **Milestone 1's absent spec is recorded, not charged to the fix budget (#504)** (#504)
  a lean-lane milestone-1 red that only means the spec is not written yet is
  recorded as `absent` and no longer spends the 3-attempt fix budget, so a run that follows
  the checklist arrives at its first real fix with the whole budget intact. Absence carries
  its own 10-call bound. Migration: none.
- **feat(dev-pipeline): the lean scheduler reads an artifact, not a spawn's exit status (#501)** (#501)
  run-lean re-spawns a BUILD session that exited 0 with work in flight and no
  PR yet, instead of ending the lane at exit 1 — bounded by the new `--max-continuations`
  (default 2, reset per build phase, `0` restores the old behavior). It also no longer
  reports `done` on a close-out that never satisfied milestone 5, exiting non-zero and
  naming what is unmet. Both read a new read-only `lean-gate.sh progress <issue>`
  subcommand, which prints an opaque token and writes nothing.
  Migration: none.
- **Wrapper commits attribute AI co-authorship (#489)** (#489)
  commits made through the dev-pipeline bot-commit wrapper now carry a
  Co-Authored-By trailer when the calling session supplied none, so a run's
  commits render as AI-co-authored even in a bot-disabled consumer. A
  caller-supplied trailer naming a precise model is preserved, not duplicated.
  Needs git >= 2.32; an older git commits without the trailer rather than
  failing.
  Migration: none.

### `review-toolkit` 4.1.3 → 4.2.0

- **feat(dev-pipeline): a downgraded review model now costs a stated reason (#491)** (#491)
  --review-model-basis makes a downgraded --review-model in the lean
  lane's scheduler a stated decision instead of a silent one — a value other
  than the shipped default now requires a reason via the new flag, or the run
  refuses before spawning anything. Migration: none; the shipped default keeps
  working unchanged.

## v4.1.5

### `dev-pipeline` 4.1.4 → 4.1.5

- **fix(dev-pipeline): the last install-topology red, and newest-version means highest (#484)** (#484)
  suites and lints that resolve a sibling plugin from a version-keyed
  install cache now select the highest version rather than the lexically-last
  one, so a 10.x plugin is no longer passed over for a 9.x one. cost-block's
  selftest no longer depends on a git repo above the install cache.
  Migration: none.
- **The retro corpus counts a ticket once, whatever its quarantined snapshots are named (#485)** (#485)
  perf-retro's corpus no longer double-counts a ticket whose earlier run was
  quarantined by an operator rename; an orphan snapshot with no live counterpart is
  still counted. Migration: none.
- **the thin orchestrator: run-lean becomes the lane's front door, the build payload moves to build-lean (#488)** (#488)
  /dev-pipeline:run-lean now schedules the whole lane end to end -
  build, review, fix rounds and close-out - in fresh sessions, with no operator
  wait between phases. The build checklist it used to carry is now
  /dev-pipeline:build-lean and is unchanged.
  Migration: consumers taking the new second-shift-ci-check.sh template must move
  their marketplace pin to this release or later in the same PR - the template
  fetches lean-evidence.sh by path at the pinned ref, and that path moved from
  skills/run-lean/ to skills/build-lean/.

### `intake-toolkit` 2.3.2 → 2.3.3

- **Eval-harness model identity is operator-supplied, not repo-carried (#475)** (#475)
  the agent-eval harnesses no longer ship a default model. Set
  REVIEWER_MODEL and JUDGE_MODEL (plus MOCK_MODEL for the intake-orchestrator
  eval) to version-pinned model ids before invoking any evals/*/run*.sh; the
  runner refuses a missing value and refuses the floating aliases opus, sonnet,
  haiku and fable.
  Migration: operators of the eval harnesses must now export the role variables;
  no consumer or CI path invokes them.
- **the thin orchestrator: run-lean becomes the lane's front door, the build payload moves to build-lean (#488)** (#488)
  /dev-pipeline:run-lean now schedules the whole lane end to end -
  build, review, fix rounds and close-out - in fresh sessions, with no operator
  wait between phases. The build checklist it used to carry is now
  /dev-pipeline:build-lean and is unchanged.
  Migration: consumers taking the new second-shift-ci-check.sh template must move
  their marketplace pin to this release or later in the same PR - the template
  fetches lean-evidence.sh by path at the pinned ref, and that path moved from
  skills/run-lean/ to skills/build-lean/.

### `review-toolkit` 4.1.2 → 4.1.3

- **Eval-harness model identity is operator-supplied, not repo-carried (#475)** (#475)
  the agent-eval harnesses no longer ship a default model. Set
  REVIEWER_MODEL and JUDGE_MODEL (plus MOCK_MODEL for the intake-orchestrator
  eval) to version-pinned model ids before invoking any evals/*/run*.sh; the
  runner refuses a missing value and refuses the floating aliases opus, sonnet,
  haiku and fable.
  Migration: operators of the eval harnesses must now export the role variables;
  no consumer or CI path invokes them.
- **fix(dev-pipeline): the last install-topology red, and newest-version means highest (#484)** (#484)
  suites and lints that resolve a sibling plugin from a version-keyed
  install cache now select the highest version rather than the lexically-last
  one, so a 10.x plugin is no longer passed over for a 9.x one. cost-block's
  selftest no longer depends on a git repo above the install cache.
  Migration: none.

### `second-shift` 3.1.4 → 3.1.5

- **config-grill's web-surface checks measure applicability before demanding a glob (#474)** (#474)
  `/second-shift:doctor` and `/second-shift:onboard` no longer demand
  `stageParams.webComponentGlobs` and `stageParams.visualCapture.triggerGlobs`
  from a repo with no rendering surface — a shell, CLI or library consumer gets
  two informational "not evaluated" notes instead of two FAILs that could only
  be answered with a waiver restating what the tool just measured. A repo that
  does render still gets the finding, including where no shipped candidate
  matches. `stageParams.formatGlob` is unchanged. Migration: none — a
  `grillWaivers` entry written for either key stays valid and simply has nothing
  left to suppress.
- **doctor's remediation names the scope of the record it actually resolved (#479)** (#479)
  /second-shift:doctor now reports a project-scope plugin record that a user-scope
  record already serves as redundant, and its version-drift fixes name the scope of the record
  they graded — the update verb and the marketplace-registration ref for a user-scope record,
  the project-scope install only where that install is genuinely the pin contract.
  /second-shift:local-dev-refresh declines to realign a redundant project record and reports it
  instead; /second-shift:onboard says which plugins user scope already serves rather than
  printing an install for them.
  Migration: none.
- **The grill and onboard name only mechanisms the default lane runs (#481)** (#481)
  config-grill now flags a config that declares mutation intent while the
  repo carries no tools/mutation-sweep.sh, and notes the unadopted seam once a test
  lane is configured; the testFile-plumbing and visualCapture-triggerGlobs checks are
  gone, and no emitted remediation names a stage the default lane does not run.
  Migration: a repo waiving T4.mutation-plumbing keeps its waiver — the id is
  unchanged. A waiver for T4.testfile-plumbing or T2.visualCaptureTriggerGlobs is now
  inert and can be deleted.
- **fix(dev-pipeline): the last install-topology red, and newest-version means highest (#484)** (#484)
  suites and lints that resolve a sibling plugin from a version-keyed
  install cache now select the highest version rather than the lexically-last
  one, so a 10.x plugin is no longer passed over for a 9.x one. cost-block's
  selftest no longer depends on a git repo above the install cache.
  Migration: none.
- **the thin orchestrator: run-lean becomes the lane's front door, the build payload moves to build-lean (#488)** (#488)
  /dev-pipeline:run-lean now schedules the whole lane end to end -
  build, review, fix rounds and close-out - in fresh sessions, with no operator
  wait between phases. The build checklist it used to carry is now
  /dev-pipeline:build-lean and is unchanged.
  Migration: consumers taking the new second-shift-ci-check.sh template must move
  their marketplace pin to this release or later in the same PR - the template
  fetches lean-evidence.sh by path at the pinned ref, and that path moved from
  skills/run-lean/ to skills/build-lean/.

## v4.1.4

### `dev-pipeline` 4.1.3 → 4.1.4

- **Suites that resolve a cross-plugin path by a fixed hop count (#469)** (#469)
  cross-plugin sibling resolution in check-emit-deadline.sh,
  doctor-selftest.sh and preflight-selftest.sh now works from a version-keyed
  install cache instead of only from the monorepo, and check-emit-deadline.sh
  refuses to report a clean verdict over zero linted agents.
  Migration: none. A suite run from a partial checkout that genuinely lacks the
  sibling plugin now fails instead of printing a skip.
  check-emit-deadline.sh run from an install cache now lints only the
  newest cached version of each plugin, instead of every version it finds — a
  cache holding more than one version of a plugin no longer reds the lint on
  agents that are no longer shipped.
  Migration: none.

### `review-toolkit` 4.1.1 → 4.1.2

- **Suites that resolve a cross-plugin path by a fixed hop count (#469)** (#469)
  cross-plugin sibling resolution in check-emit-deadline.sh,
  doctor-selftest.sh and preflight-selftest.sh now works from a version-keyed
  install cache instead of only from the monorepo, and check-emit-deadline.sh
  refuses to report a clean verdict over zero linted agents.
  Migration: none. A suite run from a partial checkout that genuinely lacks the
  sibling plugin now fails instead of printing a skip.
  check-emit-deadline.sh run from an install cache now lints only the
  newest cached version of each plugin, instead of every version it finds — a
  cache holding more than one version of a plugin no longer reds the lint on
  agents that are no longer shipped.
  Migration: none.

### `second-shift` 3.1.3 → 3.1.4

- **Suites that resolve a cross-plugin path by a fixed hop count (#469)** (#469)
  cross-plugin sibling resolution in check-emit-deadline.sh,
  doctor-selftest.sh and preflight-selftest.sh now works from a version-keyed
  install cache instead of only from the monorepo, and check-emit-deadline.sh
  refuses to report a clean verdict over zero linted agents.
  Migration: none. A suite run from a partial checkout that genuinely lacks the
  sibling plugin now fails instead of printing a skip.
  check-emit-deadline.sh run from an install cache now lints only the
  newest cached version of each plugin, instead of every version it finds — a
  cache holding more than one version of a plugin no longer reds the lint on
  agents that are no longer shipped.
  Migration: none.

## v4.1.3

### `dev-pipeline` 4.1.2 → 4.1.3

- **The lean lane destroys its worktrees (#467)** (#467)
  the lean lane now removes its worktree at approval (`bash G teardown
  <issue>`, checklist step 9) and sweeps abandoned lane worktrees at `bash G entry`.
  Both refuse on unclean or unpushed work, and neither deletes a branch.
  Migration: none.
- **Suites that need a repo-only artifact declare a counted skip from an install (#466)** (#466)
  a shipped selftest that needs a repo-only artifact now reports a
  named skip from an install instead of a false failure.
  Migration: none.
- **Gate arms declare when their contract took effect (#470)** (#470)
  a lean gate arm can declare the instant its contract took effect, and
  a run whose PR opened (or whose branch started) before that instant is
  reported as outside the arm's window instead of failing it. The consumer CI
  template now supplies PR_CREATED_AT; a workflow that does not is not red, its
  lean PRs just take the declining path until it is updated.
  Migration: none.
- **An arm enforces only what its producer's generation ships (#471)** (#471)
  a lean merge-boundary arm can declare the producer capability it depends
  on, and a PR built by a harness generation that does not ship that capability is
  reported as outside the arm's contract instead of failing it. The build harness
  stamps its capabilities onto the claim comment and the verdict record. A repo
  whose lean PRs were built before this ships takes the declining path until it is
  re-run; no consumer workflow change is required.
  Migration: none.

### `review-toolkit` 4.1.0 → 4.1.1

- **Suites that need a repo-only artifact declare a counted skip from an install (#466)** (#466)
  a shipped selftest that needs a repo-only artifact now reports a
  named skip from an install instead of a false failure.
  Migration: none.

### `second-shift` 3.1.2 → 3.1.3

- **onboard names the benefit for every unadopted capability, and forces a disposition (#462)** (#462)
  onboard and doctor now name the three extension-point seams no
  question ever mentioned, and say what each buys. Onboard blocks its
  accept-or-edit screen until you adopt one or declare a grillWaivers entry;
  doctor reports it as a note and its exit code is unchanged.
  Migration: none — no schema or configVersion change. An already-onboarded repo
  gains one doctor note until it adopts a seam or declares the waiver.
- **Gate arms declare when their contract took effect (#470)** (#470)
  a lean gate arm can declare the instant its contract took effect, and
  a run whose PR opened (or whose branch started) before that instant is
  reported as outside the arm's window instead of failing it. The consumer CI
  template now supplies PR_CREATED_AT; a workflow that does not is not red, its
  lean PRs just take the declining path until it is updated.
  Migration: none.
- **A re-onboard cannot silently destroy an existing config value (#463)** (#463)
  a re-onboard no longer silently reverts a human-set config value. /second-shift:onboard
  now carries testFile and unitTestScope forward from the existing config, and blocks its
  accept-or-edit screen on any existing non-null value the draft would remove or change until
  each one is fixed or explicitly confirmed.
  Migration: none.
- **An arm enforces only what its producer's generation ships (#471)** (#471)
  a lean merge-boundary arm can declare the producer capability it depends
  on, and a PR built by a harness generation that does not ship that capability is
  reported as outside the arm's contract instead of failing it. The build harness
  stamps its capabilities onto the claim comment and the verdict record. A repo
  whose lean PRs were built before this ships takes the declining path until it is
  re-run; no consumer workflow change is required.
  Migration: none.

## v4.1.2

### `dev-pipeline` 4.1.1 → 4.1.2

- **The bot is a code-host capability, not a tracker one (#457)** (#457)
  `tracker.bot` is now legal under `tracker.type: jira`. The bot
  configures write identity on the CODE HOST, which is GitHub under every
  tracker adapter, so a Jira-tracked repo can now carry bot identity on its PR
  comments, the build-identity marker, the cost-block amend and its git commits
  — and its lean PRs are gated by the merge boundary's identity arm at full
  strength instead of the announced reduced-strength degrade. That degrade now
  keys on whether a bot is configured rather than on the tracker, so it is
  reachable from github too (set `tracker.bot.enabled: false`). review-lean
  posts its findings comment through the bot wrapper.
  Migration: none. Existing configs behave exactly as before — a config that
  declares no bot keeps its old posture per tracker. Jira consumers who want
  the stronger gate add a `tracker.bot` block and install the wrapper.
- **The lean PR marker's session id comes from a recorded build session, not from whoever ran the command (#456)** (#456)
  the lean build harness refuses to stamp a PR marker from a session it
  never recorded as a build session, instead of writing whichever session ran the
  command. This removes the case where the documented manual `mark` recovery, run
  from the review session, made the merge boundary report an independent review as
  a P10 self-review — an error that could only be cleared by deleting bot-authored
  evidence. The refusal names the build session ids the harness itself recorded and
  the exact re-invocation.
  Migration: none. A run already in flight, whose progress file carries a header
  but no session rows, still marks — the header is part of the set.
- **The gate's own markdown no longer reds the consumer's format check (#452)** (#452)
  lean-gate.sh now writes its render receipt in Prettier's table form
  and formats the verdict record with a locally resolved prettier (never npx,
  never the network), reverting if formatting would damage the record's header.
  Both commit instructions now name the formatting obligation for the spec and
  intent-gap record, which the gate does not author.
  Migration: none.
- **Cost attribution says which of the three ways it failed (#459)** (#459)
  a run whose session was launched without CLAUDE_CODE_ENABLE_TELEMETRY
  is told so before the work starts, not after the cost is unrecoverable, and the
  cost block now reads metrics files that have rotated. `costBlockApplied` gains
  `skipped-session-not-exporting` and `skipped-rotated-out`;
  `skipped-zero-datapoints` narrows to its literal meaning.
  Migration: none.
- **onboard and doctor grill the config for capability that is detectably off (#455)** (#455)
  /second-shift:onboard and /second-shift:doctor now grill the config for
  capability that is detectably off — an unmatched webComponentGlobs/formatGlob/
  triggerGlobs default, a mutation gate with no plumbing behind it, a design
  provider with no render harness, and a configured command that names a missing
  manifest script or resolves to a watch-mode one. Onboard blocks its accept
  screen on unwaived findings; doctor reports each as a FAIL.
  Migration: none — a repo with a real gap goes non-zero on its first doctor run
  after upgrading; adopt the capability or declare the opt-out in the new
  top-level grillWaivers object (configVersion stays at 2).
  the config grill no longer reports `jest -w`, `tsup -w`, `esbuild … -w`,
  `parcel … -w` or `karma … -w` as watch-mode commands — none of those runners defines `-w`
  as watch, so each finding was a doctor FAIL on a valid config. `jest --watch` and
  `jest --watchAll` still fire.
  Migration: none.

### `second-shift` 3.1.1 → 3.1.2

- **The bot is a code-host capability, not a tracker one (#457)** (#457)
  `tracker.bot` is now legal under `tracker.type: jira`. The bot
  configures write identity on the CODE HOST, which is GitHub under every
  tracker adapter, so a Jira-tracked repo can now carry bot identity on its PR
  comments, the build-identity marker, the cost-block amend and its git commits
  — and its lean PRs are gated by the merge boundary's identity arm at full
  strength instead of the announced reduced-strength degrade. That degrade now
  keys on whether a bot is configured rather than on the tracker, so it is
  reachable from github too (set `tracker.bot.enabled: false`). review-lean
  posts its findings comment through the bot wrapper.
  Migration: none. Existing configs behave exactly as before — a config that
  declares no bot keeps its old posture per tracker. Jira consumers who want
  the stronger gate add a `tracker.bot` block and install the wrapper.
- **onboard and doctor grill the config for capability that is detectably off (#455)** (#455)
  /second-shift:onboard and /second-shift:doctor now grill the config for
  capability that is detectably off — an unmatched webComponentGlobs/formatGlob/
  triggerGlobs default, a mutation gate with no plumbing behind it, a design
  provider with no render harness, and a configured command that names a missing
  manifest script or resolves to a watch-mode one. Onboard blocks its accept
  screen on unwaived findings; doctor reports each as a FAIL.
  Migration: none — a repo with a real gap goes non-zero on its first doctor run
  after upgrading; adopt the capability or declare the opt-out in the new
  top-level grillWaivers object (configVersion stays at 2).
  the config grill no longer reports `jest -w`, `tsup -w`, `esbuild … -w`,
  `parcel … -w` or `karma … -w` as watch-mode commands — none of those runners defines `-w`
  as watch, so each finding was a doctor FAIL on a valid config. `jest --watch` and
  `jest --watchAll` still fire.
  Migration: none.

## v4.1.1

### `dev-pipeline` 4.1.0 → 4.1.1

- **Gate output classes: silent when satisfied, loud when it could not evaluate (#451)** (#451)
  the lean lane's two merge-boundary gates no longer recite the arms they
  checked on a passing run — a green PR now produces no gate output at all, and the
  only line a passing run can print is a one-line disclosure that some arm could not
  be evaluated (with a disposition of not-applicable, reduced-strength, postdated or
  inert). Failure output is unchanged.
  Migration: a workflow or script that greps the gates' green-path text must move to
  the new tokens — the whole-gate decline is now 'lean-chain: not-applicable' /
  'lean-evidence: not-applicable' rather than the prose 'chain check not applicable'.
  the consumer CI template's 'lean evidence' OK line now names the
  'lean-evidence: not-applicable' decline as the thing that distinguishes a
  complete lean PR from a non-lean one, instead of pointing at payload output a
  satisfied run no longer produces.
  Migration: none.

### `second-shift` 3.1.0 → 3.1.1

- **Gate output classes: silent when satisfied, loud when it could not evaluate (#451)** (#451)
  the lean lane's two merge-boundary gates no longer recite the arms they
  checked on a passing run — a green PR now produces no gate output at all, and the
  only line a passing run can print is a one-line disclosure that some arm could not
  be evaluated (with a disposition of not-applicable, reduced-strength, postdated or
  inert). Failure output is unchanged.
  Migration: a workflow or script that greps the gates' green-path text must move to
  the new tokens — the whole-gate decline is now 'lean-chain: not-applicable' /
  'lean-evidence: not-applicable' rather than the prose 'chain check not applicable'.
  the consumer CI template's 'lean evidence' OK line now names the
  'lean-evidence: not-applicable' decline as the thing that distinguishes a
  complete lean PR from a non-lean one, instead of pointing at payload output a
  satisfied run no longer produces.
  Migration: none.

## v4.1.0

### `audit-toolkit` 2.1.0 → 2.1.1

- **the audit hook writes the ledger where its readers look (#420)** (#420)
  the audit ledger now lives under the MAIN checkout's .claude/audit/ for
  every session in a repo family, including sessions running in a linked worktree —
  previously a worktree session wrote beside the worktree, where /audit,
  /audit-history and the lean-lane evidence gates could not find it.
  Migration: none. Ledgers already written beside a worktree are abandoned, not
  migrated — most are already gone with the worktrees that held them, and the rest
  are tamper-evidence for runs that have already merged. A run in flight across the
  upgrade loses continuity between its old and its new ledger.

### `dev-pipeline` 4.0.0 → 4.1.0

- **feat(review-toolkit): flag test coverage that cannot fail (#411)** (#411)
  test-coverage-reviewer gains a stack-neutral "coverage that cannot
  fail" axis — seven decorative test shapes, a cost signal that flags a raised
  per-file test timeout as a symptom, and a composed-contract rule generalized
  off its former pipeline-gate scoping. unit-test-mutation-reviewer gains a
  decorative-test audit over tests added in the range, reported on
  mockAuditFindings with a delete-or-fold remedy. Both are advisory-only and
  never discount an existing coverage floor.
  Migration: none.
- **docs(dev-pipeline): tracker README's lean-lane branch-site counts are stale for both scripts (#414)** (#414)
- **plan-lint-selftest borrowed the repo it was authored in; ship a class guard for it (#425)** (#425)
  shipped selftests that silently depended on the second-shift
  checkout now pass from a marketplace install, so pipeline-doctor and
  preflight stop reporting a FAIL on a clean consumer repo.
  Migration: none.
- **feat(dev-pipeline): bucket pipeline cost by resolved model tier (#429)** (#429)
  the pipeline cost block buckets spend by resolved model tier
  (`reasoning` / `code` / `emit`, with `unknown` for unmapped ids and for
  datapoints carrying no model attribute) beside the stage label. The PR cost
  table gains a Tier column, and each `cost-log.jsonl` row gains a top-level
  `tiers` array beside the unchanged `models`. The map is a script constant —
  no config key, no schema edit, no configVersion change.
  Migration: none. Already-written cost-log rows stay readable, and
  `stage-envelopes.sh` re-groups by label so the extra rows fold correctly.
- **feat(dev-pipeline): enforce the lean entry gate's ledger precondition (#422)** (#422)
  `lean-gate.sh entry` now records a durable attestation row in the run's
  progress file, and `claim`, `1..5`, `all` and `delta` refuse with exit 2 until it
  exists — naming `bash G entry <issue>` as the remedy and charging no fix-budget
  attempt. Its refusal names `audit-toolkit` when the repo's settings show the plugin
  disabled. `lean-reconcile.sh` gains an arm asserting that row, and
  `/second-shift:doctor` now FAILs (not warns) when `audit-toolkit` is disabled while
  `dev-pipeline` is enabled — that combination makes the lean lane unusable.
  Migration: no grandfather window. An in-flight lean PR whose build ran before this
  reds at `all`/`delta` and at reconcile; the remedy is one idempotent
  `bash G entry <issue>` wherever the hook is live. A repo that deliberately disabled
  `audit-toolkit` alongside `dev-pipeline` must re-enable it or disable the lane.
  `docs/onboarding.md` records that `audit-toolkit` disabled while
  `dev-pipeline` is enabled is not a supported combination — the lean lane's entry
  gate cannot start without the ledger audit-toolkit's hook writes.
  Migration: none.
  `review-lean` step 4 documents what an exit 2 from `bash G delta`
  means: no entry attestation is READABLE. That record is host-local and
  gitignored, so a review re-runs from the build worktree before concluding
  anything; only a genuinely absent row is handed back, since a run whose audit
  ledger was never established cannot be reconciled.
  Migration: none.
- **fix(second-shift): re-verify a lane-redding survivor serially before reporting it (#433)** (#433)
- **feat(second-shift): release the pipeline's run-state labels when a tracker item closes (#428)** (#428)
  the pipeline's two run-state labels (`tracker.labels.claimed` and
  `tracker.labels.queue`) are now released when a tracker item closes, instead of
  staying on every merged ticket forever. `tracker.labels.blockers` is never
  touched. `/second-shift:onboard` emits the workflow that does it under the same
  acceptance as the CI evidence workflow, adding
  `.github/workflows/second-shift-unclaim.yml` and
  `.claude/tools/second-shift-unclaim.sh`. It is the only emitted workflow that
  writes (`issues: write`, two labels on one closing issue), it is a stated no-op
  under a tracker declaring `writes: false` or a non-github tracker, and it needs
  the repo's Actions workflow permissions set to read-and-write.
  Migration: none. Existing repos opt in at the next onboard run.
- **fix+feat: preflight portability fixes, onboard topology detection, doctor selftest caching (#418)** (#418)
  pipeline-doctor's plan-lint selftest no longer depends on the
  invoking repo having a top-level plugins/ directory, so its Check 5a
  ghost-path case now passes in any consumer repo. Migration: none.
  /second-shift:onboard's topology detection now (a) doesn't
  misclassify a repo with test-only workspaces as a monorepo, (b) always
  surfaces a real sibling-repo pair candidate for confirmation even when a
  workspaces manifest is also present, and (c) finds a bare-base-name BE
  sibling from an FE-suffixed repo (e.g. shop next to shop-ui).
  Migration: none.
  pipeline-doctor.sh now caches a clean internal-selftest sweep by
  environment fingerprint (installed plugin tree + bash/jq/node versions),
  so a consumer's repeat preflight/doctor invocation in an unchanged
  environment completes in seconds instead of re-paying the full sweep
  (~4 min) every time. Delete .claude/pipeline-state/doctor-selftest-cache.json
  to force a re-run. Migration: none.
- **Consumer-side lean chain gate — merge-boundary evidence ships as plugin payload (#430)** (#430)
  /dev-pipeline:run-lean's merge-boundary evidence check is now
  consumable by a consumer repo's own CI. The second-shift evidence workflow
  emitted by /second-shift:onboard gains a third check that, on a lean-lane PR,
  refuses a merge without a committed approve-verdict carrying reconciliation
  keys, a review identity distinct from the build run's, a verdict covering the
  head being merged, and a ratified intent-gap record. It is model-free and
  fail-closed: a moved payload path at the pinned ref (HTTP 404) or a shallow
  checkout is reported as drift, never waved through. Under `tracker.type: jira`
  the identity arm reports itself unavailable at reduced strength — printed,
  never silently skipped — because config-lint forbids a `tracker.bot` there.
  Migration: re-run /second-shift:onboard to pick up the updated
  `.github/workflows/second-shift-ci.yml` (it now needs `fetch-depth: 0` and the
  PR context in the step env) and `.claude/tools/second-shift-ci-check.sh`.
  the consumer CI evidence workflow now grants `issues: read` and
  `pull-requests: read`; without them its lean-evidence check failed on every pull request
  it applied to. A non-approve verdict is reported as one violation rather than two.
  Migration: an already-emitted `.github/workflows/second-shift-ci.yml` needs the two
  scopes added to its `permissions:` block, by hand or by re-running
  `/second-shift:onboard`.
- **the audit hook writes the ledger where its readers look (#420)** (#420)
  the audit ledger now lives under the MAIN checkout's .claude/audit/ for
  every session in a repo family, including sessions running in a linked worktree —
  previously a worktree session wrote beside the worktree, where /audit,
  /audit-history and the lean-lane evidence gates could not find it.
  Migration: none. Ledgers already written beside a worktree are abandoned, not
  migrated — most are already gone with the worktrees that held them, and the rest
  are tamper-evidence for runs that have already merged. A run in flight across the
  upgrade loses continuity between its old and its new ledger.
- **A review that reviewed nothing could still answer 'Ready to merge?' (#437)** (#437)
  a standalone review-lead round in which every selected reviewer goes dark
  now voids instead of answering 'Ready to merge?' over zero coverage, and bare
  plugin reviewer names are normalized at dispatch rather than dying. Stage 8 records
  such a round as codeReviewVoided and hands it to needs-deep-review without retrying.
  Migration: none.
- **run-lean branches join the staged lane's namespace; the lean discriminator moves onto the artifact (#438)** (#438)
  run-lean branches are now `<tracker.branchPrefix><key>`, the same
  namespace the staged lane uses — the `lean/` prefix is retired, as is the
  `claude/acme-` fallback for an unset prefix (it now fails, naming the candidates
  it considered). Both merge-boundary gates classify on the committed lean spec
  rather than on a branch name.
  Migration: a consumer whose CI workflow still sets `LEAN_BRANCH_PREFIX` gets a
  deprecation notice and can drop the constant; it is ignored, never an error.
  lean classification refuses (exit 2) when it cannot read the PR's changed files,
  instead of reporting the PR as non-lean. A workflow that omits PR_BASE_REF now reds both
  chain gates rather than silently exempting the PR from them.
  Migration: none — both shipped workflows already pass PR_BASE_REF under fetch-depth: 0.

### `review-toolkit` 4.0.0 → 4.1.0

- **feat(review-toolkit): flag test coverage that cannot fail (#411)** (#411)
  test-coverage-reviewer gains a stack-neutral "coverage that cannot
  fail" axis — seven decorative test shapes, a cost signal that flags a raised
  per-file test timeout as a symptom, and a composed-contract rule generalized
  off its former pipeline-gate scoping. unit-test-mutation-reviewer gains a
  decorative-test audit over tests added in the range, reported on
  mockAuditFindings with a delete-or-fold remedy. Both are advisory-only and
  never discount an existing coverage floor.
  Migration: none.
- **A review that reviewed nothing could still answer 'Ready to merge?' (#437)** (#437)
  a standalone review-lead round in which every selected reviewer goes dark
  now voids instead of answering 'Ready to merge?' over zero coverage, and bare
  plugin reviewer names are normalized at dispatch rather than dying. Stage 8 records
  such a round as codeReviewVoided and hands it to needs-deep-review without retrying.
  Migration: none.

### `second-shift` 3.0.0 → 3.1.0

- **feat(dev-pipeline): enforce the lean entry gate's ledger precondition (#422)** (#422)
  `lean-gate.sh entry` now records a durable attestation row in the run's
  progress file, and `claim`, `1..5`, `all` and `delta` refuse with exit 2 until it
  exists — naming `bash G entry <issue>` as the remedy and charging no fix-budget
  attempt. Its refusal names `audit-toolkit` when the repo's settings show the plugin
  disabled. `lean-reconcile.sh` gains an arm asserting that row, and
  `/second-shift:doctor` now FAILs (not warns) when `audit-toolkit` is disabled while
  `dev-pipeline` is enabled — that combination makes the lean lane unusable.
  Migration: no grandfather window. An in-flight lean PR whose build ran before this
  reds at `all`/`delta` and at reconcile; the remedy is one idempotent
  `bash G entry <issue>` wherever the hook is live. A repo that deliberately disabled
  `audit-toolkit` alongside `dev-pipeline` must re-enable it or disable the lane.
  `docs/onboarding.md` records that `audit-toolkit` disabled while
  `dev-pipeline` is enabled is not a supported combination — the lean lane's entry
  gate cannot start without the ledger audit-toolkit's hook writes.
  Migration: none.
  `review-lean` step 4 documents what an exit 2 from `bash G delta`
  means: no entry attestation is READABLE. That record is host-local and
  gitignored, so a review re-runs from the build worktree before concluding
  anything; only a genuinely absent row is handed back, since a run whose audit
  ledger was never established cannot be reconciled.
  Migration: none.
- **feat(second-shift): release the pipeline's run-state labels when a tracker item closes (#428)** (#428)
  the pipeline's two run-state labels (`tracker.labels.claimed` and
  `tracker.labels.queue`) are now released when a tracker item closes, instead of
  staying on every merged ticket forever. `tracker.labels.blockers` is never
  touched. `/second-shift:onboard` emits the workflow that does it under the same
  acceptance as the CI evidence workflow, adding
  `.github/workflows/second-shift-unclaim.yml` and
  `.claude/tools/second-shift-unclaim.sh`. It is the only emitted workflow that
  writes (`issues: write`, two labels on one closing issue), it is a stated no-op
  under a tracker declaring `writes: false` or a non-github tracker, and it needs
  the repo's Actions workflow permissions set to read-and-write.
  Migration: none. Existing repos opt in at the next onboard run.
- **fix+feat: preflight portability fixes, onboard topology detection, doctor selftest caching (#418)** (#418)
  pipeline-doctor's plan-lint selftest no longer depends on the
  invoking repo having a top-level plugins/ directory, so its Check 5a
  ghost-path case now passes in any consumer repo. Migration: none.
  /second-shift:onboard's topology detection now (a) doesn't
  misclassify a repo with test-only workspaces as a monorepo, (b) always
  surfaces a real sibling-repo pair candidate for confirmation even when a
  workspaces manifest is also present, and (c) finds a bare-base-name BE
  sibling from an FE-suffixed repo (e.g. shop next to shop-ui).
  Migration: none.
  pipeline-doctor.sh now caches a clean internal-selftest sweep by
  environment fingerprint (installed plugin tree + bash/jq/node versions),
  so a consumer's repeat preflight/doctor invocation in an unchanged
  environment completes in seconds instead of re-paying the full sweep
  (~4 min) every time. Delete .claude/pipeline-state/doctor-selftest-cache.json
  to force a re-run. Migration: none.
- **Consumer-side lean chain gate — merge-boundary evidence ships as plugin payload (#430)** (#430)
  /dev-pipeline:run-lean's merge-boundary evidence check is now
  consumable by a consumer repo's own CI. The second-shift evidence workflow
  emitted by /second-shift:onboard gains a third check that, on a lean-lane PR,
  refuses a merge without a committed approve-verdict carrying reconciliation
  keys, a review identity distinct from the build run's, a verdict covering the
  head being merged, and a ratified intent-gap record. It is model-free and
  fail-closed: a moved payload path at the pinned ref (HTTP 404) or a shallow
  checkout is reported as drift, never waved through. Under `tracker.type: jira`
  the identity arm reports itself unavailable at reduced strength — printed,
  never silently skipped — because config-lint forbids a `tracker.bot` there.
  Migration: re-run /second-shift:onboard to pick up the updated
  `.github/workflows/second-shift-ci.yml` (it now needs `fetch-depth: 0` and the
  PR context in the step env) and `.claude/tools/second-shift-ci-check.sh`.
  the consumer CI evidence workflow now grants `issues: read` and
  `pull-requests: read`; without them its lean-evidence check failed on every pull request
  it applied to. A non-approve verdict is reported as one violation rather than two.
  Migration: an already-emitted `.github/workflows/second-shift-ci.yml` needs the two
  scopes added to its `permissions:` block, by hand or by re-running
  `/second-shift:onboard`.
- **run-lean branches join the staged lane's namespace; the lean discriminator moves onto the artifact (#438)** (#438)
  run-lean branches are now `<tracker.branchPrefix><key>`, the same
  namespace the staged lane uses — the `lean/` prefix is retired, as is the
  `claude/acme-` fallback for an unset prefix (it now fails, naming the candidates
  it considered). Both merge-boundary gates classify on the committed lean spec
  rather than on a branch name.
  Migration: a consumer whose CI workflow still sets `LEAN_BRANCH_PREFIX` gets a
  deprecation notice and can drop the constant; it is ignored, never an error.
  lean classification refuses (exit 2) when it cannot read the PR's changed files,
  instead of reporting the PR as non-lean. A workflow that omits PR_BASE_REF now reds both
  chain gates rather than silently exempting the PR from them.
  Migration: none — both shipped workflows already pass PR_BASE_REF under fetch-depth: 0.

## v4.0.0

### `dev-pipeline` 3.8.5 → 4.0.0

- **tracker README counts the lean lane's operations correctly (#407)** (#407)
- **design live-render verification has no gate in the lean lane (#404)** (#404)
  the lean lane now gates design live-render fidelity. With
  `design.provider` configured, a ticket's spec must carry a `## Design` section
  — either armed (a provider handoff link plus `| RS-n | route | state | AC refs |`
  render-state rows) or an explicit `Design: none — <reason>` disarm. Armed runs
  render every declared state at milestone 3, commit a hash manifest beside the
  spec at `<plansDir>/<key>-lean-renders.md`, and require a `fidelity: pass`
  verdict at milestone 4; the merge boundary re-checks that the manifest is
  present and still current. `design.liveRender.command` gains an optional
  `{state}` placeholder, and `G verdict` gains `--fidelity <pass|fail|not-applicable>`.
  Screenshot bytes never enter history.
  Migration: repos with `design.provider` configured must add a `## Design`
  section to each lean spec, armed or explicitly disarmed. Runs that were green
  before will red at milestone 1 until it is present; the refusal names both
  accepted forms. Repos with no `design.provider` are unaffected.
  **BREAKING:** with `design.provider` configured, a lean spec carrying no `## Design` section now reds at milestone 1, and there is no config-level opt-out — the disarm is per-ticket and deliberate (D-8). Previously-green runs in such a repo require a spec edit before they pass.

### `review-toolkit` 3.0.5 → 4.0.0

- **design live-render verification has no gate in the lean lane (#404)** (#404)
  the lean lane now gates design live-render fidelity. With
  `design.provider` configured, a ticket's spec must carry a `## Design` section
  — either armed (a provider handoff link plus `| RS-n | route | state | AC refs |`
  render-state rows) or an explicit `Design: none — <reason>` disarm. Armed runs
  render every declared state at milestone 3, commit a hash manifest beside the
  spec at `<plansDir>/<key>-lean-renders.md`, and require a `fidelity: pass`
  verdict at milestone 4; the merge boundary re-checks that the manifest is
  present and still current. `design.liveRender.command` gains an optional
  `{state}` placeholder, and `G verdict` gains `--fidelity <pass|fail|not-applicable>`.
  Screenshot bytes never enter history.
  Migration: repos with `design.provider` configured must add a `## Design`
  section to each lean spec, armed or explicitly disarmed. Runs that were green
  before will red at milestone 1 until it is present; the refusal names both
  accepted forms. Repos with no `design.provider` are unaffected.
  **BREAKING:** with `design.provider` configured, a lean spec carrying no `## Design` section now reds at milestone 1, and there is no config-level opt-out — the disarm is per-ticket and deliberate (D-8). Previously-green runs in such a repo require a spec edit before they pass.

### `second-shift` 2.1.1 → 3.0.0

- **design live-render verification has no gate in the lean lane (#404)** (#404)
  the lean lane now gates design live-render fidelity. With
  `design.provider` configured, a ticket's spec must carry a `## Design` section
  — either armed (a provider handoff link plus `| RS-n | route | state | AC refs |`
  render-state rows) or an explicit `Design: none — <reason>` disarm. Armed runs
  render every declared state at milestone 3, commit a hash manifest beside the
  spec at `<plansDir>/<key>-lean-renders.md`, and require a `fidelity: pass`
  verdict at milestone 4; the merge boundary re-checks that the manifest is
  present and still current. `design.liveRender.command` gains an optional
  `{state}` placeholder, and `G verdict` gains `--fidelity <pass|fail|not-applicable>`.
  Screenshot bytes never enter history.
  Migration: repos with `design.provider` configured must add a `## Design`
  section to each lean spec, armed or explicitly disarmed. Runs that were green
  before will red at milestone 1 until it is present; the refusal names both
  accepted forms. Repos with no `design.provider` are unaffected.
  **BREAKING:** with `design.provider` configured, a lean spec carrying no `## Design` section now reds at milestone 1, and there is no config-level opt-out — the disarm is per-ticket and deliberate (D-8). Previously-green runs in such a repo require a spec edit before they pass.

## v3.8.5

### `dev-pipeline` 3.8.4 → 3.8.5

- **review-lean carries a jira tracker delta (#399)** (#399)
  `review-lean`'s SKILL.md now documents the jira tracker delta —
  issue-key resolution from `Closes [<KEY>]` under `### Jira Items` instead
  of `Closes #N`, and confirmation that the findings-comment step is
  tracker-write-independent. Migration: none.
- **lean-gate milestone 3 reds on zero verifying lanes with no explicit opt-out (#400)** (#400)
  lean-gate.sh milestone 3 now reds when zero verifying lanes
  (lint/typecheck/test/extraLanes) are configured for the resolved host and
  commands.<host>.allowUnverified is not set to true, instead of silently
  passing having verified nothing. Set the opt-out explicitly to keep a
  genuinely lane-less repo green. Migration: none.

### `intake-toolkit` 2.3.1 → 2.3.2

- **pair topology under the lean lane: two standalone onboards, cross-repo split at intake (#401)** (#401)
  a BE/FE pair repo now gets a hand-off from `/second-shift:onboard` to a second
  onboard run in the sibling repo — the host's `be-fe-pair` config is unchanged and still
  serves the staged lane, while the sibling gains its own standalone config so it can be
  worked with `/dev-pipeline:run-lean` from its own checkout. `intake-orchestrator` gains a
  pair-gated title check that terminally rejects a ticket whose title carries both of the
  configured `ticketTag` values or neither, plus an admission rule splitting genuine
  cross-repo scope into ordered per-repo tickets filed in each repo's own tracker.
  `ticketTag` is now documented as advisory routing under the lean lane, distinct from the
  staged lane's gate-enforced reading at Stage 1.T, which is unchanged. No gate behavior
  changed. Migration: none.
- **test(intake-toolkit): exercise the ledger gate's TMPDIR fallback (#405)** (#405)

### `second-shift` 2.1.0 → 2.1.1

- **pair topology under the lean lane: two standalone onboards, cross-repo split at intake (#401)** (#401)
  a BE/FE pair repo now gets a hand-off from `/second-shift:onboard` to a second
  onboard run in the sibling repo — the host's `be-fe-pair` config is unchanged and still
  serves the staged lane, while the sibling gains its own standalone config so it can be
  worked with `/dev-pipeline:run-lean` from its own checkout. `intake-orchestrator` gains a
  pair-gated title check that terminally rejects a ticket whose title carries both of the
  configured `ticketTag` values or neither, plus an admission rule splitting genuine
  cross-repo scope into ordered per-repo tickets filed in each repo's own tracker.
  `ticketTag` is now documented as advisory routing under the lean lane, distinct from the
  staged lane's gate-enforced reading at Stage 1.T, which is unchanged. No gate behavior
  changed. Migration: none.

## v3.8.4

### `dev-pipeline` 3.8.3 → 3.8.4

- **lean-reconcile runs its five tracker-independent checks under jira (#389)** (#389)
  `lean-reconcile.sh` no longer exits 2 before any check on a
  `tracker.type: jira` consumer. It skips the claim-comment arm — that adapter
  posts no claim comment — and runs its other five, including the P10 authorship
  check, naming the dropped arm in its output and on its closing line. An
  unrecognized `tracker.type`, and `--comments-file` under jira, are now loud
  environment errors. Migration: none.

## v3.8.3

### `dev-pipeline` 3.8.2 → 3.8.3

- **fix(dev-pipeline): lean-gate runs setup lanes in the schema's shape (#386)** (#386)
  the lean lane's milestone 3 now runs `commands.<host>.lanes[]`
  setup steps instead of dying on them; a lane declaring no commands fails
  the milestone rather than being skipped silently.
  Migration: none.

## v3.8.2

### `dev-pipeline` 3.8.1 → 3.8.2

- **The mutation sweep re-derives every verdict on one core, including the ones that cannot have changed (#384)** (#384)
  the mutation sweep memoizes mutant verdicts, scores mutants in a
  worker pool, and stops a killed mutant at the first FAIL: line. New knobs:
  MUTATION_SWEEP_JOBS, MUTATION_SWEEP_CACHE, MUTATION_SWEEP_CACHE_DIR,
  MUTATION_SWEEP_CACHE_MAX, MUTATION_SWEEP_EARLY_EXIT, MUTATION_SWEEP_FAIL_PATTERN.
  The cache is advisory-lane only — never read or written under GITHUB_ACTIONS.
  Three selftests that wrote to a fixed /tmp path now write under their own mktemp
  tree, since two mutants of one guard run the same suite concurrently.
  Migration: none.
- **lean-gate milestone 3 runs the config's extra verify lanes (#383)** (#383)
  /dev-pipeline:run-lean's milestone 3 now runs commands.<repo>.extraLanes
  (when-scoped, sequential, fail-fast) and strips the pipeline's own seam vars from
  every milestone-3 lane child's environment. The dead `build` fixed key is gone.
  Migration: none — extraLanes is additive and was previously silently ignored
  under lean; a consumer with a `build`-only fixed-key command should move it to
  extraLanes (config-lint.sh has rejected `build` there since #113).
  none -- test-only, closes a coverage gap on already-shipped
  behavior (lanes[] seam-scrub was already correct, per the reviewer's own
  hand-verified fixture).

### `review-toolkit` 3.0.4 → 3.0.5

- **Relocate the design-fidelity reviewer routing into review-lead, and teach the registry lint a third root (#382)** (#382)
  review-lead now routes a design-fidelity reviewer on the repo's web-component
  surface, alongside a11y-reviewer — figma-faithful-reviewer under `design.provider:
  figma`, design-faithful-reviewer under `claude-design` or with no provider configured.
  The trigger is `stageParams.webComponentGlobs` (default `apps/web/**/*.{tsx,jsx}`).
  Repos without the design-toolkit plugin are unaffected: the dimension is skipped with a
  note and commits are never denied for it.
  Migration: none.
  the SHADOW drift tripwire covers the design-toolkit-shipped reviewer names,
  installed or not, so a repo-local file carrying one is still rejected. Consumers with no
  `design.provider` configured now get the same toolkit-absent note as those that declare
  one, instead of the dimension going silently unrun.
  Migration: none.

## v3.8.1

### `dev-pipeline` 3.8.0 → 3.8.1

- **The lean gate pays its most expensive milestone before a cheap one that already failed, and reports one fact three times (#376)** (#376)
  lean-gate.sh all now runs a cheap, read-only pre-pass over milestones
  1 and 4 before milestone 3's green gate, so a stale verdict record is reported
  before the ~15-minute sweep runs instead of after. check-lean-chain.sh's
  evidence-5 freshness check collapses to one refusal (naming the verdict value)
  for a non-approve record instead of three independent findings restating the
  same fact. lean-gate.sh milestone 1 now refuses when the issue declares an
  Open Region dispositioned pause-and-ask with no resolution artifact.
  Migration: none.
  none — the lean-green scenario leg was hitting a live gh issue view
  the moment milestone 1 grew a network-touching check; it now passes the same
  no-Open-Regions --issue-file default lean-gate-selftest.sh uses, restoring
  the zero-network property.
  `lean-gate.sh` milestone 1 now reads an Open Regions disposition
  from the row's last non-empty cell, so a table written without a trailing
  pipe no longer passes an unresolved pause-and-ask region; and it names every
  unresolved region in one refusal instead of one per run. The run-lean skill's
  Resume guidance now describes what `all` reports while the verdict is
  outstanding. Migration: none.
- **A lean fix round reviews the delta since the reviewed patch (#377)** (#377)
  a lean review round after a fix now reads only the delta since the
  patch the previous round covered, inheriting the rest by reference to that
  round's committed record. The verdict record gains `inherited_patch_id` and
  `inherited_from_verdict`, both derived — there is no flag — and every reader
  refuses a link that resolves to no record on the branch. `lean-gate.sh delta
  <issue>` prints the range a round must read. Migration: none; round-1 records
  and every record predating the key are unchanged and still accepted.
  milestone 4's pass line now states whether the verdict covers the whole
  branch diff itself or inherits N verified earlier rounds. Migration: none.
  a lean verdict record's own findings can no longer supply the inheritance key its
  three readers gate on — the key is written on every round (`none` on a chain root) and read
  from the record's header block. A round never inherits coverage from its own earlier version,
  and an uncommitted verdict record is reported as uncommitted rather than as a broken chain.
  Migration: none — records written before the sentinel are read as chain roots, as they were.

## v3.8.0

### `dev-pipeline` 3.7.0 → 3.8.0

- **feat(dev-pipeline): give run-lean a jira tracker adapter (#365)** (#365)
  /dev-pipeline:run-lean now runs on a read-only jira tracker. The
  claim step makes no tracker write and no longer requires GH_BOT, and the
  exit gate reads the PR body for `Closes [<KEY>]` plus the verdict-record
  path instead of a closing comment. GitHub behavior is unchanged; a config
  without `tracker.type` still takes the github arm.
  Migration: none.
- **feat(dev-pipeline): bind the lean verdict record to the head it reviewed (#367)** (#367)
  the lean verdict record now names the commit it reviewed (`reviewed_head`),
  and the build gate, the merge boundary and lean-reconcile.sh all refuse a record whose
  declared head is not the head being gated. Any push after an approve — a rebase, a
  force-push or a docs-only commit included — reopens the review round.
  Migration: verdict records written before this key carry none, and are refused at all
  three readers rather than grandfathered, because a remedy exists — one more review
  round on a dev-pipeline that writes the key (`/dev-pipeline:review-lean <pr>`). There
  is no waiver. No in-flight lean PR currently carries an approve verdict record, so
  nothing open is stranded by this.
- **Re-key retros to the artifact schema; lean runs enter the retro corpus (#369)** (#369)
  pipeline-retro and perf-retro now read lean/block runs (previously
  invisible to both). lean-gate.sh's progress and verdict records gain an optional
  `model:` field. New tool: `retro-corpus.sh`. Migration: none.
  none — dev-pipeline internal tooling.
  none — review record.
- **The receipt discovers intent — ratification bar, open regions, intent-gap channel, implementability probe (#368)** (#368)
  intake receipts carry a ratification bar. `ledger-lint.sh --receipt`
  adds a Kind axis (intent | fact | open) checked against provenance, plus a
  mandated Open Regions section with a per-region disposition (pause-and-ask |
  reversible-default-and-flag). A decision surfacing mid-build routes back through
  a committed intent-gap record, and scripts/check-lean-chain.sh refuses a merge
  while it is unratified. New intake-toolkit:implementability-probe agent reads a
  spec cold and enumerates what an implementer would have to guess; spec-reviewer's
  checklist gains a Discovery Coverage section (ratified-provenance share, a
  verification rung per AC, open regions with dispositions, zero-open-regions as a
  finding rather than a merit).
  Migration: none. The Kind cell is receipt-mode only, so in-plan Decision Ledgers
  and every existing lint path are unchanged.
  the receipt lint's Kind/open-region refusals and both `--help` ranges now have
  behavioral coverage, and run-lean's milestone-4 handoff message names the intent-gap
  ratification the merge boundary will refuse without.
  Migration: none.
- **fix(dev-pipeline): stop lean-gate-selftest's (o) case from comparing free disk space (#370)** (#370)
  none — selftest harness only.
- **Bind the lean verdict to the branch's patch identity, not a commit SHA (#373)** (#373)
  a rebase no longer voids a lean review verdict. The record now
  carries the patch identity of the branch's own diff, which is invariant
  under a replay and still moves when a commit — or a conflict resolution —
  changes a line. It does not cover a base change that breaks the branch
  with no textual conflict; that stays CI's job.
  Migration: none. Verdict records lacking the key keep their old behavior.
  `lean-gate.sh --help` again prints its full header, including the Seams
  block documenting the selftest override variables, which a header edit had truncated.
  Migration: none.

### `intake-toolkit` 2.3.0 → 2.3.1

- **The receipt discovers intent — ratification bar, open regions, intent-gap channel, implementability probe (#368)** (#368)
  intake receipts carry a ratification bar. `ledger-lint.sh --receipt`
  adds a Kind axis (intent | fact | open) checked against provenance, plus a
  mandated Open Regions section with a per-region disposition (pause-and-ask |
  reversible-default-and-flag). A decision surfacing mid-build routes back through
  a committed intent-gap record, and scripts/check-lean-chain.sh refuses a merge
  while it is unratified. New intake-toolkit:implementability-probe agent reads a
  spec cold and enumerates what an implementer would have to guess; spec-reviewer's
  checklist gains a Discovery Coverage section (ratified-provenance share, a
  verification rung per AC, open regions with dispositions, zero-open-regions as a
  finding rather than a merit).
  Migration: none. The Kind cell is receipt-mode only, so in-plan Decision Ledgers
  and every existing lint path are unchanged.
  the receipt lint's Kind/open-region refusals and both `--help` ranges now have
  behavioral coverage, and run-lean's milestone-4 handoff message names the intent-gap
  ratification the merge boundary will refuse without.
  Migration: none.

### `review-toolkit` 3.0.3 → 3.0.4

- **The receipt discovers intent — ratification bar, open regions, intent-gap channel, implementability probe (#368)** (#368)
  intake receipts carry a ratification bar. `ledger-lint.sh --receipt`
  adds a Kind axis (intent | fact | open) checked against provenance, plus a
  mandated Open Regions section with a per-region disposition (pause-and-ask |
  reversible-default-and-flag). A decision surfacing mid-build routes back through
  a committed intent-gap record, and scripts/check-lean-chain.sh refuses a merge
  while it is unratified. New intake-toolkit:implementability-probe agent reads a
  spec cold and enumerates what an implementer would have to guess; spec-reviewer's
  checklist gains a Discovery Coverage section (ratified-provenance share, a
  verification rung per AC, open regions with dispositions, zero-open-regions as a
  finding rather than a merit).
  Migration: none. The Kind cell is receipt-mode only, so in-plan Decision Ledgers
  and every existing lint path are unchanged.
  the receipt lint's Kind/open-region refusals and both `--help` ranges now have
  behavioral coverage, and run-lean's milestone-4 handoff message names the intent-gap
  ratification the merge boundary will refuse without.
  Migration: none.

## v3.7.0

### `dev-pipeline` 3.6.0 → 3.7.0

- **fix(dev-pipeline): make otel collector a stable global daemon, not a per-repo pane (#340)** (#340)
  none — docs-only fix to the cost-tracking-setup skill guide.
- **feat(dev-pipeline): promote the lean lane to default; deprecate the staged run (#349)** (#349)
  run-lean is no longer EXPERIMENTAL and is now the default
  dev-pipeline lane; /dev-pipeline:run is deprecated as an ablation/rollback
  lane. Descriptions and docs updated accordingly; no behavioral change to
  either lane's gates. Migration: none — new work should route
  /dev-pipeline:run-lean; /dev-pipeline:run keeps working unchanged.
  none — corrects the review-evidence trail for #344's PR, no consumer-visible
  change.
  none — corrects onboarding routing text and a review-record
  wording issue on #344; no behavioral change.
- **feat(dev-pipeline): resolve bot wrapper from config via gh-bot.sh (#358)** (#358)
  the bot wrapper now self-resolves from tracker.bot.envVar,
  wrapperPath, or the install default — operators no longer re-export
  GH_BOT on every harness Bash call, and pre-flight/doctor no longer
  abort with an empty path.
  Migration: none (tracker.bot.envVar default remains GH_BOT).
  gh-bot.sh's config-supplied envVar no longer reaches an eval — indirect
  expansion (${!name}) plus identifier validation replaces the shell-injection sink a
  review flagged. intake-orchestrator/SKILL.md's five write sites now resolve
  dev-pipeline's gh-bot.sh via the plugin-install-path convention instead of a bare
  $GH_BOT, closing AC-7 repo-wide. Adds real (non-overridden) git-common-dir coverage
  for gh-bot.sh's root-derivation branch (main checkout, subdirectory, and linked
  worktree), a doctor (d7-bot) case for the ok status, a claim-issue.sh
  disabled-resolver case, rc assertions on all five gh-bot.sh --path statuses, and
  anchors the claim-issue.sh parity guard on the actual invocation instead of a
  comment-matchable substring. Migration: none.
- **test(dev-pipeline): kill claim-issue's missing-resolver fail-open, re-key its baseline (#360)** (#360)
- **feat(dev-pipeline): author lean review verdicts outside the build session (#361)** (#361)
  lean review verdicts are now authored by a separate top-level review
  session (/dev-pipeline:review-lean <pr>) instead of by the build run. The build
  gate and the merge boundary both refuse a verdict record carrying the build
  run's identity, and the in-build reviewer workflow is removed.
  Migration: none for existing runs — milestone numbering and progress-file shape
  are unchanged; new runs hand off at milestone 4 instead of dispatching.
  milestone 4 no longer refuses a valid verdict record when the review
  session evaluates it, and evaluating the gate no longer overwrites the build
  run's cached identity. `lean-gate.sh verdict` now rejects a non-numeric --pr
  and --rounds 0.
  Migration: none.
  a lean verdict record must now be committed and must cover the head it
  is read against — milestone 4 and the merge boundary both refuse an approve with
  later code commits, so anything pushed after an approve costs another review
  round. The `verdict=` value is read first-match rather than counted, so a
  needs-work record whose summary quotes `verdict=approve` no longer passes. The
  claim comment now carries the build session id; claims posted before this pass
  with a note.
  Migration: none.

### `intake-toolkit` 2.2.2 → 2.3.0

- **feat(dev-pipeline): resolve bot wrapper from config via gh-bot.sh (#358)** (#358)
  the bot wrapper now self-resolves from tracker.bot.envVar,
  wrapperPath, or the install default — operators no longer re-export
  GH_BOT on every harness Bash call, and pre-flight/doctor no longer
  abort with an empty path.
  Migration: none (tracker.bot.envVar default remains GH_BOT).
  gh-bot.sh's config-supplied envVar no longer reaches an eval — indirect
  expansion (${!name}) plus identifier validation replaces the shell-injection sink a
  review flagged. intake-orchestrator/SKILL.md's five write sites now resolve
  dev-pipeline's gh-bot.sh via the plugin-install-path convention instead of a bare
  $GH_BOT, closing AC-7 repo-wide. Adds real (non-overridden) git-common-dir coverage
  for gh-bot.sh's root-derivation branch (main checkout, subdirectory, and linked
  worktree), a doctor (d7-bot) case for the ok status, a claim-issue.sh
  disabled-resolver case, rc assertions on all five gh-bot.sh --path statuses, and
  anchors the claim-issue.sh parity guard on the actual invocation instead of a
  comment-matchable substring. Migration: none.

### `second-shift` 2.0.2 → 2.1.0

- **feat(dev-pipeline): promote the lean lane to default; deprecate the staged run (#349)** (#349)
  run-lean is no longer EXPERIMENTAL and is now the default
  dev-pipeline lane; /dev-pipeline:run is deprecated as an ablation/rollback
  lane. Descriptions and docs updated accordingly; no behavioral change to
  either lane's gates. Migration: none — new work should route
  /dev-pipeline:run-lean; /dev-pipeline:run keeps working unchanged.
  none — corrects the review-evidence trail for #344's PR, no consumer-visible
  change.
  none — corrects onboarding routing text and a review-record
  wording issue on #344; no behavioral change.
- **fix(tools): bound the killer's process population; pin doctor.sh's report re-entry (#364)** (#364)
- **feat(dev-pipeline): author lean review verdicts outside the build session (#361)** (#361)
  lean review verdicts are now authored by a separate top-level review
  session (/dev-pipeline:review-lean <pr>) instead of by the build run. The build
  gate and the merge boundary both refuse a verdict record carrying the build
  run's identity, and the in-build reviewer workflow is removed.
  Migration: none for existing runs — milestone numbering and progress-file shape
  are unchanged; new runs hand off at milestone 4 instead of dispatching.
  milestone 4 no longer refuses a valid verdict record when the review
  session evaluates it, and evaluating the gate no longer overwrites the build
  run's cached identity. `lean-gate.sh verdict` now rejects a non-numeric --pr
  and --rounds 0.
  Migration: none.
  a lean verdict record must now be committed and must cover the head it
  is read against — milestone 4 and the merge boundary both refuse an approve with
  later code commits, so anything pushed after an approve costs another review
  round. The `verdict=` value is read first-match rather than counted, so a
  needs-work record whose summary quotes `verdict=approve` no longer passes. The
  claim comment now carries the build session id; claims posted before this pass
  with a note.
  Migration: none.

## v3.6.0

### `dev-pipeline` 3.5.0 → 3.6.0

- **feat(dev-pipeline): lint that doc-routing.md's routed paths resolve (#334)** (#334)
  `check-doc-routing.sh` (dev-pipeline tools) is a new fail-closed
  lint for `doc-routing.md` content, run at pre-flight and Stage-7 entry.
  Migration: none — the check is a no-op for repos with no doc-routing.md.
  none — fixes to an unreleased change on this branch.
- **fix(dev-pipeline): pipeline-retro resumes a dark retro-scorer before falling back (#336)** (#336)
  none — spec doc, no behavior change yet.
  pipeline-retro Step 2 now treats an empty retro-scorer return (no
  emit deadline covers this Task-tool dispatch) as a named failure mode:
  resume the same agent from its transcript before anything else, and if the
  resume also returns empty, the report records DARK — no output after
  resume instead of a blank cell or the self-score standing in unchallenged.
  Migration: none.
  none — verdict record, no behavior change.
- **fix(second-shift): broaden be/fe sibling detection; flag npm-run lintAutofixes no-op (#337)** (#337)
  onboard's pair-sibling detection now recognizes adjacent BE/FE
  checkouts whose names do not share a common prefix (e.g. fastapi-be +
  vue-fe), and config-lint rejects lintAutofixes:true combined with a plain
  `npm run` lint command that cannot forward the appended --fix flag.
  Migration: none.
- **fix(dev-pipeline): retire dead commands.<repo>.build, route onboarding through ext:build extraLane (#339)** (#339)
  none (spec only, no plugin behavior yet).
  `commands.<repo>.build` is removed (it was never executed by any
  verify lane); `/second-shift:onboard` now drafts a build/compile check as a
  `commands.<repo>.extraLanes` entry instead, which actually runs.
  Migration: docs/migrations/v1-to-v2.md — replace a committed
  `commands.<repo>.build` with an `extraLanes` entry.
  none (verdict record only).

### `intake-toolkit` 2.2.1 → 2.2.2

- **fix(intake-toolkit): exitplan-ledger-gate tier 3 works on GNU find (#338)** (#338)
  the ExitPlanMode ledger gate's session-fresh-plan fallback (tier 3)
  now works under GNU find instead of silently allowing every plan. A scan
  that errors for any reason now blocks instead of allowing.
  Migration: none.

### `second-shift` 2.0.1 → 2.0.2

- **fix(second-shift): broaden be/fe sibling detection; flag npm-run lintAutofixes no-op (#337)** (#337)
  onboard's pair-sibling detection now recognizes adjacent BE/FE
  checkouts whose names do not share a common prefix (e.g. fastapi-be +
  vue-fe), and config-lint rejects lintAutofixes:true combined with a plain
  `npm run` lint command that cannot forward the appended --fix flag.
  Migration: none.
- **fix(dev-pipeline): retire dead commands.<repo>.build, route onboarding through ext:build extraLane (#339)** (#339)
  none (spec only, no plugin behavior yet).
  `commands.<repo>.build` is removed (it was never executed by any
  verify lane); `/second-shift:onboard` now drafts a build/compile check as a
  `commands.<repo>.extraLanes` entry instead, which actually runs.
  Migration: docs/migrations/v1-to-v2.md — replace a committed
  `commands.<repo>.build` with an `extraLanes` entry.
  none (verdict record only).

## v3.5.0

### `dev-pipeline` 3.4.3 → 3.5.0

- **feat(dev-pipeline): reconcile a non-terminal state file against the tracker on resume (#325)** (#325)
  none — spec only, no plugin behavior yet.
  /dev-pipeline:run's resume logic now detects when the tracker
  already shows an in_progress issue closed via a merged PR and quarantines
  the stale state file via the existing statectl reclaim --release mechanism
  instead of blindly resuming stage work — see issue #149. No schema change;
  no new state fields. Migration: none.
  none — internal mutation-sweep hardening for #149's tool, no
  behavior change (verified via the pr-mode scoped sweep and the full selftest).
  none — verdict record only.
- **feat(dev-pipeline): harden statectl deviations[] ledger validation (#109) (#330)** (#330)
  statectl.sh now enum-validates Stage-5 checkpoint deviations[].kind,
  and (opt-in, via build-checkpoint-7 --affected-files/--out-of-scope-files)
  refuses a Stage-7 checkpoint whose changedFiles diverges from the plan's
  Affected-files/Out-of-scope sections without a matching deviations[] entry.
  Migration: none — both checks are additive and the scope-drift gate is inert
  until a caller passes the new flags.
  none — plan-scope-paths.sh has not shipped in a release yet
  (introduced earlier in this same #109 branch).
- **fix(dev-pipeline): config-lint rejects undriveable two-id monorepo configs (#329)** (#329)
  config-lint now rejects a topology.type=="monorepo" config with
  more than one topology.repos entry, or no entry with path==".", pointing
  at commands.<id>.lanes/extraLanes for a second independently-verified
  workspace. Migration: none — a two-id monorepo config was already
  undriveable at verify time; this surfaces the failure at lint time instead.
- **fix(dev-pipeline): verifyctl fails closed with CONFIG when a run verifies nothing (#331)** (#331)
  verifyctl.sh now emits status:"fail" with a CONFIG failure entry,
  instead of status:"pass", when a run has zero verify lanes configured and no
  allowUnverified opt-out set. Migration: none — this only affects a repo whose
  commands.<host> has lint/typeCheck/test/extraLanes all unset without also
  setting allowUnverified: true, which previously silently green-lit.
- **fix(dev-pipeline): lean-gate-selftest's gate() helper no longer leaks ambient RUN_ID (#332)** (#332)
  none — a selftest-only isolation fix, no consumer-visible behavior
  change. Migration: none.
- **fix(dev-pipeline): verifyctl scrubs pipeline seam vars from configured lane children (#333)** (#333)
  verifyctl.sh (dev-pipeline) no longer leaks SECOND_SHIFT_CONFIG,
  SECOND_SHIFT_REPO_ROOT, STATECTL_STATE_DIR, and related pipeline seam vars into a
  consumer's configured lane commands (setup/format/lint/type-check/test/extraLanes).
  preflight.sh's existing scrub is widened to match. No config or CLI surface change.
  Migration: none.

### `second-shift` 2.0.0 → 2.0.1

- **fix(dev-pipeline): config-lint rejects undriveable two-id monorepo configs (#329)** (#329)
  config-lint now rejects a topology.type=="monorepo" config with
  more than one topology.repos entry, or no entry with path==".", pointing
  at commands.<id>.lanes/extraLanes for a second independently-verified
  workspace. Migration: none — a two-id monorepo config was already
  undriveable at verify time; this surfaces the failure at lint time instead.

## v3.4.3

### `dev-pipeline` 3.4.2 → 3.4.3

- **fix(dev-pipeline): comment-add validates the receipt is an issue-comment permalink for its own ticket (#318)** (#318)
  `statectl comment-add` now rejects a --url that is not an
  issue-comment permalink for the ticket's own issue number (a PR URL, a PR
  review URL, a PR conversation comment, or a comment on a different issue
  are all refused); --force remains the crash-recovery escape and records a
  waiver. Migration: none.
- **fix(dev-pipeline): pipeline-doctor block 8 now flags missing lastUpdatedAt as stale (#321)** (#321)
  pipeline-doctor.sh's stale-claim check (block 8) now surfaces an
  in_progress state file with a missing lastUpdatedAt as a stale claim,
  instead of silently skipping it. Migration: none.
- **fix(dev-pipeline): lean-gate.sh entry no longer freezes run_id: unset into the progress header (#322)** (#322)
  run-lean's `entry` step no longer creates the progress file —
  milestone 1 does, after `claim` has cached RUN_ID, so the header's
  run_id field no longer freezes at "unset" on a normal run.
  Migration: none.
- **fix(dev-pipeline): resolve worktreesDir instead of interpolating it undefined (#323)** (#323)
  dev-pipeline's Stage-10 intake-pin cleanup and Stage-2 worktree
  creation now resolve topology.repos.<host>.worktreesDir's documented
  default instead of silently operating against an undefined variable;
  a resolution failure is now surfaced instead of swallowed.
  Migration: none.
- **fix(dev-pipeline): drop hostname from the RUN_ID recipe (#324)** (#324)
  the Pre-flight RUN_ID recipe no longer reads `hostname` — it
  frequently resolved to a personally identifying value (e.g. macOS's
  `<FirstName>-<LastName>s-<Model>` default) and landed verbatim in every
  `<!-- run_id: ... -->` marker posted to public tracker comments. The
  timestamp and random hex suffix already disambiguate concurrent runs, and
  a run stays correlatable via `pipelineSessions[].sessionId`, so the host
  component is dropped rather than hashed. Migration: none.
  none — same-PR follow-up to the RUN_ID hostname fix; the
  Public-repo-hygiene comment above FAMILY_SHORT described the old 3-part
  format and its hostname-redaction rationale, both now stale.

### `review-toolkit` 3.0.2 → 3.0.3

- **fix(review-toolkit): lockstep-validate MAP-file inline model: literals (#320)** (#320)
  check-model-tiers.sh now lockstep-checks an in-enum inline
  `model: '<tier>'` literal in the three MAP workflow files (code-review.mjs,
  intake-review.mjs, design-sync.mjs) against the dispatched agent's
  frontmatter, closing a gap where such a literal reached neither the MAP
  loop (which can't parse an unquoted `model:` key) nor the scalar loop
  (scoped to unit-tests.mjs/plan-review.mjs only) — so in-enum drift on one
  of these dispatches (e.g. structured-emitter) went undetected.
  Migration: none.

## v3.4.2

### `dev-pipeline` 3.4.1 → 3.4.2

- **fix(dev-pipeline): intake-review.mjs injects referencedDocs content instead of disclaiming it (#314)** (#314)
  intake-review.mjs's referencedDocs[].content now reaches the
  spec-reviewer and codebase-explorer dispatch prompts instead of being
  silently discarded while the prompt claimed the docs were already read.
  Migration: none.
- **fix(dev-pipeline): run-lean cost-block visibility + RUN_ID persistence (#315)** (#315)
  run-lean's step 8 now appends the pipeline cost block to the
  opened PR's description, not only the closing issue comment.
  Migration: none.
  lean-gate.sh no longer loses RUN_ID between separate `bash G ...`
  invocations — it caches the id to `<issue>-run-id` on first sight and
  reuses it, so the progress-file header stays consistent with the claim
  comment and verdict record instead of silently falling back to "unset".
  Migration: none.

## v3.4.1

### `dev-pipeline` 3.4.0 → 3.4.1

- **fix(dev-pipeline): statectl-selftest ledger-corroboration fixtures date-rolled (#312)** (#312)
  none (test-only fix; no consumer-visible behavior change).
- **dev-pipeline: emit-deadline stack for intake-review.mjs + plan-review.mjs (#283) (#310)** (#310)
  none (spec-only commit; no consumer-visible change yet).
  intake-review.mjs and plan-review.mjs no longer risk a full
  Stage-1/4 abort on a spec-reviewer or plan-reviewer turn-cap stall — a
  hung leg is now declared dark on a 15-minute wall-clock ceiling instead.
  Migration: none.
  none (verdict record only).
- **fix(dev-pipeline): lean-gate.sh claim helper resolves the wrong path (#311)** (#311)
  `/dev-pipeline:run-lean claim` no longer fails to locate
  claim-issue.sh. Migration: none.

### `review-toolkit` 3.0.1 → 3.0.2

- **dev-pipeline: emit-deadline stack for intake-review.mjs + plan-review.mjs (#283) (#310)** (#310)
  none (spec-only commit; no consumer-visible change yet).
  intake-review.mjs and plan-review.mjs no longer risk a full
  Stage-1/4 abort on a spec-reviewer or plan-reviewer turn-cap stall — a
  hung leg is now declared dark on a 15-minute wall-clock ceiling instead.
  Migration: none.
  none (verdict record only).

## v3.4.0

### `dev-pipeline` 3.3.0 → 3.4.0

- **feat(dev-pipeline): /dev-pipeline:run-lean — outcome-gated lean harness (experimental) (#307)** (#307)
  new experimental `/dev-pipeline:run-lean` skill — an outcome-gated lean
  alternative to `run`, gated by five artifact milestones and a CI merge-boundary
  evidence check. Off by default; `run` is unchanged.
  Migration: none.
  pipeline-cost-block.sh gains an additive --stateless mode (session ids +
  a time fence as arguments, session-window totals to stdout or a file, no
  cost-log.jsonl row) for harnesses with no state file. Existing invocations are
  behavior-unchanged.
  Migration: none.

## v3.3.0

### `dev-pipeline` 3.2.0 → 3.3.0

- **feat(dev-pipeline): harness-corroborated stage preconditions (#305)** (#305)
  statectl now verifies each stage's claimed skill loads, stage-file
  reads and stage-8 dispatch against the audit ledger before accepting the
  completion write, recording the outcome in stages.N.ledgerCorroboration.
  Repos without the audit hook are unaffected — corroboration fails open.
  Migration: none.

## v3.2.0

### `dev-pipeline` 3.1.0 → 3.2.0

- **feat(dev-pipeline): per-stage time + per-bucket cost envelopes from the run corpus (#302)** (#302)
  dev-pipeline gains `stage-envelopes.sh`, which derives per-stage time and
  per-cost-bucket USD envelopes from the recorded run corpus and flags over-envelope
  values. perf-retro's report gains a p90 column, a cost-envelope table and an
  over-envelope section that declares its corpus; pipeline-doctor gains a WARN-only
  section 9 on the most recent run. `stage-times.sh` gains an additive `--json` emit
  mode; its default text output is unchanged.
  Migration: none — advisory only, nothing gates on the output.

## v3.1.0

### `dev-pipeline` 3.0.0 → 3.1.0

- **fix(dev-pipeline,intake-toolkit): pass each Workflow script only the config keys it reads (#294)** (#294)
  Workflow dispatch sites now pass only the config keys each script reads,
  so `reviewers.modelOverrides` reaches dispatches instead of silently resolving to
  empty, and a config carrying shell-command strings can no longer break dispatch
  serialization. Migration: none.
- **feat(dev-pipeline): register pipeline sessions in the statectl write seam (#123) (#295)** (#295)
  session registration for cost attribution is now automatic — statectl's
  write seam records each contributing Claude session on its first state write, so a
  resume at any stage is attributed instead of silently dropped. pipeline-session-add
  remains for post-terminal manual backfill.
  Migration: none. Existing state files are not rewritten.

### `intake-toolkit` 2.2.0 → 2.2.1

- **fix(dev-pipeline,intake-toolkit): pass each Workflow script only the config keys it reads (#294)** (#294)
  Workflow dispatch sites now pass only the config keys each script reads,
  so `reviewers.modelOverrides` reaches dispatches instead of silently resolving to
  empty, and a config carrying shell-command strings can no longer break dispatch
  serialization. Migration: none.

### `review-toolkit` 3.0.0 → 3.0.1

- **fix(review-toolkit): a11y-reviewer states rules in HTML/ARIA/CSS, not JSX/Tailwind (#143)** (#143)
  a11y-reviewer now states its rules in framework-neutral HTML/ARIA/CSS
  terms, so it applies on Angular, Vue, and plain-CSS front ends instead of
  reading as React/Tailwind-only. Migration: none.

## v3.0.0

### `audit-toolkit` 2.0.1 → 2.1.0

- **feat(audit-toolkit): record what each tool call ran on in the ledger `target` field (#270)** (#270)
  audit ledger rows now carry a `target` field naming what each tool
  call ran on, making the ledger usable as gate evidence rather than only as a
  count. Additive — existing readers are unaffected.
  Migration: none.

### `design-toolkit` 2.2.0 → 2.2.1

- **refactor(design-toolkit): single-home the figma duplication and adopt reviewer-baseline (slice 2 of 3 for #167) (#278)** (#278)
  the two figma artifact reviewers now inherit the shared reviewer
  baseline (grounding, confidence scoring, tool discipline) while keeping their
  artifact-grading severity ladder and verdict contract unchanged; the figma
  skills single-home their capability and node-resolution sections.
  Migration: none.

### `dev-pipeline` 2.9.0 → 3.0.0

- **fix(dev-pipeline): document statectl --repo on its CLI surface; make pr-add fail closed and self-heal on be-fe-pair (#246)** (#246)
  statectl's CLI surface now documents `--repo` on `worktree-set`,
  `pr-add`, `verify-attempts` and `verify-summary-set`, and `pr-add --repo` now
  replaces a same-URL entry recorded under a different key instead of adding a
  duplicate — so a be-fe-pair run that recorded a PR with the wrong keying is
  repaired by re-running the correct call. Migration: none.
  `statectl pr-add` now fails with a clear error instead of writing a
  mis-keyed record when `--repo` is omitted on a `be-fe-pair` topology, where the
  branch-keyed form silently loses a PR on a dual-target run. Single-repo and
  monorepo consumers are unaffected. Migration: none — pair-topology callers
  following the Stage-9 per-repo loop already pass `--repo`.
- **feat(dev-pipeline): operator-authorized --force — reason-carrying waivers, auto-mode refusal, terminal blocking (PR 1 of 2 for #243) (#255)** (#255)
  statectl --force is now operator-authorized: it requires
  --force-reason, is refused outright in autonomous mode (state-transported
  .mode from init --mode), records one waivers[] entry per bypassed guard, and
  mark-completed refuses a waived run until an explicit --accept-waivers.
  Migration: scripted statectl callers that pass --force must add
  --force-reason "<why>" (>=20 chars); pipeline init call sites should pass
  --mode <resolved>.
- **feat: accept `fable` as an override-only model tier; close the unknown-token hole in check-model-tiers (#252)** (#252)
  reviewers.modelOverrides accepts `fable` as an override-only model tier
  (subscription-gated; shipped defaults unchanged; an inaccessible tier surfaces as a
  dead reviewer and the gate fails closed). check-model-tiers.sh now errors
  (UNKNOWN-MODEL) on unrecognized model tokens in shipped dispatch tables and inline
  literals instead of silently skipping them.
  Migration: none.
- **feat(dev-pipeline): make the Stage-6 INERT classifier overridable for non-JS/TS consumers (#256)** (#256)
  the Stage-6 INERT classifier accepts an optional pattern override, so
  repos whose surface is shell/Markdown can stop being classified inert; an
  uncompilable pattern now fails closed to the full suite instead of silently
  reporting inert.
  Migration: none -- absent config reproduces today's behavior exactly.
  verifyctl reads stageParams.inertPattern and applies it to Stage-6 lane
  classification.
  Migration: none.
  stageParams.inertPattern is validated by config-lint and documented in
  the config schema; an empty or uncompilable value is rejected before a run.
  Migration: none.
  preflight warns when a repo's configured verify lanes can never run
  because its whole tracked tree classifies inert, and stops reporting such a repo
  as pipeline-ready.
  Migration: none.
- **fix(dev-pipeline): anchor the Stage-9 cost-block helper to the plugin checkout (#261)** (#261)
- **feat(dev-pipeline): per-stage evidence legs + stage-file read receipts (PR 2 of 2 for #243) (#269)** (#269)
  stages 3/5/7/9 now carry machine-checked completion evidence on
  both tracker adapters (unitTestSurface, renderVerify, the Stage-7
  checkpoint, costBlockApplied + per-repo PR keys), and every stage 1-9
  requires its stage-file read receipt (statectl stage-file-read). A waived
  run's report must carry a ## Waivers section.
  Migration: fixture walks that complete stages directly must write the new
  evidence (see scenario-lib.sh stage_evidence); the cost-block sub-step must
  run before set-stage 9 --status completed.
- **feat(audit-toolkit): record what each tool call ran on in the ledger `target` field (#270)** (#270)
  audit ledger rows now carry a `target` field naming what each tool
  call ran on, making the ledger usable as gate evidence rather than only as a
  count. Additive — existing readers are unaffected.
  Migration: none.
- **feat(dev-pipeline): enum-validate the whole Decision Ledger provenance cell at plan-lint Check 4 (#239) (#274)** (#274)
  `plan-lint.sh` Check 4 now enum-validates the entire Decision Ledger
  provenance cell, not just the human-attributed subset. A plan whose provenance
  cell carries `assumed`, free prose, or a legal value with a trailing annotation
  (`codebase-derived (discovered at Stage 5)`) now fails the Stage-4 hard gate, as
  does a ledger row whose column count is outside the canonical
  `ID | Decision | Resolution | Provenance` schema.
  Migration: author each provenance cell as the bare enum value and move any
  annotation into the Resolution cell; keep the ledger table in the canonical
  column order. Committed plans are never re-linted, so no historical plan needs
  changing.
- **feat(intake-toolkit,dev-pipeline): sequential sub-issues verdict + predecessor gate (PR 1 of 3 for #262) (#275)** (#275)
  new `predecessor-gate.sh` backstop that keeps a sequential sub-issue from
  being claimed while its predecessor is still open. Migration: none.
  sequential decompositions now produce ordered sub-issues instead of
  stacked PRs. Each sub-issue is a plain single-PR run against the base branch and
  carries its own scope contract; ordering rides Predecessor:/Successor: trailers,
  with successors held out of the queue until the operator promotes them at merge.
  Migration: none — the stacked execution path still exists and is removed
  separately.
- **feat(dev-pipeline): record the session-resume pause span at statectl's write seam (#279)** (#279)
  a dev-pipeline run resumed by a fresh session now records its idle gap
  automatically at every stage, not just at the Stage-8 crash-recovery entry, so
  effective (compute) time in stage-times.sh and perf-retro stops counting the
  time a dead session was not running. The `statectl pause-add` subcommand is
  removed — nothing needs to call it.
  Migration: none. State files written before this change have no
  lastWriteSessionId; the first write stamps it and records no span.
- **refactor(dev-pipeline,review-toolkit): delete the stacked-PR machinery — execution path + state/scope contracts (#282)** (#282)
  the stacked-PR execution path is removed from the dev-pipeline
  skill. Runs branch from and target the configured baseBranch only; sequential
  decompositions are ordered sub-issues. tools/max-pushed-slice.sh and
  tools/start-slice.sh are deleted.
  Migration: none — intake stopped emitting the stacked verdict in the prior
  release, so no live run reaches the deleted path.
  the stacked AC-partition state and every slice-scoped grading path
  are removed. `decomposition`, `currentSlice`, `sliceBranch`,
  `priorSliceBranch` and `prBase` no longer exist; `statectl slice-set` and
  `slice-partition-set` are gone; plan-lint and the Stage-8 scope gate grade
  against the full AC snapshot, which for a sub-issue is already its own scope
  contract. `worktreeBase` is retained and re-documented as the be-fe-pair
  flat mirror.
  Migration: none — no live run wrote the removed fields.
- **refactor(dev-pipeline)!: retire the plan-pattern slice token — configVersion 1 to 2 (#285)** (#285)
  the planFilePattern {slice} token is retired and configVersion moves
  to 2. Pattern substitution now strips unknown tokens defensively, so an
  unmigrated override degrades to a valid plan path rather than embedding a
  literal token.
  Migration: set "configVersion": 2; if you override stageParams.planFilePattern,
  delete {slice} from it. See docs/migrations/v1-to-v2.md part 2.
  **BREAKING:** stageParams.planFilePattern no longer accepts the {slice} token and configVersion is now 2. Configs at configVersion 1 are rejected with a pointer to docs/migrations/v1-to-v2.md. Consumers who override planFilePattern delete the token; everyone else sets configVersion to 2 and is done.

### `intake-toolkit` 2.1.0 → 2.2.0

- **refactor(review-toolkit): centralize cross-agent boilerplate into reviewer-baseline (slice 1 of 3 for #167) (#254)** (#254)
  reviewer agents now inherit the extension-file contract and review-process
  boilerplate from the auto-loaded reviewer-baseline skill instead of restating it; the
  sub-agent trust model is now canonical in review-lead.
  Migration: none.
  reviewer agents no longer restate the shared scope and output-format
  boilerplate; both now come from the auto-loaded reviewer-baseline skill.
  Migration: none.
- **feat(dev-pipeline): enum-validate the whole Decision Ledger provenance cell at plan-lint Check 4 (#239) (#274)** (#274)
  `plan-lint.sh` Check 4 now enum-validates the entire Decision Ledger
  provenance cell, not just the human-attributed subset. A plan whose provenance
  cell carries `assumed`, free prose, or a legal value with a trailing annotation
  (`codebase-derived (discovered at Stage 5)`) now fails the Stage-4 hard gate, as
  does a ledger row whose column count is outside the canonical
  `ID | Decision | Resolution | Provenance` schema.
  Migration: author each provenance cell as the bare enum value and move any
  annotation into the Resolution cell; keep the ledger table in the canonical
  column order. Committed plans are never re-linted, so no historical plan needs
  changing.
- **feat(intake-toolkit,dev-pipeline): sequential sub-issues verdict + predecessor gate (PR 1 of 3 for #262) (#275)** (#275)
  new `predecessor-gate.sh` backstop that keeps a sequential sub-issue from
  being claimed while its predecessor is still open. Migration: none.
  sequential decompositions now produce ordered sub-issues instead of
  stacked PRs. Each sub-issue is a plain single-PR run against the base branch and
  carries its own scope contract; ordering rides Predecessor:/Successor: trailers,
  with successors held out of the queue until the operator promotes them at merge.
  Migration: none — the stacked execution path still exists and is removed
  separately.
- **refactor(intake-toolkit): single-home the jira delta and trim rationale prose (slice 3 of 3 for #167) (#280)** (#280)
  intake-orchestrator's jira delta, Step 0.5 rationale, dispatch mandate
  and threshold examples are de-duplicated — every rule keeps a home, and the
  jira delta is now stated once with short pointer tags at its former restatement
  sites. Migration: none.

### `review-toolkit` 2.4.0 → 3.0.0

- **feat(review-toolkit): bring plan-reviewer under the emit-deadline lint (#249)** (#249)
  plan-reviewer now carries an emit deadline at turn 10 of 15 and is
  covered by check-emit-deadline.sh, which grew a DEADLINE_AT_DEFAULT enrollment
  list so a named agent at the default turn cap can be held to the deadline
  contract. Agents above the default cap are unaffected.
  Migration: none.
- **feat: accept `fable` as an override-only model tier; close the unknown-token hole in check-model-tiers (#252)** (#252)
  reviewers.modelOverrides accepts `fable` as an override-only model tier
  (subscription-gated; shipped defaults unchanged; an inaccessible tier surfaces as a
  dead reviewer and the gate fails closed). check-model-tiers.sh now errors
  (UNKNOWN-MODEL) on unrecognized model tokens in shipped dispatch tables and inline
  literals instead of silently skipping them.
  Migration: none.
- **refactor(review-toolkit): centralize cross-agent boilerplate into reviewer-baseline (slice 1 of 3 for #167) (#254)** (#254)
  reviewer agents now inherit the extension-file contract and review-process
  boilerplate from the auto-loaded reviewer-baseline skill instead of restating it; the
  sub-agent trust model is now canonical in review-lead.
  Migration: none.
  reviewer agents no longer restate the shared scope and output-format
  boilerplate; both now come from the auto-loaded reviewer-baseline skill.
  Migration: none.
- **refactor(dev-pipeline,review-toolkit): delete the stacked-PR machinery — execution path + state/scope contracts (#282)** (#282)
  the stacked-PR execution path is removed from the dev-pipeline
  skill. Runs branch from and target the configured baseBranch only; sequential
  decompositions are ordered sub-issues. tools/max-pushed-slice.sh and
  tools/start-slice.sh are deleted.
  Migration: none — intake stopped emitting the stacked verdict in the prior
  release, so no live run reaches the deleted path.
  the stacked AC-partition state and every slice-scoped grading path
  are removed. `decomposition`, `currentSlice`, `sliceBranch`,
  `priorSliceBranch` and `prBase` no longer exist; `statectl slice-set` and
  `slice-partition-set` are gone; plan-lint and the Stage-8 scope gate grade
  against the full AC snapshot, which for a sub-issue is already its own scope
  contract. `worktreeBase` is retained and re-documented as the be-fe-pair
  flat mirror.
  Migration: none — no live run wrote the removed fields.
- **refactor(dev-pipeline)!: retire the plan-pattern slice token — configVersion 1 to 2 (#285)** (#285)
  the planFilePattern {slice} token is retired and configVersion moves
  to 2. Pattern substitution now strips unknown tokens defensively, so an
  unmigrated override degrades to a valid plan path rather than embedding a
  literal token.
  Migration: set "configVersion": 2; if you override stageParams.planFilePattern,
  delete {slice} from it. See docs/migrations/v1-to-v2.md part 2.
  **BREAKING:** stageParams.planFilePattern no longer accepts the {slice} token and configVersion is now 2. Configs at configVersion 1 are rejected with a pointer to docs/migrations/v1-to-v2.md. Consumers who override planFilePattern delete the token; everyone else sets configVersion to 2 and is done.

### `second-shift` 1.7.0 → 2.0.0

- **refactor(dev-pipeline)!: retire the plan-pattern slice token — configVersion 1 to 2 (#285)** (#285)
  the planFilePattern {slice} token is retired and configVersion moves
  to 2. Pattern substitution now strips unknown tokens defensively, so an
  unmigrated override degrades to a valid plan path rather than embedding a
  literal token.
  Migration: set "configVersion": 2; if you override stageParams.planFilePattern,
  delete {slice} from it. See docs/migrations/v1-to-v2.md part 2.
  **BREAKING:** stageParams.planFilePattern no longer accepts the {slice} token and configVersion is now 2. Configs at configVersion 1 are rejected with a pointer to docs/migrations/v1-to-v2.md. Consumers who override planFilePattern delete the token; everyone else sets configVersion to 2 and is done.

## v2.11.0

### `audit-toolkit` 2.0.0 → 2.0.1

- **test(dev-pipeline): prune the mirror-harness/prose class, add the Workflow runtime shim, fix CI reachability (PR 1 of 5 for #213) (#220)** (#220)
  the audit-toolkit smoke suite and the design-toolkit lib test suites
  now execute in CI; both were shipped but unreachable by the discovery glob.
  Migration: none.
  fixed the dev-pipeline design-sync gate path, which raised
  ReferenceError on every reviewer dispatch and could never have run.
  Migration: none.
  reviewer agents flag mirror-harness selftests and no longer sanction
  behavioral greps on Workflow .mjs seams, which are now executable via the
  runtime shim. Migration: none.

### `design-toolkit` 2.1.2 → 2.2.0

- **test(dev-pipeline): prune the mirror-harness/prose class, add the Workflow runtime shim, fix CI reachability (PR 1 of 5 for #213) (#220)** (#220)
  the audit-toolkit smoke suite and the design-toolkit lib test suites
  now execute in CI; both were shipped but unreachable by the discovery glob.
  Migration: none.
  fixed the dev-pipeline design-sync gate path, which raised
  ReferenceError on every reviewer dispatch and could never have run.
  Migration: none.
  reviewer agents flag mirror-harness selftests and no longer sanction
  behavioral greps on Workflow .mjs seams, which are now executable via the
  runtime shim. Migration: none.
- **feat(intake-toolkit): ticket-sourced provenance for operator decisions in comments (#152)** (#152)
  Decision Ledger provenance gains a fifth value, ticket-sourced,
  for decisions the operator resolved in a ticket comment and the run
  adopted. Its Resolution cell must cite the comment URL or ledger-lint
  fails the plan. Autonomous runs may now originate this value, unlike
  user-answered / user-delegated.
  Migration: none — existing four-value ledgers are unaffected.

### `dev-pipeline` 2.8.0 → 2.9.0

- **test(dev-pipeline): verdict-path liveness harness + CI holes + prose-presence prune (PR 1 of 2 for #205) (#208)** (#208)
  dev-pipeline selftests now assert composed verdict-path liveness
  (no-split, sub-issues, failure-path, stacked-prs) rather than only per-tool
  contracts, and the two previously CI-invisible workflows .mjs selftests run in
  CI. Migration: none.
- **test(dev-pipeline): contract-lockstep manifest + containment policy (PR 2 of 2 for #205) (#209)** (#209)
  dev-pipeline selftests now assert composed verdict-path liveness
  (no-split, sub-issues, failure-path, stacked-prs) rather than only per-tool
  contracts, and the two previously CI-invisible workflows .mjs selftests run in
  CI. Migration: none.
  contract pairs that were previously kept in sync by prose alone (the
  Decision-Ledger provenance enum, the AC-ID fallback rule, the FINDINGS_SCHEMA
  triple, and the stage-7/8 dual-target mirrors) are now mechanically enforced in
  CI. Migration: none.
- **test(dev-pipeline): prune the mirror-harness/prose class, add the Workflow runtime shim, fix CI reachability (PR 1 of 5 for #213) (#220)** (#220)
  the audit-toolkit smoke suite and the design-toolkit lib test suites
  now execute in CI; both were shipped but unreachable by the discovery glob.
  Migration: none.
  fixed the dev-pipeline design-sync gate path, which raised
  ReferenceError on every reviewer dispatch and could never have run.
  Migration: none.
  reviewer agents flag mirror-harness selftests and no longer sanction
  behavioral greps on Workflow .mjs seams, which are now executable via the
  runtime shim. Migration: none.
- **feat(intake-toolkit): ticket-sourced provenance for operator decisions in comments (#152)** (#152)
  Decision Ledger provenance gains a fifth value, ticket-sourced,
  for decisions the operator resolved in a ticket comment and the run
  adopted. Its Resolution cell must cite the comment URL or ledger-lint
  fails the plan. Autonomous runs may now originate this value, unlike
  user-answered / user-delegated.
  Migration: none — existing four-value ledgers are unaffected.
- **docs(dev-pipeline): name in-progress merge/rebase in the non-base-branch posture (#223)** (#223)
  the non-base-branch posture now places an in-progress merge or rebase
  (conflicts and all) in the dirty-working-tree WARN-and-proceed predicate, and states
  that merge and index state is per-worktree so `worktree add` neither reads nor
  disturbs it. Such a state is never a stop.
  Migration: none.
- **test: cover the dark enforcing gates — version-bump gate, exitplan ledger hook, mutation-gate parser, pipeline-doctor (PR 2 of 5 for #213) (#224)** (#224)
- **fix(dev-pipeline): plan-lint Check 6 tolerates formatter-owned byte differences (#226)** (#226)
  plan-lint Check 6 no longer fails Decision Ledger hydration on
  formatting-only differences between the backing ledger and the plan --
  whitespace runs and paired markdown emphasis delimiters are normalized
  before comparison, while any wording change still fails the gate.
  Migration: none.
- **feat(dev-pipeline): gate Stage-6 completion on a verifyctl attestation (#231)** (#231)
  Stage 6 of the dev-pipeline now refuses to complete unless
  verifyctl.sh actually ran for the current run, proven by its runId-scoped
  sidecar (per-target on a be-fe-pair run). A hand-composed verifySummary no
  longer closes the stage. Migration: none — any run that invokes verifyctl as
  the stage already mandates satisfies the gate; --force remains the
  crash-recovery escape for state files predating the sidecar convention.
- **test(dev-pipeline): extend scenario-liveness reach — circuit breaker, exhausted-review terminal, be-fe-pair, boundary header (PR 3 of 5 for #213) (#236)** (#236)
  the stacked-PR starting-slice precedence rule moves out of the
  Stage-1 stage doc into tools/start-slice.sh, which the doc now invokes; the
  rule is unchanged, including doing no remote derivation when a persisted
  currentSlice wins. Migration: none.
- **feat(dev-pipeline): perf-retro — cross-run execution-latency retrospective skill (#233)** (#233)
  new skill /dev-pipeline:perf-retro — a cross-run performance
  retrospective that profiles per-stage execution latency across recorded runs
  and proposes optimizations, each required to name an existing regression guard
  so speed is never bought by weakening a gate.
  Migration: none.
- **fix(dev-pipeline): key the implementation_resilience PASS gate on charged evidence (#235)** (#235)
  mark-completed now refuses `implementation_resilience: PASS` on any
  run that charged no TEST_FAILURE, not just on inert-lane runs — a green suite
  run exercised the resilience breaker no more than an inert one did, and scores
  N/A. The refusal message names the missing evidence instead of the lane, and
  `--force` still bypasses for crash recovery.
  Migration: none.
- **feat(dev-pipeline): order the Stage-8 review-lead load before its synthesis receipt (#234)** (#234)
  the Stage-8 skill-load gate now enforces ordering, not just presence
  — the review-lead load must be recorded before the synthesis comment's receipt
  is written, so loading the skill afterwards no longer satisfies it. The
  refusal message asks for a re-synthesis rather than a re-ordering.
  Migration: none.
  pipeline-retro's mandated-loads audit item now names what the new
  Stage-8 ordering gate enforces vs what still needs manual comparison — a
  review-lead load that post-dates the published synthesis is still a deviation
  even though its receipt was accepted.
  Migration: none.
- **test(dev-pipeline): E2E null-model full-run replay — gh shim, verdict-payload fixtures, crash-recovery resume (PR 4 of 5 for #213) (#238)** (#238)

### `intake-toolkit` 2.0.2 → 2.1.0

- **test(dev-pipeline): contract-lockstep manifest + containment policy (PR 2 of 2 for #205) (#209)** (#209)
  dev-pipeline selftests now assert composed verdict-path liveness
  (no-split, sub-issues, failure-path, stacked-prs) rather than only per-tool
  contracts, and the two previously CI-invisible workflows .mjs selftests run in
  CI. Migration: none.
  contract pairs that were previously kept in sync by prose alone (the
  Decision-Ledger provenance enum, the AC-ID fallback rule, the FINDINGS_SCHEMA
  triple, and the stage-7/8 dual-target mirrors) are now mechanically enforced in
  CI. Migration: none.
- **feat(intake-toolkit): ticket-sourced provenance for operator decisions in comments (#152)** (#152)
  Decision Ledger provenance gains a fifth value, ticket-sourced,
  for decisions the operator resolved in a ticket comment and the run
  adopted. Its Resolution cell must cite the comment URL or ledger-lint
  fails the plan. Autonomous runs may now originate this value, unlike
  user-answered / user-delegated.
  Migration: none — existing four-value ledgers are unaffected.
- **test: cover the dark enforcing gates — version-bump gate, exitplan ledger hook, mutation-gate parser, pipeline-doctor (PR 2 of 5 for #213) (#224)** (#224)

### `review-toolkit` 2.3.5 → 2.4.0

- **test(dev-pipeline): contract-lockstep manifest + containment policy (PR 2 of 2 for #205) (#209)** (#209)
  dev-pipeline selftests now assert composed verdict-path liveness
  (no-split, sub-issues, failure-path, stacked-prs) rather than only per-tool
  contracts, and the two previously CI-invisible workflows .mjs selftests run in
  CI. Migration: none.
  contract pairs that were previously kept in sync by prose alone (the
  Decision-Ledger provenance enum, the AC-ID fallback rule, the FINDINGS_SCHEMA
  triple, and the stage-7/8 dual-target mirrors) are now mechanically enforced in
  CI. Migration: none.
- **test(dev-pipeline): prune the mirror-harness/prose class, add the Workflow runtime shim, fix CI reachability (PR 1 of 5 for #213) (#220)** (#220)
  the audit-toolkit smoke suite and the design-toolkit lib test suites
  now execute in CI; both were shipped but unreachable by the discovery glob.
  Migration: none.
  fixed the dev-pipeline design-sync gate path, which raised
  ReferenceError on every reviewer dispatch and could never have run.
  Migration: none.
  reviewer agents flag mirror-harness selftests and no longer sanction
  behavioral greps on Workflow .mjs seams, which are now executable via the
  runtime shim. Migration: none.
- **feat(intake-toolkit): ticket-sourced provenance for operator decisions in comments (#152)** (#152)
  Decision Ledger provenance gains a fifth value, ticket-sourced,
  for decisions the operator resolved in a ticket comment and the run
  adopted. Its Resolution cell must cite the comment URL or ledger-lint
  fails the plan. Autonomous runs may now originate this value, unlike
  user-answered / user-delegated.
  Migration: none — existing four-value ledgers are unaffected.

### `second-shift` 1.6.2 → 1.7.0

- **feat(dev-pipeline): perf-retro — cross-run execution-latency retrospective skill (#233)** (#233)
  new skill /dev-pipeline:perf-retro — a cross-run performance
  retrospective that profiles per-stage execution latency across recorded runs
  and proposes optimizations, each required to name an existing regression guard
  so speed is never bought by weakening a gate.
  Migration: none.

## v2.10.0

### `dev-pipeline` 2.7.1 → 2.8.0

- **fix: namespace-agnostic Atlassian MCP at intake/Stage-1 fetch sites (#198)** (#198)
  intake-toolkit jira-fetch prose (intake-orchestrator / intake /
  intake-interviewer) references all three Atlassian MCP namespaces and the
  ToolSearch discovery step, not just mcp__atlassian__*.
  Migration: none.
  dev-pipeline Stage-1 / tracker-adapter fetch prose references all three
  Atlassian MCP namespaces + ToolSearch discovery, not just mcp__atlassian__*; a new
  scripts/check-intake-tracker-namespaces.sh guards the whole intake/Stage-1 surface
  against regressing to a single hardcoded prefix.
  Migration: none.
- **fix(dev-pipeline): cost block never leaves a bare null; uniform prs value shape (#201)** (#201)
  Stage-9 cost block no longer skips silently — a no-PRs run records
  costBlockApplied "skipped-no-prs" and an unresolvable state file fails loud
  (exit 2, never bare null); the sub-step is anchored at the control repo so
  cross-repo runs resolve the right state. statectl pr-add records a uniform
  { url, branch, repo } value across single-repo and be-fe-pair runs.
  Migration: none — readers key off .url; legacy url-only entries stay readable.
- **fix(dev-pipeline): verifyctl keys the command table on a single-target .targetRepos (#203)** (#203)
  a bare `verifyctl run` (no --repo) on a single-target be-fe-pair run now
  derives the command table from that one target repo instead of the path="." host, so
  Stage 8's re-verify and the Stage 6 safety-net stop running the host's commands against
  the target's flat-mirror worktree (a false TYPE_ERROR, an unrequested format mutation,
  and lost verify accounting). Absent / empty / >1-entry .targetRepos is unchanged;
  base/worktree/sidecar/budget resolution is untouched.
  Migration: none.
- **fix(dev-pipeline): mark-completed refuses a generous implementation_resilience PASS on an inert-lane run (#202)** (#202)
  mark-completed now refuses a Post-Run Eval scoring
  implementation_resilience: PASS on an inert-lane run (no test lane ran, no
  TEST_FAILURE charged) and requires N/A, closing a self-score inflation hole;
  suite-lane runs are unaffected. Migration: none.
- **feat(dev-pipeline): persist the Stage-9 run report before narrating it (#150)** (#150)
  the Stage-9 run report is now persisted to
  .claude/pipeline-state/{issue}-report.md before the pipeline narrates it, so
  an API disconnect during the final response no longer destroys the record of
  a successful run. mark-completed refuses the terminal write when the report
  is missing.
  Migration: none.
- **fix(dev-pipeline): slice-scope the gates that dead-ended every stacked-prs run (#206)** (#206)
  stacked-prs runs persist the intake AC->slice partition into
  state (decomposition.slices[].acIds) so downstream gates can scope by
  slice. Migration: none (field is additive; absent = full-ticket behavior).

### `intake-toolkit` 2.0.1 → 2.0.2

- **fix: namespace-agnostic Atlassian MCP at intake/Stage-1 fetch sites (#198)** (#198)
  intake-toolkit jira-fetch prose (intake-orchestrator / intake /
  intake-interviewer) references all three Atlassian MCP namespaces and the
  ToolSearch discovery step, not just mcp__atlassian__*.
  Migration: none.
  dev-pipeline Stage-1 / tracker-adapter fetch prose references all three
  Atlassian MCP namespaces + ToolSearch discovery, not just mcp__atlassian__*; a new
  scripts/check-intake-tracker-namespaces.sh guards the whole intake/Stage-1 surface
  against regressing to a single hardcoded prefix.
  Migration: none.
- **fix(dev-pipeline): slice-scope the gates that dead-ended every stacked-prs run (#206)** (#206)
  stacked-prs runs persist the intake AC->slice partition into
  state (decomposition.slices[].acIds) so downstream gates can scope by
  slice. Migration: none (field is additive; absent = full-ticket behavior).

### `review-toolkit` 2.3.4 → 2.3.5

- **fix(dev-pipeline): slice-scope the gates that dead-ended every stacked-prs run (#206)** (#206)
  stacked-prs runs persist the intake AC->slice partition into
  state (decomposition.slices[].acIds) so downstream gates can scope by
  slice. Migration: none (field is additive; absent = full-ticket behavior).

## v2.9.2

### `second-shift` 1.6.1 → 1.6.2

- **fix(second-shift): scope local-dev-refresh to the second-shift marketplace (#196)** (#196)
  /second-shift:local-dev-refresh now refreshes only the
  second-shift marketplace and the plugins installed from it, instead of
  every marketplace on the machine. Use `claude plugin update <id>@<mkt>`
  for other marketplaces.
  Migration: none.

## v2.9.1

### `dev-pipeline` 2.7.0 → 2.7.1

- **fix(review-toolkit): scope-completeness-reviewer namespace-agnostic Atlassian MCP (#189)** (#189)
  scope-completeness-reviewer now discovers the Atlassian MCP under any
  of its three registration namespaces (top-level, plugin-bundled, or claude.ai
  Rovo) instead of a single hardcoded prefix, so the Scope Completeness Gate is no
  longer unsatisfiable for plugin/Rovo-registered JIRA consumers.
  Migration: none.

### `review-toolkit` 2.3.3 → 2.3.4

- **fix(review-toolkit): scope-completeness-reviewer namespace-agnostic Atlassian MCP (#189)** (#189)
  scope-completeness-reviewer now discovers the Atlassian MCP under any
  of its three registration namespaces (top-level, plugin-bundled, or claude.ai
  Rovo) instead of a single hardcoded prefix, so the Scope Completeness Gate is no
  longer unsatisfiable for plugin/Rovo-registered JIRA consumers.
  Migration: none.

## v2.9.0

### `dev-pipeline` 2.6.4 → 2.7.0

- **feat(dev-pipeline): plan-lint Check 6 hard-verifies pre-flight ledger hydration (#193)** (#193)
  plan-lint now hard-verifies that a pre-flight /plan-interview ledger's
  decisions were actually hydrated into the plan verbatim — a run that ignores or
  drifts from an existing {issue}-ledger.md now fails the Stage-4 plan gate instead
  of passing silently. Runs with no backing ledger are unaffected.
  Migration: none.
- **fix(dev-pipeline): pre-flight abort recovery is a hard handoff (#192)** (#192)
  dev-pipeline now documents that recovery from a pre-flight
  abort is a hard handoff — re-run /dev-pipeline:run from the top rather
  than continuing in-place, so early setup steps (RUN_ID, claim, Stage-2
  session record) are not silently skipped.
  Migration: none.

## v2.8.4

### `design-toolkit` 2.1.1 → 2.1.2

- **refactor(dev-pipeline): run-surface prose debloat — dedup, ceremony cuts, audit defect fixes (#172)** (#172)
  the dev-pipeline run-surface instruction layer is ~1.9k words slimmer —
  duplicated contracts collapsed to a single canonical site, the inert-lane rationale
  relocated into tools/is-inert-diff.sh (guarded by its selftest's 28-case golden-master
  parity check), and narrative issue-number references dropped from operational prose.
  Also corrects three documentation defects: stale stage references in hooks.md, a
  duplicated sentence in stages/2-worktree.md, and an off-by-one step citation in
  second-shift/onboard. Migration: none.

### `dev-pipeline` 2.6.3 → 2.6.4

- **fix(dev-pipeline): plan-lint mechanically enforces [NEW] grounding tags (#181)** (#181)
  dev-pipeline plan-lint now fails a plan that creates files or
  helpers without the literal [NEW] grounding tags (eval criterion 2 is
  grep-scored, so untagged plans scored FAIL at retro time despite passing
  the Stage-4 gate). Migration: none for existing merged plans; new plans
  must tag planned creations with [NEW].
- **fix(dev-pipeline): genericize the Stage-3/5 prose contracts off the birth stack (#154)** (#154)
  the Stage-3/5 prompt contracts and doc-update surfaces no longer name
  the birth stack as normative — .project/, Drizzle, *.spec.ts, and apps/api
  literals are config-resolved or labeled illustrative, and dead unit-testing
  skill references are repointed to review-toolkit:mutation-review.
  Migration: none.
- **fix(review-toolkit): exhaustive reviewers need an emit deadline, not a bigger maxTurns cap (#184)** (#184)
  scope-completeness and mutation reviewers now emit their result
  incrementally and write by a turn-numbered deadline, so a large diff yields a
  partial verdict instead of a dark reviewer. Dark-reviewer errors now distinguish a
  turn-cap death from a malformed result. Migration: none.
  new check-emit-deadline.sh gate - an agent whose maxTurns exceeds the
  default must declare a turn-numbered emit deadline below it, and the cap cited in
  the agent doc must match frontmatter. Migration: none; the shipped panel already
  complies.
- **refactor(dev-pipeline): run-surface prose debloat — dedup, ceremony cuts, audit defect fixes (#172)** (#172)
  the dev-pipeline run-surface instruction layer is ~1.9k words slimmer —
  duplicated contracts collapsed to a single canonical site, the inert-lane rationale
  relocated into tools/is-inert-diff.sh (guarded by its selftest's 28-case golden-master
  parity check), and narrative issue-number references dropped from operational prose.
  Also corrects three documentation defects: stale stage references in hooks.md, a
  duplicated sentence in stages/2-worktree.md, and an off-by-one step citation in
  second-shift/onboard. Migration: none.

### `review-toolkit` 2.3.2 → 2.3.3

- **fix(dev-pipeline): genericize the Stage-3/5 prose contracts off the birth stack (#154)** (#154)
  the Stage-3/5 prompt contracts and doc-update surfaces no longer name
  the birth stack as normative — .project/, Drizzle, *.spec.ts, and apps/api
  literals are config-resolved or labeled illustrative, and dead unit-testing
  skill references are repointed to review-toolkit:mutation-review.
  Migration: none.
- **fix(review-toolkit): exhaustive reviewers need an emit deadline, not a bigger maxTurns cap (#184)** (#184)
  scope-completeness and mutation reviewers now emit their result
  incrementally and write by a turn-numbered deadline, so a large diff yields a
  partial verdict instead of a dark reviewer. Dark-reviewer errors now distinguish a
  turn-cap death from a malformed result. Migration: none.
  new check-emit-deadline.sh gate - an agent whose maxTurns exceeds the
  default must declare a turn-numbered emit deadline below it, and the cap cited in
  the agent doc must match frontmatter. Migration: none; the shipped panel already
  complies.

### `second-shift` 1.6.0 → 1.6.1

- **refactor(dev-pipeline): run-surface prose debloat — dedup, ceremony cuts, audit defect fixes (#172)** (#172)
  the dev-pipeline run-surface instruction layer is ~1.9k words slimmer —
  duplicated contracts collapsed to a single canonical site, the inert-lane rationale
  relocated into tools/is-inert-diff.sh (guarded by its selftest's 28-case golden-master
  parity check), and narrative issue-number references dropped from operational prose.
  Also corrects three documentation defects: stale stage references in hooks.md, a
  duplicated sentence in stages/2-worktree.md, and an off-by-one step citation in
  second-shift/onboard. Migration: none.

## v2.8.3

### `dev-pipeline` 2.6.2 → 2.6.3

- **fix(review-toolkit): raise exhaustive-agent turn caps out of the deterministic death zone (#179)** (#179)
  review-toolkit's scope-completeness-reviewer and
  unit-test-mutation-reviewer no longer die at their turn caps on large
  surfaces (caps raised 15/12 to 30); dev-pipeline's bounded-exploration lint
  now requires dormant nudge constants to be declared with a dormancy marker.
  Migration: none.

### `review-toolkit` 2.3.1 → 2.3.2

- **fix(review-toolkit): raise exhaustive-agent turn caps out of the deterministic death zone (#179)** (#179)
  review-toolkit's scope-completeness-reviewer and
  unit-test-mutation-reviewer no longer die at their turn caps on large
  surfaces (caps raised 15/12 to 30); dev-pipeline's bounded-exploration lint
  now requires dormant nudge constants to be declared with a dormancy marker.
  Migration: none.

## v2.8.2

### `dev-pipeline` 2.6.1 → 2.6.2

- **fix: cost-block stage labels, resumed-session cost attribution, and a commit-blocking model-tier false positive (#177)** (#177)
  Pipeline cost blocks now label stages correctly (Implement was reported as "Plan", Verify as "Implementation", Doc Update as "Verify") and include the cost of a resumed session, which was previously dropped entirely.
  Migration: none for new runs. Cost blocks on already-open PRs keep the old labels and totals until regenerated — delete the block from the PR body and re-run pipeline-cost-block.sh <issue>.
  check-model-tiers no longer reports false drift for a workflow dispatch that re-states its model inline (e.g. structured-emitter dispatched model: 'haiku' from a file whose scalar default is sonnet or opus). As a PreToolUse hook, that false positive denied every commit in an affected repo.

### `review-toolkit` 2.3.0 → 2.3.1

- **fix: cost-block stage labels, resumed-session cost attribution, and a commit-blocking model-tier false positive (#177)** (#177)
  Pipeline cost blocks now label stages correctly (Implement was reported as "Plan", Verify as "Implementation", Doc Update as "Verify") and include the cost of a resumed session, which was previously dropped entirely.
  Migration: none for new runs. Cost blocks on already-open PRs keep the old labels and totals until regenerated — delete the block from the PR body and re-run pipeline-cost-block.sh <issue>.
  check-model-tiers no longer reports false drift for a workflow dispatch that re-states its model inline (e.g. structured-emitter dispatched model: 'haiku' from a file whose scalar default is sonnet or opus). As a PreToolUse hook, that false positive denied every commit in an affected repo.

## v2.8.1

### `dev-pipeline` 2.6.0 → 2.6.1

- **fix(dev-pipeline): validateShape honors string-typed array items (#174)** (#174)
  reviewers that record sub-threshold notes in suppressed[] are no
  longer declared dark — validateShape now checks the schema's declared
  items.type instead of requiring every array element to be an object.
  Migration: none.

## v2.8.0

### `dev-pipeline` 2.5.0 → 2.6.0

- **feat(dev-pipeline): eliminate the StructuredOutput stall class via explorer/emitter transport (#170)** (#170)
  schema-forced dev-pipeline dispatchers now carry a dispatch-time
  bounding nudge, and a new lint fails CI when one is added without a declared
  disposition. Plan-review and unit-test dispatches retry once instead of twice,
  with an escalated emit-early retry prompt.
  Migration: none.
  none.
  none.
  none.
  Stage 4/5 reviewer dispatches no longer force a structured-output
  call on the exploring agent — reviewers emit a parsed text contract, with a
  tool-less transcription agent as the schema fallback. Eliminates the
  StructuredOutput stall class on those stages (measured 7/8 -> 0/8 on the
  worst-case plan at a third of the token cost). Migration: none.
  all schema-forced reviewer/produce dispatches across the six
  workflow dispatchers now use the schema-free explorer text contract with a
  tool-less transcription fallback; reviewer-visible envelopes are unchanged.
  Migration: none.
  the bounded-exploration lint now fails any schema-carrying dispatch
  in production workflow files that is not the tool-less emitter or a declared
  validator reference — reintroducing a schema onto an exploring agent is a CI
  failure, not a style choice. Migration: none.
  none.
  none.
  none.

### `review-toolkit` 2.2.1 → 2.3.0

- **feat(dev-pipeline): eliminate the StructuredOutput stall class via explorer/emitter transport (#170)** (#170)
  schema-forced dev-pipeline dispatchers now carry a dispatch-time
  bounding nudge, and a new lint fails CI when one is added without a declared
  disposition. Plan-review and unit-test dispatches retry once instead of twice,
  with an escalated emit-early retry prompt.
  Migration: none.
  none.
  none.
  none.
  Stage 4/5 reviewer dispatches no longer force a structured-output
  call on the exploring agent — reviewers emit a parsed text contract, with a
  tool-less transcription agent as the schema fallback. Eliminates the
  StructuredOutput stall class on those stages (measured 7/8 -> 0/8 on the
  worst-case plan at a third of the token cost). Migration: none.
  all schema-forced reviewer/produce dispatches across the six
  workflow dispatchers now use the schema-free explorer text contract with a
  tool-less transcription fallback; reviewer-visible envelopes are unchanged.
  Migration: none.
  the bounded-exploration lint now fails any schema-carrying dispatch
  in production workflow files that is not the tool-less emitter or a declared
  validator reference — reintroducing a schema onto an exploring agent is a CI
  failure, not a style choice. Migration: none.
  none.
  none.
  none.

## v2.7.0

### `dev-pipeline` 2.4.0 → 2.5.0

- **fix(dev-pipeline): prose-budget distinguishes no-instruction-layer from vacuous coverage (#151)** (#151)
  prose-budget.sh now reports a distinct failure when its instruction-layer
  roots exist but match no files, and reports n/a (passing) when a repo has no local
  instruction layer at all — previously both cases silently exited 0. Baselines are now
  per-repo at .claude/prose-budget.baseline.tsv.
  Migration: run 'prose-budget.sh --update-baseline' once per repo to snapshot a local
  baseline; until then files report NEW, which is a warning and not a failure.
- **fix(dev-pipeline): reviewer diff ranges resolve the merge-base (#130) (#155)** (#155)
  reviewer prompts now describe a three-dot diff range, so a review branch
  is never reported as deleting commits that only exist on its base branch.
  Migration: none.
  reviewer agents and the review-lead / mutation-review skills now specify
  a three-dot diff range, so reviewers see only the branch's own changes.
  Migration: none.
- **fix(dev-pipeline): mandated skill loads are recorded completion evidence (#158)** (#158)
  Stage 1 and Stage 8 completion now require the mandated skill load
  (intake-toolkit:intake-orchestrator / review-toolkit:review-lead) to be
  recorded via the new statectl skill-load-add subcommand; the interactive
  inline-approved intake carve-out and the be-fe-pair cross-boundary/skip
  paths remain exempt, --force bypasses for crash-recovery. pipeline-retro now
  diffs skillsLoaded[] against the session audit ledger. Migration: runs
  started before this version resume with --force at the stage-1/8 boundary.
- **fix(dev-pipeline): scope-compliance eval credits deviations[]-disclosed edits (#161)** (#161)
  scope-compliance eval criterion now treats a Stage-6 edit
  disclosed in deviations[] before commit as in-scope (the auto-mode analog
  of user approval); silent unplanned edits still fail. Migration: none.
- **fix(dev-pipeline): mandated stage comments gate completion via recorded receipts (#162)** (#162)
  stages that mandate an issue comment (1: claimed+intake, 3: plan,
  7: doc-update, 8: code-review when a primary round ran, 9: pr) cannot
  complete without the posted comment's URL recorded via the new statectl
  comment-add subcommand, so a dropped backgrounded post surfaces at the stage
  boundary instead of vanishing; read-only trackers (tracker.writes: false)
  are exempt; Stage 8 additionally files its consolidated report as a real PR
  review on every terminating path. Migration: pre-existing runs resume with
  --force at the gated boundaries.
- **fix(dev-pipeline): plan-lint gates Decision Ledger provenance (#163)** (#163)
  dev-pipeline Stage-4 plan-lint now hard-fails a plan whose
  Decision Ledger asserts a human decision (user-answered/user-delegated)
  without a pre-flight {issue}-ledger.md backing it — mechanizing the
  pipeline-retro provenance contract into the mechanical gate. An
  autonomous run must use codebase-derived/deferred provenance only.
  Migration: none.
  none.
  none.
- **feat(dev-pipeline): statectl reclaim — detect and release stale orphaned claims (#164)** (#164)
  new statectl reclaim subcommand detects a run stranded in_progress
  by an infra drop (age-based staleness, read-only verdict naming the
  resumable stage) and --release quarantines the state file so the queue can
  re-pick the issue; pipeline-doctor lists stale claims with the exact
  remediation commands; failed/completed runs are never reclaimable.
  Migration: none.

### `review-toolkit` 2.2.0 → 2.2.1

- **fix(dev-pipeline): reviewer diff ranges resolve the merge-base (#130) (#155)** (#155)
  reviewer prompts now describe a three-dot diff range, so a review branch
  is never reported as deleting commits that only exist on its base branch.
  Migration: none.
  reviewer agents and the review-lead / mutation-review skills now specify
  a three-dot diff range, so reviewers see only the branch's own changes.
  Migration: none.

## v2.6.0

### `dev-pipeline` 2.3.0 → 2.4.0

- **feat(dev-pipeline): stage-8 a11y/design trigger reads stageParams.webComponentGlobs (#132)** (#132)
  the Stage-8 accessibility and design-fidelity reviewers now trigger on the
  globs in stageParams.webComponentGlobs instead of a hardcoded apps/web React path,
  so non-React or non-apps/web frontends get that reviewer class. An unmatched surface
  is now reported instead of silently skipped.
  Migration: none — the key defaults to the previous literal.
- **fix(dev-pipeline): plan-lint trims AC cells without xargs quote semantics (#135)** (#135)
  plan-lint no longer aborts with "xargs: unterminated quote" when an
  acceptance-criteria traceability cell contains an apostrophe, so a plan naming
  a test like coverage-can't-fail clears the Stage-4 plan-structure gate instead
  of hard-failing it.
  Migration: none.
  none.
- **feat(second-shift): flag the false-green all-null command table and document setup lanes (#137)** (#137)
  preflight now warns and withholds its "pipeline-ready" verdict when a
  repo has no verifying lane configured, instead of reporting green while
  verifying nothing. Set commands.<id>.allowUnverified=true to declare a
  deliberate zero-lane opt-out and restore the green verdict.
  Migration: none.
  onboarding now flags an all-null command table instead of presenting it
  as finished, and documents that a fresh pipeline worktree needs a
  commands.<id>.lanes[] setup step before dependency-requiring verify lanes can run.
  Migration: none.
  none.
  the config JSON schema now documents commands.<id>.allowUnverified,
  so editors stop flagging a valid zero-lane opt-out.
  Migration: none.
- **fix(dev-pipeline): is-inert-diff treats .known-extensions as inert (#139)** (#139)
  the dev-pipeline INERT lane now covers
  `.claude/second-shift/.known-extensions`, so a diff that only touches the
  extension allowlist no longer pays the full verify suite. A same-named file
  at any other path still selects SUITE.
  Migration: none.
- **fix(dev-pipeline): cost-block amends via plain gh when the bot is disabled (#142)** (#142)
  the Stage-9 cost block now lands on repos that do not run a GitHub
  App bot, amended under operator identity instead of being skipped. A missing
  gh CLI now records skipped-no-gh-cli rather than skipped-otel-error, and
  skipped-no-bot-wrapper is recorded only when a bot is actually enabled.
  Migration: none.
- **fix(dev-pipeline): per-repo fix-attempt budget is enforced and reported (#99) (#138)** (#138)
  the fix-attempt budget now actually stops a runaway verify lane on
  be-fe-pair and monorepo consumers, and per-repo verdicts report their charge
  counts instead of an empty map. Single-repo behavior is unchanged.
  Migration: none.
  none.
- **fix(dev-pipeline): anchor bot-commit.sh config resolution at the git common dir (#144)** (#144)
  pipeline commits now carry the bot identity in worktrees where the
  consumer config is gitignored, instead of silently falling back to the
  operator's git identity; the fallback that remains announces itself on
  stderr. Migration: none.
  none.
- **fix(dev-pipeline): pipeline-retro files only meaningful issues (#148)** (#148)
  pipeline-retro no longer files an issue per finding — "Record
  only" (the retro report) is the default route, and new issues require
  recurrence-or-corruption, a known fix, and no existing coverage.
  Migration: none.
- **fix(dev-pipeline): mark-completed enforces the locked eval criteria shape (#153)** (#153)
  mark-completed now refuses a self-eval whose criteria do not score
  exactly the five locked keys from eval-criteria.md with PASS|FAIL|N/A values,
  naming the offending keys; --force bypasses the shape check only
  (crash-recovery escape). Migration: none — eval files already following the
  eval-criteria.md example shape are unaffected.

### `second-shift` 1.5.0 → 1.6.0

- **feat(second-shift): flag the false-green all-null command table and document setup lanes (#137)** (#137)
  preflight now warns and withholds its "pipeline-ready" verdict when a
  repo has no verifying lane configured, instead of reporting green while
  verifying nothing. Set commands.<id>.allowUnverified=true to declare a
  deliberate zero-lane opt-out and restore the green verdict.
  Migration: none.
  onboarding now flags an all-null command table instead of presenting it
  as finished, and documents that a fresh pipeline worktree needs a
  commands.<id>.lanes[] setup step before dependency-requiring verify lanes can run.
  Migration: none.
  none.
  the config JSON schema now documents commands.<id>.allowUnverified,
  so editors stop flagging a valid zero-lane opt-out.
  Migration: none.

## v2.5.0

### `dev-pipeline` 2.2.7 → 2.3.0

- **Verified calibration claims — expiry + declarative probes (#68).** New `claims-lint.sh`: severity-downgrading
  maturity claims declared in fenced `second-shift-claims` blocks under `.claude/second-shift/**/*.md` carry a
  MANDATORY date-form `reverify-by`; an expired or malformed claim FAILs the per-run pipeline pre-flight (new
  step 0c) and onboarding `preflight.sh`. Optional declarative probe DSL (`path-exists:` / `path-absent:` /
  `pattern-absent:<ere> in <target>`) — literal find/grep args, never eval; failing probe = WARN with remediation,
  vanished probe root = `probe-broken` WARN, a passing probe reports `not-yet-contradicted` (never "verified").
  Fixture + selftest triad mirrors config-lint. Contract: `docs/extension-points.md` "Verified calibration claims".
  Migration: none — no claims fences reproduces prior behavior byte-for-byte.


- **Stage-1 intake terminal stops now write pipeline state.** The failure-shaped Stage-1 intake
  verdicts (spec-reviewer true blockers, >5 resolvable gaps, escalation) previously ended the run
  via tracker comment + label swap but wrote nothing to `.claude/pipeline-state/{issue}.json` —
  the file was left at `status: in_progress` forever, so under `tracker.type: jira`
  (`tracker.writes: false`) the run left zero durable record. Two new `failureContext.reason`
  values — `intake-spec-blocked` (blockers / gap-overflow, disambiguated by an `outcome` detail)
  and `intake-needs-human-input` (escalation, carrying the `question`) — added to the
  `valid_failure_reason` closed enum (state-schema.md table → regenerated `statectl.sh` via
  `gen-statectl-validators.sh`; drift-check byte-match). Stage-1 (`stages/1-intake.md`) now calls
  `mark-failed` after the orchestrator's tracker actions for these stops. The `SKILL.md`
  "No silent failures" contract is corrected: the three intake stops are no longer undeclared
  state-less failures; the one remaining state-less carve-out — the `sub-issues` split verdict
  (success-shaped, tracker-recorded) — is now explicitly declared, with a follow-up tracked for
  its success-shaped state termination. **Re-queue note:** an intake-stopped issue leaves
  `status: failed` locally; re-running requires the originating machine to clear its state file
  (`rm .claude/pipeline-state/{issue}.json`) — `statectl init` will not reset a `failed` file.
  The Stage-1 read-pin teardown now runs at EVERY Stage-1 exit, not only the completion path —
  intake stops never reach Stage 10, so the stop paths previously leaked the pin worktree.
  Migration: none — additive enum values + a new state write on paths that previously wrote none.


- **A mis-shaped setup lane is no longer a silent false green (#100).** `commands.<id>.lanes[]` is
  declared object-only in the schema, but `config-lint` never enforced it and `verifyctl` silently
  skipped what it could not read — so a config with `lanes: ["npm ci"]` linted clean, installed
  nothing, and still reported `status: pass`.
  - `config-lint.sh` now rejects a non-object `lanes[]` / `extraLanes[]` entry with a clean
    `must be an object {...}` violation. Previously a string/number/array entry produced **zero
    findings** (jq evaluates `+` right-to-left, and `.name?` on a non-object yields `empty`, which
    collapsed the whole check chain before the `keys` call was reached), while `null` and a
    non-object `extraLane` crashed jq with rc=5 instead of reporting.
  - `verifyctl.sh` now records an **INFRA** failure for a non-object entry in both the setup-lane
    and `extraLanes` loops, instead of leaving the command count empty and skipping the lane.
  - `preflight.sh`'s lane read is guarded with `select(type == "object")` — one malformed entry
    used to abort the whole jq stream (its error hidden by `2>/dev/null`), silently dropping
    **every** lane including well-formed ones.
  - Migration: a config using the undocumented string shorthand now **fails config-lint**. This
    surfaces an existing break rather than creating one — such a lane never executed under any
    consumer. Rewrite `["npm ci"]` as `[{"name": "install", "commands": ["npm ci"]}]`.

- Pre-flight surfaces the section gate + coverage line (cross-plugin review-toolkit resolution
  with a hermetic env override); a missing review-toolkit is a disclosed skip, not a silent pass (#67).


- **The verify verdict can no longer claim lanes that never ran (#98).** Three convergent defects
  let a run assert verification it did not perform — release-blocking for the generality claim.
  - `verifyctl.sh` lane verdicts now initialize `skipped` and are **promoted on execution** — a
    setup- or format-lane failure that short-circuits the trio leaves the un-run lanes `skipped`,
    never their old optimistic `clean`/`passed` inits.
  - `verifySummary.build` → **`setup`** (`clean|failed|skipped`): the field only ever reported the
    `lanes[]` setup outcome; the misleading name and its `"clean"` default are gone. The **config
    key** `commands.<id>.build` is retained unchanged — executing it as a real lane is #113.
  - `statectl set-stage 6 --status completed` now enforces a **content gate** on object summaries:
    at least one verifying lane (`lint`/`typeCheck`/`test`/`ext:*`) must have actually run. The
    predicate is positive over present keys (absent keys fail — `{"format":"clean"}` is refused);
    `format`/`setup` never satisfy it; a `setup:"failed"` summary gets a die naming the setup
    failure. Applied per-target in the be-fe-pair branch too. String summaries are untouched.
  - Two legitimate skips ride the existing string path: `commands.<repo-id>.allowUnverified: true`
    (zero-lane safety valve — inert when any verifying lane is configured, and never emitted over
    a recorded failure) and the when-gated `extraLanes` miss (verification configured, diff matched
    no glob — the INERT posture). `config-lint` accepts `allowUnverified` (boolean, type-checked).
  - Out of scope, tracked separately: executing `commands.<id>.build` (#113); the verdict's own
    top-level `status` staying `pass` on a zero-verification run (#115).
  - Migration: a consumer whose config has **no verifying lane** (`lint`/`typecheck`/`test`/
    `extraLanes` all null/absent) will now fail Stage-6 completion; configure a lane or set
    `commands.<repo-id>.allowUnverified: true`. Consumers reading `verifySummary.build` (none
    known in-tree) read `setup` instead.
- **feat(dev-pipeline): record intake terminal verdicts in pipeline state (#117)** (#117)
- **fix(dev-pipeline): a mis-shaped setup lane must be loud, not a false green (#100) (#114)** (#114)
- **feat: review-context section catalog, exact-name lint, coverage report + onboard scaffold (#86)** (#86)
- **fix(dev-pipeline): verify verdict never claims a lane that did not run (#98) (#120)** (#120)
- **feat(dev-pipeline): verified calibration claims — claims-lint expiry + declarative probe DSL (#68) (#87)** (#87)
- **docs(dev-pipeline): Stage-1 started-write instruction + Post-Run Eval file shape (#121)** (#121)

### `review-toolkit` 2.1.4 → 2.2.0

- security-reviewer: Maturity calibration now points at the `second-shift-claims` contract — a claim past its
  `reverify-by` is not honored for `[Pre-existing]` downgrades when a claims block is present (#68).

- **Review-context section catalog + exact-name lint (#67).** `scripts/section-catalog.txt` is the
  machine-readable source of truth for the named `review-context.md` sections reviewers key on
  (`section-name | readers | status`, plus a `deprecated-alias-of` tombstone table).
  `scripts/check-review-context-sections.sh` lints against it: `--preflight` fails closed on alias
  drift and present-but-empty catalog sections, `--report` prints an exit-neutral coverage line
  (which reviewers run degraded), default mid-run is advisory; `.known-sections` (and `section:`
  lines in `.known-extensions`) whitelist intentional off-catalog headings. The effective-registry
  computation is shared with the basename lint via `scripts/_effective-registry.sh`.
  `reviewer-baseline` treats an empty/TODO-bodied section as absent (infer conservatively AND
  disclose). Migration: none — repos without off-catalog headings lint clean as-is.
- **feat: review-context section catalog, exact-name lint, coverage report + onboard scaffold (#86)** (#86)
- **feat(dev-pipeline): verified calibration claims — claims-lint expiry + declarative probe DSL (#68) (#87)** (#87)

### `second-shift` 1.4.2 → 1.5.0

- **Onboard emits a consumer-repo CI evidence workflow (on request) — the server-side backstop (#33).** New
  templates `templates/consumer/second-shift-ci.yml` + `second-shift-ci-check.sh` (+ hermetic selftest): on
  every PR the check **(a)** config-lints the committed config with the `config-lint.sh` shipped AT the pinned
  marketplace ref (fetched fresh — CI runners have no plugin cache; mirrors onboard Step 5's fetch-at-ref) and
  **(b)** asserts the settings ref and lockfile ref agree (ports `doctor.sh`'s lockstep check), so a half-done
  upgrade PR is caught. Exit = FAIL count; a real drift/violation is a FAIL, a "couldn't verify" fetch/tool
  failure is a non-fatal WARN. The workflow only reports a red check — marking it a required status check in
  branch protection (the repo admin's step; onboard never configures branch protection) is what blocks merge.
  Onboard offers it in the Step-3 elicitation batch and emits both files verbatim (the check reads repo+ref from
  the committed lockfile — no emit-time substitution). The `Second-Shift:` PR trailer + `gates-unverified` label
  from the issue's second paragraph are deferred (out of scope). `docs/onboarding.md` + the consent doc updated.

- doctor: quiet `claims-lint` summary line (claim count + probe-less slugs) when calibration claims exist;
  FAILs when a claim is expired/malformed (#68).

- `doctor --report` gains a one-line section-coverage summary; `/second-shift:onboard` offers a
  `review-context.md` scaffold (accept-or-edit, default "later"; only human-confirmed sections,
  never a TODO body, never a fabricated `## Maturity stage`) (#67).
- **feat: review-context section catalog, exact-name lint, coverage report + onboard scaffold (#86)** (#86)
- **feat(dev-pipeline): verified calibration claims — claims-lint expiry + declarative probe DSL (#68) (#87)** (#87)
- **feat(second-shift): onboard emits on-request consumer CI evidence workflow (#33) (#73)** (#73)
- **feat: derive plugin versions + CHANGELOG at release time (#125)** (#125)
  PRs stop bumping plugin.json / editing CHANGELOG.md; versions and the
  changelog section are derived at release time on the release PR from conventional
  commits and Changelog: trailers.
  Migration: put consumer-visible change notes in a Changelog: commit trailer
  (or Changelog: none); never edit CHANGELOG.md or version fields in a feature PR.
  releases are cut by merging the auto-generated release PR; /release is gone.
  Migration: maintainers trigger a release with 'gh workflow run release-pr.yml' (or just
  merge the open release/next PR) instead of running /release, and refresh their machine
  with /second-shift:local-dev-refresh. Contributors must stop editing plugin.json
  versions and CHANGELOG.md, and must add a 'Changelog:' trailer (or 'Changelog: none')
  to any PR touching plugins/**.

## v2.4.1 — tool-discipline contract for reviewers; consent doc defers to the lockfile

### `second-shift` 1.4.1 → 1.4.2
- Consent-doc template (`SECOND-SHIFT.md`) no longer renders a `| plugin | version |` table — a
  second copy of the lockfile's `plugins` map that drifted on every release. It now names the
  enabled plugins (`{{PLUGIN_LIST}}`) and defers versions to `second-shift.lock.json`, which
  doctor already verifies; the template's design-toolkit skill list also gains the missed
  `figma-iterate` (#96). Migration: none — the doc regenerates on the next
  `/second-shift:onboard`; existing consumer docs keep working as-is.

### `review-toolkit` 2.1.3 → 2.1.4

- **Tool Discipline contract in `reviewer-baseline` (#95).** New `## Tool Discipline` section: an
  availability-conditional preference (prefer `Grep`/`Glob`/`Read` where the harness exposes them;
  where it does not — the current condition, `Bash` present + `Grep`/`Glob` withheld — batched Bash
  search is **sanctioned**, explicitly NOT one-command-per-call), a substitution-into-variable ban
  scoped to locating/reading files (`F=$(find …); grep "$F"`), and a four-part Bash sanction list
  (git; tests/linters/build; mandated config-resolution one-liners — the base-branch resolvers stay
  as-is; mandated tracker fetches). It is a documented contract, not a dispatch-time nudge (the nudge
  measured null/harmful — #95). The test-coverage grounding bullet no longer models `wc -l` → `Read`.
  `review-lead-synth` now declares `tools: Read` (the eval dispatcher needs no Bash/Grep/Glob) and
  cites the plugin-shipped `review-lead` source path. Availability-conditional wording on
  `codebase-explorer`'s search step. Migration: none — documentation/agent-metadata only.

### `design-toolkit` 2.1.0 → 2.1.1

- **Availability-conditional search wording (#95).** The `Grep`/`Glob` search lines in
  `figma-faithful-reviewer` (3), `figma-faithful-spec-reviewer` (1), and the `figma-faithful` skill
  (1) now read as availability-conditional (Grep/Glob where exposed, otherwise batched Bash search).
  The sanctioned base-branch `BASE=$(jq …)` config idioms are byte-unchanged. Migration: none —
  agent/skill-doc wording only.

### `dev-pipeline` 2.2.6 → 2.2.7

- **`tool-discipline-probe.mjs` — the measurement instrument (#95).** New Workflow probe beside
  `stall-probe.mjs`: dispatches shell-touching reviewers under one selected instruction arm
  (`baseline` | `grep-nudge` | `strict-one-command`) over a shell-heavy diff and captures
  StructuredOutput deaths, so a future tool-preference proposal is A/B'd, not asserted. Its header
  documents the measured three-arm baseline (~71% compound-shaped Bash; grep-nudge null; strict
  one-command 3/6 turn-cap reviewer deaths). Migration: none — additive instrument.
## v2.4.0 — figma-iterate: the interactive fast-path over figma-faithful

### `design-toolkit` 2.0.2 → 2.1.0
- **New skill `figma-iterate`: an interactive fast-path over `figma-faithful` for quick UX
  iteration.** Takes Figma node URL(s) + optional override notes and produces a structurally
  faithful implementation, but swaps the dev-pipeline ceremony (ticket → branch → plan-reviewer
  gate → review panel → PR) for **one batched discrepancy checkpoint** (`AskUserQuestion`:
  follow-Figma / follow-my-note / skip, per row) and leaves the tree dirty (never commits). A
  hard **interactive-only guard** rejects a non-interactive context (Workflow/pipeline-dispatched
  or no `AskUserQuestion`) before any Figma read. Precedence: override notes beat Figma; Figma
  beats code for structure; code beats Figma only for mechanical token/component mapping (mapped
  and noted, never silent). Optional `review` flag runs `figma-faithful-reviewer` on the
  uncommitted working-tree diff (`git add -N . && git diff HEAD`). Reuses figma-faithful's
  discipline by reference — no new config keys, no new agents, no pipeline plumbing. Migration:
  none — additive; `figma-faithful` and the pipeline path are untouched.

## v2.3.0 — design.liveRender: the live-render verify gate executes

### `dev-pipeline` 2.2.5 → 2.2.6
- **`design.liveRender` — the Stage-5 live-render verify gate actually executes (#84).** New optional config
  block `design.liveRender = { command, cwd?, readyProbe? }`: `command` is a repo-owned render script with
  `{route}`/`{out}` placeholders; the consumer harness owns boot/auth/screenshot and emits a PNG the gate
  semantically diffs against the cached design frame. Config absent / probe failure / command failure all
  degrade to `render-verify-unavailable` **with a detail** — non-blocking, exactly the pre-existing posture.
  Schema + config-lint (+ fixtures/selftest), Stage-5 gate rewrite, state-schema vocabulary update, new
  consumer guide `docs/live-render.md`. Migration: none — key absent reproduces prior behavior byte-for-byte.

### `design-toolkit` 2.0.1 → 2.0.2
- figma-faithful step-9 live-render note: when consumer config defines `design.liveRender`, its command is
  the canonical render mechanism (#84).

### `second-shift` 1.4.0 → 1.4.1
- `/second-shift:onboard` design step: when design is accepted, detect a `render:verify`-shaped script in the
  FE repo and offer a pre-filled `design.liveRender` block (#84).

## v2.2.0 — read-only preflight: the onboarding finish line

### `dev-pipeline` 2.1.8 → 2.2.0
- **New tool `skills/run/tools/preflight.sh` (+ selftest): read-only onboarding finish line (#30).** Echoes the
  resolved targets (tracker/repos/branches + string-only worktree paths — no `statectl init`, no `git worktree
  add`), runs the config gates (`config-lint`, `check-extensions`), invokes the config-aware `pipeline-doctor.sh`
  as its environment section (the #17 layer — reused, not duplicated), performs ONE tracker READ (no claim;
  queue head without a ticket key; jira SKIPs with a note — its fetch is session-side MCP), executes every
  non-null command lane once in the current checkout (source-mutating lanes — `format` as a string, `lint`
  with `lintAutofixes: true` — SKIP-with-note, never run), and writes `.claude/pipeline-state/preflight-report.md`.
  Exit code = FAIL count. Zero tracker/git/remote mutations — proven by `preflight-selftest.sh`'s zero-write
  suite (git-state diff + mock-gh verb recording). Tracker README gains the `preflight-read` operation row.

### `dev-pipeline` 2.2.0 → 2.2.1
- **#48 (Phase 2) — dual-target Stage 3 plan grouping + Stage 7 per-repo checkpoint.** Consumes the Phase-1
  statectl foundation. When `.targetRepos` has more than one repo: **Stage 3** groups the plan's "Affected
  files/modules" section by repo (`### <repoId> files`, paths relative to each repo's worktree — one plan
  file still covers the whole ticket); **Stage 7** builds a per-repo checkpoint — one
  `build-checkpoint-7-perrepo` fragment per target (branch/worktreePath from the `worktrees` map, HEAD +
  changed files recomputed per worktree, INERT-lane verifySummary wrapped to an object), merged and given the
  shared envelope, written through the dual-mode `validate_stage7_payload`. The `deviations[]` ledger gains a
  required `repo` field per entry when `targetRepos > 1`. New `stage7-perrepo-checkpoint-selftest.sh`:
  integration (two synthetic git worktrees → the exact Stage-7 block → an accepted per-repo checkpoint) + a
  drift guard on the `.md` block's load-bearing tokens. Single-target pairs and non-pair topologies are
  unchanged (the flat path). Stage 5 (per-repo implement) and Stage 8 (per-repo review) land in Phases 3–4.

### `dev-pipeline` 2.2.1 → 2.2.2
- **#48 (Phase 3) — dual-target Stage 5 per-repo implement.** The behavioral fix: for a dual `[BE]+[FE]` ticket
  Stage 5 now authors code in **every** target worktree, not just the primary. Following Stage 3's repo-grouped
  plan, each repo's work is done in that repo's own worktree (resolved from the `worktrees` map) and committed
  there with `git -C <repo worktree>` — one commit lands in exactly one repo, never mixing files from two repos.
  Downstream stays per-repo (Stage 6 verify, Stage 7 checkpoint, Stage 8 review, Stage 9 PR). The unit-test
  mutation gate is unchanged — it operates on the mutation-surface (host) worktree, which the flat mirror
  already points `WT` at. Mirrors the vendored be-fe-pair reference. Gated on `targetRepos > 1`; single-target
  pairs and non-pair topologies implement in the one flat worktree exactly as before. New
  `stage5-perrepo-implement-selftest.sh` drift-guards the per-repo commit instruction (a silent removal would
  regress dual-target to primary-only). Stage 8 per-repo review is the final phase (4).

### `dev-pipeline` 2.2.2 → 2.2.3
- **#48 (Phase 4, CLOSES #48) — dual-target Stage 8 per-repo review.** The finish line. For a dual `[BE]+[FE]`
  ticket Stage 8 now reviews **every** target repo, not just the primary. The main review loop covers the
  primary (flat-mirror) worktree unchanged; a new secondary-review loop then, for each other target repo,
  asserts a clean worktree, and — if that repo's branch has a diff — reviews it in-session via the same
  `code-review.mjs` fan-out scoped to its worktree (review-lead routing auto-selects design/FE reviewers by
  diff), recording `crossBoundaryReviews[].status="completed-in-session"`; a no-diff repo records
  `skippedReviews[]`, and a repo that can't be reviewed in-session records a non-blocking `pending` handoff
  (Stage 9 already surfaces these as PR "review pending" bullets). Two new statectl writers
  (`cross-boundary-review-add`, `skipped-review-add`) — array-append, idempotent per `--repo`, a `pending`
  handoff requires the boundary triple — replacing the vendored's raw-jq state writes (second-shift bans them).
  6 new statectl-selftest cases (cbr1–cbr5, skr1) + `stage8-perrepo-review-selftest.sh` (integration over three
  synthetic worktrees: primary skipped, diff repo → completed-in-session, no-diff repo → skipped, Stage 8
  completes; plus a drift guard). The Stage-8 completion escape hatch (Phase 1) and Stage-9 handoff consumer
  already existed. Gated on `targetRepos > 1`; single-target pairs and non-pair topologies are unchanged.
  **With this, a `[BE]+[FE]` cross-repo ticket implements, reviews, and opens PRs in both repos — #48 done.**

### `dev-pipeline` 2.2.3 → 2.2.4
- **#59 — Stage-1 reads pin to `origin/<baseBranch>`; the non-main-base reject becomes a graded posture.**
  New Step 1.P (stages/1-intake.md): after the claim, fetch the configured base and create a throwaway
  detached worktree (`<worktreesDir>/intake-pin-<issue>`); the intake fan-out reads ONLY under it —
  `workflows/intake-review.mjs` gains a `readRoot` arg that prefixes both dispatch prompts with the
  pinned-read instruction. With reads pinned, a non-base current branch is no longer a reject: clean tree →
  proceed silently; dirty tree → WARN ("a human appears to be mid-work in this checkout") and proceed; pin
  unestablishable → fail closed with the retained `non-main-base-autonomous` reason (re-semanticized to the
  pin-failure trigger in state-schema.md — value neither renamed nor retired, so statectl validators and the
  selftest are untouched). Stage 10 removes a surviving pin worktree as the crash backstop. New
  `tools/intake-readroot-selftest.sh` pins the seam's load-bearing tokens in the green gate.
  `eval-criteria.md` criterion 1 rewords to the pin posture (wrong-repo/branch/diff detection unchanged).
- **Hermetic-selftest env hygiene (#34, found while dogfooding).** A Stage-6 verify run exports pipeline
  seam vars (`SECOND_SHIFT_CONFIG`, `BRANCH_PREFIX`) into the test command; the tools under test honor them
  as documented overrides, which clobbered the fixtures of four hermetic selftests (`check-extensions`,
  `preflight`, `statectl`, `slice-derivation`) — spuriously red under the pipeline while green in CI. Each
  now `unset`s the seam vars at its top so it controls its own environment. No tool/verifyctl behavior changed.

### `dev-pipeline` 2.2.4 → 2.2.5
- **#1 — persist a Stage-1 pre-flight attestation and gate Stage-1 completion on it.** Converts eval criterion 1
  (correct base / clean-tree pre-flight) from executor-self-asserted to **state-machine-enforced**. Step 1.P
  (stages/1-intake.md) now records `preflight: { baseBranch, workingTreeClean, guardOutcome }` into the Stage-1
  checkpoint payload, and `statectl set-stage 1 --status completed` refuses unless
  `stageCheckpoint["1"].preflight` is present and **well-formed** — a shared `preflight_wellformed` jq predicate
  checks *shape* (`baseBranch` non-empty string, `workingTreeClean` boolean, `guardOutcome` non-empty string),
  **not truthiness**: `workingTreeClean:false` is valid, the blessed dirty-tree WARN-and-proceed state.
  `checkpoint 1` additionally rejects a present-but-malformed `preflight` at write time (`validate_stage1_payload`,
  mirroring `validate_stage7_payload`). `guardOutcome` is deliberately **free-form** (canonical `proceed-clean` /
  `proceed-dirty-warn`) — not a closed enum — so the change stays off the `gen-statectl-validators.sh` drift
  contract; the edited gate lives above the generated region, so the drift-check is unaffected. `--force` still
  bypasses the gate (crash-recovery escape for pre-attestation state files). `statectl-selftest.sh` gains `sc1`
  negative/positive cases (`workingTreeClean:false` allowed) + an `sc1b` write-time-validation case; the
  `complete_stage` helper, the `(r4)` drift-check round-trip, the `(u)` stress case, both jira fixtures, and
  `stage8-perrepo-review-selftest.sh`'s setup loop all seed a well-formed preflight so the strengthened gate does
  not cascade the suite. Tracker-agnostic (the attestation is written by the shared Stage-1 path).

### `intake-toolkit` 2.0.0 → 2.0.1
- **#59 (docs) — intake fan-out arg contract gains `readRoot`.** The intake-orchestrator transport
  description now documents the optional pinned-read-surface arg the dev-pipeline passes from Step 1.P.

### `review-toolkit` 2.1.2 → 2.1.3
- **Hermetic-selftest env hygiene (#34).** `check-review-context-selftest.sh` now unsets the pipeline seam
  vars (`SECOND_SHIFT_CONFIG` et al.) at its top — a leaked ambient `SECOND_SHIFT_CONFIG` (exported by a
  dev-pipeline Stage-6 verify run) previously clobbered its fixture config. Same class of fix as the four
  dev-pipeline selftests above; no reviewer behavior changed.

### `second-shift` 1.3.1 → 1.4.0
- **Onboard Step 8.5 now runs the preflight as the finish line** (resolves the dev-pipeline install path via
  `claude plugin list --json` — never a cache path from memory), surfacing the report verdict before the
  first-run instructions. The "until a read-only preflight ships" hedge is gone; `docs/onboarding.md` names
  preflight as the step between validation and the first real ticket.
- **Feedback channel: `/second-shift:doctor --report` + issue forms (#34).** `doctor.sh` gains a `--report`
  flag that assembles a paste-ready bundle in one command — the normal doctor output (captured from a nested
  no-arg run), `claude plugin list --json`, the **auto-redacted** config (secret-shaped keys masked; `clientId`
  / `appName` / `installationId` preserved), and the newest `.claude/pipeline-state/` excerpt (the
  `.failureContext` a fail-fast abort writes). Always exits 0 — it assembles, it does not gate. Covered by two
  new `doctor-selftest.sh` scenarios (`report-sections`, `report-redaction`) + a `config-with-secret.json`
  fixture. For a zero-telemetry project, structured issues ARE the analytics.

### Repo-local (not shipped in any plugin)
- **Three GitHub issue forms (#34)** under `.github/ISSUE_TEMPLATE/` — `pipeline-aborted`,
  `config-lint-disagreement`, `review-false-positive` — YAML issue forms (so evidence fields are `required`),
  each asking for the `/second-shift:doctor --report` bundle plus its scenario-specific evidence, with a
  `config.yml` chooser (blank issues stay enabled). New dependency-free `tests/issue-forms-selftest.sh`
  structurally validates them (grep + optional `ruby -ryaml`; GitHub's form schema isn't locally validatable).
- **Repo dogfood config declares `tracker.bot` explicitly (#66).** The self-consumption config
  (`.claude/second-shift.config.json`) now declares the bot block (`enabled` / `envVar` / `wrapperPath` / `app`)
  instead of relying on convention discovery — the repo runs its own pipeline under its bot identity.
- **README onboarding-first restructure + `.envrc` gitignore (#63).** The README now leads with onboarding;
  `.gitignore` adds `.envrc` (per-machine direnv OTel telemetry export — local-only, opt-in per engineer).
- **Gitignore `.claude/worktrees/` (#80).** The pipeline creates its own linked worktrees there; an untracked
  entry made `git status --porcelain` non-empty and mis-recorded the Stage-1 pre-flight `workingTreeClean`
  attestation on this repo's own dogfooding runs (surfaced by the #1 retro).

## v2.1.8 — /second-shift:local-dev-refresh (release)

### `second-shift` 1.2.0 → 1.3.0
- **New skill `local-dev-refresh`: the dogfooding ladder, one command.** Machine-level refresh of the local
  dev plugin state: updates EVERY registered marketplace, then EVERY installed plugin across all marketplaces
  (`claude plugin update` — the verb that actually upgrades; `install` no-ops as "already installed"), fixes
  project-scope stragglers in the current repo (scoped uninstall+install — `update` only touches user scope),
  prints one before → after version-delta table, and states the restart verdict. Encodes the sharp edges as
  hard rules: never remove/re-add a marketplace to change a ref (last-scope removal uninstalls everything;
  the sanctioned re-point is `marketplace add owner/repo@ref`, in-place), and warns — never silently fixes —
  when the machine registration's ref differs from the current repo's lockfile pin. Cross-referenced from
  team-rollout's Upgrades section; namespaces rule 1 gains the invocation.

### `dev-pipeline` 2.1.6 → 2.1.8
- **#48 (Phase 1) — be-fe-pair dual-target Stage-7/8 statectl foundation.** Groundwork for looping the
  middle stages per-repo on a dual `[BE]+[FE]` ticket, additive and gated on `targetRepos > 1` (single-target
  pairs and non-pair topologies are byte-for-byte unchanged). New `statectl build-checkpoint-7-perrepo`
  emits a `{perRepo:{<repo>:{…}}}` fragment (merged caller-side into one Stage-7 manifest); `validate_stage7_payload`
  is now **dual-mode** — per-repo schema (a well-formed `perRepo[<id>]` for every `targetRepos` id, fail-closed
  on a missing one) when a `perRepo` object is present, flat schema otherwise; and the **Stage-8 completion gate**
  gains an escape hatch — a non-empty `crossBoundaryReviews[]` or `skippedReviews[]` completes the stage for a
  secondary repo reviewed-via-handoff or explicitly skipped, without a primary-worktree review round. 8 new
  statectl-selftest cases (dt1–dt8); state-schema.md documents the per-repo manifest + the two new arrays. The
  Stage 3/5/7/8 producers that consume this land in follow-on phases.
- **#6 (F26) — claude-design produce dispatch now passes the worktree.** Stage 5's `claude-design`
  produce dispatch omitted `worktree`, so `implement:true` commits landed on the session's default
  checkout (the wrong branch) — the R7 fix that was mirrored to the figma twin but never the
  claude-design one. Stage 5 now passes `worktree: "$WT"`, and `design-sync.mjs` **fails closed** when
  `implement:true` arrives without a worktree (a worktree-less implement is rejected loudly, not silently
  committed to the wrong branch). New selftest cases A8–A10 + a drift-guard token.
- **#7 (F16) — claude-design dispatch prompts de-hardwired.** `design-sync.mjs` baked the original org's
  FE stack (`apps/web`, "acme tokens + shadcn + cn()", "acme FE spec", "apps/web design change") into every
  dispatched prompt, so a consumer with a different FE got prompts grounded in a stack it doesn't have. The
  prompts are now **neutral** and delegate grounding to the `design-faithful` skill, which already reads the
  FE app dir + primitives + token vocabulary from `.claude/second-shift/design-tokens/*.md` (mirroring the
  figma family). No `apps/web`/`acme`/`shadcn`/`cn()` literals remain in dispatched prompts.

### `second-shift` 1.3.0 → 1.3.1 (release-absorbed bump)
- **Onboard no longer emits the removed dead keys.** The #15 dead-key removal (see v2.1.7,
  `dev-pipeline` 2.1.6) also touched the onboard skill — the drafted `commands.<repo>` block no longer
  contains `integrationTest` / `apiTest` and the drafted `gates` block no longer contains `costTracking`,
  so a fresh onboard can't emit a config that config-lint 2.1.6+ rejects. The change shipped in the #15 PR
  without a `second-shift` bump; this release absorbs it (the version string is the update cache key).

## v2.1.7 — canary self-consumption: lockfile "latest"

### `second-shift` 1.1.0 → 1.2.0
- **The canary exception, mechanized.** The marketplace repo consuming itself must track latest, not a pinned
  release (a frozen pin fights the dogfooding loop: fix on N → bump → reinstall → next issue on N+1). The
  lockfile now supports the literal version `"latest"`: `doctor.sh` treats it as presence-only (any installed
  version is correct by definition — new `latest-lock` selftest scenario proves a drifted install stays green),
  and the consumer thin check accepts any cached version dir (`cache/<p>/` instead of `cache/<p>/<v>` — new
  selftest cases). Onboard's Step 2 gains **canary mode**: when the target repo IS the marketplace checkout,
  emit `ref: "main"` + all-"latest" lockfile instead of the release pin, and say so in the consent doc.
  This repo's own onboard artifacts (#51) converted accordingly; docs note the canary form in onboarding.md §1.

### `dev-pipeline` 2.1.4 → 2.1.5
- **#11 (F75) — config-driven label roles via `tracker.labels`.** `stageParams.requiredLabels` was validated
  at pre-flight but every functional site (queue query, claim swap, do-not-pick-up guard, `claim-issue.sh`,
  doctor) hardcoded the six shipped label literals — a consumer with custom labels passed pre-flight, then
  the queue was permanently empty. New named role object (github-only): `tracker.labels =
  { queue, claimed, blockers[] }`, validated by schema + config-lint. Stage 1's queue query, claim swap, and
  blocker guard all resolve from it; `claim-issue.sh` gains `--queue`/`--claimed`; the pre-flight/doctor
  existence-check set is DERIVED from the `tracker.labels` union when set — the validated set can never
  drift from the used set again. Strictly additive: absent `tracker.labels` reproduces the shipped six
  byte-for-byte; JIRA repos untouched.

### `review-toolkit` 2.1.1 → 2.1.2
- **#14 (F17/F57) — commit-gate hooks fail OPEN in a standalone repo.** The two PreToolUse git-commit gates
  claimed to no-op in repos without a `second-shift.config.json` but emitted `permissionDecision:"deny"`
  unconditionally, so a repo adopting review-toolkit ALONE (an advertised path) had every Claude-driven
  commit denied — `check-reviewer-references.sh` scanned `.claude/agents` regardless of config, and
  `check-model-tiers.sh` denied everything when the sibling dev-pipeline plugin was absent. Both hooks now
  fail open (allow) in hook mode when the lockstep contract isn't in force: no config (reviewer-references)
  or no sibling dev-pipeline (model-tiers). The standalone CLI path still checks (advisory exit 1);
  onboarded repos keep the deny gates.

### Repo-local (not shipped in any plugin)
- **`/release` skill (#50):** the release-cut runbook operationalizing `docs/releasing.md` — completeness
  audit, green gate, publish, post-release verification, maintainer-machine refresh. Deliberately
  repo-local: consumers can't cut releases.
- **Dogfood onboard (#51):** this repo onboarded as its own consumer via the shipped `/second-shift:onboard`
  at v2.1.6 — the five artifacts (config, settings pin, lockfile, SessionStart thin check, consent doc),
  labels + bot wrapper provisioned; converted to canary form by #54 above.
- **Chore (#53):** untracked two machine-local `.claude/audit/*.jsonl` session-telemetry logs committed by
  an earlier `git add -A`; the `.gitignore` entry now takes effect for fresh clones.

### `dev-pipeline` 2.1.5 → 2.1.6
- **#15 — validator/schema integrity (F83/F81).** Four fixes closing the gap between what the schema
  publishes and what the pipeline enforces:
  - **`check-extensions.sh` now runs at pre-flight** (SKILL.md step 0b), fail closed — restoring the EP-3
    guarantee that a typo'd `.claude/second-shift/` extension file (e.g. `blocker-mutants.md.md`) is LOUD,
    not silently degraded, and that every `stageWorkflows[].workflow` / `implementDelegates[].agent`
    reference resolves. Previously it was shipped but invoked by nothing.
  - **12 config-lint type-check gaps closed** (`stageWorkflows[].stage` integer; `smokeRoutes` /
    `reviewers.remove` / `extraLanes[].when` / lane `commands` array-ness; `paths.*` /
    `implementDelegates[].surface` / `planGates[].surface` / `visualCapture.baseUrl` / lane `cwd`
    string-ness; `bot.enabled` boolean; lane `commands` min-1; `requiredLabels` item strings) — the
    no-node config-lint now matches the schema's stricter contract (packed mutant fixture kills all 12).
    Schema gains `minLength: 1` on `topology.repos.<id>.{path,baseBranch}` to match.
  - **Removed 3 dead keys** (**BREAKING**, config-lint rejects with a migration pointer):
    `commands.<repo>.integrationTest` / `apiTest` (no verify lane ever ran them — use `extraLanes` /
    EP-6/EP-7) and `gates.costTracking` (toggled nothing; cost attribution is unconditional/passive).
    `check-config-shadowing.sh` extended beyond `stageParams` (now also asserts readers for
    `commands.<host>.format`, `ticketTag`, `gates.mutation`) so the dead-key class can't ship again.
  - **`gates.mutation` wired as a real off-switch** — `false` now disables the Stage-5 unit-test mutation
    gate even when `unitTestScope` is set (previously ignored in both directions).
  - **F81 — `commands.<repo>.lanes` documented as SETUP-only** (INFRA-classed on failure) in the schema;
    a verify/test command belongs in `extraLanes` (real `failureClass`, correct fix budget), not `lanes`.

## v2.1.6 — be-fe-pair: pair runs end-to-end (release)

The be-fe-pair series (#4/#5, PRs 3–5 + flat-mirror) shipped as logic-only PRs with the version bump deferred
to release, per the series convention. This section is that bump plus the deferred coverage.

### `dev-pipeline` 2.1.3 → 2.1.4
- **#4 PR 3 — Stage 2 per-repo worktree creation.** A pair ticket creates one worktree per target repo, each
  cut from that repo's OWN `baseBranch` (BE `alpha` / FE `main` may differ) or the prior slice branch when
  stacked, persisted via `worktree-set --repo`; new `statectl target-repos-set` persists Stage-1 routing as
  `.targetRepos` (`(trs1)` selftest). Single-repo creation blocks are guarded to a no-op for pairs.
- **#5 (PR 4) — per-repo verify, never a silent green.** `verifyctl run <issue> --repo <id>` keys the command
  table, worktree, base ref, sidecar, and retry budget on `<id>`; `verify-summary-set --repo` writes
  `worktrees.<id>.verifySummary`; the Stage-6 completion precondition requires a per-repo summary for EVERY
  target — a repo whose verify never ran cannot complete the stage. `--repo` omitted = byte-for-byte the prior
  single-repo path.
- **#4 PR 5 — Stage 9/10 pair-aware.** `statectl pr-add --repo` keys `.prs` by repo id (pair PRs share a
  branch); Stage 9 pushes each target to ITS origin and opens the PR against ITS base with a per-repo freshness
  gate; Stage 10 cleans up over the `worktrees` map.
- **#4 — flat-mirror the primary target.** Stage 2 mirrors the primary target (host repo when it's a target,
  else the first target) into the flat `worktreePath`/`worktreeBase` fields, so the middle stages (3/4/5/7/8)
  run unchanged on it — the piece that makes a single-target pair run flow end-to-end.

### `review-toolkit` 2.1.0 → 2.1.1
- Selftest fixture in `check-review-context-selftest.sh` renamed to the generic `orders-reviewer` (canonical
  example from review-lead's SKILL) — removes an org-traceable fixture name; test semantics unchanged.

## v2.1.5 — review-context per-reviewer split

### `review-toolkit` 2.0.2 → 2.1.0
- **Per-reviewer review-context files.** New extension surface `.claude/second-shift/review-context/<reviewer-name>.md`: each panel reviewer self-loads its own file after the shared `review-context.md` (additive, never protocol-weakening). All ten panel reviewer prompts carry the self-load line; review-lead no longer instructs handing the shared file to every reviewer (agents self-load; review-lead honors context in triage only). Placement rule documented in `docs/extension-points.md`: single-consumer prose → per-reviewer file; multi-consumer contracts (`security-rules.md`, `blocker-mutants.md`) stay standalone; cross-cutting calibration stays in the shared core.
- **New lint `scripts/check-review-context.sh` (+ selftest).** Fails closed when a file under `review-context/` has a basename that is not a reviewer in the effective registry (panel − `reviewers.remove` + `reviewers.add`) or is not markdown — a typo'd filename is loud instead of silently read by nobody. Wired into review-lead pre-flight so interactive sessions lint too; registry extraction mirrors `check-reviewer-references.sh`.

### `dev-pipeline` 2.1.2 → 2.1.3
- **Extension manifest: `review-context/*.md` glob** added to `extension-manifest.txt` (+ selftest scenario) so the per-reviewer files pass config-lint. Consumers on cached manifests older than 2.1.3 can bridge with a `.known-extensions` line until they update.

## v2.1.4 — consumer docs, July-2026 grade

Docs-only (no plugin content changed): the #18 docs pass merged with the onboarding program's Phase E — one
rewrite, closing the last confirmed doc gaps.

- **`docs/team-rollout.md` (new):** Day-0 champion flow, every-engineer first contact (trust dialog →
  enabled-but-not-installed → the nudge), personal opt-out (settings.local.json; why user-scope false can't
  override), upgrades (atomic ref+lockfile PR; laggards converge via doctor; the marketplace-removal sharp
  edge), rollback (version-AHEAD symmetry — read before the incident), the managed-settings regulated variant,
  and what-is-a-gate (client plugins = fast local feedback; the gate of record is server-side).
- **`docs/onboarding.md`:** new §2b — the GitHub-tracker prerequisites the first run enforces (six queue labels
  with the copy-paste loop, until #11 makes `stageParams.requiredLabels` authoritative; GitHub-App bot identity
  + `install-gh-bot.sh` bootstrap + the no-bot outcome; node/gh scoping), a **non-JS persona example**
  (poetry/pytest on JIRA with `format: null`) beside the yarn one — both examples verified lint-green verbatim —
  §4 restructured as the three verification layers (config-lint / `/second-shift:doctor` / `pipeline-doctor.sh`
  + `check-extensions.sh`), and the team-rollout cross-link.
- **`docs/extension-points.md`:** an "Authoring `review-context.md`" template documenting the ~8 named sections
  the shipped reviewers actually read (stack, DB stack, maturity stage, invariants, intentional complexity,
  convention-required structure, UI stack/design system, naming, perf budgets); **EP-4 documented** —
  `reviewers.modelOverrides` accepts named workflow agents like `mutation-executor`, not only panel reviewers
  (schema description corrected to match).
- **`docs/namespaces.md`:** rule 1 gains `/second-shift:onboard` + `/second-shift:doctor`; rule 3 documents the
  sanctioned second arrow (second-shift → dev-pipeline via installPath / pinned-ref contents API) and why
  `second-shift` is deliberately NOT in the CI grep's TOOLKITS list.

## v2.1.3 — release contract: configVersion migrations + release discipline

### `dev-pipeline` 2.1.1 → 2.1.2
- **config-lint learns the migration contract (issue #32).** `configVersion` errors now carry pointers instead
  of the bare "must be 1": a number > 1 → "newer than this plugin understands — upgrade the marketplace pin
  (docs/releasing.md)"; < 1 → "predates this plugin — see docs/migrations/"; non-number → "required number
  (current: 1)". The two v1 keys removed in v2.0.0 are special-cased with their exact migration pointers
  (`gates.figma` → `design: {"provider": ...}`; `gates.apiTests` → EP-6/EP-7 companion pack — both →
  docs/migrations/v1-to-v2.md), and the generic gates unknown-keys message now names the offending keys.
  Three new invalid fixtures. Docs: `docs/releasing.md` (maintainer checklist: version-bump discipline,
  CHANGELOG step, metadata lockstep, mandatory "What breaks / what to do" Release body, official `renames`
  map (≥ v2.1.193, append-only), doc-pin-example refresh — the v1.1.0 lesson), `docs/migrations/README.md`
  (the contract + the honest v2.0.0 history line), and the retroactive `docs/migrations/v1-to-v2.md`.

## v2.1.2 — one blessed bundle + the consent doc

### `second-shift` 1.0.0 → 1.1.0
- **One blessed bundle + the consent doc (issue #31).** Onboard now also emits `.claude/SECOND-SHIFT.md`
  (from `templates/consumer/SECOND-SHIFT.md`): per-plugin component inventory — what installs, which hooks
  fire on which events, when code actually runs — plus the sanctioned personal opt-out recipe
  (`settings.local.json`) and the support boundary, so the trust-dialog decision is made BEFORE the scary
  prompt. Docs now bless exactly one artifact (full suite at a pinned tag, design-toolkit sole conditional)
  with review-only as the single documented community-supported downgrade.

## v2.1.1 — be-fe-pair: target routing (#4, PR 2)

### `dev-pipeline` 2.1.0 → 2.1.1
- **#4 — Stage 1 `targetRepos` routing + the multi-repo failure reasons.** Added `targetRepos-ambiguous` + `fe-repo-unreachable` to the `valid_failure_reason` closed enum (state-schema.md table → regenerated `statectl.sh` via `gen-statectl-validators.sh`; drift-check byte-match verified). New topology-gated Stage-1 **Step 1.T** (runs only for `topology.type: be-fe-pair`) resolves `TARGET_REPOS` from the fetched ticket **title** matched against each repo's `topology.repos.<id>.ticketTag` — a single tag → that repo, both tags → cross-repo (`"be fe"`), no recognizable tag → fail closed `targetRepos-ambiguous` (never guess); each target repo's `path` must be reachable in the session (`claude --add-dir`), else `fe-repo-unreachable`. `ticketTag` finally has readers (was dead config). Strictly additive — a `standalone`/`monorepo` consumer skips Step 1.T entirely. Per-repo worktree creation (Stage 2) lands in the next PR.
## v2.1.0 — onboarding release: the marketplace writes its own consumer config

### `second-shift` (new) 1.0.0
- **New sixth plugin: the user-scope onboarding micro-plugin (issue #28).** `/second-shift:onboard` runs in the
  target consumer repo: provenance-first detection (`detect.sh` — tracker from origin host + MCP evidence, topology
  from workspaces/siblings, baseBranch from origin/HEAD only — an undetectable base branch is a written abort,
  never a guess), release-pin resolution (`pin-resolve.sh` — latest GitHub Release, highest-semver-tag fallback,
  per-plugin versions read AT the pinned ref via the contents API), ONE accept-or-edit elicitation batch
  (branchPrefix, mutation/costTracking gates, design provider, reviewer deltas, and — github tracker — the
  bot-identity decision plus optional creation of the six queue labels, absorbing the previously undocumented
  first-run wall), then emits `.claude/second-shift.config.json` (with a `$schema` first key at the pinned ref),
  a merged `.claude/settings.json` pin block (`.second-shift-proposed` fallback when blocked), and
  `.claude/second-shift.lock.json` (lockfileVersion 1) — lint-looped green with the plugin-shipped config-lint
  before anything lands. Zero agents, zero hooks. Both shell tools ship hermetic bash-3.2-safe selftests.
- **`/second-shift:doctor` + the consumer lockfile contract (issue #29).** `doctor.sh` verifies install state
  against the committed lockfile — never-installed, enabled-but-not-installed (the v2.1.195 fresh-clone default,
  the most common finding), version-behind, version-AHEAD (rollback), settings-ref↔lockfile-ref drift — plus
  ref-less marketplace shadowing (via `claude plugin marketplace list --json`, text-parse fallback), repo-local
  skill/agent shadow collisions, opt-out scan, and config-lint. Every FAIL prints its exact remediation; exit
  code = FAIL count. Hermetic 8-scenario selftest with env-injected data sources. Onboard now also emits the
  repo-committed thin check (`.claude/tools/second-shift-doctor.sh` + SessionStart nudge — presence check only,
  always exits 0, <50ms) — with the lockfile, the sanctioned exception to no-vendoring.

### `dev-pipeline` 2.0.10 → 2.1.0
- **config-lint + schema accept a top-level `$schema` key.** `/second-shift:onboard` emits it for live editor
  validation at the pinned ref; both the lint's unknown-top-level-keys check and the JSON schema
  (`additionalProperties: false`) rejected it before. New `valid-schema-key-standalone.json` fixture.

## v2.0.10 — be-fe-pair foundation: additive per-repo state (#4/#5, PR 1 of 4)

First of a 4-PR series restoring full multi-repo (be-fe-pair) support to the generic core (the de-orging had collapsed it to single-repo). **Strictly additive and topology-gated** — no stage touched yet, so single-repo behavior is byte-for-byte unchanged.

### `dev-pipeline` 2.0.9 → 2.0.10
- **statectl `worktree-set --repo <id>` / `verify-attempts --repo <id>`** — a `be-fe-pair` run persists boundary fields and the per-class retry budget **per repo** at `worktrees.<repoId>.{worktreePath, branch, base, verifyAttempts}`, rather than the flat top-level `worktreePath`/`branch`/`verifyAttempts`. With `--repo` omitted (every standalone/monorepo consumer) the flat fields are written exactly as before — the `worktrees` map is absent. New `(va5)`/`(ws-repo)` selftests assert per-repo independence and that the flat path is untouched; the generated-validator drift-check is unaffected (no new enums). Documented in state-schema.md ("be-fe-pair note"). Stages 1/2/6/7/9/10 that consume the map land in PRs 2–4.

## v2.0.9 — docs hotfixes: onboarding path rot

### `dev-pipeline` 2.0.8 → 2.0.9
- **Docs/comment-only: stale pre-v2 paths purged from tool headers and executed docs.** The README quick-start's
  config-lint step was unrunnable (`<dev-pipeline plugin root>/tools/` — the tool lives under `skills/run/tools/`;
  the command now resolves the install path via `claude plugin list --json`), and the settings-pin example in
  `docs/onboarding.md` pointed at the dead pre-recreation tag `v1.1.0` (→ `v2.0.0`). Inside the plugin, usage
  headers and generated banners still claimed the vendored `.claude/skills/run/` layout: `pipeline-doctor.sh`,
  `stage-times.sh`, `gen-statectl-validators.sh` (+ the three banners it prints into `statectl.sh`, kept in
  byte-lockstep for the regeneration selftest), `statectl-selftest.sh`, the cost-tracking fixtures README,
  `otel-collector-config.yaml`, and a `check-config-shadowing.sh` comment. `SKILL.md`'s model-tier section now
  names the real `check-model-tiers.sh` home (review-toolkit `scripts/`). Root docs: README no longer promises
  JIRA content in `docs/onboarding.md` (links the JIRA tracker README instead), `docs/extending.md` drops the
  phantom `second-shift sync` command (phase-1 vendoring is a manual copy), and the changelog's pre-2.0 pointer
  states the history was not carried over. The stale `.claude/scripts/` hook paths in `hooks.md` are left for
  #14 (review-toolkit commit-gate rework) to avoid a collision.

## v2.0.8 — generalization-audit fixes: JIRA scope-gate parity

Restores the JIRA-aware ticket fetch the vendored (pre-second-shift) skills carried — the generic reviewer had regressed to GitHub-only.

### `dev-pipeline` 2.0.7 → 2.0.8
- **#16 (F13/F78) — the Stage-8 scope-completeness gate could only `gh issue view`, so every JIRA run returned BLOCKED→FAIL.** `code-review.mjs` now tracker-branches the scope-reviewer dispatch prompt on `config.tracker.type`: GitHub → `gh issue view #N`; JIRA → fetch via `mcp__atlassian__getJiraIssue` (key from `$ISSUE_NUMBER`, `cloudId` via `getAccessibleAtlassianResources`). Stage 8's reviewer-selection note generalized to spawn the gate on JIRA runs (always ticket-driven). README requirements corrected: `gh` is needed on **every** tracker (Stage 9 `gh pr create`), and `node` (the Workflow gates) is now listed.

### `review-toolkit` 2.0.1 → 2.0.2
- **#16 — `agents/scope-completeness-reviewer.md`** Step 1 now tracker-branches the fetch (github `gh issue view` / jira Atlassian MCP `getJiraIssue` + `getJiraIssueRemoteIssueLinks`, `cloudId` via `getAccessibleAtlassianResources`), with the MCP tools added to the agent frontmatter and the BLOCKED verdict + description generalized from "GitHub issue" to "issue/ticket". Mirrors the vendored JIRA reviewer (capability parity).

## v2.0.7 — generalization-audit fixes: config-aware doctor

### `dev-pipeline` 2.0.6 → 2.0.7
- **#17 (F05 + tracker-blindness + wrapperPath drift) — `pipeline-doctor.sh` read no config and was permanently red for every non-yarn / non-GitHub consumer.** node + yarn were unconditional hard FAILs (a JIRA/pnpm/poetry consumer failed prerequisites it never uses, masking real FAILs by inflating the count); the gh/bot/label sections ran regardless of tracker; the label set was hardcoded; and the bot-wrapper path ignored `tracker.bot.wrapperPath` (reader/prober drift vs claim-issue.sh). Doctor now loads the consumer config first: **node** stays a real probe (the Workflow gates `code-review.mjs`/`mutation-gate.mjs` need it), but **package managers are probed from the configured command table** (first word of each `commands.<host>.*` entry — a pnpm repo probes pnpm, a poetry repo probes poetry) instead of a hardcoded yarn; the **gh auth / feature-probe / bot-wrapper / required-label** sections gate on `tracker.type == github`; **required labels** read from `stageParams.requiredLabels`; and the bot wrapper honors `tracker.bot.wrapperPath`. Green on a pnpm-GitHub repo and a poetry-JIRA repo; red only for genuinely missing prerequisites.

## v2.0.6 — generalization-audit fixes: config-driven format lane

### `dev-pipeline` 2.0.5 → 2.0.6
- **#12 (F06/F20 + dead `commands.format`) — the format lane was hardwired to prettier and imposed node/npx on every consumer, on every run.** `resolve_prettier` was the only formatter path (with a `npx --yes prettier@x` fallback), so a Python consumer got `npx prettier --write src/app.py` (FORMAT fail, budget-charged) and a no-node machine got rc-127 → INFRA → run kill even on a docs-only diff (the plan `.md` Stage 3 always commits reached npx prettier). Meanwhile `commands.<host>.format` was published, fixture-set, config-lint-validated — and read by nothing. Now `verifyctl` resolves `FORMAT_MODE` from `commands.<host>.format`: **string** → run it verbatim as the repo's own formatter (`black .`, `yarn format`; no node assumption; the command owns its scope); **null** → skip the format lane entirely (prettier + npx never run); **absent** → the documented scoped-prettier default (byte-for-byte prior behavior — the ONLY path needing node/npx). The INERT-lane prettier check now runs only in prettier mode, so a config/`null` consumer's inert docs run never reaches npx. New `(v12)`/`(v13)` selftests assert the config command runs verbatim (not prettier) and that `null` skips with `verifySummary.format: "skipped"`.

## v2.0.5 — generalization-audit fixes: mutation-gate null-off semantics

### `dev-pipeline` 2.0.4 → 2.0.5
- **#9 (F03) — null/absent `commands.<host>.testFile` / `unitTestScope` fell back to the acme yarn/`apps/api/src/**` literals, violating the schema's null=off contract.** The `//` operator mapped explicit-null AND absent to the acme literal, so a pytest consumer that left `testFile: null` per the schema got `yarn --cwd apps/api test tests/test_x.py` (rc 127 → every mutant INFRA → run halts), and a null `unitTestScope` scoped the diff to a nonexistent path (gate self-waives). Stage 5 now resolves both with `// empty`: null/absent `unitTestScope` ⇒ gate **OFF** (recorded, skipped); `unitTestScope` set but `testFile` null ⇒ **fail closed** (explicit config error, never a silent green or a hardcoded yarn). `mutation-gate.mjs` throws if executable mutants exist without a `testFileCommand` (defense-in-depth; dropped the `|| 'yarn …'` default). Genericized the Stage-3/4 prose gate rules to "the configured `unitTestScope` surface" (acme `apps/api/src/**` kept as illustration).

## v2.0.4 — generalization-audit fixes: Stage-3/4 state-path resolution

### `dev-pipeline` 2.0.3 → 2.0.4
- **#10 (F24) — Stage-4 plan gate ignored `paths.pipelineStateDir` + used the raw uppercase ticket key.** Stages 3 and 4 handed plan-lint the reconstructed literal `$MAIN_ROOT/.claude/pipeline-state/${ISSUE_NUMBER}.json`, but statectl honors `paths.pipelineStateDir` and lowercases the key — so for a Jira-keyed ticket (`AB-123`) or a custom state dir the real file is elsewhere, plan-lint exits "state file not found", and the run aborts spuriously with `plan-structure-invalid`. Added a read-only `statectl state-path <ticket>` subcommand (prints the resolved absolute path via the existing `state_path()`/`state_dir()` logic) and switched both plan-lint call sites to it. New `(sp1)` selftest asserts default dir, custom `pipelineStateDir`, Jira-key lowercasing, and the no-arg usage error. Outside statectl's generated validator region — drift-check unaffected.

## v2.0.3 — generalization-audit fixes: residual base-branch literals

Residual `main` base-branch literals off the C1 critical path — silent no-ops and rubric noise on non-`main`-based consumers.

### `dev-pipeline` 2.0.2 → 2.0.3
- **#13 (F31/F77) — `doc-update.md`** Steps 7.A/7.C diffed `git diff main...HEAD`, so a develop/alpha-based repo produced an empty changed-file set and the doc-staleness sweep silently reported "0 candidates" every run. Now resolves `$BASE_REF` from the host repo's configured `baseBranch` (default `main`).
- **#13 (F80) — `eval-criteria.md`** Autonomous-Pre-flight rubric required "a clean **`main`** base", so every legitimately non-`main` run scored a spurious FAIL into the pipeline-retro keep-or-revert loop. Reworded to "the configured base branch".

### `review-toolkit` 2.0.0 → 2.0.1
- **#13 — `review-lead/SKILL.md`** (base default) + **`agents/doc-updater.md`** (`git diff main...HEAD`) now resolve the base from the repo-local `.claude/second-shift.config.json` host `baseBranch` (default `main`), self-contained (no dev-pipeline path — honors the namespace-direction rule).

### `design-toolkit` 2.0.0 → 2.0.1
- **#13 — `agents/figma-faithful-reviewer.md`** `git diff main..HEAD` now resolves the configured base branch from repo-local config (default `main`).

## v2.0.2 — generalization-audit fixes: base/prefix generalization (Wave 1)

### `dev-pipeline` 2.0.1 → 2.0.2

- **#8 — executed stage bash hardcoded `main` + `claude/acme-` despite config `baseBranch`/`branchPrefix`.** Branch creation and verification disagreed about the base on the same run for any consumer whose mainline ≠ `main` or branch prefix ≠ `claude/acme-` (e.g. a `develop`-based, `team/`-prefixed repo). Threaded one shared resolution idiom — `PREFIX = tracker.branchPrefix // "claude/acme-"`, `BASE = state field // host(path==".").baseBranch // "main"` (the model verifyctl already uses) — through the executed blocks of **Stage 1** (outer-loop slice branch/base), **Stage 2** (single-PR fallback, resume-guard glob + `$BRANCH_PREFIX`, mainline cut-from-`origin/<base>` discriminator, worktree dir name now the branch basename `${BRANCH##*/}` instead of an `acme-` literal; **Stage 10** cleanup removes the worktree at the persisted `worktreePath` rather than reconstructing the `acme-` literal, which would orphan a non-default consumer's worktree), **Stage 5** (mutation-gate range base — a wrong base silently emptied the changed-file set and waived the blocking gate), and **Stage 9** (stale-branch freshness gate + `--base` PR target). Extended `check-config-shadowing.sh` to assert `tracker.branchPrefix` + `baseBranch` are read per owning stage, with a new selftest strip-case, so the class can't regress. Defaults reproduce prior behavior byte-for-byte (verified against empty and `main`-based configs).

## v2.0.1 — generalization-audit fixes

Consumer-generalization fixes from the v2.0.0 audit. Patch-level: no schema change, `configVersion` stays `const 1`, all defaults reproduce prior behavior.

### `dev-pipeline` 2.0.0 → 2.0.1

- **#3 — Stage-6 verifyctl path rot (breaks every de-vendored consumer + blocked dogfooding).** Stage 6 resolved `verifyctl.sh` via the git-common-dir idiom, which points at the **consumer repo root** — but `verifyctl.sh` ships in the plugin checkout, so the path was nonexistent for every de-vendored consumer. Now anchored to `${CLAUDE_PLUGIN_ROOT}/skills/run/verifyctl.sh` (the resolution SKILL.md pre-flight already uses for `config-lint.sh`), with a `statectl.sh`-sibling fallback. Swept the same class across the executed stage blocks: `claim-issue.sh` (Stage 1), `max-pushed-slice.sh` (Stages 1/2), `plan-lint.sh` (Stages 3/4), `bot-commit.sh` (Stages 3/6), and the SKILL.md pre-flight onboarding hints — all now `${CLAUDE_PLUGIN_ROOT}`-anchored instead of CWD-relative.

## v2.0.0 — "the extensible core"

The de-orged, extensible core: a genuinely generic marketplace + the Extension Contract v1. Semver-major.

**Run the pipeline with `/dev-pipeline:run <issue>`** — the `dev-pipeline` plugin's flagship `run` skill (plugin = namespace, skill = action; consistent with the other toolkits).

### Extension Contract v1 (all optional; defaults reproduce v1 behavior byte-for-byte)
- **EP-1 `stageParams`** — stage-prose constants promoted to config (`planFilePattern`, `requiredLabels`,
  `visualCapture{baseUrl,devServerCommand,smokeRoutes,viewports,triggerGlobs}`, `formatGlob`). New lockstep
  validator `check-config-shadowing.sh` guards against a published-but-unread key.
- **EP-2 `commands.<repo>.extraLanes`** — additive, blocking verify lanes; run after the SUITE trio, `when`-glob
  gated, results under namespaced `ext:<name>` keys, `failureClass` from the existing closed taxonomy. No advisory mode.
- **EP-3 extension-file manifest + `check-extensions.sh`** — fail-closed lint of `.claude/second-shift/` against a
  shipped manifest (a typo'd `blocker-mutants.md.md` is loud). Companion/repo-local extensions declared in a
  `.known-extensions` allowlist.
- **EP-4 named-agent `modelOverrides`** — the mutation executor is now the logical agent `mutation-executor`,
  its tier overridable via `reviewers.modelOverrides`. `check-model-tiers.sh` asserts the lookup.
- **EP-5 companion packs** — the org-overlay distribution contract (two-pin model, namespaced agents/workflows,
  `.known-extensions` vendoring). See `docs/extending.md`.
- **EP-6 `stageWorkflows`** — register a blocking Workflow as a gate-owned stage sub-step; new closed reason
  `ext-workflow-failed`; `ext:`-namespaced state only. **EP-7 `implementDelegates`** — route Stage-5 work items to
  a delegate agent; output flows through the unchanged scope + downstream gates.
- **EP-8 `planGates`** — additive Stage-4 plan-review gates: register a plan-reviewer agent that runs after the
  built-in plan gates; additive-only (a `block` maps to `plan-reviewer-block`, never waives a gate). Completes the
  additive-gate symmetry: `planGates` (Stage 4) · `extraLanes` (Stage 6) · `reviewers.add` (Stage 8).
- New consumer guide **`docs/extending.md`**; `extension-points.md` is its field reference; the disposition test
  is codified in `context-model.md`.

### Design-provider axis (breaking)
- **`gates.figma` → top-level `design: { provider: "figma" | "claude-design" }`** (key absent = design fidelity off).
  The **figma** adapter is now internalized as a first-class provider (Stage 1/3/4/5/8), no longer consumer glue.

### De-org: removals (capabilities move, they don't disappear)
- **`skills/playwright-cli` removed** from design-toolkit → restore repo-local under `.claude/skills/playwright-cli/`.
- **api-test tier removed** (`api-test-{coder,reviewer,plan-reviewer}` + `api-testing` skill + `api-tests.mjs` +
  `gates.apiTests`) → re-attach as a companion pack via EP-6/EP-7 + `.known-extensions`.

### Genericization (stack specifics move to `review-context.md`)
- **db-reviewer** engine-agnostic (relational + document stores); **pipeline-reviewer** queue-agnostic;
  **performance / complexity / maintainability / test-coverage** reviewers stack-neutral; **design-faithful**
  reads its stack from `design-tokens`; **intake-toolkit** honors `tracker.type` (github default + jira deltas).
- `plugin.json` corrected: design-faithful / figma-faithful are the **claude-design / figma provider adapters**
  (dropped the false "(generic)" label on design-faithful).

### Fixes
- **`paths.plansDir` is now honored** by Stage 3 (was published but ignored — the config-drift defect).
- Base-branch, format-glob, viewport, and label constants routed through config (EP-1) instead of hardcoded.
- De-anonymization: removed a shipped private-repo inventory, real GitHub App identifiers, and domain-fingerprint
  substance from the stock and its examples.
- `pipeline-doctor.sh` locates sibling-plugin selftests in both the monorepo and the version-keyed install-cache
  layout (previously reported spurious FAILs from the cache; the checks always passed).

### v1 → v2 migration (consumers)
1. Bump the marketplace `ref` and each `plugin.json` version pin to `v2.0.0`.
2. **`gates.figma: true` → `design: { provider: "figma" }`** — **except** a Claude-Design (DesignSync) shop, which
   is **`design: { provider: "claude-design" }`** (the old `gates.figma` flag did not imply figma).
3. **`gates.apiTests`**: remove; carry the api-test tier as a companion pack / repo-local agents+workflow and wire
   it via `implementDelegates` + `stageWorkflows`, declaring `api-testing/*.md` in `.claude/second-shift/.known-extensions`.
4. If you relied on `design-toolkit:playwright-cli`, restore it repo-local under `.claude/skills/playwright-cli/`.
5. Declare your stack in `.claude/second-shift/review-context.md` (database engine/ORM, queue broker, FE stack,
   toolchain) so the now-generic reviewers keep their prior review depth.
6. If you set `paths.plansDir`, note it is now honored — plans move to that directory.

## v1.1.1 and earlier
Pre-extensible-core history (per-plugin evolution) was not carried over in the 2026-07 tree recreation — v2.0.0 is the earliest commit in this repository's history.
