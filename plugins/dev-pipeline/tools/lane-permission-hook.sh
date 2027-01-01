#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2016  # sed's '[^']*' has no ${//} form without extglob; '$(' and '`' are literal shapes looked for
# lane-permission-hook.sh — the lane sessions' PermissionRequest hook: it allows the listed MCP reads under any server
# name and, in the BUILD, turns an opaque "requires approval" denial into a reason the session can act on.
#
# Usage (passed in a session's --settings, never in the plugin's hooks.json):
#   lane-permission-hook.sh [--mcp <families>] [<worktree> [<scratch-dir> [<lane-file>...]]]   < PermissionRequest input JSON on stdin
#   (<families> is a comma list of jira and figma; an empty <scratch-dir> means none; each <lane-file> is an absolute
#   path: run.sh names the record and the plan)
#
#   lane-permission-hook.sh --reads <dir>...   < PreToolUse input JSON on stdin: the record-blind sessions' hook on Read, Grep and
#   Glob. It blocks the call (exit 2, the reason on stderr) unless its path, and the folder that a Glob pattern starts in, resolve into
#   one of the folders, links included. Else it says nothing, and the session's allowlist and deny rules decide.
#
#   lane-permission-hook.sh --list <families>   prints the bare names of the families' listed reads on one line, and reads no stdin
#
# --mcp allows a tool on a named family's list whatever its server is called: the hook sees only the tool's name.
# Atlassian's executeRead runs any read by its name, so it is allowed only when that name is on the jira list. The review and the record-blind sessions pass no worktree, so nothing below applies to them.
#
# A PermissionRequest hook fires only on a call the allowlist would deny, so it can never block a granted command; the
# allowlist stays the only grant. It denies with one reason, the first that applies:
#   1. withheld   — a file-tool path (file_path, path), or an absolute-path word of a Bash command, that resolves (`..`
#                   and symlinks) outside the worktree and the scratch dir; /dev/null and /dev/std* are no path. A slash
#                   in the middle of a word, or before a name that is no folder at the root of the machine, is no path
#                   either, such as the /items of "app/(group)/items" or an awk pattern. When the
#                   only such words of a Bash command are in the session's own tool-results folder, which the input's
#                   transcript_path gives, the reason names the Grep and Read tools instead
#   2. compound   — a Bash command holding $( ), backticks, |, ;, &&, || or a newline, or led by cd
#   3. lookup     — a Bash grep, find, ls, wc, head, cat or tail: the Grep, Glob or Read tool does that
#   4. not granted — anything else: skip it and name it in the PR body. With a scratch dir, a command that the work needs goes
#                   in a script there instead, as the build prompt says; a git or gh command, a write to a .claude/ file that sessions
#                   load and the session's own edit of a file never do
# Its one file allow: Edit or Write to a file directly in <worktree>/.claude/, except settings.json and
# settings.local.json, after the same resolution; those two and any file in a subdirectory of it (agents/, skills/,
# commands/, hooks/, rules/ …), which a session loads, are denied by name. The lane files are the one exception:
# Edit or Write to exactly a named <lane-file>, after the same resolution, is allowed wherever it sits in the worktree,
# so a plansDir under .claude/ (say .claude/plans) can take the plan the scheduler requires and the record's row edits.
# Its two Bash allows, once the withheld and compound checks pass:
#   - exactly `chmod +x <operand>...`, every operand a plain word that resolves, against the input's cwd, inside the
#     worktree and outside its .claude/ subdirectories. The bit then sits on disk, so `git add` commits 100755 and the
#     tree stays clean. Any other chmod is denied as above.
#   - `rm <operand>...` with no option, every operand a file of the worktree, for a build whose `git rm` is denied. An
#     operand can be quoted, so that it can hold brackets. The .claude/ subdirectories, the two settings files, .git and
#     the lane files are left out, by the place of a link and by its target. Any other rm is denied as "not granted".
#
# Output: one hookSpecificOutput JSON object on stdout, exit 0. With no worktree argument or unreadable input it prints
# nothing and the permission flow proceeds as it would without the hook (a denial, under --permission-prompts none).
set -uo pipefail

