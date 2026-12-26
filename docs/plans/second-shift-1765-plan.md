# Task plan — #1765

## 1. The grill

- [x] 1.1 Drop the cases of T2, T4, T5 and T8, and move the scoping cases to the T7 finding (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh, plugins/second-shift/skills/onboard/tools/config-grill-jvm-selftest.sh)
- [x] 1.2 Cut the four proposals, the readyProbe note and the glob helpers (plugins/second-shift/skills/onboard/tools/config-grill.sh)
- [x] 1.3 Remove the lockstep markers of the exact pin (plugins/second-shift/skills/onboard/tools/detect.sh)

## 2. The unclaim workflow

- [x] 2.1 Run the inline step of the template with a fake gh (scripts/check-workflows-selftest.sh)
- [x] 2.2 Put the step in both workflows and delete the script and its suite (plugins/second-shift/templates/consumer/second-shift-unclaim.yml, .github/workflows/unclaim-on-close.yml)

## 3. The session-start command

- [x] 3.1 Run the command out of the onboard skill (plugins/second-shift/skills/onboard/tools/detect-selftest.sh)
- [x] 3.2 Write the command in the skill and delete the copied script and its suite (plugins/second-shift/skills/onboard/SKILL.md)

## 4. Onboard

- [x] 4.1 Delete the config diff guard and its suite (plugins/second-shift/skills/onboard/tools)
- [x] 4.2 Run each drafted check once, edit a present config key by key, and drop the pin question (plugins/second-shift/skills/onboard/SKILL.md)
- [x] 4.3 Carry each moved value over in a migration, update the schema address with the ref, and drop an earlier personal prefix (plugins/second-shift/skills/onboard/SKILL.md)
- [x] 4.4 Lint the present config before the review screen, and keep the ref and the auto-update value of a repo that moves (plugins/second-shift/skills/onboard/SKILL.md)

## 5. Doctor

- [x] 5.1 Drop the cases of the removed checks, and move shadowed-verdict and the grill cases (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 5.2 Cut the removed checks (plugins/second-shift/skills/doctor/tools/doctor.sh)
- [x] 5.3 Delete check-extensions, scope-shadows, the manifest and the unread fixtures (plugins/second-shift/skills/doctor/tools)
- [x] 5.4 Move the project records with one command (plugins/second-shift/skills/local-dev-refresh/SKILL.md)
- [x] 5.5 Show an older install in a repo on stable whose lockfile holds exact versions (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [x] 5.6 Grade each install in a repo that follows a moving ref (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 6. Docs

- [x] 6.1 Correct each text that the change makes false, and add the migration note (README.md, docs, plugins/second-shift/README.md, .claude/SECOND-SHIFT.md)
