# Task plan: the detectors and the masking of the session sweep

`sweep.mjs` and `sweep-selftest.sh` are in `plugins/audit-toolkit/skills/sweep/tools/`.

## 1. Credential reads in another Claude directory

- [ ] 1.1 Test: each exempt folder and `CLAUDE.md` give no hit, other files give the new kind, and an old noise ruling does not cover it (`sweep-selftest.sh`)
- [ ] 1.2 Exempt the ordinary folders and rename the kind (`sweep.mjs`)

## 2. Names and masking

- [ ] 2.1 Test: a GitHub link gives only its owner and repo, and a page of github.com gives none (`sweep-selftest.sh`)
- [ ] 2.2 Register only these names (`sweep.mjs`)
- [ ] 2.3 Test: a key-file name, a common word and a name of the period, each in a sentence, a path, a link and an `owner/repo` form (`sweep-selftest.sh`)
- [ ] 2.4 Keep what the period shows of each name, and mask by it. Add the eight common words (`sweep.mjs`)
- [ ] 2.5 Test: the report and the patterns step mask as the sweep did, and a stored sweep with no list masks every name (`sweep-selftest.sh`)
- [ ] 2.6 Save the list in `candidates.json` and read it in both steps (`sweep.mjs`)
- [ ] 2.7 Name both limits under `Not covered` (`sweep.mjs`, `sweep-selftest.sh`)

## 3. The skill of a write

- [ ] 3.1 Test: a typed, a queued and a dialog message, the next skill, and both kinds of subagent (`sweep-selftest.sh`)
- [ ] 3.2 List later writes under `after <skill>` (`sweep.mjs`)
- [ ] 3.3 Explain the group in the skill (`plugins/audit-toolkit/skills/sweep/SKILL.md`)

## 4. Record

- [ ] 4.1 Add the build's own decision to the record (`docs/plans/second-shift-1815-decisions.md`)
