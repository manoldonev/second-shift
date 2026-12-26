# Decision record — #1755 Remove the doc-updater agent, two design wrapper agents and the guessed branch prefix

Receipt: v8

## Summary

Three published agents go: `doc-updater`, and the wrapper agents `design-faithful` and `design-faithful-spec`. `branch-prefix.sh` goes too, so a build run with no `tracker.branchPrefix` stops with `env-branch-prefix` and never borrows a prefix. The two design skills stay. This is a breaking change for `review-toolkit`, `design-toolkit` and `dev-pipeline`.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What is removed | The `doc-updater` agent, the two design wrapper agents and the guessed branch prefix, with `branch-prefix.sh` and its selftest. Nothing replaces them. The next release is a major one. | user-answered | intent |
| D-2 | A build run with no prefix | It ends before the claim. Inputs: `tracker.branchPrefix` from the committed config, or from the per-engineer file, which wins (one of them is required). Outputs: none — the run stops before it writes anything. Errors: the terminal slug `env-branch-prefix` with exit 2, as today, whatever branches the remote has. The detail says that `tracker.branchPrefix` is not set, and names `.claude/second-shift.config.json` and `.claude/second-shift.config.local.json`. | user-delegated | intent |
| D-3 | `--review-only` and the prefix | It needs none, and this stays. The branch comes from the PR. run: `SELFTEST_CASES="jira jira-other jira-form-1 jira-form-2" bash plugins/dev-pipeline/skills/run/run-review-only-selftest.sh` → 5 passed, 0 failed, on a prototype of the change | codebase-derived | fact |
| D-4 | A repo with no config file | Its build run stops with the same refusal. Two present cases rely on the guess: `au6` in `run-audit-selftest.sh` and `rf` in `run-rows-selftest.sh`. Both pass again when they set the prefix in the per-engineer file and push no extra branch. run: `SELFTEST_CASES=rf bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh` → on a prototype it failed with no prefix, and passed with the per-engineer file | codebase-derived | fact |
| D-5 | How the tests prove the refusal | Case `p4` of `run-queue-selftest.sh` gets a remote with two branches under one prefix, fetched into the clone, and checks that the message names the key. Cases `au6` and `rf` change as D-4 says, and keep what they prove about the other defaults. | user-delegated | intent |
| D-6 | `p4` as a proof | The changed case fails on today's `run.sh`. run: `SELFTEST_CASES=p4 bash plugins/dev-pipeline/skills/run/run-queue-selftest.sh` → today "got 'build-no-pr'", on a prototype 2 passed | codebase-derived | fact |
| D-7 | The session-start check with no prefix set | Its text changes in `plugins/second-shift/templates/consumer/second-shift-doctor.sh`. A person makes the same change in the copy `.claude/tools/second-shift-doctor.sh`. With a config that sets no prefix, and no per-engineer file, it says that a run stops with `env-branch-prefix`, names `tracker.branchPrefix` and the committed config, and keeps the line for the engineer's own file. It does not print the hint to put `{}` in that file. With a team prefix nothing changes. The check speaks in the same cases as today, so it stays silent with no config file, and when a per-engineer file exists, also one that holds `{}`. There the first run names the key. A new check in block (e) of `second-shift-doctor-selftest.sh` proves it. Verify: before the merge, a person copies the template over `.claude/tools/second-shift-doctor.sh` and commits it on this branch, and then `bash plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh` is green. Changed in build: a lane session may not edit files under `.claude/tools/`, so the copy is left to a person. | user-delegated | intent |
| D-8 | The two copies of that check | They must stay the same, byte for byte. run: `grep -c 'cmp -s "$CANARY_COPY"' plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh` → 1 | codebase-derived | fact |
| D-9 | `check-config-shadowing.sh` | It stays in this ticket. Its row for `tracker.branchPrefix` points at `skills/run/run.sh`. In its selftest the strip case and the missing-file case use that file too. | user-delegated | intent |
| D-10 | The exception list in `check-dispatchers-and-readers.sh` | The three agent exceptions go, and the list is empty. The rules and the variable for fixtures stay. run: `bash scripts/check-dispatchers-and-readers.sh` → "25 agents and 51 config keys checked" and exit 0, on a prototype | codebase-derived | fact |
| D-11 | The JSON contracts of the two design skills | They become plain sentences under "Output contract". `design-faithful` reports the screen, the analog, the self-verify result and the changed files, and whether it committed. When it did not commit, it gives the reason. `design-faithful-spec` reports the screens, the confidence, the number of Open Questions and the path of the spec, and does not commit. When a frame file is absent, both stop, do not guess, and say which file. | user-delegated | intent |
| D-12 | Readers of those JSON fields | None outside the two skills and the two wrappers. run: `git grep -lE 'failClosed\|artifactPath' -- plugins docs` → the two wrapper agents and the two skills | codebase-derived | fact |
| D-13 | Other wording in the two design skills | "a sonnet-tier self-judgment" in `design-faithful` becomes "a self-judgment", because only the wrapper set that model. The headings "Inputs (from the dispatch prompt)" and the descriptions stay. | user-delegated | intent |
| D-14 | `doc-routing.md` in the docs and in `doctor` | Its whole row in `docs/extension-points.md` goes, with the sentence on doc routing that points at it, and in `docs/extending.md` its line and the words "doc routing" in the table of section 2. The line in `extension-manifest.txt` and the fixture in `check-extensions-selftest.sh` stay, with no added comment. That fixture proves that `doctor` accepts the file. | user-delegated | intent |
| D-15 | Texts that describe the guess | They say that a run without the key stops: `README.md` (the `env-branch-prefix` row), `docs/onboarding.md`, `docs/config-schema.md`, the schema's texts for `branchPrefix` and `keyPattern`, and the readmes in `tools/tracker/` and `tools/tracker/jira/`. The comment above the prefix code in `run.sh` follows. Only descriptions change in the schema. | user-delegated | intent |
| D-16 | Counts and descriptions | `doc-updater` leaves the description in review-toolkit's `plugin.json`. The consumer template `SECOND-SHIFT.md` says "four design/figma reviewer agents". No `version` field changes. run: `ls plugins/design-toolkit/agents \| wc -l` → 6, two of them the wrappers | codebase-derived | fact |
| D-17 | Where the migration notes go | A new last bullet, **v21.0.0**, in `docs/migrations/README.md`, under "Breaking changes that are not config changes". The config version does not change. run: `gh release list --limit 1` → v20.2.0, so the next major is v21.0.0 | codebase-derived | fact |
| D-18 | What the migration notes say | `doc-updater`: nothing replaces it, and `.claude/second-shift/doc-routing.md` can be deleted or kept. The two agents: load the skill of the same name, which runs on the model and effort of the session. The prefix: set `tracker.branchPrefix`. To keep the branch names, use the prefix that the runs borrowed. `doctor` and `config-lint` do not report a missing key. A copied session-start check from an older release shows an old text until it is copied again. | user-delegated | intent |
| D-19 | PR title | `feat(review-toolkit,design-toolkit,dev-pipeline)!: the doc-updater agent, two design wrapper agents and the guessed branch prefix are gone`. The scope has no spaces and does not name `second-shift`, which changes but does not break. The `Changelog:` trailer has a `Migration:` line for each of the three. | user-delegated | intent |
| D-20 | The form of AC-3, AC-4 and AC-5 | Exempt, all three. AC-3 is the deletion of agent texts and of mentions in docs. AC-4 is instruction text of two skills. AC-5 is a doc. The behavior that goes with `branch-prefix.sh` is in AC-1, which has a test. | user-delegated | intent |

