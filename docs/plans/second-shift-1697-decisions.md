# Decision record — #1697 A build and an intake may use a present test to prove a criterion

Receipt: v7

## Summary

The build prompt, the intake texts and pass 1 of the review say that a present test can prove a criterion and that message wording needs no test. No check, lint or exit code changes. An extended case proves that the check accepts a present test that the change extends.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code, with its proof. `user-answered` = the operator answered this question.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the build prompt says about tests | The Test intent part of the prompt says four things. Look first for a present test that covers the behavior, and extend it. One test can prove several criteria. Write a new test only when no present test fits. Write no test that checks only the words of a message. The sentences stand beside the present text of that part, because case `pc1` of `run-record-selftest.sh` pins it. | user-delegated | intent |
| D-2 | The check that a test fails without the change | No line of it changes. It puts the test files of the head on the tree of the record commit, so an extended present test fails there and is accepted. A present test that nobody extends stays red unless the record says `holds`. | user-delegated | intent |
| D-3 | Words and message | That a message appears, when it appears, and the value in it are behavior. The rest of its text is wording. The build prompt, the intake texts and `CLAUDE.md` use this line. | user-delegated | intent |
| D-4 | What the intake texts say | An `AC-n` line states a behavior, not a new test. A criterion that is only the wording of a message takes `exempt`, as documentation does. An unattended intake may write that line, with a `user-delegated` row, and lists it in its report. An intake that can ask still asks. The rule on exemptions in the agent `implementability-probe` gets the same words, or it would report each such line. | user-delegated | intent |
| D-5 | Pass 1 of the review | `pass-1-review.md` gets one more line of its own after the line on acceptance criteria. A test that existed before the change can prove a criterion. A criterion that is only documentation, instruction text or message wording needs no test. The present line stays word for word. | user-delegated | intent |
| D-6 | `CLAUDE.md` | The section "A change that people notice lands with a test" says that a message counts because it appears, not for its words, and to extend a present case before adding one. | user-delegated | intent |
| D-7 | The proof that an extended present test is accepted | Case `cs2` of `run-cases-selftest.sh` is extended. Its fixture commits a weaker version of the tagged suite on main, where `sel1` lacks the assertion on the change. The present rows of `cs2` stay and must pass. | user-delegated | intent |
| D-8 | Case `cs5` of the same suite | It goes. It tests a helper of the test library, and it runs all fixtures of `run-claim-selftest.sh` for that. | user-delegated | intent |
| D-9 | The form of AC-3 | Exempt. The criterion is only instruction text for the build, the intake and the review. The operator gave the agent the choice for such criteria. No suite gets a case for the new sentences. | user-delegated | intent |
| D-10 | The form of AC-4 | AC-4 is `holds`: its tagged test keeps a behavior that the check has already, so it passes without the change too. The operator answered "Yes" on 2026-12-24 to the question whether these tickets may use such a proof. | user-answered | intent |
| D-11 | PR title | `feat(dev-pipeline,intake-toolkit): a present test can prove a criterion`. The `Changelog:` trailer names the build prompt, the intake texts and pass 1, and says `Migration: none`. | user-delegated | intent |
| D-14 | The time table of the suites | The row of `run-cases-selftest.sh` in `tools/selftest-suite-timings.tsv` stays. Its seconds come from a CI run of main, which this change cannot measure. | user-delegated | intent |
| D-12 | A present suite pins the line of pass 1 | `run-selftest.sh` compares the whole line, so a new line beside it breaks no case. run: `grep -c "Review the diff for completeness. Check every acceptance criterion" plugins/dev-pipeline/skills/run/run-selftest.sh` → 1 | codebase-derived | fact |
| D-13 | An extended present test is accepted today | run: `SELFTEST_CASES=cs2 bash plugins/dev-pipeline/skills/run/run-cases-selftest.sh` → 4 passed, 0 failed, with a weaker `run-x-selftest.sh` on the record commit of a scratch copy | codebase-derived | fact |

Options weighed:

- D-1: (a) change the instruction text — the build stops adding a test for each criterion; (b) No new mechanism: leave the prompt, which already allows several ids on one test — the suites keep growing; (c) a limit on test lines — a new gate that can block a needed test. The agent (user-delegated) chose (a) because the operator decided to relax the rule, and the text is where it lives.
- D-2: (a) no change — it accepts the extended test already; (b) accept an unchanged present test too — a criterion could then pass with no proof that the change did it. The agent (user-delegated) chose (a) because the ticket asks only for a present test that the change extends.
- D-3: (a) appearance, moment and value are behavior — a lost warning still needs a test; (b) all of a message is wording — a lost warning would go unseen; (c) the whole text is behavior — this is the rule of today. The agent (user-delegated) chose (a) because the operator excused only the wording.
- D-4: (a) allow the line for wording in an unattended intake too — no question for a sentence; (b) keep it for documentation only — each wording criterion then needs the operator. The agent (user-delegated) chose (a) because the operator decided that wording needs no test.
- D-5: (a) one line in pass 1 — the review and the build follow the same rule; (b) leave pass 1 — it reports a missing test as a blocker, and the build writes it after all. The agent (user-delegated) chose (a) because the relaxed rule has no effect while pass 1 asks for the test. The file is beyond the words of AC-3.
- D-6: (a) correct the section — it holds the rule for this repo; (b) leave it — it lists "a message that someone acts on" with no limit. The agent (user-delegated) chose (a) because a session reads both texts.
- D-7: (a) extend `cs2` — it launches the check already, and the new rule asks for this; (b) a new case — one more launch of the scheduler. The agent (user-delegated) chose (a) because it follows the rule that this ticket makes.
- D-8: (a) delete it here — this slice alone edits the suite; (b) delete it in #1698 — two slices would edit one file. The agent (user-delegated) chose (a) because the split keeps each file in one slice.
- D-9: (a) exempt — no test can prove wording; (b) search the prompt for the words — the repo forbids it. The agent (user-delegated) chose (a) because the operator gave the agent the choice for criteria that are only instruction text.
- D-14: (a) leave the row — a number that is too high only moves the suite; (b) guess a new number — not measured. The agent (user-delegated) chose (a) because the next refresh from CI corrects it.
- D-10: (a) `holds` — says what is true, and the test keeps it so; (b) a test that fails without the change — there is none, because the check accepts an extended test already. The operator chose (a).
- D-11: (a) `feat` — the build and the intake may do something new; (b) `docs` — hides a change of what a run does. The agent (user-delegated) chose (a) because the texts steer a run in every repo that uses the plugins.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-3 AC-4

AC-3: exempt — only instruction text of the build prompt, the intake skills, pass 1 and `CLAUDE.md` (D-9)
AC-4: holds — the check accepts a tagged test that exists on the record commit and that the change extends (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The build prompt's text on tests | decided (D-1) |
| S-2 | The intake texts on the `AC-n` lines and the `exempt` form | decided (D-4) |
| S-3 | The prompt of pass 1 | decided (D-5) |
| S-4 | The test section of `CLAUDE.md` | decided (D-6) |
| S-5 | The log and the exit codes of the check | out-of-scope — no line of the check changes (D-2) |

## Checks

- `test "$(grep -v '^ *#' plugins/dev-pipeline/skills/run/run-cases-selftest.sh | grep -oE '"\((cs2|cs3|cs4)\)' | sort -u | wc -l)" -eq 3`

## Intake steps

Requirements: the ticket body as written. spec-reviewer on #1681: needs revision, 1 blocker and 6 warnings. All are settled in #1681, in this ticket or in a sibling slice. implementability-probe: 5 guess-points. 4 are settled (D-1, D-4, D-9, D-14). The form of AC-4 is D-10, which the operator answered.

Split: split of #1681 into #1697 (the rule), #1698, #1699, #1700 and #1701 (one area of suites each). No two slices edit one file. This receipt is for #1697.

Explore: done. Read the suites of this area, their production files, `run.sh`, the lints that name suites, and the open pull requests that change them.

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
