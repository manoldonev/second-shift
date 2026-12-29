#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # each check's condition is single-quoted for eval, so the variables it reads look unused
# replay-lead-selftest.sh — the replay kit's review-lead arm, and what it shares with the other header arms: the served
# checkout and the tags. The fake claude's review-lead session runs the plain review, the join and the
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
# two commits that differ in one thing, whatever this checkout's review-lead has: a file of its skill names the prompt of
# the outsider session
LS="$K/plugins/review-toolkit/skills/review-lead"
while IFS= read -r f; do sed -i.bak '/outsider-review\.md/d' "$f" && rm "$f.bak"; done < <(grep -rlF outsider-review.md "$LS")
gi "$K" commit -q --allow-empty -am "no step" && nostep="$(git -C "$K" rev-parse HEAD)"
mkdir -p "$LS/references" && printf 'Start it with skills/run/outsider-review.md.\n' > "$LS/references/outsider.md"
gi "$K" add -A && gi "$K" commit -q -m step && step="$(git -C "$K" rev-parse HEAD)"
gi "$K" checkout -q -f -B main "$today"
variant needs '.tags = ["outsider"]'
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
FAKE_BLIND=killed one "$T/killed" & pids+=("$!")
FAKE_BLIND=dead one "$T/unborn" & pids+=("$!")
FAKE_ARM=percent cand "$T/cases" "$T/cand" & pids+=("$!")
cand "$T/v-nopkg" "$T/nopkg" & pids+=("$!")
cand "$T/v-nobuild" "$T/nobuild" & pids+=("$!")
needs() { "${PY[@]}" run "$T/v-needs" "$T/$1" --arms review-lead --runs 1 --lane-at "$2" > "$T/$1.log" 2>&1; }   # <out> <commit>: the tagged case
needs out-skipped "$step" & pids+=("$!")
needs out-older "$nostep" & pids+=("$!")
FAKE_LEAD=outsider needs out-ran "$step" & pids+=("$!")
FAKE_LEAD=outsider FAKE_OUTSIDER=killed needs out-retried "$step" & pids+=("$!")
one "$T/out-untagged" --lane-at "$step" & pids+=("$!")
FAKE_LEAD=outsider FAKE_OUTSIDER="nofindings nofindings" one "$T/out-failed" --lane-at "$step" & pids+=("$!")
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
check "an incomplete run keeps its text" 'rec noblind ".text | startswith(\"verdict: \")"'
cp -R "$T/new" "$T/mixed" && rm -r "$T/mixed/grades" && jq '.run = 3' "$T/noblind/runs/discount-review-lead-1.json" > "$T/mixed/runs/discount-review-lead-3.json"
grade "$T/mixed"
check "an incomplete run is not graded" '[ "$(jq length "$T/mixed/grades/discount/mapping.json")" -eq 2 ]'
"${PY[@]}" compare --no-record "$T/new" "$T/mixed" --arm review-lead > /dev/null 2>&1
check "it lowers the share of runs graded" 'jq -e ".tests[3].totals == [[4, 4], [4, 5]] and .void == [0, 0]" "$T/mixed/compare.json" >/dev/null'

echo "the outsider session"
tagged() { jq -e "$2" "$T/$1/runs/needs-review-lead-1.json" > /dev/null; }   # <out> <jq condition>
three='.steps == {blind: true, join: true, format: true}'
check "a tagged case without the session is incomplete, and its detail names the step" \
  'tagged out-skipped ".status == \"incomplete\" and .steps.outsider == false and .detail == \"outsider did not run\""'
check "a tagged case with the session is ok, and its steps say so" \
  'tagged out-ran ".status == \"ok\" and .steps == {blind: true, join: true, format: true, outsider: true} and (.sessions | length) == 3"'
check "a case with no tag and no session is judged by the three other steps" 'rec out-untagged ".status == \"ok\" and $three"'
check "a session that review-lead started and that returned no findings section makes the run incomplete, also with no tag" \
  'rec out-failed ".status == \"incomplete\" and .steps.outsider == false and .detail == \"outsider did not run\""'
check "a commit whose review-lead has no such step is judged by the three other steps, also on a tagged case" \
  'tagged out-older ".status == \"ok\" and $three"'
check "the first try of a session that ran again is unpriced and in the record" \
  'tagged out-retried ".status == \"ok\" and .steps.outsider and (.sessions | length) == 4 and (.unpriced | length) == 1 and .cost_usd == 0.03"'
writable() { jq -e --arg d "$CLAUDE_CONFIG_DIR/projects/${2//[^A-Za-z0-9]/-}" '.filesystem.allowWrite | index($d) != null' "$1/sandbox/settings.json" > /dev/null; }   # <run folder> <session folder>
check "the sandbox rules of a review-lead run let the session write its own transcript, and those of another header arm do not name it" \
  'writable "$r-1" "$r-1/tmp/plain-review-$discount-outsider/tree" && ! grep -q -- "-outsider" "$T/cand/runs/discount-candidate-1/sandbox/settings.json"'

echo "cost and sessions"
check "the cost is the lead's and the blind review's, from their result files" 'rec new ".cost_usd == 0.02 and (.sessions | length) == 2 and .unpriced == []"'
check "a blind review killed before its result file is unpriced and still in the record" \
  'rec killed ".status == \"incomplete\" and (.steps.blind | not) and (.unpriced | length) == 1 and (.unpriced - .sessions) == []"'
check "a blind review that dies at launch makes the run incomplete and unpriced" \
  'rec unborn ".status == \"incomplete\" and (.unpriced | length) == 1"'
check "a lead that dies at launch is a no-verdict run with no session" \
  'rec dead ".status == \"no-verdict\" and .sessions == []"'
check "a lead past the timeout is stopped with SIGTERM, and is unpriced and in the record" \
  'rec hang ".status == \"no-verdict\" and (.detail | contains(\"ran past 3s\")) and .unpriced == .sessions" && [ "$(cat "$FAKE_LOG.term")" = "$(jq -r ".sessions[0]" "$T/hang/runs/discount-review-lead-1.json")" ]'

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
