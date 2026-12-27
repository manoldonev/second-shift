#!/usr/bin/env bash
# config-grill-selftest.sh — behavioral selftest for config-grill.sh.
#
# Hermetic: every case builds a throwaway git work tree under mktemp (git ls-files reads the
# INDEX, so `git add` with no commit is enough) plus a config file, and asserts on the JSON
# envelope. No network, no plugin cache, no `claude` binary.
#
# What each case guards is stated at the case, not here. The through-line: a finding must fire
# on a real gap and must NOT fire on a repo where the key is fine — a checker that only ever
# fires is as useless as one that never does.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GRILL="$HERE/config-grill.sh"
FAILS=0
export DETECT_SKIP_COREPACK=1
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
OUT=""; RC=0

mkrepo() { # $1 label, $2.. tracked file paths → prints the root
  local root="$TMP/$1"; shift
  mkdir -p "$root"
  git -c init.defaultBranch=main init -q "$root" >/dev/null 2>&1
  git -C "$root" config user.email selftest@example.invalid
  git -C "$root" config user.name selftest
  local f
  for f in "$@"; do
    mkdir -p "$root/$(dirname "$f")"
    : > "$root/$f"
    git -C "$root" add -- "$f" >/dev/null 2>&1
  done
  printf '%s' "$root"
}

run_grill() { # $1 root, $2 config path
  RC=0
  OUT="$(bash "$GRILL" "$1" "$2" 2>/dev/null)" || RC=$?
}

_hit() { jq -r --arg i "$1" '.findings[] | select(.id==$i) | .evidence + " ⟂ " + .proposal' <<< "$OUT"; }
_ids() { jq -r '.findings[].id' <<< "$OUT" | tr '\n' ' '; }
_nids() { jq -r '.notEvaluated[].id' <<< "$OUT" | tr '\n' ' '; }

expect_finding() { # $1 label, $2 id, $3.. substrings that must appear in evidence+proposal
  local label="$1" id="$2"; shift 2
  local got s; got="$(_hit "$id")"
  if [[ -z "$got" ]]; then check "$label (no finding '$id'; got: $(_ids))" 1; return; fi
  for s in "$@"; do
    if ! grep -qF -- "$s" <<< "$got"; then check "$label (finding '$id' missing '$s')" 1; echo "      $got"; return; fi
  done
  check "$label" 0
}
expect_no_finding() { # $1 label, $2 id
  if [[ -z "$(_hit "$2")" ]]; then check "$1" 0; else check "$1 (unexpected finding '$2')" 1; echo "      $(_hit "$2")"; fi
}
expect_noteval() { # $1 label, $2 id, $3 (optional) substring in reason
  local got; got="$(jq -r --arg i "$2" '.notEvaluated[] | select(.id==$i) | .reason' <<< "$OUT")"
  if [[ -z "$got" ]]; then check "$1 (no notEvaluated '$2'; got: $(_nids))" 1; return; fi
  if [[ -n "${3:-}" ]] && ! grep -qF -- "$3" <<< "$got"; then check "$1 (reason missing '$3')" 1; echo "      $got"; return; fi
  check "$1" 0
}

cfg() { # $1 path ← stdin
  cat > "$1"
}
STD_HEAD='"configVersion": 3, "tracker": {"type":"github"}'

echo "config-grill selftest:"

