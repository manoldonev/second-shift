#!/usr/bin/env bash
# detect.sh — provenance-first consumer-repo detection for /second-shift:onboard.
# Emits ONE JSON document on stdout; every field carries its evidence ("source").
# Never asks, never guesses: an undetectable value is null/"" with source
# "undetected" — the onboard skill decides whether that means ask or abort.
# Read-only: no writes, no repo mutation. bash-3.2-safe.
#
# Usage: detect.sh [repo-root]     Exit: 0 ok · 3 usage/not-a-git-repo
# Selftest env hooks: DETECT_SKIP_GH, DETECT_SKIP_MCP, DETECT_SKIP_LSREMOTE, DETECT_SKIP_COREPACK
set -uo pipefail

# checked_match — run a producer and match its stdout, with THREE outcomes.
#
#   checked_match <grep-arg>... -- <producer> [arg]...
#
#   0  the producer succeeded and its output MATCHED
#   1  the producer succeeded and its output did NOT match — a genuine negative
#   2  the producer FAILED — the answer is UNKNOWN, and the caller must say so
#   3  usage error (falls into a caller's default arm, which is the safe one)
#
# The grep args are passed through verbatim and MUST carry the pattern under `-e`. That is not
# ceremony: `--` is this function's own separator, so the option-terminator form callers would
# otherwise reach for is unavailable, and `-e` removes the leading-hyphen ambiguity entirely.
#
# The producer's stderr is discarded, deliberately: an error message that reached the matcher
# could MATCH, turning a dead call into a false positive — the same defect pointed the other way.
# Its exit status is the diagnostic instead, published as CHECKED_MATCH_RC for the caller's
# message. Only the producer's own exit status decides outcome 2 — with one benign overlap: a
# `grep` that cannot run its own pattern also exits 2, which lands the caller in the same
# "unknown" arm. That is the conservative direction, and the alternative (a malformed pattern
# read as a genuine negative) is the defect this function exists to remove.
# shellcheck disable=SC2034  # read by CALLERS, for the message an unknown outcome owes.
CHECKED_MATCH_RC=0
checked_match() {
  local out rc gn=0
  local gopts=()
  while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do
    gopts[gn]="$1"; gn=$((gn + 1)); shift
  done
  [ "$#" -gt 0 ] || { echo "checked_match: missing '--' between the grep args and the producer" >&2; return 3; }
  shift
  [ "$gn" -gt 0 ] || { echo "checked_match: no grep args given (the pattern goes under -e)" >&2; return 3; }
  [ "$#" -gt 0 ] || { echo "checked_match: no producer command given" >&2; return 3; }

  out="$("$@" 2>/dev/null)"; rc=$?
  CHECKED_MATCH_RC=$rc
  [ "$rc" -eq 0 ] || return 2

  grep -q "${gopts[@]}" <<<"$out"
}

ROOT="${1:-$(pwd)}"
cd "$ROOT" 2>/dev/null || { echo "detect: no such dir: $ROOT" >&2; exit 3; }
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "detect: not a git repo: $ROOT" >&2; exit 3; }
ROOT="$(git rev-parse --show-toplevel)"; cd "$ROOT" || exit 3

# --- git provenance --------------------------------------------------------
ORIGIN_URL="$(git remote get-url origin 2>/dev/null || true)"
ORIGIN_HOST=""
case "$ORIGIN_URL" in
  git@*)  ORIGIN_HOST="${ORIGIN_URL#git@}"; ORIGIN_HOST="${ORIGIN_HOST%%:*}" ;;
  ssh://*|http://*|https://*) ORIGIN_HOST="${ORIGIN_URL#*://}"; ORIGIN_HOST="${ORIGIN_HOST%%/*}"; ORIGIN_HOST="${ORIGIN_HOST#*@}"; ORIGIN_HOST="${ORIGIN_HOST%%:*}" ;;
esac

BASE_BRANCH=""; BASE_SRC="undetected"
if sym="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"; then
  BASE_BRANCH="${sym#origin/}"; BASE_SRC="origin/HEAD symbolic-ref"
elif [[ -z "${DETECT_SKIP_LSREMOTE:-}" ]]; then
  lsr="$(git ls-remote --symref origin HEAD 2>/dev/null | sed -n 's#^ref: refs/heads/\([^[:space:]]*\).*#\1#p' | head -1)"
  if [[ -n "$lsr" ]]; then BASE_BRANCH="$lsr"; BASE_SRC="git ls-remote --symref origin HEAD"; fi
fi

# --- tracker ---------------------------------------------------------------
GH_LOGGED_IN=no
if [[ -z "${DETECT_SKIP_GH:-}" ]] && gh auth status >/dev/null 2>&1; then GH_LOGGED_IN=yes; fi
JIRA_EVIDENCE="[]"
# `claude` ABSENT is a genuine "no Atlassian MCP" — nothing to read, and MCP_PROBE stays
# "skipped". `claude mcp list` PRESENT but FAILING is a third state: the old pipeline recorded
# it as "[]" too, and an empty evidence array is what elects `github` below — so a blip in a
# non-interactive shell used to MISDETECT the consumer's tracker, with the `2>/dev/null`
# discarding the only clue. Provenance-first means an unknown answer stays unknown.
MCP_PROBE="skipped"
if [[ -z "${DETECT_SKIP_MCP:-}" ]] && command -v claude >/dev/null 2>&1; then
  checked_match -iE -e 'atlassian|jira' -- claude mcp list
  case $? in
    0) JIRA_EVIDENCE='["mcp:atlassian"]'; MCP_PROBE="ok" ;;
    1) MCP_PROBE="ok" ;;
    *) MCP_PROBE="unreadable" ;;
  esac
