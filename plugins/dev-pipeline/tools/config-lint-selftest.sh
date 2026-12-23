#!/usr/bin/env bash
# config-lint-selftest.sh — fixture-driven selftest for config-lint.sh
# Valid fixtures must pass; invalid fixtures must fail AND mention the expected violation.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINT="$HERE/config-lint.sh"
FIX="$HERE/config-lint-fixtures"
FAILS=0

# One mktemp root for the whole suite. Two cases below need scratch space, and a second
# per-case `trap ... EXIT` would silently REPLACE the first — leaving the earlier dir behind.
TMPROOT="$(mktemp -d)"
trap 'rm -rf "$TMPROOT"' EXIT

# Set only when the modelOverrides lockstep cannot run because its repo-only artifact is
# absent AND this tree is not the monorepo. Consumed at the tail: the suite exits 77 — the
# named, counted skip tools/install-topology-selftest.sh hoists — and it does so ONLY if no
# other assertion failed. A real failure always outranks a skip.
SKIP_REASON=""

check() { # $1 = label, $2 = expectation result (0 ok / 1 fail)
  if [[ "$2" -eq 0 ]]; then echo "  ✓ $1"; else echo "  ✗ $1"; FAILS=$((FAILS + 1)); fi
}

echo "config-lint selftest:"

for f in "$FIX"/valid-*.json; do
  if "$LINT" "$f" > /dev/null 2>&1; then check "$(basename "$f") passes" 0; else check "$(basename "$f") passes" 1; fi
done

expect_violation() { # $1 = fixture, $2 = expected substring in error output
  local out
  if out=$("$LINT" "$FIX/$1" 2>&1); then
    check "$1 fails" 1
  elif grep -qF "$2" <<< "$out"; then
    check "$1 fails mentioning '$2'" 0
  else
    check "$1 fails mentioning '$2' (got: $(head -3 <<< "$out" | tr '\n' ' '))" 1
  fi
}

# The negative form. A retired top-level key is rejected by NAME, and the generic
# "unknown top-level keys" must stay silent on it — an assertion expect_violation cannot
# make, since both messages come out of the same failing run and grep would find either.
expect_no_violation() { # $1 = fixture, $2 = substring that must NOT appear in any VIOLATION line
  # Violation lines only (`✗ …`): the header line carries the fixture's path, and the install-topology
  # guard stages suites under a mktemp dir literally named `install-topology.XXXXXX` — a whole-output
  # grep for 'topology' matched the path and redded the guard on every run.
  local out violations
  out=$("$LINT" "$FIX/$1" 2>&1) || true
  violations=$(grep -E '^[[:space:]]*✗' <<< "$out" || true)
  if grep -qF "$2" <<< "$violations"; then
    check "$1 does NOT also say '$2' (got: $(head -3 <<< "$out" | tr '\n' ' '))" 1
  else
    check "$1 does NOT also say '$2'" 0
  fi
}

