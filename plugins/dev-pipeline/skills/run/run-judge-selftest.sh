#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016,SC2012  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the plans' backticks are their text; run ids are plain ASCII
# run-judge-selftest.sh — run.sh scenario slice (#1053): the fails-without-the-change check judges each named test of a
# vitest-json or jest-json runner by its row in the runner's JSON report, running the runner's files in one call per leg.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
#
# The runner is a fake (tools/fake-runner.sh in the fixture repo): no vitest or jest runs here, since CI is model-free and
# node-free for these suites. The report it writes takes its shape from the runners' own JSON reporters — vitest's
# packages/vitest/src/node/reporters/json.ts (JsonTestResults: testResults[] of {name: the file's absolute path, status
# 'passed'|'failed', message, assertionResults[] of {ancestorTitles, title, fullName, status 'passed'|'failed'|'skipped'|
# 'pending'|'todo'|'disabled', failureMessages}}) and jest's @jest/test-result FormattedTestResults, written by
# `--json --outputFile`. Its error and empty shapes are the ones the #1053 record measured in scratch (D-17 on jest 28.1.3;
# F-1, F-2, F-3 on vitest 4.1.10): a file that does not load is status failed, a message, no rows; a vitest beforeAll
# failure leaves the file failed with an empty message and its rows skipped; jest reports those rows failed; a skip is
# vitest's 'skipped' and jest's 'pending'.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-judge-selftest] the per-test judge of the json runners, one call per runner per leg"

# A test file is lines the fake reads, tab-separated: `T <ancestors joined ' > ', or -> <title> <shell condition>` (a test
# that passes when the condition holds, run in the worktree), `SKIP <ancestors> <title>`, `LOADFAIL <condition>` (the file
# does not load when it holds), `HOOKFAIL <condition>` (a beforeAll throws when it holds) and `NOTCOLLECTED` (the runner
# leaves the file out of its report). The worker src/a.ts is 'y' on the record commit's tree and 'fixed' at the head.
fake_runner() { # fake_runner <calls log> -> the runner's script on stdout
  printf '#!/usr/bin/env bash\nCALLS=%q\n' "$1"
  cat <<'EOF'
mode="$1"; shift; base="${mode%%-*}"; variant=""; [ "$mode" = "$base" ] || variant="${mode#*-}"
out=""; files=()
for a in "$@"; do case "$a" in --outputFile=*) out="${a#--outputFile=}" ;; -*) ;; *) files+=("$a") ;; esac; done
echo "call $mode ${#files[@]} $(cat src/a.ts)" >> "$CALLS"
[ "$variant" != hang ] || { sleep 30; exit 1; }
results='[]'; failed=0
for f in "${files[@]}"; do
  ! grep -q '^NOTCOLLECTED' "$f" || continue
  load="$(awk -F'\t' '$1 == "LOADFAIL" { print $2 }' "$f")"; hook="$(awk -F'\t' '$1 == "HOOKFAIL" { print $2 }' "$f")"
  if [ -n "$load" ] && eval "$load"; then
    results="$(jq -c --arg n "$f" '. + [{name: $n, status: "failed", message: "SyntaxError: Unexpected token — the file does not load", assertionResults: []}]' <<<"$results")"; failed=1; continue
  fi
  hooked=0; if [ -n "$hook" ] && eval "$hook"; then hooked=1; fi
  rows='[]'
  while IFS=$'\t' read -r kind anc title cond; do
    case "$kind" in
      T) if [ "$hooked" -eq 1 ]; then if [ "$base" = vitest ]; then st=skipped; else st=failed; fi
         elif eval "$cond"; then st=passed; else st=failed; fi ;;
      SKIP) if [ "$base" = vitest ]; then st=skipped; else st=pending; fi ;;
      *) continue ;;
    esac
    rows="$(jq -c --arg a "$anc" --arg t "$title" --arg s "$st" '(if $a == "-" then [] else ($a | split(" > ")) end) as $anc
      | . + [{ancestorTitles: $anc, title: $t, fullName: ($anc + [$t] | join(" ")), status: $s, failureMessages: (if $s == "failed" then ["AssertionError"] else [] end)}]' <<<"$rows")"
  done < "$f"
  fst=passed
  if [ "$(jq '[.[] | select(.status == "failed")] | length' <<<"$rows")" -gt 0 ]; then fst=failed; fi
  if [ "$hooked" -eq 1 ]; then fst=failed; fi
  [ "$fst" = passed ] || failed=1
  results="$(jq -c --arg n "$f" --arg s "$fst" --argjson r "$rows" '. + [{name: $n, status: $s, message: "", assertionResults: $r}]' <<<"$results")"
