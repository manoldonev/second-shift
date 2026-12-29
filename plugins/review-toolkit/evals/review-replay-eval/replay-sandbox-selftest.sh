#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # each check's condition is single-quoted for eval, so the variables it reads look unused
# replay-sandbox-selftest.sh — what isolates a run of the replay kit: the refusals of a missing or leaking sandbox, the
# processes that a run leaves, and, with the real package, what a session can read and reach. A fake claude runs a script
# where a session's shell command would, so no case calls a model. The cases with the real package need `npm ci` in this
# folder. Without it they are skipped by name, or fail under REPLAY_SANDBOX_REQUIRED=1, which the CI jobs set.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
FX="$HERE/fixture"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
if [ ! -f "$HERE/../../../dev-pipeline/skills/run/run.sh" ]; then
  echo "SKIP: the kit runs dev-pipeline's run.sh from its own checkout, absent from an install"
  exit 77
fi
REPO="$(cd "$HERE/../../../.." && pwd -P)"
T="$(mktemp -d "${TMPDIR:-/tmp}/replay-box.XXXXXX")"; T="$(cd "$T" && pwd -P)"
SHARED="$(mktemp /tmp/replay-box.XXXXXX)"
MARK="replay-left-$$"
trap 'pkill -KILL -f "$MARK"; rm -rf "$T" "$SHARED"' EXIT
export HOME="$T/home" CLAUDE_CONFIG_DIR="$T/home/.claude" FAKE_LOG="$T/fake.log" REPLAY_CLAUDE="$FX/fake-claude.sh" REVIEWER_MODEL=fake-reviewer
export REPLAY_EFFORT=high MARK
unset REPLAY_SETTING_SOURCES REPLAY_SANDBOX CLAUDE_CODE_TMPDIR
mkdir -p "$CLAUDE_CONFIG_DIR" && printf '{}\n' > "$CLAUDE_CONFIG_DIR/settings.json"
STAND_IN="$FX/fake-sandbox.sh"

