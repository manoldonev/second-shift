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
#         A finding is { id, key, evidence, proposal }, plus `value` when the proposal is an exact
#         value onboard can draft at `key` (the proposal embeds the same JSON, so a caller that
#         renders prose alone loses nothing).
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

add_finding() { # $1 id, $2 key, $3 evidence, $4 proposal, $5 (optional) value — the exact JSON
                # the proposal sets at $2, for a caller that drafts it; a finding without one has no key
  FINDINGS+=("$(jq -nc --arg id "$1" --arg key "$2" --arg ev "$3" --arg pr "$4" --argjson v "${5:-null}" \
    '{id:$id, key:$key, evidence:$ev, proposal:$pr} + (if $v == null then {} else {value:$v} end)')")
}
add_noteval() { # $1 id, $2 key, $3 reason
  NOTEVAL+=("$(jq -nc --arg id "$1" --arg key "$2" --arg r "$3" '{id:$id, key:$key, reason:$r}')")
}
json_array() { if [[ $# -eq 0 ]]; then echo '[]'; else printf '%s\n' "$@" | jq -sc '.'; fi; }
join_c() { local out="" x; for x in "$@"; do [[ -z "$out" ]] && out="$x" || out="$out, $x"; done; printf '%s' "$out"; }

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

# --- glob → ERE --------------------------------------------------------------------
# bash 3.2 has no `globstar`, and `git ls-files` pathspec globbing does not brace-expand, so
# neither shell globbing nor git can match these patterns. Transliterate and grep instead.
#
# A pattern containing "/" is path-shaped: "*" stops at a separator, "**" crosses them.
# A pattern with NO "/" (the applicability probe's shape) is matched with "*" crossing
# separators, so an extension-only pattern counts a file at any depth. Using [^/]* there would
# match only root-level files.
glob_to_ere() { # $1 = glob → prints an anchored ERE
  local g="$1" out="" i=0 len=${#1} c n depth=0 has_slash=0
  case "$g" in */*) has_slash=1 ;; esac
  while [[ "$i" -lt "$len" ]]; do
    c="${g:$i:1}"
    case "$c" in
      '*')
        n="${g:$((i+1)):1}"
        if [[ "$n" == '*' ]]; then
          if [[ "${g:$((i+2)):1}" == '/' ]]; then out="$out([^/]*/)*"; i=$((i+3))
          else out="$out.*"; i=$((i+2)); fi
        else
          if [[ "$has_slash" -eq 1 ]]; then out="${out}[^/]*"; else out="$out.*"; fi
          i=$((i+1))
        fi
        ;;
      '?') if [[ "$has_slash" -eq 1 ]]; then out="${out}[^/]"; else out="$out."; fi; i=$((i+1)) ;;
      '{') out="$out("; depth=$((depth+1)); i=$((i+1)) ;;
      '}') if [[ "$depth" -gt 0 ]]; then out="$out)"; depth=$((depth-1)); else out="$out\\}"; fi; i=$((i+1)) ;;
      ',') if [[ "$depth" -gt 0 ]]; then out="$out|"; else out="$out,"; fi; i=$((i+1)) ;;
      '.'|'+'|'('|')'|'|'|'^'|'$'|'['|']'|\\) out="$out\\$c"; i=$((i+1)) ;;
      *) out="$out$c"; i=$((i+1)) ;;
    esac
  done
  printf '^%s$' "$out"
}

TRACKED=""
TRACKED_OK=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TRACKED="$(git ls-files 2>/dev/null)"
  TRACKED_OK=1
fi

count_glob_matches() { # $1.. globs → prints the number of tracked files matching any of them
  local joined="" g re n
  for g in "$@"; do
    re="$(glob_to_ere "$g")"
    if [[ -z "$joined" ]]; then joined="$re"; else joined="$joined|$re"; fi
  done
  if [[ -z "$joined" ]]; then printf '0'; return 0; fi
  n="$(printf '%s\n' "$TRACKED" | grep -cE "$joined" 2>/dev/null)"
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  printf '%s' "$n"
}

# --- trigger 2: a silent-fallback default that cannot match the repo ----------
# One row: reviewers.webComponentGlobs, the trigger the ad hoc review-lead routes a11y-reviewer
# and the design-fidelity dimension on. It fires on BOTH an absent key whose resolved default matches
# nothing AND a hand-set value that matches nothing: an adopted value can itself be broken, so
# setting the key wrongly must not silence the check.
#
# ...UNLESS nothing in the tree matches the row's APPLICABILITY PROBE. "This repo renders
# nothing" is a terminal fact rather than a config omission, and one the tracked-file list
# already in hand can measure, so it lands in notEvaluated[] with nothing to propose.
#
# An explicit [] is neither shape: it is the repo declaring no web-component surface, and it lands
# in notEvaluated[] as declared, UI files in the tree or not.
#
# The DEFAULT below is the RUNTIME-resolved literal — the fallback review-lead actually
# applies — never the JSON Schema `default`, which nothing injects into a config.
t2_key() { # $1 id, $2 key, $3 jq expr yielding the configured globs (empty when unset),
           # $4 benefit sentence; DEFAULT_GLOBS[], CANDIDATES[] and PROBE_GLOBS[] must be set by
           # the caller
  local id="$1" key="$2" expr="$3" benefit="$4"
  if [[ "$TRACKED_OK" -ne 1 ]]; then
    add_noteval "$id" "$key" "not a git work tree — tracked files cannot be enumerated"
    return 0
  fi
  local cur src n cand cn line ev pr alt="" altn=0
  # An explicit [] is a declaration, not an omission: the repo says it has no web-component
  # surface, so review-lead routes neither reviewer on an unarmed diff and there is nothing to
  # propose. Checked before the glob read, which cannot tell [] from an absent key.
  if jq -e --arg k "$key" 'getpath($k | split(".")) == []' "$CONFIG" >/dev/null 2>&1; then
    add_noteval "$id" "$key" \
      "set to [] — the repo declares no web-component surface, so on an unarmed diff neither a11y-reviewer nor the design-fidelity dimension is routed; nothing to propose"
    return 0
  fi
  cur="$(jq -r "$expr" "$CONFIG" 2>/dev/null)"
  local -a globs=()
  if [[ -n "$cur" ]]; then
    while IFS= read -r line; do [[ -n "$line" ]] && globs+=("$line"); done <<< "$cur"
    src="configured value"
  fi
  if [[ "${#globs[@]}" -eq 0 ]]; then
    globs=("${DEFAULT_GLOBS[@]}")
    src="unset; resolved default"
  fi
  n="$(count_glob_matches "${globs[@]}")"
  [[ "$n" -gt 0 ]] && return 0
  # The probe is consulted only here, once the configured-or-default globs have already scored
  # zero — a key that matches is applicable by demonstration and never reaches this.
  if [[ "${#PROBE_GLOBS[@]}" -gt 0 ]] && [[ "$(count_glob_matches "${PROBE_GLOBS[@]}")" -eq 0 ]]; then
    add_noteval "$id" "$key" \
      "no tracked file matches this capability's applicability probe ($(join_c "${PROBE_GLOBS[@]}")) — the surface this key scopes does not exist in this repo, so there is no value to propose"
    return 0
  fi
  for cand in ${CANDIDATES[@]+"${CANDIDATES[@]}"}; do
    cn="$(count_glob_matches "$cand")"
    if [[ "$cn" -gt 0 ]]; then alt="$cand"; altn="$cn"; break; fi
  done
  ev="$key — $src ($(join_c "${globs[@]}")) matches 0 of the repo's tracked files."
  if [[ -n "$alt" ]]; then
    pr="Set $key to this repo's real surface: \"$alt\" matches $altn tracked file(s). $benefit"
  else
    pr="Set $key to this repo's real surface — no candidate from the shipped list matched any tracked file either, so the value has to come from you. $benefit"
  fi
  add_finding "$id" "$key" "$ev" "$pr"
}

# Component and stylesheet extensions only. Bare `.ts`/`.js` are excluded ON PURPOSE: including
# them makes the probe never fire for any TypeScript repo, which defeats it. `.html` is what
# catches the Angular shape (`.ts` + template), matching the src/app/**/*.{html,ts} candidate.
# Slash-free by construction, so glob_to_ere's `*`-crosses-separators branch applies and a
# component at any depth counts. A stray tracked `.html` means the probe declines to convert and
# present behavior stands — over-firing is the safe error, so it only suppresses when confident.
WEB_SURFACE_PROBE=("*.{tsx,jsx,vue,svelte,astro,html,css,scss,sass,less}")

# Repo-wide: a component or stylesheet at any depth routes the web checks, so an
# absent key fires here only on a surface the default does not list (an Angular .html + .ts tree).
DEFAULT_GLOBS=("**/*.{tsx,jsx,vue,svelte,css,scss,less}")
CANDIDATES=("src/app/**/*.{html,ts}" "src/**/*.vue" "app/**/*.tsx" "src/**/*.{tsx,jsx}")
PROBE_GLOBS=("${WEB_SURFACE_PROBE[@]}")
t2_key "T2.webComponentGlobs" "reviewers.webComponentGlobs" \
  '(.reviewers.webComponentGlobs // []) | .[]' \
  "This glob routes a11y-reviewer and the design-fidelity reviewer in the ad hoc /review-toolkit:review-lead: while it matches nothing, neither is routed there, and its review looks clean because they never ran. The lane's review does not read it: there the design-fidelity reviewer runs on a record with design frames."

# --- trigger 4: internally inconsistent config --------------------------------------
# design.provider declared with no design.liveRender behind it: the design axis is on with no
# render harness behind it, so a ticket that declares design frames has nothing to render.
DESIGN_PROVIDER="$(jq -r '.design.provider // ""' "$CONFIG")"
DESIGN_LR="$(jq -r 'if ((.design | type) == "object") and (.design.liveRender != null) then "yes" else "" end' "$CONFIG")"
if [[ -n "$DESIGN_PROVIDER" && -z "$DESIGN_LR" ]]; then
  # APPLICABILITY FIRST — the same probe trigger 2 applies, for the same reason: a root with no
  # rendering surface (a backend whose frontend is another checkout) has no render harness to
  # propose. Suppression requires CONFIDENCE, so it is gated on a readable work tree: outside
  # one the probe cannot speak and the finding stands — over-firing is the cheaper error.
  if [[ "$TRACKED_OK" -eq 1 ]] && [[ "$(count_glob_matches "${WEB_SURFACE_PROBE[@]}")" -eq 0 ]]; then
    add_noteval "T4.design-liverender" "design.liveRender" \
      "no tracked file matches the rendering-surface probe ($(join_c "${WEB_SURFACE_PROBE[@]}")) — this root has nothing to render, so the render harness belongs to another checkout and there is no value to propose here; grill it from the root that owns the surface"
  else
    add_finding "T4.design-liverender" "design.liveRender" \
      "design.provider is \"$DESIGN_PROVIDER\" but design.liveRender is absent — the design axis is on with no render harness behind it." \
      "Add design.liveRender { command, smokeCommand, readyProbe?, servers?, storageState? } pointing at the repo's render and smoke scripts, with a servers entry for each service the render needs that the harness does not boot, and storageState naming the harness's storage-state file when the frontend needs a login. Without it a ticket whose record declares design frames stops the run: after every build /dev-pipeline:run renders each declared route and checks it shows its must-show value, and there is nothing here to render with (docs/live-render.md)."
  fi