expect_violation invalid-bad-smokecommand.json      "design.liveRender.smokeCommand: must be string"
expect_violation invalid-bad-tracker.json           "tracker.type must be github|jira"
expect_violation invalid-bad-basebranch.json        "baseBranch: must be a bare branch name on origin"
# commands is keyed by an id the scheduler resolves (the sole key, else this checkout's directory
# name) and is no longer cross-checked against anything: a second key is legal. The fixture still
# fails, on its modelOverrides typo, so the no-violation assertion reads a real failing run.
expect_no_violation invalid-unknown-repo-and-tier.json "commands keyed by unknown repo ids"
expect_violation invalid-unknown-repo-and-tier.json "reviewers.modelOverrides.security-reviewer: must name a dispatch model (haiku, sonnet, opus, fable) or a tier in the effective tierMap"
# The schema half of modelOverrides is a bare string (the legal set is a cross-field union it
# cannot express), so config-lint is the ONLY thing rejecting a mistyped override: a tier-shaped
# typo must still fail, and tierMap values keep the real closed enum.
expect_violation invalid-override-unknown-tier.json  "reviewers.modelOverrides.security-reviewer: must name a dispatch model"
expect_violation invalid-bad-tiermap-value.json      "reviewers.tierMap.code: must be haiku|sonnet|opus|fable"
expect_violation invalid-tracker-unknown-key.json   "tracker: unknown keys"
expect_violation invalid-bad-design-provider.json   "design.provider must be figma|claude-design"
expect_violation invalid-bad-liverender.json        "design.liveRender: unknown keys"
expect_violation invalid-bad-liverender.json        "design.liveRender.command: required"
expect_violation invalid-bad-extralane.json         "extraLanes[0].failureClass: must be a closed failure-taxonomy value"
# testRunners (#1040 D-3): the file-to-runner map of the fails-without-the-change leg. valid-test-runners.json (in the
# valid-*.json loop) fails when the key is missing from the commands allowlist; each malformed entry is named on its own
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[0].command: required, a string that takes the test file as {file}"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[1].when: required, a non-empty array of file globs"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[2]: unknown keys"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[2].when: required"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[3]: must be an object {when[], command, format?, timeoutSeconds?}"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[4].timeoutSeconds: must be a whole number of seconds, 1 or more"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[5].timeoutSeconds: must be a whole number of seconds, 1 or more"
expect_violation invalid-bad-test-runners.json      "commands.app.testRunners[6].timeoutSeconds: must be a whole number of seconds, 1 or more"
expect_violation invalid-bad-test-runners.json      "commands.web.testRunners: must be array"
expect_no_violation invalid-bad-test-runners.json   "commands.app: unknown keys"
# #1053 AC-10 / D-5: a runner's format decides its placeholders and, for a reporting format, the flags that keep the report
# whole. valid-reporting-runners.json (in the valid-*.json loop) carries each format's accepted form and testSupport; each
# entry of the invalid fixture is refused for its own reason
R=invalid-bad-reporting-runners.json
expect_violation "$R" 'commands.app.testRunners[0].format: unknown format "tap" — one of exit, cases, vitest-json, jest-json'
expect_violation "$R" "commands.app.testRunners[1].command: format vitest-json requires {files} and {report}"
expect_violation "$R" "commands.app.testRunners[1].command: format vitest-json runs every file in one call, as {files}; {file} is refused"
expect_violation "$R" "commands.app.testRunners[1].command: format vitest-json requires --outputFile={report}"
expect_violation "$R" "commands.app.testRunners[2].command: format vitest-json requires --reporter=json"
expect_violation "$R" "commands.app.testRunners[2].command: write --reporter, --outputFile and --bail as --flag=value; a space form is refused"
expect_violation "$R" "commands.app.testRunners[3].command: a second --reporter is refused"
expect_violation "$R" "commands.app.testRunners[3].command: --outputFile.<x> is refused"
expect_violation "$R" "commands.app.testRunners[4].command: format jest-json requires --runTestsByPath"
expect_violation "$R" "commands.app.testRunners[4].command: format jest-json requires --outputFile={report}"
expect_violation "$R" "commands.app.testRunners[4].command: write --outputFile and --bail as --flag=value; a space form is refused"
expect_violation "$R" "commands.app.testRunners[5].command: {cases} belongs to the cases format; format exit runs the whole file"
expect_violation "$R" "commands.app.testRunners[5].command: {report} belongs to the vitest-json and jest-json formats; format exit reads the exit code"
expect_violation "$R" "commands.app.testRunners[6].command: required, a string that takes the test file as {file}"
expect_violation "$R" "commands.app.testRunners[6].command: {files} belongs to the vitest-json and jest-json formats; format cases runs one file, as {file}"
expect_violation "$R" "commands.web.testSupport: a non-empty array of file globs"
expect_violation "$R" "commands.api.testSupport: a non-empty array of file globs"
expect_no_violation "$R" "commands.app.testRunners[3].command: format vitest-json requires"
expect_violation "$R" "one of exit, cases, vitest-json, jest-json, junit-xml"
for w in "-Dtest={classes}" "-Dmaven.test.failure.ignore=true" "-DfailIfNoTests=false" "-Dsurefire.failIfNoSpecifiedTests=false"; do
  expect_violation "$R" "commands.app.testRunners[7].command: format junit-xml requires $w as its own unquoted word"
  expect_no_violation "$R" "commands.app.testRunners[9].command: format junit-xml requires $w"
done
# a quoted word and a flag with another value do not count
expect_violation "$R" "commands.app.testRunners[8].command: format junit-xml requires -Dtest={classes}"
expect_violation "$R" "commands.app.testRunners[8].command: format junit-xml requires -Dmaven.test.failure.ignore=true"
expect_violation "$R" "commands.app.testRunners[8].command: format junit-xml requires -DfailIfNoTests=false"
expect_no_violation "$R" "commands.app.testRunners[8].command: format junit-xml requires -Dsurefire.failIfNoSpecifiedTests=false"
expect_violation "$R" "commands.app.testRunners[9].command: -Dsurefire.skipAfterFailureCount is refused"
for w in "{file}" "{files}" "{cases}"; do
  expect_violation "$R" "commands.app.testRunners[9].command: format junit-xml selects tests by class, as {classes}; $w is refused"
done
expect_violation "$R" "commands.app.testRunners[9].command: {report} is refused under format junit-xml"
for i in 10 11 12 13; do
  expect_violation "$R" "commands.app.testRunners[$i].command: {classes} belongs to the junit-xml format"