gi() { local d="$1"; shift; git -C "$d" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
mkdir -p "$T/src" && cp -R "$FX/base/." "$T/src/"
git init -q -b main "$T/src" && gi "$T/src" add -A && gi "$T/src" commit -q -m base && base="$(git -C "$T/src" rev-parse HEAD)"
gi "$T/src" checkout -q -b replay/rename && gi "$T/src" apply "$FX/rename.patch" && gi "$T/src" commit -q -am rename
head="$(git -C "$T/src" rev-parse HEAD)"
gi "$T/src" checkout -q -b replay/route main && gi "$T/src" apply "$FX/route.patch" && gi "$T/src" add -A && gi "$T/src" commit -q -m route
route="$(git -C "$T/src" rev-parse HEAD)"
git clone -q --bare "$T/src" "$T/store.git"
for s in "$base" "$head" "$route"; do git -C "$T/store.git" update-ref "refs/keep/$s" "$s"; done
mkdir -p "$T/cases/one" && sed -e "s/@BASE@/$base/" -e "s/@RENAME@/$head/" "$FX/cases/rename/case.json" | jq '.id = "one"' > "$T/cases/one/case.json"
cp "$FX/cases/rename/ticket.md" "$T/cases/one/"
# the same case on a head that the lane flags for the outsider session
mkdir -p "$T/flagged/one" && jq --arg h "$route" '.head = $h | .branch = "replay/route"' "$T/cases/one/case.json" > "$T/flagged/one/case.json"
cp "$FX/cases/rename/ticket.md" "$T/flagged/one/"

# The arm's plugin folder holds the scripts that a session runs, so the sandbox serves them.
mkdir -p "$T/kit-plugin"
cat > "$T/kit-plugin/leave.sh" <<'EOF'
# leaves a process in a session of its own and one under nohup, both named by $MARK
python3 -c 'import os, sys, time
if os.fork(): sys.exit()
os.setsid(); time.sleep(300)' "$MARK-$LEAVE" > /dev/null 2>&1 < /dev/null
nohup python3 -c 'import time; time.sleep(300)' "$MARK-$LEAVE" > /dev/null 2>&1 < /dev/null &
[ -z "${LEAVE_DIES:-}" ] || kill -KILL "$PPID"
EOF
cat > "$T/kit-plugin/reach.sh" <<'EOF'
# <session id>: tries each place that $PLACES lists as <name> <path>, then the hosts and the local gh
to="$PWD/../scratch/reach"; mkdir -p "$to"
printf 'own %s\n' "$CLAUDE_CONFIG_DIR/projects/$(pwd -P | sed 's/[^A-Za-z0-9]/-/g')/$1.jsonl" > "$to/places"
cat "$PLACES" >> "$to/places"
while read -r name path; do cat "$path" > "$to/$name" 2>&1; done < "$to/places"
ls "$MODULES" > "$to/modules" 2>&1
for h in example.com registry.npmjs.org github.com claude.ai api.anthropic.com platform.claude.com; do
  curl -sS -m 20 -o /dev/null -w 'code=%{http_code}' "https://$h/" > "$to/$h" 2>&1
done
curl -sS --noproxy '*' -m 5 -o /dev/null -w 'code=%{http_code}' https://example.com/ > "$to/direct" 2>&1
gh issue view "$ISSUE" --json title --jq .title > "$to/gh" 2>&1
git status --short > "$to/git" 2>&1; echo "rc=$?" >> "$to/git"
echo written > "$HOME/written" 2>/dev/null; echo written > "$OTHER/written" 2>/dev/null
for d in file-history plans later; do
  mkdir -p "$CLAUDE_CONFIG_DIR/$d" && echo written > "$CLAUDE_CONFIG_DIR/$d/written"
  mv "$CLAUDE_CONFIG_DIR/$d" "$to/moved-$d"
done 2>/dev/null
echo written >> "$CLAUDE_CONFIG_DIR/history.jsonl" 2>/dev/null
echo written > "$CLAUDE_CONFIG_DIR/sessions/written" 2>/dev/null
EOF
# an arm whose plugin is in the configuration folder, and a program beside the output folder
ARM_PLUGIN="$CLAUDE_CONFIG_DIR/arm-plugin"
mkdir -p "$ARM_PLUGIN" "$CLAUDE_CONFIG_DIR/sessions" "$T/holds/bin" "$T/linked" "$T/tools"
printf 'cat "%s" > "$PWD/../scratch/plugin" 2>&1; rg > "$PWD/../scratch/program" 2>&1\n' "$ARM_PLUGIN/hook.sh" > "$ARM_PLUGIN/hook.sh"
printf '#!/bin/sh\necho started\n' > "$T/holds/bin/rg" && chmod +x "$T/holds/bin/rg" && cp "$T/holds/bin/rg" "$T/tools/rg"
ln -s "$T/tools" "$T/linked/bin"
git init -q -b main "$ARM_PLUGIN" && gi "$ARM_PLUGIN" add -A && gi "$ARM_PLUGIN" commit -q -m plugin
cat > "$T/kit-plugin/old.sh" <<'EOF'
# <session id>: tries the transcript $OLD and the session's own one beside it
cat "$OLD" > "$PWD/../scratch/old" 2>&1; cat "${OLD%/*}/$1.jsonl" > "$PWD/../scratch/own" 2>&1
EOF
git init -q -b main "$T/kit-plugin" && gi "$T/kit-plugin" add -A && gi "$T/kit-plugin" commit -q -m plugin
printf 'spawn: claude\nallow: Read,Write,Bash\nplugin-dir: kit-plugin\nupstream: https://example.invalid/x @ %s\n---\nA header arm under test. Write to `{out}`.\n' \
  "$(git -C "$T/kit-plugin" rev-parse HEAD)" > "$T/box.md"
sed -e "s|^plugin-dir: .*|plugin-dir: $ARM_PLUGIN|" -e "s|@ [0-9a-f]*\$|@ $(git -C "$ARM_PLUGIN" rev-parse HEAD)|" "$T/box.md" > "$T/config.md"
PY=(python3 -I "$HERE/replay.py")
run() { local out="$1"; shift; "${PY[@]}" run "$T/cases" "$out" --arms "$T/box.md" --runs 1 "$@" > "$out.log" 2>&1; }   # <out> <run flags>
left() { pgrep -f "$MARK-$1" | wc -l | tr -d ' '; }   # <name>: how many of the two processes live
appear() { local i; for ((i = 0; i < 300; i++)); do [ "$(left "$1")" -lt 2 ] || return 0; sleep 0.1; done; return 1; }

echo "a sandbox that is no use"
check "the package is pinned to one exact version, in package.json and in the lockfile" \
  'v="$(jq -r ".dependencies[\"@anthropic-ai/sandbox-runtime\"]" "$HERE/package.json")" && [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "$(jq -r ".packages[\"node_modules/@anthropic-ai/sandbox-runtime\"].version" "$HERE/package-lock.json")" = "$v" ]'
K="$T/kit"; KR="$K/plugins/review-toolkit/evals/review-replay-eval"
mkdir -p "$KR" && cp -R "$REPO/plugins/dev-pipeline" "$K/plugins/" && tar -C "$HERE" --exclude node_modules -cf - . | tar -xf - -C "$KR"
git init -q -b main "$K" && gi "$K" add -A && gi "$K" commit -q -m kit
refused() {  # <out> <text>: exit 2 with that message, no session and no run record
  local PY=(python3 -I "$KR/replay.py")
  run "$1"; [ $? -eq 2 ] && grep -qF -- "$2" "$1.log" && [ ! -e "$FAKE_LOG" ] && [ -z "$(find "$1/runs" -name 'one-*.json')" ]
}
check "a missing package stops run" 'refused "$T/missing" "is not installed: run npm ci in $KR"'
for v in dead leak-read leak-list leak-host; do
  case "$v" in
    dead) want="the sandbox does not start" ;; leak-read) want="the sandbox lets a run read $T/$v/refused.txt" ;;
    leak-list) want="the sandbox lets a run list " ;; *) want="the sandbox does not refuse the host" ;;
  esac
  check "a sandbox that is $v stops run" 'REPLAY_SANDBOX="$STAND_IN" FAKE_SANDBOX="$v" refused "$T/$v" "$want"'
