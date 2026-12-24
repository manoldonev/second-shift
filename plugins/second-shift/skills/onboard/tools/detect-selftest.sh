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
export DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1 DETECT_SKIP_COREPACK=1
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

# Case 3b: name-unrelated be/fe sibling pair — the same-base-name loop above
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

# Case 6: `claude mcp list` FAILING is not evidence of "no Atlassian MCP". A github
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

# A frontend in a subdirectory. Each repo sits alone in its own dir, so the sibling scan sees no other.
SD="$TMP/subdir"
STACK_LIST='.stacks | map("\(.kind) \(.dir) \(.buildTool)") | join(",")'
subrepo() { # $1 name → makes $SD/<name>/<name> and sets R
  R="$SD/$1/$1"; mkdir -p "$R"; mkrepo "$R" "git@github.com:acme/$1.git" main
}
scripts() { # $1 dir under $R, $2 scripts object, $3 other fields → writes its package.json
  mkdir -p "$R/$1"; jq -n --argjson s "$2" --argjson o "${3:-"{}"}" '{scripts: $s} + $o' > "$R/$1/package.json"
}

# Gradle backend/ beside npm frontend/
subrepo clinic; mkdir -p "$R/backend"
cp "$FIX/build-plain.gradle" "$R/backend/build.gradle"; touch "$R/backend/gradlew"
scripts frontend '{"test":"vitest run","lint":"eslint ."}'; touch "$R/frontend/package-lock.json"
OUT="$("$DETECT" "$R")"
expect "gradle + npm: test composed" "$OUT" '.commands.test.value' "backend/gradlew -p backend test && npm --prefix frontend run test"
expect "gradle + npm: test source"   "$OUT" '.commands.test.source' "backend/build.gradle test task (wrapper backend/gradlew) + frontend/package.json scripts.test"
expect "gradle + npm: lint is the frontend alone" "$OUT" '.commands.lint.value' "npm --prefix frontend run lint"
expect "gradle + npm: stacks"        "$OUT" "$STACK_LIST" "jvm backend gradle,js frontend npm"
expect "gradle + npm: packageManager" "$OUT" '.packageManager | "\(.value) \(.source)"' "npm frontend/package-lock.json"
expect "gradle + npm: monorepo"      "$OUT" '.topology.value' monorepo
expect "gradle + npm: topology source" "$OUT" '.topology.source' "backend/build.gradle + frontend/package.json"
rm "$R/frontend/package-lock.json"
OUT="$("$DETECT" "$R")"
expect "no lockfile: npm"            "$OUT" '.packageManager | "\(.value) \(.source)"' "npm frontend/package.json (no lockfile)"
expect "no lockfile: stacks"         "$OUT" "$STACK_LIST" "jvm backend gradle,js frontend npm"
mkdir -p "$SD/clinic/clinic-api"; cp -R "$R/." "$SD/clinic/clinic-api"; mkdir -p "$SD/clinic/clinic-ui/.git"
OUT="$("$DETECT" "$SD/clinic/clinic-api")"
expect "sibling checkout wins over the subdirectory frontend" "$OUT" '.topology.value' "be-fe-pair-candidate"
expect "sibling checkout: the frontend is still drafted" "$OUT" '.commands.lint.value' "npm --prefix frontend run lint"

# Maven server/ beside yarn web/, with scripts that rewrite files
subrepo depot; mkdir -p "$R/server"; cp "$FIX/pom-plain.xml" "$R/server/pom.xml"; touch "$R/server/mvnw"
scripts web '{"test":"jest","lint":"eslint . --fix","lint:check":"eslint .","format":"prettier --write .","format:check":"prettier --check ."}'
touch "$R/web/yarn.lock"
OUT="$("$DETECT" "$R")"
expect "maven + yarn: test composed" "$OUT" '.commands.test.value' "server/mvnw -f server/pom.xml -B -ntp test && yarn --cwd web test"
expect "maven + yarn: lint:check"    "$OUT" '.commands.lint | "\(.value) \(.source)"' "yarn --cwd web lint:check web/package.json scripts.lint:check (scripts.lint runs --fix)"
expect "maven + yarn: format:check"  "$OUT" '.commands.format | "\(.value) \(.source)"' "yarn --cwd web format:check web/package.json scripts.format:check (scripts.format runs --write)"
expect "maven + yarn: packageManager" "$OUT" '.packageManager | "\(.value) \(.source)"' "yarn web/yarn.lock"
scripts web '{"lint":"eslint . --fix","format":"prettier --write ."}'
OUT="$("$DETECT" "$R")"
expect "subdirectory --fix is flagged"   "$OUT" '.commands.lint.source' "web/package.json scripts.lint — it runs --fix; give lint a non-mutating command"
expect "subdirectory --write is flagged" "$OUT" '.commands.format.source' "web/package.json scripts.format — it runs --write; give format a non-mutating command"

