#!/usr/bin/env bash
# config-lint.sh — validate a consumer repo's .claude/second-shift.config.json
#
# In bash+jq (no node/ajv dependency, same toolchain as the pipeline's shell tools). The contract is
# second-shift.config.schema.json beside this script, a copy of the public schema/ file. The jq
# program reads it, and adds only the rules that a schema cannot state.
#
# Usage: config-lint.sh <config-file>
# Exit:  0 valid · 1 violations (listed on stderr) · 3 usage/IO error
set -euo pipefail

CONFIG="${1:?usage: config-lint.sh <config-file>}"
[[ -f "$CONFIG" ]] || { echo "config-lint: no such file: $CONFIG" >&2; exit 3; }
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SCHEMA="$SCRIPT_DIR/second-shift.config.schema.json"
jq -e 'type == "object"' "$SCHEMA" >/dev/null 2>&1 || { echo "config-lint: cannot read the config schema: $SCHEMA" >&2; exit 3; }

# -s: `jq empty` alone accepts an empty file
jq -es 'length == 1' "$CONFIG" >/dev/null 2>&1 || { echo "config-lint: not valid JSON: $CONFIG" >&2; exit 1; }

# The shipped tier alphabet. A reviewers.modelOverrides value may name a TIER as well as a raw
# dispatch model, so this lint needs the same alphabet scripts/check-model-tiers.sh parses — from the same
# authority, review-toolkit's model-tiering.md, rather than a second hardcoded copy that would
# drift from it. The parse block below is pinned to that script's copy by the
# `tier-alphabet-parse` LOCKSTEP markers, which scripts/check-lockstep-pairs.sh discovers and
# compares verbatim. Edit one, edit both.
#
# The alphabet lives in ANOTHER plugin. SECOND_SHIFT_TIER_DOC wins (doctor and onboard set it
# from review-toolkit's enabled installPath); otherwise the sibling resolver below finds it — the
# repo layout, then the newest cached review-toolkit carrying workflows/. The resolver is a copy
# of the one in review-toolkit's plain-review-tools.sh, held by the `sibling-plugin-root` LOCKSTEP markers.
# LOCKSTEP-BEGIN sibling-plugin-root
resolve_sibling_plugin_root() {
    local name="$1" marker="$2" override="${3:-}"
    if [ -n "$override" ]; then
        (cd "$override" 2>/dev/null && pwd)
        return
    fi
    local cand
    cand=$(cd "$SCRIPT_DIR/../../$name" 2>/dev/null && pwd) || cand=""
    if [ -n "$cand" ] && [ -d "$cand/$marker" ]; then
        echo "$cand"
        return
    fi
    # Cache layout: pick the HIGHEST version dir with the marker path. Glob order is
    # lexical, so the bare `tail -1` this used to be ranked 9.0.0 above 10.0.0. ASCENDING +
    # `tail -1` rather than a reversed sort: BSD sort ignores a global `-r` once per-key
    # modifiers are present, which would silently select the OLDEST version there.
    for cand in "$SCRIPT_DIR"/../../../"$name"/*/; do
        [ -d "$cand/$marker" ] || continue
        printf '%s\t%s\n' "$(basename "$cand")" "$(cd "$cand" && pwd)"
    done | sort -t. -k1,1n -k2,2n -k3,3n | tail -1 | cut -f2-
}
# LOCKSTEP-END sibling-plugin-root
TIER_DOC="${SECOND_SHIFT_TIER_DOC:-$(resolve_sibling_plugin_root review-toolkit workflows)/model-tiering.md}"
TIER_DOC_FOUND=false
[ -f "$TIER_DOC" ] && TIER_DOC_FOUND=true
parse_tier_alphabet() { # parse_tier_alphabet <doc-path>
    [ -f "$1" ] || return 0
# LOCKSTEP-BEGIN tier-alphabet-parse
    awk '
        /^##[[:space:]]+Tier alphabet[[:space:]]*$/ { inseg = 1; next }
        inseg && /^##[[:space:]]/                   { inseg = 0 }
        inseg && /^\|/ {
            n = split($0, c, "|")
            if (n < 4) next
            tier = c[2]; tok = c[3]
            gsub(/^[ \t]+|[ \t]+$/, "", tier)
            gsub(/^[ \t]+|[ \t]+$/, "", tok)
            if (tier ~ /^[a-z][a-z0-9_-]*$/ && tok ~ /^[a-z][a-z0-9_.-]*$/)
                printf "%s\t%s\n", tier, tok
        }
    ' "$1"
# LOCKSTEP-END tier-alphabet-parse
}
# `jq -s .` emits `[]` on empty stdin, so an unreadable or table-less TIER_DOC already yields
# an empty alphabet here rather than an empty STRING. An empty alphabet then fails a
# modelOverrides value naming a shipped tier, which is the safe direction: a missing authority
# rejects, it does not wave through. When the doc was not found at all, the rejection says so
# instead of calling the tier unknown.
SHIPPED_TIERS_JSON=$(parse_tier_alphabet "$TIER_DOC" | cut -f1 | jq -R . | jq -s .)

BOT_REMOVED="tracker.bot was removed — second-shift writes as your own gh and git login. Delete the block (docs/migrations/v2-to-v3.md)"
ERRORS=$(jq -r --slurpfile schema "$SCHEMA" --argjson shippedTiers "$SHIPPED_TIERS_JSON" --argjson tierDocFound "$TIER_DOC_FOUND" \
  --arg noAlphabet "cannot read the tier alphabet (review-toolkit's model-tiering.md not found)" '
  def err(cond; msg): if cond then msg else empty end;
  def is($t): if $t == "integer" then type == "number" and . == floor else type == $t end;
  def at($p; $k): if ($k | type) == "number" then "\($p)[\($k)]" elif $p == "" then $k else "\($p).\($k)" end;

  # The selftest fails on a schema keyword that this function does not handle.
  def check($s; $p):
    . as $v | (if $p == "" then "the config" else $p end) as $name
    | ([$s.type // empty] | flatten) as $types
    | if $types != [] and (any($types[]; . as $t | $v | is($t)) | not) then "\($name): must be \($types | join(" or "))"
      elif ($s | has("const")) and $v != $s.const then "\($name): must be \($s.const | tojson)"
      elif ($s | has("enum")) and (any($s.enum[]; . == $v) | not) then "\($name): must be one of \($s.enum | join(", "))"
      elif type == "string" then
        err(length < ($s.minLength // 0); "\($name): needs at least \($s.minLength) character(s)"),
        # in jq ^ and $ also match at a newline, in a JSON schema only at the two ends of the text
        err(($s | has("pattern")) and (test($s.pattern | sub("^\\^"; "\\A") | sub("\\$$"; "\\z")) | not);"\($name): must match \($s.pattern)")
      elif type == "number" then
        err(. < ($s.minimum // $v); "\($name): must be \($s.minimum) or more"),
        err(. > ($s.maximum // $v); "\($name): must be \($s.maximum) or less")
      elif type == "array" then
        err(length < ($s.minItems // 0); "\($name): needs at least \($s.minItems) item(s)"),
        (if $s | has("items") then to_entries[] | .key as $k | .value | check($s.items; at($p; $k)) else empty end)
      elif type == "object" then
        err(length < ($s.minProperties // 0); "\($name): needs at least \($s.minProperties) key(s)"),
        (($s.required // [])[] | err($v[.] == null; "\(at($p; .)): required")),
        (to_entries[] | .key as $k | .value
          | if ($s.properties // {}) | has($k) then
              # an explicit null on a named key reads as the key being absent
              if . == null then empty else check($s.properties[$k]; at($p; $k)) end
            elif $s.additionalProperties == false then
              "\(at($p; $k)): unknown key (docs/config-schema.md lists the keys, docs/migrations/v2-to-v3.md the removed ones)"
            elif ($s.additionalProperties | type) == "object" then check($s.additionalProperties; at($p; $k))
            else empty end)
      else empty end;

  def cross_key_rules:
    err(.tracker.type == "jira" and .tracker.labels != null; "tracker.labels: github only (a JIRA repo has no queue/claim/label vocabulary)"),

    # testRunners[].command: each placeholder belongs to its formats only, and a reporting command must
    # carry the flags that keep the report whole, each in --flag=value form: a space form, a second
    # --reporter or an --outputFile.<x> lets the own config of the runner move or cut the report
    (.commands | to_entries[] | .key as $id | .value.testRunners // [] | to_entries[]
      | "commands.\($id).testRunners[\(.key)].command" as $p
      | .value | (.format // "exit") as $f | .command as $c
      | ($c | [splits("[[:space:]]+")] | map(select(. != ""))) as $tok
      | err($f != "junit-xml" and ($c | contains("{classes}")); $p + ": {classes} belongs to the junit-xml format"),
        if ($f | IN("exit","cases")) then
          err($c | contains("{file}") | not; $p + ": required, a string that takes the test file as {file}"),
          err($c | contains("{files}"); $p + ": {files} belongs to the vitest-json and jest-json formats; format " + $f + " runs one file, as {file}"),
          err($c | contains("{report}"); $p + ": {report} belongs to the vitest-json and jest-json formats; format " + $f + " reads " + (if $f == "cases" then "its case lines" else "the exit code" end)),
          err($f == "exit" and ($c | contains("{cases}")); $p + ": {cases} belongs to the cases format; format exit runs the whole file")
        elif ($f | IN("vitest-json","jest-json")) then
          err($c | (contains("{files}") and contains("{report}")) | not; $p + ": format " + $f + " requires {files} and {report}"),
          err($c | contains("{file}"); $p + ": format " + $f + " runs every file in one call, as {files}; {file} is refused"),
          err($c | contains("{cases}"); $p + ": {cases} belongs to the cases format"),
          if $f == "vitest-json" then
            (("--reporter=json","--outputFile={report}","--bail=0") as $r | err($tok | index([$r]) | not; $p + ": format vitest-json requires " + $r)),
            err(any($tok[]; IN("--reporter","--outputFile","--bail")); $p + ": write --reporter, --outputFile and --bail as --flag=value; a space form is refused"),
            err(([$tok[] | select(startswith("--reporter"))] | length) > 1; $p + ": a second --reporter is refused — the JSON report must be the only one"),
            err(any($tok[]; startswith("--outputFile.")); $p + ": --outputFile.<x> is refused — a config outputFile would move the report")
          else
            (("--json","--outputFile={report}","--runTestsByPath","--bail=0") as $r | err($tok | index([$r]) | not; $p + ": format jest-json requires " + $r)),
            err(any($tok[]; IN("--outputFile","--bail")); $p + ": write --outputFile and --bail as --flag=value; a space form is refused")
          end
        else
          # {classes} arrives shell-quoted, so a word inside the quotes of the command does not count
          ($c | gsub("\u0027[^\u0027]*\u0027|\"[^\"]*\""; "_") | [splits("[[:space:]]+")]) as $words
          | (("{file}","{files}","{cases}") as $r | err($c | contains($r); $p + ": format junit-xml selects tests by class, as {classes}; " + $r + " is refused")),
            # the selector says which tool runs; a command with no selector is Gradle only when it calls gradle by name
            if ($words | index(["-Dtest={classes}"]) | not) and any($words[]; . == "{classes}" or test("(^|/)gradlew?$")) then
              (("{classes}","--continue") as $r | err($words | index([$r]) | not; $p + ": format junit-xml with Gradle requires " + $r + " as its own unquoted word")),
              err(any($words[]; . == "--rerun" or . == "cleanTest" or endswith(":cleanTest")) | not; $p + ": format junit-xml with Gradle requires --rerun (Gradle 7.6 or later) or cleanTest as its own unquoted word — an up-to-date test task writes no report"),
              err(any($words[]; . == "--tests" or startswith("--tests=")); $p + ": --tests is refused — {classes} already writes it, once per class"),
              err($words | index(["--fail-fast"]); $p + ": --fail-fast is refused — it cuts the report"),
              err($c | contains("{report}"); $p + ": {report} is refused under format junit-xml — no Gradle flag moves the JUnit XML, so it is read from build/test-results/test of each module")
            else
              (("-Dtest={classes}","-Dmaven.test.failure.ignore=true","-DfailIfNoTests=false","-Dsurefire.failIfNoSpecifiedTests=false") as $r | err($words | index([$r]) | not; $p + ": format junit-xml requires " + $r + " as its own unquoted word")),
              err($c | contains("surefire.skipAfterFailureCount"); $p + ": -Dsurefire.skipAfterFailureCount is refused, with any value — it cuts the report"),
              err($c | contains("{report}"); $p + ": {report} is refused under format junit-xml — no Maven flag moves the Surefire reports, so they are read from target/surefire-reports of each module")
            end
        end),

    # A modelOverrides value is a dispatch model or a tier: the shipped ones and those that tierMap declares
    ($schema[0].properties.reviewers.properties.tierMap.additionalProperties.enum as $models
      | ($models + $shippedTiers + (.reviewers.tierMap // {} | keys)) as $known
      | .reviewers.modelOverrides // {} | to_entries[]
      | err(.value | IN($known[]) | not; "reviewers.modelOverrides.\(.key): " + (if $tierDocFound
          then "must name a dispatch model (\($models | join(", "))) or a tier in the effective tierMap" else $noAlphabet end))),

    (.design.liveRender // empty
      | err(.command | contains("{out}") | not; "design.liveRender.command: must take the screenshot path as {out}"),
        (("{route}","{mustShow}") as $ph | err(.smokeCommand != null and (.smokeCommand | contains($ph) | not); "design.liveRender.smokeCommand: must take " + $ph)),
        (.servers // []
          | (group_by(.name) | map(select(length > 1) | .[0].name)) as $dups
          | err($dups != []; "design.liveRender.servers: duplicate name " + ($dups | join(", "))),
            (to_entries[] | "design.liveRender.servers[\(.key)]" as $p | .value
              | (("start","readyUrl") as $k | err(.[$k] | contains("{port}") | not; "\($p).\($k): must take {port}")),
                err(.envTemplate != null and .envFile == null; $p + ".envTemplate: needs envFile"),
                err((.start | contains("{envFile}")) and .envFile == null; $p + ".start: takes {envFile}, which needs envFile"))));

  $schema[0].properties.configVersion.const as $current
  | (if type == "object" and (.configVersion | type) == "number" then .configVersion else $current end) as $found
  | [ err($found < $current; "configVersion: \($found) predates this plugin (current: \($current)) — see docs/migrations/v2-to-v3.md for the upgrade path"),
      err($found > $current; "configVersion: \($found) is newer than this plugin understands (current: \($current)) — upgrade the marketplace pin (docs/releasing.md)"),
      (if $found != $current then .configVersion = $current else . end | check($schema[0]; "")) ] as $shape
  # The rules read the config with no type guard, so they need a config of the right shape.
  | if $shape != [] then $shape[] else cross_key_rules end
' "$CONFIG")

# The per-engineer override beside the config (run.sh C6a): it may set tracker.branchPrefix and nothing
# else, and it stays out of git. run.sh refuses the same shapes, except a removed tracker.bot block, which it
# ignores; linting them here surfaces them in doctor and onboard before a run trips on them. Every leaf counts,
# false and null included: paths(scalars) skips those.
LOCAL="${CONFIG%.json}.local.json"
LOCAL_ERRORS=""
if [[ -f "$LOCAL" ]]; then
  LOCAL_ERRORS=$(jq -r --arg botRemoved "$BOT_REMOVED" '
    if type != "object" then "not a JSON object"
    else
      (if (.tracker | type) == "object" and (.tracker | has("bot")) then $botRemoved else empty end),
      (paths(type | IN("object","array") | not) | map(tostring)
        | select(. != ["tracker","branchPrefix"] and .[0:2] != ["tracker","bot"])
        | "\(join(".")): the per-engineer file may set tracker.branchPrefix only; team settings belong in the committed config"),
      ((try .tracker.branchPrefix catch null) as $bp
        | if $bp != null and ((($bp | type) != "string") or $bp == "") then "tracker.branchPrefix: must be a non-empty string" else empty end)
    end' "$LOCAL" 2>/dev/null) || LOCAL_ERRORS="not valid JSON"
  if git -C "$(dirname "$LOCAL")" ls-files --error-unmatch -- "$LOCAL" >/dev/null 2>&1; then
    LOCAL_ERRORS="${LOCAL_ERRORS:+$LOCAL_ERRORS
}committed to git — it is per-engineer: git rm --cached it and add it to .gitignore"
  fi
fi

if [[ -n "$ERRORS" ]]; then
  echo "config-lint: $CONFIG:" >&2
  while IFS= read -r line; do echo "  ✗ $line" >&2; done <<< "$ERRORS"
fi
if [[ -n "$LOCAL_ERRORS" ]]; then
  echo "config-lint: $LOCAL:" >&2
  while IFS= read -r line; do echo "  ✗ $line" >&2; done <<< "$LOCAL_ERRORS"
fi
[[ -z "$ERRORS" && -z "$LOCAL_ERRORS" ]] || exit 1

if [[ -f "$LOCAL" ]]; then echo "config-lint: OK ($CONFIG + $(basename "$LOCAL"))"; else echo "config-lint: OK ($CONFIG)"; fi
