# Task plan — report and clean stale session scratch folders

## 1. The script by hand

- [x] 1.1 Fixture: an area with both layouts, stale and fresh folders, and a run in a terminal (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 1.2 Test AC-1: the dry run prints the folders that the deletion then removes and deletes nothing. A yes deletes, a no and a missing terminal do not. A `.keep`, a file changed inside the window and a fresh copy with old file dates each keep a folder (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 1.3 Test AC-2: a registered worktree with changes keeps its folder at any depth, and the dry run and the log give the reason. A clean one goes, also from `git worktree list` (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 1.4 Test AC-4: loose files, links, link targets, other paths and a clone with a linked worktree outside stay (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 1.5 Write the selection, the dry run, the question, the deletion and the log (plugins/second-shift/hooks/scratch-cleanup.sh)

## 2. The hook

- [x] 2.1 Test AC-1: the default reports once a day and deletes nothing, automatic deletion deletes and logs, an unwatched session is silent, and the hook returns first (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 2.2 Test AC-4: the window at 0 turns the hook off, and another window changes the list (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 2.3 Add the hook mode, its registration and the two options (plugins/second-shift/hooks/scratch-cleanup.sh, plugins/second-shift/hooks/hooks.json, plugins/second-shift/.claude-plugin/plugin.json)

## 3. The doctor

- [x] 3.1 Test AC-3: the count, the three sizes and the volume count, the WARN above and not below each threshold, and the order of the report (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 3.2 Test AC-5: only nameless volumes count, and no volume is removed (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 3.3 Add the disk part (plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/second-shift/skills/doctor/SKILL.md)

- [x] 3.4 Test AC-1 and AC-3: the printed command of the hook and of the doctor acts on the session's folders in a terminal that has none of its variables (plugins/second-shift/hooks/scratch-cleanup-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 3.5 Name the scratch area and the Claude directory in the printed command (plugins/second-shift/hooks/scratch-cleanup.sh, plugins/second-shift/skills/doctor/tools/doctor.sh)

## 4. The rule for agents

- [x] 4.1 Add the rule to the three briefs (plugins/review-toolkit/skills/reviewer-baseline/SKILL.md, plugins/review-toolkit/agents/intake-lens.md, plugins/review-toolkit/skills/shakedown/SKILL.md)
- [x] 4.2 Onboard offers the `CLAUDE.md` line, and the docs give its text (plugins/second-shift/skills/onboard/SKILL.md, docs/onboarding.md)

## 5. Docs

- [x] 5.1 Say what the hook does and how to set it (docs/inventory.md, docs/privacy.md, plugins/second-shift/README.md)

## 6. No automatic deletion, and git folders that cannot be reached

- [x] 6.1 Test AC-2: a worktree whose main repo was moved, and a clone whose linked worktree outside cannot be reached, stay, with the reason in the dry run and the log. A clone whose worktree inside the folder is gone still goes (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 6.2 Keep such a folder (plugins/second-shift/hooks/scratch-cleanup.sh)
- [x] 6.3 Test AC-1 and AC-4: a deletion with the approved number and no terminal, a wrong number, wrong flags, and what stays. Replace the part for automatic deletion (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 6.4 Add `--approved`, and remove the automatic deletion and its option (plugins/second-shift/hooks/scratch-cleanup.sh, plugins/second-shift/.claude-plugin/plugin.json)
- [x] 6.5 Test AC-3: the doctor names the window and not the flag (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 6.6 Remove the option from the doctor, and say in its skill how a deletion is delegated (plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/second-shift/skills/doctor/SKILL.md)
- [x] 6.7 The docs follow (docs/inventory.md, docs/privacy.md, plugins/second-shift/README.md)

## 7. Checkouts that point to their git folder by a link

- [x] 7.1 Test AC-2: a folder stays, with the reason, when its `.git` link or a link inside its `.git` folder cannot be reached, and when it is a registered worktree with a `.git` link. A folder whose `.git` link can be reached is marked and goes, and the target stays (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 7.2 Read such links (plugins/second-shift/hooks/scratch-cleanup.sh)

## 8. Worktrees that were moved without git

- [x] 8.1 Test AC-2: a worktree with uncommitted work that was moved with a plain `mv` stays, with the reason in the dry run and the log, also when another folder has its old place. A copy whose original is in place still goes (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 8.2 Keep such a folder (plugins/second-shift/hooks/scratch-cleanup.sh)
- [x] 8.3 The docs follow (docs/inventory.md, plugins/second-shift/README.md)

## 9. The suites stay inside their fixture

Until 9.1 to 9.4 are committed together, neither suite, nor the script, nor the doctor runs.

- [x] 9.1 Test AC-4: an area of a real account name with a moved time, the printed command without its two folders, and a time that cannot be read each exit 2. The guard refuses a deletion outside the fixture, writes it down, and the suite then fails (plugins/second-shift/hooks/scratch-cleanup-selftest.sh)
- [x] 9.2 Complete the guard: the stand-in for `date`, links, and the check of refused paths (plugins/second-shift/hooks/selftest-guard.sh)
- [x] 9.3 Run both suites on it, with nothing before it in `PATH` and `TMPDIR` inside the fixture (plugins/second-shift/hooks/scratch-cleanup-selftest.sh, plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 9.4 Take the test clock out of the script (plugins/second-shift/hooks/scratch-cleanup.sh)
- [x] 9.5 Run both suites, then prove on a copy that the guard holds with a broken script