done
[ "$variant" = noreport ] || jq -n --argjson r "$results" '{success: ([$r[] | select(.status == "failed")] | length == 0), testResults: $r}' > "$out"
[ "$variant" != exit0 ] || exit 0
exit "$failed"
EOF
}
J_RUNNERS='[
  {"when":["*.vtest.ts"],"format":"vitest-json","command":"bash tools/fake-runner.sh vitest --reporter=json --outputFile={report} --bail=0 {files}"},
  {"when":["*.jtest.ts"],"format":"jest-json","command":"bash tools/fake-runner.sh jest --json --outputFile={report} --runTestsByPath --bail=0 {files}"},
  {"when":["*.hang.ts"],"format":"vitest-json","command":"bash tools/fake-runner.sh vitest-hang --reporter=json --outputFile={report} --bail=0 {files}","timeoutSeconds":2},
  {"when":["*.norep.ts"],"format":"vitest-json","command":"bash tools/fake-runner.sh vitest-noreport --reporter=json --outputFile={report} --bail=0 {files}"},
  {"when":["*.exit0.ts"],"format":"jest-json","command":"bash tools/fake-runner.sh jest-exit0 --json --outputFile={report} --runTestsByPath --bail=0 {files}"},
  {"when":["*.check.sh"],"command":"bash {file}"},
  {"when":["*.slow.sh"],"command":"bash {file}","timeoutSeconds":2},
  {"when":["*.sel.sh"],"format":"cases","command":"SELFTEST_CASES={cases} bash {file}"}]'
J_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"commands\":{\"main\":{\"test\":\"true\",\"testRunners\":$J_RUNNERS}}}"
j_fixture() { # j_fixture <case> <the Test intent's ACs, as 'AC-1 AC-2'> — a v4 receipt, the fake runner committed on main
  local ti="" id
  for id in $2; do ti="$ti$id: the named tests of $id fail without the change"$'\n'; done
  FIXTURE_CONFIG="$J_CONFIG" fixture "$1" "- true" $'\n## Test intent\n\nACs: '"$2"$'\n\n'"$ti"
  sed 's/^Receipt: v3$/Receipt: v4/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
  mkdir -p "$d/main/tools"; fake_runner "$d/runner-calls" > "$d/main/tools/fake-runner.sh"
  git -C "$d/main" add tools/fake-runner.sh && git -C "$d/main" commit -qm "the fake runner" && git -C "$d/main" push -q origin main 2>/dev/null
  : > "$d/runner-calls"; mkdir -p "$FAKE_GH/tree-1/src"; echo fixed > "$FAKE_GH/tree-1/src/a.ts"
}
j_test() { # j_test <path under the build's tree> <line> ... — a test file of the build, one line per argument
  local p="$FAKE_GH/tree-1/$1"; shift; mkdir -p "$(dirname "$p")"; printf '%s\n' "$@" > "$p"
}
j_plan() { printf '# Plan\n\n## 1. Tests\n\n%s\n\n## 2. Implementation\n\n- [ ] 2.1 the worker (src/a.ts)\n' "$1" > "$FAKE_GH/plan-1.md"; }
J_LOG() { cat "$(SD)/fails-without-1.1.log" 2>/dev/null; }
has_line() { grep -qF -- "$1" <<<"$(J_LOG)"; }
TAB=$'\t'; FIXED="grep -qx fixed src/a.ts"

