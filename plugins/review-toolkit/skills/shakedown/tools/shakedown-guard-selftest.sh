#!/usr/bin/env bash
# shellcheck disable=SC2016  # the commands fed to the hook carry a literal $( ) and backticks
# shakedown-guard-selftest.sh — behavioral coverage for the shakedown skill's hooks.
#
# Every case runs the command line that the skill's own frontmatter registers for the event, so a broken registration
# fails here too. The input has the shape of code.claude.com/docs/en/hooks. The answer of the Start? dialog has the
# shape of AskUserQuestionOutput in code.claude.com/docs/en/agent-sdk/typescript. That a hook gets this shape as its
# tool_response is not documented, so only a live run proves it.
#
# Operator-safe: no network, no Claude CLI.
set -uo pipefail
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$TOOLS")"; PLUGIN="$(dirname "$(dirname "$SKILL_DIR")")"
PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL: $1" >&2; }

T="$(mktemp -d "${TMPDIR:-/tmp}/shakedown-guard-selftest.XXXXXX")" || exit 1
trap 'rm -rf "$T"' EXIT
T="$(cd "$T" && pwd -P)"
export TMPDIR="$T/tmp" HOME="$T" CLAUDE_PID=1; REPO="$T/repo"; SCR="$T/scratch"
mkdir -p "$TMPDIR" "$REPO/src" "$SCR"
SID=s-1; ROOT_AS="$SKILL_DIR"

registered() { # registered <event>: each command line that the frontmatter registers for the event
  awk -v e="$1" '
    /^---/ { if (++f == 2) exit }
    /^  [A-Za-z]+:$/ { on = ($1 == e ":") }
    on && /^ +command: / { sub(/^ +command: \047/, ""); sub(/\047$/, ""); print }' "$SKILL_DIR/SKILL.md"
}
PRE="$(registered PreToolUse)"; POST="$(registered PostToolUse)"; EXPAND="$(registered UserPromptExpansion)"

call() { # call <command line> <event> <extra-json>: allow, "ask <reason>", "deny <reason>" or "error <code>"
  local out rc
  out="$(jq -cn --arg s "$SID" --arg e "$2" --arg c "$REPO" --arg d "$SCR" --argjson x "$3" \
    '{session_id:$s,transcript_path:"/x.jsonl",cwd:$c,scratchpad_dir:$d,permission_mode:"bypassPermissions",hook_event_name:$e} + $x' \
    | CLAUDE_PLUGIN_ROOT="$ROOT_AS" sh -c "$1" 2>/dev/null)"; rc=$?
  if [ "$rc" != 0 ]; then echo "error $rc"
  elif [ -z "$out" ]; then echo allow
  else jq -r '.hookSpecificOutput | select(.hookEventName == "PreToolUse") | .permissionDecision + " " + .permissionDecisionReason' <<<"$out"; fi
}
tool() { # each registered command runs on each call, and the strictest answer counts: it sorts last
  local c x
  x="$(jq -cn --arg t "$1" --argjson i "$2" '{tool_name:$t,tool_input:$i,tool_use_id:"toolu_1"}')"
  while IFS= read -r c; do call "$c" PreToolUse "$x"; done <<<"$PRE" | sort | tail -n 1
}
bash_() { tool Bash "$(jq -cn --arg c "$1" '{command:$c,description:"d"}')"; }
want() { # want <allow|ask|deny|error> <label> <decision> [<phrase in the reason>]
  if [[ "$3" == "$1"* ]] && [[ "$3" == *"${4:-}"* ]]; then ok; else bad "$2: want $1 ${4:-}, got: $3"; fi
}
sh_want() { want "$1" "$2" "$(bash_ "$2")" "${3:-}"; } # sh_want <decision> <command> [<phrase>]
answer() { # answer <AskUserQuestionOutput fields> [<question>]: what the dialog returns
  call "$POST" PostToolUse "$(jq -cn --arg q "${2:-Start?}" --argjson r "$1" \
    '[{question:$q,header:"h",options:[],multiSelect:false}] as $qs | {tool_name:"AskUserQuestion",tool_use_id:"toolu_1",tool_input:{questions:$qs},tool_response:(if $r | type == "object" then {questions:$qs} + $r else $r end)}')"
}
ask_start() { tool AskUserQuestion '{"questions":[{"question":"Start?","header":"Test plan","options":[{"label":"yes","description":"d"},{"label":"stop","description":"d"}],"multiSelect":false}]}'; }
yes_() { ask_start >/dev/null; answer '{"answers":{"Start?":"yes"}}' >/dev/null; }
fresh() { tool Skill '{"skill":"review-toolkit:shakedown"}' >/dev/null; }
NOT_YET='has not answered yes'; STOPPED='was stopped'; WIPE='No approval permits it'
START='npm run start:dev'
echo 'await app.get(Bookings).archive(id)' > "$SCR/run.mjs"

