#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034,SC2016  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect); the fixture scripts' $ are theirs
# run-cases-selftest.sh — run.sh scenario slice: the cases format. run-selftest-lib.sh prints one
# `case<TAB><passed|failed><TAB><id>` line per fixture block at exit, its rows folded, and SELFTEST_CASES selects blocks;
# the fails-without-the-change check judges each named block by its line, testSupport bringing the head's lib onto the
# record commit's tree, and runs each selected block again at the head. Also the runs of one test file outside that check:
# a record check that is not repeated, and the commands that the build prompt lists and the session is granted.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"
LIB="$SCRIPT_DIR/run-selftest-lib.sh"

echo "[run-cases-selftest] the cases format: fixture blocks as cases, selected by SELFTEST_CASES"

# (cs1) a suite on the real lib, its run.sh a stub that logs each launch. alpha has a bad row and
# an ok row (folds to failed), beta an ok row, delta no row (prints no case line), the fe-1/fe-2 blocks are named at run
# time; the row before the first fixture is not addressable
fixture cs1; mkdir -p "$T/cs1";printf '#!/usr/bin/env bash\necho "launch $*" >> %q\n' "$T/cs1/launches" > "$T/cs1/stub-run.sh"
cat > "$T/cs1/suite.sh" <<EOF
#!/usr/bin/env bash
source $(printf '%q' "$LIB")
RUN=$(printf '%q' "$T/cs1/stub-run.sh")
ok "a row before any fixture"
fixture alpha; run_case "\$d" alpha; bad "alpha's bad row"; ok "alpha's ok row"
fixture beta; run_case "\$d" beta; ok "beta's row"
fixture delta; run_case "\$d" delta
for v in 1 2; do fixture "fe-\$v"; ok "fe \$v's row"; done
echo "[self-test] \$PASS passed, \$FAIL failed"
EOF
all="$(bash "$T/cs1/suite.sh" 2>&1)"
printf 'case\tfailed\talpha\ncase\tpassed\tbeta\ncase\tpassed\tfe-1\ncase\tpassed\tfe-2\n' > "$T/cs1/want-all"
[ "$(grep '^case' <<<"$all")" = "$(cat "$T/cs1/want-all")" ] && grep -q '\[self-test\] 5 passed, 1 failed' <<<"$all" \
  && [ "$(cat "$T/cs1/launches")" = $'launch 42 alpha\nlaunch 42 beta\nlaunch 42 delta' ] \
  && ok "(cs1) one case line per block with a row — alpha folds to failed, delta prints none, fe-1 and fe-2 by their expanded names" || bad "(cs1) all: $(tr '\n\t' '|^' <<<"$all")"
: > "$T/cs1/launches"
sel="$(SELFTEST_CASES='beta fe-2' bash "$T/cs1/suite.sh" 2>&1)"
[ "$(grep '^case' <<<"$sel")" = $'case\tpassed\tbeta\ncase\tpassed\tfe-2' ] && grep -q '\[self-test\] 2 passed, 0 failed' <<<"$sel" \
  && ! grep -qE "alpha|before any fixture|fe 1" <<<"$sel" && [ "$(cat "$T/cs1/launches")" = 'launch 42 beta' ] \
  && ok "(cs1) with SELFTEST_CASES only the selected blocks launch run.sh and print; the rest print and count nothing" || bad "(cs1) selected: $(tr '\n\t' '|^' <<<"$sel") launches: $(tr '\n' '|' < "$T/cs1/launches")"

