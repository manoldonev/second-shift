#!/usr/bin/env bash
# shellcheck disable=SC2016  # the commands fed to the hook carry a literal $( ) and backticks
# shakedown-guard-selftest.sh — behavioral coverage for the shakedown skill's hook.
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
export TMPDIR="$T/tmp" HOME="$T"; REPO="$T/repo"; SCR="$T/scratch"
mkdir -p "$TMPDIR" "$REPO/src" "$REPO/scripts" "$SCR"
ln -s "$REPO" "$SCR/link"
SID=s-1; ROOT_AS="$SKILL_DIR"

registered() { # registered <event> <n>: the nth command line that the frontmatter registers for the event
  awk -v e="$1" -v n="$2" '
    /^---/ { if (++f == 2) exit }
    /^  [A-Za-z]+:$/ { on = ($1 == e ":") }
    on && /^ +command: / { if (++k == n) { sub(/^ +command: \047/, ""); sub(/\047$/, ""); print } }' "$SKILL_DIR/SKILL.md"
}
PRE="$(registered PreToolUse 2)"; NEW_RUN="$(registered PreToolUse 1)"; POST="$(registered PostToolUse 1)"; EXPAND="$(registered UserPromptExpansion 1)"

call() { # call <command line> <event> <extra-json>: allow, "ask <reason>", "deny <reason>" or "error <code>"
  local out rc
  out="$(jq -cn --arg s "$SID" --arg e "$2" --arg c "$REPO" --arg d "$SCR" --argjson x "$3" \
    '{session_id:$s,transcript_path:"/x.jsonl",cwd:$c,scratchpad_dir:$d,permission_mode:"bypassPermissions",hook_event_name:$e} + $x' \
    | CLAUDE_PLUGIN_ROOT="$ROOT_AS" sh -c "$1" 2>/dev/null)"; rc=$?
  if [ "$rc" != 0 ]; then echo "error $rc"
  elif [ -z "$out" ]; then echo allow
  else jq -r '.hookSpecificOutput | select(.hookEventName == "PreToolUse") | .permissionDecision + " " + .permissionDecisionReason' <<<"$out"; fi
}
tool() { call "$PRE" PreToolUse "$(jq -cn --arg t "$1" --argjson i "$2" '{tool_name:$t,tool_input:$i,tool_use_id:"toolu_1"}')"; }
bash_() { tool Bash "$(jq -cn --arg c "$1" '{command:$c,description:"d"}')"; }
want() { # want <allow|ask|deny> <label> <decision> [<phrase in the reason>]
  if [[ "$3" == "$1"* ]] && [[ "$3" == *"${4:-}"* ]]; then ok; else bad "$2: want $1 ${4:-}, got: $3"; fi
}
sh_want() { want "$1" "$2" "$(bash_ "$2")" "${3:-}"; } # sh_want <decision> <command> [<phrase>]

ask_start() { tool AskUserQuestion '{"questions":[{"question":"Start?","header":"Test plan","options":[{"label":"yes","description":"d"},{"label":"stop","description":"d"}],"multiSelect":false}]}'; }
answer() { # answer <AskUserQuestionOutput fields> [<question>]: what the dialog returns
  call "$POST" PostToolUse "$(jq -cn --arg q "${2:-Start?}" --argjson r "$1" \
    '[{question:$q,header:"h",options:[],multiSelect:false}] as $qs | {tool_name:"AskUserQuestion",tool_use_id:"toolu_1",tool_input:{questions:$qs},tool_response:(if $r | type == "object" then {questions:$qs} + $r else $r end)}')"
}
yes_() { ask_start >/dev/null; answer '{"answers":{"Start?":"yes"}}' >/dev/null; }
START='npm run start:dev'; printf '{"scripts":{"start:dev":"nest start","clear":"node scripts/empty.js","db:seed":"true","t":"jest","test":"jest"}}' > "$REPO/package.json"
echo 'await app.get(Bookings).archive(id)' > "$SCR/run.mjs"

echo "== before the yes: a change is blocked, reading is free =="
for c in "$START" "node $SCR/run.mjs" 'npx tsx src/main.ts' './scripts/boot.sh' 'curl -X POST http://localhost:3000/api/bookings' \
  "curl -sd '{}' http://localhost:3000/api" 'curl -sSXDELETE localhost:3000/api/1' 'gh pr comment 7 --body x' 'gh api repos/o/r/issues -f title=x' \
  'git checkout main' 'git -C /x stash' 'git fetch origin main:main' 'docker compose up -d' 'mongosh mongodb://h/db' "bash -c 'git status'" 'kill 123' \
  'git status && node x.js' 'echo "$(node x.js)"' 'echo $(( $(node x.js) + 1 ))' 'echo $((node x.js) )' 'ls | xargs node' 'if true; then python3 x.py; fi' 'echo x > src/a.ts' 'rm -rf src' 'FOO=1 yarn dev'; do
  sh_want deny "$c" 'has not approved the test plan'
