# Plan — a shipped skill for manual QA of a PR against a running stack

## 1. The qa-context.md extension file

- [ ] 1.1 Add qa-context.md to the good fixture, so the known-files case fails until the manifest lists it (plugins/second-shift/skills/doctor/tools/check-extensions-selftest.sh) [AC-2]
- [ ] 1.2 Add qa-context.md to the extension manifest (plugins/second-shift/skills/doctor/tools/extension-manifest.txt)

## 2. The shakedown skill

- [ ] 2.1 Write the generic skill with the hard rules, preflight, scenario list, run, test data and report parts, and the qa-context.md contract (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 Grep the skill and the edited docs for the consumer names collected from the local skill; no committed test (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 3. Docs and listings

- [ ] 3.1 Add the catalog row and the authoring template for qa-context.md (docs/extension-points.md)
- [ ] 3.2 Complete the extension file list and correct the sentence on who runs the extension lint (docs/extending.md)
- [ ] 3.3 State the named .env reads and that the hard rules are not enforced (docs/privacy.md)
- [ ] 3.4 Name the shakedown skill in the paths row and the review-toolkit row (docs/config-schema.md, README.md)
- [ ] 3.5 List the skill in both SECOND-SHIFT.md copies and in the two plugin descriptions (plugins/second-shift/templates/consumer/SECOND-SHIFT.md, .claude/SECOND-SHIFT.md, plugins/review-toolkit/.claude-plugin/plugin.json, .claude-plugin/marketplace.json)