done
expect_violation "$R" "commands.app.testRunners[14].command: required, a string"
# Gradle: [15] and [16] name the tool and no selector, [17] is whole but carries each refused word, [18] is a wrapper script
for i in 15 16; do
  for w in "{classes} as its own" "--continue as its own" "--rerun (Gradle 7.6 or later) or cleanTest"; do
    expect_violation "$R" "commands.app.testRunners[$i].command: format junit-xml with Gradle requires $w"
  done
done
for i in 15 16 17 18; do
  expect_no_violation "$R" "commands.app.testRunners[$i].command: format junit-xml requires -D"
done
expect_no_violation "$R" "commands.app.testRunners[17].command: format junit-xml with Gradle requires"
expect_violation "$R" "commands.app.testRunners[17].command: --tests is refused"
expect_violation "$R" "commands.app.testRunners[17].command: --fail-fast is refused"
for w in "{file}" "{files}" "{cases}"; do
  expect_violation "$R" "commands.app.testRunners[17].command: format junit-xml selects tests by class, as {classes}; $w is refused"
done
expect_violation "$R" "commands.app.testRunners[17].command: {report} is refused under format junit-xml — no Gradle flag moves the JUnit XML, so it is read from build/test-results/test"
expect_violation "$R" "commands.app.testRunners[18].command: --tests is refused"
expect_violation "$R" "commands.app.testRunners[18].command: format junit-xml with Gradle requires --continue"
expect_no_violation "$R" "commands.app.testRunners[18].command: format junit-xml with Gradle requires --rerun"
for i in 7 8 9; do
  expect_no_violation "$R" "commands.app.testRunners[$i].command: format junit-xml with Gradle"
done
expect_no_violation "$R" "commands.app: unknown keys"

# --- configVersion. The PRIOR version is the case a real consumer hits at the bump; it must be
# rejected WITH the migration-doc pointer, never a bare "invalid".
expect_violation invalid-configversion-2.json       "configVersion 2 predates this plugin (current: 3) — see docs/migrations/v2-to-v3.md for the upgrade path"
expect_violation invalid-configversion-1.json       "configVersion 1 predates this plugin (current: 3) — see docs/migrations/v2-to-v3.md"
expect_violation invalid-configversion-1.json       "apply docs/migrations/v1-to-v2.md first"
expect_violation invalid-configversion-0.json       "configVersion 0 predates this plugin (current: 3)"
expect_violation invalid-configversion-4.json       "configVersion 4 is newer than this plugin understands — upgrade the marketplace pin (docs/releasing.md)"
# The v3 shape needs no topology: a v2 config that only bumped the number must not be told
# topology is REQUIRED — it is told the block is gone.
expect_no_violation valid-standalone-minimal.json   "topology"

# --- Retired keys. Each is rejected by NAME with the migration pointer, never by the generic
# unknown-keys arm, which would name the key without saying what happened to it or what to write
# instead. Each fixture carries WELL-FORMED values, because the key itself is the violation.
expect_violation invalid-removed-topology.json      "topology was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.type was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.repos.be.path was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.repos.be.baseBranch was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.repos.be.worktreesDir was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.repos.be.ticketTag was removed in configVersion 3"
expect_violation invalid-removed-topology.json      "topology.repos.fe.baseBranch was removed in configVersion 3"
expect_no_violation invalid-removed-topology.json   "unknown top-level keys"
expect_violation invalid-removed-gates.json         "gates was removed in configVersion 3"
expect_violation invalid-removed-gates.json         "gates.mutation was removed in configVersion 3"
expect_violation invalid-removed-gates.json         "gates.costTracking was removed in v2.1.6"
expect_no_violation invalid-removed-gates.json      "gates: unknown keys"
expect_violation invalid-v1-gates-figma.json        'gates.figma was removed in v2 — use design: {"provider": ...} (docs/migrations/v1-to-v2.md)'
expect_violation invalid-removed-grillwaivers.json  "grillWaivers was removed in configVersion 3"
expect_no_violation invalid-removed-grillwaivers.json "unknown top-level keys"
expect_violation invalid-removed-stageparams.json   "stageParams was removed in configVersion 3"
expect_violation invalid-removed-stageparams.json   "stageParams.planFilePattern was removed in configVersion 3"
expect_violation invalid-removed-stageparams.json   "stageParams.requiredLabels was removed in configVersion 3"
expect_violation invalid-removed-stageparams.json   "tracker.labels.blockers"
expect_violation invalid-removed-stageparams.json   "stageParams.webComponentGlobs moved to reviewers.webComponentGlobs in configVersion 3"
expect_violation invalid-removed-stageparams.json   "stageParams.formatGlob was removed in configVersion 3"
expect_violation invalid-removed-stageparams.json   "stageParams.inertPattern was removed in configVersion 3"
expect_no_violation invalid-removed-stageparams.json "unknown top-level keys"
expect_no_violation invalid-removed-stageparams.json "stageParams: unknown keys"
expect_violation invalid-bad-viewport.json          "stageParams.visualCapture was removed —"
expect_violation invalid-removed-liverender-keys.json "design.liveRender.tolerancePx was removed in configVersion 3"
expect_violation invalid-removed-liverender-keys.json "design.liveRender.cwd was removed in configVersion 3"
expect_no_violation invalid-removed-liverender-keys.json "design.liveRender: unknown keys"
# Every retirement above points at the one doc that says what to write instead.
expect_violation invalid-removed-liverender-keys.json "(docs/migrations/v2-to-v3.md)"

