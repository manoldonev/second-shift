# Plan: the session sweep finds patterns that no detector names

## 1. Prepare a run

- [x] 1.1 Cases for who can start the command, the number of sessions, readers and tokens, and the refused arguments (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-1] [AC-2]
- [x] 1.2 Cases for the pick over the four kinds, the newest sessions, the benchmark sessions and the size of a list (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-4]
- [x] 1.3 The form `patterns [sessions]` (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 2. Check what the agents write

- [x] 2.1 Cases for notes, patterns and verdicts that are missing or not valid (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-5]
- [x] 2.2 Cases for quotes that count, quotes that are dropped, and patterns with too few sessions (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-6] [AC-7]
- [x] 2.3 Cases for a missing verdict, a refuted pattern, a proof and a detector's problem (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-8] [AC-9] [AC-10] [AC-12]
- [x] 2.4 Cases for the installed plugins, a missing plugin, the list of issues and its time limit (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-13]
- [x] 2.5 The form `patterns check <stage> <sweep folder>` (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)

## 3. History and report

- [x] 3.1 Cases for the marks, a later status of the user, a second check and a kept issue (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-11]
- [x] 3.2 Cases for a secret, a name and a path that an agent wrote (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-14]
- [x] 3.3 Cases for the next sweep: its own sessions, and the count of patterns (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-15]
- [x] 3.4 The history, the report of the patterns, and the changes in the report of the sweep (plugins/audit-toolkit/skills/sweep/tools/sweep.mjs)
- [x] 3.5 Remove each script rule in turn and see that a case fails (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh) [AC-17]
- [x] 3.6 The seconds of the suite in the table of slow suites (tools/selftest-suite-timings.tsv)

## 4. Skill, agents and docs

- [x] 4.1 The skill and the three agents (plugins/audit-toolkit/skills/patterns/SKILL.md, plugins/audit-toolkit/agents/pattern-reader.md, plugins/audit-toolkit/agents/pattern-grouper.md, plugins/audit-toolkit/agents/pattern-checker.md)
- [x] 4.2 The sweep's skill names the command (plugins/audit-toolkit/skills/sweep/SKILL.md)
- [x] 4.3 The privacy text, the README, the namespaces and the descriptions of the plugin (docs/privacy.md, README.md, docs/namespaces.md, docs/onboarding.md, plugins/audit-toolkit/.claude-plugin/plugin.json, .claude-plugin/marketplace.json)