# (j1) AC-1 AC-2 AC-6 AC-3: every per-test red in one record-tree call. AC-1: a named test that passes there is red though an
# unrelated test of its file fails there; its sibling that reads the change fails there (ok). AC-2: a named test the file
# does not report, one it skips, one in a file the runner never collected, a bare file under the vitest runner and a
# file::case under the exit runner. AC-6: two rows match one name. AC-3: a test whose file does not load there and that
# fails at the head too is red on the head leg
j_fixture j1 "AC-1 AC-2 AC-3 AC-6"
j_test src/one.vtest.ts "T${TAB}Importer > dup${TAB}rejects (409)${TAB}$FIXED" "T${TAB}Importer > dup${TAB}adds${TAB}true" "T${TAB}-${TAB}unrelated${TAB}false"
j_test src/two.vtest.ts "T${TAB}-${TAB}twice${TAB}$FIXED" "T${TAB}-${TAB}twice${TAB}$FIXED" "SKIP${TAB}-${TAB}later" "T${TAB}-${TAB}other${TAB}$FIXED"
j_test src/gone.vtest.ts "NOTCOLLECTED"
j_test src/three.vtest.ts "LOADFAIL${TAB}! $FIXED" "T${TAB}-${TAB}never${TAB}false"
j_test src/b.check.sh "$FIXED"
j_plan '- [ ] 1.1 the importer (src/one.vtest.ts::`Importer > dup > rejects (409)`, src/one.vtest.ts::`Importer > dup > adds`) [AC-1]
- [ ] 1.2 the forms a runner cannot judge (src/two.vtest.ts::missing, src/two.vtest.ts::later, src/gone.vtest.ts::x, src/one.vtest.ts, src/b.check.sh::x) [AC-2]
- [ ] 1.3 the file that does not load (src/three.vtest.ts::never) [AC-3]
- [ ] 1.4 two rows (src/two.vtest.ts::twice) [AC-6]'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(j1) a red per-test judge on the last checks-red attempt"
has_line "ok: AC-1 — src/one.vtest.ts::Importer > dup > rejects (409) fails on the record commit's tree" \
  && has_line "RED: AC-1 — src/one.vtest.ts::Importer > dup > adds passes on the record commit's tree" \
  && ok "(j1) AC-1: the named test that passes there is red, naming AC-1 and the test, though 'unrelated' fails in its file" || bad "(j1) AC-1 log: $(J_LOG | grep -E 'AC-1' | tr '\n' '|')"
has_line "RED: AC-2 — src/two.vtest.ts::missing did not run on the record commit's tree" \
  && has_line "RED: AC-2 — src/two.vtest.ts::later is skipped on the record commit's tree, not failed" \
  && has_line "RED: AC-2 — src/gone.vtest.ts::x was not collected: testRunners[0] (*.vtest.ts) left src/gone.vtest.ts out of its report" \
  && has_line "RED: AC-2 — src/one.vtest.ts is a bare file, but testRunners[0] (*.vtest.ts) has format vitest-json, which judges named tests" \
  && has_line "RED: AC-2 — src/b.check.sh::x names one test, but testRunners[5] (*.check.sh) has format exit, which judges whole files" \
  && ok "(j1) AC-2: a missing, a skipped, an uncollected and two wrong-form named tests are each red" || bad "(j1) AC-2 log: $(J_LOG | grep -E 'AC-2' | tr '\n' '|')"
has_line "RED: AC-6 — src/two.vtest.ts::twice is ambiguous: 2 rows of the runner's report match it" \
  && ok "(j1) AC-6: two matching rows are red 'ambiguous'" || bad "(j1) AC-6 log: $(J_LOG | grep -E 'AC-6' | tr '\n' '|')"
has_line "pending: AC-3 — src/three.vtest.ts::never: its file does not load there" \
  && has_line "RED: AC-3 — src/three.vtest.ts::never does not pass at the head" \
  && ok "(j1) AC-3: a test whose file does not load there and that fails at the head is red" || bad "(j1) AC-3 log: $(J_LOG | grep -E 'AC-3' | tr '\n' '|')"
