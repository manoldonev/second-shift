#!/usr/bin/env bash
# sweep-selftest.sh — drives sweep.mjs over fixture Claude directories. Every value that looks like a secret is
# built at run time, so no file of the repo holds one, and every name is made up.
#
# The two refusal shapes of `denied` below are the ones Claude Code 2.1.292 and later wrote on a tool_result line: a
# hook's denial carries {"decision":"reject","source":"hook","reasonType":"hook","reasonCode":"hook:PermissionRequest"}
# and "toolDenialKind":"permission-rule"; an older line carries the kind alone.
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

echo "sweep selftest:"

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
if [ -e "$R/digests/s-sweep.json" ] || [ -e "$R/digests/s-other.json" ]; then bad "a session with only the sweep, or with no second-shift skill, has a digest"; else ok "a session with only the sweep, or with no second-shift skill, has no digest"; fi
has "the report counts the sweep's own session apart" "$R/report.md" "Sessions matched: 4 (4 real, 0 benchmark). Left out, because they ran only the sweep: 1."
is "a subagent's pointer names the agent" "$(d s-slash '.toolErrors[1].at')" "s-slash agent a77 line 2"
is "no pointer is a file path" "$(d s-slash '[.. | .at? // empty | select(test("^s-slash( agent a77)? line [0-9]+$") | not)] | length')" 0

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
sweep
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
has "a command shape is masked in the report" "$R/report.md" "| hook:PermissionRequest | $REPO | 1 | 0 | s-hub line 11 |"
is "a pointer into a subagent" "$(d s-hub '.toolErrors[0].at')" "s-hub agent b12 line 2"
cp "$R/digests/s-hub.json" "$T/before.json"; cp "$C/second-shift/sweeps/key.json" "$T/key-before.json"
CWD=/Users/dev/code/aaa-first; sess s-aaa; slash dev-pipeline:run 9; typed "aaa-first is new"; CWD=/Users/dev/code/acme-shop
sweep
if cmp -s "$T/before.json" "$R/digests/s-hub.json"; then ok "a second sweep gives each name the same stand-in"; else bad "a second sweep changed the digest of the same session"; fi
is "the key file only grows" "$(jq -n --slurpfile a "$T/key-before.json" --slurpfile b "$C/second-shift/sweeps/key.json" '($b[0] | length) > ($a[0] | length) and ($b[0] + $a[0]) == $b[0]')" true
printf 'not json\n' > "$C/second-shift/sweeps/key.json"; BEFORE="$(find "$C" -type f | wc -l)"; sweep
is "a broken key file stops the sweep" "$RC $(find "$C" -type f | wc -l | tr -d ' ')" "1 $(echo "$BEFORE" | tr -d ' ')"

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
CWD=/Users/dev/code/acme-shop
sweep
is "the folder names of a replay stay readable in text" "$(d s-kit '.denials[0] | "\(.shape) / \(.text)"') / $(d s-kit-blind .name)" "git checkout / the runs in the tree / $(standin "#$N")-pass1-1-1"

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
typed "acme-org plat-form shop-front deep-one deep-two deep-three deep-four grp-one grp-two Solo-Org hub-org hub-repo wiki-org wiki-repo Launch-Plan orgs-org users-org"
typed "https://docs.github.com/en/rest/overview https://api.github.com/graphql https://github.com/pricing https://gitlab.com/api/v4/version
https://raw.githubusercontent.com/raw-org/raw-repo/main/lib/cart.txt https://pages-org.github.io/pages-repo/guide/intro"
typed "rest overview graphql pricing version cart.txt guide intro some-dir wiki"
sweep
WANT=""; for n in acme-org plat-form shop-front deep-one deep-two deep-three deep-four grp-one grp-two Solo-Org hub-org hub-repo wiki-org wiki-repo Launch-Plan orgs-org users-org; do WANT="$WANT${WANT:+ }$(standin "$n")"; done
is "each part of a link to a code host is a name, whatever the depth" "$(d s-links '.said[2].text')" "$WANT"
is "a link with one part names an organization" "$(standin Solo-Org | sed 's/[0-9]*$//')" "org-"
is "a deep link is masked in place" "$(d s-links '.said[1].text | split("\n")[0]')" "https://gitlab.com/$(standin acme-org)/$(standin plat-form)/$(standin shop-front)/-/merge_requests/$(standin "#$N")"
is "a page, an API route and a file are no names" "$(d s-links '.said[4].text')" "rest overview graphql pricing version cart.txt guide intro some-dir wiki"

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
START=$SECONDS; sweep; TOOK=$((SECONDS - START))
if [ "$RC" = 0 ] && [ "$TOOK" -lt 15 ]; then ok "a very long word does not slow the sweep"; else bad "a sweep over a very long word: exit $RC after ${TOOK}s"; fi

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
  for k in pass-1-review plain-review; do
    sess "b-$k-hit"; typed "$(blind_prompt "$RUN_DIR/$k.md" notes/deep/shop-42-decisions.md)"
    sess "b-$k-clean"; typed "$(blind_prompt "$RUN_DIR/$k.md" src/plan.md)"
  done
  sess b-named; named "42-pass1-1-1"; typed "Reworded opening.
