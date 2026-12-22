# Plan — a build handoff holds its ticket when the tracker is not github

## 1. The marker

- [ ] 1.1 Under jira, after a `--handoff`, a plain run ends claimed-elsewhere with exit 2 and spawns no session, a second `--handoff` ends build-handoff, and `--resume` goes on to approved with the marker gone (plugins/dev-pipeline/skills/run/run-selftest.sh) [AC-1] [AC-3]
- [ ] 1.2 The marker file that refuses a jira run does not refuse a github run, and a github `--handoff` leaves no marker file (plugins/dev-pipeline/skills/run/run-selftest.sh) [AC-2]
- [ ] 1.3 An empty marker still holds, a preflight refusal of a `--resume` keeps the marker, and a marker that cannot be written or removed ends env-state-dir (plugins/dev-pipeline/skills/run/run-selftest.sh) [AC-1]
- [ ] 1.4 Write the marker before the build-handoff terminal, refuse on it in the claim phase, and remove it on `--resume` (plugins/dev-pipeline/skills/run/run.sh)

## 2. The documents

- [ ] 2.1 The scheduler header, the build skill and the tracker README say how the hold works when the tracker is not github, and that it covers one checkout (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/build/SKILL.md, plugins/dev-pipeline/tools/tracker/README.md)