# A pnpm ui/ with no JVM build
subrepo studio; scripts ui '{"lint":"eslint ."}'; touch "$R/ui/pnpm-lock.yaml"
OUT="$("$DETECT" "$R")"
expect "pnpm ui/: lint"   "$OUT" '.commands.lint.value' "pnpm -C ui lint"
expect "pnpm ui/: stacks" "$OUT" "$STACK_LIST" "js ui pnpm"
expect "pnpm ui/: topology source" "$OUT" '.topology.source' "ui/package.json"
scripts ui '{"lint":"eslint ."}' '{"packageManager":"pnpm@9.12.3"}'
OUT="$("$DETECT" "$R")"
expect "pnpm pin in the source" "$OUT" '.commands.lint.source | test("pins pnpm@9.12.3, which is not used: Corepack is not installed here")' true
rm "$R/ui/pnpm-lock.yaml"; touch "$R/ui/yarn.lock"
scripts ui '{"lint":"eslint . --fix"}' '{"packageManager":"yarn@4.10.3"}'
OUT="$("$DETECT" "$R")"
expect "yarn pin in the source, beside the --fix flag" "$OUT" '.commands.lint.source | test("it runs --fix.*pins yarn@4.10.3, which is not used: Corepack is not installed here")' true
printf 'not json' > "$R/ui/package.json"
OUT="$("$DETECT" "$R")"
expect "unparsable manifest: no command, still read" "$OUT" '"\(.commands.lint.value) \(.stacks | length) \(.topology.value)"' "null 1 monorepo"

# The root package.json decides whether the subdirectories are read
subrepo hub; scripts frontend '{"lint":"eslint .","test":"vitest run"}'
scripts . '{"lint":"eslint ."}'
OUT="$("$DETECT" "$R")"
expect "root with a read script: root alone" "$OUT" '"\(.commands.lint.value) \(.commands.test.value) \(.stacks | length) \(.topology.value)"' "npm run lint null 0 standalone"
expect "root with a read script: the other is named" "$OUT" '.topology.source | test("not read, because the root package.json is read alone: frontend/package.json")' true
scripts . '{"prepare":"husky"}' '{"workspaces":["frontend"]}'
OUT="$("$DETECT" "$R")"
expect "root with workspaces: root alone" "$OUT" '"\(.commands.lint.value) \(.stacks | length) \(.topology.value)"' "null 0 monorepo"
expect "root with workspaces: the other is named" "$OUT" '.topology.source | test("not read, because the root package.json is read alone: frontend/package.json")' true
scripts . '{"prepare":"husky","test":"echo \"Error: no test specified\" && exit 1"}'; touch "$R/yarn.lock"
OUT="$("$DETECT" "$R")"
expect "root with neither: frontend drafted" "$OUT" '.commands.test.value' "npm --prefix frontend run test"
expect "root with neither: monorepo"         "$OUT" '.topology.value' monorepo
expect "root with neither: packageManager stays the root's" "$OUT" '.packageManager | "\(.value) \(.source)"' "yarn yarn.lock"
scripts . '{"prepare":"husky"}' '{"workspaces":[]}'
OUT="$("$DETECT" "$R")"
expect "root with an empty workspaces list: frontend drafted" "$OUT" '.commands.test.value' "npm --prefix frontend run test"

# Several manifests, and the directories that do not count
subrepo suite; scripts admin '{"test":"jest"}'; scripts web '{"test":"vitest run"}'; touch "$R/web/yarn.lock"
scripts dist '{"test":"x"}'; scripts .cache '{"test":"x"}'; scripts e2e '{"test":"playwright test"}'; printf 'dist/\n' > "$R/.gitignore"
OUT="$("$DETECT" "$R")"
expect "two manifests: joined in directory order" "$OUT" '.commands.test.value' "npm --prefix admin run test && yarn --cwd web test"
expect "two manifests: stacks"         "$OUT" "$STACK_LIST" "js admin npm,js web yarn"
expect "two manifests: packageManager" "$OUT" '.packageManager | "\(.value) \(.source)"' "npm admin/package.json (no lockfile)"
expect "two manifests: e2e/ is named, the others are not" "$OUT" '.topology.source' "admin/package.json + web/package.json; not read, because the directory name is test-only: e2e/package.json"