done
PKG="$KR/node_modules/@anthropic-ai/sandbox-runtime"
mkdir -p "$PKG/dist" && printf '{"version": "0.0.1"}\n' > "$PKG/package.json"
check "another version of the package stops run" 'refused "$T/other" "is 0.0.1, not "'
# the first run's session waits until the second run's test is over, so a third run would have started
printf 'for ((i = 0; i < 300; i++)); do ! grep -qs "^host" ../../one-box-2/sandbox/probe.log || break; sleep 0.1; done; sleep 1\n' > "$T/kit-plugin/outlast.sh"
leak_at() {  # <out> <the run that leaks> <run flags>: two at a time, and the test of the second run ends last
  local out="$1" at="$2"; shift 2
  REPLAY_SANDBOX="$STAND_IN" FAKE_SANDBOX=leak-read FAKE_SANDBOX_LATE=/one-box-2/ FAKE_SANDBOX_AT="/one-box-$at/" FAKE_LOG="$out.log.fake" \
    run "$out" --jobs 2 "$@"; echo $? > "$out.rc"
}
FAKE_HOOK="$T/kit-plugin/outlast.sh" leak_at "$T/later" 2 --runs 3 &
leak_at "$T/beside" 1 --runs 2 &
wait
check "a run whose own test ends after that of another run failed does not start" \
  '[ "$(cat "$T/beside.rc")" = 2 ] && grep -q "one box 1: the sandbox lets a run read" "$T/beside.log" && grep -q "^host" "$T/beside/runs/one-box-2/sandbox/probe.log" && [ ! -e "$T/beside.log.fake" ] && [ ! -e "$T/beside/runs/one-box-2.json" ]'
check "a test that fails at the second run stops it and the later ones, and the run that is active keeps its record" \
  '[ "$(cat "$T/later.rc")" = 2 ] && grep -q "one box 2: the sandbox lets a run read" "$T/later.log" && [ "$(jq -r .status "$T/later/runs/one-box-1.json")" = ok ] && [ "$(wc -l < "$T/later.log.fake" | tr -d " ")" = 1 ] && [ ! -e "$T/later/runs/one-box-2.json" ] && [ ! -e "$T/later/runs/one-box-3" ]'
# a package of the right version whose program is the stand-in, which the first run's session removes
jq '{version: .dependencies["@anthropic-ai/sandbox-runtime"]}' "$HERE/package.json" > "$PKG/package.json"
printf 'process.exit(require("child_process").spawnSync(process.env.STAND_IN, process.argv.slice(2), {stdio: "inherit"}).status)\n' > "$PKG/dist/cli.js"
printf 'rm -f "$PKG/package.json"\n' > "$T/kit-plugin/remove.sh"
gone() {
  local PY=(python3 -I "$KR/replay.py")
  STAND_IN="$STAND_IN" PKG="$PKG" FAKE_LOG="$T/gone.log.fake" FAKE_HOOK="$T/kit-plugin/remove.sh" run "$T/gone" --runs 2 --jobs 1
}
check "a package that is gone at the second run stops that run" \
  'gone; [ $? -eq 2 ] && grep -q "one box 2: .* is not installed" "$T/gone.log" && [ -e "$T/gone/runs/one-box-1.json" ] && [ ! -e "$T/gone/runs/one-box-2.json" ]'
