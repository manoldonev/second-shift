#!/bin/bash

# needs_typecheck: read newline-delimited changed paths on stdin; return 0 (gate —
# run type-check) when a type-check is warranted, 1 (skip) otherwise.
#
# The type-check gates only trees with changed JS/TS-relevant files (sources, json
# config, lockfile). Skip when there is no JS/TS surface at all (docs/shell-only —
# also saves ~30s on every docs commit), OR when every JS/TS-relevant changed path
# is an inert .claude/**/*.{mjs,cjs} Workflow script. Those scripts live outside the
# yarn workspace tree and are referenced by no tsconfig/eslint/jest config, so
# type-check gives them zero coverage — gating on them is pure wasted node_modules
# install + run.
# A .mjs/.cjs OUTSIDE .claude/ (e.g. apps/web/next.config.mjs) is not inert and
# still gates.
needs_typecheck() {
  local relevant
  relevant=$(grep -E '(\.(ts|tsx|js|jsx|mjs|cjs|json)$|^yarn\.lock$)')
  [ -z "$relevant" ] && return 1
  # Gate iff at least one JS/TS-relevant path is NOT an inert .claude script.
  grep -qvE '^\.claude/.*\.(mjs|cjs)$' <<<"$relevant"
}

# java_changed: newline-delimited changed paths on stdin; 0 when one is a JVM source or build file.
java_changed() {
  grep -qE '(\.(java|kt|kts|groovy|gradle|versions\.toml)$|(^|/)(pom\.xml|gradle\.properties)$)'
}

# LOCKSTEP-BEGIN jvm-call-pattern
JVM_CALL_RE="(^|[[:space:]/\"'\`(;&|])(mvnw?|gradlew?)([[:space:]\"'\`);&|]|\$)"
# LOCKSTEP-END jvm-call-pattern
calls_jvm() { grep -qE "$JVM_CALL_RE" <<<"$1"; }
# What gradlew, mvn, mvnw and macOS's /usr/bin/java print when they find no Java. A launcher
# can find a Java that this hook's own environment does not show, so only its output tells.
JAVA_MISSING_RE='JAVA_HOME (environment variable )?is (not defined correctly|set to an invalid directory|not set and no )|nor is JAVA_HOME set|Unable to locate a Java Runtime'
# What Gradle and Maven print when they ran and the build failed.
JVM_BUILD_FAILED_RE='^(FAILURE: Build |BUILD FAILED|\[ERROR\])'

# When sourced (e.g. by pre-commit-typecheck-selftest.sh) expose needs_typecheck and
# stop before the gate body — which reads the hook event JSON from /dev/stdin and
# would otherwise block. Executed directly, BASH_SOURCE[0] == $0 and this is skipped.
if [ "${BASH_SOURCE[0]}" != "${0}" ]; then return 0 2>/dev/null; fi

# Most allowed commits print nothing, so a wrong path looks like a correct one. For a test
# or a debug session, PRE_COMMIT_TYPECHECK_LOG names a file that gets the reason. Use an
# absolute path outside the repo: the hook changes directory, and an untracked .json file
# in the repo is itself a change that needs a type-check.
note() {
  [ -n "${PRE_COMMIT_TYPECHECK_LOG:-}" ] || return 0
  { printf '%s\n' "$1" >> "$PRE_COMMIT_TYPECHECK_LOG"; } 2>/dev/null
}
skip() { note "$1"; exit 0; }

HOOK_INPUT=$(cat)
CWD=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd')
cd "$CWD" || { note cwd-missing; exit 1; }

# Claude Code runs the hook regardless of its matcher when it cannot split a Bash
# command into subcommands, so allow anything that does not invoke `git ... commit`.
CMD=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // ""')
READ_RC=$?
printf '%s' "$CMD" | grep -Eq \
  '(^|[;&|]|&&|\|\|)[[:space:]]*git([[:space:]]+(-c[[:space:]]+[^[:space:]]+|-C[[:space:]]+[^[:space:]]+|--[^[:space:]]+))*[[:space:]]+commit([[:space:]]|$)' \
  || { [ "$READ_RC" -eq 0 ] || skip input-unreadable; skip not-a-commit; }

