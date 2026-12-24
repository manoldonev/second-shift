# Plan: doctor and the commit hook know Java, and the onboarding and intake texts are right

## 1. Doctor

- [ ] 1.1 Cases for a configured Maven or Gradle call with no Java, with Java, with a bad `JAVA_HOME`, and with only npm commands (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-3]
- [ ] 1.2 Warn when a configured command calls Maven or Gradle and no Java runtime runs (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 2. Commit hook

- [ ] 2.1 Cases for the Java files that trigger, the commands that do not, a type error with Java, and a failure with no Java (plugins/dev-pipeline/tools/pre-commit-typecheck-selftest.sh) [AC-4]
- [ ] 2.2 Trigger on Java changes when the type-check calls Maven or Gradle, and allow the commit when Java is missing (plugins/dev-pipeline/hooks/pre-commit-typecheck.sh)
- [ ] 2.3 Name the marked pair and describe the hook (docs/testing.md, plugins/dev-pipeline/hooks/hooks.json, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md)

## 3. Texts

- [ ] 3.1 Say what a `permissions:` block does (plugins/second-shift/skills/onboard/SKILL.md, plugins/second-shift/templates/consumer/second-shift-unclaim.yml, .github/workflows/unclaim-on-close.yml, plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md, docs/team-rollout.md)
- [ ] 3.2 Correct the formatting step, the entry name and the `.gitignore` step (plugins/second-shift/skills/onboard/SKILL.md, README.md)
- [ ] 3.3 Say how to word a Java criterion, and when no runner takes an integration test (plugins/intake-toolkit/skills/intake/receipt.md)