# --- reviewers.webComponentGlobs: the new home of the web-component surface. The valid fixture
# (valid-schema-key-standalone.json, in the valid-*.json loop) fails when the key is missing from
# the reviewers allowlist; these pin the type checks it carried under stageParams.
expect_no_violation valid-schema-key-standalone.json "reviewers: unknown keys"
expect_violation invalid-webcomponentglobs-entry.json "reviewers.webComponentGlobs: every entry must be a string"

# EP-6/7/8 retired earlier. Same mechanic: the key is the violation, the rejection names it, and
# the generic rejection must NOT also fire.
expect_violation invalid-bad-stageworkflow.json     "stageWorkflows was removed —"
expect_violation invalid-bad-plangate.json          "planGates was removed —"
expect_no_violation invalid-bad-stageworkflow.json  "unknown top-level keys"
expect_no_violation invalid-bad-plangate.json       "unknown top-level keys"
# commands.<id>.unitTestScope / .testFile — the nested-key sibling of the same mechanic.
expect_violation invalid-removed-mutation-keys.json "commands.host.unitTestScope was removed —"
expect_violation invalid-removed-mutation-keys.json "commands.host.testFile was removed —"
expect_no_violation invalid-removed-mutation-keys.json "commands.host: unknown keys"
# commands.<id>.lintAutofixes left with configVersion 3: rejected by NAME whatever its value, and never
# as the generic unknown-keys message.
expect_violation invalid-removed-lintautofixes.json "commands.app.lintAutofixes was removed in configVersion 3"
expect_violation invalid-removed-lintautofixes.json "docs/migrations/v2-to-v3.md"
expect_no_violation invalid-removed-lintautofixes.json "commands.app: unknown keys"
expect_violation invalid-removed-lintautofixes-false.json "commands.app.lintAutofixes was removed in configVersion 3"
expect_violation invalid-removed-reviewers-default.json "reviewers.default was removed"
expect_violation invalid-removed-reviewers-default.json "Delete the key (docs/migrations/v2-to-v3.md)"
expect_no_violation invalid-removed-reviewers-default.json "reviewers: unknown keys"
expect_violation invalid-removed-reviewers-default-empty.json "reviewers.default was removed"
expect_no_violation invalid-removed-reviewers-default-empty.json "reviewers: unknown keys"
expect_violation invalid-removed-pipelinestatedir.json "paths.pipelineStateDir was removed"
expect_violation invalid-removed-pipelinestatedir.json "Delete the key (docs/migrations/v2-to-v3.md)"
expect_no_violation invalid-removed-pipelinestatedir.json "paths: unknown keys"
# run and paths.runtimeData: rejected by name whatever the value, null included, with one violation and no generic one
expect_one_removed() { # $1 = label, $2 = config, $3... = substrings the one violation carries
  local out rc=0 violations s label="$1" file="$2"; shift 2
  out=$("$LINT" "$file" 2>&1) || rc=$?
  violations=$(grep '✗' <<< "$out" || true)
  if [[ "$rc" -ne 1 || "$(grep -c '✗' <<< "$violations")" -ne 1 ]]; then check "$label is one violation (rc=$rc, got: $(tr '\n' ' ' <<< "$out"))" 1; return; fi
  for s in "$@"; do grep -qF -- "$s" <<< "$violations" || { check "$label names '$s' (got: $violations)" 1; return; }; done
  check "$label is rejected by name, once, with the migration step" 0
}
RUN_WANT=("run was removed —" RUN_BUILD_TIMEOUT RUN_REVIEW_TIMEOUT RUN_LANE_TIMEOUT RUN_CHECKS_RED_MAX RUN_COST_CEILING --max-rounds "Delete the key (docs/migrations/v2-to-v3.md)")
RTD_WANT=("paths.runtimeData was removed —" "no longer keeps a worktree for ignored data" "Delete the key (docs/migrations/v2-to-v3.md)")
expect_one_removed invalid-removed-run.json "$FIX/invalid-removed-run.json" "${RUN_WANT[@]}"
expect_one_removed invalid-removed-runtimedata.json "$FIX/invalid-removed-runtimedata.json" "${RTD_WANT[@]}"
for v in null '{}' '"x"'; do
  jq --argjson v "$v" '.run = $v' "$FIX/valid-standalone-minimal.json" > "$TMPROOT/removed.json"
  expect_one_removed "run = $v" "$TMPROOT/removed.json" "${RUN_WANT[@]}"