# The gate judges the checkout that holds the hook's cwd, a linked worktree included. A
# commit into another directory (`cd <dir> && git commit`) is not judged there: the
# command text is not parsed for one.
#
# Static context: the typecheck command comes from the first config that exists of
# SECOND_SHIFT_CONFIG, the checkout's own .claude/second-shift.config.json and the main
# checkout's (a gitignored config is never in a linked worktree), under the
# commands key the lane uses: the sole key, else the key equal to the main
# checkout's directory name. No repo, no config,
# no key, or a null typecheck command => nothing to gate — fail OPEN (the repo has
# not onboarded a typecheck lane; a plugin-shipped hook must not block commits in
# arbitrary repos).
ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || skip no-repo
COMMON=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || skip no-repo
case "$COMMON" in /*) : ;; *) COMMON="$ROOT/$COMMON" ;; esac
MAIN_ROOT=$(cd "$COMMON/.." 2>/dev/null && pwd)
CFG=""
for cand in "${SECOND_SHIFT_CONFIG:-}" "$ROOT/.claude/second-shift.config.json" \
  "${MAIN_ROOT:+$MAIN_ROOT/.claude/second-shift.config.json}"; do
  if [ -n "$cand" ] && [ -f "$cand" ]; then CFG="$cand"; break; fi
done
[ -n "$CFG" ] || skip no-config
REPO_SLUG=$(basename "$MAIN_ROOT")
HOST=$(jq -r --arg s "$REPO_SLUG" '
    (.commands // {} | keys) as $k
    | if ($k | length) == 1 then $k[0] elif ($k | index($s)) then $s else empty end' "$CFG" 2>/dev/null)
READ_RC=$?
[ -n "$HOST" ] || { [ "$READ_RC" -eq 0 ] || skip config-unreadable; skip no-commands-key; }
TYPECHECK_CMD=$(jq -r --arg h "$HOST" '.commands[$h].typecheck // empty' "$CFG" 2>/dev/null)
READ_RC=$?
[ -n "$TYPECHECK_CMD" ] || { [ "$READ_RC" -eq 0 ] || skip config-unreadable; skip no-typecheck-command; }

# Every change counts, not only the staged ones: the hook runs before the command, so
# `git add a.ts && git commit`, `commit -a` and `commit <paths>` have staged nothing yet.
# A failed read runs the type-check, because it does not mean "nothing changed".
if CHANGED=$(
  set -o pipefail
  git -C "$ROOT" --no-optional-locks status --porcelain -z --untracked-files=all --no-renames \
    | LC_ALL=C tr '\n\0' ' \n' | LC_ALL=C cut -b4-
); then
  needs_typecheck <<<"$CHANGED" \
    || { calls_jvm "$TYPECHECK_CMD" && java_changed <<<"$CHANGED"; } \
    || skip no-relevant-change
fi

# Run in $ROOT: a tracked package.json declares dependencies and no install is there.
dependencies_missing() {
  local pkg declared=1
  [ ! -e .pnp.cjs ] || return 1
  while IFS= read -r -d '' pkg; do
    [ ! -d "./${pkg%package.json}node_modules" ] || return 1
    if [ "$declared" -ne 0 ] && jq -e \
      '[.dependencies, .devDependencies, .optionalDependencies] | any((. // {}) != {})' \
      "./$pkg" >/dev/null 2>&1; then
      declared=0
    fi
  done < <(git ls-files -z -- ':(glob)**/package.json')
  return "$declared"
}

cd "$ROOT" || skip root-missing
# Claude Code reads the hook's JSON only when stdout holds the object and nothing else.
OUT=$(bash -c "$TYPECHECK_CMD" 2>&1)
RC=$?
printf '%s\n' "$OUT" >&2
[ "$RC" -ne 0 ] || skip passed

# npx and yarn 4 exit 1 for a missing tool, as for a type error, so the exit code alone
# does not tell the two apart. The Maven and Gradle wrappers exit 1 for a missing Java.
could_not_run() {
  if [ "$RC" -eq 126 ] || [ "$RC" -eq 127 ]; then return 0; fi
  if calls_jvm "$TYPECHECK_CMD"; then
    ! grep -qE "$JVM_BUILD_FAILED_RE" <<<"$OUT" || return 1
    ! grep -qE "$JAVA_MISSING_RE" <<<"$OUT" || return 0
  fi
  dependencies_missing
}
if could_not_run; then
  jq -n --arg cmd "$TYPECHECK_CMD" --arg dir "$ROOT" '{
    systemMessage: "The type-check did not run: `\($cmd)` in \($dir). The tool or the dependencies are not installed there. This commit is not type-checked."
  }'
  note could-not-run
  exit 0
fi

jq -n --arg cmd "$TYPECHECK_CMD" --arg dir "$ROOT" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: "type-check failed: `\($cmd)` in \($dir). It checks the whole working tree, so the errors can be in files that this commit does not include. If the dependencies are missing there, install them first. Run it there to see the errors, and fix them before you commit."
  }
}'
exit 0
