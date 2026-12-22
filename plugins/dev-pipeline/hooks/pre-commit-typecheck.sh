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

# When sourced (e.g. by pre-commit-typecheck-selftest.sh) expose needs_typecheck and
# stop before the gate body — which reads the hook event JSON from /dev/stdin and
# would otherwise block. Executed directly, BASH_SOURCE[0] == $0 and this is skipped.
if [ "${BASH_SOURCE[0]}" != "${0}" ]; then return 0 2>/dev/null; fi

HOOK_INPUT=$(cat)
CWD=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd')
cd "$CWD" || exit 1

# Claude Code runs the hook regardless of its matcher when it cannot split a Bash
# command into subcommands, so allow anything that does not invoke `git ... commit`.
CMD=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // ""')
printf '%s' "$CMD" | grep -Eq \
  '(^|[;&|]|&&|\|\|)[[:space:]]*git([[:space:]]+(-c[[:space:]]+[^[:space:]]+|-C[[:space:]]+[^[:space:]]+|--[^[:space:]]+))*[[:space:]]+commit([[:space:]]|$)' \
  || exit 0

# Static context: the typecheck command comes from the consumer repo's
# .claude/second-shift.config.json (override: SECOND_SHIFT_CONFIG), under the
# commands key the lane uses: the sole key, else the key equal to the main
# checkout's directory name. No repo, no config,
# no key, or a null typecheck command => nothing to gate — fail OPEN (the repo has
# not onboarded a typecheck lane; a plugin-shipped hook must not block commits in
# arbitrary repos).
ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
CFG="${SECOND_SHIFT_CONFIG:-$ROOT/.claude/second-shift.config.json}"
[ -f "$CFG" ] || exit 0
COMMON=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || exit 0
case "$COMMON" in /*) : ;; *) COMMON="$ROOT/$COMMON" ;; esac
REPO_SLUG=$(basename "$(cd "$COMMON/.." 2>/dev/null && pwd)")
HOST=$(jq -r --arg s "$REPO_SLUG" '
    (.commands // {} | keys) as $k
    | if ($k | length) == 1 then $k[0] elif ($k | index($s)) then $s else empty end' "$CFG" 2>/dev/null)
[ -n "$HOST" ] || exit 0
TYPECHECK_CMD=$(jq -r --arg h "$HOST" '.commands[$h].typecheck // empty' "$CFG" 2>/dev/null)
[ -n "$TYPECHECK_CMD" ] || exit 0

# Every change counts, not only the staged ones: the hook runs before the command, so
# `git add a.ts && git commit`, `commit -a` and `commit <paths>` have staged nothing yet.
# A failed read runs the type-check, because it does not mean "nothing changed".
if CHANGED=$(
  set -o pipefail
  git -C "$ROOT" --no-optional-locks status --porcelain -z --untracked-files=all --no-renames \
    | LC_ALL=C tr '\n\0' ' \n' | LC_ALL=C cut -b4-
); then
  needs_typecheck <<<"$CHANGED" || exit 0
fi

# Claude Code reads the deny only when stdout holds the JSON object and nothing else.
if ! bash -c "$TYPECHECK_CMD" >&2; then
  jq -n --arg cmd "$TYPECHECK_CMD" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: "type-check failed: `\($cmd)`. It checks the whole working tree, so the errors can be in files that this commit does not include. Run it to see the errors, and fix them before you commit."
    }
  }'
  exit 0
fi

exit 0