fi
# A readyProbe with no servers: a note, not a finding, since an operator-run service is a valid setup.
if jq -e '(.design | type) == "object" and (.design.liveRender | type) == "object" and (.design.liveRender.readyProbe != null) and (((.design.liveRender.servers // []) | length) == 0)' "$CONFIG" >/dev/null 2>&1; then
  add_noteval "T4.readyprobe-without-servers" "design.liveRender.readyProbe" \
    "readyProbe is set and design.liveRender.servers is not — /dev-pipeline:run probes that service but never starts it, so the operator starts it before each run; to have the run start it, add it under design.liveRender.servers (docs/live-render.md)"
fi

# --- trigger 5: a declared command that contradicts repo reality --------------------
# EVERY configured command is inspected: a command that never exits hangs the verify lane,
# so the exposure is the same wherever it sits.
#
# Resolution is deliberately NARROW. The missing-script half can produce a false finding on a
# perfectly valid config, and that is a worse outcome than a missed warning — so only an
# unambiguous invocation is resolved, and `<pm> <name>` without the explicit `run` verb is
# treated as ambiguous (yarn workspaces / pnpm dlx / bun x are not script invocations).
#
# The watcher half carries the SAME principle as the missing-script half, and the two
# qualifications below are what make it hold. `-w` is a watch flag only on runners that define
# it as one: on prettier it is `--write`, so an unqualified `-w` rule turns `prettier -w .`
# into a warning on a perfectly valid config that the consumer can do nothing about. Likewise
# `--run` is the flag spelling of vitest's `run` subcommand and exits exactly as it does. Both
# qualifications only ever REDUCE firing; a missed warning is the cheaper error here.
is_watcher() { # $1 = manifest script BODY → 0 when it never exits
  # A leading npx/bunx wrapper is not a category of its own — strip it so `npx vitest` is
  # judged as the `vitest` it is.
  local body="$1"
  body="${body#npx }"; body="${body#bunx }"
  local -a t=()
  read -ra t <<< "$body"
  local first="${t[0]:-}" second="${t[1]:-}" w
  case "$first" in
    vitest|vite)
      case "$second" in
        run|build|preview|optimize|bench|list) ;;
        *)
          for w in ${t[@]+"${t[@]}"}; do
            [[ "$w" == "--run" ]] && return 1
          done
          return 0 ;;
      esac
      ;;
  esac
  for w in ${t[@]+"${t[@]}"}; do
    case "$w" in
      --watch|--watchAll|--watch=true|nodemon) return 0 ;;
      -w)
        # Membership is the predicate "this runner defines -w as watch", decided per runner
        # against that runner's own CLI rather than inferred from the flag's spelling.
        # Excluded on that evidence: `jest` (-w is --maxWorkers; watch/watchAll carry no alias
        # at all), and `tsup`, `esbuild`, `parcel`, `karma` (no -w of any meaning). `nodemon`
        # is absent because the token arm above already returns for any body containing it,
        # which would leave a row here unreachable.
        case "$first" in
          vitest|vite|tsc|webpack|rollup|ava|mocha|sass) return 0 ;;
        esac
        ;;
    esac
  done
  case "$1" in
    *"next dev"*|*"webpack serve"*) return 0 ;;
  esac
  return 1
}

# A command also calls scripts of a subdirectory: `npm --prefix <dir>`, `yarn --cwd <dir>` and
# `pnpm -C <dir>`, in any part of a command joined with `&&`. The words are read here and never
# evaluated. A command whose working directory or exit cannot be told is not split at all.
t5_split() { # $1 command → sets T5_PARTS (text), T5_WORDS and T5_FROM (index of each part's first word); 1 when not split
  local s="$1" i=0 len=${#1} start=0 c n q="" word="" has=0 part
  T5_PARTS=(); T5_WORDS=(); T5_FROM=(0)
  while [[ "$i" -le "$len" ]]; do
    c="${s:$i:1}"; n="${s:$((i + 1)):1}"
    if [[ -n "$q" ]]; then
      [[ -n "$c" ]] || return 1
      if [[ "$c" == "$q" ]]; then q=""
      elif [[ "$q" == '"' && "$c" == \\ && "$n" == [\"\\\$\`] ]]; then word="$word$n"; i=$((i + 1))
      else word="$word$c"; fi
      i=$((i + 1)); continue
    fi
    if [[ "$c" == '#' && "$has" -eq 0 ]]; then s="${s:0:$i}"; len="$i"; continue; fi
    case "$c" in
      ' '|$'\t'|'&'|'') [[ "$has" -eq 1 ]] && T5_WORDS+=("$word"); word=""; has=0 ;;
      *) has=1 ;;
    esac
    case "$c" in
      ' '|$'\t') ;;
      '&'|'')
        [[ -z "$c" || "$n" == '&' ]] || return 1
        [[ "${#T5_WORDS[@]}" -gt "${T5_FROM[${#T5_PARTS[@]}]}" ]] || return 1
        case "${T5_WORDS[${T5_FROM[${#T5_PARTS[@]}]}]}" in cd|pushd) return 1 ;; esac
        part="${s:$start:$((i - start))}"
        part="${part#"${part%%[![:space:]]*}"}"
        T5_PARTS+=("${part%"${part##*[![:space:]]}"}"); T5_FROM+=("${#T5_WORDS[@]}")
        i=$((i + 1)); start=$((i + 1)) ;;
      "'"|'"') q="$c" ;;
      \\) [[ -n "$n" && "$n" != $'\n' ]] || return 1
          word="$word$n"; i=$((i + 1)) ;;
      ';'|'|'|'<'|'>'|'('|')'|'`'|$'\n') return 1 ;;
      '$') [[ "$n" != '(' ]] || return 1
           word="$word$c" ;;
      *) word="$word$c" ;;
    esac
    i=$((i + 1))
  done
}