# --- which commands entry is evaluated ------------------------------------------------------
# /dev-pipeline:run reads the sole `commands` key, else the key named after the checkout's
# directory. The grill inspects exactly that entry; every other one is REPORTED, never reached.
RP="$(mkrepo scoping-be pom.xml)"
cfg "$RP/c.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"},
  "commands": {"scoping-be":{"lint":"npm run lint"},
               "scoping-fe":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/c.json"
expect_finding "scoping: the entry named after the checkout IS checked" T7.jvm-build.scoping-be "in commands.scoping-be calls Maven or Gradle"
expect_no_finding "scoping: another checkout's entry is NOT checked" T7.jvm-build.scoping-fe
expect_noteval "scoping: another checkout's entry is reported as not-evaluated" commands.scoping-fe "reads commands.scoping-be"

# A sole key is read whatever it is called — the directory name only breaks a tie.
cfg "$RP/sole.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"}, "commands": {"api":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/sole.json"
expect_finding "scoping: a sole commands key is checked whatever its name" T7.jvm-build.api "in commands.api calls Maven or Gradle"

# Two keys, neither named after the checkout: the lane reads no entry, so none is inspected and
# each is reported rather than one being picked.
cfg "$RP/none.json" <<'EOF'
{ "configVersion": 3, "tracker": {"type":"github"},
  "commands": {"be":{"lint":"npm run lint"}, "fe":{"lint":"npm run lint"}} }
EOF
run_grill "$RP" "$RP/none.json"
expect_no_finding "scoping: no entry named after the checkout → be not checked" T7.jvm-build.be
expect_no_finding "scoping: no entry named after the checkout → fe not checked" T7.jvm-build.fe
expect_noteval "scoping: each entry is reported when none is named after the checkout" commands.be "none is named after this checkout's directory"

# A linked worktree resolves to its MAIN checkout's name, as the lane does: the worktree's own
# directory name is not a commands key anyone writes.
git -C "$RP" commit -qm base >/dev/null 2>&1
git -C "$RP" worktree add -q "$TMP/scoping-wt-elsewhere" >/dev/null 2>&1
cp "$RP/c.json" "$TMP/scoping-wt-elsewhere/c.json"
run_grill "$TMP/scoping-wt-elsewhere" "$TMP/scoping-wt-elsewhere/c.json"
expect_finding "scoping: a linked worktree reads its main checkout's entry" T7.jvm-build.scoping-be "in commands.scoping-be calls Maven or Gradle"

# --- trigger 7: a JVM build that no configured check runs ----------------------------------
# A Maven build beside a root package.json whose checks are all npm scripts: the gap is named.
R="$(mkrepo t7-bundled pom.xml package.json src/main/java/App.java)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_finding "t7: a tracked pom.xml with only npm checks is named" T7.jvm-build.app "(pom.xml)" "calls Maven or Gradle" "./mvnw -B -ntp test"

# When detection does not work, one line says what was not inspected.
mkdir -p "$TMP/broken" "$TMP/garbled"
for t7d in broken garbled; do cp "$GRILL" "$TMP/$t7d/config-grill.sh"; done
printf '#!/bin/sh\nexit 3\n' > "$TMP/broken/detect.sh"
printf '#!/bin/sh\necho "not json"\n' > "$TMP/garbled/detect.sh"
for t7b in "broken|detect.sh exited 3" "garbled|could not be read"; do
  GRILL="$TMP/${t7b%%|*}/config-grill.sh" run_grill "$R" "$R/c.json"
  check "t7 detection ${t7b%%|*}: exits 0 (rc=$RC)" "$RC"
  expect_noteval "t7 detection ${t7b%%|*}: one line names what was not inspected" T7.jvm-build.app "${t7b#*|}"
done
RB="$(mkrepo t7-below sub/server/pom.xml)"
cp "$R/c.json" "$RB/c.json"
run_grill "$RB/sub" "$RB/c.json"
check "t7 a root below the git top level: exits 0 (rc=$RC)" "$RC"
expect_noteval "t7 a root below the git top level: one line" T7.jvm-build.app "which is not this root"

# No call leaves the machine: gh, claude and git are recorded, and git still runs. The origin has no
# local HEAD ref, which is where detect.sh would ask the remote.
mkdir -p "$TMP/calls"; REAL_GIT="$(command -v git)"
for t7b in gh claude; do printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$t7b" "$TMP/calls.log" > "$TMP/calls/$t7b"; done
printf '#!/bin/sh\necho "git $*" >> "%s"\nexec "%s" "$@"\n' "$TMP/calls.log" "$REAL_GIT" > "$TMP/calls/git"
chmod +x "$TMP"/calls/*
git -C "$R" remote add origin https://github.invalid/acme/x.git
: > "$TMP/calls.log"
PATH="$TMP/calls:$PATH" run_grill "$R" "$R/c.json"
expect_finding "t7 offline: the build is still named" T7.jvm-build.app "(pom.xml)"
check "t7 offline: git was recorded" "$(grep -q '^git ' "$TMP/calls.log"; echo $?)"
if grep -E '^(gh|claude) |ls-remote' "$TMP/calls.log"; then check "t7 offline: no gh, claude or git ls-remote call" 1
else check "t7 offline: no gh, claude or git ls-remote call" 0; fi

# A subdirectory Gradle build that a check runs through its wrapper: no finding.
R="$(mkrepo t7-covered backend/build.gradle backend/gradlew package.json)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"backend/gradlew -p backend test && npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a check that runs the backend/ Gradle build is enough" T7.jvm-build.app

# The same through a quoted wrapper path. A command covers its own build only.
while IFS='|' read -r t7file t7cmd; do
  R="$(mkrepo "t7-quoted-${t7file##*/}" "$t7file")"
  jq -n --arg t "$t7cmd" "{ $STD_HEAD, commands: {app: {lint: null, typecheck: null, test: \$t, format: null}} }" > "$R/c.json"
  run_grill "$R" "$R/c.json"
  expect_no_finding "t7: $t7cmd is enough" T7.jvm-build.app
