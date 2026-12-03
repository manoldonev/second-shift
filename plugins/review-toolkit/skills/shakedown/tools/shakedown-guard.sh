#!/usr/bin/env bash
# shellcheck disable=SC2016  # the jq and awk programs hold a literal $
# shakedown-guard.sh — the hook of the shakedown skill, registered in the skill's own frontmatter.
#
# Until the operator answers yes to the Start? dialog, it blocks every tool call that changes something or runs code.
# With or without a yes, it blocks a command, a script file or a browser script that wipes data.
#
# Usage: shakedown-guard.sh [new-run]   < hook input JSON on stdin
#   new-run: the frontmatter's `once` hook. It drops a yes that an earlier run of the same session left behind.
# PreToolUse: no output lets the call through; a permissionDecision of deny or ask comes as JSON.
# PostToolUse on AskUserQuestion records the answer. UserPromptExpansion of a new shakedown drops it.
# Exit 0, or 1 on input it cannot read: the frontmatter sets `onFailure: block`, so that call is blocked.
#
# Not caught: a wipe inside the app's own code, in what a script loads, or in a script that the same command writes.
set -uo pipefail
export LC_ALL=C

IN="$(cat)"
j() { jq -r "$1" <<<"$IN"; }
jq -e 'type == "object" and (.session_id | type == "string" and test("^[A-Za-z0-9_-]+$"))' >/dev/null <<<"$IN" \
  || { echo "shakedown-guard: unreadable hook input" >&2; exit 1; }
# Outside the session's scratch folder, so that a file that Claude writes there is never read as a yes.
STATE="${TMPDIR:-/tmp}/second-shift-shakedown-$(j .session_id)"
forget() { rm -f "$STATE" || exit 1; }

case "$(j '.hook_event_name // ""')" in
  UserPromptExpansion)
    case "$(j '.command_name // ""')" in shakedown|*:shakedown) forget ;; esac
    exit 0 ;;
  PostToolUse)
    # The answer object is AskUserQuestionOutput in code.claude.com/docs/en/agent-sdk/typescript: `answers` maps the
    # question text to the answer, and `afkTimeoutMs` belongs to a dialog that closed by itself.
    got="$(j '
      [.tool_input.questions[]?.question] as $q
      | (.tool_response | if type == "object" then .answers else null end) as $a
      | if ($a | type) != "object" then (if $q | index("Start?") then "unreadable" else "none" end)
        elif any($a[]; tostring | test("^\\s*stop\\b"; "i")) then "stop"
        elif ($q | index("Start?")) == null then "none"
        elif $q != ["Start?"] or .tool_response.afkTimeoutMs != null then "stop"
        elif $a["Start?"] // "" | tostring | test("^\\s*(yes|skip\\s+[0-9]+((\\s*,\\s*|\\s+)(and\\s+)?[0-9]+)*)[.!]?\\s*$"; "i") then "yes"
        else "stop" end')" || exit 1
    case "$got" in stop) forget ;; yes|unreadable) printf '%s\n' "$got" > "$STATE" || exit 1 ;; none) ;; *) exit 1 ;; esac
    exit 0 ;;
  PreToolUse) ;;
  *) exit 1 ;;
esac

TOOL="$(j '.tool_name // ""')"
jq -e '(.tool_name // "") != "" and (.tool_input | type == "object")' >/dev/null <<<"$IN" || exit 1
[ "${1:-}" = new-run ] && forget
MODE=closed; [ -f "$STATE" ] && MODE="$(cat "$STATE")"
CW="$(j '.cwd // ""')"
SCR="$(j '.scratchpad_dir // ""')"
if [ -n "$SCR" ]; then SCR="$(cd "$SCR" 2>/dev/null && pwd -P)" || SCR=""; fi

RANK=0; WHY=""
raise() { if [ "$1" -gt "$RANK" ]; then RANK="$1"; WHY="$2"; fi; } # 1 asks the operator, 2 blocks
finish() {
  [ "$RANK" -gt 0 ] || exit 0
  jq -cn --argjson r "$RANK" --arg w "shakedown: $WHY" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:(if $r == 2 then "deny" else "ask" end),permissionDecisionReason:$w}}'
  exit
}
hold() { # a change: blocked before the yes; when the dialog's answer was unreadable, the operator decides on each call
  case "$MODE" in
    yes) ;;
    unreadable) raise 1 "the hook could not read the answer of the Start? dialog. Allow this one? $1" ;;
    *) raise 2 "$1 The operator has not approved the test plan. Reading stays free. Show the plan and ask Start? first. After the run, /clear turns this check off." ;;
  esac
}
unknown() { [ "$MODE" = yes ] || raise 1 "the test plan is not approved yet, and the hook does not know whether this only reads: $1"; }

