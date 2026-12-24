# Plan: a build and an intake may use a present test to prove a criterion

## 1. Tests

- [ ] 1.1 The fixture of cs2 commits a weaker tagged suite on main, and the check accepts the extended one (plugins/dev-pipeline/skills/run/run-cases-selftest.sh::cs2) [AC-4]
- [ ] 1.2 Delete the case that runs the claim suite (plugins/dev-pipeline/skills/run/run-cases-selftest.sh)

## 2. Instruction text

- [ ] 2.1 The build prompt says when to extend a test and when to write none (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.2 Pass 1 accepts a present test and asks for no test of wording (plugins/dev-pipeline/skills/run/pass-1-review.md)
- [ ] 2.3 The intake texts and the probe use the same rule (plugins/intake-toolkit/skills/intake/receipt.md, plugins/intake-toolkit/skills/interviewing-baseline/SKILL.md, plugins/intake-toolkit/agents/implementability-probe.md)
- [ ] 2.4 The test section of the repo conventions uses the same rule (CLAUDE.md)