[ "$(grep -c '^call vitest ' "$d/runner-calls")" -eq 2 ] && grep -qx 'call vitest 4 y' "$d/runner-calls" && grep -qx 'call vitest 1 fixed' "$d/runner-calls" \
  && ok "(j1) the vitest runner ran once over its four files on the record commit's tree, once over the pending one at the head" || bad "(j1) calls: $(tr '\n' '|' < "$d/runner-calls")"
grep -qF "For a file such a runner matches, name each test as file::case." "$FAKE_GH/prompt-1.txt" \
  && grep -qF "within its runner's time bound (*.vtest.ts: 600s, vitest-json; *.jtest.ts: 600s, jest-json; *.hang.ts: 2s, vitest-json;" "$FAKE_GH/prompt-1.txt" \
  && ok "(j1) S-3: the build prompt states the file::case grammar and each runner's bound and format" || bad "(j1) S-3 prompt: $(grep -E 'file::case|time bound' "$FAKE_GH/prompt-1.txt" | cut -c1-300 | tr '\n' '|')"
ls "$(SD)"/fails-without-1.1-record-1.json "$(SD)"/fails-without-1.1-head-1.json >/dev/null 2>&1 \
  && ok "(j1) OR-2: each leg's report is copied into the run's state, per attempt" || bad "(j1) no report copies: $(ls "$(SD)" | tr '\n' ' ')"

# (j2) AC-3 AC-4: three vitest files and three jest files — each runner runs once on the record commit's tree and once at
# the head. On that tree two vitest files and two jest files do not load and one vitest file fails in a beforeAll (its rows
# skipped, its file failed with an empty message): pending, each passes at the head, labeled file-level. jest reports a
# beforeAll failure as failed rows, so that test fails there and is not run again
j_fixture j2 "AC-3 AC-4"
j_test src/v1.vtest.ts "LOADFAIL${TAB}! $FIXED" "T${TAB}-${TAB}a${TAB}$FIXED"
j_test src/v2.vtest.ts "HOOKFAIL${TAB}! $FIXED" "T${TAB}hooked${TAB}b${TAB}true"
j_test src/v3.vtest.ts "LOADFAIL${TAB}! $FIXED" "T${TAB}-${TAB}c${TAB}$FIXED"
j_test src/j1.jtest.ts "LOADFAIL${TAB}! $FIXED" "T${TAB}-${TAB}a${TAB}$FIXED"
j_test src/j2.jtest.ts "HOOKFAIL${TAB}! $FIXED" "T${TAB}hooked${TAB}b${TAB}true"
j_test src/j3.jtest.ts "LOADFAIL${TAB}! $FIXED" "T${TAB}-${TAB}c${TAB}$FIXED"
j_plan '- [ ] 1.1 the vitest files (src/v1.vtest.ts::a, src/v2.vtest.ts::`hooked > b`, src/v3.vtest.ts::c) [AC-3] [AC-4]
- [ ] 1.2 the jest files (src/j1.jtest.ts::a, src/j2.jtest.ts::`hooked > b`, src/j3.jtest.ts::c) [AC-4]'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(j2) pending tests that pass at the head"
[ "$(grep -c '^call vitest ' "$d/runner-calls")" -eq 2 ] && grep -qx 'call vitest 3 y' "$d/runner-calls" && grep -qx 'call vitest 3 fixed' "$d/runner-calls" \
  && [ "$(grep -c '^call jest ' "$d/runner-calls")" -eq 2 ] && grep -qx 'call jest 3 y' "$d/runner-calls" && grep -qx 'call jest 2 fixed' "$d/runner-calls" \
  && ok "(j2) AC-4: three vitest files and three jest files run in one call per runner on each leg" || bad "(j2) AC-4 calls: $(tr '\n' '|' < "$d/runner-calls")"