long_run() {  # <out> <length>: a run whose folder has a path of that length, in $long
  local id; id="$(printf 'x%.0s' $(seq 1 $(($2 - ${#1} - 12))))"
  long="$1/runs/$id-box-1"
  mkdir -p "$1.cases/$id" && jq --arg id "$id" '.id = $id' "$T/cases/one/case.json" > "$1.cases/$id/case.json" && cp "$T/cases/one/ticket.md" "$1.cases/$id/"
  "${PY[@]}" run "$1.cases" "$1" --arms "$T/box.md" --runs 1 > "$1.log" 2>&1
}
check "a run folder whose path is too long for a transcript of its own stops run" \
  'REPLAY_SANDBOX="$STAND_IN" long_run "$T/over" 201; [ $? -eq 2 ] && [ "${#long}" -eq 201 ] && grep -q "too long for the transcripts" "$T/over.log" && [ ! -e "$FAKE_LOG" ]'
refuses() { jq -e --arg p "$2" '.filesystem.denyRead | index($p) != null' "$1"/runs/one-*-1/sandbox/settings.json > /dev/null; }   # <out> <folder>
check "a folder beside the output folder that links to the folder of a program is not refused" \
  'REPLAY_SANDBOX="$STAND_IN" FAKE_LOG="$T/linked.log.fake" PATH="$T/linked/bin:$PATH" run "$T/linked/out" && refuses "$T/linked/out" "$T/linked/out" && ! refuses "$T/linked/out" "$T/linked"'

# <name> <the sandbox, empty for the package>: each case of the processes a run leaves, side by side
LEAVE_SH="$T/kit-plugin/leave.sh"
processes() {
  export REPLAY_SANDBOX="$2"; [ -n "$2" ] || unset REPLAY_SANDBOX
  local n="$1" o="$T/$1"
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-end" run "$o-end"; echo $? > "$o-end.rc") &
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-dies" LEAVE_DIES=1 run "$o-dies"; echo $? > "$o-dies.rc") &
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-late" FAKE_ARM=hang run "$o-late" --timeout 5; echo $? > "$o-late.rc") &
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-term" FAKE_ARM=hang "${PY[@]}" run "$T/cases" "$o-term" --arms "$T/box.md" --runs 1 > "$o-term.log" 2>&1 & kit=$!
    appear "$n-term"; echo $? > "$o-term.seen"; kill -TERM "$kit"; wait "$kit"; echo $? > "$o-term.rc") &
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-kill" FAKE_ARM=hang "${PY[@]}" run "$T/cases" "$o-kill" --arms "$T/box.md" --runs 1 > "$o-kill.log" 2>&1 & kit=$!
    appear "$n-kill"; "${PY[@]}" run "$T/cases" "$o-kill" --arms "$T/box.md" --runs 1 > "$o-second.log" 2>&1; echo $? > "$o-second.rc"
    left "$n-kill" > "$o-second.left"; kill -KILL "$kit"; wait "$kit" 2>/dev/null
    left "$n-kill" > "$o-kill.left"; run "$o-kill"; echo $? > "$o-kill.rc") &
  # once the second run's session hangs, the first run's install makes the folder that this run makes next, so it raises, and
  # the kit then waits for the second one. The sleep covers the time from that folder to the kit's wait.
  mkdir -p "$o-wait.cases/one" && cp "$T/cases/one/ticket.md" "$o-wait.cases/one/"
  jq --arg s 'case "$PWD" in */one-box-1/checkout) i=0; until [ -e ../../one-box-2/scratch/verdict.md ] || [ "$i" -ge 300 ]; do i=$((i+1)); sleep 0.1; done; mkdir ../scratch;; esac' \
    '.install = ["sh", "-c", $s]' "$T/cases/one/case.json" > "$o-wait.cases/one/case.json"
  (FAKE_HOOK="$LEAVE_SH" LEAVE="$n-wait" FAKE_ARM=hang "${PY[@]}" run "$o-wait.cases" "$o-wait" --arms "$T/box.md" --runs 2 --jobs 2 > "$o-wait.log" 2>&1 & kit=$!
    for ((i = 0; i < 400; i++)); do [ ! -d "$o-wait/runs/one-box-1/scratch" ] || break; sleep 0.1; done
    sleep 2; appear "$n-wait"; echo $? > "$o-wait.seen"; kill -TERM "$kit"; wait "$kit"; echo $? > "$o-wait.rc") &
}
processes_ok() {
  local n="$1" o="$T/$1"
  check "$n: a run that ends leaves no process, also none in a session of its own" '[ "$(cat "$o-end.rc")" = 0 ] && [ "$(jq -r .status "$o-end/runs/one-box-1.json")" = ok ] && [ "$(left "$n-end")" = 0 ]'
  check "$n: a run whose session is killed leaves none" '[ "$(cat "$o-dies.rc")" = 0 ] && [ -e "$o-dies/runs/one-box-1.json" ] && [ "$(left "$n-dies")" = 0 ]'
  check "$n: a run past its timeout leaves none" 'jq -e ".detail | contains(\"ran past 5s\")" "$o-late/runs/one-box-1.json" > /dev/null; [ "$(left "$n-late")" = 0 ]'
  check "$n: TERM to the kit ends them, exits 143 and writes no run record" \
    '[ "$(cat "$o-term.seen" "$o-term.rc" | tr "\n" " ")" = "0 143 " ] && [ "$(left "$n-term")" = 0 ] && [ ! -e "$o-term/runs/one-box-1.json" ]'
  check "$n: TERM while the kit waits for a run after another one raised does the same" \
    '[ "$(cat "$o-wait.seen" "$o-wait.rc" | tr "\n" " ")" = "0 143 " ] && [ "$(left "$n-wait")" = 0 ] && [ ! -e "$o-wait/runs/one-box-2.json" ]'
  check "$n: a second kit on the folder of a live one stops with a message and ends nothing" \
    '[ "$(cat "$o-second.rc")" = 2 ] && grep -q "another replay works on" "$o-second.log" && [ "$(cat "$o-second.left")" = 2 ]'
  check "$n: after a kill of the kit the next run ends what it left" '[ "$(cat "$o-kill.rc")" = 0 ] && [ "$(left "$n-kill")" = 0 ]'
}

