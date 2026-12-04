# Task plan: a lint and a guided setup for qa-context.md

## 1. Lint

- [ ] 1.1 Test an unknown heading, an empty section, the two modes, the allowlist and the coverage line for qa-context.md, and hold the catalog to the docs template (plugins/review-toolkit/scripts/check-review-context-sections-selftest.sh) [AC-1]
- [ ] 1.2 Add the six sections to the catalog and check qa-context.md against them (plugins/review-toolkit/scripts/section-catalog.txt, plugins/review-toolkit/scripts/check-review-context-sections.sh)

## 2. Doctor

- [ ] 2.1 Test that a normal run warns for all three context files and does not fail (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh)
- [ ] 2.2 Show the lint's findings as warnings in a normal run (plugins/second-shift/skills/doctor/tools/doctor.sh)

## 3. Skills

- [ ] 3.1 Build or complete qa-context.md when an admin asks onboarding for it (plugins/second-shift/skills/onboard/SKILL.md)
- [ ] 3.2 Print additions to qa-context.md at the end of a shakedown run (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 4. Docs

- [ ] 4.1 Correct what the docs say about the lint, doctor and the scaffold (docs/extension-points.md, docs/extending.md, docs/onboarding.md)