has_line "pending: AC-3 — src/v1.vtest.ts::a: its file does not load there" \
  && has_line "pending: AC-3 — src/v2.vtest.ts::hooked > b: it is skipped there behind a failing beforeAll" \
  && has_line "ok: AC-3 — src/v1.vtest.ts::a passes at the head" && has_line "ok: AC-3 — src/v2.vtest.ts::hooked > b passes at the head" \
  && has_line "ok: AC-4 — src/j2.jtest.ts::hooked > b fails on the record commit's tree" \
  && ok "(j2) AC-3: a file that does not load and a vitest beforeAll failure go to the head leg and pass there; jest's beforeAll rows fail" || bad "(j2) AC-3 log: $(J_LOG | tr '\n' '|' | cut -c1-900)"
grep -qE "^fails without the change at [0-9a-f]{40}: pass — 6 named test\(s\) fail on the record commit's tree [0-9a-f]{40}, 5 of them file-level$" "$FAKE_GH/pr-body.md" \
  && grep -qF "fails without the change: AC-3 file-level — src/v1.vtest.ts::a: its file does not load on the record commit's tree; the test passes at the head" "$FAKE_GH/pr-body.md" \
  && grep -qF "fails without the change: AC-3 file-level — src/v2.vtest.ts::hooked > b: its file fails in a beforeAll on the record commit's tree" "$FAKE_GH/pr-body.md" \
  && ok "(j2) S-2: the run block carries the pass and labels each pending test file-level" || bad "(j2) run block: $(grep 'without the change' "$FAKE_GH/pr-body.md" | tr '\n' '|')"

# (j3) AC-7: a call that times out, one that leaves no report, and one that reports failed rows but exits 0 — each ONE red
# naming its runner, however many tests the call covered
j_fixture j3 "AC-7"
j_test src/x.hang.ts "T${TAB}-${TAB}a${TAB}$FIXED"; j_test src/y.hang.ts "T${TAB}-${TAB}b${TAB}$FIXED"
j_test src/x.norep.ts "T${TAB}-${TAB}a${TAB}$FIXED"; j_test src/x.exit0.ts "T${TAB}-${TAB}a${TAB}$FIXED"
j_plan '- [ ] 1.1 the run-level reds (src/x.hang.ts::a, src/y.hang.ts::b, src/x.norep.ts::a, src/x.exit0.ts::a) [AC-7]'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(j3) three runner calls that cannot be judged"
[ "$(J_LOG | grep -c '^RED: ')" -eq 3 ] \
  && has_line "RED: AC-7 — testRunners[2] (*.hang.ts) did not finish within 2s on the record commit's tree, and its process group was killed — the call covered src/x.hang.ts::a, src/y.hang.ts::b" \
  && has_line "RED: AC-7 — testRunners[3] (*.norep.ts) left no readable report at {report} on the record commit's tree" \
  && has_line "RED: AC-7 — testRunners[4] (*.exit0.ts) reported failed tests but exited 0 on the record commit's tree" \
  && grep -q 'fails without the change: RED — 3 problem(s)' <<<"$OUT" \
  && ok "(j3) AC-7: a timeout, a missing report and failed rows with exit 0 are one red each, naming the runner" || bad "(j3) AC-7 log: $(J_LOG | grep -E '^RED' | tr '\n' '|')"

# (j4) AC-1 AC-2 AC-7: a case holding a backslash is matched as written — awk reads it from ENVIRON, so `\t` stays two
# characters and the test that passes there is red, never dropped; a file the runner lists with no row and no load
# message is red "did not run" (D-24); an exit runner's timeout is one red naming the runner (D-11)
j_fixture j4 "AC-1 AC-2 AC-7"
j_test src/bs.vtest.ts "T${TAB}-${TAB}path\\to${TAB}true" "T${TAB}-${TAB}other${TAB}false"
j_test src/empty.vtest.ts "# no test"
j_test src/z.slow.sh "sleep 30"
j_plan '- [ ] 1.1 the escaped title (src/bs.vtest.ts::path\to) [AC-1]
- [ ] 1.2 the empty file (src/empty.vtest.ts::x) [AC-2]
- [ ] 1.3 the slow file (src/z.slow.sh) [AC-7]'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(j4) a passing backslash case, an empty file and a slow exit file"
has_line 'RED: AC-1 — src/bs.vtest.ts::path\to passes on the record commit'"'"'s tree' \
  && ok "(j4) AC-1: a named test whose case holds a backslash and passes there is red, naming its AC" || bad "(j4) AC-1 log: $(J_LOG | grep -E 'bs.vtest' | tr '\n' '|')"
