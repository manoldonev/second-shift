# Decision record — #1756 Remove docs, checks and an eval that no longer have a subject

Receipt: v8

## Summary

The build deletes nine groups of docs, checks and test data that have no subject any more. Two of them touch shipped behavior in a small way: `config-lint` loses the messages for version 1 keys and refuses those keys with its general message, and one unused lint leaves `dev-pipeline`. No run changes. The build starts from a main that already contains #1755, so find each place by its text, not by a line number.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes | The nine items of the ticket. | user-answered | intent |
| D-2 | Which messages item 1 means | Every message that sends the reader to `v1-to-v2.md`: `stageWorkflows`, `implementDelegates`, `planGates`, `unitTestScope`, `testFile`, `gates.figma`, `gates.apiTests`, `gates.costTracking`, and the "apply v1-to-v2.md first" tail. Some of these keys were still legal in version 2, so do not sort them by version. run: `grep -c "v1-to-v2" plugins/dev-pipeline/tools/config-lint.sh` → 9 lines, one per name above | codebase-derived | fact |
| D-3 | What else in `config-lint.sh` goes with them | The five names leave both copies of each "unknown keys" allowlist, else the keys pass in silence. The comment above `unitTestScope` goes. The note about `integrationTest`, `apiTest` and `build` in the `commands` message goes too: it sends the reader to `docs/migrations`, which then says nothing about them. Every version 2 message stays. | user-delegated | intent |
| D-4 | Where the general message leads | Both general messages, `unknown top-level keys: …` and `commands.<id>: unknown keys`, end with `(docs/config-schema.md lists the keys)`. Today the first one names no document, and the ticket asks for one. The other "unknown keys" messages stay as they are. | user-delegated | intent |
| D-5 | What refuses the three `gates` keys | The message for the whole `gates` block, which stays and names `v2-to-v3.md`. No new check inside the block. run: `config-lint.sh on a trial copy with the messages removed, one config per key` → `gates was removed in configVersion 3 — delete the block (docs/migrations/v2-to-v3.md)` for each of the three | codebase-derived | fact |
| D-6 | The test for item 1 | `config-lint-selftest.sh` gets one loop that builds a config with `jq` for each of the eleven keys of D-2 and D-3, one key per config, and expects the message of D-4 or D-5. The two `invalid-removed-commands-*` fixtures and their rows go. The version 1 keys leave `invalid-removed-keys.json`, `invalid-type-gaps.json` and their rows. Version 0, 1 and 2 configs still get their pointer to `v2-to-v3.md`. | user-delegated | intent |
| D-7 | `docs/migrations/README.md` | "Honest history" keeps one sentence: other breaking changes take a major tag without a `configVersion` bump, and are listed below. "One filename, two namespaces", the `v1-to-v2.md` list entry, the v13 and v14 entries and the sentence about upgrading across them go. The bullets at the top stay as they are: they hold the rule in force. Keep every entry that #1755 adds. | user-delegated | intent |
| D-8 | `docs/extending.md` | Remove the paragraph under the decision table, sections 3.6 to 3.8, the banner of the case study, its retired config block and its two retired table rows. Section 3.9 becomes 3.6. Reword what still leans on them: the intro and the last sentence of the case study's own text, its list of what the pack ships and what a repo copies (only the reviewer and the skill stay), section 4's parenthesis, the last sentence of the Workflows bullet, the note at the end of the study and the closing paragraph. | user-delegated | intent |
| D-9 | Who points at `check-config-shadowing.sh` | Four places change. `docs/config-schema.md` ("A published key has a reader") and `docs/extending.md` 3.1 name `scripts/check-dispatchers-and-readers.sh` instead. The section in `docs/extension-points.md` goes. The comment and the `grep` in `scripts/check-dispatchers-and-readers.sh` lose the name. run: `git grep -l "check-config-shadowing" -- ':!CHANGELOG.md' ':!docs/plans'` → these four files, the script and its selftest | codebase-derived | fact |
| D-10 | The Jira readme | The two rows for dead operations are `post-status-comment` and `set-status`. The `close-out` row stays: it is a step that Jira does not have. The sentence with the link to `../README.md` goes, and so does "≤5". run: `grep -c "no-op" plugins/dev-pipeline/tools/tracker/jira/README.md` → 3 | codebase-derived | fact |
| D-11 | The notice about workflow files | In `check-frozen-files.sh` the notice, its counter, its closing message and the text about two tiers go. Exit codes and the other messages stay. In `derive-release-selftest.sh` the whole block "frozen-files ADVISORY tier" goes. | user-delegated | intent |
| D-12 | The T0 note | The whole section goes, "Rung-1 limitation" included. "The trust boundary" gets one or two sentences: an edit of `.github/workflows/**` is not enforced, because CI runs from the file that the PR changes, and the operator's read of the diff is the only control. `CLAUDE.md` drops "and the T0 note". The gate table of `docs/releasing.md` drops the advisory half. `.claude/second-shift/review-context.md` says "enforced and what is not" in place of "only visible": a build may not edit that folder, so the calling session commits this one line by hand after the build's first push. | user-delegated | intent |
| D-13 | Whether the schema-id probe covers something else | No. The real call fails by itself on an unknown id. run: `check-jsonschema --builtin-schema vendor.no-such-schema .github/ISSUE_TEMPLATE/config.yml` → rc 2 with version 0.37.4: "is not one of" | codebase-derived | fact |
| D-14 | What else leaves with the issue-form fixtures | The row for `check-jsonschema --help` in `scripts/fail-open-sites.tsv`, or that check goes red. The sentence in `tools/run-selftests.sh` that names the step as its model loses that comparison. run: `git grep -n "issue-forms step\|check-jsonschema --help" -- scripts tools` → one line in each file | codebase-derived | fact |
| D-15 | `discovery-recall-eval` in `scaffold-selftest.sh` | Three places: the path in the list of files of the test repo, the name in the loop, and its four rows. run: `bash plugins/intake-toolkit/evals/scaffold-selftest.sh` → ALL PASS on a trial copy without them | codebase-derived | fact |
| D-16 | `docs/review-panel-yield.md` | The copy in the maintainer's archive exists already, so the build only deletes. Its row in `scripts/no-archeology-baseline.tsv` goes. The comments in `check-emit-deadline.sh` and its selftest keep every figure and lose the file name: write "in a measurement of 47 review rounds". | user-answered | intent |
| D-17 | PR title and trailer | Title: `chore(dev-pipeline,intake-toolkit,review-toolkit): remove docs, checks and an eval that no longer have a subject`. The `Changelog:` entry says that `config-lint` refuses version 1 keys with its general message and that `check-config-shadowing.sh` is gone, with `Migration: none.` No `!` and no `BREAKING CHANGE:` line. | user-delegated | intent |
| D-18 | What takes the place of the removed parts | Nothing: no replacement, no note about what was there, no new check in the repo. `CHANGELOG.md` and `docs/plans/` keep the old names, because they are history. | user-delegated | intent |