done
for c in 'gh pr view 7 --json number,url' 'gh pr list --state open --jq ".[] | select(.x) | .url"' 'gh api --paginate repos/o/r/pulls/7/files --jq ".[] | .filename"' \
  'lsof -nP -iTCP -sTCP:LISTEN' 'lsof -a -p 12 -d cwd -Fn' 'git -C /x rev-parse --show-toplevel' 'git -C /x remote -v' 'git -C /x diff HEAD | git hash-object --stdin' \
  'git -C /x fetch origin pull/7/head' 'git fetch https://github.com/o/r refs/heads/a' 'git -C /x branch --show-current' 'git -C /x config --get branch.a.remote' 'git -C /x reflog -1 --date=iso HEAD' \
  "git -C /x diff HEAD -- . ':(exclude,glob)**/.env*' > $SCR/stub.diff" "curl -sS -o /dev/null -w '%{http_code} %{remote_ip}' http://localhost:3000" \
  "grep -E '^[[:space:]]*NAME[[:space:]]*=' /x/.env | tail -n 1 | cut -d= -f2- | grep -vE '://[^/@]*@'" 'ps -o lstart= -p 12' 'stat -f %m /x' \
  'jq -r ".paths.plansDir // \"docs/plans\"" /x/c.json 2>/dev/null' 'grep -rn "deleteMany\|DROP TABLE" src' 'cd /x && git status' 'node --version' 'cat a.json | python3 -m json.tool' \
  'for f in a b; do cat "$f"; done' "mkdir -p $SCR/out" 'git log -1 # then node x.js' 'echo "$(( (1 + 2) * 3 ))" $((4))'; do
  sh_want allow "$c"
done
sh_want ask 'frobnicate --list' 'does not know'
for c in "Q='mutation{close}'; gh api graphql -f query=\"\$Q\"" "OPTS='-X DELETE'; curl \$OPTS http://localhost:3000/api/1" "M=DELETE; curl -X \"\$M\" localhost:3000/api/1" 'curl -s$OPTS localhost:3000' \
  "O=--output=src/a.ts; git diff \"\$O\"" "R=main:main; git fetch origin \"\$R\""; do
  sh_want deny "$c" 'has not approved the test plan'
done
for c in 'gh api graphql -f query="$(cat m.graphql)"' 'curl $OPTS http://localhost:3000/api/1' 'curl "$@"' 'curl {-X,DELETE,localhost:3000/api/1}' "O=-s; [ -n \"\$A\" ] || O='-X DELETE'; curl \$O localhost:3000/api/1" \
  'for o in -XDELETE; do curl $o localhost:3000/api/1; done' 'git diff $(echo --output=src/a.ts)' 'find src $ACTION' 'cat urls | xargs curl' "sed -n 'w src/a.ts' src/b.ts"; do
  sh_want ask "$c" 'does not know'
done
for c in 'URL=http://localhost:3000; curl -s "$URL/api"; curl -s $URL' 'curl -s "localhost:3000/api/$ID"' 'BASE=$(git merge-base main HEAD); git diff "$BASE"...HEAD' 'git ls-files | xargs grep -n x' \
  "gh api graphql -f query='query(\$o:String!){x}' -F o=\"\$O\"" 'N=7; gh pr view "$N" --json url' 'find "$HOME" -name a.ts'; do
  sh_want allow "$c"
done
for c in "awk -f $SCR/x.awk" "awk -F, -f$SCR/x.awk a.csv" "ls | xargs awk -f $SCR/x.awk" "sed -nf $SCR/x.sed a.txt" "sed --file=$SCR/x.sed a.txt"; do
  sh_want deny "$c" 'has not approved the test plan'
