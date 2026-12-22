#!/usr/bin/env bash
#
# Self-test for the pre-commit type-check hook (hooks/pre-commit-typecheck.sh): its
# inert carve-out, and the commands-key resolution the executed gate body does.
#
# A self-test in the style of claim-selftest.sh:
# pure-local, no Claude CLI, no network, no yarn. It SOURCES the hook to obtain its
# `needs_typecheck` predicate (the hook's sourcing guard returns before the gate
# body, so no /dev/stdin read or `yarn type-check` runs) and drives it with
# synthetic staged-path lists, asserting gate (rc 0) vs skip (rc 1) for each.
#
# WHY this exists (#228): the hook gated every staged .mjs/.cjs unconditionally,
# but .claude/**/*.{mjs,cjs} Workflow scripts have zero tsconfig/eslint/jest
# coverage. The hook carves them out. This test locks the predicate AND that the
# hook's .claude carve-out is exactly .claude/**/*.(mjs|cjs).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The hook now lives in the plugin's hooks/ dir (out of the skill tree). Locate it
# script-relative; PRE_COMMIT_TYPECHECK overrides. The selftest only SOURCES it for
# needs_typecheck (the sourcing guard returns before the config-aware gate body).
HOOK="${PRE_COMMIT_TYPECHECK:-$SCRIPT_DIR/../hooks/pre-commit-typecheck.sh}"

PASS=0
FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  OK   $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }

# ---------------------------------------------------------------------------
# Load the predicate. Sourcing trips the hook's `BASH_SOURCE[0] != $0` guard, so
# only `needs_typecheck` is defined — the gate body (jq /dev/stdin read, cd, yarn)
# never runs.
# ---------------------------------------------------------------------------
# shellcheck source=/dev/null
. "$HOOK"
if ! declare -f needs_typecheck >/dev/null 2>&1; then
  echo "[self-test] FATAL: sourcing the hook did not define needs_typecheck — the sourcing guard or the function is broken." >&2
  exit 1
fi

# check <desc> <expected-rc> <newline-delimited-staged-paths>
#   expected-rc: 0 = gate (run type-check), 1 = skip
check() {
  local desc="$1" exp="$2" input="$3" rc
  printf '%s' "$input" | needs_typecheck
  rc=$?
  if [ "$rc" -eq "$exp" ]; then
    ok "$desc (rc=$rc)"
  else
    bad "$desc: expected rc=$exp, got rc=$rc"
  fi
}

echo "[self-test] predicate cases (rc 0 = gate, rc 1 = skip)"

# --- SKIP: no JS/TS surface, or every JS/TS-relevant path is inert .claude script ---
check "empty diff -> skip"                       1 ""
check "docs + shell only -> skip"                1 $'README.md\nscripts/run.sh'
check "inert .claude .mjs only -> skip"          1 $'.claude/workflows/code-review.mjs'
check "inert .claude .cjs only -> skip"          1 $'.claude/workflows/foo.cjs'
check "inert .mjs + docs + shell -> skip"        1 $'.claude/skills/x/workflows/y.mjs\nREADME.md\nrun.sh'
check "two inert .claude scripts -> skip"        1 $'.claude/a/b.mjs\n.claude/c/d.cjs'

# --- GATE: any real source, lockfile, or a .mjs/.cjs OUTSIDE .claude ---
check "apps/api .ts present -> gate"             0 $'apps/api/src/foo.service.ts'
check "apps/web .tsx present -> gate"            0 $'apps/web/components/Foo.tsx'
check "plain .js present -> gate"                0 $'scripts/build.js'
check "package.json present -> gate"             0 $'package.json'
check ".json under .claude present -> gate"      0 $'.claude/settings.json'
check "yarn.lock present -> gate"                0 $'yarn.lock'
check ".mjs OUTSIDE .claude -> gate"             0 $'apps/web/next.config.mjs'
check ".cjs OUTSIDE .claude -> gate"             0 $'tools/jest.config.cjs'

# --- MIXED: inert .claude script + a real source in the same commit -> gate ---
check "inert .mjs + real .ts -> gate"            0 $'.claude/x/workflows/y.mjs\napps/api/src/foo.ts'
check "inert .cjs + package.json -> gate"        0 $'.claude/x/workflows/y.cjs\npackage.json'

