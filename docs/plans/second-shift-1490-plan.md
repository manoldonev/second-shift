# Plan — the lane review's headless browser uses a stored login

## 1. Config key

- [ ] 1.1 config-lint accepts a relative and an absolute storageState through two valid fixtures and refuses a non-string one through an invalid fixture (plugins/dev-pipeline/tools/config-lint-selftest.sh) [AC-1]
- [ ] 1.2 Add storageState to config-lint's liveRender key list with a string check, to the schema, to docs/config-schema.md and to the config reader registry (plugins/dev-pipeline/tools/config-lint.sh, schema/second-shift.config.schema.json, docs/config-schema.md, plugins/dev-pipeline/tools/check-config-shadowing.sh)

## 2. The review's browser

- [ ] 2.1 A run*-selftest.sh suite: with the file present, each armed review's MCP config carries --storage-state and the absolute path, for a relative and an absolute value, and no prompt holds the path or the contents; with it missing, no flag, one log line per armed review spawn, and the run approves; a file restored mid-run takes effect at the next spawn; an empty value is unset (plugins/dev-pipeline/skills/run/run-storage-state-selftest.sh) [AC-2] [AC-3] [AC-5]
- [ ] 2.2 run.sh resolves storageState against the main checkout unless absolute, and adds --storage-state to the lane-browser args at each armed review spawn when the file exists, else logs one line (plugins/dev-pipeline/skills/run/run.sh)

## 3. Doctor, onboard and grill

- [ ] 3.1 The doctor warns when the key is set and the file is missing, relative and absolute, and stays silent when it exists; the grill's missing-liveRender advice names storageState (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh, plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-4]
- [ ] 3.2 Add the doctor warning, the grill advice and onboard's login question (plugins/second-shift/skills/doctor/tools/doctor.sh, plugins/second-shift/skills/onboard/tools/config-grill.sh, plugins/second-shift/skills/onboard/SKILL.md)

## 4. Docs

- [ ] 4.1 docs/live-render.md names the harness's file, the per-origin local storage with its port, and the key; docs/privacy.md's lane-browser bullet says the browser loads the stored login (docs/live-render.md, docs/privacy.md)
