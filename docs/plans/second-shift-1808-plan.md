# Task plan

## 1. Doctor

- [x] 1.1 Extend the disk cases: the whole temp area counts (loose files, folders at any depth), the warning names the area and no command, other worktrees are listed or skipped, nothing is deleted (`plugins/second-shift/skills/doctor/tools/doctor-selftest.sh`)
- [x] 1.2 Measure the whole temp area in one read and give advice that a person can follow (`plugins/second-shift/skills/doctor/tools/doctor.sh`)
- [x] 1.3 Report the other linked worktrees of the repo (`plugins/second-shift/skills/doctor/tools/doctor.sh`)

## 2. Rule texts

- [x] 2.1 Put the new general line in its three places (`docs/onboarding.md`, `plugins/second-shift/skills/onboard/SKILL.md`, `CLAUDE.md`)
- [x] 2.2 Put the leaf rule in one marked block in six files (`plugins/review-toolkit/skills/reviewer-baseline/SKILL.md`, `plugins/review-toolkit/agents/{intake-lens,intake-lens-writer,codebase-explorer,plan-reviewer}.md`, `plugins/intake-toolkit/agents/implementability-probe.md`)
- [x] 2.3 Replace hard rule 7 (`plugins/review-toolkit/skills/shakedown/SKILL.md`)

## 3. Docs and release note

- [x] 3.1 Name the new marked block and its reason (`docs/testing.md`)
- [x] 3.2 Name the temp area and the other worktrees where the disk report is described (`docs/onboarding.md`, `plugins/second-shift/README.md`)
- [x] 3.3 Write the `Changelog:` trailer with one `Migration:` row (commit message)
