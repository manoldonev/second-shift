#!/usr/bin/env bash
# config-grill-jvm-selftest.sh — config-grill.sh on Maven and Gradle builds and on install steps.
# Hermetic: each case runs the real grill and the real detect.sh on a throwaway git work tree.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GRILL="$HERE/config-grill.sh"
FIX="$HERE/detect-fixtures"
FAILS=0
export DETECT_SKIP_COREPACK=1
check() { if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS+1)); fi; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
OUT=""; R=""

repo() { # $1 label, $2.. tracked empty files → sets R
  local f
  R="$TMP/$1"; shift; mkdir -p "$R"
  git -c init.defaultBranch=main init -q "$R"
  for f in "$@"; do mkdir -p "$(dirname "$R/$f")"; : > "$R/$f"; git -C "$R" add -- "$f"; done
}
grill() { # $1 the commands.app object
  jq -n --argjson c "$1" '{configVersion: 3, tracker: {type: "github"}, commands: {app: $c}}' > "$R/c.json"
  OUT="$(bash "${2:-$GRILL}" "$R" "$R/c.json" 2>/dev/null)" || OUT='{}'
}
grill_test() { grill "$(jq -n --arg t "$1" '{test: $t}')"; }
is() { # $1 label, $2 jq program, $3 expected
  local got; got="$(jq -r "$2" <<< "$OUT")"
  if [[ "$got" == "$3" ]]; then check "$1" 0; else check "$1 (want '$3' got '$got')" 1; fi
}
has() { # $1 label, $2 jq program, $3 a part of its output
  local got; got="$(jq -r "$2" <<< "$OUT")"
  if [[ "$got" == *"$3"* ]]; then check "$1" 0; else check "$1 (no '$3' in '$got')" 1; fi
}

echo "config-grill jvm selftest:"
T7='(.findings[] | select(.id == "T7.jvm-build.app") | "finding " + .evidence), (.notEvaluated[] | select(.id == "T7.jvm-build.app") | "note " + .reason)'
NO_WRAPPER="No wrapper was found beside the build or at the repo root for"

# --- each build is judged alone ------------------------------------------------------------
repo deep package.json apps/api/build.gradle apps/api/core/build.gradle
grill_test "npm run test"
has "t7: a deep build with no wrapper is named, its module is not" "$T7" "finding this repo tracks a JVM build that no check runs (apps/api/build.gradle):"
has "t7: and it says that nothing was drafted" "$T7" "$NO_WRAPPER apps/api/build.gradle, so no command and no test runner was drafted there."
grill_test "make test"
has "t7: beside make it is a note that names the same build" "$T7" "(apps/api/build.gradle), and a check in commands.app runs make or a script"
grill_test "gradle -p apps/api test"
is "t7: a check that calls it is enough, with no wrapper too" "$T7" ""

repo two package.json gradlew apps/api/build.gradle api/pom.xml
grill_test "./gradlew -p apps/api test && npm run test"
has "t7: the build that no check calls is named alone" "$T7" "no check runs (api/pom.xml):"
is "t7: a drafted build has no wrapper sentence" "[$T7] | any(contains(\"No wrapper\"))" false
grill_test "mvn -f ./api/pom.xml test"
has "t7: api does not match inside apps/api, nor the reverse" "$T7" "no check runs (apps/api/build.gradle):"
grill '{"test": "./gradlew -p \"apps/api\" test", "lint": "mvn -f api/pom.xml checkstyle:check"}'
is "t7: two checks cover two builds" "$T7" ""
grill '{"test": "npm run test", "extraLanes": [{"name": "x", "commands": ["mvn -f api/pom.xml test", "./gradlew -p apps/api test"]}]}'
has "t7: an extra lane covers nothing" "$T7" "no check runs (api/pom.xml, apps/api/build.gradle):"
grill_test "npm --prefix api run test"
has "t7: the folder alone covers nothing" "$T7" "no check runs (api/pom.xml, apps/api/build.gradle):"

# Which builds a command covers is judged call by call.
repo calls package.json gradlew api/pom.xml web/pom.xml deep/api/pom.xml
while IFS='|' read -r want c; do
  grill_test "${c//%/|}"
  is "t7: \`${c//%/|}\` leaves out '$want'" "$T7 | capture(\"no check runs \\\\((?<l>[^)]*)\\\\)\").l" "$want"
done <<'EOF'
web/pom.xml, deep/api/pom.xml|mvn -f api/pom.xml test && npm --prefix web run test
web/pom.xml, deep/api/pom.xml|npm --prefix web run test; mvn -f api/pom.xml test 2>&1 % tee web/log
web/pom.xml, deep/api/pom.xml|cd api && mvn test
api/pom.xml, web/pom.xml|cd deep && mvn -f api/pom.xml test
web/pom.xml, deep/api/pom.xml|cd web && npm run test && cd ../api && mvn test
web/pom.xml, deep/api/pom.xml|(cd web && npm run test) && mvn -f api/pom.xml test
deep/api/pom.xml|mvn -f api/pom.xml test && mvn -f "web/pom.xml" test
EOF

