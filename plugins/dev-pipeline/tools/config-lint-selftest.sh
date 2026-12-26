#!/usr/bin/env bash
# config-lint-selftest.sh — a table for config-lint.sh. Each row is a jq edit of a small valid config,
# and either a pass or the exact violation lines, in order.
set -uo pipefail
unset SECOND_SHIFT_TIER_DOC

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINT="$HERE/config-lint.sh"
SCHEMA="$HERE/second-shift.config.schema.json"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS + 1)); }

BASE='{"configVersion": 3, "tracker": {"type": "github"}, "commands": {"app": {"test": "yarn test"}}}'
UNKNOWN="unknown key (docs/config-schema.md lists the keys, docs/migrations/v2-to-v3.md the removed ones)"

lint() { rc=0; out=$(bash "$LINT" "$1" 2>&1) || rc=$?; } # sets out and rc
edit() { jq "$1" <<< "$BASE" > "$TMP/config.json" || bad "the edit is not valid jq: $1"; lint "$TMP/config.json"; }
passes() { # <edit>
  edit "$1"
  if [[ "$rc" -eq 0 ]]; then ok "passes: $1"; else bad "passes: $1 (rc=$rc: $out)"; fi
}
refuses() { # <edit> <violation>...
  local e="$1" got; shift
  edit "$e"; got=$(grep '✗' <<< "$out")
  if [[ "$rc" -eq 1 && "$got" == "$(printf '  ✗ %s\n' "$@")" ]]; then ok "refuses: $e"
  else bad "refuses: $e (rc=$rc)"; printf 'expected:\n%s\ngot:\n%s\n' "$(printf '  ✗ %s\n' "$@")" "$out"; fi
}

echo "config-lint selftest:"

# --- the generic checker, one row or more for each keyword
unhandled=$(jq -c 'def nodes: ., (.properties // {} | .[] | nodes), (.additionalProperties, .items | objects | nodes);
  [nodes | keys[]] | unique - ["type","required","enum","const","pattern","minLength","minItems","minProperties","minimum",
    "maximum","properties","additionalProperties","items", "$schema","$id","title","description","default","format"]' "$SCHEMA")
if [[ "$unhandled" == "[]" ]]; then ok "the checker handles each keyword of the schema"; else bad "schema keywords that the checker does not handle: $unhandled"; fi

passes  '.'
refuses '[]' "the config: must be object"
refuses '{}' "configVersion: required" "tracker: required" "commands: required"
refuses '.commands = {}' "commands: needs at least 1 key(s)"
refuses '.commands.app = "yarn test" | .tracker = 1' "tracker: must be object" "commands.app: must be object"
refuses '.commands.app = {lint: 1, allowUnverified: "yes"}' \
  "commands.app.lint: must be string or null" "commands.app.allowUnverified: must be boolean"
refuses '.tracker = {}' "tracker.type: required"
refuses '.tracker.type = "gitlab"' "tracker.type: must be one of github, jira"
refuses '.commands.app.lanes = [{name: "", cwd: 1, commands: []}, {commands: ["a", 2]}, "npm ci"]' \
  "commands.app.lanes[0].name: needs at least 1 character(s)" "commands.app.lanes[0].cwd: must be string" \
  "commands.app.lanes[0].commands: needs at least 1 item(s)" "commands.app.lanes[1].name: required" \
  "commands.app.lanes[1].commands[1]: must be string" "commands.app.lanes[2]: must be object"
refuses '.commands.app.extraLanes = [{name: "x", when: "*", commands: ["a"], failureClass: "QUALITY"}, {name: "", commands: ["a"]}]' \
  "commands.app.extraLanes[0].when: must be array" \
  "commands.app.extraLanes[0].failureClass: must be one of FORMAT, LINT_AUTOFIX, TYPE_ERROR, TEST_FAILURE, PLAN_CMD_FAILURE, INFRA" \
  "commands.app.extraLanes[1].name: needs at least 1 character(s)"
passes  '.commands.app.extraLanes = [{name: "x", commands: ["a"]}]'
refuses '.commands.app.testRunners = [{when: [], command: "t {file}", timeoutSeconds: 0},
    {glob: ["*"], command: "t {file}", format: "tap", timeoutSeconds: 1.5}, {when: ["*"], command: 1, timeoutSeconds: "60"}]' \
  "commands.app.testRunners[0].when: needs at least 1 item(s)" "commands.app.testRunners[0].timeoutSeconds: must be 1 or more" \
  "commands.app.testRunners[1].when: required" "commands.app.testRunners[1].glob: $UNKNOWN" \
  "commands.app.testRunners[1].format: must be one of exit, cases, vitest-json, jest-json, junit-xml" \
  "commands.app.testRunners[1].timeoutSeconds: must be integer" "commands.app.testRunners[2].command: must be string" \
  "commands.app.testRunners[2].timeoutSeconds: must be integer"