done
for c in "rg --pre $SCR/run.sh x src" 'uniq a.txt src/a.ts' 'sort --compress-program=./x.sh a.txt' "sed '1e node x.js' a.txt"; do sh_want ask "$c" 'does not know'; done
for c in "awk -F: -v n=2 '{print \$n}' a.txt" "sed -n -e '1,5p' a.txt" 'rg "$PATTERN" src | sort -u | uniq -c' 'uniq -d a.txt' 'ls src'; do sh_want allow "$c"; done
for c in "GIT_EXTERNAL_DIFF='node $SCR/run.mjs' git diff HEAD" "export GIT_EXTERNAL_DIFF='node x.js'; git diff" "P='node x.js'; GIT_SSH_COMMAND=\"\$P\" git fetch origin" "git -c diff.external='node x.js' diff" \
  "git fetch --upload-pack='node x.js' origin" "git ls-remote --upload-pack 'node x.js' ." "git ls-remote --u 'node x.js' ." "git grep --open-files-in-pager='node x.js' a" "git grep -lO'node x.js' a" "git config core.pager 'node -l x.js'" \
  'bash -v < run.sh' 'cat run.sh | bash -v' 'python3 -v < x.py' 'mysql -v < x.sql' 'zsh -V < run.sh'; do
  sh_want deny "$c" 'has not approved the test plan'
done
for c in "PATH=$SCR:\$PATH git status" "HOME=$SCR git status" 'GIT_CONFIG_GLOBAL=a.cfg git status' 'read -r GIT_EXTERNAL_DIFF < a; export GIT_EXTERNAL_DIFF; git diff' 'export "$V=node x.js"; git diff' \
  'GIT_EXTERNAL_DIFF="$(cat a)" git diff'; do
  sh_want ask "$c" 'does not know'
done
for c in 'GIT_PAGER=cat git log -1' 'PAGER= git diff' 'GIT_TERMINAL_PROMPT=0 git fetch origin' 'ROOT=/x; LC_ALL=C sort a.txt; git -C "$ROOT" diff --exit-code' 'git config --global --get user.name' 'git log --oneline -STODO' \
  'node -v' 'python3 -V' 'bash --version'; do
  sh_want allow "$c"
done
want allow "Read" "$(tool Read '{"file_path":"/x"}')"
want allow "a search for a wipe word" "$(tool mcp__github__search_code '{"query":"deleteMany repo:o/api"}')"
want allow "a page whose address has a wipe word" "$(tool mcp__claude-in-chrome__navigate '{"url":"https://github.com/search?q=deleteMany"}')"
want deny  "a fetch that sends a change" "$(tool mcp__http__fetch '{"url":"http://localhost:3000/api/1","method":"DELETE"}')" 'has not approved'
want allow "a browser read" "$(tool mcp__claude-in-chrome__get_page_text '{"tabId":1}')"
want deny  "a browser script" "$(tool mcp__claude-in-chrome__javascript_tool '{"text":"fetch(1)"}')" 'has not approved'
want deny  "a browser click" "$(tool mcp__claude-in-chrome__computer '{"action":"left_click"}')" 'has not approved'
want allow "a browser screenshot" "$(tool mcp__claude-in-chrome__computer '{"action":"screenshot"}')"
want ask   "a tool that the hook does not know" "$(tool mcp__x__frobnicate '{}')"
want deny  "Monitor runs a command" "$(tool Monitor '{"command":"node x.js","description":"d"}')" 'has not approved'

echo "== only an explicit yes to Start? starts the run =="
for r in '{"answers":{"Start?":"stop"}}' '{"answers":{"Start?":"yes but not the emails"}}' '{"answers":{}}' '{"answers":{},"response":"yes"}' \
  '{"answers":{"Start?":"yes"},"afkTimeoutMs":60000}' '{"answers":{"Start?":"skip the last one"}}'; do
  answer "$r" >/dev/null; want deny "answer $r" "$(bash_ "$START")"
done
answer '{"answers":{"Is this a local stub?":"yes"}}' 'Is this a local stub?' >/dev/null
want deny "a yes to another question" "$(bash_ "$START")"
for r in yes Yes 'skip 4' 'skip 2, 4 and 5'; do
  answer "$(jq -cn --arg a "$r" '{answers:{"Start?":$a}}')" >/dev/null
  want allow "answer $r" "$(bash_ "$START")"
  answer '{"answers":{"Start?":"stop"}}' >/dev/null
done
want deny "two questions in the Start? dialog" "$(tool AskUserQuestion '{"questions":[{"question":"Start?"},{"question":"Which?"}]}')" 'one question'

yes_
for c in "$START" "node $SCR/run.mjs" "curl -X POST http://localhost:3000/api/bookings" "node --input-type=module -e 'await x()'" 'frobnicate --list' \
  'gh pr comment 7 --body "the route no longer calls deleteMany"' "gh pr comment 7 --body-file - <<'EOF'
The route no longer calls deleteMany.
EOF" "gh pr comment 7 --body \"\$(cat <<'EOF'
The route doesn't call \`deleteMany\` now.
EOF
)\"" "python3 - <<'EOF'
print(1)
EOF"; do sh_want allow "$c"; done
want allow "a browser script after the yes" "$(tool mcp__claude-in-chrome__javascript_tool '{"text":"fetch(1)"}')"

