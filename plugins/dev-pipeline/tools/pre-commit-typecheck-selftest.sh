#!/usr/bin/env bash
#
# Self-test for the pre-commit type-check hook (hooks/pre-commit-typecheck.sh): its
# inert carve-out, and the commands-key resolution the executed gate body does.
#
# Pure-local, no Claude CLI, no network, no yarn. It SOURCES the hook to obtain its
# `needs_typecheck` predicate (the hook's sourcing guard returns before the gate
# body, so no /dev/stdin read or `yarn type-check` runs) and drives it with
# synthetic staged-path lists, asserting gate (rc 0) vs skip (rc 1) for each.
#
# .claude/**/*.{mjs,cjs} Workflow scripts have zero tsconfig/eslint/jest
# coverage, so the hook carves them out. This test locks the predicate AND that the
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
payload() { jq -n --arg c "$1" --arg cmd "$2" '{cwd:$c, tool_input:{command:$cmd}}'; }
LOG="$TMP/reasons.log"
hook_out() {
  : > "$LOG"
  payload "$1" "$2" | env -u SECOND_SHIFT_CONFIG PRE_COMMIT_TYPECHECK_LOG="$LOG" bash "$HOOK" 2>/dev/null
}
# logged <reason>: the log holds that one line and nothing else. An empty reason: an empty log.
logged() { if [ -n "$1" ]; then printf '%s\n' "$1"; fi | cmp -s - "$LOG"; }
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
  if [ -z "$out" ] && logged not-a-commit; then
    ok "$1 -> allowed, no typecheck"
  else
    bad "$1: expected only the reason not-a-commit, got: $(cat "$LOG"), stdout: $out"
  fi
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
# tree_allowed <desc> <cwd> <reason>
tree_allowed() {
  local out rc
  out=$(hook_out "$2" "git commit -m x"); rc=$?
  if [ "$rc" -eq 0 ] && [ -z "$out" ] && logged "$3"; then
    ok "$1 -> allowed, $3"
  else
    bad "$1: expected only the reason $3, got: $(cat "$LOG"), rc=$rc, stdout: $out"
  fi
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
tree_allowed "clean tree" "$REPO" no-relevant-change
echo more >> "$REPO/README.md"; echo new > "$REPO/new.md"
tree_allowed "docs changes only" "$REPO" no-relevant-change
mkdir "$REPO/ignored"; echo 'broken' > "$REPO/ignored/b.ts"
tree_allowed "ignored .ts file" "$REPO" no-relevant-change

TYPECHECK='echo all good'
new_repo passing
echo 'fine' >> "$REPO/a.ts"
tree_allowed "passing typecheck that prints" "$REPO" passed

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
tree_allowed "main checkout, broken change only in the worktree" "$REPO" no-relevant-change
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
tree_allowed "main checkout subdirectory" "$REPO/sub" passed
tree_allowed "linked worktree subdirectory" "$WT/sub" passed

echo "[self-test] a typecheck that could not run"
# is_told <root>: one JSON object, a message with the command and the directory, no decision.
is_told() {
  jq -es --arg t "$TYPECHECK" --arg d "$1" 'length == 1 and (.[0]
      | (has("hookSpecificOutput") or has("decision") | not)
        and (.systemMessage | contains("did not run") and contains($t) and contains($d)))' >/dev/null 2>&1
}
told() {
  local out root
  root=$(git -C "$2" rev-parse --show-toplevel)
  out=$(hook_out "$2" "git commit -m x")
  if is_told "$root" <<<"$out" && logged could-not-run; then
    ok "$1 -> allowed, the user is told"
  else
    bad "$1: expected the reason could-not-run and only a message with the command and $root, got: $(cat "$LOG"), stdout: $out"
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

echo "[self-test] Java changes"
# java-none has the output and exit code of macOS's /usr/bin/java on a machine with no JDK.
mkdir -p "$TMP/java-none" "$TMP/jdk/bin"
printf '#!/bin/sh\necho "Unable to locate a Java Runtime." >&2\nexit 1\n' > "$TMP/java-none/java"
printf '#!/bin/sh\necho "openjdk version \\"21.0.2\\"" >&2\n' > "$TMP/jdk/bin/java"
chmod +x "$TMP/java-none/java" "$TMP/jdk/bin/java"
# The wrappers look for Java as the real ones do, and then fail on a compile error. The texts are
# those of the real scripts: https://docs.gradle.org/current/userguide/troubleshooting.html and
# https://apache.googlesource.com/pinot/+/HEAD/mvnw
wrapper() { # $1 path, $2 message for a bad JAVA_HOME, $3 output of a failed build
  cat > "$1" <<EOF
#!/bin/sh
java=java
if [ -n "\$JAVA_HOME" ]; then
  java="\$JAVA_HOME/bin/java"
  [ -x "\$java" ] || { echo "$2" >&2; exit 1; }
fi
"\$java" -version || exit 1
echo "$3"
exit 1
EOF
  chmod +x "$1"
}
# java_repo <name> <changed path>
java_repo() {
  new_repo "$1"
  mkdir -p "$REPO/server" "$REPO/$(dirname "$2")"
  wrapper "$REPO/gradlew" "ERROR: JAVA_HOME is set to an invalid directory: \$JAVA_HOME" \
    "FAILURE: Build failed with an exception."
  wrapper "$REPO/server/mvnw" "The JAVA_HOME environment variable is not defined correctly, so mvnw cannot run." \
    "[ERROR] COMPILATION ERROR :"
  git -C "$REPO" add -A; git -C "$REPO" -c user.email=t@t -c user.name=t commit -q -m wrappers
  echo change > "$REPO/$2"
}
# with_java <java dir on the PATH> <JAVA_HOME> <command...>
with_java() { local dir="$1" home="$2"; shift 2; JAVA_HOME="$home" PATH="$dir:$PATH" "$@"; }

TYPECHECK='./gradlew compileJava'
n=0
for f in api/src/A.java A.kt settings.gradle.kts api/build.gradle.kts api/A.groovy build.gradle pom.xml api/pom.xml \
  gradle.properties api/gradle.properties gradle/libs.versions.toml; do
  n=$((n + 1)); java_repo "java-$n" "$f"
  with_java "$TMP/jdk/bin" "" run_hook "./gradlew, changed $f" "$REPO"
done
java_repo java-other docs/pom.xml.md
echo change > "$REPO/config.toml"
with_java "$TMP/jdk/bin" "" tree_allowed "./gradlew, no Java file changed" "$REPO" no-relevant-change
TYPECHECK='server/mvnw -f server/pom.xml test-compile'
java_repo java-mvnw server/A.java
with_java "$TMP/jdk/bin" "" run_hook "server/mvnw, changed .java" "$REPO"
n=0
for TYPECHECK in 'tsc --noEmit' 'make typecheck' 'sh scripts/gradlew-check.sh'; do
  n=$((n + 1)); java_repo "java-not-called-$n" A.java
  with_java "$TMP/jdk/bin" "" tree_allowed "$TYPECHECK, changed .java" "$REPO" no-relevant-change
done

TYPECHECK='./gradlew compileJava'
java_repo java-missing A.java
with_java "$TMP/java-none" "" told "./gradlew fails with no Java" "$REPO"
with_java "$TMP/jdk/bin" "$TMP/no-jdk" told "./gradlew fails with a JAVA_HOME that has no Java" "$REPO"
with_java "$TMP/java-none" "$TMP/jdk" run_hook "./gradlew fails with a JAVA_HOME that has Java" "$REPO"
TYPECHECK="JAVA_HOME='$TMP/jdk' ./gradlew compileJava"
java_repo java-inline-home A.java
with_java "$TMP/java-none" "" run_hook "a compile error, Java only through the command's own JAVA_HOME" "$REPO"
TYPECHECK='(echo "a.ts: error TS2322"; exit 1) && ./gradlew compileJava'
java_repo java-ts-error A.java
with_java "$TMP/java-none" "" run_hook "no Java, but a type error stops the command before ./gradlew" "$REPO"
TYPECHECK='server/mvnw test-compile'
java_repo java-mvnw-missing A.java
with_java "$TMP/java-none" "" told "server/mvnw fails with no Java" "$REPO"
with_java "$TMP/jdk/bin" "$TMP/no-jdk" told "server/mvnw fails with a JAVA_HOME that has no Java" "$REPO"

# uninstalled_frontend <name>: a tracked package.json whose dependencies are not installed.
uninstalled_frontend() {
  java_repo "$1" A.java
  mkdir "$REPO/frontend"; printf '%s' "$DEPS" > "$REPO/frontend/package.json"; git -C "$REPO" add frontend
}
for TYPECHECK in './gradlew compileJava' 'server/mvnw test-compile'; do
  n=$((n + 1)); uninstalled_frontend "java-no-install-$n"
  with_java "$TMP/jdk/bin" "" run_hook "$TYPECHECK, a compile error, frontend not installed" "$REPO"
  with_java "$TMP/java-none" "" told "$TYPECHECK, no Java, frontend not installed" "$REPO"
done
TYPECHECK='(echo cannot find the tool; exit 1) && ./gradlew compileJava'
uninstalled_frontend java-no-install-mixed
with_java "$TMP/jdk/bin" "" told "a frontend tool that is not installed stops the command before ./gradlew" "$REPO"
TYPECHECK='exit 1'
new_repo java-irrelevant
echo '// more' >> "$REPO/a.ts"
with_java "$TMP/java-none" "" run_hook "no Java, a failing type-check that calls no JVM build" "$REPO"

echo "[self-test] PRE_COMMIT_TYPECHECK_LOG gets the reason and changes nothing else"
# log_modes <desc> <reason> <rc> <stdout: silent|deny|told> <payload> [VAR=value...]
log_modes() {
  local desc="$1" reason="$2" want_rc="$3" want_out="$4" input="$5" mode rc problem=""
  local out="$TMP/mode.out" err="$TMP/mode.err"
  shift 5
  for mode in unset set unwritable; do
    local log_env=(-u PRE_COMMIT_TYPECHECK_LOG)
    [ "$mode" != set ] || log_env=(PRE_COMMIT_TYPECHECK_LOG="$LOG")
    [ "$mode" != unwritable ] || log_env=(PRE_COMMIT_TYPECHECK_LOG="$TMP/no-such-dir/reasons.log")
    : > "$LOG"
    printf '%s' "$input" | env -u SECOND_SHIFT_CONFIG "${log_env[@]}" "$@" bash "$HOOK" >"$out" 2>"$err"
    rc=$?
    [ "$rc" -eq "$want_rc" ] || problem="$problem; $mode: rc=$rc"
    case "$want_out" in
      silent) [ ! -s "$out" ] ;;
      deny)   is_deny < "$out" ;;
      told)   is_told "$(git -C "$REPO" rev-parse --show-toplevel)" < "$out" ;;
    esac || problem="$problem; $mode: stdout: $(cat "$out")"
    if [ "$mode" = unset ]; then
      cp "$out" "$out.unset"; cp "$err" "$err.unset"
    else
      cmp -s "$out" "$out.unset" || problem="$problem; $mode: stdout differs from the unset run"
      cmp -s "$err" "$err.unset" || problem="$problem; $mode: stderr differs from the unset run: $(cat "$err")"
    fi
    if [ "$mode" = set ] && ! logged "$reason"; then problem="$problem; log: $(cat "$LOG")"; fi
  done
  if [ -z "$problem" ]; then ok "$desc -> ${reason:-no line}"; else bad "$desc: expected '$reason'$problem"; fi
}
# config_repo <name> <config content>
config_repo() { new_repo "$1"; printf '%s' "$2" > "$REPO/.claude/second-shift.config.json"; }
commit_in() { payload "$1" "git commit -m x"; }

