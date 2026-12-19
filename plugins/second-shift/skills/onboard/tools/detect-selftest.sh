#!/usr/bin/env bash
# detect-selftest.sh — hermetic selftest for detect.sh (no network, no gh, no claude).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DETECT="$HERE/detect.sh"
FIX="$HERE/detect-fixtures"
FAILS=0
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }
expect() { # $1 label, $2 json, $3 jq expr, $4 expected
  local got; got="$(jq -r "$3" <<< "$2")"
  if [[ "$got" == "$4" ]]; then check "$1" 0; else check "$1 (want '$4' got '$got')" 1; fi
}
mkrepo() { # $1 dir, $2 origin-url, $3 default-branch
  if ! git -C "$1" init -q -b "$3" 2>/dev/null; then
    git -C "$1" init -q && git -C "$1" checkout -q -b "$3"
  fi
  git -C "$1" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
  git -C "$1" remote add origin "$2"
  git -C "$1" update-ref "refs/remotes/origin/$3" HEAD
  git -C "$1" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$3"
}
export DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

echo "detect selftest:"
# Case 1: yarn standalone, github origin, main
R="$TMP/widget-api"; mkdir -p "$R"; mkrepo "$R" "git@github.com:acme/widget-api.git" main
cp "$FIX/package-yarn.json" "$R/package.json"; touch "$R/yarn.lock"
OUT="$("$DETECT" "$R")"
expect "tracker github"        "$OUT" '.tracker.value' github
expect "baseBranch main"       "$OUT" '.git.baseBranch.value' main
expect "baseBranch provenance" "$OUT" '.git.baseBranch.source' "origin/HEAD symbolic-ref"
expect "pm yarn"               "$OUT" '.packageManager.value' yarn
expect "lint cmd"              "$OUT" '.commands.lint.value' "yarn lint"
expect "typecheck null"        "$OUT" '.commands.typecheck.value' null
expect "mutating lint named"   "$OUT" '.commands.lint.source | test("runs --fix; give lint a non-mutating command")' true
expect "no lintAutofixes"      "$OUT" '.commands | has("lintAutofixes")' false
expect "rewriting format kept" "$OUT" '.commands.format.value' "yarn format"
expect "rewriting format named" "$OUT" '.commands.format.source | test("runs --write; give format a non-mutating command")' true
expect "topology standalone"   "$OUT" '.topology.value' standalone

# Case 1b: scripts.lint runs --fix and a non-mutating lint:check exists ⇒ lint is lint:check
R1B="$TMP/widget-web"; mkdir -p "$R1B"; mkrepo "$R1B" "git@github.com:acme/widget-web.git" main
cp "$FIX/package-lint-fix-check.json" "$R1B/package.json"; touch "$R1B/yarn.lock"
OUT="$("$DETECT" "$R1B")"
expect "lint prefers lint:check" "$OUT" '.commands.lint.value' "yarn lint:check"
expect "lint:check provenance"   "$OUT" '.commands.lint.source' "package.json scripts.lint:check (scripts.lint runs --fix)"

# Case 1c: scripts.format runs --write and a non-mutating format:check exists ⇒ format is format:check
R1C="$TMP/widget-site"; mkdir -p "$R1C"; mkrepo "$R1C" "git@github.com:acme/widget-site.git" main
cp "$FIX/package-format-write-check.json" "$R1C/package.json"; touch "$R1C/yarn.lock"
OUT="$("$DETECT" "$R1C")"
expect "format prefers format:check" "$OUT" '.commands.format.value' "yarn format:check"
expect "format:check provenance"     "$OUT" '.commands.format.source' "package.json scripts.format:check (scripts.format runs --write)"

# Case 2: monorepo (workspaces), npm, non-github origin ⇒ ambiguous tracker
R2="$TMP/platform"; mkdir -p "$R2"; mkrepo "$R2" "git@git.acme-corp.example:platform/platform.git" develop
cp "$FIX/package-monorepo.json" "$R2/package.json"; touch "$R2/package-lock.json"
OUT2="$("$DETECT" "$R2")"
expect "topology monorepo"   "$OUT2" '.topology.value' monorepo
expect "workspaces listed"   "$OUT2" '.topology.workspaces | length' 2
expect "tracker ambiguous"   "$OUT2" '.tracker.value' ambiguous
expect "baseBranch develop"  "$OUT2" '.git.baseBranch.value' develop
expect "pm npm"              "$OUT2" '.packageManager.value' npm
expect "npm run prefix"      "$OUT2" '.commands.test.value' "npm run test"