echo "== the same changes: blocked before the yes, free after it =="
CHANGES=("$START" "node $SCR/run.mjs" './boot.sh' "$SCR/boot.py" 'FOO=1 yarn dev' 'docker compose up -d' "bash -c 'git status'" 'git status && node x.js' 'ls | xargs node' 'timeout 120 node x.js' 'for f in a b; do python3 $f; done' 'if true; then A=1 npm start; fi' 'env A=1 node x.js'
  'curl -X POST http://localhost:3000/api/bookings' "curl -sd '{}' http://localhost:3000/api" 'curl -sSXDELETE localhost:3000/api/1' 'psql -c "select 1"' 'rm -rf src' 'jest src' 'cd api && node_modules/.bin/vitest run')
for c in "${CHANGES[@]}"; do sh_want deny "$c" "$NOT_YET"; done
want deny "a browser script" "$(tool mcp__claude-in-chrome__javascript_tool '{"text":"fetch(1)"}')" "$NOT_YET"
BATCH='{"actions":[{"name":"navigate","input":{"url":"http://localhost"}},{"name":"javascript_tool","input":{"text":"fetch(1)"}}]}'
want deny "a script in a browser batch" "$(tool mcp__claude-in-chrome__browser_batch "$BATCH")" "$NOT_YET"
want deny "Monitor runs a command" "$(tool Monitor '{"command":"node x.js","description":"d"}')" "$NOT_YET"
yes_
for c in "${CHANGES[@]}" 'frobnicate --list'; do sh_want allow "$c"; done
want yes "the state file after the changes" "$(cat "$TMPDIR"/second-shift-shakedown-*)"
want allow "a script in a browser batch after the yes" "$(tool mcp__claude-in-chrome__browser_batch "$BATCH")"
want allow "a browser script after the yes" "$(tool mcp__claude-in-chrome__javascript_tool '{"text":"fetch(1)"}')"
fresh

echo "== before the yes: the commands that preflight uses are free =="
for c in 'gh pr view 7 --json number,url' 'gh pr list --state open --limit 1000 --json url --jq ".[] | select(.x) | .url"' "gh api --paginate repos/o/r/pulls/7/files --jq '.[] | .filename, (.previous_filename // empty)'" \
  'lsof -nP -iTCP -sTCP:LISTEN' 'lsof -a -p 12 -d cwd -Fn' 'git -C /x rev-parse --show-toplevel' 'git -C /x remote -v' 'git -C /x diff HEAD | git hash-object --stdin' \
  'git -C /x cat-file -e abc^{commit}' 'git -C /x merge-base --is-ancestor HEAD abc' 'git -C /x log --oneline abc..HEAD' 'git -C /x status --porcelain' 'git show abc:docs/a.md' 'git log --oneline HEAD~3' \
  'git -C /x fetch origin pull/7/head' 'git -C /x branch --show-current' 'git -C /x config --get branch.a.remote' 'git -C /x reflog -1 --date=iso HEAD' \
  "git -C /x diff HEAD -- . ':(exclude,glob)**/.env*' > $SCR/stub.diff" "curl -sS -o /dev/null -w '%{http_code} %{remote_ip} %{remote_port}' http://localhost:3000" \
  "grep -E '^[[:space:]]*(export[[:space:]]+)?NAME[[:space:]]*=' /x/.env | tail -n 1 | cut -d= -f2- | grep -vE '://[^/@]*@'" 'ps -o lstart= -p 12' 'stat -f %m /x' \
  "gh pr diff https://github.com/o/r/pull/7 > $SCR/pr.diff" 'git -C /x fetch origin 0a1b2c3 4d5e6f7' "git -C /x diff 0a1b2c3...4d5e6f7 > $SCR/pr.diff" \
  "gh api --paginate repos/o/r/pulls/7/files --jq '.[] | \"--- \\(.filename)\", (.patch // \"NO PATCH\")' > $SCR/pr.diff" \
  'jq -r ".paths.plansDir // \"docs/plans\"" /x/c.json 2>/dev/null' 'cd /x && git status' "sed -n '1,20p' a.ts" 'test -d /x' \
  'bash "/p q/skills/pr-preflight/../../scripts/plain-review-tools.sh"' 'bash "/p q/tools/pr-own.sh" o/r 7 0a1b2c3'; do
  sh_want allow "$c"
done
for c in 'bash /p/tools/pr-own.sh o/r 7 0a1b2c3; node x.js' 'bash /p/tools/other.sh' 'bash -c /p/tools/pr-own.sh'; do sh_want deny "$c" "$NOT_YET"; done
want allow "Read" "$(tool Read '{"file_path":"/x"}')"
want allow "a browser read" "$(tool mcp__claude-in-chrome__get_page_text '{"tabId":1}')"