# A root Makefile
subrepo kiosk; scripts frontend '{"test":"vitest run","lint":"eslint ."}'; printf 'test:\n\tpytest\n' > "$R/Makefile"
OUT="$("$DETECT" "$R")"
expect "Makefile: its target keeps the check" "$OUT" '.commands.test.value' "make test"
expect "Makefile: the script left out is named" "$OUT" '.commands.test.source' "Makefile target test; not drafted, because the Makefile target runs instead: frontend/package.json scripts.test"
expect "Makefile: a check with no target"  "$OUT" '.commands.lint | "\(.value) \(.source)"' "npm --prefix frontend run lint frontend/package.json scripts.lint"
expect "Makefile: packageManager"          "$OUT" '.packageManager | "\(.value) \(.source)"' "make Makefile"
mkdir "$R/backend"; cp "$FIX/build-plain.gradle" "$R/backend/build.gradle"; touch "$R/backend/gradlew"
OUT="$("$DETECT" "$R")"
expect "Makefile + JVM: the script joins the JVM command" "$OUT" '.commands.test.value' "backend/gradlew -p backend test && npm --prefix frontend run test"
expect "Makefile + JVM: the target is named" "$OUT" '.commands.test.source | test("Makefile target test exists, not drafted: the JVM command runs instead")' true

# A root pom that already runs the npm tests
subrepo portal; cp "$FIX/pom-frontend-test-phase.xml" "$R/pom.xml"; touch "$R/mvnw"
scripts frontend '{"test":"vitest run","lint":"eslint ."}'; scripts admin '{"lint":"eslint ."}'
OUT="$("$DETECT" "$R")"
expect "npm in the pom's test phase, one test script: left out" "$OUT" '.commands.test.value' "./mvnw -B -ntp test"
expect "npm in the pom's test phase, one test script: source"   "$OUT" '.commands.test.source | test("frontend/package.json scripts.test left out: pom.xml binds frontend-maven-plugin to the test phase")' true
expect "npm in the pom's test phase: lint stays" "$OUT" '.commands.lint.value' "npm --prefix admin run lint && npm --prefix frontend run lint"
scripts admin '{"test":"jest"}'
OUT="$("$DETECT" "$R")"
expect "npm in the pom's test phase, two test scripts: both stay" "$OUT" '.commands.test.value' "./mvnw -B -ntp test && npm --prefix admin run test && npm --prefix frontend run test"

# A directory name that needs quoting reaches the package manager as one argument
subrepo atlas; scripts "my app" '{"lint":"eslint ."}'
printf '#!/bin/sh\nprintf "[%%s]" "$@"\n' > "$STUBS/npm"; chmod +x "$STUBS/npm"
OUT="$("$DETECT" "$R")"
GOT="$(PATH="$STUBS:$PATH" bash -c "$(jq -r '.commands.lint.value // "echo null"' <<< "$OUT")")"
check "quoted directory name (got '$GOT')" "$([[ "$GOT" == "[--prefix][my app][run][lint]" ]] && echo 0 || echo 1)"
expect "quoted directory name: stacks keeps it plain" "$OUT" '.stacks[0].dir' "my app"
subrepo harbor; mkdir -p "$R/my api" "$R/my server"
cp "$FIX/build-plain.gradle" "$R/my api/build.gradle"; cp "$FIX/pom-plain.xml" "$R/my server/pom.xml"
cp "$STUBS/npm" "$R/my api/gradlew"; cp "$STUBS/npm" "$R/my server/mvnw"
scripts "my app" '{"test":"vitest run","typecheck":"tsc","build":"vite build"}'
quoted_run() { # $1 lane → what the wrappers and npm receive when a shell runs its command at the repo root
  (cd "$R" && PATH="$STUBS:$PATH" bash -c "$(jq -r --arg l "$1" '.commands[$l].value // "echo null"' <<< "$OUT")" 2>&1) || true
}
OUT="$("$DETECT" "$R")"
GOT="$(quoted_run test)"
check "quoted JVM directory names: test (got '$GOT')" "$([[ "$GOT" == "[-p][my api][test][-f][my server/pom.xml][-B][-ntp][test][--prefix][my app][run][test]" ]] && echo 0 || echo 1)"
GOT="$(quoted_run typecheck)"
check "quoted JVM directory names: typecheck (got '$GOT')" "$([[ "$GOT" == "[-p][my api][compileJava][compileTestJava][-f][my server/pom.xml][-B][-ntp][test-compile][--prefix][my app][run][typecheck]" ]] && echo 0 || echo 1)"
GOT="$(quoted_run build)"
check "quoted JVM directory names: build (got '$GOT')" "$([[ "$GOT" == "[-p][my api][assemble][-f][my server/pom.xml][-B][-ntp][-DskipTests][package][--prefix][my app][run][build]" ]] && echo 0 || echo 1)"
expect "quoted JVM directory names: stacks keeps them plain" "$OUT" "$STACK_LIST" "jvm my api gradle,jvm my server maven,js my app npm"
expect "quoted JVM directory names: the source keeps them plain" "$OUT" '.commands.test.source' "my api/build.gradle test task (wrapper my api/gradlew) + my server/pom.xml test lifecycle (wrapper my server/mvnw) + my app/package.json scripts.test"

