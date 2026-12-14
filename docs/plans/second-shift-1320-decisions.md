# Decision record — #1320 The pause-and-ask check misses a deleted row and a build-written user-answered

Receipt: v6

## Summary

`verdict-check.sh` widens its pause-and-ask rule. A pause row whose head provenance is neither `deferred` nor `user-answered` must be scored `violated`, and that includes a row deleted at the head. A generated 24-case matrix runs the real script. The tokens the check reads become subset lockstep sites of `ledger-lint.sh`'s enums. The rule's failure line is renamed. The review rule text in `run.sh` and `review/SKILL.md` widens with it, and a run scenario covers a deleted pause row.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment, or the linked ticket states it.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The check's rule | Option (b). A pause row whose head provenance is neither `deferred` nor `user-answered` must be scored `violated`. This covers a deleted row and a `codebase-derived` or `ticket-sourced` turn. https://github.com/manoldonev/second-shift/issues/1320#issuecomment-7716200961 | ticket-sourced | intent |
| D-2 | A pause row turned `ticket-sourced` | Scored `violated`, as D-1 says. Both pause paths tell whoever records the requester's answer to write `user-answered`. A comment answer labeled `ticket-sourced` is fixed by relabeling it. | user-answered | intent |
| D-3 | A baseline taken at `--resume` (option c) | Not built. It guards against a build that writes `user-answered` dishonestly, and these guards are for accidents. https://github.com/manoldonev/second-shift/issues/1320#issuecomment-7716200961 | ticket-sourced | intent |
| D-4 | What a pause row is | Unchanged. A row `deferred` at the first commit whose Resolution cites an `OR-n` marked `pause-and-ask` at the first commit. run: `grep -n 'at == "first"' plugins/dev-pipeline/tools/verdict-check.sh` → 66: `if (c[4] == "pause-and-ask") ask[c[2]] = 1`; 67: `if (c[5] == "deferred") cites[c[2]] = c[4]` | codebase-derived | fact |
| D-5 | A deleted pause row today | It is still owed a score, because the row ids are the union of both record versions. Today it passes scored `departed`. The fixture: a needs-work body scoring D-2 departed, D-2 deferred under pause-and-ask OR-1 at first and absent at head. run: `bash plugins/dev-pipeline/tools/verdict-check.sh body.md head.md first.md` → rc=0, no output; with D-2 `user-delegated` at head, rc=1 | codebase-derived | fact |
| D-6 | The lockstep pair for the pause tokens | Two `subset` groups, with `ledger-lint.sh` as the `superset`. `deferred` and `user-answered` are a subset of `PROVENANCE_ENUM`. `pause-and-ask` is a subset of `DISPOSITION_ENUM`. The tokens move out of the awk program into single-quoted shell literals passed with `-v`. The subset checker reads only a literal holding a `\|`. `ledger-lint.sh`'s comments that call these enums single-sited are corrected. | user-answered | intent |
| D-7 | `run.sh`'s `pause_regions` literal | Not in the lockstep group. Only `verdict-check.sh` reads its tokens from the subset literals. `run.sh` changes only in the review rule text. | user-answered | intent |
| D-8 | The rule's failure line | Renamed so that it no longer says `user-delegated`. It names a pause-and-ask row that is not scored `violated`. `verdict-check-selftest.sh`, `run-pause-selftest.sh` and the header comment of `verdict-check.sh` change with it. | user-answered | intent |
| D-9 | The selftest's case matrix | 24 generated cases: six head states (the five provenance values and a deleted row) × `approve` and `needs-work` × the row scored `violated` and `departed`. Each case runs the real script and asserts its exit and its pause rule line. | user-answered | intent |
| D-10 | The existing `ask-answered` selftest case | It writes its verdict body over its own head record, so its head is the body. Under D-1 it goes red. The build fixes the case or replaces it with the matrix. run: `grep -n '^check()\|ask_record user-answered' plugins/dev-pipeline/tools/verdict-check-selftest.sh` → 35: `printf '%s\n' "$2" > "$T/$1.md"`; 221: `> "$T/ask-answered.md"`. From: F-2 | codebase-derived | fact |
| D-11 | The `review-pause-and-ask` rule text | Both copies, in `run.sh` and `skills/review/SKILL.md`, state D-1's rule. A deleted pause row scores `violated`, never `undeterminable`. https://github.com/manoldonev/second-shift/issues/1320 | ticket-sourced | intent |
| D-12 | The run scenario for the `run.sh` change | A twin of the pa4 case in `run-pause-selftest.sh`. The fake build deletes the parked D-2 and the fake review approves. The run ends `review-unbound`, the miss names the renamed rule, and no status is posted. | user-answered | intent |
| D-13 | Stating that a build-written `user-answered` is not checked | No sentence anywhere. The ticket comment and this record carry the decision. | user-answered | intent |
| D-14 | A row the build adds at the head that settles a pause region | Out of scope. This ticket keeps the pause-row definition of D-4. The gap is filed as https://github.com/manoldonev/second-shift/issues/1503. From: F-30 | user-answered | intent |
| D-15 | The archeology baseline on `verdict-check-selftest.sh` | It is at its cap. A generated case title that puts a `D-n` mid-line turns `check-no-archeology.sh` red. run: `bash scripts/check-no-archeology.sh --list \| grep -c '^plugins/dev-pipeline/tools/verdict-check-selftest.sh:'` → 38; baseline row → 38. From: F-24 | codebase-derived | fact |
| D-16 | `verdict-check.sh` as a CLI | Inputs: a body file (required), then the record at the head and at the first commit (optional, as a pair). Outputs: one line per broken rule, starting with the rule's name. Only the pause rule's name changes (D-8). Errors: exit 0 the body passes, 1 it breaks a rule, 2 usage or an unreadable file. The no-record mode never runs the pause rule. run: `sed -n 49,50p plugins/dev-pipeline/tools/verdict-check.sh` → `Exit: 0 the body passes · 1 it breaks a rule … · 2 usage, or a file cannot be read`. From: F-7 | codebase-derived | fact |
| D-17 | An AC block on the ticket | Added to the body as AC-1 to AC-6, drafted from these rows. Nothing else in the body changed. | user-answered | intent |
| D-18 | AC-5's test | Exempt. The rule is prose that a review model reads. The lockstep check keeps the two copies equal. | user-answered | intent |
| D-19 | How the one-token `pause-and-ask` subset site passes | `scripts/check-lockstep-pairs.sh` accepts a one-token single-quoted literal on a `subset` site. `check-lockstep-pairs-selftest.sh` gains a case for it. Today `first_enum` matches only a literal holding a `\|`, so a lone token fails. Added after the implementability probe. | user-answered | intent |

