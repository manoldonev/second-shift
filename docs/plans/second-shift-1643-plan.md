# Plan: a throwaway database container for shakedown

## 1. The guard

- [ ] 1.1 Cases for the fixed apply command: free after the yes and the fixed start for each client, blocked before the yes, asked after a stop, and the record of the start across a resume, a new run and the end of the run (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-2] [AC-4]
- [ ] 1.2 Cases for what stays blocked: another container, client, host, option or Docker host, a second command, a listed migrate command, a SQL file that can reach another server, and another way to start the container (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh) [AC-3] [AC-4]
- [ ] 1.3 Read the two fixed commands, record the start, refuse a file that can reach another server, and name the container in the wipe message (plugins/review-toolkit/skills/shakedown/tools/shakedown-guard.sh)

## 2. The text

- [ ] 2.1 The throwaway container in hard rule 1, the hooks list, the plan rules and the throwaway database of section 5 (plugins/review-toolkit/skills/shakedown/SKILL.md)
- [ ] 2.2 What the hooks allow and refuse for the container (docs/privacy.md)
