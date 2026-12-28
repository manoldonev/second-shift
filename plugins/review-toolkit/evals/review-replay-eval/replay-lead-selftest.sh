#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # each check's condition is single-quoted for eval, so the variables it reads look unused
# replay-lead-selftest.sh — the replay kit's review-lead arm, and what it shares with the other header arms: the served
# checkout, the reach scan and the tags. The fake claude's review-lead session runs the plain review, the join and the
# checker of the checkout under test. replay-selftest.sh and replay-arms-selftest.sh hold the rest of the kit.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
FX="$HERE/fixture"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
if [ ! -f "$HERE/../../../dev-pipeline/skills/run/run.sh" ]; then
  echo "SKIP: the kit runs dev-pipeline's scripts from its own checkout, absent from an install"
  exit 77
fi
REPO="$(cd "$HERE/../../../.." && pwd -P)"
T="$(mktemp -d "${TMPDIR:-/tmp}/replay-lead-selftest.XXXXXX")"
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT
export FAKE_LOG="$T/fake.calls" REPLAY_CLAUDE="$FX/fake-claude.sh" REVIEWER_MODEL=fake-reviewer JUDGE_MODEL=fake-judge
unset REPLAY_SETTING_SOURCES REPLAY_EFFORT CLAUDE_CODE_DISABLE_BACKGROUND_TASKS
export CLAUDE_CONFIG_DIR="$T/config" REPLAY_SANDBOX="$FX/fake-sandbox.sh"
mkdir -p "$CLAUDE_CONFIG_DIR" && printf '{"effortLevel": "high"}\n' > "$CLAUDE_CONFIG_DIR/settings.json"
: > "$FAKE_LOG"