done
for v in null '[]' '"x"'; do
  jq --argjson v "$v" '.paths = {runtimeData: $v}' "$FIX/valid-standalone-minimal.json" > "$TMPROOT/removed.json"
  expect_one_removed "paths.runtimeData = $v" "$TMPROOT/removed.json" "${RTD_WANT[@]}"
done
# tracker.bot: rejected by name whatever its value and tracker, with one violation and no generic one
BOT_MSG="tracker.bot was removed — second-shift writes as your own gh and git login. Delete the block (docs/migrations/v2-to-v3.md)"
for t in github jira; do
  for v in null '{}' '{"enabled":false}' '{"enabled":true,"wrapperPath":"~/w.sh","app":{"appName":"acme"}}' '"x"'; do
    jq --arg t "$t" --argjson v "$v" '.tracker = {type: $t, bot: $v}' "$FIX/valid-standalone-minimal.json" > "$TMPROOT/bot.json"
    bot_out=$("$LINT" "$TMPROOT/bot.json" 2>&1) && bot_rc=0 || bot_rc=$?
    if [[ "$bot_rc" -eq 1 && "$(grep '✗' <<< "$bot_out")" == "  ✗ $BOT_MSG" ]]; then check "$t: tracker.bot = $v is rejected by name, once" 0
    else check "$t: tracker.bot = $v is rejected by name, once (rc=$bot_rc, got: $(tr '\n' ' ' <<< "$bot_out"))" 1; fi
  done
done

# --- the config-lint type-check gaps. One packed fixture, one assertion per mutant class it
# must KILL.
expect_violation invalid-type-gaps.json             "reviewers.remove: must be array"
expect_violation invalid-type-gaps.json             "commands.host.extraLanes[0].when: must be array"
expect_violation invalid-type-gaps.json             "paths.plansDir: must be string"
expect_violation invalid-type-gaps.json             "implementDelegates was removed —"
expect_violation invalid-type-gaps.json             "commands.host.lanes[0].cwd: must be string"
expect_violation invalid-type-gaps.json             "commands.host.lanes[0].commands: must be array"
expect_violation invalid-type-gaps.json             "commands.host.lanes[1].commands: at least one required"
expect_violation invalid-type-gaps.json             "reviewers.webComponentGlobs: must be array"

# --- a non-object lanes[]/extraLanes[] entry must be a CLEAN violation. Without the entry-shape
# guard a string/number/array lane lint-clean-passed (jq's right-to-left `+` and `.name?`-on-a-
# string yielding `empty` collapsed the whole chain), and the scheduler would then skip it — a
# false green. The trailing well-formed lane proves the guard is per-entry.
expect_violation invalid-bad-lane-shape.json        "commands.host.lanes[0]: must be an object"
expect_violation invalid-bad-lane-shape.json        "commands.host.lanes[1]: must be an object"
expect_violation invalid-bad-lane-shape.json        "commands.host.lanes[2]: must be an object"
expect_violation invalid-bad-lane-shape.json        "commands.host.lanes[3]: must be an object"
expect_violation invalid-bad-lane-shape.json        "commands.host.extraLanes[0]: must be an object"

# --- a non-object group is a named violation, and the rest of the config is still linted: each fixture
# also carries an unknown top-level key that must still be reported.
for g in tracker:tracker commands:commands commands-entry:commands.web tracker-labels:tracker.labels \
    reviewers:reviewers \
    reviewers-add-entry:'reviewers.add[0]' reviewers-modeloverrides:reviewers.modelOverrides \
    reviewers-tiermap:reviewers.tierMap paths:paths design:design design-liverender:design.liveRender; do
  f="invalid-non-object-${g%%:*}.json"
  case "${g#*:}" in tracker|commands) msg="${g#*:}: required object" ;; *) msg="${g#*:}: must be object" ;; esac
  expect_violation "$f" "$msg"
  expect_violation "$f" "unknown top-level keys: bogus"
done

# --- the route smoke substitutes its placeholders blindly, so a template without them greens every row.
expect_violation invalid-liverender-placeholders.json "design.liveRender.command: must take the screenshot path as {out}"
expect_violation invalid-liverender-placeholders.json "design.liveRender.smokeCommand: must take {route}"
expect_violation invalid-liverender-placeholders.json "design.liveRender.smokeCommand: must take {mustShow}"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[0].start: must take {port}"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[0].readyUrl: must take {port}"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[0].port: required, one port, an integer from 1 to 65535"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[0].envTemplate: needs envFile"
expect_violation invalid-liverender-servers.json "design.liveRender.servers: duplicate name api"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[1].port: required, one port, an integer from 1 to 65535"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[1]: unknown keys"
expect_no_violation invalid-liverender-servers.json "design.liveRender.servers[2].port"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[1].start: takes {envFile}, which needs envFile"
expect_violation invalid-liverender-servers.json "design.liveRender.servers[2].name: required, a non-empty string"
expect_no_violation invalid-liverender-servers.json "design.liveRender: unknown keys"
expect_violation invalid-liverender-storage-state.json "design.liveRender.storageState: must be string"
expect_no_violation invalid-liverender-storage-state.json "design.liveRender: unknown keys"

