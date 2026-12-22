# Task plan — Consumers follow the latest release through Claude Code's own marketplace auto-update

## 1. Auto-update state in doctor

- [ ] 1.1 Scenarios for the off, on, hidden and environment-variable states of a following repo (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-1] [AC-2] [AC-3]
- [ ] 1.2 Scenarios for the four unknown states and for the file locations (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-4] [AC-5]
- [ ] 1.3 Resolve the files, the following-repo test and the auto-update line (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 2. Installed versions against the newest release

- [ ] 2.1 Scenarios for an older, equal and newer install, the fix by scope and by registration, and a failed lookup (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-6] [AC-7]
- [ ] 2.2 Scenarios for both WARNs in a repo on stable, and for no line and no lookup in a pinned repo and a repo on main (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-8]
- [ ] 2.3 Case for the gh override (plugins/second-shift/skills/onboard/tools/pin-resolve-selftest.sh)
- [ ] 2.4 Take the gh command from the environment (plugins/second-shift/skills/onboard/tools/pin-resolve.sh)
- [ ] 2.5 Look up the newest release and compare the installed plugins (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 3. Upgrade recipe and docs

- [ ] 3.1 Assertions on the release notes for a following and a pinned repo (scripts/derive-release-selftest.sh) [AC-9]
- [ ] 3.2 Rewrite the recipe for the two cases (scripts/derive-release.sh)
- [ ] 3.3 Say what doctor reports for a following repo (docs/team-rollout.md)