resolve() { # resolve <absolute-path>: the physical path, `..` and symlinks resolved; a part that does not exist yet is kept as written
  local cur="" rest="$1" comp t n=0
  while [ -n "$rest" ]; do
    comp="${rest%%/*}"; if [ "$comp" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
    case "$comp" in ''|.) continue ;; ..) cur="${cur%/*}"; continue ;; esac
    if [ -L "$cur/$comp" ]; then # splice the link's target in front of what is left; cur holds no link, so `..` pops lexically
      n=$((n+1)); [ "$n" -le 40 ] || return 1
      t="$(readlink "$cur/$comp")" || return 1
      case "$t" in /*) cur="" ;; esac
      rest="$t${rest:+/$rest}"
    else cur="$cur/$comp"; fi
  done
  printf '%s' "${cur:-/}"
}
decide() { # decide allow | decide deny <message>
  jq -cn --arg b "$1" --arg m "${2:-}" \
    '{hookSpecificOutput:{hookEventName:"PermissionRequest",decision:(if $b == "allow" then {behavior:$b} else {behavior:$b,message:$m} end)}}'
  exit 0
}

reads() { # reads <dir>...: exit 2 blocks the call, so whatever goes wrong here denies it
  local in kind p cwd d r first root roots=()
  no() { echo "$1. This session reads only the files of its copy of the repository and of its scratch directory. Go on without this read." >&2; exit 2; }
  # a path that Claude Code can read in another way than this script: it expands ~ and trims white space
  plain() { jq -en --arg p "$1" '$p | test("^~|^[\\s\\x{A0}\\x{FEFF}]|[\\s\\x{A0}\\x{FEFF}]$") | not' >/dev/null; }
  within() { # within <absolute path>
    r="$(resolve "$1")" || no "$1 cannot be resolved"
    for root in "${roots[@]}"; do case "$r" in "$root"|"$root"/*) return 0 ;; esac; done
    no "$1 resolves to $r, outside of them"
  }
  [ $# -gt 0 ] || no "The folders of this session are not known"
  for d in "$@"; do
    case "$d" in /*) r="$(resolve "$d")" && [ "$r" != / ] && roots+=("$r") || no "$d cannot be resolved" ;; *) no "$d is no absolute path" ;; esac
  done
  in="$(cat)"
  # a newline at an end would be lost in the substitutions below, so the types and the forms are judged on the JSON
  kind="$(jq -r 'if (.tool_input | type) != "object" or any(.cwd, .tool_input.file_path, .tool_input.path, .tool_input.pattern; . != null and type != "string") then "bad"
    elif .tool_name != "Grep" and any(.cwd, .tool_input.file_path, .tool_input.path, .tool_input.pattern | strings; test("[\\x00-\\x1F]")) then "bad"
    elif any(.cwd, .tool_input.path | strings; test("[\\x00-\\x1F]")) then "bad" else .tool_name // "" end' <<<"$in" 2>/dev/null)" || kind=bad
  case "$kind" in
    Read) p="$(jq -r '.tool_input.file_path // ""' <<<"$in")"; [ -n "$p" ] || no "The call names no file" ;;
    Grep|Glob) p="$(jq -r '.tool_input.path // ""' <<<"$in")" ;;
    *) no "The call could not be read" ;;
  esac
  cwd="$(jq -r '.cwd // ""' <<<"$in")"
  plain "$p" || no "'$p' is not written as a plain path"
  case "$p" in /*) ;; *) case "$cwd" in /*) p="$cwd${p:+/$p}" ;; *) no "The folder of this session is not known" ;; esac ;; esac
  within "$p"
  # the glob of a Grep only filters the files below its path. The pattern of a Glob can name another folder
  [ "$kind" = Glob ] || exit 0
  d="$(jq -r '.tool_input.pattern // ""' <<<"$in")"; [ -n "$d" ] || exit 0
  plain "$d" || no "The pattern '$d' is not written as a plain pattern"
  case "$(tr '{},()|' '//////' <<<"${d//\\/}")" in ..|../*|*/..|*/../*) no "The pattern '$d' holds a '..'" ;; esac
  case "$d" in *['{,(|']/*|*['{,(|']~*) no "The pattern '$d' names more than one start" ;; esac
  # a folder of this session can have a special character in its own path
  for root in "$@" "${roots[@]}"; do case "$d" in "$root"/*) p="$root"; d="${d#"$root"/}"; break ;; esac; done
  # the folder that the search starts in: the part before the first folder or file name with a special character
  first="${d%%[][*?\{\}()\!\\]*}"
  if [ "$first" != "$d" ]; then case "$first" in */*) first="${first%/*}/" ;; *) first="" ;; esac; fi
  case "$d" in /*) within "$first" ;; *) within "$p/$first" ;; esac
  exit 0
}
if [ "${1:-}" = --reads ]; then shift; reads "$@"; fi

JIRA="getJiraIssue listJiraIssueComments getJiraIssueRemoteIssueLinks listJiraIssueRemoteIssueLinks getAccessibleAtlassianResources getConfluencePage getConfluenceContent"
family_reads() { # family_reads <families>: the bare names of their listed reads, on one line
  local r=""
  case ",$1," in *,jira,*) r="$JIRA discover" ;; esac
  case ",$1," in *,figma,*) r="$r${r:+ }create_session get_design_context get_screenshot get_metadata get_variable_defs get_code_connect_map get_figjam whoami" ;; esac
  printf '%s\n' "$r"
}
if [ "${1:-}" = --list ]; then family_reads "${2:-}"; exit 0; fi

FAMILIES=""; [ "${1:-}" != --mcp ] || { FAMILIES="${2:-}"; shift; [ $# -eq 0 ] || shift; }
[ -n "$FAMILIES" ] || [ -n "${1:-}" ] || exit 0
IN="$(cat)"; jq -e 'type == "object"' >/dev/null 2>&1 <<<"$IN" || exit 0
TOOL="$(jq -r '.tool_name // ""' <<<"$IN")"
READS="$(family_reads "$FAMILIES")"; READS="${READS:+ $READS }"   # with no family it stays empty: two spaces would match a tool name that ends in __
case ",$FAMILIES," in *,jira,*)
  case "$TOOL" in mcp__*__executeRead)
    jq -e --arg r "$JIRA" '.tool_input.name as $n | $r | split(" ") | any(. == $n)' >/dev/null 2>&1 <<<"$IN" && decide allow ;;
  esac ;;
esac
case "$TOOL" in mcp__*__*) case "$READS" in *" ${TOOL##*__} "*) decide allow ;; esac ;; esac
[ -n "${1:-}" ] || exit 0
WT_ARG="$1"; SCR_ARG="${2:-}"
WT="$(resolve "$1")" || exit 0
SCR=""; [ -n "${2:-}" ] && { SCR="$(resolve "$2")" || exit 0; }
LANE=(); for f in "${@:3}"; do case "$f" in /*) lf="$(resolve "$f")" || exit 0; LANE+=("$lf") ;; esac; done
CWD="$(jq -r '.cwd // ""' <<<"$IN")"; case "$CWD" in /*) ;; *) CWD="$1" ;; esac

OWN="$(jq -r '.transcript_path // ""' <<<"$IN")"   # where Claude Code saves this session's long tool results
case "$OWN" in /*.jsonl) OWN="$(resolve "${OWN%.jsonl}/tool-results")" || OWN="" ;; *) OWN="" ;; esac

inside() { # inside <resolved-path>: under the worktree or the scratch dir
  case "$1" in "$WT"|"$WT"/*) return 0 ;; esac
  [ -n "$SCR" ] && case "$1" in "$SCR"|"$SCR"/*) return 0 ;; esac
  return 1
}
withheld() { # withheld <path-as-written> <resolved>
  decide deny "$1 resolves to $2, outside this worktree ($WT)${SCR:+ and the scratch dir ($SCR)}: it is withheld from lane sessions, and no rewrite of the call reaches it. Skip what needs it and name it in the PR body as skipped."
}
not_granted() { decide deny "$1 is not on this session's allowlist: skip it and name it in the PR body as skipped."; }

if [ "$TOOL" != Bash ]; then
  p="$(jq -r '.tool_input.file_path // .tool_input.path // ""' <<<"$IN")"
  [ -n "$p" ] || not_granted "$TOOL"
  case "$p" in /*) ;; *) p="$CWD/$p" ;; esac
  r="$(resolve "$p")" || withheld "$p" "an unresolvable path"
  inside "$r" || withheld "$p" "$r"
  case "$TOOL" in Edit|Write) for f in ${LANE[@]+"${LANE[@]}"}; do [ "$r" = "$f" ] && decide allow; done ;; esac
  case "$r" in "$WT"/.claude/*)
    rel="${r#"$WT"/.claude/}"
    case "$rel" in */*) decide deny "$p is in $WT/.claude/${rel%%/*}/, a subdirectory of the worktree's .claude/ (agents/, skills/, commands/, hooks/, rules/ …) that sessions load: lane sessions never edit it. Skip it and name it in the PR body as skipped." ;; esac
    case "$(tr '[:upper:]' '[:lower:]' <<<"$rel")" in settings.json|settings.local.json)
      decide deny "$p is the worktree's .claude/$rel, which sessions load: lane sessions never edit it. Skip it and name it in the PR body as skipped." ;;
    esac
    case "$TOOL" in Edit|Write) decide allow ;; esac ;;
  esac
  not_granted "$TOOL on $p"