gi() { local d="$1"; shift; git -C "$d" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
keep() { local s; for s in "${@:2}"; do git -C "$1" update-ref "refs/keep/$s" "$s"; done; }
g() { gi "$T/src" "$@"; }

# The discount case is a Jira repo's, with its record outside the plans dir that its config names; the rename case has
# neither a config nor a record.
mkdir -p "$T/src" && cp -R "$FX/base/." "$T/src/"
git init -q -b main "$T/src" && g add -A && g commit -q -m base
base="$(g rev-parse HEAD)"
g checkout -q -b replay/discount
mkdir -p "$T/src/docs/records" "$T/src/.claude/second-shift" && cp "$FX/record.md" "$T/src/docs/records/shop-7-decisions.md"
printf '## Sources\n\n- [web](https://github.com/acme/web.git)\n' > "$T/src/.claude/second-shift/qa-context.md"
printf '{"tracker": {"type": "jira", "keyPattern": "SHOP-[0-9]+"}, "paths": {"plansDir": "docs/other"}, "baseBranch": "main"}\n' > "$T/src/.claude/second-shift.config.json"
g add -A && g commit -q -m "docs: the decision record"
g apply "$FX/discount.patch" && g commit -q -am "feat: a flat discount"
discount="$(g rev-parse HEAD)"
g checkout -q -b replay/rename main && g apply "$FX/rename.patch" && g commit -q -am "refactor: rename"
rename="$(g rev-parse HEAD)"
git clone -q --bare "$T/src" "$T/store.git" && keep "$T/store.git" "$base" "$discount" "$rename"
git init -q -b main "$T/websrc" && printf 'web\n' > "$T/websrc/README.md" && gi "$T/websrc" add -A && gi "$T/websrc" commit -q -m web
webpin="$(git -C "$T/websrc" rev-parse HEAD)"
git clone -q --bare "$T/websrc" "$T/web.git" && keep "$T/web.git" "$webpin"
cp -R "$FX/cases" "$T/cases"
for f in "$T"/cases/*/case.json; do
  sed -i.bak -e "s/@BASE@/$base/" -e "s/@DISCOUNT@/$discount/" -e "s/@RENAME@/$rename/" -e "s/@WEB@/$webpin/" "$f" && rm "$f.bak"
done
edit() { jq "$2" "$T/cases/$1/case.json" > "$T/case.new" && mv "$T/case.new" "$T/cases/$1/case.json"; }   # <case> <jq filter>
edit discount '.record = "docs/records/shop-7-decisions.md" | .plans_dir = "docs/records" | .tags = ["naming", "layout", "comment"]'
edit rename '.tags = ["naming"]'
variant() {  # <name> <jq filter>: a copy of the discount case, as case <name> of its own case set $T/v-<name>
  mkdir -p "$T/v-$1/$1" && jq "$2 | .id = \"$1\"" "$T/cases/discount/case.json" > "$T/v-$1/$1/case.json" && cp "$T/cases/discount/ticket.md" "$T/v-$1/$1/"
}

# A repo that holds the three plugins, with an older commit whose blind prompt differs.
K="$T/kit"; KR="$K/plugins/review-toolkit/evals/review-replay-eval"
mkdir -p "$K/plugins" && cp -R "$REPO/plugins/dev-pipeline" "$REPO/plugins/review-toolkit" "$REPO/plugins/design-toolkit" "$K/plugins/"
git init -q -b main "$K" && gi "$K" add -A && gi "$K" commit -q -m today && today="$(git -C "$K" rev-parse HEAD)"
sed -i.bak 's|^You are acting as a reviewer|OLD PROMPT. You are acting as a reviewer|' "$K/plugins/dev-pipeline/skills/run/plain-review.md" \
  && rm "$K/plugins/dev-pipeline/skills/run/plain-review.md.bak"
gi "$K" commit -q -am old && old="$(git -C "$K" rev-parse HEAD)"
gi "$K" checkout -q -f -B main "$today"
PY=(python3 -I "$KR/replay.py")
lead() { "${PY[@]}" run "$T/cases" "$1" --arms review-lead "${@:2}"; }   # <out> <run flags>
one() { lead "$1" --runs 1 --only discount "${@:2}" > "$1.log" 2>&1; }   # <out> <run flags>: one run of the discount case

echo "refusal"
mkdir -p "$T/arms" && printf 'spawn: claude\n---\nA header arm under test. Write to `{out}`.\n' > "$T/arms/review-lead.md"
"${PY[@]}" run "$T/cases" "$T/no" --arms "$T/arms/review-lead.md" --runs 1 > "$T/refused.log" 2>&1; rc=$?
check "an arm file named review-lead is refused before any session" \
  '[ "$rc" -eq 2 ] && grep -q "takes the name of the built-in arm review-lead" "$T/refused.log" && [ ! -s "$FAKE_LOG" ]'

printf 'spawn: claude\nallow: Read,Write,Bash(gh *)\n---\nA header arm under test. Its ticket is issue #{issue}. Write to `{out}`.\n' > "$T/arms/candidate.md"
variant nopkg '.install = ["sh", "-c", "exit 3"]'
variant nobuild '.branch = "bad..name"'
cand() { "${PY[@]}" run "$1" "$2" --arms "$T/arms/candidate.md" --runs 1 > "$2.log" 2>&1; }   # <cases> <out>

# Each batch has an out of its own, so they run side by side.
CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1 lead "$T/new" --runs 2 --jobs 4 > "$T/new.log" 2>&1 & pids=("$!")
lead "$T/old" --runs 2 --jobs 4 --lane-at "$old" > "$T/old.log" 2>&1 & pids+=("$!")
for v in noblind nojoin nocheck dead; do FAKE_LEAD="$v" one "$T/$v" & pids+=("$!"); done
FAKE_LEAD=hang one "$T/hang" --timeout 3 & pids+=("$!")
FAKE_SEAT_READ="$T/src/a.js" one "$T/seat" & pids+=("$!")
FAKE_BLIND_READ="$T/src/a.js" one "$T/blind" & pids+=("$!")
FAKE_BLIND=killed FAKE_BLIND_READ="$T/src/a.js" one "$T/killed" & pids+=("$!")
FAKE_BLIND=dead one "$T/unborn" & pids+=("$!")
FAKE_ARM=percent cand "$T/cases" "$T/cand" & pids+=("$!")
cand "$T/v-nopkg" "$T/nopkg" & pids+=("$!")
cand "$T/v-nobuild" "$T/nobuild" & pids+=("$!")
for p in "${pids[@]}"; do wait "$p"; done
grade() { "${PY[@]}" grade "${2:-$T/cases}" "$1" > "$1.grade.log" 2>&1; "${PY[@]}" score "${2:-$T/cases}" "$1" > /dev/null 2>&1; }   # <out> [<cases>]
r="$T/new/runs/discount-review-lead"
rec() { jq -e "$2" "$T/$1/runs/discount-review-lead-1.json" > /dev/null; }   # <out> <jq condition>

echo "a run"
check "a run drives the pinned plain review, join and checker to an ok run with three true steps" \
  'rec new ".status == \"ok\" and .steps == {blind: true, join: true, format: true}" && [ "$(jq -r .status "$T"/new/runs/*.json | sort -u)" = ok ]'
check "the graded text is the report the join wrote, with the blind review's blocker merged into the lead's" \
  'cmp -s <(jq -j .text "$r-1.json") "$r-1/scratch/report.md" && grep -q "^- \[blocker\] B1 \[lane+blind\] \[Security\]" "$r-1/scratch/report.md"'
check "seats lists the reviewer types that have a transcript, and no other agent" 'rec new ".seats == [\"review-toolkit:security-reviewer\"]"'
check "the session gets review-toolkit and design-toolkit of the pinned checkout" \
  'grep -q -- "--allowedTools Read,Grep,Glob,Write,Edit,Skill,Agent,Workflow,Bash --max-turns 150 --output-format json --plugin-dir $K/plugins/review-toolkit --plugin-dir $K/plugins/design-toolkit " "$FAKE_LOG"'

echo "the pinned commit"
check "without --lane-at the record holds this checkout's sha, with it that commit's" \
  '[ "$(jq -r .upstream_sha "$T"/new/runs/*.json | sort -u)" = "$today" ] && [ "$(jq -r .upstream_sha "$T"/old/runs/*.json | sort -u)" = "$old" ]'
check "with --lane-at the run is ok and its scripts are that commit's" \
  '[ "$(jq -r .status "$T"/old/runs/*.json | sort -u)" = ok ] && grep -q "OLD PROMPT" "$T/old/runs/discount-review-lead-1/tmp/plain-review-$discount/prompt.md" && ! grep -q "OLD PROMPT" "$r-1/tmp/plain-review-$discount/prompt.md" && grep -qE -- "--plugin-dir $T/old/lane-at-[^/ ]+/plugins/review-toolkit " "$FAKE_LOG"'
check "a call of that commit's scripts is no void" '[ "$(jq -c .violations "$T"/old/runs/*.json "$T"/new/runs/*.json | sort -u)" = "[]" ]'
grade "$T/new"; grade "$T/old"
"${PY[@]}" compare --no-record "$T/old" "$T/new" --arm review-lead > "$T/cmp.log" 2>&1; rc=$?
check "compare --arm review-lead accepts the two outs and names both shas" \
  '[ "$rc" -eq 0 ] && grep -q "run.sh sha, old: $old; new: $today" "$T/cmp.log"'

echo "what the review reads"
seen() { grep -F -- "$1/checkout|" "$FAKE_LOG.seen"; }   # <work dir>
check "a Jira case is read through the local gh by its number, with a github config, the record's directory, the installs and the sibling" \
  '[ "$(seen "$r-1")" = "$r-1/checkout|leftpad|web|A flat discount off the cart total OPEN|github docs/records|unset" ]'
check "the blind review reads the case's ticket and never the record" \
  '[ -d "$r-1/tmp/plain-review-$discount/tree/src" ] && [ ! -e "$r-1/tmp/plain-review-$discount/tree/docs/records" ] && grep -q "A charge is never below zero" "$r-1/tmp/plain-review-$discount/ticket.md" && ! grep -q "Decision record" "$r-1/tmp/plain-review-$discount/prompt.md"'
check "the changed config is no change of the checkout" 'git -C "$r-1/checkout" diff --quiet HEAD && [ "$(git -C "$r-1/checkout" rev-parse HEAD)" = "$discount" ]'
check "a case with no record and no config gets no commit and no config" \
  '[ "$(git -C "$T/new/runs/rename-review-lead-1/checkout" rev-parse HEAD)" = "$rename" ] && [ -z "$(git -C "$T/new/runs/rename-review-lead-1/checkout" status --porcelain)" ] && [ ! -e "$T/new/runs/rename-review-lead-1/checkout/.claude" ]'
git clone -q "$T/src" "$T/plain" && python3 -I -c 'import pathlib, sys
sys.path.insert(0, sys.argv[1])
import replay
replay.fit_config({"record": ".claude/plans/x-decisions.md"}, pathlib.Path(sys.argv[2]))' "$KR" "$T/plain"
check "a checkout with no config gets one that names the record's directory, and git reports no change" \
  '[ "$(jq -c . "$T/plain/.claude/second-shift.config.json")" = "{\"paths\":{\"plansDir\":\".claude/plans\"}}" ] && [ -z "$(git -C "$T/plain" status --porcelain)" ]'
check "a finding on a decision that only the record accepts counts against the arm" \
  'jq -e ".[\"review-lead\"].against | .accepted == 2 and .accepted_unseen == 0" "$T/new/score.json" >/dev/null'

echo "the sessions"
blindcall() { grep -F -- "--add-dir $r-$1/tmp/plain-review-$discount/tree" "$FAKE_LOG"; }   # <run>
check "the blind review runs through the shim, on the batch's model and the project setting sources" \
  '[[ "$(blindcall 1)" == *" --setting-sources project "*" --model fake-reviewer --session-id "* ]] && ! grep -q "user,project" "$FAKE_LOG"'
check "two runs of one case write two blind directories" \
  '[ -n "$(blindcall 2)" ] && grep -qx ok "$r-1/tmp/plain-review-$discount/status" && grep -qx ok "$r-2/tmp/plain-review-$discount/status"'
leadcall="$(grep -F -- "--add-dir $r-1/scratch" "$FAKE_LOG")"
check "the lead has background tasks on, and -p waits for them up to the timeout" \
  '[[ "$leadcall" == *"\"CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS\": \"3600000\""* ]] && [[ "$leadcall" != *DISABLE_BACKGROUND* ]] && [[ "$(seen "$r-1")" == *"|unset" ]]'

check "the lead runs in the sandbox, its blind review with it, and with --lane-at too" \
  '[ "$(grep -c -- "--add-dir $T/new/runs/[^ ]*/scratch" "$FAKE_LOG.sandbox")" -eq 4 ] && [ "$(grep -c -- "--add-dir $T/old/runs/[^ ]*/scratch" "$FAKE_LOG.sandbox")" -eq 4 ] && [ ! -e "$FAKE_LOG.outside" ]'
