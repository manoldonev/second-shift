#!/usr/bin/env bash
# outsider-signals-selftest.sh — behavioral selftest for tools/outsider-signals.sh, against real git repos.
#
# INVARIANTS GUARDED: each kind of sign flags its file, on an added or a removed line, and on the path alone; docs, tests
# and lock files never flag; the machine's git config never changes the result; a diff that cannot be read is exit 2,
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

echo "outsider-signals-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
