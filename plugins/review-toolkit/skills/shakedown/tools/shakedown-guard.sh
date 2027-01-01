#!/usr/bin/env bash
# shellcheck disable=SC2016  # the jq programs hold a literal $
# shakedown-guard.sh — the hooks of the shakedown skill, registered in the skill's own frontmatter.
#
# They stop an honest mistake of the operator or the model. They are no defense against a hostile pull request, prompt
# or model: a command that is written to get around them gets through.
#
# Until the operator answers yes to the Start? dialog, a call that starts the app, runs a script or sends a change is
# blocked, except the declared read-back script. With or without a yes, a call that holds a form of FORMS is blocked.
# The list is complete by decision: the skill's rules cover each other way to wipe data, so do not add patterns for it here.
# One command skips that list after the yes: APPLY, for the container that this session started with BOOT.
# A plain read is always free. When a yes has ended, a change asks instead, so that the run can clean up. After a yes to
# Is the test run over?, the hooks are off until the next Start?. A run that never got a yes ends with the END command.
#
# Usage: shakedown-guard.sh   < hook input JSON
# Exit 0: no output lets the call through, and a permissionDecision of deny or ask comes as JSON.
# Exit 2: an error. It blocks the call.
set -uo pipefail
export LC_ALL=C

# One regular expression on each line, in lower case, as the text is when it is matched. FOLDER is replaced by the names of the test folders.
IFS= read -r -d '' FORMS <<'EOF'
\bdrop\s+(?:table|database|schema)\b
\btruncate\s+table\b
\bdelete\s+from\b(?:(?!\bwhere\b)[^;])*(?:;|\z)
(["'`])\s*delete\s+from\b(?:\\.|(?!\1|\bwhere\b)[^;\\])*\1
\bupdate\s[^;()]{1,200}?\sset\s+[\w"'`\[($\\:](?:(?!\bwhere\b)[^;])*(?:;|\z)
(["'`])\s*update\s(?:(?!\1)[^;]){1,200}?\sset\s(?:\\.|(?!\1|\bwhere\b)[^;\\])*\1
drop(?:database|collection)\s*\(
\.drop\s*\(\s*\)
\.truncate\s*\(
\bdeletemany\s*\(\s*\)
\b(?:delete|deletemany|remove|update|updatemany)\s*\(\s*\{\s*\}
(?<![\w-])dropdb(?![\w-])
\bdocker\b[^;&|\n]*?\bcompose\b[^;&|\n]*?\bdown\b[^;&|\n]*?[\s"']-(?:[a-z]*v[a-z]*|-volumes)\b
(?<![\w.-])(?:npm|npx|yarn|pnpm|make|rake|prisma|knex|sequelize)(?!\w)[^;&|\n]*?(?<![a-z0-9])(?:migrate|seed|reset)(?![a-z0-9])
\b(?:from|import|require(?:_once|_relative)?)\s*["'`](?:[^"'`\n]*/)?(?<!@playwright/)FOLDER(?:/[^"'`\n]*)?["'`]
\b(?:import|require(?:_once|_relative|\.resolve)?)\s*\((?:[^()]|\((?:[^()]|\([^()]*\))*\)|\()*?["'`/](?<!@playwright/)FOLDER["'`/]
\bfrom\s+\.*(?:\w+\.)*FOLDER(?:\.\w+)*\s+import\b
\bimport\s+\(?\s*(?:[\w.]+(?:\s+as\s+\w+)?\s*,\s*)*(?:\w+\.)*FOLDER(?:\.\w+)*(?=\s+as\b|\s*(?:[\n"';)]|,(?!\s*[{*])|\z))
(?:\bsource|(?<!\S)\.)\s+["']?(?:[^\s;&|"']*/)?FOLDER/
EOF
FORMS="${FORMS//FOLDER/@?(?:test|tests|__tests__|fixtures|seeds|jest-setup)}"

# The plain reads, one command on each line. Their text can hold a form of CHANGES, or name a script that they do not
# run, and they stay free. A space separates two words, and ARG is a word that is not an option. An
# option that a line does not hold can write a file or run a program, so it never makes a plain read.
IFS= read -r -d '' READS <<'EOF'
pwd
(?:cd|which) ARG
echo(?: [^\x01]*)*
(?:cat|nl)(?: -n| ARG)*
(?:basename|dirname|realpath|readlink)(?: ARG)*
ls(?: -[AFGLRSTadhlrst1]+| ARG)*
(?:head|tail|wc)(?: -[clmnw]*\d*| ARG)*
(?:grep|egrep|rg)(?: -[cefghilnoqrstvwxABCEFHILPR0-9]+| --(?:include|exclude|exclude-dir|glob)=[^\x01]*| ARG)*
sort(?: -[bdfhknruV0-9,.]+| ARG)*
uniq(?: -[cdu]+)*
cut(?: -[cdf][^\x01]*| ARG)*
sed -n \d+(?:,\d+|,\$)?p(?: ARG)*
jq(?: -[cejnrsR]+| --arg| ARG)*
find(?: -(?:name|iname|path|type|maxdepth|mindepth|not|o|prune|print)| ARG)*
test -[defrsx] ARG
stat(?: -[cf]| ARG)*
date(?: \+[^\x01]*)?
ps(?: -[Aaefopux]+| ARG)*
lsof(?: -(?:nP|[Panpdt]|F[a-z]*|i[^\x01]*|s[^\x01]*)| ARG)*
curl(?: -[ILSis]+| -o /dev/null| -w (?:%\{\w+\}|[^%@\x01])+| (?:https?://|localhost[:/]|127\.0\.0\.1[:/])[^\x01]*)+
GIT (?:diff|log|show|status|ls-files|rev-parse|merge-base|blame|cat-file)(?: -(?:[bepst]|n|\d+|U\d+)| --(?:name-only|name-status|stat|oneline|porcelain|short|cached|staged|no-color|show-toplevel|abbrev-ref|is-ancestor|format=[^\x01]*)?| ARG)*
GIT remote(?: -v| get-url ARG)?
GIT branch(?: --show-current| -a| -r| -vv?)+
GIT config --get ARG
GIT reflog(?: -\d+| --date=\w+| HEAD)*
GIT hash-object --stdin
GIT worktree list
GIT fetch [\w.][\w./-]* (?:pull/\d+/head|refs/heads/[\w./-]+)
gh (?:pr|issue) (?:view|list|diff|checks)(?: -[HLRq]| --(?:json|jq|repo|state|limit|search|head|base|comments|name-only)| ARG)*
gh api(?: --paginate| --jq| -q| ARG)*
bash [^\x01]*/(?:scripts/plain-review-tools|tools/pr-own)\.sh(?: ARG)*
EOF

# Blocked before the yes, unless the command is a plain read or the declared read-back script.
IFS= read -r -d '' CHANGES <<'EOF'
(?:\A|[\n;&|(`])\s*(?:(?:\w+=\S*|env|sudo|time|timeout\s+\S+|nohup|exec|command|xargs|do|then|else|if|while|until|!|\{)\s+)*(?:(?:\S*/)?(?:node|deno|bun|npm|npx|yarn|pnpm|tsx|ts-node|python[\d.]*|ruby|php|perl|bash|sh|zsh|eval|source|make|rake|go|java|cargo|mvn|gradle|gradlew|dotnet|rails|bundle|docker|docker-compose|psql|mysql|mongo|mongosh|redis-cli|sqlite3|rm|mv|kill|pkill|killall)(?![\w-])|(?:\S*/)?(?:jest|vitest|mocha|pytest)(?=\s|;|\z)|\./\S|[^\s;&|]+\.(?:sh|js|mjs|cjs|ts|py|rb)(?!\S))
\bcurl\b[^\n]*?\s["']?(?:-[A-Za-z]*[XdFT]|--(?:request|data|json|form|upload-file))
EOF

# The operator is asked about a command that discards uncommitted work, and about a bulk write.
DISCARDS='(?:\A|[\n;&|(])\s*git(?:\s+-C\s+\S+|\s+--no-pager)*\s+(?:(?:checkout|switch)\s+(?:[^;&|\n]*\s)?(?:--\s|\.(?:[\s;&|]|\z)|-f\b|--force|--discard-changes)|restore\s+(?!--staged|-S\b)|reset\s[^;&|\n]*--hard|clean\s[^;&|\n]*-[a-z]*f)'
BULK='\.(?:deleteMany|updateMany)\s*\('
END='\A\s*echo +(["\x27]?)shakedown ended without a test\1\s*\z'

IN="$(cat)"
j() { jq -r "$1" <<<"$IN"; }
jq -e '(.session_id | type == "string" and test("\\A[A-Za-z0-9_-]+\\z")) and
       (.hook_event_name != "PreToolUse" or ((.tool_name | type == "string") and (.tool_input | type == "object")))' \
  >/dev/null <<<"$IN" || { echo "shakedown-guard: cannot read the hook input" >&2; exit 2; }

# Not in the session's scratch folder, where Claude writes files without a question. A session resumed in a new process
# keeps its id, so the process id is what drops an old yes. After a /resume away and back in one process, the old yes can
# still count. Claude Code before 2.1.214 gives no CLAUDE_PID.
STATE="${TMPDIR:-/tmp}/second-shift-shakedown-$(j .session_id)-${CLAUDE_PID:-}"
# Test rows can outlive a new shakedown and a resume, so this mark of a yes does too: its name has no process id.
APPROVED="${TMPDIR:-/tmp}/second-shift-shakedown-$(j .session_id).approved"
# The mark that this session started BOX with BOOT. The container can outlive a resume too.
STARTED="${TMPDIR:-/tmp}/second-shift-shakedown-$(j .session_id).container"

# The two fixed commands of the throwaway container. Each one is the whole command. An option that is not here can mount
# the operator's data, or make the client in the container reach another server.
BOX="shakedown-throwaway-$(j .session_id)"
BOOT="^docker run -d --rm --name $BOX -p 127\.0\.0\.1::(5432|3306)( -e (POSTGRES_(USER|DB|PASSWORD|HOST_AUTH_METHOD)|MYSQL_(DATABASE|ALLOW_EMPTY_PASSWORD)|MARIADB_(DATABASE|ALLOW_EMPTY_ROOT_PASSWORD))=[A-Za-z0-9_-]+)* [A-Za-z0-9][A-Za-z0-9._/:@-]*$"
APPLY="^docker exec -i $BOX (psql -X -v ON_ERROR_STOP=1 -U [A-Za-z0-9_]+ -d [A-Za-z0-9_]+|(mysql|mariadb) -u [A-Za-z0-9_]+ -D [A-Za-z0-9_]+) < (/[A-Za-z0-9_@%+=:,./~-]*\.sql)$"
# What takes a SQL file to another server: a client command, or SQL that opens a connection.
REACH='\\c(?:onnect)?(?![A-Za-z])|(?:\A|\n)[ \t]*(?:\\(?!\\|[.N]|(?:restrict|unrestrict|set|echo)(?![A-Za-z_]))|(?i:connect[ \t]))|(?i:dblink|_fdw(?!\w)|\bcreate\s+(?:(?:or\s+replace\s+)?server|subscription)\b|\bengine\s*=?\s*["\x27`]?(?:federated|connect)\b)'
forget() { rm -f "$STATE" || exit 2; }
record() { printf '%s\n' "$1" > "$STATE" || exit 2; }
state() { [ ! -f "$STATE" ] || cat "$STATE" || exit 2; }
halt() { # ends a yes. After a part of the run, the cleanup stays possible.
  case "$(state)" in yes|stopped|unreadable) record stopped ;; *) forget ;; esac
}

case "$(j .hook_event_name)" in
  UserPromptExpansion)
    case "$(j '.command_name // ""')" in shakedown|*:shakedown) forget ;; esac
    exit 0 ;;
  PostToolUse)
    # The shape is AskUserQuestionOutput in code.claude.com/docs/en/agent-sdk/typescript: `answers` maps each question
    # to its answer, and `afkTimeoutMs` belongs to a dialog that closed by itself.
    got="$(j '[.tool_input.questions[]?.question] as $q
      | (.tool_response | if type == "object" then . else {} end) as $r
      | if ($r.answers | type) != "object" then (if $q | index("Start?") then "unreadable" else "none" end)
        elif any($r.answers[]; tostring | test("\\A\\s*stop\\s*\\z"; "i")) then "stop"
        elif $r.afkTimeoutMs == null and ($r.answers["Is the test run over?"] // "" | tostring | test("\\A\\s*yes\\s*\\z"; "i")) then "over"
        elif $q != ["Start?"] then "none"
        elif $r.afkTimeoutMs == null and ($r.answers["Start?"] // "" | tostring | test("\\A\\s*(?:yes|skip\\s+\\d+(?:(?:\\s|,|and)+\\d+)*)\\s*\\z"; "i")) then "yes"
        else "stop" end')" || exit 2
    case "$got" in
      stop) [ "$(state)" = over ] || halt ;;
      yes|unreadable) : > "$APPROVED" || exit 2; record "$got" ;;
      over) rm -f "$APPROVED" "$STARTED" || exit 2; record over ;;
    esac
    exit 0 ;;
esac

say() { # say <deny|ask> <reason>
  jq -cn --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}' || exit 2
  exit 0
}
hold() { # blocks the call until the yes
  case "$(state)" in
    yes) return ;;
    stopped) say ask "The test run was stopped. Allow this only when it cleans up after the run." ;;
    unreadable) say ask "The hook could not read the answer to Start?, so it asks about each change." ;;
  esac
  say deny "The operator has not answered yes to the test plan. Show the plan and ask Start? first. When the test run is finished, end it as section 7 of the shakedown skill says."
}

CWD="$(j '.cwd // ""')"
SCRATCH="$(j '.scratchpad_dir // ""')"

scripts() { # scripts <text>: the script files that the text names, one on each line
  local words w d
  local dirs=("$CWD")
  # Node finds a script without its extension, and a later cd starts in the folder of the earlier one. The text after
  # node -e is code, and a file that it loads is not one that the command runs.
  words="$(jq -Rrs '
    def words: [ (scan("\"[^\"\n]*\"|\\x27[^\\x27\n]*\\x27") | .[1:-1]),
        (scan("(?:\\\\.|[^\\s\"\\x27=<>;&|()`\\\\])+") | gsub("\\\\(?<c>.)"; .c)) ]
      | . + map(select(test("\\A-[A-Za-z].")) | .[2:]);
    split("\\\n") | join(" ")
    | words
      + [scan("(?<![\\w-])(?:[\\w-]*node|nodemon|tsx|bun)(?![\\w-])((?:(?!\\s-(?:\\w*[ep]|-eval|-print)\\b)[^;&|()\n])*)")[0]
         | words[] + ("", "/index" | . + (".js", ".cjs", ".mjs", ".jsx", ".ts", ".tsx"))]
      + [foreach (scan("(?<![\\w-])cd\\s+[\"\\x27]?([^\\s\"\\x27;&|()]+)")[0]) as $d
          (""; if . == "" or ($d | test("\\A[/~]")) then $d else . + "/" + $d end)]
    | unique[] | sub("\\A~(?=/|\\z)"; $ENV.HOME // "~")' <<<"$1")" || exit 2
  while IFS= read -r w; do
    case "$w" in
      "") ;;
      /*) [ ! -d "$w" ] || dirs+=("$w") ;;
      *)  [ ! -d "$CWD/$w" ] || dirs+=("$CWD/$w") ;;
    esac
  done <<<"$words"
  while IFS= read -r w; do
    [ -n "$w" ] || continue
    case "${w##*/}" in
      *.js|*.mjs|*.cjs|*.jsx|*.ts|*.mts|*.cts|*.tsx|*.py|*.rb|*.php|*.pl|*.sh|*.bash|*.zsh|*.sql|*.go|*.java|*.kts|*.groovy|*.lua|*.exs|*.ps1) ;;
      *.*) continue ;;
    esac
    case "$w" in
      /*) [ ! -f "$w" ] || ! grep -Iq . "$w" || printf '%s\n' "$w" ;;
      *)  for d in "${dirs[@]}"; do [ ! -f "$d/$w" ] || ! grep -Iq . "$d/$w" || printf '%s\n' "$d/$w"; done ;;
    esac
  done <<<"$words"
}

check() { # check <text>: blocks the call when the text holds a form, or a script file that it runs does
  local files="" f above hit box=""
  files="$(scripts "$1")" || exit 2
  # A folder above the checkout can have the name of a form, such as ~/test/app.
  above="$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)"; above="${above%/*}"
  hit="$({
      printf '%s' "$1"
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        [[ "$f" == "${SCRATCH:-/dev/null}"/* || "$f" != *.spec.* && "$f" != *.test.* ]] || continue
        printf '\n;\n'; cat "$f"
      done <<<"$files"
    } | jq -Rrs --arg forms "$FORMS" --arg above "$above" '
      (if $above == "" then . else split($above + "/") | join("/") end | split("\\\n") | join(" ") | ascii_downcase) as $text
      | [first($forms | split("\n")[] | select(. != "") as $f | $text | match($f).string)][0] // ""
      | gsub("\\s+"; " ") | .[0:80]')" || exit 2
  [[ "$1" != *shakedown-throwaway-* ]] || box=" Only the two fixed commands of section 5 of the shakedown skill work on the throwaway container, and its name in this session is $BOX."
  [ -z "$hit" ] || say deny "This call, or a script that it names, holds a form that the test run never uses: $hit. No approval permits it. When the text is harmless, use other text.$box"
}

kind() { # kind <command>: read, change or unknown
  jq -nr --arg c "$1" --arg reads "$READS" --arg changes "$CHANGES" --arg scratch "$SCRATCH" '
    ($c | gsub("(?:[12&]?>\\s*/dev/null|2>&1)(?=[\\s;|&]|\\z)"; "")) as $c
    | ($reads | split("\n") | map(select(. != "")
        | gsub("\\AGIT"; "git(?: -C ARG| --no-pager)*") | gsub("ARG"; "(?!-)[^\\x01]*") | gsub(" "; "\\x01")
        | "\\A(?:" + . + ")\\z")) as $reads
    | [$c | scan("(?:\\x27[^\\x27\n\u0001]*\\x27|\"(?:\\\\[^\n\u0001]|[^\"$`\\\\\n\u0001])*\"|[@^]\\{\\w*\\}|[\\w@%+=:,./^~*?-])+|[ \t]+|\\|\\|?|&&|;|\n|>")] as $parts
    | (reduce $parts[] as $p ([[]];
        if $p | test("\\A[ \t]") then .
        elif $p | test("\\A(?:\\|\\|?|&&|;|\n)\\z") then . + [[]]
        else .[:-1] + [.[-1] + [$p]] end)
      | map(select(length > 0)
        | if $scratch != "" and .[-2] == ">" and (.[-1] | gsub("[\"\\x27]"; "") | startswith($scratch + "/") and (contains("..") | not))
          then .[:-2] else . end)) as $commands
    | if ($parts | join("")) == $c and ($commands | length) > 0
        and all($commands[]; all(.[]; . != ">") and (map(gsub("[\"\\x27]"; "")) | join("\u0001") as $w | any($reads[]; . as $r | $w | test($r))))
      then "read"
      elif any($changes | split("\n")[] | select(. != ""); . as $r | $c | test($r)) then "change"
      else "unknown" end' || exit 2
}

read_back() { # read_back <command>: true when its only script is the read-back script that qa-context.md declares
  local dir rest="$1" run script _
  dir="$(jq -nr --arg c "$1" '$c | capture("\\A\\s*cd\\s+(?<d>[\\w@%+=:,./~-]+)\\s*&&").d // ""')"
  [ -z "$dir" ] || rest="${1#*&&}"
  dir="$(cd "$CWD" 2>/dev/null && cd "${dir:+${dir/#\~/$HOME}/}." 2>/dev/null && pwd)" || return 1
  read -r run script _ < <(awk '/^## /{ on = /^## Read-back/ } on && sub(/^(- )?`?Command:[ `]*/, "") { gsub(/`/, ""); print; exit }' "$dir/.claude/second-shift/qa-context.md" 2>/dev/null)
  [[ "$run" =~ ^(node|python3?|ruby|bash|sh)$ && "$script" =~ ^[A-Za-z0-9_.][A-Za-z0-9_./-]*\.(js|cjs|mjs|py|rb|sh)$ && -f "$dir/$script" ]] || return 1
  [ "$(READS="${READS/cd|which/which}$run ${script//./\\.}(?: [^\x01]*)*" kind "$rest")" = read ]
}

asks() { # asks <text> <pattern>
  jq -Rse --arg p "$2" 'test($p)' >/dev/null <<<"$1"
  case $? in 0) return 0 ;; 1) return 1 ;; *) exit 2 ;; esac
}

TOOL="$(j .tool_name)"
case "$(state) $TOOL" in "over AskUserQuestion"|"over Skill") ;; over*) exit 0 ;; esac
case "$TOOL" in
  Read|Glob|Grep|LS|WebFetch|WebSearch|ToolSearch|TodoWrite|TaskCreate|TaskUpdate|TaskList|TaskGet|TaskOutput|BashOutput|ListMcpResourcesTool|ReadMcpResourceTool) ;;
  AskUserQuestion)
    case "$(j '[.tool_input.questions[]?.question] | if index("Start?") then length else 0 end')" in
      0) ;;
      1) halt ;;
      *) say deny "Ask Start? alone. The dialog that starts the run has one question." ;;
    esac ;;
  Agent|Task|Workflow) say ask "A subagent starts during a test run, and the hooks may not see what it does." ;;
  Skill)
    case "$(j '.tool_input.skill // ""')" in shakedown|*:shakedown) forget ;; esac ;;
  Edit|MultiEdit|Write|NotebookEdit)
    path="$(j '.tool_input | .file_path // .notebook_path // ""')"
    case "$path" in
      */../*) ;;
      "${SCRATCH:-/dev/null}"/*) exit 0 ;;
    esac
    say ask "This edits a file outside the scratch folder during a test run: $path" ;;
  Bash|Monitor|PowerShell)
    command="$(j '.tool_input.command // ""')"
    if [ "$TOOL" = Bash ] && asks "$command" "$END"; then
      [ ! -e "$APPROVED" ] || say deny "A test plan in this session got a yes, or an answer that the hook could not read, so the run does not end by itself. Clean up, then ask Is the test run over?"
      record over; exit 0
    fi
    kind="$(kind "$command")" || exit 2
    [ "$kind" != read ] || exit 0
    if [ "$TOOL" = Bash ] && [[ "$command" =~ $BOOT ]]; then
      hold; : > "$STARTED" || exit 2
      exit 0
    fi
    if [ "$TOOL" = Bash ] && [[ "$command" =~ $APPLY ]]; then
      file="${BASH_REMATCH[3]}"; sql="$(cat "$file")" || exit 2
      ! asks "$sql" "$REACH" || say deny "This SQL file can reach another server, so it is not applied to the throwaway container: $file"
      if [ -e "$STARTED" ]; then hold; exit 0; fi
    elif [[ "$command" == *docker* && "$command" == *"$BOX"* ]] && asks "$command" '(?<![\w./-])(?:run|create|rename)(?![\w./-])'; then
      say deny "The throwaway container $BOX starts only with the fixed start command of section 5 of the shakedown skill, alone on one line."
    fi
    check "$command"
    if [ "$kind" = change ]; then
      read_back "$command" || hold
      bulk="$command"
      while IFS= read -r f; do
        case "$f" in "${SCRATCH:-/dev/null}"/*) bulk="$bulk"$'\n'"$(cat "$f")" ;; esac
      done < <(scripts "$command")
      ! asks "$bulk" "$BULK" || say ask "This command, or a script of the run that it names, changes or deletes many records at once. The run works on one record at a time, by id."
    fi
    ! asks "$command" "$DISCARDS" || say ask "This discards uncommitted work, the operator's own edits included. To undo a temporary edit, use git apply -R with its patch." ;;
  mcp__*)
    case "$TOOL" in
      *[Bb]rowser*|*[Cc]hrome*|*playwright*|*puppeteer*|*evaluate*|*script*)
        text="$(j '[.tool_input | .. | strings] | join("\n;\n")')" || exit 2
        check "$text" ;;
    esac
    name="${TOOL##*__}"
    [[ "$name" =~ ^(get|read|list|search)(_|[A-Z]) ]] && exit 0
    # A batch holds the names of the tools that it calls.
    case "$name $(j '[.tool_input.actions[]?.name?] | join(" ")' 2>/dev/null)" in *script*|*evaluate*|*run_code*) hold ;; esac ;;
esac
exit 0
