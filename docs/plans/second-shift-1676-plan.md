# Plan: the session sweep judges its leads and remembers known problems

## 1. Reading and masking

- [ ] 1.1 Cases for the eight everyday words, `PASS:` and `pass:` (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-37]
- [ ] 1.2 Cases for a nested repo path after `-R` and `--repo` (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-38]
- [ ] 1.3 The masking rules (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [ ] 1.4 Cases for queued agent and cross-session messages, and for prompts of a script (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-36]
- [ ] 1.5 The list of the operator's words (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 2. Candidates

- [ ] 2.1 Cases for the command shape of a refused command with more parts (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-39]
- [ ] 2.2 Cases for the candidates file, the ruling checks and the report run (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-14]
- [ ] 2.3 The split of a command, the problem keys, the examples and `candidates.json` (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 3. History and report

- [ ] 3.1 Cases for new, seen before, back and grown (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-15]
- [ ] 3.2 Cases for the same window, windows that overlap and a second report run (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-16]
- [ ] 3.3 Cases with a fake `gh` that answers open, closed, not planned and an error (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-22]
- [ ] 3.4 Cases for what the history may not hold (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-23]
- [ ] 3.5 Cases for the two lists to read first and the free places (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-40]
- [ ] 3.6 The history, the tracker check, the report form and the lists (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [ ] 3.7 Remove each script rule in turn and check that a case fails (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-24]

## 4. Skill and docs

- [ ] 4.1 The judging steps of the skill (plugins/audit-toolkit/skills/sweep/SKILL.md)
- [ ] 4.2 The privacy text and the plugin's descriptions (docs/privacy.md, README.md, .claude-plugin/marketplace.json, plugins/audit-toolkit/.claude-plugin/plugin.json)