refuses '.commands = {app: {testSupport: ["x", ""]}, api: {testSupport: []}}' \
  "commands.app.testSupport[1]: needs at least 1 character(s)" "commands.api.testSupport: needs at least 1 item(s)"
passes  '.baseBranch = "release/1.x" | .commands.app.testSupport = ["test/helpers/*.ts"]'
for b in origin/main refs/heads/main 'a b\ndevelop' 'develop\n' ''; do
  refuses ".baseBranch = \"$b\"" "baseBranch: must match $(jq -r .properties.baseBranch.pattern "$SCHEMA")"
done
refuses '.reviewers = {add: [{name: ""}, "x"], remove: "db-reviewer", tierMap: {code: "gpt"}, webComponentGlobs: ["a", 1]}' \
  "reviewers.add[0].name: needs at least 1 character(s)" "reviewers.add[1]: must be object" "reviewers.remove: must be array" \
  "reviewers.tierMap.code: must be one of haiku, sonnet, opus, fable" "reviewers.webComponentGlobs[1]: must be string"
refuses '.design = {}' "design.provider: required"
refuses '.design = {provider: "figma", liveRender: {command: "", storageState: 1, servers: [
    {name: "", start: "", port: 0, readyUrl: ""}, {name: "b", start: "s {port}", port: 65536, readyUrl: "u {port}"}]}}' \
  "design.liveRender.command: needs at least 1 character(s)" "design.liveRender.storageState: must be string" \
  "design.liveRender.servers[0].name: needs at least 1 character(s)" "design.liveRender.servers[0].start: needs at least 1 character(s)" \
  "design.liveRender.servers[0].port: must be 1 or more" "design.liveRender.servers[0].readyUrl: needs at least 1 character(s)" \
  "design.liveRender.servers[1].port: must be 65535 or less"

# --- a null: absent on an optional key, refused everywhere else
# shellcheck disable=SC2016  # a key of the config
passes  '. += {"$schema": null, baseBranch: null, reviewers: null, paths: {plansDir: null}, design: null} | .tracker.labels = null
  | .commands.app += {lint: null, lanes: null, testSupport: null, extraLanes: [{name: "x", when: null, commands: ["a"], failureClass: null}],
      testRunners: [{when: ["*"], format: null, command: "t {file}", timeoutSeconds: null}]}'
refuses '.tracker.type = null | .bogus = null | .commands.app.lanes = [{name: "x", commands: [null]}] | .commands.web = null' \
  "tracker.type: required" "commands.app.lanes[0].commands[0]: must be string" "commands.web: must be object" "bogus: $UNKNOWN"

refuses '.commands.app += {lanes: false, extraLanes: false, testRunners: false}
  | .design = {provider: "figma", liveRender: {command: "r {out}", servers: false}}' \
  "commands.app.lanes: must be array" "commands.app.extraLanes: must be array" "commands.app.testRunners: must be array" \
  "design.liveRender.servers: must be array"

# --- removed keys, whatever their value: one line for each, and none for a key below a removed block
refuses '. += {topology: {type: "standalone"}, gates: {mutation: true}, stageParams: {formatGlob: "*"}, grillWaivers: {}, run: null}
  | .tracker.bot = null | .commands.app.lintAutofixes = false | .reviewers.default = []
  | .paths = {pipelineStateDir: "x", runtimeData: null}
  | .design = {provider: "figma", liveRender: {command: "r {out}", tolerancePx: 0, cwd: "app"}}' \
  "tracker.bot: $UNKNOWN" "commands.app.lintAutofixes: $UNKNOWN" "topology: $UNKNOWN" "gates: $UNKNOWN" "stageParams: $UNKNOWN" \
  "grillWaivers: $UNKNOWN" "run: $UNKNOWN" "reviewers.default: $UNKNOWN" "paths.pipelineStateDir: $UNKNOWN" "paths.runtimeData: $UNKNOWN" \
  "design.liveRender.tolerancePx: $UNKNOWN" "design.liveRender.cwd: $UNKNOWN"

