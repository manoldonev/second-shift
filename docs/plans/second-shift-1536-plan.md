# Plan — Shakedown runs where it finds defects, and costs less per run

## 1. The code reader

- [ ] 1.1 Cases: the agent file lists exactly Read, Grep and Glob, and the hooks ask before a fresh run starts the agent (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-6]
- [ ] 1.2 Add the agent with its inputs, its map and its limits (plugins/review-toolkit/agents/shakedown-code-reader.md)
- [ ] 1.3 Section 3 starts the agent for the code reading, with the fallback to the session (plugins/review-toolkit/skills/shakedown/SKILL.md)

## 2. The early stops

- [ ] 2.1 Section 2 stops on a PR with no runtime code, on a down server and on a refused check (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 The row for a repo with no server points to section 2 of shakedown (plugins/review-toolkit/skills/pr-preflight/SKILL.md)
- [ ] 2.3 The stop for a down server leaves out a repo with no server to start, and still stops a ticket whose every server is down (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.4 Cases: the commands that save a PR's diff are free before the yes (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh)
- [ ] 2.5 The large-diff step fetches both commits, and takes GitHub's patches when that fails (plugins/review-toolkit/skills/shakedown/SKILL.md, plugins/review-toolkit/agents/shakedown-code-reader.md)

## 3. The report

- [ ] 3.1 The later findings are one line in the comment, and full entries in the chat (plugins/review-toolkit/skills/shakedown/SKILL.md)
