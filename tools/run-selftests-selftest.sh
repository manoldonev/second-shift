#!/usr/bin/env bash
# run-selftests-selftest.sh — behavioral guard for tools/run-selftests.sh.
#
# Every case runs the REAL runner against a fixture tree of throwaway `*-selftest.sh` files
# under a private --root. Nothing here re-declares the runner's logic, and nothing greps its
# source for prose: the assertions are on exit status, on the named suites in the output, and
# on the contiguity of the replayed blocks.
#
# TMPDIR IS UNSET for every invocation. The runner allocates its scratch under
# `${TMPDIR:-/tmp}` — leaving TMPDIR inherited would make the default arm of that expansion
# unreachable from this suite.
set -uo pipefail

FAILS=0
ok()   { echo "  pass:  $1"; }
fail() { echo "  FAIL:  $1"; FAILS=$((FAILS + 1)); }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNNER="$HERE/run-selftests.sh"
[[ -f "$RUNNER" ]] || { echo "run-selftests-selftest: missing $RUNNER" >&2; exit 2; }

BASE="$(mktemp -d "${TMPDIR:-/tmp}/run-selftests-selftest.XXXXXX")" || exit 2
trap 'rm -rf "$BASE"' EXIT

# run_runner <fixture-root> [args...] -> writes $OUT, sets $RC
OUT=""; RC=0
run_runner() {
  local root="$1"; shift
  OUT="$BASE/out.$$.$RANDOM"
  env -u TMPDIR -u SELFTEST_JOBS -u RUN_SELFTESTS_DROP_LAST \
    bash "$RUNNER" --root "$root" "$@" > "$OUT" 2>&1
  RC=$?
}

# make_suite <root> <relpath> <exit-code> [body-line...]
make_suite() {
  local root="$1" rel="$2" code="$3"; shift 3
  mkdir -p "$root/$(dirname "$rel")"
  {
    echo '#!/usr/bin/env bash'
    local line
    for line in "$@"; do echo "$line"; done
    echo "exit $code"
  } > "$root/$rel"
}

# frame_set <file> — the replayed ::group:: headers with the elapsed field blanked. See the
# jobs=1/jobs=4 case below for why the time is not part of what is being compared.
frame_set() { awk '/^::group::/ { $2 = "ELAPSED"; print }' "$1"; }

echo "== run-selftests-selftest =="

# ---------------------------------------------------------------------------------------
# A failing suite reds the run, and EVERY failing suite is named.
# Two failures, not one: a runner that stops at the first red would pass a one-failure case.
# ---------------------------------------------------------------------------------------
R2="$BASE/ac2"; mkdir -p "$R2"
make_suite "$R2" "a-selftest.sh" 0 'echo alpha-ok'
make_suite "$R2" "b-selftest.sh" 1 'echo bravo-broke'
make_suite "$R2" "c-selftest.sh" 3 'echo charlie-broke'
make_suite "$R2" "d-selftest.sh" 0 'echo delta-ok'

run_runner "$R2"
[[ "$RC" -ne 0 ]] && ok "a failing suite exits non-zero (rc=$RC)" \
                 || fail "failing suites exited 0"
# Scoped to the FAILED-suites block, NOT the whole output. Every suite is named ANYWAY by its
# own ::group:: header, so an unscoped grep here passes on a runner that records only the first
# failure — measured: that mutant survived the unscoped form.
sed -n '/FAILED suites:/,$p' "$OUT" > "$BASE/ac2.failblock"
[[ -s "$BASE/ac2.failblock" ]] \
  && grep -q 'b-selftest\.sh (rc=1)' "$BASE/ac2.failblock" \
  && grep -q 'c-selftest\.sh (rc=3)' "$BASE/ac2.failblock" \
  && ok "both failing suites are named with their exit codes" \
  || { fail "not every failing suite was named"; sed 's/^/    | /' "$OUT"; }
# The passing suites must NOT be in the failure list — a runner that names everything names
# nothing.
grep -q 'a-selftest\.sh' "$BASE/ac2.failblock" \
  && fail "a passing suite appears in the FAILED list" \
  || ok "passing suites stay out of the failure list"
# A failing sweep must still run every suite, not abort at the first red.
grep -q 'delta-ok' "$OUT" \
  && ok "suites after the first failure still ran" \
  || fail "the sweep stopped at the first failing suite"

