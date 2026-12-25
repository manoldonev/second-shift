# Plan: the session sweep judges its leads and remembers known problems

## 1. Reading and masking

- [x] 1.1 Cases for the eight everyday words, `PASS:` and `pass:` (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-37]
- [x] 1.2 Cases for a nested repo path after `-R` and `--repo` (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-38]
- [x] 1.3 The masking rules (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 1.4 Cases for queued agent and cross-session messages, and for prompts of a script (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-36]
- [x] 1.5 The list of the operator's words (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 2. Candidates

- [x] 2.1 Cases for the command shape of a refused command with more parts (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-39]
- [x] 2.2 Cases for the candidates file, the ruling checks and the report run (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-14]
- [x] 2.3 The split of a command, the problem keys, the examples and `candidates.json` (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 3. History and report

- [x] 3.1 Cases for new, seen before, back and grown (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-15]
- [x] 3.2 Cases for the same window, windows that overlap and a second report run (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-16]
- [x] 3.3 Cases with a fake `gh` that answers open, closed, not planned and an error (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-22]
- [x] 3.4 Cases for what the history may not hold (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-23]
- [x] 3.5 Cases for the two lists to read first and the free places (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-40]
- [x] 3.6 The history, the tracker check, the report form and the lists (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 3.7 Remove the script rules in batches and check that a case fails for each (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-24]
- [x] 3.8 The row for the slower suite in the table of slow suites (tools/selftest-suite-timings.tsv)

## 4. Skill and docs

- [x] 4.1 The judging steps of the skill (plugins/audit-toolkit/skills/sweep/SKILL.md)
- [x] 4.2 The privacy text and the plugin's descriptions (docs/privacy.md, README.md, .claude-plugin/marketplace.json, plugins/audit-toolkit/.claude-plugin/plugin.json)