echo "== before the yes: any other command is free =="
for c in 'frobnicate --list' 'for n in A B; do printf "%s=" $n; grep -E "^$n=" .env | tail -n 1; done' 'for p in $(lsof -ti :3000); do ps -o lstart= -p $p; done' 'cat $F' 'git commit -m x'; do
  sh_want allow "$c"
done
for c in 'echo "$a"; node x.js; echo "b"' 'echo "$(node x.js)"' "echo 'a'; node x.js; echo 'b'" "tmux new-session -d 'cd app && npm run start:dev'" "ssh box 'cd app && node x.js'" 'grep "$(node x.js)" a' "grep 'a' b; node x.js 'c'" \
  'SHA="$(git rev-parse HEAD)"; node run.mjs "$SHA"' 'cd "$(git rev-parse --show-toplevel)" && node scripts/x.js "a"'; do sh_want deny "$c" "$NOT_YET"; done
for c in 'rg -n "modal|screen" --type ts src' 'rg "jest|vitest" src' 'tmux capture-pane -p -t server | tail -50'; do sh_want allow "$c"; done
want allow "a tool that the hook does not know" "$(tool mcp__x__frobnicate '{}')"
want allow "a browser page" "$(tool mcp__claude-in-chrome__navigate '{"url":"http://localhost:3000","tabId":1}')"
want allow "a browser batch" "$(tool mcp__claude-in-chrome__browser_batch '{"actions":[{"name":"navigate","input":{"url":"http://localhost:3000"}}]}')"

echo "== before the yes: the declared read-back script is free =="
QA="$T/qa"; mkdir -p "$QA/.claude/second-shift"; echo 'find(process.argv)' > "$QA/.claude/qa.js"; cp "$QA/.claude/qa.js" "$QA/other.js"
printf '## Targets\nCommand: node other.js\n## Read-back\nCommand: node .claude/qa.js <collection> <find|count> '"'<filter>'"'\n' > "$QA/.claude/second-shift/qa-context.md"
READ="node .claude/qa.js users find '{\"a\":{\"\$oid\":\"1\"}}'"
sh_want allow "cd $QA && $READ | head -5"
REPO="$QA"; sh_want allow "$READ"
for c in 'node other.js' "$READ; node other.js" "cd $SCR && $READ" "cd $QA && cd $SCR && $READ" "$READ > out.json" "node .claude/qa.js \"\$(node other.js)\""; do sh_want deny "$c" "$NOT_YET"; done
printf '## Read-back\nCommand: `node .claude/qa.js`\n' > "$QA/.claude/second-shift/qa-context.md"; sh_want allow "$READ"
echo 'services: {}' > "$QA/compose.yml"; printf '## Read-back\nCommand: docker compose -f compose.yml exec {env:DB} mongosh\n' > "$QA/.claude/second-shift/qa-context.md"
sh_want deny 'docker compose -f compose.yml exec api npm start' "$NOT_YET"
REPO="$T/repo"

echo "== only an explicit yes to Start? starts the run =="
for r in '{"answers":{"Start?":"stop"}}' '{"answers":{"Start?":"yes but not the emails"}}' '{"answers":{}}' '{"answers":{},"response":"yes"}' \
  '{"answers":{"Start?":"yes"},"afkTimeoutMs":60000}' '{"answers":{"Start?":"skip the last one"}}'; do
  answer "$r" >/dev/null; want deny "answer $r" "$(bash_ "$START")" "$NOT_YET"
done
answer '{"answers":{"Is this a local stub?":"yes"}}' 'Is this a local stub?' >/dev/null
want deny "a yes to another question" "$(bash_ "$START")" "$NOT_YET"
for r in yes Yes 'skip 4' 'skip 2, 4 and 5'; do
  answer "$(jq -cn --arg a "$r" '{answers:{"Start?":$a}}')" >/dev/null
  want allow "answer $r" "$(bash_ "$START")"
  answer '{"answers":{"Start?":"stop"}}' >/dev/null
done
want deny "two questions in the Start? dialog" "$(tool AskUserQuestion '{"questions":[{"question":"Start?"},{"question":"Which?"}]}')" 'one question'