Options weighed:

- D-1: (a) all nine items — about 1,700 lines and their upkeep go; (b) a part of them — the rest keeps costing upkeep. The operator (user-answered) chose (a) because they approved the recommended removals as a whole. Operator: "yes, all as recommended"
- D-3: (a) the note goes with the messages — `commands` keys of version 1 get the plain message; (b) the note stays — it sends the reader to a folder that no longer explains it. The agent (user-delegated) chose (a) because the ticket wants every message to lead to a document that helps.
- D-4: (a) `docs/config-schema.md` — it lists the keys that exist, so it helps with an old key and with a typing error; (b) `docs/migrations/v2-to-v3.md` — it does not mention these keys; (c) no pointer — the ticket's second criterion fails. The agent (user-delegated) chose (a) because it needs no new text about old keys.
- D-6: (a) one loop with one key per config — a key that is let in again fails by name; (b) all keys in one fixture — one refused key hides another that passes. The agent (user-delegated) chose (a) because the `commands` message does not name the key.
- D-7: (a) leave the bullets — they speak of the current version's document, so they stay true; (b) add an exception for version 1 keys — it is a new note about something that is gone. The agent (user-delegated) chose (a) because the ticket says that the rule in force stays.
- D-8: (a) keep the case study with its two live parts — it is the only full example; (b) delete the whole study — the ticket removes only the parts that rest on the retired points. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-11: (a) delete the cases — nothing is left to test; (b) keep one that expects silence — it guards an absence. The agent (user-delegated) chose (a) because the ticket says "with its cases".
- D-12: (a) the whole section — the ticket names the T0 note, and the rung-1 part describes a deleted check; (b) keep the rung-1 part — it then stands without its context. The agent (user-delegated) chose (a) because the ticket allows one or two sentences and no more.
- D-16: (a) delete the public copy — the record lives on in the archive; (b) keep the page — it measures a panel that the lane no longer starts. The operator (user-answered) chose (a) because the measurements move to the archive. Operator: "yes, all as recommended"
- D-17: (a) `chore` — a patch, and no run changes; (b) `feat` — nothing new can be done; (c) a breaking title — no config that passed is refused now. The agent (user-delegated) chose (a) because the ticket says that nothing here changes what a run does.
- D-18: (a) nothing — the text and the upkeep go; (b) a short note at each place — a reader learns about a thing that is not there. The agent (user-delegated) chose (a) because the ticket is about removal.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-6 holds the one behavior that needs a test, and the check below covers the first criterion.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `config-lint` on a config with a version 1 key | decided (D-4) |
| S-2 | `config-lint` on a config with a `gates` key | decided (D-5) |
| S-3 | `config-lint` on a version 0, 1 or 2 config | decided (D-6) |
| S-4 | The output of `check-frozen-files.sh` on a workflow edit | decided (D-11) |
| S-5 | `docs/extending.md` | decided (D-8) |
| S-8 | `docs/migrations/README.md` | decided (D-7) |
| S-6 | `run.sh` on an old config | out-of-scope — it has its own list and does not call `config-lint` |
| S-7 | The issue forms and their selftest | out-of-scope — they stay as they are |

## Checks

- test -z "$(git grep -lE 'v1-to-v2|review-panel-yield|check-config-shadowing|discovery-recall-eval|issue-forms-fixtures|tracker/github|T0 note|README.md#the-pipeline-dev-pipelinerun' -- . ':!CHANGELOG.md' ':!docs/plans' ':!scripts/derive-release-selftest.sh')"

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, on item 1 only. Intake settled that with D-2 to D-5, and its warnings with D-7, D-10 and D-16. No implementability-probe, because the ticket has no AC block.

Split: not split. Nine removals with one cause, one approval and one PR. They fit one build session.

Explore: done. Checked every item and searched for callers on main at `2f03eff5`. Deleted the files and removed the messages on a trial copy, and ran the repo's checks there.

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
