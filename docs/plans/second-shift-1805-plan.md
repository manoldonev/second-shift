# Plan: remove the scratch-folder hook, keep the doctor's disk report

Nobody runs a suite before group 1 is complete (D-6). Groups 1 and 2 land in one commit.

## 1. Doctor and hook

- [x] 1.1 Change the disk cases: drop the guard, the clock, the option fixtures and the cases of the removed code. Check the size, the warning without a command, the three largest and the missing area (`plugins/second-shift/skills/doctor/tools/doctor-selftest.sh`)
- [x] 1.2 Move the area rule and the folder rule into the doctor, and print only the size, the warning and the three largest (`plugins/second-shift/skills/doctor/tools/doctor.sh`)
- [x] 1.3 Delete the hook folder and the line of its suite (`plugins/second-shift/hooks/`, `tools/slow-suites.txt`)
- [x] 1.4 Remove `userConfig` and leave `version` as it is (`plugins/second-shift/.claude-plugin/plugin.json`)

## 2. Docs

- [x] 2.1 Remove the text on the hook, the command and the option (`docs/inventory.md`, `plugins/second-shift/README.md`, `plugins/second-shift/skills/doctor/SKILL.md`)

## 3. Proof

- [x] 3.1 Run the doctor's suite and the listed checks, after the commit's edits are complete