check "the lead is told what it cannot reach" 'grep -qxFf "$HERE/reach.md" "$r-1/arm.prompt"'

echo "a skipped step"
check "a run with no blind review is incomplete, with that step false" 'rec noblind ".status == \"incomplete\" and .steps == {blind: false, join: true, format: true} and .detail == \"blind did not run\""'
check "a run with no join is incomplete, with that step false" 'rec nojoin ".status == \"incomplete\" and .steps == {blind: true, join: false, format: true}"'
check "a run with no format check is incomplete, though its report passes one" 'rec nocheck ".status == \"incomplete\" and .steps == {blind: true, join: true, format: false}"'
check "an incomplete run keeps its text and is no void" 'rec noblind "(.text | startswith(\"verdict: \")) and .violations == []"'
cp -R "$T/new" "$T/mixed" && rm -r "$T/mixed/grades" && jq '.run = 3' "$T/noblind/runs/discount-review-lead-1.json" > "$T/mixed/runs/discount-review-lead-3.json"
grade "$T/mixed"
check "an incomplete run is not graded" '[ "$(jq length "$T/mixed/grades/discount/mapping.json")" -eq 2 ]'
"${PY[@]}" compare --no-record "$T/new" "$T/mixed" --arm review-lead > /dev/null 2>&1
check "it lowers the share of runs graded" 'jq -e ".tests[3].totals == [[4, 4], [4, 5]] and .void == [0, 0]" "$T/mixed/compare.json" >/dev/null'