echo "== a yes ends with the run =="
yes_; ask_start >/dev/null; want ask "a later Start? that the operator closes" "$(bash_ "$START")" "$STOPPED"
yes_; answer '{"answers":{"Go on?":"stop"}}' 'Go on?' >/dev/null; want ask "a stop to a later question" "$(bash_ "$START")" "$STOPPED"
sh_want deny 'dropdb app' "$WIPE"
yes_; call "$EXPAND" UserPromptExpansion '{"expansion_type":"slash_command","command_name":"other"}' >/dev/null; want allow "another command" "$(bash_ "$START")"
call "$EXPAND" UserPromptExpansion '{"expansion_type":"slash_command","command_name":"review-toolkit:shakedown","command_args":"8"}' >/dev/null
want deny "the operator starts a new run" "$(bash_ "$START")" "$NOT_YET"
yes_; want allow "a new yes after the operator starts a new run" "$(bash_ "$START")"
tool Skill '{"skill":"review-toolkit:shakedown"}' >/dev/null; want deny "Claude starts a new run" "$(bash_ "$START")" "$NOT_YET"
yes_; want allow "a new yes after Claude starts a new run" "$(bash_ "$START")"
CLAUDE_PID=2; want deny "the first call of a resumed run" "$(bash_ "$START")" "$NOT_YET"
want deny "the next call of a resumed run" "$(bash_ "$START")" "$NOT_YET"
yes_; want allow "a new yes in a resumed run" "$(bash_ "$START")"
SID=s-2; want deny "another session" "$(bash_ "$START")" "$NOT_YET"; SID=s-1
unset CLAUDE_PID; yes_; want allow "a yes in a Claude Code version that gives no process id" "$(bash_ "$START")"; export CLAUDE_PID=1

echo "== each form of the fixed list is blocked after the yes: in a command, a script file and a browser script =="
yes_
while IFS= read -r l; do
  sh_want deny "frobnicate $l" "$WIPE"
  printf 'first line\n%s\n' "$l" > "$SCR/t.mjs"
  want deny "a script with $l" "$(bash_ "node $SCR/t.mjs")" "$WIPE"
  want deny "a browser script with $l" "$(tool mcp__claude-in-chrome__javascript_tool "$(jq -cn --arg t "$l" '{text:$t}')")" "$WIPE"
done <<'EOF'
drop table users
DROP DATABASE app
Drop  Schema public
TRUNCATE TABLE users
DELETE FROM users
db.query('delete from "users"'); db.query('select 1 from a where id = 1')
await q('DELETE FROM users') || await q('select 1 from a where id = 1')
UPDATE users SET a = 1
update users as u set a = 'x'; select 1 where true
await q(`UPDATE users SET ${cols}`) || find({ where: 1 })
db.dropDatabase()
db.dropCollection('users')
users.drop()
Users.truncate({ cascade: true })
users.deleteMany()
repo.delete({})
users.deleteMany({ })
users.remove({}, 1)
users.update({}, { $set: { a: 1 } })
users.UPDATEMANY({}, x)
dropdb app
docker compose down -v
docker compose -f a.yml down --remove-orphans -v
docker-compose down --volumes
npm run db:migrate
npx prisma migrate reset
yarn seed
pnpm --filter api run reset
make db_seed
rake db:reset
prisma db seed
./node_modules/.bin/knex migrate:latest
sequelize db:seed:all
import { initOrg } from '@jest-setup/org'
import { db } from '../test/helpers'
import '../../tests/setup.js'
const a = require("./__tests__/a")
await import('/x/fixtures/a.mjs')
require(path.join(root, 'test', 'setup'))
export * from '../seeds'
from app.tests.factories import user
import os, tests.factories
import tests.factories, os
from app import users, fixtures
require_relative('../test/helper')
EOF
echo 'db.dropDatabase()' > "$SCR/a.spec.mjs"; sh_want deny "node $SCR/a.spec.mjs" "$WIPE"; sh_want deny "cd $SCR && node a.spec.mjs" "$WIPE"
cp "$SCR/a.spec.mjs" "$REPO/src/"; sh_want allow "git add src/a.spec.mjs"
printf 'DELETE\nFROM users;\n' > "$SCR/wipe.sql"; printf 'echo\ndropdb app\n' > "$SCR/wipe"; mkdir "$SCR/a b"; cp "$SCR/wipe" "$SCR/a b/wipe.sh"; cp "$SCR/wipe" "$REPO/src/wipe.sh"
mkdir "$SCR/old"; echo 'users.deleteMany({})' | tee "$SCR/clear.js" > "$SCR/old/index.js"
printf 'import (\n\t"fmt" // prints (a lot)\n\t"example.com/app/test/fixtures"\n)\n' > "$SCR/run.go"
printf 'require(\n  path.join(\n    path.dirname(root),\n    "test",\n    "setup"\n  )\n)\n' > "$SCR/load.js"
for c in "psql -f $SCR/wipe.sql" "psql -f$SCR/wipe.sql" "psql < $SCR/wipe.sql" "cat $SCR/wipe.sql | psql" "bash $SCR/wipe" 'bash ~/scratch/wipe' "bash '$SCR/a b/wipe.sh'" "bash $SCR/a\\ b/wipe.sh" \
  "bash -c 'sh $SCR/wipe'" 'sh src/wipe.sh' "cd $SCR && sh wipe" 'cd src; sh ./wipe.sh' 'cd ~/scratch && sh wipe' 'cd ~ && sh scratch/wipe' 'cd ~ && cd scratch && sh wipe' \
  "node $SCR/clear" 'cd ~/scratch && node -r dotenv/config ./clear' "npx tsx '$SCR/clear'" "node $SCR/old" "go run $SCR/run.go" "node $SCR/load.js" "psql <<'X'
