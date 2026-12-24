# Task plan

## 1. The declarations

- [ ] 1.1 Walk the declared names of the shipped manifests: what each plugin brings in, that each name is in the marketplace, and that the lockfile lists each one (scripts/committed-config-selftest.sh) [AC-1] [AC-2] [AC-5]
- [ ] 1.2 Declare the plugins that dev-pipeline and intake-toolkit need (plugins/dev-pipeline/.claude-plugin/plugin.json, plugins/intake-toolkit/.claude-plugin/plugin.json)

## 2. The install texts

- [ ] 2.1 Onboard Step 8 and the CONTRIBUTING snippet print the shorter install and look once more for a missing plugin (plugins/second-shift/skills/onboard/SKILL.md)
- [ ] 2.2 README: the join section, the end of step 3, the missing-plugin row and the dev-pipeline row (README.md)
- [ ] 2.3 Docs: the manual install, the install bullet and the declared arrows (docs/onboarding.md, docs/team-rollout.md, docs/namespaces.md)
- [ ] 2.4 The consent note, both copies (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)

## 3. Text that became false

- [ ] 3.1 The comments that no plugin declares a dependency, or that the lane runs with any plugin off (plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [ ] 3.2 The opt-out texts say that dev-pipeline needs both toolkits turned on (README.md, docs/team-rollout.md, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)
- [ ] 3.3 Cases for the opt-out line of each toolkit, and for the unchanged line of another plugin (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [ ] 3.4 The opt-out line of doctor names the plugins that need the toolkit, and the way out (plugins/second-shift/skills/doctor/tools/doctor.sh)
