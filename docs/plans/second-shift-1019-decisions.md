# Decision record — #1019 dev-pipeline: Jira PR-body conventions follow the consumer's template

Receipt: v6

## Summary

Under jira, a build puts the line `Closes [KEY]` where the repo's PR template asks for the ticket. The check, the review skill and the herdr launcher find the line under any heading or none. There is no new setting. A PR body that passes the check today still passes.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Settings, or follow the template | "small" (2026-12-23): the ticket line goes wherever the repo's template asks, with nothing to configure. A repo cannot change the wording of the line or move the marker off line 1. Departs from the ticket's Scope: Config for the jira tracker: the ticket section's heading and the ticket-reference line form, and where the `built-by:` run marker sits. | user-answered | intent |
| D-28 | What happens to the criteria | AC-3 and AC-6 are retired. AC-1, AC-2 and AC-4 lose their parts on configured values. AC-7 is new, for the two readers that the ticket did not name. Departs from AC-1: WHEN no PR-convention config is set THEN the build prompt and the check behave exactly as today. Departs from AC-2: WHEN a ticket heading and reference form are configured THEN the build prompt asks for them and the check accepts a body carrying them and rejects one without them. Departs from AC-3: WHEN the marker is configured as a non-rendering marker THEN the check finds it anywhere in the body and does NOT require it on line 1. Departs from AC-4: The build prompt and the check read the same configured values; a selftest fails if they diverge. Departs from AC-6: config-lint accepts the new keys and rejects malformed values. | user-delegated | intent |
| D-2 | Who reads or writes the ticket line today | Four places. The ticket names only the first two. run: `git grep -nil 'jira items' origin/main -- plugins ':!*selftest*' ':!*README.md'` → `run.sh` (prompt and check), `herdr-adapter.sh`, `review/SKILL.md` | codebase-derived | fact |
| D-10 | The prompt | Under jira, item 4 asks for the line `Closes [KEY]`. The build puts it where the template asks for the ticket, and it replaces the template's own ticket line when it has one, also a line in another form. When the template does not ask, or there is none, the line stands here under the heading `### Jira Items`. The github text does not change. | user-delegated | intent |
| D-5 | The one rule for the ticket line | `closes`, in any letter case, then spaces, then the key in square brackets, on one line. Where the key is not known, it has the shape `[A-Za-z][A-Za-z0-9_]*-[0-9]+`, as in the launcher today. No letter stands directly before `closes`. The line can stand anywhere in the body, under any heading or none. It can be a list item and can hold other text, as today. | user-delegated | intent |
| D-29 | What guards against a wrong or missing line | The brackets close the key, so `[PROJ-12]` does not match for `PROJ-1`. Another ticket's line alone does not match. A key without `Closes`, an unfilled `Closes []` and no line at all each fail. The finding reads `PR body must carry 'Closes [KEY]'`. A body with a second ticket passes, as today. | user-delegated | intent |
| D-3 | Whether `pr-ticket.sh` stays | No new file. With no settings, the rule is one line in each reader: a `grep` in `pr_conventions`, a `grep` and a `sed` in `cmd_review`, one expression in the `jq` filter of the review skill. The two awk blocks go. The tests of D-20 hold them together. | user-delegated | intent |
| D-6 | The three one-line forms agree | They do. run: `bash small.sh` → the same keys from all three on 7 bodies: a CRLF list item, a line under another heading, no heading, a longer key, an unfilled `Closes []`, two tickets, and `encloses [KEY]`; the same output under bash 3.2 of macOS | codebase-derived | fact |
| D-14 | Step 1 of the review skill | The one `jq` filter stays. Its bracket form becomes an expression that finds the line of D-5 also inside a list item, and prints only that part. `Fixes [KEY]` and `Resolves [KEY]` are no longer read, because the check never accepted them. The github and baseline parts stay. The expression uses no lookbehind (D-31). With more than one key, the ticket is the one in the record's file name. The tracker note at the top of the skill no longer names a heading. | user-delegated | intent |
| D-31 | The filter runs in two engines | `gh --jq` refuses a lookbehind that `jq` accepts, so a test under `jq` alone would not see the break. A form with a group before `closes` works in both. run: `gh api rate_limit --jq '"Closes [A-1]" \| scan("(?<![a-z])Closes")'` → `invalid regular expression`; the group form under `gh` and under `jq` → the same three keys | codebase-derived | fact |
| D-15 | A gap that this closes | The filter does not read a list item today, the usual form in a template. run: `printf '%s\n' '- Closes [PROJ-12]' 'Closes [PROJ-12]' \| jq -Rr 'capture("^\\s*(?<l>closes\\s+\\[[A-Za-z][A-Za-z0-9]*-\\d+\\])\\s*$"; "i").l'` → one line: only the second is read | codebase-derived | fact |
| D-16 | The herdr launcher | `cmd_review` uses the rule of D-5. No key and more than one key still end with exit 1 and open nothing. A second ticket in prose or in another section now counts, and the message names the tickets. A ticket line inside the scheduler's run block does not count, as in `run.sh --review-only`. The message for no ticket no longer names a heading. Changed in build: the run block copies the text of record rows, so a quoted ticket line there stopped the launcher on a PR that closes one ticket. | user-delegated | intent |
| D-30 | The reader that #995 adds | `run.sh --review-only` takes the ticket from the PR body. When that code looks for a heading under jira, this build changes it to the rule of D-5. It keeps leaving out the run block, and it keeps refusing a second key. The change gets a case in the suite of #995. When there is no such heading, nothing changes. The code of #995 did not exist at intake, so the build reads it first. | user-delegated | intent |
| D-13 | Marker, record link and `Record baseline:` | No change. The marker stays on line 1. The other two may stand anywhere already. run: `grep -nF -e 'grep -qF "$RECORD_REL"' -e '/^Record baseline: ' plugins/dev-pipeline/skills/run/run.sh` → the check searches the whole body, and `baseline_follows` tests every line | codebase-derived | fact |
| D-17 | The build skill | It restates no form today. The ticket's line `build/SKILL.md:36` is out of date. run: `grep -nE 'Closes \[\|Jira Items\|built-by' plugins/dev-pipeline/skills/build/SKILL.md` → no match | codebase-derived | fact |
| D-18 | Whether `build/SKILL.md` changes | It does not (D-17). The ticket body now says so. Departs from the ticket's Scope: `build/SKILL.md:36` restated in lockstep. | user-delegated | intent |
| D-20 | Where the test cases go | No new suite. In `run-claim-selftest.sh`, case x5 turns round: the line outside `### Jira Items` now passes. New cases beside it cover the refused bodies. In `herdr-adapter-selftest.sh`, r5 changes, and a new case takes the filter out of `review/SKILL.md`, runs it, and compares it with the launcher on the same bodies. Both suites use the same forms: another heading, no heading, a list item, a key with an underscore or a longer key. The check is tested through runs, not taken out of `run.sh`. The new case also fails on a lookaround in the filter. Departs from AC-5: A `run-selftest.sh` case fails without the change, per variant. | user-delegated | intent |
| D-21 | The fake session | `run-selftest-lib.sh` does not change, because the fails-without-the-change check copies only the tagged suites. A new body comes from a wrapper in the suite, set as `RUN_CLAUDE` after `fixture`. The wrapper takes the ticket line from the prompt. | user-delegated | intent |
| D-23 | Texts | `tools/tracker/README.md`, `tools/tracker/jira/README.md` and the header of `herdr-adapter.sh` say that the line goes where the template asks, with `### Jira Items` as the fallback. | user-delegated | intent |
| D-25 | Line to #1020 | This ticket owns where the ticket line stands and how it is found. #1020 owns who decided a departure and what the verdict says about it. This build does not touch the departure rules, `verdict-check.sh` or the review steps after step 1. | user-delegated | intent |
| D-26 | Order | The build starts after #1616, #1611, #1617 and #995 are merged. Items 1 and 4 of the build prompt are not in a block that #1617 moves, so they stay in `run.sh`. PRs #1570 and #1573 also edit `run.sh` and must not build at the same time. | user-delegated | intent |
| D-27 | PR title and trailer | `feat(dev-pipeline): under jira the ticket line goes where the repo's PR template asks`. The body has a `Changelog:` trailer. Migration: none. | user-delegated | intent |

Options weighed:

- D-1: (a) "small" — the ticket line goes wherever the repo's template asks, nothing to configure; a repo cannot change the wording of the line or move the marker off line 1; (b) "settings" — three new settings per repo. The operator chose (a). No reason was given.
- D-28: (a) retire and reword the criteria under their ids — the review grades what the operator chose; (b) keep the old text and rely on D-1 — every review round would fail on them. The agent chose (a) because the review reads the ticket first.
- D-10: (a) the template's place, with today's heading as the fallback — a repo without a template sees no change; (b) no fallback heading, as under github — the line would stand alone in the body. The agent chose (a) because it keeps today's result.
- D-5: (a) anywhere in the body and in the line — every body that passes today still passes; (b) only a line that holds nothing else — fewer chance matches in prose, but a body with text after the key would start to fail. The agent chose (a) because present bodies must keep passing.
- D-29: (a) the brackets and the word, as under github — the present strength without the heading; (b) refuse a body with a second ticket too — a PR that closes two tickets passes today and would fail. The agent chose (a) because present bodies must keep passing.
- D-3: (a) No new mechanism: one line in each reader, as the github arm of `pr_conventions` has — three short forms, held together by tests on the same body forms; (b) the tool `pr-ticket.sh` — one form, but a new script, its suite and its calls to replace three lines. The agent chose (a) because without settings there is nothing to hold in one place.
- D-14: (a) change the one filter — the session still runs one command; (b) read the key only from the record's file name — it always exists, but a wrong ticket line would go unseen. The agent chose (a) because it is the smaller change.
- D-16: (a) the rule of D-5 on the body without the run block — a PR that closes one ticket opens, and the launcher and `--review-only` agree; (b) the rule of D-5 on the whole body — a row that quotes another ticket's line stops the launcher; (c) keep the heading — the launcher could not open a PR that follows its template. The build chose (a) because of AC-7.
- D-30: (a) align it in this build — all readers agree; (b) leave it — `--review-only` could refuse a PR that the check accepts. The agent chose (a) because #995 is merged first.
- D-18: (a) amend the ticket — the review grades against the present file; (b) leave it — the review looks for a change that has no place. The agent chose (a) because the skill points to the prompt.
- D-20: (a) the present suites — the cases to change stand there; (b) a new suite — x5 and r5 must change in any case. The agent chose (a) because it adds no file.
- D-21: (a) a wrapper in the suite — the old tree has all that the suite needs; (b) new behaviors in the library — a case would fail there for the wrong reason. The agent chose (a) because of that check.
- D-23: (a) the texts that name the heading — they would be wrong; (b) also `docs/config-schema.md` — it has no line on this. The agent chose (a) because nothing else states the rule.
- D-25: (a) split by subject — each ticket keeps its criteria; (b) one build for both — a larger diff with two subjects. The agent chose (a) because the calling session set that line.
- D-26: (a) after the four — no conflict; (b) now — `run.sh` and the review skill conflict. The agent chose (a) because the calling session set that order.
- D-27: (a) `feat` — consumers get a new behavior; (b) `fix` — the old heading rule was a choice, not a defect. The agent chose (a) because it is the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-4 AC-5 AC-7

AC-1: a jira run whose PR body has `Closes [KEY]` under `### Jira Items` and the marker on line 1 gets no finding on the ticket line
AC-2: the jira prompt asks for the line at the template's place and names the fallback heading; a body with the line under another heading, and one with the line under no heading, end `approved`; a body without the line, and one with only a longer key that starts the same, are sent back with the finding that names `Closes [KEY]`
AC-4: a body built from the ticket line that the prompt names passes the check, on the body forms of D-20; on one set of bodies, the filter taken from the review skill and the launcher find the same keys
AC-5: case x5 of `run-claim-selftest.sh`, turned round, fails on the code before the change
AC-7: for a line under another heading, under none, and as a list item, the filter taken from the review skill prints the key and `herdr-adapter.sh review` opens the review of that ticket

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Item 4 of the build prompt | decided (D-10) |
| S-2 | The ticket line in a jira PR body | decided (D-5) |
| S-3 | The finding of the PR-conventions check | decided (D-29) |
| S-4 | Step 1 of the review skill | decided (D-14) |
| S-5 | `herdr-adapter.sh review` and its messages | decided (D-16) |
| S-6 | `run.sh --review-only` | decided (D-30) |
| S-7 | Marker, record link and baseline line | decided (D-13) |
| S-8 | PR bodies under the github tracker | out-of-scope — the ticket excludes them. |

## Checks

- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-no-archeology.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`

## Intake steps

Requirements: a written ticket, amended twice. spec-reviewer read the first form: three blockers, on the missing readers, the line form and the marker. D-2, D-5 and D-1 answer them. The operator then chose "small", and the body and this record were rewritten. implementability-probe on the new form: five criteria covered, two retired. Its five guess-points are in D-3, D-5, D-10, D-14, D-20, D-30 and D-31.

Split: not split. A few lines in three files, two READMEs and two suites.

Explore: done. Read every reader and writer of the PR body lines and the suites with jira cases. Read the records of #1616, #1611, #1617 and #995. Tried the three forms of the rule on the same bodies. The PR templates of the Jira repos at hand all use the line `Closes [KEY]`, and all but one use the heading of today.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