# Case 3: sibling be-fe candidate
R3="$TMP/shop-api"; mkdir -p "$R3" "$TMP/shop-ui/.git"; mkrepo "$R3" "git@github.com:acme/shop-api.git" main
OUT3="$("$DETECT" "$R3")"
expect "sibling candidate" "$OUT3" '.topology.siblingCandidates[0]' "../shop-ui"

# Case 3b: name-unrelated be/fe sibling pair (#107) — the same-base-name loop above
# cannot find this (fastapi-be shares no base name with vue-fe), so this proves the
# broadened suffix-counterpart scan independently. Nested under its own PAIR107 dir so its
# adjacency scan doesn't pick up the OTHER cases' fixtures sharing $TMP (e.g. Case 3's
# shop-ui, which also carries an FE suffix). Case 3's convention match is left untouched
# above to prove the addition doesn't regress it.
PAIR107="$TMP/pair107"; mkdir -p "$PAIR107"
R3B="$PAIR107/fastapi-be"; mkdir -p "$R3B"; mkrepo "$R3B" "git@github.com:acme/fastapi-be.git" main
mkdir -p "$PAIR107/vue-fe/.git"
OUT3B="$("$DETECT" "$R3B")"
expect "name-unrelated sibling candidate" "$OUT3B" '.topology.siblingCandidates[0]' "../vue-fe"
expect "name-unrelated topology candidate" "$OUT3B" '.topology.value' "be-fe-pair-candidate"

# Case 3c: repo basename carries no recognized BE/FE suffix ⇒ the broadened scan never
# runs, even with a suffix-shaped sibling next door (isolated for the same reason as 3b).
PLAIN="$TMP/plain107"; mkdir -p "$PLAIN"
R3C="$PLAIN/plainrepo"; mkdir -p "$R3C"; mkrepo "$R3C" "git@github.com:acme/plainrepo.git" main
mkdir -p "$PLAIN/vue-fe/.git"
OUT3C="$("$DETECT" "$R3C")"
expect "no suffix ⇒ no sibling candidates" "$OUT3C" '.topology.siblingCandidates | length' "0"

# Case 3d (upstream fix, defect 1): a workspaces array whose only entry is test-scoped
# (an e2e harness, not app code) must NOT classify the repo as monorepo — but the raw
# array is still reported (provenance-first: evidence isn't hidden, just not decisive).
R3D="$TMP/storefront"; mkdir -p "$R3D"; mkrepo "$R3D" "git@github.com:acme/storefront.git" main
cp "$FIX/package-workspaces-testonly.json" "$R3D/package.json"
OUT3D="$("$DETECT" "$R3D")"
expect "test-only workspaces ⇒ not monorepo" "$OUT3D" '.topology.value' standalone
expect "test-only workspaces still reported"  "$OUT3D" '.topology.workspaces[0]' e2e

# Case 3e (upstream fix, defect 3): the FE side carries a recognized suffix
# (storefront-ui) and its BE counterpart is a BARE base name (storefront, no suffix at
# all) — the common "bare backend, suffixed frontend" convention. The same-base-name
# loop used to only ever construct FE-suffixed candidates, so this direction (BE
# sibling reachable FROM the FE repo) was unreachable regardless of which repo
# detect.sh ran from. Isolated in its own dir for the same adjacency reason as 3b/3c.
BAREBE="$TMP/barebe"; mkdir -p "$BAREBE"
R3E="$BAREBE/storefront-ui"; mkdir -p "$R3E"; mkrepo "$R3E" "git@github.com:acme/storefront-ui.git" main
mkdir -p "$BAREBE/storefront/.git"
OUT3E="$("$DETECT" "$R3E")"
expect "bare-base-name BE sibling found" "$OUT3E" '.topology.siblingCandidates[0]' "../storefront"
expect "bare-base-name BE topology candidate" "$OUT3E" '.topology.value' "be-fe-pair-candidate"