fi
TRACKER="ambiguous"; TRACKER_SRC="origin host ${ORIGIN_HOST:-none}"
if [[ "$MCP_PROBE" == "unreadable" ]]; then
  TRACKER_SRC="$TRACKER_SRC; 'claude mcp list' exited $CHECKED_MATCH_RC — Atlassian MCP evidence is UNKNOWN, not absent, so the tracker stays ambiguous for the skill to ask about"
elif [[ "$ORIGIN_HOST" == "github.com" && "$JIRA_EVIDENCE" == "[]" ]]; then
  TRACKER="github"; TRACKER_SRC="origin host github.com"
  [[ "$GH_LOGGED_IN" == yes ]] && TRACKER_SRC="$TRACKER_SRC + gh auth ok"
elif [[ "$ORIGIN_HOST" != "github.com" && "$JIRA_EVIDENCE" != "[]" ]]; then
  TRACKER="jira"; TRACKER_SRC="non-github origin (${ORIGIN_HOST:-none}) + Atlassian MCP configured"
fi

# --- package manager + commands ---------------------------------------------
js_manager() { # $1 path prefix, empty at the root → sets PM and PM_SRC, or leaves them alone
  if   [[ -f "${1}yarn.lock"         ]]; then PM=yarn; PM_SRC="${1}yarn.lock"
  elif [[ -f "${1}pnpm-lock.yaml"    ]]; then PM=pnpm; PM_SRC="${1}pnpm-lock.yaml"
  elif [[ -f "${1}package-lock.json" ]]; then PM=npm;  PM_SRC="${1}package-lock.json"
  elif [[ -f "${1}package.json"      ]]; then PM=npm;  PM_SRC="${1}package.json (no lockfile)"
  fi
}
script_cmd() { # $1 package.json, $2 what runs its scripts, $3 script name → prints command or nothing
  [[ -f "$1" ]] || return 0
  local v; v="$(jq -r --arg s "$3" '.scripts[$s] // empty' "$1" 2>/dev/null)"
  [[ -z "$v" || "$v" == *"Error: no test specified"* ]] && return 0
  printf '%s%s' "$2" "$3"
}
add_part() { # $1 lane var, $2 its source var, $3 command, $4 source
  if [[ -z "${!1}" ]]; then printf -v "$1" '%s' "$3"; printf -v "$2" '%s' "$4"
  else printf -v "$1" '%s && %s' "${!1}" "$3"; printf -v "$2" '%s + %s' "${!2}" "$4"; fi
}
# Each lane carries its OWN provenance (never a fabricated one — provenance-first).
LINT=""; LINT_SRC=""; TEST=""; TEST_SRC=""; BUILD=""; BUILD_SRC=""
FORMAT=""; FORMAT_SRC=""; TYPECHECK=""; TC_SRC=""
FORMAT_WRITES='(^|[[:space:]])(--write|-w)([[:space:]=]|$)'
add_scripts() { # $1 package.json, $2 what runs its scripts, $3 a note for each source
  local pj="$1" run="$2" note="${3:-}" lint lint_src format format_src tc tc_src c s v
  lint="$(script_cmd "$pj" "$run" lint)"; lint_src="$pj scripts.lint"
  format="$(script_cmd "$pj" "$run" format)"; format_src="$pj scripts.format"
  tc="$(script_cmd "$pj" "$run" typecheck)"; tc_src="$pj scripts.typecheck"
  if [[ -z "$tc" ]]; then tc="$(script_cmd "$pj" "$run" type-check)"; tc_src="$pj scripts.type-check"; fi
  # lint runs as a blocking check in the ticket's worktree, so it must not rewrite files: a scripts.lint
  # that runs --fix gives way to a non-mutating lint:check / lint:ci when one exists, else the
  # provenance says so for the operator to fix in the draft.
  v="$(jq -r '.scripts.lint // ""' "$pj" 2>/dev/null || true)"
  if [[ "$v" == *"--fix"* ]]; then
    lint_src="$pj scripts.lint — it runs --fix; give lint a non-mutating command"
    for s in lint:check lint:ci; do
      v="$(jq -r --arg s "$s" '.scripts[$s] // ""' "$pj" 2>/dev/null || true)"
      if [[ -n "$v" && "$v" != *"--fix"* ]]; then lint="$(script_cmd "$pj" "$run" "$s")"; lint_src="$pj scripts.$s (scripts.lint runs --fix)"; break; fi
    done
  fi
  # format is a blocking check under the same rule; prettier's --write and -w are the rewriting forms.
  v="$(jq -r '.scripts.format // ""' "$pj" 2>/dev/null || true)"
  if [[ "$v" =~ $FORMAT_WRITES ]]; then
    format_src="$pj scripts.format — it runs --write; give format a non-mutating command"
    for s in format:check format:ci; do
      v="$(jq -r --arg s "$s" '.scripts[$s] // ""' "$pj" 2>/dev/null || true)"
      if [[ -n "$v" && ! "$v" =~ $FORMAT_WRITES ]]; then format="$(script_cmd "$pj" "$run" "$s")"; format_src="$pj scripts.$s (scripts.format runs --write)"; break; fi
    done
  fi
  [[ -n "$lint" ]] && add_part LINT LINT_SRC "$lint" "$lint_src$note"
  [[ -n "$tc" ]] && add_part TYPECHECK TC_SRC "$tc" "$tc_src$note"
  c="$(script_cmd "$pj" "$run" test)"; [[ -n "$c" ]] && add_part TEST TEST_SRC "$c" "$pj scripts.test$note"
  c="$(script_cmd "$pj" "$run" build)"; [[ -n "$c" ]] && add_part BUILD BUILD_SRC "$c" "$pj scripts.build$note"
  [[ -n "$format" ]] && add_part FORMAT FORMAT_SRC "$format" "$format_src$note"
}
PM=""; PM_SRC="undetected"
js_manager ""
if [[ "$PM" == npm ]]; then add_scripts package.json "npm run "; else add_scripts package.json "$PM "; fi

