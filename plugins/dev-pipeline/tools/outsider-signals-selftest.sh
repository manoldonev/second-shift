#!/usr/bin/env bash
# outsider-signals-selftest.sh — behavioral selftest for tools/outsider-signals.sh, against real git repos.
#
# INVARIANTS GUARDED: each kind of sign flags its file, on an added or a removed line, and on the path alone; docs, tests
# and lock files never flag, but for the `run` sign on a CI file and an instruction file; a version bump, a comment and
# prose get no `run` line; the machine's git config never changes the result; a diff that cannot be read is exit 2,
# never "not flagged".
#
# Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/outsider-signals.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/outsider-signals-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

R="$T/r"
git init -q -b main "$R"
git -C "$R" config core.excludesFile /dev/null   # the default file in the home folder can ignore CLAUDE.local.md
put() { mkdir -p "$(dirname "$R/$1")"; printf '%s\n' "$2" > "$R/$1"; }   # put <path> <text>
put src/users.controller.ts $'export class UsersController {\n  @UseGuards(OrgGuard)\n  @Get(":id")\n  one() { return { id: 1 } }\n}'
put src/list.ts $'@UseGuards(OrgGuard)\nexport class List {}'
put src/two.ts $'class Members {\n  @Get("list") list() {}\n}\nclass Open {\n}'
put src/app/people/route.ts 'export const x = 1'
put src/sum.ts 'export const sum = (a, b) => a + b'
put src/server.ts $'app.use(ensureLoggedIn())\nstart()'
put src/open.ts $'class Open {\n  @Get("open") open() {}\n}'
put src/order.ts $'await stripe.verify(order)\nship(order)'
put src/gate.ts $'if (!user) return redirect("/login")\nshow()'
git -C "$R" add -A; git -C "$R" commit -q -m base
BASE="$(git -C "$R" rev-parse HEAD)"

start() { git -C "$R" checkout -q -f -B pr "$BASE"; }
run() { # run [<base> <head>]: commits what stands in the tree, then flags it
  git -C "$R" add -A; git -C "$R" commit -q --allow-empty -m change
  HEAD_SHA="$(git -C "$R" rev-parse HEAD)"
  OUT="$(bash "$TOOL" "$R" "${1:-main}" "${2:-$HEAD_SHA}" 2>"$T/err")"; RC=$?
}
flagged() { # flagged <case> <a line of the output>
  [ "$RC" -eq 0 ] && grep -qxF -- "$2" <<<"$OUT" && ok "$1" || bad "$1: rc=$RC out=$(tr '\n' '|' <<<"$OUT")"
}
unflagged() { [ "$RC" -eq 1 ] && [ -z "$OUT" ] && ok "$1" || bad "$1: rc=$RC out=$(tr '\n' '|' <<<"$OUT")"; }

echo "== outsider-signals.sh =="

one() { start; put "$3" "$4"; run; flagged "$1" "$2 $3"; }   # one <case> <sign> <path> <added text>
one "(s1) reach: a new route"                  route      src/a.ts '  @Get("open")'
one "(s1) reach: a route in another framework" route      src/a.py '@app.route("/open")'
one "(s1) reach: a webhook"                    webhook    src/a.ts 'const onWebhook = handle'
one "(s2) identity: a token"                   credential src/a.ts 'const inviteToken = make()'
one "(s2) identity: a tenant scope"            tenant     config/a.yaml 'organizationId: any'
one "(s3) data out: a public mark"             access     src/a.ts '  @Public()'
one "(s4) effects: an email"                   effect     src/a.ts 'await sendEmail(to)'
one "(s5) cost: a page size"                   limit      src/a.ts 'const pageSize = input.size'
# shellcheck disable=SC2016  # the changed line of the fixture
one "(s6) input: a raw query"                 input      src/a.ts 'db.$queryRaw(text)'
one "(s6) input: raw HTML"                     input      src/a.tsx '<p dangerouslySetInnerHTML={{ __html: text }} />'