# Case 3f (upstream fix, defect 2): a repo with a REAL (non-test-only) workspaces
# manifest that ALSO has a genuine sibling checkout next door must still surface the
# pair candidate — an `elif` used to let the workspaces-driven monorepo branch swallow
# the sibling signal entirely, even though `siblingCandidates` was already computed.
MONOPAIR="$TMP/monopair"; mkdir -p "$MONOPAIR"
R3F="$MONOPAIR/platform-ui"; mkdir -p "$R3F"; mkrepo "$R3F" "git@github.com:acme/platform-ui.git" main
cp "$FIX/package-monorepo.json" "$R3F/package.json"
mkdir -p "$MONOPAIR/platform/.git"
OUT3F="$("$DETECT" "$R3F")"
expect "sibling not swallowed by a real monorepo branch" "$OUT3F" '.topology.value' "be-fe-pair-candidate"
expect "sibling candidate present alongside real workspaces" "$OUT3F" '.topology.siblingCandidates[0]' "../platform"
expect "workspaces evidence still reported despite pair candidate" "$OUT3F" '.topology.workspaces | length' 2

# Case 4: not a git repo ⇒ exit 3
if "$DETECT" "$TMP" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "non-repo exits 3" "$([[ "$rc" -eq 3 ]] && echo 0 || echo 1)"

# Case 5: no origin/HEAD and DETECT_SKIP_LSREMOTE ⇒ baseBranch empty + undetected (NOT a guess)
R5="$TMP/headless"; mkdir -p "$R5"
if ! git -C "$R5" init -q -b main 2>/dev/null; then git -C "$R5" init -q && git -C "$R5" checkout -q -b main; fi
git -C "$R5" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
git -C "$R5" remote add origin "git@github.com:acme/headless.git"
OUT5="$("$DETECT" "$R5")"
expect "undetected baseBranch is empty" "$OUT5" '.git.baseBranch.value' ""
expect "undetected provenance"          "$OUT5" '.git.baseBranch.source' undetected

# Case 6 (#532): `claude mcp list` FAILING is not evidence of "no Atlassian MCP". A github
# origin plus an empty evidence array elects `github`, so a blip in a non-interactive shell
# used to MISDETECT the tracker and there was no third answer to give. Both directions matter,
# hence two sub-cases over the SAME repo — only the stub's exit status differs.
R6="$TMP/mcpblip"; mkdir -p "$R6"; mkrepo "$R6" "git@github.com:acme/mcpblip.git" main
STUBS="$TMP/stubs"; mkdir -p "$STUBS"

printf '#!/bin/sh\necho "error: could not connect" >&2\nexit 9\n' > "$STUBS/claude"
chmod +x "$STUBS/claude"
OUT6="$(PATH="$STUBS:$PATH" DETECT_SKIP_MCP='' "$DETECT" "$R6")"
expect "unreadable MCP does not elect github"   "$OUT6" '.tracker.value' ambiguous
expect "unreadable MCP claims no jira evidence" "$OUT6" '.tracker.jiraEvidence | length' 0
SRC6="$(jq -r '.tracker.source' <<< "$OUT6")"
if grep -q 'exited 9' <<< "$SRC6"; then
  check "unreadable MCP puts the producer's exit status in the provenance" 0
else
  check "unreadable MCP provenance (want 'exited 9', got '$SRC6')" 1
fi

# The negative half: a stub that SUCCEEDS with no Atlassian server is a genuine negative and
# must still elect github. Without it the case above would also pass on a detect.sh that had
# simply stopped classifying anything.
printf '#!/bin/sh\necho "server: filesystem (connected)"\n' > "$STUBS/claude"
chmod +x "$STUBS/claude"
OUT6B="$(PATH="$STUBS:$PATH" DETECT_SKIP_MCP='' "$DETECT" "$R6")"
expect "a readable MCP list with no jira still elects github" "$OUT6B" '.tracker.value' github

# The POSITIVE arm, and the reason it is not optional: rc 0 and rc 1 are the only outcomes the
# two sub-cases above tell apart, and BOTH of them leave the evidence array empty. A
# checked_match whose matcher never matched would satisfy them exactly as written — so without
# this case the suite cannot see that mutant. Only a list that DOES carry Atlassian turns the
# probe into evidence.
printf '#!/bin/sh\necho "server: atlassian (connected)"\n' > "$STUBS/claude"
chmod +x "$STUBS/claude"
OUT6C="$(PATH="$STUBS:$PATH" DETECT_SKIP_MCP='' "$DETECT" "$R6")"
expect "a matching MCP list IS jira evidence" "$OUT6C" '.tracker.jiraEvidence | length' 1