t5_call() { # $1.. the words of one part → 0 when it calls a script in a subdirectory; sets C_PM, C_PIN (the manager word after `corepack`), C_DIR, C_RUN, C_NAME, C_ARGS
  local w dashed=0 kept=0
  C_PIN=""
  [[ "${1:-}" == corepack ]] && { shift; C_PIN="${1:-}"; }
  C_PM="${1:-}"; C_PM="${C_PM%%@*}"; C_DIR="${3:-}"; C_RUN=0; C_ARGS=""
  case "$C_PM ${2:-}" in "npm --prefix"|"yarn --cwd"|"pnpm -C") ;; *) return 1 ;; esac
  case "$C_DIR" in ''|-*|/*|*[]~\$\`*?[{}]*) return 1 ;; esac
  while [[ "$C_DIR" == ./* ]]; do C_DIR="${C_DIR#./}"; done
  while [[ "$C_DIR" == */ ]]; do C_DIR="${C_DIR%/}"; done
  case "/$C_DIR/" in //*|/./|*/../*) return 1 ;; esac
  shift 3
  if [[ "${1:-}" == run ]]; then C_RUN=1; shift; fi
  C_NAME="${1:-}"
  # pnpm reads a name that starts with a slash as a pattern.
  case "$C_NAME" in ''|-*|/*|*[]~\$\`*?[{}]*) return 1 ;; esac
  shift
  # pnpm hands the script every word after its name, `--` included. Its `test` shorthand is a command
  # of its own, and that one drops the `--` (pnpm 9.6.0, parse-cli-args and @pnpm/nopt).
  [[ "$C_PM" == pnpm ]] && [[ "$C_RUN" -eq 1 || "$C_NAME" != test ]] && kept=1
  for w in "$@"; do
    if [[ "$w" == -- ]]; then
      # The runner reads no option after a `--` that reaches it.
      [[ "$dashed" -eq 0 && "$kept" -eq 0 ]] || break
      dashed=1; continue
    fi
    # npm takes a flag before `--` for itself, and passes on the other words.
    [[ "$C_PM" == npm && "$dashed" -eq 0 && "$w" == -* ]] && continue
    # is_watcher splits on spaces, so an argument that holds one must not read as several words.
    C_ARGS="$C_ARGS ${w//[[:space:]]/_}"
  done
}

# is_watcher does not know the settings that turn watch mode off. They are read here only, because
# the root findings keep their present result.
t5_watches() { # $1 script body with the call's arguments → 0 when it never exits
  local i w watch="" all="" text=""
  local -a t=()
  read -ra t <<< "$1"
  # The last setting of an option wins, so an argument overrides the body.
  for ((i = 0; i < ${#t[@]}; i++)); do
    case "${t[$i]} ${t[$((i + 1))]:-}" in
      "--watch false"|"--watch=false "*|"--no-watch "*) watch=off ;;
      "--watch "*|"--watch=true "*) watch="" ;;
      "--watchAll false"|"--watchAll=false "*|"--no-watchAll "*) all=off ;;
      "--watchAll "*) all="" ;;
    esac
  done
  [[ -n "$watch$all" ]] || { is_watcher "$1"; return; }
  for w in "${t[@]}"; do
    case "$w" in
      --watch|--watch=true|-w) [[ -z "$watch" ]] || continue ;;
      --watchAll) [[ -z "$all" ]] || continue ;;
    esac
    text="${text:+$text }$w"
  done
  # Vitest watches by default. Its `watch` and `dev` commands set the option again after it is parsed.
  if [[ -n "$watch" ]]; then
    w="${text#npx }"; w="${w#bunx }"
    case "$w " in "vitest watch "*|"vitest dev "*) ;; "vitest "*) return 1 ;; esac
  fi
  is_watcher "$text"
}

t5_install() { # $1.. the words of one part → 0 when it only installs dependencies, which leaves nothing to check
  local pm w verb="" skip=0 prev=""
  [[ "${1:-}" == corepack ]] && shift
  [[ $# -gt 0 ]] || return 1
  pm="${1%%@*}"
  shift
  for w in "$@"; do
    if [[ "$skip" -eq 1 ]]; then skip=0; prev=""; continue; fi
    case "$pm $w" in
      "npm --prefix"|"yarn --cwd"|"bun --cwd"|"pnpm -C") skip=1; continue ;;
      "npm --prefix="*|"yarn --cwd="*|"bun --cwd="*) continue ;;
      "yarn --version"|"yarn -v"|"yarn --help"|"yarn -h") return 1 ;;
      "yarn --network-timeout"|"yarn --network-concurrency"|"yarn --cache-folder"|"yarn --modules-folder"|"yarn --mutex"|"yarn --registry") skip=1; continue ;;
    esac
    if [[ -z "$verb" ]]; then
      # Yarn with no command installs, whatever flags it has.
      [[ "$pm" == yarn && "$w" == -* ]] && continue
      verb="$pm $w"
      case "$verb" in "npm ci"|"npm install"|"npm i"|"npm clean-install"|"yarn install"|"pnpm install"|"pnpm i"|"bun install"|"bun i") ;; *) return 1 ;; esac
    elif [[ "$w" != -* ]]; then
      # `npm ci` and `yarn install` take no package, so a word after a flag is its value. After the
      # other verbs it can be a package to add.
      case "$verb" in "npm ci"|"npm clean-install"|"yarn install") [[ "$prev" == -* ]] || return 1 ;; *) return 1 ;; esac
    fi
    prev="$w"
  done
  [[ -n "$verb" || "$pm" == yarn ]]
}

t5_all_install() { # $1 command → 0 when each part of it only installs dependencies
  local p
  t5_split "$1" || return 1
  for ((p = 0; p < ${#T5_PARTS[@]}; p++)); do
    t5_install "${T5_WORDS[@]:${T5_FROM[$p]}:$((T5_FROM[p + 1] - T5_FROM[p]))}" || return 1
  done
}

T5_LOOKED=0
t5_subdirs() { # $1 slot → reports the subdirectory calls of the command that t5_split read; sets T5_LEFT (the indices of the other parts)
  local slot="$1" p i j scripts body kind key="commands.$REPO_ID.$1" call dir name pm id
  # One result for each pair of directory and script: the call with the highest kind.
  # 0 fine · 1 no readable manifest · 2 yarn run, no script · 3 no run verb, no script · 4 missing script · 5 watcher
  local -a kinds=() dirs=() names=() pms=() calls=() bodies=()
  T5_LEFT=()
  for ((p = 0; p < ${#T5_PARTS[@]}; p++)); do
    t5_install "${T5_WORDS[@]:${T5_FROM[$p]}:$((T5_FROM[p + 1] - T5_FROM[p]))}" && continue
    if ! t5_call "${T5_WORDS[@]:${T5_FROM[$p]}:$((T5_FROM[p + 1] - T5_FROM[p]))}"; then
      T5_LEFT+=("$p"); continue
    fi
    body=""
    scripts="$(jq -c '(.scripts // {}) | objects' "$ROOT_ABS/$C_DIR/package.json" 2>/dev/null)"
    if [[ -z "$scripts" ]]; then kind=1
    else
      T5_LOOKED=$((T5_LOOKED + 1))
      if jq -e --arg s "$C_NAME" 'has($s)' <<< "$scripts" >/dev/null 2>&1; then
        body="$(jq -r --arg s "$C_NAME" '.[$s]' <<< "$scripts")"
        if t5_watches "$body$C_ARGS"; then kind=5; else kind=0; fi
      elif [[ "$C_RUN" -eq 0 ]]; then kind=3
      elif [[ "$C_PM" == yarn ]]; then kind=2
      else kind=4; fi
    fi
    for ((j = 0; j < ${#kinds[@]}; j++)); do
      [[ "${dirs[$j]}" == "$C_DIR" && "${names[$j]}" == "$C_NAME" ]] && break
    done
    [[ "$j" -lt "${#kinds[@]}" && "${kinds[$j]:-0}" -ge "$kind" ]] && continue
    kinds[j]="$kind"; dirs[j]="$C_DIR"; names[j]="$C_NAME"; pms[j]="$C_PM"; calls[j]="${T5_PARTS[$p]}"; bodies[j]="$body"
  done
  for ((i = 0; i < ${#kinds[@]}; i++)); do
    dir="${dirs[$i]}"; name="${names[$i]}"; pm="${pms[$i]}"; call="${calls[$i]}"; body="${bodies[$i]}"
    id="$REPO_ID.$slot.$dir.$name"
    case "${kinds[$i]}" in
      5) add_finding "T5.watcher.$id" "$key" \
           "$key runs \"$call\", which calls $dir/package.json scripts.$name = \"$body\" — a watch-mode command that never exits." \
           "Make that call run a script of $dir/package.json that runs once and exits (e.g. a \`vitest run\` script), or add one. A run that executes this command as a check hangs rather than failing." ;;
      4) add_finding "T5.missing-script.$id" "$key" \
           "$key runs \"$call\", but $dir/package.json has no scripts.$name." \
           "Add a \"$name\" script to $dir/package.json, or make that call run a script that exists. \`$pm run\` runs manifest scripts only, so the call fails as it is." ;;
      3) add_noteval "T5.$id" "$key" \
           "\"$call\" has no explicit \`run\` verb and \"$name\" is not a script of $dir/package.json — ambiguous (\`$pm $name\` may be a built-in subcommand), so it is reported rather than flagged" ;;
      2) add_noteval "T5.$id" "$key" \
           "\"$call\" names no script of $dir/package.json — \`yarn run\` also runs an installed binary, so it is reported rather than flagged" ;;
      1) add_noteval "T5.$id" "$key" \
           "\"$call\" calls a script of $dir/package.json, which is not there or not readable — scripts.$name was not checked" ;;
    esac
  done
}

# The words of another program must not read as words of the call. A redirection does not end a call.
t5_own() { # $1 a command that t5_split refused → sets T5_OWN, the words of its first call, without the text of substitutions
  local s="$1" i c n p=" " q="" depth=0 out=""
  s="${s#"${s%%[![:space:]]*}"}"
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:$i:1}"; n="${s:$((i + 1)):1}"
    if [[ -n "$q" ]]; then
      if [[ "$c" == "$q" ]]; then q=""
      elif [[ "$c" == \\ && "$q" != "'" ]]; then i=$((i + 1))
      elif [[ "$q" != '`' && "$depth" -eq 0 ]]; then out="$out${c//[[:space:]]/_}"; fi
      p="$c"; continue
    fi
    case "$c" in
      "'"|'"'|'`') q="$c" ;;
      \\) i=$((i + 1))
          [[ "$depth" -gt 0 || "$n" == $'\n' ]] || out="$out${n//[[:space:]]/_}" ;;
      '(') depth=$((depth + 1)) ;;
      ')') [[ "$depth" -gt 0 ]] || break
           depth=$((depth - 1)) ;;
      *) if [[ "$depth" -eq 0 ]]; then
           case "$c" in
             ';'|$'\n') break ;;
             '|') [[ "$p" == '>' ]] || break ;;
             '&') [[ "$p" == [\<\>] || "$n" == '>' ]] || break ;;
             '#') [[ "$p" != [[:space:]] ]] || break ;;
           esac
           out="$out$c"
         fi ;;
    esac
    p="$c"
  done
  read -ra T5_OWN <<< "$out"
}

t5_root() { # $1 slot, $2 the text to quote, $3 yes for a later part of a chain, $4.. the words → 1 when no script was checked; reads T5_OWN
            # sets T5_WHY (the reason) and T5_SAY (1 when the note of a chain gives the reason too)
  local slot="$1" text="$2" later="$3" key="commands.$REPO_ID.$1" pm explicit_run=0 name body w opt=""
  shift 3
  T5_WHY=""; T5_SAY=0
  pm="${1:-}"
  case "$pm" in
    npm|yarn|pnpm|bun) shift ;;
    *) T5_WHY="is not an unambiguous package-manager script invocation — not resolved to a manifest script, and never flagged"
       return 1 ;;
  esac
  if [[ "${1:-}" == "run" ]]; then explicit_run=1; shift; fi
  name="${1:-}"
  if [[ -z "$name" ]]; then
    T5_WHY="names no script — not resolved"
    return 1
  fi
  if jq -e --arg s "$name" 'has($s)' <<< "$SCRIPTS" >/dev/null 2>&1; then
    body="$(jq -r --arg s "$name" '.[$s]' <<< "$SCRIPTS")"
    if ! is_watcher "$body" || t5_seen "$name"; then return 0; fi
    if [[ -n "$later" ]]; then
      add_finding "T5.watcher.$REPO_ID.$slot.$name" "$key" \
        "$key runs \"$text\", which resolves to the root package.json scripts.$name = \"$body\" — a watch-mode command that never exits." \
        "Make that call run a script of the root package.json that runs once and exits (e.g. a \`vitest run\` script), or add one. A run that executes this command as a check hangs rather than failing."
    else
      add_finding "T5.watcher.$REPO_ID.$slot" "$key" \
        "$key is \"$text\", which resolves to package.json scripts.$name = \"$body\" — a watch-mode command that never exits." \
        "Point $key at a script that runs once and exits (e.g. a \`vitest run\` script), or add one. The configured command LOOKS fine; it is the manifest script underneath that hangs, so the run that executes it as a check hangs rather than failing."
    fi
    return 0
  fi
  if [[ "$explicit_run" -eq 0 ]]; then
    T5_WHY="has no explicit \`run\` verb and \"$name\" is not a manifest script — ambiguous (\`$pm $name\` may be a built-in subcommand), so it is reported rather than flagged"
    return 1
  fi
  if [[ "$name" == -* ]]; then opt="$name"
  else
    for w in ${T5_OWN[@]+"${T5_OWN[@]}"}; do
      [[ "$w" != -- ]] || break
      [[ "$w" != -* ]] || { opt="$w"; break; }
    done
  fi
  case "$pm:$name" in
    yarn:-*|bun:-*) ;;
    yarn:*|bun:*)
      T5_WHY="names no script of package.json — \`$pm run\` also runs an installed binary, so it is reported rather than flagged"; T5_SAY=1
      return 1 ;;
  esac
  if [[ -n "$opt" ]]; then
    T5_WHY="holds the option \"$opt\" before any \`--\`, which can change the script or the package that runs, so it is reported rather than flagged"; T5_SAY=1
    return 1
  fi
  # A command that is not split keeps its finding.
  if [[ "${#T5_PARTS[@]}" -gt 0 ]] && [[ "$name" == /* || "$name" == *[]~\$\`*?[{}]* ]]; then
    T5_WHY="names its script with a character that the shell or $pm can expand, so it is reported rather than flagged"; T5_SAY=1
    return 1
  fi
  if t5_seen "$name"; then return 0; fi
  if [[ -n "$later" ]]; then
    add_finding "T5.missing-script.$REPO_ID.$slot.$name" "$key" \
      "$key runs \"$text\", but the root package.json has no scripts.$name." \
      "Add a \"$name\" script to the root package.json, or make that call run a script that exists. \`$pm run\` runs manifest scripts only, so the call fails as it is."
  else
    add_finding "T5.missing-script.$REPO_ID.$slot" "$key" \
      "$key is \"$text\", but package.json has no scripts.$name." \
      "Add a \"$name\" script to package.json, or point $key at a script that exists. \`$pm run $name\` is an explicit script invocation, so this one cannot be anything else."
  fi
  return 0
}

T5_NAMED=$'\n'
t5_seen() { # $1 script → 0 when the slot has a finding for it already; notes it otherwise
  [[ "$T5_NAMED" == *$'\n'"$1"$'\n'* ]] && return 0
  T5_NAMED="$T5_NAMED$1"$'\n'
  return 1
}

t5_slot() { # $1 slot, $2 the command as findings quote it, $3 the configured command → checks each script call that it can read
  local slot="$1" p text later unread="" why=""
  local -a words=()
  T5_NAMED=$'\n'; T5_PARTS=(); T5_LEFT=()
  if t5_split "$3"; then t5_subdirs "$slot"
  else T5_PARTS=(); fi
  [[ -n "$SCRIPTS" ]] || return 0
  if [[ "${#T5_PARTS[@]}" -eq 0 ]]; then
    read -ra words <<< "$2"
    t5_own "$3"
    t5_root "$slot" "$2" "" ${words[@]+"${words[@]}"} || add_noteval "T5.$REPO_ID.$slot" "commands.$REPO_ID.$slot" "\"$2\" $T5_WHY"
    return 0
  fi
  for p in ${T5_LEFT[@]+"${T5_LEFT[@]}"}; do
    text="$2"; later=""
    [[ "$p" -eq 0 ]] || { text="${T5_PARTS[$p]}"; later=yes; }
    T5_OWN=("${T5_WORDS[@]:${T5_FROM[$p]}:$((T5_FROM[p + 1] - T5_FROM[p]))}")
    t5_root "$slot" "$text" "$later" "${T5_OWN[@]}" && continue
    unread="${unread:+$unread, }\"${T5_PARTS[$p]}\""
    [[ "$T5_SAY" -eq 0 ]] || why="$why; \"${T5_PARTS[$p]}\" $T5_WHY"
  done
  if [[ -z "$unread" ]]; then return 0
  elif [[ "${#T5_PARTS[@]}" -eq 1 ]]; then
    add_noteval "T5.$REPO_ID.$slot" "commands.$REPO_ID.$slot" "\"$2\" $T5_WHY"
  else
    add_noteval "T5.$REPO_ID.$slot" "commands.$REPO_ID.$slot" \
      "part of the command was not checked: $unread — only a call that resolves to a script of a package.json is checked for a missing script or a watcher$why"
  fi
}

# --- trigger 8: a command that holds another version than the directory pins -----------------
# `corepack <manager>@<version>` runs the version it names, with no error when the pin of the
# directory has changed since. A `+<hash>` changes nothing about which version runs.
# LOCKSTEP-BEGIN exact-package-manager-pin
EXACT_PIN='^[a-z]+@(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'
# LOCKSTEP-END exact-package-manager-pin
T8_DIRS=(); T8_VERS=(); T8_SLOTS=()
t8_read() { # $1 slot, $2 command → adds each subdirectory call that names an exact version to the T8 lists
  local p i
  t5_split "$2" || return 0
  for ((p = 0; p < ${#T5_PARTS[@]}; p++)); do
    t5_call "${T5_WORDS[@]:${T5_FROM[$p]}:$((T5_FROM[p + 1] - T5_FROM[p]))}" || continue
    [[ "$C_PIN" =~ $EXACT_PIN ]] || continue
    for ((i = 0; i < ${#T8_DIRS[@]}; i++)); do
      [[ "${T8_DIRS[$i]}" == "$C_DIR" && "${T8_VERS[$i]}" == "${C_PIN%%+*}" && "${T8_SLOTS[$i]}" == "$1" ]] && continue 2
    done
    T8_DIRS+=("$C_DIR"); T8_VERS+=("${C_PIN%%+*}"); T8_SLOTS+=("$1")
  done
}

t8_report() { # one finding for each directory with a stale command, or one note when its pin cannot be compared
  local i j k dir pj pin want why ver slots stale same other id key="commands.$REPO_ID" n="${#T8_DIRS[@]}" fix
  for ((i = 0; i < n; i++)); do
    dir="${T8_DIRS[$i]}"; pj="$dir/package.json"; id="T8.stale-pin.$REPO_ID.$dir"
    for ((j = 0; j < i; j++)); do [[ "${T8_DIRS[$j]}" == "$dir" ]] && continue 2; done
    why=""; pin=""
    if ! jq -e 'type == "object"' "$ROOT_ABS/$pj" >/dev/null 2>&1; then why="$pj is not there or not readable"
    else
      pin="$(jq -r '.packageManager // "" | tostring' "$ROOT_ABS/$pj" 2>/dev/null)"
      if [[ -z "$pin" ]]; then why="$pj has no packageManager"
      elif [[ ! "$pin" =~ $EXACT_PIN ]]; then why="$pj pins ${pin%%+*}, which is not an exact version"; fi
    fi
    if [[ -n "$why" ]]; then
      add_noteval "$id" "$key" "$why — the version that a \`corepack\` command names for $dir was not compared"
      continue
    fi
    want="${pin%%+*}"; stale=""; same=""; other=""
    for ((j = i; j < n; j++)); do
      ver="${T8_VERS[$j]}"
      [[ "${T8_DIRS[$j]}" == "$dir" && "$ver" != "$want" ]] || continue
      case "; $stale" in *"; $ver in "*) continue ;; esac
      slots=""
      for ((k = j; k < n; k++)); do
        [[ "${T8_DIRS[$k]}" == "$dir" && "${T8_VERS[$k]}" == "$ver" ]] || continue
        slots="${slots:+$slots, }${T8_SLOTS[$k]}"
        if [[ "${ver%%@*}" == "${want%%@*}" ]]; then
          [[ ", $same, " == *", ${T8_SLOTS[$k]}, "* ]] || same="${same:+$same, }${T8_SLOTS[$k]}"
        else
          [[ ", $other, " == *", ${T8_SLOTS[$k]}, "* ]] || other="${other:+$other, }${T8_SLOTS[$k]}"
        fi
      done
      stale="${stale:+$stale; }$ver in $slots"
    done
    [[ -n "$stale" ]] || continue
    fix=""
    [[ -z "$same" ]] || fix="Start each ${want%%@*} call for $dir with \`corepack $pin\` in: $same."
    [[ -z "$other" ]] || fix="${fix:+$fix }$pj pins another manager, $want: write the call for $dir as a ${want%%@*} command, with its options, in: $other."
    add_finding "$id" "$key" \
      "$pj pins $want, but $key runs another version there: $stale." \
      "$fix Corepack runs the version that the command names, not the pin, and gives no error."
  done
}

if [[ -n "$REPO_ID" ]]; then
  MANIFEST="$ROOT_ABS/package.json"
  SCRIPTS=""
  if [[ -f "$MANIFEST" ]]; then
    SCRIPTS="$(jq -c '.scripts // {}' "$MANIFEST" 2>/dev/null)"
  fi
  while IFS=$'\t' read -r slot cwd cmd; do
    [[ -n "$slot" && -n "$cmd" ]] || continue
    # @tsv doubles a backslash and writes a line break as \n; %b gives the configured text back.
    printf -v raw '%b' "$cmd"
    if [[ "$cwd" != . ]]; then
      [[ -z "$SCRIPTS" ]] || t5_all_install "$raw" || add_noteval "T5.$REPO_ID.$slot" "commands.$REPO_ID.$slot" \
        "\"$cmd\" runs in $cwd, the cwd of its lane — only the root package.json is read, so it was not checked for a missing script or a watcher"
      continue
    fi
    t8_read "$slot" "$raw"
    t5_slot "$slot" "$cmd" "$raw"
  done < <(jq -r --arg r "$REPO_ID" '
    (.commands[$r] // {}) as $c
    | ( ["test","lint","typecheck","format"]
        | map(select(($c[.] // null) != null) | [., ".", $c[.]]) )
    + ( ($c.lanes // []) | to_entries
        | map(.key as $i | ((.value.cwd // ".") | if . == "" or . == "./" then "." else . end) as $cwd
            | ((.value.commands // []) | to_entries
            | map(["lanes.\($i).\(.key)", $cwd, .value]))) | add // [] )
    + ( ($c.extraLanes // []) | to_entries
        | map(.key as $i | ((.value.commands // []) | to_entries
            | map(["extraLanes.\($i).\(.key)", ".", .value]))) | add // [] )
    | .[] | @tsv' "$CONFIG" 2>/dev/null)
  if [[ -z "$SCRIPTS" && "$T5_LOOKED" -gt 0 ]]; then
    add_noteval "T5.$REPO_ID" "commands.$REPO_ID" \
      "no readable root package.json — only the scripts that a command calls in a subdirectory were checked for a missing script or a watcher"
  elif [[ -z "$SCRIPTS" ]]; then
    add_noteval "T5.$REPO_ID" "commands.$REPO_ID" \
      "no readable root package.json — there are no manifest script bodies to inspect, so no configured command was checked for a missing script or a watcher"
  fi
  while IFS=$'\t' read -r slot cmd; do
    printf -v raw '%b' "$cmd"
    t8_read "$slot" "$raw"
  done < <(jq -r --arg r "$REPO_ID" '(.commands[$r].testRunners // []) | to_entries[]
    | [(.key | "testRunners.\(.)"), (.value | objects | .command | strings)] | @tsv' "$CONFIG" 2>/dev/null)
  t8_report
fi

# --- trigger 6: the fails-without-the-change check is off on a repo whose runners can be told ---
# /dev-pipeline:run runs that check only through commands.<id>.testRunners, and reads it as
# `.testRunners[]? | objects`: unset or empty, every run reports the check not-applicable. A
# manifest that depends on exactly one of vitest and jest, or a Maven or Gradle build with Java
# tests, makes the entry mechanical — config-lint fixes the format's flags — so each runner gets a
# finding that carries its whole entry as its `value`. The JVM builds and the subdirectory
# manifests are the `stacks` of detect.sh.
#
# A tagged test file that no entry matches is red on every run. So while some test files would have
# no runner, no finding carries a `value`: a check that is off costs less than a run that cannot pass.
#
# `when` is the runner's DEFAULT test-file pattern written as run.sh matches `when`: a bash `case`
# pattern, `*` crossing `/`, no braces — one pattern per suffix. The suffixes are the extensions
# the defaults' `?([mc])[jt]s?(x)` names that exist (the cjsx/mjsx/ctsx/mtsx spellings it also
# admits are not files anyone writes). Runner config files are named, never parsed into globs.
T6_EXTS="js jsx ts tsx mjs cjs mts cts"
T6_JS_FILES='\.[cm]?[jt]sx?$'
# The default source set, or another one whose name says it tests: integrationTest, functional-test, it.
# Only the latter needs a language directory, because Maven keeps whole sample projects under src/it/.
T6_JVM_FILES='(^|/)src/(test|(test[^/]*|[^/]*(Test|[-_]test)[^/]*|it|e2e)/(java|kotlin|groovy))/.*\.(java|kt|groovy)$'
# A fixture or a logback-test.groovy is not a test file.
T6_JVM_RESOURCES='(^|/)src/([^/]+/resources|[^/]*[Ff]ixtures)/'
T6_FIXTURE_DIRS='(^|/)([^/]*fixtures?[^/]*|src/test/resources)/'
# Tests that a runner config can point at and no default pattern matches. NAMED is a test wherever it
# is; LOOSE is only a guess, because a test directory also holds helpers.
T6_JS_NAMED='[_-](test|spec)\.[cm]?[jt]sx?$'
T6_JS_LOOSE='__tests__/|(^|/)(tests?|specs?|e2e)/|((^|/)([Tt]est|[Ss]pec)|[a-z0-9](Test|Spec))\.[cm]?[jt]sx?$'
T6_JS_SUPPORT='[Ss]etup|[Mm]ock|\.d\.[cm]?ts$'

t6_js_globs() { # $1 runner, $2 path prefix, empty at the root → sets T6_GLOBS; jest's set holds vitest's
  local pat ext
  T6_GLOBS=()
  for pat in "*.test." "*.spec."; do
    for ext in $T6_EXTS; do T6_GLOBS+=("$2$pat$ext"); done
  done
  if [[ "$1" == jest ]]; then
    for ext in $T6_EXTS; do T6_GLOBS+=("$2*__tests__/*.$ext"); done
  fi
}

t6_jvm_globs() { # $1 path prefix, empty at the root → sets T6_GLOBS
  T6_GLOBS=("${1}src/test/java/*.java" "${1}*/src/test/java/*.java")
}

t6_runners() { # $1 package.json → "vitest", "jest", "jest vitest" or nothing
  jq -r '[(.dependencies, .devDependencies) | objects | keys[]
    | select(. == "vitest" or . == "jest")] | unique | join(" ")' "$1" 2>/dev/null
}

t6_lock_version() { # $1 runner, $2 path prefix → "<version>[, <version>…] (<lockfile>)", or "version unresolved: <why>"
  local r="$1" p="$2" lock="" v=""
  # detect.sh's precedence (yarn, then pnpm, then npm), so the version is read from the lockfile
  # the package manager the entry calls through also reads.
  if [[ -f "${p}yarn.lock" ]]; then
    lock="${p}yarn.lock"
    # v1: `vitest@^1.6.0, vitest@^1.0.0:` then `  version "1.6.1"`; berry: `"vitest@npm:^3.2.4":`
    # then `  version: 3.2.4`. A spec must START with `<runner>@`, so `@vitest/ui@…` and
    # `jest-cli@…` are not the runner.
    v="$(awk -v r="$1" '
      /^[^ #]/ { want = 0; n = split($0, s, /, */)
                 for (i = 1; i <= n; i++) { x = s[i]; gsub(/"/, "", x); if (index(x, r "@") == 1) want = 1 }
                 next }
      want && /^  version:? / { x = $2; gsub(/"/, "", x); print x; want = 0 }' < "$lock")"
  elif [[ -f "${p}pnpm-lock.yaml" ]]; then
    lock="${p}pnpm-lock.yaml"
    # The packages keys: `  vitest@2.1.8:` (v9), `  /vitest@1.0.0(…):` (v6), `  /vitest/0.34.6:` (v5).
    v="$(grep -oE "^  ['\"]?/?${r}[@/][0-9][^:('\" ]*" "$lock" | sed -E "s|^  ['\"]?/?${r}[@/]||")"
  elif [[ -f "${p}package-lock.json" ]]; then
    lock="${p}package-lock.json"
    v="$(jq -r --arg r "$r" '(.packages["node_modules/" + $r].version // .dependencies[$r].version // empty)' \
      "$lock" 2>/dev/null)"
  else
    printf 'version unresolved: no yarn.lock, pnpm-lock.yaml or package-lock.json%s' "${p:+ in $p}"; return 0
  fi
  v="$(printf '%s\n' "$v" | awk 'NF' | sort -u | awk 'NR > 1 { printf ", " } { printf "%s", $0 }')"
  if [[ -n "$v" ]]; then printf '%s (%s)' "$v" "$lock"; else printf 'version unresolved: %s names no %s package' "$lock" "$r"; fi
}

t6_script_of() { # $1 configured command → the manifest script it calls, or nothing
  # npm reaches a script only through `run`/`run-script`, or `test`/`t`; `bun test` is bun's own
  # runner, so bun needs `run`; yarn and pnpm run `<pm> <name>` as the script when one exists.
  local -a t=()
  read -ra t <<< "$1"
  local a="${t[1]:-}" b="${t[2]:-}" name=""
  case "${t[0]:-}" in
    npm) case "$a" in run|run-script) name="$b" ;; test|t) name="test" ;; esac ;;
    yarn|pnpm) if [[ "$a" == run ]]; then name="$b"; else name="$a"; fi ;;
    bun) [[ "$a" == run ]] && name="$b" ;;
  esac
  [[ -n "$name" ]] && jq -e --arg s "$name" 'has($s)' <<< "$SCRIPTS" >/dev/null 2>&1 && printf '%s' "$name"
  return 0
}