<diff>
$(diff_of records/x-plan.md)
</diff>"
  sess b-build; named "42-build-1-1"; typed "$(diff_of docs/plans/x-plan.md)"
  sweep
  is "the two blind prompts are known by their first sentence" "$(d b-pass-1-review-hit .started.what) $(d b-plain-review-hit .started.what)" "pass1 plain"
  for s in b-pass-1-review-hit b-plain-review-hit b-named; do
    case "$s" in b-named) at=2 ;; *) at=1 ;; esac
    is "$s is reported" "$(d "$s" '.findings | tojson')" "[{\"detector\":\"decision record in a blind prompt\",\"at\":\"$s line $at\",\"files\":1}]"
    has "$s is in the report" "$R/report.md" "| $s line $at | real |"
  done
  is "a blind prompt that only mentions a record, and a build, are not reported" "$(d b-pass-1-review-clean '.findings | length')$(d b-plain-review-clean '.findings | length')$(d b-build '.findings | length')" 000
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
is "denials form groups by reason and shape" "$(sed -n '/^## Permission denials/,/^## Sessions by start/p' "$R/report.md" | grep '^| [^R-]' | cut -d'|' -f2-4 | sort)" \
"$(printf ' %s \n' "hook:PermissionRequest | git commit | 1" "hook:PermissionRequest | git push (compound) | 1" "hook:PermissionRequest | git push | 2" "permission-rule | WebFetch | 1" "permission-rule | git push | 1" | sort)"
is "a missing file in a blind tree is no denial" "$(d s-d2 '.denials | length')" 0
is "a plain shell error and an allowed call are no denial" "$(d s-d1 '[.denials[] | select(.shape == "false" or .shape == "git status")] | length')" 0

dir cells; sess s-cell; slash dev-pipeline:run; bash_call p1 "'a\\|b' x"; result p1 "no" true "$HOOK_NO"
sweep
has "a backslash and a pipe in a shape stay inside their cell" "$R/report.md" '| hook:PermissionRequest | a\\\|b | 1 | 0 | s-cell line 3 |'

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
is "the digest stays beside the report" "$(cd "$R" && find . -type f | sort | tr '\n' ' ')" "./digests/s-w.json ./report.md "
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
has "the report counts the two apart" "$R/report.md" "Sessions matched: 16 (7 real, 9 benchmark)."

# --- the list to read first ---------------------------------------------------------------------------------------------------
dir first
for i in 01 02 03 04 05 06 07 08 09 10 11; do sess "f-$i"; slash dev-pipeline:run; done
sess f-07; for i in 1 2; do bash_call "h$i" "git push"; result "h$i" no true "$HOOK_NO"; bash_call "e$i" "x"; result "e$i" bad true; typed "[Request interrupted by user]"; done
sess f-03; bash_call h1 "git push"; result h1 no true "$HOOK_NO"
sess f-05; bash_call e1 "x"; result e1 bad true
sess f-09; typed "[Request interrupted by user]"
sweep
FIRST="$(sed -n '/^## Read first/,/^## Decision/p' "$R/report.md" | grep '^| f-' | cut -d'|' -f2 | tr -d ' ')"
is "10 of 11 sessions are listed" "$(printf '%s\n' "$FIRST" | wc -l | tr -d ' ')" 10
is "hits, then errors, then interrupts decide the order" "$(printf '%s\n' "$FIRST" | head -n 4 | tr '\n' ' ')" "f-07 f-03 f-05 f-09 "
is "the command prints the same digests in the same order" "$(sed -n 's|.*/digests/\(.*\)\.json$|\1|p' "$T/out")" "$FIRST"

if [ "$FAILS" -gt 0 ]; then echo "sweep selftest: $FAILS FAILURE(S)"; exit 1; fi
if [ -n "$SKIPPED" ]; then echo "SKIP: $SKIPPED"; exit 77; fi
echo "sweep selftest: all green"