# And on a non-github origin that same evidence is what elects jira — the match reaching a
# terminal answer, not merely a populated array.
R6D="$TMP/mcpjira"; mkdir -p "$R6D"; mkrepo "$R6D" "git@git.acme-corp.example:acme/mcpjira.git" main
OUT6D="$(PATH="$STUBS:$PATH" DETECT_SKIP_MCP='' "$DETECT" "$R6D")"
expect "non-github origin + Atlassian MCP elects jira" "$OUT6D" '.tracker.value' jira

# JVM builds: each case sits in its own dir so the sibling scan sees no other case's fixture.
# Maven at the root with its wrapper; every lane its pom declares is drafted
JV="$TMP/jvm"; mkdir -p "$JV"
RJ1="$JV/orders"; mkdir -p "$RJ1"; mkrepo "$RJ1" "git@github.com:acme/orders.git" main
cp "$FIX/pom-lint-format-it.xml" "$RJ1/pom.xml"; touch "$RJ1/mvnw"
OUT="$("$DETECT" "$RJ1")"
expect "maven root: stack"              "$OUT" '.stacks | map("\(.kind) \(.dir) \(.buildTool)") | join(",")' "jvm . maven"
expect "maven root: test"               "$OUT" '.commands.test.value' "./mvnw -B -ntp test"
expect "maven root: typecheck"          "$OUT" '.commands.typecheck.value' "./mvnw -B -ntp test-compile"
expect "maven root: format"             "$OUT" '.commands.format.value' "./mvnw -B -ntp spotless:check"
expect "maven root: lint"               "$OUT" '.commands.lint.value' "./mvnw -B -ntp checkstyle:check"
expect "maven root: build"              "$OUT" '.commands.build.value' "./mvnw -B -ntp -DskipTests package"
expect "maven root: wrapper provenance" "$OUT" '.commands.test.source | startswith("pom.xml test lifecycle (wrapper ./mvnw)")' true
expect "maven root: failsafe named, not drafted" "$OUT" '.commands.test.source | test("maven-failsafe-plugin — integration tests are not drafted")' true
expect "maven root: no JS package manager" "$OUT" '.packageManager.value' null

# Maven beside a Makefile: a target fills a check the build drafts nothing for, and the JVM
# command wins where both have one
RJ1B="$JV/ledger"; mkdir -p "$RJ1B"; mkrepo "$RJ1B" "git@github.com:acme/ledger.git" main
cp "$FIX/pom-plain.xml" "$RJ1B/pom.xml"; touch "$RJ1B/mvnw"; printf 'lint:\n\tshellcheck bin/*.sh\ntest:\n\t./mvnw test\n' > "$RJ1B/Makefile"
OUT="$("$DETECT" "$RJ1B")"
expect "maven + Makefile: packageManager stays make" "$OUT" '.packageManager.value' make
expect "maven + Makefile: lint from the Makefile"    "$OUT" '.commands.lint.value' "make lint"
expect "maven + Makefile: lint provenance"           "$OUT" '.commands.lint.source' "Makefile target lint"
expect "maven + Makefile: test is the JVM command"   "$OUT" '.commands.test.value' "./mvnw -B -ntp test"
expect "maven + Makefile: the test target is named"  "$OUT" '.commands.test.source | test("Makefile target test exists, not drafted")' true

# Gradle at the root: an undeclared plugin leaves its lane null
RJ2="$JV/billing"; mkdir -p "$RJ2"; mkrepo "$RJ2" "git@github.com:acme/billing.git" main
cp "$FIX/build-checkstyle-it.gradle.kts" "$RJ2/build.gradle.kts"; touch "$RJ2/gradlew"
OUT="$("$DETECT" "$RJ2")"
expect "gradle root: stack"     "$OUT" '.stacks[0].buildTool' gradle
expect "gradle root: test"      "$OUT" '.commands.test.value' "./gradlew test"
expect "gradle root: typecheck" "$OUT" '.commands.typecheck.value' "./gradlew compileJava compileTestJava"
expect "gradle root: lint"      "$OUT" '.commands.lint.value' "./gradlew checkstyleMain"
expect "gradle root: no spotless, no format" "$OUT" '.commands.format.value' null
expect "gradle root: build"     "$OUT" '.commands.build.value' "./gradlew assemble"
expect "gradle root: integrationTest named, not drafted" "$OUT" '.commands.test.source | test("integrationTest task — integration tests are not drafted")' true