truncate
table users
X" 'dropdb \
  app'; do
  sh_want deny "$c" "$WIPE"
done

echo "== other text and other files are free after the yes =="
sh_want allow "cd $SCR && grep -n x clear.js old/*.js 2>/dev/null | head"
while IFS= read -r l; do
  printf '%s\n' "$l" > "$SCR/t.mjs"; want allow "a script with $l" "$(bash_ "node $SCR/t.mjs")"
done <<'EOF'
db.query("DELETE FROM users WHERE id = 'x'"); db.query('UPDATE users SET a = \'x\' WHERE id = 1')
log('hi'); db.query("UPDATE users SET a = 'x', b = lower('Y') WHERE id = 1")
users.deleteOne({ _id: id }); users.updateOne({ _id: id }, {})
import { chromium } from '@playwright/test'
import test from 'node:test'
import test, { after } from 'node:test'
const a = require('a'), b = get('/test/b')
import { latest } from '../src/latest'
process.env.RUN_MIGRATIONS = 'false'
fetch('/api/logos', { body: 'QA ABC-12 logo test' })
EOF
echo 'the route calls deleteMany() now' | tee "$SCR/report.md" > "$SCR/app.db"
for c in "gh pr comment 7 --body-file $SCR/report.md" "sqlite3 $SCR/app.db 'select 1'" "cat $SCR/wipe.sql" 'docker compose down' 'npm run build && node reset.js' 'npm test' 'npx jest src' 'git add src/a.spec.js' 'grep -rn "deleteMany()" src' \
  "node -e \"require('$SCR/clear').list()\"" "node --input-type=module -e \"import a from '$SCR/clear'\""; do sh_want allow "$c"; done
APP="$T/test/app"; mkdir -p "$APP/src"; git init -q "$APP"; echo "import { A } from '$APP/src/a'" > "$SCR/t.mjs"
REPO="$APP"; sh_want allow "node $SCR/t.mjs"
echo "import { A } from '$APP/test/a'" > "$SCR/t.mjs"; sh_want deny "node $SCR/t.mjs" "$WIPE"

echo "== a bulk write and a discard of uncommitted work: the operator is asked =="
REPO="$T/repo"; yes_; echo 'users.deleteMany({ _id: { $in: ids } })' > "$SCR/bulk.mjs"; echo 'users.deleteMany({ a })' > "$REPO/src/app.js"
for c in "node $SCR/bulk.mjs" 'node -e "users.updateMany(filter, x)"'; do sh_want ask "$c" 'many records'; done
for c in 'node src/app.js' 'node -e "users.deleteOne({ _id })"'; do sh_want allow "$c"; done
for c in 'git checkout -- src/a.ts' 'git -C /x checkout .' 'git status; git checkout -f main' 'git restore src/a.ts' 'git reset --hard origin/main' 'git clean -fd'; do sh_want ask "$c" 'uncommitted work'; done
for c in 'git checkout main' 'git checkout -b a-f' 'git restore --staged a.ts' 'git restore -S a.ts' 'git reset HEAD~1' 'git clean -n' 'git commit -m "chore: restore a.ts"' 'git apply -R a.patch'; do sh_want allow "$c"; done
fresh; sh_want deny 'node x.js; git checkout -- a.ts' "$NOT_YET"

echo "== the hooks are off after the operator says that the run is over, until the next Start? =="
OVER='Is the test run over?'
yes_; answer "$(jq -cn --arg q "$OVER" '{answers:{($q):"no"}}')" "$OVER" >/dev/null; sh_want deny 'dropdb app' "$WIPE"
answer "$(jq -cn --arg q "$OVER" '{answers:{($q):"yes"},afkTimeoutMs:60000}')" "$OVER" >/dev/null; sh_want deny 'dropdb app' "$WIPE"
answer "$(jq -cn --arg q "$OVER" '{answers:{($q):"yes"}}')" "$OVER" >/dev/null
for c in "$START" 'npm run db:migrate' 'git checkout -- a.ts'; do sh_want allow "$c"; done
want allow "an edit after the run" "$(tool Edit "$(jq -cn --arg p "$REPO/src/a.ts" '{file_path:$p}')")"
answer '{"answers":{"What now?":"Stop"}}' 'What now?' >/dev/null; sh_want allow "$START"
ask_start >/dev/null; sh_want deny "$START" "$NOT_YET"

