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

# Which builds a command covers is judged part by part.
repo calls package.json gradlew api/pom.xml web/pom.xml deep/api/pom.xml
while IFS='~' read -r want c; do
  grill_test "$c"
  is "t7: \`$c\` leaves out '$want'" "$T7 | capture(\"^finding .*no check runs \\\\((?<l>[^)]*)\\\\)\").l" "$want"
done <<'EOF'
web/pom.xml, deep/api/pom.xml~mvn -f api/pom.xml test && npm --prefix web run test
web/pom.xml, deep/api/pom.xml~npm --prefix web run test; mvn -f api/pom.xml test 2>&1 | tee web/log
deep/api/pom.xml~mvn -f api/pom.xml test && mvn -f "web/pom.xml" test
EOF
grill "$(jq -n '{test: "mvn -f api/pom.xml test\nnpm --prefix web run test"}')"
has "t7: a line break ends a part" "$T7" "no check runs (web/pom.xml, deep/api/pom.xml):"
# A call that is too complex to read gives a note with the command to check.
while IFS='~' read -r want c; do
  grill_test "$c"
  is "t7: \`$c\` gives a note on '$want'" "$T7 | capture(\"^note .*named here \\\\((?<l>[^)]*)\\\\) was not evaluated\").l" "$want"
  has "t7: and the note names that command" "$T7" "Check that these commands run it: commands.app.test (\"$c\")."
done <<'EOF'
api/pom.xml, web/pom.xml, deep/api/pom.xml~cd api && mvn test
api/pom.xml, web/pom.xml, deep/api/pom.xml~cd api&&mvn test
api/pom.xml, web/pom.xml, deep/api/pom.xml~(cd api; mvn test)
web/pom.xml, deep/api/pom.xml~cd web && npm run test && cd - && mvn -f api/pom.xml test
web/pom.xml, deep/api/pom.xml~cd "$(git rev-parse --show-toplevel)" && mvn -f api/pom.xml test
api/pom.xml, web/pom.xml, deep/api/pom.xml~mvn -f $BUILD/pom.xml test
EOF
grill '{"test": "npm run test", "lint": "cd web && npm run lint"}'
has "t7: a \`cd\` with no Maven or Gradle call keeps the finding" "$T7" "finding this repo tracks a JVM build that no check runs (api/pom.xml, web/pom.xml, deep/api/pom.xml):"
grill '{"test": "cd api && mvn test", "lint": "mvn -f web/pom.xml checkstyle:check && mvn -f deep/api/pom.xml checkstyle:check", "format": "npm run format"}'
has "t7: only the complex command is named" "$T7" "note whether a check runs each Maven or Gradle build named here (api/pom.xml) was not evaluated: the grill does not follow a \`cd\`, a variable or a parenthesis. Check that these commands run it: commands.app.test (\"cd api && mvn test\")."

# A folder can have the name of a goal or a task, so only a folder option or a wrapper path names it.
repo goal package.json server/pom.xml test/pom.xml
while IFS='~' read -r want c; do
  grill_test "$c"
  is "t7: \`$c\` beside a folder named test leaves out '$want'" "[$T7 | sub(\"^finding .*no check runs \\\\((?<l>[^)]*)\\\\).*\"; .l)] | join(\" \")" "$want"
done <<'EOF'
test/pom.xml~mvn -f server/pom.xml test && npm run test
test/pom.xml~mvn -f server/pom.xml "test"
test/pom.xml~gradle -p server test
test/pom.xml~mvn -f server/pom.xml -Dspring.profiles.active=test verify
test/pom.xml~mvn -f server/pom.xml verify > test/log
server/pom.xml~mvn -f test test
server/pom.xml~mvn --file=test/pom.xml verify
server/pom.xml~gradle --project-dir "./test" check
server/pom.xml~test/mvnw verify
~mvn -f server/pom.xml test && mvn -f test/pom.xml test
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

# --- a Gradle file that mentions an exclusion ------------------------------------------------
T6='.findings[] | select(.id == "T6.testRunners.app.jvm")'
JAVA=src/test/java/com/x
repo gradle build.gradle $JAVA/OrderTest.java $JAVA/OrderIT.java
printf "test {\n    useJUnitPlatform()\n    exclude '**/*IT.class'\n}\n" > "$R/build.gradle"
grill '{}'
has "t6: the build file is named, with what it means" "$T6 | .evidence" "match 2 tracked .java file(s) of its 2 test file(s). Build files that mention an exclusion: build.gradle. The runner cannot run a test class that such a file excludes from the \`test\` task, so a criterion tagged on such a class is red. The matched count can hold such classes."
is "t6: no class is named" "$T6 | .evidence | contains(\"OrderIT\")" false
is "t6: the entry keeps its value and its globs" "$T6 | .value.when | join(\" \")" "src/test/java/*.java */src/test/java/*.java"
for n in 1 2 3 4 5 6; do
  mkdir "$R/m$n"; cp "$R/build.gradle" "$R/m$n/build.gradle.kts"; git -C "$R" add "m$n/build.gradle.kts"
done
grill '{}'
has "t6: five files are named and the rest are a number" "$T6 | .evidence" "exclusion: build.gradle, m1/build.gradle.kts, m2/build.gradle.kts, m3/build.gradle.kts, m4/build.gradle.kts and 2 more. The"

repo maven pom.xml $JAVA/OrderTest.java $JAVA/OrderIT.java
printf '<project><build><plugins><plugin><artifactId>maven-surefire-plugin</artifactId><configuration><excludes><exclude>**/*IT.java</exclude></excludes></configuration></plugin></plugins></build></project>\n' > "$R/pom.xml"
grill '{}'
has "t6: a Maven build counts its IT class" "$T6 | .evidence" "match 2 tracked .java file(s) of its 2 test file(s)."
is "t6: and gets no note" "$T6 | .evidence | contains(\"mention an exclusion\")" false

repo forms build.gradle $JAVA/OrderTest.java other/build.gradle
while IFS='~' read -r want line; do
  printf '%s\n' "$line" > "$R/build.gradle"
  grill '{}'
  is "t6: a note ($want) for: $line" "$T6 | .evidence | contains(\"mention an exclusion: build.gradle.\")" "$want"
done <<'EOF'
true~tasks.named('test') { exclude '**/*IT.class' }
true~tasks.getByName<Test>("test") { exclude("**/*IT.class") }
true~test { if (project.hasProperty('unitOnly')) { exclude "**/*IT.class" } }
true~test.excludes = ['**/*IT.class']
true~excludes += setOf("**/*IT.class")
true~setExcludes(listOf("**/*IT.class"))
true~filter { excludeTestsMatching(slowTests) }
true~jar { exclude 'META-INF/*.SF' }
true~configurations { exclude group: 'a' }; test { exclude '**/*IT.class' }
false~exclude group: 'org.junit.vintage', module: 'junit-vintage-engine'
false~implementation("a:b:1") { exclude(group = "org.x", module = "y") }
false~  // exclude '**/*IT.class'
false~ * exclude '**/*IT.class'
false~test { useJUnitPlatform { excludeTags 'IT' } }
false~test { exclude itPattern }
EOF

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
corepack yarn@4.10.3
yarn && npm run lint
bun i
yarn install --immutable
yarn install --cwd web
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
npm install --workspace web
yarn install --network-timeout 100000
cd web && npm ci
npm ci --prefix
npm audit
npm
yarn --version
yarn --silent audit
yarn add left-pad
EOF

if [[ "$FAILS" -gt 0 ]]; then echo "config-grill jvm selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "config-grill jvm selftest: all green"