TYPECHECK='echo a.ts: error; exit 1'
new_repo log-deny
echo 'broken' >> "$REPO/a.ts"
log_modes "failing typecheck" "" 0 deny "$(commit_in "$REPO")"
log_modes "command is not a commit" not-a-commit 0 silent "$(payload "$REPO" "git status")"
log_modes "tool_input is not an object" input-unreadable 0 silent \
  "$(jq -n --arg c "$REPO" '{cwd:$c, tool_input:"git commit -m x"}')"
log_modes "cwd is gone" cwd-missing 1 silent "$(commit_in "$TMP/no-such-dir")"

mkdir "$TMP/not-a-repo"
log_modes "cwd is in no repo" no-repo 0 silent "$(commit_in "$TMP/not-a-repo")"

# A git that names a repo root that is gone. The real git then fails to read that root.
mkdir "$TMP/fake-git"
cat > "$TMP/fake-git/git" <<EOF
#!/bin/sh
case "\$*" in
  *--show-toplevel) echo "$TMP/no-such-dir"; exit ;;
  *--git-common-dir) [ -z "\${FAKE_COMMON_DIR:-}" ] || { echo "\$FAKE_COMMON_DIR"; exit; } ;;
esac
exec "$(command -v git)" "\$@"
EOF
chmod +x "$TMP/fake-git/git"
log_modes "git directory cannot be read" no-repo 0 silent "$(commit_in "$REPO")" "PATH=$TMP/fake-git:$PATH"
log_modes "repo root is gone" root-missing 0 silent "$(commit_in "$REPO")" \
  "PATH=$TMP/fake-git:$PATH" "FAKE_COMMON_DIR=$REPO/.git"