# --- Gate body: the commands key is resolved from the MAIN checkout's directory name,
#     whatever the hook's cwd. Two keys, so only the directory-name rule can pick one.
echo "[self-test] commands-key resolution (hook executed, two-key config)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
MAIN="$TMP/myapp"
mkdir -p "$MAIN/sub" "$MAIN/.claude"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
printf '%s' '{"commands":{"myapp":{"typecheck":"echo TYPECHECK-RAN; exit 1"},"other":{}}}' > "$MAIN/.claude/second-shift.config.json"
: > "$MAIN/sub/a.ts"; git -C "$MAIN" add sub/a.ts
git -C "$MAIN" worktree add -q "$TMP/wt" -b wt 2>/dev/null
mkdir -p "$TMP/wt/.claude" "$TMP/wt/sub"
cp "$MAIN/.claude/second-shift.config.json" "$TMP/wt/.claude/"
: > "$TMP/wt/sub/a.ts"; git -C "$TMP/wt" add sub/a.ts
hook_out() { jq -n --arg c "$1" --arg cmd "$2" '{cwd:$c, tool_input:{command:$cmd}}' | env -u SECOND_SHIFT_CONFIG bash "$HOOK" 2>/dev/null; }
# Claude Code honors a deny only when stdout is one JSON object and nothing else, so
# parse all of it: a search for the deny text passes on output that has no effect.
is_deny() { jq -es 'length == 1 and .[0].hookSpecificOutput.permissionDecision == "deny"' >/dev/null 2>&1; }
run_hook() { hook_out "$2" "git commit -m x" | is_deny && ok "$1 -> deny" || bad "$1: typecheck did not run or did not deny"; }
run_hook "main checkout root cwd"      "$MAIN"
run_hook "main checkout subdirectory"  "$MAIN/sub"
run_hook "linked worktree subdirectory" "$TMP/wt/sub"

echo "[self-test] command self-gate (staged .ts, failing typecheck)"
allow_hook() {
  local out
  out=$(hook_out "$MAIN" "$2")
  if [ -z "$out" ]; then ok "$1 -> allowed, no typecheck"; else bad "$1: hook ran the typecheck or denied: $out"; fi
}
allow_hook "non-commit heredoc command" $'cat > notes.txt <<\'EOF\'\ncommit later\nEOF'
allow_hook "git subcommand other than commit" "git -C $MAIN rev-parse HEAD"
deny_cmd() { hook_out "$MAIN" "$2" | is_deny && ok "$1 -> deny" || bad "$1: typecheck did not run or did not deny"; }
deny_cmd "git -c k=v commit after a cd" "cd $MAIN && git -c user.name=t commit -m x"

echo "[self-test] changes in the working tree (typecheck prints a line and fails)"
TYPECHECK='echo a.ts: error; exit 1'
# The config is committed: as an untracked .json it would trigger the typecheck itself.
new_repo() {
  REPO="$TMP/$1"
  mkdir -p "$REPO/.claude" "$REPO/sub"
  git -C "$REPO" init -q
  jq -n --arg t "$TYPECHECK" '{commands:{app:{typecheck:$t}}}' > "$REPO/.claude/second-shift.config.json"
  echo 'ignored/' > "$REPO/.gitignore"
  echo 'export {}' > "$REPO/a.ts"
  echo docs > "$REPO/README.md"
  echo docs > "$REPO/sub/notes.md"
  git -C "$REPO" add -A
  git -C "$REPO" -c user.email=t@t -c user.name=t commit -q -m init
}
tree_allowed() {
  local out rc
  out=$(hook_out "$2" "git commit -m x"); rc=$?
  if [ "$rc" -eq 0 ] && [ -z "$out" ]; then ok "$1 -> allowed, empty stdout"; else bad "$1: rc=$rc, stdout: $out"; fi
}