# shellcheck disable=SC2016  # a literal folder name
repo odd 'a$b/pom.xml'
grill "$(bash "$HERE/detect.sh" "$R" | jq '{test: .commands.test.value}')"
is "t7: the drafted command covers a folder that needs escaping" "$T7" ""

repo untracked package.json; mkdir -p "$R/x/y"; cp "$FIX/pom-plain.xml" "$R/x/y/pom.xml"
grill_test "npm run test"
is "t7: a build that git does not track is not named" "$T7" ""

repo unread pom.xml
mkdir "$TMP/alone"; cp "$GRILL" "$TMP/alone/"
grill '{"test": "npm test"}' "$TMP/alone/config-grill.sh"
has "t7: with no detect.sh it is a note" "$T7" "note whether each Maven and Gradle build is called by a check was not evaluated: there is no detect.sh"

# An undrafted build says nothing about the runner of another one.
repo bare-tests pom.xml.txt server/pom.xml server/src/test/java/A.java samples/x/pom.xml samples/x/src/test/kotlin/B.kt
grill '{}'
is "t6: the tests of an undrafted build hold no value back" '.findings[] | select(.id | startswith("T6.")) | "\(.id) \(has("value"))"' "T6.testRunners.app.jvm.server true"

# --- the classes that a Gradle test block excludes -----------------------------------------
T6='.findings[] | select(.id == "T6.testRunners.app.jvm")'
JAVA=src/test/java/com/x
repo gradle build.gradle $JAVA/OrderTest.java $JAVA/OrderIT.java
printf "test {\n    useJUnitPlatform()\n    exclude '**/*IT.class'\n}\n" > "$R/build.gradle"
grill '{}'
has "t6: the excluded class is not counted" "$T6 | .evidence" "match 1 tracked .java file(s) of its 2 test file(s)."
has "t6: and it is named" "$T6 | .evidence" "by a class pattern: $JAVA/OrderIT.java. The runner cannot run them, so a criterion tagged on one is red."
is "t6: the entry keeps its value and its globs" "$T6 | .value.when | join(\" \")" "src/test/java/*.java */src/test/java/*.java"
has "t6: an excluded class is no file without a runner" "$T6 | .proposal | contains(\"Onboard drafts no entry\") | tostring" false
for n in 1 2 3 4 5 6; do : > "$R/$JAVA/A${n}IT.java"; git -C "$R" add "$JAVA/A${n}IT.java"; done
grill '{}'
has "t6: five are named and the rest are a number" "$T6 | .evidence" "$JAVA/A5IT.java and 2 more. The"
git -C "$R" rm -q --cached "$JAVA/OrderTest.java"
grill '{}'
is "t6: nothing left to run: no finding" "[$T6] | length" 0
has "t6: nothing left to run: a note says why" '.notEvaluated[] | select(.id == "T6.testRunners.app.jvm") | .reason' "excludes each of its 7 .java file(s) under src/test/java/"

repo maven pom.xml $JAVA/OrderTest.java $JAVA/OrderIT.java
printf '<project><build><plugins><plugin><artifactId>maven-surefire-plugin</artifactId><configuration><excludes><exclude>**/*IT.java</exclude></excludes></configuration></plugin></plugins></build></project>\n' > "$R/pom.xml"
grill '{}'
has "t6: a Maven build counts its IT class" "$T6 | .evidence" "match 2 tracked .java file(s) of its 2 test file(s)."