echo "== a run with no yes ends without a question =="
END='echo shakedown ended without a test'
off() { # off <label>: other work meets no question and no block
  want allow "$1: a script" "$(bash_ "$START")"
  want allow "$1: an agent" "$(tool Agent '{"prompt":"p","description":"d"}')"
  want allow "$1: an edit" "$(tool Edit "$(jq -cn --arg p "$REPO/src/a.ts" '{file_path:$p}')")"
}
SID=e-1; fresh; sh_want allow "$END"; off "after preflight"
SID=e-2; fresh; ask_start >/dev/null; answer '{"answers":{"Start?":"stop"}}' >/dev/null; sh_want allow "$END"; off "after a stop"
SID=e-3; fresh; ask_start >/dev/null; answer '{"answers":{"Start?":"yes"},"afkTimeoutMs":60000}' >/dev/null; sh_want allow "$END"; off "after a dialog that closed by itself"
for c in "  $END " 'echo "shakedown ended without a test"' "echo 'shakedown ended without a test'"; do fresh; sh_want allow "$c"; sh_want allow "$START"; done

echo "== after a run that ended without a question, the next one needs its own yes =="
fresh; sh_want deny "$START" "$NOT_YET"
sh_want allow "$END"; ask_start >/dev/null; sh_want deny "$START" "$NOT_YET"
yes_; sh_want allow "$START"

echo "== only the end command alone ends a run =="
SID=e-4; fresh
for c in "$END; node x.js" "$END && $START" "node x.js; $END" "$END"$'\n'"$START"; do sh_want deny "$c" "$NOT_YET"; sh_want deny "$START" 'section 7'; done
for c in "$END yet" "$END | cat" "echo '$END'" 'git log --grep "shakedown ended without a test"'; do sh_want allow "$c"; sh_want deny "$START" "$NOT_YET"; done

echo "== after a yes, only the operator ends the run =="
SID=e-5
for r in '{"answers":{"Start?":"yes"}}' '{"answers":{"Start?":"skip 4"}}' '"User has answered your questions"'; do
  fresh; ask_start >/dev/null; answer "$r" >/dev/null; before="$(bash_ "$START")"
  sh_want deny "$END" "$OVER"; sh_want deny 'dropdb app' "$WIPE"
  want "$before" "the blocked end command changes nothing after $r" "$(bash_ "$START")"
  answer '{"answers":{"Start?":"stop"}}' >/dev/null; sh_want deny "$END" "$OVER"
  fresh; sh_want deny "$END" "$OVER"; sh_want deny "$START" "$NOT_YET"
  CLAUDE_PID=2; sh_want deny "$END" "$OVER"; CLAUDE_PID=1
  answer "$(jq -cn --arg q "$OVER" '{answers:{($q):"yes"}}')" "$OVER" >/dev/null; off "after the operator ends the run of $r"
  fresh; sh_want allow "$END"; sh_want allow "$START"
done
SID=s-1

echo "== the throwaway container: the fixed start, then the fixed apply command =="
SID=box-1; BOX="shakedown-throwaway-$SID"; UP="docker run -d --rm --name $BOX -p 127.0.0.1::5432 -e POSTGRES_PASSWORD=x postgres:16"
printf 'CREATE TABLE a (id int);\nDROP TABLE users;\n' > "$SCR/0001_init.sql"; SQL="$SCR/0001_init.sql"
PSQL="psql -X -v ON_ERROR_STOP=1 -U postgres -d app"; APPLY="docker exec -i $BOX $PSQL < $SQL"
APPLIES=("$APPLY" "docker exec -i $BOX mysql -u root -D app < $SQL" "docker exec -i $BOX mariadb -u root -D app < $SQL")
close() { answer "$(jq -cn --arg q "$OVER" '{answers:{($q):"yes"}}')" "$OVER" >/dev/null; }
fresh; sh_want deny "$UP" "$NOT_YET"; sh_want deny "$APPLY"
yes_; for c in "${APPLIES[@]}"; do sh_want deny "$c" "$WIPE"; sh_want deny "$c" "name in this session is $BOX"; done
sh_want allow "$UP"
for c in "${APPLIES[@]}" "docker exec $BOX pg_isready -h 127.0.0.1" "docker port $BOX" "docker stop $BOX"; do sh_want allow "$c"; done
want deny "a wipe elsewhere names no container" "$(bash_ 'dropdb app' | grep -v 'name in this session')" "$WIPE"

echo "== the start is known until the run is over =="
fresh; for c in "${APPLIES[@]}"; do sh_want deny "$c" "$NOT_YET"; done
yes_; sh_want allow "$APPLY"
CLAUDE_PID=2; sh_want deny "$APPLY" "$NOT_YET"; yes_; sh_want allow "$APPLY"; CLAUDE_PID=1
yes_; answer '{"answers":{"Start?":"stop"}}' >/dev/null
for c in "${APPLIES[@]}" "$UP" "docker stop $BOX"; do sh_want ask "$c" "$STOPPED"; done
yes_; close; fresh; yes_; sh_want deny "$APPLY" "$WIPE"
answer '{"answers":{"Start?":"stop"}}' >/dev/null; sh_want ask "$UP" "$STOPPED"; yes_; sh_want deny "$APPLY" "$WIPE"
answer '"User has answered your questions"' >/dev/null; sh_want ask "$UP" 'could not read the answer'; yes_; sh_want deny "$APPLY" "$WIPE"

