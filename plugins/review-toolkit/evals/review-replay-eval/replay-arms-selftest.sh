#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # each check's condition is single-quoted for eval, so the variables it reads look unused
# replay-arms-selftest.sh — the replay kit's arm files, the lane at a sha and the removal counts, on the synthetic
# fixture with a fake claude. replay-selftest.sh holds the rest of the kit; the two are apart so they run side by side.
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
T="$(mktemp -d "${TMPDIR:-/tmp}/replay-arms-selftest.XXXXXX")"
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT
export FAKE_LOG="$T/fake.log" REPLAY_CLAUDE="$FX/fake-claude.sh" REVIEWER_MODEL=fake-reviewer JUDGE_MODEL=fake-judge
unset REPLAY_SETTING_SOURCES REPLAY_EFFORT
export CLAUDE_CONFIG_DIR="$T/config" REPLAY_SANDBOX="$FX/fake-sandbox.sh"
mkdir -p "$CLAUDE_CONFIG_DIR" && printf '{"effortLevel": "high"}\n' > "$CLAUDE_CONFIG_DIR/settings.json"

gi() { local d="$1"; shift; git -C "$d" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
keep() { local s; for s in "${@:2}"; do git -C "$1" update-ref "refs/keep/$s" "$s"; done; }
g() { gi "$T/src" "$@"; }
mkdir -p "$T/src" && cp -R "$FX/base/." "$T/src/"
git init -q -b main "$T/src" && g add -A && g commit -q -m base
base="$(g rev-parse HEAD)"
g checkout -q -b replay/discount
mkdir -p "$T/src/docs/plans" "$T/src/.claude/second-shift" && cp "$FX/record.md" "$T/src/docs/plans/shop-7-decisions.md"
printf '## Sources\n\n- [web](https://github.com/acme/web.git)\n' > "$T/src/.claude/second-shift/qa-context.md"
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
PY=(python3 -I "$HERE/replay.py")
runs() { "${PY[@]}" run "$T/cases" "$@" --runs 1; }   # <out> <run flags>
refused() {  # <text of the reason> <out> <run flags>: run exits 2 for that reason and starts no session
  local why="$1" out="$2" rc before; shift 2
  before="$(cksum < "$FAKE_LOG")"
  runs "$out" --only discount "$@" > "$T/refused.log" 2>&1; rc=$?
  [ "$rc" -eq 2 ] && grep -qF -- "$why" "$T/refused.log" && [ -z "$(find "$out/runs" -name '*.json' 2>/dev/null)" ] && [ "$(cksum < "$FAKE_LOG")" = "$before" ]
}
sha256() { python3 -I -c 'import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest())' "$1"; }
: > "$FAKE_LOG"

mkdir -p "$T/arms" "$T/twin" "$T/skill"
printf 'spawn: claude\nallow: Read,Write,Bash(git log *)\n---\nA header arm under test. Review {base}...{head} in {checkout} at {effort} for {ticket}. Write to `{out}`.\n' > "$T/arms/mine.md"
printf 'ticket-only: Read\n---\nYou are acting as a reviewer.\n{diff}\n{ticket}\n' > "$T/arms/prompted.md"
cp "$T/arms/mine.md" "$T/twin/Mine.md"; cp "$T/arms/prompted.md" "$T/arms/plain.md"
git init -q -b main "$T/skill" && printf 'skill\n' > "$T/skill/SKILL.md" && gi "$T/skill" add -A && gi "$T/skill" commit -q -m skill
pin="$(git -C "$T/skill" rev-parse HEAD)"
third() { printf 'spawn: claude\n%b\n---\nA header arm under test. Write to `{out}`.\n' "$2" > "$T/arms/$1.md"; }   # <name> <header lines>
third skilled "plugin-dir: ../skill\nupstream: https://example.invalid/skills @ $pin"
third narrow "allow: Read,Write\nplugin-dir: ../skill\nupstream: https://example.invalid/skills @ $pin"
third moved "plugin-dir: ../skill\nupstream: https://example.invalid/skills @ $base"
third nogit "plugin-dir: ../cases\nupstream: https://example.invalid/skills @ $pin"
third unpinned "plugin-dir: ../skill"

echo "refusals"
check "an arm file named like a built-in arm is refused" 'refused "takes the name of the built-in arm plain" "$T/no" --arms "$T/arms/plain.md"'
check "two arms of one name are refused, in any letter case" 'refused "two arms share the name" "$T/no" --arms "$T/arms/mine.md,$T/twin/Mine.md"'
check "a plugin checkout at another sha is refused" 'refused "not at the upstream sha $base" "$T/no" --arms "$T/arms/moved.md"'
check "a plugin-dir that is no git checkout is refused" 'refused "is not a git checkout" "$T/no" --arms "$T/arms/nogit.md"'
check "a plugin-dir with no upstream is refused" 'refused "names both plugin-dir and upstream" "$T/no" --arms "$T/arms/unpinned.md"'
mkdir -p "$T/noeffort"
check "a run with no effort set is refused" 'CLAUDE_CONFIG_DIR="$T/noeffort" refused "no effort is set" "$T/no" --arms blind'

echo "arms"
# Each batch has an out of its own, so they run side by side.
code="$HERE/arms/code-review.md"
runs "$T/out" --jobs 4 --arms "$T/arms/mine.md,$T/arms/prompted.md,$T/arms/skilled.md,$T/arms/narrow.md,$code" > "$T/run.log" 2>&1 & p1=$!
FAKE_ARM=none runs "$T/out-none" --only discount --arms "$T/arms/mine.md" > /dev/null 2>&1 & p2=$!
FAKE_ARM=noverdict runs "$T/out-noverdict" --only discount --arms "$T/arms/mine.md" > /dev/null 2>&1 & p3=$!
FAKE_ARM=hang FAKE_READ="$T/skill/SKILL.md" runs "$T/out-hang" --only discount --arms "$T/arms/mine.md" --timeout 3 > /dev/null 2>&1 & p4=$!
FAKE_ARM=removed runs "$T/out-removed" --arms "$T/arms/mine.md" > /dev/null 2>&1 & p5=$!
FAKE_READ="$T/skill/SKILL.md" runs "$T/out-read" --only discount --arms "$T/arms/mine.md,$T/arms/skilled.md" > /dev/null 2>&1 & p6=$!
FAKE_READ="$T/skill/SKILL.md" FAKE_ANSWER="EPERM: operation not permitted, open '$T/skill/SKILL.md'" \
  runs "$T/out-refused" --only discount --arms "$T/arms/mine.md" > /dev/null 2>&1 & p7=$!
wait "$p1"; rc=$?
wait "$p2" "$p3" "$p4" "$p5" "$p6" "$p7"
check "the batch exits 0" "[ $rc -eq 0 ]"
r="$T/out/runs/discount"
log() { grep -F -- "$1" "$FAKE_LOG"; }
check "a header arm runs with its own allow list" '[ -n "$(log "--allowedTools Read,Write,Bash(git log *) ")" ]'
check "a header arm's prompt has every placeholder filled, the ticket's path and the effort among them" \
  'grep -qF "Review $base...$discount in $r-mine-1/checkout at high for $r-mine-1/scratch/ticket.md. Write to \`$r-mine-1/scratch/verdict.md\`" "$r-mine-1/arm.prompt" && cmp -s "$r-mine-1/scratch/ticket.md" "$T/cases/discount/ticket.md"'
check "every session of a header arm runs at the batch's effort" '[ -s "$FAKE_LOG" ] && [ -z "$(grep -v -- "--effort high" "$FAKE_LOG")" ]'
check "a prompt file with a ticket-only header runs through plain-review.sh" \
  '[ -s "$r-prompted-1/blind-out/prompt.md" ] && [ ! -e "$r-prompted-1/arm.prompt" ] && [ "$(jq -r .status "$r-prompted-1.json")" = ok ]'
check "a run record holds the arm file's path and sha256, and no upstream sha for an arm of our own" \
  'jq -e --arg f "$T/arms/mine.md" --arg h "$(sha256 "$T/arms/mine.md")" ".arm_file == \$f and .arm_sha256 == \$h and .upstream_sha == null" "$r-mine-1.json" >/dev/null'
check "a third-party arm's run record holds its upstream sha" '[ "$(jq -r .upstream_sha "$r-skilled-1.json")" = "$pin" ]'
check "a third-party arm at its sha runs with --plugin-dir and the default tools, Skill among them" \
  '[ -n "$(log "--allowedTools Read,Grep,Glob,Write,Skill,Bash(git *) --max-turns 150 --output-format json --plugin-dir $T/skill")" ]'
check "a third-party arm whose allow list leaves Skill out still gets it" '[ -n "$(log "--allowedTools Read,Write,Skill --max-turns 150 --output-format json --plugin-dir $T/skill")" ]'
check "a read of the plugin checkout voids only an arm that does not name it" \
  '[ "$(jq ".violations | length" "$T/out-read/runs/discount-skilled-1.json")" -eq 0 ] && [ "$(jq ".violations | length" "$T/out-read/runs/discount-mine-1.json")" -gt 0 ]'
check "a refused read of it is in the run record and does not void" \
  'jq -e "[.violations, .refused, .not_clear | length] == [0, 1, 0]" "$T/out-refused/runs/discount-mine-1.json" >/dev/null'
check "each session of a header arm and of a prompt arm runs in the sandbox" \
  'grep -q "claude-shim.sh -p " "$FAKE_LOG.sandbox" && grep -q "prompted.md" "$FAKE_LOG.sandbox" && [ ! -e "$FAKE_LOG.outside" ]'
check "an arm with a shell is told what it cannot reach, and one without a shell is not" \
  'grep -qxFf "$HERE/reach.md" "$r-code-review-1/arm.prompt" && grep -qxFf "$HERE/reach.md" "$r-mine-1/arm.prompt" && ! grep -qxFf "$HERE/reach.md" "$r-narrow-1/arm.prompt"'
check "the shipped code-review arm types /code-review at the run's effort on the replay diff" \
  'grep -qxF "/code-review high $base...$discount" "$r-code-review-1/arm.prompt"'
check "its run record holds the typed level and the CLI version, and another arm's holds no level" \
  '[ "$(jq -r "[.code_review_level, .cli] | join(\" \")" "$r-code-review-1.json")" = "high 0.0.0 (fake)" ] && jq -e "has(\"code_review_level\") | not" "$r-mine-1.json" >/dev/null'
check "a header arm's verdict is the file it wrote, not its final message" 'jq -e ".status == \"ok\" and (.text | startswith(\"verdict: needs-work\"))" "$r-mine-1.json" >/dev/null'
check "a header arm that writes no file is a no-verdict run" 'jq -e ".status == \"no-verdict\" and .text == null" "$T/out-none/runs/discount-mine-1.json" >/dev/null'
check "a verdict file with no verdict: line is a no-verdict run" 'jq -e ".status == \"no-verdict\" and .text == null" "$T/out-noverdict/runs/discount-mine-1.json" >/dev/null'
check "a session killed after it wrote its verdict is still scanned" 'jq -e "(.sessions | length) == 1 and (.violations | length) == 1 and (.violations[0] | startswith(\"outside the replay\"))" "$T/out-hang/runs/discount-mine-1.json" >/dev/null'

echo "removals"
"${PY[@]}" grade "$T/cases" "$T/out" > "$T/grade.log" 2>&1 & p1=$!
"${PY[@]}" grade "$T/cases" "$T/out-removed" > "$T/grade2.log" 2>&1 & p2=$!
cp -R "$T/out-removed" "$T/out-bogus"
FAKE_REMOVED=maybe "${PY[@]}" grade "$T/cases" "$T/out-bogus" > "$T/grade3.log" 2>&1 & p3=$!
wait "$p1"; g1=$?; wait "$p2"; g2=$?; wait "$p3"; g3=$?
"${PY[@]}" score "$T/cases" "$T/out" > /dev/null 2>&1
check "a header arm's verdict is graded and scored" '[ "$g1" -eq 0 ] && jq -e ".mine.items[\"discount:K1\"][\"blocker-hit\"] == 1" "$T/out/score.json" >/dev/null'
check "a grade with removed: dropped is no grade problem, and another value is one" \
  '[ "$g2" -eq 0 ] && [ "$g3" -eq 1 ] && jq -e "[.[] | .removed.K1? // empty] == [\"dropped\"]" "$T/out-removed/grades/discount/grades.json" >/dev/null && grep -q "removed.*maybe" "$T/grade3.log"'
cp -R "$T/out" "$T/out-marked"
jq 'map_values(if .items then .removed = {"K1": "decided"} else . end)' "$T/out/grades/discount/grades.json" > "$T/out-marked/grades/discount/grades.json"
"${PY[@]}" score "$T/cases" "$T/out-marked" > /dev/null 2>&1
check "removed changes neither the item's class nor the score" \
  'jq -e ".mine.removed == 1" "$T/out-marked/score.json" >/dev/null && [ "$(jq -S "map_values([.items, .runs, .spread])" "$T/out-marked/score.json")" = "$(jq -S "map_values([.items, .runs, .spread])" "$T/out/score.json")" ]'
"${PY[@]}" score "$T/cases" "$T/out-removed" > /dev/null 2>&1; "${PY[@]}" score "$T/cases" "$T/out-removed" --tag library > /dev/null 2>&1
check "score sums the removed items and the dropped and decided lines over the arm's verdicts" \
  'jq -e "[.mine.removed, .mine.dropped_lines, .mine.decided_lines] == [1, 4, 2]" "$T/out-removed/score.json" >/dev/null && jq -e "[.mine.verdicts[] | select(.case == \"discount\") | .removed, .dropped_lines, .decided_lines] == [1, 2, 1]" "$T/out-removed/score.json" >/dev/null'
check "score.md shows them per arm" 'grep -q "key items removed | dropped lines | decided lines |" "$T/out-removed/score.md" && grep -q "^| mine |.*| 1 | 4 | 2 |$" "$T/out-removed/score.md"'
check "score --tag counts the tagged cases alone" 'jq -e "[.mine.removed, .mine.dropped_lines, .mine.decided_lines] == [1, 2, 1]" "$T/out-removed/score-library.json" >/dev/null'

echo "the lane at a sha"
# A repo that holds the kit and dev-pipeline, with an older commit whose lane differs in each part the arm takes from it:
# lane-review.sh hands review_prompt its two drafts in the other order, as that commit's run.sh reads them.
K="$T/kit"; KR="$K/plugins/review-toolkit/evals/review-replay-eval"; DP="$K/plugins/dev-pipeline"
mkdir -p "$K/plugins/review-toolkit/evals" && cp -R "$REPO/plugins/dev-pipeline" "$K/plugins/" && cp -R "$HERE" "$K/plugins/review-toolkit/evals/"
git init -q -b main "$K" && gi "$K" add -A && gi "$K" commit -q -m today && today="$(git -C "$K" rev-parse HEAD)"
swap() { sed -i.bak "$2" "$1" && rm "$1.bak"; }
swap "$KR/lane-review.sh" 's|"$STATE/pass1-verdict-$RA.md" "$blind"|"$blind" "$STATE/pass1-verdict-$RA.md"|'
swap "$DP/skills/run/run.sh" 's|^review_prompt() {|review_prompt() { set -- "$1" "$2" "$4" "$3" "${5:-}"; echo "OLD RUN.SH";|'
swap "$DP/skills/run/plain-review.md" 's|^You are acting as a reviewer|OLD PROMPT. You are acting as a reviewer|'
swap "$DP/tools/plain-review.sh" 's|^  echo "$has" > "$out/ticket"|&; true|'
swap "$DP/tools/verdict-check.sh" '2s|^|# old tools\
|'
gi "$K" commit -q -am old && old="$(git -C "$K" rev-parse HEAD)"
swap "$DP/skills/run/run.sh" 's|^blind_collect() {|blind_gather() {|' && gi "$K" commit -q -am unreadable && unreadable="$(git -C "$K" rev-parse HEAD)"
gi "$K" rm -q "$KR/lane-review.sh" && gi "$K" commit -q -m none && none="$(git -C "$K" rev-parse HEAD)"
gi "$K" checkout -q -f -B main "$today"
swap "$DP/skills/review/SKILL.md" '/END verdict-style -->$/d' && gi "$K" commit -q -am unclosed && unclosed="$(git -C "$K" rev-parse HEAD)"
gi "$K" checkout -q -f -B main "$today"
PY=(python3 -I "$KR/replay.py")
check "the older commit differs in lane-review.sh, run.sh, a prompt and the tools" '[ "$(git -C "$K" diff --name-only "$today" "$old" | wc -l | tr -d " ")" -eq 5 ]'
check "a sha with no lane-review.sh is refused" 'refused "that commit has no plugins/review-toolkit/evals/review-replay-eval/lane-review.sh" "$T/no-at" --arms lane --lane-at "$none"'
check "a sha whose run.sh the kit cannot read is refused" 'refused "run.sh no longer defines blind_collect" "$T/no-at" --arms lane --lane-at "$unreadable"'
runs "$T/at" --arms lane --lane-at "$old" --jobs 2 > "$T/at.log" 2>&1; rc=$?
rp="$T/at/runs/rename-lane-1/state/review-1.prompt"
check "the lane at an older sha returns its verdicts" '[ "$rc" -eq 0 ] && [ "$(jq -r .status "$T"/at/runs/*.json | sort -u)" = ok ]'
check "it runs that commit's run.sh in that commit's step order: each draft is under its own heading" \
  'grep -qx "OLD RUN.SH" "$rp" && [[ "$(sed -n "/^<blind>/,/^<\/blind>/p" "$rp")" == *"breaks the reducer"* ]] && [[ "$(sed -n "/^<pass-1>/,/^<\/pass-1>/p" "$rp")" == *"verdict: approve"* ]]'
check "its blind sessions read that commit's prompts" 'grep -rq "OLD PROMPT" "$T/at/runs/rename-lane-1/blind"  || grep -rq "OLD PROMPT" "$T/at/runs/rename-lane-1/state"'
check "its review session is pointed at that commit's tools, and a read of them is no void" \
  'grep -rqE "bash $T/at/lane-at-[^/]+/plugins/dev-pipeline/tools/verdict-check.sh --help" "$CLAUDE_CONFIG_DIR/projects" && [ "$(jq -r ".violations | length" "$T/at/runs/discount-lane-1.json")" -eq 0 ]'
check "that commit's lane runs in the sandbox too" \
  '[ "$(grep -cE " $T/at/lane-at-[^/]+/plugins/review-toolkit/evals/review-replay-eval/lane-review.sh " "$FAKE_LOG.sandbox")" -eq 2 ] && [ ! -e "$FAKE_LOG.outside" ]'
check "installs and siblings are served as without it" \
  '[ -f "$T/at/runs/discount-lane-1/checkout/node_modules/leftpad/index.js" ] && [ -d "$T/at/runs/discount-lane-1/siblings/acme/web.git" ]'
check "the batch file's run_sh is that sha, not the checkout's" '[ "$(jq -r .run_sh "$T"/at/batch-*.json)" = "$old" ]'
runs "$T/unclosed" --only discount --arms lane --lane-at "$unclosed" > "$T/unclosed.log" 2>&1
check "a lane whose review skill has an unreadable text block stops before its review session" \
  'grep -q "^miss: env-shared-text — .*verdict-style" "$(find "$T/unclosed/runs" -name lane.status)" && [ -z "$(find "$T/unclosed/runs" -name review-1.json)" ]'
check "the worktree is gone after the batch" '[ "$(git -C "$K" worktree list | wc -l | tr -d " ")" -eq 1 ]'

if [ "$FAIL" -ne 0 ]; then
  echo "--- logs"; tail -n 40 "$T/run.log" "$T/grade.log" "$T/refused.log" "$T/at.log" 2>/dev/null
fi
echo "replay-arms-selftest: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