t6_body_is_runner() { # $1 script body, $2 runner → 0 when the body IS one exiting run of the runner
  case "$1" in *'&&'*|*'|'*|*';'*) return 1 ;; esac
  local -a t=()
  read -ra t <<< "$1"
  local i=0 w
  while [[ "$i" -lt "${#t[@]}" ]] && [[ "${t[$i]}" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do i=$((i + 1)); done
  case "${t[$i]:-}" in npx|bunx) i=$((i + 1)) ;; esac
  [[ "${t[$i]:-}" == "$2" ]] || return 1
  is_watcher "${t[*]:$i}" && return 1
  # A body that already sets a report flag would carry it twice once the format's flags are
  # appended, so it is called directly instead.
  for w in "${t[@]:$i}"; do
    case "$w" in --reporter*|--outputFile*|--json|--bail*) return 1 ;; esac
  done
  return 0
}

t6_match() { # $1 file, $2.. globs → 0 when at least one matches, as run.sh's runner_for matches `when`
  local f="$1" g; shift
  for g in "$@"; do
    # shellcheck disable=SC2254  # $g IS a glob, matched as run.sh matches `when`
    case "$f" in $g) return 0 ;; esac
  done
  return 1
}

t6_files() { # $1 js | jvm, $2.. globs → the tracked files of that kind at least one glob matches, one a line
  local kind="$1" files f; shift
  if [[ "$kind" == js ]]; then files="$(grep -E "$T6_JS_FILES" <<< "$TRACKED")"
  else files="$(grep -E "$T6_JVM_FILES" <<< "$TRACKED" | grep -vE "$T6_JVM_RESOURCES")"; fi
  while IFS= read -r f; do
    [[ -n "$f" ]] && t6_match "$f" "$@" && printf '%s\n' "$f"
  done <<< "$files"
}

