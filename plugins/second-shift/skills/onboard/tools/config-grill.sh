#!/usr/bin/env bash
# config-grill.sh — GRILL a consumer's second-shift config for detectable gaps.
#
# `config-lint.sh` is a STRUCTURAL validator: absence is legal for every optional key, so it
# is incapable of noticing that a capability is silently off. Nothing downstream notices
# either — a capability that is off simply never runs, and the run still reports green. This
# checker is the other half: wherever a gap or misconfiguration is *detectable from repo plus
# config with no human input*, it says so, says exactly what to set, and says what the
# consumer gets for setting it.
#
# Run by BOTH front doors: /second-shift:onboard (on the drafted config, before the
# accept-or-edit screen) and /second-shift:doctor (on the committed config).
#
# Usage: config-grill.sh <repo-root> [<config-path>]
#        config-path defaults to <repo-root>/.claude/second-shift.config.json
# Output: ONE JSON document on stdout — { findings: [...], notEvaluated: [...] }
#         A finding is { id, key, evidence, proposal }.
# Exit:  0 always when it ran (findings are DATA, not a crash) · 3 usage/IO error
#
# Findings are ADVISORY. Both callers render them as warnings and neither blocks on them: the
# config has no key to declare a deliberate opt-out in, so a finding the consumer has weighed
# and declined must not hold a repo red forever. A `notEvaluated` entry is not a finding at all:
# it has no proposal, and callers render it informationally.
#
# Read-only, no network, bash-3.2 safe.
set -uo pipefail