# (cs2, cs3) the scheduler: the fixture repo carries a run*-selftest.sh suite layout. On the record commit its lib prints
# rows and no case lines, and its run.sh is a stub that logs each launch with what src/a.ts holds; the build's tree
# carries the real lib and the tagged suite. sel1 reads the change (one bad row, one ok row on that tree), sel2 passes on
# any tree, sel3 fails on every tree, unsel is never named
CS_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"true",%s"testRunners":[{"when":["*-selftest.sh"],"format":"cases","command":"SELFTEST_CASES={cases} bash {file}"}]}}}'
CS_SUPPORT='"testSupport":["plugins/dev-pipeline/skills/run/run-selftest-lib.sh"],'
CS_TI=$'\n## Test intent\n\nACs: AC-9 AC-11\n\nAC-9: each named fixture block is judged by its folded result\nAC-11: only the selected blocks launch run.sh, and each must pass at the head\n'
SKR=plugins/dev-pipeline/skills/run
cs_fixture() { # cs_fixture <case> <config> — the repo's suite layout committed on main, the build's tree and plan
  FIXTURE_CONFIG="$2" fixture "$1" "- true" "$CS_TI"
  sed 's/^Receipt: v3$/Receipt: v4/' "$d/main/.claude/pipeline-state/42-ledger.md" > "$d/r.tmp" && mv "$d/r.tmp" "$d/main/.claude/pipeline-state/42-ledger.md"
  mkdir -p "$d/main/$SKR" "$d/main/plugins/intake-toolkit/skills/plan-interview/tools"
  echo 'exit 0' > "$d/main/plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint.sh"   # the lib looks for its sibling plugin
  printf '#!/usr/bin/env bash\necho "launch $* $(cat "$W/src/a.ts")" >> %q\n' "$d/launches" > "$d/main/$SKR/run.sh"
  printf '%s\n' 'PASS=0; FAIL=0; ok() { PASS=$((PASS+1)); echo "  ok   $*"; }; bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }' \
    'RUN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run.sh"; fixture() { d="$1"; }; run_case() { bash "$RUN" 42 "$@"; }' > "$d/main/$SKR/run-selftest-lib.sh"
  git -C "$d/main" add -A && git -C "$d/main" commit -qm "the suite layout" && git -C "$d/main" push -q origin main 2>/dev/null
  : > "$d/launches"; local t="$FAKE_GH/tree-1"; mkdir -p "$t/src" "$t/$SKR"; echo fixed > "$t/src/a.ts"; cp "$LIB" "$t/$SKR/run-selftest-lib.sh"
  cat > "$t/$SKR/run-x-selftest.sh" <<'EOF'
#!/usr/bin/env bash
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"
export W="$PWD"
fixture sel1; run_case "$d" sel1; grep -qx fixed "$W/src/a.ts" && ok "sel1 reads the change" || bad "sel1 does not see the change"; ok "sel1 setup"
fixture sel2; run_case "$d" sel2; [ -f "$W/src/a.ts" ] && ok "sel2 holds on any tree" || bad "sel2"
fixture sel3; run_case "$d" sel3; bad "sel3 fails on every tree"
fixture unsel; run_case "$d" unsel; ok "unsel row"
echo "[self-test] $PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ]
EOF
  printf '# Plan\n\n## 1. Tests\n\n- [ ] 1.1 the blocks (%s::sel1, %s::sel2) [AC-9]\n- [ ] 1.2 the selected blocks (%s::sel1, %s::sel3) [AC-11]\n\n## 2. Implementation\n\n- [ ] 2.1 the worker (src/a.ts)\n' \
    "$SKR/run-x-selftest.sh" "$SKR/run-x-selftest.sh" "$SKR/run-x-selftest.sh" "$SKR/run-x-selftest.sh" > "$FAKE_GH/plan-1.md"
}
CS_LOG() { cat "$(SD)/fails-without-1.1.log" 2>/dev/null; }
has_line() { grep -qF -- "$1" <<<"$(CS_LOG)"; }
X="$SKR/run-x-selftest.sh"

# (cs2) testSupport brings the head's lib onto the record commit's tree; sel1 folds to failed there (ok),
# sel2 passes there (red), sel3 fails there (ok); unsel is not selected, so it neither launches run.sh nor prints a row. At
# the head the selected blocks that failed run again alone: sel1 passes, sel3 does not (red). The suite is on main already,
# its sel1 without the assertion on the change, so the build extends a present test
# shellcheck disable=SC2059  # CS_CONFIG is the format
cs_fixture cs2 "$(printf "$CS_CONFIG" "$CS_SUPPORT")"
sed 's/ grep -qx fixed .* || bad "sel1 does not see the change";//' "$FAKE_GH/tree-1/$X" > "$d/main/$X"
git -C "$d/main" add -A && git -C "$d/main" commit -qm "the suite before the change" && git -C "$d/main" push -q origin main 2>/dev/null
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(cs2) a red cases judge on the last checks-red attempt"
grep -qxF 'fixture sel1; run_case "$d" sel1; ok "sel1 setup"' <<<"$(git -C "$d/origin.git" show "main:$X")" \
  && [ "$(git -C "$d/origin.git" diff --name-status main...second-shift/42 -- "$X")" = "M"$'\t'"$X" ] \
  && has_line " — $X::sel1 fails on the record commit's tree" && has_line " — $X::sel1 passes at the head" \
  && ok "(cs2) a present test that the change extends is accepted" || bad "(cs2) extended test: $(git -C "$d/origin.git" diff --name-status main...second-shift/42 2>&1 | tr '\n' '|') log: $(CS_LOG | grep sel1 | tr '\n' '|')"