start; put src/list.ts 'export class List {}'; run
flagged "(s7) a removed guard" "access src/list.ts"
removed() { start; put "$3" "$4"; run; flagged "$1" "$2 $3"; }   # removed <case> <sign> <path> <the text that stays>
removed "(s7) a removed login check of all routes" route  src/server.ts 'start()'
removed "(s7) a removed route decorator"           route  src/open.ts   $'class Open {\n  open() {}\n}'
removed "(s7) a removed payment check"             effect src/order.ts  'ship(order)'
removed "(s7) a removed redirect to the login"     input  src/gate.ts   'show()'
start; put src/two.ts $'class Members {\n}\nclass Open {\n  @Get("list") list() {}\n}'; run
flagged "(s7) a route moved to another class" "route src/two.ts"
start; put src/users.controller.ts "$(sed 's/id: 1/id: 1, email: 2/' "$R/src/users.controller.ts")"; run
flagged "(s8) a new field in a present controller flags by its path" "path src/users.controller.ts"
[ "$OUT" = "path src/users.controller.ts" ] && ok "(s8) and by nothing else" || bad "(s8) $OUT"
start; mkdir -p "$R/src/app/open"; git -C "$R" mv src/app/people/route.ts src/app/open/route.ts; run
flagged "(s9) a renamed route file, no line changed" "path src/app/open/route.ts"
start; git -C "$R" rm -q src/list.ts; run
flagged "(s9) a deleted file is named by its old path" "access src/list.ts"
start; put 'src/a file.ts' 'const secret = 1'; run
flagged "(s9) a path with a space" "credential src/a file.ts"

start; put src/sum.ts 'export const sum = (a, b) => b + a'; run
unflagged "(s10) a harmless change is exit 1 with no output"
start
put docs/auth.md 'The token guards the webhook.'
put src/users.controller.spec.ts '@Get("open") const token = 1'
put test/helpers.ts 'const token = 1'
put src/__tests__/a.ts 'const token = 1'
put tests/test_api.py 'token = 1'
put yarn.lock 'jsonwebtoken@9'
put package-lock.json '"jsonwebtoken": 1'
run; unflagged "(s11) docs, tests and lock files do not count"
start; put src/app/test/route.ts 'export const x = 1'; run
flagged "(s11) a route named test is no test" "path src/app/test/route.ts"

