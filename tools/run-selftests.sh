#!/usr/bin/env bash
# run-selftests.sh — runs every `*-selftest.sh` of the tree, several at a time, and prints each log whole.
# The `*-selftest.mjs` files have their own runner, workflows-mjs-selftest.sh, which this one finds.
#
# USAGE
#   run-selftests.sh [--full] [--exclude <path>]... [--shard <i>/<n>] [--root <dir>]
#
#   --full      also run the suites that tools/slow-suites.txt leaves to CI.
#   --exclude   leave out this suite. A path that names no suite changes nothing.
#   --shard     run every n-th suite of the path order, from the i-th.
#   --root      the tree to run; the default is this repo.
#
# ENVIRONMENT (variables, because an older runner on another branch ignores a variable and rejects a flag;
# no suite inherits the last two)
#   SELFTEST_JOBS          how many suites run at a time, default 4.
#   SELFTEST_BASH          absolute path of the bash that runs each suite, and each `bash` a suite calls.
#   SELFTEST_CHANGED_FROM  a git ref. A slow suite that changed since the merge base with it runs too.
#
# OUTPUT: one ::group:: block per suite in path order, then `file<TAB>passed|failed<TAB><path>` for each suite
# with a verdict (run.sh reads these), then the failed suites.
# EXIT: 1 when a suite fails or gives no verdict, 2 for a usage error or when there is no suite to run.
set -uo pipefail

die() { echo "[run-selftests] $1" >&2; exit 2; }