has_line "testSupport (commands.main.testSupport), from the head, never run: $SKR/run-selftest-lib.sh" \
  && has_line "ok: AC-9 — $X::sel1 fails on the record commit's tree" && has_line "ok: AC-11 — $X::sel1 fails on the record commit's tree" \
  && has_line "RED: AC-9 — $X::sel2 passes on the record commit's tree" \
  && ok "(cs2) each named block is judged by its folded line, the head's lib on the record commit's tree by testSupport" || bad "(cs2) AC-9 log: $(CS_LOG | grep -E 'AC-9|testSupport' | tr '\n' '|')"
grep -q "SELFTEST_CASES='sel1 sel2 sel3' bash '$X'" <<<"$OUT" \
  && [ "$(grep -c ' y$' "$d/launches")" -eq 3 ] && grep -qx 'launch 42 sel1 y' "$d/launches" && grep -qx 'launch 42 sel2 y' "$d/launches" && grep -qx 'launch 42 sel3 y' "$d/launches" \
  && ! grep -q unsel "$d/launches" && ! has_line 'unsel row' \
  && ok "(cs2) on the record commit's tree only the selected blocks launch run.sh; unsel prints and counts nothing" || bad "(cs2) launches: $(tr '\n' '|' < "$d/launches") out: $(grep 'SELFTEST_CASES' <<<"$OUT" | tr '\n' '|')"
grep -q "SELFTEST_CASES='sel1 sel3' bash '$X'" <<<"$OUT" && [ "$(grep -c ' fixed$' "$d/launches")" -eq 2 ] \
  && has_line "ok: AC-11 — $X::sel1 passes at the head" && has_line "RED: AC-11 — $X::sel3 does not pass at the head" \
  && ok "(cs2) each selected block that failed there runs again at the head; one that fails there is red" || bad "(cs2) head leg: $(CS_LOG | grep -E 'head' | tr '\n' '|') launches: $(tr '\n' '|' < "$d/launches")"

# (cs3) without testSupport the record commit's tree keeps its own lib, which prints no case lines —
# each named block is red, naming testSupport, never a file-level pass of its plain exit code
# shellcheck disable=SC2059
cs_fixture cs3 "$(printf "$CS_CONFIG" '')"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(cs3) a cases file that prints no case lines"
has_line "RED: AC-9 — $X::sel1 did not run on the record commit's tree: $X printed no case lines — is the helper lib that prints them in testSupport (commands.main.testSupport)?" \
  && has_line "RED: AC-9 — $X::sel2 did not run" && ! has_line 'ok: AC-' && ! has_line 'the head leg' \
  && ok "(cs3) no case lines is red naming testSupport, and nothing goes to the head leg" || bad "(cs3) log: $(CS_LOG | grep -E 'RED|ok:' | tr '\n' '|')"

# (cs4) a cases call that times out is ONE red naming the runner and the blocks it covered — never the
# "printed no case lines" red, which would blame testSupport for a hang
CS_SLOW='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"true",'"$CS_SUPPORT"'"testRunners":[{"when":["*-selftest.sh"],"format":"cases","timeoutSeconds":2,"command":"sleep 30; SELFTEST_CASES={cases} bash {file}"}]}}}'
cs_fixture cs4 "$CS_SLOW"
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(cs4) a cases call that times out"
has_line "RED: AC-9 AC-11 — testRunners[0] (*-selftest.sh) did not finish within 2s on the record commit's tree, and its process group was killed — the call covered $X::sel1, $X::sel2, $X::sel3" \
  && [ "$(CS_LOG | grep -c '^RED: ')" -eq 1 ] && ! has_line 'printed no case lines' && ! has_line 'the head leg' \
  && ok "(cs4) a timed-out cases call is one red naming the runner, not a testSupport red" || bad "(cs4) log: $(CS_LOG | grep -E 'RED|ok:' | tr '\n' '|')"