expect "quoted JVM directory names: double quotes" "$OUT" '.commands.test.value' '"my api/gradlew" -p "my api" test && "my server/mvnw" -f "my server/pom.xml" -B -ntp test && npm --prefix "my app" run test'
expect "quoted JVM directory names: no backslash in a command" "$OUT" '[.commands[].value | strings | select(contains("\\"))] | length' 0

# `run`: the start of each command that reaches a stack from the repo root, quoted as the drafted commands are
RUNS='.stacks | map(.run) | join("|")'
expect "run: quoted directory names" "$OUT" "$RUNS" '"my api/gradlew" -p "my api"|"my server/mvnw" -f "my server/pom.xml" -B -ntp|npm --prefix "my app" run'
subrepo quay; scripts "my web" '{"test":"vitest run"}'; scripts "my zone" '{"test":"vitest run"}'; touch "$R/my web/yarn.lock" "$R/my zone/pnpm-lock.yaml"
OUT="$("$DETECT" "$R")"
expect "yarn and pnpm: double quotes" "$OUT" '.commands.test.value' 'yarn --cwd "my web" test && pnpm -C "my zone" test'
expect "run: yarn and pnpm, double quotes" "$OUT" "$RUNS" 'yarn --cwd "my web"|pnpm -C "my zone"'

# Double quotes protect the first group of names and not the second, which keeps the escaped form.
odd_name() { # $1 directory name → what gradlew receives when a shell runs the drafted test command; sets CMD
  subrepo odd; mkdir -p "$R/$1"; cp "$FIX/build-plain.gradle" "$R/$1/build.gradle"; cp "$STUBS/npm" "$R/$1/gradlew"
  OUT="$("$DETECT" "$R")"; CMD="$(jq -r '.commands.test.value // "echo null"' <<< "$OUT")"
  GOT="$(cd "$R" && bash -c "$CMD" 2>&1)" || true
  rm -rf "$R"
}
for n in "it's" "a & b" "hi!" "a (b), c"; do
  odd_name "$n"
  check "odd name $n: double quotes, one word (got '$CMD' '$GOT')" "$([[ "$CMD" == "\"$n/gradlew\" -p \"$n\" test" && "$GOT" == "[-p][$n][test]" ]] && echo 0 || echo 1)"
done
# shellcheck disable=SC2016  # literal directory names
for n in 'my $HOME' 'a `b`' 'a "b"' 'a\b' $'a\tb'; do
  odd_name "$n"; printf -v q '%q' "$n"
  check "odd name $q: escaped, one word (got '$CMD' '$GOT')" "$([[ "$CMD" == "$q/gradlew -p $q test" && "$GOT" == "[-p][$n][test]" ]] && echo 0 || echo 1)"
done
expect "run: maven root, wrapper"     "$("$DETECT" "$RJ1")" "$RUNS" "./mvnw -B -ntp"
expect "run: gradle root, wrapper"    "$("$DETECT" "$RJ2")" "$RUNS" "./gradlew"
expect "run: gradle backend/, wrapper" "$("$DETECT" "$RJ3")" "$RUNS" "backend/gradlew -p backend"
expect "run: maven server/, no wrapper" "$("$DETECT" "$RJ5")" "$RUNS" "mvn -f server/pom.xml -B -ntp"
expect "run: maven server/, old wrapper" "$("$DETECT" "$RJ8")" "$RUNS" "mvn -f server/pom.xml -B -ntp"
rm "$RJ1/mvnw" "$RJ2/gradlew" "$RJ3/backend/gradlew"
expect "run: maven root, no wrapper"  "$("$DETECT" "$RJ1")" "$RUNS" "mvn -B -ntp"
expect "run: gradle root, no wrapper" "$("$DETECT" "$RJ2")" "$RUNS" "gradle"
expect "run: gradle backend/, no wrapper" "$("$DETECT" "$RJ3")" "$RUNS" "gradle -p backend"
touch "$RJ5/server/mvnw"
expect "run: maven server/, wrapper"  "$("$DETECT" "$RJ5")" "$RUNS" "server/mvnw -f server/pom.xml -B -ntp"
subrepo trio; scripts a '{}'; scripts b '{}'; scripts c '{}'; touch "$R/b/yarn.lock" "$R/c/pnpm-lock.yaml"
expect "run: npm, yarn and pnpm, with no script" "$("$DETECT" "$R")" "$RUNS" "npm --prefix a run|yarn --cwd b|pnpm -C c"

# A pinned yarn or pnpm version, with a stub `corepack` that prints its words
COREPACK_STUB="$TMP/corepack-stub"; mkdir -p "$COREPACK_STUB"; cp "$STUBS/npm" "$COREPACK_STUB/corepack"
corepack_detect() { PATH="$COREPACK_STUB:$PATH" DETECT_SKIP_COREPACK='' "$DETECT" "$R"; }
ALL_SCRIPTS='{"lint":"eslint .","typecheck":"tsc","test":"vitest run","build":"vite build","format":"prettier --check ."}'
COMMANDS='.commands | [.lint, .typecheck, .test, .build, .format] | map(.value) | join("|")'
NOTE_NEW=': each machine that runs this command needs Corepack, and the command must change when the pin changes, which /second-shift:doctor reports)'

