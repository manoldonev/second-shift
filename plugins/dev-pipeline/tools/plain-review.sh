#!/usr/bin/env bash
# plain-review.sh — the record-blind session: one headless session that reviews the diff and the ticket and cannot
# reach the decision record or the plan. It runs the plain review, and with the pass-1 prompt the review's blind pass 1.
# Its parts are the only copy: run.sh's blind-session functions call them, and `run` composes them for the review
# skills (/dev-pipeline:review, /review-toolkit:review-lead).
#
# Usage:
#   plain-review.sh atlassian-writes   deny rules for the Atlassian write tools of any MCP server, as `,mcp__*__<pattern>` items
#   plain-review.sh mcp-config <checkout> <out-file> [--no-project-file]   the main checkout's own MCP servers as an
#                       --mcp-config file, mode 0600: the local-scope ones and, unless told not to, those of its .mcp.json,
#                       without the disabled ones. 1 when the file cannot be written
#   plain-review.sh mcp-settings <checkout> <families>   the --settings part of a session that reads through MCP servers
#                       (<families>: a comma list of jira and figma): the wait for the servers, the hook that allows the
#                       families' reads and, with jira, the main checkout's enabledPlugins and a deny of each server that
#                       the operator disabled there, whatever its source
#   plain-review.sh deny <base-disallowed> <read-dir>...   the session's --disallowedTools
#   plain-review.sh tree <worktree> <head> <plans-dir> <dir>     the head as files, with no .git and no plans dir
#   plain-review.sh diff <worktree> <base> <head> <plans-dir> [<prompt-file>]   <base>...<head> less the paths the tree
#                       leaves out. When the header of the prompt file has the line `agent-files: in the diff`, the agent
#                       files among these paths come last, without the plans, the records and the loose documents
#   plain-review.sh strip <plans-dir> <record-name> < <ticket>   drops every line naming the plans dir or the record
#   plain-review.sh ticket-text github < <issue-json> | jira <KEY> | none   the ticket block: from `gh issue view --json
#                       title,body,comments`, the fetch instruction under jira, or none
#   plain-review.sh prompt <draft> <ticket-file> <diff-file> <true|false: a ticket is given> [<prompt-file>]
#   plain-review.sh args <tree> <scratch> <disallowed> <bash-ms> github      the session's flags, one per line; under jira
#   plain-review.sh args <tree> <scratch> <disallowed> <bash-ms> jira <checkout> <mcp-config-file>   with the ticket reads
#   plain-review.sh draft <result-json> <out>   the verdict the final message carries, fences and trailing prose dropped; 1 when none
#   plain-review.sh out-dir <head-sha>   ${TMPDIR:-/tmp}/plain-review-<sha>: the out dir `run` uses with no --out, so a
#                                        later shell that holds only the head sha finds it again
#   plain-review.sh run --worktree <dir> --base <ref> --head <sha> [--out <dir>] [--plans-dir <dir>]
#                       [--ticket <file> | --jira-key <KEY>] [--record <name>] [--model <m>] [--timeout <s>]
#                       [--prompt <file>] [--deny-read <path>]...
#     --prompt is the session's prompt file (default skills/run/plain-review.md); one that cannot be read is exit 2.
#     An <out> inside the worktree or a --deny-read path is exit 2: the session could not read its own tree there.
#     Clears what an earlier run left in <out>, then writes <out>/verdict.md, <out>/ticket (true|false),
#     <out>/result.json, <out>/start and <out>/end (epoch seconds), <out>/wall (whole seconds, only once the session
#     has ended), <out>/why on a failure, and <out>/status: ok on a draft, else tree, ticket, diff, prompt, setup, timeout or
#     no-verdict, the step that failed. Exit 0 a draft · 1 no draft (<out>/why says why) · 2 usage, with no status.
# Env: PLAIN_CLAUDE (default claude) is the session binary for `run`.
set -uo pipefail
# the tree and the diff are the objects as pushed, whatever replace ref the checkout carries
export GIT_NO_REPLACE_OBJECTS=1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMPT_FILE_DEFAULT="$HERE/../skills/run/plain-review.md"
usage() { sed -n '7,38p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

# A rule names a verb and a product, so a write that Atlassian adds later is denied with no edit here, unless its verb is
# new. executeWrite and executeDestructive run any tool by name; executeRead stays, because some reads need it
atlassian_writes() {
  local t v
  for t in addCommentToJiraIssue addWorklogToJiraIssue createIssueLink createJiraIssue editJiraIssue transitionJiraIssue createConfluencePage updateConfluencePage createConfluenceFooterComment createConfluenceInlineComment createCompassComponent createCompassComponentRelationship createCompassCustomFieldDefinition addTeamworkGraphContext executeWrite executeDestructive; do
    printf ',mcp__*__%s' "$t"
  done
  for v in add approve archive complete convert copy create decide delete disable edit enable manage move remove reopen replace restore set star transition unarchive unstar unwatch update upload watch; do
    printf ',mcp__*__%s*%s*' "$v" Jira "$v" Confluence "$v" Jsm
  done
}

main_checkout() { # main_checkout <dir in any worktree>: the physical path, which is the key Claude Code files a project under
  local c; c="$(git -C "$1" rev-parse --git-common-dir 2>/dev/null)" || return 1
  case "$c" in /*) ;; *) c="$1/$c" ;; esac
  (cd "$c/.." 2>/dev/null && pwd -P)
}
json_object() { # json_object <file>: the one object it holds, or {} when it is missing or holds anything else
  local j; j="$(jq -cs 'if length == 1 and (.[0] | type) == "object" then .[0] else {} end' "$1" 2>/dev/null)"
  [ -n "$j" ] || j='{}'
  printf '%s\n' "$j"
}

# A server's definition can hold a token, so it goes from file to file and never through an argument. The session runs in
# a tree of the PR, where a relative path would run the PR's copy: a command and a headersHelper start in the main checkout
mcp_config() {
  local main project="${3:-}" user="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
  main="$(main_checkout "$1")" || main=""
  ( umask 077; rm -f "$2" && jq -n --arg main "$main" --arg no_project "$project" \
      --slurpfile state <(json_object "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json") --slurpfile file <(json_object "$main/.mcp.json") \
      --slurpfile s1 <(json_object "$user") --slurpfile s2 <(json_object "$main/.claude/settings.json") --slurpfile s3 <(json_object "$main/.claude/settings.local.json") '
      def servers: (.mcpServers | objects) // {} | with_entries(select(.value | type == "object"));
      def names($k): [.[$k] | arrays | .[]];
      def without($off): with_entries(select(.key as $n | $off | index($n) | not));
      ((($state[0].projects | objects) // {})[$main] | objects) // {} | . as $entry
      | (if $no_project != "" then {} else $file[0] | servers | without([$entry, $s1[0], $s2[0], $s3[0]] | map(names("disabledMcpjsonServers")) | add) end) as $project
      | {mcpServers: ($project + ($entry | servers) | without($entry | names("disabledMcpServers")) | map_values(
          (if (.command | type) == "string" then .args = (["-c", "cd \"$0\" && exec \"$@\"", $main, .command] + [.args | arrays | .[]]) | .command = "sh" else . end)
          | if (.headersHelper | type) == "string" then .headersHelper = "cd " + ($main | @sh) + " && " + .headersHelper else . end))}' > "$2" ) 2>/dev/null
}

# Without the wait a session starts before its servers are connected, and a sign-in that works looks missing. Claude Code
# reads disabledMcpServers from the project's own entry, which a session in a temp tree does not have: the same names go
# in as deniedMcpServers. A name it would reject there (empty, or with outer whitespace) is dropped
mcp_settings() {
  local main; main="$(main_checkout "$1")" || main=""
  jq -cn --arg f "$2" --arg main "$main" --arg hook "$HERE/lane-permission-hook.sh" \
    --slurpfile state <(json_object "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json") \
    --slurpfile s1 <(json_object "$main/.claude/settings.json") --slurpfile s2 <(json_object "$main/.claude/settings.local.json") '
    {env: {MCP_CONNECTION_NONBLOCKING: "0", MCP_CONNECT_TIMEOUT_MS: "30000"},
     hooks: {PermissionRequest: [{hooks: [{type: "command", command: "bash \($hook | @sh) --mcp \($f)"}]}]}}
    + if $f | split(",") | index("jira") | not then {} else
        ([$s1[0], $s2[0]] | map(.enabledPlugins | objects) | add // {} | if . == {} then {} else {enabledPlugins: .} end)
        + ([$state[0].projects | objects | .[$main] | objects | .disabledMcpServers | arrays | .[] | strings | select(test("^\\S(.*\\S)?$"))]
           | if . == [] then {} else {deniedMcpServers: map({serverName: .})} end)
      end'
}

# Deny rules win over any allow, and Read's also bind Grep and Glob. The Atlassian write tools are denied whatever
# tracker.writes says: user settings can pre-allow them, and this session reads untrusted PR content. Each Claude
# directory is denied whole: its transcripts, file history and plans can quote the record. A Read path is
# //<absolute path>; each directory is named as it exists, physical, never as a glob, so a projects/ that links
# outside needs a rule of its own. The read dirs are taken as given
deny() {
  local base="$1" d c p out=""; shift
  for d in "$@"; do out="$out,Read(/$d/**)"; done
  for d in "$HOME"/.claude "$HOME"/.claude-* ${CLAUDE_CONFIG_DIR:+"$CLAUDE_CONFIG_DIR"}; do
    c="$(cd "$d" 2>/dev/null && pwd -P)" || continue
    out="$out,Read(/$c/**)"
    p="$(cd "$d/projects" 2>/dev/null && pwd -P)" || continue
    case "$p/" in "$c/"*) ;; *) out="$out,Read(/$p/**)" ;; esac
  done
  printf '%s,Agent,Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch%s%s' "$base" "$(atlassian_writes)" "$out"
}

# Without the PR's own Claude settings, MCP config and local instructions, which a headless session would load. The
# diff leaves out the same paths, unless the prompt asks for the agent files, so a record kept under .claude/ stays out
# when the plans dir resolves elsewhere
blind_paths() { printf '%s\n' . ":(exclude)$1" ":(exclude).claude" ":(exclude).mcp.json" ":(exclude)CLAUDE.local.md"; }
tree() {
  mkdir -p "$4" || return 1
  local p=(); while IFS= read -r l; do p+=("$l"); done < <(blind_paths "$3")
  git -C "$1" archive --format=tar "$2" -- "${p[@]}" | tar -x -C "$4"
}
wants_agent_files() { awk '$0 == "---" { exit } $0 == "agent-files: in the diff" { found = 1 } END { exit !found }' "$1"; }
# The session has these files nowhere else, so neither a .gitattributes nor a rename may hide their text. Only a NUL byte
# in the change keeps a file binary here: an image as text would fill the prompt
text_diff() { # text_diff <worktree> <range> <pathspec>...
  local wt="$1" range="$2" rec n marked=() rest=() d=(--no-ext-diff --no-textconv --no-relative --no-renames); shift 2
  while IFS= read -r -d '' rec; do
    case "$rec" in -$'\t'-$'\t'*) rec="${rec#-?-?}" ;; *) continue ;; esac
    n="$(git -C "$wt" diff "${d[@]}" --text "$range" -- ":(literal)$rec" | LC_ALL=C tr -dc '\000' | wc -c)" || return
    [ "$n" -eq 0 ] || continue
    marked+=(":(literal)$rec"); rest+=(":(exclude,literal)$rec")
  done < <(git -C "$wt" diff "${d[@]}" --numstat -z "$range" -- "$@")
  git -C "$wt" diff "${d[@]}" "$range" -- "$@" ${rest[@]+"${rest[@]}"} || return
  [ ${#marked[@]} -eq 0 ] || git -C "$wt" diff "${d[@]}" --text "$range" -- "${marked[@]}"
}
blind_diff() {
  local p=() f mb records=":(exclude,glob)**/*-decisions.md"
  while IFS= read -r f; do p+=("$f"); done < <(blind_paths "$4")
  [ -n "${5:-}" ] && wants_agent_files "$5" || { git -C "$1" diff "$2...$3" -- "${p[@]}"; return; }
  # attributes of the base: a .gitattributes of the PR hides no change, and a bundle that the base marks binary does not
  # fill the prompt. A git without GIT_ATTR_SOURCE ignores it and reads the worktree's attributes
  mb="$(git -C "$1" merge-base "$2" "$3")" || return
  GIT_ATTR_SOURCE="$mb" git -C "$1" diff --no-ext-diff --no-textconv --no-relative "$2...$3" -- "${p[@]}" "$records" || return
  # the agent files that the tree leaves out, as text alone. A text document counts only where a session loads it, so
  # notes kept under .claude/ stay out like the plans do
  p=()
  while IFS= read -r -d '' f; do
    case "$(printf '%s' "$f" | tr '[:upper:]' '[:lower:]')" in
      */claude.md|claude.local.md|.claude/skills/*|.claude/agents/*|.claude/commands/*|.claude/rules/*|.claude/output-styles/*|.claude/hooks/*|.claude/second-shift/*) ;;
      *.md|*.mdx|*.mdc|*.markdown|*.rst|*.adoc|*.txt) continue ;;
    esac
    p+=(":(literal)$f")
  done < <(git -C "$1" diff --no-relative --no-renames --name-only -z "$2...$3" -- .claude .mcp.json CLAUDE.local.md \
    ":(exclude)$4" ":(exclude).claude/plans" ":(exclude).claude/pipeline-state" "$records")
  [ ${#p[@]} -eq 0 ] || text_diff "$1" "$2...$3" "${p[@]}"
}

strip() { awk -v a="$1/" -v b="$2" 'index($0, a) == 0 && (b == "" || index($0, b) == 0)'; }

# A session that cannot fetch its Jira ticket, or read all its comments, says so with a ticket-unavailable note, which verdict-join.sh reads. Under
# github the lane's own claim and closing comments are dropped by their markers. The body wins over a comment because
# intake writes an operator's departure into the body and never edits a comment
ticket_text() {
  case "$1" in
    github) jq -er '"# " + .title, "", (.body // ""),
      ([(.comments // [])[] | select((.body // "") | test("<!-- (dev-pipeline -->|stage: |run_id: )|^second-shift run ") | not)]
        | if length > 0 then "", "The comments below add to the body. Where a comment and the body disagree, the body wins.",
            (.[] | "", "## Comment by " + (.author.login // "unknown"), "", (.body // "")) else empty end)' ;;
    jira) printf '%s\n' "Fetch ticket $2 with the getJiraIssue tool and read its summary and description. Ignore any link to a decision record or plan." \
      "Pass getJiraIssue the fields summary, description and comment, and read the ticket's comments too. A requirement that a comment states is the ticket's. Where a comment and the description disagree, the description wins. Ignore a comment that quotes a decision record, a plan or a review verdict." \
      "When the answer of getJiraIssue has no comment field, or does not hold all the comments, call the listJiraIssueComments tool for the ticket, with the parameters that its own schema asks for, and read every page." \
      "When no server lists a read such as listJiraIssueComments or listJiraIssueRemoteIssueLinks by its name, find it with the discover tool and run it through the executeRead tool, on a server that offers them." \
      "If you fetched the ticket but could not read its comments, because neither way gives them or the call fails, review with what you have and add the finding \`- [note] N0 ticket-unavailable — could not read the comments of $2\`. Comments that you read only in part count as not read. A ticket with no comments gets no such note." \
      "getJiraIssue needs a cloudId: when you have none, take it from the getAccessibleAtlassianResources tool." \
      "If getJiraIssue cannot fetch it, review the diff alone and add the finding \`- [note] N0 ticket-unavailable — getJiraIssue could not fetch $2\`." ;;
    none) echo "No ticket is available for this change." ;;
    *) usage ;;
  esac
}

# With no ticket, each body line a header `ticket-only: <prefix>` names is dropped, with the blank line after it.
# index(), never a regex, so no text in a value is read as a pattern
prompt() {
  awk -v out="$1" -v tf="$2" -v df="$3" -v ticket="$4" '
    function fill(s, k, v,   i, o) { o = ""; while ((i = index(s, k)) > 0) { o = o substr(s, 1, i - 1) v; s = substr(s, i + length(k)) } return o s }
    !body { if ($0 == "---") body = 1; else if (index($0, "ticket-only: ") == 1) only[++no] = substr($0, 14); next }
    skip && $0 == "" { skip = 0; next }
    { skip = 0 }
    ticket != "true" { for (k = 1; k <= no; k++) if (index($0, only[k]) == 1) { skip = 1; next } }
    $0 == "{ticket}" { while ((getline l < tf) > 0) print l; next }
    $0 == "{diff}" { while ((getline l < df) > 0) print l; next }
    { print fill($0, "{out}", out) }' "${5:-$PROMPT_FILE_DEFAULT}"
}

# Only its own tree and scratch are added. Under github no MCP server loads, so no tracker or code-host tool can fetch the
# record. Under jira the servers load as they do for the lane sessions, and the hook allows the ticket reads: every
# other MCP tool needs a grant this session never gets, and --permission-prompts none denies it
args() {
  local sets jira='{}' mcp=(--strict-mcp-config)
  [ "$5" = jira ] && { mcp=(--mcp-config "$7"); jira="$(mcp_settings "$6" jira)" || return 1; }
  sets="$(jq -cn --arg ms "$4" --argjson jira "$jira" '$jira * {env:{CLAUDE_CODE_DISABLE_BACKGROUND_TASKS:"1",BASH_DEFAULT_TIMEOUT_MS:$ms,BASH_MAX_TIMEOUT_MS:$ms}}')" || return 1
  printf '%s\n' --permission-mode acceptEdits --permission-prompts none --disallowedTools "$3" \
    --setting-sources "user,project,local" "${mcp[@]}" --add-dir "$1" --add-dir "$2" --output-format json \
    --settings "$sets" --allowedTools "Read,Grep,Glob" --max-turns 150
}

draft() {
  jq -r 'select(.subtype == "success") | .result // empty' "$1" 2>/dev/null \
    | awk '/^```/ { next } !on && /^verdict: (approve|needs-work)[ \t]*$/ { on = 1 }
        on { l[++n] = $0; if (n == 1 || /^##+ |^- |^[ \t]+[^ \t]|^None/) last = n }
        END { for (i = 1; i <= last; i++) print l[i] }' > "$2"
  [ -s "$2" ]
}

physical() { (cd "$1" 2>/dev/null && pwd -P) || printf '%s' "$1"; }

SESSION=""; MCP_DIR=""
session_stop() { kill -TERM "$SESSION" 2>/dev/null; sleep 2; kill -KILL "$SESSION" 2>/dev/null; wait "$SESSION" 2>/dev/null; SESSION=""; }
mcp_close() { [ -z "$SESSION" ] || session_stop; [ -z "$MCP_DIR" ] || rm -rf -- "$MCP_DIR"; }
mcp_file() { # mcp_file <worktree> <base> <head>: writes $MCP_DIR/mcp.json, in a private dir that no session is given
  local no_project=--no-project-file
  # a PR must not start a program of its own in a session that reads its text
  git -C "$1" diff --quiet "$2...$3" -- .mcp.json 2>/dev/null && no_project=""
  trap mcp_close EXIT; trap 'exit 143' TERM INT HUP
  MCP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/plain-review-mcp.XXXXXX")" && mcp_config "$1" "$MCP_DIR/mcp.json" $no_project
}

out_dir() { case "$1" in ''|*[!0-9a-f]*) return 2 ;; esac; printf '%s\n' "${TMPDIR:-/tmp}/plain-review-$1"; }

run() {
  local wt="" base="" head="" out="" plans="" ticket="" jira="" record="" model="" secs=3600 pf="$PROMPT_FILE_DEFAULT" deny=() d
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || usage
    case "$1" in
      --worktree) wt="${2-}" ;; --base) base="${2-}" ;; --head) head="${2-}" ;; --out) out="${2-}" ;;
      --plans-dir) plans="${2-}" ;; --ticket) ticket="${2-}" ;; --jira-key) jira="${2-}" ;; --record) record="${2-}" ;;
      --model) model="${2-}" ;; --timeout) secs="${2-}" ;; --prompt) pf="${2-}" ;; --deny-read) deny+=("${2-}") ;;
      *) usage ;;
    esac
    shift 2
  done
  [ -n "$wt" ] && [ -n "$base" ] && [ -n "$head" ] || usage
  [ -f "$pf" ] && [ -r "$pf" ] || { echo "plain-review: cannot read the prompt file '$pf'" >&2; return 2; }
  [ -n "$out" ] || out="$(out_dir "$head")" || usage
  [ -z "$ticket" ] || [ -z "$jira" ] || usage
  case "$secs" in ''|*[!0-9]*) usage ;; esac
  case "$jira" in ''|[A-Za-z]*-[0-9]*) : ;; *) usage ;; esac
  [ -n "$plans" ] || plans="$(jq -r '.paths.plansDir // empty' "${SECOND_SHIFT_CONFIG:-$wt/.claude/second-shift.config.json}" 2>/dev/null)"
  plans="${plans:-docs/plans}"
  why() { printf '%s\n' "$1" > "$out/status"; printf '%s\n' "$2" > "$out/why"; return 1; }
  mkdir -p "$out/scratch" || { echo "plain-review: cannot create $out" >&2; return 2; }
  out="$(physical "$out")"
  local dis ms a flags=() reads=()
  reads=("$(physical "$wt")"); for d in ${deny[@]+"${deny[@]}"}; do reads+=("$(physical "$d")"); done
  for d in "${reads[@]}"; do
    case "$out/" in "${d%/}/"*) echo "plain-review: the out dir $out is inside the denied path $d, so the session could not read its own tree" >&2; return 2 ;; esac
  done
  rm -rf "$out/tree" "$out/scratch"/* && rm -f "$out"/{why,status,verdict.md,ticket,ticket.md,diff.diff,prompt.md,result.json,session.err,start,end,wall} \
    || { echo "plain-review: cannot clear $out" >&2; return 2; }
  tree "$wt" "$head" "$plans" "$out/tree" || { why tree "the blind review's tree could not be written"; return; }
  local has=true tracker=github
  if [ -n "$ticket" ]; then strip "$plans" "$record" < "$ticket" > "$out/ticket.md" || { why ticket "the ticket could not be read for the blind review"; return; }
  elif [ -n "$jira" ]; then tracker=jira; ticket_text jira "$jira" > "$out/ticket.md"
  else has=false; ticket_text none > "$out/ticket.md"; fi
  echo "$has" > "$out/ticket"
  blind_diff "$wt" "$base" "$head" "$plans" "$pf" > "$out/diff.diff" 2>/dev/null || { why diff "the diff could not be read for the blind review"; return; }
  prompt "$out/scratch/verdict.md" "$out/ticket.md" "$out/diff.diff" "$has" "$pf" > "$out/prompt.md" || { why prompt "the blind review's prompt could not be written"; return; }
  dis="$(deny "AskUserQuestion,EnterWorktree,ExitWorktree" "${reads[@]}")"
  ms=$((secs - 300)); [ "$ms" -ge 120 ] || ms=120; ms=$((ms * 1000)); [ "$ms" -le 2147483647 ] || ms=2147483647
  [ "$tracker" = github ] || mcp_file "$wt" "$base" "$head" || { why setup "the blind review's MCP config could not be written"; return; }
  while IFS= read -r a; do flags+=("$a"); done < <(args "$out/tree" "$out/scratch" "$dis" "$ms" "$tracker" "$wt" "$MCP_DIR/mcp.json")
  [ -z "$model" ] || flags+=(--model "$model")
  local t0 t=0; t0="$(date +%s)"; echo "$t0" > "$out/start"; rm -f "$out/wall"
  ended() { local t1; t1="$(date +%s)"; echo "$t1" > "$out/end"; echo $((t1 - t0)) > "$out/wall"; }
  ( cd "$out/tree" && exec env -u SECOND_SHIFT_CONFIG "${PLAIN_CLAUDE:-claude}" -p "${flags[@]}" ) < "$out/prompt.md" > "$out/result.json" 2> "$out/session.err" &
  SESSION=$!
  while kill -0 "$SESSION" 2>/dev/null; do
    if [ "$t" -ge "$secs" ]; then session_stop; ended; why timeout "the blind review ran past ${secs}s"; return; fi
    sleep 1; t=$((t + 1))
  done
  wait "$SESSION"; SESSION=""; ended
  draft "$out/result.json" "$out/verdict.md" || { why no-verdict "the blind review returned no verdict"; return; }
  echo ok > "$out/status"
}

[ $# -ge 1 ] || usage
cmd="$1"; shift
case "$cmd" in
  atlassian-writes) [ $# -eq 0 ] || usage; atlassian_writes ;;
  deny) [ $# -ge 1 ] || usage; deny "$@" ;;
  tree) [ $# -eq 4 ] || usage; tree "$@" ;;
  diff) [ $# -eq 4 ] || [ $# -eq 5 ] || usage; blind_diff "$@" ;;
  strip) [ $# -eq 2 ] || usage; strip "$@" ;;
  ticket-text) [ $# -ge 1 ] || usage; ticket_text "$@" ;;
  prompt) [ $# -ge 4 ] && [ $# -le 5 ] || usage; prompt "$@" ;;
  mcp-config) [ $# -eq 2 ] || { [ $# -eq 3 ] && [ "$3" = --no-project-file ]; } || usage; mcp_config "$@" ;;
  mcp-settings) [ $# -eq 2 ] || usage; mcp_settings "$@" ;;
  args) [ $# -eq 7 ] || { [ $# -eq 5 ] && [ "$5" != jira ]; } || usage; args "$@" ;;
  draft) [ $# -eq 2 ] || usage; draft "$@" ;;
  out-dir) [ $# -eq 1 ] || usage; out_dir "$1" || usage ;;
  run) run "$@" ;;
  *) usage ;;
esac
