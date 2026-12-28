# Releasing

A consumer that follows `stable` with auto-update, the onboard default, takes every release
within minutes; a pinned consumer upgrades by a deliberate PR. So every release must be safe to
take unattended, and make that PR easy to open and easy to trust.

**The version and the release notes are derived at release time, not written in feature PRs.**
A feature PR never touches `plugins/*/.claude-plugin/plugin.json` `version` or
`.claude-plugin/marketplace.json` `metadata.version` — CI rejects it (`scripts/check-frozen-files.sh`). Both hold the
one version of the release, computed by [`scripts/derive-release.sh`](../scripts/derive-release.sh) from conventional
commit types and changed paths, and land on an accumulating **release PR**.
`/dev-pipeline:run` puts it on the PR body's `built-by:` line and the verdict's `reviewed-by:` line, `/dev-pipeline:review` on its verdict's `reviewed-by:` line, a standalone review-lead on its report's `reviewed-by:` line, shakedown on its PR comment's `verified-by:` line, and frame-compare on the `compared-by:` line of the crop comment it posts after the operator's yes.

## The flow

1. **Feature PRs merge to `main` as squashes**, each carrying a `Changelog:` trailer in a
   commit body (or the explicit `Changelog: none` opt-out). CI enforces the trailer on any
   PR touching `plugins/**` (`scripts/check-changelog-trailer.sh`). The first sentence of the
   trailer is the change's point under What is new. Each `Migration:` is one row of the What to do table,
   in the form `if you <case> -> <action>`, with at most 200 characters:

   ```
   fix(dev-pipeline): a mis-shaped setup lane must be loud, not a false green

   Changelog: config-lint now rejects a non-object lanes[]/extraLanes[] entry.
     Migration: if you have a string such as `"npm ci"` in lanes[] -> write
     `{"name":"install","commands":["npm ci"]}`.
     Migration: if you generate the config -> update the generator too.
   ```

   Write one `Migration:` for each case. A wrapped line is fine, as long as it is indented and no
   blank line comes before it. `Migration: none` (any case, one trailing period allowed) means that
   nobody has to act. CI refuses every other text, in every commit of the PR, because the squash
   keeps every message. To repair one, run `git commit --amend`, or reword the older commit.

   A `BREAKING CHANGE:` footer is the major-bump signal. The page shows its text only when the
   commit has no migration. A migration in another form that is already on `main` stands as a note
   under the table. Trailers are extracted **grep-anywhere**, not via `git interpret-trailers`: this repo's
   squash prefill is `COMMIT_MESSAGES` (bodies are concatenated), and git only recognizes
   trailers in the final paragraph — so a mid-body trailer must still count.

2. **Every push to `main` re-derives the release PR** (`.github/workflows/release-pr.yml`).
   It computes which plugins changed (from paths under `plugins/<name>/`, never the commit
   scope), the version (the highest level of the commits that touch a plugin, applied to the
   previous release version), and the pinned-ref doc example. Every plugin takes the version, also one
   that did not change. The release PR also deletes the finished decision records and plans in
   `docs/plans/`; [`docs/plans/README.md`](plans/README.md) says how to find one again.
   `release:` commits are excluded from the derivation. A commit's level: a
   breaking commit (`BREAKING CHANGE:` footer or `type!:`) → major, `feat` → minor, else patch.

   A plugin of the last release that has no manifest now is removed. Its commits count for the
   version and stand on the page. A plugin that was added and removed since the last release
   counts as no change.

3. **Human judgment lands on the release PR** — see the checklist it renders into its own
   body. Wrong migration prose is corrected in the GitHub release after publishing, because the notes
   come from the commits. Edits to files, such as a plugin rename, go on the branch. **Land
   those edits late** — after the last feature merge. The `release/next` branch is
   bot-owned: every re-derive regenerates it wholesale and force-pushes. Superseded human
   commits get a loud comment naming the previous head, which stays reachable from the PR
   history, but re-applying them is manual.

   Look for a PR of this release that removes or narrows another one. The rows of the older one
   are wrong on the page: write the corrections before the merge, and make them right after
   publishing.