done <<'EOF'
my api/build.gradle|"my api/gradlew" -p "my api" test
my server/pom.xml|"my server/mvnw" -f "my server/pom.xml" test
my api/build.gradle|'my api/gradlew' -p 'my api' test
EOF

# A React Native shape: android/ is an Android Gradle build, not a JVM backend, so a JS-only config is fine.
R="$(mkrepo t7-android package.json android/build.gradle android/settings.gradle android/gradlew)"
cp "$HERE/detect-fixtures/build-android-root.gradle" "$R/android/build.gradle"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: an Android Gradle build in android/ is not a JVM backend" T7.jvm-build.app
if [[ -z "$(jq -r '.notEvaluated[] | select(.id=="T7.jvm-build.app") | .id' <<< "$OUT")" ]]; then check "t7: and it is not reported either" 0; else check "t7: android/ reported as not evaluated" 1; fi

# A check that runs make may reach the build: reported as not evaluated, never flagged.
R="$(mkrepo t7-make pom.xml Makefile)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":null,"typecheck":null,"test":"make test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a make check is not flagged" T7.jvm-build.app
expect_noteval "t7: a make check is reported as not evaluated" T7.jvm-build.app "runs make or a script"

# A JS-only repo: no finding.
R="$(mkrepo t7-js-only package.json src/index.ts)"
cfg "$R/c.json" <<EOF
{ $STD_HEAD, "commands": {"app":{"lint":"npm run lint","typecheck":null,"test":"npm run test","format":null}} }
EOF
run_grill "$R" "$R/c.json"
expect_no_finding "t7: a repo with no JVM build file" T7.jvm-build.app

# --- exit codes ----------------------------------------------------------------------------
run_grill "$R" "$R/nope.json"
check "exit 3 on a missing config path (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
printf 'not json' > "$R/bad.json"
run_grill "$R" "$R/bad.json"
check "exit 3 on a non-JSON config (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
RC=0; bash "$GRILL" >/dev/null 2>&1 || RC=$?
check "exit 3 with no arguments (rc=$RC)" "$([[ "$RC" -eq 3 ]] && echo 0 || echo 1)"
RC=0; OUT="$(bash "$GRILL" "$R" "$R/c.json" 2>/dev/null)" || RC=$?
if [[ "$RC" -eq 0 ]] && jq -e '(.findings | type == "array") and (.notEvaluated | type == "array")
                               and (keys | sort) == ["findings","notEvaluated"]' <<< "$OUT" >/dev/null; then
  check "envelope: two arrays, exit 0, on a clean repo" 0
else
  check "envelope: two arrays, exit 0, on a clean repo (rc=$RC)" 1
fi
# The envelope carries no `unadopted` key: that severity has no producer.
if jq -e 'has("unadopted") | not' <<< "$OUT" >/dev/null; then
  check "envelope: no unadopted key" 0
else
  check "envelope: unadopted key still present" 1
fi

if [[ "$FAILS" -gt 0 ]]; then echo "config-grill selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "config-grill selftest: all green"