echo "== a yes ends with the run =="
POST_IT="gh pr comment 7 --body-file $SCR/report.md"
ask_start >/dev/null; want deny "a later Start? that the operator closes" "$(bash_ "$START")"
sh_want ask "$POST_IT" 'posts to the PR'
yes_; answer '{"answers":{"Go on?":"stop"}}' 'Go on?' >/dev/null; want deny "a stop to a later question" "$(bash_ "$START")"
sh_want ask "$POST_IT" 'posts to the PR'
sh_want deny "$POST_IT; $START" 'has not approved the test plan'
sh_want deny 'gh pr comment 7 --body "$(node x.js)"' 'has not approved the test plan'
yes_; call "$EXPAND" UserPromptExpansion '{"expansion_type":"slash_command","command_name":"review-toolkit:shakedown","command_args":"8"}' >/dev/null
want deny "the operator starts a new run" "$(bash_ "$START")"
yes_; call "$EXPAND" UserPromptExpansion '{"expansion_type":"slash_command","command_name":"other"}' >/dev/null; want allow "another command" "$(bash_ "$START")"
tool Skill '{"skill":"review-toolkit:shakedown"}' >/dev/null; want deny "Claude starts a new run" "$(bash_ "$START")"
yes_; want deny "the first call of a resumed run" "$(call "$NEW_RUN" PreToolUse "$(jq -cn --arg c "$START" '{tool_name:"Bash",tool_input:{command:$c}}')")"
want deny "the next call of a resumed run" "$(bash_ "$START")"
yes_; SID=s-2; want deny "another session" "$(bash_ "$START")"; SID=s-1

echo "== a wipe is blocked after the yes too =="
yes_
for c in "psql -c 'DROP TABLE users'" "psql -c 'truncate users'" "psql -c 'DELETE FROM users'" "psql -c \"update users set a = 1\"" \
  "mongosh --eval 'db.users.deleteMany({})'" "mongosh --eval 'db.dropDatabase()'" "mongosh --eval 'db.users.remove({})'" \
  "mongosh --eval 'db.users.update({}, {\$set: {a: 1}}, {multi: true})'" 'redis-cli flushall' 'npx prisma migrate deploy' 'alembic -c a.ini upgrade head' \
  'docker compose down -v' 'docker compose -f docker-compose.dev.yml down -v' 'docker-compose -p app --env-file .env down --volumes' 'docker --context x volume rm v' \
  'npm run db:seed' 'yarn workspace api seed' 'yarn workspace api run reset' 'yarn workspaces foreach -A --include api run seed' "echo 'DROP TABLE x' | psql" "psql <<'EOF'
drop table x;
EOF" "psql <<'EOF'
-- all of them
TRUNCATE users;
EOF" "bash -c 'redis-cli FLUSHDB'" 'echo $(redis-cli flushall)' 'echo $(( $(redis-cli flushall | wc -l) ))' "node -e 'Booking.deleteMany({})'" \
  "curl localhost:3000/graphql -d '{\"query\":\"mutation{deleteMany{n}}\"}'"; do
  sh_want deny "$c" 'No approval permits this'
done
printf 'const { Booking } = await boot()\nawait Booking\n  .deleteMany({})\n' > "$SCR/wipe.mjs"
printf 'DELETE\nFROM users;\n' > "$SCR/wipe.sql"
printf 'TRUNCATE users' > "$SCR/first.sql"; printf '%s\n' '-- all of them' 'TRUNCATE users, "bookings" CASCADE;' > "$SCR/later.sql"
printf '#!/bin/sh\nredis-cli flushall\n' > "$SCR/wipe"
BIN="$REPO/node_modules/.bin"; mkdir -p "$BIN" "$REPO/node_modules/jest/bin" "$REPO/test"; echo 'await run()' | tee "$REPO/test/clean.js" > "$REPO/src/a.spec.ts"
for c in "$BIN/tsx" "$BIN/vite-node" "$BIN/jest" "$REPO/node_modules/jest/bin/jest.js"; do printf '#!/usr/bin/env node\nrequire("../cli")\n' > "$c"; done
echo 'await Model.collection.drop()' > "$REPO/scripts/empty.js"; echo 'await run()' > "$REPO/scripts/reset.js"
for c in "node $SCR/wipe.mjs" "npx tsx $SCR/wipe.mjs" "FOO=1 timeout 9 node --import tsx $SCR/wipe.mjs --dry" "node -r $SCR/run.mjs $SCR/wipe.mjs" "psql -f $SCR/wipe.sql" "psql < $SCR/wipe.sql" \
  "psql -f $SCR/first.sql" "psql -f $SCR/later.sql" "$BIN/tsx $SCR/wipe.mjs" "./node_modules/.bin/vite-node $SCR/wipe.mjs" "node node_modules/.bin/tsx $SCR/wipe.mjs" \
  "yarn workspace api tsx $SCR/wipe.mjs" "$BIN/yarn workspace api seed" "cat $SCR/wipe.sql | psql" "$SCR/wipe" "bash $SCR/wipe" "cd $SCR && node wipe.mjs" "cd $SCR; node ./wipe.mjs" 'node scripts/reset.js' 'npm run clear' 'yarn clear' "npm --prefix $REPO run clear"; do
  sh_want deny "$c" 'No approval permits this'