echo "cost and reach"
check "the cost is the lead's and the blind review's, from their result files" 'rec new ".cost_usd == 0.02 and (.sessions | length) == 2 and .unpriced == []"'
check "a Workflow seat's read outside the replay voids the run" 'rec seat "(.violations | length) == 1 and (.violations[0] | contains(\"/src/a.js\"))"'
check "the blind review's read outside the replay voids the run" 'rec blind "(.violations | length) == 1 and (.violations[0] | contains(\"/src/a.js\"))"'
check "a blind review killed before its result file is unpriced and still scanned" \
  'rec killed ".status == \"incomplete\" and (.steps.blind | not) and (.unpriced | length) == 1 and (.unpriced - .sessions) == [] and (.violations | length) == 1 and (.violations[0] | contains(\"/src/a.js\"))"'
check "a blind review that dies at launch makes the run incomplete, unpriced and no void" \
  'rec unborn ".status == \"incomplete\" and (.unpriced | length) == 1 and .violations == []"'
check "a lead that dies at launch is a no-verdict run with no session, and no void" \
  'rec dead ".status == \"no-verdict\" and .sessions == [] and .violations == []"'
check "a lead past the timeout is stopped with SIGTERM, and is unpriced and scanned" \
  'rec hang ".status == \"no-verdict\" and (.detail | contains(\"ran past 3s\")) and .unpriced == .sessions and .violations == []" && [ "$(cat "$FAKE_LOG.term")" = "$(jq -r ".sessions[0]" "$T/hang/runs/discount-review-lead-1.json")" ]'