fi

CMD="$(jq -r '.tool_input.command // ""' <<<"$IN")"
abs_words() { # abs_words <command>: a line '<q|u><TAB><path>' for each word that starts with a slash; q = it starts inside quotes
  # A quote inside another quote, and each quote after a heredoc, a comment or a $'...', can be an opening or a closing
  # one: it counts as an opening one, so a real path outside is still seen. So does a closing one, and an
  # escaped separator, when what stands before the slash ends a word of code: in bash -c "cat "/x the inner shell reads
  # /x. The roots are matched whole, because their own path can hold a space or a bracket.
  ROOTS="$WT"$'\n'"$WT_ARG"$'\n'"$SCR"$'\n'"$SCR_ARG" LC_ALL=C awk '
    function endw() { if (w != "") print kind "\t" w; w = ""; depth = 0 }
    function lost() { unsure = 1; q = ""; stack = "" }
    function push(t) { stack = t (q == "" ? "-" : q) stack; q = "" }
    function pop() { q = substr(stack, 2, 1); if (q == "-") q = ""; stack = substr(stack, 3) }
    { s = s (NR > 1 ? "\n" : "") $0 }
    END {
      SQ = "\047"; DQ = "\""; nr = split(ENVIRON["ROOTS"], root, "\n"); n = length(s); st = 1
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1); nx = substr(s, i + 1, 1); dollar = pd; pd = 0; esc = 0
        if (c == "\\" && nx != "" && !(q == SQ && nx == SQ)) {
          i++; esc = 1; c = nx
          if (c == "\n" && q != SQ) continue
          if (c == SQ || c == DQ) { endw(); st = 1; continue }
          if (q == "" && c ~ /[ \t|;&<>=(`]/ && substr(s, i + 1) ~ /^["\047]*\//) { endw(); st = 1; continue }
          if (q == "" || c !~ /[ \t\n|;&<>=()`]/) { if (w != "") w = w c; st = 0; continue }
        }
        if (c == SQ || c == DQ) {
          if (q == "" && c == SQ && dollar) lost()
          if (unsure || (q != "" && c != q)) { endw(); st = 1 }
          else if (q == "") { q = c; open = i; before = st; st = 1 }
          else { q = ""; if (open == i - 1) st = before; else if (index(",:+{[", substr(s, i - 1, 1))) st = 1 }
        } else if (c == "`") {
          endw(); st = 1
          if (!esc && !unsure && q != SQ) { if (q == "" && substr(stack, 1, 1) == "`") pop(); else push("`") }
        } else if (c == "(") {
          if (q != "" && !dollar && w != "") { w = w c; depth++; continue }
          endw(); st = 1
          if (!esc && !unsure && (q == "" || (q == DQ && dollar))) push("(")
        } else if (c == ")") {
          if (q != "" && depth > 0) { w = w c; depth--; continue }
          endw(); st = 0
          if (q == "" && substr(stack, 1, 1) == "(") pop()
        } else if (c ~ /[ \t\n|;&<>=]/) {
          endw(); st = 1
          if (c == "<" && nx == "<" && q == "") lost()
        } else {
          if (c == "#" && q == "" && st && w == "") lost()
          if (c == "$") pd = 1
          if (w != "") w = w c
          else if (c == "/" && st) {
            kind = (q == "" ? "u" : "q"); w = c
            for (k = 1; k <= nr; k++) if (length(root[k]) > 1 && substr(s, i, length(root[k])) == root[k]) { w = root[k]; i += length(w) - 1; break }
          }
          st = 0
        }
      }
      endw()
    }' <<<"$1"
}
# 1. a word counts as a path only when its first folder exists: a pattern of awk or sed starts with a slash too
saved=""
while IFS=$'\t' read -r kind w; do
  case "$w" in /dev/null|/dev/stdin|/dev/stdout|/dev/stderr) continue ;; esac
  r="$(resolve "$w")" || withheld "$w" "an unresolvable path"
  if [ "$r" = / ]; then [ "$kind" = u ] || continue
  else top="${r#/}"; [ -e "/${top%%/*}" ] || continue; fi
  inside "$r" && continue
  [ -n "$OWN" ] && case "$r" in "$OWN"|"$OWN"/*) saved="$w"; continue ;; esac
  withheld "$w" "$r"
done < <(abs_words "$CMD")
[ -z "$saved" ] || decide deny "$saved is this session's own saved tool output, and this Bash command is not granted on it: use the Grep tool to search it, or the Read tool to read it or a part of it."
# 2. a quoted string is no operator: substitution is looked for outside single quotes, the rest outside any quotes
unsq="$(sed "s/'[^']*'//g" <<<"$CMD")"; unq="$(sed 's/"[^"]*"//g' <<<"$unsq")"
read -r -a cw <<<"$CMD"; first=""
for w in ${cw[@]+"${cw[@]}"}; do case "$w" in *=*) continue ;; *) first="$w"; break ;; esac; done
if [[ "$unsq" == *'$('* || "$unsq" == *'`'* || "$unq" == *'|'* || "$unq" == *';'* || "$unq" == *'&&'* || "$CMD" == *$'\n'* || "$first" = cd ]]; then
  decide deny "Run each shell command on its own, with absolute paths: no \$( ) or backtick substitution, no | pipe, no ; && or || chain, no cd (use git -C <dir>). Run the commands of this call one at a time, each in its own Bash call; one that is still not granted is skipped and named in the PR body as skipped."
fi
# the rm allow. An operand is made of plain and quoted parts that the shell passes through unchanged
removable() { # removable <resolved-path>: in the worktree, and no file that sessions load, git's or the run's own
  local f low
  case "$1" in "$WT"/*) ;; *) return 1 ;; esac
  low="$(tr '[:upper:]' '[:lower:]' <<<"${1#"$WT"/}")"
  case "$low" in .claude|.claude/*/*|.claude/settings.json|.claude/settings.local.json|.git|.git/*|*/.git|*/.git/*) return 1 ;; esac
  for f in ${LANE[@]+"${LANE[@]}"}; do [ "$low" != "$(tr '[:upper:]' '[:lower:]' <<<"${f#"$WT"/}")" ] || return 1; done
}
if [ "$first" = rm ]; then
  [ "${cw[0]}" = rm ] || not_granted "Bash: $CMD"
  rest="${CMD#*rm}"
  [[ "$rest" =~ ^[[:blank:]]+[^[:blank:]] ]] || not_granted "Bash: $CMD"
  bare='^([[:alnum:]._/@%+,:=-]+)(.*)$'; dq='^"([][:alnum:]()[ ._/@%+,:=-]*)"(.*)$'; sq="^'([][:alnum:]()[ ._/@%+,:=-]*)'(.*)\$"
  while [[ "$rest" =~ ^[[:blank:]]+([^[:blank:]].*)$ ]]; do
    rest="${BASH_REMATCH[1]}"; op=""
    while [[ -n "$rest" && "$rest" != [[:blank:]]* ]]; do
      [[ "$rest" =~ $bare || "$rest" =~ $dq || "$rest" =~ $sq ]] || not_granted "Bash: $CMD"
      op="$op${BASH_REMATCH[1]}"; rest="${BASH_REMATCH[2]}"
    done
    case "$op" in ''|-*|=*|*/|.|..|*/.|*/..) not_granted "Bash: $CMD" ;; /*) p="$op" ;; *) p="$CWD/$op" ;; esac
    [ ! -d "$p" ] || not_granted "Bash: $CMD"
    # rm removes the link itself, so the place of a link counts as well as its target
    dir="$(resolve "${p%/*}")" && r="$(resolve "$p")" && removable "$dir/${p##*/}" && removable "$r" || not_granted "Bash: $CMD"
  done
  decide allow
