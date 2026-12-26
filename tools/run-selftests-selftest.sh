#!/usr/bin/env bash
# run-selftests-selftest.sh — runs the real run-selftests.sh on fixture trees of throwaway suites.
# shellcheck disable=SC2319  # each check takes the result of the condition before it
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNNER="$HERE/run-selftests.sh"
BASE="$(mktemp -d "${TMPDIR:-/tmp}/run-selftests-selftest.XXXXXX")" || exit 2
trap 'rm -rf "$BASE"' EXIT
OUT="$BASE/out"; RC=0; FAILS=0

check() { # check <label> <0 when it holds>
  if [[ "$2" -eq 0 ]]; then echo "  pass:  $1"; return; fi
  echo "  FAIL:  $1 (the runner's exit was $RC)"; sed 's/^/    | /' "$OUT"
  FAILS=$((FAILS + 1))
}
run_runner() { # run_runner <root> [args...] -> $OUT, $RC ; TMPDIR is unset so that its default is used
  local root="$1"; shift
  env -u TMPDIR bash "$RUNNER" --root "$root" "$@" > "$OUT" 2>&1
  RC=$?
}
make_suite() { # make_suite <root> <path> <line>...
  local file="$1/$2"; shift 2
  mkdir -p "$(dirname "$file")"
  printf '%s\n' '#!/usr/bin/env bash' "$@" > "$file"
}
commit_all() { # commit_all <root>
  git -C "$1" add -A
  git -C "$1" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false \
    -c core.hooksPath=/dev/null commit -q --allow-empty -m fixture
}
ran() { sed -n 's/^::group::pass  //p' "$OUT" | tr '\n' ' '; }   # the green suites, in the order of the log
file_lines() { grep '^file' "$OUT"; }

echo "== run-selftests-selftest =="

# Each red suite is named, and the others still run. b crashes, c skips, d prints a result line for a.
R="$BASE/red"
make_suite "$R" a-selftest.sh 'echo alpha-ran' 'exit 3'
# shellcheck disable=SC2016  # the fixture suite expands it
make_suite "$R" b-selftest.sh 'echo bravo-ran' 'kill -SEGV $$'
make_suite "$R" c-selftest.sh 'exit 77'
make_suite "$R" sub/d-selftest.sh "printf 'file\\tpassed\\ta-selftest.sh\\n'"
run_runner "$R"
[[ "$RC" -eq 1 ]]; check "a red suite is exit 1" "$?"
printf '  %s\n' 'a-selftest.sh (rc=3)' 'b-selftest.sh (rc=139)' 'c-selftest.sh (rc=77)' > "$BASE/want"
sed '1,/FAILED suites:/d' "$OUT" | cmp -s - "$BASE/want"
check "each red suite is named with its code, a crash and a skip too, and no green one is" "$?"
printf 'file\t%s\t%s\n' failed a-selftest.sh failed b-selftest.sh failed c-selftest.sh passed sub/d-selftest.sh > "$BASE/want"
file_lines | tail -n 4 | cmp -s - "$BASE/want" && [[ "$(file_lines | wc -l)" -eq 5 ]] \
  && [[ "$(grep -n '^::endgroup::' "$OUT" | tail -n 1 | cut -d: -f1)" -lt "$(grep -n '^file' "$OUT" | sed -n 2p | cut -d: -f1)" ]]
check "one result line per suite comes after the last block, so a suite's own line does not count" "$?"

# A worker that is killed. One job, and the killed one first, so a stopped sweep would run no other suite.
K="$BASE/killed"
# shellcheck disable=SC2016  # the fixture suite expands it
make_suite "$K" a-selftest.sh 'kill -9 $PPID' 'sleep 1'
make_suite "$K" b-selftest.sh 'echo bravo-ran'
SELFTEST_JOBS=1 run_runner "$K"
[[ "$RC" -eq 1 ]] && grep -qxF '  a-selftest.sh (no verdict)' "$OUT"
check "a suite whose worker is killed is red and named as no verdict" "$?"
grep -qx bravo-ran "$OUT" && [[ "$(file_lines)" == $'file\tpassed\tb-selftest.sh' ]]
check "the other suites still run, and the killed one has no result line" "$?"

