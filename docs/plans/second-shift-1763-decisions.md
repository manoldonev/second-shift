# Decision record — #1763 Remove the public review benchmark, two intake evals and the issue forms

Receipt: v8

## Summary

The build deletes the public review benchmark with its helper kit, two intake evals, the issue forms with their checks, and `doctor --report`. `replay.py` keeps its one helper as a line of its own code. No review, build or intake prompt changes for a session. The build starts from a main that already holds #1755, #1756, #1761 and #1762. #1757 may merge while it builds, and #1760 merges after it, so `doctor --report` still has its "context coverage" block, which goes with the rest. Find each place by its text, not by a line number. When an earlier ticket removed a place already, skip it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The three items under "What goes" go. `review-replay-eval` and `decision-questions-eval` stay. | user-answered | intent |
| D-2 | Where the helper of `replay.py` lives | In `result_row` itself: one line that returns the ISO time and the segments, joined by ` \| `, with a newline. `KIT` and the `importlib.util` import go. The whole `agent-eval-kit` folder goes. Nothing else in `review-replay-eval` changes. | user-delegated | intent |
| D-3 | Proof that the replay kit still works | Its present suites cover the result row, so no new case is needed. run: `replay-selftest.sh, replay-arms-selftest.sh and replay-lead-selftest.sh on a trial copy with D-2` → 111, 39 and 52 passed, 0 failed | codebase-derived | fact |
| D-4 | The `review-correctness` lockstep markers | The two marker lines leave `pass-1-review.md`, because the benchmark held the only other copy. The text between them stays. The prompt that a session gets is the same, byte for byte. run: `cmp of the output of plain-review.sh prompt before and after, with and without a ticket` → no difference | codebase-derived | fact |
| D-5 | The code that strips such markers | It goes with them: the line in the `prompt` function of `plain-review.sh`, the sentence about it in the comment above, and the `LOCKSTEP-` pattern in the prompt check of `run-pass1-selftest.sh`. The marker handling in `run.sh` stays, because the review skill still has markers. | user-delegated | intent |
| D-6 | The rule to measure a change of the review model | It goes and nothing takes its place. That is the item in `scripts/derive-release.sh` and the bullet in `docs/releasing.md`. The sentence after the bullets that counts them gets the number that is left. | user-delegated | intent |
| D-7 | `docs/testing.md` | The "Benchmark" row and the section "Benchmark tier" go. The "Replay" row gains one clause: the operator starts a replay for a new model or a batch of changes. | user-delegated | intent |
| D-8 | Other places that name the benchmark | Its line in the list of slow suites goes. The comment in `verdict-join-selftest.sh` keeps the link to the SDK docs and loses `bench.py`. run: `git grep -n "code-review-bench" -- . ':!CHANGELOG.md' ':!docs/plans'` → on the trial: these two, plus one line in `check-eval-model-identity.sh`, which #1762 deletes | codebase-derived | fact |
| D-9 | Session names that start with `bench-` in `audit-toolkit` | The sweep keeps its rule for them, with its cases. Transcripts of old benchmark sessions still carry the name. | user-delegated | intent |
| D-10 | `scaffold-selftest.sh` | The two names in the loop and their rows go. The check kinds `files` and `lacks-name` go, and so does each file of the test repo that only the two evals needed. The suite stays for `decision-questions-eval`. run: `bash plugins/intake-toolkit/evals/scaffold-selftest.sh` → ALL PASS on a trial copy with these edits | codebase-derived | fact |
| D-11 | The folder `.github/ISSUE_TEMPLATE/` | It goes whole, `config.yml` included. That file only sets up the page that offers the forms. A new issue is then a blank issue. | user-delegated | intent |
| D-12 | The CI step for the forms | The whole step goes with its comment. `tests/issue-forms-selftest.sh` goes, and nothing is left in `tests/`. Nothing else in the workflows uses `check-jsonschema` or `pipx`. run: `grep -n "pipx\\|local/bin" .github/workflows/*.yml` → no output on the trial | codebase-derived | fact |
| D-13 | What leaves `doctor.sh` with `--report` | `REPORT_MODE`, the flag, its help lines, `redact_config`, `state_excerpt`, `emit_report` and its re-entry guard. `RESOLVE_RECORD` stands between these functions and stays, because the normal run uses it. Its comment loses the words on `--report`. run: `doctor-selftest.sh` → all green on the trial | codebase-derived | fact |
| D-14 | `doctor` after the change | Inputs: none, or `-h` / `--help` (optional). Outputs: the same checks and lines as before. Errors: the exit code is the number of FAILs, as before. `--report` gets the present answer for an unknown argument, on stderr, with exit 2. It gets no message of its own. | user-delegated | intent |
| D-15 | Tests of `doctor --report` | The `report` helper, every case that calls `--report`, and the fixture `config-with-secret.json` go. No new case, because the code that answers an unknown argument does not change. | user-delegated | intent |
| D-16 | Texts on `doctor --report` | The section in the `doctor` skill goes. In `docs/privacy.md` and `plugins/second-shift/README.md`, the sentence about the config that doctor prints for a bug report goes. | user-delegated | intent |
| D-17 | The copy in the maintainer's archive | The calling session makes it before the launch. The build does not make it or look for it, and names no archive in the PR. | user-delegated | intent |
| D-18 | PR title and trailer | `chore(dev-pipeline,intake-toolkit,review-toolkit,second-shift): remove the review benchmark, two intake evals and the issue forms`. The `Changelog:` entry says that `doctor --report` is gone and that a bug report is a blank issue, with `Migration: none.` No `!`, no `BREAKING CHANGE:` line and no migration note. | user-delegated | intent |
| D-19 | Old names in history | `CHANGELOG.md` and `docs/plans/` keep them. No other file says what was there. | user-delegated | intent |