in_scratch() { # in_scratch <path>: an absolute path whose nearest existing folder is in the session's scratch folder
  local d="$1"
  [ -n "$SCR" ] || return 1
  case "$d" in *..*|*\$*) return 1 ;; /*) ;; *) return 1 ;; esac
  [ ! -L "$d" ] || return 1
  while [ ! -d "${d:-/}" ]; do d="${d%/*}"; done
  d="$(cd "${d:-/}" && pwd -P)" || return 1
  case "$d/" in "$SCR"/*) return 0 ;; esac
  return 1
}

S='[[:space:]]'
O="($S+-[^[:space:]]+($S+[^-[:space:]][^[:space:]]*)?)*" # global options and their values, between a tool and its subcommand
N="[\"\`[:alnum:]_.]+"
WIPE="drop$S+(table|database|schema|collection|index|view|column|constraint)|alter$S+table|truncate$S+table"
WIPE="$WIPE|[\"'\`;]$S*truncate$S+[[:alpha:]_]|delete$S+from$S+[\"\`[:alpha:]_]|update$S+[^[:space:]]+$S+set$S+[^[:space:]=]+$S*="
WIPE="$WIPE|truncate$S+(only$S+)?$N($S*,$S*$N)*$S*(;|cascade|restart$S|continue$S|\$)"
WIPE="$WIPE|\\.remove\\($S*\\{$S*\\}|\\.update\\([^;]*multi[\"']?$S*:$S*true"
WIPE="$WIPE|(delete|update|remove|destroy)[_-]?(many|all)([^[:alnum:]]|\$)|bulk[_-]?write|sync[_-]?indexes|_by_query"
WIPE="$WIPE|(drop|flush)[_-]?(databases?|collections?|tables?|schema|index|indexes|db|all|all[_-]?tables)([^[:alnum:]]|\$)"
WIPE="$WIPE|\\.(drop|truncate)\\($S*\\)|truncate:$S*true|[^[:alnum:]]sync\\($S*\\{[^}]*(force|alter)|synchronize(\\(|:$S*true)"
WIPE="$WIPE|db:(seed|drop|reset|migrate|truncate|wipe|purge|setup|push|rollback)|migration:(run|revert)|schema:(drop|sync)"
WIPE="$WIPE|migrate[:.](latest|up|down|run|refresh|fresh|reset|rollback|undo|deploy)|run_?migrations|prisma$S+(migrate|db$S+(push|seed|execute))"
WIPE="$WIPE|(knex|manage\\.py|drizzle-kit)$O$S+(migrate|seed|flush|reset_db|push|drop)|alembic$O$S+(upgrade|downgrade)|(flyway|liquibase)$S"
WIPE="$WIPE|migrate-mongo$O$S+(up|down)|mongorestore|pg_restore|docker$O$S+volume$S+(rm|prune)|compose$O$S+down[^;|&]*$S(-v|--volumes)"
# A name of a script that resets, seeds or clears data.
NAMED='(^|[/:._-])(seed|seeds|seeder|reset|wipe|purge|truncate|teardown|migrate|migration|migrations|nuke)([/:._-]|$)'
Q="[\"'\`]"; P="[^\"'\`]"
TESTDIR="(__tests__|__mocks__|__fixtures__|tests?|specs?|e2e|fixtures?|seeds?|seeders?)"
TESTFILE="[._-](spec|test|fixture|seed)s?(\\.[cm]?[jt]sx?)?|(jest|vitest|tests?)[._-]?(setup|helpers?|utils?)(\\.[cm]?[jt]sx?)?|conftest|teardown(\\.[cm]?[jt]sx?)?"
TESTCODE="((from|import)$S*\\(?$S*|(require|import)$S*\\([^;\"'\`]*($Q$P*${Q}[^;\"'\`)]*)*)$Q(([^\"'\`@]$P*/)?$TESTDIR(/$P*)?|([^\"'\`@]$P*)?($TESTFILE))$Q"
TESTCODE="$TESTCODE|from$S+tests?(\\.[a-z_]+)*$S+import|import$S+conftest|(spec|rails|test)_helper"
TESTCODE="$TESTCODE|playwright$S+test([^[:alnum:]]|\$)|node$S+--test|(go|cargo)$S+test([^[:alnum:]]|\$)"

app_code() { # app_code <TESTCODE match>: true when only a folder above the checkout made its path match
  local path dir root base=""
  case "$1" in *$Q) ;; *) return 1 ;; esac
  path="${1%?}"; path="${path##*[\"\'\`]}"
  case "$path" in /*|./*|../*|file:///*) at "${path#file://}" ;; *) return 1 ;; esac
  dir="$F"; [ -d "$dir" ] || { base="/${F##*/}"; dir="${F%/*}"; }
  dir="$(cd -P "$dir" 2>/dev/null && pwd -P)" || return 1
  root="$dir"; while [ -n "$root" ] && [ ! -e "$root/.git" ]; do root="${root%/*}"; done
  [ -n "$root" ] || return 1
  ! grep -qiE -e "$TESTCODE" <<<"${1%"$path"?}.${dir#"$root"}$base'"
}
scan() { # scan <text> <what it is>
  local hit rc hits
  hit="$(grep -oiE -e "$WIPE" <<<"$1")"; rc=$?
  [ "$rc" -le 1 ] || exit 1
  [ "$rc" = 1 ] || raise 2 "$2 wipes data or changes many rows (\"${hit%%$'\n'*}\"). No approval permits this. Change one row at a time, by id, through the app."
  hits="$(grep -oiE -e "$TESTCODE" <<<"$1")"; rc=$?
  [ "$rc" -le 1 ] || exit 1
  [ "$rc" = 1 ] || while IFS= read -r hit; do
    app_code "$hit" || { raise 2 "$2 loads the repo's test code (\"$hit\"). No approval permits this. Use only the app's own code."; break; }
  done <<<"$hits"
}
named() { # named <script name or path> <what it is>
  if [[ "$(tr '[:upper:]' '[:lower:]' <<<"$1")" =~ $NAMED ]]; then
    raise 2 "$2 ($1) is named like one that resets, seeds or clears data. No approval permits this."
  fi
}
script() { # script <file>
  local text name="${1#"${1%/*/*}"/}" CW="${1%/*}" # an import in the script starts at its folder
  [ ! -e "$CW/.git" ] || name="${1##*/}"
  in_scratch "$1" || named "$name" "the script" # the file and its folder, not the checkout's folder or one above it
  [ "$(wc -c <"$1")" -le 2000000 ] || { raise 1 "the script $1 is too large for the hook to read. Run it?"; return; }
  text="$(tr '\000\n\r\t' '    ' <"$1")" || { raise 1 "the hook cannot read the script $1. Run it?"; return; }
  scan ";$text" "the script $1"
}
at() { case "$1" in /*) F="$1" ;; *) F="${CW:-/nonexistent}/$1" ;; esac; } # the path a command in CW opens, in F

is_in() { case " $1 " in *" $2 "*) return 0 ;; esac; return 1; }
DBSHELLS="mongosh mongo psql mysql mariadb sqlite3 redis-cli"
RUNNERS="node nodejs tsx ts-node vite-node nodemon deno python python2 python3 ruby perl php bash sh zsh dash ksh osascript npm npx pnpm pnpx yarn bun bunx $DBSHELLS"
CHANGERS=". source eval exec sudo go cargo make just java gradle mvn dotnet docker-compose podman kubectl kill pkill killall open ssh scp rsync launchctl systemctl brew dd nc crontab unzip rails rake bundle nest next vite"
TESTERS="^(.*(bin|node_modules/[^/]+)/)?(jest|vitest|mocha|ava|cypress|pytest|rspec|karma)(\\.[cm]?js)?\$"
READERS="cat head tail wc cut tr uniq grep egrep fgrep rg ls stat file du df ps lsof pgrep date echo printf true false : test [ [[ pwd cd basename dirname realpath readlink sleep which type diff cmp comm nl column jq md5 md5sum shasum sha256sum uname hostname id whoami set export unset local read shift wait exit return for done fi }"

# One line for each simple command of a shell text, its fields separated by \037: C, or P when a pipe follows, then the
# words without their quotes. \002 marks a word as a file read by `<`, \003 as a file written by `>`. H is the text of a
# heredoc. U is a part that the scanner cannot read. A substitution gives its own line, and `$()` in the outer word.
commands() {
  tr '\000-\010\013-\037' ' ' <<<"$1" | awk '
    function put(c) { cur[d] = cur[d] c; has[d] = 1 }
    function endw() { if (has[d]) { rec[d] = rec[d] "\037" mark[d] cur[d]; mark[d] = "" } cur[d] = ""; has[d] = 0 }
    function endc(k) { endw(); if (rec[d] != "") { gsub(/\n/, " ", rec[d]); print k rec[d] } rec[d] = ""; mark[d] = "" }
    function push(k) { d++; kind[d] = k; from[d] = i; cur[d] = rec[d] = mark[d] = ""; has[d] = dq[d] = par[d] = 0 }
    BEGIN { RS = "\034" }
    {
      s = $0; n = length(s); i = 1; d = 0; kind[0] = cur[0] = rec[0] = mark[0] = ""; has[0] = dq[0] = 0
      while (i <= n) {
        c = substr(s, i, 1); c2 = substr(s, i, 2)
        if (substr(s, i, 3) == "$((" && !(i in subshell)) { put("0"); push("a"); i += 3; continue }
        if (c2 == "$(") { put("$()"); push("s"); i += 2; continue }
        if (c == "`") { if (kind[d] == "b") { endc("C"); d-- } else { put("$()"); push("b") } i++; continue }
        if (kind[d] == "a") { # only its substitutions run; without a closing "))" it is a subshell in a substitution
          if (c == "(") par[d]++
          else if (c == ")" && par[d]) par[d]--
          else if (c2 == "))") { d--; i++ }
          else if (c == ")") { i = from[d]; subshell[i] = 1; d--; continue }
          i++; continue
        }
        if (dq[d]) {
          if (c == "\"") { dq[d] = 0; i++ }
          else if (c == "\\") { x = substr(s, i + 1, 1); if (x != "\n") put(index("\"\\$`", x) ? x : c x); i += 2 }
          else { put(c); i++ }
          continue
        }
        if (c == "\\") { x = substr(s, i + 1, 1); if (x != "\n") put(x); i += 2; continue }
        if (c2 == "$\047") {
          has[d] = 1
          for (i += 2; i <= n && (c = substr(s, i, 1)) != "\047"; i++) { if (c == "\\") c = substr(s, ++i, 1); put(c) }
          i++; continue
        }
        if (c == "\047") { k = index(substr(s, i + 1), "\047"); if (!k) { bad = 1; break } put(substr(s, i + 1, k - 1)); i += k + 1; continue }
        if (c == "\"") { dq[d] = 1; has[d] = 1; i++; continue }
        if (c == "#" && !has[d]) { while (i <= n && substr(s, i, 1) != "\n") i++; continue }
        if (c == " " || c == "\t") { endw(); i++; continue }
        if (c == "\n") {
          endc("C"); i++
          for (h = 1; h <= hn; h++) {
            body = ""; found = 0
            while (i <= n && !found) {
              k = index(substr(s, i), "\n"); if (!k) k = n - i + 2
              line = substr(s, i, k - 1); i += k
              if (hdash[h]) sub(/^\t+/, "", line)
              if (line == hend[h]) found = 1; else body = body line " "
            }
            print "H\037" body
            if (!hquoted[h] && body ~ /\$\(|`/) print "U"
          }
          hn = 0; continue
        }
        if (substr(s, i, 3) == "<<<") { endw(); i += 3; continue }
        if (c2 == "<<") {
          endw(); i += 2; hn++; hdash[hn] = hquoted[hn] = 0; hend[hn] = ""
          if (substr(s, i, 1) == "-") { hdash[hn] = 1; i++ }
          while (substr(s, i, 1) == " ") i++
          while (i <= n && (c = substr(s, i, 1)) !~ /[ \t\n;|&<>()]/) { if (c ~ /["\\\047]/) hquoted[hn] = 1; else hend[hn] = hend[hn] c; i++ }
          rec[d] = rec[d] "\037\002"; continue
        }
        if (c2 == "<(" || c2 == ">(") { put("$()"); push("s"); i += 2; continue }
        if (c == "<") { endw(); mark[d] = "\002"; i++; continue }
        if (c2 == "&>") { endw(); i++; continue }
        if (c == ">") {
          if (cur[d] ~ /^[0-9]+$/) { cur[d] = ""; has[d] = 0 }
          endw(); i++
          if (substr(s, i, 1) ~ /[>|]/) i++
          if (substr(s, i, 2) ~ /^&[0-9-]/) { i += 2; continue }
          if (substr(s, i, 1) == "&") i++
          mark[d] = "\003"; continue
        }
        if (c2 == "||" || c2 == "&&") { endc("C"); i += 2; continue }
        if (c == "|") { endc("P"); i++; continue }
        if (c == ";" || c == "&") { endc("C"); i++; continue }
        if (c == "(") { endc("C"); push("p"); i++; continue }
        if (c == ")") { endc("C"); if (kind[d] == "s" || kind[d] == "p") d--; i++; continue }
        put(c); i++
      }
      if (bad || d > 0 || dq[0]) print "U"
      while (d >= 0) { endc("C"); d-- }
    }'
}

all_scratch() { local w n=0; for w in "$@"; do case "$w" in -*) ;; *) in_scratch "$w" || return 1; n=1 ;; esac; done; [ "$n" = 1 ]; }
classify() { # classify <word>...: CLASS is reads, change or unknown
  local p="$1" args w last=""; shift; args=" $* "
  case "$p" in /bin/*|/usr/bin/*|/usr/sbin/*|/usr/local/bin/*|/opt/homebrew/bin/*) p="${p##*/}" ;; esac
  CLASS=unknown
  if is_in "$READERS" "$p"; then CLASS=reads; return; fi
  if [ "$#" = 1 ] && is_in "$RUNNERS" "$p"; then case "$1" in --version|-v|-V) CLASS=reads; return ;; esac; fi
  case "$p$args" in "python3 -m json.tool ") CLASS=reads; return ;; esac
  case "$p" in
    sed)  [[ "$args" =~ $S(-[a-zA-Z]*i|--in-place) ]] || CLASS=reads ;;
    awk)  case "$args" in *system*|*'>'*|*'|'*) ;; *) CLASS=reads ;; esac ;;
    find) [[ "$args" =~ $S-(delete|exec|ok|fprint|fls) ]] || CLASS=reads ;;
    sort) [[ "$args" =~ $S(-[a-zA-Z]*o|--output) ]] || CLASS=reads ;;
    command) case "${1:-}" in -v|-V) CLASS=reads ;; esac ;;
    time) [ "$#" = 0 ] || classify "$@" ;;
    xargs)
      while [ "$#" -gt 0 ]; do
        case "$1" in -n|-I|-P|-L|-d|-s) shift; [ "$#" = 0 ] || shift ;; -*) shift ;; *) break ;; esac
      done
      [ "$#" = 0 ] && CLASS=reads || classify "$@" ;;
    git) git_class "$@" ;;
    gh)  gh_class "$@" ;;
    curl) curl_class "$@" ;;
    docker) case "${1:-}" in ps|inspect|port|logs|images|version) CLASS=reads ;; *) CLASS=change ;; esac ;;
    mkdir|touch|rm|rmdir|mv|tee|ln) CLASS=change; all_scratch "$@" && CLASS=reads ;;
    cp) CLASS=change; for w in "$@"; do last="$w"; done; in_scratch "$last" && CLASS=reads ;;
    chmod) CLASS=change; [ "$#" -lt 2 ] || { shift; all_scratch "$@" && CLASS=reads; } ;;
    */*) CLASS=change ;;
    *)
      is_in "$CHANGERS" "$p" && CLASS=change
      for w in "$p" "$@"; do is_in "$RUNNERS" "${w##*/}" && CLASS=change; done ;;
  esac
}
git_class() {
  local sub args
  while [ "$#" -gt 0 ]; do
    case "$1" in -C|--git-dir|--work-tree) shift; [ "$#" = 0 ] || shift ;; --no-pager|-P|--no-optional-locks|--git-dir=*|--work-tree=*) shift ;; *) break ;; esac
  done
  sub="${1:-}"; [ "$#" = 0 ] || shift; args=" $* "; CLASS=change
  case "$sub" in
    -c|--config-env*|--exec-path*) CLASS=unknown ;;
    ''|--version|status|diff|log|show|rev-parse|cat-file|merge-base|ls-files|ls-tree|ls-remote|blame|grep|describe|rev-list|shortlog|name-rev|for-each-ref|show-ref|diff-tree|diff-index|check-ignore|var)
      case "$args" in *" --output"*|*" -O"*) ;; *) CLASS=reads ;; esac ;;
    hash-object) case "$args" in *" -w "*) ;; *) CLASS=reads ;; esac ;;
    fetch) [[ "$args" =~ $S\+?[[:alnum:]_./-]+:[[:alnum:]_.-] ]] || CLASS=reads ;; # `a:b` moves the local branch b
    branch) [[ "$args" =~ ^($S+(-a|-r|-v|-vv|--all|--remotes|--show-current|--list|--format=[^[:space:]]+|(--contains|--merged|--points-at)$S+[^-[:space:]][^[:space:]]*))*$S*$ ]] && CLASS=reads ;;
    config) case "$args" in *" --get"*|*" --list "*|*" -l "*|" get "*|" list "*) CLASS=reads ;; esac ;;
    remote) case "${1:-}" in ''|-v|show|get-url) CLASS=reads ;; esac ;;
    reflog) case "${1:-}" in expire|delete|drop|write) ;; *) CLASS=reads ;; esac ;;
    worktree|stash) case "${1:-}" in list|show) CLASS=reads ;; esac ;;
    tag) case "${1:-}" in ''|-l|--list) CLASS=reads ;; esac ;;
  esac
}
gh_class() {
  local method="" fields=""
  while [ "$#" -gt 0 ]; do case "$1" in -R|--repo) shift; [ "$#" = 0 ] || shift ;; *) break ;; esac; done
  CLASS=change
  case "${1:-}" in
    --version|status|search) CLASS=reads ;;
    api)
      case " $* " in *' graphql '*) case "$*" in *mutation*|*--input*|*=@*) ;; *) CLASS=reads ;; esac; return ;; esac
      while [ "$#" -gt 0 ]; do
        case "$1" in
          -X|--method) method="${2:-}" ;; -X*) method="${1#-X}" ;; --method=*) method="${1#*=}" ;;
          -f*|-F*|--field*|--raw-field*|--input*) fields=1 ;;
        esac
        shift
      done
      case "$method" in GET|get|HEAD) CLASS=reads ;; '') [ -n "$fields" ] || CLASS=reads ;; esac ;;
    auth) [ "$#" = 2 ] && [ "$2" = status ] && CLASS=reads ;;
    *) case "${2:-}" in view|list|diff|checks|status|watch) CLASS=reads ;; esac ;;
  esac
}
curl_class() { # reads only a request that has no body, an explicit GET or HEAD, and an output in the scratch folder
  local w opt val method="" body="" get="" out=""
  CLASS=change
  while [ "$#" -gt 0 ]; do
    w="$1"; shift
    case "$w" in
      --request=*) method="${w#*=}" ;; --request) method="${1:-}"; [ "$#" = 0 ] || shift ;;
      --data*|--json*|--form*|--upload-file*|--url-query*) body=1 ;;
      --get) get=1 ;;
      --output) sink "${1:-}" || out=1; [ "$#" = 0 ] || shift ;; --output=*) sink "${w#*=}" || out=1 ;;
      --config*|--remote-name*|--cookie-jar*|--dump-header*|--output-dir*) CLASS=unknown; return ;;
      --*) ;;
      -*)
        w="${w#-}"
        while [ -n "$w" ]; do
          opt="${w%"${w#?}"}"; w="${w#?}"
          case "$opt" in
            [XdFToHuAbcwDKmerxUEyYzCQtP])
              val="$w"; w=""; [ -n "$val" ] || { val="${1:-}"; [ "$#" = 0 ] || shift; }
              case "$opt" in X) method="$val" ;; d|F|T|Q) body=1 ;; o|D|c) sink "$val" || out=1 ;; K) CLASS=unknown; return ;; esac ;;
            G) get=1 ;;
            O) out=1 ;;
          esac
        done ;;
    esac
  done
  [ -z "$out" ] || return
  [ -z "$body" ] || [ -n "$get" ] || return
  case "$method" in ''|GET|HEAD|OPTIONS) CLASS=reads ;; esac
}
sink() { case "$1" in /dev/null|/dev/stdout|/dev/stderr|-) return 0 ;; esac; in_scratch "$1"; }

