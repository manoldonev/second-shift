# Plan — onboarding detects a frontend in a subdirectory

## 1. Draft the subdirectory scripts

- [ ] 1.1 Test Gradle `backend/` beside npm `frontend/`: the joined `test`, its source with both files, and `lint` from the frontend alone (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-1]
- [ ] 1.2 Test Maven `server/` beside yarn `web/`: the joined `test` and the `--fix` and `--write` guards on `web/package.json`; test a pnpm `ui/` (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-2]
- [ ] 1.3 Test which manifests are read: a root with a read script, with `workspaces`, and with neither (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-5]
- [ ] 1.4 Test two manifests in directory order, and an ignored, a hidden and a test-only directory (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-6]
- [ ] 1.5 Test that a shell runs the command drafted for `my app`, `my api` (Gradle) and `my server` (Maven) in those directories, and that a yarn and a pnpm pin are in the source (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-9]
- [ ] 1.6 Give the script reader and its guards a directory, scan the subdirectories, and join their parts (plugins/second-shift/skills/onboard/tools/detect.sh)

## 2. Merge with the Makefile and the JVM build

- [ ] 2.1 Test a Makefile target with and without a JVM command, and a check with no target (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-7]
- [ ] 2.2 Test a root pom that runs the npm tests, beside one and beside two subdirectory test scripts (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-8]
- [ ] 2.3 Merge the Makefile target, the JVM command and the subdirectory scripts for each check (plugins/second-shift/skills/onboard/tools/detect.sh)

## 3. Report the stacks and the topology

- [ ] 3.1 Test the `js` entries of `stacks`, and `packageManager` with its source, with and without a lockfile (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-3]
- [ ] 3.2 Test the `monorepo` topology with its source, and the sibling checkout that wins over it (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-4]
- [ ] 3.3 Emit the `js` entries, the package manager and the topology source (plugins/second-shift/skills/onboard/tools/detect.sh)

## 4. Skill and guide

- [ ] 4.1 Describe the `js` stacks, the missing backend build, the install hint per directory and the design question (plugins/second-shift/skills/onboard/SKILL.md)
- [ ] 4.2 Describe the subdirectory frontend and update the monorepo rules (docs/onboarding.md)