done
want deny "a browser script that wipes" "$(tool mcp__claude-in-chrome__javascript_tool '{"text":"api.deleteMany({})"}')" 'No approval permits this'
sh_want allow "cat $SCR/wipe.mjs"
sh_want allow "grep -n deleteMany $SCR/wipe.mjs; node $SCR/run.mjs"
sh_want ask 'node scripts/missing.js' 'cannot find the script'
sh_want ask 'npm run missing' 'cannot find the package script'
sh_want ask 'yarn workspace api dev' 'cannot find the package script'
sh_want allow "./node_modules/.bin/tsx $SCR/run.mjs"
for c in "psql -c \"UPDATE bookings AS b SET status='x'\"" "psql -c \"update bookings b set status = 'x'\"" 'php artisan migrate' "node -e 'Booking.destroy({ where: {} })'" "node -e 'Booking.destroy({where: {status: 1}})'" \
  "node -e 'bookingRepo.clear()'" "node -e 'ds.getRepository(Booking).clear()'" "node -e 'repo.delete({})'" "node -e 'knex(\"bookings\").del()'" "python3 -c 'Booking.objects.all().delete()'"; do
  sh_want deny "$c" 'No approval permits this'
done
for l in "await prisma.\$executeRawUnsafe('TRUNCATE \"Booking\"')" 'await db.query("TRUNCATE \"Booking\"")' "await db.query('TRUNCATE ' + table)" 'await db.query(`DELETE FROM [bookings]`)' \
  'await Booking.truncate({ cascade: true })' 'await Booking.truncate(options)' 'await Booking.drop({ cascade: true })'; do
  echo "$l" > "$SCR/t.mjs"; want deny "$l" "$(bash_ "node $SCR/t.mjs")" 'No approval permits this'
done
echo "log(_.truncate(title, { length: 9 }), _.drop(rows, 2))" > "$SCR/t.mjs"; sh_want allow "node $SCR/t.mjs"
for c in "node -e 'sessionStorage.clear(); seen.clear()'" "node -e 'Booking.destroy({ where: { id } })'" "node -e 'redis.del(key); seen.delete(id)'"; do sh_want allow "$c"; done
for c in "mongosh \"\$URI\" --eval 'db.bookings.remove({status: \"old\"})'" "mongosh --eval 'db.bookings.remove({customerId: 5})'" "mongosh --eval 'db.bookings.remove({_id: {\$ne: null}})'" "node -e 'repo.delete({ status: 1 })'" "node -e 'repo.delete({ id: In(ids) })'" \
  "mongosh --eval 'db.a.aggregate([{\$out: \"users\"}])'" "mongosh --eval 'db.runCommand({drop: \"users\"})'" 'mysqladmin -f drop app' 'mysqladmin -h db -u root drop app' 'mongoimport --db app --drop --file a.json' "mysqlimport --delete app a.txt" \
  "redis-cli --scan | xargs redis-cli del" 'mysql -e "DELETE b FROM bookings b"' 'psql -c "DROP OWNED BY app"' 'bin/rails db:schema:load' 'npx supabase db reset' 'dotnet ef database drop' \
  "GIT_EXTERNAL_DIFF='node $SCR/wipe.mjs' git diff" "git -c alias.x='!node $SCR/wipe.mjs' x" "git bisect run node $SCR/wipe.mjs" \
  "mysql -v < $SCR/wipe.sql" "cat $SCR/wipe | bash -v" "bash -v < $SCR/wipe"; do
  sh_want deny "$c" 'No approval permits this'
done
for c in "mongosh --eval 'db.bookings.remove({_id: ObjectId(\"1\")})'" "node -e 'bookings.remove({ id })'" "node -e 'prisma.booking.delete({ where: { id } })'" "mongoimport --db app --file a.json" 'git -c core.quotepath=off diff' 'git commit -m "stop --exec=deleteMany in a dry run"'; do sh_want allow "$c"; done
sh_want ask "node -e 'bookings.remove({ bookingId: 1 })'" 'more than one row'
sh_want ask 'bash -e missing.sh' 'cannot find the script'