Options weighed:

- D-1: (a) all three items — about 5,200 lines and their upkeep go; (b) a part of them — the rest keeps its upkeep. The operator (user-answered) chose (a) because they approved the plan with two exceptions that are not in this ticket. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) one line in `result_row` — the kit folder goes; (b) a kit with one function — a folder, a readme and a load by path for one line. The agent (user-delegated) chose (a) because the ticket says that `replay.py` keeps the helper.
- D-5: (a) remove the code — no prompt file has such a marker any more; (b) keep it — it handles a case that does not exist. The agent (user-delegated) chose (a) because this change makes it dead.
- D-6: (a) no rule — a change of the default review model needs no score; (b) point the rule at the replay kit — each such change then costs a paid replay. The agent (user-delegated) chose (a) because the ticket allows no replacement that it does not name.
- D-7: (a) keep one clause on when a replay starts — it is about a part that stays; (b) drop it with the section — nothing else says that a new model is a reason. The agent (user-delegated) chose (a) because the replay kit stays as it is.
- D-9: (a) keep the rule — old transcripts still count apart from real work; (b) remove it — a sweep over an older period counts them as real sessions. The agent (user-delegated) chose (a) because its input still exists.
- D-11: (a) the whole folder — GitHub shows a blank issue; (b) keep `config.yml` — a page with one choice and a docs link, and its comment names forms that are gone. The agent (user-delegated) chose (a) because the file has no purpose without the forms.
- D-14: (a) the present message for an unknown argument — no code; (b) a message that says the flag was removed — a note about something that is gone. The agent (user-delegated) chose (a) because the ticket wants no tombstones.
- D-15: (a) delete the cases — nothing is left to test; (b) a case that expects exit 2 for the flag — it guards an absence. The agent (user-delegated) chose (a) because tests go with the code they test.
- D-16: (a) remove the sentences — nothing prints the config for a report; (b) keep them — they describe a feature that is gone. The agent (user-delegated) chose (a) because a privacy text must be true.
- D-17: (a) the calling session copies first — the build session needs no access outside the repo; (b) the build copies — a public PR would then point at a private place. The agent (user-delegated) chose (a) because the ticket puts the copy first.
- D-18: (a) `chore` — a patch, and no one has to change a file or a setting; (b) a breaking title — a major release for a flag that a person typed by hand to fill a form; (c) `feat` — nothing new can be done. The agent (user-delegated) chose (a) because no consumer must act.
- D-19: (a) leave history alone — it was true when written; (b) edit it — CI refuses a change of `CHANGELOG.md`. The agent (user-delegated) chose (a) because these files are records.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. Present suites prove its criteria: the replay kit's own suites, and `doctor-selftest.sh` for `doctor` without flags. The first check below covers "nothing points at a removed file".

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `doctor.sh` command line | contract (D-14) |
| S-2 | The result row that `replay.py compare` writes | decided (D-2) |
| S-3 | The prompt of the ticket-only blind review | decided (D-4) |
| S-4 | The "New issue" page on GitHub | decided (D-11) |
| S-5 | The checklist in the release PR | decided (D-6) |
| S-6 | `docs/testing.md` and `docs/privacy.md` | decided (D-7, D-16) |
| S-7 | The labels that the forms set | out-of-scope — old issues still carry them |

## Checks

- test -z "$(git grep -lE 'code-review-bench|agent-eval-kit|implementability-probe-eval|receipt-provenance-eval|ISSUE_TEMPLATE|issue-forms|review-correctness|emit_report|config-with-secret|[Dd]octor.* --report([^e]|$)|config for a bug report' -- . ':!CHANGELOG.md' ':!docs/plans')"
- bash scripts/check-lockstep-pairs.sh
- bash plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, by small text edits. Intake settled its points with D-2, D-4, D-6, D-11 and D-18. No implementability-probe, because the ticket has no AC block.

Split: not split. Three removals with one approval, and they fit one build session.

Explore: done. Searched for callers on main at `2f03eff5`. Made nearly all the changes on a trial copy: 63 files, 11 lines added, 5,253 removed. Ran the replay suites, `doctor`, `plain-review`, `run-pass1`, `scaffold` and `derive-release` suites there, all green.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
