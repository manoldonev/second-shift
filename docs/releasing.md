# Releasing

A consumer that follows `stable` with auto-update, the onboard default, takes every release
within minutes; a pinned consumer upgrades by a deliberate PR. So every release must be safe to
take unattended, and make that PR easy to open and easy to trust.

**Versions and the CHANGELOG are derived at release time, not written in feature PRs.**
A feature PR never touches `plugins/*/.claude-plugin/plugin.json` `version`,
`plugins/*/.claude-plugin/release`, `.claude-plugin/marketplace.json` `metadata.version` or
`CHANGELOG.md` — CI rejects it (`scripts/check-frozen-files.sh`). All are computed by
[`scripts/derive-release.sh`](../scripts/derive-release.sh) from conventional commit types
and changed paths, and land on an accumulating **release PR**. `release` holds the release version that last bumped its
plugin; `/dev-pipeline:run` puts it on the PR body's `built-by:` line and the verdict's `reviewed-by:` line, `/dev-pipeline:review` on its verdict's `reviewed-by:` line, a standalone review-lead on its report's `reviewed-by:` line, shakedown on its PR comment's `verified-by:` line, and frame-compare on the `compared-by:` line of the crop comment it posts after the operator's yes.

## The flow

1. **Feature PRs merge to `main` as squashes**, each carrying a `Changelog:` trailer in a
   commit body (or the explicit `Changelog: none` opt-out). CI enforces the trailer on any
   PR touching `plugins/**` (`scripts/check-changelog-trailer.sh`). The trailer is where
   migration prose lives — it becomes the CHANGELOG bullet body, and a block with a real
   `Migration:` becomes the Release "What breaks" entry. `Migration: none` (the text from the
   label to the end of its block is `none`, any case, one trailing period allowed) is a no-op:
   the bullet keeps it, What breaks drops it. `none` followed by more prose is a real migration:

   ```
   fix(dev-pipeline): a mis-shaped setup lane must be loud, not a false green

   Changelog: config-lint now rejects a non-object lanes[]/extraLanes[] entry.
     Migration: a config using the undocumented string shorthand now fails
     config-lint. Rewrite ["npm ci"] as [{"name":"install","commands":["npm ci"]}].
   ```

   A `BREAKING CHANGE:` footer doubles as the major-bump signal and the migration prose. A
   breaking PR title scopes every plugin it breaks (`feat(dev-pipeline,review-toolkit)!:`):
   the major goes to the touched plugins the scope names.
   Trailers are extracted **grep-anywhere**, not via `git interpret-trailers`: this repo's
   squash prefill is `COMMIT_MESSAGES` (bodies are concatenated), and git only recognizes
   trailers in the final paragraph — so a mid-body trailer must still count.

2. **Every push to `main` re-derives the release PR** (`.github/workflows/release-pr.yml`).
   It computes which plugins changed (from paths under `plugins/<name>/`, never the commit
   scope), each plugin's bump level (max across that plugin's commits), the marketplace version (max level across all
   changed plugins applied to the previous release version), the CHANGELOG section, and the
   pinned-ref doc example. The release PR also deletes the finished decision records and plans in
   `docs/plans/`; [`docs/plans/README.md`](plans/README.md) says how to find one again.
   `release:` commits are excluded from the derivation. A commit's level for a plugin it touches:

   - `feat` → minor, else patch.
   - A breaking commit (`BREAKING CHANGE:` footer or `type!:`) → major for each touched plugin
     its subject scope names. The scope is comma-split, and each name must equal a `plugins/`
     directory, so `intake` names nothing. Its `**BREAKING:**` line renders only under those
     plugins; the other touched plugins take the type's level.
   - A breaking commit whose scope names no touched plugin (no scope, a verbless footer-only
     title, a scope like `ci`) → major for every plugin it touches.

   A plugin of the last release that has no manifest now is removed. Its commits count for the
   marketplace version and render under a "`<name>` removed" heading, and it gets no version. A
   plugin that was added and removed since the last release counts as no change.

3. **Human judgment lands on the release PR** — see the checklist it renders into its own
   body (migration prose, section-catalog breaking-class review, plugin renames). **Land
   those edits late** — after the last feature merge. The `release/next` branch is
   bot-owned: every re-derive regenerates it wholesale and force-pushes. Superseded human
   commits get a loud comment naming the previous head, which stays reachable from the PR
   history, but re-applying them is manual.

4. **Merging the release PR tags and publishes** (`.github/workflows/release-publish.yml`):
   it creates `vX.Y.Z` on the merge commit and the GitHub Release together, with the body
   assembled from `BREAKING CHANGE:`/`Changelog:` trailers ("Nothing breaks." rendered
   explicitly when there are none) plus the consumer upgrade recipe.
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

# 2. If `selftests (macos, bash 3.2)` is red on it, see "The macOS sweep before a release" below:
gh workflow run nightly-guards.yml --ref main

# 3. Resolve the checklist in the PR body, merge it (merging tags + publishes), then verify:
bash plugins/second-shift/skills/onboard/tools/pin-resolve.sh manoldonev/second-shift \
  dev-pipeline review-toolkit intake-toolkit design-toolkit audit-toolkit second-shift
