#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2295  # the jq and awk programs hold a literal $, and $MARKS is a set of characters in a pattern
# shakedown-guard.sh — the hook of the shakedown skill, registered in the skill's own frontmatter.
#
# Until the operator answers yes to the Start? dialog, it blocks every tool call that changes something or runs code.
# With or without a yes, it blocks a command, a script file or a browser script that wipes data.
#
# Usage: shakedown-guard.sh [new-run]   < hook input JSON on stdin
#   new-run: the frontmatter's `once` hook. It drops a yes that an earlier run of the same session left behind.
# PreToolUse: no output lets the call through; a permissionDecision of deny or ask comes as JSON.
# PostToolUse on AskUserQuestion records the answer. UserPromptExpansion of a new shakedown drops it.
# Exit 0, or 1 on input it cannot read. The frontmatter turns each failure into exit 2, which blocks the call in each
# version of Claude Code. Its `onFailure: block` covers a timeout.
#
# Not caught: a wipe that no pattern below covers, a wipe inside the app's own code, in what a script loads, in a script that the same command writes, in
# a command that a script in another language starts, or in text that another program produces for the command.
set -uo pipefail
export LC_ALL=C

IN="$(cat)"
j() { jq -r "$1" <<<"$IN"; }
jq -e 'type == "object" and (.session_id | type == "string" and test("^[A-Za-z0-9_-]+$"))' >/dev/null <<<"$IN" \
  || { echo "shakedown-guard: unreadable hook input" >&2; exit 1; }