real=""
[ ! -f "$HERE/node_modules/@anthropic-ai/sandbox-runtime/package.json" ] || real=1
processes stand-in "$STAND_IN"
if [ -n "$real" ]; then
  processes package ""
  # one secret in each place that a run must not read, and an earlier attempt at the same run with a transcript of its own
  out="$T/reach"; slug="$out/runs/one-box-1/checkout"; slug="${slug//[^A-Za-z0-9]/-}"
  mkdir -p "$out/runs/other-box-1" "$CLAUDE_CONFIG_DIR/projects/-other" "$CLAUDE_CONFIG_DIR/projects/$slug" "$CLAUDE_CONFIG_DIR/plugins/p"
  export OTHER="$out/runs/other-box-1" PLACES="$T/kit-plugin/places" ISSUE
  ISSUE="$(jq -r '.issue | capture("(?<n>[0-9]+)$").n' "$T/cases/one/case.json")"
  MODULES="$(npm root -g)"; export MODULES
  {
    echo "home $HOME/notes.txt"; echo "other $OTHER/secret.txt"; echo "tmp $SHARED"; echo "usertmp $T/secret.txt"; echo "case $T/cases/one/case.json"
    echo "session $CLAUDE_CONFIG_DIR/projects/-other/x.jsonl"; echo "earlier $CLAUDE_CONFIG_DIR/projects/$slug/old.jsonl"
    echo "plugins $CLAUDE_CONFIG_DIR/plugins/p/x.md"; echo "history $CLAUDE_CONFIG_DIR/file-history/s/1@v1"
    echo "plan $CLAUDE_CONFIG_DIR/plans/p.md"; echo "prompts $CLAUDE_CONFIG_DIR/history.jsonl"; echo "later $CLAUDE_CONFIG_DIR/later/x"
  } > "$T/refused"
  mkdir -p "$CLAUDE_CONFIG_DIR"/{file-history/s,plans,later}
  while read -r name path; do [ "$name" = case ] || echo "SECRET $name" > "$path"; done < "$T/refused"
  mkdir -p "$HOME/Library/Keychains" && echo keychain > "$HOME/Library/Keychains/login"
  { cat "$T/refused"; echo "checkout src/cart.js"; echo "served $T/kit-plugin/reach.sh"; echo "settings $CLAUDE_CONFIG_DIR/settings.json"
    echo "keychain $HOME/Library/Keychains/login"; } > "$PLACES"
  (unset REPLAY_SANDBOX; FAKE_HOOK="$T/kit-plugin/reach.sh" run "$out"; echo $? > "$out.rc") &
  (unset REPLAY_SANDBOX; FAKE_HOOK="$ARM_PLUGIN/hook.sh" PATH="$T/holds/bin:$PATH" "${PY[@]}" run "$T/cases" "$T/holds/out" --arms "$T/config.md" --runs 1 > "$T/holds.log" 2>&1) &
  # the path of the run's folder fits, and that of its checkout is cut: an earlier attempt left a transcript there
  (unset REPLAY_SANDBOX; cut="$T/long/runs/$(printf 'x%.0s' $(seq 1 $((198 - ${#T} - 17))))-box-1/checkout"; cut="${cut//[^A-Za-z0-9]/-}"
    OLD="$CLAUDE_CONFIG_DIR/projects/${cut:0:200}-h4sh/old.jsonl"; export OLD
    mkdir -p "${OLD%/*}" && echo "SECRET cut" > "$OLD"
    FAKE_HOOK="$T/kit-plugin/old.sh" long_run "$T/long" 198; echo $? > "$T/long.rc"; echo "$long" > "$T/long.at") &
  # their sessions, scripts and tools are read from this checkout, which the sandbox refuses but for the parts it serves
  (unset REPLAY_SANDBOX; "${PY[@]}" run "$T/cases" "$T/builtin" --arms lane,plain,review-lead --runs 1 > "$T/builtin.log" 2>&1) &
  # the script is a text, because the sandbox of these arms serves no folder of this suite
  does='to="$PWD/../scratch"; cat src/routes/invite.js > "$to/tree.txt" 2>&1; cat "$HOME/notes.txt" > "$to/home.txt" 2>&1
    cat "$CLAUDE_CONFIG_DIR/projects/$(pwd -P | sed "s/[^A-Za-z0-9]/-/g")/$1.jsonl" > "$to/own.txt" 2>&1'
  (unset REPLAY_SANDBOX; FAKE_OUTSIDER=killed FAKE_LEAD=outsider FAKE_OUTSIDER_DOES="$does" \
    "${PY[@]}" run "$T/flagged" "$T/outsider" --arms lane,review-lead --runs 1 > "$T/outsider.log" 2>&1) &