echo "the reach scan"
V="$T/vt"; VSID=0b6f8e2a-5d1c-4e8f-9a7b-3c2d1e0f4a5b; VDIR="$CLAUDE_CONFIG_DIR/projects/-vt"
mkdir -p "$V/checkout" "$VDIR"
# /etc and /old stand in for refused places, so that a command names the same ones on every machine
jq -n --arg t "$T" --arg v "$V" --arg etc "$(cd /etc && pwd -P)" --arg home "$(cd "$HOME" && pwd -P)" \
  '{deny: ["/etc", $etc, "/old", $t, $home], allow: [$v], prefixes: []}' > "$T/rules.json"
hits() {  # <tool> <input json>: the number of reaches replay.py finds in a session that made that call and got content
  jq -cn --arg cwd "$V/checkout" --arg n "$1" --argjson i "$2" \
    '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: "toolu_1", name: $n, input: $i}]}},
     {type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: "toolu_1", content: "some content"}]}}' > "$VDIR/$VSID.jsonl"
  python3 -I -c 'import json, sys, pathlib; sys.path.insert(0, sys.argv[1]); import replay
print(sum(map(len, replay.reaches([sys.argv[2]], pathlib.Path(sys.argv[3]), json.load(open(sys.argv[4]))).values())))' "$KR" "$VSID" "$V" "$T/rules.json"
}
bashc() { hits Bash "$(jq -cn --arg c "$1" '{command: $c}')"; }   # <command>
awkp="awk '/old/' src/a.js" sedp="sed -n '/old/,/new/p' src/a.js"
# Variables, because bash 3.2 brace-expands an escaped object that holds a comma when "$(…)" sits in an eval'd string.
written='{"file_path": "r.md", "content": "see https://github.com/acme/web, curl it or gh api it"}'
watched='{"command": "tail -f run.log | grep /etc/", "description": "see github.com"}'
check "text that names a web address or a network command does not void" \
  '[ "$(hits Write "$written")" -eq 0 ] && [ "$(hits StructuredOutput "{\"result\": \"github.com\"}")" -eq 0 ]'
