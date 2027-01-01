#!/usr/bin/env bash
# shellcheck disable=SC2016  # the commands fed to the hook carry a literal $( ) and backticks
# lane-permission-hook-selftest.sh — behavioral coverage for tools/lane-permission-hook.sh.
#
# The hook is fed PermissionRequest input in the shape the hooks reference documents
# (code.claude.com/docs/en/hooks, "PermissionRequest input": session_id, cwd, hook_event_name, tool_name, tool_input) and
# its decision is read back from the hookSpecificOutput.decision object that page names (behavior; message for a deny).
# The worktree, the main checkout and the scratch dir are real directories with real symlinks, so `..` and link
# resolution run against a filesystem, not a string. Which sessions run.sh gives this script to is
# run-claim-selftest's and run-mcp-access-selftest's.
#
# Operator-safe: no gh, no network, no Claude CLI. Runs in CI via the '*-selftest.sh' discovery loop.
set -uo pipefail

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lane-permission-hook.sh"
PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ok: $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL: $1" >&2; }

T="$(mktemp -d "${TMPDIR:-/tmp}/lane-permission-hook-selftest.XXXXXX")" || { echo "lane-permission-hook-selftest: FAIL — no temp dir" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
WT="$T/wt"; MAIN="$T/main"; SCR="$T/scratch"
mkdir -p "$WT/.claude/agents" "$WT/sub" "$MAIN/.claude" "$SCR"
ln -s "$MAIN" "$WT/link"                                  # a worktree path that is the main checkout
ln -s "$MAIN/.claude/NOTES.md" "$WT/.claude/escape.md"    # a .claude/ file that is the main checkout's
ln -s settings.json "$WT/.claude/alias.md"                # a .claude/ file that is the settings file
ln -s "$WT/.claude/agents" "$WT/sub/agents-link"          # a worktree path that is a .claude/ subdirectory
P="$(cd "$T" && pwd -P)"   # the physical temp root: on macOS $TMPDIR sits under the /var -> /private/var link

PROJ="$T/projects/p"; OWN="$PROJ/s1/tool-results"; OTHER="$PROJ/s2/tool-results"; mkdir -p "$OWN" "$OTHER"
hook() { # hook <tool> <tool_input-json>: the decision object, or nothing
  jq -cn --arg t "$1" --argjson i "$2" --arg cwd "$WT" --arg tp "$PROJ/s1.jsonl" '{session_id:"s1",transcript_path:$tp,cwd:$cwd,permission_mode:"acceptEdits",hook_event_name:"PermissionRequest",tool_name:$t,tool_input:$i}' \
    | bash "$HOOK" "$WT" "$SCR"
}
bash_in() { jq -cn --arg c "$1" '{command:$c,description:"d"}'; }
file_in() { jq -cn --arg p "$1" '{file_path:$p,content:"x",old_string:"a",new_string:"b"}'; }
WITHHELD='withheld from lane sessions'; SINGLE='Run each shell command on its own'; LOOKUP='use the Grep tool'; NOTGRANTED="is not on this session's allowlist"
expect_deny() { # expect_deny <label> <reason-phrase> <tool> <tool_input-json> [<must-also-name>]
  local out beh msg; out="$(hook "$3" "$4")"
  beh="$(jq -r '.hookSpecificOutput.decision.behavior // "none"' <<<"$out" 2>/dev/null)"; msg="$(jq -r '.hookSpecificOutput.decision.message // ""' <<<"$out" 2>/dev/null)"
  if [ "$(jq -r '.hookSpecificOutput.hookEventName' <<<"$out" 2>/dev/null)" = PermissionRequest ] && [ "$beh" = deny ] && [[ "$msg" == *"$2"* ]] && [[ "$msg" == *"${5:-}"* ]]; then ok "$1"
  else bad "$1: want deny with '$2'${5:+ naming $5}, got $beh: $msg"; fi
}
expect_allow() { # expect_allow <label> <tool> <tool_input-json>
  local beh; beh="$(hook "$2" "$3" | jq -r '.hookSpecificOutput.decision.behavior // "none"' 2>/dev/null)"
  [ "$beh" = allow ] && ok "$1" || bad "$1: want allow, got ${beh:-nothing}"
}

echo "== (h1) withheld — a path that resolves outside the worktree and the scratch dir =="
expect_deny "(h1a) a file tool on the main checkout" "$WITHHELD" Read "$(file_in "$MAIN/.claude/second-shift.config.json")" "$MAIN/.claude/second-shift.config.json"
expect_deny "(h1b) Grep's path on the main checkout" "$WITHHELD" Grep '{"pattern":"x","path":"'"$MAIN"'"}' "$MAIN"
expect_deny "(h1c) a Bash absolute path, ahead of the lookup reason" "$WITHHELD" Bash "$(bash_in "ls -la $MAIN/.claude/")" "$MAIN/.claude/"
expect_deny "(h1d) a \`..\` escape from the worktree" "$WITHHELD" Edit "$(file_in "$WT/sub/../../main/x.txt")" "$P/main/x.txt"
expect_deny "(h1e) a worktree symlink into the main checkout" "$WITHHELD" Bash "$(bash_in "wc -l $WT/link/x.txt")" "$P/main/x.txt"
expect_deny "(h1f) a path after a redirect or an option's =, ahead of the compound reason" "$WITHHELD" Bash "$(bash_in "gh pr edit 7 --body-file=$MAIN/b.md 2>&1 | tail")" "$MAIN/b.md"
expect_deny "(h1g) a path inside \$( ), ahead of the compound reason" "$WITHHELD" Bash "$(bash_in "gh issue view \$(cat '$MAIN/n')")" "$MAIN/n"
OWNTEXT="this session's own saved tool output"
expect_deny "(h1h) jq on the session's own saved output" "$OWNTEXT" Bash "$(bash_in "jq .a[0] $OWN/b1.txt")" "the Grep tool to search it, or the Read tool"
expect_deny "(h1i) jq on another session's saved output" "$WITHHELD" Bash "$(bash_in "jq .a[0] $OTHER/b1.txt")" "$OTHER/b1.txt"
expect_deny "(h1j) an own file, then a withheld path" "$WITHHELD" Bash "$(bash_in "cp $OWN/b1.txt $MAIN/x.txt")" "$MAIN/x.txt"
expect_deny "(h1k) a withheld path, then an own file" "$WITHHELD" Bash "$(bash_in "cp $MAIN/x.txt $OWN/b1.txt")" "$MAIN/x.txt"
expect_deny "(h1l) a \`..\` out of the session's own folder" "$WITHHELD" Bash "$(bash_in "jq . $OWN/../../s2/tool-results/b1.txt")" "$P/projects/p/s2/tool-results/b1.txt"
expect_deny "(h1m) a Write to the session's own saved output" "$WITHHELD" Write "$(file_in "$OWN/b1.txt")" "$OWN/b1.txt"
[[ "$(jq -cn --arg c "jq . $OWN/b1.txt" --arg cwd "$WT" '{cwd:$cwd,tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" "$WT" "$SCR")" == *"$WITHHELD"* ]] \
  && ok "(h1n) with no transcript_path in the input the folder is withheld" || bad "(h1n) the folder is not withheld without a transcript_path"

for c in "tool \"app/[id]/(group)/etc/loading.tsx\"" "tool 'app/(group)/etc/x.tsx'" 'tool app/\(group\)/etc/x.tsx' 'tool "app/(group)"/etc/x.tsx' "tool \"$WT/app/(group)/etc/x.tsx\"" "tool $WT/app/\\(group\\)/etc/x.tsx" \
  'tool app""/etc/x.tsx' 'tool "app/my dir"/etc/x.tsx' 'tool app/my\ dir/etc/x.tsx' "tool $WT/my\\ dir/etc/x.tsx" \
  "awk '/^foo/{print}' docs/a.md" "awk '/ /{print}' docs/a.md" "sed -n '/^foo/,/bar baz/p' docs/a.md" "sed 's/a\\/etc\\/b/c/' docs/a.md" "jq '.a / 2' docs/a.json"; do
  expect_deny "(h1o) no path outside the worktree: $c" "$NOTGRANTED" Bash "$(bash_in "$c")"
done
for c in "tool $MAIN/x" "tool '$MAIN/x'" "tool \"$MAIN/(group)/x\"" "tool --out=\"$MAIN/x\"" "tool \"\$(cat $MAIN/x)\"" "tool \"\$(cat \"$MAIN/x\")\"" "tool \"$WT/\$($MAIN/x)\"" \
  "python3 -c \"open('$MAIN/x')\"" "python3 -c 'open(\"$MAIN/x\")'" "python3 -c \"open(\\\"$MAIN/x\\\")\"" "python3 -c \"it's = open('$MAIN/x')\"" \
  "bash -c \"cat \"$MAIN/x\"\"" "bash -c 'cat '$MAIN/x" "python3 -c \"open(\"$MAIN/x\")\"" "python3 -c \"f(1,\"$MAIN/x\")\"" "tool \"\"$MAIN/x" \
  "bash -c cat\\ $MAIN/x" "bash -c cat\\ \"\"$MAIN/x" "bash -c cat\\ $WT/a\\ $MAIN/x" "bash -c cat\\ $WT/a\\ '$MAIN/x'" "python3 -c open\\($MAIN/x\\)" "bash -c cat\\<$MAIN/x" \
  $'python3 - <<\'EOF\'\n# don\'t\nopen(\''"$MAIN/x"$'\')\nEOF' "tool \$'don\\'t' '$MAIN/x'" $'tool # don\'t\ntool \''"$MAIN/x'"; do
  expect_deny "(h1p) a real path outside: $c" "$WITHHELD" Bash "$(bash_in "$c")" "$MAIN/"
done
for c in "tool \"$WT\"/../main/x" "tool \"$WT/(group)/../../main/x\""; do expect_deny "(h1q) a \`..\` after a quote or a bracket: $c" "$WITHHELD" Bash "$(bash_in "$c")" "$P/main/x"; done
expect_deny "(h1r) a pattern that starts with the name of a real folder" "$WITHHELD" Bash "$(bash_in "awk '/etc/{print}' docs/a.md")"
expect_deny "(h1s) a lone slash outside quotes" "$WITHHELD" Bash "$(bash_in "find / -name x")"
ODD="$T/a b (c)/wt"; mkdir -p "$ODD"
for c in "$ODD/x" "$ODD/../y"; do
  msg="$(jq -cn --arg c "tool \"$c\"" --arg cwd "$ODD" '{cwd:$cwd,tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" "$ODD" "$SCR" | jq -r '.hookSpecificOutput.decision.message // ""')"
  case "$c" in */../*) want="$WITHHELD" ;; *) want="$NOTGRANTED" ;; esac
  [[ "$msg" == *"$want"* ]] && ok "(h1t) a worktree whose own path has a space and brackets: ${c#"$T/"}" || bad "(h1t) ${c#"$T/"}: want '$want', got: $msg"
done

echo "== (h2) run each command on its own =="
expect_deny "(h2a) \$( ) with a || fallback, /dev/null no path" "$SINGLE" Bash "$(bash_in 'gh issue view 1040 --repo $(echo) 2>/dev/null || gh issue view 1040')"
expect_deny "(h2b) backticks" "$SINGLE" Bash "$(bash_in 'gh issue view `echo 1`')"
expect_deny "(h2c) a granted command piped into grep, ahead of the lookup reason" "$SINGLE" Bash "$(bash_in "bash $WT/x-selftest.sh 2>&1 | grep -v PASS")"
expect_deny "(h2d) ;" "$SINGLE" Bash "$(bash_in "bash $WT/x.sh ; echo rc")"
expect_deny "(h2e) &&" "$SINGLE" Bash "$(bash_in "true && echo ok")"
expect_deny "(h2f) ||" "$SINGLE" Bash "$(bash_in "false || echo ok")"
expect_deny "(h2g) cd into the worktree" "$SINGLE" Bash "$(bash_in "cd $WT/sub")"
expect_deny "(h2h) a scratch-dir path is no withheld path" "$SINGLE" Bash "$(bash_in "cat $SCR/log | head")"

echo "== (h3) the read helpers point at the Grep, Glob and Read tools =="
for c in grep find ls wc head cat tail; do expect_deny "(h3) $c" "$LOOKUP" Bash "$(bash_in "$c -n $WT/sub")" "$c is not granted"; done
expect_deny "(h3q) a | inside quotes is no pipe" "$LOOKUP" Bash "$(bash_in "grep -E 'a|b;c' $WT/sub")"

echo "== (h4) anything else is not granted =="
expect_deny "(h4a) an ungranted command" "$NOTGRANTED" Bash "$(bash_in 'claude plugin list --json')" 'claude plugin list --json'
expect_deny "(h4b) an ungranted tool" "$NOTGRANTED" WebFetch '{"url":"https://example.com","prompt":"p"}' WebFetch
expect_deny "(h4c) an edit in the worktree outside .claude/ is never allowed" "$NOTGRANTED" Edit "$(file_in "$WT/.git/config")"
expect_deny "(h4d) with a scratch dir, a refused command of the repo is told which script to run" "$NOTGRANTED" Bash "$(bash_in 'yarn install')" "bash $SCR/<name>.sh"
expect_deny "(h4d) it is skipped only when the work does not need it" "$NOTGRANTED" Bash "$(bash_in 'yarn install')" "only when the work does not need it"
ghm="$(hook Bash "$(bash_in 'gh pr merge 7')" | jq -r '.hookSpecificOutput.decision.message // ""')"
[[ "$ghm" == *"$NOTGRANTED: skip it"* && "$ghm" != *'<name>.sh'* ]] && ok "(h4f) a refused gh command is told only to skip" || bad "(h4f) got: $ghm"
for c in 'cp notes.md .claude/agents/x.md' 'cp x.md .claude/agents/' "cp x.md $WT/.claude/agents/x.md" 'chmod 755 .claude/agents/x.sh' 'cp x.md sub/agents-link/x.md' 'rm -r .claude' \
  "python3 -c \"open('.claude/settings.json','w')\"" 'cp x.json .CLAUDE/Settings.local.json' 'yarn gen --out=.claude/skills/a/SKILL.md'; do
  msg="$(hook Bash "$(bash_in "$c")" | jq -r '.hookSpecificOutput.decision.message // ""')"
  [[ "$msg" == *"$NOTGRANTED"*'skip it and name it'* && "$msg" != *'<name>.sh'* ]] && ok "(h4g) a write to a .claude/ file that sessions load is told to skip: $c" || bad "(h4g) $c got: $msg"
done
expect_deny "(h4h) a .claude/ file that sessions do not load gets the script form" "$NOTGRANTED" Bash "$(bash_in 'yarn prettier --write .claude/SECOND-SHIFT.md')" "bash $SCR/<name>.sh"
expect_deny "(h4i) a shell edit of a source file is sent to the file tools" "$NOTGRANTED" Bash "$(bash_in "python3 -c \"open('sub/a.py','w')\"")" "use the Edit or Write tool"
noscr="$(jq -cn --arg cwd "$WT" '{cwd:$cwd,tool_name:"Bash",tool_input:{command:"pytest tests/test_a.py"}}' | bash "$HOOK" "$WT" | jq -r '.hookSpecificOutput.decision.message // ""')"
[[ "$noscr" == *"$NOTGRANTED"* && "$noscr" != *'<name>.sh'* ]] && ok "(h4e) with no scratch dir it is told only to skip" || bad "(h4e) got: $noscr"

echo "== (h5) a file directly in <wt>/.claude/ =="
expect_allow "(h5a) Edit <wt>/.claude/SECOND-SHIFT.md" Edit "$(file_in "$WT/.claude/SECOND-SHIFT.md")"
expect_allow "(h5b) Write <wt>/.claude/SECOND-SHIFT.md" Write "$(file_in "$WT/.claude/SECOND-SHIFT.md")"
expect_allow "(h5c) a \`..\` that stays in <wt>/.claude/" Write "$(file_in "$WT/sub/../.claude/NEW.md")"
expect_deny "(h5d) settings.json" "lane sessions never edit it" Edit "$(file_in "$WT/.claude/settings.json")" ".claude/settings.json"
expect_deny "(h5e) settings.local.json" "lane sessions never edit it" Write "$(file_in "$WT/.claude/settings.local.json")" ".claude/settings.local.json"
expect_deny "(h5f) SETTINGS.JSON, which a case-insensitive disk opens as settings.json" "lane sessions never edit it" Write "$(file_in "$WT/.claude/SETTINGS.JSON")" "SETTINGS.JSON"
expect_deny "(h5g) a file in .claude/agents/" "sessions load" Write "$(file_in "$WT/.claude/agents/x.md")" ".claude/agents/"
expect_deny "(h5h) a symlink in .claude/ to settings.json" "lane sessions never edit it" Edit "$(file_in "$WT/.claude/alias.md")" "settings.json"
expect_deny "(h5i) a \`..\` out of .claude/ into the main checkout" "$WITHHELD" Write "$(file_in "$WT/.claude/../../main/.claude/NOTES.md")" "$P/main/.claude/NOTES.md"
expect_deny "(h5j) a symlink in .claude/ into the main checkout" "$WITHHELD" Edit "$(file_in "$WT/.claude/escape.md")" "$P/main/.claude/NOTES.md"
expect_deny "(h5k) a tool other than Edit and Write is not allowed there" "$NOTGRANTED" NotebookEdit '{"notebook_path":"x","file_path":"'"$WT/.claude/n.ipynb"'"}'

echo "== (h7) the lane files run.sh names (the record and the plan) under a plansDir in .claude/ =="
mkdir -p "$WT/.claude/plans"
LANE_REC="$WT/.claude/plans/wt-42-decisions.md"; LANE_PLAN="$WT/.claude/plans/wt-42-plan.md"
hook_lane() { # hook_lane <tool> <tool_input-json>: the decision behavior, the hook given the two lane files
  jq -cn --arg t "$1" --argjson i "$2" --arg cwd "$WT" '{cwd:$cwd,hook_event_name:"PermissionRequest",tool_name:$t,tool_input:$i}' \
    | bash "$HOOK" "$WT" "$SCR" "$LANE_REC" "$LANE_PLAN" | jq -r '.hookSpecificOutput.decision | .behavior + " " + (.message // "")'
}
[ "$(hook_lane Write "$(file_in "$LANE_PLAN")")" = 'allow ' ] && ok "(h7a) Write the named plan in .claude/plans/" || bad "(h7a) plan write: $(hook_lane Write "$(file_in "$LANE_PLAN")")"
[ "$(hook_lane Edit "$(file_in "$LANE_REC")")" = 'allow ' ] && ok "(h7b) Edit the named record in .claude/plans/" || bad "(h7b) record edit: $(hook_lane Edit "$(file_in "$LANE_REC")")"
[ "$(hook_lane Write "$(file_in "$WT/sub/../.claude/plans/wt-42-plan.md")")" = 'allow ' ] && ok "(h7c) a \`..\` that resolves to the named plan" || bad "(h7c) dotted plan path not allowed"
[[ "$(hook_lane Write "$(file_in "$WT/.claude/plans/other.md")")" == 'deny '*'sessions load'* ]] && ok "(h7d) another file in .claude/plans/ is still denied" || bad "(h7d) an unnamed plans file was not denied"
[[ "$(hook_lane NotebookEdit '{"file_path":"'"$LANE_PLAN"'"}')" == 'deny '* ]] && ok "(h7e) a tool other than Edit and Write on a lane file is still denied" || bad "(h7e) NotebookEdit on the plan was not denied"
[[ "$(hook_lane Bash "$(bash_in "yarn prettier --write .claude/plans/wt-42-plan.md")")" == 'deny '*"bash $SCR/<name>.sh"* ]] && ok "(h7h) a command on the named plan gets the script form" || bad "(h7h) got: $(hook_lane Bash "$(bash_in "yarn prettier --write .claude/plans/wt-42-plan.md")")"
expect_deny "(h7f)without the lane files named, the plan in .claude/plans/ is denied as before" "sessions load" Write "$(file_in "$LANE_PLAN")" ".claude/plans/"
[ "$(jq -cn --arg cwd "$WT" --arg p "$LANE_PLAN" '{cwd:$cwd,tool_name:"Write",tool_input:{file_path:$p}}' | bash "$HOOK" "$WT" "" "$LANE_PLAN" | jq -r '.hookSpecificOutput.decision.behavior')" = allow ] \
  && ok "(h7g) an empty scratch dir argument still reads the lane files after it" || bad "(h7g) empty scratch arg broke the lane files"

echo "== (h8) chmod +x on files in the worktree =="
expect_allow "(h8a) a relative path, against the input's cwd" Bash "$(bash_in "chmod +x sub/new-selftest.sh")"
expect_allow "(h8b) absolute paths, more than one" Bash "$(bash_in "chmod +x $WT/sub/a.sh $WT/b.sh")"
expect_allow "(h8c) a \`..\` that stays in the worktree" Bash "$(bash_in "chmod +x sub/../c.sh")"
expect_allow "(h8d) a file directly in .claude/" Bash "$(bash_in "chmod +x .claude/x.sh")"
expect_deny "(h8e) an absolute path outside the worktree" "$WITHHELD" Bash "$(bash_in "chmod +x $MAIN/x.sh")" "$MAIN/x.sh"
expect_deny "(h8f) a relative \`..\` out of the worktree" "$WITHHELD" Bash "$(bash_in "chmod +x sub/a.sh ../main/x.sh")" "$P/main/x.sh"
expect_deny "(h8g) a relative path through a symlink out of the worktree" "$WITHHELD" Bash "$(bash_in "chmod +x link/x.sh")" "$P/main/x.sh"
expect_deny "(h8h) an absolute path through a symlink out of the worktree" "$WITHHELD" Bash "$(bash_in "chmod +x $WT/link/x.sh")" "$P/main/x.sh"
expect_deny "(h8i) a file in a .claude/ subdirectory" "$NOTGRANTED" Bash "$(bash_in "chmod +x .claude/agents/x.sh")"
expect_deny "(h8j) a .claude/ subdirectory named in another case" "$NOTGRANTED" Bash "$(bash_in "chmod +x $WT/.CLAUDE/hooks/x.sh")"
expect_deny "(h8k) a symlink into a .claude/ subdirectory" "$NOTGRANTED" Bash "$(bash_in "chmod +x sub/agents-link/x.sh")"
expect_deny "(h8l) the scratch dir" "$NOTGRANTED" Bash "$(bash_in "chmod +x $SCR/x.sh")"
for c in 'chmod +x' 'chmod 755 sub/a.sh' 'chmod u+x sub/a.sh' 'chmod -R +x sub' 'chmod +x -R sub' 'chmod +x -- sub/a.sh' "chmod +x 'sub/a.sh'" \
  'chmod +x l*nk/x.sh' 'chmod +x l?nk/x.sh' 'chmod +x l[i]nk/x.sh' 'chmod +x {link,sub}/x.sh' 'chmod +x ~/x.sh' 'chmod +x $HOME/x.sh' 'chmod +x li\nk/x.sh' 'chmod +x sub/a.sh > sub/out' 'chmod +x sub/a.sh & sleep 1' \
  'X=1 chmod +x sub/a.sh' 'sudo chmod +x sub/a.sh'; do
  expect_deny "(h8m) another form: $c" "$NOTGRANTED" Bash "$(bash_in "$c")"
done
expect_deny "(h8n) chained with git add, the compound reason" "$SINGLE" Bash "$(bash_in "chmod +x sub/a.sh && git add sub/a.sh")"
expect_deny "(h8o) a leading =, which zsh expands to a command's path" "$NOTGRANTED" Bash "$(bash_in "chmod +x =git")"
expect_deny "(h8p) a sibling that shares the worktree's prefix" "$WITHHELD" Bash "$(bash_in "chmod +x ../wt-other/x.sh")" "$P/wt-other/x.sh"

echo "== (h10) a plain rm of files in the worktree =="
mkdir -p "$WT/.claude/hooks"; ln -s ../sub/a.sh "$WT/.claude/hooks/out-link"; ln -s a.sh "$WT/sub/file-link"
for c in 'rm sub/a.sh' "rm $WT/sub/a.sh b.md" 'rm "app/[id]/(group)/etc/loading.tsx"' "rm 'app/[...slug]/page.tsx' sub/a.sh" 'rm app/"[id]"/page.tsx' "rm \"$WT/app/(group)/a b.tsx\"" 'rm .claude/NOTES.md' 'rm sub/file-link' 'rm sub/../c.sh' ' rm sub/a.sh'; do
  expect_allow "(h10a) $c" Bash "$(bash_in "$c")"
done
for c in 'rm' 'rm -r sub' 'rm -f sub/a.sh' 'rm "-r" sub/a.sh' 'rm sub/a.sh -f' 'rm -- sub/a.sh' 'rm ../main/x.sh' 'rm sub/a.sh ../main/x.sh' 'rm link/x.sh' 'rm link' 'rm sub' 'rm sub/..' "rm $SCR/x" \
  'rm .claude/agents/x.md' 'rm ".claude/agents/(x).md"' 'rm .CLAUDE/agents/x.md' 'rm sub/agents-link/x.md' 'rm .claude/hooks/out-link' 'rm .claude/settings.json' 'rm .claude/Settings.local.json' 'rm .claude/alias.md' \
  'rm .git' 'rm .git/config' 'rm sub/.git/config' 'rm $X' 'rm "$X/a"' 'rm sub/\a.sh' 'rm ~/a' 'rm sub/*.sh' 'rm sub/a?sh' 'rm sub/[a].sh' 'rm sub/{a,b}.sh' 'rm sub/a.sh > sub/out' 'rm sub/a.sh & sleep 1' 'rm "sub/a.sh' 'rm ""' 'rm =git' 'X=1 rm sub/a.sh' ' PATH=sub rm b.md' $'\tPATH=sub rm b.md' ' sub/a=b rm b.md'; do
  msg="$(hook Bash "$(bash_in "$c")" | jq -r '.hookSpecificOutput.decision | .behavior + " " + (.message // "")')"
  [[ "$msg" == "deny "*"$NOTGRANTED: skip it and name it"* && "$msg" != *'<name>.sh'* ]] && ok "(h10b) refused, and told to skip: $c" || bad "(h10b) $c got: $msg"
done
expect_deny "(h10c) an absolute path outside the worktree" "$WITHHELD" Bash "$(bash_in "rm \"$MAIN/x.sh\"")" "$MAIN/x.sh"
expect_deny "(h10d) chained with git add, the compound reason" "$SINGLE" Bash "$(bash_in 'rm sub/a.sh && git add sub/a.sh')"
for f in "$LANE_REC" "$LANE_PLAN"; do
  [[ "$(hook_lane Bash "$(bash_in "rm $f")")" == "deny "*"$NOTGRANTED"* ]] && ok "(h10e) the run's own ${f##*-42-}" || bad "(h10e) rm of ${f##*/}: $(hook_lane Bash "$(bash_in "rm $f")")"
done
DOCS_REC="$WT/docs/plans/wt-42-decisions.md"
for c in 'docs/plans/wt-42-decisions.md' 'docs/plans/WT-42-decisions.md'; do
  [ "$(jq -cn --arg c "rm $c" --arg cwd "$WT" '{cwd:$cwd,tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" "$WT" "$SCR" "$DOCS_REC" | jq -r '.hookSpecificOutput.decision.behavior')" = deny ] \
    && ok "(h10f) the record outside .claude/: $c" || bad "(h10f) rm $c was allowed"
done

echo "== (h9) --mcp: a family's reads under any server name, and nothing else =="
hook_in() { # hook_in <families> <tool> <tool_input-json> [<hook-arg>...]: the decision's behavior, or nothing
  local f="$1" t="$2" i="$3"; shift 3
  jq -cn --arg t "$t" --argjson i "$i" --arg cwd "$WT" '{cwd:$cwd,hook_event_name:"PermissionRequest",tool_name:$t,tool_input:$i}' \
    | bash "$HOOK" --mcp "$f" "$@" | jq -r '.hookSpecificOutput.decision.behavior'
}
hook_mcp() { local f="$1" t="$2"; shift 2; hook_in "$f" "$t" '{}' "$@"; }   # hook_mcp <families> <tool> [<hook-arg>...]
INNER_READS="getJiraIssue listJiraIssueComments getJiraIssueRemoteIssueLinks listJiraIssueRemoteIssueLinks getAccessibleAtlassianResources getConfluencePage getConfluenceContent"
JIRA_READS="$INNER_READS discover"
FIGMA_READS="create_session get_design_context get_screenshot get_metadata get_variable_defs get_code_connect_map get_figjam whoami"
for s in mcp__acme-tracker_v2__ mcp__plugin_acme_tracker__ mcp__claude_ai_Acme__Tracker__; do
  wrong=""
  for t in $JIRA_READS; do
    [ "$(hook_mcp jira "$s$t")" = allow ] && [ "$(hook_mcp jira "$s$t" "$WT" "$SCR")" = allow ] || wrong="$wrong $t"
    [ "$(hook_mcp figma "$s$t" "$WT" "$SCR")" = deny ] || wrong="$wrong figma:$t"
  done
  for t in $FIGMA_READS; do
    [ "$(hook_mcp jira,figma "$s$t")" = allow ] || wrong="$wrong $t"
    [ "$(hook_mcp jira "$s$t" "$WT" "$SCR")" = deny ] || wrong="$wrong jira:$t"
  done
  for t in searchJiraIssuesUsingJql editJiraIssue addCommentToJiraIssue getJiraIssueX XgetJiraIssue use_figma executeWrite executeDestructive; do
    [ "$(hook_mcp jira,figma "$s$t" "$WT" "$SCR")" = deny ] && [ -z "$(hook_mcp jira,figma "$s$t")" ] || wrong="$wrong other:$t"
  done
  [ -z "$wrong" ] && ok "(h9) $s: each family allows its own reads alone" || bad "(h9) $s:$wrong"
  # name beside cloudId and inputs: github.com/atlassian/atlassian-mcp-server, skills/teamwork-graph-context/adapters/claude.md
  wrong=""
  for t in $INNER_READS; do
    i="$(jq -cn --arg n "$t" '{name:$n,cloudId:"c",inputs:{}}')"
    [ "$(hook_in jira "${s}executeRead" "$i")" = allow ] && [ "$(hook_in jira "${s}executeRead" "$i" "$WT" "$SCR")" = allow ] || wrong="$wrong $t"
    [ "$(hook_in figma "${s}executeRead" "$i" "$WT" "$SCR")" = deny ] || wrong="$wrong figma:$t"
    [ "$(hook_in jira "${s}executeWrite" "$i" "$WT" "$SCR")" = deny ] || wrong="$wrong executeWrite:$t"
  done
  for i in '{}' '{"name":""}' '{"name":"editJiraIssue"}' '{"name":"searchJiraIssuesUsingJql"}' '{"name":"discover"}' '{"name":"executeRead"}' '{"name":"get_design_context"}' \
    '{"name":"getJiraIssue listJiraIssueComments"}' '{"name":"getJiraIssue\n"}' '{"name":["getJiraIssue"]}' '{"name":7}' '{"inputs":{"name":"getJiraIssue"}}' '"getJiraIssue"'; do
    [ "$(hook_in jira,figma "${s}executeRead" "$i" "$WT" "$SCR")" = deny ] && [ -z "$(hook_in jira,figma "${s}executeRead" "$i")" ] || wrong="$wrong $i"
  done
  [ -z "$wrong" ] && ok "(h9) ${s}executeRead: allowed for a ticket read by its name, and for nothing else" || bad "(h9) ${s}executeRead:$wrong"
done
[ "$(hook_mcp jira getJiraIssue "$WT")" = deny ] && ok "(h9) a tool with no MCP prefix is not on the list" || bad "(h9) a bare getJiraIssue was allowed"
list() { bash "$HOOK" --list "$1" < /dev/null | tr -s ' \n' '\n' | sort | tr '\n' ' '; }
words() { tr ' ' '\n' <<<"$1" | sort | tr '\n' ' '; }
[ "$(list jira)" = "$(words "$JIRA_READS")" ] && [ "$(list figma)" = "$(words "$FIGMA_READS")" ] && [ "$(list jira,figma)" = "$(words "$JIRA_READS $FIGMA_READS")" ] \
  && ok "(h9) --list prints the reads of each family that it allows" || bad "(h9) --list: jira '$(list jira)' figma '$(list figma)' both '$(list jira,figma)'"
said=""
for i in "Edit $(file_in "$WT/.claude/NOTES.md")" "Write $(file_in "$WT/.claude/settings.json")" "Bash $(bash_in "chmod +x sub/a.sh")" "Bash $(bash_in "ls /")"; do
  said="$said$(jq -cn --arg t "${i%% *}" --argjson i "${i#* }" --arg cwd "$WT" '{cwd:$cwd,tool_name:$t,tool_input:$i}' | bash "$HOOK" --mcp jira)"
done
[ -z "$said" ] && ok "(h9) with no worktree an edit, a write, a chmod and a lookup get no answer" || bad "(h9) decided without a worktree: $said"
expect_allow "(h9) a worktree with no --mcp still answers as before" Write "$(file_in "$WT/.claude/NOTES.md")"
for t in getJiraIssue listJiraIssueComments purge__; do
  expect_deny "(h9) with no --mcp an MCP tool is not granted: $t" "$NOTGRANTED" "mcp__acme__$t" '{}' "mcp__acme__$t"
done

echo "== (h11) --reads: the blind sessions' Read, Grep and Glob stay in the folders it is given =="
# The input is the PreToolUse one of the same page; a hook that exits 2 blocks the call and its stderr is the reason
COPY="$T/blind [1]/tree"; NOTES="$T/blind [1]/scratch"; mkdir -p "$COPY/src" "$NOTES" "$T/blind [1]/tree-2"; echo x > "$COPY/src/a.ts"
ln -s "$MAIN" "$COPY/out"; ln -s src "$COPY/in"; ln -s loop "$COPY/loop"
reads() { # reads <tool> <tool_input-json> [<cwd>]: RC and WHY
  WHY="$(jq -cn --arg t "$1" --argjson i "$2" --arg cwd "${3-$COPY}" '{session_id:"s1",cwd:$cwd,permission_mode:"acceptEdits",hook_event_name:"PreToolUse",tool_name:$t,tool_input:$i}' | bash "$HOOK" --reads "$COPY" "$NOTES" 2>&1)"; RC=$?
}
at() { jq -cn --arg k "$1" --arg v "$2" '{pattern:"x"} + {($k):$v}'; }   # at <field> <value>: a tool input with that field
while IFS='|' read -r t k v; do
  reads "$t" "$(at "$k" "$v")"; [ "$RC" -eq 0 ] && [ -z "$WHY" ] && ok "(h11a) $t ${v#"$T/"} is left to the allowlist" || bad "(h11a) $t $k=$v: rc=$RC $WHY"
done <<EOF
Read|file_path|$COPY/src/a.ts
Read|file_path|src/a.ts
Read|file_path|$NOTES/verdict.md
Read|file_path|$COPY/src/../src/a.ts
Read|file_path|in/a.ts
Read|file_path|src/app/[id]/(group)/a b.tsx
Grep|path|$COPY
Grep|path|src
Grep|pattern|^/etc|~|\.\.
Grep|glob|*.{ts,tsx}
Glob|pattern|**/*.ts
Glob|pattern|src/a.ts
Glob|pattern|src/{a,b}/*.js
Glob|pattern|$COPY/src/**
Glob|path|$NOTES
EOF
while IFS='|' read -r t k v; do
  reads "$t" "$(at "$k" "$v")"; [ "$RC" -eq 2 ] && [[ "$WHY" == *'only the files of its copy'* ]] && ok "(h11b) $t ${v#"$T/"} is blocked" || bad "(h11b) $t $k=$v: rc=$RC $WHY"
done <<EOF
Read|file_path|$MAIN/x
Read|file_path|/etc/hosts
Read|file_path|$COPY/../../main/x
Read|file_path|../tree-2/x
Read|file_path|$COPY-2/x
Read|file_path|out/x
Read|file_path|loop
Read|file_path|~/x
Read|file_path|
Grep|path|$MAIN
Grep|path|..
Grep|path|out
Grep|path|~
Glob|path|$MAIN
Glob|pattern|$MAIN/**
Glob|pattern|/*/hosts
Glob|pattern|../**
Glob|pattern|src/../../x
Glob|pattern|{/etc/hosts,x}
Glob|pattern|{..,x}/y
Glob|pattern|out/*
Glob|pattern|$COPY/out/*
Glob|pattern|$COPY//etc/../../../main/*
Glob|pattern|~/*
EOF
# a no-break space as its two bytes: bash 3.2 has no \u
for v in ' /etc/hosts' $'\xc2\xa0/etc/hosts' $'/etc/hosts\n' $'src/a.ts\n'; do
  reads Read "$(at file_path "$v")"; [ "$RC" -eq 2 ] && ok "(h11c) a path with white space at an end is blocked: $(tr '\n' '$' <<<"$v")" || bad "(h11c) '$v': rc=$RC"
done
reads Grep '{"pattern":"x"}'; [ "$RC" -eq 0 ] && ok "(h11d) a search with no path in the session's folder" || bad "(h11d) rc=$RC $WHY"
reads Grep '{"pattern":"x"}' "$MAIN"; A=$RC; reads Glob '{"pattern":"*"}' "$MAIN"; [ "$A$RC" = 22 ] && ok "(h11d) a search with no path in another folder is blocked" || bad "(h11d) rc=$A,$RC"
reads Read '{"file_path":["/etc/hosts"]}'; A=$RC; reads Read '{"file_path":"a"}' ''; B=$RC; printf 'not json' | bash "$HOOK" --reads "$COPY" 2>/dev/null; C=$?; printf '{}' | bash "$HOOK" --reads 2>/dev/null; D=$?
[ "$A$B$C$D" = 2222 ] && ok "(h11e) an input that cannot be read, and a hook with no folder, block the call" || bad "(h11e) rc=$A,$B,$C,$D"
mkdir -p "$T/nojq"; for c in bash cat tr readlink; do ln -s "$(command -v "$c")" "$T/nojq/$c"; done
printf '{"cwd":"%s","tool_name":"Read","tool_input":{"file_path":"%s"}}' "$COPY" "$COPY/src/a.ts" | PATH="$T/nojq" bash "$HOOK" --reads "$COPY" 2>/dev/null; RC=$?
[ "$RC" -eq 2 ] && ok "(h11f) without jq every read is blocked" || bad "(h11f) rc=$RC"

echo "== (h6) no worktree or unreadable input: the hook says nothing, the flow proceeds unchanged =="
[ -z "$(printf '{}' | bash "$HOOK")" ] && [ -z "$(printf 'not json' | bash "$HOOK" "$WT")" ] && ok "(h6) silent" || bad "(h6) the hook decided without a worktree or on unreadable input"

echo
echo "lane-permission-hook-selftest: $PASS passed, $FAIL failed"
exit $((FAIL > 0))