# expect: refSource "release", ref = the new tag, per-plugin versions matching the tag

# 4. Refresh this machine's plugin state:
#    /second-shift:local-dev-refresh
```

### The macOS sweep before a release

A push to `main` runs no macOS selftest shard. The required check `selftests (macos, bash 3.2)` holds
the release PR until a full macOS sweep is green:

- **The release PR has derived changes only.** The check needs a green `nightly-guards` run at the
  `main` commit that the PR was cut from. It does not wait for one. When the last nightly run does not
  cover that commit, the check is red, which is normal. After the last feature merge, run
  `gh workflow run nightly-guards.yml --ref main`. When that run is green, run
  `gh run rerun <the release PR's ci run id> --failed`. The check's error line holds both commands.
- **The release PR has other changes, such as an edited script.** The PR runs the macOS shards itself.

The `ci:skip-macos` label does not pass this check on the release PR. If the label made the shards
skip, remove it and push again.

**Never hand-edit versions (plugin or marketplace) or `CHANGELOG.md`.** On a feature branch CI rejects it
(`check-frozen-files.sh`); on the release branch the next re-derive erases it.

## Gates

| Gate | Where | What it enforces |
| --- | --- | --- |
| `check-frozen-files.sh` | every PR except `release/next` | **hard:** no `plugin.json` version, `release` stamp, marketplace `metadata.version` or `CHANGELOG.md` edits; the deletion of a whole plugin passes. **advisory (warn-only, never fails):** announces a `.github/workflows/**` edit — the enforcer there is meant to be a server-side ruleset, not this script, which runs inside the very workflow it would freeze ([`pipeline-manifesto.md`](pipeline-manifesto.md) T0 note) |
| `check-changelog-trailer.sh` | every PR except `release/next` | a `plugins/**` PR carries `Changelog:` or `Changelog: none` |
| `check-plugin-version-bumps.sh` | the release PR only | every content-changed plugin's version string changed since the last tag (the version string is the update **cache key** — an unbumped plugin updates NOBODY); it does not check the bump level |
| configVersion migration-doc gate | the release PR only | a `configVersion` change ships `docs/migrations/vN-to-vN+1.md` (the contract in [`migrations/README.md`](migrations/README.md)) |

## Things the derivation does NOT decide

- **Section-catalog changes are breaking-class.** Adding, renaming, or tombstoning a row in
  `plugins/review-toolkit/scripts/section-catalog.txt` changes what
  `check-review-context-sections.sh` accepts. Check the new catalog against known-consumer
  `review-context.md` headings (propagation is pull-only, so a consumer only sees it on
  their next bump) and list any heading that would newly flag in the What-breaks body, with
  the rename command. A rename ships as a `deprecated-alias-of:` row (never a bare
  deletion) so the linter can print the exact fix instead of a bare failure.
- **Plugin renames: never silently.** Use the official marketplace.json **`renames` map**
  (supported since Claude Code v2.1.193; append-only — `"old-name": "new-name"`, or `null`
  for a retirement) AND disclose the rename in the Release notes; consumer repos migrate in
  their own PR.
- **A model default change is measured first.** Before `REVIEW_MODEL_DEFAULT`
  (`plugins/dev-pipeline/skills/run/run.sh`) or the tier table (`plugins/review-toolkit/model-tiering.md`)
  moves, run `plugins/review-toolkit/evals/code-review-bench-eval/run.sh` for the `lane-review`
  and `plain` arms on the `dev` set with the new model and append the rows. A release that changes a
  default without a row is a release nobody measured.

All three are rendered as checklist items in the release PR body; resolve them there before merge.

## Consumers tracking `main`

A registration pinned to `main` (rather than a release tag) **stops seeing updates
mid-cycle**: between releases, main's content moves but `plugin.json` versions do not, and
`claude plugin update` is keyed on the version string, so it reports "already at the latest
version". The staleness window is however long the release PR stays open. The escape is
uninstall + reinstall (which re-reads content, not the version key) — see
`/second-shift:local-dev-refresh`. Tag-pinned consumers (the lockfile + `/second-shift:doctor`
path) are unaffected: they read the same version fields, just written at a different time.

## One-time setup

The release workflows author the release PR with a **GitHub App token**, not the default
`GITHUB_TOKEN` — events caused by `GITHUB_TOKEN` do not trigger workflows, so a
default-token PR would get no CI and the release-PR gates would never run. Configure two
repo secrets for an App with `contents: write` + `pull_requests: write`:

- `RELEASE_APP_ID`
- `RELEASE_APP_PRIVATE_KEY`

`release-pr.yml` fails loud with this pointer when they are absent.

## Rollback

Consumers revert their upgrade PR. This works because catalog entries at the reverted tag
still resolve and the install cache is keyed by version string; doctor flags version-AHEAD
engineers symmetrically and prints the downgrade reinstall. An in-flight release PR can
simply be closed — it holds no state outside git.