echo "== the script file of a database shell or of another launcher =="
echo 'Booking.delete_all' > "$SCR/wipe.rb"; cp "$SCR/wipe.rb" "$SCR/wipe.py"; mkdir -p "$REPO/cmd/clean"; echo 'db.Exec("DROP TABLE x")' | tee "$SCR/wipe.go" > "$REPO/cmd/clean/main.go"
for c in 'psql -f ~/scratch/wipe.sql' 'mysql < ~/scratch/wipe.sql' 'psql -f "$HOME/scratch/wipe.sql"' "psql -f$SCR/wipe.sql" "psql -c '\\i $SCR/wipe.sql'" "mysql -e 'source $SCR/wipe.sql'" "sqlite3 app.db '.read $SCR/wipe.sql'" \
  "bundle exec rails runner $SCR/wipe.rb" "bin/rails runner $SCR/wipe.rb" "uv run $SCR/wipe.py" "go run $SCR/wipe.go" 'go run ./cmd/clean' 'poetry run seed'; do
  sh_want deny "$c" 'No approval permits this'
done
for c in 'psql -f ~/missing.sql' 'psql -qf missing' 'mysql < ~/missing.sql' 'mongosh "$URL" ~/missing.js' 'psql -f "$F"' 'cat "$F" | psql' 'cd "$(git rev-parse --show-toplevel)" && psql "$URL" -f scripts/reset.sql' \
  'bundle exec rails runner missing.rb' 'bin/rails runner "$F"' 'uv run missing.py'; do
  sh_want ask "$c" 'cannot find the script'
done
for c in 'psql "$URL" -c "select source from bookings where id = 1"' 'mysql -f app -e "select 1"' 'psql < /dev/null' 'psql -f - <<< "select 1"' "kill 123" "cp $SCR/wipe.rb $SCR/b.rb; rm $SCR/b.rb" \
  'for f in a b; do ID=$(cat "$f"); curl -X DELETE "localhost:3000/api/$ID"; done'; do
  sh_want allow "$c"
done

for c in 'make fresh' 'make -C api test' 'just fresh' 'npx turbo run test' 'npx nx test api' './gradlew test'; do sh_want ask "$c" 'does not read'; done
sh_want deny 'make seed' 'No approval permits this'
sh_want allow 'curl -X POST localhost:3000/api/composer'
echo 'BEGIN { system("redis-cli flushall") }' > "$SCR/wipe.awk"
for c in "awk -f $SCR/wipe.awk" "awk -f$SCR/wipe.awk a.txt" "sed -nf $SCR/wipe.awk a.txt"; do sh_want deny "$c" 'No approval permits this'; done
sh_want ask 'awk -f missing.awk' 'cannot find the script'
sh_want allow "awk '{print > \"$SCR/out\"}' $SCR/wipe.sql"

echo "== a shell script is judged like typed commands =="
for l in 'npm test' 'npx jest' 'yarn seed' "cd $SCR && node wipe.mjs" 'echo "$(npx jest)"' '. ./more.sh'; do
  printf '#!/usr/bin/env bash\nset -euo pipefail\n%s\n' "$l" > "$SCR/run.sh"; printf 'echo go\n%s\n' "$l" > "$SCR/plain"; chmod +x "$SCR/run.sh" "$SCR/plain"
  printf 'npx jest\n' > "$REPO/more.sh"
  for c in "bash $SCR/run.sh" "$SCR/run.sh" "$SCR/plain" "timeout 9 $SCR/run.sh" "bash -x $SCR/run.sh" ". $SCR/plain" "bash < $SCR/run.sh" "cat $SCR/run.sh | bash" "eval \"\$(cat $SCR/plain)\""; do
    want deny "$c with $l" "$(bash_ "$c")" 'No approval permits this'
  done
done
cat > "$SCR/run.sh" <<'EOF'
#!/usr/bin/env bash
# the customer's view
set -euo pipefail
BASE="${1:-http://localhost:3000}"
check() { curl -s -o /dev/null -w '%{http_code}' "$BASE/api/$1"; }
for i in 1 2 3; do
  curl -s -X POST "$BASE/api/bookings" -H 'content-type: application/json' -d "{\"name\":\"QA $i\"}" | jq -r .id &