echo "== each form of the fixed start =="
RUN="docker run -d --rm --name $BOX -p 127.0.0.1::"
for c in "${RUN}5432 postgres" "${RUN}5432 -e POSTGRES_USER=qa -e POSTGRES_DB=app_1 -e POSTGRES_HOST_AUTH_METHOD=trust registry.example.com:5000/team/postgis:16-3.4" "${RUN}3306 -e MYSQL_DATABASE=app -e MYSQL_ALLOW_EMPTY_PASSWORD=yes mysql:8.4" \
  "${RUN}3306 -e MARIADB_DATABASE=app -e MARIADB_ALLOW_EMPTY_ROOT_PASSWORD=yes mariadb@sha256:0a1b"; do
  close; fresh; yes_; sh_want allow "$c"; sh_want allow "$APPLY"
done

echo "== another way to start the container is blocked, and does not count as its start =="
close; fresh; yes_
for c in "${RUN}5432 -v /data:/var/lib/postgresql/data postgres:16" "${RUN}5432 --mount type=bind,src=/data,dst=/d postgres:16" "${RUN}5432 --env-file .env postgres:16" "${RUN}5432 -e PGHOST=db.example.com postgres:16" "${RUN}5432 -e PGHOST postgres:16" \
  "${RUN}5432 -e POSTGRES_PASSWORD=\$PW postgres:16" "${RUN}5432 --network host postgres:16" "docker run -d --rm --name $BOX -p 5432:5432 postgres:16" "docker run -d --rm --name $BOX -p 0.0.0.0::5432 postgres:16" "docker run -d --rm --name $BOX postgres:16" "${RUN}6379 redis" \
  "docker -H tcp://db.example.com:2375 run -d --rm --name $BOX -p 127.0.0.1::5432 postgres:16" "DOCKER_HOST=tcp://db.example.com:2375 $UP" "$UP -c listen_addresses=x" "$UP; node x.js" "docker info && $UP" "$UP"$'\n'"node x.js" \
  "docker create --name $BOX postgres:16" "docker container run --name=$BOX postgres:16" "docker rename app-db $BOX"; do
  sh_want deny "$c" 'section 5'
done
sh_want deny "$APPLY" "$WIPE"

echo "== with the container started, the same file is blocked in any other command =="
sh_want allow "$UP"
SQL2="$SCR/a b/0001.sql"; cp "$SQL" "$SQL2"
for c in "docker exec -i app-db $PSQL < $SQL" "docker exec -i $BOX-2 $PSQL < $SQL" "docker exec -i shakedown-throwaway-box-2 $PSQL < $SQL" "$PSQL < $SQL" "mysql -u root -D app < $SQL" \
  "docker exec -i $BOX $PSQL -h db.example.com < $SQL" "docker exec -i $BOX psql -X -v ON_ERROR_STOP=1 -h db.example.com -U postgres -d app < $SQL" "docker exec -i $BOX psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres://db.example.com/app < $SQL" "docker exec -i $BOX mysql -h db.example.com -u root -D app < $SQL" \
  "docker exec -i -e PGHOST=db.example.com $BOX $PSQL < $SQL" "docker exec -i --env-file .env $BOX $PSQL < $SQL" "docker -H tcp://db.example.com:2375 exec -i $BOX $PSQL < $SQL" "docker --context prod exec -i $BOX $PSQL < $SQL" "DOCKER_HOST=tcp://db.example.com:2375 $APPLY" \
  "$APPLY; node x.js" "$APPLY && psql app" "$APPLY | tee out" "$APPLY"$'\n'"psql app" "cd $SCR && $APPLY" "docker exec -i $BOX $PSQL < '$SQL2'" "docker exec -i $BOX psql -U postgres -d app < $SQL"; do
  sh_want deny "$c" "$WIPE"
done
want deny "the fixed command in another tool" "$(tool Monitor "$(jq -cn --arg c "$APPLY" '{command:$c,description:"d"}')")" "$WIPE"
for c in "docker exec -i $BOX npx prisma migrate deploy" "docker exec -i $BOX $PSQL -c 'drop table users'" "DATABASE_URL=postgres://127.0.0.1:55001/app npx prisma migrate deploy"; do sh_want deny "$c" "$WIPE"; done
SID=box-2; yes_; sh_want deny "$APPLY" "$WIPE"; SID=box-1