# One repo, one build file a case: which of the four classes are named.
repo forms build.gradle build.gradle.kts mod/build.gradle $JAVA/OrderTest.java $JAVA/OrderIT.java $JAVA/slow/BigTest.java mod/$JAVA/ModIT.java
excluded() { # $1 the classes the evidence names, by simple name, $2 the build file, $3 its text
  : > "$R/build.gradle"; : > "$R/build.gradle.kts"; : > "$R/mod/build.gradle"
  printf '%s\n' "$3" > "$R/$2"
  grill '{}'
  is "t6: '$1' from $(tr '\n' ' ' <<< "$3")" "$T6 | .evidence | [scan(\"by a class pattern: (.*?)\\\\. The runner\")[0] // \"\" | scan(\"[A-Za-z]+(?=\\\\.java)\")] | join(\" \")" "$1"
}
excluded "OrderIT" build.gradle "tasks.named('test') { exclude '**/*IT.class', '**/*Nothing.class' }"
excluded "OrderIT" build.gradle "tasks.withType(Test).configureEach {
  excludes = ['**/*IT.class'] // '**/*Test.class'
}"
excluded "OrderIT" build.gradle.kts 'tasks.named<Test>("test") { filter { excludeTestsMatching("*IT") } }'
excluded "OrderIT" build.gradle.kts 'tasks {
  withType<Test> {
    exclude(
      "**/*IT.class",
      "**/*Nothing.class"
    )
  }
}'
excluded "ModIT" build.gradle.kts 'subprojects { tasks.test { excludes += setOf("**/*IT.class") } }'
excluded "ModIT" build.gradle "configure(subprojects) { afterEvaluate { test { exclude '**/*IT.class' } } }"
excluded "ModIT" build.gradle "subprojects.each { p -> p.tasks.named('test') { exclude '**/*IT.class' } }"
excluded "ModIT OrderIT" build.gradle "allprojects { test { exclude '**/*IT.class' } }"
excluded "ModIT" build.gradle "project(':mod') { test { exclude '**/*IT.class' } }"
excluded "ModIT" build.gradle.kts 'project(":mod").tasks.named<Test>("test") { exclude("**/*IT.class") }'
excluded "" build.gradle "project(':other') { test { exclude '**/*IT.class' } }"
excluded "" build.gradle "configure(subprojects.findAll { it.name != 'mod' }) { test { exclude '**/*IT.class' } }"
excluded "OrderIT" build.gradle "subprojects { apply plugin: 'java' }
test { exclude '**/*IT.class' }"
excluded "BigTest" build.gradle "test { exclude 'com/x/slow/**' }"
excluded "BigTest" build.gradle "test { filter { excludeTestsMatching 'com.x.slow.*' } }"
excluded "OrderIT" build.gradle.kts 'tasks.test { filter { excludeTestsMatching("OrderIT") } }'
excluded "ModIT" mod/build.gradle "test { exclude '**/*IT.class' }"
# Not a class pattern of the test task, or not a literal one.
excluded "" build.gradle "exclude '**/*IT.class'"
excluded "" build.gradle "jar { exclude '**/*IT.class' }"
excluded "" build.gradle "task integrationTest(type: Test) { exclude '**/*IT.class' }"
excluded "" build.gradle "sourceSets { test { resources { exclude '**/*IT.class' } } }"
excluded "" build.gradle "test { useJUnitPlatform { excludeTags 'IT' } }"
excluded "" build.gradle "test { exclude '**/*IT.java' }"
excluded "" build.gradle "test { exclude '*IT.class' }"
excluded "" build.gradle "/* test { exclude '**/*IT.class' } */"
# shellcheck disable=SC2016  # Gradle's own interpolation
excluded "" build.gradle 'test { exclude "**/*${suffix}.class", itPattern }'
excluded "" build.gradle "test { useJUnitPlatform() }
exclude '**/*IT.class'"

repo module build.gradle mod/build.gradle mod/$JAVA/ModIT.java
printf "test { exclude '**/*IT.class' }\n" > "$R/build.gradle"
grill '{}'
has "t6: a root block takes no module class away" "$T6 | \"\(has(\"value\")) \(.evidence)\"" "true commands.app.testRunners has no entry"
has "t6: and the module class is counted" "$T6 | .evidence" "match 1 tracked .java file(s) of its 1 test file(s)."

# --- an install step ------------------------------------------------------------------------
T5='[.findings, .notEvaluated | .[] | .id | select(startswith("T5."))] | join(" ")'
repo install; mkdir "$R/web"
printf '{"scripts": {"lint": "eslint ."}}\n' > "$R/package.json"; cp "$R/package.json" "$R/web/package.json"
step() { # $1 command, $2 (optional) the cwd of its lane
  grill "$(jq -n --arg c "$1" --arg d "${2:-.}" '{lanes: [{name: "setup", cwd: $d, commands: [$c]}]}')"
}
while IFS= read -r c; do
  step "$c"; is "t5: \`$c\` gets no line" "$T5" ""
done <<'EOF'
npm ci
npm install --no-audit --no-fund
npm i
npm --prefix web ci
npm ci --prefix web
npm clean-install
yarn
yarn --frozen-lockfile
yarn --immutable
yarn --cwd web --frozen-lockfile
yarn --network-timeout 100000
corepack yarn@4.10.3
yarn && npm run lint
bun i
yarn install --immutable
yarn --cwd web install --network-timeout 100000
corepack yarn@4.10.3 --cwd web install
pnpm install --frozen-lockfile
pnpm -C web i
bun install
npm ci && npm --prefix web ci && npm run lint
EOF
step "npm ci" web
is "t5: \`npm ci\` in a lane with a cwd gets no line" "$T5" ""
step "npm ci && npm run lint" web
is "t5: a joined command in a lane with a cwd keeps its note" "$T5" "T5.app.lanes.0.0"
step "npm ci && make gen"
has "t5: only the other part of a joined command is noted" '.notEvaluated[] | select(.id == "T5.app.lanes.0.0") | .reason' 'was not checked: "make gen" —'
step "npm ci && npm run gone"
is "t5: a missing script beside an install is found" "$T5" "T5.missing-script.app.lanes.0.0.gone"
while IFS= read -r c; do
  step "$c"; is "t5: \`$c\` keeps its note" "$T5" "T5.app.lanes.0.0"
done <<'EOF'
npm install left-pad
npm install -D left-pad
npm audit
npm
yarn --version
yarn --silent audit
yarn add left-pad
EOF

if [[ "$FAILS" -gt 0 ]]; then echo "config-grill jvm selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "config-grill jvm selftest: all green"