# Gradle in backend/: run from the root through its own wrapper
RJ3="$JV/payroll"; mkdir -p "$RJ3/backend"; mkrepo "$RJ3" "git@github.com:acme/payroll.git" main
cp "$FIX/build-plain.gradle" "$RJ3/backend/build.gradle"; touch "$RJ3/backend/gradlew"
OUT="$("$DETECT" "$RJ3")"
expect "gradle backend/: stack dir" "$OUT" '.stacks | map("\(.dir) \(.buildTool)") | join(",")' "backend gradle"
expect "gradle backend/: test"      "$OUT" '.commands.test.value' "backend/gradlew -p backend test"
expect "gradle backend/: provenance" "$OUT" '.commands.test.source' "backend/build.gradle test task (wrapper backend/gradlew)"

# Maven beside a root package.json: the JVM parts come first, then the root scripts
RJ4="$JV/shipping"; mkdir -p "$RJ4"; mkrepo "$RJ4" "git@github.com:acme/shipping.git" main
cp "$FIX/pom-plain.xml" "$RJ4/pom.xml"; touch "$RJ4/mvnw" "$RJ4/package-lock.json"; cp "$FIX/package-bundled.json" "$RJ4/package.json"
OUT="$("$DETECT" "$RJ4")"
expect "bundled: packageManager stays the JS one" "$OUT" '.packageManager.value' npm
expect "bundled: test composed"   "$OUT" '.commands.test.value' "./mvnw -B -ntp test && npm run test"
expect "bundled: test provenance" "$OUT" '.commands.test.source' "pom.xml test lifecycle (wrapper ./mvnw) + package.json scripts.test"
expect "bundled: lint is the root script alone" "$OUT" '.commands.lint.value' "npm run lint"
expect "bundled: build composed"  "$OUT" '.commands.build.value' "./mvnw -B -ntp -DskipTests package && npm run build"

# The pom already runs the npm tests in its test phase, so the npm test part is left out
cp "$FIX/pom-frontend-test-phase.xml" "$RJ4/pom.xml"
OUT="$("$DETECT" "$RJ4")"
expect "bundled, npm bound to test: npm test left out" "$OUT" '.commands.test.value' "./mvnw -B -ntp test"
expect "bundled, npm bound to test: provenance says so" "$OUT" '.commands.test.source | test("package.json scripts.test left out: pom.xml binds frontend-maven-plugin to the test phase")' true
expect "bundled, npm bound to test: build keeps npm" "$OUT" '.commands.build.value' "./mvnw -B -ntp -DskipTests package && npm run build"

# Gradle's node plugin hooked to the test task: the same rule
rm "$RJ4/pom.xml" "$RJ4/mvnw"; cp "$FIX/build-node-test-hook.gradle" "$RJ4/build.gradle"; touch "$RJ4/gradlew"
OUT="$("$DETECT" "$RJ4")"
expect "bundled gradle, node hooked to test: npm test left out" "$OUT" '.commands.test.value' "./gradlew test"
expect "bundled gradle, node hooked to test: lint keeps npm" "$OUT" '.commands.lint.value' "npm run lint"

# A test hook that is not a node-gradle task keeps the npm test part
printf "plugins {\n    id 'java'\n    id 'com.github.node-gradle.node' version '7.1.0'\n}\n\ntest.finalizedBy jacocoTestReport\n" > "$RJ4/build.gradle"
OUT="$("$DETECT" "$RJ4")"
expect "bundled gradle, non-node test hook: npm test kept" "$OUT" '.commands.test.value' "./gradlew test && npm run test"
expect "bundled gradle, non-node test hook: no hook claimed" "$OUT" '.commands.test.source | test("hooks")' false