# --- a setup lane with no command is refused by the scheduler's preflight; lint must refuse it too.
expect_violation invalid-lane-no-commands.json      "commands.host.lanes[0].commands: required"
expect_violation invalid-lane-no-commands.json      "commands.host.lanes[1].commands: at least one required"

# --- dead command keys removed earlier keep their migration note.
expect_violation invalid-removed-commands-tiers.json "integrationTest/apiTest were removed in v2.1.6"
expect_violation invalid-removed-commands-build.json "commands.<repo>.build was removed"

# --- the modelOverrides tier enum is mirrored in schema/second-shift.config.schema.json
# (config-lint.sh's header declares the two must stay in lockstep). Nothing enforced that
# mirror mechanically, so a one-sided edit was silent — and the enum is exactly the kind of
# thing that gets widened on one side only. Drive BOTH artifacts instead of grepping either:
#   forward  — every tier the SCHEMA declares must be ACCEPTED by config-lint;
#   backward — config-lint's rejection message must name exactly the schema's enum, in order.
# A tier added to config-lint alone fails backward; one added to the schema alone fails forward.
#
# The schema is a REPO artifact and ships inside no plugin, so from a marketplace install it
# is structurally absent and its absence says nothing about drift. Distinguish the two by
# probing the tree INTRINSICALLY — never by an environment variable a harness could export,
# which would drain the signal for the consumer who runs this suite straight from their own
# install, the exact case the skip exists for. The `ROOT=` up-count is this suite's own walk
# to its artifact; the marker test below is byte-shared with the review-toolkit copy under the
# `monorepo-probe` LOCKSTEP markers. The differing `ROOT=` assignment sits ABOVE them on purpose,
# so only the shared test is inside the block — a widened or renamed marker on one side alone is
# exactly the drift that would let one suite skip where the other still fails.
ROOT="$HERE/../../.."
# LOCKSTEP-BEGIN monorepo-probe
if [[ -f "$ROOT/.claude-plugin/marketplace.json" && -d "$ROOT/plugins" ]]; then
  IN_MONOREPO=1
else
  IN_MONOREPO=0
fi
# LOCKSTEP-END monorepo-probe
SCHEMA="$ROOT/schema/second-shift.config.schema.json"
# Re-pointed at tierMap (#351): modelOverrides.additionalProperties no longer carries an
# enum to mirror, and tierMap VALUES are raw dispatch models — expressible, so the schema
# still declares them and this drives both sides of that copy.
SCHEMA_Q='.properties.reviewers.properties.tierMap.additionalProperties.enum'
if [[ ! -f "$SCHEMA" ]]; then
  if [[ "$IN_MONOREPO" -eq 1 ]]; then
    check "tierMap enum mirror: schema readable at $SCHEMA" 1
  else
    SKIP_REASON="SKIP: schema/second-shift.config.schema.json is a repo-only artifact, unreachable from an install — the tierMap enum lockstep did not run"
  fi
else
  TIER_TMP="$TMPROOT/tier"
  mkdir -p "$TIER_TMP"
  while IFS= read -r tier; do
    [[ -n "$tier" ]] || continue
    jq -n --arg t "$tier" '{
      configVersion: 3,
      tracker: { type: "github" },
      commands: { app: {} },
      reviewers: { tierMap: { code: $t } }
    }' > "$TIER_TMP/tier.json"
    if "$LINT" "$TIER_TMP/tier.json" > /dev/null 2>&1; then
      check "schema dispatch model '$tier' accepted as a tierMap value" 0
    else
      check "schema dispatch model '$tier' accepted as a tierMap value" 1
    fi
  done < <(jq -r "${SCHEMA_Q}[]" "$SCHEMA")

  # Backward: config-lint's rejection message must enumerate the schema's enum EXACTLY.
  # Compared with `=`, not a grep — the substring form is the same false-green this repo
  # already hit once (the assertion above used to pin a strict PREFIX of the real message,
  # and so pinned nothing). A prefix match here is worse than useless: dropping a tier from the
  # schema alone leaves the schema's shorter list a substring of config-lint's longer one,
  # and the whole mirror check goes silently green in the exact direction it exists to catch.
  EXPECTED_ENUM="$(jq -r "$SCHEMA_Q | join(\"|\")" "$SCHEMA")"
  # `|| true`: the fixture is INVALID by construction, so $LINT exits 1 — and under the
  # file's `set -e` a failing command substitution aborts the whole suite silently (it did,
  # swallowing this check and every line after it until the demo exposed it).
  ACTUAL_ENUM="$(
    { "$LINT" "$FIX/invalid-bad-tiermap-value.json" 2>&1 || true; } \
      | sed -n 's/.*reviewers\.tierMap\.code: must be //p' \
      | head -1 | tr -d '[:space:]'
  )"
  if [[ -n "$ACTUAL_ENUM" && "$ACTUAL_ENUM" == "$EXPECTED_ENUM" ]]; then
    check "tierMap enum mirror: config-lint reports exactly the schema's '$EXPECTED_ENUM'" 0
  else
    check "tierMap enum mirror: schema says '$EXPECTED_ENUM' but config-lint reports '$ACTUAL_ENUM'" 1
  fi