Options weighed:

- D-2: (a) keep `ticket-sourced` scored violated — a comment answer labeled `ticket-sourced` is rejected until relabeled; (b) clear a `ticket-sourced` head that cites a comment URL — a copied URL clears the pause, and the rule departs from the baseline. The operator chose (a) because both pause paths already tell the answerer to write `user-answered`.
- D-6: (a) subset groups with `ledger-lint.sh` as superset — a rename at the source reds the check; touches intake-toolkit; (b) a verbatim pair between `verdict-check.sh` and `run.sh` `pause_regions` — dev-pipeline only, but a rename in `ledger-lint.sh` still turns both off; (c) No new mechanism: the selftest reads its cases from `ledger-lint.sh`'s enums — loses the lockstep pair the comment asks for, and it greps a script variable. The operator chose (a) because only it catches a rename at the source.
- D-7: (a) only `verdict-check.sh` joins — matches the ticket's scope; a rename still turns off the build's pause stop silently; (b) `pause_regions` joins too — closes the parallel path; pa7's fake and a run selftest change. The operator chose (a) because the comment names the check's literals.
- D-8: (a) rename the line — two selftests and the header change; (b) keep the name — no churn, but a deleted row's miss says `user-delegated`. The operator chose (a) because the old name misleads the reviewer who fixes the draft.
- D-9: (a) six head states × two verdicts × two scores — 24 cases, covering both readings of "both verdicts"; (b) six × two verdict lines — 12 cases, never shows the score axis; (c) six × four scores, needs-work only — drops approve. The operator chose (a) because it covers both readings.
- D-12: (a) a pa4 twin with a deleted row — fails today, adds one fake plan step; (b) update pa4's expected string only — fails without the change only by the name. The operator chose (a) because it exercises deletion in the lane.
- D-13: (a) no sentence — the ticket comment and this record carry it; (b) one sentence in `interviewing-baseline` — touches intake-toolkit; (c) one sentence in the review rule — adds text to both lockstep copies. The operator chose (a) because the guards are for accidents.
- D-14: (a) out of scope, file a follow-up — the gap is visible as an issue; (b) out of scope, record only — visible only here; (c) flag rows added at the head — falsely flags a row that only mentions the region. The operator chose (a) because it keeps this ticket's definition and names the gap.
- D-17: (a) add an AC block — the probe runs, Test intent binds tests to ids; a ticket write; (b) no AC block — the probe is skipped, the review grades prose. The operator chose (a) because named criteria make the scope gate and the probe work.
- D-18: (a) exempt — no test for the wording; (b) `holds` via the lockstep check — passes either way, so it proves only that the copies agree. The operator chose (a) because no test can prove what the prose says.
- D-19: (a) teach the checker one-token subset literals — touches a shared CI script and its selftest; no quirk in the code; (b) pad the literal as `'pause-and-ask|'` — dev-pipeline only, leaves a trailing-pipe quirk; (c) list both dispositions — the awk reads a value it never uses. The operator chose (a) because it leaves no quirk in `verdict-check.sh`.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a needs-work that scores a deleted, `codebase-derived` or `ticket-sourced` pause row `departed` fails on the pause rule; a `deferred` or `user-answered` head passes
AC-2: `verdict-check-selftest.sh` generates the 24 cases of D-9, and each asserts its exit and its pause rule line from the real script
AC-3: renaming a pause token in a copy of `ledger-lint.sh`'s enum, or in `verdict-check.sh`'s literal, makes `scripts/check-lockstep-pairs.sh` fail on that anchor
AC-4: the pause rule's failure line names a pause-and-ask row not scored `violated` and does not say `user-delegated`
AC-5: exempt — the rule is prose that a review model reads; the lockstep check keeps the two copies equal
AC-6: in `run-pause-selftest.sh`, a build that deletes the parked row followed by an approving review ends `review-unbound`, with the renamed rule in the miss and no status posted

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `verdict-check.sh` CLI: args, output lines, exit codes | contract (D-16) |
| S-2 | The pause rule's failure line, read by reviewers | decided (D-8) |
| S-3 | The `review-pause-and-ask` rule text in both review paths | decided (D-11) |
| S-4 | The lockstep checker's pause-token anchors | decided (D-6) |
| S-5 | `run.sh`'s build pause stop (`pause_regions`) | decided (D-7) |
| S-6 | The `run.sh` build prompt's pause rule | out-of-scope — it already says the row stays open until `user-answered`, and the check now catches a deletion. |
| S-7 | `interviewing-baseline`'s pause sentence | decided (D-13) |
| S-8 | The lockstep checker's subset-site rule | decided (D-19) |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-pause-selftest.sh`
- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: the ticket body as written, with the operator's decision comment. spec-reviewer: implementable, no blockers. Its four open forks became D-6, D-8, D-9 and D-11. On the operator's yes, an AC block was added to the body. The implementability probe covered every AC and raised one guess-point, settled as D-19.