ROOT="${1:-}"
[[ -n "$ROOT" ]] || { echo "usage: config-grill.sh <repo-root> [<config-path>]" >&2; exit 3; }
[[ -d "$ROOT" ]] || { echo "config-grill: no such directory: $ROOT" >&2; exit 3; }
ROOT_ABS="$(cd "$ROOT" && pwd -P)" || { echo "config-grill: cannot enter: $ROOT" >&2; exit 3; }
CONFIG="${2:-$ROOT_ABS/.claude/second-shift.config.json}"
[[ -f "$CONFIG" ]] || { echo "config-grill: no such file: $CONFIG" >&2; exit 3; }
jq empty "$CONFIG" 2>/dev/null || { echo "config-grill: not valid JSON: $CONFIG" >&2; exit 3; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_ABS" || exit 3

FINDINGS=()
NOTEVAL=()

add_finding() { # $1 id, $2 key, $3 evidence, $4 proposal
  FINDINGS+=("$(jq -nc --arg id "$1" --arg key "$2" --arg ev "$3" --arg pr "$4" \
    '{id:$id, key:$key, evidence:$ev, proposal:$pr}')")
}
add_noteval() { # $1 id, $2 key, $3 reason
  NOTEVAL+=("$(jq -nc --arg id "$1" --arg key "$2" --arg r "$3" '{id:$id, key:$key, reason:$r}')")
}
json_array() { if [[ $# -eq 0 ]]; then echo '[]'; else printf '%s\n' "$@" | jq -sc '.'; fi; }

# --- the commands entry the lane reads -----------------------------------------------------
# /dev-pipeline:run's rule, mirrored: the sole `commands` key, else the key equal to the main
# checkout's directory name (a linked worktree resolves to its main checkout, as the lane's
# does). Every other entry is a different checkout's table: reported, never reached.
MAIN_NAME="$(basename "$ROOT_ABS")"
_common="$(git rev-parse --git-common-dir 2>/dev/null)" && {
  case "$_common" in /*) : ;; *) _common="$ROOT_ABS/$_common" ;; esac
  _main="$(cd "$_common/.." 2>/dev/null && pwd -P)" && MAIN_NAME="$(basename "$_main")"
}
REPO_ID="$(jq -r --arg s "$MAIN_NAME" '
  (.commands // {} | keys) as $k
  | if ($k | length) == 1 then $k[0] elif ($k | index($s)) then $s else empty end' "$CONFIG" 2>/dev/null)"
for id in $(jq -r '(.commands // {}) | keys[]' "$CONFIG" 2>/dev/null); do
  [[ "$id" == "$REPO_ID" ]] && continue
  if [[ -z "$REPO_ID" ]]; then
    add_noteval "commands.$id" "commands.$id" \
      "commands has more than one entry and none is named after this checkout's directory (\"$MAIN_NAME\") — /dev-pipeline:run reads no configured check here; no command was inspected"
  else
    add_noteval "commands.$id" "commands.$id" \
      "not the entry /dev-pipeline:run reads from this checkout (it reads commands.$REPO_ID) — grill it from the checkout named \"$id\""
  fi
done

TRACKED_OK=0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && TRACKED_OK=1

DETECTED=""; UNREAD=""
if [[ -n "$REPO_ID" && "$TRACKED_OK" -eq 1 ]]; then
  if [[ ! -f "$HERE/detect.sh" ]]; then UNREAD="there is no detect.sh beside config-grill.sh"
  else
    DETECTED="$(DETECT_SKIP_GH=1 DETECT_SKIP_MCP=1 DETECT_SKIP_LSREMOTE=1 bash "$HERE/detect.sh" "$ROOT_ABS" 2>/dev/null)"; detect_rc=$?
    if [[ "$detect_rc" -ne 0 ]]; then UNREAD="detect.sh exited $detect_rc"
    elif ! jq -e '(.repoRoot | type) == "string" and (.stacks | type) == "array" and (.undraftedBuilds | type) == "array"' <<< "$DETECTED" >/dev/null 2>&1; then
      UNREAD="the output of detect.sh could not be read"
    else
      detect_root="$(jq -r '.repoRoot' <<< "$DETECTED")"
      if [[ ! "$detect_root" -ef "$ROOT_ABS" ]]; then UNREAD="detect.sh reads the git top level, $detect_root, which is not this root"; fi
    fi
  fi
fi

# --- trigger 7: a JVM build that no configured check runs -----------------------------------
# A Maven or Gradle build that detect.sh finds and git tracks, and that no lint, typecheck, test or
# format of the entry the lane reads calls: the checks of a JVM-plus-frontend repo can all be frontend
# commands and go green without compiling or testing the backend. A check that runs make or a script
# may reach the build, so it is reported, never flagged. The same holds for a call that is too complex to
# read here.
# shellcheck disable=SC2016  # a jq program
T7_DEFS='def checks: (.commands[$r] // {}) as $c | ("lint", "typecheck", "test", "format") as $key | $c[$key] | strings | {$key, value: .};
  def calls: test("(^|[\\s/\"\u0027`(;&|])(mvnw?|gradlew?)([\\s\"\u0027`);&|]|$)");'
# A bare word is not enough for a folder: `test` is a goal and a task too.
t7_covered() { # $1 dir → 0 when one part of a check calls Maven or Gradle and, below the root, names the dir in a folder option or a wrapper path
  local q; printf -v q '%q' "$1"
  jq -e --arg r "$REPO_ID" --arg d "$1" --arg q "$q" "$T7_DEFS"'
    def lit: gsub("(?<c>[\\]\\[\\\\.^$|?*+(){}])"; "\\" + .c);
    ("(\\./)*(" + ($d | lit) + "|" + ($q | lit) + ")") as $dir
    | any(checks | .value | splits("&&|[;|\n]");
      calls and ($d == "."
        or test("(^|[\\s\"\u0027(])(-f|--file|-p|--project-dir|-b|--build-file)(=|\\s+)[\"\u0027]?" + $dir + "([/\\s\"\u0027)]|$)")
        or test("(^|[\\s\"\u0027(])" + $dir + "/(mvnw|gradlew)([\\s\"\u0027)]|$)")))' \
    "$CONFIG" >/dev/null 2>&1
}
t7_complex() { # → each check that calls Maven or Gradle and can do so in a folder that its text does not show
  jq -r --arg r "$REPO_ID" "$T7_DEFS"'
    [checks | select(.value | calls and test("[$`()]|(^|[\\s\"\u0027;&|])(cd|pushd|popd)([\\s\"\u0027;&|]|$)"))
      | "commands.\($r).\(.key) (\"\(.value)\")"] | join(", ")' "$CONFIG" 2>/dev/null
}
if [[ -n "$UNREAD" ]]; then
  add_noteval "T7.jvm-build.$REPO_ID" "commands.$REPO_ID" \
    "whether each Maven and Gradle build is called by a check was not evaluated: $UNREAD"
elif [[ -n "$REPO_ID" && "$TRACKED_OK" -eq 1 ]]; then
  T7_LIST=""; T7_BARE=""
  while IFS= read -r t7_kind && IFS= read -r t7_dir; do
    t7_p=""; [[ "$t7_dir" == . ]] || t7_p="$t7_dir/"
    t7_file=""
    for f in pom.xml build.gradle build.gradle.kts settings.gradle settings.gradle.kts; do
      [[ -n "$(git ls-files -- ":(literal)$t7_p$f" 2>/dev/null)" ]] && { t7_file="$t7_p$f"; break; }
    done
    [[ -n "$t7_file" ]] || continue
    t7_covered "$t7_dir" && continue
    T7_LIST="${T7_LIST:+$T7_LIST, }$t7_file"
    [[ "$t7_kind" == bare ]] && T7_BARE="${T7_BARE:+$T7_BARE, }$t7_file"
  done < <(jq -r '(.stacks[] | select(.kind == "jvm") | "jvm", .dir), (.undraftedBuilds[] | "bare", .dir)' <<< "$DETECTED")
  T7_NOTE=""
  [[ -z "$T7_BARE" ]] || T7_NOTE=" No wrapper was found beside the build or at the repo root for $T7_BARE, so no command was drafted there."
  if [[ -n "$T7_LIST" ]]; then
    T7_COMPLEX="$(t7_complex)"
    if [[ -n "$T7_COMPLEX" ]]; then
      add_noteval "T7.jvm-build.$REPO_ID" "commands.$REPO_ID" \
        "whether a check runs each Maven or Gradle build named here ($T7_LIST) was not evaluated: the grill does not follow a \`cd\`, a variable or a parenthesis. Check that these commands run it: $T7_COMPLEX.$T7_NOTE"
    elif jq -e --arg r "$REPO_ID" "$T7_DEFS"'any(checks; .value | test("(^|[\\s;&|])(make|bash|sh)(\\s|$)|\\.sh(\\s|$)"))' "$CONFIG" >/dev/null 2>&1; then
      add_noteval "T7.jvm-build.$REPO_ID" "commands.$REPO_ID" \
        "no check names a Maven or Gradle build that this repo tracks ($T7_LIST), and a check in commands.$REPO_ID runs make or a script — whether it reaches that build was not evaluated.$T7_NOTE"
    else
      add_finding "T7.jvm-build.$REPO_ID" "commands.$REPO_ID" \
        "this repo tracks a JVM build that no check runs ($T7_LIST): no lint, typecheck, test or format in commands.$REPO_ID calls Maven or Gradle for it.$T7_NOTE" \
        "Give commands.$REPO_ID.test the test command of each build named here (e.g. \`./mvnw -B -ntp test\`, or \`./gradlew -p <folder> test\` for one below the root), run from the repo root through a wrapper and joined to the other commands with \`&&\`. Without it every check can pass without compiling or testing that JVM code."
    fi
  fi
fi

jq -n \
  --argjson findings "$(json_array ${FINDINGS[@]+"${FINDINGS[@]}"})" \
  --argjson notEvaluated "$(json_array ${NOTEVAL[@]+"${NOTEVAL[@]}"})" \
  '{findings: $findings, notEvaluated: $notEvaluated}'
exit 0