subrepo pinned; scripts ui "$ALL_SCRIPTS" '{"packageManager":"pnpm@9.12.3+sha512.abc123"}'; touch "$R/ui/pnpm-lock.yaml"
PNPM_UI="corepack pnpm@9.12.3+sha512.abc123 -C ui"
OUT="$(corepack_detect)"
expect "pnpm pin with a hash: each command" "$OUT" "$COMMANDS" "$PNPM_UI lint|$PNPM_UI typecheck|$PNPM_UI test|$PNPM_UI build|$PNPM_UI format"
expect "pnpm pin with a hash: run"          "$OUT" "$RUNS" "$PNPM_UI"
expect "pnpm pin with a hash: the source has no hash" "$OUT" '.commands.test.source' "ui/package.json scripts.test (ui/package.json pins pnpm@9.12.3$NOTE_NEW"
expect "pnpm pin with a hash: the manager stays pnpm" "$OUT" '"\(.packageManager.value) \(.stacks[0].buildTool)"' "pnpm pnpm"

scripts web '{"lint":"eslint . --fix","lint:check":"eslint .","typecheck":"tsc","test":"jest","build":"vite build","format":"prettier --write ."}' '{"packageManager":"yarn@4.10.3"}'
touch "$R/web/yarn.lock"
YARN_WEB="corepack yarn@4.10.3 --cwd web"
OUT="$(corepack_detect)"
expect "two pinned directories: each joined command, as exact text" "$OUT" "$COMMANDS" \
  "$PNPM_UI lint && $YARN_WEB lint:check|$PNPM_UI typecheck && $YARN_WEB typecheck|$PNPM_UI test && $YARN_WEB test|$PNPM_UI build && $YARN_WEB build|$PNPM_UI format && $YARN_WEB format"
expect "two pinned directories: run" "$OUT" "$RUNS" "$PNPM_UI|$YARN_WEB"
expect "yarn pin: the source, beside the --fix part"   "$OUT" '.commands.lint.source | split(" + ")[1]' "web/package.json scripts.lint:check (scripts.lint runs --fix) (web/package.json pins yarn@4.10.3$NOTE_NEW"
expect "yarn pin: the source, beside the --write flag" "$OUT" '.commands.format.source | split(" + ")[1]' "web/package.json scripts.format — it runs --write; give format a non-mutating command (web/package.json pins yarn@4.10.3$NOTE_NEW"
GOT="$(cd "$R" && PATH="$COREPACK_STUB:$PATH" bash -c "$(jq -r '.commands.test.value' <<< "$OUT")" 2>&1)" || true
check "two pinned directories: a shell gives corepack the pin, the directory and the script (got '$GOT')" \
  "$([[ "$GOT" == "[pnpm@9.12.3+sha512.abc123][-C][ui][test][yarn@4.10.3][--cwd][web][test]" ]] && echo 0 || echo 1)"

mkdir -p "$R/backend"; cp "$FIX/build-plain.gradle" "$R/backend/build.gradle"; touch "$R/backend/gradlew"
expect "gradle beside two pinned directories" "$(corepack_detect)" '.commands.test.value' "backend/gradlew -p backend test && $PNPM_UI test && $YARN_WEB test"
rm -r "$R/backend"; mkdir -p "$R/server"; cp "$FIX/pom-plain.xml" "$R/server/pom.xml"; touch "$R/server/mvnw"
expect "maven beside two pinned directories" "$(corepack_detect)" '.commands.test.value' "server/mvnw -f server/pom.xml -B -ntp test && $PNPM_UI test && $YARN_WEB test"

subrepo pinnedspace; scripts "my web" '{"test":"jest"}' '{"packageManager":"yarn@4.0.0-rc.42"}'; touch "$R/my web/yarn.lock"
expect "a prerelease pin and a quoted directory" "$(corepack_detect)" '.commands.test.value' 'corepack yarn@4.0.0-rc.42 --cwd "my web" test'

subrepo unpinned; touch "$R/README.md"
scripts a '{"test":"jest"}' '{"packageManager":"npm@10.2.0"}'; touch "$R/a/package-lock.json"
scripts b '{"test":"jest"}'; touch "$R/b/yarn.lock"; scripts c '{"test":"jest"}'; touch "$R/c/pnpm-lock.yaml"
OUT="$(corepack_detect)"
expect "an npm pin, and yarn and pnpm with no pin: the plain commands" "$OUT" '.commands.test.value' "npm --prefix a run test && yarn --cwd b test && pnpm -C c test"
expect "an npm pin, and yarn and pnpm with no pin: run" "$OUT" "$RUNS" "npm --prefix a run|yarn --cwd b|pnpm -C c"
expect "an npm pin, and yarn and pnpm with no pin: no note" "$OUT" '.commands.test.source' "a/package.json scripts.test + b/package.json scripts.test + c/package.json scripts.test"

