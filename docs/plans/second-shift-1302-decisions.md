# Decision record — #1302 The lane review never applies the calibration-claim expiry the docs promise

Receipt: v6

## Summary

A repo can write a calibration claim with a `reverify-by` date in `review-context.md`. The docs say that a claim past its date is treated as absent, but the lane review prompt does not say it. This ticket adds that rule to the prompt that `run.sh` gives the review session, and to `skills/review/SKILL.md`. The three docs stay as they are.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | State the rule in the lane, or narrow the docs | State the rule in both lane review prompts, which is option (a) of the ticket. The change is not replayed. | user-delegated | intent |
| D-2 | The exact text | ``A claim in a fenced `second-shift-claims` block of `review-context.md` counts only while it is in date. When today is past its `reverify-by` date, or it has no date in the form YYYY-MM-DD, treat the claim as absent: do not lower or drop a finding because of it.`` | user-delegated | intent |
| D-3 | A claim with no date, or with a date that cannot be read | It is absent, as D-2 says. The contract makes the date mandatory and lets a claim calibrate severity only while it is in date. A claim is still in date on the `reverify-by` day itself. Text outside a claims block is not covered and keeps its effect of today. | user-delegated | intent |
| D-4 | What the rule mirrors | The contract in `docs/extension-points.md`, "Verified calibration claims", and the rule in `lead-pass-checklist.md` and `security-reviewer.md`. All three say that a claim past its date is absent. run: `git grep -lE 'past its (.reverify-by.\|date)' origin/main -- docs/extension-points.md plugins/review-toolkit` → those three files | codebase-derived | fact |
| D-5 | How the two copies stay equal | A verbatim LOCKSTEP pair named `review-claim-expiry`, as the neighboring blocks are. In `run.sh` it is a quoted heredoc through `grep -v 'LOCKSTEP-'`, directly after the "Read .claude/second-shift/review-context.md" line, which stays unchanged. In `SKILL.md` it is a block at the end of step 3. | user-delegated | intent |
| D-6 | How the session knows the date | Claude Code gives each session today's date, so the prompt passes none. run: `grep -l "Today's date is 20" <transcripts of the 12 newest headless lane reviews>` → 12 of 12 files | codebase-derived | fact |
| D-7 | The blind sessions: pass 1 and the plain review | No change. Their prompts do not name `review-context.md`, claims or maturity. The review session judges their findings and reads this rule. run: `git grep -ciE 'review-context\|second-shift-claims\|maturity' origin/main -- plugins/dev-pipeline/skills/run/plain-review.md plugins/dev-pipeline/skills/run/pass-1-review.md` → no output | codebase-derived | fact |
| D-8 | Onboarding | No change, because it writes no claims block. run: `git grep -ci 'claims' origin/main -- plugins/second-shift/skills/onboard/tools/scaffold-review-context.sh` → no output | codebase-derived | fact |
| D-9 | What the verdict says about an expired claim | The rule asks for no line. The finding stays in the verdict, and that is the visible effect. | user-delegated | intent |
| D-10 | Where the test goes | One new assertion in fixture `(a)` of `run-selftest.sh`, beside the assertion on the `review-context.md` line. It reads the prompt that `run.sh` gives the review session and matches the whole D-2 text as one line. It adds no fixture. | user-delegated | intent |
| D-11 | How AC-2 is proven | It is exempt from a test, because it is instruction text only. `scripts/check-lockstep-pairs.sh` fails when the copies differ or one marker is missing. The operator answered for this batch: "Delegate wording-only skips". | user-delegated | intent |

Options weighed:

- D-1: (a) add the rule to both prompts — one short block in each, and the docs become true for the lane; (b) narrow the three docs to the ad hoc review — no prompt change, but an expired waiver can keep waiving in the review that decides the merge. user-delegated chose (a) because the ticket recommends it, and the operator said to take the recommended option.
- D-2: (a) this text, which names the block, the date test and the effect — it is clear without the docs; (b) copy the checklist sentence — it says "apply the generic rules", and those rules are not in the lane prompt. user-delegated chose (a) because the meaning is the same and the lane session can apply it alone.
- D-3: (a) absent — a claim that breaks the contract waives nothing; (b) honor it — a claim with no date never expires, which the mandatory date prevents. user-delegated chose (a) because the docs already make the date mandatory.
- D-5: (a) a LOCKSTEP pair — a check that exists compares the copies; (b) two free copies — they can drift with no signal. user-delegated chose (a) because the repo does this for text that both prompts share.
- D-9: (a) no line — an absent claim has nothing to report; (b) one line in the notes — it reminds the operator to renew the claim, but it needs a new line form in the shared verdict grammar. user-delegated chose (a) because the mirrored rules ask for no line either.
- D-10: (a) an assertion in fixture `(a)` — no extra run, beside the related assertion; (b) a new fixture — one more full scheduler run for the same proof. user-delegated chose (a) because it is smaller.
- D-11: (a) exempt, with the LOCKSTEP check — drift still fails CI; (b) a test that greps `SKILL.md` — the `writing-tests` skill forbids it. user-delegated chose (a) because the operator delegated wording-only skips.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: the prompt that `run.sh` gives the review session holds the rule: a claim in a `second-shift-claims` block of `review-context.md` is absent when it is past its `reverify-by` date, or has no date in the form YYYY-MM-DD
AC-2: exempt — instruction text only; `check-lockstep-pairs.sh` holds the two copies equal (D-11)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The review prompt that `run.sh` writes | decided (D-2) |
| S-2 | Step 3 of `skills/review/SKILL.md` | decided (D-5) |
| S-3 | The verdict comment | decided (D-9) |
| S-4 | The three docs that promise the expiry | out-of-scope — they become true without an edit |
| S-5 | The rule in `lead-pass-checklist.md` and `security-reviewer.md` | out-of-scope — the ad hoc review already states it |

## Checks

- `SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-selftest.sh`

## Intake steps

Requirements: the ticket body, amended. spec-reviewer: no blockers, 2 warnings. The body now states the chosen option, and AC-2 is new because no criterion covered the skill. implementability-probe: both ACs covered, no guess-points.

Split: not triggered. The work is one rule in two prompts and one assertion.

Explore: done. Read the review prompt in `run.sh`, the review skill, the two blind prompts, the claim contract, the two rules it mirrors, the onboarding scaffold and the open pull requests on `run.sh`. A scratch copy with the change passed fixture `(a)` and the LOCKSTEP check. The same assertion failed on today's `run.sh`.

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