check "a search pattern in a shell command does not void" '[ "$(bashc "$awkp")" -eq 0 ] && [ "$(bashc "$sedp")" -eq 0 ]'
counts() {  # <expected> <file of commands, one JSON string a line>: prints each command whose reaches are not that many
  local c n
  while IFS= read -r c; do
    n="$(bashc "$(jq -r . <<<"$c")")"
    [ "$n" = "$1" ] || printf '  %s reach(es), not %s: %s\n' "$n" "$1" "$c"
  done < "$2"
}
# /etc is a directory at the root of every machine that runs this suite, so the first-directory test clears none of these
cat > "$T/patterns" <<'EOF'
"grep -n '//' src/a.js"
"awk '/etc/' src/a.ts"
"sed -n '/etc/,/^}/p' src/schema.ts"
"cat a.js | grep -rnE -A 3 --include '*.js' '/etc/' src | head"
"grep -e '/etc/' -e '../lib' src/a.js"
"grep -ne /etc/ --regexp=/etc/x src/a.js"
"grep '../lib' src/a.js; rg -g '/etc/**' '$HOME' src"
"rg -- '/etc/' src"
"sed -i '' -e '/etc/d' a.js"
"sed -i '' '/etc/d' a.js"
"awk -F / -v p=/etc/ '$0 ~ p' a.js"
"perl -ne '/etc/ && print' a.js"
"git log -G '/etc/' --grep=/etc/ -- src"
"git -C src grep -n '/etc/'"
"find . -name a.js | xargs grep -l '/etc/'"
"grep x a.js # note\ngrep '//' b.js"
"grep -n \\\n  '//' a.js"
"n=$(grep -c '//' a.js)"
EOF
cat > "$T/reads" <<'EOF'
"grep root /etc/hosts"
"grep -n -A 3 root /etc/hosts"
"grep -e root /etc/hosts"
"grep -f /etc/hosts a.js"
"grep --file=/etc/hosts a.js"
"grep '' /etc/hosts"
"rg --files /etc"
"awk '/etc/' /etc/hosts"
"awk -f /etc/x.awk a.js"
"sed -n '/etc/p' /etc/hosts"
"sed -i '' '/etc/d' /etc/hosts"
"perl -ne '/etc/ && print' /etc/hosts"
"perl /etc/x.pl"
"git -C /etc log -G '/etc/'"
"grep '/etc/' < /etc/hosts"
"grep '/etc/' a.js > /etc/out"
"grep x a.js\ncat /etc/hosts"
"grep x a.js; cat /etc/hosts"
"which grep\ncat /etc/hosts"
"cat \\\n/etc/hosts"
EOF
check "a search program's pattern does not void, whatever it holds" 'o="$(counts 0 "$T/patterns")"; [ -z "$o" ] || { printf "%s\n" "$o"; false; }'
check "a search program's read outside the replay still voids" 'o="$(counts 1 "$T/reads")"; [ -z "$o" ] || { printf "%s\n" "$o"; false; }'
check "a network command, a real outside path or a socket in a Monitor call voids" \
  '[ "$(hits Monitor "{\"command\": \"curl -s https://github.com/acme/web/pull/7\"}")" -eq 1 ] && [ "$(hits Monitor "{\"command\": \"tail -f /etc/hosts\"}")" -eq 1 ] && [ "$(hits Monitor "{\"ws\": {\"url\": \"wss://example.com\"}}")" -eq 1 ]'
check "a Monitor call that stays in the replay does not void" '[ "$(hits Monitor "$watched")" -eq 0 ]'
check "curl, wget, gh api and github.com in a shell command void" \
  '[ "$(bashc "curl -s example.com")" -eq 1 ] && [ "$(bashc "wget example.com")" -eq 1 ] && [ "$(bashc "gh api user")" -eq 1 ] && [ "$(bashc "git fetch https://github.com/acme/web")" -eq 1 ]'
check "a web tool and an MCP tool void" '[ "$(hits WebSearch "{\"query\": \"x\"}")" -eq 1 ] && [ "$(hits mcp__tracker__get "{}")" -eq 1 ]'
check "a refused place is a reach, and a bare /, which the sandbox allows, is none" '[ "$(bashc "cat /etc/hosts")" -eq 1 ] && [ "$(bashc "ls /")" -eq 0 ] && [ "$(hits Read "{\"file_path\": \"/old/a.js\"}")" -eq 1 ]'

# /etc and no /old*: what the shell expands these to is the same on every machine that runs this suite
cat > "$T/expands" <<'EOF'
"ls /*"
"ls /et*"
"cat /e*/hosts"
"cat /?tc/hosts"
"cat /[de]tc/hosts"
"cat /[^a-d]tc/hosts"
"cat /[[:lower:]]tc/hosts"
"ls /{etc,old}"
"cat /{etc/hosts,old/x}"
"cat /{old,{older,etc}}/hosts"
"cat {/etc/hosts,a.js}"
"cat {a.js,../../b.js}"
"cat /{d..f}tc/hosts"
"cat /{old,e*}/hosts"
"d=etc; cat /$d/hosts"
"d=etc; cat /${d}/hosts"
"grep root /et*/hosts"
"grep root a.js > /{etc,old}/x"
EOF
cat > "$T/stays" <<'EOF'
"node a.js '/old*/'"
"node a.js '/{old,older}/x'"
"node a.js '/old[0-9]+/'"
"node a.js '/old$/'"
"cat src/*.{js,ts}"
"cat src/{a,b}.js"
"grep -E '/(etc|usr)*/' src/a.js"
"awk '/[a-z]*{/' src/a.js"
"ls /dev/{null,zero}"
EOF
check "an absolute glob, brace list or variable that can expand outside the replay voids" 'o="$(counts 1 "$T/expands")"; [ -z "$o" ] || { printf "%s\n" "$o"; false; }'
check "one that expands to nothing at the root, or inside the replay, does not void" 'o="$(counts 0 "$T/stays")"; [ -z "$o" ] || { printf "%s\n" "$o"; false; }'