has_line "RED: AC-2 — src/empty.vtest.ts::x did not run on the record commit's tree" \
  && ok "(j4) AC-2 D-24: a file listed with no row and no load message is red 'did not run'" || bad "(j4) AC-2 log: $(J_LOG | grep -E 'empty' | tr '\n' '|')"
has_line "RED: AC-7 — testRunners[6] (*.slow.sh) did not finish within 2s on the record commit's tree, and its process group was killed — tag a smaller file, or bound the wait inside it — the call covered src/z.slow.sh" \
  && [ "$(J_LOG | grep -c '^RED: ')" -eq 3 ] \
  && ok "(j4) AC-7 D-11: an exit runner's timeout is one red naming the runner" || bad "(j4) AC-7 log: $(J_LOG | grep -E '^RED' | tr '\n' '|')"

A=AC
restored() { # the worktree is back on its branch, with no red-tree mark
  [ "$(git -C "$d/wt/42" rev-parse --abbrev-ref HEAD)" = second-shift/42 ] && [ ! -e "$d/main/.claude/pipeline-state/run-42/red-tree" ]
}
CAPPED="the calls of this check together ran past 2s, their cap (RUN_LANE_TIMEOUT)"

# (cap-record) the first of three calls outlasts the cap: the other two never start, whatever their format, and each of
# their named tests is red
j_fixture cap-record "$A-1"
j_test src/a1.check.sh "sleep 3" "$FIXED"
j_test src/b1.check.sh "echo ran >> '$d/second'" "$FIXED"
j_test src/c1.vtest.ts "T${TAB}-${TAB}one${TAB}$FIXED" "T${TAB}-${TAB}two${TAB}$FIXED"
j_plan "- [ ] 1.1 three calls (src/a1.check.sh, src/b1.check.sh, src/c1.vtest.ts::one, src/c1.vtest.ts::two) [$A-1]"
printf 'build-pr\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 RUN_LANE_TIMEOUT=2 run_case "$d"
expect checks-red-spent "(cap-record) calls past the cap spend the checks-red counter"
has_line "ok: $A-1 — src/a1.check.sh fails on the record commit's tree" \
  && has_line "RED: $A-1 — src/b1.check.sh was not run on the record commit's tree: $CAPPED" \
  && has_line "RED: $A-1 — src/c1.vtest.ts::one was not run on the record commit's tree: $CAPPED" \
  && has_line "RED: $A-1 — src/c1.vtest.ts::two was not run on the record commit's tree: $CAPPED" \
  && [ ! -e "$d/second" ] && [ ! -s "$d/runner-calls" ] \
  && ok "(cap-record) the first result stays, and each test of the calls that never started is red, naming the cap" || bad "(cap-record) log: $(J_LOG | grep -E '^(RED|ok)' | tr '\n' '|') calls: $(tr '\n' '|' < "$d/runner-calls")"
grep -qF "src/b1.check.sh was not run on the record commit's tree: $CAPPED" "$FAKE_GH/prompt-2.txt" \
  && ok "(cap-record) the next build reads the red" || bad "(cap-record) prompt-2 lacks the cap"
grep -qF "All these calls together have a cap of 2s (RUN_LANE_TIMEOUT)" "$FAKE_GH/prompt-1.txt" \
  && ok "(cap-record) the build prompt states the cap" || bad "(cap-record) prompt-1 lacks the cap"
restored && ok "(cap-record) the worktree is back on its branch" || bad "(cap-record) worktree: $(git -C "$d/wt/42" status --short --branch | tr '\n' '|')"