Split: not triggered. One deliverable and no epic label. The register holds about ten asked decisions, all on the one check, so it is not a decomposition.

Explore: done. Read `verdict-check.sh`, its selftest, `run-pause-selftest.sh`, the review rule in `run.sh` and `review/SKILL.md`, `check-lockstep-pairs.sh` and `ledger-lint.sh`'s enums. Reproduced the deleted-row pass.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: provenance-transition-walk opus 6 · caller-and-output-consumers opus 6 · prose-versus-enforcement opus 6 · lockstep-and-test-mechanics opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 1 (D-14)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | provenance-transition-walk | Only a `user-delegated` head is refused today, and the (b) line flips deleted, `codebase-derived` and `ticket-sourced` (`verdict-check.sh:71`). | already-had | already had — D-5 |
| F-2 | provenance-transition-walk | The `ask-answered` case writes its body over its head record, so it goes red under (b) (`verdict-check-selftest.sh:35,221`). | new | became D-10 |
| F-3 | provenance-transition-walk | Pause rows come only from the first commit, so rows added at the head are never checked (`verdict-check.sh:66-67`). | already-had | already had — D-4 |
| F-4 | provenance-transition-walk | The parser reads fixed cell positions, so duplicate ids and a moved Kind column slip (`verdict-check.sh:63-68`). | not material | not material — ledger-lint refuses duplicate ids and fixes the column order |
| F-5 | provenance-transition-walk | Under a reason line, an unscored pause row never fires the rule (`verdict-check.sh:157,223`). | not material | not material — needs-work only, and (b) leaves it unchanged |
| F-6 | provenance-transition-walk | The rule name says `user-delegated` and is asserted outside its own selftest (`run-pause-selftest.sh:41`). | already-had | already had — D-8 |
| F-7 | caller-and-output-consumers | Only record-mode callers can fire the pause rule, and exit 2 is terminal in `run.sh` (`verdict-check.sh:57-62`). | new | became D-16 |
| F-8 | caller-and-output-consumers | Two selftests match the failure line exactly, and humans read it in four places (`run.sh:1551-1554`). | already-had | already had — D-8 |
| F-9 | caller-and-output-consumers | The ticket's repro holds on the real script, a deleted row included (`verdict-check.sh:59,68-71`). | already-had | already had — D-5 |
| F-10 | caller-and-output-consumers | The review rule text names only `user-delegated`, so a widened checker rejects a faithful review (`run.sh:1433-1435`). | already-had | already had — D-11 |
| F-11 | caller-and-output-consumers | Callers build the two record inputs differently, and a whole record deleted exits 2 (`run.sh:1919-1923`). | not material | not material — unchanged by (b) |
| F-12 | caller-and-output-consumers | pa2 still holds under (b), and no run scenario covers a deleted pause row (`run-pause-selftest.sh:26,40-41`). | already-had | already had — D-12 |
| F-13 | prose-versus-enforcement | Under (b), `ticket-sourced`, `codebase-derived` and deleted heads flip to rc=1 (`verdict-check.sh:67-71`). | already-had | already had — D-5 |
| F-14 | prose-versus-enforcement | Every sentence telling a reviewer how to score a pause row names only `user-delegated` (`review/SKILL.md:196`). | already-had | already had — D-11 |
| F-15 | prose-versus-enforcement | The build skill gives a 'your call' answer to a pause stop `user-delegated` (`build/SKILL.md:52-53`). | not material | not material — outside this ticket; (b) scores that head the same |
| F-16 | prose-versus-enforcement | The baseline says the review scores every edited row departed, which a pause row contradicts (`interviewing-baseline/SKILL.md:609-614`). | not material | not material — older prose; D-13 adds no baseline text |
| F-17 | prose-versus-enforcement | A requester's comment answer recorded `ticket-sourced` fails under (b) (`receipt.md:95`). | already-had | already had — D-1, asked again as D-2 |
| F-18 | prose-versus-enforcement | A token pair needs a code-shaped second site such as a subset literal (`check-lockstep-pairs.sh:62-75`). | already-had | already had — D-6 |
| F-19 | lockstep-and-test-mechanics | Only approve and needs-work-departed cells tell a switched-off check apart (`verdict-check-selftest.sh:216-228`). | already-had | already had — D-9 |
| F-20 | lockstep-and-test-mechanics | Pairing all three tokens takes two subset anchors with a single-quoted literal (`check-lockstep-pairs.sh:218`). | already-had | already had — D-6 |
| F-21 | lockstep-and-test-mechanics | A subset pair protects the awk only through `-v`, and `pause_regions` holds another copy (`run.sh:509-512`). | already-had | already had — D-7 |
| F-22 | lockstep-and-test-mechanics | Rewording the failure line breaks two suites, and deletion needs its own generated case (`verdict-check-selftest.sh:219-228`). | already-had | already had — D-8 |
| F-23 | lockstep-and-test-mechanics | The selftest can source the enum by path, by a copy, or as a lockstep site (`config-lint-selftest.sh:280`). | already-had | already had — D-6 |
| F-24 | lockstep-and-test-mechanics | `verdict-check-selftest.sh` sits at its archeology cap of 38 (`scripts/no-archeology-baseline.tsv:31`). | new | became D-15 |
| F-25 | premortem | Off-enum spellings pass today, and a duplicate head row's last copy wins (`verdict-check.sh:68-71`). | not material | not material — ledger-lint refuses duplicate ids; (b) fails off-enum values closed |
| F-26 | premortem | A checker widened without its prose makes the lane end review-unbound (`run.sh:1433-1435`). | already-had | already had — D-11 |
| F-27 | premortem | A requester's answer recorded `ticket-sourced` blocks the PR under (b) (`run.sh:521,1354`). | already-had | already had — D-1, asked again as D-2 |
| F-28 | premortem | The manual review path has no head lint, so an off-enum hand-written answer fails under (b) (`post-review-status.sh:90-94`). | not material | not material — (b) fails an off-enum head closed by its wording |
| F-29 | premortem | The lockstep pair has no clean shape, and `ledger-lint.sh` calls its enums single-sited (`ledger-lint.sh:191-204`). | already-had | already had — D-6 |
| F-30 | premortem | A row the build adds at the head that settles the region is never checked (`verdict-check.sh:67`). | new | became D-14 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | The check's rule | Option (b): a pause row whose head provenance is neither deferred nor user-answered must be scored violated. A deleted row is covered. Ticket-sourced, operator comment |
    | D-2 | Resume baseline (option c) | Not taken: the guards are for accidents. Ticket-sourced, operator comment |
    | D-3 | What a pause row is | A row deferred at the first commit whose Resolution cites an OR-n marked pause-and-ask at the first commit. Unchanged. verdict-check.sh:66-67 |
    | D-4 | A deleted row is still scored | ids come from both record versions (verdict-check.sh:59). Today a deleted row scored departed exits 0 (reproduced) |
    | D-5 | Selftest shape | Generated over the five-value provenance enum plus row deleted, against both verdicts, running the real script. Matrix axes open (verdict line vs score) |
    | D-6 | Lockstep pair on the pause tokens | Partner and relation open. ledger-lint.sh:191-199 calls its enums single-sited; run.sh:512 and verdict-check.sh:66 hardcode pause-and-ask |
    | D-7 | Rule's stable name | Open: the name says user-delegated. Read only by verdict-check-selftest.sh:223 and run-pause-selftest.sh:41 |
    | D-8 | Review rule text | The review-pause-and-ask lockstep block in run.sh:1433 and review/SKILL.md:195 widens to (b). A deleted row scores violated |
    | D-9 | run.sh selftest case | CLAUDE.md requires a run*-selftest case that fails without a run.sh behavior change. Candidate: a pa4 twin with a deleted row |
    | D-10 | Baseline honor-system sentence | Open: whether interviewing-baseline states that a build-written user-answered is not checked |
    | D-11 | #1209 coordination | None: #1209 is closed |
    | D-12 | AC block | The ticket has none. Open: add one, or record ACs: none |

</details>