rm "$REPO/.claude/second-shift.config.json"
log_modes "repo without a config" no-config 0 silent "$(commit_in "$REPO")"
config_repo log-no-key '{"commands":{"one":{},"two":{}}}'
log_modes "no commands key for the checkout" no-commands-key 0 silent "$(commit_in "$REPO")"
config_repo log-no-command '{"commands":{"app":{"typecheck":null}}}'
log_modes "null typecheck command" no-typecheck-command 0 silent "$(commit_in "$REPO")"
config_repo log-not-json 'garbage'
log_modes "config is not JSON" config-unreadable 0 silent "$(commit_in "$REPO")"
config_repo log-bad-key '{"commands":{"app":"tsc"}}'
log_modes "commands key is not an object" config-unreadable 0 silent "$(commit_in "$REPO")"

new_repo log-clean
log_modes "clean tree" no-relevant-change 0 silent "$(commit_in "$REPO")"
TYPECHECK='echo all good'
new_repo log-passed
echo 'fine' >> "$REPO/a.ts"
log_modes "passing typecheck" passed 0 silent "$(commit_in "$REPO")"
TYPECHECK='no-such-typecheck-tool --noEmit'
new_repo log-no-tool
echo '// more' >> "$REPO/a.ts"
log_modes "tool not installed" could-not-run 0 told "$(commit_in "$REPO")"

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
