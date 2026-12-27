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
# the ignored keys take any value, and the OK line names each one that is set
ignores() { # <edit> <the end of the OK line>
  edit "$1"
  if [[ "$rc" -eq 0 && "$out" == "config-lint: OK ($TMP/config.json)$2" ]]; then ok "ignores: $1"; else bad "ignores: $1 (rc=$rc: $out)"; fi
}
ignores '.commands = {app: {testRunners: false, testSupport: null}, api: {testRunners: [{glob: 1}], testSupport: "x"}}' \
  "; ignored, and can be deleted: commands.app.testRunners, commands.api.testRunners, commands.api.testSupport"
ignores '.' ""
passes  '.baseBranch = "release/1.x"'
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
  | .commands.app += {lint: null, lanes: null, extraLanes: [{name: "x", when: null, commands: ["a"], failureClass: null}]}'
refuses '.tracker.type = null | .bogus = null | .commands.app.lanes = [{name: "x", commands: [null]}] | .commands.web = null' \
  "tracker.type: required" "commands.app.lanes[0].commands[0]: must be string" "commands.web: must be object" "bogus: $UNKNOWN"

refuses '.commands.app += {lanes: false, extraLanes: false}
  | .design = {provider: "figma", liveRender: {command: "r {out}", servers: false}}' \
  "commands.app.lanes: must be array" "commands.app.extraLanes: must be array" \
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