# a waits for a file that c writes, so the suites overlap and a ends last.
O="$BASE/order"
make_suite "$O" a-selftest.sh 'echo a-1' "for _ in \$(seq 100); do [ -f '$BASE/go' ] && break; sleep 0.1; done" "[ -f '$BASE/go' ] || exit 1" 'echo a-2'
make_suite "$O" b-selftest.sh 'echo b-1' 'sleep 0.2' 'echo b-2'
make_suite "$O" c-selftest.sh 'echo c-1' 'sleep 0.3' 'echo c-2' "touch '$BASE/go'"
SELFTEST_JOBS=4 run_runner "$O"
for s in a b c; do printf '%s\n' "::group::pass  $s-selftest.sh" "$s-1" "$s-2" '::endgroup::'; done > "$BASE/want"
[[ "$RC" -eq 0 ]] && sed -n '/^::group::/,/^::endgroup::/p' "$OUT" | cmp -s - "$BASE/want"
check "at four jobs the suites overlap, and the log has one whole block per suite in path order" "$?"

# The shards of a sweep hold each suite once, after the exclusions.
S="$BASE/shards"
for s in a b c d e x; do make_suite "$S" "$s-selftest.sh" "echo $s"; done
dealt=""
for i in 1 2 3; do run_runner "$S" --exclude b-selftest.sh --shard "$i/3"; dealt="$dealt$(ran)| "; done
[[ "$dealt" == "a-selftest.sh e-selftest.sh | c-selftest.sh x-selftest.sh | d-selftest.sh | " ]]
check "the shards take every n-th suite: $dealt" "$?"

run_runner "$S" --exclude ./b-selftest.sh --exclude gone-selftest.sh
[[ "$RC" -eq 0 && "$(ran)" == "a-selftest.sh c-selftest.sh d-selftest.sh e-selftest.sh x-selftest.sh " ]]
check "--exclude leaves out its suite, and one that names no suite changes nothing" "$?"

# The slow list, through this repo's configured test command, so a config that loses a variable reds here.
C="$BASE/slow"; mkdir -p "$C/tools"
printf '%s\n' '# a comment' '' tools/committed-selftest.sh tools/edited-selftest.sh tools/new-selftest.sh \
  tools/same-selftest.sh tools/gone-selftest.sh > "$C/tools/slow-suites.txt"
git -C "$C" init -q
for s in committed edited same; do make_suite "$C" "tools/$s-selftest.sh" "echo old-$s"; done
make_suite "$C" fast-selftest.sh 'echo fast'
commit_all "$C"
git -C "$C" update-ref refs/remotes/origin/main HEAD
run_runner "$C"
[[ "$RC" -eq 0 && "$(ran)" == "fast-selftest.sh " && "$(grep -c 'left to CI: tools/' "$OUT")" -eq 3 ]]
check "without --full the slow suites are left out and named, and a line that names no suite changes nothing" "$?"
run_runner "$C" --full
[[ "$RC" -eq 0 && "$(ran)" == "fast-selftest.sh tools/committed-selftest.sh tools/edited-selftest.sh tools/same-selftest.sh " ]] \
  && ! grep -q 'left to CI' "$OUT"
check "--full runs the slow suites" "$?"

make_suite "$C" tools/committed-selftest.sh 'echo new-committed'
commit_all "$C"
make_suite "$C" tools/edited-selftest.sh 'echo new-edited'
make_suite "$C" tools/new-selftest.sh 'echo new-untracked'
CONFIGURED="$(jq -r '.commands["second-shift"].test' "$HERE/../.claude/second-shift.config.json")"
run_configured() { # run_configured [more arguments]
  (cd "$HERE/.." && env -u TMPDIR bash -c "$CONFIGURED --root '$C' ${1:-}") > "$OUT" 2>&1
  RC=$?
}
run_configured
[[ "$RC" -eq 0 && "$(ran)" == "fast-selftest.sh tools/committed-selftest.sh tools/edited-selftest.sh tools/new-selftest.sh " ]] \
  && grep -q 'left to CI: tools/same-selftest.sh' "$OUT"