fi

# --- where the tier alphabet comes from. It ships in review-toolkit, another plugin, so each
# resolution route gets a fixture tier only THAT route's doc declares: a pass proves the route was
# read, not that some other copy happened to carry the same name.
tier_doc() { # $1 = path, $2 = the one tier it declares
  mkdir -p "$(dirname "$1")"
  printf '## Tier alphabet\n\n| Tier | Token |\n| --- | --- |\n| %s | sonnet |\n' "$2" > "$1"
}
tier_cfg() { # $1 = path, $2 = the override value
  jq -n --arg t "$2" '{configVersion: 3, tracker: {type: "github"}, commands: {app: {}},
    reviewers: {modelOverrides: {"security-reviewer": $t}}}' > "$1"
}
expect_tier() { # $1 = label, $2 = lint path, $3 = config, $4 = expected substring or "" for a pass
  local out rc=0
  out=$(env -u SECOND_SHIFT_TIER_DOC "${@:5}" bash "$2" "$3" 2>&1) || rc=$?
  if [[ -z "$4" ]]; then
    if [[ "$rc" -eq 0 ]]; then check "$1" 0; else check "$1 (rc=$rc: $(tail -1 <<< "$out"))" 1; fi
  elif [[ "$rc" -eq 1 ]] && grep -qF "$4" <<< "$out"; then
    check "$1" 0
  else
    check "$1 (rc=$rc: $(tail -1 <<< "$out"))" 1
  fi
}
TA="$TMPROOT/tier-alphabet"
tier_doc "$TA/env/model-tiering.md" envtier
tier_cfg "$TA/env.json" envtier
expect_tier "SECOND_SHIFT_TIER_DOC supplies the alphabet" "$LINT" "$TA/env.json" "" \
  SECOND_SHIFT_TIER_DOC="$TA/env/model-tiering.md"
# Cache layout: 0.0.10 is the newer dir but carries no workflows/ (the resolver's marker), so
# 0.0.9 must win — which proves the marker check, not just version order.
CACHE="$TA/cache/mkt"
mkdir -p "$CACHE/dev-pipeline/1.0.0/tools" "$CACHE/review-toolkit/0.0.9/workflows"
cp "$LINT" "$CACHE/dev-pipeline/1.0.0/tools/config-lint.sh"
tier_doc "$CACHE/review-toolkit/0.0.9/model-tiering.md" cachetier
tier_doc "$CACHE/review-toolkit/0.0.10/model-tiering.md" decoytier
tier_cfg "$TA/cache.json" cachetier
expect_tier "cache: the newest review-toolkit carrying workflows/ supplies the alphabet" \
  "$CACHE/dev-pipeline/1.0.0/tools/config-lint.sh" "$TA/cache.json" ""
tier_cfg "$TA/decoy.json" decoytier
expect_tier "cache: a review-toolkit without workflows/ is not read" \
  "$CACHE/dev-pipeline/1.0.0/tools/config-lint.sh" "$TA/decoy.json" "must name a dispatch model"
# No alphabet anywhere: still rejected, and the message names the missing alphabet rather than
# calling the tier unknown.
mkdir -p "$TA/bare/dev-pipeline/1.0.0/tools"
cp "$LINT" "$TA/bare/dev-pipeline/1.0.0/tools/config-lint.sh"
expect_tier "no alphabet anywhere: a tier-named override names the missing alphabet" \
  "$TA/bare/dev-pipeline/1.0.0/tools/config-lint.sh" "$FIX/valid-tier-named-override.json" \
  "reviewers.modelOverrides.security-reviewer: cannot read the tier alphabet (review-toolkit's model-tiering.md not found)"
expect_tier "no alphabet anywhere: a raw dispatch model still passes" \
  "$TA/bare/dev-pipeline/1.0.0/tools/config-lint.sh" "$FIX/valid-fable-override.json" ""

# missing file → usage error (3), not a lint failure
if "$LINT" "$FIX/does-not-exist.json" > /dev/null 2>&1; then rc=0; else rc=$?; fi
check "missing file exits 3" "$([[ "$rc" -eq 3 ]] && echo 0 || echo 1)"