4. **Merging the release PR tags and publishes** (`.github/workflows/release-publish.yml`):
   it creates `vX.Y.Z` on the merge commit and the GitHub Release together, with the body
   in four parts: What to do ("Nothing to do." when no commit asks for anything), Upgrade, What is
   new, and All changes, a folded list with one line for each commit that touched a plugin. The
   release PR body shows the same What to do part. To print the page before the merge, run
   `bash scripts/derive-release.sh release-notes` on `main`.
   `/second-shift:onboard` resolves `releases/latest` — cutting the Release IS the publish
   step. The same job then force-moves the `stable` tag to the release commit: repos
   that follow `stable` pick up releases and never unreleased `main`.
   Release-tag discovery in the scripts matches `v[0-9]*` only, so `stable` is never read
   as the previous release.

There is no `/release` skill — the derivation is automated and the human checklist is
rendered into the release PR body, so a runbook skill would only be a third copy of this
document. The whole maintainer surface is:

```bash
# 1. Find (or force a fresh re-derive of) the release PR:
gh pr list --head release/next --state open --json number,title,url
gh workflow run release-pr.yml          # only if none is open, or to re-derive on demand

# 2. Resolve the checklist in the PR body, merge it (merging tags + publishes), then verify:
bash plugins/second-shift/skills/onboard/tools/pin-resolve.sh manoldonev/second-shift \
  dev-pipeline review-toolkit intake-toolkit design-toolkit audit-toolkit second-shift
# expect: refSource "release", ref = the new tag, every plugin at the version of the tag

# 3. Refresh this machine's plugin state:
#    /second-shift:local-dev-refresh
```

**Never hand-edit versions (plugin or marketplace).** On a feature branch CI rejects it
(`check-frozen-files.sh`); on the release branch the next re-derive erases it.

## Gates

| Gate | Where | What it enforces |
| --- | --- | --- |
| `check-frozen-files.sh` | every PR except `release/next` | no `plugin.json` version or marketplace `metadata.version` edits; the deletion of a whole plugin passes |
| `check-changelog-trailer.sh` | every PR except `release/next` | a `plugins/**` PR carries `Changelog:` or `Changelog: none`, and each `Migration:` is `none` or `if you <case> -> <action>` with at most 200 characters |
| `release-base-swept` | the release PR only | main's push run is green at the commit the branch was cut from; the release PR runs no selftest sweep of its own |

## Things the derivation does NOT decide

- **Plugin renames: never silently.** Use the official marketplace.json **`renames` map**
  (supported since Claude Code v2.1.193; append-only — `"old-name": "new-name"`, or `null`
  for a retirement) AND disclose the rename in the Release notes; consumer repos migrate in
  their own PR.

It is rendered as a checklist item in the release PR body; resolve it there before merge.

## Consumers tracking `main`

A registration pinned to `main` (rather than a release tag) **stops seeing updates
mid-cycle**: between releases, main's content moves but `plugin.json` versions do not, and
`claude plugin update` is keyed on the version string, so it reports "already at the latest
version". The staleness window is however long the release PR stays open. The escape is
uninstall + reinstall (which re-reads content, not the version key) — see
`/second-shift:local-dev-refresh`. Tag-pinned consumers are unaffected: they read the same version fields, just written at a different time.

## One-time setup

The release workflows author the release PR with a **GitHub App token**, not the default
`GITHUB_TOKEN` — events caused by `GITHUB_TOKEN` do not trigger workflows, so a
default-token PR would get no CI and the required check would never report. Configure two
repo secrets for an App with `contents: write` + `pull_requests: write`:

- `RELEASE_APP_ID`
- `RELEASE_APP_PRIVATE_KEY`

`release-pr.yml` fails loud with this pointer when they are absent.

## Rollback

Consumers revert their upgrade PR. This works because catalog entries at the reverted tag
still resolve and the install cache is keyed by version string. The commands for a machine that already
upgraded are in [team-rollout.md → Rollback](team-rollout.md#rollback). An in-flight release PR can
simply be closed — it holds no state outside git.
