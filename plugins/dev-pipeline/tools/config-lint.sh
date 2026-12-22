#!/usr/bin/env bash
# config-lint.sh — validate a consumer repo's .claude/second-shift.config.json
#
# Structural validator in bash+jq (no node/ajv dependency, same toolchain as the
# pipeline's shell tools). Mirrors schema/second-shift.config.schema.json; the
# schema file is the documentation contract, this script is the enforcement the
# plugins actually run. Keep the two in lockstep.
#
# Usage: config-lint.sh <config-file>
# Exit:  0 valid · 1 violations (listed on stderr) · 3 usage/IO error
set -euo pipefail

CONFIG="${1:?usage: config-lint.sh <config-file>}"
[[ -f "$CONFIG" ]] || { echo "config-lint: no such file: $CONFIG" >&2; exit 3; }

jq empty "$CONFIG" 2>/dev/null || { echo "config-lint: not valid JSON: $CONFIG" >&2; exit 1; }

# The shipped tier alphabet. A reviewers.modelOverrides value may name a TIER as well as a raw
# dispatch model, so this lint needs the same alphabet check-model-tiers.sh parses — from the same
# authority, review-toolkit's model-tiering.md, rather than a second hardcoded copy that would
# drift from it. The parse block below is pinned to that script's copy by the
# `tier-alphabet-parse` LOCKSTEP markers, which scripts/check-lockstep-pairs.sh discovers and
# compares verbatim. Edit one, edit both.
#
# The alphabet lives in ANOTHER plugin. SECOND_SHIFT_TIER_DOC wins (doctor and onboard set it
# from review-toolkit's enabled installPath); otherwise the sibling resolver below finds it — the
# repo layout, then the newest cached review-toolkit carrying workflows/. The resolver is a copy
# of check-model-tiers.sh's, held by the `sibling-plugin-root` LOCKSTEP markers.
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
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

