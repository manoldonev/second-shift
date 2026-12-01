# Plan — the scheduler writes the changed-row table and binds the prior reviewed head

## 1. changed-lines.sh takes the prior head from its caller

- [ ] 1.1 Test: `--reviewed <sha>` prints `reviewed: <sha>` and writes the ranges with a gh that fails every call; a value that is not a 40-hex sha exits 2 (plugins/dev-pipeline/tools/changed-lines-selftest.sh) [AC-7]
- [ ] 1.2 Add the optional `--reviewed <40-hex sha>` flag; without it the script reads the PR comments as today (plugins/dev-pipeline/tools/changed-lines.sh)

## 2. A lane review takes its prior head from the verdict this launch bound

- [ ] 2.1 Test: a round-2 build that posts a verdict-shaped comment naming its own head leaves the changed-line set at the diff from round 1's reviewed head (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-5]
- [ ] 2.2 Test: the first review of a resumed launch, on a PR with an earlier lane verdict, writes no changed-line set and its prompt has no later-review section (plugins/dev-pipeline/skills/run/run-later-round-selftest.sh) [AC-6]
- [ ] 2.3 `later_review` passes `BOUND_SHA` through `--reviewed`, and runs a full review when no verdict is bound; the fake build that posts a verdict-shaped comment (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 3. The scheduler writes `## Decisions made for you`

- [ ] 3.1 Test: the run block holds the section, derived from the record at FIRST and at the head: the count line, a row delegated at FIRST, an added, an edited (old and new resolution) and a deleted row, and no line for a row that was only re-padded (plugins/dev-pipeline/skills/run/run-block-selftest.sh) [AC-1] [AC-2] [AC-3]
- [ ] 3.2 Derive the section in `run_report` from `git -C $MAIN_ROOT show` of both records, with a 'Not derived' line when one cannot be read (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.3 The build prompt drops item 7 and the later-round instruction to extend the table; the unit sentence moves to the record row (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.4 The `--handoff` build prompt drops item 7 as the lane prompt does; the build skill says a handoff PR has no table (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/skills/build/SKILL.md)
- [ ] 3.5 Test: a body that holds a build-written `## Decisions made for you` above the empty markers ends the run with one such section, the derived one in the run block, and every other line kept (plugins/dev-pipeline/skills/run/run-block-selftest.sh) [AC-1]
- [ ] 3.6 `write_run_block` drops a build-written `## Decisions made for you` section above the markers (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.7 Test: a round-2 build that edits and adds rows, pushes, and crosses the cost ceiling before any check reads its head gets a table that lists both rows (plugins/dev-pipeline/skills/run/run-block-selftest.sh) [AC-1]
- [ ] 3.8 `decisions_made` reads the record at the branch's pushed head, fetched when it writes the table, not at the last checked head (plugins/dev-pipeline/skills/run/run.sh)