unused_pin() { # $1 lockfile, $2 pin, $3 the pin in the source, $4 the reason, $5 yes when Corepack is skipped
  local call="npm --prefix ui run"
  subrepo unused; scripts ui '{"test":"jest"}' "$(jq -n --arg p "$2" '{packageManager: $p}')"; touch "$R/ui/$1"
  case "$1" in yarn.lock) call="yarn --cwd ui" ;; pnpm-lock.yaml) call="pnpm -C ui" ;; esac
  if [[ -n "${5:-}" ]]; then OUT="$(PATH="$COREPACK_STUB:$PATH" "$DETECT" "$R")"; else OUT="$(corepack_detect)"; fi
  rm -rf "$R"
  expect "unused pin $2 beside $1${5:+, no Corepack}: the plain command and run" "$OUT" '"\(.commands.test.value)|\(.stacks[0].run)"' "$call test|$call"
  expect "unused pin $2 beside $1${5:+, no Corepack}: the reason" "$OUT" '.commands.test.source' \
    "ui/package.json scripts.test (ui/package.json pins $3, which is not used: $4)"
}
unused_pin pnpm-lock.yaml "pnpm@9.12.3+sha512.abc" "pnpm@9.12.3" "Corepack is not installed here" yes
for p in "pnpm@^9" "pnpm@9" "pnpm@latest" "pnpm" "9.12.3" "pnpm@9.12.3;id" "pnpm@09.1.2"; do
  unused_pin pnpm-lock.yaml "$p" "$p" "it is not an exact version"
done
unused_pin pnpm-lock.yaml "pnpm@^9" "pnpm@^9" "it is not an exact version" yes
unused_pin yarn.lock "pnpm@9.12.3+sha512.abc" "pnpm@9.12.3" "ui/yarn.lock gives yarn"
unused_pin yarn.lock "pnpm@^9" "pnpm@^9" "ui/yarn.lock gives yarn"
unused_pin yarn.lock "pnpm@9.12.3" "pnpm@9.12.3" "ui/yarn.lock gives yarn" yes
unused_pin package-lock.json "yarn@4.10.3+sha512.abc" "yarn@4.10.3" "ui/package-lock.json gives npm"
unused_pin package-lock.json "pnpm@^9" "pnpm@^9" "ui/package-lock.json gives npm" yes
unused_pin no-lockfile "yarn@4.10.3" "yarn@4.10.3" "ui/package.json (no lockfile) gives npm"

# A build more than one folder down
BARE='.undraftedBuilds | map("\(.dir) \(.buildTool) \(.buildFile)") | join(",")'
put() { # $1 fixture, or - for an empty file, $2 path under $R
  mkdir -p "$(dirname "$R/$2")"
  if [[ "$1" == - ]]; then touch "$R/$2"; else cp "$FIX/$1" "$R/$2"; fi
}
subrepo deep; scripts . '{"test":"vitest run","typecheck":"tsc"}'
put build-plain.gradle apps/api/build.gradle; put - apps/api/gradlew; put build-plain.gradle apps/api/core/build.gradle
OUT="$("$DETECT" "$R")"
expect "deep gradle: test is ahead of the npm one"      "$OUT" '.commands.test.value' "apps/api/gradlew -p apps/api test && npm run test"
expect "deep gradle: typecheck is ahead of the npm one" "$OUT" '.commands.typecheck.value' "apps/api/gradlew -p apps/api compileJava compileTestJava && npm run typecheck"
expect "deep gradle: one stack, and no module"          "$OUT" "$STACK_LIST" "jvm apps/api gradle"
expect "deep gradle: nothing undrafted"                 "$OUT" '.undraftedBuilds | tojson' "[]"
rm "$R/apps/api/gradlew"; put - mvnw
OUT="$("$DETECT" "$R")"
expect "deep gradle, no wrapper of its tool: only npm is drafted" "$OUT" '.commands.test.value' "npm run test"
expect "deep gradle, no wrapper: no stack"             "$OUT" "$STACK_LIST" ""
expect "deep gradle, no wrapper: listed, no module"    "$OUT" "$BARE" "apps/api gradle apps/api/build.gradle"
expect "deep gradle, no wrapper: the reason"           "$OUT" '.undraftedBuilds[0].reason' "no gradlew beside the build or at the repo root"
put - gradlew
OUT="$("$DETECT" "$R")"
expect "deep gradle, root wrapper" "$OUT" '.commands.test.value' "./gradlew -p apps/api test && npm run test"
expect "deep gradle, root wrapper: the source" "$OUT" '.commands.test.source | startswith("apps/api/build.gradle test task (wrapper ./gradlew at the repo root)")' true

