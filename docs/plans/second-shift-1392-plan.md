# Plan — the config grill proposes a runner for each JVM build and subdirectory frontend

## 1. The command start of each stack

- [ ] 1.1 Test the `run` field for Maven and Gradle at the root and in a subdirectory, with and without a wrapper, for an old Maven wrapper, and for npm, yarn and pnpm (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-10]
- [ ] 1.2 Add `run` to each `stacks` entry (plugins/second-shift/skills/onboard/tools/detect.sh)

## 2. The grill reads the stacks

- [ ] 2.1 Test a missing `detect.sh`, one that exits 3, one with unreadable output, and a grill root below the git top level: exit 0, one line, the root proposal kept, and no `gh`, `claude` or `git ls-remote` call (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-7]
- [ ] 2.2 Test that a configured test command that joins commands is not extended (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-9]
- [ ] 2.3 Call `detect.sh` when the check is due, and never extend a joined command (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 3. One finding per runner

- [ ] 3.1 Test the Maven entry at the root and in `server/`: command, globs and config-lint (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-1]
- [ ] 3.2 Test the Gradle entry at the root and in `backend/`, with and without a wrapper (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-4]
- [ ] 3.3 Test the frontend entry for npm, yarn and pnpm: extended script, direct call, prefixed globs, and evidence from `frontend/` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-2]
- [ ] 3.4 Test a JVM build beside a frontend: two findings, one config that passes config-lint, and a silent second run (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-3]
- [ ] 3.5 Test directories with a space: a shell runs the command in the right directory and the globs match (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-8]
- [ ] 3.6 Propose the entries (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 4. What gets no value or no entry

- [ ] 4.1 Test that test files without a runner remove every `value` and are counted: Kotlin beside Java, an undecided frontend, an unread frontend, a jest package under a root vitest at any depth, a test source set other than `src/test/`, a package whose tests sit outside the default pattern; and that resources and fixtures are not counted (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-5]
- [ ] 4.2 Test the one line for a build with only Kotlin tests or with none, and for a frontend with both runners or neither (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-6]
- [ ] 4.3 Count the files without a runner and hold back each `value` (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 5. Docs

- [ ] 5.1 Describe the proposed entries in the "No `testRunners`" bullet (docs/config-schema.md)
- [ ] 5.2 Describe `run` and the drafting of each finding with a `value` (plugins/second-shift/skills/onboard/SKILL.md)