# (cap-pending, cap-selected) the record leg's one call outlasts the cap, so the head call that its test needs never starts:
# the one deadline covers both legs
for c in pending selected; do
  j_fixture "cap-$c" "$A-1"
  if [ "$c" = pending ]; then
    f=src/p.vtest.ts; j_test "$f" "LOADFAIL${TAB}echo ran >> '$d/ran'; sleep 3; ! $FIXED" "T${TAB}-${TAB}one${TAB}$FIXED"
  else
    f=src/s.sel.sh; j_test "$f" "echo ran >> '$d/ran'; sleep 3" "st=failed; ! $FIXED || st=passed" "printf 'case\\t%s\\tone\\n' \"\$st\""
  fi
  j_plan "- [ ] 1.1 one test ($f::one) [$A-1]"
  printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 RUN_LANE_TIMEOUT=2 run_case "$d"
  expect checks-red-spent "(cap-$c) a head call past the cap"
  grep -qE "^RED: $A-1 — $f::one was not run at the head \([0-9a-f]{40}\): the calls of this check together ran past 2s" <<<"$(J_LOG)" \
    && [ "$(grep -c . "$d/ran" 2>/dev/null)" = 1 ] && restored \
    && ok "(cap-$c) the $c test is red, naming the cap, and its head call never started" || bad "(cap-$c) ran: $(tr '\n' '|' < "$d/ran") log: $(J_LOG | grep -E '^(RED|ok|pending)' | tr '\n' '|')"
done

# (ci-*) a test that writes a missing snapshot outside CI mode, as vitest and jest do (vitest.dev/config/update,
# jestjs.io/docs/cli --ci). The change adds the snapshot, so a written copy would refuse the checkout back
J_PLAIN="$J_CONFIG"
for c in unset false; do
  # shellcheck disable=SC2016  # the check's own shell expands CI
  J_CONFIG="$(jq -c --arg t 'echo "check [${CI-unset}]" >> '"'$T/ci-$c/seen'" '.commands.main.test = $t' <<<"$J_PLAIN")"
  j_fixture "ci-$c" "$A-1"; J_CONFIG="$J_PLAIN"; touch "$FAKE_GH/ci-red"
  j_test src/snap.check.sh "echo \"exit [\${CI-unset}]\" >> '$d/seen'" 'case "${CI:-false}" in false) echo snap > src/a.snap ;; esac' "$FIXED"
  j_test src/a.snap snap
  j_test src/h.vtest.ts "LOADFAIL${TAB}echo \"vitest [\${CI-unset}]\" >> '$d/seen'; ! $FIXED" "T${TAB}-${TAB}one${TAB}$FIXED"
  j_plan "- [ ] 1.1 the snapshot (src/snap.check.sh, src/h.vtest.ts::one) [$A-1]"
  printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
  if [ "$c" = unset ]; then unset CI; run_case "$d" --max-rounds 1; else CI=false run_case "$d" --max-rounds 1; fi
  expect rounds-spent "(ci-$c) a test that writes the change's snapshot outside CI mode is approved, and the red CI holds the approve"
  [ "$(grep -c '^exit \[1\]$' "$d/seen")" = 1 ] && [ "$(grep -c '^vitest \[1\]$' "$d/seen")" = 2 ] && [ "$(grep -cE '^(exit|vitest) ' "$d/seen")" = 3 ] \
    && ok "(ci-$c) every call of both legs sees CI=1" || bad "(ci-$c) seen: $(tr '\n' '|' < "$d/seen")"
  grep -q '^check ' "$d/seen" && ! grep -q '^check \[1\]$' "$d/seen" \
    && ok "(ci-$c) the configured check does not see CI=1" || bad "(ci-$c) seen: $(tr '\n' '|' < "$d/seen")"
  grep -q '· CI red · ' "$FAKE_GH/pr-body.md" && ok "(ci-$c) the report prints the PR's CI status" || bad "(ci-$c) report: $(grep 'CI' "$FAKE_GH/pr-body.md" | tr '\n' '|')"
done