new_repo unstaged
echo 'broken' >> "$REPO/a.ts"
for cmd in "git add a.ts && git commit -m x" "git commit -am x" "git commit a.ts -m x"; do
  out=$(hook_out "$REPO" "$cmd")
  if is_deny <<<"$out"; then ok "unstaged a.ts, $cmd -> deny"; else bad "unstaged a.ts, $cmd: no deny in: $out"; fi
  if jq -e --arg t "$TYPECHECK" '.hookSpecificOutput.permissionDecisionReason
      | contains($t) and contains("whole working tree")' <<<"$out" >/dev/null 2>&1; then
    ok "unstaged a.ts, $cmd: the reason names the command and the scope"
  else
    bad "unstaged a.ts, $cmd: the reason misses the command or the scope: $out"
  fi
done

new_repo deleted
rm "$REPO/a.ts"
run_hook "unstaged deletion of a.ts" "$REPO"
new_repo renamed
git -C "$REPO" mv a.ts a.txt
run_hook "a.ts renamed to a.txt" "$REPO"
new_repo untracked-root
echo 'broken' > "$REPO/a b.ts"
run_hook "untracked root file, subdirectory cwd" "$REPO/sub"
new_repo untracked-dir
mkdir "$REPO/new"; echo 'broken' > "$REPO/new/b.ts"
run_hook "untracked file in an untracked directory" "$REPO"
new_repo no-commits
rm -rf "$REPO/.git"; git -C "$REPO" init -q
run_hook "repo with no commits" "$REPO"
new_repo bad-index
echo garbage > "$REPO/.git/index"
run_hook "unreadable git index" "$REPO"

new_repo clean
tree_allowed "clean tree" "$REPO"
echo more >> "$REPO/README.md"; echo new > "$REPO/new.md"
tree_allowed "docs changes only" "$REPO"
mkdir "$REPO/ignored"; echo 'broken' > "$REPO/ignored/b.ts"
tree_allowed "ignored .ts file" "$REPO"

TYPECHECK='echo all good'
new_repo passing
echo 'fine' >> "$REPO/a.ts"
tree_allowed "passing typecheck that prints" "$REPO"

echo "[self-test] linked worktree whose config is only in the main checkout"
# worktree_repo <name> [package.json content]: a main checkout with an untracked config, and
# a linked worktree of it with none. Both start clean.
worktree_repo() {
  REPO="$TMP/$1"; WT="$TMP/$1-wt"
  mkdir -p "$REPO/.claude" "$REPO/sub"
  git -C "$REPO" init -q
  jq -n --arg t "$TYPECHECK" '{commands:{app:{typecheck:$t}}}' > "$REPO/.claude/second-shift.config.json"
  printf '%s\n' '.claude/' 'node_modules/' > "$REPO/.gitignore"
  echo 'export {}' > "$REPO/a.ts"
  echo root > "$REPO/root-only.txt"
  echo docs > "$REPO/sub/notes.md"
  [ -z "${2:-}" ] || printf '%s' "$2" > "$REPO/package.json"
  git -C "$REPO" add -A
  git -C "$REPO" -c user.email=t@t -c user.name=t commit -q -m init
  git -C "$REPO" worktree add -q "$WT" -b wt 2>/dev/null
}

TYPECHECK='! grep -q broken a.ts'
worktree_repo wt-config
echo 'broken' >> "$WT/a.ts"
run_hook "broken change only in the worktree" "$WT"
tree_allowed "main checkout, broken change only in the worktree" "$REPO"
out=$(jq -n --arg c "$WT" '{cwd:$c, tool_input:{command:"git commit -m x"}}' \
  | SECOND_SHIFT_CONFIG="$TMP/no-such-config.json" bash "$HOOK" 2>/dev/null)
if is_deny <<<"$out"; then ok "SECOND_SHIFT_CONFIG names a missing file -> skipped, deny"; else bad "missing SECOND_SHIFT_CONFIG file: no deny in: $out"; fi

jq -n '{commands:{app:{typecheck:"echo from-env; exit 1"}}}' > "$TMP/env-config.json"
mkdir "$WT/.claude"
jq -n '{commands:{app:{typecheck:"echo from-worktree; exit 1"}}}' > "$WT/.claude/second-shift.config.json"
deny_names() {
  if jq -e --arg t "$2" '.hookSpecificOutput.permissionDecisionReason | contains($t)' <<<"$out" >/dev/null 2>&1; then
    ok "$1"
  else
    bad "$1: the reason does not name '$2': $out"
  fi
}
out=$(hook_out "$WT" "git commit -m x")
deny_names "the worktree's own config wins over the main checkout's" "from-worktree"
deny_names "the deny reason names the directory" "$(git -C "$WT" rev-parse --show-toplevel)"
out=$(jq -n --arg c "$WT" '{cwd:$c, tool_input:{command:"git commit -m x"}}' \
  | SECOND_SHIFT_CONFIG="$TMP/env-config.json" bash "$HOOK" 2>/dev/null)