fi
# the chmod allow. An operand must be a word the shell passes through unchanged (no quote, $, ~, glob, brace,
# backslash, redirect or &, and no leading =, which zsh expands to a command's path), so the path resolved here is
# the path chmod opens
if [ "${cw[0]:-}" = chmod ] && [ "${cw[1]:-}" = +x ] && [ "${#cw[@]}" -gt 2 ]; then
  plain='^[[:alnum:]._/@%+,:=-]+$'
  for w in "${cw[@]:2}"; do
    case "$w" in -*|=*) not_granted "Bash: $CMD" ;; esac
    [[ "$w" =~ $plain ]] || not_granted "Bash: $CMD"
    case "$w" in /*) p="$w" ;; *) p="$CWD/$w" ;; esac
    r="$(resolve "$p")" || withheld "$w" "an unresolvable path"
    case "$r" in "$WT"/*) ;; *) inside "$r" && not_granted "Bash: $CMD"; withheld "$w" "$r" ;; esac
    case "$(tr '[:upper:]' '[:lower:]' <<<"${r#"$WT"/}")" in .claude/*/*) not_granted "Bash: $CMD" ;; esac
  done
  decide allow
fi
# 3. the read helpers have tools of their own
case "$first" in grep|find|ls|wc|head|cat|tail)
  decide deny "$first is not granted to lane sessions: use the Grep tool to search file contents, the Glob tool to find files by name, and the Read tool to read a file or part of one." ;;