ROOT="$(dirname "${BASH_SOURCE[0]}")/.."
JOBS="${SELFTEST_JOBS:-4}"
FULL=0; EXCLUDES=""; SHARD_I=1; SHARD_N=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    --full) FULL=1; shift; continue ;;
    --exclude | --shard | --root) [[ $# -ge 2 ]] || die "$1 needs a value" ;;
    *) die "unknown argument: $1" ;;
  esac
  case "$1" in
    --exclude) EXCLUDES="$EXCLUDES${2#./}"$'\n' ;;
    --root) ROOT="$2" ;;
    --shard)
      [[ "$2" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || die "--shard must be <i>/<n>, got: $2"
      SHARD_I="${BASH_REMATCH[1]}"; SHARD_N="${BASH_REMATCH[2]}"
      [[ "$SHARD_I" -le "$SHARD_N" ]] || die "--shard needs i <= n, got: $2" ;;
  esac
  shift 2
done
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || die "SELFTEST_JOBS must be a positive integer, got: $JOBS"
ROOT="$(cd "$ROOT" 2>/dev/null && pwd)" || die "--root is not a directory"

BASE="$(mktemp -d "${TMPDIR:-/tmp}/run-selftests.XXXXXX")" && BASE="$(cd "$BASE" && pwd)" || die "mktemp failed"
trap 'rm -rf "$BASE"' EXIT

if [[ -n "${SELFTEST_BASH:-}" ]]; then
  [[ "$SELFTEST_BASH" == /* && -f "$SELFTEST_BASH" && -x "$SELFTEST_BASH" ]] \
    || die "SELFTEST_BASH must be an absolute path to a bash, got: $SELFTEST_BASH"
  # shellcheck disable=SC2016  # expanded by the bash that is asked
  version="$("$SELFTEST_BASH" -c 'echo "${BASH_VERSION:-}"' 2>/dev/null)"
  [[ -n "$version" ]] || die "SELFTEST_BASH is not a bash: $SELFTEST_BASH"
  mkdir "$BASE/bin" && ln -s "$SELFTEST_BASH" "$BASE/bin/bash" || die "cannot link $SELFTEST_BASH"
  export PATH="$BASE/bin:$PATH"
  echo "[run-selftests] suites run under $SELFTEST_BASH, bash $version"
fi

# In a work tree git names the suites: a gitignored worktree inside it holds copies from other branches.
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  (cd "$ROOT" && git ls-files -z -co --exclude-standard -- '*-selftest.sh' \
    | while IFS= read -r -d '' suite; do [[ -f "$suite" ]] && printf '%s\n' "$suite"; done)
else
  (cd "$ROOT" && find . -name '*-selftest.sh' -type f | sed 's|^\./||')
fi | LC_ALL=C sort -u > "$BASE/all"

: > "$BASE/changed"
if [[ "$FULL" -eq 0 && -n "${SELFTEST_CHANGED_FROM:-}" ]]; then
  { from="$(git -C "$ROOT" merge-base "$SELFTEST_CHANGED_FROM" HEAD)" \
    && git -C "$ROOT" -c core.quotePath=false diff --relative --no-renames --name-only "$from" -- '*-selftest.sh' \
    && git -C "$ROOT" -c core.quotePath=false ls-files -o --exclude-standard -- '*-selftest.sh'
  } > "$BASE/changed" 2>/dev/null || die "SELFTEST_CHANGED_FROM: git cannot compare $ROOT with '$SELFTEST_CHANGED_FROM'"
fi

printf '%s' "$EXCLUDES" > "$BASE/left-out"
if [[ "$FULL" -eq 0 && -f "$ROOT/tools/slow-suites.txt" ]]; then
  while read -r suite || [[ -n "$suite" ]]; do
    grep -qxF -- "$suite" "$BASE/all" && ! grep -qxF -- "$suite" "$BASE/left-out" || continue
    if grep -qxF -- "$suite" "$BASE/changed"; then
      echo "[run-selftests] slow, but changed since $SELFTEST_CHANGED_FROM, so it runs here: $suite"
    else
      echo "[run-selftests] slow, left to CI: $suite"
      echo "$suite" >> "$BASE/left-out"
    fi
  done < "$ROOT/tools/slow-suites.txt"
fi

awk -v i="$SHARD_I" -v n="$SHARD_N" '
  skip { out[$0]; next }
  !($0 in out) && k++ % n == i - 1
' skip=1 "$BASE/left-out" skip=0 "$BASE/all" > "$BASE/suites"
[[ -s "$BASE/suites" ]] || die "no suite to run under $ROOT"

# The suite runs in a subshell of the worker: xargs starts no more suites once a worker dies of a signal.
# shellcheck disable=SC2016  # expanded by the worker
awk '{ print NR }' "$BASE/suites" | xargs -P "$JOBS" -n1 bash -c '
  (
    suite="$(sed -n "$3p" "$1/suites")"
    cd "$2" || exit
    env -u SELFTEST_BASH -u SELFTEST_CHANGED_FROM bash "$suite" > "$1/$3.log" 2>&1
    echo "$?" > "$1/$3.rc"
  )
  exit 0
' worker "$BASE" "$ROOT"

ran=0; failed=""; results=""
while IFS= read -r suite; do
  ran=$((ran + 1))
  rc="$(cat "$BASE/$ran.rc" 2>/dev/null)"
  if [[ "$rc" == 0 ]]; then
    echo "::group::pass  $suite"
    results="${results}file"$'\t'"passed"$'\t'"$suite"$'\n'
  else
    why="${rc:+rc=$rc}"; why="${why:-no verdict}"
    echo "::group::FAIL  $suite ($why)"
    failed="$failed  $suite ($why)"$'\n'
    [[ -z "$rc" ]] || results="${results}file"$'\t'"failed"$'\t'"$suite"$'\n'
  fi
  cat "$BASE/$ran.log" 2>/dev/null
  echo "::endgroup::"
done < "$BASE/suites"

# After the replay, because the last line for a path counts and a suite can print such a line itself.
printf '%s' "$results"
if [[ -n "$failed" ]]; then
  printf '[run-selftests] %s run, FAILED suites:\n%s' "$ran" "$failed" >&2
  exit 1
fi
echo "[run-selftests] $ran run, 0 failed"