# (cs6 to cs10) a test file runs once per round. Each suite of the fixture logs its run and its settings, and the
# configured test command prints the result lines, as tools/run-selftests.sh does
SO_FILES="t/a-selftest.sh t/b-selftest.sh t/c-selftest.sh"
# shellcheck disable=SC2016
SO_BODY='echo "$0 mode=${MODE:-none} strict=${STRICT:-none}" >> "$FAKE_GH/ran"'
SO_EXIT='{"when":["t/*-selftest.sh","u/*.sh"],"command":"probe-one {file} && env MODE=own bash {file}"}'
SO_RUNNERS='{"when":["t/a*-selftest.sh"],"format":"cases","command":"SELFTEST_CASES={cases} bash {file}"},'"$SO_EXIT"',{"when":["v/*"],"command":"{file} --all 2>&1 | (probe-two -k '"'a;b,c'"')"},{"when":["w/*"],"command":"env -u GONE LED=1 bash {file}"},{"when":["x/*"],"format":"cases","command":"env -u GONE LED={cases} {file}"}'
SO_LEAD="These commands run one test file. Each line gives the globs of the files that a command covers, then the command. For a file, use the first line with a glob that matches it. In place of {file}, put the file's path from the repo root."
so_config() { # so_config <test command, JSON-escaped> <testRunners entries>
  printf '{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"%s","testRunners":[%s]}}}' "$1" "$2"
}
so_log() { cat "$(SD)/checks-1.1.log" 2>/dev/null; }
SO_OWN='{"when":["t/a*-selftest.sh"],"format":"cases","command":"env SELFTEST_CASES={cases} bash {file}"},{"when":["t/*-selftest.sh"],"command":"env MODE=own bash {file}"}'

# (cs6) a and b have a result line, and the last line for a counts; c has none. The check of b has the text of the second
# entry, a's first check is plain bash, and a's second check has its own settings
FIXTURE_FILES="$SO_FILES" FIXTURE_BODY="$SO_BODY" \
  FIXTURE_CONFIG="$(so_config "printf 'file\\\\tfailed\\\\tt/a-selftest.sh\\\\nfile\\\\tpassed\\\\tt/a-selftest.sh\\\\nfile\\\\tpassed\\\\tt/b-selftest.sh\\\\n'" "$SO_OWN")" \
  fixture cs6 $'- bash t/a-selftest.sh\n- env MODE=own bash t/b-selftest.sh\n- env STRICT=1 bash t/a-selftest.sh\n- bash t/c-selftest.sh'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
[ "$RC" -eq 0 ] && [ "$(cat "$FAKE_GH/ran" 2>/dev/null)" = $'t/a-selftest.sh mode=none strict=1\nt/c-selftest.sh mode=none strict=none' ] \
  && ok "(cs6) a check of a file with a result line does not run; one with its own settings or no line runs" || bad "(cs6) rc=$RC ran: $(tr '\n' '|' < "$FAKE_GH/ran") $(tail -n 3 <<<"$OUT")"
grep -qx 'not repeated: a configured check already ran t/a-selftest.sh in this round, and it passed' <<<"$(so_log)" \
  && grep -qx 'ok: bash t/a-selftest.sh' <<<"$(so_log)" && grep -qx 'ok: env MODE=own bash t/b-selftest.sh' <<<"$(so_log)" \
  && ok "(cs6) the check log gives the copied result and says why" || bad "(cs6) log: $(so_log | tr '\n' '|')"

# (cs7) a failed line reds the check although the test command exits 0 and the suite would pass now
FIXTURE_FILES="$SO_FILES" FIXTURE_BODY="$SO_BODY" \
  FIXTURE_CONFIG="$(so_config "printf 'file\\\\tfailed\\\\tt/a-selftest.sh\\\\n'" "$SO_OWN")" fixture cs7 '- bash t/a-selftest.sh'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(cs7) a failed line of a check that is not repeated"
[ ! -f "$FAKE_GH/ran" ] && grep -qx 'RED: bash t/a-selftest.sh' <<<"$(so_log)" \
  && ok "(cs7) the failed result is copied and the suite does not run again" || bad "(cs7) log: $(so_log | tr '\n' '|')"

