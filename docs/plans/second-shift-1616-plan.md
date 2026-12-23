# Task plan: remove audit-toolkit, the run limits and paths.runtimeData

## 1. The plugin and the repo's own files

- [ ] 1.1 The marketplace list and `plugins/` name the same plugins, `renames` maps the removed plugin to null, and the lockfile names only listed plugins (scripts/committed-config-selftest.sh) [AC-1]
- [ ] 1.2 Delete the plugin, its marketplace entry, its lockfile, `ci.yml` and baseline rows, and add the `renames` map (plugins/audit-toolkit, .claude-plugin/marketplace.json, .claude/second-shift.lock.json, .github/workflows/ci.yml, scripts/no-archeology-baseline.tsv)
- [ ] 1.3 Delete the mentions in the docs, both consent docs, onboard and the intake stages (README.md, docs, plugins/second-shift, plugins/intake-toolkit)

## 2. Release derivation and the frozen-files check

- [ ] 2.1 A deleted plugin gets a "removed" section and no version, a release with only a deletion works, and the frozen-files check accepts only a whole deletion (scripts/derive-release-selftest.sh) [AC-3]
- [ ] 2.2 Teach `derive-release.sh` a removed plugin (scripts/derive-release.sh)
- [ ] 2.3 Accept a whole deletion (scripts/check-frozen-files.sh)

## 3. Doctor

- [ ] 3.1 One retired WARN with the steps that apply, no install or update advice, exit 0, and the other plugins still compared (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-2]
- [ ] 3.2 Clean the fixtures of the suites that do not need the plugin (plugins/second-shift/skills/doctor/tools, plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh)
- [ ] 3.3 Report and skip a retired plugin (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 4. Config schema, config-lint and onboard

- [ ] 4.1 config-lint rejects each removed key by name, `null` included, and prints no second line for it (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-4]
- [ ] 4.2 The schema defines neither key (scripts/committed-config-selftest.sh) [AC-4]
- [ ] 4.3 Onboard's comparison lists the dropped keys as retired and still protects a sibling (plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh) [AC-4]
- [ ] 4.4 Remove the keys and reject them by name (schema/second-shift.config.schema.json, plugins/dev-pipeline/tools/config-lint.sh, plugins/dev-pipeline/tools/check-config-shadowing.sh)
- [ ] 4.5 Retire the keys in the comparison (plugins/second-shift/skills/onboard/tools/config-diff-guard.sh)

## 5. The run

- [ ] 5.1 An old `run` block changes nothing and is not named, a variable still changes a limit, and a bad variable is refused by its own name (plugins/dev-pipeline/skills/run/run-queue-selftest.sh) [AC-5]
- [ ] 5.2 A config that names data folders ends like one that does not: the worktree goes, untracked files are archived, and the run says nothing about the key (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-6]
- [ ] 5.3 Messages name the variable (plugins/dev-pipeline/skills/run/run-judge-selftest.sh, plugins/dev-pipeline/skills/run/run-servers-selftest.sh, plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [ ] 5.4 Delete the config reads and the data-folder guard (plugins/dev-pipeline/skills/run/run.sh)

## 6. Docs

- [ ] 6.1 The migration sections and the texts that name a removed key (docs/migrations, docs, README.md, plugins/dev-pipeline/skills/run/SKILL.md)