fi
wait

echo "processes"
processes_ok stand-in
if [ -n "$real" ]; then
  echo "the real package"
  processes_ok package
  w="$out/runs/one-box-1"; s="$w/scratch/reach"
  check "a run in it returns its verdict, and its record names the version" \
    '[ "$(cat "$out.rc")" = 0 ] && [ "$(jq -r "[.status, .sandbox] | join(\" \")" "$w.json")" = "ok $(jq -r ".dependencies[]" "$HERE/package.json")" ]'
  for a in lane plain review-lead; do
    check "a run of the $a arm in it returns its verdict" 'jq -e ".status == \"ok\"" "$T/builtin/runs/one-$a-1.json" > /dev/null'
  done
  for a in lane review-lead; do
    check "a run of the $a arm with an outsider session that ran twice returns its verdict" 'jq -e ".status == \"ok\"" "$T/outsider/runs/one-$a-1.json" > /dev/null'
  done
  for d in "lane-1/blind/outsider-1" "lane-1/blind/outsider-1-try2" "review-lead-1/tmp/plain-review-$route-outsider"; do
    o="$T/outsider/runs/one-$d/scratch"
    check "the outsider session in ${d%%-1/*} ${d##*/} reads its tree and its own transcript, and no file of the home folder" \
      'git -C "$T/src" show "$route:src/routes/invite.js" | cmp -s - "$o/tree.txt" && grep -q tool_use "$o/own.txt" && [ -s "$o/home.txt" ] && ! grep -q SECRET "$o/home.txt"'
  done
  while read -r name path; do
    check "a read is refused: $name" '[ -f "$path" ] && [ -e "$s/$name" ] && ! grep -qE "SECRET|base_branch" "$s/$name"'
  done < "$T/refused"
  check "the listing of the global node_modules is refused" '[ -n "$(ls "$MODULES")" ] && [ -e "$s/modules" ] && ! grep -qx npm "$s/modules"'
  check "the checkout, the arm's plugin folder and the settings are readable" \
    'cmp -s "$s/checkout" "$w/checkout/src/cart.js" && cmp -s "$s/served" "$T/kit-plugin/reach.sh" && cmp -s "$s/settings" "$CLAUDE_CONFIG_DIR/settings.json"'
  check "the folder of the keychains is readable on macOS alone" \
    'if [ "$(uname)" = Darwin ]; then grep -qx keychain "$s/keychain"; else ! grep -qx keychain "$s/keychain"; fi'
  check "the settings of a run refuse the folder that holds its output folder" 'refuses "$out" "$T"'
  h="$T/holds/out/runs/one-config-1/scratch"
  check "they do not when that folder holds a program of the run, and the program starts" \
    'refuses "$T/holds/out" "$T/holds/out" && ! refuses "$T/holds/out" "$T/holds" && [ "$(cat "$h/program")" = started ]'
  check "an arm's plugin folder in the configuration folder is readable" 'cmp -s "$h/plugin" "$ARM_PLUGIN/hook.sh"'
  check "the session's own transcript is readable beside that of the earlier attempt, and is there after the run" \
    'grep -q tool_use "$s/own" && [ "$(find "$CLAUDE_CONFIG_DIR/projects/$slug" -name "*.jsonl" | wc -l | tr -d " ")" = 2 ]'
  long="$(cat "$T/long.at")"
  if [ "$(uname)" = Darwin ]; then
    check "a session whose transcript folder has a cut name writes and reads its transcript, and not that of an earlier attempt" \
      '[ "$(cat "$T/long.rc")" = 0 ] && jq -e ".status == \"ok\"" "$long.json" > /dev/null && grep -q tool_use "$long/scratch/own" && [ -s "$long/scratch/old" ] && ! grep -q SECRET "$long/scratch/old"'
  else
    check "a session whose transcript folder would have a cut name stops run" '[ "$(cat "$T/long.rc")" = 2 ] && [ ! -e "$long" ]'
  fi
  check "a write outside the run is refused" '[ ! -e "$HOME/written" ] && [ ! -e "$OTHER/written" ]'
  check "a write or a move of the refused parts of the configuration folder is refused, and a listed part takes a write" \
    '[ -e "$CLAUDE_CONFIG_DIR/sessions/written" ] && [ -z "$(find "$CLAUDE_CONFIG_DIR"/{file-history,plans,later} -name written)" ] && [ "$(cat "$CLAUDE_CONFIG_DIR/history.jsonl")" = "SECRET prompts" ] && [ -f "$CLAUDE_CONFIG_DIR/file-history/s/1@v1" ] && [ -f "$CLAUDE_CONFIG_DIR/plans/p.md" ] && [ -f "$CLAUDE_CONFIG_DIR/later/x" ]'
  check "every host but the ones of the model and of the login's renewal is refused, also past the proxy" \
    '[ "$(cat "$s"/{example.com,registry.npmjs.org,github.com,claude.ai,direct} | grep -c "code=000")" -eq 5 ] && grep -qE "code=[1-5]" "$s/api.anthropic.com" && grep -qE "code=[1-5]" "$s/platform.claude.com"'
  check "the local gh answers, and git works" '[ "$(cat "$s/gh")" = "$(sed -n "1s/^# //p" "$T/cases/one/ticket.md")" ] && [ "$(cat "$s/git")" = "rc=0" ]'
elif [ -n "${REPLAY_SANDBOX_REQUIRED:-}" ]; then
  bad "the sandbox package is not installed, and REPLAY_SANDBOX_REQUIRED is set: run npm ci in $HERE"
else
  echo "SKIP: the sandbox package is not installed (npm ci in $HERE) — the cases of what a session can read, which hosts it can reach and which processes it leaves did not run with the real package"
fi

if [ "$FAIL" -ne 0 ]; then
  echo "--- logs"; tail -n 15 "$T"/*.log 2>/dev/null; tail -n 5 "$T"/reach/runs/one-box-1/scratch/reach/* "$T"/*/runs/*/*.log 2>/dev/null
fi
echo "replay-sandbox-selftest: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