# (cs8) the prompt and the grants with an exit and a cases entry. The test command is red, so a second build starts
FIXTURE_CONFIG="$(so_config "printf 'file\\\\tpassed\\\\tt/a-selftest.sh\\\\nfile\\\\tfailed\\\\tt/b-selftest.sh\\\\n'; false" "$SO_RUNNERS")" fixture cs8
printf 'build-pr\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
P="$FAKE_GH/prompt-1.txt"
# shellcheck disable=SC2016
grep -qxF -- '- t/a*-selftest.sh: SELFTEST_CASES={cases} bash {file}' "$P" && grep -qxF -- '- t/*-selftest.sh, u/*.sh: probe-one {file} && env MODE=own bash {file}' "$P" \
  && grep -qxF -- "- v/*: ./{file} --all 2>&1 | (probe-two -k 'a;b,c')" "$P" \
  && grep -qxF "$SO_LEAD In place of {cases}, put the case ids of that file as one quoted, space-separated word." "$P" && grep -qF 'Do not run the configured test command (commands.main.test, one of the checks below) for a file that such a command covers' "$P" \
  && ok "(cs8) the prompt lists the globs and commands and keeps the test command to the scheduler" || bad "(cs8) prompt: $(grep -F 'selftest' "$P" | cut -c1-200 | tr '\n' '|')"
allow="$(flag_of "$FAKE_GH/args-1.txt" --allowedTools)"
[[ "$allow" == *",Bash(SELFTEST_CASES=* bash *),Bash(probe-one *),Bash(env MODE=own bash *),Bash(./* --all*),Bash(probe-two -k 'a;b*c'),Bash(env -u GONE LED=1 bash *),Bash(env -u GONE LED=* ./*)"* ]] \
  && [[ "$allow" != *"Bash(*"* && "$allow" != *"Bash(env*"* && "$allow" != *"Bash(probe-one*"* && "$allow" != *"Bash(bash*"* ]] \
  && ok "(cs8) the session is granted each part of each listed command as typed, and no rule for its first word alone" || bad "(cs8) allowedTools: $allow"
grep -qF 'Reproduce a red test file that a one-file command above covers with that command.' "$FAKE_GH/prompt-2.txt" \
  && grep -qx $'file\tfailed\tt/b-selftest.sh' "$FAKE_GH/prompt-2.txt" && ! grep -q $'^file\tpassed' "$FAKE_GH/prompt-2.txt" \
  && ok "(cs8) after a red the build reproduces the one file, and its findings leave out the passed lines" || bad "(cs8) second prompt: $(grep -E 'cannot be rebutted|^file' "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"

# (cs9) a handoff has only the list: no scheduler check runs between it and the PR. No command takes {cases} here
FIXTURE_CONFIG="$(so_config true "$SO_EXIT")" fixture cs9
run_case "$d" --handoff; P="$(find "$(SD)" -name 'build-*.prompt' | head -n 1)"
grep -qxF -- '- t/*-selftest.sh, u/*.sh: probe-one {file} && env MODE=own bash {file}' "$P" && grep -qxF "$SO_LEAD" "$P" && ! grep -qF 'Do not run the configured test command' "$P" \
  && ok "(cs9) a handoff prompt lists the commands, says nothing of {cases} and keeps the configured test command" || bad "(cs9) prompt $P: $(grep -E 'configured test command|run one test file' "$P")"

# (cs10) with only a runner whose paths the scheduler fills in, the prompt and the grants say nothing new
FIXTURE_CONFIG="$(so_config false '{"when":["*.spec.ts"],"format":"vitest-json","command":"probe-all --reporter=json --outputFile={report} --bail=0 {files}"}')" fixture cs10
printf 'build-pr\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
! grep -qE 'run one test file|Do not run the configured test command' "$FAKE_GH/prompt-1.txt" && [[ "$(flag_of "$FAKE_GH/args-1.txt" --allowedTools)" != *probe-all* ]] \
  && grep -qF 'A red check cannot be rebutted. Reproduce it with its command, then fix the cause. If the check' "$FAKE_GH/prompt-2.txt" \
  && ok "(cs10) no exit or cases entry: no list, no grant, the red-check sentence as before" || bad "(cs10) prompt: $(grep -E 'one test file|rebutted' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-2.txt")"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
