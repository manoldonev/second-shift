# Team rollout

How second-shift goes from your machine to the whole team. It assumes you onboarded the repo with
`/second-shift:onboard` and ran one ticket end to end (the [README's Get started](../README.md#get-started)).

## Day 0 — you

1. Merge the PR with what onboard wrote ([README step 3](../README.md#3-onboard-the-repo)). If you
   accepted the unclaim workflow on a GitHub tracker, it is in that PR too, and it writes
   (`issues: write`). Its own `permissions:` block grants that, so no repo setting has to change.
2. Paste the CONTRIBUTING snippet onboard printed.
3. Run one ticket end to end before inviting the team.

A BE/FE pair onboards each repo on its own:
[onboarding.md → Pair repos](onboarding.md#pair-repos-befe-under-the-pipeline).

## Every engineer — first contact

Clone, open in Claude Code, and accept the **trust dialog**: the repo's settings register the
marketplace. The settings list no plugins, so there are no install prompts. Two things worth knowing:

- Read `.claude/SECOND-SHIFT.md` and the page it links to first. They say what installs and which
  hooks run, so the trust prompt is an informed decision.
- Install the lockfile's plugins at user scope (`claude plugin install <plugin>@second-shift`),
  never `--scope project`, which writes into the shared settings. Installing `dev-pipeline` also
  installs `review-toolkit` and `intake-toolkit`. Then run `claude plugin list` once more: a plugin
  that is still missing, for example from an older release, gets its own install command, unless a
  settings file turns it off. With no second-shift plugin installed, each session start prints a line
  that says so; `/second-shift:doctor` prints the full diagnosis. Restart the session after installing.

When the repo's CONTRIBUTING file has a "second-shift toolkit" section with a message to paste, paste
it into Claude Code instead of installing by hand: the session shows the install commands and runs
them after your yes.

The same path, step by step: [README](../README.md#joining-a-repo-that-already-uses-it).

## Personal opt-out (sanctioned)

Put `"<plugin>@second-shift": false` in `.claude/settings.local.json`. That file is yours
(gitignored). Project settings take precedence over user settings, so a **user-scope** `false`
cannot override the project's enable; local scope is the right lever. The uninstall dialog's
"disable for you alone" writes exactly this. Never edit the shared `.claude/settings.json` for a
personal preference. Doctor notes what you opted out of, once.

Keep `review-toolkit` and `intake-toolkit` on wherever `dev-pipeline` is on: it needs both, and Claude
Code reports a dependency error on it when one is off. `intake-toolkit` needs `review-toolkit` in the
same way. To turn `review-toolkit` off, turn the other two off as well.

## Upgrades

A repo that follows `stable` with auto-update, the onboard default, needs no upgrade PR: each
engineer's plugins update in the background within minutes of a release, and `/reload-plugins`
applies them to a running session. In such a repo `/second-shift:doctor` warns
about each installed plugin that is older than the newest release, with the commands that update it.
That does not change its exit code.

The rest of this section is for a pinned repo. Plugins install at user scope, so a pin holds per machine, not per repo: one machine has one copy of each plugin, and two repos pinned to different releases cannot both match it.

One PR bumps the `ref` in `.claude/settings.json` **and** `.claude/second-shift.lock.json`
together; doctor flags a PR that bumps only one. After it merges, each engineer runs
`/second-shift:local-dev-refresh`, which updates the marketplace and every installed plugin and
prints the before → after versions. By hand: `claude plugin marketplace update second-shift`, then
`claude plugin update <plugin>@second-shift` per plugin (`install` does nothing when a plugin is
already installed). Restart the session afterwards.

Across a major, read the release's page in the
[GitHub releases](https://github.com/manoldonev/second-shift/releases) and [`migrations/`](migrations/README.md)
before merging: a breaking change can need a repo-side step no tool does for you.
`/second-shift:doctor` names the leftovers it can detect.

A repo whose lockfile tracks `main` (plugin versions `latest`) gets no upgrade PR: each engineer
runs `/second-shift:local-dev-refresh` when they want the current tip.

- **Pinned repos:** auto-update does nothing on a release tag, which never moves. To take
  releases without upgrade PRs, switch the repo to `"ref": "stable"` with `"autoUpdate": true`
  (re-run `/second-shift:onboard`).
- **Your own machine:** in a repo that follows `stable`, doctor FAILs when this machine's
  marketplace registration is frozen on a release tag, since its plugins never update; re-point it
  in place with `claude plugin marketplace add manoldonev/second-shift@stable`. A registration on
  another moving ref (`main` on the maintainer's machine) is a WARN: it updates, ahead of the repo.
  In a pinned repo, a user-level registration without a `ref` overrides the project pin on that
  machine only. Doctor warns about it; teammates are unaffected. If you
  realign it, remove, re-add and reinstall in one sitting: removing a marketplace from its last
  scope uninstalls all its plugins.

## Rollback

Revert the upgrade PR. Then each engineer who already upgraded points this machine's registration at the
old release with `claude plugin marketplace add manoldonev/second-shift@<old ref>`, and runs
`claude plugin update <plugin>@second-shift` per plugin. Doctor does not compare installs with a pin.

## Removing it

One PR deletes the files onboard wrote (plus the unclaim workflow, if you took it). Then, on each
machine, `claude plugin uninstall <plugin>@second-shift` per plugin and
`claude plugin marketplace remove second-shift`. The labels, the PRs and the `second-shift/review`
and `second-shift/risk` statuses stay; drop `second-shift/review` from branch protection if you required it.

## Managed settings

Orgs that need central control use managed settings (MDM): force-enable the bundle with managed
`enabledPlugins` (managed scope wins over everything), allowlist marketplaces with
`strictKnownMarketplaces`, ban them with `blockedMarketplaces`, and name the internal owner in the
trust dialog with `pluginTrustMessage`. A managed `enabledPlugins: false` is an org-wide ban.

## What is a gate here

Anything that depends on a plugin each engineer can decline is **fast local feedback, not a
gate**. The gate of record is server-side: required CI on your own checks, branch protection, and
a human merging every PR. second-shift never merges its own work.

It adds one server-side signal you can require: every verdict is posted as the
`second-shift/review` commit status on the commit it reviewed, `success` for approve and `failure`
for needs-work, linking the verdict comment. A commit pushed after the review has no status. To
require it, add `second-shift/review` to the default branch's required status checks (branch
protection or a ruleset); it appears in the picker once a run has posted it. Onboard never writes
protection rules.
Only a PR that the lane built gets this status: any other PR never gets it, also when you review it
with `/dev-pipeline:review`, so a rule that requires it blocks that PR.
The run posts it with your own `gh` login, and anyone with write access to the repo can post it
too, so treat it as a signal, not proof.

Each review also gives the PR a risk level, `critical`, `high`, `normal` or `low`, with a reason. Risk
is what the change can break and how hard it is to undo, not its size. `critical` means that the PR lets
an outsider do something that they must not do. The level itself blocks nothing. The finding behind a
`critical` level does: it is a blocker until the code is fixed, the finding is proved wrong, or a row of
the decision record that you decided yourself allows the access.

- The `second-shift/risk` commit status holds the level and the reason of that review. It is always
  `success`. A commit pushed after the review has none, so do not require it.
- The `risk:critical`, `risk:high`, `risk:normal` or `risk:low` label holds the highest level so far. A
  later review never lowers it. To mark a PR high yourself, add `risk:high`. The run creates a missing label.
