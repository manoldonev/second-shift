# Task plan — audit-toolkit returns with a sweep of the session transcripts

## 1. The sweep script

- [ ] 1.1 Suite: start kinds, digest fields, operator words, unknown fields, the sweep's own sessions (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-4]
- [ ] 1.2 Suite: one case for each masking kind, with values built at run time (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-5] [AC-12]
- [ ] 1.3 Suite: repo, organization and ticket names, common words, stable stand-ins, pointers (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-6]
- [ ] 1.4 Suite: the blind-prompt detector, and its sentences against the two prompt files (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-7]
- [ ] 1.5 Suite: permission denials by reason and command shape (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-8]
- [ ] 1.6 Suite: coverage counts, broken lines, no match, where the sweep writes (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-9] [AC-10] [AC-11]
- [ ] 1.7 Suite: the period, benchmark sessions, the read-first list (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-33] [AC-34] [AC-35]
- [ ] 1.8 The script (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [ ] 1.9 The skill and the plugin manifest (plugins/audit-toolkit/skills/sweep/SKILL.md, plugins/audit-toolkit/.claude-plugin/plugin.json)

## 2. The plugin is no longer retired

- [ ] 2.1 The marketplace test: the plugin is listed, `renames` does not name it, and the sweep knows every plugin (scripts/committed-config-selftest.sh) [AC-1]
- [ ] 2.2 The marketplace entry (.claude-plugin/marketplace.json)
- [ ] 2.3 The doctor test: a missing audit-toolkit gets the ordinary finding (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-2]
- [ ] 2.4 Remove the retired-plugin code (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 3. Docs

- [ ] 3.1 The migration note (docs/migrations/v2-to-v3.md, docs/migrations/README.md)
- [ ] 3.2 The privacy text (docs/privacy.md)
- [ ] 3.3 The install command, the namespace rule and the release command (README.md, docs/onboarding.md, docs/namespaces.md, docs/releasing.md)
