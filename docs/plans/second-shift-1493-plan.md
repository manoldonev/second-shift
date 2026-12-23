# Plan — from round 3, a new markdown finding on a line changed since the first verdict is a note

## 1. The join

- [ ] 1.1 Test that with `--demoted` an approve draft whose later-round notes name blind findings in markdown files, one per line and two on one line, stays an approve without them, and their fate is `demoted` (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-4]
- [ ] 1.2 Test that with `--demoted` no later-round note of the joined verdict holds `blind <id>` before its first ` — `, and its other text is unchanged (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-5]
- [ ] 1.3 Test that a named blind finding in a file that is not markdown is added with `--demoted`, and that a named finding in a markdown file is added without it (plugins/dev-pipeline/tools/verdict-join-selftest.sh) [AC-6]
- [ ] 1.4 Add `--demoted`: read the named ids, set the fate, strip the ids from the notes (plugins/dev-pipeline/tools/verdict-join.sh)

## 2. The scheduler

- [ ] 2.1 Test that the round-3 prompt names a set that holds the lines changed since the first verdict and since the last one, that rounds 1 and 2 carry no such block, and that the join's changed set holds only the lines changed since the last verdict (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-2]
- [ ] 2.2 Test that a relaunch takes the first body of the oldest usable launch by round, attempt and retry, skips each unusable launch and body, and logs the launch and the head (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-3]
- [ ] 2.3 Test that run.sh passes `--demoted` at round 3 and not at round 2: the same draft and blind findings join as an approve at round 3 and as a needs-work at round 2 (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-4]
- [ ] 2.4 Unchecked by the record: test only that the round-3 prompt carries the demotion block, with the tag and the round in its note form, and that the prompts of rounds 1 and 2 do not. No test shows that the review session follows the block, or that the findings it excludes still gate. The post-merge check reads that on the next prose lane PR that reaches round 3 (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-1] [AC-7]
- [ ] 2.5 Read the first verdict, write the wider set, reword the round-3 block and pass the flag (plugins/dev-pipeline/skills/run/run.sh)

## 3. Docs

- [ ] 3.1 Reword the sentences on later reviews (plugins/dev-pipeline/skills/run/SKILL.md)