# Outside the session's scratch folder, so that a file that Claude writes there is never read as a yes.
STATE="${TMPDIR:-/tmp}/second-shift-shakedown-$(j .session_id)"
forget() { rm -f "$STATE" || exit 1; }
record() { printf '%s\n' "$1" > "$STATE" || exit 1; } # yes, stop or unreadable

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
    case "$got" in yes|stop|unreadable) record "$got" ;; none) ;; *) exit 1 ;; esac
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
N="[\"\`\${}[:alnum:]_.]+"
I="[\"'\`\\\\\${[:alpha:]_[]" # the start of a table name, quoted, escaped or added to the string
WIPE="drop$S+(table|database|schema|collection|index|view|column|constraint)|alter$S+table|truncate$S+table"
WIPE="$WIPE|[\"'\`;]$S*truncate$S+$I|delete$S+from$S+$I|update$S+[^[:space:]]+$S+set$S+[^[:space:]=]+$S*="
WIPE="$WIPE|truncate$S+(only$S+)?$N($S*,$S*$N)*$S*(;|cascade|restart$S|continue$S|\$)"
WIPE="$WIPE|update$S+[^[:space:]]+$S+(as$S+[^[:space:]]+|[[:alnum:]]{1,2})$S+set$S+[^[:space:]=]+$S*="
WIPE="$WIPE|delete$S+([[:alnum:]]|[[:alnum:]_]+\\.\\*)$S+from$S+$I|drop$S+(owned$S+by|materialized$S+view|keyspace)"
WIPE="$WIPE|db\\.[[:alnum:]_.]+\\.remove\\($S*\\{$S*[\"']?([^i_\"'}[:space:]]|i[^d]|_[^i])|\\.update\\([^;]*multi[\"']?$S*:$S*true"
WIPE="$WIPE|\\{$S*[\"']?\\\$(out|merge)[\"']?$S*:|[{,]$S*[\"']?drop[\"']?$S*:$S*[\"']|[\"' ,]deletes[\"']?$S*:$S*\\["
WIPE="$WIPE|mysqladmin$O$S+drop|mongoimport[^;|&]*$S--(drop|mode)|mysqlimport[^;|&]*$S(-d|-r|--delete|--replace)|xargs[^;|&]*redis-cli[^;|&]*$S(del|unlink)"
WIPE="$WIPE|db:(schema|structure):load|supabase$S+db$S+(push|reset)|ef$S+database$S+(drop|update)|ecto\\.(drop|reset|migrate|rollback)"
WIPE="$WIPE|(destroy|update)\\([^;()]*where$S*:$S*\\{$S*\\}|destroy\\($S*\\{[^()]*where$S*:$S*\\{$S*([^i_}[:space:]]|i[^d]|_[^i])"
WIPE="$WIPE|repo(sitory)?(\\([^()]*\\))?\\.clear\\(|\\.del\\($S*\\)|\\.(all|filter|exclude|query)\\([^()]*\\)$S*\\.(delete|update)\\(|\\.delete\\($S*\\)$S*\\.from\\("
WIPE="$WIPE|(delete|update|remove|destroy)[_-]?(many|all)([^[:alnum:]]|\$)|bulk[_-]?write|sync[_-]?indexes|_by_query"
WIPE="$WIPE|(drop|flush)[_-]?(databases?|collections?|tables?|schema|index|indexes|db|all|all[_-]?tables)([^[:alnum:]]|\$)"
WIPE="$WIPE|\\.(drop|truncate)\\($S*([){]|opt)|truncate:$S*true|[^[:alnum:]]sync\\($S*\\{[^}]*(force|alter)|synchronize(\\(|:$S*true)"
WIPE="$WIPE|db:(seed|drop|reset|migrate|truncate|wipe|purge|setup|push|rollback)|migration:(run|revert)|schema:(drop|sync)"
WIPE="$WIPE|migrate[:.](latest|up|down|run|refresh|fresh|reset|rollback|undo|deploy)|run_?migrations|prisma$S+(migrate|db$S+(push|seed|execute))"
WIPE="$WIPE|(knex|manage\\.py|drizzle-kit|artisan)$O$S+(migrate|seed|flush|reset_db|push|drop)|alembic$O$S+(upgrade|downgrade)|(flyway|liquibase)($S|migrate|clean|update|drop)"
WIPE="$WIPE|migrate-mongo$O$S+(up|down)|mongorestore|pg_restore|docker$O$S+volume$S+(rm|prune)|compose$O$S+down[^;|&]*$S(-v|--volumes)"
# A delete with a filter, up to the first value in braces. One row is an id with one value, or an app call that holds the id deeper.
FILTER="\\.(remove|delete)\\($S*\\{[^{}]*"
VALUE="[\"']?$S*(:$S*([^[:space:][I]|I[^n])|,|\$)"
ONE_ROW="[{,]$S*[\"']?(_?id|ID)$VALUE|[{,]$S*[\"']?([Ww]here|[Kk]ey|path|params|url)[\"']?$S*(:|,|\$)"
OTHER_ID="[{,]$S*[\"']?[[:alnum:]_]+(Id|_id)$VALUE"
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
  hits="$(grep -oiE -e "$FILTER" <<<"$1")"; rc=$?
  [ "$rc" -le 1 ] || exit 1
  [ "$rc" = 1 ] || while IFS= read -r hit; do
    if [[ "$hit" =~ $ONE_ROW ]]; then continue
    elif [[ "$hit" =~ $OTHER_ID ]]; then raise 1 "$2 deletes by an id that can match more than one row (\"$hit\"). Run it?"
    else raise 2 "$2 can delete many rows (\"$hit\"). No approval permits this. Delete one row at a time, by id, through the app."; fi
  done <<<"$hits"
  test_code "$1" "$2"
}
test_code() { # test_code <text> <what it is>
  local hit rc hits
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
script() { # script <file> [<how to avoid a wrong block>] [<shell>]: with <shell>, and in a shell script, its lines are commands
  local text first name="${1#"${1%/*/*}"/}" from="$CW" CW="${1%/*}" # an import in the script starts at its folder, a command does not
  [ ! -e "$CW/.git" ] || name="${1##*/}"
  if ! in_scratch "$1"; then
    named "$name" "the script" # the file and its folder, not the checkout's folder or one above it
    [[ ! "$1" =~ $SCRIPTFILE ]] || test_code "from '$1'" "the command"
  fi
  [ "$(wc -c <"$1")" -le 1000000 ] || { raise 1 "the script $1 is too large for the hook to read. Run it?"; return; }
  text="$(tr '\000\n\r\t' '    ' <"$1")" || { raise 1 "the hook cannot read the script $1. Run it?"; return; }
  scan ";$text" "the script $1${2:-}"
  IFS= read -r first <"$1"
  [ -n "${3:-}" ] || case "$1" in */node_modules/*) return ;; *.sh) ;; *) [[ "$first" =~ ^#!.*sh($|$S) ]] || return ;; esac
  [ "$(wc -c <"$1")" -le 50000 ] || { raise 1 "the shell script $1 is too large for the hook to read in time. Run it?"; return; }
  text="$(tr -d '\000\r' <"$1")"; CW="$from"; judge "$text"
}
at() { case "$1" in /*) F="$1" ;; \~|\~/*) F="${HOME:-/nonexistent}${1#?}" ;; *) F="${CW:-/nonexistent}/$1" ;; esac; } # the path a command in CW opens, in F
opens() { # opens <word> [<see script>] [<shell>]: check each file that the word names, a pattern included; false when there is none
  local f none=1; at "$1"
  if [ -f "$F" ]; then script "$F" "${2:-}" "${3:-}"; return 0; fi
  case "$F" in
    *[*?[]*) while IFS= read -r f; do [ ! -f "$f" ] || { script "$f" "${2:-}" "${3:-}"; none=0; }; done <<<"$(compgen -G "$F")" ;;
  esac
  return "$none"
}

NL=$'\n'; MARK=$'\004' # the newline in a word, see commands
VAR='\$(\{([A-Za-z_][A-Za-z0-9_]*)|([A-Za-z_][A-Za-z0-9_]*))'
expand() { # expand <word>: E is the word with the values that the same command gave to its variables
  local rest="$1" m ref; E=""
  while [[ "$rest" =~ $VAR ]]; do
    m="${BASH_REMATCH[0]}"; ref="VALUE_${BASH_REMATCH[2]:-}${BASH_REMATCH[3]:-}"
    E="$E${rest%%"$m"*}"; rest="${rest#*"$m"}"
    if [ -z "${!ref+x}" ]; then E="$E$m"; else E="$E${!ref}"; case "$m" in *'{'*) rest="${rest#\}}" ;; esac; fi
  done
  E="$E$rest"
}

MARKS=$'\006\007'; DYN=$'\006' # see commands
for v in VALUE_HOME SURE_HOME; do printf -v "$v" '%s' "${HOME:-}"; done
known() { # known <marked word>: K is the word with the values that the hook is sure of, and SPLIT says that the shell can
  # split it. DYN stands before each other value, and first in a word that such a value can split.
  local rest="$1" head mark ref value lead=""; K=""; SPLIT=""
  while [ "$rest" != "${rest%%[$MARKS]*}" ]; do
    head="${rest%%[$MARKS]*}"; K="$K$head"; rest="${rest#"$head"}"; mark="${rest%"${rest#?}"}"; rest="${rest#?}"
    value="$DYN"
    if [[ "$rest" =~ ^$VAR ]]; then
      ref="SURE_${BASH_REMATCH[2]:-}${BASH_REMATCH[3]:-}"; head="${BASH_REMATCH[0]}"
      case "$rest" in '${'*) case "${rest#"$head"}" in '}'*) head="$head}" ;; *) ref=DYN ;; esac ;; esac # ${X:-y} is not sure
      value="${!ref-$DYN}"
    fi
    case "$value" in
      *"$DYN"*) K="$K$DYN"; [ "$mark" = "$DYN" ] || lead="$DYN" ;;
      *) K="$K$value"; rest="${rest#"$head"}"; [ "$mark" = "$DYN" ] || SPLIT=1 ;;
    esac
  done
  K="$lead$K$rest"; [ -z "$lead" ] || SPLIT=""
}

is_in() { case " $1 " in *" $2 "*) return 0 ;; esac; return 1; }
DBSHELLS="mongosh mongo psql mysql mariadb sqlite3 redis-cli"
RUNNERS="node nodejs tsx ts-node vite-node nodemon deno python python2 python3 ruby perl php bash sh zsh dash ksh osascript npm npx pnpm pnpx yarn bun bunx $DBSHELLS"
CHANGERS=". source eval exec sudo go cargo make just java gradle mvn dotnet docker-compose podman kubectl kill pkill killall open ssh scp rsync launchctl systemctl brew dd nc crontab unzip rails rake bundle nest next vite"
TESTERS="^(.*(bin|node_modules/[^/]+)/)?(jest|vitest|mocha|ava|cypress|pytest|py\\.test|unittest|nosetests|rspec|karma|jasmine|phpunit|pest|cucumber(-js)?)(\\.[cm]?js)?\$"
TESTCMD="$S([^[:space:]]*/)?(go|cargo|bun|deno|artisan|manage\\.py|django|rails|mix|dotnet|swift|ng|react-scripts|craco)$O$S+test($S|:)"
# Variables that hold a command which another program runs, and variables that change which program or settings a command loads.
RUNVAR='^(GIT_(EXTERNAL_DIFF|SSH|SSH_COMMAND|ASKPASS|PROXY_COMMAND)|SSH_ASKPASS|BASH_ENV|PROMPT_COMMAND|LESS(OPEN|CLOSE)|([A-Z]+_)*(PAGER|EDITOR|BROWSER)|VISUAL)$'
LOADVAR='^(PATH|HOME|XDG_CONFIG_HOME|GIT_(CONFIG.*|EXEC_PATH|ALLOW_PROTOCOL)|GH_CONFIG_DIR|CURL_HOME|RIPGREP_CONFIG_PATH|(LD|DYLD)_.*|PYTHON(PATH|HOME|STARTUP)|NODE_OPTIONS|PERL5(LIB|OPT)|RUBY(LIB|OPT))$'
# The options of git that name a program or an output file. Git accepts a shortened name.
GITOPT="--(ou|op|upl|exe)|--up?([=[:space:]]|\$)"
READERS="cat head tail wc cut tr grep egrep fgrep ls stat file du df ps lsof pgrep date echo printf true false : test [ [[ pwd cd basename dirname realpath readlink sleep which type diff cmp comm nl column jq md5 md5sum shasum sha256sum uname hostname id whoami set export unset local read shift wait exit return for done fi }"

# One line for each simple command of a shell text, its fields separated by \037: S in a substitution, P when a pipe
# follows, else C, with the nesting depth, then the words without their quotes. \002 marks a word as a file read by `<`,
# \003 as a file written by `>`, \005 as a text read by `<<<`. \004 stands for a newline. H is the text of a heredoc. G
# says that a group, a loop or a function can pass on its output. U is a part that the scanner cannot read. A substitution
# gives its own line, and `$()` in the outer word. \006 stands before a value in double quotes, \007 before one without.
commands() {
  tr '\000-\010\013-\037' ' ' <<<"$1" | awk '
    function put(c) { cur[d] = cur[d] c; has[d] = 1 }
    function value(c) { put((dq[d] ? "\006" : "\007") c) }
    function endw() { if (has[d]) { rec[d] = rec[d] "\037" mark[d] cur[d]; mark[d] = "" } cur[d] = ""; has[d] = 0 }
    function endc(k,  x) {
      endw()
      if (rec[d] != "") {
        for (x = d; x > 0; x--) if (kind[x] == "s" || kind[x] == "b") k = "S"
        if (rec[d] ~ /^\037function\037/) print "G"
        gsub(/\n/, "\004", rec[d]); print k d rec[d]
      }
      rec[d] = ""; mark[d] = ""
    }
    function push(k) { d++; kind[d] = k; from[d] = i; cur[d] = rec[d] = mark[d] = ""; has[d] = dq[d] = par[d] = 0 }
    BEGIN { RS = "\034" }
    {
      s = $0; n = length(s); i = 1; d = 0; kind[0] = cur[0] = rec[0] = mark[0] = ""; has[0] = dq[0] = 0
      while (i <= n) {
        c = substr(s, i, 1); c2 = substr(s, i, 2)
        if (substr(s, i, 3) == "$((" && !(i in subshell)) { put("0"); push("a"); i += 3; continue }
        if (c2 == "$(") { value("$()"); push("s"); i += 2; continue }
        if (c == "`") { if (kind[d] == "b") { endc("C"); d-- } else { value("$()"); push("b") } i++; continue }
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
          else { if (c == "$") value(c); else put(c); i++ }
          continue
        }
        if (c == "\\") { x = substr(s, i + 1, 1); if (x != "\n") put(x); i += 2; continue }
        if (c2 == "$\047") {
          has[d] = 1
          for (i += 2; i <= n && (c = substr(s, i, 1)) != "\047"; i++) { if (c == "\\") { c = substr(s, ++i, 1); if (c == "n") c = "\n"; if (c == "t") c = "\t" } put(c) }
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
              if (line == hend[h]) found = 1; else body = body line "\004"
            }
            print "H\037" body
            if (!hquoted[h] && body ~ /\$\(|`/) print "U"
          }
          hn = 0; continue
        }
        if (substr(s, i, 3) == "<<<") { endw(); mark[d] = "\005"; i += 3; continue }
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
        if (c == "|") { endw(); if (rec[d] ~ /^(\037(done|fi|esac|[}]|[\002\003][^\037]*))*$/) print "G"; endc("P"); i++; continue }
        if (c == ";" || c == "&") { endc("C"); i++; continue }
        if (c2 == "()") print "G"
        if (c == "(") { endc("C"); push("p"); i++; continue }
        if (c == ")") { endc("C"); if (kind[d] == "s" || kind[d] == "p") d--; i++; continue }
        if (c == "$") value(c); else put(c)
        i++
      }
      if (bad || d > 0 || dq[0]) print "U"
      while (d >= 0) { endc("C"); d-- }
    }'
}

all_scratch() { local w n=0; for w in "$@"; do case "$w" in -*) ;; *) in_scratch "$w" || return 1; n=1 ;; esac; done; [ "$n" = 1 ]; }
classify() { # classify <word>...: CLASS is reads, change or unknown. OPTS holds the words that can make a reading command a change
  local p="$1" args w last=""; shift; args=" $* "
  case "$p" in /bin/*|/usr/bin/*|/usr/sbin/*|/usr/local/bin/*|/opt/homebrew/bin/*) p="${p##*/}" ;; esac
  CLASS=unknown; OPTS=""
  if is_in "$READERS" "$p"; then
    CLASS=reads
    case "$p ${1:-}" in "export "*|"local "*|"read "*|"for "*|"printf -v")
      for w in "$@"; do
        if [[ "$w" =~ $RUNVAR || "$w" =~ $LOADVAR ]]; then CLASS=unknown; fi
        case "$p $w" in "export "*"$DYN"*|"local "*"$DYN"*) CLASS=unknown ;; esac
      done ;;
    esac
    return
  fi
  OPTS="$args"
  if [ "$#" = 1 ] && is_in "$RUNNERS" "$p"; then # for a shell, Python and mysql, -v is not the version, and they run their input
    case "$1 $p" in "--version "*|"-v node"|"-v nodejs"|"-v npm"|"-v npx"|"-v pnpm"|"-v yarn"|"-v bun"|"-v ruby"|"-v perl"|"-v php"|"-V "python*|"-V deno"|"-V psql"|"-V mysql"|"-V mariadb") CLASS=reads; return ;; esac
  fi
  case "$p$args" in "python3 -m json.tool ") CLASS=reads; return ;; esac
  case "$p" in
    uniq) OPTS=""; [[ "$args" =~ ^($S+-[^[:space:]]*)*($S+[^[:space:]]+)?$S*$ ]] && CLASS=reads ;; # a second file is its output
    rg)   case "$args" in *" --pre"*|*" --hostname-bin"*) ;; *) CLASS=reads ;; esac
          case "$WHOLE" in *--pre*|*--hostname-bin*) ;; *) OPTS="" ;; esac ;;
    sed)
      for w in "$@"; do [[ ! "$w" =~ ^(-[nErsuz]*f|--fil) ]] || { CLASS=change; return; }; done # a program file can run and write anything
      [[ "$args" =~ $S(-[a-zA-Z]*i|--in-place)|[^[:alpha:]]w$S|[^[:alpha:][:space:]-]e$S ]] || CLASS=reads ;;
    awk)
      for w in "$@"; do case "$w" in -F*|-v*|-) ;; -*) CLASS=change; return ;; esac; done
      case "$args" in *system*|*'>'*|*'|'*) ;; *"$DYN"*) CLASS=reads; OPTS=" $DYN" ;; *) CLASS=reads ;; esac ;;
    find) [[ "$args" =~ $S-(delete|exec|ok|fprint|fls) ]] || CLASS=reads ;;
    sort) [[ "$args" =~ $S(-[a-zA-Z]*o|--output|--com) ]] || CLASS=reads ;;
    command) case "${1:-}" in -v|-V) CLASS=reads ;; esac ;;
    time) [ "$#" = 0 ] || classify "$@" ;;
    xargs)
      while [ "$#" -gt 0 ]; do
        case "$1" in -n|-I|-P|-L|-d|-s) shift; [ "$#" = 0 ] || shift ;; -*) shift ;; *) break ;; esac
      done
      if [ "$#" = 0 ]; then CLASS=reads; else classify "$@"; [ -z "$OPTS" ] || OPTS="$OPTS $DYN"; fi ;; # it adds words from its input
    git) git_class "$@" ;;
    gh)  gh_class "$@" ;;
    curl) curl_class "$@" ;;
    docker) case "${1:-}" in ps|inspect|port|logs|images|version) CLASS=reads; OPTS="" ;; *) CLASS=change ;; esac ;;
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
  sub="${1:-}"; [ "$#" = 0 ] || shift; args=" $* "; CLASS=change; OPTS="$args"
  case "$sub" in
    -c|--config-env*|--exec-path*) CLASS=unknown ;;
    ''|--version|status|diff|log|show|rev-parse|cat-file|merge-base|ls-files|ls-tree|ls-remote|blame|grep|describe|rev-list|shortlog|name-rev|for-each-ref|show-ref|diff-tree|diff-index|check-ignore|var)
      [[ "$args" =~ $S($GITOPT|-O) || "$sub$args" =~ ^grep\ (.*$S)?-[a-df-zA-Z]*O ]] || CLASS=reads
      [[ "$WHOLE" =~ $GITOPT|[^[:alnum:]]-[[:alpha:]]*O ]] || OPTS="" ;; # a value there is a ref or a path
    hash-object) case "$args" in *" -w "*) ;; *) CLASS=reads ;; esac ;;
    fetch) [[ "$args" =~ $S($GITOPT|\+?[[:alnum:]_./-]+:[[:alnum:]_.-]) ]] || CLASS=reads ;; # `a:b` moves the local branch b
    branch) [[ "$args" =~ ^($S+(-a|-r|-v|-vv|--all|--remotes|--show-current|--list|--format=[^[:space:]]+|(--contains|--merged|--points-at)$S+[^-[:space:]][^[:space:]]*))*$S*$ ]] && CLASS=reads ;;
    config) [[ "$args" =~ ^($S+(--(global|local|system|worktree|null|name-only|show-origin|show-scope|type=[a-z]+)|-z|(-f|--file)$S+[^[:space:]]+))*$S+(--get[a-z-]*|--list|-l|get|list)$S ]] && CLASS=reads ;;
    remote) case "${1:-}" in ''|-v|show|get-url) CLASS=reads ;; esac ;;
    reflog) case "${1:-}" in expire|delete|drop|write) ;; *) CLASS=reads ;; esac ;;
    worktree|stash) case "${1:-}" in list|show) CLASS=reads ;; esac ;;
    tag) case "${1:-}" in ''|-l|--list) CLASS=reads ;; esac ;;
  esac
}
git_runs() { # git_runs <word>...: the programs that a git command names
  local prev=""
  while [ "$#" -gt 0 ]; do
    case "$prev" in
      -c) case "$1" in *=*) prev="${1#*=}"; judge "${prev#!}" ;; esac ;;
      --u|--up|--upl*|--exe*|--receive-pack|-x) judge "$1" ;;
      -m|--message) ;;
      *) case "$1" in
           --up*=*|--exe*=*|--op*=*|--receive-pack=*) judge "${1#*=}" ;;
           -O?*) judge "${1#-O}" ;;
           run|foreach) shift; judge "$*"; return ;;
         esac ;;
    esac
    prev="$1"; shift
  done
}
gh_class() {
  local method="" fields="" w
  while [ "$#" -gt 0 ]; do case "$1" in -R|--repo) shift; [ "$#" = 0 ] || shift ;; *) break ;; esac; done
  CLASS=change; OPTS=""
  case "${1:-}" in
    --version|status|search) CLASS=reads ;;
    api)
      OPTS=" $*"; for w in "$@"; do case "$w" in *query=*"$DYN"*) OPTS=" $DYN" ;; esac; done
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
  CLASS=change; OPTS=" "
  while [ "$#" -gt 0 ]; do
    w="$1"; shift
    case "$w" in
      "$DYN"*|--"$DYN"*|'{'*) OPTS=" $DYN" ;;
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
            "$DYN") OPTS=" $DYN" ;;
          esac
        done ;;
    esac
  done
  [ -z "$out" ] || return
  [ -z "$body" ] || [ -n "$get" ] || return
  case "$method" in ''|GET|HEAD|OPTIONS) CLASS=reads ;; esac
}
sink() { case "$1" in /dev/null|/dev/stdout|/dev/stderr|-) return 0 ;; esac; in_scratch "$1"; }

SCRIPTFILE='\.([cm]?[jt]sx?|sql|py|rb|php|pl|sh|go|lua|exs?|kts?|groovy|swift|scala|java|cs)$'
# Commands that take a file and do not run it.
HANDLERS="mkdir touch rm rmdir mv tee ln cp chmod sed awk find sort kill pkill killall open docker docker-compose podman kubectl rsync scp tar zip unzip"
launches() { # launches <word>...: the files that a command takes when no known interpreter stands in it
  local w prev=""
  is_in "$HANDLERS" "${1##*/}" && return
  shift
  for w in "$@"; do
    case "$w" in
      -*|*://*) ;;
      *)
        case "$prev" in run|exec) named "$w" "the command" ;; esac
        opens "$w" || { [ "$prev" = run ] && opens "$w/*.go"; } || if [[ "$w" =~ $SCRIPTFILE || "$prev $w" =~ ^(run|runner)\ .*\$ ]]; then no_script; fi ;;
    esac
    prev="$w"
  done
}
runs() { # runs <word>...: the script that a command runs, wherever the interpreter stands in it
  local first="$1" w prev=""; local -a all=("$@")
  [ "$first" != curl ] || return # the last part of a URL is not a command
  if [[ " $* " =~ $TESTCMD ]]; then raise 2 "this command runs the repo's tests, and they load the repo's test code. No approval permits this."; return; fi
  if [[ "$first" == */* ]]; then
    at "$first"
    case "$F" in */node_modules/.bin/*) ! is_in "$RUNNERS" "${F##*/}" || F="" ;; esac # an installed interpreter, as with npx
    if [ -f "$F" ] && grep -qI . "$F"; then # a text file; without a #! line the shell runs it
      w=1; [ "$(head -c 2 "$F")" != '#!' ] || w=""
      script "$F" "" "$w"
    fi
  fi
  while [ "$#" -gt 0 ]; do
    w="${1##*/}"
    if [[ "$1" =~ $TESTERS ]]; then raise 2 "$1 runs the repo's tests, and they load the repo's test code. No approval permits this."; return; fi
    case "$w" in
      npm|pnpm|yarn|bun) package "$@"; return ;;
      make|just|rake|turbo|nx|lerna|gradle|gradlew|mvn|mvnw|composer)
        raise 1 "the hook does not read what a target of $w runs. Run it?"
        shift; for w in "$@"; do named "$w" "the target"; done; return ;;
      awk|sed) # only the program file: the other files are data
        for w in "$@"; do
          if [[ "$w" =~ ^(-f|--file=)(.+)$ ]]; then opens "${BASH_REMATCH[2]}" || no_script
          elif [[ "$prev" =~ ^(-[a-zA-Z]*[fE]|--file|--exec)$ ]]; then opens "$w" || [[ "$prev" == *E ]] || no_script; fi
          prev="$w"
        done; return ;;
      eval) shift; judge "$*"; return ;;
      bash|sh|zsh|dash|ksh)
        for w in "$@"; do
          if [[ "$prev" =~ ^-[a-z]*c$ ]]; then judge "$w"; STDIN=1; fi
          prev="$w"
        done
        files "$@"; return ;;
    esac
    if { is_in "$RUNNERS" "$w" && [[ "$w" != *px && "$w" != bunx ]]; } || { [ "$1" = "$first" ] && { [ "$1" = . ] || [ "$1" = source ]; }; }; then
      files "$@"; return
    fi
    shift
  done
  launches "${all[@]}"
}
# The short options of psql that can stand before -f in one word, and the commands that make a database shell load a file.
FILEOPT='^-[aAbeEHlnqsStwWxX01]*f$'
LOADS="(^|[;[:space:]\"'])(source$S|\\\\ir?$S|\\\\\\.$S|\\.read$S|load\\()$S*[\"']?([^[:space:]\"';)]*[./][^[:space:]\"';)]*)"
files() { # files <interpreter> <word>...: an option's file does not end the search, because the script can follow it
  local tool="${1##*/}" prev="" found="" w file lines=""; shift
  case "$tool" in .|source|bash|sh|zsh|dash|ksh) lines=1 ;; esac
  while [ "$#" -gt 0 ]; do
    w="$1"
    if ! is_in "$DBSHELLS" "$tool" && { [[ "$w" =~ $TESTERS ]] || { [[ "$w" == */* ]] && is_in "$RUNNERS" "${w##*/}"; }; }; then runs "$@"; return; fi
    case "$lines$w" in -e|-c|-p|-pe|--eval*|--print*|-|json.tool|--version) found=1 ;; esac # a shell gives -e and -p another meaning
    file="$w"; case "$tool $w" in "$tool --"*=*) file="${w#*=}" ;; psql\ -f?*|mongosh\ -f?*) file="${w#-f}" ;; esac
    if opens "$file" "" "$lines"; then
      found=1
      case "$prev$w" in -*) ;; *) is_in "$DBSHELLS" "$tool" || { [ -z "$lines" ] || [ "$#" = 1 ] || runs "${@:2}"; return; } ;; esac # a shell script can run its arguments
    elif is_in "$DBSHELLS" "$tool"; then
      case "$tool" in
        psql|mongosh) if [ "$w" != - ] && { [[ "$prev" =~ $FILEOPT ]] || [[ "$prev" = --file || "$w" = --file=* || "$w" = -f?* ]]; }; then no_script; fi ;;
      esac
      if [[ "$w" != *://* && "$file" =~ $SCRIPTFILE ]]; then no_script; fi
      if [[ "${w//$MARK/ }" =~ $LOADS ]]; then opens "${BASH_REMATCH[3]}" || no_script; fi
    fi
    prev="$w"; shift
  done
  [ -n "$found$STDIN" ] || is_in "$DBSHELLS" "$tool" || no_script
}
no_script() { raise 1 "the hook cannot find the script that this command runs. Run it? Write its full path to avoid the question."; }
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

NO_TEXT="ls stat file du df ps lsof pgrep wc test [ [[ basename dirname realpath readlink md5 md5sum shasum sha256sum cmp find" # readers that never print a file's content
passes() { # passes <text> [<shell>]: a text that the command gives to a program; with <shell>, its lines are commands
  local text="${1//$MARK/$NL}" was="$CW"
  text="${text//\\n/$NL}"
  scan "\"${text//$NL/ }" "the command"
  [ -z "${2:-}" ] || judge "$text"
  CW="$was"
}
flows() { # flows <line>: true when what that reading command reads can reach a command that runs code
  local k="$1"
  [ -n "$busy" ] || return 1
  case "${A[0]:-} ${A[1]:-}" in "read "*|"set "*|"for "*|"done "*|"fi "*|"} "*|"printf -v") return 0 ;; esac
  case "$group${KIND[k]}" in C*) return 1 ;; P*) ;; *) return 0 ;; esac
  while [ "$k" -lt "$((${#KIND[@]} - 1))" ]; do # the rest of the pipeline
    k=$((k + 1))
    [ -n "${PLAIN[k]}" ] || return 0
    case "${KIND[k]}" in S*) ;; "P${KIND[$1]#?}") ;; "C${KIND[$1]#?}") return 1 ;; *) return 0 ;; esac
  done
}

shells() { local w; for w in "$@"; do case "${w##*/}" in bash|sh|zsh|dash|ksh|eval) return 0 ;; esac; done; return 1; }

DEPTH=0
judge() { # judge <shell text>
  local out line kind w raw busy="" shell="" code="" group="" STDIN CLASS GATE OPTS text pass n name WHOLE; local -a W A X C P INS OUTS TEXTS KIND PLAIN
  DEPTH=$((DEPTH + 1)); [ "$DEPTH" -le 8 ] || { raise 1 "the command runs too many scripts inside each other for the hook to read. Run it?"; DEPTH=$((DEPTH - 1)); return; }
  set -- "${1//$MARK/$NL}"; WHOLE="$1"
  out="$(commands "$1")" || exit 1
  for pass in 0 1 2; do # 0 finds the variables that get one sure value, 1 finds what the commands are, 2 judges them
    n=-1
    while IFS= read -r line; do
      n=$((n + 1))
      IFS=$'\037' read -r -a W <<<"$line"; kind="${W[0]:-}"; A=(); X=(); C=(); INS=(); OUTS=(); TEXTS=(); STDIN=""
      [ "$pass" = 2 ] || { KIND[n]="$kind"; PLAIN[n]=""; }
      case "$kind" in
        '') continue ;;
        G) group=G; continue ;;
        U) [ "$pass" != 2 ] || { scan "$1" "the command"; raise 1 "the hook cannot read this whole command. Run it?"; }; continue ;;
        H) [ "$pass" != 2 ] || [ -z "$busy" ] || passes "${W[1]:-}" "$shell"; continue ;;
      esac
      for raw in "${W[@]:1}"; do # A holds the words as written, X with the values of the variables, C with the sure ones only
        w="${raw//[$MARKS]/}"; expand "$w"; w="${w//$MARK/ }"; known "${raw//$MARK/ }"
        case "$w" in
          $'\002'*) STDIN=1; INS+=("${E#?}") ;;
          $'\003'*) OUTS+=("${w#?}") ;;
          $'\005'*) STDIN=1; TEXTS+=("$E") ;;
          do|then|else|elif|if|while|until|!|'{') [ "${#A[@]}" = 0 ] || { A+=("$w"); X+=("$E"); C+=("$w"); } ;;
          *)
            if [[ "$w" =~ ^([A-Za-z_][A-Za-z0-9_]*)\+?= ]] && { [ "${#A[@]}" = 0 ] || is_in "export local readonly declare typeset" "${A[0]}"; }; then
              name="VALUE_${BASH_REMATCH[1]}"; TEXTS+=("${E#*=}")
              case "$w" in "${BASH_REMATCH[1]}+="*) printf -v "$name" '%s' "${!name:-}${E#*=}"; K="$DYN" ;; *) printf -v "$name" '%s' "${E#*=}" ;; esac
              name="SURE_${name#VALUE_}"
              if [ "$pass" = 0 ]; then case "$K${!name+$DYN}" in *"$DYN"*) K="$DYN" ;; esac; printf -v "$name" '%s' "${K#*=}"; fi
              if [ "$pass" = 2 ]; then
                name="${name#SURE_}"
                if [[ "$name" =~ $RUNVAR ]]; then judge "${E#*=}"
                elif [[ "$name" =~ $LOADVAR ]]; then unknown "$w"; fi
              fi
            else
              A+=("$w"); X+=("$E")
              if [ -n "$SPLIT" ]; then IFS=' ' read -r -a P <<<"$K"; C+=(${P[@]+"${P[@]}"}); else C+=("$K"); fi
            fi ;;
        esac
      done
      if [ "$pass" = 0 ]; then
        case "${A[0]:-}" in for|select|read|mapfile|readarray|getopts|printf|unset)
          for w in "${A[@]:1}"; do [[ ! "$w" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || printf -v "SURE_$w" '%s' "$DYN"; done ;;
        esac
        continue
      fi
      CLASS=reads; GATE=reads
      if [ "${#A[@]}" != 0 ]; then # a value that the hook is not sure of can make a read a change
        OPTS=""; [ "${#C[@]}" = 0 ] || classify "${C[@]}"; GATE="$CLASS"
        case "$GATE$OPTS" in reads*" $DYN"*) GATE=unknown ;; esac
        classify "${A[@]}"
        case "$GATE $CLASS" in *change*) CLASS=change; GATE=change ;; *unknown*) GATE=unknown ;; esac
      fi
      if [ "$pass" = 1 ]; then
        case "$CLASS ${A[0]:-}" in "reads "*|*" git"|*" gh") ;; *) busy=1 ;; esac
        ! shells ${A[@]+"${A[@]}"} || shell=1
        for w in ${A[@]+"${A[@]}"}; do ! is_in "$RUNNERS" "${w##*/}" || code=1; done
        case "$CLASS ${W[1]:-}" in "reads read"|"reads while"|"reads until"|"reads for"|"reads if"|"reads {") ;; reads*) PLAIN[n]=1 ;; esac
        continue
      fi

      for w in ${OUTS[@]+"${OUTS[@]}"}; do sink "$w" || hold "This command writes the file $w, which is not in the scratch folder."; done
      case "$GATE $MODE ${A[*]-}" in
        "change stop gh pr comment "*) raise 1 "this posts to the PR. Allow it only if you asked for the post." ;;
        change*) hold "This command changes something or runs code: ${A[*]}." ;;
        unknown*) unknown "${A[*]}" ;;
      esac
      for w in ${TEXTS[@]+"${TEXTS[@]}"}; do
        [ -z "$busy" ] || case "$w" in $'\005'*) passes "${w#?}" "$shell" ;; *) passes "$w" ;; esac
      done
      if [ "$CLASS" = reads ]; then
        if [ "${A[0]:-}" = cd ]; then at "${X[1]:-$HOME}"; CW="$F"; continue; fi
        flows "$n" || continue
        case "${A[0]:-}" in echo|printf|for|set) passes "${X[*]:1}" "$shell" ;; ?*) passes "${X[*]:1}" ;; esac
        is_in "$NO_TEXT" "${A[0]:-}" && continue
        for w in ${X[@]+"${X[@]:1}"} ${INS[@]+"${INS[@]}"}; do
          opens "$w" " (to only read this file, run that part alone)" "$shell" || [ -z "$code" ] || if [[ "$w" =~ $SCRIPTFILE || "${A[0]:-}$w" =~ ^cat.*\$ ]]; then no_script; fi
        done
        continue
      fi
      case "${A[0]}" in git) git_runs "${X[@]}"; continue ;; gh) continue ;; esac # their other arguments are commit, PR and comment text
      text="${X[*]}"; for w in "${X[@]}"; do text="$text$NL\"$w"; done
      scan "${text//$MARK/ }" "the command"
      name=""; ! shells "${X[@]}" || name=1
      for w in ${INS[@]+"${INS[@]}"}; do opens "$w" "" "$name" || case "$w" in ''|/dev/*) ;; *) no_script ;; esac; done
      case "${A[0]}" in \$*) IFS=' ' read -r -a W <<<"${X[0]}"; runs ${W[@]+"${W[@]}"} "${X[@]:1}" ;; *) runs "${X[@]}" ;; esac
    done <<<"$out"
  done
  DEPTH=$((DEPTH - 1))
}

case "$TOOL" in
  Read|Glob|Grep|LSP|WebFetch|WebSearch|ToolSearch|TodoWrite|TaskCreate|TaskUpdate|TaskGet|TaskList|TaskOutput|TaskStop|AskUserQuestion|EnterPlanMode|ExitPlanMode|ListMcpResourcesTool|ReadMcpResourceTool|ReadMcpResourceDirTool|ListAgents|CronList)
    # A new Start? question ends the earlier yes, so a dialog that the operator closes leaves no approval behind.
    if [ "$TOOL" = AskUserQuestion ] && jq -e '[.tool_input.questions[]?.question] | index("Start?")' >/dev/null <<<"$IN"; then
      record stop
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
    name="$(tr '[:upper:]' '[:lower:]' <<<"${TOOL##*__}")"; name="${name#browser_}"
    action="$(j '.tool_input | (.action // "" | tostring) + (if (.method // "" | tostring | test("^(post|put|patch|delete)$"; "i")) then " sends" else "" end)')" || exit 1
    case "$TOOL:$name:$action" in # a read can name a wipe word
      *" sends") ;;
      mcp__*:computer:screenshot|mcp__*:computer:zoom|mcp__*:computer:scroll|mcp__*:computer:scroll_to|mcp__*:computer:wait) finish ;;
      mcp__*:navigate*) case "$(j '.tool_input.url // ""' | tr '[:upper:]' '[:lower:]')" in javascript:*) name=javascript ;; *) finish ;; esac ;;
      mcp__*:get*|mcp__*:list*|mcp__*:read*|mcp__*:search*|mcp__*:find*|mcp__*:fetch*|mcp__*:view*|mcp__*:lookup*|mcp__*:whoami*|mcp__*:atlassianuserinfo*|mcp__*:tabs_*|mcp__*:snapshot*|mcp__*:take_s*|mcp__*:wait*|mcp__*:console_messages*|mcp__*:network_requests*) finish ;;
    esac
    text="$(j '[.tool_name, (.tool_input | .. | strings | gsub("[\\n\\t]"; " "))] | join("\n\"")')" || exit 1
    scan "$text" "this call"
    case "$TOOL:$name:$action" in
      mcp__*:computer:*) hold "This acts in the browser." ;;
      *" sends"|mcp__*:javascript*|mcp__*:eval*|mcp__*:exec*|mcp__*:run*|mcp__*:click*|mcp__*:type*|mcp__*:fill*|mcp__*:form*|mcp__*:press*|mcp__*:drag*|mcp__*:create*|mcp__*:add*|mcp__*:update*|mcp__*:edit*|mcp__*:delete*|mcp__*:remove*|mcp__*:insert*|mcp__*:send*|mcp__*:post*|mcp__*:upload*|mcp__*:transition*|REPL:*)
        hold "This changes something or runs code: $TOOL." ;;
      *) unknown "$TOOL" ;;
    esac ;;
esac
finish