done
wait
if [ "$(check 1)" = 200 ]; then echo ok; else echo "no"; fi
EOF
for c in "bash $SCR/run.sh" "$SCR/run.sh http://localhost:4000" "bash $SCR/run.sh http://localhost:4000"; do sh_want allow "$c"; done
sh_want deny "bash $SCR/run.sh npx jest" 'No approval permits this'
yes 'echo ok' | head -n 9000 > "$SCR/long.sh"; sh_want ask "bash $SCR/long.sh" 'too large'

echo "== text that reaches a database shell or an interpreter indirectly =="
for c in "Q='TRUNCATE users'; psql \"\$URL\" -c \"\$Q\"" "export Q='DROP TABLE x'; psql -c \"\$Q\"" 'T=TRUNCATE; psql -c "$T users"' "Q='TRUNCATE users'; [ -n \"\$A\" ] || Q='SELECT 1'; psql -c \"\$Q\"" \
  "mongosh \"\$URI\" --eval \"\$(cat $SCR/wipe.mjs)\"" "psql -c \"\$(< $SCR/wipe.sql)\"" "Q=\$(head -n 9 $SCR/wipe.sql); psql -c \"\$Q\"" "S=$SCR; mongosh \"\$URI\" \"\$S/wipe.mjs\"" "F=$SCR/wipe.sql; psql < \"\$F\"" \
  'for t in users bookings; do echo "TRUNCATE TABLE $t;"; done | psql "$URL"' 'for t in users; do psql -c "DELETE FROM $t"; done' "for q in 'DROP TABLE x'; do psql -c \"\$q\"; done" "for f in $SCR/wipe.sql; do psql -f \"\$f\"; done" \
  "{ cat $SCR/wipe.sql; } | psql" "(cat $SCR/wipe.sql) 2>/dev/null | psql" "sed -n p $SCR/wipe.sql | psql" "cat $SCR/wi*.sql | psql" "cat $SCR/wipe.sql | grep -v x | psql" "if true; then cat $SCR/wipe.sql; fi | psql" \
  "cat $SCR/wipe.sql | while read -r l; do psql -c \"\$l\"; done" "while read -r l; do psql -c \"\$l\"; done < $SCR/wipe.sql" "cat $SCR/wipe.sql | (psql)" "read -r Q <<< 'DROP TABLE x'; psql -c \"\$Q\"" \
  "f() { echo 'DROP TABLE x'; }; f | psql" "psql <(cat $SCR/wipe.sql)"; do
  sh_want deny "$c" 'No approval permits this'
done
for c in "bash -c 'set -e
node $SCR/wipe.mjs'" "eval 'cd $SCR
npm run seed'" "bash -c '# go
node $SCR/wipe.mjs'" "bash -c \$'echo go\\nnode $SCR/wipe.mjs'" "bash -eu -o pipefail -c 'node $SCR/wipe.mjs'" "bash <<'EOF'
set -e
node $SCR/wipe.mjs
EOF" "echo 'node $SCR/wipe.mjs' | bash" "printf 'set -e\\nnode $SCR/wipe.mjs\\n' | sh" "bash <<< 'node $SCR/wipe.mjs'" "bash $SCR/wipe <<< 'echo go'" "C='node $SCR/wipe.mjs'; \$C" "C='node $SCR/wipe.mjs'; bash -c \"\$C\""; do
  sh_want deny "$c" 'No approval permits this'
done
echo 'query: DELETE FROM bookings WHERE id = 1' > "$SCR/server.log"
for c in "curl -X DELETE localhost:3000/api/1; tail -n 20 $SCR/server.log | grep -i delete | head" "S=$SCR; node \"\$S/run.mjs\"" "psql \"\$URL\" -c \"select 1 from users where id = '\$ID'\"" \
  "ID=\$(jq -r .id $SCR/login.json); '' ; curl -X POST \"localhost:3000/api/\$ID\"" "bash -c 'set -e
node $SCR/run.mjs'"; do
  sh_want allow "$c"
done

echo "== a script that loads the repo's test code =="
for l in "import { db } from '../repo/test/helpers'" "const s = require('./fixtures/bookings')" "await import('/x/src/a.spec.ts')" "const h = require(path.join(root, 'test/setup'))" "import x from './seed'"; do
  echo "$l" > "$SCR/t.mjs"; want deny "$l" "$(bash_ "node $SCR/t.mjs")" 'test code'
done
sh_want deny "node -e \"\$(cat $SCR/t.mjs)\"" 'test code'
for l in "import { Test } from '@nestjs/testing'" "import { chromium } from '@playwright/test'" "import t from 'node:test'" "await fetch('/api/tests/1')" "import { latest } from '../src/latest'" "import { S } from '../src/helpers/setup'"; do
  echo "$l" > "$SCR/t.mjs"; want allow "$l" "$(bash_ "node $SCR/t.mjs")"