# --- configVersion: its own line, first, and the rest of the config is still checked
refuses '{topology: {}} + . | .configVersion = 2' \
  "configVersion: 2 predates this plugin (current: 3) — see docs/migrations/v2-to-v3.md for the upgrade path" "topology: $UNKNOWN"
refuses '.configVersion = 4' \
  "configVersion: 4 is newer than this plugin understands (current: 3) — upgrade the marketplace pin (docs/releasing.md)"
refuses '.configVersion = "3"' "configVersion: must be 3"

# --- the rules that a schema cannot state; they wait until the config has the right shape
refuses '.tracker = {type: "jira", labels: {queue: "ready"}}' "tracker.labels: github only (a JIRA repo has no queue/claim/label vocabulary)"
refuses '.tracker = {type: "jira", labels: {queue: "ready"}, bogus: 1}' "tracker.bogus: $UNKNOWN"
passes  '.reviewers = {tierMap: {mine: "haiku"}, modelOverrides: {a: "fable", b: "code", c: "mine"}}'
refuses '.reviewers.modelOverrides = {"security-reviewer": "opuss"}' \
  "reviewers.modelOverrides.security-reviewer: must name a dispatch model (haiku, sonnet, opus, fable) or a tier in the effective tierMap"
refuses '.design = {provider: "figma", liveRender: {command: "r {route}", smokeCommand: "s"}}' \
  "design.liveRender.command: must take the screenshot path as {out}" "design.liveRender.smokeCommand: must take {route}" \
  "design.liveRender.smokeCommand: must take {mustShow}"
refuses '.design = {provider: "figma", liveRender: {command: "r {out}", servers: [
    {name: "api", start: "s", port: 3000, readyUrl: "u", envTemplate: "e"},
    {name: "api", start: "s {port} {envFile}", port: 3001, readyUrl: "u {port}"}]}}' \
  "design.liveRender.servers: duplicate name api" "design.liveRender.servers[0].start: must take {port}" \
  "design.liveRender.servers[0].readyUrl: must take {port}" "design.liveRender.servers[0].envTemplate: needs envFile" \
  "design.liveRender.servers[1].start: takes {envFile}, which needs envFile"
passes  '.design = {provider: "claude-design", liveRender: {command: "r {out}", smokeCommand: "s {route} {mustShow}", storageState: "x", servers: [
    {name: "api", start: "s {port} {envFile}", port: 3000.0, readyUrl: "u {port}", envFile: "a", envTemplate: "b"},
    {name: "web", start: "s {port}", port: 5173, readyUrl: "u {port}"}]}}'