runs() { # runs <word>...: the script that a command runs, wherever the interpreter stands in it
  local first="$1" w
  if [[ "$first" == */* ]]; then
    at "$first"
    case "$F" in */node_modules/.bin/*) ! is_in "$RUNNERS" "${F##*/}" || F="" ;; esac # an installed interpreter, as with npx
    if [ -f "$F" ] && [ "$(head -c 2 "$F" | tr -d '\000')" = '#!' ]; then script "$F"; fi
  fi
  while [ "$#" -gt 0 ]; do
    w="${1##*/}"
    if [[ "$1" =~ $TESTERS ]]; then raise 2 "$1 runs the repo's tests, and they load the repo's test code. No approval permits this."; return; fi
    case "$w" in
      npm|pnpm|yarn|bun) package "$@"; return ;;
      make|just|rake) shift; for w in "$@"; do named "$w" "the target"; done; return ;;
      eval) shift; judge "$*"; return ;;
      bash|sh|zsh|dash|ksh)
        if [[ "${2:-}" =~ ^-[a-z]*c$ ]]; then judge "${3:-}"; else files "$@"; fi
        return ;;
    esac
    if { is_in "$RUNNERS" "$w" && [[ "$w" != *px && "$w" != bunx ]]; } || { [ "$1" = "$first" ] && { [ "$1" = . ] || [ "$1" = source ]; }; }; then
      files "$@"; return
    fi
    shift
  done
}
files() { # files <interpreter> <word>...: an option's file does not end the search, because the script can follow it
  local tool="${1##*/}" prev="" found="" w; shift
  while [ "$#" -gt 0 ]; do
    w="$1"
    if ! is_in "$DBSHELLS" "$tool" && { [[ "$w" =~ $TESTERS ]] || { [[ "$w" == */* ]] && is_in "$RUNNERS" "${w##*/}"; }; }; then runs "$@"; return; fi
    case "$w" in -e|-c|-p|-pe|--eval*|--print*|-|json.tool|--version|-v|-V) found=1 ;; esac
    case "$w" in --*=*) at "${w#*=}" ;; *) at "$w" ;; esac
    if [ -f "$F" ]; then
      script "$F"; found=1
      case "$prev$w" in -*) ;; *) is_in "$DBSHELLS" "$tool" || return ;; esac
    fi
    prev="$w"; shift
  done
  [ -n "$found$STDIN" ] || is_in "$DBSHELLS" "$tool" || raise 1 "the hook cannot find the script that this command runs. Run it? Write its full path to avoid the question."
}
package() { # package <npm|pnpm|yarn|bun> <word>...: the entry in package.json
  local tool="${1##*/}" dir="$CW" name="" run="" lost="" text was="$CW"; shift
  while [ "$#" -gt 0 ]; do
    case "$tool$run $1" in "yarn workspace") set -- --workspace "${@:2}" ;; "yarn workspaces") set -- --workspaces "${@:2}" ;; esac
    case "$1" in
      -C|--prefix|--cwd|--dir) at "${2:-}"; dir="$F"; [ "$#" = 1 ] || shift ;;
      --prefix=*|--cwd=*|--dir=*) at "${1#*=}"; dir="$F" ;;
      -w|--workspace|--filter|-F|--include|--exclude|--from|-j|--jobs) lost=1; [ "$#" = 1 ] || shift ;;
      --workspace*|--filter=*|-r|--recursive|-ws|foreach) lost=1 ;;
      -*) ;;
      run|run-script) run=1 ;;
      *) name="$1"; shift; break ;;
    esac
    shift
  done
  [ -n "$name" ] || return
  case " $* " in *" --workspace"*|*" -w "*) lost=1 ;; esac
  if [ -z "$run" ]; then
    case "$name" in
      t|tst) name="test" ;;
      exec|x|dlx) [ "$#" = 0 ] || runs "$@"; return ;;
      test|start|stop|restart) ;;
      *) [ "$tool" != npm ] || return ;;
    esac
    at "$name"; if [ "$tool" = bun ] && [ -f "$F" ]; then script "$F"; return; fi
  fi
  named "$name" "the package script"
  while [ -n "$dir" ] && [ ! -f "$dir/package.json" ]; do case "$dir" in */*) dir="${dir%/*}" ;; *) dir="" ;; esac; done
  text=""
  [ -n "$lost" ] || [ -z "$dir" ] || text="$(jq -r --arg n "$name" --arg a "$*" \
    '.scripts // {} | if .[$n] then [.["pre" + $n], .[$n] + " " + $a, .["post" + $n]] | map(strings) | join("\n") else "" end' "$dir/package.json")" || text=""
  if [ -n "$text" ]; then CW="$dir"; judge "$text"; CW="$was"
  else
    if [ -n "$run$lost" ] || [ "$tool" = npm ]; then raise 1 "the hook cannot find the package script \"$name\". Run it?"; fi
    [ -n "$run" ] || runs "$name" "$@"
  fi
}

DEPTH=0
judge() { # judge <shell text>
  local out line kind w busy="" STDIN text; local -a W A INS OUTS
  DEPTH=$((DEPTH + 1)); [ "$DEPTH" -le 8 ] || { raise 1 "the command runs too many scripts inside each other for the hook to read. Run it?"; return; }
  out="$(commands "$1")" || exit 1
  local pass
  for pass in 1 2; do
    while IFS= read -r line; do
      IFS=$'\037' read -r -a W <<<"$line"; kind="${W[0]:-}"; A=(); INS=(); OUTS=(); STDIN=""
      case "$kind" in
        '') continue ;;
        U) [ "$pass" = 1 ] || { scan "$1" "the command"; raise 1 "the hook cannot read this whole command. Run it?"; }; continue ;;
        H) [ "$pass" = 1 ] || [ -z "$busy" ] || scan "\"${W[1]:-}" "the command"; continue ;;
      esac
      for w in "${W[@]:1}"; do
        case "$w" in
          $'\002'*) STDIN=1; INS+=("${w#?}") ;;
          $'\003'*) OUTS+=("${w#?}") ;;
          do|then|else|elif|if|while|until|!|'{') [ "${#A[@]}" = 0 ] || A+=("$w") ;;
          *) if [ "${#A[@]}" -gt 0 ] || ! [[ "$w" =~ ^[A-Za-z_][A-Za-z0-9_]*\+?= ]]; then A+=("$w"); fi ;;
        esac
      done
      CLASS=reads; [ "${#A[@]}" = 0 ] || classify "${A[@]}"
      if [ "$pass" = 1 ]; then case "$CLASS ${A[0]:-}" in "reads "*|*" git"|*" gh") ;; *) busy=1 ;; esac; continue; fi

      for w in ${OUTS[@]+"${OUTS[@]}"}; do sink "$w" || hold "This command writes the file $w, which is not in the scratch folder."; done
      [ "${#A[@]}" -gt 0 ] || continue
      case "$CLASS" in change) hold "This command changes something or runs code: ${A[*]}." ;; unknown) unknown "${A[*]}" ;; esac
      if [ "$CLASS" = reads ]; then
        case "${A[0]}" in
          cd) at "${A[1]:-$HOME}"; CW="$F" ;;
          cat|echo|printf) # its text becomes the input of a command that does more than read
            if [ "$kind" = P ] && [ -n "$busy" ]; then
              scan "\"${A[*]:1}" "the command"
              for w in "${A[@]:1}"; do at "$w"; [ ! -f "$F" ] || script "$F"; done
            fi ;;
        esac
        continue
      fi
      case "${A[0]}" in git|gh) continue ;; esac # their arguments are commit, PR and comment text
      text="${A[*]}"; for w in "${A[@]}"; do text="$text"$'\n'"\"$w"; done
      scan "$text" "the command"
      for w in ${INS[@]+"${INS[@]}"}; do [ -z "$w" ] || { at "$w"; [ ! -f "$F" ] || script "$F"; }; done
      runs "${A[@]}"
    done <<<"$out"
  done
  DEPTH=$((DEPTH - 1))
}

case "$TOOL" in
  Read|Glob|Grep|LSP|WebFetch|WebSearch|ToolSearch|TodoWrite|TaskCreate|TaskUpdate|TaskGet|TaskList|TaskOutput|TaskStop|AskUserQuestion|EnterPlanMode|ExitPlanMode|ListMcpResourcesTool|ReadMcpResourceTool|ReadMcpResourceDirTool|ListAgents|CronList)
    # A new Start? question ends the earlier yes, so a dialog that the operator closes leaves no approval behind.
    if [ "$TOOL" = AskUserQuestion ] && jq -e '[.tool_input.questions[]?.question] | index("Start?")' >/dev/null <<<"$IN"; then
      forget
      jq -e '.tool_input.questions | length == 1' >/dev/null <<<"$IN" || raise 2 "the Start? dialog asks one question only. Ask it alone."
    fi ;;
  Skill)
    case "$(j '.tool_input.skill // ""')" in
      shakedown|*:shakedown) forget ;;
      *) raise 1 "another skill can run commands that this check does not see. Load it?" ;;
    esac ;;
  Agent|Task|Workflow|SendMessage|RemoteTrigger)
    raise 2 "this check does not cover a subagent or another session, so the run starts none. Do the work here. After the run, /clear turns this check off." ;;
  Write|Edit|NotebookEdit)
    p="$(j '.tool_input.file_path // .tool_input.notebook_path // ""')"
    in_scratch "$p" || raise 1 "this edits a file outside the scratch folder during a test run: $p" ;;
  Bash|Monitor)
    c="$(j '.tool_input.command // ""')"
    if [ -n "$c" ]; then judge "$c"; else unknown "$TOOL"; fi ;;
  *)
    text="$(j '[.tool_name, (.tool_input | .. | strings | gsub("[\\n\\t]"; " "))] | join("\n\"")')" || exit 1
    scan "$text" "this call"
    name="$(tr '[:upper:]' '[:lower:]' <<<"${TOOL##*__}")"; name="${name#browser_}"
    action="$(j '.tool_input.action // "" | tostring')"
    case "$TOOL:$name:$action" in
      mcp__*:computer:screenshot|mcp__*:computer:zoom|mcp__*:computer:scroll|mcp__*:computer:scroll_to|mcp__*:computer:wait) ;;
      mcp__*:computer:*) hold "This acts in the browser." ;;
      mcp__*:navigate*)
        case "$(j '.tool_input.url // ""' | tr '[:upper:]' '[:lower:]')" in javascript:*) hold "This runs a script in the browser." ;; esac ;;
      mcp__*:get*|mcp__*:list*|mcp__*:read*|mcp__*:search*|mcp__*:find*|mcp__*:fetch*|mcp__*:view*|mcp__*:lookup*|mcp__*:whoami*|mcp__*:atlassianuserinfo*|mcp__*:tabs_*|mcp__*:snapshot*|mcp__*:take_s*|mcp__*:wait*|mcp__*:console_messages*|mcp__*:network_requests*) ;;
      mcp__*:javascript*|mcp__*:eval*|mcp__*:exec*|mcp__*:run*|mcp__*:click*|mcp__*:type*|mcp__*:fill*|mcp__*:form*|mcp__*:press*|mcp__*:drag*|mcp__*:create*|mcp__*:add*|mcp__*:update*|mcp__*:edit*|mcp__*:delete*|mcp__*:remove*|mcp__*:insert*|mcp__*:send*|mcp__*:post*|mcp__*:upload*|mcp__*:transition*|REPL:*)
        hold "This changes something or runs code: $TOOL." ;;
      *) unknown "$TOOL" ;;
    esac ;;
esac
finish
