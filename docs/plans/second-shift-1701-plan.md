# Plan

## 1. The lints in scripts/

- [x] 1.1 Cut the cases of the archeology lint that the run on the real tree or a staying case repeats (scripts/check-no-archeology-selftest.sh) [AC-2]
- [x] 1.2 Cut the repeats and the case on the suite itself; read the real groups from the run of case a (scripts/check-lockstep-pairs-selftest.sh) [AC-2]
- [x] 1.3 Cut the repeats of the fail-open guard (scripts/check-fail-open-shapes-selftest.sh) [AC-2]
- [x] 1.4 Cut the loop over exempt names and the prose case (scripts/check-eval-model-identity-selftest.sh) [AC-2]

## 2. review-toolkit

- [x] 2.1 Cut the case on the suite's own skip, put the template checks in one loop and use one fixture builder (plugins/review-toolkit/scripts/check-review-context-sections-selftest.sh) [AC-2]
- [x] 2.2 Cut the header table, one unknown-token case and the two repeats by command line (plugins/review-toolkit/scripts/check-model-tiers-selftest.sh) [AC-2]
- [x] 2.3 Cut the header table (plugins/review-toolkit/scripts/check-reviewer-references-selftest.sh) [AC-2]
- [x] 2.4 Cut the repeated refusal of a tracked output file and the help text case (plugins/review-toolkit/evals/review-replay-eval/replay-selftest.sh) [AC-2]
- [x] 2.5 Cut the history from the comments, no case (plugins/review-toolkit/workflows/runtime-shim-selftest.mjs)

## 3. tools/ and tests/

- [x] 3.1 Cut the elapsed-time group to one check and cut the repeated nesting case (tools/run-selftests-selftest.sh) [AC-2]
- [x] 3.2 Cut the copy of the required values and the parse step (tests/issue-forms-selftest.sh)
- [x] 3.3 Print the last 20 log lines of a failed suite and delete the detail suite (tools/install-topology-selftest.sh, tools/install-topology-detail-selftest.sh)
- [x] 3.4 Change the text that names what went (docs/testing.md, .github/workflows/ci.yml)

## Cuts

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |
| check-no-archeology | n2 | duplicate | r0 for the mjs scope, f4 and b2 for the AC id |
| check-no-archeology | n8 | duplicate | r0, n12 |
| check-no-archeology | f2 | duplicate | r0 |
| check-no-archeology | f6 | duplicate | f11, f13 |
| check-no-archeology | f7 | duplicate | f12, f13 |
| check-no-archeology | f8 | duplicate | f12 for the row, f4 for the AC line |
| check-no-archeology | f9 | duplicate | f14 |
| check-lockstep-pairs | a2 | duplicate | c and each later case that reds a fixture tree |
| check-lockstep-pairs | a3, the changed word in a copy of the tree | duplicate | c |
| check-lockstep-pairs | r | helper | a |
| check-fail-open-shapes | g13 | duplicate | g2 |
| check-fail-open-shapes | g16 | duplicate | g0 and g1 on a lane with no TMPDIR |
| check-eval-model-identity | record file changelog.md, record file BASELINE.md | duplicate | the run on the real tree |
| check-eval-model-identity | prose that names the aliases | duplicate | the run on the real tree; the note strings stay |
| check-review-context-sections | monorepo markers and absent docs | helper | nothing: it ran the suite on itself |
| check-model-tiers | unknown token in a shipped MAP entry | duplicate | fable in a shipped MAP entry, out-of-alphabet token under a custom alphabet |
| check-model-tiers | no workflows/ dir and no model-tiering.md, CLI exit 1 | duplicate | the hook cases of both, and frontmatter mismatch for the exit code |
| replay | a tracked run.sh as the output is refused | duplicate | the run.sh of another worktree, the symlink, the untracked file beside run.sh |
| replay | the help and the usage text | wording | nothing: it checked text only |
| run-selftests | nesting: a suite that itself invokes the runner | duplicate | the nesting case that stays, and the whole suite under the sweep |
| run-selftests | a red suite still reds | duplicate | a failing suite exits non-zero |
| run-selftests | a 2s suite reports its sleep | duplicate | --check-timings, which names the seconds of each suite |
| run-selftests | all frames carry the time, the path is the last token | duplicate | the one frame check that stays, and --shard |
| issue-forms | the required value of each field | copy | nothing: the table was a copy of the forms |
| issue-forms | the YAML parses | duplicate | the check-jsonschema step in ci.yml |
| install-topology-detail | the whole suite | copy | nothing: the last 20 log lines are printed |

Kept after the proof failed: `n6` and `s4` of check-no-archeology. With the title rule off, `f5` still
passes. With `examples` or `fixtures` read, no other case fails.

## Guards

| Production file | Broken line | Cuts that it proves | Case that failed |
| --- | --- | --- | --- |
| scripts/check-no-archeology.sh | `HIT` without the AC id | n2 | r0, f4, b2 |
| scripts/check-no-archeology.sh | `SCOPE` without mjs | n2 | r0, n7 |
| scripts/check-no-archeology.sh | `SCOPE` without plugin markdown | n8 | r0, n12 |
| scripts/check-no-archeology.sh | the row, AC-line and id-list patterns, each without the quote or the `\n` start | f2 | r0 |
| scripts/check-no-archeology.sh | any `(D-n)` is data | f6 | f11, f13 |
| scripts/check-no-archeology.sh | the comment after a fixture row is dropped | f7 | f12, f13 |
| scripts/check-no-archeology.sh | the row pattern matches anywhere | f8 | f12 |
| scripts/check-no-archeology.sh | the AC-line pattern matches anywhere | f8 | f4 |
| scripts/check-no-archeology.sh | an AC tag in a comment is dropped | f9 | f14 |
| scripts/check-lockstep-pairs.sh | the root argument is ignored | a2 | c and 14 more |
| scripts/check-lockstep-pairs.sh | two blocks are never compared | a3 | c |
| scripts/check-fail-open-shapes.sh | only the first site is listed | g13 | g0, g2 |
| scripts/check-fail-open-shapes.sh | `TMPDIR` with no default, run with TMPDIR unset | g16 | g0, g1 |
| scripts/check-eval-model-identity.sh | changelog.md is not exempt | record file changelog.md | the real tree |
| scripts/check-eval-model-identity.sh | BASELINE.md is not exempt | record file BASELINE.md | the real tree |
| scripts/check-eval-model-identity.sh | an alias alone is a hit | prose that names the aliases | the real tree |
| plugins/review-toolkit/scripts/check-model-tiers.sh | the unknown-token scan of a MAP is off | unknown token | fable in a shipped MAP entry |
| plugins/review-toolkit/scripts/check-model-tiers.sh | the scan names fable only | unknown token | out-of-alphabet token under a custom alphabet |
| plugins/review-toolkit/scripts/check-model-tiers.sh | the command line never exits 1 | both CLI exit cases | frontmatter mismatch |
| plugins/review-toolkit/scripts/check-model-tiers.sh | no MISSING-TABLE | no workflows/ dir, CLI exit 1 | no workflows/ dir, hook |
| plugins/review-toolkit/scripts/check-model-tiers.sh | no UNPARSEABLE-ALPHABET | no model-tiering.md, CLI exit 1 | no model-tiering.md, hook |
| plugins/review-toolkit/evals/review-replay-eval/replay.py | the output file itself is not checked | a tracked run.sh as the output | the other worktree, the symlink, the file beside run.sh |
| tools/run-selftests.sh | the worker mode is read from the environment | nesting, first case | the nesting case that stays, and the sweep |
