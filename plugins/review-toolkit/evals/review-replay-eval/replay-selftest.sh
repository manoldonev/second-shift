#!/usr/bin/env bash
# shellcheck disable=SC2016  # each check's condition is single-quoted for eval
# replay-selftest.sh — the replay kit end to end on the synthetic fixture, with a fake claude: the cases check, the
# lane arm through run.sh's own functions and join, the plain and blind arms through plain-review.sh, the blind
# grading, the scoring and the calibration. Model-free, like the rest of CI.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FX="$HERE/fixture"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
T="$(mktemp -d "${TMPDIR:-/tmp}/replay-selftest.XXXXXX")"
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT
export FAKE_LOG="$T/fake.log" REPLAY_CLAUDE="$FX/fake-claude.sh" REVIEWER_MODEL=fake-reviewer JUDGE_MODEL=fake-judge
unset REPLAY_SETTING_SOURCES REPLAY_EFFORT
export CLAUDE_CONFIG_DIR="$T/config"
mkdir -p "$CLAUDE_CONFIG_DIR" && printf '{"effortLevel": "high", "model": "user-model"}\n' > "$CLAUDE_CONFIG_DIR/settings.json"

# the store, shallow as a fetched one is: the base, one branch per case, and a refs/keep/<sha> for each commit a case names
g() { git -C "$T/src" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
mkdir -p "$T/src" && cp -R "$FX/base/." "$T/src/"
git init -q -b main "$T/src" && g commit -q --allow-empty -m root && g add -A && g commit -q -m base
base="$(g rev-parse HEAD)"
g checkout -q -b replay/discount
mkdir -p "$T/src/docs/plans" && cp "$FX/record.md" "$T/src/docs/plans/shop-7-decisions.md"
g add -A && g commit -q -m "docs: the decision record"
g apply "$FX/discount.patch" && g commit -q -am "feat: a flat discount"
discount="$(g rev-parse HEAD)"
g checkout -q -b replay/rename main && g apply "$FX/rename.patch" && g commit -q -am "refactor: rename"
rename="$(g rev-parse HEAD)"
git init -q --bare "$T/store.git"
git -C "$T/store.git" fetch -q --depth 3 --no-tags "file://$T/src" "$base" "$discount" "$rename"
for s in "$base" "$discount" "$rename"; do git -C "$T/store.git" update-ref "refs/keep/$s" "$s"; done
cp -R "$FX/cases" "$T/cases"
for f in "$T"/cases/*/case.json; do
  sed -i.bak -e "s/@BASE@/$base/" -e "s/@DISCOUNT@/$discount/" -e "s/@RENAME@/$rename/" "$f" && rm "$f.bak"
done
PY=(python3 -I "$HERE/replay.py")

echo "cases"
echo "models"
git init -q "$T/repo"; mkdir -p "$T/up" && printf 'x\n' > "$T/up/CLAUDE.md"
check "a run whose out dir is inside a git work tree is refused, before any session" \
  '! "${PY[@]}" run "$T/cases" "$T/repo/out" --runs 1 2>"$T/refused.err" && grep -q "inside the git work tree" "$T/refused.err" && [ ! -e "$T/repo/out/runs/discount-plain-1.json" ]'
check "a run whose out dir sits below a CLAUDE.md is refused" \
  '! "${PY[@]}" run "$T/cases" "$T/up/out" --runs 1 2>"$T/refused.err" && grep -q "CLAUDE.md is above it" "$T/refused.err"'
check "a run with no REVIEWER_MODEL is refused" '! env -u REVIEWER_MODEL "${PY[@]}" run "$T/cases" "$T/nomodel" --runs 1 2>/dev/null'
check "a grade with no JUDGE_MODEL is refused" '! env -u JUDGE_MODEL "${PY[@]}" grade "$T/cases" "$T/nomodel" 2>/dev/null'
check "the fixture cases pass the check" '"${PY[@]}" check "$T/cases" >/dev/null'
mkdir -p "$T/badcases/nokey" && jq '.items = [] | .id = "nokey"' "$T/cases/discount/case.json" > "$T/badcases/nokey/case.json"
cp "$T/cases/discount/ticket.md" "$T/badcases/nokey/"
check "a case with no key that is not a control fails the check" '! "${PY[@]}" check "$T/badcases" >/dev/null'
check "a checkout with no config takes the plans dir its record sits in" \
  '[ "$(python3 -I -c "import sys; sys.path.insert(0, sys.argv[1]); import replay, pathlib; print(replay.plans_dir({\"record\": \".claude/plans/x-decisions.md\"}, pathlib.Path(sys.argv[2])))" "$HERE" "$T/repo")" = .claude/plans ]'

echo "compare"
batch() {  # <dir> <reviews of 8 that hit both items of each case, or a comma list per case> <graded reviews per case, of 8 run> <blocker-raising control reviews>
  mkdir -p "$1" && python3 -I -c '
import json, sys
d, h, g, c = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:])
hs = [int(x) for x in h.split(",")] if "," in h else [int(h)] * 6
cases = {f"c{i}": {"control": False, "items": 2, "attempted": 8, "void": 0} for i in range(6)}
cases["ctl"] = {"control": True, "items": 0, "attempted": 8, "void": 0}
zero = {"wrong": 0, "accepted": 0, "accepted_unseen": 0, "control": 0, "advisory_wrong": 0}
vs = [{"case": f"c{i}", "run": r, "score": 6.0 if r < round(hs[i] * g / 8) else 0.0, "against": zero} for i in range(6) for r in range(g)]
vs += [{"case": "ctl", "run": r, "score": 0.0, "against": dict(zero, control=int(r < c))} for r in range(g)]
json.dump({"lane": {"cases": cases, "verdicts": vs}}, open(d + "/score.json", "w"))' "$@"
}
batch "$T/cmp/old" 4 8 2; batch "$T/cmp/same" 4 8 2; batch "$T/cmp/near" 3 8 2; batch "$T/cmp/drop" 0 8 2
batch "$T/cmp/noisy" 4 8 8; batch "$T/cmp/split" 2,2,2,2,2,4 8 2; batch "$T/cmp/void" 4 2 0
check "an unchanged batch is no loss" '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/same" > "$T/cmp.log" && grep -q "Result: no loss" "$T/cmp/same/compare.md"'
check "a drop inside the spread of two unchanged batches is no loss" '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/near" > /dev/null'
check "a drop past the 5% tail but inside the 1.25% one is no loss: alpha is split across the four tests" \
  '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/split" > /dev/null && [ "$("${PY[@]}" compare "$T/cmp/old" "$T/cmp/split" --alpha 0.2 > /dev/null; echo $?)" = 1 ]'
check "a drop of E past its bar is a loss, exit 1" \
  '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/drop" > /dev/null; [ $? -eq 1 ] && jq -e ".tests[0].loss and (.tests[1].loss | not)" "$T/cmp/drop/compare.json" >/dev/null'
check "a rise of blockers on controls past its bar is a loss" \
  '! "${PY[@]}" compare "$T/cmp/old" "$T/cmp/noisy" > /dev/null && jq -e ".tests[1].loss and (.tests[0].loss | not)" "$T/cmp/noisy/compare.json" >/dev/null'
check "a batch where most runs reach no graded verdict is a loss, though the verdicts it has score as well" \
  '! "${PY[@]}" compare "$T/cmp/old" "$T/cmp/void" > /dev/null && jq -e "(.tests[0].loss | not) and .tests[3].loss" "$T/cmp/void/compare.json" >/dev/null'
mkdir -p "$T/cmp/thin" && jq '.lane.verdicts |= map(select(.case != "c0" or .run == 0))' "$T/cmp/same/score.json" > "$T/cmp/thin/score.json"
check "a case that goes thin only in the new batch is a loss" \
  '! "${PY[@]}" compare "$T/cmp/old" "$T/cmp/thin" > /dev/null && jq -e ".thin_new == [\"c0\"] and .tests[3].loss" "$T/cmp/thin/compare.json" >/dev/null'
mkdir -p "$T/cmp/voided" && jq '.lane.cases.c0.void = 7 | .lane.verdicts |= map(select(.case != "c0" or .run == 0))' "$T/cmp/same/score.json" > "$T/cmp/voided/score.json"
check "a case that goes thin only because the kit voided its runs is reported, not a loss" \
  '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/voided" > /dev/null && jq -e ".thin_new == [\"c0\"] and .void == [0, 7]" "$T/cmp/voided/compare.json" >/dev/null'
check "a case thin only in the old batch is left out, not a loss" \
  '"${PY[@]}" compare "$T/cmp/thin" "$T/cmp/same" > /dev/null && jq -e ".thin_old == [\"c0\"]" "$T/cmp/same/compare.json" >/dev/null'
jq '.lane.cases |= with_entries(.key |= sub("c0"; "x0")) | .lane.verdicts |= map(.case |= sub("c0"; "x0"))' "$T/cmp/same/score.json" > "$T/cmp/other.json" && mkdir -p "$T/cmp/other" && mv "$T/cmp/other.json" "$T/cmp/other/score.json"
batch "$T/cmp/one" 4 1 0
check "two batches with no case graded twice in both are refused, not read as no loss" '"${PY[@]}" compare "$T/cmp/one" "$T/cmp/one" > /dev/null 2>&1; [ $? -eq 2 ]'
check "batches of different case sets are refused" '"${PY[@]}" compare "$T/cmp/old" "$T/cmp/other" > /dev/null 2>&1; [ $? -eq 2 ]'

# The arms run dev-pipeline's run.sh and plain-review.sh from the checkout the kit sits in; an install has no such checkout.
if [ ! -f "$HERE/../../../dev-pipeline/skills/run/run.sh" ]; then
  echo "replay-selftest: $PASS passed, $FAIL failed"
  [ "$FAIL" -eq 0 ] || exit 1
  echo "SKIP: the kit runs dev-pipeline's run.sh from its own checkout, absent from an install — the run, grade, score and calibrate cases did not run"
  exit 77
fi

echo "run"
"${PY[@]}" run "$T/cases" "$T/out" --runs 1 --jobs 2 > "$T/run.log" 2>&1; rc=$?
check "the batch exits 0" "[ $rc -eq 0 ]"
for r in discount-lane-1 discount-plain-1 discount-blind-1 rename-lane-1 rename-plain-1 rename-blind-1; do
  check "$r returned a verdict" '[ "$(jq -r .status "$T/out/runs/$r.json")" = ok ]'
done
check "the lane arm posted the joined verdict, blind blocker matched to the lane's" \
  'jq -e ".text | test(\"(?m)^- \\\\[blocker\\\\] B1 \\\\[lane\\\\+blind\\\\]\")" "$T/out/runs/discount-lane-1.json" >/dev/null'
check "the lane arm's join added the plain review's control blocker" \
  'jq -e ".text | test(\"(?m)^verdict: needs-work\")" "$T/out/runs/rename-lane-1.json" >/dev/null'
check "the lane review session is told its PR and the ticket to read" \
  'grep -qF "You review PR #$(jq -r .pr "$T/cases/discount/case.json") of" "$T/out/runs/discount-lane-1/state/review-1.prompt" && grep -qF "gh issue view SHOP-7 --json" "$T/out/runs/discount-lane-1/state/review-1.prompt"'
check "the lane review session starts with the plain review's draft in its prompt" \
  'grep -qF "The rename breaks the reducer." "$T/out/runs/rename-lane-1/state/review-1.prompt"'
check "the lane arm ran pass 1, plain and the review session" \
  '[ "$(jq -r ".sessions | length" "$T/out/runs/discount-lane-1.json")" -eq 3 ]'
check "each run records the model and the CLI version" \
  '[ "$(jq -r "[.models[0], .cli] | join(\" \")" "$T/out/runs/discount-plain-1.json")" = "fake-model-1 0.0.0 (fake)" ]'
check "every session ran with project settings only and no MCP" \
  '[ -s "$FAKE_LOG" ] && [ -z "$(grep -v -- "--setting-sources project " "$FAKE_LOG")" ] && [ -z "$(grep -v -- "--strict-mcp-config" "$FAKE_LOG")" ]'
check "no session read user settings" '! grep -q "user,project" "$FAKE_LOG"'
check "every session runs at the user effortLevel, the one user setting kept" \
  '[ -s "$FAKE_LOG" ] && [ -z "$(grep -v -- "--effort high" "$FAKE_LOG")" ] && [ "$(jq -r .effort "$T/out/runs/discount-lane-1.json")" = high ]'
check "no other user setting reaches a session" '! grep -q "user-model" "$FAKE_LOG"'

echo "grade and score"
"${PY[@]}" grade "$T/cases" "$T/out" > "$T/grade.log" 2>&1; grc=$?
check "grading exits 0 with every verdict graded against the key" "[ $grc -eq 0 ]"
check "the reviewer and judge models reach the sessions" 'grep -q -- "--model fake-reviewer" "$FAKE_LOG" && grep -q -- "--model fake-judge" "$FAKE_LOG"'
check "the grader saw no record rows and no arm name" \
  '! grep -qE "takes a flat amount|lane vs blind|plain-vs-lane|reviewed-by:" "$T/out/grades/discount/verdicts-blind.md"'
"${PY[@]}" score "$T/cases" "$T/out" > "$T/score.log" 2>&1
s="$T/out/score.json"
check "K1 is a blocker hit in every arm" \
  '[ "$(jq -r "[.lane, .plain, .blind | .items[\"discount:K1\"][\"blocker-hit\"]] | join(\",\")" "$s")" = "1,1,1" ]'
check "a weight-3 blocker hit scores 3" 'jq -e ".blind.spread == [3, 3]" "$s" >/dev/null'
check "a finding on a record-only decision counts as unseen for plain, as accepted for the lane" \
  '[ "$(jq -r "[.plain.against.accepted_unseen, .plain.against.accepted, .lane.against.accepted, .lane.against.accepted_unseen] | join(\",\")" "$s")" = "1,0,1,0" ]'
check "a blocker on the control counts against plain and the lane, not blind" \
  '[ "$(jq -r "[.lane, .plain, .blind | .against.control] | join(\",\")" "$s")" = "1,1,0" ]'
mkdir -p "$T/nograde" && cp -R "$T/out/runs" "$T/nograde/"
check "a batch whose runs reached no graded verdict at all still scores, each arm at zero graded runs" \
  '"${PY[@]}" score "$T/cases" "$T/nograde" > /dev/null 2>&1 && grep -q "^| lane | 0 | – |" "$T/nograde/score.md"'
mkdir -p "$T/voidout/grades" && cp -R "$T/out/grades/rename" "$T/voidout/grades/" && cp -R "$T/out/runs" "$T/voidout/"
check "a batch with a case whose runs were all void still scores and writes its report" \
  '"${PY[@]}" score "$T/cases" "$T/voidout" > /dev/null 2>&1 && grep -q "^| lane | 1 |" "$T/voidout/score.md"'
check "one-run batches, one with a case all void, are refused as having nothing to compare, not as other case sets" \
  '"${PY[@]}" compare "$T/out" "$T/voidout" > /dev/null 2> "$T/cmp-void.err"; [ $? -eq 2 ] && grep -q "nothing to compare" "$T/cmp-void.err"'

echo "calibrate"
"${PY[@]}" calibrate "$T/cases" "$T/out/grades/discount" "$T/cal" > "$T/cal.log" 2>&1
REPLAY_EFFORT=low "${PY[@]}" run "$T/cases" "$T/out-low" --only discount --arms blind --runs 1 > /dev/null 2>&1
check "an explicit REPLAY_EFFORT overrides the user effortLevel" \
  '[ "$(jq -r .effort "$T/out-low/runs/discount-blind-1.json")" = low ] && grep -q -- "--effort low" "$FAKE_LOG"'
check "a regrade of the control's stored grades agrees on its wrong findings" \
  '"${PY[@]}" calibrate "$T/cases" "$T/out/grades/rename" "$T/cal-ctl" >/dev/null 2>&1 && jq -e ".wrong.stored == .wrong.both and .wrong.both > 0 and (.disagreements | length) == 0" "$T/cal-ctl/calibration.json" >/dev/null'
mkdir -p "$T/nomap" && cp "$T/out/grades/discount/verdicts-blind.md" "$T/out/grades/discount/grades.json" "$T/nomap/"
check "a grade dir with no mapping takes each verdict's case from its id" \
  '"${PY[@]}" calibrate "$T/cases" "$T/nomap" "$T/cal-nomap" >/dev/null 2>&1 && jq -e ".items == 3" "$T/cal-nomap/calibration.json" >/dev/null'
check "a regrade of stored grades by the same grader agrees on every item" \
  '[ "$(jq -r "[.items, .exact] | join(\",\")" "$T/cal/calibration.json")" = "3,3" ]'

echo "run.sh drift"
check "run.sh still defines what the lane arm calls" '"${PY[@]}" run-functions "$T/f.sh" && bash -n "$T/f.sh" && bash -n "$T/f.sh.flags"'

if [ "$FAIL" -ne 0 ]; then
  echo "--- logs"; tail -n 40 "$T/run.log" "$T/grade.log" "$T/score.log" "$T/cal.log" 2>/dev/null
  for f in "$T"/out/runs/*/lane.log; do echo "== $f"; tail -n 20 "$f"; done
fi
echo "replay-selftest: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