# Several builds, at several depths. git tracks one of them, and ignores another.
subrepo fleet; put pom-plain.xml server/pom.xml; put pom-plain.xml a/b/c/pom.xml; put pom-plain.xml a/b-x/pom.xml; put pom-plain.xml a/b/c/d/pom.xml
put - mvnw; put pom-plain.xml out/x/pom.xml; put pom-plain.xml gen/pom.xml; printf 'out/\ngen/\n' > "$R/.gitignore"; git -C "$R" add a/b/c/pom.xml
put pom-plain.xml e2e/api/pom.xml; put pom-plain.xml apps/Fixtures/x/pom.xml; put pom-plain.xml tests/pom.xml
OUT="$("$DETECT" "$R")"
expect "several builds: the outermost ones, no ignored or deep test-only one" "$OUT" "$STACK_LIST" "jvm server maven,jvm tests maven,jvm a/b-x maven,jvm a/b/c maven"
expect "several builds: the root wrapper with -f" "$OUT" '.stacks[0].run' "./mvnw -f server/pom.xml -B -ntp"
# shellcheck disable=SC2016  # the literal text of the old wrapper's call
printf '%s\n' 'BASE_DIR=`find_maven_basedir "$(pwd)"`' > "$R/a/b/c/mvnw"
expect "a deep pwd-based wrapper: system mvn" "$("$DETECT" "$R")" '.stacks[3].run' "mvn -f a/b/c/pom.xml -B -ntp"

# Below an Android build: its modules, and a build of its own
subrepo rover; put build-android-root.gradle mobile/android/build.gradle; put - gradlew
put build-plain.gradle mobile/android/lib/build.gradle; put build-plain.gradle mobile/android/tool/build.gradle; put - mobile/android/tool/settings.gradle
put pom-plain.xml mobile/android/server/pom.xml
OUT="$("$DETECT" "$R")"
expect "below an Android build: only a pom or a build with its own settings" "$OUT" "$STACK_LIST" "jvm mobile/android/tool gradle"
expect "below an Android build: the pom has no wrapper" "$OUT" "$BARE" "mobile/android/server maven mobile/android/server/pom.xml"

# The same one folder below an Android build at the root
subrepo native; put build-android-root.gradle build.gradle; put - gradlew; put build-plain.gradle core/build.gradle
put build-plain.gradle tool/build.gradle; put - tool/settings.gradle; put pom-plain.xml server/pom.xml
expect "a module one folder below a root Android build is no stack" "$("$DETECT" "$R")" "$STACK_LIST" "jvm server maven,jvm tool gradle"

# A root pom that runs the npm `build` script itself
EXEC_CONF=""; PLUGIN_CONF=""
frontend_pom() { # $1 goal, $2 arguments, $3 phase element, $4 and $5 what wraps the plugin → prints a pom
  printf '<project>\n<build>\n<plugins><plugin><artifactId>x</artifactId></plugin></plugins>\n%s<plugins><plugin>\n<artifactId>frontend-maven-plugin</artifactId>\n<executions>\n' "${4:-}"
  printf '<execution><goals><goal>npm</goal></goals><configuration><arguments>ci</arguments></configuration></execution>\n'
  printf '<execution>\n<goals>\n<goal>%s</goal>\n</goals>\n%s\n<configuration>\n<arguments>\n  %s\n</arguments>%s\n</configuration>\n</execution>\n' "$1" "$3" "$2" "$EXEC_CONF"
  printf '</executions>\n%s</plugin></plugins>%s\n</build>\n</project>\n' "${PLUGIN_CONF:+<configuration>$PLUGIN_CONF</configuration>}" "${5:-}"
}
subrepo bundle; put - mvnw; scripts . '{"build":"vite build"}'
MVN_BUILD="./mvnw -B -ntp -DskipTests package"
npm_build() { # $1 label, $2 the drafted build, $3.. the arguments of frontend_pom
  local label="$1" want="$2"; shift 2
  frontend_pom "$@" > "$R/pom.xml"; OUT="$("$DETECT" "$R")"
  expect "npm build in the pom, $label" "$OUT" '.commands.build.value' "$want"
  expect "npm build in the pom, $label: the source asks for a check only when the npm part stays" "$OUT" \
    '.commands.build.source | endswith("; pom.xml names frontend-maven-plugin, so it can build the frontend too: check it, and remove the npm part when it does")' \
    "$([[ "$want" == *" && "* ]] && echo true || echo false)"
}
npm_build "at package" "$MVN_BUILD" npm "run build" "<phase>package</phase>"
expect "npm build in the pom: the source says why" "$OUT" '.commands.build.source' \
  "pom.xml package, tests skipped (wrapper ./mvnw); package.json scripts.build left out: frontend-maven-plugin in pom.xml runs the build script in the package phase, so the frontend is built once"