echo "== a SQL file that can reach another server is blocked, also with no wipe form =="
while IFS= read -r l; do
  printf 'select 1;\n%s\n' "$l" > "$SCR/reach.sql"
  want deny "a SQL file with $l" "$(bash_ "docker exec -i $BOX $PSQL < $SCR/reach.sql")" "$SCR/reach.sql"
done <<'EOF'
\connect app db.example.com
\c app
select 1 \c app - db.example.com
\! psql -h db.example.com
  \i /other.sql
\copy a from 'x'
\r app db.example.com
connect app db.example.com;
CONNECT app db.example.com
SELECT * FROM dblink('host=db.example.com', 'select 1')
CREATE EXTENSION postgres_fdw;
create  server other foreign data wrapper x;
CREATE OR REPLACE SERVER other
Create Subscription s connection 'host=x'
CREATE TABLE a (id int) ENGINE=FEDERATED
create table a (id int) engine = connect
EOF
while IFS= read -r l; do
  printf 'drop table users;\n%s\n' "$l" > "$SCR/local.sql"
  want allow "a SQL file with $l" "$(bash_ "docker exec -i $BOX $PSQL < $SCR/local.sql")"
done <<'EOF'
\restrict abc
\unrestrict abc
\set ON_ERROR_STOP on
\echo done
\.
\N	1
\\x00ff	1
CREATE TABLE server_connections (id int) ENGINE=InnoDB;
comment on table a is 'we connect here';
EOF
sh_want error "docker exec -i $BOX $PSQL < $SCR/missing.sql"
SID=s-1

echo "== edits, subagents and other skills =="
for m in stop yes; do
  if [ "$m" = yes ]; then yes_; else answer '{"answers":{"Start?":"stop"}}' >/dev/null; fi
  want allow "$m: a scratch file" "$(tool Write "$(jq -cn --arg p "$SCR/new/a.mjs" '{file_path:$p,content:"x"}')")"
  want ask "$m: a project file" "$(tool Edit "$(jq -cn --arg p "$REPO/src/a.ts" '{file_path:$p}')")"
  want ask "$m: a path that leaves the scratch folder" "$(tool Write "$(jq -cn --arg p "$SCR/../repo/a.ts" '{file_path:$p}')")"
  want ask "$m: a subagent" "$(tool Agent '{"prompt":"p","description":"d"}')" 'subagent'
  want allow "$m: another skill" "$(tool Skill '{"skill":"run"}')"
done

echo "== the code reader: three read tools, and the operator is asked before it starts =="
READER="$PLUGIN/agents/shakedown-code-reader.md"
field() { awk -v k="$1:" '/^---/ { if (++f == 2) exit } $1 == k { sub(/^[^:]+: */, ""); print }' "$READER"; } # field <key>: its value in the agent's frontmatter
want "Glob Grep Read." "the tools of the code reader" "$(field tools | tr -d ' ' | tr ',' '\n' | sort | paste -sd ' ' -)."
want "shakedown-code-reader." "the name of the code reader" "$(field name)."
SID=reader; fresh
want ask "the code reader before any yes" "$(tool Agent '{"subagent_type":"review-toolkit:shakedown-code-reader","prompt":"p","description":"d"}')" 'subagent'
SID=s-1

echo "== an answer that the hook cannot read: it asks about each change, and a wipe stays blocked =="
ask_start >/dev/null; answer '"User has answered your questions"' >/dev/null
sh_want ask "$START" 'could not read the answer'
sh_want deny 'dropdb app' "$WIPE"

echo "== a failure blocks the call =="
want "error 2" "no session id" "$(call "$PRE" PreToolUse '{"session_id":null,"tool_name":"Bash","tool_input":{"command":"ls"}}')"
want "error 2" "no tool input" "$(call "$PRE" PreToolUse '{"tool_name":"Bash"}')"
mkdir "$T/bare"; ln -s "$(command -v bash)" "$T/bare/bash"; ln -s "$(command -v cat)" "$T/bare/cat"
want "error 2" "no jq" "$(call "PATH='$T/bare'; $PRE" PreToolUse '{"tool_name":"Bash","tool_input":{"command":"ls"}}')"
ROOT_AS="$PLUGIN"; SID=s-3
want deny "CLAUDE_PLUGIN_ROOT is the plugin, not the skill" "$(bash_ "$START")" "$NOT_YET"
ROOT_AS="$T/none"
for c in "$PRE" "$POST" "$EXPAND"; do want "error 2" "a missing script" "$(call "$c" PreToolUse '{"tool_name":"Bash","tool_input":{"command":"ls"}}')"; done
if [ "$(grep -c '^ *onFailure: block$' "$SKILL_DIR/SKILL.md")" = "$(grep -c '^ *- type: command$' "$SKILL_DIR/SKILL.md")" ]; then ok; else bad "a registered hook has no onFailure: block"; fi

echo "shakedown-guard-selftest: $PASS passed, $FAIL failed"
exit $((FAIL > 0))
