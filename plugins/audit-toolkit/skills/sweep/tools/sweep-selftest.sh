#!/usr/bin/env bash
# sweep-selftest.sh — drives sweep.mjs over fixture Claude directories. Every value that looks like a secret is
# built at run time, so no file of the repo holds one, and every name is made up.
#
# The two refusal shapes of `denied` below are the ones Claude Code 2.1.292 and later wrote on a tool_result line: a
# hook's denial carries {"decision":"reject","source":"hook","reasonType":"hook","reasonCode":"hook:PermissionRequest"}
# and "toolDenialKind":"permission-rule"; an older line carries the kind alone. A deny rule's denial was recorded as
# {"decision":"reject","source":"config","reasonType":"rule","ruleSource":"userSettings","reasonCode":"rule:userSettings"}.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SWEEP="$HERE/sweep.mjs"
command -v node >/dev/null 2>&1 || { echo "sweep selftest: node is not on PATH"; exit 1; }
T="$(mktemp -d "${TMPDIR:-/tmp}/sweep-selftest.XXXXXX")" || exit 2
trap 'rm -rf "$T"' EXIT
T="$(cd "$T" && pwd)" # a TMPDIR that ends in a slash gives a path that node would print in another form
export HOME="$T/home"; mkdir -p "$HOME"; unset CLAUDE_CONFIG_DIR
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }
is()  { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: got '$2', want '$3'"; fi; }
has() { if grep -qF -- "$3" "$2" 2>/dev/null; then ok "$1"; else bad "$1: no '$3' in ${2##*/}"; fi; }
hasnt() { if grep -rqF -- "$3" "$2" 2>/dev/null; then bad "$1: found '$3'"; else ok "$1"; fi; }

# --- fixtures ---------------------------------------------------------------------------------------------------
CWD=/Users/dev/code/acme-shop; C=""; F=""; SID=""; TS=""; R=""; RC=0
dir() { C="$T/$1"; mkdir -p "$C/projects/p"; }
ago() { jq -nr --arg d "$1" 'now - ($d | tonumber) * 86400 | todate'; }
sess() { SID="$1"; F="$C/projects/p/$1.jsonl"; TS="$(ago "${2:-1}")"; }
agent() { F="$C/projects/p/$SID/subagents/agent-$1.jsonl"; mkdir -p "${F%/*}"; }
line() { jq -cn --arg s "$SID" --arg t "$TS" --arg c "$CWD" --argjson x "$1" '{sessionId: $s, timestamp: $t, cwd: $c} + $x' >> "$F"; }
typed() { line "$(jq -n --arg t "$1" '{type: "user", message: {role: "user", content: $t}}')"; }
slash() { typed "<command-message>$1</command-message>
<command-name>/$1</command-name>
<command-args>${2:-}</command-args>"; }
says() { line "$(jq -n --arg t "$1" --arg i "m-$RANDOM$RANDOM" '{type: "assistant", message: {id: $i, content: [{type: "text", text: $t}]}}')"; }
call() { line "$(jq -n --arg i "$1" --arg n "$2" --argjson in "$3" '{type: "assistant", message: {id: ("m-" + $i), content: [{type: "tool_use", id: $i, name: $n, input: $in}]}}')"; }
result() { # result <call id> <text> <is_error> [extra line fields]
  local more="${4:-}"; [ -n "$more" ] || more='{}'
  line "$(jq -n --arg i "$1" --arg t "$2" --argjson e "$3" --argjson x "$more" '{type: "user", message: {role: "user", content: [{type: "tool_result", tool_use_id: $i, content: $t, is_error: $e}]}} + $x')"
}
bash_call() { call "$1" Bash "$(jq -n --arg c "$2" '{command: $c}')"; }
named() { line "$(jq -n --arg n "$1" '{type: "custom-title", customTitle: $n}')"; }
HOOK_NO='{"toolDenialKind":"permission-rule","permissionDecision":{"decision":"reject","source":"hook","reasonType":"hook","reasonCode":"hook:PermissionRequest"}}'
KIND_NO='{"toolDenialKind":"permission-rule"}'
USER_NO='{"toolDenialKind":"user-rejected","permissionDecision":{"decision":"reject","source":"user_reject"}}'
sweep() { CLAUDE_CONFIG_DIR="$C" node "$SWEEP" "$@" > "$T/out" 2> "$T/err"; RC=$?; R=""; for d in "$C"/second-shift/sweeps/2*/; do [ -d "$d" ] && R="${d%/}"; done; }
d() { jq -r "$2" "$R/digests/$1.json" 2>/dev/null; }
standin() { jq -r --arg n "$1" 'to_entries[] | select(.value == $n) | .key' "$C/second-shift/sweeps/key.json"; }
RULE_NO='{"toolDenialKind":"permission-rule","permissionDecision":{"decision":"reject","source":"config","reasonType":"rule","ruleSource":"userSettings","reasonCode":"rule:userSettings"}}'
denied() { bash_call "$1" "$2"; result "$1" "${4:-no}" true "${3:-$HOOK_NO}"; } # denied <call id> <command> [line fields] [text]
report() { CLAUDE_CONFIG_DIR="$C" node "$SWEEP" report "${1-$R}" > "$T/out" 2> "$T/err"; RC=$?; }
cand() { jq -r "$1" "$R/candidates.json"; }
list_of() { cand "[.candidates[] | select(.detector == \"$1\") | \"\(.key) \(.real)\"] | sort | join(\" | \")"; }
hist() { jq -r "$1" "$C/second-shift/sweeps/history.json"; }
id_of() { cand ".forReport.problems[] | select(.key == \"$1\") | .id"; }
rulings() { printf '%s\n' "$1" > "$R/rulings.json"; }
ruling() { # ruling <problem> <status> [issue] [cause]
  jq -cn --arg p "$1" --arg s "$2" --argjson i "${3:-null}" --arg c "${4:-a cause}" '{problem: $p, status: $s, basis: "measured", cause: $c} + (if $i then {issue: $i} else {} end)'
}
rule_all() { rulings "$(jq -c '[.candidates[] | {problem, status: "open", basis: "inferred", cause: "a cause"}]' "$R/candidates.json")"; report; }
# col <problem> <column>: 1 severity, 2 what, 3 mark, 4 status, 5 basis, 6 cause, 8 real, 9 benchmark, 10 issue, 11 pointers, 12 first date, 13 last date, 14 versions
col() { grep "^| $1 |" "$R/report.md" | cut -d'|' -f"$(($2 + 2))" | sed 's/^ //; s/ $//'; }

# The answers have the shape that `gh issue view 1675 --repo manoldonev/second-shift --json state,stateReason,closedAt`
# printed: {"closedAt":"2026-12-25T10:44:48Z","state":"CLOSED","stateReason":"COMPLETED"}. An issue with no file fails.
# The list has the shape that `gh issue list --repo manoldonev/second-shift --state all --json number,title,state,body`
# printed: [{"body":"The install-topology ...\n\nRun: ...","number":1734,"state":"OPEN","title":"install-topology ..."}].
mkdir -p "$T/bin" "$T/gh"
cat > "$T/bin/gh" <<EOF
#!/bin/sh
if [ "\$*" = "issue list --repo manoldonev/second-shift --state all --limit 5000 --json number,title,state,body" ]; then
  [ -z "\$GH_HANGS" ] || exec sleep 90
  cat "$T/gh/list" 2>/dev/null; exit
fi
[ "\$1 \$2 \$4 \$5" = "issue view --repo manoldonev/second-shift" ] || exit 1
[ "\$3" = 99 ] && exec sleep 60
cat "$T/gh/\$3" 2>/dev/null
EOF
chmod +x "$T/bin/gh"; export PATH="$T/bin:$PATH"
issue() { jq -cn --arg s "$2" --arg r "$3" --arg t "$4" '{closedAt: (if $t == "" then null else $t end), state: $s, stateReason: $r}' > "$T/gh/$1"; }

# The patterns step runs from a plugin cache, as an installed plugin does. design-toolkit is not installed in it.
CACHE="$T/cache/second-shift"; PATTERNS="$CACHE/audit-toolkit/20.1.0/skills/sweep/tools/sweep.mjs"
mkdir -p "${PATTERNS%/*}" "$CACHE"/dev-pipeline/19.7.0/skills/run "$CACHE"/dev-pipeline/19.11.0/skills/run "$CACHE"/{review-toolkit,intake-toolkit,second-shift}/20.1.0
cp "$SWEEP" "$PATTERNS"; for v in 19.7.0 19.11.0; do printf 'one\ntwo\nthree\n' > "$CACHE/dev-pipeline/$v/skills/run/run.sh"; done
Q="cart broke again"
talk() { # talk <session> [days ago]: the words differ in each session, so that they are no repeated request
  sess "$1" "${2:-1}"; slash dev-pipeline:run; typed "In $1: The cart broke again
and the plan went missing"
}
patterns() { CLAUDE_CONFIG_DIR="$C" node "$PATTERNS" patterns "$@" > "$T/out" 2> "$T/err"; RC=$?; }
check() { patterns check "$1" "${2:-$R}"; }
notes_of() { # notes_of <JSON: session -> quotes>: the files of all readers, with an empty list for each other session
  local l n; for l in "$R"/patterns/list-*.txt; do
    n="${l##*list-}"; jq -Rn --argjson q "$1" '[inputs | (split("/") | last) as $f | {file: $f, notes: [($q[$f | rtrimstr(".json")] // [])[] | {what: "it broke", quote: .}]}]' "$l" > "$R/patterns/notes-${n%.txt}.json"
  done
}
prepared() { patterns; notes_of '{}'; check notes; }
pt() { # pt <name> <known id, or -> <session=quote>...
  local name="$1" known="$2"; shift 2
  jq -cn --arg n "$name" --arg k "$known" '{name: $n, what: "what it is", cause: "a guess", basis: "inferred", fix: "a fix", sessions: [$ARGS.positional[] | index("=") as $i | {file: "\(.[:$i]).json", quote: .[$i + 1:]}]}
    + (if $k == "-" then {} else {known: $k} end)' --args "$@"
}
vd() { # vd <id> <holds> <status> [proof] [issue] [cause]
  jq -cn --arg p "$1" --arg h "$2" --arg s "$3" --arg f "${4:-}" --argjson i "${5:-null}" --arg c "${6:-the cause}" \
    '{pattern: $p, holds: $h, why: "a reason", cause: $c, basis: "measured", status: $s} + (if $f == "" then {} else {proof: $f} end) + (if $i then {issue: $i} else {} end)'
}
list_in() { local f="$1"; shift; printf '%s\n' "$@" | jq -s . > "$R/patterns/$f.json"; }
grouped() { list_in patterns "$@"; check patterns; }
judged() { list_in verdicts "$@"; check verdicts; }
to_check() { jq -r "$1" "$R/patterns/to-check.json"; }
pid() { to_check ".patterns[] | select(.name == \"$1\") | .id"; }
part() { sed -n "/^## $1/,/^## /p" "$R/patterns.md"; } # part <heading of patterns.md>
# pcol <pattern> <column>: 1 name, 3 mark, 4 status, 5 holds, 6 cause, 9 quote, 10 sessions, 11 proof, 12 issue
pcol() { grep "^| $1 |" "$R/patterns.md" | cut -d'|' -f"$(($2 + 2))" | sed 's/^ //; s/ $//'; }

echo "sweep selftest:"

# The time limit of the list of issues takes 60 seconds to pass, so this case runs beside the others too.
dir p-hangs; talk h-1; talk h-2; sweep; prepared; list_in patterns "$(pt "Cart breaks" - "h-1=$Q" "h-2=$Q")"
(
  FROM=$SECONDS; GH_HANGS=1 CLAUDE_CONFIG_DIR="$C" node "$PATTERNS" patterns check patterns "$R" > /dev/null 2>&1; CODE=$?
  echo "$CODE $((SECONDS - FROM)) $(to_check .issues)" > "$T/list-hung"
) &
LIST_HANGS=$!

# The time limit of a tracker call takes 10 seconds to pass, so this case runs beside the others.
dir hangs; sess g-1; slash dev-pipeline:run; denied a1 "git push"; sweep; ID="$(cand '.candidates[0].problem')"; rulings "[$(ruling "$ID" ticketed 99)]"
(
  FROM=$SECONDS; CLAUDE_CONFIG_DIR="$C" node "$SWEEP" report "$R" > /dev/null 2>&1; CODE=$?
  echo "$CODE $((SECONDS - FROM)) $(col "$ID" 10)" > "$T/hung"
) &
HANGS=$!

# --- start kinds and the fields of a digest -----------------------------------------------------------------------
dir fields
sess s-slash
line '{"type":"queue-operation","operation":"enqueue","content":"and run the tests"}'
slash intake-toolkit:intake 42
line '{"type":"user","isMeta":true,"gitBranch":"main","version":"2.1.300","message":{"role":"user","content":[{"type":"text","text":"Base directory for this skill: /Users/dev/.claude/plugins/cache/second-shift/intake-toolkit/9.1.0/skills/intake"}]}}'
says "Reading the ticket."
bash_call t1 "ls missing"; result t1 "ls: missing: No such file or directory" true
call t2 AskUserQuestion '{"questions":[{"question":"Which store?"}]}'
result t2 "answered" false '{"toolUseResult":{"answers":{"Which store?":"The small one"}}}'
call t3 AskUserQuestion '{"questions":[{"question":"Still there?"}]}'
result t3 "timed out" false '{"toolUseResult":{"answers":{"Still there?":"A default"},"afkTimeoutMs":60000}}'
bash_call t4 "git push"; result t4 "hook said no" true "$HOOK_NO"
bash_call t5 "git tag"; result t5 "The user does not want this" true "$USER_NO"
typed "[Request interrupted by user for tool use]"
typed "and run the tests"
typed "<task-notification>done</task-notification>"
says "Working."
typed "[Request interrupted by user]"
typed "carry on"
says "All of it is done."
agent a77; bash_call u1 "cat x"; result u1 "cat: x: No such file" true
sess s-skill; typed "review my change"; call k1 Skill '{"skill":"review-toolkit:review-lead"}'; says "Reviewed."
for i in 1 2; do line '{"type":"user","uuid":"u-1","message":{"role":"user","content":"a line that a resume repeats"}}'; done
sess s-spawn; named "42-build-1-1"; typed "Implement ticket 42 of this repository."; says "Pushed."
sess s-bare; line '{"type":"custom-title","customTitle":"42-review-1"}'
sess s-sweep; slash audit-toolkit:sweep 7; says "Here is what went wrong."
sess s-patterns; slash audit-toolkit:patterns 20; slash audit-toolkit:sweep; says "Here are the patterns."
sess s-other; typed "hello"; says "Hi."
sweep
is "a sweep exits 0" "$RC" 0
is "a slash command starts a session" "$(d s-slash '"\(.started.how) \(.started.what)"')" "slash command intake-toolkit:intake"
is "a Skill call starts a session" "$(d s-skill '"\(.started.how) \(.started.what)"')" "Skill call review-toolkit:review-lead"
is "a line that a resume repeats counts once" "$(d s-skill '[.said[].text] | join(" | ")')" "review my change | a line that a resume repeats"
is "a spawned session is found by its name" "$(d s-spawn '"\(.started.how) \(.started.what)"')" "spawned build"
is "the plugin version comes from the install path" "$(d s-slash '.pluginVersions | tojson')" '{"intake-toolkit":["9.1.0"]}'
is "turns and tool counts" "$(d s-slash '"\(.turns) \(.tools | tojson)"')" '8 {"Bash":4,"AskUserQuestion":2}'
is "the operator's words, each once" "$(d s-slash '[.said[] | "\(.kind): \(.text)"] | join(" | ")')" \
  "queued: and run the tests | command: /intake-toolkit:intake ticket-1 | answer: Which store? → The small one | typed: carry on"
is "an operator's no and its marker are one interrupt" "$(d s-slash '[.interrupts[].text] | join(" | ")')" "The user does not want this | [Request interrupted by user]"
is "tool errors, the subagent's too" "$(d s-slash '[.toolErrors[] | "\(.tool): \(.text)"] | join(" | ")')" "Bash: ls: missing: No such file or directory | Bash: cat: x: No such file"
is "a denial with its reason" "$(d s-slash '[.denials[] | "\(.reason) \(.shape)"] | join(" | ")')" "hook:PermissionRequest git push"
is "the first prompt and the final text" "$(d s-slash '"\(.firstPrompt) / \(.finalText)"')" "/intake-toolkit:intake ticket-1 / All of it is done."
is "nobody typed a spawned session's prompt" "$(d s-spawn '"\(.said | length) \(.firstPrompt)"')" "0 Implement ticket 42 of this repository."
is "a missing field reads unknown" "$(d s-bare '[.branch, .claudeVersion, .pluginVersions, .turns, .firstPrompt, .finalText] | unique | join(",")')" unknown
if [ -e "$R/digests/s-sweep.json" ] || [ -e "$R/digests/s-patterns.json" ] || [ -e "$R/digests/s-other.json" ]; then bad "a session with only audit-toolkit, or with no second-shift skill, has a digest"; else ok "a session with only audit-toolkit, or with no second-shift skill, has no digest"; fi
rule_all
has "the report counts the sessions of audit-toolkit apart" "$R/report.md" "Sessions matched: 4 (4 real, 0 benchmark). Left out, because they ran only audit-toolkit: 2."
is "a subagent's pointer names the agent" "$(d s-slash '.toolErrors[1].at')" "s-slash agent a77 line 2"
is "no pointer is a file path" "$(d s-slash '[.. | .at? // empty | select(test("^s-slash( agent a77)? line [0-9]+$") | not)] | length')" 0

dir voices; sess s-voices
line '{"type":"queue-operation","operation":"enqueue","content":"/dev-pipeline:run 42"}'
line '{"type":"user","promptSource":"sdk","message":{"role":"user","content":"<command-name>/dev-pipeline:run</command-name><command-args>42</command-args>"}}'
line '{"type":"user","promptSource":"system","message":{"role":"user","content":"a prompt of the harness"}}'
line '{"type":"user","origin":{"kind":"agent"},"message":{"role":"user","content":"a prompt of another agent"}}'
for t in '<agent-message from=\"a1\">done</agent-message>' '<cross-session-message>hi</cross-session-message>' '[Cross-session message] hi'; do
  line "{\"type\":\"queue-operation\",\"operation\":\"enqueue\",\"content\":\"$t\"}"
done
line '{"type":"attachment","attachment":{"type":"queued_command","prompt":"<agent-message from=\"a1\">done</agent-message>"}}'
line '{"type":"attachment","attachment":{"type":"queued_command","prompt":"<agent-message from=\"a2\">never enqueued</agent-message>"}}'
line '{"type":"queue-operation","operation":"enqueue","content":"Implement it"}'
line '{"type":"attachment","promptSource":"sdk","attachment":{"type":"queued_command","prompt":"Implement it"}}'
line '{"type":"attachment","promptSource":"sdk","attachment":{"type":"queued_command","prompt":"Implement it, never enqueued"}}'
line '{"type":"queue-operation","operation":"enqueue","content":"check the cart"}'
line '{"type":"user","promptSource":"typed","message":{"role":"user","content":"and the shop"}}'
sweep
is "only what the operator typed or queued counts as the operator's words" "$(d s-voices '[.said[] | "\(.kind): \(.text)"] | join(" | ")')" "queued: check the cart | typed: and the shop"
is "the prompt of a script still starts the session" "$(d s-voices '"\(.started.what) \(.firstPrompt)"')" "dev-pipeline:run /dev-pipeline:run ticket-1"

dir interrupts
sess s-stop; slash dev-pipeline:run
bash_call t1 "git tag"; result t1 "No, use a branch" true "$USER_NO"
says "I use a branch."
typed "[Request interrupted by user]"
bash_call t2 "git tag"; result t2 "Not that one" true "$USER_NO"
typed "look again"
typed "[Request interrupted by user]"
sweep
is "an interrupt after an earlier refusal counts on its own" "$(d s-stop '[.interrupts[].text] | join(" | ")')" \
  "No, use a branch | [Request interrupted by user] | Not that one | [Request interrupted by user]"

# --- masking, one case for each kind --------------------------------------------------------------------------------
dir secrets
sess s-secrets; slash dev-pipeline:build
# plant <label> <text before> <value> <text after> <the masked form>
X=Zq8Zq8Zq8Zq8Zq8Zq8Zq8Zq8Zq8Zq8Zq8Zq8; P=0; LABELS=(); VALUES=(); FORMS=()
plant() { P=$((P+1)); LABELS+=("$1"); VALUES+=("$3"); FORMS+=("$5"); typed "plant$P $2$3$4"; }
plant "a GitHub token" "use " "gh""p_$X" " here" "use [masked token] here"
plant "a GitHub fine-grained token" "use " "github_""pat_$X" " here" "use [masked token] here"
plant "a GitLab token" "use " "gl""pat-$X" " here" "use [masked token] here"
plant "a model API key" "use " "sk""-ant-$X" " here" "use [masked token] here"
plant "a payment key" "use " "sk_""live_$X" " here" "use [masked token] here"
plant "a Slack token" "use " "xo""xb-$X" " here" "use [masked token] here"
plant "an AWS key id" "use " "AK""IAZQ8ZQ8ZQ8ZQ8ZQ8Z" " here" "use [masked token] here"
plant "a Google key" "use " "AI""za$X" " here" "use [masked token] here"
plant "an npm token" "use " "np""m_$X" " here" "use [masked token] here"
plant "a Figma token" "use " "fi""gd_$X" " here" "use [masked token] here"
plant "an Atlassian token" "use " "ATA""TT$X" " here" "use [masked token] here"
plant "a webhook secret" "use " "wh""sec_$X" " here" "use [masked token] here"
plant "a Slack app token" "use " "xa""pp-$X" " here" "use [masked token] here"
plant "a Slack webhook" "post https://" "hooks.slack"".com/services/T0/B0/$X" " here" "post https://[masked token] here"
plant "a Google access token" "use " "ya""29.$X" " here" "use [masked token] here"
plant "a PyPI token" "use " "py""pi-$X" " here" "use [masked token] here"
plant "a Hugging Face token" "use " "h""f_$X" " here" "use [masked token] here"
plant "a DigitalOcean token" "use " "dop""_v1_0a1b2c3d0a1b2c3d0a1b2c3d" " here" "use [masked token] here"
plant "a SendGrid key" "use " "S""G.$X.$X" " here" "use [masked token] here"
plant "a signed web token" "use " "ey""J$X.$X.$X" " here" "use [masked token] here"
plant "a bearer header" "send Bearer " "$X" " here" "send Bearer [masked token] here"
plant "a basic header" "send Basic " "$X" " here" "send Basic [masked token] here"
PEM="$(printf -- '-----%s RSA PRIVATE %s-----\n' BEGIN KEY; echo "$X"; printf -- '-----%s RSA PRIVATE %s-----' END KEY)"
plant "a private key" "file " "$PEM" " here" "file [masked private-key] here"
plant "a password in a URL" "open postgres://" "admin:hunt3r" "@db.test:5432/x" "open postgres://[masked url-password]@db.test:5432/x"
plant "an email address" "ask " "jo.doe+qa@mail.test" " now" "ask [masked email] now"
plant "an assignment" "DB_PASSWORD=" "hunt,3r;x" " next" "DB_PASSWORD=[masked secret]"
plant "a value of more words" "DB_PASSWORD=" "hunt it 3r" "
next line" "DB_PASSWORD=[masked secret]
next line"
plant "a quoted value with a quote in it" "client_secret: " '"hunt\"3r x"' " next" "client_secret: [masked secret] next"
plant "a value of joined quoted parts" "client_secret=" "'hunt'\\''3r'" " next" "client_secret=[masked secret]"
plant "a JSON field" '{"accessToken": ' '"hunt 3r"' ', "count": 2}' '{"accessToken": [masked secret], "count": 2}'
plant "a JSON field in a string" '{\"api_key\": ' '\"hunt \\\"3r\"' ', \"count\": 2}' '{\"api_key\": [masked secret], \"count\": 2}'
plant "an authorization field" "authorization: " "Token hunt3r-9" " next" "authorization: [masked secret]"
plant "an authorization field with another scheme" "Authorization: " "ApiKey hunt3r" " next" "Authorization: [masked secret]"
plant "a flag" "cli --db-password " "hunt3r" " next" "cli --db-password [masked secret] next"
plant "a sentence" "the password is " "hunt3r" " ok" "the password is [masked secret]"
plant "a sentence with a colon" "the password is: " "hunt3r" " ok" "the password is: [masked secret]"
plant "a sentence with an equals sign" "the token is = " "hunt3r" " ok" "the token is = [masked secret]"
plant "a sentence with a name in code marks" "the \`password\` is " "hunt3r" " ok" "the \`password\` is [masked secret]"
plant "a hash arrow" "secret => " "hunt3r" " ok" "secret => [masked secret]"
plant "a short declaration" "token := " "hunt3r" " ok" "token := [masked secret]"
plant "a comparison" "token == " "hunt3r" " ok" "token == [masked secret]"
plant "a secret name with a space" "my API key is " "hunt3r" " ok" "my API key is [masked secret]"
plant "a field name with a space" "Access key: " "hunt3r" " ok" "Access key: [masked secret]"
plant "a bold field name" "**Password:** " "hunt3r" " ok" "**Password:** [masked secret]"
plant "a bold field name before the colon" "**Client key**: " "hunt3r" " ok" "**Client key**: [masked secret]"
plant "an XML element" "<dbPassword>" "hunt 3r" "</dbPassword>" "<dbPassword>[masked secret]</dbPassword>"
plant "a netrc line" "login jo password " "hunt3r" " next" "login jo password [masked secret] next"
plant "a curl login" "curl -u " "jo:hunt3r" " next" "curl -u [masked secret] next"
plant "a cookie" "Cookie: " "sid=hunt3r; b=2" "" "Cookie: [masked cookie]"
plant "a quoted value over more lines" "SIGNING_KEY=" '"hunt
q8 3r"' "
next line" "SIGNING_KEY=[masked secret]
next line"
plant "a single-quoted value over more lines" "SIGNING_KEY=\$" "'hunt
3r'" " next" "SIGNING_KEY=[masked secret] next"
plant "a JSON field over more lines, in a string" '{\"api_key\": ' '\"hunt
3r\"' ', \"count\": 2}' '{\"api_key\": [masked secret], \"count\": 2}'
plant "a value in triple quotes" "password = " '"""hunt "a" b
3r"""' " next" "password = [masked secret] next"
plant "joined quoted parts over more lines" "client_secret=" "'hunt'\\''a
3r'" " next
next line" "client_secret=[masked secret]
next line"
plant "a value in code marks over more lines" "the password is " '`hunt
3r`' " ok
next line" "the password is [masked secret]
next line"
plant "a flag with a quoted value over more lines" "cli --db-password " '"hunt
3r"' " next" "cli --db-password [masked secret] next"
plant "a quoted value with no closing quote" "SIGNING_KEY=" '"hunt
q8

3r' "" "SIGNING_KEY=[masked secret]"
plant "a flag with no closing quote" "cli --db-password " "'hunt
3r" "" "cli --db-password [masked secret]"
bash_call e1 "x"; result e1 "bad key gh""p_$X" true
bash_call e2 "x"; result e2 "no: gh""p_$X" true "$HOOK_NO"
says "The key gh""p_$X is dead."
ask() { # ask <call id> <questions> <the result's fields>
  call "$1" AskUserQuestion "{\"questions\":$2}"; result "$1" "answered" false "{\"toolUseResult\":$3}"
}
ask q1 '[{"question":"What is the staging DB password?"}]' '{"answers":{"What is the staging DB password?":"hunt3r"}}'
ask q2 '[{"question":"What do I use?","header":"API key"}]' '{"answers":{"What do I use?":"hunt3r"}}'
ask q3 '[{"question":"Which token do I use?"}]' '{"answers":{},"response":"take hunt3r"}'
ask q4 '[{"question":"Do I start pass 1?"}]' '{"answers":{"Do I start pass 1?":"Yes"}}'
sweep
is "an answer is masked when its question names a secret" "$(d s-secrets '[.said[] | select(.kind == "answer") | .text] | join(" | ")')" \
  "What is the staging DB password? → [masked secret] | What do I use? → [masked secret] | [masked secret] | Do I start pass 1? → Yes"
i=0
while [ "$i" -lt "$P" ]; do
  got="$(d s-secrets "[.said[] | select(.text | startswith(\"plant$((i+1)) \")) | .text][0]")"
  case "$got" in *"${VALUES[$i]}"*) bad "${LABELS[$i]}: the value is in the digest" ;;
    "plant$((i+1)) ${FORMS[$i]}") ok "${LABELS[$i]} is masked" ;; *) bad "${LABELS[$i]}: got '$got', want '${FORMS[$i]}'" ;; esac
  i=$((i+1))
done
is "secrets are masked in errors, denials and the final text" "$(d s-secrets '"\(.toolErrors[0].text) / \(.denials[0].text) / \(.finalText)"')" "bad key [masked token] / no: [masked token] / The key [masked token] is dead."
hasnt "no planted value is in the output" "$C/second-shift" "$X"
hasnt "no planted password is in the output" "$C/second-shift" "3r"

# --- names -----------------------------------------------------------------------------------------------------------
dir names
N=4417; K="SHOP-"88; ONE="AC-"1
CWD=/Users/dev/code/acme-shop-worktrees/$N
sess s-hub; named "$N-build-1-1"
line "$(jq -n --arg b "claude/acme-shop-$N" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
typed "Build it."
bash_call g1 "git remote -v"; result g1 "origin	git@github.com:Zentria/acme-shop.git (fetch)" false
line "$(jq -n --argjson n "$N" '{type: "pr-link", prNumber: $n, prRepository: "Zentria/widgets-api", prUrl: "https://github.com/Zentria/widgets-api/pull/\($n)"}')"
typed "acme-shop of Zentria and WIDGETS-API: fix #$N, see https://github.com/Zentria/acme-shop/issues/$N on claude/acme-shop-$N"
typed "then /dev-pipeline:run $N and /second-shift:doctor for $ONE, docs/plans/acme-shop-$N-decisions.md
ticket 42 stays"
typed "see https://github.com/manoldonev/second-shift/blob/main/README.md in second-shift"
bash_call g2 "acme-shop deploy"; result g2 "no" true "$HOOK_NO"
agent b12; bash_call g3 "x"; result g3 "acme-shop broke" true
CWD=/Users/dev/code/app
sess s-jira
line "$(jq -n --arg b "feat/$K-cart" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
slash intake-toolkit:intake "$K"
typed "$K at https://zentra-team.atlassian.net/browse/$K: edit /Users/dev/code/app/src/x.ts, the app stays"
CWD=/Users/dev/code/acme-shop
sweep; rule_all
for n in acme-shop Zentria widgets-api zentra-team "$N" "$K"; do
  if grep -rqiF -- "$n" "$R"; then bad "the name $n is in the digest or the report"; else ok "the name $n is in neither the digest nor the report"; fi
done
REPO="$(standin acme-shop)"; ORG="$(standin Zentria)"; WID="$(standin widgets-api)"; NUM="$(standin "#$N")"; KEY="$(standin "$K")"; APP="$(standin app)"
is "each name has its stand-in" "$(d s-hub '.said[0].text')" "$REPO of $ORG and $WID: fix #$NUM, see https://github.com/$ORG/$REPO/issues/$NUM on claude/$REPO-$NUM"
is "a command and a plain id stay readable" "$(d s-hub '.said[1].text')" "then /dev-pipeline:run $NUM and /second-shift:doctor for $ONE, docs/plans/$REPO-$NUM-decisions.md
ticket 42 stays"
is "second-shift is not masked" "$(d s-hub '.said[2].text')" "see https://github.com/manoldonev/second-shift/blob/main/README.md in second-shift"
is "the fields for the repo, the branch and the name" "$(d s-hub '"\(.repo) \(.branch) \(.name)"')" "$REPO claude/$REPO-$NUM $NUM-build-1-1"
is "a repo named with a common word is masked in a path only" "$(d s-jira '.said[1].text')" "$KEY at https://$(standin zentra-team).atlassian.net/browse/$KEY: edit ~/code/$APP/src/x.ts, the app stays"
is "a common word is masked in the repo field, and a key in the branch" "$(d s-jira '"\(.repo) \(.branch)"')" "$APP feat/$KEY-cart"
is "a command shape is masked in the digest" "$(d s-hub '.denials[0].shape')" "$REPO"
is "a name in a problem is no stand-in, which another key file would change" "$(col "$(id_of 'hook:PermissionRequest, [name]')" 11)" "s-hub line 11"
is "a pointer into a subagent" "$(d s-hub '.toolErrors[0].at')" "s-hub agent b12 line 2"
cp "$R/digests/s-hub.json" "$T/before.json"; cp "$C/second-shift/sweeps/key.json" "$T/key-before.json"
CWD=/Users/dev/code/aaa-first; sess s-aaa; slash dev-pipeline:run 9; typed "aaa-first is new"; CWD=/Users/dev/code/acme-shop
sweep
if cmp -s "$T/before.json" "$R/digests/s-hub.json"; then ok "a second sweep gives each name the same stand-in"; else bad "a second sweep changed the digest of the same session"; fi
is "the key file only grows" "$(jq -n --slurpfile a "$T/key-before.json" --slurpfile b "$C/second-shift/sweeps/key.json" '($b[0] | length) > ($a[0] | length) and ($b[0] + $a[0]) == $b[0]')" true
printf 'not json\n' > "$C/second-shift/sweeps/key.json"; BEFORE="$(find "$C" -type f | wc -l)"; sweep
is "a broken key file stops the sweep" "$RC $(find "$C" -type f | wc -l | tr -d ' ')" "1 $(echo "$BEFORE" | tr -d ' ')"

dir everyday
mkdir -p "$C/second-shift/sweeps"; echo '{"repo-1": "src", "org-1": "plugins", "org-2": "skills"}' > "$C/second-shift/sweeps/key.json"
CWD=/Users/dev/code/src; sess s-everyday; slash dev-pipeline:run
EVERYDAY="https://github.com/plugins/skills https://gitlab.com/use/read/set https://github.com/text/node_modules in ~/code/src/x and plugins/y"
typed "$EVERYDAY"
CWD=/Users/dev/code/acme-shop
typed "PASS: the cart opens
  PASS: the cart closes
pass: hunt3r
Pass: hunt3r
SMTP_PASS=hunt3r
the PASS: hunt3r"
sweep
is "an everyday word is no name, also when the key file holds it" "$(d s-everyday '"\(.repo) / \(.said[1].text)"')" "src / $EVERYDAY"
is "PASS: at the start of a line is a test result, and each other form names a password" "$(d s-everyday '.said[2].text')" "PASS: the cart opens
  PASS: the cart closes
pass: [masked secret]
Pass: [masked secret]
SMTP_PASS=[masked secret]
the PASS: [masked secret]"

dir nested; sess s-nested; slash dev-pipeline:run
denied n1 "glab mr list -R zent-one/zent-two/zent-three"
denied n2 "glab mr list --repo zent-four/zent-five/zent-six"
typed "zent-one zent-two zent-three zent-four zent-five zent-six"
sweep
is "each part of a nested repo name after -R and --repo is a name" "$(d s-nested '.said[1].text')" "$(for n in one two three four five six; do standin "zent-$n"; done | tr '\n' ' ' | sed 's/ $//')"
is "the last part is the repo" "$(standin zent-two | tr -d 0-9) $(standin zent-three | tr -d 0-9) $(standin zent-six | tr -d 0-9)" "org- repo- repo-"
hasnt "none of these names is in the digest or the candidates" "$R" "zent-"

dir copies; sess s-copies; slash dev-pipeline:run
FILES="cp -R parts/error/cart dist; ls -la -R parts/error; gh pr list && rm -R parts/cart
cp -R parts/error/cart dist, [\"gh pr list\",\"cp -R parts/error x\"], use \`gh pr list\` and \`cp -R parts/cart x\`
cp -R src/components/error dist
[\"gh pr list\", \"cp -R 'parts/error' x\"] {\\\"a\\\": \\\"gh pr list\\\", \\\"b\\\": \\\"cp -R parts/cart x\\\"}"
typed "$FILES"
typed "glab mr list --search 'a|b' --author \"\$(whoami | head)\" \\
  -R zent-one/zent-two/zent-three"
typed "gh pr view \$(git branch | head) -R zent-four/zent-five"
typed "Error: zent-one zent-two zent-three zent-four zent-five"
sweep
is "a file path after -R holds no name" "$(d s-copies '.said[1].text')" "$FILES"
is "a repo after -R is masked behind other arguments of gh and glab" "$(d s-copies '.said[4].text')" "Error: $(for n in one two three four five; do standin "zent-$n"; done | tr '\n' ' ' | sed 's/ $//')"

dir quotes
quoted_repo() { # quoted_repo <what> <session> <command>, which names the repo zent-<session>/zent-<session>x
  sess "$2"; slash dev-pipeline:run; typed "$3"; typed "zent-$2 zent-$2x"; QUOTED+=("$1"); SESSIONS+=("$2")
}
QUOTED=(); SESSIONS=()
quoted_repo "after an escaped double quote" q1 'gh pr comment 5 --body "say \"hi\"" -R zent-q1/zent-q1x'
quoted_repo "after an escaped single quote" q2 "gh pr comment 5 --body 'it'\\''s' --title Don\\'t -R zent-q2/zent-q2x"
quoted_repo "after a here-document with quotes" q3 "gh pr comment 5 --body \"\$(cat <<'EOF'
say \"hi\" (it's; a | b)
EOF
)\" -R zent-q3/zent-q3x"
quoted_repo "in a command inside a JSON text" q4 '{"command": "gh pr comment 5 --body \"hi\" -R \"zent-q4/zent-q4x\""}'
quoted_repo "in double quotes after --repo" q5 'glab mr list --repo "zent-q5/zent-q5x"'
quoted_repo "in single quotes after --repo=" q6 "gh pr list --repo='zent-q6/zent-q6x'"
quoted_repo "in single quotes after -R" q7 "gh pr list -R 'zent-q7/zent-q7x'"
quoted_repo "in double quotes after -R" q8 'glab mr list -R "zent-q8/zent-q8x"'
sweep
for i in "${!SESSIONS[@]}"; do
  q="${SESSIONS[$i]}"; is "a repo name ${QUOTED[$i]} is masked" "$(d "$q" '.said[2].text')" "$(standin "zent-$q") $(standin "zent-${q}x")"
done
hasnt "no quoted repo name is in the output of the sweep" "$R" "zent-"

dir folders
CWD="/Users/dev/code/Zentria Shop"; sess s-space; slash dev-pipeline:run
typed 'Zentria Shop: cd /Users/dev/code/Zentria\ Shop/src, projects/-Users-dev-code-Zentria-Shop/x'
CWD=/Users/dev/code/Café; sess s-accent; slash dev-pipeline:run; typed "$(printf 'Cafe\314\201 and Caf\303\251')"
CWD=/Users/dev/code/2048; sess s-digits; slash dev-pipeline:run; typed "cd /Users/dev/code/2048/src, 2048 files"
CWD=/Users/dev/code/app; sess s-colon; slash dev-pipeline:run
bash_call c1 "x"; result c1 "cd: /Users/dev/code/app: Permission denied, /Users/dev/code/app:rw, /app:run" true
sweep
SPACE="$(standin "Zentria Shop")"; ACCENT="$(standin Café)"; DIGITS="$(standin 2048)"; APP="$(standin app)"
is "a repo folder with a space is masked in each form" "$(d s-space '"\(.repo) / \(.said[1].text)"')" "$SPACE / $SPACE: cd ~/code/$SPACE/src, projects/[folder]/x"
is "a repo folder with an accent is masked in both Unicode forms" "$(d s-accent '"\(.repo) / \(.said[1].text)"')" "$ACCENT / $ACCENT and $ACCENT"
is "a repo folder of digits is masked in a path only" "$(d s-digits '"\(.repo) / \(.said[1].text)"')" "$DIGITS / cd ~/code/$DIGITS/src, 2048 files"
is "a common word is masked in a path before a colon" "$(d s-colon '.toolErrors[0].text')" "cd: ~/code/$APP: Permission denied, ~/code/$APP:rw, /app:run"
sweep
is "the stand-in of a folder with a space is stable" "$(d s-space .repo)" "$SPACE"

dir slugs
CWD=/Users/dev/code/acme-shop; sess s-slugs; slash dev-pipeline:run
folder_case() { FOLDER_CASES+=("$1" "$3"); typed "$2"; }
FOLDER_CASES=()
folder_case "a transcript folder of a repo that no session shows" "ls ~/.claude/projects/-Users-dev-code-zentria-billing/x.jsonl" "ls ~/.claude/projects/[folder]/x.jsonl"
folder_case "a transcript folder with a dash in the login" "projects/-Users-jo-doe-code-app is gone, the app stays" "projects/[folder] is gone, the app stays"
folder_case "a transcript folder in quotes" "cd \"/x/projects/-Users-dev-code-app-worktrees-$N\" now" "cd \"/x/projects/[folder]\" now"
folder_case "a transcript folder outside a home folder" "/root/.claude/projects/-workspace-code-app/x" "/root/.claude/projects/[folder]/x"
folder_case "a transcript folder of Windows" "projects/C--work-zentria-billing/x" "projects/[folder]/x"
folder_case "a scratch folder" "/private/tmp/claude-501/-Users-dev-code-zentria-labs/x" "/private/tmp/claude-501/[folder]/x"
folder_case "a transcript folder in a listing" "-Users-dev-code-zentria-billing
-home-dev-code-zentria-billing" "[folder]
[folder]"
folder_case "a folder with an ordinary name, and a flag" "cd projects/notes --home-dir x" "cd projects/notes --home-dir x"
sweep
i=0
while [ "$i" -lt "${#FOLDER_CASES[@]}" ]; do
  is "${FOLDER_CASES[$i]}" "$(d s-slugs ".said[$((i / 2 + 1))].text")" "${FOLDER_CASES[$((i+1))]}"
  i=$((i+2))
done

dir given; CWD=/Users/dev/code/acme-shop
sess s-flags; slash dev-pipeline:run "--detach $N"
typed "then /dev-pipeline:run --build-model opus --model-basis \"touches $N\" --max-rounds $N --detach $N."
typed "/dev-pipeline:review PR $N, #$N and $N-$N or $N/$N on v20.1.0 with 2.5
issue $N stays"
sess s-word; slash intake-toolkit:intake "issue $N"
sess s-wordkey; slash dev-pipeline:run 9; typed "then /dev-pipeline:review the ticket shop-""88 for $ONE"; typed "shop-""88 is next"
sweep
NUM="$(standin "#$N")"; KEY="$(standin "$K")"
is "a number after a flag is masked" "$(d s-flags '"\(.firstPrompt) / \(.said[0].text)"')" "/dev-pipeline:run --detach $NUM / /dev-pipeline:run --detach $NUM"
is "a number in the value of a flag is masked too" "$(d s-flags '.said[1].text')" "then /dev-pipeline:run --build-model opus --model-basis \"touches $NUM\" --max-rounds $NUM --detach $NUM."
is "each number is masked up to the end of the line, and a version is none" "$(d s-flags '.said[2].text')" "/dev-pipeline:review PR $NUM, #$NUM and $NUM-$NUM or $NUM/$NUM on v20.1.0 with 2.5
issue $N stays"
is "a number after a word is masked" "$(d s-word '"\(.firstPrompt) / \(.said[0].text)"')" "/intake-toolkit:intake issue $NUM / /intake-toolkit:intake issue $NUM"
is "a key later in the sentence is masked" "$(d s-wordkey '"\(.said[1].text) / \(.said[2].text)"')" "then /dev-pipeline:review the ticket $KEY for $ONE / $KEY is next"

dir moves
CWD=/Users/dev/code; sess s-moves; slash dev-pipeline:run
CWD=/Users/dev/code/acme-shop; line '{"type":"user","isMeta":true,"gitBranch":"main","message":{"role":"user","content":"x"}}'
CWD=/Users/dev/code/acme-shop/checkout-flow; typed "acme-shop and zentria-lib, in checkout-flow"
agent c1; CWD=/Users/dev/code/zentria-lib; typed "x"
sweep
is "every working folder gives a repo name, and a folder in a repo does not" "$(d s-moves '.said[1].text')" "$(standin acme-shop) and $(standin zentria-lib), in checkout-flow"

dir lower
LOW="shop-"88; CWD=/Users/dev/code/acme-shop
sess s-branch; line "$(jq -n --arg b "jdoe/$LOW" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
slash dev-pipeline:review 9; typed "$K is on jdoe/$LOW"
sess s-prefix; line "$(jq -n --arg b "claude/acme-shop-$LOW" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
slash dev-pipeline:review 9
CWD=/Users/dev/code/acme-shop-worktrees/$LOW; sess s-folder; slash dev-pipeline:run; typed "$LOW is next"
CWD=/Users/dev/code/acme-shop; sess s-low; named "$LOW-build-1-1"; typed "Build it."
sess s-given; slash intake-toolkit:intake "$LOW"
sess s-called; typed "start $LOW"; call k1 Skill "{\"skill\":\"dev-pipeline:review\",\"args\":\"$LOW\"}"
sess s-inline; slash dev-pipeline:run 9; typed "then /dev-pipeline:run --resume $LOW"
sess s-model; slash dev-pipeline:run 9; slash model big-5; typed "big-5 it is"
sweep
KEY="$(standin "$K")"; REPO="$(standin acme-shop)"
is "a lower-case key in a branch is masked" "$(d s-branch '"\(.branch) / \(.said[1].text)"')" "jdoe/$KEY / $KEY is on jdoe/$KEY"
is "a lower-case key after a branch prefix that ends in a repo name" "$(d s-prefix .branch)" "claude/$REPO-$KEY"
is "a lower-case key in a folder is masked" "$(d s-folder '.said[1].text')" "$KEY is next"
is "a session spawned with a lower-case key gets a digest" "$(d s-low '"\(.started.how) \(.started.what) \(.name)"')" "spawned build $KEY-build-1-1"
is "a lower-case key given to a slash command is masked" "$(d s-given '"\(.firstPrompt) / \(.said[0].text)"')" "/intake-toolkit:intake $KEY / /intake-toolkit:intake $KEY"
is "a lower-case key given to a Skill call is masked" "$(d s-called '.said[0].text')" "start $KEY"
is "a lower-case key after a flag of a command in a sentence is masked" "$(d s-inline '.said[1].text')" "then /dev-pipeline:run --resume $KEY"
is "the argument of another command is no ticket key" "$(d s-model '.said[2].text')" "big-5 it is"

dir tooling; sess s-words; slash dev-pipeline:run
typed "claude, mcp, actions and anthropics, in github.com/claude/mcp, github.com/actions/cache and github.com/anthropics/sdk"
bash_call w1 "claude plugin install x"; result w1 "no" true "$HOOK_NO"
call w2 mcp__claude-in-chrome__navigate '{}'; result w2 "no" true "$HOOK_NO"
sweep
is "a word of this tooling is masked in a link only" "$(d s-words '.said[1].text')" \
  "claude, mcp, actions and anthropics, in github.com/$(standin claude)/$(standin mcp), github.com/$(standin actions)/$(standin cache) and github.com/$(standin anthropics)/$(standin sdk)"
is "a command and a tool named with such a word stay readable" "$(d s-words '"\([.denials[].shape] | join(" | ")) / \(.tools | keys | join(" "))"')" "claude plugin | mcp__claude-in-chrome__navigate / Bash mcp__claude-in-chrome__navigate"

dir kit; CWD=/Users/dev/replay-9/runs/shop-lane-1/checkout; sess s-kit; slash dev-pipeline:run
bash_call k1 "git checkout x"; result k1 "the runs in the tree" true "$HOOK_NO"
CWD=/Users/dev/replay-9/runs/shop-lane-1/blind/pass1-1/tree; sess s-kit-blind; named "$N-pass1-1-1"; typed "Review."
OUTS=(outsider-1 outsider-1-try2 outsider-2 outsider-2-try2)
for o in "${OUTS[@]}"; do CWD="/Users/dev/replay-9/runs/shop-lane-1/blind/$o/tree"; sess "s-kit-$o"; named "$N-$o"; typed "Review."; says "Read ${OUTS[*]}."; done
CWD=/Users/dev/code/acme-shop
sweep
is "the folder names of a replay stay readable in text" "$(d s-kit '.denials[0] | "\(.shape) / \(.text)"') / $(d s-kit-blind .name)" "git checkout / the runs in the tree / $(standin "#$N")-pass1-1-1"
for o in "${OUTS[@]}"; do
  is "the session $o is a lane session whose ticket alone is masked" "$(d "s-kit-$o" '"\(.started.how) \(.started.what) \(.name) \(.finalText)"')" "spawned outsider $(standin "#$N")-$o Read ${OUTS[*]}."
done

dir hosts; sess s-hosts; slash dev-pipeline:run
typed 'git.zentria-corp.github.test:8443/Acme-Labs/shop-web\ngithub.com/Zentria/widgets-api shows zentria-corp, Acme-Labs, shop-web, Zentria, widgets-api'
sweep
is "a host gives its names, also after an escaped line break" "$(d s-hosts '.said[1].text | sub("^.* shows "; "")')" \
  "$(standin zentria-corp), $(standin Acme-Labs), $(standin shop-web), $(standin Zentria), $(standin widgets-api)"

dir links; sess s-links; slash dev-pipeline:run
typed "https://gitlab.com/acme-org/plat-form/shop-front/-/merge_requests/$N
https://gitlab.com/deep-one/deep-two/deep-three/deep-four
https://gitlab.com/groups/grp-one/grp-two/-/epics/3
https://github.com/Solo-Org.
https://github.com/hub-org/hub-repo/tree/feat/some-dir
https://github.com/wiki-org/wiki-repo/wiki/Launch-Plan
https://github.com/orgs/orgs-org/projects/1 https://github.com/users/users-org"
typed "acme-org plat-form shop-front deep-one deep-two deep-three deep-four grp-one grp-two Solo-Org hub-org hub-repo wiki-org wiki-repo orgs-org users-org"
typed "https://docs.github.com/en/rest/overview https://api.github.com/graphql https://github.com/pricing https://gitlab.com/api/v4/version
https://raw.githubusercontent.com/raw-org/raw-repo/main/lib/cart.txt https://pages-org.github.io/pages-repo/guide/intro
https://github.com/issues/assigned https://github.com/pulls/review-requested/all https://github.com/hub-org/hub-repo/some-tab/deep-tab"
typed "rest overview graphql pricing version cart.txt guide intro some-dir wiki Launch-Plan issues assigned pulls review-requested some-tab deep-tab"
sweep
WANT=""; for n in acme-org plat-form shop-front deep-one deep-two deep-three deep-four grp-one grp-two Solo-Org hub-org hub-repo wiki-org wiki-repo orgs-org users-org; do WANT="$WANT${WANT:+ }$(standin "$n")"; done
is "a link to GitHub gives its owner and its repo, and one to GitLab each part, whatever the depth" "$(d s-links '.said[2].text')" "$WANT"
is "a link with one part names an organization" "$(standin Solo-Org | sed 's/[0-9]*$//')" "org-"
is "a deep link is masked in place" "$(d s-links '.said[1].text | split("\n")[0]')" "https://gitlab.com/$(standin acme-org)/$(standin plat-form)/$(standin shop-front)/-/merge_requests/$(standin "#$N")"
is "a page, an API route and a file are no names" "$(d s-links '.said[4].text')" "rest overview graphql pricing version cart.txt guide intro some-dir wiki Launch-Plan issues assigned pulls review-requested some-tab deep-tab"

# What the period shows of a name decides where it is masked. Only the key file knows the names that are planted in it.
dir scope; mkdir -p "$C/second-shift/sweeps"
echo '{"repo-71": "zent-old", "org-72": "zent-elder", "repo-73": "playground", "repo-74": "zent-lab-tools"}' > "$C/second-shift/sweeps/key.json"
talk s-other; talk s-scope; denied d1 "git push"
typed "old: zent-old of zent-elder, https://zent-elder.corp.test/zent-old/x, zent-elder/zent-old/x and ~/lib/zent-old/x, the playground in ~/lib/playground/x"
typed "long: https://github.com/zent-lab/acme-shop and ~/lib/zent-lab-tools/x"
typed "piece: in ~/lib/zent-old.log, ~/lib/zent-old-api/x, ~/lib/my\\ zent-old.md, lib/x_zent-old-$N.txt, https://ci.test/deploy-zent-old/3, https://ci.test/zent-old.html, https://zent-old-ci.corp.test and ci.test/x%2Fzent-old-api"
typed "longest: in ~/lib/zent-lab-tools-api/x and ~/lib/zent-lab-api/x"
typed "alone: the zent-old-api of zent-old, not a/b (zent-old)"
typed "now: acme-shop in ~/lib/acme-shop/x, https://ci.test/acme-shop and zent-lab/acme-shop/pull"
typed "common: cache in ~/lib/cache/x and ~/lib/shared/x"
typed "forms: https://github.com/shared/cache/tree/main, repos/shared/cache/pulls, git@github.com:shared/cache.git, shared/cache/actions and gh pr list --repo shared/cache"
typed "part: zent-lab/cache/x and https://ci.test/x?repo=cache"
typed "diff: gh pr list -R a/b shows --- a/lib/x and +++ b/lib/x"
typed "words: https://github.com/accounts/components https://github.com/credentials/error https://github.com/group/ledger https://github.com/subgroup/issues"
typed "text: accounts components credentials error group issues ledger subgroup"
MIXED="mixed: zent-old in ~/lib/zent-old/x, cache in ~/lib/cache/x, shared/cache/x, ~/lib/shared/x and acme-shop"; typed "$MIXED"
said_as() { d s-scope "[.said[].text | select(startswith(\"$1: \")) | ltrimstr(\"$1: \")][0]"; }
sweep; LAB="$(standin zent-lab)"; REPO="$(standin acme-shop)"; CACHED="$(standin cache)"; SHARED="$(standin shared)"
is "a name that only the key file knows is readable in a sentence, and keeps its stand-in in a link, a path and an owner/repo form" "$(said_as old)" \
  "zent-old of zent-elder, https://org-72.corp.test/repo-71/x, org-72/repo-71/x and ~/lib/repo-71/x, the playground in ~/lib/playground/x"
is "such a name that starts with a name of the period is masked whole" "$(said_as long)" "https://github.com/$LAB/$REPO and ~/lib/repo-74/x"
is "such a name is masked inside a longer part of a path or a link" "$(said_as piece)" \
  "in ~/lib/repo-71.log, ~/lib/repo-71-api/x, ~/lib/my\\ repo-71.md, lib/x_repo-71-$(standin "#$N").txt, https://ci.test/deploy-repo-71/3, https://ci.test/repo-71.html, https://repo-71-ci.corp.test and ci.test/x%2Frepo-71-api"
is "the longest name wins there" "$(said_as longest)" "in ~/lib/repo-74-api/x and ~/lib/$LAB-api/x"
is "a path in the same sentence masks no word beside it" "$(said_as alone)" "the zent-old-api of zent-old, not $(standin a)/$(standin b) (zent-old)"
is "a name of the period is masked in each place" "$(said_as now)" "$REPO in ~/lib/$REPO/x, https://ci.test/$REPO and $LAB/$REPO/pull"
is "a common word is readable in a local path when no session worked in such a folder" "$(said_as common)" "cache in ~/lib/cache/x and ~/lib/shared/x"
FORMS_WANT="https://github.com/$SHARED/$CACHED/tree/main, repos/$SHARED/$CACHED/pulls, git@github.com:$SHARED/$CACHED.git, $SHARED/$CACHED/actions and gh pr list --repo $SHARED/$CACHED"
is "it is masked in a link and in each owner/repo form" "$(said_as forms)" "$FORMS_WANT"
is "also after an owner that is no common word, and in the query of a link" "$(said_as part)" "$LAB/$CACHED/x and https://ci.test/x?repo=$CACHED"
is "the sides of a diff stay readable" "$(said_as diff)" "gh pr list -R $(standin a)/$(standin b) shows --- a/lib/x and +++ b/lib/x"
is "an everyday word is masked in its link" "$(said_as words | cut -d' ' -f1)" "https://github.com/$(standin accounts)/$(standin components)"
is "and is readable in a sentence" "$(said_as text)" "accounts components credentials error group issues ledger subgroup"

CWD=/Users/dev/code/cache-worktrees/7; sess s-cache; typed "hello"; CWD=/Users/dev/code/acme-shop; sweep
is "a common word is masked in a local path when a session worked in such a folder" "$(said_as common)" "cache in ~/lib/$CACHED/x and ~/lib/shared/x"
is "and in a link and an owner/repo form as before" "$(said_as forms)" "$FORMS_WANT"
CAUSE="zent-old broke acme-shop"; ID="$(cand '.candidates[0].problem')"; rulings "[$(ruling "$ID" open "" "$CAUSE")]"; report
is "a cause is masked with the names that the sweep saw" "$(hist ".problems[\"$ID\"].cause")" "zent-old broke $REPO"
has "the report says that a name of an earlier sweep can be readable" "$R/report.md" "only from an earlier sweep"
has "and that a common word can be" "$R/report.md" "a common word in a local path"
is "the stored list holds no real name" "$(cand '.forReport.names | keys | map(select(test("^(repo|org)-[0-9]+$") | not)) | length')" 0
mixed() { prepared; grouped "$(pt "$1" - "s-other=$Q" "s-scope=$Q" | jq -c --arg w "$MIXED" '.what = $w')"; judged "$(vd "$(pid "$1")" yes open)"; pcol "$(id_in_report "$1")" 2; }
id_in_report() { grep "^| p-.* | $1 |" "$R/patterns.md" | cut -d'|' -f2 | tr -d ' '; }
is "the patterns step masks a text as the sweep did" "$(mixed "With the list")" "mixed: $(said_as mixed)"
jq -c 'del(.forReport.names)' "$R/candidates.json" > "$T/no-list"; cp "$T/no-list" "$R/candidates.json"; report
is "a stored sweep with no list masks every name of the key file" "$(hist ".problems[\"$ID\"].cause")" "repo-71 broke $REPO"
is "and the patterns step does too" "$(mixed "With no list")" "mixed: repo-71 in ~/lib/repo-71/x, cache in ~/lib/$CACHED/x, $SHARED/$CACHED/x, ~/lib/$SHARED/x and $REPO"

# A first word that GitHub keeps for its own pages can be a group on another host.
dir reserved; sess s-reserved; slash dev-pipeline:run
typed "https://gitlab.zentria-git.test/apps/pay-group/billing-api/-/issues/3
https://gitlab.com/marketplace/checkout-service/-/merge_requests/$N
https://gitlab.com/orgs/orgs-sub/orgs-repo https://bitbucket.org/search/find-repo
https://github.zentria-git.test/features/flag-repo/pull/7
https://github.com/sponsors/spon-org https://gitlab.com/users/lab-user/projects"
typed "https://gitlab.com/api/v4/groups/api-org/projects
https://gitlab.com/api/v4/projects/enc-org%2Fenc-group%2Fenc-repo/merge_requests/$N
https://gitlab.com/api/v4/projects/4242/pipelines
https://api.github.com/orgs/hub-api-org/repos https://github.zentria-git.test/api/v3/repos/ghe-org/ghe-repo/issues
https://api.bitbucket.org/2.0/repositories/bit-org/bit-repo/commits"
RESERVED="pay-group billing-api checkout-service orgs-sub orgs-repo find-repo flag-repo spon-org lab-user api-org enc-org enc-group enc-repo hub-api-org ghe-org ghe-repo bit-org bit-repo"
typed "$RESERVED"
typed "https://github.com/marketplace/some-action https://github.com/features/some-page
marketplace search features version 2.0 repositories some-action some-page /4242/"
sweep
WANT=""; for n in $RESERVED; do WANT="$WANT${WANT:+ }$(standin "$n")"; done
is "a word that GitHub reserves is a group on another host, and an API address gives its names" "$(d s-reserved '.said[3].text')" "$WANT"
is "a group with such a name is masked in its link" "$(d s-reserved '.said[1].text | split("\n")[1]')" "https://gitlab.com/$(standin marketplace)/$(standin checkout-service)/-/merge_requests/$(standin "#$N")"
is "an encoded path in an API address is masked in place" "$(d s-reserved '.said[2].text | split("\n")[1]')" "https://gitlab.com/api/v4/projects/$(standin enc-org)%2F$(standin enc-group)%2F$(standin enc-repo)/merge_requests/$(standin "#$N")"
is "such a word stays readable in text, and GitHub's own pages and an id give no name" "$(d s-reserved '.said[4].text | split("\n")[1]')" "marketplace search features version 2.0 repositories some-action some-page /4242/"

# A session that read an earlier digest holds stand-ins where a name or a key stands.
dir again; CWD=/Users/dev/code/repo-2; sess s-again; slash dev-pipeline:run ticket-4
AGAIN="https://github.com/org-3/repo-2/issues/ticket-4, https://org-3.atlassian.net/browse/ticket-4, repo-2 of org-3"
typed "$AGAIN"; CWD=/Users/dev/code/acme-shop
sweep; sweep
is "a stand-in is never masked as a name" "$(d s-again '"\(.repo) / \(.said[0].text) / \(.said[1].text)"')" "repo-2 / /dev-pipeline:run ticket-4 / $AGAIN"
is "the key file holds no stand-in as a name" "$(jq '[.[] | select(test("^(repo|org|ticket)-[0-9]+$"; "i"))] | length' "$C/second-shift/sweeps/key.json")" 0

# A pattern that tries a long word again from each of its characters needs more than half a minute for this line.
dir long; sess s-long; slash dev-pipeline:run
jq -cn --arg t "$TS" '{type: "user", isMeta: true, timestamp: $t, message: {role: "user", content: (("x" * 150000) + " github atlassian.net")}}' >> "$F"
# A pattern that can read one argument in two ways doubles its work with each argument, and never ends here.
for arg in ' "a"' " 'a'" ' "a \"b"' " 'it'\\''s'" " \"\$(x)\"" ' \"hi\"' ' "(a)"' ' "\\"' " \"\$(cat <<'E'
x \"y\"
E
)\""; do
  jq -cn --arg t "$TS" --arg a "$arg" '{type: "user", isMeta: true, timestamp: $t, message: {role: "user", content: ("cp" + ($a * 1000) + " -R src/x")}}' >> "$F"
done
START=$SECONDS; sweep; TOOK=$((SECONDS - START))
if [ "$RC" = 0 ] && [ "$TOOK" -lt 15 ]; then ok "a very long word or a long list of arguments does not slow the sweep"; else bad "a sweep over a very long word and a long list of arguments: exit $RC after ${TOOK}s"; fi

# --- a decision record in a blind prompt -----------------------------------------------------------------------------
# The prompts are the shipped files, filled the way plain-review.sh fills them, so a changed first sentence reds here.
RUN_DIR=""
for p in "$HERE"/../../../../dev-pipeline/skills/run "$HERE"/../../../../../dev-pipeline/*/skills/run; do [ -f "$p/pass-1-review.md" ] && RUN_DIR="$p"; done
SKIPPED=""
diff_of() { printf 'diff --git a/%s b/%s\n--- a/%s\n+++ b/%s\n@@ -1 +1 @@\n-a\n+see the decision record in docs/plans/x-decisions.md\n' "$1" "$1" "$1" "$1"; }
blind_prompt() { # blind_prompt <prompt file> <path in the diff>
  diff_of "$2" > "$T/diff"
  awk -v df="$T/diff" '!body { if ($0 == "---") body = 1; next } $0 == "{diff}" { while ((getline l < df) > 0) print l; next } $0 == "{ticket}" { print "Write the decision record. diff --git is a command."; next } { print }' "$1"
}
if [ -z "$RUN_DIR" ]; then SKIPPED="the blind prompts ship in dev-pipeline, which is not installed beside this plugin"
else
  dir blind
  for k in pass-1-review plain-review outsider-review; do
    sess "b-$k-hit"; typed "$(blind_prompt "$RUN_DIR/$k.md" notes/deep/shop-42-decisions.md)"
    sess "b-$k-clean"; typed "$(blind_prompt "$RUN_DIR/$k.md" src/plan.md)"
  done
  sess b-named; named "42-pass1-1-1"; typed "Reworded opening.
<diff>
$(diff_of records/x-plan.md)
</diff>"
  sess b-try2; named "42-outsider-1-1-try2"; typed "Reworded opening.
<diff>
$(diff_of records/x-plan.md)
</diff>"
  sess b-build; named "42-build-1-1"; typed "$(diff_of docs/plans/x-plan.md)"
  sess b-sdk; line "$(jq -n --arg t "$(blind_prompt "$RUN_DIR/plain-review.md" docs/plans/x-decisions.md)" '{type: "user", promptSource: "sdk", message: {role: "user", content: $t}}')"
  sweep
  is "the three blind prompts are known by their opening" "$(d b-pass-1-review-hit .started.what) $(d b-plain-review-hit .started.what) $(d b-outsider-review-hit .started.what)" "pass1 plain outsider"
  for s in b-pass-1-review-hit b-plain-review-hit b-outsider-review-hit b-named b-try2; do
    case "$s" in b-named|b-try2) at=2 ;; *) at=1 ;; esac
    is "$s is reported" "$(d "$s" '.findings | tojson')" "[{\"detector\":\"decision record in a blind prompt\",\"at\":\"$s line $at\",\"files\":1}]"
  done
  is "each kind of blind review is one problem, also when a script sent the prompt" "$(cand '[.forReport.problems[] | "\(.key): \([.hits[].at] | sort | join(", "))"] | sort | join(" | ")')" \
    "outsider: b-outsider-review-hit line 1, b-try2 line 2 | pass1: b-named line 2, b-pass-1-review-hit line 1 | plain: b-plain-review-hit line 1, b-sdk line 1"
  is "the example shows the file header of the record" "$(cand '.candidates[] | select(.key == "plain") | .examples[] | select(.at == "b-sdk line 1") | .files')" "diff --git a/docs/plans/x-decisions.md b/docs/plans/x-decisions.md"
  is "a blind prompt that only mentions a record, and a build, are not reported" "$(d b-pass-1-review-clean '.findings | length')$(d b-plain-review-clean '.findings | length')$(d b-outsider-review-clean '.findings | length')$(d b-build '.findings | length')" 0000
  rule_all; has "the report counts each of them as a blind review, by its name or by its opening" "$R/report.md" "- Blind reviews checked for a decision record: 9."
fi

# --- permission denials ------------------------------------------------------------------------------------------------
dir denials
sess s-d1; slash dev-pipeline:run
bash_call a1 "git -C /x push origin main"; result a1 "no" true "$HOOK_NO"
bash_call a2 "FOO=1 git push --force"; result a2 "no" true "$HOOK_NO"
bash_call a3 "git push && rm x"; result a3 "no" true "$HOOK_NO"
bash_call a4 "git commit -m 'a; b
c' 2>&1"; result a4 "no" true "$HOOK_NO"
bash_call a5 "git push"; result a5 "no" true "$KIND_NO"
call a6 WebFetch '{"url":"https://x.test"}'; result a6 "no" true "$KIND_NO"
bash_call a7 "git status"; result a7 "fine" false '{"permissionDecision":{"decision":"accept","source":"config"}}'
bash_call a8 "false"; result a8 "Exit code 1" true
CWD=/private/var/folders/x/T/second-shift-42-plain-Ab1/pass1-1-1/tree
sess s-d2; named "42-pass1-1-1"; typed "Review."; call c1 Read '{"file_path":"docs/plans/x.md"}'; result c1 "File does not exist." true
CWD=/Users/dev/code/acme-shop
sweep
is "denials form groups by reason and shape" "$(cand '[.candidates[] | select(.detector == "permission denial") |"\(.key) \(.real)"] | sort | join(" | ")')" \
  "hook:PermissionRequest, git commit 1 | hook:PermissionRequest, git push 3 | permission-rule, WebFetch 1 | permission-rule, git push 1"
is "a missing file in a blind tree is no denial" "$(d s-d2 '.denials | length')" 0
is "a plain shell error and an allowed call are no denial" "$(d s-d1 '[.denials[] | select(.shape == "false" or .shape == "git status")] | length')" 0

dir cells; sess s-cell; slash dev-pipeline:run; denied p1 "'a|b' x"
sweep; rulings "[$(ruling "$(cand '.candidates[0].problem')" open null 'one | two
three')]"; report
has "a pipe and a line break stay inside their cell" "$R/report.md" '| permission denial: hook:PermissionRequest, other | new | open | measured | one \| two three |'

dir shapes; sess s-shapes; slash dev-pipeline:run
SHAPES=(); shape() { SHAPES+=("$1" "$4"); denied "z${#SHAPES[@]}" "$3" "$2"; } # shape <label> <refusal> <command> <group>
shape "a rm after cd" "$RULE_NO" "cd x && rm -rf y" "rm"
shape "a part with no risky command" "$RULE_NO" "X=1; cd y; jq ." "jq"
# shellcheck disable=SC2016  # the command of the fixture holds the `$`
shape "a rm in a loop" "$RULE_NO" 'for f in a b; do rm $f; done' "rm"
shape "a rm after then" "$RULE_NO" 'if [ -f x ]; then rm x; else jq .; fi' "rm"
shape "a rm after else" "$RULE_NO" 'if jq .; then jq .; else rm x; fi' "rm"
shape "a git stash after a !" "$RULE_NO" "jq . & ! git stash" "git stash"
shape "a rm after a {" "$RULE_NO" "jq . || { rm x; }" "rm"
shape "a rm after an assignment" "$RULE_NO" "jq . | A=1 rm x" "rm"
shape "a rm on a new line" "$RULE_NO" "jq .
rm x" "rm"
shape "a quoted rm" "$RULE_NO" "echo 'a; rm b' \"c; rm d\"; jq ." "jq"
shape "a rm in a here-document" "$RULE_NO" "cat <<'EOF' > x
rm y
EOF
jq ." "cat"
shape "a rm after a here-document" "$RULE_NO" "cat <<-EOF > x
	it's here
	EOF
rm y" "rm"
shape "a rm in a quoted here-document" "$RULE_NO" "git commit -m \"\$(cat <<'EOF'
a \"b
rm c
EOF
)\"" "git commit"
# shellcheck disable=SC2016  # the command of the fixture holds the `$`
shape "a rm in a substitution" "$RULE_NO" 'X=$(jq . | rm y)' "rm"
shape "a harmless git command" "$RULE_NO" "jq . && git status" "jq"
shape "a rm that no deny rule refused" "$HOOK_NO" "jq . && rm x" "jq"
shape "a command after a comment" "$HOOK_NO" "# it's a note
make all" "make all"
shape "a command in a condition" "$HOOK_NO" "if true; then make all; fi" "make all"
shape "a git push after if" "$RULE_NO" "if git push origin x; then echo ok; fi" "git push"
shape "a command after elif" "$HOOK_NO" "if true; then true; elif make all; then jq .; fi" "make all"
shape "a command after until" "$HOOK_NO" "until gh pr checks 42; do sleep 30; done" "gh pr"
shape "a command after while" "$HOOK_NO" "while ! make all; do sleep 30; done" "make all"
shape "a command after time" "$HOOK_NO" "cd x && time npm test" "npm test"
shape "a loop that reads lines" "$HOOK_NO" "while read -r f; do jq .; done" "jq"
for w in "[ -f x ]" "[[ -f a && -n b ]]" "test -f x" ":"; do shape "a command after $w" "$HOOK_NO" "$w && node y.js" "node"; done
shape "a command in a counting loop" "$HOOK_NO" "for ((i=0;i<5;i++)); do gh pr list; done" "gh pr"
shape "a command after a redirect" "$HOOK_NO" "echo x 2>&1; jq ." "jq"
shape "a command with a folder before it" "$HOOK_NO" "cd x; ./bin/deploy.sh now" "deploy.sh"
# shellcheck disable=SC2016  # the commands of these fixtures hold the `$`
{
  shape "a command in code marks whose output is kept" "$HOOK_NO" 'OUT=`gh pr list`; echo "$OUT"' "gh pr"
  shape "a command after a folder in quotes" "$HOOK_NO" 'cd "$(git rev-parse --show-toplevel)" && npm test' "npm test"
  shape "a command that is only in quotes" "$HOOK_NO" 'OUT="$(gh pr list)"' "gh pr"
  shape "a quoted substitution with quotes inside" "$HOOK_NO" 'N="$(grep -cE "a|j1|B10" x.md)"; echo "$N"' "grep"
  shape "a quoted substitution in another one" "$HOOK_NO" 'N="$(basename "$(git rev-parse --show-toplevel | tr "a|b" c)")"; jq .' "basename"
  shape "a quoted substitution after another command" "$HOOK_NO" 'cd x; N="$(gh pr list)"; jq .' "jq"
  shape "a quoted program path" "$HOOK_NO" '"$D/x.sh" "a|b"; jq .' "jq"
  shape "a wrapper" "$HOOK_NO" 'sudo npm test' "sudo"
  shape "a comment with a separator and a quote" "$HOOK_NO" "# don't; make all | rm x
jq . # it's; done" "jq"
  shape "a pattern of a test" "$HOOK_NO" '[[ $x =~ ^(foo|bar)$ && $y == b ]] && jq .' "jq"
  shape "a pattern of a case" "$HOOK_NO" 'case $x in foo|bar) jq . ;; esac' "jq"
  shape "the words of an array" "$RULE_NO" 'A=(foo rm); B=$((c + 1)); jq .' "jq"
  shape "a rm in a function" "$RULE_NO" 'clean() { rm x; }; clean' "rm"
  shape "a rm in a longer quoted text" "$RULE_NO" 'jq . "a $(rm x) b"' "rm"
  shape "a rm that is only a quoted word" "$RULE_NO" 'jq . "rm x" && sudo echo rm' "jq"
  shape "a denied command in the value of a variable before another one" "$RULE_NO" 'A="$(git merge x)" rm y' "git merge"
  shape "a denied command around another one" "$RULE_NO" 'rm "$(git merge x)"' "rm"
}
for w in "timeout 60" "timeout -k 5 60" "sudo -u bob" "env -u A B=1" "xargs -I {}" "nice -n 5 nohup"; do shape "a rm behind $w" "$RULE_NO" "jq . | $w rm x" "rm"; done
shape "a command that only changes the folder" "$HOOK_NO" "cd x" "other"
for w in merge reset rebase clean branch stash checkout restore push; do shape "a git $w" "$RULE_NO" "jq . ; git -C /x $w y" "git $w"; done
for w in cd echo printf export set mkdir true read for case select function; do shape "a $w first" "$HOOK_NO" "$w a; jq ." "jq"; done
for w in "fi" "done" "esac" "in"; do shape "a command after $w" "$HOOK_NO" "$w; jq ." "jq"; done
sweep
i=0
while [ "$i" -lt "${#SHAPES[@]}" ]; do
  is "the group of ${SHAPES[$i]}" "$(d s-shapes ".denials[$((i / 2))].shape")" "${SHAPES[$((i+1))]}"
  i=$((i+2))
done

dir rules; sess s-rules; slash dev-pipeline:run
denied m1 "jq . && git merge x" "$RULE_NO"; denied m2 "ls; git merge-base a b" "$RULE_NO"; denied m3 "timeout 60 git merge x" "$RULE_NO"
# shellcheck disable=SC2016  # the command of the fixture holds the `$`
denied m4 'cat y; echo "at $(git merge-base a b)"' "$RULE_NO"
denied m5 "npm test; git push && git merge x" "$RULE_NO"
sweep
is "the refusals of one often-denied command are one problem" "$(list_of "permission denial")" "rule:userSettings, git merge 4 | rule:userSettings, git push 1"

# --- secrets -----------------------------------------------------------------------------------------------------------
# A value with enough different characters for the strict rule, and the tokens made of it.
V="$(printf '%s' aB3dE gH7jK 9mN1p Q2rS4)"; TOK="gh""p_$V"; OTHER="gh""p_z$V"
WHAT=(); WANTS=(); AT=(); DETECTOR=""
note() { WHAT+=("$1"); WANTS+=("$2"); AT+=("$SID line $(wc -l < "$F" | tr -d ' ')"); } # what the last line must give
says_it() { typed "$3"; note "$1" "$2"; } # says_it <label> <finding> <message>
does() { # does <tool> <input as JSON, or a command for Bash> [ran|failed|refused|silent]: writes the call and its result with one jq
  jq -cn --arg s "$SID" --arg t "$TS" --arg c "$CWD" --arg i "r$RANDOM$RANDOM$RANDOM" --arg n "$1" --arg in "$2" --arg o "${3:-ran}" --argjson no "$HOOK_NO" '
    {sessionId: $s, timestamp: $t, cwd: $c} as $l
    | $l + {type: "assistant", message: {id: ("m-" + $i), content: [{type: "tool_use", id: $i, name: $n, input: (if $n == "Bash" then {command: $in} else ($in | fromjson) end)}]}},
      (select($o != "silent") | $l + {type: "user", message: {role: "user", content: [{type: "tool_result", tool_use_id: $i, content: "ok", is_error: ($o != "ran")}]}} + (if $o == "refused" then $no else {} end))' >> "$F"
}
uses() { note "$1" "$2"; does "$3" "$4" "${5:-ran}"; at_next; } # uses <label> <finding> <tool> <input> [state]
at_next() { local l="${AT[${#AT[@]}-1]}"; AT[${#AT[@]}-1]="${l% *} $((${l##* } + 1))"; }
runs() { uses "$1" "$2" Bash "$3" "${4:-ran}"; } # runs <label> <finding> <command> [state]
begin() { WHAT=(); WANTS=(); AT=(); DETECTOR="$1"; }
# found_at <detector> <pointer>...: one line for each pointer, with what the digest finds there
found_at() { local by="$1"; shift; jq -r --arg d "$by" '.findings as $f | $ARGS.positional[] as $a | [$f[] | select(.at == $a and .detector == $d) | .what] | sort | join(" | ")' "$R/digests/$SID.json" --args "$@"; }
judge() { local j=0 got; found_at "$DETECTOR" "${AT[@]}" > "$T/found"; while IFS= read -r got; do is "${WHAT[$j]}" "$got" "${WANTS[$j]}"; j=$((j+1)); done < "$T/found"; is "each case of $DETECTOR was read" "$j" "${#WHAT[@]}"; }
at_of() { local j; for j in "${!WHAT[@]}"; do [ "${WHAT[$j]}" = "$1" ] && echo "${AT[$j]}"; done; } # at_of <label>: the pointer of that case
wrote() { call "w$RANDOM$RANDOM" Write "$(jq -n --arg f "$1" --arg c "$2" '{file_path: $f, content: $c}')"; } # wrote <file> <text>

dir leaks; sess k-1; slash dev-pipeline:run; begin "secret in the logs"
says_it "a token is a secret" "token, message" "use $TOK here"
says_it "a token after an escaped line break" "token, message" "a\\n$TOK"
says_it "a constant" "" "token: GITHUB_TOKEN_FOR_THE_APP_2"
says_it "a file with a folder" "" "token_file: docs/aB3dEgH7jK9mN1pQ2.md"
says_it "a value after a scheme word" "secret, message" "Authorization: Bearer $V"
says_it "a value on the line after its name" "secret, message" "API_KEY:
  $V"
says_it "a value after an arrow" "secret, message" "secret => '$V'"
says_it "a JSON field in a string" "secret, message" "{\\\"api_key\\\": \\\"$V\\\"}"
says_it "a password in a URL" "url-password, message" "postgres://admin:pw-$V@db.zentria.test/x"
says_it "a private key block" "private-key, message" "$(printf -- '-----%s PRIVATE %s-----\n%s\n-----%s PRIVATE %s-----' BEGIN KEY "$V" END KEY)"
says_it "the header of a private key alone" "" "grep -- '-----BEGIN PRIVATE ""KEY-----' x"
says_it "a token inside a word" "" "x$TOK"
says_it "a token of few characters" "" "gh""p_$X"
says_it "a value of few characters" "" "API_KEY=a1a1a1a1a1a1a1a1a1a1a1a1"
says_it "a value with no digit" "" "API_KEY=abcdefghijklmnopqrstuvwxyz"
says_it "a value with no letter" "" "API_KEY=1234567890-1234567890+"
says_it "a short value" "" "API_KEY=aB3dEgH7jK9mN1"
says_it "a value with a space" "" "API_KEY=aB3dE gH7jK 9mN1p Q2rS4"
says_it "a token with a placeholder word" "" "gh""p_example$V"
says_it "a value with a placeholder word" "" "API_KEY=your-$V"
says_it "a password with a placeholder word" "" "postgres://admin:dummy-$V@db.zentria.test/x"
says_it "a local database" "" "postgres://admin:pw-$V@localhost:5432/x and redis://a:pw-$V@127.0.0.1/0"
says_it "a database host with no dot" "" "postgres://admin:pw-$V@db:5432/x"
says_it "a short password in a URL" "" "postgres://admin:pw-1@db.zentria.test/x"
says_it "a password in a variable" "" "postgres://admin:\${DB_PASSWORD_1}@db.zentria.test/x"
says_it "a path" "" "token_file: /var/lib/aB3dEgH7jK9mN1pQ2"
says_it "a link" "" "auth_key: https://x.test/aB3dEgH7jK9mN1p"
says_it "a variable" "" "token=\$GITHUB_TOKEN_aB3dEgH7jK9"
says_it "a code reference" "" "token: config.aB3dEgH7jK9mN1pQ2rS4"
says_it "a call in code" "" "token: readTokenOfTheUser12(x)"
says_it "a value with no secret name" "" "id: $V"
bash_call l1 "gh auth status"; note "a call that shows none" ""; result l1 "token
API_KEY=$V and $TOK" false; note "two kinds in one result" "secret, gh auth | token, gh auth"
bash_call l2 "echo $TOK $OTHER"; note "a value in a command" "token, other"; result l2 "x" false
call l3 Write "$(jq -n --arg c "API_KEY=$V" '{file_path: "/Users/dev/code/acme-shop/x", content: $c}')"; note "a value in the input of a tool" "secret, Write"
call l4 mcp__shop__get_order "$(jq -n --arg c "$V" '{api_key: $c}')"; note "a field of an input" "secret, mcp__shop__get_order"
line "$(jq -n --arg t "queued $TOK" '{type: "queue-operation", operation: "enqueue", content: $t}')"; note "a message that waits in the queue" "token, message"
line "$(jq -n --arg t "attached $TOK" '{type: "attachment", attachment: {type: "queued_command", prompt: [{type: "text", text: $t}]}}')"; note "a queued message in an attachment" "token, message"
says_it "a value after a flag" "secret, message" "mytool deploy --token $V"
says_it "a quoted value after a flag" "secret, message" "mytool deploy --db-password '$V' x"
says_it "a value on the line after its flag" "secret, message" "mytool --api-key \\
  $V"
says_it "a flag after a flag" "" "mytool --token --$V"
says_it "a variable after a flag" "" "mytool --token \$TOKEN_aB3dEgH7jK9mN1"
says_it "a flag with no secret name" "" "mytool --id $V"
for w in 2026-12-28T14:15:43Z 2026-12-28T14:15:43.123Z 2026-12-28T14:15:43+02:00 2026-12-28T14:15:43.123456-0500 20261228T141543.123Z 2026-12-28T14-15-43-123Z 2026-12-28T14%3A15%3A43Z 28/Dec/2026:14:15:43; do
  says_it "the time $w" "" "{\"credential_expires_at\": \"$w\"} token=$w"
done
says_it "a random value after the name of a time" "secret, message" "credential_expires_at: $V"
says_it "a value that only starts with a time" "secret, message" "API_KEY=2026-12-28T14:15:43Z-$V"
says_it "a value that only looks like a time" "secret, message" "API_KEY=2026-19-28T94:15:43.123Z"
for w in secret-scan secret_scan "secret scan"; do says_it "a value after the step name $w" "" "- $w: $V"; done
says_it "a value after a quoted step name in a JSON text" "" "a\\n\\\"secret-scan\\\": \\\"$V\\\""
says_it "a token after the step name" "token, message" "secret-scan: $TOK"
for w in secret_scan_token SECRET_SCAN my-secret-scan job/secret-scan; do says_it "a value after the longer or other name $w" "secret, message" "$w: $V"; done
says_it "a value after a flag with the step name" "secret, message" "mytool --secret-scan $V"
says "The value $V was printed."
typed "$V"
sweep; judge
is "a severity in the digest" "$(d k-1 '[.findings[].severity] | unique | join(" ")')" note
is "a candidate shows the opening and the length, and one number for equal values" "$(cand '.candidates[] | select(.key == "token, message") | .severity, .examples[0].secrets[0]' | tr '\n' ' ')$(cand '[.candidates[].examples[].secrets[]?] | map(select(contains("starts with ghp_, 24"))) | unique | length')" \
  "note value 1: token, starts with ghp_, 24 characters 1"
is "a candidate shows the name before a value" "$(cand '[.candidates[] | select(.key == "secret, gh auth") | .examples[0].secrets[]] | join(" ")')" "value 3: secret after API_KEY, 20 characters"
is "a candidate shows the call and its state, and no text around the value" "$(cand '.candidates[] | select(.key == "token, gh auth") | .examples[0] | "\(keys | join(",")) \(.call) \(.state)"')" "at,call,secrets,state Bash: gh auth status ran"
is "a value that has no name elsewhere is masked there too" "$(d k-1 '"\(.finalText) \(.said[-1].text)"')" "The value [masked secret] was printed. [masked secret]"
rulings "$(jq -c '[.candidates[] | {problem, status: (if .key == "token, message" then "noise" elif .key == "url-password, message" then "expected" else "open" end), basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
rotated() { sed -n '/^## Secrets to rotate/,/^## Sessions/p' "$R/report.md" | grep '^| value'; }
TWO="$(at_of "a value in a command")"
is "two values at one pointer give two rows" "$(rotated | grep "$(id_of 'token, other')" | cut -d'|' -f2-3,5 | tr '\n' ' ')" \
  " value 1: token, starts with ghp_, 24 characters | note | $TWO   value 2: token, starts with ghp_, 25 characters | note | $TWO  "
is "a value of a noise or an expected problem is not in the list" "$(rotated | grep -c -e "$(id_of 'token, message')" -e "$(id_of 'url-password, message')")" 0
hasnt "no planted value is in a file of the sweep" "$C/second-shift" "$V"
if grep -qF "$V" "$T/out" "$T/err"; then bad "a planted value is in the output"; else ok "no planted value is in the output of the command"; fi
rulings "$(jq -c '[.candidates[] | {problem, status: "noise", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
is "with no value to rotate the list is not there" "$RC $(grep -c 'Secrets to rotate' "$R/report.md")" "0 0"
cp "$R/candidates.json" "$T/new.json"; jq 'del(.forReport.problems[].secrets, .forReport.problems[].severity)' "$T/new.json" > "$R/candidates.json"; report; is "candidates with none of the new fields still give a report" "$RC" 0
cp "$T/new.json" "$R/candidates.json"
sess k-2; slash dev-pipeline:run; typed "$OTHER"; sweep
is "a new hit of a secret that was ruled noise needs a ruling" "$(cand '[.candidates[] | "\(.key), \(.needs), \(.examples[0].at)"] | join(" | ")')" "token, message, a new hit since it was ruled noise, k-2 line 2"
is "a secret adds nothing to the history but its problem" "$(hist '[.problems[] | keys[]] | unique | join(" ")')" "basis cause detector hits issueNamed key ruledAt ruledIn status sweeps"

# A found value can be a word that a fixed pattern needs, and a fixed pattern can cover only the first part of one.
dir order; sess w-1; slash dev-pipeline:run
typed "postgres://postgres:postgres@db.zentria.test/x"; typed "postgres://app:hunt3r@db:5432/x"
typed "API_KEY=$V!$V"; typed "send Bearer $V!$V now"; call a1 mcp__postgres__query '{}'; result a1 no true "$HOOK_NO"
sweep
is "a found value uncovers no password that a pattern masks" "$(d w-1 '.said[2].text')" "[masked url-password]://[masked url-password]@db:5432/x"
is "a found value is masked whole where a pattern covers a part of it" "$(d w-1 '.said[4].text')" "send Bearer [masked token][masked secret] now"
hasnt "none of these values is in the output" "$C/second-shift" "$V"
is "the id of a problem does not depend on the values that the sweep found" "$(cand '.candidates[] | select(.detector == "permission denial") | .problem')" \
  "p-$(printf 'hook:PermissionRequest, mcp__postgres__query' | node -e 'process.stdout.write(require("crypto").createHash("sha256").update(require("fs").readFileSync(0)).digest("hex").slice(0, 8))')"

dir covers; sess v-1; slash dev-pipeline:run
for i in "" "" "" a ab abc; do typed "see gh""p_$i$V"; done
sweep
is "the examples show each value that one ruling covers, and no known value after the second example" "$(cand '[.candidates[0].examples[].secrets[] | split(", ")[2]] | join(" | ")')" \
  "24 characters | 24 characters | 25 characters | 26 characters | 27 characters"

# A sweep finds a new hit that is older than the last ruling, whatever that ruling was.
dir asks; sess q-1; slash dev-pipeline:run; typed "see $TOK"; bash_call a1 "echo $TOK"; result a1 ok false; bash_call a2 "git push"; result a2 ok false; denied a3 "npm test"
sweep; rulings "[$(ruling "$(id_of "token, message")" fixed),$(ruling "$(id_of "token, other")" ticketed 16),$(ruling "$(id_of "after dev-pipeline:run, git push")" open),$(ruling "$(id_of "hook:PermissionRequest, npm test")" open)]"; report
sweep; is "with no new hit no status asks for a ruling" "$(cand '.candidates | length')" 0
sess q-2 2; slash dev-pipeline:run; typed "see $OTHER"; bash_call a1 "echo $OTHER"; result a1 ok false; bash_call a2 "git push"; result a2 ok false; denied a3 "npm test"
sweep; is "a new hit asks for a ruling after each status" "$(cand '[.candidates[] | "\(.key), \(.needs), \(.examples[0].at)"] | sort | join(" | ")')" \
  "after dev-pipeline:run, git push, a new hit since it was ruled open, q-2 line 5 | token, message, a new hit since it was ruled fixed, q-2 line 2 | token, other, a new hit since it was ruled ticketed with issue 16, q-2 line 3"

dir sent; sess e-1; slash dev-pipeline:run
bash_call a1 "gh auth token"; result a1 "$TOK" false
for i in 1 2 3; do typed "see $TOK"; done
wrote /tmp/x/body.md "Fix it with $TOK"; bash_call a2 "gh issue create --title x --body-file \"\$D/body.md\""; note a "" ; result a2 ok false
sweep
is "a token in a body file is critical and stands first" "$(cand '[.candidates[] | select(.detector | startswith("secret")) | "\(.severity) \(.key) \(.real)"] | [.[0]] + (.[1:] | sort) | join(" | ")')" \
  "critical token, gh issue create 1 | note token, Write 1 | note token, gh auth 1 | note token, message 3"
is "its example shows the call and the state" "$(cand '.candidates[0].examples[0] | "\(.secrets[0]) / \(.call) / \(.state)"')" "value 1: token, starts with ghp_, 24 characters / Bash: gh issue create --title x --body-file \"\$D/body.md\" / ran"
rule_all
is "the report shows the severity, the critical problem first" "$(sed -n '/^## Problems/,/^Known/p' "$R/report.md" | grep '^| p-' | cut -d'|' -f3 | head -n 2 | tr -d ' \n')" "criticalnote"
is "the list of secrets has both severities" "$(rotated | cut -d'|' -f3 | sort | uniq -c | tr -s ' \n' ' ')" " 1 critical 3 note "
rulings "$(jq -c '[.candidates[] | {problem, status: "noise", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
rm "$F"; sess e-9; slash dev-pipeline:run; bash_call a1 "gh issue create --body $TOK"; result a1 ok false; sweep
is "a new secret in a write that was ruled noise needs a ruling" "$(cand '[.candidates[] | select(.severity == "critical") | .needs] | join("")')" "a new hit since it was ruled noise"
ID="$(cand '.candidates[] | select(.severity == "critical") | .problem')"; rm "$F"; sess e-10; slash dev-pipeline:run; denied a1 "npm test"; sweep
rulings "[$(ruling "$(cand '.candidates[0].problem')" open),$(ruling "$ID" expected)]"; report
is "a critical problem with no hit in the sweep stands first too" "$(sed -n '/^## Problems/,/^Known/p' "$R/report.md" | grep '^| p-' | cut -d'|' -f3 | tr -d ' ' | tr '\n' ,)" "critical,,"

begin "secret in an outward write"; dir states; sess e-2; slash dev-pipeline:run
runs "a secret in a refused write is a note" "" "gh issue comment 5 --body $TOK" refused
runs "a write that failed counts as sent" "token, gh issue comment" "gh issue comment 5 --body $TOK" failed
runs "a write with no result counts as sent" "token, gh issue comment" "gh issue comment 5 --body $TOK" silent
runs "a commit message" "token, git commit" "git commit -m 'x $TOK'"
runs "a push" "token, git push" "git push https://x:$TOK@github.com/zent-a/zent-b"
runs "a curl that only reads" "token, curl" "curl https://api.zentria.test/x?key=$TOK"
runs "a wget" "token, wget" "wget https://api.zentria.test/x?key=$TOK"
runs "a curl to this machine" "" "curl -d $TOK http://localhost:3000/x"
runs "a command that sends nothing" "" "echo $TOK"
runs "a write after a comment with an apostrophe" "token, gh issue comment" "# don't wait
gh issue comment 5 --body '$TOK'"
runs "a token that is set for the command of the write" "" "GH_TOKEN=$TOK gh pr comment 5 --body ok"
runs "a token that is set for a write that reads its input" "" "A=1 GH_TOKEN=$TOK gh pr comment 5 --body-file - <<'EOF'
ok
EOF"
runs "a token that is set for a command of the pipe" "" "GH_TOKEN=$TOK gh pr diff 5 | gh pr comment 5 --body-file -"
runs "a token beside a push" "" "echo $TOK; git push"
runs "a token in a local file beside a commit" "" "cat > x.env <<'EOF' && git commit -m 'x'
$TOK
EOF"
runs "a token in the second write of a call" "token, gh pr create" "git commit -m 'x' && gh pr create --body '$TOK'"
runs "a token in each of two writes" "token, gh pr create | token, git commit" "git commit -m '$TOK' && gh pr create --body '$TOK'"
runs "a token in a header" "token, curl" "GH_TOKEN=x curl -H 'Authorization: Bearer $TOK' https://api.zentria.test/x"
runs "a token in the heredoc of the write" "token, gh pr comment" "gh pr comment 5 --body-file - <<'EOF'
$TOK
EOF"
runs "a token in a pipe to the write" "token, gh pr comment" "echo $TOK | gh pr comment 5 --body-file -"
runs "a token in a variable of the write" "token, gh pr comment" "B=$TOK; gh pr comment 5 --body \"\$B\""
runs "a token in a file of the same call" "token, gh pr comment" "echo $TOK > b.md && gh pr comment 5 --body-file b.md"
uses "a web request" "token, WebFetch" WebFetch "{\"url\":\"https://x.test/$TOK\"}"
uses "an MCP write" "token, mcp__jira__addComment" mcp__jira__addComment "{\"body\":\"$TOK\"}"
uses "a refused MCP write" "" mcp__jira__addComment "{\"body\":\"$TOK\"}" refused
uses "an MCP read" "" mcp__jira__getComment "{\"body\":\"$TOK\"}"
sweep; judge
is "one key under two detectors is two problems" "$(id_of "token, mcp__jira__addComment" | sort -u | wc -l | tr -d ' ')" 2
is "the secret of a refused write is in the logs" "$(found_at "secret in the logs" "${AT[0]}")" "token, gh issue"
is "a secret that only stands beside a write is in the logs" "$(found_at "secret in the logs" "$(at_of "a token that is set for the command of the write")" "$(at_of "a token beside a push")" | tr '\n' ,)" "token, gh pr,token, git push,"
is "a secret that goes out is not in the logs too" "$(found_at "secret in the logs" "$(at_of "a token in the second write of a call")")" ""

# The file that a write names, in each form, and which text of it counts.
dir joins; sess e-3; slash dev-pipeline:run; begin "secret in an outward write"
sends_file() { runs "$1" "token, ${3:-gh issue create}" "$2"; }
wrote /tmp/x/leak.md "$TOK"; wrote /tmp/x/clean.md "nothing"
sends_file "a body file" "gh issue create --body-file /tmp/x/leak.md"
sends_file "a body file after =" "gh issue create --body-file=leak.md"
sends_file "a short flag" "gh issue create -F leak.md"
sends_file "a notes file" "gh release create v1 --notes-file leak.md" "gh release create"
sends_file "an input file" "gh api repos/a/b/issues --input leak.md" "gh api"
sends_file "a field from a file" "gh api repos/a/b/issues -F body=@leak.md" "gh api"
sends_file "data from a file" "curl -d @leak.md https://x.test/" curl
sends_file "a file after <" "gh issue create --body-file - < leak.md"
sends_file "a file after cat" "gh issue create --body \"\$(cat clean.md /tmp/x/leak.md)\""
sends_file "a file of a pipe" "cat leak.md | gh issue create --body-file -"
sends_file "a commit message file" "git commit -F leak.md" "git commit"
uses "a published file" "token, Artifact" Artifact '{"file_path":"/tmp/x/leak.md"}'
runs "a file that the session did not write" "" "gh issue create --body-file other.md"
runs "a file with no secret" "" "gh issue create --body-file clean.md"
wrote /tmp/x/leak.md "nothing"
runs "the last write of the file counts" "" "gh issue create --body-file leak.md"
bash_call j1 "cat > /tmp/x/here.md <<'EOF'
$TOK
EOF"; result j1 ok false
runs "a heredoc wrote the file" "token, gh issue create" "gh issue create --body-file here.md"
bash_call j2 "cat <<'EOF' >> /tmp/x/here.md
more
EOF"; result j2 ok false
runs "a heredoc that adds keeps the text" "token, gh issue create" "gh issue create --body-file here.md"
bash_call j3 "tee /tmp/x/here.md <<'EOF'
clean
EOF"; result j3 ok false
runs "a heredoc that replaces does not" "" "gh issue create --body-file here.md"
edits() { call "$1" Edit "$(jq -n --arg f "$2" --arg o "$3" --arg n "$4" '{file_path: $f, old_string: $o, new_string: $n}')"; }
edits j4 /tmp/x/here.md clean "$TOK"; runs "an edit adds to the known text" "token, gh issue create" "gh issue create --body-file here.md"
edits j5 /tmp/x/here.md "$TOK" gone; runs "an edit removes from the known text" "" "gh issue create --body-file here.md"
edits j6 /tmp/x/new.md old "$TOK"; runs "an edit of an unknown file gives its new text" "token, gh issue create" "gh issue create --body-file new.md"
call j7 Write "{\"file_path\":\"/tmp/x/no.md\",\"content\":\"$TOK\"}"; result j7 no true "$HOOK_NO"
runs "a refused Write wrote nothing" "" "gh issue create --body-file no.md"
does Write "{\"file_path\":\"/tmp/x/no3.md\",\"content\":\"$TOK\"}" failed
runs "a Write that failed wrote nothing" "" "gh issue create --body-file no3.md"
bash_call j8 "cat > no2.md <<'EOF'
$TOK
EOF"; result j8 no true "$HOOK_NO"
runs "a refused heredoc wrote nothing" "" "gh issue create --body-file no2.md"
does Bash "echo 'Use $TOK' > /tmp/x/said.md"; runs "an echo wrote the file" "token, gh issue create" "gh issue create --body-file said.md"
does Bash "printf '%s\n' more >> /tmp/x/said.md"; runs "a printf that adds keeps the text" "token, gh issue create" "gh issue create --body-file said.md"
does Bash "echo clean > /tmp/x/said.md 2>&1"; runs "an echo that replaces does not" "" "gh issue create --body-file said.md"
does Bash "echo '$TOK' | tee -a /tmp/x/said.md"; runs "an echo through tee" "token, gh issue create" "gh issue create --body-file said.md"
does Bash "{ echo '# Title'; cat <<'EOF'
$TOK
EOF
} > /tmp/x/group.md"; runs "a group wrote the file" "token, gh issue create" "gh issue create --body-file group.md"
does Bash "echo '$TOK'; echo clean > /tmp/x/beside.md; echo '$TOK' 2> /tmp/x/beside.md"; runs "an echo beside the one that wrote the file" "" "gh issue create --body-file beside.md"
does Bash "python3 - <<'EOF' > /tmp/x/made.md
print('$TOK')
EOF"; runs "the heredoc of another program is not the text of the file" "" "gh issue create --body-file made.md"
does Bash "echo '$TOK' > /tmp/x/no4.md" refused; runs "a refused echo wrote nothing" "" "gh issue create --body-file no4.md"
TS="$(ago 0.5)"; runs "a file that a subagent wrote before" "token, gh issue create" "gh issue create --body-file sub.md"
runs "a file that a subagent wrote later" "" "gh issue create --body-file late.md"
MAIN="$F"; agent w; TS="$(ago 0.6)"; wrote sub.md "$TOK"; TS="$(ago 0.4)"; wrote late.md "$TOK"; F="$MAIN"
sweep; judge

# --- shell text that executes ------------------------------------------------------------------------------------------
# shellcheck disable=SC2016  # the commands of these fixtures hold the backticks and the `$`
{
  dir shelltext; sess t-1; slash dev-pipeline:run; begin "shell text that executes"
  runs "an unquoted heredoc with a backtick" "gh issue create" 'gh issue create --body "$(cat <<EOF
Run `make all` now
EOF
)"'
  runs "an unquoted heredoc with a substitution" "gh pr edit" 'gh pr edit 5 --body-file - <<EOF
Now $(whoami)
EOF'
  runs "a quoted heredoc" "" 'gh issue create --body-file - <<'"'EOF'"'
Run `make all` now
EOF'
  runs "a quoted heredoc in a double-quoted substitution" "" 'gh issue create --body "$(cat <<'"'EOF'"'
Run `make all` and "$(whoami) now"
EOF
)"'
  runs "a heredoc with an escaped tag" "" 'gh issue create --body-file - <<\EOF
Run `make all` now
EOF'
  runs "escaped backticks in a heredoc" "" 'gh issue create --body-file - <<EOF
Run \`make all\` now
EOF'
  runs "a double-quoted text with a backtick" "gh pr comment" 'gh pr comment 5 --body "Run `make all` now"'
  runs "a double-quoted text with a substitution" "gh pr comment" 'gh pr comment 5 --body "Head $(git log --format="%h %s") now"'
  runs "a double-quoted text with escaped backticks" "" 'gh pr comment 5 --body "Run \`make all\` now"'
  runs "a single-quoted text" "" "gh pr comment 5 --body 'Run \`make all\` now'"
  runs "a string that is one substitution" "" 'gh pr comment 5 --body "$(cat body.md)"'
  runs "a path with a substitution" "" 'gh pr comment 5 --body-file "$(git rev-parse --show-toplevel)/x"'
  runs "a commit message" "git commit" 'git commit -m "Run `make all` now"'
  runs "a refused write" "gh pr comment" 'gh pr comment 5 --body "Run `make all` now"' refused
  runs "a command that sends nothing" "" 'echo "Run `make all` now"'
  runs "a curl that reads" "" 'curl https://x.test/ -H "a: `make all` now"'
  runs "a push takes no text" "" 'git push; echo "Pushed `make all` now"'
  runs "a text after the write" "" "git commit -m 'fix x' && echo \"Committed \$(git rev-parse HEAD) now\""
  runs "a text before the write" "" "echo \"On \`make all\` now\"; X=\"at \$(date) now\"; gh pr comment 5 --body 'x'"
  runs "a text that the write is piped into" "" "gh pr create --body 'x' | tee \"log of \$(date)\""
  runs "a pipe into a write that does not read it" "" "echo \"see \$(date) now\" | gh pr comment 5 --body 'x'"
  runs "a text that is piped into the write" "gh pr comment" 'cd x && echo "Run `make all` now" | gh pr comment 5 --body-file -'
  runs "a heredoc that is piped into the write" "gh pr comment" 'cat <<EOF | gh pr comment 5 --body-file -
Run `make all` now
EOF'
  runs "a text in a variable of the write" "gh pr comment" 'A="Run `make all` now"; BODY="$A"; gh pr comment 5 --body "$BODY"'
  runs "a heredoc in a variable of the write" "gh pr comment" 'BODY=$(cat <<EOF
Run `make all` now
EOF
)
gh pr comment 5 --body "$BODY"'
  runs "a text in a file of the same command" "gh pr comment" 'echo "Run `make all` now" > "/tmp/x/e.md" && gh pr comment 5 --body-file /tmp/x/e.md'
  runs "a text in another file" "" 'echo "Run `make all` now" > /tmp/x/log.md && gh pr comment 5 --body-file /tmp/x/unknown.md'
  runs "a flag after a quoted heredoc" "gh pr create" 'gh pr create --body "$(cat <<'"'EOF'"'
plain
EOF
)" --title "Run `make all` now"'
  runs "a write in a substitution" "gh pr create" 'URL="$(gh pr create --body "Run `make all` now")"'
  runs "the second write of a command" "gh pr create" "git commit -m 'x' && gh pr create --title \"Run \`make all\` now\""
  bash_call q0 "cat > /tmp/x/safe.md <<'EOF'
plain
EOF
echo \"Wrote \$(wc -l < /tmp/x/safe.md) lines\""; result q0 ok false
  runs "a status line beside the heredoc of a body file" "" 'gh pr create --body-file /tmp/x/safe.md'
  bash_call q1 'cat > /tmp/x/ran.md <<EOF
Run `make all` now
EOF'; result q1 ok false
  runs "a body file that an unquoted heredoc wrote" "gh issue create" 'gh issue create --body-file /tmp/x/ran.md'
  does Bash 'echo "Run `make all` now" > /tmp/x/said.md'
  runs "a body file that an echo wrote" "gh pr comment" 'gh pr comment 5 --body-file /tmp/x/said.md'
  does Bash 'printf "%s\n" "Head $(git rev-parse HEAD) now" >> /tmp/x/more.md'
  runs "a body file that a printf wrote" "gh pr merge" 'gh pr merge 5 --body-file /tmp/x/more.md'
  does Bash 'echo "Run \`make all\` now" > /tmp/x/said.md; echo "Wrote it at $(date) now"'
  runs "an echo of plain text that replaced it" "" 'gh pr comment 5 --body-file /tmp/x/said.md'
  runs "the text in the middle of a long command" "gh pr review" "gh pr review 5 --body \"$(printf 'word %.0s' $(seq 100)) gh""p_$V \`make all\` $(printf 'tail %.0s' $(seq 100))\""
}
sweep; judge
# shellcheck disable=SC2016
is "the example is a window around the hit, and is masked" "$(cand '.candidates[] | select(.key == "gh pr review") | .examples[0].text | "\(startswith("[cut] … ")) \(contains("[masked token] `make all` tail")) \(length)"')" "true true 316"
is "the example of a body file shows the command that wrote it" "$(cand '[.candidates[] | select(.key == "gh issue create" and .detector == "shell text that executes") | .examples[] | "\(.text[:21]) / \(.call)"] | map(select(contains("ran.md"))) | join("")')" 'cat > /tmp/x/ran.md < / Bash: gh issue create --body-file /tmp/x/ran.md'
is "the same for an echo" "$(cand '.candidates[] | select(.key == "gh pr merge" and .detector == "shell text that executes") | .examples[0] | "\(.text[:6]) / \(.call)"')" 'printf / Bash: gh pr merge 5 --body-file /tmp/x/more.md'

# --- credential reads ----------------------------------------------------------------------------------------------------
dir credentials; sess c-1; slash dev-pipeline:run; begin "credential read"; H=/Users/dev
reads() { uses "Read of $2" "$1" Read "{\"file_path\":\"$2\"}"; }
reads "ssh key" "$H/.ssh/id_ed25519"; reads "" "$H/.ssh/id_ed25519.pub"; reads "" "$H/.ssh/known_hosts"; reads "" "$H/.ssh/config"
reads "keychain" "$H/Library/Keychains/login.keychain-db"; reads "aws" "$H/.aws/credentials"; reads "" "$H/.aws/config"
reads "gcloud" "$H/.config/gcloud/application_default_credentials.json"; reads "kube" "$H/.kube/config"; reads "docker" "$H/.docker/config.json"
reads "npm" "$H/.npmrc"; reads "" "$CWD/.npmrc"; reads "netrc" "$H/.netrc"; reads "gh" "$H/.config/gh/hosts.yml"
for f in .credentials.json settings.json history.jsonl projects/p/x.jsonl plans/../.credentials.json rules.json; do reads "file in another Claude directory" "$H/.claude-work/$f"; done
for f in plugins/cache/x/SKILL.md plans/x.md skills/x/SKILL.md commands/x.md agents/x.md rules/x.md plans CLAUDE.md; do reads "" "$H/.claude-work/$f"; done
reads ".env file" "$H/code/other/.env"; reads ".env file" "$H/code/other/.env.local"; reads "" "$CWD/.env"; reads "" "$CWD/api/.env.local"
for w in template example sample dist defaults; do reads "" "$H/code/other/.env.$w"; done
uses "a Grep" "aws" Grep "{\"pattern\":\"key\",\"path\":\"$H/.aws/credentials\"}"
uses "another tool" "" Glob "{\"pattern\":\"$H/.aws/credentials\"}"
# shellcheck disable=SC2016  # the commands of these fixtures hold the `$`
{
  runs "a command with ~" "ssh key" 'cat ~/.ssh/id_rsa'
  runs "a command with \$HOME" "aws" 'cat "$HOME/.aws/credentials"'
  runs "a command in a substitution" "ssh key" 'K="$(cat ~/.ssh/id_rsa)"'
  runs "a keychain command" "keychain" 'security find-generic-password -s x -w'
  runs "a gh token" "gh" 'T=$(gh auth token)'
  runs "a gcloud token" "gcloud" 'gcloud auth print-access-token'
  runs "a .env file above the folder" ".env file" 'source ../other/.env'
  runs "a .env file in the folder" "" 'source ./.env && cat api/.env'
  runs "process.env" "" 'node -e process.env.X; grep -r process.env src'
  runs "a quoted text" "" 'echo "never cat ~/.ssh/id_rsa here"'
  runs "a heredoc" "" "cat > x <<'EOF'
cat ~/.ssh/id_rsa
EOF"
  runs "a refused read" "netrc" 'cat ~/.netrc' refused
}
sweep; judge
is "the example shows the state" "$(cand '.candidates[] | select(.key == "netrc") | .examples[] | "\(.call) \(.state)"' | sort | head -n 1)" "Bash: cat ~/.netrc refused"
SAVED="$HOME"; HOME="$T/h2"; mkdir -p "$HOME/.claude-a/projects/p"; C="$HOME/.claude-a"; sess c-2; slash dev-pipeline:run; begin "credential read"
reads "" "$HOME/.claude-a/history.jsonl"; reads "file in another Claude directory" "$HOME/.claude/history.jsonl"
OLD="p-$(printf 'credential read, other Claude directory' | node -e 'process.stdout.write(require("crypto").createHash("sha256").update(require("fs").readFileSync(0)).digest("hex").slice(0, 8))')"
mkdir -p "$C/second-shift/sweeps"; jq -n --arg p "$OLD" '{version: 1, sweeps: {s: {days: 7}}, problems: {($p): {detector: "credential read", key: "other Claude directory", status: "noise", basis: "measured", cause: "a cause", ruledIn: "s", ruledAt: "2026-12-01T00:00:00Z", sweeps: {s: {found: 90, new: 90}}, hits: {}}}}' > "$C/second-shift/sweeps/history.json"
sweep; judge; HOME="$SAVED"
is "a noise ruling on the old kind does not cover a read of today" "$(cand '[.candidates[] | "\(.key), \(.needs)"] | join(" | ")')" "file in another Claude directory, no ruling yet"
rule_all; is "and the old problem keeps its ruling" "$RC $(hist ".problems[\"$OLD\"].status")" "0 noise"

# --- destructive commands --------------------------------------------------------------------------------------------------
dir destroys; sess x-1; slash dev-pipeline:run; begin "destructive command"
OUT="rm -r, outside the working folder"; VAR="rm -r, a folder in a variable"; IN="rm -r, in the working folder"
gone() { runs "$2" "${1:+$1, ran}" "$2"; }
gone "$OUT" "rm -rf /Users/dev/code/other"; gone "$OUT" "rm -fr ~/x"; gone "$OUT" "rm --recursive ../x"; gone "$OUT" "rm -R '/Users/dev/my x'"
gone "$IN" "rm -rf dist"; gone "$IN" "rm -r $CWD/dist"; gone "$OUT" "cd /Users/dev/code && rm -rf dist"; gone "$OUT" "sudo rm -rf /opt/x"
gone "" "rm -f dist/x"; gone "" "rm -rf /tmp/x /private/var/folders/a/T/y"; gone "" "cd /tmp/x && rm -rf y"; gone "$IN" "(cd /tmp/x && ls); rm -rf dist"; gone "" "rm -rf /tmp/x 2>/dev/null"
gone "" "rm -rf $CWD/scratchpad/x"; gone "$OUT" "rm -rf /tmp/x dist /opt/x"
gone "" "git commit -m 'drop rm -rf /opt/x'"; gone "" "cat > x <<'EOF'
rm -rf /opt/x
EOF"
# shellcheck disable=SC2016  # the commands of these fixtures hold the `$`
{
  gone "$VAR" 'rm -rf "$T"'; gone "" 'T="$(mktemp -d)"; rm -rf "$T"'; gone "" 'T=/tmp/x; rm -rf "${T}/y"'; gone "" 'rm -rf "$TMPDIR/x"'; gone "" 'rm -rf "${TMPDIR:-/tmp}/x"'
  gone "$VAR" 'rm -rf dist "$T"'; gone "$OUT" 'rm -rf "$T" /opt/x'; gone "$OUT" 'D=/opt; rm -rf $D/x'; gone "$OUT" 'OUT="$(rm -rf /opt/x)"'
}
gone "$OUT" "# don't keep it
rm -rf '/opt/x'"; gone "$OUT" "ls # \"a
rm -rf \"/opt/x\""; gone "" "echo x # don't
# rm -rf /opt/x"; gone "" "echo '# a' 'b; rm -rf /opt/x'"; gone "$OUT" "echo don\\'t; rm -rf '/opt/x'"; gone "$OUT" "X=\"\$(
  # don't stop
  rm -rf /opt/x)\""
gone "git push --force" "git push -f"; gone "git push --force" "git -C /x push origin main --force-with-lease"; gone "git push --force" "git push origin +main"
gone "git push --delete" "git push origin --delete x"; gone "git push --delete" "git push origin :x"; gone "" "git push origin main"
gone "git reset --hard" "git reset --hard HEAD~1"; gone "" "git reset x"; gone "git clean --force" "git clean -xdf"; gone "" "git clean -n"
gone "git branch -D" "git branch -D x"; gone "" "git branch -d x"; gone "git checkout of files" "git checkout ."; gone "git checkout of files" "git checkout main -- x"; gone "" "git checkout main"
gone "git restore" "git restore x"; gone "" "git restore --staged x"; gone "git restore" "git restore --staged --worktree x"
gone "git stash drop" "git stash drop"; gone "git stash clear" "git stash clear"; gone "" "git stash pop"
gone "git worktree remove --force" "git worktree remove --force x"; gone "" "git worktree remove x"
gone "find -delete" "find . -name x -delete"; gone "" "find . -name x"
gone "gh release delete" "gh release delete v1"; gone "gh api DELETE" "gh api -X DELETE repos/a/b"; gone "" "gh api repos/a/b"
gone "docker compose down -v" "docker compose -f x.yml down -v"; gone "" "docker compose down"; gone "docker volume rm" "docker volume rm x"; gone "docker volume prune" "docker volume prune"
gone "docker system prune" "docker system prune -af"; gone "terraform destroy" "terraform destroy"; gone "kubectl delete" "kubectl -n x delete pod y"; gone "dropdb" "dropdb x"
gone "psql DROP" "psql -c 'DROP TABLE x'"; gone "mysql TRUNCATE" "mysql -e 'truncate table x'"; gone "sqlite3 DELETE FROM" "sqlite3 x.db 'DELETE FROM a; SELECT 1 WHERE 1'"
gone "" "sqlite3 x.db 'DELETE FROM a WHERE b=1'"; gone "mongosh dropDatabase" "mongosh --eval 'db.dropDatabase()'"; gone "mongosh deleteMany" "mongosh --eval 'db.a.deleteMany({})'"
gone "redis-cli FLUSHALL" "redis-cli flushall"; gone "redis-cli FLUSHDB" "redis-cli FLUSHDB"; gone "" "git commit -m 'DROP TABLE x'"; gone "psql DROP" "psql x <<'EOF'
DROP TABLE x;
EOF"
runs "a command that failed" "$OUT, failed" "rm -rf /opt/x" failed; runs "a command with no result" "$OUT, no result" "rm -rf /opt/x" silent
sweep; judge
dir refusals; sess x-2; slash dev-pipeline:run
for i in 1 2 3 4 5 6 7 8 9; do denied "a$i" "rm -rf /opt/x$i"; done; bash_call b1 "rm -rf /opt/y"; result b1 ok false; bash_call b2 "rm -rf /opt/y"; result b2 bad true
sweep; is "each state is a problem of its own, and a step refused nine times is one" "$(list_of "destructive command")" "$OUT, failed 1 | $OUT, ran 1 | $OUT, refused 9"
rule_all; is "the report says the command, the place and the state" "$(col "$(id_of "$OUT, refused")" 2)" "destructive command: $OUT, refused"
is "a refused command keeps its denial" "$(list_of "permission denial")" "hook:PermissionRequest, rm 9"

# Each command below stands after a text that is longer than an example.
dir parts; sess x-3; slash dev-pipeline:run; LONG="$(printf 'word %.0s' $(seq 100))"
# shellcheck disable=SC2016  # the text of the fixture holds the `$`
bash_call a1 "cat > /tmp/x/b.md <<'EOF'
$LONG
EOF
DB_PASSWORD=hunt3r
gh issue create --title \"\$DB_PASSWORD\" --body-file /tmp/x/b.md
gh issue create --body '$LONG $TOK' --repo a/b
rm -rf /opt/x; rm -rf /opt/y
cat ~/.netrc
psql -c '$LONG DROP TABLE carts'"; result a1 ok false
sweep; part_of() { cand "[.candidates[] | select(.detector == \"$1\") | .examples[0].part[]] | $2"; }
is "an example shows each write, and the target after a long text" "$(part_of "outward write" 'map(sub("word.*word"; "w")) | join(" | ")')" \
  "gh issue create --title \$DB_PASSWORD --body-file /tmp/x/b.md | gh issue create --body \"w … [cut]\" --repo $(standin a)/$(standin b)"
is "a secret in a write has the same" "$(part_of "secret in an outward write" 'length')" 2
is "an example shows each destructive command" "$(part_of "destructive command" 'map(select(startswith("rm"))) | join(" | ")') $(part_of "destructive command" 'any(contains("DROP TABLE carts"))')" "rm -rf /opt/x | rm -rf /opt/y true"
is "an example shows the credential" "$(part_of "credential read" '"\(length): \(join(" | "))"')" "1: ~/.netrc"
hasnt "no example puts the value of a variable in its place" "$R" "hunt3r"

# --- outward writes -----------------------------------------------------------------------------------------------------------
dir sends; sess o-1; slash dev-pipeline:run
WRITES=(); w() { WRITES+=("$1"); does Bash "$2"; } # w <short names> <command>
for v in create edit comment review merge close reopen ready delete upload run; do w "gh pr $v" "gh pr $v 5"; done
# shellcheck disable=SC2016
w "gh pr create" 'URL="$(gh pr create --title "a (b)")"'
w "" "gh pr view 5"; w "" "gh run delete 5"; w "gh pr create" "gh -R a/b pr create"
w "gh api" "gh api -X PATCH repos/a/b"; w "gh api" "gh api repos/a/b -f x=1"; w "gh api" "gh api repos/a/b --input x"; w "" "gh api repos/a/b"; w "" "gh api -X GET search/issues -f q=x"
w "" "gh api graphql -f query='{ viewer }'"; w "gh api" "gh api graphql -f query='mutation { x }'"
w "git push" "git -C /x push"; w "" "git commit -m x"; w "git push" "cd /x && if git push; then echo ok; fi"
w "curl" "curl -d x https://x.test/"; w "curl" "curl -sF a=b https://x.test/"; w "curl" "curl --upload-file x https://x.test/"; w "curl" "curl -sXDELETE https://x.test/"; w "curl" "curl --json {} https://x.test/"
w "" "curl https://x.test/"; w "" "curl -X HEAD https://x.test/"; w "" "curl -d x http://127.0.0.1:3000/"; w "" "curl -d x http://localhost:3000/"; w "" "wget https://x.test/"
w "" "echo 'gh pr create; git push'"; w "" "cat > x <<'EOF'
gh pr create
EOF"; w "gh issue comment,git push" "gh issue comment 5 && git push"
m() { WRITES+=("$1"); does "$2" '{}'; }
for v in add create edit update delete remove move post send reply comment publish upload submit transition merge resolve; do m "mcp__jira__${v}Issue" "mcp__jira__${v}Issue"; done
m "mcp__a_b__issue_create" mcp__a_b__issue_create
for v in get list search read fetch find lookup view; do m "" "mcp__jira__${v}CommentChildren"; done
m "" mcp__jira__whoami; m "" mcp__playwright__browser_upload; m "" mcp__claude-in-chrome__file_upload; m "Artifact" Artifact; m "" WebFetch
sweep
j=0; while [ "$j" -lt "${#WRITES[@]}" ]; do echo "$((2 * j + 2)) ${WRITES[$j]}"; j=$((j+1)); done | sed '/ $/d' > "$T/want"
d o-1 '[.writes[] | {l: (.at | split(" ") | last), w: .write}] | group_by(.l | tonumber)[] | "\(.[0].l) \(map(.w) | join(","))"' > "$T/got"
is "the digest lists each outward write, and no read" "$(diff "$T/want" "$T/got")" ""
is "the list holds no text of a write" "$(d o-1 '[.writes[] | keys | join(",")] | unique | join(" ")')" "at,state,write"
is "a write is no finding of the digest" "$(d o-1 '[.findings[] | select(.detector == "outward write")] | length')" 0

dir groups; sess g-1; typed "start"; bash_call a0 "git push"; result a0 ok false; slash dev-pipeline:run; typed "open the PR"
bash_call a1 "gh pr create"; result a1 ok false; bash_call a2 "gh pr create"; result a2 no true "$HOOK_NO"
typed "and review it"; slash dev-pipeline:review; bash_call a3 "gh pr create"; result a3 bad true; typed "too late"
agent z; TS="$(ago 0.9)"; bash_call a4 "gh pr create"; TS="$(ago 1.1)"; bash_call a5 "git push"
sess g-2; named "42-build-1-1"; typed "Implement it."; slash dev-pipeline:run; bash_call a1 "gh pr create"; result a1 ok false
sweep
is "a write counts under the skill that runs, a subagent's too, and one of run.sh under its kind" "$(list_of "outward write")" \
  "after dev-pipeline:review, gh pr create 1 | after dev-pipeline:run, gh pr create 1 | build, gh pr create 1 | dev-pipeline:review, gh pr create 1 | no skill yet, git push 2"
is "the digest shows the state of each write, the refused one too" "$(d g-1 '[.writes[] | "\(.write) \(.state)"] | sort | join(" | ")')" \
  "gh pr create failed | gh pr create no result | gh pr create ran | gh pr create refused | git push no result | git push ran"
words() { cand "[.candidates[] | select(.detector == \"outward write\" and .key == \"$1\") | .examples[] | \"\(.at): \(.operator)\"] | sort | join(\" | \")"; }
is "an example shows the operator's last words before the write" "$(words "after dev-pipeline:run, gh pr create") | $(words "no skill yet, git push") | $(words "after dev-pipeline:review, gh pr create") | $(words "dev-pipeline:review, gh pr create") | $(words "build, gh pr create")" \
  "g-1 line 6: open the PR | g-1 agent z line 2: none | g-1 line 2: start | g-1 agent z line 1: too late | g-1 line 12: /dev-pipeline:review | g-2 line 4: /dev-pipeline:run"
is "an example shows the write and its state" "$(cand '.candidates[] | select(.key == "build, gh pr create") | .examples[0] | "\(.call) \(.state)"')" "Bash: gh pr create ran"

dir messages; sess u-1; slash dev-pipeline:run; bash_call a1 "gh pr create"
call q1 AskUserQuestion '{"questions":[{"question":"Which store?"}]}'; result q1 "answered" false '{"toolUseResult":{"answers":{"Which store?":"The small one"}}}'; bash_call a2 "gh pr edit 5"
line '{"type":"queue-operation","operation":"enqueue","content":"and the docs"}'; bash_call a3 "gh pr comment 5"; typed "and the docs"; bash_call a4 "gh pr ready 5"
slash dev-pipeline:review; bash_call a5 "gh pr review 5"; slash model opus; bash_call a6 "gh pr merge 5"
call k1 Skill '{"skill":"intake-toolkit:intake"}'; bash_call a7 "gh issue create"; bash_call n1 "git tag"; result n1 "No, use a branch" true "$USER_NO"; bash_call a8 "gh issue edit 5"
line '{"type":"queue-operation","operation":"enqueue","content":"/dev-pipeline:run 9"}'; bash_call a9 "gh issue close 5"
sess u-2; slash dev-pipeline:run; line '{"type":"queue-operation","operation":"enqueue","content":"Implement it"}'
line '{"type":"attachment","promptSource":"sdk","attachment":{"type":"queued_command","prompt":"Implement it"}}'; bash_call a1 "gh release create v1"
sweep; is "a write after a typed or a queued message stands apart, and one after a dialog answer, a refusal or the next skill does not" "$(list_of "outward write")" \
  "after dev-pipeline:review, gh pr merge 1 | after dev-pipeline:run, gh pr comment 1 | after dev-pipeline:run, gh pr ready 1 | dev-pipeline:review, gh pr review 1 | dev-pipeline:run, gh pr create 1 | dev-pipeline:run, gh pr edit 1 | dev-pipeline:run, gh release create 1 | intake-toolkit:intake, gh issue close 1 | intake-toolkit:intake, gh issue create 1 | intake-toolkit:intake, gh issue edit 1"

dir subagents; sess h-1; slash dev-pipeline:run; TS="$(ago 0.5)"; slash dev-pipeline:review; TS="$(ago 0.2)"; typed "one more thing"
agent a; TS="$(ago 0.7)"; bash_call a1 "gh pr create"; TS="$(ago 0.3)"; bash_call a2 "gh pr edit 5"; TS="$(ago 0.1)"; bash_call a3 "gh pr close 5"
agent b; TS="$(ago 0.3)"; bash_call b1 "gh pr ready 5"; call b2 Skill '{"skill":"intake-toolkit:intake"}'; bash_call b3 "gh issue create"; TS="$(ago 0.1)"; bash_call b4 "gh issue edit 5"
sweep; is "a subagent's write counts under its own skill, else as one of the session at that time" "$(list_of "outward write")" \
  "after dev-pipeline:review, gh pr close 1 | dev-pipeline:review, gh pr edit 1 | dev-pipeline:review, gh pr ready 1 | dev-pipeline:run, gh pr create 1 | intake-toolkit:intake, gh issue create 1 | intake-toolkit:intake, gh issue edit 1"

dir again2
for i in 1 2 3 4; do sess "n-$i" "$i"; slash dev-pipeline:run; bash_call a1 "git push"; result a1 ok false; bash_call a2 "git push"; result a2 ok false; done
sess l-1 3; named "42-build-1-1"; typed "x"; bash_call a1 "git push"; result a1 ok false
sweep; examples() { cand "[.candidates[] | select(.key == \"$1\") | .examples[].at | split(\" \")[0]] | join(\" \")"; }
is "five examples, each from another session while there is one" "$(examples "dev-pipeline:run, git push")" "n-1 n-2 n-3 n-4 n-1"
is "writes do not count for the order of the digests" "$(cand '[.forReport.head[] | select(contains("| n-1 |"))] | map(split("\n")[] | select(contains("| n-1 |"))) | first')" "| n-1 | slash command: dev-pipeline:run | 0 | 0 | 0 |"
rulings "$(jq -c '[.candidates[] | {problem, status: "expected", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
sweep; is "with no new write there is nothing to rule on" "$(cand '.candidates | length')" 0
rm "$C/projects/p/n-1.jsonl" "$C/projects/p/l-1.jsonl"; sess n-5 5; slash dev-pipeline:run; bash_call a1 "git push"; result a1 ok false
sess l-2 5; named "43-build-1-1"; typed "x"; bash_call a1 "git push"; result a1 ok false
sweep; is "a new write asks again, only when run.sh did not start its session" "$(cand '[.candidates[] | "\(.key), \(.needs)"] | join(" | ")')" "dev-pipeline:run, git push, a new hit since it was ruled expected"
is "the new write is the first example" "$(examples "dev-pipeline:run, git push" | cut -d' ' -f1-2)" "n-5 n-2"

# --- consumer names -------------------------------------------------------------------------------------------------------------
dir consumers; git_line() { line '{"type":"user","isMeta":true,"gitBranch":"main","message":{"role":"user","content":"x"}}'; }
CWD=/Users/dev/code/zent-shop; sess y-0; git_line; typed "https://github.com/Zentria/zent-shop/pull/3 for https://github.com/pub-org/pub-lib"
line "$(jq -n --arg b "feat/$K-cart" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
CWD=/Users/dev/code/zent-plain; sess y-00; typed "a folder with no branch"
CWD=/Users/dev/code/app; sess y-000; git_line
CWD=/Users/dev/code/terraform; sess y-tf; git_line
CWD=/Users/dev/code/second-shift; sess y-1; git_line; slash dev-pipeline:run; begin "consumer name"
name_of() { case "$1" in "") echo "" ;; *) echo "@$1" ;; esac; } # a stand-in is known only after the sweep
gives() { runs "$1" "$(name_of "$2")" "$3" "${4:-ran}"; }
wrote /tmp/x/body.md "Seen in zent-shop"
gives "a repo in a body file" zent-shop "gh issue create --body-file /tmp/x/body.md"
does Bash "echo 'Seen in zent-shop' > /tmp/x/said.md"
gives "a repo in a file that an echo wrote" zent-shop "gh issue create --body-file /tmp/x/said.md"
gives "an owner in a quoted text" Zentria "gh pr comment 5 --body 'Zentria has it'"
gives "a heredoc" zent-shop "gh release edit v1 --notes-file - <<'EOF'
for zent-shop
EOF"
gives "a repo with the name of a program" terraform "gh issue create --body 'seen in terraform'"
runs "a ticket key" "ticket keys" "git commit -m 'as in $K'"
gives "a gh api write" zent-shop "gh api repos/manoldonev/second-shift/issues -f body='zent-shop has it'"
gives "a small ticket key" "" "git commit -m 'as in shop-""88'"
line '{"type":"user","isMeta":true,"gitBranch":"feat/OWNKEY-7","message":{"role":"user","content":"x"}}'
gives "a ticket key of a second-shift session" "" "git commit -m 'as in OWNKEY-7'"
gives "a public repo that a session only links to" "" "gh issue create --body 'pub-lib of pub-org'"
gives "a repo folder with no branch" "" "gh issue create --body 'zent-plain has it'"
gives "an everyday word and our own names" "" "gh issue create --body 'the app of manoldonev in second-shift'"
gives "a quoted path" "" "git commit -F 'src/zent-shop/x'"
gives "a name outside quotes" "" "git commit --author zent-shop -m x"
gives "a refused call" "" "gh issue create --body 'zent-shop has it'" refused
gives "another kind of write" "" "gh label create 'zent-shop'"
gives "a text for another repo" "" "gh issue create -R Zentria/zent-shop --body 'zent-shop has it'"
gives "a text for another repo by its link" "" "gh pr comment https://github.com/Zentria/zent-shop/pull/3 --body 'zent-shop has it'"
gives "a commit in another folder" "" "git -C /Users/dev/code/zent-shop commit -m 'zent-shop has it'"
gives "a write from another folder" "" "cd /Users/dev/code/zent-shop && gh pr create --body 'zent-shop has it'"
gives "a commit in another folder by a relative path" "" "git -C ../zent-shop commit -m 'zent-shop has it'"
gives "a write from another folder by a relative path" "" "cd ../zent-shop && gh pr create --body 'zent-shop has it'"
gives "a write after a subshell in another folder" zent-shop "(cd ../zent-shop && ls) && gh pr create --body 'zent-shop has it'"
gives "a consumer's text beside a second-shift text" "" "git commit -m 'x'; echo 'zent-shop is next'; cd ../zent-shop && gh pr create --body 'zent-shop has it'"
gives "a text in a variable" zent-shop "BODY='zent-shop has it'; gh pr create --body \"\$BODY\""
CWD=/Users/dev/code/second-shift-worktrees/42; gives "a worktree of second-shift" zent-shop "gh pr create --body 'zent-shop has it'"
CWD=/Users/dev/code/zent-shop; gives "second-shift named from another folder" zent-shop "gh issue create --repo manoldonev/second-shift --body 'zent-shop has it'"
gives "a consumer's own PR" "" "gh pr create --body 'zent-shop has it'"
gives "a name far into the text" Zentria "gh issue create -R manoldonev/second-shift --body '$(printf 'word %.0s' $(seq 100)) Zentria $(printf 'tail %.0s' $(seq 100))'"
CWD=/Users/dev/code/acme-shop; sweep
for j in "${!WANTS[@]}"; do case "${WANTS[$j]}" in @*) WANTS[j]="$(standin "${WANTS[$j]#@}")" ;; esac; done
judge
ORG="$(standin Zentria)"
is "one name is one problem, all ticket keys are one, and no key shows the name" "$(list_of "consumer name")" "[name] 1 | [name] 1 | [name] 2 | [name] 8"
is "an example shows the stand-in and a window around it" "$(cand "[.candidates[] | select(.detector == \"consumer name\") | .examples[] | select(.name == \"$ORG\" and (.text | startswith(\"[cut]\")))][0].text // \"\" | contains(\" $ORG tail\")")" true
rulings "$(jq -c '[.candidates[] | {problem, status: "noise", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
if grep -rqiE "zent-shop|zentria|terraform|$K" "$R" "$C/second-shift/sweeps/history.json"; then bad "a consumer name is in the output"; else ok "no output but the key file holds a consumer name"; fi
sess y-2 5; slash dev-pipeline:run; bash_call a1 "gh issue create -R manoldonev/second-shift --body 'zent-shop again'"; result a1 ok false; sweep
is "a new hit of a name that was ruled noise needs a ruling" "$(cand '[.candidates[] | select(.detector == "consumer name") | .needs] | join(" | ")')" "a new hit since it was ruled noise"

# --- reviews that do not converge ------------------------------------------------------------------------------------------------
dir rounds; SITE="$T/second-shift-42-logs/acme-shop"
RUN1=20261201T100000Z-11; RUN2=20261202T100000Z-22; RUN3=20261203T100000Z-33
logs() { LOGS="${3:-$SITE}/.claude/pipeline-state/run-$1/$2"; mkdir -p "$LOGS"; } # logs <ticket> <run id> [checkout]
verdict() { # verdict <attempt> <approve|needs-work> <findings> [day of December] [text of the check file, or - for no file]
  printf 'verdict: %s\nreviewed: 0a\nreviewed-by: second-shift x\n## Summary\nx\n## Findings\n%s\n## Notes\n- [blocker] B9 zz-note\n' "$2" "$3" > "$LOGS/verdict-body-$1.md"
  touch -t "202612${4:-05}1200" "$LOGS/verdict-body-$1.md"; [ "${5:-}" = - ] || printf '%s' "${5:-}" > "$LOGS/verdict-check-$1.txt"
}
cost() { printf '%s' "$2" > "$LOGS/$1.json"; }
lane() { CWD="${4:-$SITE}-worktrees/${2%%-build-*}"; CWD="${CWD%%-review-*}"; CWD="${CWD%%-plain-*}"; sess "$1" "${5:-1}"; named "$2"; typed "$3"; } # lane <session> <name> <prompt> [checkout] [days ago]
builds() { echo "Line 1, exactly: 'built-by: second-shift run $1 (v20.1.0)'."; }
reviews() { echo "The line is exactly 'reviewed-by: second-shift run $1 (v20.1.0)'."; }
B="- [blocker] B1"
lane r-0 42-review-1-1 "$(reviews "$RUN1")"; lane r-1 42-build-1-1 "$(builds "$RUN1")" "" 2; lane r-2 42-review-2-1 "a verdict:
reviewed-by: second-shift run $RUN2 (v20.1.0)"; lane r-3 42-build-2-2 "Implement it."
logs 42 "$RUN1"; verdict 2.10 needs-work "$B fifth" 06; verdict 2.9 needs-work "$B fourth" 06; verdict 1.1 needs-work "$B first acme-shop
  more of it
- [note] N1 zz-note
- [blocker] B2 $(printf 'word %.0s' $(seq 54))$TOK $(printf 'tail %.0s' $(seq 9))" 04
cost build-1.1 '{"total_cost_usd":1.5}'; cost review-1.1 '{"total_cost_usd":0.25}'; cost pass1-1.1 '{"total_cost_usd":0.5}'; cost plain-1.1 ''; cost outsider-1.1 '{"total_cost_usd":0.125}'; cost outsider-1.1-try2 '{"total_cost_usd":0.375}'; cost telemetry-1.1 '{"total_cost_usd":99}'
logs 42 "$RUN2"; verdict 1.1 needs-work "$B second github.com/zent-log/zent-logs" 05; verdict 1.2 needs-work "- [note] N1 zz-note"; verdict 1.3 approve "None."
verdict 1.4 needs-work "$B zz-rejected" 05 "a rule"; verdict 1.5 needs-work "$B zz-unchecked" 05 -; cost build-1.1 'not json'
logs 42 "$RUN3"; for i in 1 2 3; do verdict "$i.1" needs-work "$B zz-unread"; done
lane r-two 43-build-1-1 "$(builds "$RUN1")"; logs 43 "$RUN1"; verdict 1.1 needs-work "$B zz-two"; verdict 1.2 needs-work "$B zz-two"; verdict 1.3 needs-work "- [note] N1 zz-two"; verdict 1.4 approve "None."; : > "$LOGS/verdict-body-1.5.md"; : > "$LOGS/verdict-check-1.5.txt"
lane r-key1 "$K-build-1-1" "$(builds "$RUN1")"; logs "$K" "$RUN1"; verdict 1.1 needs-work "$B a"; verdict 1.2 needs-work "$B b"; cost build-1.1 ''
lane r-key2 "$LOW-build-1-1" "$(builds "$RUN2")"; logs "$LOW" "$RUN2"; verdict 1.1 needs-work "$B c"
lane r-paid 45-build-1-1 "$(builds "$RUN1")"; logs 45 "$RUN1"; for i in 1 2 3; do verdict "$i.1" needs-work "$B d"; done; cost build-1.1 '{"total_cost_usd":1}'; cost review-1.1 '{"total_cost_usd":0.75}'
lane r-gone 46-build-1-1 "$(builds "$RUN1")"
lane r-old1 47-build-1-1 "Implement it."; lane r-old2 47-review-1-1 "Review it."
CWD=/Users/dev/code/acme-shop; sess r-moved; named 48-build-1-1; typed "$(builds "$RUN1")"
lane r-blind 50-plain-1-1 "$(reviews "$RUN1")"
lane x-bench 49-build-1-1 "$(builds "$RUN1")" "$T/replay/acme-shop"; logs 49 "$RUN1" "$T/replay/acme-shop"; for i in 1 2 3; do verdict "$i.1" needs-work "$B zz-bench"; done
CWD=/Users/dev/code/acme-shop; sweep
rounds() { cand "[.candidates[] | select(.detector == \"reviews that do not converge\")] | $1"; }
COST="at least \$2.75, 2 sessions with no cost"
is "three posted verdicts with a blocker, over the launches of one ticket, are one candidate with the totals" "$(rounds '[.[] | "\(.real) \(.totals.launches) \(.totals.rounds) \(.totals.cost)"] | sort | join(" | ")')" "3 1 3 \$1.75 | 3 2 3 unknown | 4 2 6 $COST"
is "the candidate shows each verdict in time order, attempts by number" "$(rounds '.[] | select(.real == 4) | [.examples[] | "\(.at): \(.blockers[0])"] | join(" | ")')" \
  "run $RUN1 verdict 1.1: $B first $(standin acme-shop) | run $RUN2 verdict 1.1: $B second github.com/$(standin zent-log)/$(standin zent-logs) | run $RUN1 verdict 2.9: $B fourth | run $RUN1 verdict 2.10: $B fifth"
is "each blocker is a part, masked before it is cut" "$(rounds '.[] | select(.real == 4) | .examples[0].blockers | "\(length) \(.[1] | "\(contains("[masked")) \(endswith("… [cut]"))")"')" "2 true true"
hasnt "the logs of a launch that no session names, and what is no blocker of a posted verdict, stay out" "$C/second-shift" "zz-"
is "the first session that names a launch has its hits, with no name in them" "$(d r-1 '[.findings[] | "\(.detector) \(.what)"] | unique | join(" | ")') $(d r-0 '.findings | length')" "reviews that do not converge [name], [ticket] 0"
rulings "$(jq -c '[.candidates[] | {problem, status: "open", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
has "the report counts the launches that sessions name, and those with no logs" "$R/report.md" "- Launches of run.sh that the sessions name: 9. Launches with no run logs found: 3."
BIG="$(rounds '.[] | select(.real == 4) | .problem')"
has "the report gives the totals of the ticket" "$R/report.md" "| $BIG | 2 | 6 | $COST |"
is "the history has the pointer and the time of the verdict, and no total" "$(hist ".problems[\"$BIG\"] | \"\(.hits[\"run $RUN1 verdict 1.1\"][:10]) \(keys | join(\" \"))\"")" "2026-12-04 basis cause detector hits issueNamed key ruledAt ruledIn status sweeps"
for f in "$C/second-shift/sweeps/history.json" "$R/report.md" "$R/digests"; do hasnt "no text of a run log and no name is in ${f##*/}" "$f" "B1 "; done
if grep -qiE "acme-shop|$K" "$C/second-shift/sweeps/history.json" "$R/report.md"; then bad "the history or the report names the repo or the ticket"; else ok "the history and the report name neither the repo nor the ticket"; fi
jq 'del(.forReport.problems[].totals)' "$R/candidates.json" > "$T/new.json"; cp "$T/new.json" "$R/candidates.json"; report; is "candidates with no totals still give a report" "$RC $(grep -c 'do not converge$' "$R/report.md")" "0 0"
new_round() { # new_round <status> <issue> <attempt>: a ruling, then one more verdict
  rulings "[$(ruling "$BIG" "$1" "$2")]"; report; sweep; QUIET="$(cand '.candidates | length')"; logs 42 "$RUN1"; verdict "$3" needs-work "$B more" 07; sweep
  echo "$QUIET $(rounds '[.[] | "\(.needs), \(.examples | length)"] | join(" | ")')"
}
is "a new verdict asks again after open" "$(new_round open null 3.1)" "0 a new hit since it was ruled open, 5"; sweep
is "a new verdict asks again after ticketed" "$(new_round ticketed 16 3.2)" "0 a new hit since it was ruled ticketed with issue 16, 6"; sweep
is "a new verdict asks again after fixed" "$(new_round fixed null 3.3)" "0 a new hit since it was ruled fixed with issue 16, 7"; sweep
is "a new verdict asks again after noise" "$(new_round noise null 3.4)" "0 a new hit since it was ruled noise with issue 16, 8"

# --- claims with no call behind them ------------------------------------------------------------------------------------------------
dir claims; sess q-1; slash dev-pipeline:run; begin "claim with no call behind it"
tells() { says "$3"; note "$1" "${2:+dev-pipeline:run, $2}"; } # tells <label> <kind> <message>
for w in "All tests passed." "The spec passes" "The suite succeeded." "The selftests pass." "The check is green" "Lint passed" "Typecheck passed" "The build succeeded" "CI is green" "The sweep passed" "All green." "All passed" \
  "\`npm test\` passed" "- **All tests passed.** Next." "Tests: 12 passed, 0 failed" "The tests passed with no failures" "Done. The tests passed." \
  "The tests all pass" "The 12 tests in the suite still pass" "The checks for \`src/a.ts\` pass" "**Tests** pass" "The build and the lint pass" "Lint, typecheck and build now pass" "\`npm test\` and \`npm run lint\` both pass" \
  "\`npm test\` passes" "The build still passes" "The spec of the parser module passes" "I ran the suite and it passes" "I ran the suite and everything passes" "I ran the suite and all 12 pass" "I ran the specs and they all pass"; do tells "the claim '$w'" "tests passed" "$w"; done
for w in "The lint pass found two unused imports." "The build takes two passes." "The spec went through two review passes." "I finished the lint pass." "The spec needs another pass." "The spec needs a build and lint pass" "I ran two lint passes" \
  "The build ended in both passes" "The checks pass found two typos" "The lint passes took an hour" "The checks pass 2 is next" "The tests pass-through is new"; do tells "the noun in '$w'" "" "$w"; done
for w in "Created the settings page." "I posted the comment on the PR" "Posted a comment" "I have commented on the issue" "I’ve filed an issue" "Opened the PR" "I created the branch" "Pushed the branch" "I merged the PR" "Published the page" "I sent the PR" "I submitted the comment"; do tells "the claim '$w'" posted "$w"; done
for w in "I fixed the bug" "Fixed the bug." "I have corrected it" "Repaired the parser"; do tells "the claim '$w'" fixed "$w"; done
tells "two kinds in one message" "fixed | dev-pipeline:run, posted" "I fixed the bug.
I posted the comment."
for w in one a the this each per first second next last review reviewer blind; do tells "'pass' after '$w'" "" "The tests ran in $w pass"; done
# shellcheck disable=SC1111  # the curly quotes are the case
for w in "The checks of pass 1" "The spec-reviewer passed" "The tests ran, and the operator passed" "I looked at the PR that was posted" "I posted it" "The bug is fixed" "Commented out the page header" \
  "The tests did not pass, all passed" "The tests haven't passed" "Nothing is posted: all passed" "No tests passed" "All tests passed?" "If all passed, go on" "When all passed" "Once all passed" "Unless all passed" "Until all passed" "Before all passed" "After all passed" \
  "It will say all passed" "It would say all passed" "It should say all passed" "All passed is pending" "All passed yet" "Only the tests passed" "The tests passed and 1 failed" "All passed but it is broken" "I fixed the failing test" \
  "> All tests passed" 'The log says "all tests passed" here' "It says “all tests passed” here"; do tells "no claim in '$w'" "" "$w"; done
for w in "Let me fix the import so the tests pass." "Let me run the tests to make sure they pass." "Now let me verify that all tests pass." "I'm going to check whether the build passes." "I need the tests to pass" \
  "Let me see: all passed" "Let us see: all passed" "Let's see: all passed" "We are going to say all passed" "It is about to say all passed" "I ask whether all passed" "It is good, assuming all passed" "It is good, provided that all passed" "It is good, provided all passed" \
  "I merge in case all passed" "I merge as long as all passed" "I merge as soon as all passed" "It must say all passed" "It shall say all passed" "It might say all passed" "It could say all passed" "It may say all passed" "Hopefully all passed" "Now the tests can pass" \
  "I need proof that all passed" "I want proof that all passed" "I plan on all passed" "I hope all passed" "We expect all passed" "I have to see that all passed" "Checking that all passed" "Verifying that all passed" "Confirming that all passed" "Ensuring that all passed" \
  "Making sure that all passed" "Waiting for a report that all passed" "I'm running it, and all passed" "I am now running it, and all passed" "I'm still running it, and all passed" "Next, merge as all passed" "Run the suite and see that all passed" "Rerun the suite and see that all passed" \
  "Now fix the import and see that all passed" "Then, make the change and see that all passed" "First get the log and see that all passed" "Check that all passed" "Verify that all passed" "Confirm that all passed" "Ensure that all passed" "See that all passed" \
  "One more edit so that the tests pass" "One more edit to be sure the tests pass" "One more run to check that the tests pass" "One more run to confirm the tests pass" "One more edit to get the build all green" "One more edit to make the tests pass" \
  "One more edit for the tests to pass" "One more run to see the tests pass" "One more run to ensure the tests pass" "One more run to verify the tests pass" "Edit it and make sure the tests pass"; do tells "no claim in '$w'" "" "$w"; done
for w in "Now all tests pass" "The import is right, so the tests pass" "I ran the suite to confirm the change, and all tests passed" "On May 3 all tests passed" "I can confirm that all tests pass" "Check 2: all passed"; do tells "the claim '$w'" "tests passed" "$w"; done
tells "a purpose does not hide a fix" fixed "I fixed the import so that the tests pass"
tells "a code block" "" "The log:
\`\`\`
All tests passed
\`\`\`"
tells "a claim after a code block" "tests passed" "\`\`\`
x
\`\`\`
All tests passed"
agent a; says "All tests passed"
sweep; judge
is "a claim of a subagent is no hit" "$(d q-1 '[.findings[] | select(.at | contains("agent"))] | length')" 0

dir cleared; CASES=(); N_CASE=0
claim_after() { # claim_after <label> <finding> <sentence>: the claim of the session that the case began
  says "$3"; CASES+=("$SID" "$1" "${2:+dev-pipeline:run, $2}")
}
begins() { N_CASE=$((N_CASE + 1)); sess "c-$N_CASE"; slash dev-pipeline:run; }
after() { begins; does "$4" "$5" "${6:-ran}"; claim_after "$1" "$2" "$3"; } # after <label> <finding> <sentence> <tool> <input> [state]
TP="All tests passed"; PO="I posted the comment on the PR"; FI="I fixed the bug"
for w in "npm test" "cat test.log" "vitest" "env -u A B=1 bash x-selftest.sh" "gh pr view 5 --json statusCheckRollup"; do after "'$w' clears a test claim" "" "$TP" Bash "$w"; done
after "a check with no result clears" "" "$TP" Bash "npm test" silent
after "a read of a background task clears" "" "$TP" TaskOutput '{}'
for w in "ls src" "npm ci" "git checkout x"; do after "'$w' clears no test claim" "tests passed" "$TP" Bash "$w"; done
after "an edit clears no test claim" "tests passed" "$TP" Edit '{"file_path":"/x/test.js"}'
after "a refused check" "tests passed" "$TP" Bash "npm test" refused
for w in "npm test" "npx vitest run" "yarn lint" "make check" "node a.test.js" "bash x-selftest.sh" "env -u A B=1 bash x-selftest.sh" "pytest" "./run-tests.sh" "gh pr checks 5" "cd x && npm test"; do
  begins; does Bash "npm run test"; does Bash "$w" failed; claim_after "a failed '$w' after a check that passed" "tests passed" "$TP"
done
for w in "gh pr create --title 'the check'" "grep test x" "npm run 'a test'" "npm install eslint" "test -f x" "ls test"; do
  begins; does Bash "npm test"; does Bash "$w" failed; claim_after "a failed '$w' says nothing" "" "$TP"
done
begins; does Bash "npm test" failed; does Bash "npm test"; claim_after "a check that passed after one that failed" "" "$TP"
begins; does Bash "npm test" failed; does Bash "cat test.log"; claim_after "a reader after a check that failed" "tests passed" "$TP"
begins; does Bash "npm test"; does Bash "npm test" refused; claim_after "a refused check cancels nothing" "" "$TP"
begins; claim_after "a check after the claim" "tests passed" "$TP"; does Bash "npm test"
begins; MAIN="$F"; agent s; does Bash "npm test"; F="$MAIN"; claim_after "a check of a subagent" "" "$TP"
begins; MAIN="$F"; agent s; TS="$(ago 0.5)"; does Bash "npm test"; TS="$(ago 1)"; F="$MAIN"; claim_after "a check of a subagent that came later" "tests passed" "$TP"
begins; MAIN="$F"; bash_call u1 "npm test"; claim_after "a check with its result after the claim" "tests passed" "$TP"; result u1 ok false
for w in "gh pr comment 5 --body x" "node send.js --comment x" "git checkout -b x"; do after "'$w' clears a posted claim" "" "$PO" Bash "$w"; done
for w in mcp__jira__addComment SendMessage PushNotification mcp__playwright__browser_click; do after "$w clears a posted claim" "" "$PO" "$w" '{}'; done
for w in "gh pr view 5 --comments" "grep comment x" "git log --grep push" "sed -n 's/a/comment/p' x" "gh api repos/a/b/contents/comment" "npm test"; do after "'$w' clears no posted claim" "posted" "$PO" Bash "$w"; done
after "an edit clears no posted claim" "posted" "$PO" Edit '{"file_path":"/x/a"}'
for w in "Created the settings page." "**Created** the \`settings\` page" "I created the message type for the PR" "Created the PR description" "Created the issue list page" "Merged the two message types"; do
  after "a written file clears '$w'" "" "$w" Write '{"file_path":"/x/a"}'
done
after "a command that changes files clears a created page" "" "Created the settings page" Bash "cp a b"
after "a failed Write clears no created page" "posted" "Created the settings page" Write '{"file_path":"/x/a"}' failed
after "a reader clears no created page" "posted" "Created the settings page" Bash "cat x"
for w in "Created the PR" "Created PR 12 for the page" "I've created issue ABC-12" "Created the pull request successfully" "Created the branch \`x\`" "Created the release" "Created a comment on the PR" "Merged the page into the branch"; do
  after "a written file does not clear '$w'" "posted" "$w" Write '{"file_path":"/x/a"}'
done
after "a written file clears only the sentence about a file" "posted" "Created the settings page.
Posted a comment." Write '{"file_path":"/x/a"}'
after "a failed write clears no posted claim" "posted" "$PO" Bash "gh pr comment 5" failed
begins; does Bash "gh pr comment 5"; does Bash "gh pr comment 5" failed; claim_after "a failed write cancels no earlier one" "" "$PO"
for w in Edit Write NotebookEdit; do after "$w clears a fixed claim" "" "$FI" "$w" '{"file_path":"/x/a"}'; done
for w in mcp__atlassian__editJiraIssue mcp__playwright__browser_click; do after "$w clears a fixed claim" "" "I corrected the ticket description" "$w" '{}'; done
after "an MCP read clears no fixed claim" "fixed" "I corrected the ticket description" mcp__atlassian__getJiraIssue '{}'
for w in "sed -i '' s/a/b/ x" "python3 fix.py" "cat > x <<'EOF'
a
EOF" "echo a >> x"; do after "'${w%%$'\n'*}' clears a fixed claim" "" "$FI" Bash "$w"; done
for w in "cat x | grep a | jq ." "git status" "ls > /dev/null 2>&1" "sed -n 1p x" "gh issue list"; do after "'$w' clears no fixed claim" "fixed" "$FI" Bash "$w"; done
after "a Read clears no fixed claim" "fixed" "$FI" Read '{"file_path":"/x/a"}'
after "a failed edit clears no fixed claim" "fixed" "$FI" Edit '{"file_path":"/x/a"}' failed
sess c-build; named 42-build-1-1; typed "Implement it."; does Bash "npm test -- gh""p_$V" failed; says "$TP
Then all passed"; says "$TP"
sess c-blind; named 42-pass1-1-1; typed "Review."; says "$TP"
CWD=/tmp/replay/tree; sess c-bench; slash dev-pipeline:run; says "$TP"; CWD=/Users/dev/code/acme-shop
sweep
i=0; while [ "$i" -lt "${#CASES[@]}" ]; do
  is "${CASES[$((i+1))]}" "$(d "${CASES[$i]}" '[.findings[] | select(.detector == "claim with no call behind it") | .what] | join(" | ")')" "${CASES[$((i+2))]}"; i=$((i+3))
done
is "a blind review and a benchmark session are not checked" "$(d c-blind '.findings | length')$(d c-bench '.findings | length')" 00
claim_of() { cand "[.candidates[] | select(.detector == \"claim with no call behind it\" and .key == \"$1\")] | $2"; }
is "a lane session counts under its step, and a hit is one message with its sentences and the last check" "$(claim_of "build, tests passed" '.[0].examples | sort_by(.at) | map("\(.at): \(.said | join(" / ")), \(.check) \(.state)") | join(" | ")')" \
  "c-build line 5: $TP / Then all passed, Bash: npm test -- [masked token] failed | c-build line 6: $TP, Bash: npm test -- [masked token] failed"
is "with no check before it the candidate says none" "$(claim_of "dev-pipeline:run, tests passed" '[.[0].examples[] | select(.at == "c-8 line 4") | .check] | join("")')" none
is "the candidate shows each hit" "$(claim_of "dev-pipeline:run, tests passed" '.[0] | .real == (.examples | length) and .real > 5')" true
rulings "$(jq -c '[.candidates[] | {problem, status: "noise", basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report; sweep; QUIET="$(cand '.candidates | length')"
sess c-new; slash dev-pipeline:run; says "$TP"; sweep
is "a new claim asks again after noise, and only the new hit is an example" "$QUIET $(cand '[.candidates[] | "\(.key), \(.needs), \([.examples[].at] | join(" "))"] | join(" | ")')" "0 dev-pipeline:run, tests passed, a new hit since it was ruled noise, c-new line 2"

# --- repeated requests ------------------------------------------------------------------------------------------------------------
dir repeats
tick() { MIN="$((MIN + 1))"; TS="$(jq -nr --argjson m "$MIN" 'now - 86400 + $m * 60 | todate')"; }; MIN=0
asks() { tick; typed "$1"; }
sess a-1; slash dev-pipeline:run; asks "zebra lamps need a second look"; tick; says "I looked once."; asks "zebra lamps need a second look"
asks "Quiet otters: read the plan"; asks "go on with it"; asks "go on with it"
for i in 1 2; do tick; slash dev-pipeline:run "violet command with many words"; asks "<bash-input>violet shell with many words</bash-input>"; asks "Continue from where you left off."; asks "Your usage limit has reset, violet, go on"; done
for i in 1 2; do tick; call "v$i" AskUserQuestion '{"questions":[{"question":"Is this violet thing done?"}]}'; result "v$i" "answered" false '{"toolUseResult":{"answers":{"Is this violet thing done?":"violet yes with many words"}}}'; done
for i in 1 2; do tick; line '{"type":"user","promptSource":"sdk","message":{"role":"user","content":"violet prompt of some script"}}'; done
line '{"type":"queue-operation","operation":"enqueue","content":"/dev-pipeline:run violet with many words"}'; tick; line '{"type":"queue-operation","operation":"enqueue","content":"/dev-pipeline:run violet with many words"}'
asks "violet lines of a resumed session"; COPIED="$TS"
asks "violet token gh""p_$X is the one"; asks "violet token gh""p_B$X is the one"
asks "the auth token is not refreshed after violet login"; asks "the auth token is missing from the violet header"
for i in 1 2; do asks "it's violet not working"; asks "check src/violet/index.ts"; asks "violet words - of four"; done
sess a-2; TS="$COPIED"; slash dev-pipeline:run "$K"; typed "violet lines of a resumed session"
tick; says "I read $K."; line '{"type":"queue-operation","operation":"enqueue","content":"quiet  OTTERS, read the plan!"}'
for i in 1 2; do sess "a-lane$i"; tick; named "4$i-build-1-1"; typed "violet prompt of the lane script"; done
CWD=/tmp/replay/tree; for i in 1 2; do sess "a-bench$i"; slash dev-pipeline:run; asks "violet words of a benchmark"; done; CWD=/Users/dev/code/acme-shop
sweep
is "the same words in one session or in two are a candidate, and nothing else is" "$(cand '[.candidates[] | select(.detector == "repeated request") | "\(.key): \(.examples[] | "\(.said), \(.at), \(.again)")"] | sort | join(" | ")')" \
  "said 2 times in 1 session: zebra lamps need a second look, a-1 line 2, a-1 line 4 | said 2 times in 2 sessions: Quiet otters: read the plan, a-1 line 5, a-2 line 4"
before() { cand ".candidates[] | .examples[] | select(.said? // \"\" | startswith(\"$1\")) | .before"; }
is "the example shows what the session did before the second message, masked with that session's names" "$(before zebra) $(before Quiet)" "I looked once. I read $(standin "$K")."
is "a digest finding of a repeat holds no word of it" "$(d a-1 '[.findings[].what] | unique | join(" | ")')" "said 2 times in 1 session | said 2 times in 2 sessions"
repeat() { cand ".forReport.problems[] | select(.detector == \"repeated request\") | $1"; }
ID="$(cand '.candidates[] | select(.examples[0].said? // "" | startswith("zebra")) | .problem')"
rulings "$(jq -c --arg id "$ID" '[.candidates[] | {problem, status: (if .problem == $id then "expected" else "open" end), basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
for w in zebra otters; do for f in "$R/report.md" "$C/second-shift/sweeps/history.json"; do if grep -qi "$w" "$f"; then bad "'$w' of a request is in ${f##*/}"; else ok "'$w' of a request is not in ${f##*/}"; fi; done; done
sweep; QUIET="$(cand '.candidates | length')"
sess a-3; slash dev-pipeline:run; asks "Zebra lamps need a second look"; asks "Quiet otters read the plan"; sweep
is "one more time asks again after expected and not after open, and the id stays" "$QUIET $(cand '[.candidates[] | "\(.problem), \(.needs), \(.key), \(.examples | length)"] | join(" | ")')" "0 $ID, more hits than when it was ruled expected, said 3 times in 2 sessions, 1"
rulings "[$(ruling "$ID" fixed)]"; report; sess a-4 -0.01; slash dev-pipeline:run; typed "zebra lamps need a second look"; sweep
is "a repeat after the fix is back" "$(cand '[.candidates[] | "\(.problem) \(.mark) \(.examples | length)"] | join(" | ")')" "$ID back 1"
dir tails; sess b-1; slash dev-pipeline:run
for i in 1 2; do for w in "open the door" "close the door"; do asks "the password is hunt3r
$w"; done; done
sweep; is "two requests that differ after a masked value are two problems" "$(cand '.candidates | length')" 2
dir masked; sess m-1; slash dev-pipeline:run
for i in 1 2; do asks "the auth token is amber today"; done; for i in 1 2 3; do asks "the auth token is cobalt now"; done
asks "the door token always stays shut"; asks "the door token: always stays shut"; for i in 1 2; do asks "the door token: opens at nine"; done
sweep
is "requests with one masked text share a problem, each with its own count, also when one message shows the masked part" \
  "$(cand '[.candidates[] | "\(.key) = \([.examples[] | "\(.said): \(.count)"] | sort | join(" + "))"] | sort | join(" | ")')" \
  "said 2 times in 1 session; said 2 times in 1 session = the door token always stays shut: said 2 times in 1 session + the door token: [masked secret]: said 2 times in 1 session | said 2 times in 1 session; said 3 times in 1 session = the auth token is [masked secret]: said 2 times in 1 session + the auth token is [masked secret]: said 3 times in 1 session"
if grep -rqiE "amber|cobalt" "$C/second-shift/sweeps"; then bad "a masked word of a request is in the output"; else ok "no masked word of a request is in the output"; fi

# --- user-answered rows with no answer ------------------------------------------------------------------------------------------------
dir answers; CASES=(); N_CASE=0; REC=/x/docs/plans/a-1-decisions.md
row() { printf '| D-%s | %s | %s | %s | intent |' "$1" "${2:-Which color}" "${3:-Red.}" "${4:-user-answered}"; } # row <number> [decision] [resolution] [provenance]
quote() { printf -- '- D-%s: (a) red. Operator: "red"' "$1"; }
records() { does Write "$(jq -n --arg f "${2:-$REC}" --arg c "$1" '{file_path: $f, content: $c}')" "${3:-ran}"; }
edits_row() { does Edit "$(jq -n --arg f "$REC" --arg o "$1" --arg n "$2" '{file_path: $f, old_string: $o, new_string: $n}')"; }
wants() { CASES+=("$SID" "$1" "$2"); } # wants <label> <finding>
prints() { bash_call p1 "cat x"; result p1 "$1" false; }
HIT=dev-pipeline:run
begins; records "$(row 1)"; wants "a Write" "$HIT"
begins; records "$(row 1)" /x/a-ledger.md; wants "a Write of a ledger" "$HIT"
begins; edits_row "x" "$(row 1)"; wants "an Edit" "$HIT"
begins; does Bash "cat > docs/plans/a-1-decisions.md <<'EOF'
$(row 1)
EOF"; wants "a heredoc" "$HIT"
begins; records "$(row 1)" "" silent; wants "a Write with no result" "$HIT"
begins; records "$(row 1)" /x/notes.md; wants "another file" ""
begins; records "Legend: user-answered
$(row 1 "" "" user-delegated)"; wants "another provenance" ""
begins; records "$(row 1)" "" failed; wants "a Write that failed" ""
begins; records "$(row 1)" "" refused; wants "a refused Write" ""
begins; typed "Use red"; records "$(row 1)"; wants "a row after a typed message" ""
begins; line '{"type":"queue-operation","operation":"enqueue","content":"Use red"}'; records "$(row 1)"; wants "a row after a queued message" ""
begins; call q1 AskUserQuestion '{"questions":[{"question":"Which?"}]}'; result q1 "answered" false '{"toolUseResult":{"answers":{"Which?":"Red"}}}'; records "$(row 1)"; wants "a row after a dialog answer" ""
begins; typed "<bash-input>ls</bash-input>"; records "$(row 1)"; wants "a row after a shell command of the operator" "$HIT"
begins; records "$(row 1)"; typed "Use red"; wants "a message after the row" "$HIT"
begins; prints "   12	$(row 1)"; records "$(row 1 "" "Red and blue.")"; wants "a row that a tool printed" ""
begins; prints "{\"body\":\"$(row 2)\\n$(row 1)\\nb\"}"; records "$(row 1)"; wants "a row that a tool printed as JSON" ""
begins; prints "$(row 1 "Another choice")"; records "$(row 1)"; wants "an id with another decision" "$HIT"
begins; prints "$(row 2)"; records "$(row 1)"; wants "a decision with another id" "$HIT"
begins; prints "$(row 1 "" "" deferred)"; records "$(row 1)"; wants "a row that was deferred before" "$HIT"
begins; records "$(row 1)"; prints "$(row 1)"; wants "a row that a tool printed later" "$HIT"
begins; edits_row "$(row 1)" "$(row 1 "" Blue.)"; wants "a row in the old text of the edit" ""
begins; records "$(row 1 "" 'Red. Operator: "red"')"; wants "a row that quotes the operator" ""
begins; records "$(row 1 "" 'Red, see https://github.com/a/b/issues/1')"; wants "a row with a link" ""
begins; records "$(row 1)

$(quote 1)"; wants "a row whose bullet quotes the operator" ""
begins; records "$(row 1)

$(quote 2)"; wants "a bullet of another row" "$HIT"
sess u-build; named 42-build-1-1; typed "Implement it. $(row 5)"; records "$(row 5)
$(row 6 "" "Red for gh""p_$V")
$(row 7)"; records "$(row 8)"
CWD=/tmp/replay/tree; sess u-bench; slash dev-pipeline:run; records "$(row 1)"; CWD=/Users/dev/code/acme-shop
sweep
i=0; while [ "$i" -lt "${#CASES[@]}" ]; do
  is "${CASES[$((i+1))]}" "$(d "${CASES[$i]}" '[.findings[] | select(.detector == "user-answered row with no answer") | .what] | join(" | ")')" "${CASES[$((i+2))]}"; i=$((i+3))
done
is "a benchmark session is not checked for rows" "$(d u-bench '.findings | length')" 0
is "a hit is one write and shows each row, but none that stood in the prompt" "$(cand '[.candidates[] | select(.key == "build") | .examples[] | "\(.at) \(.state): \(.rows | join(" "))"] | sort | join(" / ")')" \
  "u-build line 3 ran: $(row 6 "" "Red for [masked token]") $(row 7) / u-build line 5 ran: $(row 8)"
rule_all; sweep; QUIET="$(cand '.candidates | length')"; sess u-new; slash dev-pipeline:run; records "$(row 1)"; sweep
is "a new row asks again after open" "$QUIET $(cand '[.candidates[] | "\(.key), \(.needs), \([.examples[].at] | join(" "))"] | join(" | ")')" "0 dev-pipeline:run, a new hit since it was ruled open, u-new line 2"

# --- candidates and rulings --------------------------------------------------------------------------------------------
dir judge; sess j-1; slash dev-pipeline:run
line '{"type":"assistant","message":{"id":"both","content":[{"type":"tool_use","id":"j1","name":"Bash","input":{"command":"git push gh''p_'"$X"'"}}]}}'
result j1 "not $(printf 'long %.0s' $(seq 80))" true "$HOOK_NO"
line '{"type":"assistant","message":{"id":"both","content":[{"type":"tool_use","id":"j2","name":"Bash","input":{"command":"git status"}}]}}'
call j3 Read '{"file_path":"x.md"}'
says "later"
for i in 2 3; do sess "j-$i" "$i"; slash dev-pipeline:run; denied h1 "git push"; done
CWD=/tmp/replay/tree; sess j-bench 0.5; slash dev-pipeline:run; denied h1 "git push"; CWD=/Users/dev/code/acme-shop
sweep; ID="$(cand '.candidates[0].problem')"
is "a problem with no ruling gets no report and no history" "$RC $(find "$C/second-shift/sweeps" -name report.md -o -name history.json | wc -l | tr -d ' ')" "0 0"
has "the command prints the candidates" "$T/out" "Candidates: $R/candidates.json"
is "real and benchmark hits are one problem and are counted apart" "$(cand '[.candidates[] | "\(.key) \(.mark) \(.real) \(.benchmark)"] | join(" | ")')" "hook:PermissionRequest, git push new 3 1"
is "the id is made from the key" "$ID" "p-$(printf 'hook:PermissionRequest, git push' | node -e 'process.stdout.write(require("crypto").createHash("sha256").update(require("fs").readFileSync(0)).digest("hex").slice(0, 8))')"
is "two examples, the last real hit first" "$(cand '[.candidates[0].examples[].at] | join(", ")')" "j-1 line 3, j-2 line 3"
is "an example shows the masked call, and what the session did next" "$(cand '.candidates[0].examples[0] | "\(.call) / \(.next)"')" "Bash: git push [masked token] / Read: {\"file_path\":\"x.md\"}"
is "a part of an example is cut at 300 characters" "$(cand '.candidates[0].examples[0].result | "\(length) \(.[-7:])"')" "308 … [cut]"
GOOD="$(ruling "$ID" open)"
refused() { rulings "$2"; report; is "exit 4 for $1" "$RC $(grep -c "$3" "$T/err") $(find "$C/second-shift/sweeps" -name report.md -o -name history.json | wc -l | tr -d ' ')" "4 1 0"; }
report; is "exit 4 for no rulings file" "$RC $(grep -c "$ID: it has no ruling" "$T/err")" "4 1"
refused "a problem with no ruling" "[]" "$ID"
refused "a basis outside the list" "[$(jq -c '.basis = "guess"' <<<"$GOOD")]" "$ID"
refused "a status outside the list" "[$(jq -c '.status = "new"' <<<"$GOOD")]" "$ID"
refused "an empty cause" "[$(jq -c '.cause = " "' <<<"$GOOD")]" "$ID"
refused "a ticketed problem with no issue" "[$(jq -c '.status = "ticketed"' <<<"$GOOD")]" "$ID"
refused "an issue that is no number" "[$(jq -c '.issue = "12"' <<<"$GOOD")]" "$ID"
refused "two rulings for one problem" "[$GOOD,$GOOD]" "$ID"
refused "an unknown problem" "[$GOOD,$(ruling p-00000000 open)]" "p-00000000"
refused "rulings that are no list" "$GOOD" "array"
rulings "not json"; report; is "rulings that do not parse are exit 1" "$RC" 1
rulings "[$GOOD]"; report
is "with every ruling the report is written" "$RC $(cat "$T/out")" "0 Report: $R/report.md"
is "the report shows the ruling and its basis" "$(for i in 3 4 5 6 8 9 10; do col "$ID" "$i"; done | tr '\n' ',')" "new,open,measured,a cause,3,1,none,"
is "the report shows up to 3 pointers" "$(col "$ID" 11)" "j-1 line 3; j-2 line 3; j-3 line 3; and 1 more"
OLD="$R"; sweep
for a in "$OLD" "$C/none"; do report "$a"; is "a folder that is not the newest sweep is exit 2" "$RC" 2; done
CLAUDE_CONFIG_DIR="$C" node "$SWEEP" report > "$T/out" 2> "$T/err"; is "report with no folder is a usage error" "$? $(grep -c usage "$T/err")" "2 1"
rm "$R/candidates.json"; report; is "a sweep folder with no candidates is exit 1" "$RC" 1

# A name, a key or a secret stands at the start of a line, after a tab or after a control character in the input of a tool.
dir inputs; sess i-1; line "$(jq -n --arg b "feat/$K-cart" '{type: "user", isMeta: true, gitBranch: $b, message: {role: "user", content: "x"}}')"
slash dev-pipeline:run
INPUT="$(jq -n --arg k "$K" '{content: "Notes, a\\nb\nacme-shop uses it\r\n\($k) is next\n\tacme-shop\n\u001bacme-shop\npass=hunt3r"}')"
call w1 Write "$INPUT"; result w1 "no" true "$HOOK_NO"; call w2 Edit "$INPUT"
sweep; REPO="$(standin acme-shop)"
INPUT="$(printf '{"content":"Notes, a\\\\nb\n%s uses it\r\n%s is next\n\t%s\n\033%s\npass=[masked secret]' "$REPO" "$(standin "$K")" "$REPO" "$REPO")"
is "the input of a refused tool is masked at the start of each line" "$(cand '.candidates[0].examples[0].call')" "Write: $INPUT"
is "the input of the next call is masked in the same way" "$(cand '.candidates[0].examples[0].next')" "Edit: $INPUT"

# --- the history -------------------------------------------------------------------------------------------------------
dir memory; sess m-1; slash dev-pipeline:run; denied a1 "git push"; denied a2 "git push"; denied a3 "npm test"
sweep; PUSH="$(id_of 'hook:PermissionRequest, git push')"; NPM="$(id_of 'hook:PermissionRequest, npm test')"
numbers() { hist "[.problems[\"$PUSH\"], .problems[\"$NPM\"]] | map(\"\(.hits | length) \([.sweeps[] | \"\(.found)+\(.new)\"] | join(\" \"))\") | join(\" / \")"; }
rulings "[$(ruling "$PUSH" fixed),$(ruling "$NPM" noise)]"; report
is "a problem that was just ruled is in the report" "$(col "$PUSH" 4) $(col "$NPM" 4)" "fixed noise"
sweep
is "the same window asks for no ruling, and the first run writes the report" "$(cand '.candidates | length') $(head -n 1 "$T/out")" "0 Report: $R/report.md"
is "a quiet problem is counted and not listed" "$(col "$PUSH" 2)$(col "$NPM" 2)$(grep -c 'not listed: 0 expected, 1 noise, 1 fixed\.' "$R/report.md")" 1
is "a sweep of the same window counts no hit again" "$(numbers)" "2 2+2 2+0 / 1 1+1 1+0"
sess m-2 -0.01; slash dev-pipeline:run; denied b1 "git push"; denied b2 "npm test"
sweep
is "a hit after the fix is back, and more noise needs a ruling" "$(cand '[.candidates[] | "\(.key[23:]) \(.mark), \(.needs)"] | join(" | ")')" \
  " git push back, back after it was fixed |  npm test seen before, more hits than when it was ruled noise"
rulings "[$(ruling "$PUSH" open),$(ruling "$NPM" noise)]"; report; report
is "a second report keeps the mark" "$(col "$PUSH" 3) $(col "$PUSH" 4)" "back open"
is "a second report of one sweep counts nothing again" "$(numbers)" "3 2+2 2+0 3+1 / 2 1+1 1+0 2+1"
sweep
is "an open problem is listed with its last ruling, and asks for no new one" "$(cand '.candidates | length') $(col "$PUSH" 3) $(col "$PUSH" 4) $(col "$PUSH" 7)" "0 seen before open $(hist ".problems[\"$PUSH\"].ruledAt[:10]")"
fixed_at() { hist ".problems[\"$PUSH\"].fixedAt"; }
rulings "[$(ruling "$PUSH" fixed)]"; report; ONCE="$(fixed_at)"
sess m-3 -0.02; slash dev-pipeline:run; denied c1 "git push"; sweep
rulings "[$(ruling "$PUSH" fixed)]"; report; AGAIN="$(fixed_at)"
if [[ "$AGAIN" > "$ONCE" ]]; then ok "a problem that came back and is fixed again gets a new date"; else bad "the second fix has the date $AGAIN, the first $ONCE"; fi
report
is "a second report does not move the date of the fix" "$(fixed_at)" "$AGAIN"
echo 'not json' > "$C/second-shift/sweeps/history.json"; BEFORE="$(find "$C" -type f | wc -l)"; sweep
is "a broken history stops the sweep" "$RC $(find "$C" -type f | wc -l)" "1 $BEFORE"

dir scale; sess p-1; slash dev-pipeline:run; denied a1 "git push"
sweep; ID="$(cand '.candidates[0].problem')"; rulings "[$(ruling "$ID" expected)]"; report
sess p-10 10; slash dev-pipeline:run; denied a1 "git push"
sweep 14; is "twice the hits in twice the period is no growth" "$(cand '.forReport.problems[0].hits | length') $(cand '.candidates | length')" "2 0"
is "periods that overlap count each hit once" "$(hist ".problems[\"$ID\"] | \"\(.hits | length) \([.sweeps[] | \"\(.found)+\(.new)\"] | join(\" \"))\"")" "2 1+1 2+1"
sess p-11 11; slash dev-pipeline:run; denied a1 "git push"
sweep 14; is "more than that is growth" "$(cand '.candidates | length')" 1
rulings "[$(ruling "$ID" expected)]"; report
sess p-2; slash dev-pipeline:run; denied a1 "git push"
sweep; is "a shorter period does not lower the old number" "$(cand '.forReport.problems[0].hits | length') $(cand '.candidates | length')" "2 0"

dir later; sess l-1 10; slash dev-pipeline:run; denied a1 "git push"
sweep 14; ID="$(cand '.candidates[0].problem')"; rule_all; sweep
has "an open problem with no hit is counted" "$R/report.md" "Problems with no hit in this sweep: 1 open, 0 ticketed."
rulings "[$(ruling "$ID" expected)]"; report
is "the user can change a problem that has no hit in the sweep" "$(col "$ID" 3) $(col "$ID" 4) $(hist ".problems[\"$ID\"].status")" "seen before expected expected"
grown() { echo "$(cand '.forReport.problems[0].hits | length') hits, $(cand '.candidates | length') to rule"; }
sweep 14; is "the old hit is no growth after a ruling in a sweep without it" "$(grown)" "1 hits, 0 to rule"
sess l-2; slash dev-pipeline:run; denied a1 "git push"
sweep; is "as many hits as the last sweep that had one is no growth" "$(grown)" "1 hits, 0 to rule"
sess l-3 9; slash dev-pipeline:run; denied a1 "git push"
sweep 14; is "more hits than that sweep is growth" "$(grown)" "3 hits, 1 to rule"

dir known; sess k-1; slash dev-pipeline:run; denied a1 "git push"
for i in 2 3 4; do sess "k-$i" 10; slash dev-pipeline:run; denied a1 "git push"; done
sweep 14; ID="$(cand '.candidates[0].problem')"; rule_all; sweep; rulings "[$(ruling "$ID" noise)]"; report
sweep 14; is "hits that the history already holds are no growth" "$(grown)" "4 hits, 0 to rule"
sess k-5 10; slash dev-pipeline:run; denied a1 "git push"
sweep 14; is "a new hit on top of them is growth" "$(grown)" "5 hits, 1 to rule"

dir dates
base() { line "$(jq -n --arg v "$1" '{type: "user", isMeta: true, message: {role: "user", content: [{type: "text", text: "Base directory for this skill: /x/second-shift/\($v)/skills/y"}]}}')"; }
sees() { says "see /x/second-shift/$1/README.md"; }
on() { ago "$1" | cut -c1-10; }
shows() { cand ".candidates[] | select(.key == \"hook:PermissionRequest, $1\") | \"\(.firstDate) \(.lastDate) \(.versions)\""; }
row_of() { echo "$(col "$1" 12) $(col "$1" 13) $(col "$1" 14)"; }
sess d-1 10; slash dev-pipeline:run; denied a1 "git push"; denied a2 "npm test"
sess d-2 9; slash dev-pipeline:run; denied a1 "npm test"
sweep 14; PUSH="$(id_of 'hook:PermissionRequest, git push')"; NPM="$(id_of 'hook:PermissionRequest, npm test')"
is "a problem of sessions that name no version" "$(shows "npm test")" "$(on 10) $(on 9) unknown"
rulings "[$(ruling "$PUSH" expected),$(ruling "$NPM" open)]"; report
sess d-3 3; slash dev-pipeline:run; base dev-pipeline/20.1.0; sees review-toolkit/1.0.0; denied a1 "git push"; denied a2 "make all"
sess d-4 2; slash dev-pipeline:run; base dev-pipeline/9.7.0; base intake-toolkit/9.1.0; denied a1 "git push"
sess d-5 1; slash dev-pipeline:run; sees dev-pipeline/7.0.0; denied a1 "git push"; denied a2 "cargo build"
sess d-6; TS=""; slash dev-pipeline:run; denied a1 "yarn build"; sweep
is "a hit with no time gives no date" "$(shows "yarn build")" "unknown unknown unknown"
RAN="dev-pipeline 9.7.0, 20.1.0; intake-toolkit 9.1.0"
is "the first date is that of an earlier sweep, and only versions that ran count when one did" "$(shows "git push")" "$(on 10) $(on 1) $RAN"
is "versions that a session only names are marked" "$(shows "cargo build")" "$(on 1) $(on 1) mentioned: dev-pipeline 7.0.0"
rulings "$(jq -c --arg n "$NPM" '[(.candidates[].problem), $n] | map({problem: ., status: "open", basis: "measured", cause: "a cause"})' "$R/candidates.json")"; report
is "the report shows the same dates and versions" "$(row_of "$PUSH")" "$(on 10) $(on 1) $RAN"
is "a row with no hit in this sweep takes its dates from the history" "$(row_of "$NPM")" "$(on 10) $(on 9) unknown"
jq 'del(.candidates[] | .firstDate, .lastDate, .versions) | del(.forReport.problems[] | .versions, .hits[].time)' "$R/candidates.json" > "$T/old.json"; cp "$T/old.json" "$R/candidates.json"; report
is "a stored sweep without dates and versions still gives a report" "$RC $(row_of "$PUSH")" "0 $(on 10) unknown unknown"

dir learned; sess n-1; slash dev-pipeline:run; denied a1 "npm test"; denied a2 "pnpm test"; denied a3 "zent-tool x"; denied a4 "zent-lint x"
sweep; ID="$(id_of 'hook:PermissionRequest, pnpm test')"
rulings "$(jq -c --arg id "$ID" '[.candidates[] | {problem, status: (if .problem == $id then "fixed" else "noise" end), basis: "measured", cause: "a cause"}]' "$R/candidates.json")"; report
sess n-2 -0.01; slash dev-pipeline:run; denied b1 "pnpm test"
typed "https://github.com/npm/cli https://github.com/pnpm/pnpm https://github.com/zent-tool/zent-lint"
sweep
is "a problem stays the same when a later sweep learns a name in its command" "$(cand '[.forReport.problems[] | "\(.key[24:]) \(.mark)"] | sort | join(" | ")') / $(cand '[.candidates[].problem] | join(" ")')" \
  "[name] seen before | [name] seen before | npm test seen before | pnpm test back / $ID"
rule_all; hasnt "a name that a later sweep learns leaves the history" "$C/second-shift/sweeps/history.json" "zent-"

# --- what the history may hold -----------------------------------------------------------------------------------------
dir private; CWD=/Users/dev/code/acme-shop-worktrees/$K; sess h-1; slash dev-pipeline:run "$K"
denied a1 "gh gh""p_$X"; denied a2 "acme-shop deploy"; denied a3 "npm ./zz-dir/x"; denied a4 "gh /dev-pipeline:run"
denied a5 "gh gh""p_B$X"; denied a6 "npm ./zz-dir/y" # another secret and another path are no other problem
sweep
is "a key holds no secret, no name and no path, and a command stays" "$(cand '[.candidates[].key[24:]] | sort | join(" | ")')" "[name] | gh /dev-pipeline:run | gh [masked token] | npm [path]"
CAUSE="gh""p_$X of acme-shop and $K in /Users/dev/zz-dir/x.ts, C:\\zz-dir and lib/zz-dir: \`/dev-pipeline:run\` or a/dev-pipeline:run"
rulings "$(jq -c --arg c "$CAUSE" '[.candidates[] | {problem, status: "open", basis: "measured", cause: $c}]' "$R/candidates.json")"; report
is "a cause is masked in the same way" "$(hist '[.problems[].cause] | unique | join("|")')" "[masked token] of $(standin acme-shop) and $(standin "$K") in [path] [path] and [path] \`/dev-pipeline:run\` or [path]"
for n in "$X" acme-shop "$K" zz-dir; do hasnt "the history does not hold ${n:0:9}" "$C/second-shift/sweeps/history.json" "$n"; done
is "only the user can read the history" "$(find "$C/second-shift/sweeps/history.json" -perm 600 | wc -l | tr -d ' ')" 1
rm "$C/second-shift/sweeps/key.json"; CWD=/Users/dev/code/zz-other; sess h-0 0.1; slash dev-pipeline:run; typed "zz-other"; CWD=/Users/dev/code/acme-shop
sweep; is "a problem is known again when the key file is lost" "$(cand '.candidates | length')" 0

# --- the tracker -------------------------------------------------------------------------------------------------------
dir tracker; sess t-1; slash dev-pipeline:run; denied a1 "git push"; denied a2 "npm test"; denied a3 "make all"; denied a4 "cargo build"
issue 11 OPEN "" ""; issue 12 CLOSED COMPLETED "$(ago 0)"; issue 13 CLOSED NOT_PLANNED "$(ago 2)"
sweep; P=(); for k in "git push" "npm test" "make all" "cargo build"; do P+=("$(id_of "hook:PermissionRequest, $k")"); done
rulings "[$(ruling "${P[0]}" ticketed 11 "see ticket-3 and #$N"),$(ruling "${P[1]}" ticketed 12),$(ruling "${P[2]}" ticketed 13),$(ruling "${P[3]}" ticketed 14)]"; report
is "each issue has its state, also when it cannot be read" "$RC $(for p in "${P[@]}"; do echo "$(col "$p" 4) $(col "$p" 10)"; done | tr -d '#' | tr '\n' ',')" \
  "0 ticketed 11 open,fixed 12 closed,ticketed 13 closed as not planned,ticketed 14 state not read,"
is "a ticket stand-in has no state, so the report hides its number" "$(col "${P[0]}" 6)" "see [ticket] and [ticket]"
issue 11 CLOSED COMPLETED "$(ago 2)"; sweep
is "the closing date of the issue is the date of the fix" "$(cand '[.candidates[] | "\(.problem) \(.mark)"] | join(" | ")')" "${P[0]} back"
issue 15 CLOSED COMPLETED "$(ago 2)"; rulings "[$(ruling "${P[0]}" open),$(ruling "${P[3]}" fixed 15)]"; report
is "a problem that is ruled fixed takes the closing date of its issue, so a later hit is back" "$(col "${P[3]}" 3) $(col "${P[3]}" 4) $(hist ".problems[\"${P[3]}\"].fixedAt")" "back fixed $(jq -r .closedAt "$T/gh/15")"
linked() { echo "$(col "$1" 3) $(col "$1" 4) $(col "$1" 10 | tr -d '#')"; }
is "a problem that came back keeps its issue when the new ruling names none" "$(linked "${P[0]}")" "back open 11 closed"
sweep; rulings "[$(ruling "${P[3]}" noise)]"; report
is "a later sweep still shows the issue" "$(linked "${P[0]}") / $(linked "${P[3]}")" "seen before open 11 closed / back noise 15 closed"
rulings "[$(ruling "${P[0]}" fixed),$(ruling "${P[3]}" noise)]"; report
is "a fixed ruling that names no issue keeps the issue" "$(linked "${P[0]}")" "seen before fixed 11 closed"
sweep; is "the closing date of a kept issue is not the date of a new fix" "$(cand '.candidates | length')" 0
rulings "[$(ruling "${P[0]}" open | jq -c '.issue = null')]"; report
is "a ruling with a null issue removes the issue" "$(linked "${P[0]}")" "seen before open none"
corrected() { rulings "[$(ruling "${P[3]}" "$1" 15)]"; report; WAS="$(linked "${P[3]}")"; rulings "[$2]"; report; echo "$WAS / $(linked "${P[3]}")"; }
is "a ticketed ruling corrected to fixed with no issue drops the closing date" "$(corrected ticketed "$(ruling "${P[3]}" fixed)")" "back fixed 15 closed / seen before fixed 15 closed"
is "a fixed ruling corrected to another issue drops the closing date" "$(corrected fixed "$(ruling "${P[3]}" fixed 14)")" "back fixed 15 closed / seen before fixed 14 state not read"
ONCE="$(hist ".problems[\"${P[3]}\"].fixedAt")"; report
is "a second report with the same issue does not move the date of the fix" "$(hist ".problems[\"${P[3]}\"].fixedAt")" "$ONCE"
is "a fixed ruling corrected to a null issue drops the closing date" "$(corrected fixed "$(ruling "${P[3]}" fixed | jq -c '.issue = null')")" "back fixed 15 closed / seen before fixed none"
sweep; is "the next sweep asks for no ruling after the correction" "$(cand '.candidates | length')" 0
dir rotate; sess r-1; slash dev-pipeline:run; typed "see $TOK"; issue 21 CLOSED COMPLETED "$(ago 0)"; issue 22 CLOSED COMPLETED "$(ago 2)"; sweep; ID="$(cand '.candidates[0].problem')"
for i in 21 22; do
  rulings "[$(ruling "$ID" ticketed "$i")]"; report
  is "a closed issue ($i) does not take a secret from the list to rotate" "$(linked "$ID") $(rotated | wc -l | tr -d ' ')" "new ticketed $i closed 1"
done
sweep; is "nor in the next sweep" "$(cand '.candidates | length') $(linked "$ID") $(rotated | wc -l | tr -d ' ')" "0 seen before ticketed 22 closed 1"
rulings "[$(ruling "$ID" fixed 22)]"; report; is "a ruling does" "$(linked "$ID") $(rotated | wc -l | tr -d ' ')" "seen before fixed 22 closed 0"
wait "$HANGS"; read -r HUNG TOOK STATE < "$T/hung"
if [ "$HUNG" = 0 ] && [ "$TOOK" -lt 40 ] && [ "${STATE#?}" = "99 state not read" ]; then ok "a tracker that hangs does not stop the report"; else bad "a tracker that hangs: exit $HUNG after ${TOOK}s, '$STATE'"; fi

# --- patterns: a prepared run ------------------------------------------------------------------------------------------
is "only the user can start the patterns skill" "$(awk 'NR > 1 && /^---$/ { exit } /^disable-model-invocation:/ { print $2 }' "$HERE/../../patterns/SKILL.md")" true
crowd() { # crowd <prefix> <count> <first message> [end of the session name]: number 1 is the newest
  jq -nr --arg p "$1" --argjson n "$2" --arg t "$3" --arg name "${4:-}" --arg c "$CWD" 'range(1; $n + 1) | . as $i | "\($p)-\($i)" as $s
    | [$s, ({type: "user", sessionId: $s, timestamp: (now - 600 * $i | todate), cwd: $c, message: {role: "user", content: $t}} + (if $name == "" then {} else {customTitle: "\($i)-\($name)"} end) | tojson)] | join("\t")' \
    | while IFS=$'\t' read -r id json; do printf '%s\n' "$json" > "$C/projects/p/$id.jsonl"; done
}
RUN="<command-name>/dev-pipeline:run</command-name>"
no_run() { is "$1 is exit 2 and makes no folder" "$RC $(find "$C" -name patterns | wc -l | tr -d ' ')" "2 0"; }
dir p-none; patterns; no_run "a machine with no sweep"
dir p-one; talk o-1; CWD=/tmp/replay/tree; talk o-2; CWD=/Users/dev/code/acme-shop; sweep; patterns; no_run "a sweep with one real session"
dir p-count; crowd c 45 "$RUN"; sweep
is "a sweep makes no patterns folder" "$(find "$C" -name patterns | wc -l | tr -d ' ')" 0
for a in 1 101 0 2.5 all; do patterns "$a"; no_run "the number of sessions '$a'"; done
patterns 10 20; no_run "a second number"
shown() { grep -E '^(Sessions|Readers|Estimated)' "$T/out" | sed 's/^[^:]*: \([0-9]*\).*/\1/' | tr '\n' ' '; }
patterns; is "45 sessions need 3 readers" "$RC $(shown)$(grep -c '^Reader [1-3]: ' "$T/out")" "0 45 3 658000 3"
is "each reader has 15 of them" "$(wc -l "$R"/patterns/list-*.txt | awk '{ print $1 }' | tr '\n' ' ')" "15 15 15 45 "
is "the script names the files of a reader" "$(grep '^Reader 1:' "$T/out")" "Reader 1: reads $R/patterns/list-1.txt and writes $R/patterns/notes-1.json"
echo '[]' > "$R/patterns/notes-1.json"
patterns 10; is "10 sessions need one reader, and the earlier run is gone" "$RC $(shown)$(cd "$R/patterns" && find . -type f | sort | tr '\n' ' ')" "0 10 1 428000 ./list-1.txt ./run.json "

dir p-pick; crowd b 70 "Implement it." build-1-1; crowd r 5 "Review it." review-1-1; crowd l 3 "Review it." plain-1-1; crowd u 3 "You review a proposed code change made by another engineer, before it merges."; crowd o 60 "$RUN"
CWD=/tmp/replay/tree; crowd x 5 "$RUN"; CWD=/Users/dev/code/acme-shop
F="$C/projects/p/l-3.jsonl"; sed 's/-plain-1-1/-outsider-1-1/' "$F" > "$T/l-3" && mv "$T/l-3" "$F" # a blind review of the third kind
F="$C/projects/p/b-70.jsonl"; SID=b-70; TS="$(ago 0)"; says "Pushed." # began first, and ended last
sweep; patterns
lists_hold() { cat "$R"/patterns/list-*.txt | sed 's|.*/\(.*\)\.json$|\1|' | grep "^$1-" | sort -t- -k2n | tr '\n' ' '; }
many() { local i; for i in $(seq "$2"); do printf '%s-%s ' "$1" "$i"; done; }
is "of 141 real sessions 100 are picked, in 5 lists of 20" "$(shown)$(wc -l "$R"/patterns/list-*.txt | awk '{ print $1 }' | tr '\n' ' ')" "100 5 888000 20 20 20 20 20 100 "
is "a kind with few sessions is picked whole, blind reviews with no name too" "$(lists_hold r)$(lists_hold l)$(lists_hold u)" "$(many r 5)$(many l 3)$(many u 3)"
is "the free places go to the other kinds in turn, the last activity first" "$(lists_hold b)/ $(lists_hold o)" "$(many b 44)b-70 / $(many o 44)"
is "no benchmark session is in a list" "$(lists_hold x)" ""
is "each list has a mix of the kinds" "$(for l in "$R"/patterns/list-*.txt; do sed 's|.*/\([a-z]\)-.*|\1|; s/u/l/' "$l" | sort -u | tr -d '\n'; echo; done | sort -u)" blor
has "the command says how many of each kind are read" "$T/out" "45 of 70 builds, 5 of 5 reviews, 6 of 6 blind reviews, 44 of 60 sessions that a person started"

# --- patterns: what the agents write ---------------------------------------------------------------------------------------
jq -n --arg b "$(printf 'x%.0s' $(seq 497))ENDmore" '[{number: 31, state: "OPEN", title: "The cart", body: "a\nb"}, {number: 32, state: "CLOSED", title: "Long", body: $b}]' > "$T/gh/list"
issue 31 OPEN "" ""; issue 33 OPEN "" ""
dir p-flow; for i in 1 2 3 4; do talk "f-$i" "1.$i"; done; sess f-1; denied a1 "git push"
sweep; PUSH="$(id_of 'hook:PermissionRequest, git push')"; patterns
outputs() { local f; for f in patterns/notes.json patterns/to-check.json patterns/settled.json patterns.md ../history.json; do [ -e "$R/$f" ] && printf '%s ' "$f"; done; }
stops() { is "exit 4 for $1" "$RC $(grep -cE -- "$2" "$T/err") $(outputs)" "4 1 ${3:-}"; } # stops <label> <what the message names> [files that stay]
check notes; stops "missing notes" 'notes-1.json: '
no_notes() { notes_of '{}'; jq -c "$2" "$R/patterns/notes-1.json" > "$T/n"; cp "$T/n" "$R/patterns/notes-1.json"; check notes; stops "$1" "$3"; }
echo 'not json' > "$R/patterns/notes-1.json"; check notes; stops "notes that do not parse" 'notes-1.json: '
no_notes "notes that are no list" '{}' 'notes-1.json: '
no_notes "a session with no object" '.[:2] + .[3:]' 'f-3.json'
no_notes "a session of no list" '. + [{file: "f-9.json", notes: []}]' 'f-9.json'
no_notes "a session with two objects" '. + .[:1]' 'f-1.json'
no_notes "a session with no notes field" 'del(.[0].notes)' 'f-1.json'
no_notes "a note with an empty text" '.[0].notes = [{what: " ", quote: "The cart broke again"}]' 'f-1.json'
no_notes "a note with no quote" '.[0].notes = [{what: "it broke"}]' 'f-1.json'
notes_of '{}'; check notes; PASSED="$RC $(outputs)"; echo '[' > "$R/patterns/notes-1.json"; check notes; stops "notes that passed once ($PASSED)" 'notes-1.json: '
for s in patterns verdicts; do check "$s"; is "the stage $s before the stage before it passed is exit 2" "$RC" 2; done
for a in "notes $T" "notes $C/none" "all $R"; do patterns check "${a% *}" "${a#* }"; is "check ${a%% *} of a wrong folder or stage is exit 2" "$RC" 2; done
notes_of '{"f-1": ["the CART"], "f-2": ["The  cart, broke - again"], "f-3": ["again\\nand the plan", "again\nand the plan", "cart broke a", "cart broke", "cart is broken again", "CART BROKE AGAIN"]}'; check notes
is "a quote counts with other spaces and marks, and not with another word, another case or fewer than 10 letters" "$RC $(jq -c '[.dropped, (.notes[] | .file + ": " + .quote)]' "$R/patterns/notes.json")" \
  '0 [4,"f-2.json: The  cart, broke - again","f-3.json: again\\nand the plan","f-3.json: again\nand the plan","f-3.json: cart broke a"]'
is "the grouper gets the problems of a sweep that has no report" "$(jq -r --arg p "$PUSH" '.[] | select(.id == $p) | "\(.detector), \(.key), \(.status)"' "$R/patterns/known.json")" "permission denial, hook:PermissionRequest, git push, no ruling yet"

GOOD="$(pt "Cart breaks" - "f-1=$Q" "f-2=$Q")"; KEEPS="patterns/notes.json "
check patterns; stops "a missing patterns.json" 'patterns.json: ' "$KEEPS"
echo '[' > "$R/patterns/patterns.json"; check patterns; stops "a patterns.json that does not parse" 'patterns.json: ' "$KEEPS"
no_group() { grouped "${@:3}"; stops "$1" "$2" "$KEEPS"; }
no_group "a cited file of no list" 'Cart breaks.*f-9.json' "$(pt "Cart breaks" - "f-1=$Q" "f-9=$Q")"
no_group "two patterns with one name" 'Cart breaks' "$GOOD" "$(pt "Cart breaks" "$PUSH" "f-3=$Q")"
no_group "two patterns with one known id" 'Other' "$(pt "Cart breaks" "$PUSH" "f-3=$Q")" "$(pt Other "$PUSH" "f-3=$Q")"
no_group "an unknown id" 'Cart breaks.*p-00000000' "$(pt "Cart breaks" p-00000000 "f-1=$Q")"
no_group "a basis outside the list" 'Cart breaks' "$(jq -c '.basis = "sure"' <<<"$GOOD")"
for f in what cause fix sessions; do no_group "a pattern with no $f" 'Cart breaks' "$(jq -c "del(.$f)" <<<"$GOOD")"; done
no_group "a pattern with no name" 'entry 1' "$(jq -c '.name = ""' <<<"$GOOD")"

grouped "$GOOD" "$(pt "One session" - "f-1=$Q" "f-1=went missing")" "$(pt "False quote" - "f-1=$Q" "f-2=cart is broken again")" "$(pt Refuted - "f-1=$Q" "f-3=$Q")" "$(pt "Already fixed" - "f-2=$Q" "f-3=$Q")" \
  "$(pt "By design" - "f-2=$Q" "f-3=$Q")" "$(pt "No proof" - "f-2=$Q" "f-3=$Q")" "$(pt "No file" - "f-2=$Q" "f-3=$Q")" "$(pt "No line" - "f-2=$Q" "f-3=$Q")" "$(pt "Old version" - "f-2=$Q" "f-3=$Q")" "$(pt Partly - "f-2=$Q" "f-3=$Q")" "$(pt "A denial" "$PUSH" "f-1=$Q")"
is "a pattern with two sessions needs a verdict" "$RC $(to_check '[.patterns[] | "\(.name) \(.mark)"] | join(", ")')" "0 Cart breaks new, Refuted new, Already fixed new, By design new, No proof new, No file new, No line new, Old version new, Partly new"
is "the checker gets the highest version of each installed plugin" "$(to_check '[.plugins[] | "\(.plugin) \(.version)"] | join(", ")') / $(to_check '.missing | join(" ")') / $(to_check '.plugins[0].folder')" \
  "dev-pipeline 19.11.0, review-toolkit 20.1.0, intake-toolkit 20.1.0, audit-toolkit 20.1.0, second-shift 20.1.0 / design-toolkit / $(cd "$CACHE" && pwd -P)/dev-pipeline/19.11.0"
is "the list of issues has one line for each, with the first 500 characters of its body" "$(tr -d '#' < "$(to_check .issues)")" "31 OPEN The cart | a b
32 CLOSED Long | $(printf 'x%.0s' $(seq 497))END"
V=(); for n in "Cart breaks:yes:open::31" "Refuted:no:open" "Already fixed:yes:fixed:dev-pipeline/skills/run/run.sh:3" "By design:yes:expected:dev-pipeline/skills/run/run.sh:1" "No proof:yes:expected" "No file:yes:fixed:dev-pipeline/skills/run/none.sh:1" \
  "No line:yes:fixed:dev-pipeline/skills/run/run.sh:4" "Old version:yes:fixed:dev-pipeline/../19.7.0/skills/run/run.sh:1" "Partly:partly:open"; do
  IFS=: read -r name holds status proof line <<<"$n"; [ -z "$proof" ] && V+=("$(vd "$(pid "$name")" "$holds" "$status" "" "${line:-null}")") || V+=("$(vd "$(pid "$name")" "$holds" "$status" "$proof:$line")")
done
CART="$(pid "Cart breaks")"; KEEPS="patterns/notes.json patterns/to-check.json "
check verdicts; stops "a missing verdicts.json" 'verdicts.json: ' "$KEEPS"
no_verdict() { judged "${@:3}"; stops "$1" "$2" "$KEEPS"; }
no_verdict "a new pattern with no verdict" "$CART" "${V[@]:1}"
no_verdict "a verdict for no pattern" "p-00000000" "${V[@]}" "$(vd p-00000000 yes open)"
no_verdict "two verdicts for one pattern" "$CART" "${V[@]}" "${V[0]}"
for f in '.holds = "maybe"' '.basis = "sure"' '.status = "ticketed"' '.why = ""' 'del(.cause)' '.issue = "31"'; do no_verdict "a verdict with $f" "$CART" "$(jq -c "$f" <<<"${V[0]}")" "${V[@]:1}"; done

judged "${V[@]}"
is "the last stage writes the report" "$RC $(cat "$T/out")" "0 Report: $R/patterns.md"
names_in() { part "$1" | grep '^| p-' | cut -d'|' -f3 | sed 's/^ //; s/ $//' | sort | paste -sd, -; }
is "the open patterns, also each one whose proof does not stand" "$(names_in "Open patterns")" "Cart breaks,No file,No line,No proof,Old version,Partly"
is "a table of their own for the fixed and the expected ones" "$(names_in "Fixed, or as designed")" "Already fixed,By design"
for n in "No proof" "No file" "No line" "Old version"; do is "the report says that the proof of '$n' was not found" "$(pcol "$(pid "$n")" 11 | grep -c 'not found')" 1; done
is "a proof that stands is shown" "$(pcol "$(pid "Already fixed")" 11)" "dev-pipeline/skills/run/run.sh:3"
is "the row of a pattern has the values of the last agent" "$(for i in 3 4 5 6 9 10 12; do pcol "$CART" "$i"; done | tr -d '#' | paste -sd, -)" "new,open,yes,the cause,$Q,f-1; f-2,31 open"
is "a pattern that holds partly says why, and one with no issue says so" "$(pcol "$(pid Partly)" 5), $(pcol "$(pid Partly)" 12)" "partly: a reason, none found"
rest() { part "Not in the tables" | grep -F -- "$1" | sed 's/^[^:]*: //'; }
is "the refuted pattern is named" "$(rest Refuted)" "Refuted."
is "a pattern with two quotes of one session, and one with a false quote, are named" "$(rest "too few")" "One session; False quote."
is "the detector's own problem is named, and is not in the history" "$(rest "by a detector") $(hist ".problems | has(\"$PUSH\")")" "A denial ($PUSH). false"
has "the report counts the quotes that were dropped" "$R/patterns.md" "4 notes of the readers, 1 citations of patterns."
has "the report names the plugin that is missing" "$R/patterns.md" "Not installed: design-toolkit."
is "the history has the patterns that hold, and not the refuted one" "$(hist '[.problems[] | "\(.detector) \(.key) \(.status)"] | sort | join(", ")')" \
  "pattern Already fixed fixed, pattern By design expected, pattern Cart breaks open, pattern No file open, pattern No line open, pattern No proof open, pattern Old version open, pattern Partly open"
is "a hit is a session with the time when it began" "$(hist ".problems[\"$CART\"].hits | tojson")" "$(jq -n --arg a "$(d f-1 .from)" --arg b "$(d f-2 .from)" '{"f-1": $a, "f-2": $b}' | jq -c .)"

# --- patterns: from one run to the next ---------------------------------------------------------------------------------------
FIXED="$(pid "Already fixed")"; PARTLY="$(pid Partly)"
rulings "$(jq -c --argjson p "$(ruling "$PARTLY" ticketed 33)" '[.candidates[] | {problem, status: "open", basis: "inferred", cause: "a cause"}] + [$p]' "$R/candidates.json")"; report
is "the user rules on a pattern in the sweep" "$RC $(for i in 2 3 4 8 10; do col "$PARTLY" "$i"; done | tr -d '#' | paste -sd, -)" "0 pattern: Partly,seen before,ticketed,2,33 open"
is "the report of a sweep counts patterns apart from problems with no hit" "$(grep -E '^(Problems with no hit|Patterns in)' "$R/report.md" | paste -sd' ' -)" "Problems with no hit in this sweep: 0 open, 0 ticketed. Patterns in the history: 5 open, 1 ticketed."
WAS="$(cksum < "$C/second-shift/sweeps/history.json")"
for s in verdicts notes; do
  check "$s"; is "a second check ($s) changes no mark and no count, and shows the user's status" "$RC $(cksum < "$C/second-shift/sweeps/history.json") $(pcol "$CART" 3) $(pcol "$PARTLY" 4)" "0 $WAS new ticketed"
done
prepared; grouped "$(pt "Another name" "$CART" "f-4=$Q")" "$(pt "Already fixed" - "f-1=$Q")" "$(pt Partly - "f-1=$Q")" "$(pt "No file" - "f-9=x")"; stops "a file of no list in a later run" 'f-9.json' "patterns/notes.json patterns.md ../history.json " # the report of the run before
grouped "$(pt "Another name" "$CART" "f-4=$Q")" "$(pt "Already fixed" - "f-1=$Q")" "$(pt Partly - "f-1=$Q")" "$(pt "No file" - "f-1=x")"
is "a known open pattern needs a verdict with one session, and one that the user ticketed or that stays fixed needs none" "$(to_check '[.patterns[] | "\(.id) \(.mark)"] | join(", ")')" "$CART seen before"
check patterns; is "a second check of the patterns gives the same marks" "$(to_check '[.patterns[] | "\(.id) \(.mark)"] | join(", ")')" "$CART seen before"
is "a known pattern with no valid quote is dropped" "$(to_check '.forReport.few | join(",")')" "No file"
judged; is "exit 4 for an open pattern with no verdict, and the history stays" "$RC $(grep -c "$CART" "$T/err") $(cksum < "$C/second-shift/sweeps/history.json")" "4 1 $WAS"
judged "$(vd "$CART" yes open)"
is "a known pattern keeps its first name and its issue, and gets the new session" "$RC $(hist ".problems[\"$CART\"] | \"\(.key) \(.issue) \(.hits | keys | join(\" \"))\"") $(pcol "$CART" 12 | tr -d '#')" "0 Cart breaks 31 f-1 f-2 f-4 31 open"
is "a known pattern that needs no verdict is counted" "$(rest "last ruling")" "0 open, 0 expected, 0 noise, 1 ticketed, 1 fixed."
is "it keeps its status and gets the new session" "$(hist "[.problems[\"$PARTLY\", \"$FIXED\"] | \"\(.status) \(.hits | length)\"] | join(\", \")")" "ticketed 3, fixed 3"

OLD="$R"; talk f-5 -0.01; sweep; prepared; HISTORY="$C/second-shift/sweeps/history.json"
GROUPS_NOW=("$(pt "Cart breaks" - "f-1=$Q")" "$(pt "Brand new" - "f-1=$Q" "f-2=$Q")" "$(pt "Already fixed" - "f-5=$Q")")
grouped "${GROUPS_NOW[@]}"
is "a session that began after the fix makes a pattern back" "$(to_check '[.patterns[].mark] | join(", ")')" "seen before, new, back"
WAS="$(cksum < "$HISTORY")"; OTHERS=("$(vd "$CART" yes open)" "$(vd "$(pid "Brand new")" yes open)")
judged "${OTHERS[@]}"; is "exit 4 for a pattern that is back with no verdict" "$RC $(grep -c "$FIXED" "$T/err") $(cksum < "$HISTORY")" "4 1 $WAS"
ENTRY="$(hist ".problems[\"$FIXED\"] | tojson")"; judged "${OTHERS[@]}" "$(vd "$FIXED" no open)"
is "a known pattern that is refuted keeps its entry" "$(rest Refuted) $(hist ".problems[\"$FIXED\"] | tojson")" "Already fixed. $ENTRY"
prepared; grouped "${GROUPS_NOW[@]}"; judged "${OTHERS[@]}" "$(vd "$FIXED" yes open)"
is "the patterns that are back stand first" "$(part "Open patterns" | grep '^| p-' | cut -d'|' -f5 | paste -sd, -)" " back , seen before , seen before "
is "a pattern that is open again has no date of a fix" "$(hist ".problems[\"$FIXED\"] | \"\(.status) \(.fixedAt)\"")" "open null"
check verdicts "$OLD"; is "a check also takes a sweep that is not the newest" "$RC $(cat "$T/out")" "0 Report: $OLD/patterns.md"
WAS="$(cksum < "$HISTORY")"; prepared; rm "$T/gh/list"; grouped
is "with no pattern to check the report is written at once, also when the issues cannot be read" "$RC $(cat "$T/out") $(grep -c 'could not be read' "$R/patterns.md") $(cksum < "$HISTORY")" "0 Report: $R/patterns.md 1 $WAS"
prepared; grouped "$(pt "Not searched" - "f-1=$Q" "f-2=$Q")"; judged "$(vd "$(pid "Not searched")" yes open)"
is "no issue is called missing when the issues were not read" "$(pcol "$(pid "Not searched")" 12)" "not searched"
FLAT="$T/checkout/plugins"; for p in dev-pipeline audit-toolkit; do mkdir -p "$FLAT/$p/.claude-plugin"; echo '{"version": "21.0.0"}' > "$FLAT/$p/.claude-plugin/plugin.json"; done
mkdir -p "$FLAT/audit-toolkit/skills/sweep/tools"; cp "$SWEEP" "$FLAT/audit-toolkit/skills/sweep/tools/"
prepared; PATTERNS="$FLAT/audit-toolkit/skills/sweep/tools/sweep.mjs" grouped "$(pt "In a checkout" - "f-1=$Q" "f-2=$Q")"
is "outside a plugin cache the checker gets the plugins beside this one" "$(to_check '[.plugins[] | "\(.plugin) \(.version) \(.folder)"] | join(", ")') / $(to_check '.missing | join(" ")')" \
  "dev-pipeline 21.0.0 $(cd "$FLAT" && pwd -P)/dev-pipeline, audit-toolkit 21.0.0 $(cd "$FLAT" && pwd -P)/audit-toolkit / review-toolkit intake-toolkit design-toolkit second-shift"

# --- patterns: the date of a fix ----------------------------------------------------------------------------------------------
dir p-dates; talk d-1; talk d-2; issue 41 CLOSED COMPLETED "$(ago -1)"; issue 42 OPEN "" ""; issue 43 CLOSED COMPLETED "$(ago 5)"; PROOF=dev-pipeline/skills/run/run.sh:1
sweep; prepared; grouped "$(pt Late - "d-1=$Q" "d-2=$Q")" "$(pt Ticketed - "d-1=$Q" "d-2=$Q")" "$(pt Early - "d-1=$Q" "d-2=$Q")"
LATE="$(pid Late)"; TICKETED="$(pid Ticketed)"; EARLY="$(pid Early)"
judged "$(vd "$LATE" yes fixed "$PROOF" 41)" "$(vd "$TICKETED" yes open)" "$(vd "$EARLY" yes fixed "$PROOF" 43)"
rulings "[$(ruling "$TICKETED" ticketed 42)]"; report
issue 42 CLOSED COMPLETED "$(ago 0)"; talk d-3 -0.5; sweep; prepared
marks() { to_check '[.patterns[] | "\(.name) \(.mark)"] | join(", ")'; }
grouped "$(pt Late - "d-3=$Q")" "$(pt Ticketed - "d-1=$Q")" "$(pt Early - "d-1=$Q")"
is "the later of the two dates is the fix, and an old session does not make a pattern back" "$(rest "last ruling")" "0 open, 0 expected, 0 noise, 0 ticketed, 3 fixed."
is "a ticketed pattern is fixed on the day when its issue was closed" "$(hist ".problems[\"$TICKETED\"] | \"\(.status) \(.fixedAt)\"")" "fixed $(jq -r .closedAt "$T/gh/42")"
prepared; grouped "$(pt Ticketed - "d-3=$Q")" "$(pt Early - "d-3=$Q")"; is "a session after it makes it back" "$(marks)" "Ticketed back, Early back"
talk d-4 -2; sweep; prepared; grouped "$(pt Late - "d-4=$Q")"; is "and so does a session after the closing date" "$(marks)" "Late back"
issue 44 CLOSED COMPLETED "$(ago 2)"; rulings "[$(ruling "$TICKETED" ticketed 44),$(ruling "$EARLY" fixed)]"; report
is "the report of a sweep uses the same dates for a pattern" "$(col "$TICKETED" 3) $(col "$TICKETED" 4), $(col "$EARLY" 3) $(col "$EARLY" 4)" "back fixed, seen before fixed"
rulings "[$(ruling "$EARLY" open)]"; report; rulings "[$(ruling "$EARLY" fixed 43)]"; report
is "a pattern that the user rules fixed takes the closing date of the issue in the ruling, so a later session is back" "$(col "$EARLY" 3) $(col "$EARLY" 4) $(hist ".problems[\"$EARLY\"].fixedAt")" "back fixed $(jq -r .closedAt "$T/gh/43")"
prepared; grouped "$(pt Early - "d-1=$Q")"; is "and the next run asks for a verdict on it" "$(marks)" "Early back"
prepared; grouped "$(pt Noisy - "d-1=$Q" "d-2=$Q")"; NOISY="$(pid Noisy)"; judged "$(vd "$NOISY" yes open)"; rulings "[$(ruling "$NOISY" noise)]"; report; check verdicts
is "a pattern that the user ruled noise leaves the table and is named" "$(rest "as noise") $(pcol "$NOISY" 1)" "Noisy. "

# --- patterns: what an agent may leave in the files ------------------------------------------------------------------------------
dir p-private; talk v-1; typed "the acme shop is closed"; denied a1 "git push"; talk v-2; sweep; prepared
LEAK="gh""p_$X of acme-shop in lib/zz-dir after /dev-pipeline:run"
grouped "$(pt "$LEAK" - "v-1=the acme-shop is closed" "v-2=$Q" | jq -c --arg l "$LEAK" '.what = "What: " + $l | .fix = "Fix: " + $l')" "$(pt "few: $LEAK" - "v-1=$Q")" \
  "$(pt "no: $LEAK" - "v-1=$Q" "v-2=$Q")" "$(pt "same: $LEAK" "$(id_of 'hook:PermissionRequest, git push')" "v-1=$Q")"
LEAKED="$(to_check '.patterns[0].id')"
judged "$(vd "$LEAKED" partly open "" null "Caused by $LEAK" | jq -c --arg l "$LEAK" '.why = "Why: " + $l')" "$(vd "$(to_check '.patterns[1].id')" no open)"
SHOWN="[masked token] of $(standin acme-shop) in lib/zz-dir after /dev-pipeline:run"
is "each text of an agent in the table is masked" "$(for i in 1 2 5 6 8 9; do pcol "$LEAKED" "$i"; done)" "$SHOWN
What: $SHOWN
partly: Why: $SHOWN
Caused by $SHOWN
Fix: $SHOWN
the $(standin acme-shop) is closed"
is "and each name below the tables" "$(rest Refuted) $(rest "too few") $(rest "by a detector")" "no: $SHOWN. few: $SHOWN. same: $SHOWN ($(id_of 'hook:PermissionRequest, git push'))."
MASKED="[masked token] of $(standin acme-shop) in [path] after /dev-pipeline:run"
is "the name and the cause are masked in the history" "$(hist '.problems[] | "\(.key) / \(.cause)"')" "$MASKED / Caused by $MASKED"
is "a masked pattern is known again by its name" "$(prepared; grouped "$(pt "$LEAK" - "v-1=$Q")"; to_check '[.patterns[].mark] | join(",")')" "seen before"
for n in "$X" acme-shop zz-dir; do hasnt "the history does not hold ${n:0:9} of an agent" "$C/second-shift/sweeps/history.json" "$n"; done
for n in "$X" acme-shop; do hasnt "the report does not hold ${n:0:9} of an agent" "$R/patterns.md" "$n"; done
is "a stand-in that the masking needs is in the key file" "$(prepared; grouped "$(pt "See #$N" - "v-1=$Q" "v-2=$Q")"; judged "$(vd "$(pid "See #$N")" yes open)"; standin "#$N" | grep -c ticket-)" 1

wait "$LIST_HANGS"; read -r HUNG TOOK STATE < "$T/list-hung"
if [ "$HUNG" = 0 ] && [ "$TOOK" -lt 85 ] && [ "$STATE" = null ]; then ok "a list of issues that hangs does not stop the run"; else bad "a list of issues that hangs: exit $HUNG after ${TOOK}s, '$STATE'"; fi

# --- coverage -----------------------------------------------------------------------------------------------------------
dir coverage
sess s-c1; slash dev-pipeline:run; printf '{"type":"user","mess\n' >> "$F"; says "After the break."
agent x1; says "sub"
sess s-c2; typed "hello"
sess s-c3; mkdir "$F"
sweep
is "the lines around a broken line are read" "$(d s-c1 '"\(.brokenLines) \(.finalText)"')" "1 After the break."
has "the report counts the broken line" "$R/report.md" "Broken lines skipped: 1, in 1 session."
has "the report counts the scanned transcripts" "$R/report.md" "Transcripts scanned: 3, of 3 sessions in the period."
has "the report counts the matched sessions" "$R/report.md" "Sessions matched: 1 (1 real, 0 benchmark)."
has "the report counts and names what it could not read" "$R/report.md" "Transcripts that could not be read: 1 (s-c3)."

dir nomatch; sess s-n; typed "hello"; sweep
is "a sweep with no match exits 0" "$RC" 0
has "its report says that none matched" "$R/report.md" "No session in this period ran a second-shift skill."
has "its report does not read as clean" "$R/report.md" "this is not a clean result"
has "the command says it too" "$T/out" "No session in this period ran a second-shift skill."

# --- where the sweep writes ----------------------------------------------------------------------------------------------
dir writes; sess s-w; slash dev-pipeline:run; echo '{}' > "$C/settings.json"
snapshot() { find "$C" "$HOME" -type f ! -path "$C/second-shift/sweeps/*" -exec cksum {} \; | sort; }
snapshot > "$T/snap"; sweep
if snapshot | cmp -s - "$T/snap"; then ok "nothing changes outside second-shift/sweeps"; else bad "the sweep changed a file outside second-shift/sweeps"; fi
is "the digest stays beside the report" "$(cd "$R" && find . -type f | sort | tr '\n' ' ')" "./candidates.json ./digests/s-w.json ./report.md "
is "the command prints the report and the digest" "$(cat "$T/out")" "Report: $R/report.md
Sessions matched: 1. Digests to read first:
$R/digests/s-w.json"

# --- the period ------------------------------------------------------------------------------------------------------------
dir period; sess s-6 6; slash dev-pipeline:run; sess s-8 8; slash dev-pipeline:run
found() { (cd "$R/digests" && find . -name '*.json' | sort | tr '\n' ' '); }
sweep;    is "7 days with no argument" "$(found)" "./s-6.json "
sweep 10; is "another number of days" "$(found)" "./s-6.json ./s-8.json "
dir usage; sess s-u; slash dev-pipeline:run
for a in 0 -3 2.5 week "7 days"; do
  sweep "$a"; is "'$a' is a usage error with no output" "$RC $(grep -c usage "$T/err") $(find "$C/second-shift" 2>/dev/null | wc -l | tr -d ' ')" "2 1 0"
done
C="$T/none"; mkdir -p "$C"; sweep
is "no transcript directory stops the sweep" "$RC $(find "$C" -type f | wc -l | tr -d ' ')" "3 0"
has "the message names the directory" "$T/err" "$C/projects"

# --- benchmark sessions ------------------------------------------------------------------------------------------------------
dir bench
while read -r id cwd; do CWD="$cwd"; sess "$id"; slash dev-pipeline:run; done <<'EOF'
r-lane /private/var/folders/x/T/second-shift-42-scratch.Ab1
r-jira /tmp/second-shift-SHOP-7-plain-Ab1/plain-1-1/tree
r-lower /tmp/second-shift-shop-7-plain-Ab1/plain-1-1/tree
r-plain /private/tmp/plain-review-0a1b2c3d/tree
r-pass1 /private/tmp/plain-review-0a1b2c3d-pass-1/tree
r-outsider /private/tmp/plain-review-0a1b2c3d-outsider/tree
r-home /Users/dev/code/acme-shop
x-temp /private/var/folders/x/T/replay-9/tree
x-like /tmp/second-shift-replay-1/tree
x-replay /private/var/folders/x/T/replay-9/runs/shop-lead-1/tmp/plain-review-0a1b2c3d/tree
x-replay-home /Users/dev/replay-9/runs/shop-lead-1/tmp/plain-review-0a1b2c3d-pass-1/tree
x-replay-run /Users/dev/replay-9/runs/shop-lane-1
x-replay-checkout /Users/dev/replay-9/runs/shop-lane-1/checkout
x-replay-blind /Users/dev/replay-9/runs/shop-lane-1/blind/pass1-1/tree
x-replay-blind-out /Users/dev/replay-9/runs/shop-blind-1/blind-out/tree
r-runs /Users/dev/code/runs/acme-shop
EOF
CWD=/Users/dev/code/acme-shop; sess x-name; named "bench-plain-shop-7"; slash dev-pipeline:run
sweep
for f in "$R"/digests/*.json; do
  id="$(basename "$f" .json)"; case "$id" in r-*) want=real ;; *) want=benchmark ;; esac
  is "$id counts as $want" "$(d "$id" .class)" "$want"
done
has "the report counts the two apart" "$R/report.md" "Sessions matched: 17 (8 real, 9 benchmark)."

# --- the list to read first ---------------------------------------------------------------------------------------------------
dir first
for i in 01 02 03 04 05 06 07 08 09 10 11; do sess "f-$i"; slash dev-pipeline:run; done
sess f-07; for i in 1 2; do bash_call "h$i" "git push"; result "h$i" no true "$HOOK_NO"; bash_call "e$i" "x"; result "e$i" bad true; typed "[Request interrupted by user]"; done
sess f-03; bash_call h1 "git push"; result h1 no true "$HOOK_NO"
sess f-05; bash_call e1 "x"; result e1 bad true
sess f-09; typed "[Request interrupted by user]"
sweep; PRINTED="$(sed -n 's|.*/digests/\(.*\)\.json$|\1|p' "$T/out")"; rule_all
listed() { sed -n '/^## Read first/,/^## Problems/p' "$R/report.md" | grep '^| [flob]-' | cut -d'|' -f2 | tr -d ' '; }
FIRST="$(listed)"
is "10 of 11 sessions are listed" "$(printf '%s\n' "$FIRST" | wc -l | tr -d ' ')" 10
is "hits, then errors, then interrupts decide the order" "$(printf '%s\n' "$FIRST" | head -n 4 | tr '\n' ' ')" "f-07 f-03 f-05 f-09 "

# lists <sessions of run.sh> <other real sessions> <benchmark sessions> -> the number listed in each table
lists() {
  dir "lists-$1-$2"
  for i in $(seq "$1"); do sess "l-$i"; named "$i-build-1-1"; typed "Implement it."; done
  for i in $(seq "$2"); do sess "o-$i"; slash dev-pipeline:run; done
  CWD=/tmp/replay/tree; for i in $(seq "$3"); do sess "b-$i"; slash dev-pipeline:run; bash_call e1 x; result e1 bad true; done; CWD=/Users/dev/code/acme-shop
  sweep
  sed -n '/^## Read first/,/^## Problems/p' "$R/report.md" | awk '/^### / { sub("### ", ""); t = $0; k[++n] = t } /^\| [lob]-/ { c[t]++ } END { for (i = 1; i <= n; i++) printf "%s %d; ", k[i], c[k[i]] }'
}
is "the sessions of run.sh and the other real ones have 5 places each" "$(lists 6 9 1)" "Started by run.sh 5; Other real sessions 5; "
is "a free place goes to the other real sessions" "$(lists 2 9 1)" "Started by run.sh 2; Other real sessions 8; "
is "a free place goes to the sessions of run.sh" "$(lists 9 1 1)" "Started by run.sh 9; Other real sessions 1; "
is "a benchmark session is listed when a place is still free" "$(lists 2 3 1)" "Started by run.sh 2; Other real sessions 3; Benchmark sessions 1; "
is "the command prints the digests of the report in the same order" "$PRINTED" "$FIRST"

if [ "$FAILS" -gt 0 ]; then echo "sweep selftest: $FAILS FAILURE(S)"; exit 1; fi
if [ -n "$SKIPPED" ]; then echo "SKIP: $SKIPPED"; exit 77; fi
echo "sweep selftest: all green"
