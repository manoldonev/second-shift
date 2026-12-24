# Plan: onboarding finds Maven and Gradle builds at any depth

The new grill cases sit in a suite of their own, because the present grill suite runs for minutes.

## 1. Detection

- [ ] 1.1 Cases for deep builds, wrappers, modules, Android, test-only folders and undrafted builds (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-1]
- [ ] 1.2 Find builds at any depth, pick the wrapper, and emit `undraftedBuilds` (plugins/second-shift/skills/onboard/tools/detect.sh)
- [ ] 1.3 Cases for a pom that runs the npm build, by phase, goal and place in the pom (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-8]
- [ ] 1.4 Leave the npm part out of `build` when the root pom runs it (plugins/second-shift/skills/onboard/tools/detect.sh)

## 2. Grill

- [ ] 2.1 Cases for the builds that T7 names, one by one (plugins/second-shift/skills/onboard/tools/config-grill-jvm-selftest.sh) [AC-1]
- [ ] 2.2 Run `detect.sh` once for T6 and T7, and judge each build alone (plugins/second-shift/skills/onboard/tools/config-grill.sh)
- [ ] 2.3 Cases for the classes that a Gradle `test` block excludes, and for a Maven build (plugins/second-shift/skills/onboard/tools/config-grill-jvm-selftest.sh) [AC-2]
- [ ] 2.4 Read the class patterns and leave the excluded classes out of the count (plugins/second-shift/skills/onboard/tools/config-grill.sh)
- [ ] 2.5 Cases for install steps (plugins/second-shift/skills/onboard/tools/config-grill-jvm-selftest.sh) [AC-11]
- [ ] 2.6 Skip an install step in T5 (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 3. Docs

- [ ] 3.1 State the new rules (plugins/second-shift/skills/onboard/SKILL.md, docs/onboarding.md, docs/config-schema.md, docs/testing.md)