Options weighed:

- D-1: (a) remove the three parts in a major release — a consumer who uses one must change something; (b) keep them — text, tests and exceptions stay for parts with no known user. The operator (user-answered) chose (a) because no user is known.
- D-2: (a) No new mechanism: the refusal that exists today, with a message that names the key and both files — loses nothing; (b) a required key in the schema and `config-lint` — the ticket rules it out. The agent (user-delegated) chose (a) because the ticket asks for the present refusal.
- D-5: (a) extend `p4` — one case proves the refusal beside branches that would have won; (b) a new case — a second fixture for the same refusal. The agent (user-delegated) chose (a) because the repo extends a present case first.
- D-7: (a) correct the message in the template, and leave this repo's copy to a person — the comparison of the two files is red until the copy lands; (b) leave the message — a repo without the key reads at each session start that its prefix is derived, and then its run stops; (c) speak also with no config file or with an empty per-engineer file — a new check for cases that the run itself names; (d) take the comparison out of the suite — it weakens a test. The agent (user-delegated) chose (a) because this change makes the message false, and the build may not write the copy.
- D-9: (a) point the row at `run.sh` — the check stays green and useful; (b) delete the row — a published key loses its row; (c) delete the check — another ticket does that. The agent (user-delegated) chose (a) because it is the smallest edit that keeps the check true.
- D-11: (a) plain sentences with the same facts — the operator reads what was done; (b) delete the section — the rules on the commit and on absent files go with it. The agent (user-delegated) chose (a) because the ticket keeps both rules.
- D-13: (a) change only the words that the removal makes false — a small diff; (b) reword each "dispatch" in both skills — a wider diff, and a session can still give the skill to a subagent. The agent (user-delegated) chose (a) because each changed line must trace to the ticket.
- D-14: (a) keep the manifest line and its fixture as they are — the fixture turns red when the line goes; (b) add a comment beside the line — a note about a removed reader. The agent (user-delegated) chose (a) because the fixture already guards the line.
- D-15: (a) each text that names the script or the guess — no dead link and no false promise; (b) only the troubleshooting row — the onboarding still promises a borrowed prefix. The agent (user-delegated) chose (a) because the ticket allows no other mention.
- D-18: (a) one step for each part, and the two silent effects — a consumer knows what to do; (b) only the names of the removed parts — the reader must find the step alone. The agent (user-delegated) chose (a) because the ticket asks what to do for each.
- D-19: (a) `feat` with `!` and the three plugins — each of the three gets a major, as earlier removals did; (b) `refactor` with `!` — the same three majors, but it hides a changed behavior. The agent (user-delegated) chose (a) because the ticket names the three plugins.
- D-20: (a) exempt — no test of behavior can prove deleted or changed texts; (b) search the files for the words — the repo forbids it. The agent (user-delegated) chose (a) because an unattended intake may exempt criteria that are only docs or instruction text.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: with no prefix configured and two remote branches under one prefix, a build run ends in `env-branch-prefix` with exit 2 before the claim, and its message names `tracker.branchPrefix` and both config files
AC-2: in a repo that runs the lane, with a config that sets no prefix and no per-engineer file, the session-start check names `env-branch-prefix` and `tracker.branchPrefix`, and prints no `<derived from the remote>`
AC-3: exempt — deleted agent texts and mentions in docs, with the behavior in AC-1 (D-20)
AC-4: exempt — instruction text of two skills (D-20)
AC-5: exempt — a migration doc (D-20)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `env-branch-prefix` end of `run.sh` | contract (D-2) |
| S-2 | A build run in a repo with no config | decided (D-4) |
| S-3 | A `--review-only` run with no prefix | decided (D-3) |
| S-4 | The session-start message with no prefix | decided (D-7) |
| S-5 | What the two design skills report | decided (D-11) |
| S-6 | `doctor` in a repo that holds `doc-routing.md` | decided (D-14) |
| S-7 | Docs on the prefix | decided (D-15) |
| S-8 | The migration notes and the changelog | decided (D-18) |
| S-9 | `doctor` and `config-lint` on a missing prefix | out-of-scope — the ticket says that neither reports it. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, which had no numbered criteria. spec-reviewer: needs revision, with no blocker and 8 warnings. D-2, D-3, D-5, D-7, D-9 and D-14 to D-16 settle them. The amended ticket numbers its criteria, keeps their meaning and lists what stays. implementability-probe: 4 guess-points, 2 of them blocking. D-7, D-11 and D-14 settle them, and AC-2 of the ticket names its cases.

Split: not split. Three removals and their mentions fit one build session, and one major release carries them.

Explore: done. Read the prefix code of `run.sh`, the two agents' skills, the checks and each mention. Ran the changed cases and five suites on a prototype in a scratch clone.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — the Workflow tool is not available in this session

</details>
