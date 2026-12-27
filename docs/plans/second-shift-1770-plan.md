# Task plan: one version for all plugins, and the changelog in the GitHub releases

## 1. The derivation

- [x] 1.1 Prove one version for every plugin, the levels, the entries in the notes and the heading of a removed plugin (scripts/derive-release-selftest.sh)
- [x] 1.2 Write one version, move the entries into the release notes, and drop the max rule, the scopes, the stamps and the absorbed section (scripts/derive-release.sh)

## 2. The gates

- [x] 2.1 Prove that a version edit is refused alone and beside a workflow edit, and drop the stamp cases (scripts/derive-release-selftest.sh)
- [x] 2.2 Drop the changelog and stamp rows (scripts/check-frozen-files.sh)
- [x] 2.3 Delete the bump check with its suite and the migration-document gate with its cases (scripts/check-plugin-version-bumps.sh, scripts/check-plugin-version-bumps-selftest.sh, scripts/check-configversion-migration-doc.sh)

## 3. The workflow

- [x] 3.1 Run the step of the base check against a fake gh, and drop the scope cases (scripts/check-workflows-selftest.sh)
- [x] 3.2 Skip the sweep on the release pull request always, and drop the scope job and the release gates job (.github/workflows/ci.yml)

## 4. The readers of the stamp

- [x] 4.1 Expect the version of plugin.json (plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/tools/verdict-join-selftest.sh)
- [x] 4.2 Read plugin.json (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/verdict-join.sh, plugins/dev-pipeline/skills/review/SKILL.md, plugins/review-toolkit/skills/review-lead/SKILL.md, plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 5. Files and docs

- [x] 5.1 Delete the changelog and the six stamps (CHANGELOG.md, plugins/*/.claude-plugin/release)
- [x] 5.2 Point the docs and comments to the GitHub releases (CLAUDE.md, README.md, docs/releasing.md, docs/team-rollout.md, docs/migrations/README.md, docs/testing.md, .github/workflows/release-pr.yml, .github/workflows/release-publish.yml, scripts/check-changelog-trailer.sh)
