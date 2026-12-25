# Plan

## 1. The closing comment on a base that is not the default branch

- [ ] 1.1 A run on `develop` posts a closing comment that names both branches and says the merge does not close the ticket (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::bb) [AC-1]
- [ ] 1.2 A run on the default branch posts none of that, and a remote that names no default branch gives a log line and no sentence (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh)
- [ ] 1.3 Read the default branch from the remote in preflight and add the sentences to the closing comment (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 1.4 Drop "so the ticket closes on merge" from the build prompt (plugins/dev-pipeline/skills/run/run.sh)

## 2. The refusal in a clone that fetches only some branches

- [ ] 2.1 A single-branch clone is refused before the claim, also when only the base or only the lane's branch is uncovered, and the command from the message clears it (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::sb1, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::sb2, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::sb3, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::sb5) [AC-2]
- [ ] 2.2 Add the terminal `env-fetch-refspec` to preflight (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 2.3 With no `baseBranch`, a local `origin/HEAD` stays the base, and a default branch that the fetch cannot bring refuses before the claim (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh)
- [ ] 2.4 Resolve the base name once, for the fetch check and for the run (plugins/dev-pipeline/skills/run/run.sh, docs/config-schema.md)

## 3. Docs

- [ ] 3.1 State the limit where `baseBranch` is described, and where the unclaim files must be (schema/second-shift.config.schema.json, docs/config-schema.md, docs/onboarding.md)
- [ ] 3.2 Add `env-fetch-refspec` to the table of terminals (README.md)