ERRORS=$(jq -r --argjson shippedTiers "$SHIPPED_TIERS_JSON" --argjson tierDocFound "$TIER_DOC_FOUND" \
  --arg noAlphabet "cannot read the tier alphabet (review-toolkit's model-tiering.md not found)" '
  def err(cond; msg): if cond then [msg] else [] end;
  # A `+` operand that yields `empty` collapses every violation in the chain, and `.field?` on a
  # scalar yields `empty`: descend into a group only once it is known to be an object.
  def entry(p; f): if type == "object" then f else [p + ": must be object"] end;
  def group(p; f): if . == null then [] else entry(p; f) end;
  def strings(p): if type == "array" and any(.[]; type != "string") then [p + ": every entry must be a string"] else [] end;

  if type != "object" then ["the config must be a JSON object"] else

  # ---- top level ----------------------------------------------------------
  # A retired key is rejected by NAME, with what to write instead and the migration pointer, and
  # stays in the allowlist beneath so that message fires INSTEAD of a bare "unknown top-level
  # keys", which would name the key without saying what happened to it. The allowlist entry is
  # message routing: the schema no longer publishes these keys.
  ("(docs/migrations/v2-to-v3.md)") as $v3doc
  | err((.configVersion? | type) != "number"; "configVersion: required number (current: 3)")
  + err(((.configVersion? | type) == "number") and .configVersion > 3;
        "configVersion \(.configVersion) is newer than this plugin understands — upgrade the marketplace pin (docs/releasing.md)")
  + err(((.configVersion? | type) == "number") and .configVersion < 3;
        "configVersion \(.configVersion) predates this plugin (current: 3) — see docs/migrations/v2-to-v3.md for the upgrade path" + (if .configVersion < 2 then " (apply docs/migrations/v1-to-v2.md first)" else "" end))
  + err(has("$schema") and ((."$schema" | type) != "string"); "$schema: must be string")
  + err((.tracker | type) != "object"; "tracker: required object")
  + err(has("baseBranch") and (((.baseBranch | type) != "string") or ((.baseBranch | test("^(origin/|refs/)|[\\s~^:?*\\[\\\\]|^$")))); "baseBranch: must be a bare branch name on origin (e.g. \"develop\"), not origin/<name> or refs/…")
  + err((.commands | type) != "object"; "commands: required object")
  + err(((.commands | type) == "object") and ((.commands | length) == 0); "commands: at least one id required")
  + err(has("stageWorkflows"); "stageWorkflows was removed — a registered stage workflow had stopped running when the staged lane was deleted. Nothing replaced it: an additive check is commands.<id>.extraLanes, run by /dev-pipeline:run after every build. Delete the key from your config (docs/migrations/v1-to-v2.md; the shape is kept as a design record in docs/extending.md §3.6)")
  + err(has("implementDelegates"); "implementDelegates was removed — a registered delegate had stopped being routed to when the staged lane was deleted. The pipeline is outcome-gated and silent on HOW the diff is produced, so a build session may still dispatch the same agent by choice; what has no home is the config-routed surface-to-agent mechanism. Delete the key from your config (docs/migrations/v1-to-v2.md; the shape is kept as a design record in docs/extending.md §3.7)")
  + err(has("planGates"); "planGates was removed — a registered plan gate had stopped running when the staged lane was deleted. There is no plan gate on the pipeline for one to be additive to; the record is judged by /dev-pipeline:review. Delete the key from your config (docs/migrations/v1-to-v2.md; the shape is kept as a design record in docs/extending.md §3.8)")
  + err(has("topology"); "topology was removed in configVersion 3 — nothing reads it: the base branch is the top-level baseBranch (default: the remote default branch), worktrees go under RUN_WORKTREE_ROOT, and commands is keyed by any id. Delete the block " + $v3doc)
  + err(has("gates"); "gates was removed in configVersion 3 — delete the block " + $v3doc)
  + err(has("stageParams"); "stageParams was removed in configVersion 3 — delete the block; webComponentGlobs moves to reviewers.webComponentGlobs " + $v3doc)
  + err(has("grillWaivers"); "grillWaivers was removed in configVersion 3 — config-grill findings are advisory now (doctor and onboard report them as WARN), so there is nothing to waive. Delete the key " + $v3doc)
  + err(
      (keys - ["$schema","configVersion","baseBranch","tracker","commands","reviewers","paths","design","run","topology","gates","stageParams","grillWaivers","stageWorkflows","implementDelegates","planGates"]) != [];
      "unknown top-level keys: " + ((keys - ["$schema","configVersion","baseBranch","tracker","commands","reviewers","paths","design","run","topology","gates","stageParams","grillWaivers","stageWorkflows","implementDelegates","planGates"]) | join(", "))
    )

  # ---- tracker -------------------------------------------------------------
  + err((.tracker | if type == "object" then .type else null end) | IN("github","jira") | not; "tracker.type must be github|jira")
  + (if (.tracker | type) == "object" then (.tracker |
      err(((keys) - ["type","writes","bot","keyPattern","branchPrefix","labels"]) != []; "tracker: unknown keys")
      + err((.writes != null) and ((.writes | type) != "boolean"); "tracker.writes: must be boolean")
      + err((.branchPrefix != null) and ((.branchPrefix | type) != "string"); "tracker.branchPrefix: must be string")
      + err((.keyPattern != null) and ((.keyPattern | type) != "string"); "tracker.keyPattern: must be string")
  # `labels` is tracker-gated and `bot` deliberately is NOT. A label vocabulary is queue
  # machinery, and a JIRA repo has no queue — so that one really is github-only. The bot is a
  # CODE-HOST capability that was modelled on the tracker axis by accident: every key the shape
  # rules below allow (enabled / envVar / wrapperPath / app.*) configures write IDENTITY, and
  # none is claim-specific. Source control is GitHub under both adapters, so a JIRA-tracked
  # repo writes to GitHub on every run and needs the identity exactly as much as a github-
  # tracked one. Rejecting it left those consumers permanently operator-attributed and
  # permanently degraded at the identity arm of the merge boundary. Do not re-add this rule;
  # if the parent name is the complaint, the fix is a configVersion migration, not a refusal.
      + err((.labels != null) and (.type == "jira"); "tracker.labels is github-only (a JIRA repo has no queue/claim/label vocabulary)")
      + (.labels | group("tracker.labels";
          err(((keys) - ["queue","claimed","blockers"]) != []; "tracker.labels: unknown keys")
          + err((.queue != null) and ((.queue | type) != "string"); "tracker.labels.queue: must be string")
          + err((.claimed != null) and ((.claimed | type) != "string"); "tracker.labels.claimed: must be string")
          + err((.blockers != null) and ((.blockers | type) != "array"); "tracker.labels.blockers: must be array")
          + (.blockers | strings("tracker.labels.blockers"))
        ))
      + (.bot | group("tracker.bot";
          err(((keys) - ["enabled","envVar","wrapperPath","app"]) != []; "tracker.bot: unknown keys")
          + err((.enabled != null) and ((.enabled | type) != "boolean"); "tracker.bot.enabled: must be boolean")
          + err((.envVar != null) and ((.envVar | type) != "string"); "tracker.bot.envVar: must be string")
          + err((.wrapperPath != null) and ((.wrapperPath | type) != "string"); "tracker.bot.wrapperPath: must be string")
          + (.app | group("tracker.bot.app"; err(((keys) - ["clientId","appName","privateKeyFilename","installationId"]) != []; "tracker.bot.app: unknown keys")))
        ))
    ) else [] end)

  # ---- retired: topology -----------------------------------------------------
  + (if (.topology | type) == "object" then (.topology |
      err(has("type"); "topology.type was removed in configVersion 3 — there is no topology to declare: each repo is onboarded on its own " + $v3doc)
      + (if (.repos | type) == "object" then (.repos | to_entries | map(
          .key as $id | (.value | if type == "object" then . else {} end) |
            err(has("path"); "topology.repos." + $id + ".path was removed in configVersion 3 — commands and liveRender run in the ticket worktree of the repo the config lives in " + $v3doc)
          + err(has("baseBranch"); "topology.repos." + $id + ".baseBranch was removed in configVersion 3 — move its value to the top-level baseBranch (unset: the remote default branch, origin/HEAD) " + $v3doc)
          + err(has("worktreesDir"); "topology.repos." + $id + ".worktreesDir was removed in configVersion 3 — export RUN_WORKTREE_ROOT instead (default: <parent>/<repo>-worktrees) " + $v3doc)
          + err(has("ticketTag"); "topology.repos." + $id + ".ticketTag was removed in configVersion 3 — nothing routes on it; say the repo in the ticket title or body " + $v3doc)
        ) | add // []) else [] end)
    ) else [] end)

  # ---- commands ------------------------------------------------------------
  # Keyed by an id, and not cross-checked against anything: /dev-pipeline:run uses the sole key,
  # else the key equal to the directory name of this checkout.
  + ((.commands | if type == "object" then . else {} end) | to_entries | map(
      (.key as $repo | .value | entry("commands." + $repo;
        # unitTestScope/testFile: retired keys rejected by NAME, and kept in the unknown-keys
        # allowlist below so this message, not the generic one, is what a consumer sees.
        err(has("unitTestScope"); "commands." + $repo + ".unitTestScope was removed — the unit-test mutation engine that read it was retired, so the key armed nothing. For mutation coverage, add your own mutation tool as a commands.<id>.extraLanes check. Delete the key from your config (docs/migrations/v1-to-v2.md)")
        + err(has("testFile"); "commands." + $repo + ".testFile was removed — it was the retired unit-test mutation engine\u0027s per-spec runner template, read by nothing else. Delete the key from your config (docs/migrations/v1-to-v2.md)")
        + err(has("lintAutofixes"); "commands." + $repo + ".lintAutofixes was removed in configVersion 3 — the scheduler runs lint as a blocking check in the worktree, so configure lint as its non-mutating form (e.g. eslint ., not eslint --fix) and delete the key " + $v3doc)
        + err(((keys) - ["lint","lintAutofixes","typecheck","test","testFile","unitTestScope","format","lanes","extraLanes","testRunners","testSupport","allowUnverified"]) != []; "commands." + $repo + ": unknown keys (note: integrationTest/apiTest were removed in v2.1.6, commands.<repo>.build was removed — ship those tiers via extraLanes; see docs/migrations)")
        # testSupport: globs of helper files the fails-without-the-change leg brings from the head, never runs
        + err(has("testSupport") and (((.testSupport | type) != "array") or ((.testSupport | length) < 1) or any(.testSupport[]?; type != "string" or . == "")); "commands." + $repo + ".testSupport: a non-empty array of file globs")
        + ([to_entries[] | select(.key | IN("lint","typecheck","test","format")) |
            err((.value | type) | IN("string","null") | not; "commands." + $repo + "." + .key + ": must be string or null")
          ] | add // [])
        + err((.allowUnverified? != null) and ((.allowUnverified | type) != "boolean"); "commands." + $repo + ".allowUnverified: must be boolean")
        + ((.lanes // []) | if type != "array" then ["commands." + $repo + ".lanes: must be array"] else (to_entries | map(
            (.key as $li | .value |
              # Entry-shape guard FIRST. Without it a non-object entry is
              # silently accepted: jq evaluates `+` operands right-to-left, and
              # `.name?` on a string/number/array yields `empty`, which collapses
              # the whole chain before `keys` below is ever reached — so the lane
              # lints clean and the verify runner then skips it, reaching a false green.
              # An `and` guard on `keys` alone is NOT sufficient (the sibling
              # field accesses still collapse); the branch must precede them all.
              if (type != "object") then
                ["commands." + $repo + ".lanes[" + ($li|tostring) + "]: must be an object {name, cwd?, commands[]}"]
              else
              err(((keys) - ["name","cwd","commands"]) != []; "commands." + $repo + ".lanes[" + ($li|tostring) + "]: unknown keys")
              + err((.name // "") == ""; "commands." + $repo + ".lanes[" + ($li|tostring) + "].name: required")
              + err((.name != null) and ((.name | type) != "string"); "commands." + $repo + ".lanes[" + ($li|tostring) + "].name: must be string")
              + err((.cwd != null) and ((.cwd | type) != "string"); "commands." + $repo + ".lanes[" + ($li|tostring) + "].cwd: must be string")
              + err((.commands == null); "commands." + $repo + ".lanes[" + ($li|tostring) + "].commands: required")
              + err((.commands != null) and ((.commands | type) != "array"); "commands." + $repo + ".lanes[" + ($li|tostring) + "].commands: must be array")
              + err(((.commands | type) == "array") and ((.commands | length) < 1); "commands." + $repo + ".lanes[" + ($li|tostring) + "].commands: at least one required")
              + (.commands | strings("commands." + $repo + ".lanes[" + ($li|tostring) + "].commands"))
              end
            )
          ) | add // []) end)
        + ((.extraLanes // []) | if type != "array" then ["commands." + $repo + ".extraLanes: must be array"] else (to_entries | map(
            (.key as $i | .value |
              # Same entry-shape guard as lanes[] above. extraLanes was not
              # silent — a non-object entry crashed jq with rc=5 via `.commands`
              # below — but a raw crash is not a lint violation; make it clean.
              if (type != "object") then
                ["commands." + $repo + ".extraLanes[" + ($i|tostring) + "]: must be an object {name, when?, commands[], failureClass?}"]
              else
              err(((keys) - ["name","when","commands","failureClass"]) != []; "commands." + $repo + ".extraLanes[" + ($i|tostring) + "]: unknown keys")
              + err((.name // "") == ""; "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].name: required")
              + err((.name != null) and ((.name | type) != "string"); "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].name: must be string")
              + err((.when != null) and ((.when | type) != "array"); "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].when: must be array")
              + (.when | strings("commands." + $repo + ".extraLanes[" + ($i|tostring) + "].when"))
              + err((.commands != null) and ((.commands | type) != "array"); "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].commands: must be array")
              + err((.commands | if type == "array" then length else 0 end) < 1; "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].commands: at least one required")
              + (.commands | strings("commands." + $repo + ".extraLanes[" + ($i|tostring) + "].commands"))
              + err((.failureClass // "") | IN("FORMAT","LINT_AUTOFIX","TYPE_ERROR","TEST_FAILURE","PLAN_CMD_FAILURE","INFRA") | not; "commands." + $repo + ".extraLanes[" + ($i|tostring) + "].failureClass: must be a closed failure-taxonomy value (FORMAT|LINT_AUTOFIX|TYPE_ERROR|TEST_FAILURE|PLAN_CMD_FAILURE|INFRA)")
              end
            )
          ) | add // []) end)
        # testRunners: which command runs the tagged tests on the fails-without-the-change leg —
        # the first entry whose `when` glob matches the file. `format` says what the leg reads: exit (the default; one file,
        # its exit code), cases (one file, its `case<TAB><passed|failed><TAB><id>` lines; {cases} optional), vitest-json and
        # jest-json (one call over all the files of the runner, its JSON report), junit-xml (one Maven or Gradle call over all the
        # classes of the runner, the XML reports of that tool). Each placeholder belongs to its formats only,
        # and a reporting command must carry the flags that keep the report whole, each in --flag=value form: a space form, a
        # second --reporter or an --outputFile.<x> lets the own config of the runner move or cut the report
        + ((.testRunners // []) | if type != "array" then ["commands." + $repo + ".testRunners: must be array"] else (to_entries | map(
            (.key as $i | .value |
              ("commands." + $repo + ".testRunners[" + ($i|tostring) + "]") as $p |
              if (type != "object") then
                [$p + ": must be an object {when[], command, format?, timeoutSeconds?}"]
              else
              (.format // "exit") as $f | (if (.command | type) == "string" then .command else "" end) as $c
              | ($c | [splits("[[:space:]]+")] | map(select(. != ""))) as $tok
              | err(((keys) - ["when","command","format","timeoutSeconds"]) != []; $p + ": unknown keys")
              + err(has("timeoutSeconds") and (((.timeoutSeconds | type) != "number") or (.timeoutSeconds < 1) or (.timeoutSeconds != (.timeoutSeconds | floor))); $p + ".timeoutSeconds: must be a whole number of seconds, 1 or more")
              + err(((.when | type) != "array") or ((.when | length) < 1) or any(.when[]?; type != "string" or . == ""); $p + ".when: required, a non-empty array of file globs")
              + err(($f | IN("exit","cases","vitest-json","jest-json","junit-xml")) | not; $p + ".format: unknown format " + ($f | tojson) + " — one of exit, cases, vitest-json, jest-json, junit-xml")
              + err(($f != "junit-xml") and ($c | contains("{classes}")); $p + ".command: {classes} belongs to the junit-xml format")
              + if ($f | IN("exit","cases")) then
                  err(((.command | type) != "string") or ($c | contains("{file}") | not); $p + ".command: required, a string that takes the test file as {file}")
                  + err($c | contains("{files}"); $p + ".command: {files} belongs to the vitest-json and jest-json formats; format " + $f + " runs one file, as {file}")
                  + err($c | contains("{report}"); $p + ".command: {report} belongs to the vitest-json and jest-json formats; format " + $f + " reads " + (if $f == "cases" then "its case lines" else "the exit code" end))
                  + err(($f == "exit") and ($c | contains("{cases}")); $p + ".command: {cases} belongs to the cases format; format exit runs the whole file")
                elif ($f | IN("vitest-json","jest-json")) then
                  err(((.command | type) != "string") or ($c | contains("{files}") | not) or ($c | contains("{report}") | not); $p + ".command: format " + $f + " requires {files} and {report}")
                  + err($c | contains("{file}"); $p + ".command: format " + $f + " runs every file in one call, as {files}; {file} is refused")
                  + err($c | contains("{cases}"); $p + ".command: {cases} belongs to the cases format")
                  + (if $f == "vitest-json" then
                      [("--reporter=json","--outputFile={report}","--bail=0") as $r | select($tok | index([$r]) | not) | $p + ".command: format vitest-json requires " + $r]
                      + err(any($tok[]; IN("--reporter","--outputFile","--bail")); $p + ".command: write --reporter, --outputFile and --bail as --flag=value; a space form is refused")
                      + err(([$tok[] | select(startswith("--reporter"))] | length) > 1; $p + ".command: a second --reporter is refused — the JSON report must be the only one")
                      + err(any($tok[]; startswith("--outputFile.")); $p + ".command: --outputFile.<x> is refused — a config outputFile would move the report")
                    else
                      [("--json","--outputFile={report}","--runTestsByPath","--bail=0") as $r | select($tok | index([$r]) | not) | $p + ".command: format jest-json requires " + $r]
                      + err(any($tok[]; IN("--outputFile","--bail")); $p + ".command: write --outputFile and --bail as --flag=value; a space form is refused")
                    end)
                elif $f == "junit-xml" then
                  # {classes} arrives shell-quoted, so a word inside the quotes of the command does not count
                  ($c | gsub("\u0027[^\u0027]*\u0027|\"[^\"]*\""; "_") | [splits("[[:space:]]+")]) as $words
                  # the selector says which tool runs; a command with no selector is Gradle only when it calls gradle by name
                  | (($words | index(["-Dtest={classes}"]) | not) and any($words[]; . == "{classes}" or test("(^|/)gradlew?$"))) as $gradle
                  | err((.command | type) != "string"; $p + ".command: required, a string")
                  + [("{file}","{files}","{cases}") as $r | select($c | contains($r)) | $p + ".command: format junit-xml selects tests by class, as {classes}; " + $r + " is refused"]
                  + (if $gradle then
                      [("{classes}","--continue") as $r | select($words | index([$r]) | not) | $p + ".command: format junit-xml with Gradle requires " + $r + " as its own unquoted word"]
                      + err(any($words[]; . == "--rerun" or . == "cleanTest" or endswith(":cleanTest")) | not; $p + ".command: format junit-xml with Gradle requires --rerun (Gradle 7.6 or later) or cleanTest as its own unquoted word — an up-to-date test task writes no report")
                      + err(any($words[]; . == "--tests" or startswith("--tests=")); $p + ".command: --tests is refused — {classes} already writes it, once per class")
                      + err($words | index(["--fail-fast"]); $p + ".command: --fail-fast is refused — it cuts the report")
                      + err($c | contains("{report}"); $p + ".command: {report} is refused under format junit-xml — no Gradle flag moves the JUnit XML, so it is read from build/test-results/test of each module")
                    else
                      [("-Dtest={classes}","-Dmaven.test.failure.ignore=true","-DfailIfNoTests=false","-Dsurefire.failIfNoSpecifiedTests=false") as $r | select($words | index([$r]) | not) | $p + ".command: format junit-xml requires " + $r + " as its own unquoted word"]
                      + err($c | contains("surefire.skipAfterFailureCount"); $p + ".command: -Dsurefire.skipAfterFailureCount is refused, with any value — it cuts the report")
                      + err($c | contains("{report}"); $p + ".command: {report} is refused under format junit-xml — no Maven flag moves the Surefire reports, so they are read from target/surefire-reports of each module")
                    end)
                else [] end
              end
            )
          ) | add // []) end)
      ))
    ) | add // [])

  # ---- reviewers -----------------------------------------------------------
  + (.reviewers | group("reviewers";
      (["haiku","sonnet","opus","fable"]) as $models
      | ($shippedTiers + ((.tierMap // {}) | if type == "object" then keys else [] end)) as $tiers
      | err(((keys) - ["add","remove","default","modelOverrides","tierMap","webComponentGlobs"]) != []; "reviewers: unknown keys")
      + err((.webComponentGlobs? != null) and ((.webComponentGlobs | type) != "array"); "reviewers.webComponentGlobs: must be array")
      + ((.webComponentGlobs // []) | if type == "array" then (map(select((type) != "string")) | if length > 0 then ["reviewers.webComponentGlobs: every entry must be a string"] else [] end) else [] end)
      + err((.add? != null) and ((.add | type) != "array"); "reviewers.add: must be array")
      + err((.remove? != null) and ((.remove | type) != "array"); "reviewers.remove: must be array")
      + ((.remove // []) | if type == "array" then (map(select((type) != "string")) | if length > 0 then ["reviewers.remove: every entry must be a string"] else [] end) else [] end)
      + err(has("default"); "reviewers.default was removed — nothing read it: the review of the lane dispatches no reviewer panel, and review-lead ignored it. Delete the key " + $v3doc)
      + ((.add | if type == "array" then . else [] end) | to_entries | map(
          ("reviewers.add[" + (.key|tostring) + "]") as $p | .value | entry($p;
            err(((keys) - ["name","dimensions"]) != []; $p + ": unknown keys")
            + err((.name // "") == ""; $p + ".name: required")
            + err((.name != null) and ((.name | type) != "string"); $p + ".name: must be string")
            + err((.dimensions != null) and ((.dimensions | type) != "array"); $p + ".dimensions: must be array")
            + (.dimensions | strings($p + ".dimensions"))
          )
        ) | add // [])
      # tierMap VALUES are raw dispatch models — that closed enum is the real one, and the
      # schema still declares it. Validated before modelOverrides because the effective
      # alphabet below is built from its keys.
      + err((.tierMap? != null) and ((.tierMap | type) != "object"); "reviewers.tierMap: must be object")
      + ((.tierMap // {}) | if type == "object" then (to_entries | map(
          err((.value | type) != "string" or (.value | IN("haiku","sonnet","opus","fable") | not); "reviewers.tierMap." + .key + ": must be haiku|sonnet|opus|fable")
        ) | add // []) else [] end)
      # A modelOverrides value is the closed UNION of the dispatch models and the EFFECTIVE
      # tier alphabet — the shipped tiers merged with any this config declares. This is the
      # cross-field constraint JSON Schema cannot express, which is why the schema half
      # degrades to a bare string and the real check lives here.
      + (.modelOverrides | group("reviewers.modelOverrides"; to_entries | map(
          err((.value | IN(($models + $tiers)[])) | not;
              "reviewers.modelOverrides." + .key + ": " + (if $tierDocFound
                then "must name a dispatch model (haiku, sonnet, opus, fable) or a tier in the effective tierMap"
                else $noAlphabet end))
        ) | add // []))
    ))

  # ---- paths / run / design ------------------------------------------------
  + (.paths | group("paths";
      err(has("pipelineStateDir"); "paths.pipelineStateDir was removed — the intake receipt and the run logs always live in .claude/pipeline-state. Delete the key " + $v3doc)
      + err(((keys) - ["plansDir","pipelineStateDir","runtimeData"]) != []; "paths: unknown keys")
      + err((.plansDir != null) and ((.plansDir | type) != "string"); "paths.plansDir: must be string")
      + err((.runtimeData != null) and ((.runtimeData | type) != "array"); "paths.runtimeData: must be array")
      + ((.runtimeData // []) | if type == "array" then (map(select((type) != "string")) | if length > 0 then ["paths.runtimeData: every entry must be a string"] else [] end) else [] end)
    ))
  + (.run | group("run";
      err(((keys) - ["maxRounds","checksRedMax","buildTimeoutSeconds","reviewTimeoutSeconds","laneTimeoutSeconds","costCeilingUsd"]) != []; "run: unknown keys")
      + err((.maxRounds? != null) and (((.maxRounds | type) != "number") or (.maxRounds != (.maxRounds | floor)) or (.maxRounds < 1)); "run.maxRounds: must be an integer >= 1")
      + err((.checksRedMax? != null) and (((.checksRedMax | type) != "number") or (.checksRedMax != (.checksRedMax | floor)) or (.checksRedMax < 1)); "run.checksRedMax: must be an integer >= 1")
      + err((.buildTimeoutSeconds? != null) and (((.buildTimeoutSeconds | type) != "number") or (.buildTimeoutSeconds != (.buildTimeoutSeconds | floor)) or (.buildTimeoutSeconds < 60)); "run.buildTimeoutSeconds: must be an integer >= 60")
      + err((.reviewTimeoutSeconds? != null) and (((.reviewTimeoutSeconds | type) != "number") or (.reviewTimeoutSeconds != (.reviewTimeoutSeconds | floor)) or (.reviewTimeoutSeconds < 60)); "run.reviewTimeoutSeconds: must be an integer >= 60")
      + err((.laneTimeoutSeconds? != null) and (((.laneTimeoutSeconds | type) != "number") or (.laneTimeoutSeconds != (.laneTimeoutSeconds | floor)) or (.laneTimeoutSeconds < 60)); "run.laneTimeoutSeconds: must be an integer >= 60")
      + err((.costCeilingUsd? != null) and (((.costCeilingUsd | type) != "number") or (.costCeilingUsd <= 0)); "run.costCeilingUsd: must be a number > 0")
    ))
  + (.design | group("design";
      err(((keys) - ["provider","liveRender"]) != []; "design: unknown keys")
      + err((.provider // "") | IN("figma","claude-design") | not; "design.provider must be figma|claude-design")
      + (.liveRender | group("design.liveRender";
          err(has("tolerancePx"); "design.liveRender.tolerancePx was removed in configVersion 3 — the pixel-tolerance compare is replaced by the route smoke /dev-pipeline:run runs after every build; set design.liveRender.smokeCommand " + $v3doc)
          + err(has("cwd"); "design.liveRender.cwd was removed in configVersion 3 — the render command runs in the ticket worktree; put any cd into the command itself; if it named another repo, move design into that repo config " + $v3doc)
          + err(((keys) - ["command","readyProbe","smokeCommand","servers","storageState","tolerancePx","cwd"]) != []; "design.liveRender: unknown keys")
          + err((.command // "") == ""; "design.liveRender.command: required")
          + err((.command != null) and ((.command | type) != "string"); "design.liveRender.command: must be string")
          + err(((.command | type) == "string") and (.command != "") and (.command | contains("{out}") | not); "design.liveRender.command: must take the screenshot path as {out}")
          + err((.smokeCommand != null) and ((.smokeCommand | type) != "string"); "design.liveRender.smokeCommand: must be string")
          + ([("{route}","{mustShow}") as $ph | select((.smokeCommand | type) == "string" and (.smokeCommand | contains($ph) | not)) | "design.liveRender.smokeCommand: must take " + $ph])
          + err((.readyProbe != null) and ((.readyProbe | type) != "string"); "design.liveRender.readyProbe: must be string")
          + err((.storageState != null) and ((.storageState | type) != "string"); "design.liveRender.storageState: must be string")
          + ((.servers // []) | if type != "array" then ["design.liveRender.servers: must be array"] else
              ([.[] | objects | .name | strings] | group_by(.) | map(select(length > 1) | .[0])) as $dups
              | err($dups != []; "design.liveRender.servers: duplicate name " + ($dups | join(", ")))
              + (to_entries | map(.key as $i | .value | ("design.liveRender.servers[" + ($i|tostring) + "]") as $p |
                  if type != "object" then [$p + ": must be an object {name, start, port, readyUrl, envFile?, envTemplate?}"] else
                  err(((keys) - ["name","start","port","readyUrl","envFile","envTemplate"]) != []; $p + ": unknown keys")
                  + ([("name","start","readyUrl") as $k | select((.[$k] | type) != "string" or .[$k] == "") | $p + "." + $k + ": required, a non-empty string"])
                  + ([("envFile","envTemplate") as $k | select(has($k) and .[$k] != null and (.[$k] | type) != "string") | $p + "." + $k + ": must be string"])
                  + err(((.port | type) != "number") or (.port != (.port | floor)) or (.port < 1) or (.port > 65535); $p + ".port: required, one port, an integer from 1 to 65535")
                  + ([("start","readyUrl") as $k | select((.[$k] | type) == "string" and .[$k] != "" and (.[$k] | contains("{port}") | not)) | $p + "." + $k + ": must take {port}"])
                  + err((.envTemplate != null) and (.envFile == null); $p + ".envTemplate: needs envFile")
                  + err(((.start | type) == "string") and (.start | contains("{envFile}")) and (.envFile == null); $p + ".start: takes {envFile}, which needs envFile")
                  end) | add // [])
            end)
        ))
    ))

  # ---- retired: gates, stageParams ---------------------------------------------
  + (if (.gates | type) == "object" then (.gates |
      err(has("mutation"); "gates.mutation was removed in configVersion 3 — nothing read it; for mutation coverage, add your own mutation tool as a commands.<id>.extraLanes check " + $v3doc)
      + err(has("figma"); "gates.figma was removed in v2 — use design: {\"provider\": ...} (docs/migrations/v1-to-v2.md)")
      + err(has("apiTests"); "gates.apiTests was removed in v2 — ship an API-test tier via commands.<id>.extraLanes (docs/migrations/v1-to-v2.md)")
      + err(has("costTracking"); "gates.costTracking was removed in v2.1.6 — the toggle had no reader (docs/migrations/v1-to-v2.md)")
    ) else [] end)
  + (if (.stageParams | type) == "object" then (.stageParams |
      err(has("visualCapture"); "stageParams.visualCapture was removed — the advisory smoke-capture has no reader. The design check is the route smoke, design.liveRender.smokeCommand " + $v3doc)
      + err(has("planFilePattern"); "stageParams.planFilePattern was removed in configVersion 3 — the committed intake record is always <paths.plansDir>/<repo>-<key>-decisions.md " + $v3doc)
      + err(has("requiredLabels"); "stageParams.requiredLabels was removed in configVersion 3 — the label vocabulary is tracker.labels (queue, claimed, and tracker.labels.blockers for the do-not-pick-up set; github only — under jira delete the key, nothing replaces it) " + $v3doc)
      + err(has("webComponentGlobs"); "stageParams.webComponentGlobs moved to reviewers.webComponentGlobs in configVersion 3 — same value, new key " + $v3doc)
      + err(has("formatGlob"); "stageParams.formatGlob was removed in configVersion 3 — nothing read it; the format check is commands.<id>.format " + $v3doc)
      + err(has("inertPattern"); "stageParams.inertPattern was removed in configVersion 3 — every configured check runs on every build, so there is no inert-diff classifier to override " + $v3doc)
    ) else [] end)

  end
  | .[]
' "$CONFIG")

# The per-engineer override beside the config (run.sh C6a): it may set tracker.branchPrefix and the
# bot's GitHub App keys, and nothing else, and it stays out of git. run.sh refuses the
# same three shapes; linting them here surfaces them in doctor and onboard before a run trips on them.
# The app keys are checked by name only, any value type, as the committed block is. Every leaf counts,
# false and null included: paths(scalars) skips those, so a local `"enabled": false` went unnamed.
LOCAL="${CONFIG%.json}.local.json"
LOCAL_ERRORS=""
if [[ -f "$LOCAL" ]]; then
  LOCAL_ERRORS=$(jq -r '
    if type != "object" then "not a JSON object"
    else
      (paths(type | IN("object","array") | not) | map(tostring)
        | select(. != ["tracker","branchPrefix"])
        | select(.[0:3] != ["tracker","bot","app"] or length < 4
            or (.[3] | IN("clientId","appName","privateKeyFilename","installationId") | not))
        | "\(join(".")): the per-engineer file may set tracker.branchPrefix and tracker.bot.app.{clientId,appName,privateKeyFilename,installationId} only; team settings belong in the committed config"),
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