# (paths) each applied path names one file: read as a pathspec, every one but the spaced path would also bring a file of the
# head that no task tags and no testSupport glob matches
J_CONFIG="$(jq -c '.commands.main.testSupport = ["src/?hk?/*", ":(glob)src/m/*"]' <<<"$J_PLAIN")"; j_fixture paths "$A-1"; J_CONFIG="$J_PLAIN"
GLOB='src/[ab]/x.check.sh'; MAGIC=':(glob)src/n/*.check.sh'; SPACED='src/sp ace/y.check.sh'
for f in "$GLOB" src/a/x.check.sh src/n/n.check.sh 'src/[hk]/h.txt' src/h/h.txt ':(glob)src/m/*' src/m/m.txt; do
  mkdir -p "$(dirname "$d/main/$f")"; echo "# base" > "$d/main/$f"; j_test "$f" "# head"
done
git -C "$d/main" add -A && git -C "$d/main" commit -qm "the paths" && git -C "$d/main" push -q origin main 2>/dev/null
j_test "$GLOB" "for f in src/a/x.check.sh src/n/n.check.sh src/h/h.txt src/m/m.txt 'src/[hk]/h.txt' ':(glob)src/m/*'; do echo \"\$f \$(cat \"\$f\")\"; done > '$d/seen'" "$FIXED"
j_test "$MAGIC" "$FIXED"; j_test "$SPACED" "$FIXED"
j_plan "- [ ] 1.1 the paths (\`$GLOB\`, \`$MAGIC\`, \`$SPACED\`) [$A-1]"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect approved "(paths) tagged and testSupport paths with glob characters, pathspec magic and a space"
[ "$(cat "$d/seen" 2>/dev/null)" = "src/a/x.check.sh # base
src/n/n.check.sh # base
src/h/h.txt # base
src/m/m.txt # base
src/[hk]/h.txt # head
:(glob)src/m/* # head" ] \
  && ok "(paths) the record commit's tree gets the literal paths and keeps its own file for the rest" || bad "(paths) seen: $(tr '\n' '|' < "$d/seen" 2>/dev/null)"
has_line "ok: $A-1 — $GLOB fails on" && has_line "ok: $A-1 — $MAGIC fails on" && has_line "ok: $A-1 — $SPACED fails on" \
  && ok "(paths) each tagged file is applied and run" || bad "(paths) log: $(J_LOG | grep -E '^(RED|ok)' | tr '\n' '|')"

# (poll, poll-bound) a `sleep` first on the path logs each wait of the scheduler, and whether the build session's child was alive
poll_fixture() {
  fixture "$1"; mkdir -p "$d/bin"
  cat > "$d/bin/sleep" <<EOF
#!/usr/bin/env bash
s=gone; ! pgrep -f "sleep 60 -- \$FAKE_GH\\$" >/dev/null 2>&1 || s=alive
echo "\$1 \$s" >> '$d/waits'; exec /bin/sleep "\$@"
EOF
  chmod +x "$d/bin/sleep"; : > "$d/waits"
}
poll_fixture poll; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; PATH="$d/bin:$PATH" run_case "$d"
expect approved "(poll) sessions that end at once"
grep -q '^0\.2 ' "$d/waits" && ! grep -q '^1 ' "$d/waits" && ok "(poll) every wait is 0.2 s, none 1 s" || bad "(poll) waits: $(sort "$d/waits" | uniq -c | tr '\n' '|')"
# 25 waits of 0.2 s and two of 1 s make the bound of 7 s; a wait of 1 s after the child died is the grace period's
poll_fixture poll-bound; printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"; PATH="$d/bin:$PATH" RUN_BUILD_TIMEOUT=7 run_case "$d"
expect build-blocked "(poll-bound) a session past its bound"
[ "$(head -n 25 "$d/waits" | cut -d' ' -f1 | sort -u)" = 0.2 ] && [ "$(sed -n '26,27p' "$d/waits" | tr '\n' '|')" = '1 alive|1 alive|' ] && [ "$(grep -c ' alive$' <<<"$(sed '1,27d' "$d/waits")")" = 0 ] \
  && ok "(poll-bound) the session is alive through 7 s of waits, and stopped then" || bad "(poll-bound) waits: $(uniq -c "$d/waits" | tr '\n' '|')"
session_sleep_reap

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