runner() { # <format> <command> [<violation of the command>...]; with none, the runner passes
  local e; e=".commands.app.testRunners = [{when: [\"*\"], format: \"$1\", command: $(jq -n --arg c "$2" '$c')}]"; shift 2
  if [[ $# -eq 0 ]]; then passes "$e"; else refuses "$e" "${@/#/commands.app.testRunners[0].command: }"; fi
}
JSON_ONLY="belongs to the vitest-json and jest-json formats; format"
CLASSES="{classes} belongs to the junit-xml format"
runner exit  'bash {file}'
runner exit  'CASES={cases} bash {files} > {report} {classes}' "$CLASSES" "required, a string that takes the test file as {file}" \
  "{files} $JSON_ONLY exit runs one file, as {file}" "{report} $JSON_ONLY exit reads the exit code" \
  "{cases} belongs to the cases format; format exit runs the whole file"
runner cases 'CASES={cases} bash {file}'
runner cases 'bash {files} {report} {classes}' "$CLASSES" "required, a string that takes the test file as {file}" \
  "{files} $JSON_ONLY cases runs one file, as {file}" "{report} $JSON_ONLY cases reads its case lines"
runner vitest-json 'vitest run --reporter=json --outputFile={report} --bail=0 {files}'
runner vitest-json 'vitest run {file} {cases}' "format vitest-json requires {files} and {report}" \
  "format vitest-json runs every file in one call, as {files}; {file} is refused" "{cases} belongs to the cases format" \
  "format vitest-json requires --reporter=json" "format vitest-json requires --outputFile={report}" "format vitest-json requires --bail=0"
runner vitest-json 'vitest run --reporter json --outputFile={report} --bail=0 {files}' "format vitest-json requires --reporter=json" \
  "write --reporter, --outputFile and --bail as --flag=value; a space form is refused"
runner vitest-json 'vitest run --reporter=json --reporter=default --outputFile={report} --outputFile.json=x --bail=0 {files} {classes}' \
  "$CLASSES" "a second --reporter is refused — the JSON report must be the only one" \
  "--outputFile.<x> is refused — a config outputFile would move the report"
runner jest-json 'jest --json --outputFile={report} --runTestsByPath --bail=0 {files}'
runner jest-json 'jest --outputFile {report} --bail 0 {files} {classes}' "$CLASSES" "format jest-json requires --json" \
  "format jest-json requires --outputFile={report}" "format jest-json requires --runTestsByPath" "format jest-json requires --bail=0" \
  "write --outputFile and --bail as --flag=value; a space form is refused"

WORD="as its own unquoted word"
MVN_FLAGS="-Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false"
BY_CLASS="format junit-xml selects tests by class, as {classes};"
REFUSED=("$BY_CLASS {file} is refused" "$BY_CLASS {files} is refused" "$BY_CLASS {cases} is refused")
GRADLE_RERUN="format junit-xml with Gradle requires --rerun (Gradle 7.6 or later) or cleanTest $WORD — an up-to-date test task writes no report"
runner junit-xml "mvn test -Dtest={classes} $MVN_FLAGS"
# a quoted word and a flag with another value do not count
runner junit-xml "mvn test '-Dtest={classes}' \"-Dmaven.test.failure.ignore=true\" -DfailIfNoTests=true" \
  "format junit-xml requires -Dtest={classes} $WORD" "format junit-xml requires -Dmaven.test.failure.ignore=true $WORD" \
  "format junit-xml requires -DfailIfNoTests=false $WORD" "format junit-xml requires -Dsurefire.failIfNoSpecifiedTests=false $WORD"
runner junit-xml "mvn test -Dtest={classes} $MVN_FLAGS -Dsurefire.skipAfterFailureCount=0 {file} {files} {cases} {report}" "${REFUSED[@]}" \
  "-Dsurefire.skipAfterFailureCount is refused, with any value — it cuts the report" \
  "{report} is refused under format junit-xml — no Maven flag moves the Surefire reports, so they are read from target/surefire-reports of each module"
runner junit-xml './gradlew test --rerun {classes} --continue'
runner junit-xml 'backend/gradlew -p backend cleanTest test {classes} --continue'
runner junit-xml "backend/gradlew test '{classes}' \"--continue\" --rerun-tasks" "format junit-xml with Gradle requires {classes} $WORD" \
  "format junit-xml with Gradle requires --continue $WORD" "$GRADLE_RERUN"
runner junit-xml './gradlew test --rerun {classes} --continue --tests x --fail-fast {file} {files} {cases} {report}' "${REFUSED[@]}" \
  "--tests is refused — {classes} already writes it, once per class" "--fail-fast is refused — it cuts the report" \
  "{report} is refused under format junit-xml — no Gradle flag moves the JUnit XML, so it is read from build/test-results/test of each module"
# a wrapper script with {classes} as its own word is Gradle
runner junit-xml 'bash ci/test.sh :api:cleanTest :api:test {classes} --tests=x' "format junit-xml with Gradle requires --continue $WORD" \
  "--tests is refused — {classes} already writes it, once per class"

for f in "$HERE"/config-lint-fixtures/valid-*.json; do
  lint "$f"; if [[ "$rc" -eq 0 ]]; then ok "passes: $(basename "$f")"; else bad "passes: $(basename "$f") ($out)"; fi
done

# --- the files the lint needs
expect() { # <label> <rc> <text in the output>
  if [[ "$rc" -eq "$2" && "$out" == *"$3"* ]]; then ok "$1"; else bad "$1 (rc=$rc: $out)"; fi
}
lint "$TMP/none.json"; expect "a missing config exits 3" 3 "no such file: $TMP/none.json"
printf 'x: 1\n' > "$TMP/text.json"; lint "$TMP/text.json"; expect "a config that is not JSON exits 1" 1 "not valid JSON"
: > "$TMP/empty.json"; lint "$TMP/empty.json"; expect "an empty config exits 1" 1 "not valid JSON"

# Where the tier alphabet comes from: each doc below declares a tier that no other doc has. In the cache,
# 0.0.10 is newer and has no workflows/, so 0.0.9 wins.
tier_doc() { mkdir -p "$1"; printf '## Tier alphabet\n\n| Tier | Token |\n| --- | --- |\n| %s | sonnet |\n' "$2" > "$1/model-tiering.md"; }
override() { jq --arg t "$1" '.reviewers.modelOverrides.a = $t' <<< "$BASE" > "$TMP/config.json"; }
INSTALLED="$TMP/cache/mkt/dev-pipeline/1.0.0/tools"; mkdir -p "$INSTALLED"
cp "$LINT" "$INSTALLED/config-lint.sh"; LINT="$INSTALLED/config-lint.sh"
override opus; lint "$TMP/config.json"; expect "no schema beside the lint exits 3" 3 "cannot read the config schema: $INSTALLED/second-shift.config.schema.json"
cp "$SCHEMA" "$INSTALLED/"
lint "$TMP/config.json"; expect "no alphabet: a dispatch model passes" 0 OK
override code; lint "$TMP/config.json"
expect "no alphabet: the message says so" 1 "reviewers.modelOverrides.a: cannot read the tier alphabet (review-toolkit's model-tiering.md not found)"
tier_doc "$TMP/env" envtier; override envtier
export SECOND_SHIFT_TIER_DOC="$TMP/env/model-tiering.md"; lint "$TMP/config.json"; unset SECOND_SHIFT_TIER_DOC
expect "SECOND_SHIFT_TIER_DOC supplies the alphabet" 0 OK
tier_doc "$TMP/cache/mkt/review-toolkit/0.0.9" cachetier; mkdir "$TMP/cache/mkt/review-toolkit/0.0.9/workflows"
tier_doc "$TMP/cache/mkt/review-toolkit/0.0.10" decoytier
override cachetier; lint "$TMP/config.json"; expect "cache: the newest review-toolkit with workflows/ supplies the alphabet" 0 OK
override decoytier; lint "$TMP/config.json"; expect "cache: a review-toolkit without workflows/ is not read" 1 "must name a dispatch model"

# --- the per-engineer <config>.local.json (run.sh C6a)
mkdir "$TMP/local"; jq . <<< "$BASE" > "$TMP/local/c.json"
local_file() { # <content> <rc> <text in the output>
  printf '%s\n' "$1" > "$TMP/local/c.local.json"; lint "$TMP/local/c.json"; expect "local file: $1" "$2" "$3"
}
ONLY="the per-engineer file may set tracker.branchPrefix only"
local_file '{"tracker":{"branchPrefix":"jdoe/"}}' 0 "c.local.json"
local_file '{"tracker":{"branchPrefix":"jdoe/"},"run":{"maxRounds":9}}' 1 "run.maxRounds: $ONLY"
local_file '{"tracker":{"type":"jira"}}' 1 "tracker.type: $ONLY"
local_file '{"tracker":{"branchPrefix":""}}' 1 "tracker.branchPrefix: must be a non-empty string"
local_file 'jdoe/' 1 "not valid JSON"
# null is itself a leaf of the file, and the block holds leaves below it: neither may add a second violation
for v in null '{"app":{"clientId":"x","installationId":7}}'; do
  local_file "{\"tracker\":{\"branchPrefix\":\"jdoe/\",\"bot\":$v}}" 1 "tracker.bot was removed"
  if [[ "$(grep -c '✗' <<< "$out")" -eq 1 ]]; then ok "tracker.bot = $v is one violation"; else bad "tracker.bot = $v: $out"; fi
done
jq '.bogus = 1' <<< "$BASE" > "$TMP/local/c.json"
local_file '{"run":1}' 1 "run: $ONLY"; expect "a wrong config does not hide the local file" 1 "bogus: $UNKNOWN"
git -C "$TMP/local" init -q && git -C "$TMP/local" add c.local.json
local_file '{"tracker":{"branchPrefix":"jdoe/"}}' 1 "committed to git"

if [[ "$FAILS" -gt 0 ]]; then echo "config-lint selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "config-lint selftest: all green"