# ---------------------------------------------------------------------------------------
# One `file<TAB><passed|failed><TAB><path>` line per suite that ran, after all replayed output: a
# suite that prints such a line for another suite does not get the last word. An excluded suite has none.
# ---------------------------------------------------------------------------------------
RFL="$BASE/file-lines"; mkdir -p "$RFL"
make_suite "$RFL" "a-selftest.sh" 1 'echo alpha-broke'
make_suite "$RFL" "sub/b-selftest.sh" 0 "printf 'file\\tpassed\\ta-selftest.sh\\n'"
make_suite "$RFL" "c-selftest.sh" 0 'echo charlie-ok'
run_runner "$RFL" --exclude c-selftest.sh
sed '1,/^::endgroup::$/d' "$OUT" | sed '1,/^::endgroup::$/d' | grep '^file' > "$BASE/file-lines.got"
printf 'file\tfailed\ta-selftest.sh\nfile\tpassed\tsub/b-selftest.sh\n' > "$BASE/file-lines.want"
cmp -s "$BASE/file-lines.got" "$BASE/file-lines.want" \
  && ok "each suite that ran has one result line after the replayed output, and an excluded suite has none" \
  || { fail "the result lines are wrong"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# An --exclude matching no discovered suite is a hard error.
# ---------------------------------------------------------------------------------------
R3="$BASE/ac3"; mkdir -p "$R3"
make_suite "$R3" "keep-selftest.sh" 0 'echo keep'
make_suite "$R3" "drop-selftest.sh" 0 'echo drop'

run_runner "$R3" --exclude "nowhere/ghost-selftest.sh"
[[ "$RC" -eq 2 ]] && grep -q 'stale exclusion' "$OUT" \
  && ok "a stale --exclude is a hard error naming it stale (rc=$RC)" \
  || { fail "stale --exclude did not hard-error (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# A LIVE --exclude must be honored: excluded suite absent, the other present, counts stated.
run_runner "$R3" --exclude "drop-selftest.sh"
[[ "$RC" -eq 0 ]] \
  && grep -q '2 discovered, 1 excluded, 1 to run' "$OUT" \
  && grep -q 'keep-selftest\.sh' "$OUT" \
  && ! grep -q 'drop-selftest\.sh' "$OUT" \
  && ok "a live --exclude removes exactly that suite and the counts say so" \
  || { fail "--exclude did not remove exactly one suite"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# Discovered/run disagreement reds, even when every suite that DID run passed.
# Driven through the runner's rejection-assertion seam (RUN_SELFTESTS_DROP_LAST), which
# drops one worklist entry after the counts are taken. Without a seam this arm could only be
# asserted in prose; the whole point is that a silently-truncated sweep must not read green.
# ---------------------------------------------------------------------------------------
R3B="$BASE/ac3b"; mkdir -p "$R3B"
make_suite "$R3B" "one-selftest.sh" 0 'echo one'
make_suite "$R3B" "two-selftest.sh" 0 'echo two'

OUT="$BASE/out.ac3b"
env -u TMPDIR -u SELFTEST_JOBS RUN_SELFTESTS_DROP_LAST=1 \
  bash "$RUNNER" --root "$R3B" > "$OUT" 2>&1
RC=$?
[[ "$RC" -eq 2 ]] && grep -q 'silent truncation' "$OUT" \
  && ok "an all-green sweep that ran fewer suites than it discovered still reds" \
  || { fail "truncated sweep did not red (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# Control: the SAME fixture without the seam is green. Proves the case above measured the
# reconciliation and not a broken fixture.
run_runner "$R3B"
[[ "$RC" -eq 0 ]] && ok "control — the untruncated fixture is green" \
                 || { fail "control fixture is not green (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# SELFTEST_JOBS=1 and SELFTEST_JOBS=4 produce the same verdict over the same set.
# Asserted on BOTH a green set and a red one: a runner that always reds, or always greens,
# would satisfy either half alone.
# ---------------------------------------------------------------------------------------
R4G="$BASE/ac4-green"; mkdir -p "$R4G"
R4R="$BASE/ac4-red"; mkdir -p "$R4R"
i=1
while [[ $i -le 6 ]]; do
  make_suite "$R4G" "s$i-selftest.sh" 0 "echo green-$i"
  make_suite "$R4R" "s$i-selftest.sh" 0 "echo red-$i"
  i=$((i + 1))
done
make_suite "$R4R" "s4-selftest.sh" 1 'echo red-4-broke'

for root in "$R4G" "$R4R"; do
  label="$(basename "$root")"
  run_runner "$root" --jobs 1; rc1="$RC"; out1="$OUT"
  run_runner "$root" --jobs 4; rc4="$RC"; out4="$OUT"
  [[ "$rc1" -eq "$rc4" ]] \
    && ok "$label — jobs=1 and jobs=4 agree on the verdict (rc=$rc1)" \
    || fail "$label — jobs=1 rc=$rc1 but jobs=4 rc=$rc4"
  # Same verdict is not enough: the same SET must have run, in the same order.
  #
  # The elapsed field is normalized out, and that is the assertion staying honest rather
  # than being weakened. The two runs differ by CONCURRENCY, which is the one thing a wall clock
  # is guaranteed to disagree about — a suite that straddles a second boundary at jobs=4 and not
  # at jobs=1 would red this case for behaving exactly as measured time behaves. What must not
  # move is the set and its order, and that is what is compared.
  if diff <(frame_set "$out1") <(frame_set "$out4") >/dev/null; then
    ok "$label — jobs=1 and jobs=4 report the identical suite set, in order"
  else
    fail "$label — the reported suite set differs between jobs=1 and jobs=4"
    diff <(frame_set "$out1") <(frame_set "$out4") | sed 's/^/    | /'
  fi
done

# SELFTEST_JOBS (the env form the workflows use) must reach the same place as --jobs.
OUT="$BASE/out.ac4env"
env -u TMPDIR -u RUN_SELFTESTS_DROP_LAST SELFTEST_JOBS=3 \
  bash "$RUNNER" --root "$R4G" > "$OUT" 2>&1
RC=$?
[[ "$RC" -eq 0 ]] && grep -q 'jobs=3' "$OUT" \
  && ok "SELFTEST_JOBS is honored as the concurrency source" \
  || { fail "SELFTEST_JOBS was not honored"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# Each suite's output is one CONTIGUOUS group, never interleaved with another's.
#
# The fixtures are built to interleave under a naive `-P 4`: each prints its marker, sleeps,
# prints again. Run at jobs=4, the wall clocks overlap, so raw streams would braid. The
# assertion walks the replay and requires every line between a ::group:: and its ::endgroup::
# to carry that suite's own marker.
# ---------------------------------------------------------------------------------------
R5="$BASE/ac5"; mkdir -p "$R5"
i=1
while [[ $i -le 4 ]]; do
  make_suite "$R5" "p$i-selftest.sh" 0 \
    "echo MARK$i-first" 'sleep 0.4' "echo MARK$i-second" 'sleep 0.4' "echo MARK$i-third"
  i=$((i + 1))
done

run_runner "$R5" --jobs 4
[[ "$RC" -eq 0 ]] || { fail "fixture sweep did not pass (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# Walk the replay: inside p<N>'s group, every MARK line must be MARK<N>.
#
# The two total counts are what stop this from passing vacuously. Without them, a runner that
# replayed NOTHING would satisfy the per-group check (no lines to leak) — and so would one
# that streamed live, since lines emitted outside any group are not inside a group either.
# 12 MARK lines must exist in the output, and all 12 must be inside their own suite's group.
awk '
  /^::group::/ { inblk=1; suite=$0; sub(/.*[[:space:]]/, "", suite); sub(/-selftest\.sh.*/, "", suite); next }
  /^::endgroup::/ { inblk=0; next }
  /MARK/ { total++ }
  inblk && /^MARK/ {
    want = "MARK" substr(suite, 2)
    if (index($0, want) != 1) { print "leak in " suite ": " $0; bad=1 }
    seen[suite]++; framed++
  }
  END { for (s in seen) if (seen[s] != 3) { print "group " s " carried " seen[s] " of its 3 lines"; bad=1 }
        if (total != 12)  { print "expected 12 MARK lines in the output, found " total; bad=1 }
        if (framed != 12) { print "expected 12 MARK lines inside groups, found " framed+0; bad=1 }
        exit bad ? 1 : 0 }
' "$OUT" > "$BASE/ac5.report"
if [[ -s "$BASE/ac5.report" ]]; then
  fail "suite output interleaved across groups"
  sed 's/^/    | /' "$BASE/ac5.report"
else
  ok "at jobs=4 every suite's output is contiguous inside its own group"
fi

# Every group opened is closed — an unbalanced frame breaks GitHub's log folding, which is the
# entire reason the output is captured rather than streamed.
opens="$(grep -c '^::group::' "$OUT")"
closes="$(grep -c '^::endgroup::' "$OUT")"
[[ "$opens" -eq 4 && "$closes" -eq 4 ]] \
  && ok "4 groups opened, 4 closed" \
  || fail "unbalanced framing — $opens ::group:: vs $closes ::endgroup::"

# ---------------------------------------------------------------------------------------
# A worker that writes no verdict is INFRA, never a pass. Documented guarantee, and the one
# path a fixture cannot reach on its own — a suite has no handle on its worker's results dir —
# so it goes through the RUN_SELFTESTS_DROP_RC seam. Both suites here EXIT 0; if a missing
# verdict were read as their exit code, the sweep would be green.
# ---------------------------------------------------------------------------------------
RCM="$BASE/norc"; mkdir -p "$RCM"
make_suite "$RCM" "alpha-selftest.sh" 0 'echo alpha-ok'
make_suite "$RCM" "beta-selftest.sh" 0 'echo beta-ok'

OUT="$BASE/out.norc"
env -u TMPDIR -u RUN_SELFTESTS_DROP_LAST RUN_SELFTESTS_DROP_RC=1 \
  bash "$RUNNER" --root "$RCM" --jobs 2 > "$OUT" 2>&1
RC=$?
# rc=3, not merely non-zero: this fixture is the REAL shape the code is reserved for — every
# worker died without scoring its suite — so binding it to the exact parent code here is what ties
# the reserved value to the path a consumer's lane actually takes.
[[ "$RC" -eq 3 ]] \
  && grep -q 'alpha-selftest\.sh (rc=125)' "$OUT" \
  && grep -q 'beta-selftest\.sh (rc=125)' "$OUT" \
  && ok "no-verdict: a verdict-less worker reds as rc=125 per suite, and the sweep exits the reserved 3" \
  || { fail "no-verdict: a verdict-less worker did not red as 125 into a parent 3 (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
# The infra cause must be SAID, not just coded — 125 is otherwise indistinguishable from a
# suite that genuinely exited 125.
[[ "$(grep -c 'no verdict written' "$OUT")" -eq 2 ]] \
  && ok "no-verdict: each verdict-less suite is named as infra, not as a suite result" \
  || { fail "no-verdict: the infra cause was not stated per suite"; sed 's/^/    | /' "$OUT"; }
! grep -q '^file' "$OUT" \
  && ok "no-verdict: a verdict-less suite has no result line" \
  || { fail "no-verdict: a suite with no verdict has a result line"; sed 's/^/    | /' "$OUT"; }
# Control: the same fixture without the seam is green, so the case above measures the seam.
run_runner "$RCM" --jobs 2
[[ "$RC" -eq 0 ]] && ok "no-verdict: control — the same fixture is green when verdicts are written" \
                 || { fail "no-verdict: control fixture is not green (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# The RESERVED PARENT CODE, and the condition on it is ALL, never ANY.
#
# The classification is the recorded rc, so a suite that genuinely exits 125 lands in the infra
# class exactly like a worker that wrote no verdict — deliberate, and stated in the no-verdict
# block above. That is what lets these cases be driven from plain fixtures rather than through
# the DROP_RC seam, which is all-or-nothing and so cannot express a MIXED sweep at all.
#
# THE MIXED CASE IS THE FAIL-OPEN GUARD and the reason the all-infra case is not enough on its
# own: a runner that collapsed to 3 on ANY infra failure would report a genuinely red branch as
# infrastructure, which downstream costs no fix attempt and re-spawns until the continuation
# budget is gone — a red branch that never reds.
# ---------------------------------------------------------------------------------------
INF="$BASE/infra-all"; mkdir -p "$INF"
make_suite "$INF" "alpha-selftest.sh" 125 'echo alpha-infra'
make_suite "$INF" "beta-selftest.sh"  125 'echo beta-infra'
make_suite "$INF" "gamma-selftest.sh" 0   'echo gamma-ok'
run_runner "$INF" --jobs 2
[[ "$RC" -eq 3 ]] \
  && ok "every failure in the infra class ⇒ the reserved exit 3" \
  || { fail "an all-infra sweep exited $RC, not the reserved 3"; sed 's/^/    | /' "$OUT"; }
# The split must be READABLE, not only encoded: an operator reading a log sees why the sweep
# claimed infrastructure, and a consumer debugging a reclassification has the count to point at.
grep -q '2 failed (2 infrastructure)' "$OUT" \
  && grep -q 'Exiting 3 (reserved)' "$OUT" \
  && ok "the summary names the infra split and the reserved code is announced" \
  || { fail "the infra split was not reported in the summary"; sed 's/^/    | /' "$OUT"; }

MIX="$BASE/infra-mixed"; mkdir -p "$MIX"
make_suite "$MIX" "alpha-selftest.sh" 125 'echo alpha-infra'
make_suite "$MIX" "beta-selftest.sh"  1   'echo beta-genuinely-red'
run_runner "$MIX" --jobs 2
[[ "$RC" -eq 1 ]] \
  && ok "one genuinely red suite alongside an infra failure still exits 1" \
  || { fail "a mixed sweep exited $RC, not 1 — a red branch would read as infrastructure"; sed 's/^/    | /' "$OUT"; }
grep -q '2 failed (1 infrastructure)' "$OUT" \
  && ok "the mixed summary still reports the infra count it did not act on" \
  || { fail "the mixed summary lost the infra count"; sed 's/^/    | /' "$OUT"; }

# A green sweep is untouched by any of it — the code only exists on the failing path, and a
# reserved value that leaked into a clean run would red every consumer lane at once.
GRN="$BASE/infra-green"; mkdir -p "$GRN"
make_suite "$GRN" "alpha-selftest.sh" 0 'echo alpha-ok'
run_runner "$GRN" --jobs 2
[[ "$RC" -eq 0 ]] \
  && ok "a clean sweep still exits 0" \
  || { fail "a clean sweep exited $RC"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# Nesting — the runner must survive running a suite that itself invokes the runner.
#
# THIS IS A REGRESSION GUARD, not a hypothetical. The dispatch sets RUN_SELFTESTS_WORKER on
# `xargs`, so it is inherited by every process below it, INCLUDING the suite. A suite that then
# invoked the runner took the worker branch, read `--root` as its index, and produced garbage —
# and the suite it broke was THIS FILE, which passed standalone and failed the moment the repo
# sweep ran it. 67 of 68 suites green is exactly how that reads if you only run one at a time.
#
# The fixture reproduces the real shape: an outer sweep whose one suite is an inner sweep.
# ---------------------------------------------------------------------------------------
# The inner tree lives OUTSIDE the outer root on purpose. Nested inside it, the outer sweep
# would discover the leaves itself and print their markers whether or not the nested runner ever
# worked — the assertions below would pass vacuously.
NEST="$BASE/nest"; mkdir -p "$NEST"
INNER="$BASE/nest-inner"; mkdir -p "$INNER"
make_suite "$INNER" "aleaf-selftest.sh" 0 'echo ALEAF-ran'
make_suite "$INNER" "zleaf-selftest.sh" 0 'echo ZLEAF-ran'
{
  echo '#!/usr/bin/env bash'
  echo "exec bash '$RUNNER' --root '$INNER'"
} > "$NEST/outer-selftest.sh"
# A second outer suite, sorting AFTER the nesting one, so the seam case below truncates this
# plain suite rather than the nested one it is trying to observe.
make_suite "$NEST" "zz-plain-selftest.sh" 0 'echo plain-ran'

run_runner "$NEST" --jobs 2
[[ "$RC" -eq 0 ]] && grep -q 'ALEAF-ran' "$OUT" && grep -q 'ZLEAF-ran' "$OUT" \
  && ok "nesting: a suite that itself invokes the runner runs clean under the sweep" \
  || { fail "nesting: the runner's own mode leaked into the suite it ran (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# The parent's test-only seam must not reach a nested runner either: inherited, it would drop the
# inner sweep's LAST suite and red it as truncation. ZLEAF is that last suite, so its marker is
# the discriminator — the outer sweep reds either way (the seam is doing its job up there).
OUT="$BASE/out.nest2"
env -u TMPDIR RUN_SELFTESTS_DROP_LAST=1 bash "$RUNNER" --root "$NEST" --jobs 2 > "$OUT" 2>&1
RC=$?
grep -q 'ZLEAF-ran' "$OUT" \
  && ok "nesting: the parent's truncation seam does not reach the nested runner" \
  || { fail "nesting: RUN_SELFTESTS_DROP_LAST leaked into the nested runner (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# Usage floor — a bad argument or an empty run set must never read as a green sweep.
# ---------------------------------------------------------------------------------------
run_runner "$R2" --jobs 0
[[ "$RC" -eq 2 ]] && ok "usage: --jobs 0 is rejected" || fail "usage: --jobs 0 was accepted (rc=$RC)"

run_runner "$R2" --bogus
[[ "$RC" -eq 2 ]] && ok "usage: an unknown argument is rejected" || fail "usage: --bogus was accepted (rc=$RC)"

EMPTY="$BASE/empty"; mkdir -p "$EMPTY"
run_runner "$EMPTY"
[[ "$RC" -eq 2 ]] && grep -q 'discovered 0 suites' "$OUT" \
  && ok "usage: a tree with no suites reds instead of reporting an empty pass" \
  || { fail "usage: an empty tree did not red (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

run_runner "$R3" --exclude "keep-selftest.sh" --exclude "drop-selftest.sh"
[[ "$RC" -eq 2 ]] && ok "usage: excluding every suite reds instead of passing vacuously" \
                  || { fail "usage: an all-excluded sweep did not red (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# THE SLOW-SUITE TABLE. A sweep without --full fits inside a harness turn because
# it is narrowed here, not because a runner outlives the turn.
#
# EVERY OTHER CASE IN THIS FILE BUILDS A --root WITH NO SUCH TABLE, which is what keeps them
# meaningful — an absent table is the "every suite is fast" default, so nothing above this
# point changed behavior when the table shipped.
# ---------------------------------------------------------------------------------------
RSL="$BASE/slow"; mkdir -p "$RSL/tools"
make_suite "$RSL" "tools/quick-selftest.sh" 0 'echo quick'
make_suite "$RSL" "tools/heavy-selftest.sh" 0 'echo heavy'
make_suite "$RSL" "sub/other-selftest.sh"   0 'echo other'
# Two rows sit ON the 9s boundary, folded into this same table, and between them they pin the
# comparison itself rather than only its far side. sub/other-selftest.sh (8s) is one second
# UNDER and must stay un-deferred and actually run — deleting the `>= threshold` filter outright
# (deferring every tabled suite regardless of value) is what the 'pass ... sub/other-selftest.sh'
# clause catches. tools/quick-selftest.sh (9s) is EXACTLY AT the bar and must be deferred — that
# is the row that distinguishes `>=` from `>`, and without it the excluded count is identical
# under either operator.
printf '# threshold-seconds\t9\ntools/heavy-selftest.sh\t147\t2026-08-20\ntools/quick-selftest.sh\t9\t2026-08-20\nsub/other-selftest.sh\t8\t2026-08-20\n' > "$RSL/tools/selftest-suite-timings.tsv"

# Applied BY DEFAULT — no flag opts in. The deferred suite is NAMED with its
# measured seconds and date (a count could not tell an operator which green they are not
# getting), the sweep still exits 0, and the discovered/ran invariant holds because the
# exclusion is computed before dispatch rather than by killing a live suite.
run_runner "$RSL"
if [[ "$RC" -eq 0 ]] && grep -q 'deferred: tools/heavy-selftest.sh (147s (measured 2026-08-20))' "$OUT" \
   && grep -q 'deferred: tools/quick-selftest.sh (9s (measured 2026-08-20))' "$OUT" \
   && grep -q '3 discovered, 2 excluded, 1 to run' "$OUT" \
   && grep -q '::group::pass.*sub/other-selftest.sh' "$OUT" && ! grep -q 'ERROR' "$OUT"; then
  ok "slow-table: applied by default, names each deferred suite, defers the at-threshold row, runs the under-threshold one, still exits 0"
else
  fail "slow-table: default application failed (rc=$RC)"; sed 's/^/    | /' "$OUT"
fi

# `--full` is the opt-out, and it is what every sweep of record passes. This is the case
# that says CI's coverage is unchanged by the table's existence.
run_runner "$RSL" --full
if [[ "$RC" -eq 0 ]] && ! grep -q 'deferred:' "$OUT" && grep -q '3 discovered, 0 excluded, 3 to run' "$OUT"; then
  ok "slow-table: --full defers nothing — the sweep of record still runs everything"
else
  fail "slow-table: --full must run all 3 suites with no deferral (rc=$RC)"; sed 's/^/    | /' "$OUT"
fi

# THE DEDUPE, and it is a correctness case rather than a tidiness one. EXCLUDED feeds
# EXPECTED = DISCOVERED - EXCLUDED, which the run/discovered invariant is checked against, so
# counting one suite twice under-states EXPECTED and reds an honest sweep. It is the NORMAL
# case, not an edge one: a sweep without --full that passes the usual
# `--exclude tools/install-topology-selftest.sh` names a suite that is also a table row.
run_runner "$RSL" --exclude tools/heavy-selftest.sh
if [[ "$RC" -eq 0 ]] && grep -q '3 discovered, 2 excluded, 1 to run' "$OUT" && ! grep -q 'ERROR' "$OUT"; then
  ok "slow-table: a suite excluded BOTH explicitly and by the table counts once"
else
  fail "slow-table: explicit+table double-count broke the run/discovered invariant (rc=$RC)"; sed 's/^/    | /' "$OUT"
fi

# THE STALE-ROW POSTURE, inherited from --exclude verbatim: a row naming no discovered suite is
# a hard error, so a renamed suite cannot silently start running twice (here and in its own CI
# job) with nobody noticing. The message must name the TABLE — a stale table row and a stale
# workflow argument have different remedies, and a shared message sends the reader to the wrong
# file.
printf '# threshold-seconds\t9\ntools/vanished-selftest.sh\t99\t2026-08-20\n' > "$RSL/tools/selftest-suite-timings.tsv"
run_runner "$RSL"
if [[ "$RC" -eq 2 ]] && grep -q 'selftest-suite-timings.tsv row' "$OUT" && grep -q 'stale table row' "$OUT"; then
  ok "slow-table: a row matching no discovered suite reds, and the message names the table"
else
  fail "slow-table: stale row must red with a table-specific message (rc=$RC)"; sed 's/^/    | /' "$OUT"
fi

# ...and --full takes only the order from the table, so a stale row cannot red the sweep of record.
# A CI lane that reds on the local check's cost record would make the table a merge blocker, which
# is the opposite of what it is for.
run_runner "$RSL" --full
[[ "$RC" -eq 0 ]] && ok "slow-table: a stale row under --full cannot red CI" \
                  || { fail "slow-table: --full redded on a stale table row (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# A MALFORMED ROW IS A USAGE ERROR, not a silently-skipped one. A row whose seconds column is
# not a number is a hand-edit that did not finish, and treating it as absent would defer nothing
# while reporting a bound that is not in force.
printf '# threshold-seconds\t9\ntools/heavy-selftest.sh\tsoon\t2026-08-20\n' > "$RSL/tools/selftest-suite-timings.tsv"
run_runner "$RSL"
[[ "$RC" -eq 2 ]] && ok "slow-table: a non-numeric seconds column is rejected" \
                  || { fail "slow-table: malformed row was accepted (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# A table with rows but no `# threshold-seconds` directive is unreadable, not "defer
# nothing" — the membership rule the rows exist to state has gone missing.
printf 'tools/heavy-selftest.sh\t147\t2026-08-20\n' > "$RSL/tools/selftest-suite-timings.tsv"
run_runner "$RSL"
[[ "$RC" -eq 2 ]] && grep -q 'threshold-seconds' "$OUT" \
  && ok "slow-table: a table with no '# threshold-seconds' directive is a hard error" \
  || { fail "slow-table: a directive-less table was accepted (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# The committed table is a real union — no suite appears twice.
DUPES="$(grep -v '^#' "$HERE/selftest-suite-timings.tsv" | grep -v '^$' | cut -f1 | sort | uniq -d)"
[[ -z "$DUPES" ]] && ok "slow-table: the committed table has no duplicate suite row" \
                  || fail "slow-table: duplicate row(s) in the committed table: $DUPES"

# ---------------------------------------------------------------------------------------
# Every frame line carries the suite's elapsed seconds, and the exit-code contract
# is untouched by it.
#
# THE SUB-SECOND ARM IS THE ONE THAT MATTERS. Most suites finish inside a second; an emitter
# that rounded those to 0 would let a log summed across ~60 suites understate the un-deferred
# set by half a minute. So a suite that takes no measurable time is charged ONE second, and that is
# asserted as a literal rather than as "some number".
#
# The failing suite is here for two reasons: its frame must carry the time AND still carry
# (rc=N), and the sweep must still red. An emitter that reformatted the FAIL frame past the
# reconciliation would be invisible to a green-only fixture.
# ---------------------------------------------------------------------------------------
R629="$BASE/ac629"; mkdir -p "$R629"
make_suite "$R629" "fast-selftest.sh" 0 'echo instant'
make_suite "$R629" "slow-selftest.sh" 0 'sleep 2' 'echo slept'
make_suite "$R629" "red-selftest.sh"  1 'echo broke'

run_runner "$R629" --jobs 3
[[ "$RC" -ne 0 ]] && ok "the exit-code contract is unchanged — a red suite still reds (rc=$RC)" \
                 || { fail "a failing suite exited 0 once elapsed was emitted"; sed 's/^/    | /' "$OUT"; }

FRAMES="$(grep -c '^::group::' "$OUT")"
TIMED="$(grep -cE '^::group::(pass|FAIL)  [0-9]+s  ' "$OUT")"
[[ "$FRAMES" -eq 3 && "$TIMED" -eq 3 ]] \
  && ok "all 3 frame lines carry an elapsed field" \
  || { fail "$TIMED of $FRAMES frame lines carried elapsed"; sed 's/^/    | /' "$OUT"; }

grep -qE '^::group::pass  1s  fast-selftest\.sh$' "$OUT" \
  && ok "a sub-second suite is charged one second, never zero" \
  || { fail "the instant suite was not charged exactly 1s"; sed 's/^/    | /' "$OUT"; }

SLOW_SECS="$(sed -n 's/^::group::pass  \([0-9][0-9]*\)s  slow-selftest\.sh$/\1/p' "$OUT" | head -1)"
[[ -n "$SLOW_SECS" && "$SLOW_SECS" -ge 2 ]] \
  && ok "a 2s suite reports at least its own sleep (${SLOW_SECS}s)" \
  || { fail "the 2s suite reported '${SLOW_SECS:-<nothing>}'"; sed 's/^/    | /' "$OUT"; }

grep -qE '^::group::FAIL  [0-9]+s  red-selftest\.sh \(rc=1\)$' "$OUT" \
  && ok "a FAIL frame carries the elapsed AND still names the exit code" \
  || { fail "the FAIL frame lost its rc or its elapsed"; sed 's/^/    | /' "$OUT"; }

# The property the contiguity walk above depends on: a pass frame's LAST whitespace-separated
# token is still the suite path. Appending the time instead of inserting it would have made that
# token `(1s)` and silently broken the leak detection while every case here stayed green.
sed -n 's/^::group::pass .*[[:space:]]//p' "$OUT" > "$BASE/ac629.tokens"
grep -qxF 'fast-selftest.sh' "$BASE/ac629.tokens" \
  && grep -qxF 'slow-selftest.sh' "$BASE/ac629.tokens" \
  && ok "the suite path is still the last token of a pass frame" \
  || { fail "elapsed displaced the suite path as the frame's last token"; sed 's/^/    | /' "$BASE/ac629.tokens"; }

# ---------------------------------------------------------------------------------------
# --shard — the n shards of a sweep are the unsharded sweep: every suite in exactly one shard,
# the exclusion applied before the split, a red suite still reds its own shard.
# ---------------------------------------------------------------------------------------
RSH="$BASE/shard"; mkdir -p "$RSH"
for s in a b c d e; do make_suite "$RSH" "$s-selftest.sh" 0 "echo $s"; done
make_suite "$RSH" "x-selftest.sh" 0 'echo excluded'
: > "$BASE/shard.all"
shard_ok=1
for i in 1 2 3; do
  run_runner "$RSH" --exclude x-selftest.sh --shard "$i/3"
  [[ "$RC" -eq 0 ]] || shard_ok=0
  sed -n 's/^::group::pass .*[[:space:]]//p' "$OUT" >> "$BASE/shard.all"
done
[[ "$shard_ok" -eq 1 ]] \
  && [[ "$(LC_ALL=C sort "$BASE/shard.all" | tr '\n' ' ')" == "a-selftest.sh b-selftest.sh c-selftest.sh d-selftest.sh e-selftest.sh " ]] \
  && ok "--shard: three shards run every non-excluded suite exactly once" \
  || { fail "--shard: shards did not partition the sweep (ok=$shard_ok)"; sed 's/^/    | /' "$BASE/shard.all"; }

make_suite "$RSH" "c-selftest.sh" 1 'echo charlie-broke'
run_runner "$RSH" --exclude x-selftest.sh --shard 3/3
[[ "$RC" -eq 1 ]] && grep -q 'c-selftest\.sh (rc=1)' "$OUT" \
  && ok "--shard: a red suite reds the shard that holds it" \
  || { fail "--shard: shard 3/3 with a red suite exited $RC"; sed 's/^/    | /' "$OUT"; }

for bad in 0/2 3/2 2 x/y; do
  run_runner "$RSH" --shard "$bad"
  [[ "$RC" -eq 2 ]] || fail "--shard $bad was accepted (rc=$RC)"
done
run_runner "$RSH" --exclude x-selftest.sh --shard 6/6
[[ "$RC" -eq 2 ]] && ok "--shard: a malformed or empty shard is a usage error" \
                 || { fail "--shard 6/6 over five suites exited $RC"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# The start order and the shard deal come from the seconds of the table. d has no row (1 second), and
# the other rows are a stale one and two malformed ones, which --full reads past.
# ---------------------------------------------------------------------------------------
ROR="$BASE/order"; mkdir -p "$ROR/tools"
for s in a b c d e f; do make_suite "$ROR" "$s-selftest.sh" 0 "echo $s >> '$BASE/order.started'"; done
{
  printf '# threshold-seconds\t9\n'
  printf 'a-selftest.sh\t30\t2026-12-24\nb-selftest.sh\t20\t2026-12-24\nc-selftest.sh\t19\t2026-12-24\nf-selftest.sh\t100\t2026-12-24\n'
  printf 'gone-selftest.sh\t500\t2026-12-24\ne-selftest.sh\tsoon\t2026-12-24\nd-selftest.sh\n'
} > "$ROR/tools/selftest-suite-timings.tsv"

: > "$BASE/order.started"
run_runner "$ROR" --full --jobs 1
[[ "$RC" -eq 0 && "$(tr -d '\n' < "$BASE/order.started")" == fabcde ]] \
  && ok "order: the longest suite starts first, and equal seconds start in alphabetical order" \
  || { fail "order: started '$(tr -d '\n' < "$BASE/order.started")', not fabcde (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
[[ "$(sed -n 's/^::group::pass .*[[:space:]]\(.\)-selftest\.sh$/\1/p' "$OUT" | tr -d '\n')" == abcdef ]] \
  && ok "order: the log stays alphabetical" \
  || { fail "order: the log is not alphabetical"; sed 's/^/    | /' "$OUT"; }

# f 100 -> 1; a 30, b 20, c 19, d 1, e 1 -> 2, whose 71 never reach the 100 of shard 1.
# Without f: a 30 -> 1, b 20 and c 19 -> 2, d and e -> 1.
deal_of() { # deal_of <i>/<n> [args...] -> the letters of the suites that ran, in $DEALT
  local shard="$1"; shift
  run_runner "$ROR" --full --shard "$shard" "$@"
  DEALT="$(sed -n 's/^::group::pass .*[[:space:]]\(.\)-selftest\.sh$/\1/p' "$OUT" | tr -d '\n')"
}
deal_of 1/2; d1="$DEALT:$RC"; deal_of 2/2; d2="$DEALT:$RC"
[[ "$d1" == f:0 && "$d2" == abcde:0 ]] \
  && ok "deal: a suite goes to the shard with the fewest seconds so far" || fail "deal: got '$d1' and '$d2', not f:0 and abcde:0"
deal_of 1/2 --exclude f-selftest.sh; d1="$DEALT:$RC"; deal_of 2/2 --exclude f-selftest.sh; d2="$DEALT:$RC"
[[ "$d1" == ade:0 && "$d2" == bc:0 ]] \
  && ok "deal: an excluded suite weighs on no shard" || fail "deal: got '$d1' and '$d2', not ade:0 and bc:0"

# A deal that lost a suite, through a sort that drops the last line of the numeric sort.
mkdir -p "$BASE/lossy"
# shellcheck disable=SC2016  # the stub expands it
printf '#!/bin/sh\ncase "$*" in *nr*) "%s" "$@" | sed "\\$d" ;; *) exec "%s" "$@" ;; esac\n' "$(command -v sort)" "$(command -v sort)" > "$BASE/lossy/sort"
chmod +x "$BASE/lossy/sort"
PATH="$BASE/lossy:$PATH" deal_of 1/2
[[ "$RC" -eq 2 ]] && grep -q 'deal does not hold each' "$OUT" && ! grep -q '^::group::' "$OUT" \
  && ok "deal: a deal that lost a suite is exit 2 before any suite runs" \
  || { fail "deal: a deal that lost a suite exited $RC"; sed 's/^/    | /' "$OUT"; }

printf 'a-selftest.sh\t30\t2026-12-24\n' > "$ROR/tools/selftest-suite-timings.tsv"
run_runner "$ROR" --full
[[ "$RC" -eq 0 ]] && ok "order: a table with no limit cannot red --full" \
                  || { fail "order: a table with no limit gave rc=$RC under --full"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# --check-timings. The suites take no real time: each one moves a clock that a `date` on the PATH reads.
# ---------------------------------------------------------------------------------------
RCT="$BASE/check-timings"; mkdir -p "$RCT/tools" "$BASE/clock"
echo 1000 > "$BASE/clock/now"
# shellcheck disable=SC2016  # the stub expands it
printf '#!/bin/sh\n[ "$1" = +%%s ] || exec /bin/date "$@"\ncat "%s"\n' "$BASE/clock/now" > "$BASE/clock/date"
chmod +x "$BASE/clock/date"
for s in under:8 at:9 below-twice:17 twice:18 rowed:40; do
  make_suite "$RCT" "${s%:*}-selftest.sh" 0 "echo \$(( \$(cat '$BASE/clock/now') + ${s#*:} )) > '$BASE/clock/now'"
done
printf '# threshold-seconds\t9\nrowed-selftest.sh\t40\t2026-12-24\n' > "$RCT/tools/selftest-suite-timings.tsv"
run_clocked() { PATH="$BASE/clock:$PATH" run_runner "$RCT" --jobs 1 "$@"; }
named() { # each named row as <suite>=<seconds>
  awk -F'\t' '/^\[run-selftests\] slow suite with no row/ && NF == 3 && $3 ~ /^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ { sub(/.* /, "", $1); printf "%s=%s ", $1, $2 }' "$OUT"
}

run_clocked --full --check-timings
[[ "$RC" -eq 1 && "$(named)" == "at-selftest.sh=9 below-twice-selftest.sh=17 twice-selftest.sh=18 " ]] \
  && ok "--check-timings: each suite at or over the limit with no row is named with its row, and twice the limit is exit 1" \
  || { fail "--check-timings: rc=$RC, named '$(named)'"; sed 's/^/    | /' "$OUT"; }
run_clocked --full --check-timings --exclude twice-selftest.sh
[[ "$RC" -eq 0 && "$(named)" == "at-selftest.sh=9 below-twice-selftest.sh=17 " ]] \
  && ok "--check-timings: below twice the limit a suite is only named" \
  || { fail "--check-timings: below twice the limit gave rc=$RC, named '$(named)'"; sed 's/^/    | /' "$OUT"; }
run_clocked --full
[[ "$RC" -eq 0 && -z "$(named)" ]] && ok "--check-timings: without the flag nothing is named" \
  || { fail "--check-timings: the check ran without its flag (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

run_clocked --check-timings
[[ "$RC" -eq 2 ]] && grep -q -- '--check-timings needs --full' "$OUT" \
  && ok "--check-timings: without --full it is a usage error" || { fail "--check-timings: accepted without --full (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
printf 'rowed-selftest.sh\t40\t2026-12-24\n' > "$RCT/tools/selftest-suite-timings.tsv"
run_clocked --full --check-timings; rc_nolimit="$RC"
rm "$RCT/tools/selftest-suite-timings.tsv"
run_clocked --full --check-timings
[[ "$rc_nolimit" -eq 2 && "$RC" -eq 2 ]] && grep -q 'threshold-seconds' "$OUT" \
  && ok "--check-timings: a table with no limit, or no table, is exit 2" \
  || { fail "--check-timings: no limit gave rc=$rc_nolimit, no table rc=$RC"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# Discovery in a git work tree: a gitignored in-tree worktree's copy of a suite is not run, an
# untracked unignored suite is, and a tracked suite deleted from disk is not dispatched.
# ---------------------------------------------------------------------------------------
RG="$BASE/gitroot"; mkdir -p "$RG"
git -C "$RG" init -q
echo '.claude/worktrees/' > "$RG/.gitignore"
make_suite "$RG" "tracked-selftest.sh" 0 'echo tracked-ok'
make_suite "$RG" "gone-selftest.sh" 0 'echo gone-ok'
git -C "$RG" add .gitignore tracked-selftest.sh gone-selftest.sh
git -C "$RG" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false \
  -c core.hooksPath=/dev/null commit -q -m fixture
rm "$RG/gone-selftest.sh"
make_suite "$RG" "sub/untracked-selftest.sh" 0 'echo untracked-ok'
make_suite "$RG" ".claude/worktrees/stale/tracked-selftest.sh" 1 'echo stale-copy-ran'
run_runner "$RG"
[[ "$RC" -eq 0 ]] \
  && grep -q '2 discovered, 0 excluded, 2 to run' "$OUT" \
  && grep -q 'tracked-ok' "$OUT" && grep -q 'untracked-ok' "$OUT" \
  && ! grep -q 'stale-copy-ran' "$OUT" && ! grep -q 'gone-selftest' "$OUT" \
  && ok "git root: ignored copies and deleted tracked suites are not discovered; untracked suites are" \
  || { fail "git root: discovery did not honor the work tree (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

# ---------------------------------------------------------------------------------------
# SELFTEST_BASH and SELFTEST_CHANGED_FROM, through this repo's own configured test command, so a
# config that loses either one reds here. The fixture's `main` is its first commit.
# ---------------------------------------------------------------------------------------
RCH="$BASE/changed"; mkdir -p "$RCH/tools"
fixture_commit() {
  git -C "$RCH" add -A
  git -C "$RCH" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false \
    -c core.hooksPath=/dev/null commit -q -m "$1"
}
git -C "$RCH" init -q
for s in install-topology committed edited same; do
  make_suite "$RCH" "tools/$s-selftest.sh" 0 "echo old-$s-ran"
  printf 'tools/%s-selftest.sh\t99\t2026-12-22\n' "$s"
done > "$BASE/changed.rows"
{ printf '# threshold-seconds\t9\n'; cat "$BASE/changed.rows"; printf 'tools/untracked-selftest.sh\t99\t2026-12-22\n'; } \
  > "$RCH/tools/selftest-suite-timings.tsv"
make_suite "$RCH" "fast-selftest.sh" 0 'echo fast-ran'
fixture_commit base
git -C "$RCH" update-ref refs/remotes/origin/main HEAD
make_suite "$RCH" "tools/install-topology-selftest.sh" 0 'echo new-install-topology-ran'
make_suite "$RCH" "tools/committed-selftest.sh" 0 'echo new-committed-ran'
fixture_commit change
make_suite "$RCH" "tools/edited-selftest.sh" 0 'echo new-edited-ran'
make_suite "$RCH" "tools/untracked-selftest.sh" 0 'echo new-untracked-ran'

CONFIGURED="$(jq -r '.commands["second-shift"].test' "$HERE/../.claude/second-shift.config.json")"
run_configured() {
  OUT="$BASE/out.configured.$RANDOM"
  ( cd "$HERE/.." && env -u TMPDIR -u SELFTEST_JOBS bash -c "$CONFIGURED --root '$RCH'" ) > "$OUT" 2>&1
  RC=$?
}

run_configured
[[ "$RC" -eq 0 ]] && grep -q '^\[run-selftests\] 6 discovered, 2 excluded, 4 to run' "$OUT" \
  && grep -q '^fast-ran' "$OUT" && grep -q '^new-committed-ran' "$OUT" \
  && grep -q '^new-edited-ran' "$OUT" && grep -q '^new-untracked-ran' "$OUT" \
  && ok "configured command: a slow suite that changed runs, committed or not" \
  || { fail "configured command: a changed slow suite did not run (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
! grep -q 'same-ran' "$OUT" && grep -q 'deferred: tools/same-selftest.sh' "$OUT" \
  && ok "configured command: a slow suite that did not change stays deferred" \
  || { fail "configured command: an unchanged slow suite was not deferred"; sed 's/^/    | /' "$OUT"; }
! grep -q 'install-topology-ran' "$OUT" && ! grep -q 'runs here: tools/install-topology' "$OUT" \
  && ok "configured command: --exclude wins over a change" \
  || { fail "configured command: the excluded suite ran or was announced"; sed 's/^/    | /' "$OUT"; }
grep -q '^\[run-selftests\] suites run under /bin/bash, bash [0-9]' "$OUT" \
  && ok "configured command: the version of the suites' bash is printed" \
  || { fail "configured command: no bash version line"; sed 's/^/    | /' "$OUT"; }

# shellcheck disable=SC2016  # the fixture suite expands it
make_suite "$RCH" "tools/edited-selftest.sh" 0 '[ "${BASH_VERSINFO[0]}" -ge 4 ] || exit 1'
if [[ "$(/bin/bash -c 'echo "${BASH_VERSINFO[0]}"')" -eq 3 ]]; then
  run_configured
  [[ "$RC" -eq 1 ]] && grep -q 'tools/edited-selftest\.sh (rc=1)' "$OUT" && grep -q '4 run, 1 failed' "$OUT" \
    && ok "configured command: a changed slow suite that fails under bash 3.2 only reds the sweep" \
    || { fail "configured command: a bash 3.2 failure did not red (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
else
  echo "  not run: the bash 3.2 case — /bin/bash is not 3.x here"
fi

# Any bash, through a stub that logs each start: the suite, a nested `bash` and an `env bash` script.
STUB="$BASE/stub/bash"; mkdir -p "$BASE/stub"
printf '#!/bin/sh\necho "$*" >> "%s"\nexec /bin/bash "$@"\n' "$BASE/stub.log" > "$STUB"; chmod +x "$STUB"
RB="$BASE/bashpath"; mkdir -p "$RB"
printf '#!/usr/bin/env bash\necho helper-ran\n' > "$RB/helper"; chmod +x "$RB/helper"
# shellcheck disable=SC2016  # the fixture suite expands it
make_suite "$RB" "one-selftest.sh" 0 'bash -c "echo nested-ran"' './helper' \
  'echo "seams: ${SELFTEST_BASH-unset} ${SELFTEST_CHANGED_FROM-unset}"'
git -C "$RB" init -q
git -C "$RB" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false \
  -c core.hooksPath=/dev/null commit -q --allow-empty -m fixture
SELFTEST_BASH="$STUB" SELFTEST_CHANGED_FROM=HEAD run_runner "$RB"
[[ "$RC" -eq 0 ]] && grep -qx 'one-selftest.sh' "$BASE/stub.log" \
  && grep -qx -- '-c echo nested-ran' "$BASE/stub.log" && grep -q 'helper$' "$BASE/stub.log" \
  && ok "SELFTEST_BASH: the suite, a nested bash and an env bash script all start it" \
  || { fail "SELFTEST_BASH: a bash call went past it (rc=$RC)"; sed 's/^/    | /' "$BASE/stub.log" "$OUT"; }
grep -qx 'seams: unset unset' "$OUT" \
  && ok "SELFTEST_BASH and SELFTEST_CHANGED_FROM do not reach a suite" \
  || { fail "a suite inherited SELFTEST_BASH or SELFTEST_CHANGED_FROM"; sed 's/^/    | /' "$OUT"; }

for bad in bash "$BASE/no-such-bash" "$BASE" "$(command -v cat)"; do
  SELFTEST_BASH="$bad" run_runner "$RB"
  [[ "$RC" -eq 2 ]] && grep -q 'SELFTEST_BASH' "$OUT" \
    && ok "SELFTEST_BASH=$(basename "$bad") is a usage error" \
    || { fail "SELFTEST_BASH=$bad was accepted (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
done
SELFTEST_CHANGED_FROM=no-such-ref run_runner "$RB"
[[ "$RC" -eq 2 ]] && grep -q "cannot compare .*'no-such-ref'" "$OUT" \
  && ok "SELFTEST_CHANGED_FROM: a ref that git cannot read is a usage error" \
  || { fail "SELFTEST_CHANGED_FROM: an unreadable ref was accepted (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
SELFTEST_CHANGED_FROM=no-such-ref run_runner "$RB" --full
[[ "$RC" -eq 0 ]] && ok "SELFTEST_CHANGED_FROM: --full leaves it unread" \
  || { fail "SELFTEST_CHANGED_FROM: --full read it (rc=$RC)"; sed 's/^/    | /' "$OUT"; }
rm "$RCH/tools/committed-selftest.sh"
SELFTEST_CHANGED_FROM=origin/main run_runner "$RCH"
[[ "$RC" -eq 2 ]] && grep -q "row 'tools/committed-selftest.sh' matches no discovered suite" "$OUT" \
  && ok "SELFTEST_CHANGED_FROM: the row of a deleted suite is still stale" \
  || { fail "SELFTEST_CHANGED_FROM: a deleted suite hid its stale row (rc=$RC)"; sed 's/^/    | /' "$OUT"; }

echo
if [[ "$FAILS" -eq 0 ]]; then
  echo "run-selftests-selftest: PASS"
  exit 0
fi
echo "run-selftests-selftest: FAIL ($FAILS)"
exit 1