deny_names "SECOND_SHIFT_CONFIG wins over the worktree's own config" "from-env"

echo "[self-test] the typecheck runs at the root of the checkout"
TYPECHECK='test -f root-only.txt'
worktree_repo at-root
echo '// more' >> "$REPO/a.ts"; echo '// more' >> "$WT/a.ts"
tree_allowed "main checkout subdirectory" "$REPO/sub"
tree_allowed "linked worktree subdirectory" "$WT/sub"

echo "[self-test] a typecheck that could not run"
# told <desc> <cwd>: one JSON object, a message with the command and the directory, no decision.
told() {
  local out root
  root=$(git -C "$2" rev-parse --show-toplevel)
  out=$(hook_out "$2" "git commit -m x")
  if jq -es --arg t "$TYPECHECK" --arg d "$root" 'length == 1 and (.[0]
      | (has("hookSpecificOutput") or has("decision") | not)
        and (.systemMessage | contains("did not run") and contains($t) and contains($d)))' <<<"$out" >/dev/null 2>&1; then
    ok "$1 -> allowed, the user is told"
  else
    bad "$1: expected only a message with the command and $root: $out"
  fi
}
DEPS='{"devDependencies":{"typescript":"5"}}'

TYPECHECK='no-such-typecheck-tool --noEmit'
worktree_repo no-tool
echo '// more' >> "$REPO/a.ts"; echo '// more' >> "$WT/a.ts"
told "tool not installed, main checkout" "$REPO"
told "tool not installed, linked worktree" "$WT"

TYPECHECK='./tool.txt'
new_repo not-executable
echo tool > "$REPO/tool.txt"; echo '// more' >> "$REPO/a.ts"
told "tool not executable" "$REPO"

# npx and yarn 4 exit 1 when the tool is missing, the same as a type error.
TYPECHECK='echo cannot find the tool; exit 1'
worktree_repo no-install "$DEPS"
echo '// more' >> "$REPO/a.ts"; echo '// more' >> "$WT/a.ts"
told "dependencies not installed, main checkout" "$REPO"
told "dependencies not installed, linked worktree" "$WT"
mkdir "$REPO/node_modules"
run_hook "dependencies installed, main checkout" "$REPO"
told "dependencies installed only in the main checkout, linked worktree" "$WT"
mkdir "$WT/node_modules"
run_hook "dependencies installed, linked worktree" "$WT"

worktree_repo pnp "$DEPS"
echo '// more' >> "$REPO/a.ts"; : > "$REPO/.pnp.cjs"
run_hook "Plug'n'Play install, no node_modules" "$REPO"
worktree_repo no-deps '{"name":"x","devDependencies":{}}'
echo '// more' >> "$REPO/a.ts"
run_hook "package.json declares no dependencies" "$REPO"

worktree_repo nested
mkdir -p "$REPO/packages/web"; printf '%s' "$DEPS" > "$REPO/packages/web/package.json"
run_hook "untracked package.json" "$REPO"
git -C "$REPO" add packages
told "nested package, dependencies not installed" "$REPO"
mkdir "$REPO/packages/web/node_modules"
run_hook "nested package, dependencies installed" "$REPO"

echo "[self-test] carve-out literal"

# The hook carves out exactly .claude/**/*.(mjs|cjs). The exact `(mjs|cjs)` literal
# doubles as the drift guard — change the hook's extension set and this fails until
# the selftest is updated too.
if grep -qF '^\.claude/.*\.(mjs|cjs)$' "$HOOK"; then
  ok "hook carve-out is exactly .claude/**/*.(mjs|cjs)"
else
  bad "hook carve-out pattern '^\\.claude/.*\\.(mjs|cjs)\$' not found in $HOOK (extension set drifted?)"
fi

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