npm_build "no phase" "$MVN_BUILD" yarn build ""
npm_build "run-script, prepare-package" "$MVN_BUILD" npm "run-script build" "<phase>prepare-package</phase>"
BOTH="$MVN_BUILD && npm run build"
for p in test integration-test deploy none; do npm_build "at $p" "$BOTH" npm "run build" "<phase>$p</phase>"; done
npm_build "another script" "$BOTH" npm "run build:docs" "<phase>package</phase>"
npm_build "arguments for the script" "$BOTH" npm "run build -- --mode production" "<phase>package</phase>"
npm_build "a grunt task named build" "$BOTH" grunt build "<phase>package</phase>"
npm_build "in a profile" "$BOTH" npm "run build" "" "<profiles><profile>" "</profile></profiles>"
npm_build "in pluginManagement" "$BOTH" npm "run build" "" "<pluginManagement>" "</pluginManagement>"
npm_build "in a comment" "$BOTH" npm "run build" "" "<!--" "-->"
# Only the package.json that the plugin builds is left out.
in_folder() { printf '<workingDirectory>%s</workingDirectory>' "$1"; }
# shellcheck disable=SC2016  # Maven's own properties
for d in '${project.basedir}' '${basedir}/' ./; do
  PLUGIN_CONF="$(in_folder "$d")"; npm_build "in $d" "$MVN_BUILD" npm "run build" ""
done
# shellcheck disable=SC2016  # Maven's own properties
for d in src/main/webapp '${frontend.dir}'; do
  PLUGIN_CONF="$(in_folder "$d")"; npm_build "in $d" "$BOTH" npm "run build" ""
done
EXEC_CONF="$(in_folder .)"; npm_build "the folder of the execution wins" "$MVN_BUILD" npm "run build" ""
PLUGIN_CONF=""; EXEC_CONF="$(in_folder src/main/webapp)"; npm_build "the execution names another folder" "$BOTH" npm "run build" ""
EXEC_CONF=""
npm_build "pluginManagement names another folder" "$BOTH" npm "run build" "" \
  "<pluginManagement><plugins><plugin><artifactId>frontend-maven-plugin</artifactId><configuration>$(in_folder src/main/webapp)</configuration></plugin></plugins></pluginManagement>"
# A skip setting, in any place and with any value, can turn the plugin off.
EXEC_CONF="<skip>true</skip>"; npm_build "skipped in the execution" "$BOTH" npm "run build" ""; EXEC_CONF=""
# shellcheck disable=SC2016  # Maven's own properties
PLUGIN_CONF='<skip>${frontend.skip}</skip>'; npm_build "skipped in the plugin" "$BOTH" npm "run build" ""; PLUGIN_CONF=""
npm_build "skipped in pluginManagement" "$BOTH" npm "run build" "" \
  "<pluginManagement><plugins><plugin><artifactId>frontend-maven-plugin</artifactId><configuration><skip>true</skip></configuration></plugin></plugins></pluginManagement>"
npm_build "skipped by a property" "$BOTH" npm "run build" "" "" "</build><properties><skip.npm>true</skip.npm></properties><build>"
npm_build "skipped by a property of a profile" "$BOTH" yarn build "" "" \
  "</build><profiles><profile><properties><skip.yarn>true</skip.yarn></properties></profile></profiles><build>"
npm_build "another plugin is skipped" "$MVN_BUILD" npm "run build" "" \
  "<plugins><plugin><artifactId>maven-checkstyle-plugin</artifactId><configuration><skip>true</skip></configuration></plugin></plugins>"
rm "$R/package.json"; scripts admin '{"build":"vite build"}'; scripts web '{"test":"jest"}'
npm_build "one of two package.json has the script, the pom builds the root" "$MVN_BUILD && npm --prefix admin run build" npm "run build" ""
# shellcheck disable=SC2016  # Maven's own properties
PLUGIN_CONF="$(in_folder '${project.basedir}/admin')"
npm_build "one of two package.json has the script" "$MVN_BUILD" npm "run build" ""
scripts web '{"build":"vite build"}'
npm_build "two package.json have the script" "$MVN_BUILD && npm --prefix admin run build && npm --prefix web run build" npm "run build" ""

subrepo empty; put - package.json; put pom-plain.xml pom.xml
expect "an empty package.json: the build is still found" "$("$DETECT" "$R")" "$STACK_LIST" "jvm . maven"

# A JS-only repo carries no stacks entry
expect "JS-only repo: no stacks" "$OUT2" '.stacks | length' 0

if [[ "$FAILS" -gt 0 ]]; then echo "detect selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "detect selftest: all green"
