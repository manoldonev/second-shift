# Plan: the `run.sh` suites keep only the cases that guard something

## 1. Hand over what only a deleted case checks

- [ ] 1.1 Move `nr1` into the verdict suite (plugins/dev-pipeline/skills/run/run-verdict-selftest.sh)
- [ ] 1.2 Check the empty blind review sentence in `j4` and the full `<blind>` draft in `j2` (plugins/dev-pipeline/skills/run/run-joined-selftest.sh)
- [ ] 1.3 Check the exit codes and slugs of the cut cases on launches that stay (plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh, plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/skills/run/run-claim-selftest.sh)
- [ ] 1.4 Write a two-case example suite for the `cases` command (scripts/committed-config-selftest.sh)

## 2. Try the guards

- [ ] 2.1 Break each guarded line of a duplicate and see the case that stays fail; all pass on the real `run.sh` (plugins/dev-pipeline/skills/run/run-claim-selftest.sh::w1n, plugins/dev-pipeline/skills/run/run-claim-selftest.sh::w1d, plugins/dev-pipeline/skills/run/run-rows-selftest.sh::rh, plugins/dev-pipeline/skills/run/run-record-selftest.sh::ae2, plugins/dev-pipeline/skills/run/run-audit-selftest.sh::ar4, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh::cs6, plugins/dev-pipeline/skills/run/run-selftest.sh::ho9, plugins/dev-pipeline/skills/run/run-joined-selftest.sh::j8v) [AC-2]

## 3. Make the cuts

- [ ] 3.1 Delete the four suites and the time row of one of them (plugins/dev-pipeline/skills/run/run-base-port-selftest.sh, plugins/dev-pipeline/skills/run/run-dependency-read-selftest.sh, plugins/dev-pipeline/skills/run/run-drop-quote-selftest.sh, plugins/dev-pipeline/skills/run/run-norows-selftest.sh, tools/selftest-suite-timings.tsv)
- [ ] 3.2 Cut and merge the listed cases, and fill the Cuts table with each one (plugins/dev-pipeline/skills/run/run-selftest.sh, plugins/dev-pipeline/skills/run/run-audit-selftest.sh, plugins/dev-pipeline/skills/run/run-claim-selftest.sh, plugins/dev-pipeline/skills/run/run-queue-selftest.sh, plugins/dev-pipeline/skills/run/run-record-selftest.sh, plugins/dev-pipeline/skills/run/run-rows-selftest.sh, plugins/dev-pipeline/skills/run/run-joined-selftest.sh, plugins/dev-pipeline/skills/run/run-judge-selftest.sh, plugins/dev-pipeline/skills/run/run-ci-selftest.sh)

## Cuts

A name without a suite is in the same suite. "Moved" is a check that now runs on another launch, and no cut.

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |
| `run-base-port` | `bp1` to `bp6` | helper | The file tests `base_port` of the test library. |
| `run-dependency-read` | `dr1` | wording | It checks prompt sentences. That the shared block reaches the review prompt whole: `run-shared-text`. |
| `run-drop-quote` | `dq1` | wording | The same. |
| `run-norows` | `nr1` | moved | `nr1` in `run-verdict` |
| `run-norows` | `nr2` | duplicate | `j2` in `run-joined`, with the check of the `<blind>` draft moved into it. That the blind session returned first: `j1`. |
| `run-norows` | `nr3` | duplicate | `j4` in `run-joined`, with the prompt check moved into it |
| `run-selftest` | `a`, sentences of the build prompt: binding, verdict ban, context, `From: F-n`, denied command, checks paragraph, iteration | wording | The record rows, the knowledge answer and the list of checks still have to reach the prompt. |
| `run-selftest` | `a`, draft PR and `Closes` line in the build prompt | duplicate | `bb3` in `run-verdict`, `x5-github` in `run-claim` |
| `run-selftest` | `a`, sentences of the review prompt: no review-lead, pass 1 rules, unreadable ticket, cost risk, severity, notes pass, review context, claim expiry | wording | The order of the record path and of the build's account, and the ticket fetch, are still checked. |
| `run-selftest` | `l3d` | moved | Runs on the launch of `l3c`, which now has the comma-decimal locale. |
| `run-selftest` | `ho9`, the third handoff (`--handoff --resume`) | duplicate | `ho9`, "each handoff writes the marker again", on the second handoff |
| `run-audit` | `ar2`, `ar3`, `as1` (`[H8]`) | moved | Three rows of the one launch `h8`. Each row prints its old name. |
| `run-audit` | `h14f` (`[H14]`) | duplicate | `h14a`: its scaled smoke now reads stdin, so a swallowed row fails its list of calls. |
| `run-audit` | `au4` (`[K12]`, crashed review) | duplicate | `u4` in `run-claim`, with a check of the number of sessions. Checks not run again: moved to `au5`. |
| `run-claim` | `u5b` | duplicate | `[D3]` (`rh`) in `run-rows` |
| `run-claim` | `w4` | duplicate | `l1` in `run-selftest` for the refusal, `ho` for exit 2 of the same slug |
| `run-claim` | `x1` | duplicate | `st3` in `run-stop` |
| `run-claim` | `x1b` | duplicate | `st1` in `run-stop` |
| `run-claim` | `t4`, `usage-max-rounds` | duplicate | `[A9]` in `run-audit` |
| `run-claim` | `t4`, `usage-review-model-basis` | duplicate | `p9` in `run-queue`, which now checks the slug |
| `run-claim` | `y4` | moved | Runs on the launch of `r3` in `run-queue`. |
| `run-claim` | `fe1`, values `1.5` and `.` | duplicate | `fe1` with `600.5`: one pattern refuses all three. |
| `run-claim` | `x5-own` | duplicate | `x9`: the bare line under `### Jira Items` is no finding. |
| `run-claim` | `x5-other` | duplicate | `x5` for a line outside an empty `### Jira Items`, `x5-code` for a line in a list |
| `run-claim` | `w1` | duplicate | `w1n` for the flip to a draft, `w1d` for no flip back after an approve |
| `run-queue` | `p5` | duplicate | `n1`, which now checks exit 3 |
| `run-queue` | `p6` | duplicate | `m` in `run-verdict`, which now checks exit 4 |
| `run-queue` | `p7` | duplicate | `vc1` in `run-verdict`, exit 5 |
| `run-queue` | `q1` | duplicate | `q5`, exit 2 on an origin that does not answer |
| `run-queue` | `s3` | duplicate | `[A15]` in `run-detach` for the slug, `l5` in `run-selftest` for exit 2 of a usage refusal |
| `run-record` | `z8` | duplicate | `ae2` |
| `run-record` | `z9` | duplicate | `m` in `run-verdict` |
| `run-record` | `z10` | duplicate | `z12b` |
| `run-record` | `z11` | duplicate | `c` in `run-selftest`, which now checks exit 1 |
| `run-record` | `rl2`, `knows-v1` | duplicate | `rl2`, `knows-v2` |
| `run-record` | `fr3`, `fr4` | duplicate | `fr2`, `fr5`: one comparison refuses all four. |
| `run-record` | `hl3` | duplicate | `rl2`, `no-lint`: a resume and a first launch pass the same line. |
| `run-record` | `hl3b` | duplicate | `hl3c` |
| `run-rows` | `rl` (`[H9]`) | duplicate | `ar4` (`[H9]`) in `run-audit` |
| `run-rows` | `rru` (`[H13]`) | duplicate | `cs6` in `run-verdict` |
| `run-rows` | `rstale0` to `rstale3` (`[C2]`) | moved | One launch, `rstale`, with all four stale keys. Each key is a check with its old name. |
| `run-rows` | `rp5` (`[I10]`) | moved | Runs on the launch of `rp3`. |
| `run-joined` | `j4-silent` | duplicate | `j4` with a crash: one line handles both. |
| `run-joined` | `j8u` | duplicate | `j8v`, and `r58` in `verdict-join-selftest.sh` for the form without a site |
| `run-judge` | `cap-pending` | duplicate | `cap-record` for the line of the JSON runners, `cap-selected` for the deadline over both legs |
| `run-judge` | `ci-unset` | duplicate | `ci-false` |
| `run-judge` | `poll` | duplicate | `poll-bound`: its first 25 waits must be 0.2 s. |
| `run-ci` | `ci6b` | duplicate | `[B16]` in `run-rows`, with the check of the log line moved into it |
| `run-ci` | `ci9b` | duplicate | `ci18`, which now checks the word `pending` |
| `run-ci` | `ci12` | duplicate | `ci17`, third launch: the number of sessions. The stop after it: `ci11`. |