check "the configured command runs a slow suite that changed, committed or not, and leaves the others to CI" "$?"
run_configured '--exclude tools/edited-selftest.sh'
[[ "$RC" -eq 0 && "$(ran)" == "fast-selftest.sh tools/committed-selftest.sh tools/new-selftest.sh " ]]
check "--exclude wins over a change" "$?"
if [[ "$(/bin/bash -c 'echo "${BASH_VERSINFO[0]}"')" -eq 3 ]]; then
  # shellcheck disable=SC2016  # the fixture suite expands it
  make_suite "$C" tools/edited-selftest.sh '[ "${BASH_VERSINFO[0]}" -ge 4 ]'
  run_configured
  [[ "$RC" -eq 1 ]] && grep -qxF '  tools/edited-selftest.sh (rc=1)' "$OUT"
  check "the configured command runs the suites under bash 3.2 on a Mac" "$?"
else
  echo "  not run: the bash 3.2 case, because /bin/bash is not 3.x here"
fi

# In a work tree an ignored copy of a suite is not run, and neither is a tracked suite that is gone.
G="$BASE/git"; mkdir -p "$G"
git -C "$G" init -q
echo 'worktrees/' > "$G/.gitignore"
make_suite "$G" tracked-selftest.sh 'echo tracked'
make_suite "$G" gone-selftest.sh 'echo gone'
commit_all "$G"
rm "$G/gone-selftest.sh"
make_suite "$G" sub/untracked-selftest.sh 'echo untracked'
make_suite "$G" worktrees/other/tracked-selftest.sh 'exit 1'
run_runner "$G"
[[ "$RC" -eq 0 && "$(ran)" == "sub/untracked-selftest.sh tracked-selftest.sh " ]]
check "a work tree gives its tracked and its new suites, and no ignored copy" "$?"

# SELFTEST_BASH through a stub that logs each start.
B="$BASE/bash"; STUB="$BASE/stub/bash"; mkdir -p "$BASE/stub" "$B"
printf '#!/bin/sh\necho "$*" >> "%s"\nexec /bin/bash "$@"\n' "$BASE/stub.log" > "$STUB"; chmod +x "$STUB"
printf '#!/usr/bin/env bash\n' > "$B/helper"; chmod +x "$B/helper"
# shellcheck disable=SC2016  # the fixture suite expands it
make_suite "$B" one-selftest.sh 'bash -c "echo nested"' ./helper 'echo "vars: ${SELFTEST_BASH-unset} ${SELFTEST_CHANGED_FROM-unset}"'
git -C "$B" init -q
commit_all "$B"
SELFTEST_BASH="$STUB" SELFTEST_CHANGED_FROM=HEAD run_runner "$B"
[[ "$RC" -eq 0 ]] && grep -qx one-selftest.sh "$BASE/stub.log" && grep -qx -- '-c echo nested' "$BASE/stub.log" \
  && grep -q 'helper$' "$BASE/stub.log"
check "SELFTEST_BASH runs the suite, a nested bash and an env bash script" "$?"
grep -qx 'vars: unset unset' "$OUT"; check "no suite inherits SELFTEST_BASH or SELFTEST_CHANGED_FROM" "$?"

# Each usage error, and a sweep with no suite, is exit 2 and runs nothing.
expect_usage() { # expect_usage <label> <root> [args...]
  local label="$1"; shift
  run_runner "$@"
  [[ "$RC" -eq 2 ]] && ! grep -q '^::group::' "$OUT"
  check "exit 2: $label" "$?"
}
mkdir "$BASE/empty"
expect_usage "an unknown argument" "$S" --bogus
expect_usage "an argument without its value" "$S" --exclude
for bad in 0/2 3/2 2 x/y 1/0; do expect_usage "--shard $bad" "$S" --shard "$bad"; done
expect_usage "a shard with no suite" "$S" --shard 7/7
expect_usage "a tree with no suite" "$BASE/empty"
expect_usage "a sweep that leaves out every suite" "$K" --exclude a-selftest.sh --exclude b-selftest.sh
expect_usage "a root that is no directory" "$BASE/no-such-root"
SELFTEST_JOBS=0 expect_usage "SELFTEST_JOBS=0" "$S"
for bad in bash "$BASE/no-such-bash" "$BASE" "$(command -v cat)"; do
  SELFTEST_BASH="$bad" expect_usage "SELFTEST_BASH=$(basename "$bad")" "$B"
done
SELFTEST_CHANGED_FROM=no-such-ref expect_usage "a SELFTEST_CHANGED_FROM that git cannot read" "$B"

echo
if [[ "$FAILS" -eq 0 ]]; then echo "run-selftests-selftest: PASS"; exit 0; fi
echo "run-selftests-selftest: FAIL ($FAILS)"
exit 1