# --- JVM builds ------------------------------------------------------------------
# The outermost build on each path, at any depth: a folder below a build is its module, not a build of
# its own. A lane's plugin must be declared in the build file itself; one declared elsewhere (a parent
# pom, a convention plugin) leaves the lane null.
# An Android Gradle build (a React Native or Capacitor `android/`, say) is no JVM stack: its checks
# need the Android SDK, and it has no compileJava task.
ANDROID_GRADLE='com\.android\.(application|library|test|dynamic-feature|kotlin\.multiplatform\.library)|com\.android\.tools\.build:gradle|libs\.plugins\.android[.-]'
TEST_ONLY_NAMES='^(test|tests|__tests__|e2e|spec|specs|fixtures|testing)$'
in_repo() { [[ -f "$1" ]] && ! git check-ignore -q -- "$1" 2>/dev/null; } # a run's fresh worktree has no ignored file
jvm_tool() { # $1 dir → maven | gradle | android | nothing
  local f found=""
  if in_repo "$1/pom.xml"; then printf maven; return 0; fi
  for f in "$1/build.gradle" "$1/build.gradle.kts" "$1/settings.gradle" "$1/settings.gradle.kts"; do
    in_repo "$f" || continue
    found=gradle
    if grep -qE -e "$ANDROID_GRADLE" "$f"; then printf android; return 0; fi
  done
  printf '%s' "$found"
}
is_below() { # $1 dir, $2.. dirs → 0 when one of them is above it
  local d="$1" a; shift
  for a in "$@"; do [[ "$a" == . || "$d" == "$a"/* ]] && return 0; done
  return 1
}
GRADLE_CHECKSTYLE="id[[:space:]]*[(]?[[:space:]]*['\"]checkstyle['\"]|apply[[:space:]]*[(]?[[:space:]]*plugin[[:space:]]*[:=][[:space:]]*['\"]checkstyle['\"]|^[[:space:]]*checkstyle[[:space:]]*$"
GRADLE_TEST_HOOK="(^|[^[:alnum:]_])test[[:space:]]*[.{].*(dependsOn|finalizedBy)|named[[:space:]]*[(]?[[:space:]]*['\"]test['\"].*(dependsOn|finalizedBy)"
NODE_TASK_TYPE='(Npm|Yarn|Npx|Node)Task'
gradle_node_test_hook() { # $1 build text → the node-gradle test task the test task hooks, or nothing
  # Positive only: a rule task (npm_<command>, yarn_<command>) or a task declared with a node-gradle
  # type, whose name says it tests. Anything else keeps the npm test part.
  local t q="['\"]" ty="$NODE_TASK_TYPE" s="[[:space:]]"
  while IFS= read -r t; do
    [[ "$t" == *[Tt]est* ]] || continue
    if [[ "$t" =~ ^(npm|yarn)_ ]] || grep -qE -e "task$s+${t}$s*[(]$s*type:$s*${ty}|register$s*[(]$s*${q}${t}${q}$s*,$s*${ty}|register$s*<$s*${ty}$s*>$s*[(]$s*${q}${t}${q}|val$s+${t}$s+by$s+tasks[.]registering$s*[(]$s*${ty}" <<< "$1"; then
      printf '%s' "$t"; return 0
    fi
  done <<< "$(grep -E -e "$GRADLE_TEST_HOOK" <<< "$1" | sed -E 's/^.*(dependsOn|finalizedBy)//' | grep -oE '[A-Za-z_][A-Za-z0-9_]*')"
  return 0
}
maven_npm_build() { # $1 pom → a line for each time frontend-maven-plugin runs the npm `build` script under
  # `-DskipTests package`: the phase, a tab, the folder it runs in. The plugin skips the phases test and
  # integration-test there. A profile may be off, and pluginManagement runs nothing, so neither counts;
  # pluginManagement still gives the folder that the plugin itself does not. A skip setting anywhere, with
  # any value, gives no line: a profile or the command line can change it.
  LC_ALL=C awk '
    function cut(s, from, to,   i, r, j) {
      while ((i = index(s, from)) > 0) {
        r = substr(s, i); j = index(r, to)
        s = substr(s, 1, i - 1) (j ? substr(r, j + length(to)) : "")
      }
      return s
    }
    function text(s, tag,   i, j) {
      i = index(s, "<" tag ">"); if (!i) return ""
      s = substr(s, i + length(tag) + 2); j = index(s, "</" tag ">")
      s = j ? substr(s, 1, j - 1) : ""
      gsub(/[[:space:]]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s)
      return s
    }
    function is_frontend(s) { return s ~ /<artifactId>[[:space:]]*frontend-maven-plugin[[:space:]]*<\/artifactId>/ }
    function folder(d) { # a folder with another property in it stays as it is, and fits no real one
      if (sub(/^[$][{](project[.])?basedir[}]/, "", d)) sub(/^\/+/, "", d)
      while (sub(/^[.]\/+/, "", d)) continue
      if (d != "/") sub(/\/+$/, "", d)
      return d == "" ? "." : d
    }
    { pom = pom $0 "\n" }
    END {
      pom = cut(pom, "<!--", "-->")
      if (pom ~ /<skip[.](npm|yarn|pnpm|bun)[[:space:]>\/]/) exit
      n = split(pom, plugin, "</plugin>")
      for (i = 1; i <= n; i++) {
        x = plugin[i]; sub(/^.*<plugin>/, "", x)
        if (is_frontend(x) && x ~ /<skip[[:space:]>\/]/) exit
      }
      pom = cut(pom, "<profiles>", "</profiles>")
      if ((i = index(pom, "<pluginManagement>")) > 0) {
        s = substr(pom, i); n = split(substr(s, 1, index(s, "</pluginManagement>")), plugin, "</plugin>")
        for (i = 1; i <= n; i++) if (is_frontend(plugin[i])) managed = text(plugin[i], "workingDirectory")
      }
      pom = cut(pom, "<pluginManagement>", "</pluginManagement>")
      m = split("validate initialize generate-sources process-sources generate-resources process-resources compile process-classes generate-test-sources process-test-sources generate-test-resources process-test-resources test-compile process-test-classes prepare-package package", names, " ")
      for (i = 1; i <= m; i++) runs[names[i]] = 1
      n = split(pom, plugin, "</plugin>")
      for (i = 1; i <= n; i++) {
        if (!is_frontend(plugin[i])) continue
        x = plugin[i]; sub(/^.*<plugin>/, "", x)
        dir = text(cut(x, "<executions>", "</executions>"), "workingDirectory")
        if (dir == "") dir = managed
        k = split(plugin[i], part, "</execution>")
        for (j = 1; j < k; j++) {
          x = part[j]; sub(/^.*<execution>/, "", x)
          if (x !~ /<goal>[[:space:]]*(npm|yarn|pnpm|bun)[[:space:]]*<\/goal>/) continue
          if (text(x, "arguments") !~ /^((run|run-script) )?build$/) continue
          phase = text(x, "phase")
          if (phase == "" && x !~ /<phase>/) phase = "generate-resources"
          s = text(x, "workingDirectory")
          if (phase in runs) print phase "\t" folder(s == "" ? dir : s)
        }
      }
    }' "$1"
}
JVM_DIRS=(); JVM_N=0; ANDROID_DIRS=(); BARE_DIRS=()
root_wrapper() { # $1 maven | gradle → 0 when the repo root holds that tool's wrapper
  if [[ "$1" == maven ]]; then [[ -f mvnw ]]; else [[ -f gradlew ]]; fi
}
android_module() { # $1 dir with a Gradle build file → 0 when it is a module of an Android build above it
  is_below "$1" ${ANDROID_DIRS[@]+"${ANDROID_DIRS[@]}"} && ! in_repo "$1/settings.gradle" &&
    ! in_repo "$1/settings.gradle.kts" && [[ ! -f "$1/gradlew" ]]
}
case "$(jvm_tool .)" in
  maven|gradle) JVM_DIRS=(.); JVM_N=1 ;;
  android) ANDROID_DIRS=(.) ;;
esac
if [[ "$JVM_N" -eq 0 ]]; then
  for d in */; do
    d="${d%/}"; [[ -d "$d" ]] || continue
    tool="$(jvm_tool "$d")"
    case "$tool" in
      android) ANDROID_DIRS+=("$d"); continue ;;
      "") continue ;;
      gradle) android_module "$d" && continue ;;
    esac
    JVM_DIRS[JVM_N]="$d"; JVM_N=$((JVM_N + 1))
  done
  # Sorted by folder, so a build comes before its modules.
  nl=$'\n'
  while IFS= read -r -d '' d; do
    [[ "$d" == */* ]] || continue
    is_below "$d" ${JVM_DIRS[@]+"${JVM_DIRS[@]}"} ${BARE_DIRS[@]+"${BARE_DIRS[@]}"} && continue
    grep -qiE -e "$TEST_ONLY_NAMES" <<< "${d//\//$nl}" && continue
    tool="$(jvm_tool "$d")"
    case "$tool" in
      android) ANDROID_DIRS+=("$d"); continue ;;
      "") continue ;;
      gradle) android_module "$d" && continue ;;
    esac
    own="$d/gradlew"; [[ "$tool" == maven ]] && own="$d/mvnw"
    if [[ -f "$own" ]] || root_wrapper "$tool"; then JVM_DIRS[JVM_N]="$d"; JVM_N=$((JVM_N + 1))
    else BARE_DIRS+=("$d"); fi
  done < <(git ls-files -z -co --exclude-standard -- ':(glob)**/pom.xml' ':(glob)**/build.gradle' ':(glob)**/build.gradle.kts' \
    ':(glob)**/settings.gradle' ':(glob)**/settings.gradle.kts' | while IFS= read -r -d '' f; do printf '%s\0' "${f%/*}"; done | LC_ALL=C sort -zu)
fi
shell_path() { # $1 dir, $2 (optional) the rest of the path → one shell word
  # A headless session refuses a command with a backslash before a space, so double quotes come first;
  # they do not protect the characters below.
  local q; printf -v q '%q' "$1"
  case "$1" in
    "$q"|*[\$\`\"\\[:cntrl:]]*) printf '%s%s' "$q" "${2:-}" ;;
    *) printf '"%s%s"' "$1" "${2:-}" ;;
  esac
}
STACKS="[]"
add_stack() { # $1 kind, $2 dir, $3 build tool, $4 the start of each command that reaches it from the repo root, shell-quoted
  STACKS="$(jq -c --arg k "$1" --arg d "$2" --arg t "$3" --arg r "$4" '. + [{kind:$k, dir:$d, buildTool:$t, run:$r}]' <<< "$STACKS")"
}
J_LINT=""; J_LINT_SRC=""; J_TC=""; J_TC_SRC=""; J_TEST=""; J_TEST_SRC=""
J_BUILD=""; J_BUILD_SRC=""; J_FMT=""; J_FMT_SRC=""; J_IT=""; NPM_IN_JVM_TEST=""; POM_NPM_BUILDS=""; READ_FILES=""
for d in ${JVM_DIRS[@]+"${JVM_DIRS[@]}"}; do
  tool="$(jvm_tool "$d")"
  rel=""; [[ "$d" == . ]] || rel="$d/"
  if [[ "$tool" == maven ]]; then
    bf="${rel}pom.xml"; decl="$(cat "$bf" 2>/dev/null || true)"
    if [[ -f "${rel}mvnw" ]]; then how="wrapper ${rel:-./}mvnw"; inv="$(shell_path "$d" /mvnw)"
    elif root_wrapper maven; then how="wrapper ./mvnw at the repo root"; inv="./mvnw"
    else how="no wrapper: system mvn"; inv="mvn"; fi
    # A wrapper older than maven-wrapper 3.1.1 finds .mvn/ from the working directory, so from the
    # repo root it cannot find a subdirectory's pinned Maven.
    # shellcheck disable=SC2016  # the literal text of the old wrapper's call
    if [[ -n "$rel" && -f "${rel}mvnw" ]] && grep -qF 'find_maven_basedir "$(pwd)"' "${rel}mvnw"; then
      how="system mvn: ${rel}mvnw finds .mvn/ from the working directory, so it cannot run from the repo root"; inv="mvn"
    fi
    [[ -n "$rel" ]] && inv="$inv -f $(shell_path "$d" /pom.xml)"
    inv="$inv -B -ntp"
    add_part J_TEST J_TEST_SRC "$inv test" "$bf test lifecycle ($how)"
    add_part J_TC J_TC_SRC "$inv test-compile" "$bf test-compile ($how)"
    [[ "$decl" == *"<artifactId>spotless-maven-plugin</artifactId>"* ]] && add_part J_FMT J_FMT_SRC "$inv spotless:check" "$bf declares spotless-maven-plugin ($how)"
    [[ "$decl" == *"<artifactId>maven-checkstyle-plugin</artifactId>"* ]] && add_part J_LINT J_LINT_SRC "$inv checkstyle:check" "$bf declares maven-checkstyle-plugin ($how)"
    add_part J_BUILD J_BUILD_SRC "$inv -DskipTests package" "$bf package, tests skipped ($how)"
    [[ "$decl" == *"<artifactId>maven-failsafe-plugin</artifactId>"* ]] && J_IT="${J_IT:+$J_IT, }$bf declares maven-failsafe-plugin"
    if [[ -z "$rel" ]] && awk '/<artifactId>frontend-maven-plugin<\/artifactId>/ { p = 1 } p && /<phase>[[:space:]]*test[[:space:]]*<\/phase>/ { f = 1 } p && /<\/plugin>/ { p = 0 } END { exit !f }' "$bf"; then
      NPM_IN_JVM_TEST="pom.xml binds frontend-maven-plugin to the test phase"
    fi
    [[ -z "$rel" ]] && POM_NPM_BUILDS="$(maven_npm_build "$bf")"
  else
    bf=""; decl=""
    for f in build.gradle build.gradle.kts; do
      [[ -f "$rel$f" ]] || continue
      bf="${bf:-$rel$f}"; decl="$decl$(cat "$rel$f" 2>/dev/null || true)"$'\n'
    done
    if [[ -z "$bf" ]]; then for f in settings.gradle settings.gradle.kts; do [[ -f "$rel$f" ]] && { bf="$rel$f"; break; }; done; fi
    if [[ -f "${rel}gradlew" ]]; then how="wrapper ${rel:-./}gradlew"; inv="$(shell_path "$d" /gradlew)"
    elif root_wrapper gradle; then how="wrapper ./gradlew at the repo root"; inv="./gradlew"
    else how="no wrapper: system gradle"; inv="gradle"; fi
    [[ -n "$rel" ]] && inv="$inv -p $(shell_path "$d")"
    add_part J_TEST J_TEST_SRC "$inv test" "$bf test task ($how)"
    add_part J_TC J_TC_SRC "$inv compileJava compileTestJava" "$bf compileJava compileTestJava ($how)"
    [[ "$decl" == *"com.diffplug.spotless"* ]] && add_part J_FMT J_FMT_SRC "$inv spotlessCheck" "$bf applies com.diffplug.spotless ($how)"
    grep -qE -e "$GRADLE_CHECKSTYLE" <<< "$decl" && add_part J_LINT J_LINT_SRC "$inv checkstyleMain" "$bf applies checkstyle ($how)"
    add_part J_BUILD J_BUILD_SRC "$inv assemble" "$bf assemble ($how)"
    [[ "$decl" == *integrationTest* ]] && J_IT="${J_IT:+$J_IT, }$bf names an integrationTest task"
    if [[ -z "$rel" && "$decl" == *"com.github.node-gradle.node"* ]]; then
      t="$(gradle_node_test_hook "$decl")"
      [[ -n "$t" ]] && NPM_IN_JVM_TEST="$bf hooks the node-gradle task $t to the test task"
    fi
  fi
  add_stack jvm "$d" "$tool" "$inv"
  READ_FILES="${READ_FILES:+$READ_FILES + }$bf"
done
# The system tool may not fit a build this deep (a sample project, say), so a human decides about it.
UNDRAFTED="[]"
for d in ${BARE_DIRS[@]+"${BARE_DIRS[@]}"}; do
  tool="$(jvm_tool "$d")"; w=gradlew; [[ "$tool" == maven ]] && w=mvnw
  for f in pom.xml build.gradle build.gradle.kts settings.gradle settings.gradle.kts; do in_repo "$d/$f" && break; done
  UNDRAFTED="$(jq -c --arg d "$d" --arg t "$tool" --arg f "$d/$f" --arg r "no $w beside the build or at the repo root" \
    '. + [{dir:$d, buildTool:$t, buildFile:$f, reason:$r}]' <<< "$UNDRAFTED")"
done

# --- package.json in a subdirectory ---------------------------------------------
# Read only when the root package.json gives nothing: one with scripts may already fan out to the
# subdirectories, and reading them too would run every check twice.
WORKSPACES="[]"
if [[ -f package.json ]]; then
  WORKSPACES="$(jq -c '(.workspaces // []) | if type=="object" then (.packages // []) else . end' package.json 2>/dev/null || echo '[]')"
  WORKSPACES="${WORKSPACES:-[]}" # jq prints nothing for an empty file
fi
ROOT_ALONE=0
[[ "$WORKSPACES" != "[]" || -n "$LINT$TYPECHECK$TEST$BUILD$FORMAT" ]] && ROOT_ALONE=1
ROOT_PM="$PM"; ROOT_PM_SRC="$PM_SRC"; FIRST_PM=""; FIRST_PM_SRC=""
JS_READ=0; TEST_PARTS=0; BUILD_PARTS=0; BUILD_DIR=.; UNREAD=""; TEST_ONLY=""
COREPACK=0
[[ -z "${DETECT_SKIP_COREPACK:-}" ]] && command -v corepack >/dev/null 2>&1 && COREPACK=1
# LOCKSTEP-BEGIN exact-package-manager-pin
EXACT_PIN='^[a-z]+@(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'
# LOCKSTEP-END exact-package-manager-pin
for d in */; do
  d="${d%/}"; pj="$d/package.json"
  [[ -f "$pj" ]] || continue
  git check-ignore -q -- "$pj" 2>/dev/null && continue
  if [[ "$ROOT_ALONE" -eq 1 ]]; then UNREAD="${UNREAD:+$UNREAD, }$pj"; continue; fi
  if grep -qiE -e "$TEST_ONLY_NAMES" <<< "$d"; then TEST_ONLY="${TEST_ONLY:+$TEST_ONLY, }$pj"; continue; fi
  js_manager "$d/"
  [[ "$JS_READ" -eq 0 ]] && { FIRST_PM="$PM"; FIRST_PM_SRC="$PM_SRC"; }
  JS_READ=$((JS_READ + 1)); READ_FILES="${READ_FILES:+$READ_FILES + }$pj"
  # Corepack picks the version from the directory a command starts in, the repo root here, so the
  # command itself names the pin.
  note=""; call="$PM"
  pin="$(jq -r '.packageManager // empty' "$pj" 2>/dev/null || true)"
  if [[ "$pin" =~ ^[A-Za-z]+(@|$) && "${pin%%@*}" != "$PM" ]]; then
    note=" ($pj pins ${pin%%+*}, which is not used: $PM_SRC gives $PM)"
  elif [[ -n "$pin" && "$PM" != npm ]]; then
    note=" ($pj pins ${pin%%+*}"
    if [[ ! "$pin" =~ $EXACT_PIN ]]; then
      note="$note, which is not used: it is not an exact version)"
    elif [[ "$COREPACK" -eq 0 ]]; then
      note="$note, which is not used: Corepack is not installed here)"
    else
      call="corepack $pin"
      note="$note: each machine that runs this command needs Corepack, and the command must change when the pin changes, which /second-shift:doctor reports)"
    fi
  fi
  q="$(shell_path "$d")"
  case "$PM" in
    yarn) run="$call --cwd $q " ;;
    pnpm) run="$call -C $q " ;;
    *)    run="npm --prefix $q run " ;;
  esac
  add_stack js "$d" "$PM" "${run% }"
  before="$TEST"; build_before="$BUILD"
  add_scripts "$pj" "$run" "$note"
  [[ "$TEST" != "$before" ]] && TEST_PARTS=$((TEST_PARTS + 1))
  [[ "$BUILD" != "$build_before" ]] && { BUILD_PARTS=$((BUILD_PARTS + 1)); BUILD_DIR="$d"; }
done
PM="$ROOT_PM"; PM_SRC="$ROOT_PM_SRC"
if [[ "$JS_READ" -gt 0 && ! -f package.json ]]; then PM="$FIRST_PM"; PM_SRC="$FIRST_PM_SRC"; fi

# Makefile fallback when no package.json at the root
MAKE_USED=0
if [[ ! -f package.json && -f Makefile ]]; then MAKE_USED=1; PM="make"; PM_SRC="Makefile"; fi
# The JVM parts run first, then the package.json ones, each part named in the provenance. A
# Makefile target fills only a check the JVM build drafts nothing for, and there it runs alone.
merge_lane() { # $1 Makefile target, $2 lane var, $3 its source var, $4 JVM command, $5 JVM source
  local target=0 cmd="${!2}" src="${!3}"
  [[ "$MAKE_USED" -eq 1 ]] && grep -qE "^$1:" Makefile && target=1
  if [[ "$target" -eq 1 && -z "$4" ]]; then
    printf -v "$2" 'make %s' "$1"
    printf -v "$3" 'Makefile target %s%s' "$1" "${cmd:+; not drafted, because the Makefile target runs instead: $src}"
    return 0
  fi
  [[ -n "$4" ]] || return 0
  printf -v "$2" '%s' "$4"; printf -v "$3" '%s' "$5"
  [[ -n "$cmd" ]] && add_part "$2" "$3" "$cmd" "$src"
  [[ "$target" -eq 1 ]] && printf -v "$3" '%s; Makefile target %s exists, not drafted: the JVM command runs instead' "${!3}" "$1"
  return 0
}
if [[ -n "$NPM_IN_JVM_TEST" && -n "$TEST" && "$TEST_PARTS" -le 1 ]]; then
  J_TEST_SRC="$J_TEST_SRC; $TEST_SRC left out: $NPM_IN_JVM_TEST, so the frontend tests run once"; TEST=""
fi
if [[ -n "$BUILD" && "$BUILD_PARTS" -le 1 ]]; then
  while IFS=$'\t' read -r phase d; do
    [[ -n "$phase" && "$d" == "$BUILD_DIR" ]] || continue
    J_BUILD_SRC="$J_BUILD_SRC; $BUILD_SRC left out: frontend-maven-plugin in pom.xml runs the build script in the $phase phase, so the frontend is built once"; BUILD=""
    break
  done <<< "$POM_NPM_BUILDS"
fi
merge_lane lint LINT LINT_SRC "$J_LINT" "$J_LINT_SRC"
merge_lane typecheck TYPECHECK TC_SRC "$J_TC" "$J_TC_SRC"
merge_lane test TEST TEST_SRC "$J_TEST" "$J_TEST_SRC"
NPM_BUILD="$BUILD"
merge_lane build BUILD BUILD_SRC "$J_BUILD" "$J_BUILD_SRC"
if [[ -n "$NPM_BUILD" && "$J_BUILD_SRC" == "pom.xml "* ]] && grep -q 'frontend-maven-plugin' pom.xml; then
  BUILD_SRC="$BUILD_SRC; pom.xml names frontend-maven-plugin, so it can build the frontend too: check it, and remove the npm part when it does"
fi
merge_lane format FORMAT FORMAT_SRC "$J_FMT" "$J_FMT_SRC"
[[ -n "$J_IT" ]] && TEST_SRC="$TEST_SRC; $J_IT — integration tests are not drafted, they usually need Docker"
cmd_json() { # $1 value, $2 source-label
  if [[ -n "$1" ]]; then jq -n --arg v "$1" --arg s "$2" '{value:$v, source:$s}'
  else jq -n '{value:null, source:"undetected"}'; fi
}

# --- topology ----------------------------------------------------------------
# Some repos declare `workspaces` purely to host test-scoped packages (an e2e harness,
# fixture packages) — not evidence of a genuine multi-app monorepo layout. A workspaces
# array whose every entry (glob suffix stripped) is a test-ish name shouldn't drive the
# topology decision by itself. The raw array still ships in the output below
# (provenance-first — never hide evidence); WORKSPACES_REAL is what topology
# classification keys on.
WORKSPACES_REAL="$WORKSPACES"
if [[ "$WORKSPACES" != "[]" ]]; then
  real_count="$(jq -r --arg names "$TEST_ONLY_NAMES" '
    [ .[] | sub("/\\*+$"; "") | (split("/") | last) |
      select(test($names; "i") | not) ] | length
  ' <<< "$WORKSPACES" 2>/dev/null || echo 1)"
  [[ "$real_count" -eq 0 ]] && WORKSPACES_REAL="[]"
fi

BASENAME="$(basename "$ROOT")"
FE_SUFFIXES=(ui web frontend client app fe)
BE_SUFFIXES=(api be backend server service)
has_suffix() { # $1 name, $2..  suffixes
  local name="$1"; shift
  local suf
  for suf in "$@"; do case "$name" in *-"$suf") return 0 ;; esac; done
  return 1
}
strip_suffix() { # $1 name, $2.. suffixes → base with a matching trailing "-suffix" removed
  local name="$1"; shift
  local suf
  for suf in "$@"; do case "$name" in *-"$suf") printf '%s' "${name%-"$suf"}"; return 0 ;; esac; done
  printf '%s' "$name"
}
SIBLINGS="[]"
add_sibling() { # $1 = candidate dir name relative to ROOT's parent (e.g. "shop-ui")
  [[ -d "$ROOT/../$1/.git" ]] || return 0
  SIBLINGS="$(jq -c --arg c "../$1" 'if index($c) then . else . + [$c] end' <<< "$SIBLINGS")"
}
# Same-base-name convention (shop-api / shop-ui): try BOTH directions from this repo's
# own name, not just BE→FE. A BE-suffixed repo tries every FE-suffixed same-base-name
# candidate (the original direction, kept below). An FE-suffixed repo tries the BARE
# base name (e.g. shop-ui → shop — the common "bare backend, suffixed
# frontend" convention) AND every BE-suffixed same-base-name candidate; the reverse
# direction used to be unreachable, so a bare-base-name BE sibling of an FE repo was
# invisible even though it sits right next door.
BASE_NO_BE="$(strip_suffix "$BASENAME" "${BE_SUFFIXES[@]}")"
if [[ "$BASE_NO_BE" != "$BASENAME" ]]; then
  for suffix in "${FE_SUFFIXES[@]}"; do add_sibling "${BASE_NO_BE}-${suffix}"; done
fi
BASE_NO_FE="$(strip_suffix "$BASENAME" "${FE_SUFFIXES[@]}")"
if [[ "$BASE_NO_FE" != "$BASENAME" ]]; then
  add_sibling "$BASE_NO_FE"
  for suffix in "${BE_SUFFIXES[@]}"; do add_sibling "${BASE_NO_FE}-${suffix}"; done
fi
# Name-unrelated pairs (fastapi-be / vue-fe): no shared base name, so scan every
# adjacent git-repo directory for the counterpart suffix once THIS repo's own basename
# carries a recognized BE- or FE-side suffix. Still detection, not a guess: a match
# only adds a candidate onboard reports and offers its own onboard for.
COUNTERPART_SUFFIXES=()
if has_suffix "$BASENAME" "${BE_SUFFIXES[@]}"; then
  COUNTERPART_SUFFIXES=("${FE_SUFFIXES[@]}")
elif has_suffix "$BASENAME" "${FE_SUFFIXES[@]}"; then
  COUNTERPART_SUFFIXES=("${BE_SUFFIXES[@]}")
fi
if [[ "${#COUNTERPART_SUFFIXES[@]}" -gt 0 && -d "$ROOT/.." ]]; then
  for d in "$ROOT"/../*/; do
    [[ -d "$d/.git" ]] || continue
    dname="$(basename "$d")"
    [[ "$dname" == "$BASENAME" ]] && continue
    has_suffix "$dname" "${COUNTERPART_SUFFIXES[@]}" && add_sibling "$dname"
  done
fi
# Sibling checkouts are the stronger signal (two actual physically-adjacent repos, not
# just a manifest field) and are checked FIRST — an `elif` here would let a (possibly
# wrong, see WORKSPACES_REAL above) monorepo classification silently swallow a real
# pair candidate that also exists on disk, never surfacing it to onboard.
TOPOLOGY=standalone; TOPO_SRC="no workspaces manifest; no sibling candidates"
if [[ "$SIBLINGS" != "[]" ]]; then
  TOPOLOGY="be-fe-pair-candidate"; TOPO_SRC="sibling checkout(s) detected — needs confirmation"
  [[ "$JS_READ" -gt 0 ]] && TOPO_SRC="$TOPO_SRC; read here: $READ_FILES"
elif [[ "$JS_READ" -gt 0 ]]; then
  TOPOLOGY=monorepo; TOPO_SRC="$READ_FILES"
elif [[ "$WORKSPACES_REAL" != "[]" ]]; then
  TOPOLOGY=monorepo; TOPO_SRC="package.json workspaces"
elif [[ "$WORKSPACES" != "[]" ]]; then
  TOPOLOGY=standalone; TOPO_SRC="package.json workspaces are test-only (e2e/fixtures) — not treated as monorepo evidence"
fi
[[ -n "$UNREAD" ]] && TOPO_SRC="$TOPO_SRC; not read, because the root package.json is read alone: $UNREAD"
[[ -n "$TEST_ONLY" ]] && TOPO_SRC="$TOPO_SRC; not read, because the directory name is test-only: $TEST_ONLY"

# --- emit ---------------------------------------------------------------------
jq -n \
  --arg root "$ROOT" --arg ourl "$ORIGIN_URL" --arg ohost "$ORIGIN_HOST" \
  --arg bb "$BASE_BRANCH" --arg bbsrc "$BASE_SRC" \
  --arg tr "$TRACKER" --arg trsrc "$TRACKER_SRC" --argjson jira "$JIRA_EVIDENCE" \
  --arg pm "$PM" --arg pmsrc "$PM_SRC" --argjson stacks "$STACKS" --argjson undrafted "$UNDRAFTED" \
  --arg topo "$TOPOLOGY" --arg toposrc "$TOPO_SRC" --argjson ws "$WORKSPACES" --argjson sib "$SIBLINGS" \
  --argjson lint  "$(cmd_json "$LINT"  "$LINT_SRC")" \
  --argjson tc    "$(cmd_json "$TYPECHECK" "$TC_SRC")" \
  --argjson test  "$(cmd_json "$TEST"  "$TEST_SRC")" \
  --argjson build "$(cmd_json "$BUILD" "$BUILD_SRC")" \
  --argjson fmt   "$(cmd_json "$FORMAT" "$FORMAT_SRC")" \
  '{ repoRoot: $root,
     git: { originUrl: $ourl, originHost: $ohost, baseBranch: { value: $bb, source: $bbsrc } },
     tracker: { value: $tr, source: $trsrc, jiraEvidence: $jira },
     packageManager: { value: (if $pm=="" then null else $pm end), source: $pmsrc },
     stacks: $stacks,
     undraftedBuilds: $undrafted,
     topology: { value: $topo, source: $toposrc, workspaces: $ws, siblingCandidates: $sib },
     commands: { lint: $lint, typecheck: $tc, test: $test, build: $build, format: $fmt } }'