These candidates stay, because the code has a line that only they reach: `w1f` in `run-claim`, `n9b` in `run-queue`,
`fw5b` with both codes in `run-record`, `j15` in `run-joined`, `ci20b`, `ci20c` and the second line of `ci13` in
`run-ci`, `l3e` and the other launches of `ho9` in `run-selftest`.

## Guards

Each line was broken in the real file, the suites ran, and the file was copied back. All breaks were in place at the same
time, each on a line of its own. The message of each failed case names its own break.

| Broken line | Cut it proves | Case that failed |
| --- | --- | --- |
| `run.sh`: the refusal after a failed label swap | `u5b` | `[D3]` in `run-rows` |
| `run.sh`: the refusal of a claim with no lane marker | `w4` | `l1` in `run-selftest` |
| `run.sh`: `reap` in the TERM trap | `x1` | `st3` in `run-stop` |
| `run.sh`: `reap` in the INT trap | `x1b` | `st1` in `run-stop` |
| `run.sh`: `gh pr ready --undo` in `pr_hold_draft` | `w1` | `w1n` in `run-claim` |
| `run.sh`: the int check of `cap` | `fe1` with `1.5` and `.` | `fe1` in `run-claim` |
| `run.sh`: `MAX_REVIEW_RETRIES` | `au4` | `u4` in `run-claim` |
| `run.sh`: the write of the handoff marker | third handoff of `ho9` | `ho9` in `run-selftest` |
| `run.sh`: the refusal of an origin that does not answer | `z8`, `q1` | `ae2` in `run-record` |
| `run.sh`: the refusal when no intake lint resolves | `hl3` | `rl2`, `no-lint`, in `run-record` |
| `run.sh`: the comparison of receipt versions | `knows-v1`, `hl3b` | `rl2`, `knows-v2`, and `hl3c` in `run-record` |
| `run.sh`: the comparison of the record's shape after prettier | `fr3`, `fr4` | `fr2` and `fr5` in `run-record` |
| `run.sh`: the red on two identical renders | `rl` | `ar4` in `run-audit` |
| `run.sh`: the stop on `reason: render-unavailable` | `rru` | `cs6` in `run-verdict` |
| `run.sh`: `fwc_capped` of the JSON runners | `cap-pending` | `cap-record` in `run-judge` |
| `run.sh`: `fwc_capped` of the `cases` runner | `cap-pending` | `cap-selected` in `run-judge` |
| `run.sh`: `export CI=1` | `ci-unset` | `ci-false` in `run-judge` |
| `run.sh`: the result of a blind review with no verdict | `j4-silent`, `nr3` | `j4` in `run-joined` |
| `verdict-join.sh`: `NOTICKET` | `j8u` | `j8v` in `run-joined` |