t6_count() { t6_files "$@" | grep -c .; } # the arguments of t6_files → how many files it prints

# The class patterns that the `test` task of a Gradle build file excludes: `exclude`, `excludes` and
# `excludeTestsMatching` with literal strings, in a `test` block and in no `sourceSets` block. A block
# configures the file's own project (`own`), the ones below it (`sub`), both (`all`), or the one named
# by a project path (`=<path>`). A block for a computed set of projects is not read.
t6_gradle_excludes() { # $1 build file → a line for each pattern: the projects, `path` or `name`, the pattern, with tabs between
  LC_ALL=C awk '
    function add(t, v) { n++; type[n] = t; val[n] = v }
    function string_end() { add(dynamic ? "dynamic" : "string", str); quote = "" }
    # The text before a brace, with no space around punctuation, so that one pattern fits each layout.
    function header(t, v) {
      if (t == "string" || t == "dynamic") v = (v == "test") ? "\"test\"" : "\"_\""
      if (t == "line") v = " "
      if (v ~ /^[A-Za-z0-9_$"]/ && head ~ /[A-Za-z0-9_$"]$/) v = " " v
      if (v !~ /^[ A-Za-z0-9_$"]/) sub(/ $/, "", head)
      if (v == " " && head ~ /[.(,<]$/) v = ""
      head = head v
      if (length(head) > 600) head = substr(head, length(head) - 300)
    }
    function is_test(h,   chain, cls) {
      sub(/ $/, "", h)
      chain = "(\\.[A-Za-z]+(\\(\\))?)*\\(?$"; cls = "Test(\\.class|::class(\\.java)?)?"
      if (h ~ /(^|[^A-Za-z0-9_.$])(project\.)?(tasks\.)?test$/) return 1
      if (h ~ ("(^|[^A-Za-z0-9_$])named(<Test>)?\\(\"test\"(," cls ")?\\)" chain)) return 1
      return h ~ ("(^|[^A-Za-z0-9_$])withType(<Test>(\\(\\))?|\\(" cls "\\))" chain)
    }
    function scope_of(h, outer,   start) {
      sub(/ $/, "", h)
      start = "(^|[^A-Za-z0-9_$.])(configure\\()?((project|rootProject)\\.)?"
      if (h ~ (start "subprojects(\\.(all|each|forEach|configureEach))?\\)?\\(?$")) return "sub"
      if (h ~ (start "allprojects(\\.(all|each|forEach|configureEach))?\\)?\\(?$")) return "all"
      if (h ~ (start "project\\(\"[^\"]*\"\\)\\)?(\\.[^ ]*)?$") && named != "") return "=" named
      # A computed set, or what follows the braces of its filter.
      if (h ~ /(subprojects|allprojects)\.[A-Za-z]+\(?$/ || h ~ /^(\)|\.[A-Za-z]+\(?)$/) return "none"
      if (h ~ (start "project\\([^ ]*\\)(\\.[^ ]*)?$") || h ~ /(^|[^A-Za-z0-9_$.])configure\([^ ]*\)$/) return "none"
      return outer
    }
    function emit(kind, p,   k, seg, i, out) {
      if (kind == "path") {
        # A class file is matched segment by segment, and only a whole segment `**` crosses folders.
        sub(/^\//, "", p); if (p ~ /\/$/) p = p "**"
        k = split(p, seg, "/"); out = ""
        for (i = 1; i <= k; i++) {
          if (seg[i] != "**") gsub(/\*\*+/, "*", seg[i])
          out = out (i > 1 ? "/" : "") seg[i]
        }
        p = out
      }
      if (p != "") print scope[top] "\t" kind "\t" p
    }
    function collect(i, kind,   depth, last) {
      depth = 0; last = type[i - 1]
      for (; i <= n; i++) {
        if (type[i] == "line") { if (depth == 0 && last !~ /^[,=(+[]$/) return; continue }
        if (type[i] ~ /^[;{}]$/) return
        if (type[i] ~ /^[([]$/) depth++
        if (type[i] ~ /^[])]$/ && --depth <= 0) return
        # A part of a sum is no literal pattern.
        if (type[i] == "string" && last != "+" && type[i + 1] != "+") emit(kind, val[i])
        last = type[i]
      }
    }
    {
      line = $0 "\n"; len = length(line)
      for (c = 1; c <= len; c++) {
        ch = substr(line, c, 1); three = substr(line, c, 3); two = substr(three, 1, 2)
        if (comment) { if (two == "*/") { comment = 0; c++ } continue }
        if (quote != "") {
          if (ch == "\\") { str = str substr(line, c + 1, 1); c++; continue }
          if (substr(line, c, length(quote)) == quote) { c += length(quote) - 1; string_end(); continue }
          if (ch == "\n" && length(quote) == 1) { string_end(); add("line", ""); continue }
          if (ch == "$" && quote ~ /"/) dynamic = 1
          str = str ch; continue
        }
        if (two == "//") { add("line", ""); break }
        if (two == "/*") { comment = 1; c++; continue }
        if (three == "\"\"\"" || three == "\047\047\047") { quote = three; str = ""; dynamic = 0; c += 2; continue }
        if (ch == "\"" || ch == "\047") { quote = ch; str = ""; dynamic = 0; continue }
        if (ch == "\n") { add("line", ""); continue }
        if (ch ~ /[[:space:]]/) continue
        if (ch ~ /[A-Za-z0-9_$]/) {
          match(substr(line, c), /^[A-Za-z0-9_$]+/)
          add("word", substr(line, c, RLENGTH)); c += RLENGTH - 1; continue
        }
        add(ch, ch)
      }
    }
    END {
      scope[0] = "own"
      for (i = 1; i <= n; i++) {
        t = type[i]; v = val[i]
        if (t == "word" && v == "project" && type[i + 1] == "(") named = (type[i + 2] == "string") ? val[i + 2] : ""
        if (t == "{") {
          top++; test[top] = test[top - 1] || is_test(head); scope[top] = scope_of(head, scope[top - 1])
          sets[top] = sets[top - 1] || head ~ /(^|[^A-Za-z0-9_$])sourceSets([^A-Za-z0-9_$]|$)/
          head = ""; continue
        }
        if (t == "}") { if (top > 0) top--; head = ""; continue }
        if (t == ";") { head = ""; continue }
        if (t == "word" && test[top] && !sets[top] && scope[top] != "none") {
          nx = type[i + 1]
          if ((v == "exclude" || v == "excludeTestsMatching") && (nx == "(" || nx == "string"))
            collect(i + 1, v == "exclude" ? "path" : "name")
          if (v == "excludes" && nx == "=") collect(i + 2, "path")
          if (v == "excludes" && nx == "+" && type[i + 2] == "=") collect(i + 3, "path")
        }
        header(t, v)
      }
    }' "$1"
}

t6_in_scope() { # $1 projects, as t6_gradle_excludes prints them, $2 path prefix of the build file, $3 of the build, $4 of the test's project
  local path="${1#=}" base="$2"
  case "$1" in
    own) [[ "$4" == "$2" ]] ;;
    sub) [[ "$4" == "$2"* && "$4" != "$2" ]] ;;
    all) [[ "$4" == "$2"* ]] ;;
    *) [[ "$path" == :* ]] && { base="$3"; path="${path#:}"; }
       path="$(tr ':' '/' <<< "$path")"
       [[ "$4" == "$base${path:+$path/}" ]] ;;
  esac
}

t6_excluded() { # $1 path prefix of a Gradle build → the tracked files of T6_GLOBS that its `test` task excludes, one a line
  local p="$1" bf bd projects kind pat re f name files
  files="$(t6_files jvm "${T6_GLOBS[@]}")"
  [[ -n "$files" ]] || return 0
  while IFS= read -r bf; do
    [[ "$bf" == "$p"* && -f "$bf" ]] || continue
    [[ "$(< "$bf")" == *exclude* ]] || continue
    bd=""; [[ "$bf" == */* ]] && bd="${bf%/*}/"
    while IFS=$'\t' read -r projects kind pat; do
      if [[ "$kind" == path ]]; then re="$(glob_to_ere "/$pat")"
      else re="$(sed -e 's/[][\.^$+?(){}|]/\\&/g' -e 's/\*/.*/g' <<< "$pat")"; fi
      while IFS= read -r f; do
        t6_in_scope "$projects" "$bd" "$p" "${f%%src/test/java/*}" || continue
        name="${f#*src/test/java/}"; name="${name%.java}"
        if [[ "$kind" == path ]]; then [[ "/$name.class" =~ $re ]] && printf '%s\n' "$f"; continue; fi
        # Gradle compares a pattern that starts with an uppercase letter with the simple class name. A
        # pattern that ends in `.*` also fits each method of the class.
        name="${name//\//.}"; [[ "$pat" == [[:upper:]]* ]] && name="${name##*.}"
        [[ "$name" =~ ^($re)$ || ( "$pat" == *'.*' && "$name.x" =~ ^($re)$ ) ]] && printf '%s\n' "$f"
      done <<< "$files"
    done < <(t6_gradle_excludes "$bf")
  done <<< "$(grep -E '(^|/)build\.gradle(\.kts)?$' <<< "$TRACKED")" | LC_ALL=C sort -u
}

t6_js_bare() { # → the tracked JS test files that no proposed entry matches
  # The nearest package.json that names a runner says what a test file is, whether or not detect.sh
  # lists it: it lists no subdirectory once the root package.json has scripts or workspaces.
  local i d r f own files named_counts=1 n=0
  # For each package: does its default pattern match a file, do its NAMED files always count, and how
  # many files count only when that pattern matches none.
  local -a proposed=() either=() vitest_only=() dirs=() runners=() hit=() named=() outside=()
  if [[ -n "$T6_RUNNERS" && "$T6_RUNNERS" != *" "* ]]; then
    t6_js_globs "$T6_RUNNERS" ""; proposed=("${T6_GLOBS[@]}")
  elif [[ -z "$T6_RUNNERS" ]]; then
    for ((i = 0; i < T6_N; i++)); do
      [[ "${T6_KINDS[$i]}" == js ]] || continue
      r="$(t6_runners "${T6_DIRS[$i]}/package.json")"
      [[ -n "$r" && "$r" != *" "* ]] || continue
      t6_js_globs "$r" "${T6_DIRS[$i]}/"; proposed+=("${T6_GLOBS[@]}")
    done
  fi
  # The jest globs hold the vitest ones, so they stand for "either" where the runner is not decided.
  t6_js_globs jest ""; either=("${T6_GLOBS[@]}")
  t6_js_globs vitest ""; vitest_only=("${T6_GLOBS[@]}")
  files="$(grep -E "$T6_JS_FILES" <<< "$TRACKED" | grep -E "\.(test|spec)\.|$T6_JS_NAMED|$T6_JS_LOOSE")"
  [[ -n "$files" ]] || { printf 0; return 0; }

  # A root with one runner keeps its value beside a second suite such as Nest's app.e2e-spec.ts, in
  # the root and in the packages below it that detect.sh does not list.
  [[ -n "$T6_RUNNERS" && "$T6_RUNNERS" != *" "* ]] && named_counts=0
  # The root's files count unless it names no runner and a listed frontend is judged instead.
  if [[ -n "$SCRIPTS" ]] && [[ -n "$T6_RUNNERS" || "$T6_JS_N" -eq 0 ]]; then
    dirs+=(""); runners+=("${T6_RUNNERS:-undecided}"); named+=("$named_counts")
  fi
  # A listed frontend with no runner takes the root's one, or is undecided when the root has none.
  for ((i = 0; i < T6_N; i++)); do
    [[ "${T6_KINDS[$i]}" == js ]] || continue
    r="$(t6_runners "${T6_DIRS[$i]}/package.json")"
    dirs+=("${T6_DIRS[$i]}/"); runners+=("${r:-${T6_RUNNERS:-undecided}}"); named+=(1)
  done
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    r="$(t6_runners "$f")"
    [[ -n "$r" ]] && { dirs+=("${f%package.json}"); runners+=("$r"); named+=("$named_counts"); }
  done <<< "$(grep -E '/package\.json$' <<< "$TRACKED" | grep -vE "$T6_FIXTURE_DIRS")"
  for ((i = 0; i < ${#dirs[@]}; i++)); do hit+=(0); outside+=(0); done

  while IFS= read -r f; do
    own=-1; d=""
    for ((i = 0; i < ${#dirs[@]}; i++)); do
      [[ "$f" == "${dirs[$i]}"* ]] && [[ "$own" -lt 0 || "${#dirs[$i]}" -gt "${#d}" ]] && { own="$i"; d="${dirs[$i]}"; }
    done
    [[ "$own" -ge 0 ]] || continue
    if [[ "${runners[$own]}" == vitest ]]; then t6_match "$f" "${vitest_only[@]}"; else t6_match "$f" "${either[@]}"; fi && {
      hit[own]=1
      t6_match "$f" ${proposed[@]+"${proposed[@]}"} || n=$((n + 1))
      continue
    }
    t6_match "$f" ${proposed[@]+"${proposed[@]}"} && continue
    [[ "$f" =~ $T6_FIXTURE_DIRS ]] && continue
    if [[ "$f" =~ $T6_JS_NAMED ]]; then
      if [[ "${named[$own]}" -eq 1 ]]; then n=$((n + 1)); else outside[own]=$((outside[own] + 1)); fi
    elif [[ ! "$f" =~ $T6_JS_SUPPORT ]]; then outside[own]=$((outside[own] + 1)); fi
  done <<< "$files"
  for ((i = 0; i < ${#dirs[@]}; i++)); do
    [[ "${hit[$i]}" -eq 1 ]] || n=$((n + outside[i]))
  done
  printf '%s' "$n"
}

T6_BENEFIT="With it, each run applies the build's tagged test files onto the record commit's tree and proves every named test fails there; a test that passes without the change does not test it. The plan then names each tagged test as"

t6_js() { # $1 finding id, $2 runner, then for a subdirectory: $3 dir, $4 package manager, $5 its stacks `run`
  local id="$1" r="$2" dir="${3:-}" t6_pm="${4:-}" run="${5:-}" p="" pj scripts="$SCRIPTS" t6_who="The root package.json"
  local t6_fmt t6_flags t6_test t6_script="" t6_body="" t6_cmd t6_how t6_why t6_sep="" t6_sub="" t6_n t6_val t6_ev t6_benefit
  local f name sbody w has_r has_c q
  [[ -n "$dir" ]] && p="$dir/"
  pj="${p}package.json"
  if [[ "$r" == vitest ]]; then
    t6_fmt=vitest-json; t6_flags="--reporter=json --outputFile={report} --bail=0 {files}"; t6_sub=" run"
  else
    t6_fmt=jest-json; t6_flags="--json --outputFile={report} --runTestsByPath --bail=0 {files}"
  fi
  # The command: the test command when the script it calls IS the runner, else the runner through
  # the package manager — detect.sh's precedence, npm (npx) without a lockfile. At the root the test
  # command is the configured one; a subdirectory's own scripts.test is read instead, because the
  # configured one usually joins several commands.
  if [[ -z "$dir" ]]; then
    t6_test="$(jq -r --arg r "$REPO_ID" '.commands[$r].test // "" | strings' "$CONFIG" 2>/dev/null)"
    # Appended flags would reach the last command only, which need not be the runner.
    case "$t6_test" in
      *'&&'*|*'|'*|*';'*) t6_why="commands.$REPO_ID.test (\"$t6_test\") joins several commands, so it is not extended" ;;
      "") t6_why="commands.$REPO_ID.test is not set" ;;
      *) t6_script="$(t6_script_of "$t6_test")"
         if [[ -z "$t6_script" ]]; then t6_why="commands.$REPO_ID.test (\"$t6_test\") calls no root package.json script"
         else
           t6_body="$(jq -r --arg s "$t6_script" '.[$s]' <<< "$SCRIPTS")"
           t6_why="commands.$REPO_ID.test (\"$t6_test\") calls scripts.$t6_script = \"$t6_body\", which is not one plain run of $r"
         fi ;;
    esac
    t6_how="The proposed command extends commands.$REPO_ID.test (\"$t6_test\"), whose scripts.$t6_script = \"$t6_body\" is one run of $r."
    if [[ -f yarn.lock ]]; then t6_pm=yarn; t6_cmd="yarn $r"
    elif [[ -f pnpm-lock.yaml ]]; then t6_pm=pnpm; t6_cmd="pnpm exec $r"
    else t6_pm=npm; t6_cmd="npx $r"; fi
  else
    t6_who="$pj"
    scripts="$(jq -c '.scripts // {}' "$pj" 2>/dev/null)"
    t6_body="$(jq -r '.test // "" | strings' <<< "$scripts" 2>/dev/null)"
    t6_test="$run test"
    if [[ -n "$t6_body" ]]; then t6_script="test"; t6_why="its scripts.test = \"$t6_body\" is not one plain run of $r"
    else t6_why="it has no scripts.test"; fi
    t6_how="The proposed command extends its scripts.test = \"$t6_body\", which is one run of $r."
    q="${run#npm --prefix }"; q="${q% run}"
    case "$t6_pm" in
      yarn) t6_cmd="$run $r" ;;
      pnpm) t6_cmd="$run exec $r" ;;
      # npx --prefix starts the runner in the repo root, where it does not read the subdirectory's config
      *) t6_cmd="cd $q && npx $r" ;;
    esac
  fi
  if [[ -n "$t6_body" ]] && t6_body_is_runner "$t6_body" "$r"; then
    if [[ "$t6_test" == npm\ * ]] && [[ " $t6_test " != *" -- "* ]]; then t6_sep="-- "; fi
    t6_cmd="$t6_test $t6_sep$t6_flags"
  else
    t6_cmd="$t6_cmd$t6_sub $t6_flags"
    t6_how="The proposed command calls $r through $t6_pm: $t6_why."
  fi
  t6_js_globs "$r" "$p"
  t6_n="$(t6_count js "${T6_GLOBS[@]}")"
  t6_val="$(printf '%s\n' "${T6_GLOBS[@]}" | jq -R . | jq -sc --arg f "$t6_fmt" --arg c "$t6_cmd" \
    '{when: ., format: $f, command: $c}')"
  # A runner config can move the test files away from the default pattern; it is named, not read.
  local -a cfgs=() suites=() toks=()
  if [[ "$r" == jest ]]; then
    for f in "$p"jest.config.*; do [[ -f "$f" ]] && cfgs+=("$f"); done
    jq -e 'has("jest")' "$pj" >/dev/null 2>&1 && cfgs+=("the \"jest\" key in $pj")
  else
    for f in "$p"vitest.config.* "$p"vitest.workspace.*; do [[ -f "$f" ]] && cfgs+=("$f"); done
    for f in "$p"vite.config.*; do
      [[ -f "$f" ]] && grep -qE '(^|[^A-Za-z0-9_$.])test[[:space:]]*:' "$f" && cfgs+=("$f (a test: block)")
    done
  fi
  # A second suite — another script running the same runner with its own config — keeps its own
  # test files, which the single proposed entry does not reach.
  while IFS=$'\t' read -r name sbody; do
    [[ -n "$name" && "$name" != "$t6_script" ]] || continue
    toks=()
    read -ra toks <<< "$sbody"
    has_r=0; has_c=0
    for w in ${toks[@]+"${toks[@]}"}; do
      [[ "$w" == "$r" ]] && has_r=1
      case "$w" in --config|--config=*|-c) has_c=1 ;; esac
    done
    [[ "$has_r" -eq 1 && "$has_c" -eq 1 ]] && suites+=("scripts.$name (\"$sbody\")")
  done < <(jq -r 'to_entries[] | select(.value | type == "string") | [.key, .value] | @tsv' <<< "$scripts" 2>/dev/null)
  t6_ev="$T6_OFF $t6_who depends on $r, $(t6_lock_version "$r" "$p"). $t6_how The when globs ($r's default test-file pattern${p:+ under $p}) match $t6_n tracked file(s)."
  if [[ "${#cfgs[@]}" -gt 0 ]]; then
    t6_ev="$t6_ev Runner config: $(join_c "${cfgs[@]}") — the globs assume $r's default test-file pattern, so check them against it."
  fi
  if [[ "${#suites[@]}" -gt 0 ]]; then
    t6_ev="$t6_ev Not covered by the proposed entry: $(join_c "${suites[@]}") — each runs $r with its own config, so its test files may sit outside the default pattern."
  fi
  t6_benefit="$T6_BENEFIT file::case.$T6_SHORT"
  if [[ "$t6_n" -gt 0 ]]; then
    add_finding "$id" "$T6_KEY" "$t6_ev" "Add this entry to $T6_KEY: $t6_val. $t6_benefit" "$([[ -n "$T6_SHORT" ]] || printf '%s' "$t6_val")"
  else
    add_finding "$id" "$T6_KEY" "$t6_ev" \
      "Add a $t6_fmt entry to $T6_KEY with the command \"$t6_cmd\" — its when globs have to come from you: $r's default test-file pattern matches no tracked file, and an entry whose globs match no test file leaves every tagged test file red. $t6_benefit"
  fi
}

t6_jvm() { # $1 finding id, $2 dir, $3 maven | gradle, $4 its stacks `run`
  local id="$1" p="" t6_tool=Maven t6_where="at the root" t6_n t6_all t6_cmd t6_val t6_ev t6_benefit t6_out="" t6_out_n=0 t6_names=""
  [[ "$2" == . ]] || { p="$2/"; t6_where="in $p"; }
  # Without clean or cleanTest, what the head left in the build directory can answer for the record
  # commit's tree. The --tests options that {classes} writes must follow the test task.
  if [[ "$3" == maven ]]; then
    t6_cmd="$4 clean test -Dtest={classes} -Dmaven.test.failure.ignore=true -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false"
  else
    t6_tool=Gradle; t6_cmd="$4 cleanTest test {classes} --continue"
  fi
  t6_jvm_globs "$p"
  t6_n="$(t6_count jvm "${T6_GLOBS[@]}")"
  t6_all="$(t6_count jvm "$p*")"
  if [[ "$t6_all" -eq 0 ]]; then
    add_noteval "$id" "$T6_KEY" \
      "the $t6_tool build $t6_where has no tracked test file — no testRunners entry is proposed for it"
    return 0
  elif [[ "$t6_n" -eq 0 ]]; then
    add_noteval "$id" "$T6_KEY" \
      "the $t6_tool build $t6_where has $t6_all tracked test file(s) and no .java file under src/test/java/ — junit-xml takes .java files only and the test task runs src/test/ only, so .kt tests, .groovy tests and the tests of another source set stay on an exit runner that you write, and no testRunners entry is proposed for it"
    return 0
  fi
  # Maven's -Dtest overrides the excludes of the pom, so its runner runs each class.
  [[ "$3" == gradle ]] && t6_out="$(t6_excluded "$p")"
  if [[ -n "$t6_out" ]]; then
    t6_out_n="$(grep -c . <<< "$t6_out")"
    t6_names="$(awk 'NR <= 5 { printf "%s%s", (NR > 1 ? ", " : ""), $0 } END { if (NR > 5) printf " and %d more", NR - 5 }' <<< "$t6_out")"
    t6_n=$((t6_n - t6_out_n))
    if [[ "$t6_n" -eq 0 ]]; then
      add_noteval "$id" "$T6_KEY" \
        "the $t6_tool build $t6_where excludes each of its $t6_out_n .java file(s) under src/test/java/ from its \`test\` task by a class pattern ($t6_names) — the runner that onboard drafts cannot run them, so no testRunners entry is proposed for it"
      return 0
    fi
  fi
  t6_val="$(printf '%s\n' "${T6_GLOBS[@]}" | jq -R . | jq -sc --arg c "$t6_cmd" \
    '{when: ., format: "junit-xml", timeoutSeconds: 900, command: $c}')"
  t6_ev="$T6_OFF There is a $t6_tool build $t6_where. The when globs match $t6_n tracked .java file(s) of its $t6_all test file(s)."
  if [[ -n "$t6_out" ]]; then
    t6_ev="$t6_ev That count leaves out $t6_out_n more that the build excludes from its \`test\` task by a class pattern: $t6_names. The runner cannot run them, so a criterion tagged on one is red."
  fi
  t6_benefit="$T6_BENEFIT file::method.$T6_SHORT"
  add_finding "$id" "$T6_KEY" "$t6_ev" "Add this entry to $T6_KEY: $t6_val. $t6_benefit" "$([[ -n "$T6_SHORT" ]] || printf '%s' "$t6_val")"
}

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

if [[ -n "$REPO_ID" ]] && ! jq -e --arg r "$REPO_ID" '[.commands[$r].testRunners[]? | objects] | length > 0' "$CONFIG" >/dev/null 2>&1; then
  T6_ID="T6.testRunners.$REPO_ID"; T6_KEY="commands.$REPO_ID.testRunners"
  T6_OFF="$T6_KEY has no entry, so /dev-pipeline:run reports the fails-without-the-change check not-applicable on every run."
  T6_RUNNERS=""
  [[ -n "$SCRIPTS" ]] && T6_RUNNERS="$(t6_runners "$MANIFEST")"

  T6_N=0; T6_JS_N=0
  T6_KINDS=(); T6_DIRS=(); T6_TOOLS=(); T6_RUNS=()
  if [[ "$TRACKED_OK" -eq 1 && -z "$UNREAD" ]]; then
    # One field a line, because @tsv would double the backslashes of an escaped `run`.
    while IFS= read -r t6_kind && IFS= read -r t6_dir && IFS= read -r t6_tool && IFS= read -r t6_run; do
      T6_KINDS+=("$t6_kind"); T6_DIRS+=("$t6_dir"); T6_TOOLS+=("$t6_tool"); T6_RUNS+=("$t6_run"); T6_N=$((T6_N + 1))
      [[ "$t6_kind" == js ]] && T6_JS_N=$((T6_JS_N + 1))
    done < <(jq -r '.stacks[] | .kind, .dir, .buildTool, .run' <<< "$DETECTED")
  fi

  T6_BARE=0; T6_SHORT=""
  if [[ "$TRACKED_OK" -eq 1 && -z "$UNREAD" ]]; then
    T6_BARE="$(t6_js_bare)"
    for ((i = 0; i < T6_N; i++)); do
      [[ "${T6_KINDS[$i]}" == jvm ]] || continue
      t6_p=""; [[ "${T6_DIRS[$i]}" == . ]] || t6_p="${T6_DIRS[$i]}/"
      t6_jvm_globs "$t6_p"
      T6_BARE=$((T6_BARE + $(t6_count jvm "$t6_p*") - $(t6_count jvm "${T6_GLOBS[@]}")))
    done
    if [[ "$T6_BARE" -gt 0 ]]; then
      T6_SHORT=" Onboard drafts no entry here: $T6_BARE tracked test file(s) of this repo match no proposed entry, and with any entry set, a tagged one of them is red on every run until an entry matches it or the record marks its criterion unchecked."
    fi
  fi

  if [[ -z "$SCRIPTS" ]]; then
    [[ "$T6_N" -gt 0 ]] || add_noteval "$T6_ID" "$T6_KEY" \
      "no readable root package.json — there is no vitest or jest dependency to read, so no testRunners entry is proposed"
  elif [[ -z "$T6_RUNNERS" ]]; then
    [[ "$T6_JS_N" -gt 0 ]] || add_noteval "$T6_ID" "$T6_KEY" \
      "the root package.json depends on neither vitest nor jest (dependencies, devDependencies; workspace packages are not read) — no testRunners entry is proposed for it"
  elif [[ "$T6_RUNNERS" == *" "* ]]; then
    add_noteval "$T6_ID" "$T6_KEY" \
      "the root package.json depends on both vitest and jest — which one runs a tagged test file cannot be told from the manifest, so no testRunners entry is proposed for it"
  elif [[ "$TRACKED_OK" -ne 1 ]]; then
    add_noteval "$T6_ID" "$T6_KEY" \
      "not a git work tree — tracked files cannot be counted against the proposed when globs, so no testRunners entry is proposed"
  else
    t6_js "$T6_ID" "$T6_RUNNERS"
  fi
  if [[ -n "$UNREAD" ]]; then
    add_noteval "$T6_ID.stacks" "$T6_KEY" \
      "the Maven and Gradle builds and the subdirectory package.json files were not inspected, so no testRunners entry is proposed for them: $UNREAD"
  fi
  for ((i = 0; i < T6_N; i++)); do
    t6_dir="${T6_DIRS[$i]}"; t6_id="$T6_ID.${T6_KINDS[$i]}"
    [[ "$t6_dir" == . ]] || t6_id="$t6_id.$t6_dir"
    if [[ "${T6_KINDS[$i]}" == jvm ]]; then t6_jvm "$t6_id" "$t6_dir" "${T6_TOOLS[$i]}" "${T6_RUNS[$i]}"; continue; fi
    t6_r="$(t6_runners "$t6_dir/package.json")"
    if [[ -n "$T6_RUNNERS" ]]; then
      add_noteval "$t6_id" "$T6_KEY" \
        "the root package.json depends on ${T6_RUNNERS/ / and }, so only the root one is judged, not $t6_dir/package.json"
    elif [[ -z "$t6_r" ]]; then
      add_noteval "$t6_id" "$T6_KEY" \
        "$t6_dir/package.json depends on neither vitest nor jest (dependencies, devDependencies) — no testRunners entry is proposed for it"
    elif [[ "$t6_r" == *" "* ]]; then
      add_noteval "$t6_id" "$T6_KEY" \
        "$t6_dir/package.json depends on both vitest and jest — which one runs a tagged test file cannot be told from the manifest, so no testRunners entry is proposed for it"
    else
      t6_js "$t6_id" "$t6_r" "$t6_dir" "${T6_TOOLS[$i]}" "${T6_RUNS[$i]}"
    fi
  done
fi

# --- trigger 7: a JVM build that no configured check runs -----------------------------------
# A Maven or Gradle build that detect.sh finds and git tracks, and that no lint, typecheck, test or
# format of the entry the lane reads calls: the checks of a JVM-plus-frontend repo can all be frontend
# commands and go green without compiling or testing the backend. A check that runs make or a script
# may reach the build, so it is reported, never flagged.
# shellcheck disable=SC2016  # a jq program
T7_CHECKS='(.commands[$r] // {}) as $c | [("lint","typecheck","test","format") | $c[.] | strings]'
# Each call is judged alone, with the folder that a `cd` before it left the shell in.
t7_covered() { # $1 dir → 0 when a check calls Maven or Gradle and, below the root, that call runs in the dir or holds it as a whole path
  local q; printf -v q '%q' "$1"
  jq -e --arg r "$REPO_ID" --arg d "$1" --arg q "$q" '
    def lit: gsub("(?<c>[\\]\\[\\\\.^$|?*+(){}])"; "\\" + .c);
    def enter($to): ($to | gsub("[\"\u0027\\\\]"; "")) as $to
      | if $to | startswith("/") then $to
        else reduce ((. + "/" + $to) | split("/")[]) as $s ([];
          if $s == "" or $s == "." then . elif $s == ".." and length > 0 and .[-1] != ".." then .[:-1] else . + [$s] end)
          | join("/") end;
    def calls: reduce (scan("\"(?:\\\\.|[^\"\\\\])*\"|\u0027[^\u0027]*\u0027|\\\\.|[;&|()\n]|[^\"\u0027\\\\;&|()\n]+"), ";") as $t
      ({cwd: "", up: [], text: "", out: []};
        if $t | test("^[;&|()\n]$") then
          ((.text | capture("^\\s*(cd|pushd)\\s+(--\\s+)?(?<to>.*?)\\s*$")) // null) as $cd
          | if $cd then .cwd |= enter($cd.to)
            elif .text | test("^\\s*popd\\s*$") then .cwd = ""
            else .out += [{cwd, text}] end
          | .text = ""
          | if $t == "(" then .up += [.cwd]
            elif $t == ")" and (.up | length) > 0 then .cwd = .up[-1] | .up |= .[:-1]
            else . end
        else .text += $t end)
      | .out[] | select(.text | test("(^|[\\s/])(mvnw?|gradlew?)([\\s\"\u0027]|$)"));
    def names($dir): test("(^|[\\s\"\u0027=(;&|])(\\./)*(" + $dir + ")([/\\s\"\u0027);&|]|$)");
    '"$T7_CHECKS"' | any(.[] | calls;
      $d == "." or .cwd == $d or (.cwd | startswith($d + "/"))
      or (if .cwd == "" then .text | names(($d | lit) + "|" + ($q | lit))
          else .cwd as $in | ($d | startswith($in + "/")) and (.text | names($d[($in | length) + 1:] | lit)) end))' \
    "$CONFIG" >/dev/null 2>&1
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
  [[ -z "$T7_BARE" ]] || T7_NOTE=" No wrapper was found beside the build or at the repo root for $T7_BARE, so no command and no test runner was drafted there."
  if [[ -n "$T7_LIST" ]]; then
    if jq -e --arg r "$REPO_ID" "$T7_CHECKS"' | any(test("(^|[\\s;&|])(make|bash|sh)(\\s|$)|\\.sh(\\s|$)"))' "$CONFIG" >/dev/null 2>&1; then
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
