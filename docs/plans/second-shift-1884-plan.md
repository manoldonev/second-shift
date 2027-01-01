# Plan — sessions of a run start without the operator's account connectors

## 1. The list of reads

- [ ] 1.1 Test: `--list` prints the reads that the hook allows for each family (`plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh`)
- [ ] 1.2 Add `--list <families>` to the hook, from the same list that it allows (`plugins/dev-pipeline/tools/lane-permission-hook.sh`)

## 2. The names of the unneeded connectors

- [ ] 2.1 Test: `mcp-settings` and the jira form of `args` deny the connected connectors with no listed read, and a missing or other file adds no name (`plugins/dev-pipeline/tools/plain-review-selftest.sh`)
- [ ] 2.2 `mcp-settings` and `args` take the init event file (`plugins/dev-pipeline/tools/plain-review.sh`)

## 3. The sessions of a run

- [ ] 3.1 Test AC-2 and AC-3: a jira run denies the unneeded connectors in all five sessions and keeps every other server; with Figma frames the blind sessions also deny the Figma connector (`plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh`)
- [ ] 3.2 Test AC-1 and AC-4: the settings key in github runs, and its absence with frames from Figma (`plugins/dev-pipeline/skills/run/run-mcp-access-selftest.sh`, `plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`)
- [ ] 3.3 `spawn()` and `plain_args()` pass the settings key or the launch check's event (`plugins/dev-pipeline/skills/run/run.sh`)

## 4. Docs

- [ ] 4.1 The Prerequisite section says which connectors a run turns off (`plugins/dev-pipeline/tools/tracker/jira/README.md`)
