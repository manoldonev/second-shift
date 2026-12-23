# Plan: draft the pinned Yarn or pnpm version of a subdirectory

## 1. The drafted command

- [ ] 1.1 Drafted commands, `run` and sources for pinned directories with a stub `corepack`, alone, joined, and beside a Gradle build; a shell passes the pin to the stub (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-1] [AC-2]
- [ ] 1.2 Directories that keep today's command: npm, no pin, a range, no version, another manager, no Corepack (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-3] [AC-4]
- [ ] 1.3 Draft `corepack <pin>` and give the reason in the source when the pin is not used (plugins/second-shift/skills/onboard/tools/detect.sh)
- [ ] 1.4 The grill's proposed test runner for a pinned directory (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-1]

## 2. The stale-pin warning

- [ ] 2.1 One finding for each directory whose commands hold another version or another manager, over each kind of slot (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-5]
- [ ] 2.2 No finding for equal versions, one note for a pin that cannot be compared, and unchanged T5 results (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-6]
- [ ] 2.3 `t5_call` gives the pinned manager word, and T8 compares it with the manifest (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 3. Docs

- [ ] 3.1 The Corepack sentences of the guide and of the onboard skill (docs/onboarding.md, plugins/second-shift/skills/onboard/SKILL.md)
