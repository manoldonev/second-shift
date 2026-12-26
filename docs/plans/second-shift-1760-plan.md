# Plan — no hook on ordinary commands in a consumer's session

## 1. The two doctor checks

- [ ] 1.1 Replace the section scenarios with one for qa-context.md headings and one for added reviewers, and drop the review-toolkit lookup (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [ ] 1.2 Add both checks and remove the call to the section lint (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 2. The two lints of this repo's own files

- [ ] 2.1 Move the model-tier suite and its fixtures, and drop the cases of removed code (scripts/check-model-tiers-selftest.sh, scripts/fixtures/model-tiers)
- [ ] 2.2 Move the model-tier lint and reduce it to one plugins folder (scripts/check-model-tiers.sh)
- [ ] 2.3 Move the emit-deadline suite and drop the install-cache cases (scripts/check-emit-deadline-selftest.sh)
- [ ] 2.4 Move the emit-deadline lint and reduce its default roots to this repo's agents (scripts/check-emit-deadline.sh)

## 3. Removals

- [ ] 3.1 Delete the type-check hook, its suite and the hooks file (plugins/dev-pipeline/hooks, plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh)
- [ ] 3.2 Delete the reviewer registry gate, its suite and fixtures, the tool guard with its suite, the section lint with its suite and catalog, and the hooks file (plugins/review-toolkit/hooks, plugins/review-toolkit/scripts)
- [ ] 3.3 Remove the lockstep markers that lost their second site (plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/dev-pipeline/tools/config-lint-selftest.sh)
- [ ] 3.4 Update the list of slow suites (tools/slow-suites.txt)

## 4. Skills, comments and release text

- [ ] 4.1 Let onboard run doctor for qa-context.md, and take the lint out of the scaffold (plugins/second-shift/skills/onboard/SKILL.md, plugins/second-shift/skills/onboard/tools/scaffold-review-context.sh)
- [ ] 4.2 Correct the skills, agents and comments that name a removed part (plugins)
- [ ] 4.3 Remove the section catalog item from the release checklist (scripts/derive-release-selftest.sh, scripts/derive-release.sh, docs/releasing.md, .github/workflows/release-pr.yml)

## 5. Docs

- [ ] 5.1 Correct the inventory of hooks (README.md, .claude/SECOND-SHIFT.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md)
- [ ] 5.2 Correct the reference docs (docs/extension-points.md, docs/extending.md, docs/testing.md, docs/namespaces.md, docs/onboarding.md, docs/config-schema.md, schema/second-shift.config.schema.json)
- [ ] 5.3 Write the migration notes (docs/migrations/README.md, docs/migrations/v2-to-v3.md)