done
for c in 'npx jest src/a.spec.ts' 'npm run t' './node_modules/.bin/jest' 'node node_modules/.bin/jest' 'node --inspect node_modules/jest/bin/jest.js a' 'yarn workspace api jest' \
  'bun test' 'bun --cwd api test src' 'php artisan test' 'deno test' 'python3 manage.py test' 'python3 -m unittest' 'bin/rails test' 'bin/rails test:system' 'mix test' 'dotnet test' 'vendor/bin/phpunit' 'node test/clean.js' 'npx tsx src/a.spec.ts'; do
  sh_want deny "$c" 'test code'
done
sh_want allow "curl -X POST localhost:3000/api -d 'name=swift test'"

echo "== the folders above a checkout do not count =="
APP="$T/test/app"; mkdir -p "$APP/.git" "$APP/src" "$APP/test" "$T/reset/.git"; echo 'await run()' > "$T/reset/server.js"
for l in "import { A } from '$APP/src/app.module'" "await import('file://$APP/src/app.module')" "import { A } from '../test/app/src/app.module'" "require(path.join('$APP', 'src/app.module'))"; do
  echo "$l" > "$SCR/t.mjs"; want allow "$l" "$(bash_ "node $SCR/t.mjs")"
done
for l in "import { db } from '$APP/test/helpers'" "import { db } from '../test/app/test/helpers'" "require(path.join('$APP', 'test/helpers'))" \
  "import { A } from '$APP/src/app.module'; import { db } from '$APP/test/helpers'"; do
  echo "$l" > "$SCR/t.mjs"; want deny "$l" "$(bash_ "node $SCR/t.mjs")" 'test code'
done
sh_want allow "node $T/reset/server.js"

echo "== edits, subagents and other skills =="
for m in closed yes; do
  if [ "$m" = yes ]; then yes_; else answer '{"answers":{"Start?":"stop"}}' >/dev/null; fi
  want allow "$m: a scratch file" "$(tool Write "$(jq -cn --arg p "$SCR/new/a.mjs" '{file_path:$p,content:"x"}')")"
  want ask "$m: a project file" "$(tool Edit "$(jq -cn --arg p "$REPO/src/a.ts" '{file_path:$p}')")"
  want ask "$m: a project file through a link" "$(tool Edit "$(jq -cn --arg p "$SCR/link/src/a.ts" '{file_path:$p}')")"
  want ask "$m: a path that leaves the scratch folder" "$(tool Write "$(jq -cn --arg p "$SCR/../repo/a.ts" '{file_path:$p}')")"
  want deny "$m: a subagent" "$(tool Agent '{"prompt":"p","description":"d"}')" 'subagent'
  want ask "$m: another skill" "$(tool Skill '{"skill":"run"}')"
done

echo "== an answer that the hook cannot read: its own prompt replaces the dialog, and a wipe stays blocked =="
ask_start >/dev/null; answer '"User has answered your questions"' >/dev/null
sh_want ask "$START" 'could not read the answer'
sh_want deny "node $SCR/wipe.mjs" 'No approval permits this'

echo "== input and install =="
# Exit code 2 blocks the call in each version of Claude Code. Another code blocks it only through onFailure.
want "error 2" "no session id" "$(call "$PRE" PreToolUse '{"session_id":null,"tool_name":"Bash","tool_input":{"command":"ls"}}')"
want "error 2" "no tool input" "$(call "$PRE" PreToolUse '{"tool_name":"Bash"}')"
mkdir "$T/bare"; ln -s "$(command -v bash)" "$T/bare/bash"
want "error 2" "no jq" "$(call "PATH='$T/bare'; $PRE" PreToolUse '{"tool_name":"Bash","tool_input":{"command":"ls"}}')"
ROOT_AS="$PLUGIN"; SID=s-3
want deny "CLAUDE_PLUGIN_ROOT is the plugin, not the skill" "$(bash_ "$START")" 'has not approved'
ROOT_AS="$T/none"
for c in "$PRE" "$NEW_RUN" "$POST" "$EXPAND"; do want "error 2" "a missing script" "$(call "$c" PreToolUse '{"tool_name":"Bash","tool_input":{"command":"ls"}}')"; done
[ "$(grep -c '^ *onFailure: block$' "$SKILL_DIR/SKILL.md")" = "$(grep -c '^ *- type: command$' "$SKILL_DIR/SKILL.md")" ] && ok || bad "a registered hook has no onFailure: block"

echo "shakedown-guard-selftest: $PASS passed, $FAIL failed"
exit $((FAIL > 0))