# A React Native shape: an Android Gradle build in android/ is no JVM stack, so the draft is the JS one alone
RJ7="$JV/fieldapp"; mkdir -p "$RJ7/android"; mkrepo "$RJ7" "git@github.com:acme/fieldapp.git" main
cp "$FIX/package-bundled.json" "$RJ7/package.json"; touch "$RJ7/package-lock.json" "$RJ7/android/gradlew" "$RJ7/android/settings.gradle"
cp "$FIX/build-android-root.gradle" "$RJ7/android/build.gradle"
OUT="$("$DETECT" "$RJ7")"
expect "android/ gradle: no stacks"           "$OUT" '.stacks | length' 0
expect "android/ gradle: test is the JS one"  "$OUT" '.commands.test.value' "npm run test"
expect "android/ gradle: typecheck untouched" "$OUT" '.commands.typecheck.value' null
expect "android/ gradle: build is the JS one" "$OUT" '.commands.build.value' "npm run build"
cp "$FIX/build-android-module.gradle.kts" "$RJ7/android/build.gradle.kts"; mv "$RJ7/android/build.gradle" "$RJ7/android/b.txt"
OUT="$("$DETECT" "$RJ7")"
expect "android/ gradle, Kotlin DSL catalog alias: no stacks" "$OUT" '.stacks | length' 0

# A Flutter shape: the Android plugin is declared only in android/settings.gradle.kts
RJ9="$JV/fieldmap"; mkdir -p "$RJ9/android"; mkrepo "$RJ9" "git@github.com:acme/fieldmap.git" main
touch "$RJ9/pubspec.yaml" "$RJ9/android/gradlew"; printf 'allprojects {\n    repositories { google() }\n}\n' > "$RJ9/android/build.gradle.kts"
cp "$FIX/settings-android.gradle.kts" "$RJ9/android/settings.gradle.kts"
OUT="$("$DETECT" "$RJ9")"
expect "android/ gradle declared in settings: no stacks" "$OUT" '.stacks | length' 0
expect "android/ gradle declared in settings: no test"   "$OUT" '.commands.test.value' null

# A subdirectory wrapper that finds .mvn/ from the working directory cannot run from the root
RJ8="$JV/archive"; mkdir -p "$RJ8/server"; mkrepo "$RJ8" "git@github.com:acme/archive.git" main
cp "$FIX/pom-plain.xml" "$RJ8/server/pom.xml"
# shellcheck disable=SC2016  # the literal text of the old wrapper's call
printf '%s\n' 'BASE_DIR=`find_maven_basedir "$(pwd)"`' > "$RJ8/server/mvnw"
OUT="$("$DETECT" "$RJ8")"
expect "pwd-based subdirectory wrapper: system mvn" "$OUT" '.commands.test.value' "mvn -f server/pom.xml -B -ntp test"
expect "pwd-based subdirectory wrapper: provenance" "$OUT" '.commands.test.source | test("server/mvnw finds .mvn/ from the working directory")' true

# No wrapper: the system binary is drafted and the provenance says so
RJ5="$JV/catalog"; mkdir -p "$RJ5/server"; mkrepo "$RJ5" "git@github.com:acme/catalog.git" main
cp "$FIX/pom-plain.xml" "$RJ5/server/pom.xml"
OUT="$("$DETECT" "$RJ5")"
expect "no wrapper: system mvn" "$OUT" '.commands.test.value' "mvn -f server/pom.xml -B -ntp test"
expect "no wrapper: provenance" "$OUT" '.commands.test.source' "server/pom.xml test lifecycle (no wrapper: system mvn)"

# An -api / -ui sibling pair: the api's Maven build is drafted and the ui is a candidate
JP="$TMP/jvmpair"; mkdir -p "$JP/invoices-ui/.git"
RJ6="$JP/invoices-api"; mkdir -p "$RJ6"; mkrepo "$RJ6" "git@github.com:acme/invoices-api.git" main
cp "$FIX/pom-plain.xml" "$RJ6/pom.xml"; touch "$RJ6/mvnw"
OUT="$("$DETECT" "$RJ6")"
expect "api/ui pair: maven stack" "$OUT" '.stacks[0].buildTool' maven
expect "api/ui pair: test"        "$OUT" '.commands.test.value' "./mvnw -B -ntp test"
expect "api/ui pair: ui candidate" "$OUT" '.topology.siblingCandidates[0]' "../invoices-ui"

# A JS-only repo carries no stacks entry
expect "JS-only repo: no stacks" "$OUT2" '.stacks | length' 0

if [[ "$FAILS" -gt 0 ]]; then echo "detect selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "detect selftest: all green"