# --- the skip path must be UNREACHABLE in the monorepo ------------------------------------
# Deleting the schema from the working tree cannot prove that: the deletion would also have to
# survive into whatever tree the probe reads. So FABRICATE one — a root carrying the monorepo
# markers and NOT the artifact, with a copy of this directory at exactly the depth the probe
# walks. The copy must hard-FAIL: an rc that is neither 0 nor 77, and no SKIP line at all.
# The inline guard below stops the inner run re-entering this case. It gates a FIXTURE, never
# the skip discriminator, which stays intrinsic.
if [[ -z "${SECOND_SHIFT_SELFTEST_FABRICATED_TREE:-}" ]]; then
  FAB="$TMPROOT/fab"
  mkdir -p "$FAB/.claude-plugin" "$FAB/plugins/dev-pipeline"
  printf '{}\n' > "$FAB/.claude-plugin/marketplace.json"
  cp -R "$HERE" "$FAB/plugins/dev-pipeline/tools"
  fab_rc=0
  fab_out="$(SECOND_SHIFT_SELFTEST_FABRICATED_TREE=1 \
    bash "$FAB/plugins/dev-pipeline/tools/$(basename "${BASH_SOURCE[0]}")" 2>&1)" || fab_rc=$?
  if [[ "$fab_rc" -ne 0 && "$fab_rc" -ne 77 ]] && ! grep -q '^SKIP: ' <<< "$fab_out"; then
    check "monorepo markers + absent schema still hard-FAILs, never skips (rc=$fab_rc)" 0
  else
    check "monorepo markers + absent schema must hard-FAIL, not skip (rc=$fab_rc, skip line: $(grep -c '^SKIP: ' <<< "$fab_out"))" 1
  fi
fi

# The per-engineer <config>.local.json beside a valid config (run.sh C6a). Built in scratch space, not
# under config-lint-fixtures/: the valid-*.json glob above would lint a *.local.json as a main config.
LC="$TMPROOT/local"
mkdir -p "$LC"
cp "$FIX/valid-standalone-minimal.json" "$LC/second-shift.config.json"
lint_local() { # $1 = label, $2 = local file content, $3 = expected substring ("" = must pass)
  local out rc=0
  printf '%s\n' "$2" > "$LC/second-shift.config.local.json"
  out=$("$LINT" "$LC/second-shift.config.json" 2>&1) || rc=$?
  if [[ -z "$3" ]]; then
    [[ "$rc" -eq 0 ]] && check "$1 passes" 0 || check "$1 passes (got: $(head -3 <<< "$out" | tr '\n' ' '))" 1
  elif [[ "$rc" -ne 0 ]] && grep -qF "$3" <<< "$out"; then
    check "$1 fails mentioning '$3'" 0
  else
    check "$1 fails mentioning '$3' (rc=$rc, got: $(head -3 <<< "$out" | tr '\n' ' '))" 1
  fi
}
lint_local "local branchPrefix override" '{"tracker":{"branchPrefix":"jdoe/"}}' ""
lint_local "local file setting a team key" '{"tracker":{"branchPrefix":"jdoe/"},"run":{"maxRounds":9}}' "run.maxRounds: the per-engineer file may set tracker.branchPrefix only"
lint_local "local file setting another tracker key" '{"tracker":{"type":"jira"}}' "tracker.type: the per-engineer file may set tracker.branchPrefix only"
lint_local "local empty branchPrefix" '{"tracker":{"branchPrefix":""}}' "tracker.branchPrefix: must be a non-empty string"
lint_local "local non-JSON file" 'jdoe/' "not valid JSON"
for v in null '{}' '{"app":{}}' '{"app":{"clientId":"Iv1-test","appName":"acme-bot","privateKeyFilename":"acme-bot.pem","installationId":7}}'; do
  lint_local "local tracker.bot = $v" "{\"tracker\":{\"branchPrefix\":\"jdoe/\",\"bot\":$v}}" "$BOT_MSG"
  bot_out=$("$LINT" "$LC/second-shift.config.json" 2>&1) || true
  check "local tracker.bot = $v is one violation" "$([[ "$(grep -c '✗' <<< "$bot_out")" -eq 1 ]] && echo 0 || echo 1)"
done
git -C "$LC" init -q && git -C "$LC" add second-shift.config.local.json
lint_local "committed local file" '{"tracker":{"branchPrefix":"jdoe/"}}' "committed to git"

if [[ "$FAILS" -gt 0 ]]; then echo "config-lint selftest: $FAILS FAILURE(S)"; exit 1; fi
if [[ -n "$SKIP_REASON" ]]; then
  echo "$SKIP_REASON"
  echo "config-lint selftest: all green apart from the skipped lockstep"
  exit 77
fi
echo "config-lint selftest: all green"