esac
# 4.
[ -n "$SCR" ] || not_granted "Bash: $CMD"
case "$first" in git|gh) not_granted "Bash: $CMD" ;; esac
# the hook cannot tell a write from a read or a run, so the reason gives an answer for both
read -r -a words <<<"$(tr "'\"\`;|&()<>=\n" '            ' <<<"$CMD")"
for w in ${words[@]+"${words[@]}"}; do
  case "$w" in /*) p="$w" ;; *) p="$CWD/$w" ;; esac
  r="$(resolve "$p")" || continue
  for f in ${LANE[@]+"${LANE[@]}"}; do [ "$r" != "$f" ] || continue 2; done
  case "$r" in "$WT"/*) ;; *) continue ;; esac
  case "$(tr '[:upper:]' '[:lower:]' <<<"${r#"$WT"/}")" in
    .claude|.claude/*/*|.claude/settings.json|.claude/settings.local.json) ;;
    .claude/*) [ -d "$r" ] || continue ;;
    *) continue ;;
  esac
  decide deny "Bash: $CMD is not on this session's allowlist, and it names $w, which holds files that sessions load. When the command writes there, skip it and name it in the PR body as skipped: lane sessions never edit those files, from a script either. Only when it just reads or runs what is there, and your work needs it, run it from a script in the scratch dir, as your prompt says."
done
decide deny "Bash: $CMD is not on this session's allowlist. To edit a file yourself, use the Edit or Write tool, never a script. When your work needs the command for another reason, write it to a script in the scratch dir and run it as bash $2/<name>.sh. Examples are a package install, a code generator, a formatter, a run of a single test file, or a red command that you must reproduce. A check of your prompt's list runs by its own script. Skip a command that publishes or deploys. Skip any other command only when the work does not need it. Name each skipped command in the PR body as skipped."
