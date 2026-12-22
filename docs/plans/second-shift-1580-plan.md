# Task plan — the watch-mode check reads scripts in a subdirectory

## 1. Subdirectory calls

- [ ] 1.1 Test that the npm, yarn and pnpm forms, and the test command that `detect.sh` drafts for each manager, give a watcher finding that names `frontend/package.json` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-1]
- [ ] 1.2 Test a call that is the first or the last part of a command joined with `&&` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-2]
- [ ] 1.3 Test that a script that runs once gives no finding, by its body or by the arguments of the call (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-3]
- [ ] 1.4 Test the `corepack` forms and a directory with a space, quoted and escaped (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-5]
- [ ] 1.5 Test a missing script for each manager, a call without `run`, and a missing or broken `package.json` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-6]
- [ ] 1.6 Split a command at `&&`, read each subdirectory call and judge its script (plugins/second-shift/skills/onboard/tools/config-grill.sh)

## 2. The present results and the notes

- [ ] 2.1 Test that a root finding keeps its id, key and text beside a subdirectory finding (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-4]
- [ ] 2.2 Test that a command with `cd`, another operator or a lane `cwd` keeps its present result, beside a control that is read (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-7]
- [ ] 2.3 Test the ids of two calls in one command, and the one note that quotes the parts no check read (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-8]
- [ ] 2.4 Test both texts of the note for a repo with no root `package.json` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-9]
- [ ] 2.5 Run the subdirectory check beside the root check and give the notes (plugins/second-shift/skills/onboard/tools/config-grill.sh)