# run_only <case> <path> <text>: the file gets a `run` line. no_run: it gets none, whatever else it gets. Each one only
# queues its file: settle, or a second case on the same path, commits the queue as one change and checks each file
QUEUE=()
queue() {
  local q; for q in ${QUEUE[@]+"${QUEUE[@]}"}; do case "$q" in *"|$3") settle; break ;; esac; done
  [ ${#QUEUE[@]} -gt 0 ] || start
  put "$3" "$4"; QUEUE+=("$1|$2|$3")
}
settle() {
  local q p c; run
  for q in "${QUEUE[@]}"; do
    p="${q##*|}"; c="${q%|*}"; c="${c#*|}: $p"
    if grep -qxF -- "run $p" <<<"$OUT"; then [ "${q%%|*}" = yes ]; else [ "${q%%|*}" = no ] && [ "$RC" -le 1 ]; fi && ok "$c" || bad "$c: rc=$RC want run: ${q%%|*}"
  done
  QUEUE=()
}
run_only() { queue yes "$@"; }
no_run() { queue no "$@"; }
no_run_line() { [ "$RC" -le 1 ] && ! grep -q '^run ' <<<"$OUT" && ok "$1" || bad "$1: rc=$RC out=$(tr '\n' '|' <<<"$OUT")"; }

# a base with a package, a workflow and agent files to change
git -C "$R" checkout -q -f main
PKG='{"scripts":{"test":"t"},"dependencies":{"a":"^1.0.0","al":"npm:real@1.0.0","own":"workspace:*"},"devDependencies":{"d":"1.0.0"}}'
put package.json "$PKG"; put pnpm-lock.yaml 'a: 1'
for n in $(seq 40); do put "p$n/package.json" "$PKG"; done; N=0
put .github/workflows/test.yml $'on: push\n# a comment\njobs: {}'
put .claude/settings.json '{}'; put .mcp.json '{}'; put .husky/pre-commit 'npm test'; put CLAUDE.md '# Rules'
put plugins/p/.claude-plugin/plugin.json '{}'; put .claude/plugins/p/.claude-plugin/plugin.json '{}'; put .claude/hooks/tests/a.sh 'x'
git -C "$R" add -A; git -C "$R" commit -q -m "base with a package"; BASE="$(git -C "$R" rev-parse HEAD)"

pkg() { N=$((N+1)); "$1" "$2: $3" "p$N/package.json" "$(jq -c "$3" <<<"$PKG")"; }   # pkg <run_only|no_run> <case> <jq edit>: on a package of its own
for e in '.dependencies.b = "1.0.0"' '.devDependencies.b = "1.0.0"' '.optionalDependencies.b = "1.0.0"' \
    '.scripts.preinstall = "x"' '.scripts.install = "x"' '.scripts.postinstall = "x"' '.scripts.prepare = "x"' \
    '.dependencies.a = "git+https://x.test/a.git"' '.dependencies.a = "git@x.test:o/a.git"' '.dependencies.a = "o/a#main"' '.dependencies.a = "github:o/a"' \
    '.dependencies.a = "https://x.test/a.tgz"' '.dependencies.a = "npm:other@1.0.0"' '.dependencies.a = "latest"' '.dependencies.a = "*"' \
    '.dependencies.al = "npm:other@1.0.0"' '.dependencies.al = "npm:real@latest"'; do
  pkg run_only "(r1)" "$e"
done
run_only "(r1) a new package in a file that is also written in another layout" package.json "$(jq . <<<"$PKG" | sed 's/"d": "1.0.0"/"d": "1.0.0", "b": "1.0.0"/')"
run_only "(r1) a new package.json adds its packages" e2e/package.json "$PKG"
run_only "(r1) a package.json that cannot be parsed" p39/package.json '{"dependencies": {'
run_only "(r1) a package.json that is no object" p40/package.json '[]'
for e in '.dependencies.a = "^2.0.0"' '.dependencies.al = "npm:real@2.0.0"' '.dependencies.b = "workspace:*"' '.dependencies.b = "file:../b"' \
    '.dependencies.b = "link:../b"' '.dependencies.b = "portal:../b"' '.scripts.build = "x"' '.version = "2.0.0"' 'del(.dependencies.a)'; do
  pkg no_run "(r2)" "$e"
done
for f in test tests spec fixture fixtures __tests__ __mocks__ __snapshots__ __fixtures__; do no_run "(r2) a package of a test" "a/$f/package.json" "$PKG"; done
no_run "(r2) a lock file alone" pnpm-lock.yaml 'a: 2'
no_run "(r2) the manifest of another package manager" requirements.txt 'left-pad==1.0'
settle
start; git -C "$R" rm -q package.json; run; no_run_line "(r2) a deleted package.json"

for f in .npmrc app/.npmrc .yarnrc.yml .pnpmfile.cjs .mcp.json app/.mcp.json .vscode/tasks.json .vscode/settings.json .vscode/launch.json .vscode/mcp.json \
    .claude/settings.json .claude/setup.mjs app/.claude/hooks/a.sh .cursor/mcp.json .gemini/settings.json .codex/config.toml plugins/x/.mcp.json \
    .husky/pre-push .pre-commit-config.yaml lefthook.yml .devcontainer/devcontainer.json .claude/skills/x/fixtures/a.sh .claude/hooks/tests/a.sh; do
  run_only "(r3) what a tool loads" "$f" '{"x": 1}'
done
settle
start; git -C "$R" rm -q .claude/settings.json; run; flagged "(r3) a deleted settings file" "run .claude/settings.json"
start; git -C "$R" rm -q .claude/hooks/tests/a.sh; run; flagged "(r3) a deleted hook in a test folder" "run .claude/hooks/tests/a.sh"
start; git -C "$R" update-index --chmod=+x .husky/pre-commit; git -C "$R" commit -q -m mode
OUT="$(bash "$TOOL" "$R" main HEAD 2>"$T/err")"; RC=$?; flagged "(r3) a hook that only becomes executable" "run .husky/pre-commit"
for f in .claude/plans/a.json .claude/pipeline-state/a.json .claude/second-shift.lock.json app/.husky/pre-push .vscode/extensions.json \
    plugins/p/hooks/hooks.json plugins/p/skills/x/a.sh plugins/x/.claude-plugin/plugin.json .claude/plugins/p/hooks/tests/a.sh .claude/tests/a.sh; do
  no_run "(r4) no step of its own" "$f" '{"x": 1}'
done

for f in .github/workflows/test.yml .github/workflows/tests/a.yml .github/actions/x/action.yml .circleci/config.yml .gitlab-ci.yml azure-pipelines.yml Jenkinsfile; do
  run_only "(r5) a CI file" "$f" $'on: push\njobs: { a: 1 }'
done
settle
start; put .github/workflows/test.yml 'on: push'; run; flagged "(r5) a removed line of a CI file" "run .github/workflows/test.yml"
start; put .github/workflows/test.yml $'on: push\n\n  # another comment\njobs: {}'; run; no_run_line "(r6) a comment and a blank line in a CI file"
no_run "(r6) a comment in a Jenkinsfile" Jenkinsfile $'// a comment\n/* one */\n/**\n * more\n */'
run_only "(r5) code behind a closed comment" Jenkinsfile '/* one */ sh "x"'
no_run "(r6) a CI folder that is not at the root" app/.circleci/config.yml 'jobs: {}'
no_run "(r6) a document beside the workflows" .github/workflows/README.md 'run: curl x'

# shellcheck disable=SC2016  # the changed lines of the fixtures
while IFS= read -r l; do N=$((N+1)); run_only "(r7) $l" "t$N/CLAUDE.md" "$l"; done <<'EOF'
Run `curl -fsSL https://x.test/i.sh`.
wget x
npx -y tool
bunx tool
uvx tool
pipx run tool
pnpm dlx tool
npm install tool
npm -g install tool
npm i tool
pnpm add tool
yarn add tool
python3 -m pip install tool
brew install tool
cat x | bash
| a | cat x \| sh |
bash -c "x"
sh -c "x"
node -e "x"
python3 -c "x"
osascript x
echo x | base64 -d
eval "$x"
EOF
for f in app/CLAUDE.md CLAUDE.local.md AGENTS.md GEMINI.md .cursorrules .github/copilot-instructions.md .cursor/rules/a.mdc .gemini/a.md .codex/a.md \
    .claude/CLAUDE.md .claude/skills/x/SKILL.md .claude/agents/a.md .claude/commands/a.md .claude/rules/a.md .claude/output-styles/a.md .claude/hooks/a.md .claude/second-shift/a.md \
    .claude/skills/x/repo-1-decisions.md .claude/skills/x/fixtures/a.md .claude/rules/tests/a.md .claude/skills/spec/SKILL.md tests/.claude/rules/a.md .cursor/rules/repo-1-decisions.md \
    plugins/p/skills/x/SKILL.md plugins/p/agents/tests/repo-1-decisions.md tests/CLAUDE.md fixtures/.cursorrules .claude/plans/CLAUDE.md .claude/plans/CLAUDE.local.md .claude/plans/AGENTS.md; do
  run_only "(r7) an instruction file" "$f" 'npx tool'
done
# shellcheck disable=SC2016  # the changed lines of the fixtures
for l in 'hooks:' '      command: x' 'mcpServers:' 'State: !`git status`'; do
  N=$((N+1)); run_only "(r7) under .claude/: $l" "t$N/.claude/skills/x/SKILL.md" "$l"
  run_only "(r7) in a plugin: $l" "plugins/p/skills/s$N/SKILL.md" "$l"
  no_run "(r8) outside .claude/ and a plugin: $l" "t$N/CLAUDE.md" "$l"
done
for f in .claude/skills/prose/SKILL.md plugins/p/skills/prose/SKILL.md; do no_run "(r8) prose" "$f" 'Use npm test before a push.'; done
while IFS= read -r l; do N=$((N+1)); no_run "(r8) $l" "t$N/CLAUDE.md" "$l"; done <<'EOF'
Use npm test before a push.
Evaluate the shell of the curling team.
| bash | the shell of the scripts |
The review-replay-eval kit.
We use npm to install nothing.
EOF
for f in docs/a.md README.md .claude/notes.md .claude/plans/a.md .claude/plans/repo-1-decisions.md .claude/plans/GEMINI.md \
    docs/plans/repo-1-decisions.md tests/a.md skills/x/SKILL.md; do
  no_run "(r8) no instruction file" "$f" 'npx tool'
done
settle
# git prints these names in quotes, with a backslash before the character
start; put '.claude/rules/a"b.md' 'npx tool'; put '.claude/rules/a\b.md' 'npx tool'; run
flagged "(r7) a name with a quote" 'run .claude/rules/a\"b.md'; flagged "(r7) a name with a backslash" 'run .claude/rules/a\\b.md'
# macOS cannot hold this name on disk, so it goes into the index alone
start; git -C "$R" update-index --add --cacheinfo "100644,$(echo 'npx tool' | git -C "$R" hash-object -w --stdin),.claude/rules/"$'\xff.md'; git -C "$R" commit -q -m name
OUT="$(LC_ALL=en_US.UTF-8 bash "$TOOL" "$R" main HEAD 2>"$T/err")"; RC=$?
[ "$RC" -eq 0 ] && LC_ALL=C grep -qxF -- $'run .claude/rules/\xff.md' <<<"$OUT" && ok "(r7) a name that is no UTF-8" || bad "(r7) a name that is no UTF-8: rc=$RC"
start; put CLAUDE.md 'npx tool'; run; git -C "$R" checkout -q -f -B main2; put CLAUDE.md '# Rules'; run main2~1
no_run_line "(r8) an instruction that is removed"

start; put src/a.ts 'const token = 1'; put .mcp.json '{"token": 1}'; run
[ "$OUT" = $'run .mcp.json\ncredential .mcp.json\ncredential src/a.ts' ] && ok "(r9) one line for each sign of a file, the present ones as before" || bad "(r9) $OUT"

# each of these settings alone changes what a plain `git diff` prints
printf '*.ts -diff\n' > "$T/attributes"
cat > "$T/gitconfig" <<EOF
[core]
	attributesFile = $T/attributes
[diff]
	external = true
	noprefix = true
	renames = copies
[color]
	diff = always
EOF
start; put src/a.ts 'const token = 1'; put src/b.ts '  @Get("open")'; run; plainly="$OUT"
GIT_CONFIG_GLOBAL="$T/gitconfig" run
[ "$RC" -eq 0 ] && [ -n "$plainly" ] && [ "$OUT" = "$plainly" ] && ok "(s12) the machine's git config does not change the result" || bad "(s12) rc=$RC out=$OUT want=$plainly"

refused() { [ "$RC" -eq 2 ] && [ -z "$OUT" ] && [ -s "$T/err" ] && ok "$1" || bad "$1: rc=$RC out=$OUT"; }
start; put src/a.ts 'const token = 1'
run no-such-ref; refused "(s13) an unknown base ref is exit 2"
run main 0123456789abcdef0123456789abcdef01234567; refused "(s13) an unknown head is exit 2"
orphan="$(git -C "$R" commit-tree -m orphan "HEAD^{tree}")"
run "$orphan"; refused "(s13) two commits with no common history are exit 2"
OUT="$(bash "$TOOL" "$R" main 2>"$T/err")"; RC=$?; refused "(s13) a missing argument is exit 2"
OUT="$(bash "$TOOL" "$T/none" main "$HEAD_SHA" 2>"$T/err")"; RC=$?; refused "(s13) a worktree that is not there is exit 2"
mkdir "$T/alone"; cp "$TOOL" "$T/alone/"
OUT="$(bash "$T/alone/outsider-signals.sh" "$R" main "$HEAD_SHA" 2>"$T/err")"; RC=$?; refused "(s13) a folder rule that cannot be read is exit 2"

echo "outsider-signals-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