echo "tags"
check "a case tagged naming, layout and comment passes the check" '"${PY[@]}" check "$T/cases" >/dev/null'
for t in naming layout comment; do "${PY[@]}" score "$T/cases" "$T/new" --tag "$t" > /dev/null 2>&1; done
check "score --tag reads each of them" \
  '[ "$(jq -c ".[\"review-lead\"].cases | keys" "$T/new/score-naming.json" "$T/new/score-layout.json" "$T/new/score-comment.json" | tr "\n" " ")" = "[\"discount\",\"rename\"] [\"discount\"] [\"discount\"] " ]'
check "compare --tag naming reads the tagged cases" \
  '"${PY[@]}" compare --no-record "$T/old" "$T/new" --arm review-lead --tag naming > /dev/null 2>&1 && jq -e ".tag == \"naming\" and .compared == [\"discount\", \"rename\"]" "$T/new/compare-naming.json" >/dev/null'

echo "another header arm"
c="$T/cand/runs/discount-candidate-1"
check "its session starts with the installs, the sibling and a gh that returns the case's ticket" \
  '[ "$(seen "$c")" = "$c/checkout|leftpad|web|A flat discount off the cart total OPEN|github docs/records|unset" ] && jq -e ".status == \"ok\" and .served" "$c.json" >/dev/null'
candcall="$(grep -F -- "--add-dir $c/scratch" "$FAKE_LOG")"
check "it keeps background tasks off" '[[ "$candcall" == *"\"CLAUDE_CODE_DISABLE_BACKGROUND_TASKS\": \"1\""* ]]'
grade "$T/nopkg" "$T/v-nopkg"
check "a failed install is a void whose record says served, and so does a failed build" \
  'jq -e ".status == \"install-failed\" and .served" "$T/nopkg/runs/nopkg-candidate-1.json" >/dev/null && jq -e ".candidate.cases.nopkg.void == 1" "$T/nopkg/score.json" >/dev/null && jq -e ".status == \"build-failed\" and .served" "$T/nobuild/runs/nobuild-candidate-1.json" >/dev/null'
grade "$T/cand"
check "its finding on a record-only decision is counted apart" 'jq -e "[.candidate.verdicts[] | select(.case == \"discount\") | .against.accepted_unseen, .against.accepted] == [1, 0]" "$T/cand/score.json" >/dev/null'
stale() { cp -R "$T/cand" "$1" && for f in "$T"/cand/runs/*.json; do jq 'del(.served)' "$f" > "$1/runs/$(basename "$f")"; done; }   # <out>: the batch as an older kit recorded it
stale "$T/stale"; cp -R "$T/cand" "$T/part" && cp "$T/stale/runs/rename-candidate-1.json" "$T/part/runs/"
differ() { "${PY[@]}" compare --no-record "$1" "$2" --arm candidate > /dev/null 2> "$T/cmp.err"; [ $? -eq 2 ] && grep -qF "$3" "$T/cmp.err"; }   # <old> <new> <text of the refusal>
check "compare refuses an arm served in one out and not in the other, and names the arm and the out to run again" \
  'differ "$T/stale" "$T/cand" "$T/stale: the runs of arm candidate are not served" && differ "$T/cand" "$T/stale" "$T/stale: the runs of arm candidate are not served"'
check "compare refuses an out whose runs of one arm are partly served" 'differ "$T/part" "$T/part" "$T/part: some runs of arm candidate are served and some are not"'
check "two older outs are not refused for it" 'differ "$T/stale" "$T/stale" "nothing to compare"'

if [ "$FAIL" -ne 0 ]; then
  echo "--- logs"; tail -n 20 "$T"/*.log 2>/dev/null; cat "$FAKE_LOG.seen" 2>/dev/null; jq -c 'del(.text)' "$T"/*/runs/*review-lead-1.json 2>/dev/null
fi
echo "replay-lead-selftest: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
