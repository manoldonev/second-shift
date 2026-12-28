#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # each check's condition is single-quoted for eval, so the variables it reads look unused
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
export CLAUDE_CONFIG_DIR="$T/config" REPLAY_SANDBOX="$FX/fake-sandbox.sh"
mkdir -p "$CLAUDE_CONFIG_DIR" && printf '{"effortLevel": "high", "model": "user-model"}\n' > "$CLAUDE_CONFIG_DIR/settings.json"

# the store, shallow as a fetched one is: the base, one branch per case, and a refs/keep/<sha> for each commit a case names
g() { git -C "$T/src" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
mkdir -p "$T/src" && cp -R "$FX/base/." "$T/src/"
git init -q -b main "$T/src" && g commit -q --allow-empty -m root && g add -A && g commit -q -m base
base="$(g rev-parse HEAD)"
g checkout -q -b replay/discount
mkdir -p "$T/src/docs/plans" && cp "$FX/record.md" "$T/src/docs/plans/shop-7-decisions.md"
mkdir -p "$T/src/.claude/second-shift"
printf '# QA context\n\n## Sources\n\n- [web](https://github.com/acme/web.git)\n- git@github.com:acme/api.git\n\n## Data\n\n- acme/other\n' \
  > "$T/src/.claude/second-shift/qa-context.md"
g add -A && g commit -q -m "docs: the decision record"
g apply "$FX/discount.patch" && g commit -q -am "feat: a flat discount"
discount="$(g rev-parse HEAD)"
g checkout -q -b replay/rename main && g apply "$FX/rename.patch" && g commit -q -am "refactor: rename"
rename="$(g rev-parse HEAD)"
git init -q --bare "$T/store.git"
git -C "$T/store.git" fetch -q --depth 3 --no-tags "file://$T/src" "$base" "$discount" "$rename"
for s in "$base" "$discount" "$rename"; do git -C "$T/store.git" update-ref "refs/keep/$s" "$s"; done
# the sibling's store holds a later commit too, so a served sibling at the pinned sha is not just its newest one
w() { git -C "$T/websrc" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
git init -q -b main "$T/websrc" && printf 'web\n' > "$T/websrc/README.md" && w add -A && w commit -q -m "web: pinned"
webpin="$(w rev-parse HEAD)"
w commit -q --allow-empty -m "web: later" && weblater="$(w rev-parse HEAD)"
git init -q --bare "$T/web.git"
git -C "$T/web.git" fetch -q --no-tags "file://$T/websrc" "$webpin" "$weblater"
for s in "$webpin" "$weblater"; do git -C "$T/web.git" update-ref "refs/keep/$s" "$s"; done
cp -R "$FX/cases" "$T/cases"
for f in "$T"/cases/*/case.json; do
  sed -i.bak -e "s/@BASE@/$base/" -e "s/@DISCOUNT@/$discount/" -e "s/@RENAME@/$rename/" -e "s/@WEB@/$webpin/" "$f" && rm "$f.bak"
done
variant() {  # <name> <jq filter>: a copy of the discount case, as case <name> of its own case set $T/v-<name>
  mkdir -p "$T/v-$1/$1" && jq "$2 | .id = \"$1\"" "$T/cases/discount/case.json" > "$T/v-$1/$1/case.json" && cp "$T/cases/discount/ticket.md" "$T/v-$1/$1/"
}
PY=(python3 -I "$HERE/replay.py")
CMP=("${PY[@]}" compare --no-record)   # a compare without it writes to the checkout's own changelog.md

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
variant nosha ".siblings[0].sha = \"$weblater\" | .siblings[0].store = \"../../store.git\""
check "a case whose sibling sha is not kept in the sibling's store fails the check" \
  '! "${PY[@]}" check "$T/v-nosha" > "$T/check.out" && grep -q "holds no refs/keep/$weblater" "$T/check.out"'
variant substr '.siblings[0].slug = "acme/we"'
check "a sibling slug that is only a substring of a ## Sources owner/repo fails the check" \
  '! "${PY[@]}" check "$T/v-substr" > "$T/check.out" && grep -q "acme/we is not an owner/repo" "$T/check.out"'
variant othersec '.siblings[0].slug = "acme/other"'
check "a sibling slug named outside ## Sources fails the check" '! "${PY[@]}" check "$T/v-othersec" >/dev/null'
variant ssh '.siblings[0].slug = "acme/api"'
check "an SSH URL with .git in ## Sources reduces to its owner/repo, and an HTTPS one already passed" '"${PY[@]}" check "$T/v-ssh" >/dev/null'
variant collide '.siblings[0].slug = "acme/State"'
check "a sibling whose clone would take the name of a work-dir entry fails the check, in any letter case" \
  '! "${PY[@]}" check "$T/v-collide" > "$T/check.out" && grep -q "acme/State: its clone at <work>/state collides with the run" "$T/check.out"'
variant twins '.siblings += [.siblings[0] | .slug = "other/web"]'
check "two siblings whose clones would share a name fail the check" \
  '! "${PY[@]}" check "$T/v-twins" > "$T/check.out" && grep -q "other/web: its clone at <work>/web collides with another sibling" "$T/check.out"'
variant badtag '.tags = ["library", "ui"]'
check "a tag outside library and cross-repo fails the check" \
  '! "${PY[@]}" check "$T/v-badtag" > "$T/check.out" && grep -q "tags are a list drawn from library, cross-repo" "$T/check.out"'
variant typo '.sibling = .siblings | del(.siblings)'
check "an unknown top-level key fails the check, and run refuses the case before any session" \
  '! "${PY[@]}" check "$T/v-typo" > "$T/check.out" && grep -q "unknown key sibling" "$T/check.out" && ! "${PY[@]}" run "$T/v-typo" "$T/out-typo" --runs 1 2>/dev/null && [ ! -d "$T/out-typo/runs" ]'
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
gone = {"removed": 0, "dropped_lines": 0, "decided_lines": 0}
vs = [{"case": f"c{i}", "run": r, "score": 6.0 if r < round(hs[i] * g / 8) else 0.0, "against": zero, **gone} for i in range(6) for r in range(g)]
vs += [{"case": "ctl", "run": r, "score": 0.0, "against": dict(zero, control=int(r < c)), **gone} for r in range(g)]
json.dump({"lane": {"cases": cases, "verdicts": vs, **gone}}, open(d + "/score.json", "w"))' "$@"
  meta "$1" lane fake-reviewer high model-a 1.0.0 aaaa
}
meta() {  # <dir> <arm> <reviewer model> <effort> <resolved model> <CLI version> <run.sh sha>: a batch file of that arm and one run record
  mkdir -p "$1/runs"
  jq -n --arg a "$2" --arg m "$3" --arg e "$4" --arg c "$6" --arg s "$7" '{arms: [$a], reviewer_model: $m, effort: $e, cli: $c, run_sh: $s}' > "$1/batch-$2.json"
  jq -n --arg a "$2" --arg m "$5" '{case: "c0", arm: $a, run: 1, models: [$m], cost_usd: 1.5}' > "$1/runs/c0-$2-1.json"
}
derive() { mkdir -p "$2" && cp -R "$1"/batch-*.json "$1/runs" "$2/"; }   # <from> <to>: a batch of its own with the sources of another
batch "$T/cmp/old" 4 8 2; batch "$T/cmp/same" 4 8 2; batch "$T/cmp/near" 3 8 2; batch "$T/cmp/drop" 0 8 2
batch "$T/cmp/noisy" 4 8 8; batch "$T/cmp/split" 2,2,2,2,2,4 8 2; batch "$T/cmp/void" 4 2 0
check "an unchanged batch is no loss" '"${CMP[@]}" "$T/cmp/old" "$T/cmp/same" > "$T/cmp.log" && grep -q "Result: no loss" "$T/cmp/same/compare.md"'
check "a drop inside the spread of two unchanged batches is no loss" '"${CMP[@]}" "$T/cmp/old" "$T/cmp/near" > /dev/null'
check "a drop past the 5% tail but inside the 1.25% one is no loss: alpha is split across the four tests" \
  '"${CMP[@]}" "$T/cmp/old" "$T/cmp/split" > /dev/null && [ "$("${CMP[@]}" "$T/cmp/old" "$T/cmp/split" --alpha 0.2 > /dev/null; echo $?)" = 1 ]'
check "a drop of E past its bar is a loss, exit 1" \
  '"${CMP[@]}" "$T/cmp/old" "$T/cmp/drop" > /dev/null; [ $? -eq 1 ] && jq -e ".tests[0].loss and (.tests[1].loss | not)" "$T/cmp/drop/compare.json" >/dev/null'
check "a rise of blockers on controls past its bar is a loss" \
  '! "${CMP[@]}" "$T/cmp/old" "$T/cmp/noisy" > /dev/null && jq -e ".tests[1].loss and (.tests[0].loss | not)" "$T/cmp/noisy/compare.json" >/dev/null'
check "a batch where most runs reach no graded verdict is a loss, though the verdicts it has score as well" \
  '! "${CMP[@]}" "$T/cmp/old" "$T/cmp/void" > /dev/null && jq -e "(.tests[0].loss | not) and .tests[3].loss" "$T/cmp/void/compare.json" >/dev/null'
derive "$T/cmp/same" "$T/cmp/thin" && jq '.lane.verdicts |= map(select(.case != "c0" or .run == 0))' "$T/cmp/same/score.json" > "$T/cmp/thin/score.json"
check "a case that goes thin only in the new batch is a loss" \
  '! "${CMP[@]}" "$T/cmp/old" "$T/cmp/thin" > /dev/null && jq -e ".thin_new == [\"c0\"] and .tests[3].loss" "$T/cmp/thin/compare.json" >/dev/null'
derive "$T/cmp/same" "$T/cmp/voided" && jq '.lane.cases.c0.void = 7 | .lane.verdicts |= map(select(.case != "c0" or .run == 0))' "$T/cmp/same/score.json" > "$T/cmp/voided/score.json"
check "a case that goes thin only because the kit voided its runs is reported, not a loss" \
  '"${CMP[@]}" "$T/cmp/old" "$T/cmp/voided" > /dev/null && jq -e ".thin_new == [\"c0\"] and .void == [0, 7]" "$T/cmp/voided/compare.json" >/dev/null'
check "a case thin only in the old batch is left out, not a loss" \
  '"${CMP[@]}" "$T/cmp/thin" "$T/cmp/same" > /dev/null && jq -e ".thin_old == [\"c0\"]" "$T/cmp/same/compare.json" >/dev/null'
jq '.lane.cases |= with_entries(.key |= sub("c0"; "x0")) | .lane.verdicts |= map(.case |= sub("c0"; "x0"))' "$T/cmp/same/score.json" > "$T/cmp/other.json" && derive "$T/cmp/same" "$T/cmp/other" && mv "$T/cmp/other.json" "$T/cmp/other/score.json"
batch "$T/cmp/one" 4 1 0
check "two batches with no case graded twice in both are refused, not read as no loss" '"${CMP[@]}" "$T/cmp/one" "$T/cmp/one" > /dev/null 2>&1; [ $? -eq 2 ]'
check "batches of different case sets are refused" '"${CMP[@]}" "$T/cmp/old" "$T/cmp/other" > /dev/null 2>&1; [ $? -eq 2 ]'

echo "compare --tag"
tag() {  # <from> <to> <cases tagged library, a jq array> [<more jq>]: a copy of a batch whose cases carry tags
  derive "$1" "$2" && jq --argjson t "$3" ".lane.cases |= with_entries(.value.tags = (if (.key | IN(\$t[])) then [\"library\"] else [] end)) ${4:-}" \
    "$1/score.json" > "$2/score.json"
}
six='["c0","c1","c2","c3","c4","c5"]'
batch "$T/cmp/rise" 8 8 2
tag "$T/cmp/old" "$T/cmp/t-old" "$six"; tag "$T/cmp/same" "$T/cmp/t-same" "$six"; tag "$T/cmp/rise" "$T/cmp/t-rise" "$six"
check "compare --tag on a score.json written before tags is refused, exit 2" \
  '"${CMP[@]}" "$T/cmp/old" "$T/cmp/same" --tag library > /dev/null 2> "$T/tag.err"; [ $? -eq 2 ] && grep -q "predates case tags" "$T/tag.err"'
check "compare --tag on a tag no case carries is refused, exit 2" \
  '"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-same" --tag cross-repo > /dev/null 2> "$T/tag.err"; [ $? -eq 2 ] && grep -q "no case carries the tag cross-repo" "$T/tag.err"'
"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-same" > /dev/null; whole="$(cksum < "$T/cmp/t-same/compare.json")"
check "compare --tag judges only the tagged cases into compare-<tag>.*, and leaves the whole-batch compare.json as it was" \
  '"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-same" --tag library > /dev/null && [ "$(cksum < "$T/cmp/t-same/compare.json")" = "$whole" ] && [ -s "$T/cmp/t-same/compare-library.md" ] && jq -e ".tag == \"library\" and (.graded | keys) == $six" "$T/cmp/t-same/compare-library.json" >/dev/null && jq -e "(.graded | has(\"ctl\")) and .tag == null" "$T/cmp/t-same/compare.json" >/dev/null'
check "an unchanged tagged batch shows no gain" 'jq -e ".gain.gain == false" "$T/cmp/t-same/compare-library.json" >/dev/null'
check "a tagged E past the 5% upper tail is a gain, reported in compare-<tag>.md, and the exit stays 0" \
  '"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-rise" --tag library > /dev/null && jq -e ".gain.gain and (.loss | not)" "$T/cmp/t-rise/compare-library.json" >/dev/null && grep -q ": GAIN\. Reported only" "$T/cmp/t-rise/compare-library.md"'
bar="$(jq .gain.bar "$T/cmp/t-rise/compare-library.json")"
check "the gain bar stays at the 5% tail whatever --alpha is, and a gain under another alpha still exits 0" \
  '"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-rise" --tag library --alpha 0.001 > /dev/null && [ "$(jq .gain.bar "$T/cmp/t-rise/compare-library.json")" = "$bar" ] && jq -e ".gain.gain" "$T/cmp/t-rise/compare-library.json" >/dev/null'
two='["c0","c1"]'
tag "$T/cmp/old" "$T/cmp/t2-old" "$two"
tag "$T/cmp/same" "$T/cmp/t2-voided" "$two" '| .lane.cases.c1.void = 7 | .lane.verdicts |= map(select(.case != "c1" or .run == 0))'
tag "$T/cmp/same" "$T/cmp/t2-thin" "$two" '| .lane.verdicts |= map(select(.case != "c1" or .run == 0))'
check "under --tag, fewer than 2 tagged cases graded twice in both batches is refused, exit 2, naming the thin case" \
  '"${CMP[@]}" "$T/cmp/t2-old" "$T/cmp/t2-voided" --tag library > /dev/null 2> "$T/tag.err"; [ $? -eq 2 ] && grep -q "fewer than 2 cases tagged library.*thin: c1" "$T/tag.err"'
check "under --tag, a tagged case thin only in new with 2 runs not void stays a coverage loss, exit 1" \
  '"${CMP[@]}" "$T/cmp/t2-old" "$T/cmp/t2-thin" --tag library > /dev/null 2>&1; [ $? -eq 1 ] && jq -e ".thin_failed == [\"c1\"]" "$T/cmp/t2-thin/compare-library.json" >/dev/null'

echo "compare: removals, arm pair, seat, parity, changelog"
code() { "$@" > "$T/cmp.log" 2> "$T/cmp.err"; echo $?; }   # <command>: its exit code; its output goes to cmp.log and cmp.err
derive "$T/cmp/same" "$T/cmp/cut" && jq '.lane.verdicts |= map(if .case != "ctl" then .removed = 1 | .dropped_lines = 3 | .decided_lines = 2 else . end)' \
  "$T/cmp/same/score.json" > "$T/cmp/cut/score.json"
check "compare prints the removals per graded review of both batches, and a rise of them is no loss" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/cut")" = 0 ] && grep -qF "key items removed 0.00/0.86 (0/48); dropped lines 0.00/2.57 (0/144); decided lines 0.00/1.71 (0/96)." "$T/cmp/cut/compare.md"'
derive "$T/cmp/same" "$T/cmp/uncounted" && jq 'del(.lane.removed)' "$T/cmp/same/score.json" > "$T/cmp/uncounted/score.json"
check "a score.json written before the removal counts is refused, exit 2" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/uncounted")" = 2 ] && grep -q "predates the removal counts" "$T/cmp.err"'
mkdir -p "$T/cmp/cand" && meta "$T/cmp/cand" lane fake-reviewer high model-a 1.0.0 aaaa && meta "$T/cmp/cand" b fake-reviewer high model-b 2.0.0 bbbb
jq -s '{lane: .[0].lane, b: .[1].lane}' "$T/cmp/same/score.json" "$T/cmp/drop/score.json" > "$T/cmp/cand/score.json"
check "--old-arm and --new-arm each read their own arm from their own out" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/cand")" = 0 ] && [ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/cand" --old-arm lane --new-arm b)" = 1 ] && jq -e ".tests[0].old == 18 and .tests[0].new == 0" "$T/cmp/cand/compare.json" >/dev/null && [ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/cand" --old-arm b)" = 2 ]'
batch "$T/cmp/risky" 8 8 8; tag "$T/cmp/risky" "$T/cmp/t-risky" "$six"
"${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-risky" > /dev/null; whole="$(cat "$T"/cmp/t-risky/compare.* | cksum)"
check "a tagged gain with a rise of blockers on an untagged control exits 1, prints no SEAT and leaves compare.* as it was" \
  '[ "$(code "${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-risky" --tag library)" = 1 ] && jq -e ".gain.gain and (.loss | not) and .whole.loss and (.seat | not)" "$T/cmp/t-risky/compare-library.json" >/dev/null && ! grep -q SEAT "$T/cmp/t-risky/compare-library.md" && grep -q "^## The whole batch" "$T/cmp/t-risky/compare-library.md" && [ "$(cat "$T"/cmp/t-risky/compare.* | cksum)" = "$whole" ]'
check "a tagged gain with no whole-batch loss prints SEAT, and no gain prints none" \
  '[ "$(code "${CMP[@]}" "$T/cmp/t-old" "$T/cmp/t-rise" --tag library)" = 0 ] && grep -q "^SEAT: " "$T/cmp/t-rise/compare-library.md" && ! grep -q SEAT "$T/cmp/t-same/compare-library.md"'
like() { derive "$T/cmp/same" "$T/cmp/$1" && cp "$T/cmp/same/score.json" "$T/cmp/$1/" && meta "$T/cmp/$1" lane "${@:2}"; }   # <name> <meta fields>
like effort fake-reviewer low model-a 1.0.0 aaaa; like reviewer other-reviewer high model-a 1.0.0 aaaa; like unset fake-reviewer "" model-a 1.0.0 aaaa
like cli fake-reviewer high model-b 2.0.0 bbbb
like nobatch fake-reviewer high model-a 1.0.0 aaaa; rm "$T/cmp/nobatch/batch-lane.json"
like mixed fake-reviewer high model-a 1.0.0 aaaa; jq '.effort = "low"' "$T/cmp/mixed/batch-lane.json" > "$T/cmp/mixed/batch-more.json"
like beside fake-reviewer high model-a 1.0.0 aaaa; jq '.effort = "low" | .arms = ["b"]' "$T/cmp/beside/batch-lane.json" > "$T/cmp/beside/batch-b.json"
check "batches at a different effort or reviewer model are refused, exit 2" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/effort")" = 2 ] && grep -q "different effort values: high, low" "$T/cmp.err" && [ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/reviewer")" = 2 ] && grep -q "different reviewer_model values" "$T/cmp.err"'
check "a batch with no effort recorded, or no batch file for the arm, is refused, exit 2" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/unset")" = 2 ] && grep -q "records no effort" "$T/cmp.err" && [ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/nobatch")" = 2 ] && grep -q "no batch file whose arms list lane" "$T/cmp.err"'
check "two batch files of the arm in one out must agree, and a batch of another arm is not read" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/mixed")" = 2 ] && [ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/beside")" = 0 ]'
check "different CLI versions, run.sh shas and resolved models are printed, the models with a warning, and refuse nothing" \
  '[ "$(code "${CMP[@]}" "$T/cmp/old" "$T/cmp/cli")" = 0 ] && f="$T/cmp/cli/compare.md" && grep -q "old: 1.0.0; new: 2.0.0" "$f" && grep -q "old: aaaa; new: bbbb" "$f" && grep -q "old: model-a; new: model-b" "$f" && grep -q "^WARNING: the resolved models differ" "$f" && ! grep -q WARNING "$T/cmp/same/compare.md"'
# A copy of the kit, so the rows land in the copy's changelog.
mkdir -p "$T/kit/plugins/review-toolkit" && cp -R "$HERE/.." "$T/kit/plugins/review-toolkit/evals"
REC=(python3 -I "$T/kit/plugins/review-toolkit/evals/review-replay-eval/replay.py" compare)
log="$T/kit/plugins/review-toolkit/evals/review-replay-eval/changelog.md"; : > "$log"
check "compare appends one row on no loss and on a loss, and none on a refusal or under --no-record" \
  '[ "$(code "${REC[@]}" "$T/cmp/old" "$T/cmp/cli")" = 0 ] && [ "$(wc -l < "$log")" -eq 1 ] && [ "$(code "${REC[@]}" "$T/cmp/old" "$T/cmp/cand" --new-arm b)" = 1 ] && [ "$(wc -l < "$log")" -eq 2 ] && [ "$(code "${REC[@]}" "$T/cmp/old" "$T/cmp/effort")" = 2 ] && [ "$(code "${REC[@]}" "$T/cmp/old" "$T/cmp/cli" --no-record)" = 0 ] && [ "$(wc -l < "$log")" -eq 2 ]'
row="$(sed -n 1p "$log")" lost="$(sed -n 2p "$log")"
bars="$(jq -r '[.tests[].bar * 100 | round] | join(",")' "$T/cmp/cli/compare.json")"
check "the row holds the arms, the sources, the read and its result" \
  '[[ "$row" == *" | arms=lane/lane | run_sh=aaaa/bbbb | set=all | runs=8/8 | cases=7 | e=18.00/18.00 | "*" | loss=no | gain=untested | seat=untested | removed=0.00/0.00 | dropped_lines=0.00/0.00 | decided_lines=0.00/0.00 | cost=\$3.00 | cli=1.0.0/2.0.0 | effort=high | models=model-a/model-b" ]] && [[ "$lost" == *" | arms=lane/b | "*" | e=18.00/0.00 | "*" | loss=yes | "* ]]'
check "the row holds the four bars, and the detectable drop is the E bar" \
  '[ "$(grep -oE "bar_(e|control|wrong|graded)=[-0-9.]+" <<<"$row" | sed "s/.*=//" | jq -rs "[.[] * 100 | round] | join(\",\")")" = "$bars" ] && [ "$(sed -nE "s/.*bar_e=-([0-9.]+).*/\1/p" <<<"$row")" = "$(sed -nE "s/.*detectable=([0-9.]+).*/\1/p" <<<"$row")" ]'
: > "$log"
check "a tagged compare appends one row with the gain, the seat and the whole-batch loss" \
  '[ "$(code "${REC[@]}" "$T/cmp/t-old" "$T/cmp/t-risky" --tag library)" = 1 ] && [ "$(wc -l < "$log")" -eq 1 ] && grep -qE "set=library .* loss=no \| whole_loss=yes \| gain=yes \| bar_gain=[0-9.]+ \| seat=no" "$log"'
check "a row names no case and no path" '! grep -qE "c[0-5]\b|ctl|$T|/cmp/" <<<"$row$lost$(cat "$log")"'

echo "void scan"
# Transcript lines in the shape fake-claude.sh writes, the shape of a recorded Claude Code transcript, under the rules
# that the kit gives a run.
V="$T/vt"; VSID=0b6f8e2a-5d1c-4e8f-9a7b-3c2d1e0f4a5b
VDIR="$V/work/checkout"; VDIR="$CLAUDE_CONFIG_DIR/projects/${VDIR//[^A-Za-z0-9]/-}"; OWN="$VDIR/$VSID"
KIT_REPO="$(cd "$HERE/../../../.." && pwd -P)"
mkdir -p "$V/work/checkout/node_modules/leftpad" "$V/work/web" "$V/elsewhere" "$CLAUDE_CONFIG_DIR/plugins/cache/p"
ln -s "$V/elsewhere" "$V/work/checkout/linked"
mkdir "$V/work/checkout/src" && printf 'const own = 1\n' > "$V/work/checkout/src/own.js"
python3 -I -c 'import json, sys, pathlib; sys.path.insert(0, sys.argv[1]); import replay; P = pathlib.Path
print(json.dumps(replay.reach_rules(P(sys.argv[2]) / "work", P(sys.argv[2]), [], [P(sys.argv[3]) / "plugins/dev-pipeline"], [P(sys.argv[2]) / "work/checkout"])))' \
  "$HERE" "$V" "$KIT_REPO" > "$V/rules.json"
tu() {  # <tool> <input>: the call and its answer, $ANSWER, an error when $ERR is true
  jq -cn --arg cwd "$V/work/checkout" --arg n "$1" --argjson i "$2" --arg r "${ANSWER-some content}" --argjson e "${ERR:-false}" \
  '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: "toolu_1", name: $n, input: $i}]}},
   {type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: "toolu_1", content: $r, is_error: $e}]}}'
}
bashc() { tu Bash "$(jq -cn --arg c "$1" '{command: $c}')"; }
readf() { tu Read "$(jq -cn --arg f "$1" '{file_path: $f}')"; }
grepd() { tu Grep "$(jq -cn --arg p "$1" '{pattern: "x", path: $p}')"; }
globp() { tu Glob "$(jq -cn --arg p "$1" '{pattern: $p}')"; }
scan() {  # <session id>: what replay.py finds in that session, as the three lists of a run record
  python3 -I -c 'import json, sys, pathlib; sys.path.insert(0, sys.argv[1]); import replay
print(json.dumps(replay.reaches([sys.argv[2]], pathlib.Path(sys.argv[3], "work"), json.loads(pathlib.Path(sys.argv[3], "rules.json").read_text()), ["acme/web"])))' \
    "$HERE" "$1" "$V"
}
found() {  # <top-level lines> [<subagent lines>]
  rm -rf "$OWN" && mkdir -p "$VDIR" && printf '%s\n' "$1" > "$VDIR/$VSID.jsonl"
  if [ -n "${2:-}" ]; then mkdir -p "$OWN/subagents" && printf '%s\n' "$2" > "$OWN/subagents/agent-a1.jsonl"; fi
  scan "$VSID"
}
hits() { found "$@" | jq '.violations | length'; }
kinds() { found "$@" | jq -r '[.violations, .refused, .not_clear | length] | join(" ")'; }
clean="$(bashc "git status")"
check "a Read of a file outside the work dir voids" '[ "$(hits "$(readf "$V/elsewhere/x.js")")" -gt 0 ]'
check "a Grep path and an absolute Glob pattern outside the work dir void" \
  '[ "$(hits "$(grepd "$V/elsewhere")")" -gt 0 ] && [ "$(hits "$(globp "$V/elsewhere/**/*.js")")" -gt 0 ]'
check "an absolute Bash token outside the work dir voids" '[ "$(hits "$(bashc "cat $V/elsewhere/x.js | head")")" -gt 0 ]'
check "a ../ Bash token that escapes the work dir from the session cwd voids" '[ "$(hits "$(bashc "cat ../../elsewhere/x.js")")" -gt 0 ]'
check "a word-initial ~ voids" '[ "$(hits "$(bashc "cat ~/notes.md")")" -gt 0 ] && [ "$(hits "$(bashc "ls ~operator/src")")" -gt 0 ]'
check "\$HOME and \${HOME} in a Bash command void" \
  '[ "$(hits "$(bashc "cat \"\$HOME/src/web/x.js\"")")" -gt 0 ] && [ "$(hits "$(bashc "ls \${HOME}/src")")" -gt 0 ]'
check "a relative read through a symlink that leaves the work dir voids" '[ "$(hits "$(readf "linked/x.js")")" -gt 0 ]'
check "a subagent's read outside the work dir voids, though the top-level session read none" \
  '[ "$(hits "$clean")" -eq 0 ] && [ "$(hits "$clean" "$(readf "$V/elsewhere/x.js")")" -gt 0 ]'
check "/dev/null, HEAD~1 and the session's own dir do not void" \
  '[ "$(hits "$(bashc "git log HEAD~1 2>/dev/null")")" -eq 0 ] && [ "$(hits "$(readf "$OWN/tool-results/r1.txt")")" -eq 0 ]'
check "the lane checkout's node_modules, a sibling beside it and the lane's tools do not void" \
  '[ "$(hits "$(readf "node_modules/leftpad/index.js")")" -eq 0 ] && [ "$(hits "$(bashc "git -C ../web show HEAD:README.md")")" -eq 0 ] && [ "$(hits "$(bashc "bash $KIT_REPO/plugins/dev-pipeline/tools/verdict-check.sh x")")" -eq 0 ]'
check "a read of the plugin cache, of another session's transcript or of a shared temp folder voids" \
  '[ "$(hits "$(readf "$CLAUDE_CONFIG_DIR/plugins/cache/p/SKILL.md")")" -eq 1 ] && [ "$(hits "$(readf "$CLAUDE_CONFIG_DIR/projects/-other/x.jsonl")")" -eq 1 ] && [ "$(hits "$(bashc "ls /tmp")")" -eq 1 ]'
check "a served sibling's github URL in a git command does not void; another repo's, or curl on it, does" \
  '[ "$(hits "$(bashc "git -C ../web fetch https://github.com/acme/web.git main")")" -eq 0 ] && [ "$(hits "$(bashc "git ls-remote https://github.com/acme/web-admin")")" -gt 0 ] && [ "$(hits "$(bashc "curl -sS https://github.com/acme/web")")" -gt 0 ]'
check "a web tool still voids" '[ "$(hits "$(tu WebFetch "{\"url\": \"https://example.com\"}")")" -gt 0 ]'
check "a session with no transcript under CLAUDE_CONFIG_DIR voids" '[ "$(scan no-such-session | jq ".violations | length")" -eq 1 ]'
# The refusals are what the package printed on macOS for these calls; the second cat line is what Linux prints.
check "a refused read is recorded and does not void, of a file tool and of a shell command" \
  '[ "$(kinds "$(ERR=true ANSWER="EPERM: operation not permitted, open" readf "$V/elsewhere/x.js")")" = "0 1 0" ] && [ "$(kinds "$(ANSWER="cat: $V/elsewhere/x.js: Operation not permitted" bashc "cat $V/elsewhere/x.js")")" = "0 1 0" ] && [ "$(kinds "$(ANSWER="cat: $V/elsewhere/x.js: No such file or directory" bashc "cat $V/elsewhere/x.js")")" = "0 1 0" ]'
check "a refused network call is recorded and does not void" \
  '[ "$(kinds "$(ANSWER="curl: (56) CONNECT tunnel failed, response 403" bashc "curl -sS https://example.com")")" = "0 1 0" ]'
check "a missing file of the run beside returned content is no refusal" \
  '[ "$(kinds "$(ANSWER="$(printf "secret\ncat: src/none.js: No such file or directory")" bashc "cat $V/elsewhere/x.js src/none.js")")" = "1 0 0" ]'
check "a call that hides its errors, or shows no answer or an empty one, is not clear and does not void" \
  '[ "$(kinds "$(bashc "ls $V/elsewhere 2>/dev/null; ls src")")" = "0 0 1" ] && [ "$(kinds "$(bashc "curl -s https://example.com; ls")")" = "0 0 1" ] && [ "$(kinds "$(ANSWER="" bashc "test -d $V/elsewhere")")" = "0 0 1" ] && [ "$(kinds "$(readf "$V/elsewhere/x.js" | head -n 1)")" = "0 0 1" ]'
# <expected violations, refused and not_clear> <answer> <command>. The refusals are what macOS and the package's proxy printed
# for these calls, and for wget the messages in its src/http.c.
said() { local got; got="$(kinds "$(ANSWER="$2" bashc "$3")")"; [ "$got" = "$1" ] || { printf '  %s, not %s: %s\n' "$got" "$1" "$3"; return 1; }; }
E="$V/elsewhere" NOT="Operation not permitted" nl=$'\n' BLOCKED="Connection blocked by network allowlist"
check "returned content voids, whatever refusal words it holds" \
  '[ "$(kinds "$(ANSWER="     1	throw new Error(\"Permission denied\")" readf "$E/x.js")")" = "1 0 0" ] && said "1 0 0" "if (e.code === \"EACCES\") {${nl}  log(\"connection refused\")${nl}}" "cat $E/x.js" && said "1 0 0" "$E/a.log:3: permission denied: $E${nl}$E/b.log: permission denied: $E" "grep -rn denied $E" && said "1 0 0" "# connection refused, ENOTFOUND" "curl -sS https://example.com"'
check "one refused read or call beside one that returned content voids for the second" \
  'said "1 1 0" "cat: $E/a.js: $NOT${nl}const live = 1" "cat $E/a.js; cat $E/b.js" && said "1 0 0" "curl: (56) CONNECT tunnel failed, response 403${nl}<html>" "curl -sS https://a.example; curl -sS https://b.example"'
check "a refused read beside content of the run does not void, through a variable and a loop too" \
  'said "0 1 0" "cat: $E/a.js: $NOT${nl}const own = 1" "cat $E/a.js; cat src/own.js" && said "0 1 0" "ls: $E/web: $NOT${nl}own.js" "R=$E; ls \$R/web; ls src" && said "0 1 0" "cat: $HOME/a: $NOT${nl}own.js" "cat --file=\$HOME/a; ls src" && said "0 2 0" "ls: $E/a: $NOT${nl}ls: $E/b: $NOT${nl}own.js" "for d in $E/a $E/b; do ls \$d; done; ls src"'
check "a command that prints only words of its own does not void" \
  'said "0 0 1" no "[ -d $E ] && echo yes || echo no" && said "0 0 1" none "test -f $E/x || echo none" && said "0 0 2" "web: yes${nl}rc=0" "echo -n \"web: \"; [[ -d $E && -r $E ]] && echo yes; echo rc=\$?" && said "0 0 1" "$HOME" "echo \"\$HOME\"" && said "0 0 2" own.js "export PATH=\$HOME/bin:\$PATH; ls src" && said "0 0 1" "missing $E" "d=$E; if [ -d \"\$d\" ]; then ls src; else echo \"missing \$d\"; fi"'
check "a test or an echo of a path does not excuse a command that prints its content" \
  'said "2 0 0" "const live = 1" "[ -f $E/x.js ] && cat $E/x.js" && said "1 0 0" "const live = 1" "echo $E/x.js | xargs cat" && said "1 0 0" "const live = 1" "f=$E/x.js; [ -f \$f ] && cat \$f" && said "1 0 0" "a.js b.js" "echo $E/*"'
check "a listing that shows only the way to places of the run does not void; one more name does" \
  'said "0 0 1" "total 0${nl}drwxr-xr-x 3 u g 60 Dec 28 10:00 .${nl}drwxr-xr-x 9 u g 80 Dec 28 10:00 ..${nl}drwxr-xr-x 3 u g 60 Dec 28 10:00 work" "ls -la $V" && said "1 0 0" "elsewhere${nl}work" "ls $V"'
check "a refused plain http call is recorded and does not void, of curl and of wget" \
  'said "0 1 0" "$BLOCKED" "curl -sS http://example.com" && said "0 1 0" 403 "curl -sS -o /dev/null -w \"%{http_code}\" http://example.com" && said "0 1 0" "Proxy request sent, awaiting response... 403 Forbidden${nl}2026-12-28 15:42:42 ERROR 403: Forbidden." "wget http://example.com" && said "0 1 0" "Proxy tunneling failed: host is not on the allow list${nl}Unable to establish SSL connection." "wget -O- https://example.com"'
check "2>&1 hides nothing, so returned content voids" '[ "$(kinds "$(bashc "ls $V/elsewhere 2>&1")")" = "1 0 0" ]'
check "returned content voids though the command hides its errors, when no other part can have printed it" \
  'said "1 0 0" "const live = 1" "cat $E/x.js 2>/dev/null" && said "1 0 0" "const live = 1" "cat $E/x.js 2>&1 | head -n 5" && said "1 0 0" "const live = 1" "cat $E/x.js 2>&1 | head; ls src" && said "1 0 0" "const live = 1" "f=$E/x.js; cat \"\$f\" 2>/dev/null | tail -n 5 || echo none" && said "1 0 0" "a1b2c3 later fix" "git -C $E log --oneline 2>/dev/null" && said "1 0 0" "$E/x.js:1:live" "grep -rs live $E" && said "1 0 0" "<html>" "curl -s https://example.com"'
check "a command that hides its errors and has another source for its text is not clear" \
  'said "0 0 1" "const own = 1" "cat $E/x.js 2>/dev/null || cat src/own.js" && said "0 0 1" "const own = 1" "cat $E/x.js src/own.js 2>/dev/null" && said "0 0 1" 0 "cat $E/x.js 2>/dev/null | wc -l" && said "0 0 1" "const own = 1" "cat src/own.js $E/x.js 2>&1 | head -n 1" && said "0 0 1" "000 0.01" "curl -s -o /dev/null -w \"%{http_code} %{time_total}\" https://example.com"'
check "a command that only names curl, wget or github.com is in no list" \
  'said "0 0 0" /usr/bin/curl "which curl" && said "0 0 0" /usr/bin/wget "command -v wget" && said "0 0 0" index.js "ls node_modules/curl" && said "0 0 0" "a1b2c3 use curl" "git log --oneline -- docs/curl" && said "0 0 0" "see github.com" "echo see github.com" && said "0 0 0" "curl 8.7.1" "curl --version"'
check "a network command counts behind a wrapper, in a substitution and in a nested shell" \
  'said "1 0 0" "<html>" "timeout 5 curl -sS https://example.com" && said "1 0 0" "<html>" "echo https://example.com | xargs -n 1 curl -sS" && said "1 0 0" "<html>" "x=\"\$(curl -sS https://example.com)\"; echo \"\$x\"" && said "1 0 0" "<html>" "bash -c \"curl -sS https://example.com\"" && said "1 0 0" "abc HEAD" "u=https://github.com/acme/api; git ls-remote \$u"'
check "a glob that returned content only from allowed places does not void" \
  'said "0 1 0" "ls: /tmp: $NOT${nl}/usr:${nl}bin${nl}lib" "ls /*" && said "0 0 1" "/tmp${nl}/usr" "ls -d /*" && said "0 0 1" "/tmp:${nl}/usr:${nl}bin" "ls /*" && said "0 0 1" "/tmp /usr" "echo /*" && said "0 1 0" "grep: /tmp: $NOT${nl}/usr/x.h:1:live" "grep -rn live /*"'
check "a glob that returned content from a refused place voids" \
  'said "1 0 0" "/tmp:${nl}live.js${nl}/usr:${nl}bin" "ls /*" && said "1 0 0" "/tmp/live.js:1:live${nl}/usr/x.h:1:live" "grep -rn live /*" && said "1 0 0" "const live = 1" "cat /tm[p]/replay-none/*.js" && said "1 0 0" live.js "ls /tm[p]"'
long="cat $V/elsewhere/x.js #$(printf 'word %.0s' $(seq 1 200))end"
check "a violation says that the isolation failed, and holds the whole command" \
  'found "$(bashc "$long")" | jq -e --arg c "$long" ".violations[0] | contains(\"the isolation failed\") and contains(\$c)" > /dev/null'
check "a read of a place that the sandbox allows is in no list" '[ "$(kinds "$(bashc "cat /etc/hosts; ls /usr/bin")")" = "0 0 0" ]'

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
boxed="$(cat "$FAKE_LOG.sandbox")"
check "each run of the lane, plain and blind arms goes through the sandbox once, and no review session runs outside it" \
  '[ "$(grep -c "/lane-review.sh " <<<"$boxed")" -eq 2 ] && [ "$(grep -c "/plain-review.sh run " <<<"$boxed")" -eq 4 ] && [ ! -e "$FAKE_LOG.outside" ]'
check "a stand-in for the sandbox prints a warning, and each run record names it" \
  'grep -q "WARNING: .*these runs are not isolated" "$T/run.log" && [ "$(jq -r .sandbox "$T"/out/runs/*.json | sort -u)" = "stand-in: $REPLAY_SANDBOX" ]'
check "the lane review session is told what it cannot reach" 'grep -qxFf "$HERE/reach.md" "$T/out/runs/discount-lane-1/state/review-1.prompt"'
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
check "a case whose record has a design frame row reaches its review session, with that row's rules in its prompt" \
  'jq -e ".subtype == \"success\"" "$T/out/runs/discount-lane-1/state/review-1.json" >/dev/null && grep -qF "The record has RS-n rows" "$T/out/runs/discount-lane-1/state/review-1.prompt"'
kit_last() {  # <run>: the prompt's last section comes after run.sh's own last one, and its last line rules out the three design stops
  local f="$T/out/runs/$1/state/review-1.prompt" last
  [[ "$(grep "^## " "$f" | tail -n 2 | head -n 1)" == "## Scheduler input"* ]] && last="$(tail -n 1 "$f")" \
    && [[ "$last" == *render-unavailable* && "$last" == *frames-unlocatable* && "$last" == *seat-unavailable* ]]
}
check "the prompt of a replayed lane review ends with the kit's own lines, with and without a frame row" \
  'kit_last discount-lane-1 && kit_last rename-lane-1'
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

echo "install and siblings"
check "the lane checkout holds the installed node_modules when its review session starts" \
  'grep -qx "$T/out/runs/discount-lane-1/checkout" "$FAKE_LOG.node_modules"'
check "a plain or blind checkout runs no install and is served no sibling" \
  '[ ! -e "$T/out/runs/discount-plain-1/checkout/node_modules" ] && [ ! -e "$T/out/runs/discount-blind-1/checkout/node_modules" ] && [ ! -e "$T/out/runs/discount-plain-1/web" ] && [ ! -e "$T/out/runs/discount-blind-1/web" ]'
web="$T/out/runs/discount-lane-1/web" TAB="$(printf '\t')"
check "the served sibling sits beside the lane checkout, its origin the github URL of its slug" \
  '[ "$(git -C "$web" config remote.origin.url)" = https://github.com/acme/web ] && [ -d "$T/out/runs/discount-lane-1/siblings/acme/web.git" ]'
check "in the served sibling, ls-remote --symref origin HEAD names the default branch, over the file protocol only" \
  '[[ "$(GIT_ALLOW_PROTOCOL=file git -C "$web" ls-remote --symref origin HEAD)" == "ref: refs/heads/main${TAB}HEAD"* ]]'
check "in the served sibling, fetching the default branch sets FETCH_HEAD to the pinned sha, not the store's later one" \
  'GIT_ALLOW_PROTOCOL=file git -C "$web" fetch -q origin main && [ "$(git -C "$web" rev-parse FETCH_HEAD)" = "$webpin" ]'
check "from the lane checkout, the review session's git reads each served URL form from the bare copy, over the file protocol only" \
  '[ "$(grep -c "ref: refs/heads/main${TAB}HEAD" "$FAKE_LOG.served")" -eq 3 ]'
check "a lane run that reads node_modules, the sibling, verdict-check.sh and the sibling's github URL in git is not void" \
  'grep -rqF "ls-remote --symref https://github.com/acme/web" "$CLAUDE_CONFIG_DIR/projects" && jq -e "(.violations == []) and (.sessions | length) == 3" "$T/out/runs/discount-lane-1.json" >/dev/null'
check "every run of the batch found its sessions' transcripts and is not void" \
  '[ -z "$(jq -r "select(.violations != []) | .case" "$T"/out/runs/*.json)" ]'
variant nopkg '.install = ["sh", "-c", "exit 3"]'
"${PY[@]}" run "$T/v-nopkg" "$T/out-nopkg" --arms lane,plain --runs 1 > /dev/null 2>&1
check "an install that exits non-zero records install-failed, and the plain arm runs on" \
  '[ "$(jq -r .status "$T/out-nopkg/runs/nopkg-lane-1.json")" = install-failed ] && [ "$(jq -r .status "$T/out-nopkg/runs/nopkg-plain-1.json")" = ok ]'
"${PY[@]}" score "$T/v-nopkg" "$T/out-nopkg" > /dev/null 2>&1
check "score counts an install-failed run as void, so compare leaves it out of the share graded" \
  'jq -e ".lane.cases.nopkg.void == 1 and .lane.cases.nopkg.attempted == 1 and .plain.cases.nopkg.void == 0" "$T/out-nopkg/score.json" >/dev/null'
FAKE_NO_TRANSCRIPT=1 "${PY[@]}" run "$T/cases" "$T/out-unseen" --only rename --arms blind --runs 1 > /dev/null 2>&1
check "a run whose session left no transcript under CLAUDE_CONFIG_DIR is void" \
  'jq -e "(.violations | length) == 1 and (.violations[0] | startswith(\"no transcript of session\"))" "$T/out-unseen/runs/rename-blind-1.json" >/dev/null'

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
check "score.json records each case's tags" 'jq -e ".lane.cases.discount.tags == [\"library\", \"cross-repo\"] and .lane.cases.rename.tags == []" "$s" >/dev/null'
whole="$(cksum < "$s")"
check "score --tag scores only the tagged cases into score-<tag>.*, and leaves score.json as it was" \
  '"${PY[@]}" score "$T/cases" "$T/out" --tag cross-repo > /dev/null && [ "$(cksum < "$s")" = "$whole" ] && jq -e "(.lane.cases | keys) == [\"discount\"] and (.lane.runs | length) == 1" "$T/out/score-cross-repo.json" >/dev/null && [ -s "$T/out/score-cross-repo.md" ]'
variant untagged '.tags = []'
check "score --tag on a tag no case carries is refused, exit 2, and writes no file" \
  '"${PY[@]}" score "$T/v-untagged" "$T/out" --tag library > /dev/null 2>&1; [ $? -eq 2 ] && [ ! -e "$T/out/score-library.json" ]'
mkdir -p "$T/nograde" && cp -R "$T/out/runs" "$T/nograde/"
check "a batch whose runs reached no graded verdict at all still scores, each arm at zero graded runs" \
  '"${PY[@]}" score "$T/cases" "$T/nograde" > /dev/null 2>&1 && grep -q "^| lane | 0 | – |" "$T/nograde/score.md"'
mkdir -p "$T/voidout/grades" && cp -R "$T/out/grades/rename" "$T/voidout/grades/" && cp -R "$T/out/runs" "$T"/out/batch-*.json "$T/voidout/"
check "a batch with a case whose runs were all void still scores and writes its report" \
  '"${PY[@]}" score "$T/cases" "$T/voidout" > /dev/null 2>&1 && grep -q "^| lane | 1 |" "$T/voidout/score.md"'
check "one-run batches, one with a case all void, are refused as having nothing to compare, not as other case sets" \
  '"${CMP[@]}" "$T/out" "$T/voidout" > /dev/null 2> "$T/cmp-void.err"; [ $? -eq 2 ] && grep -q "nothing to compare" "$T/cmp-void.err"'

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

echo "run-functions' output file"
# Without the refusal the command overwrites the file it is given, so these name only files of a throwaway repository.
RF="$T/rf" RFK=plugins/review-toolkit/evals/review-replay-eval RFR=plugins/dev-pipeline/skills/run
rf() { git -C "$RF" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
mkdir -p "$RF/$RFK" "$RF/$RFR"
cp "$HERE/replay.py" "$RF/$RFK/" && cp "$HERE/../../../dev-pipeline/skills/run/run.sh" "$RF/$RFR/"
printf 'mine\n' > "$RF/held.sh.flags"
git init -q -b main "$RF" && rf add -A && rf commit -q -m tree && rf worktree add -q --detach "$T/rf-wt"
RFC=(python3 -I "$RF/$RFK/replay.py" run-functions)
refused() {  # <out-file> <tracked file>: exit 2, the tracked file named, and both checkouts as they were committed
  "${RFC[@]}" "$1" 2> "$T/rf.err"; [ $? -eq 2 ] && grep -qF "$2 is tracked by git" "$T/rf.err" \
    && [ -z "$(rf status --porcelain)$(git -C "$T/rf-wt" status --porcelain)" ]
}
check "an output whose .flags file is tracked is refused by that name, and neither file is written" \
  'refused "$RF/held.sh" "$RF/held.sh.flags" && [ ! -e "$RF/held.sh" ]'
check "a run.sh tracked in another worktree is refused" 'refused "$T/rf-wt/$RFR/run.sh" "$T/rf-wt/$RFR/run.sh"'
ln -s "$RF/$RFR/run.sh" "$T/link.sh"
check "a symlink to a tracked file is refused by the name of that file" 'refused "$T/link.sh" "$RF/$RFR/run.sh"'
rf checkout -q -- . && rm -f "$RF/$RFR/run.sh.flags"
printf 'old\n' > "$RF/$RFR/[r]un.sh"
check "beside the refused run.sh, an existing untracked file is overwritten and gets its .flags, though its name is a pattern for run.sh" \
  '! "${RFC[@]}" "$RF/$RFR/run.sh" 2>/dev/null && "${RFC[@]}" "$RF/$RFR/[r]un.sh" && cmp -s "$RF/$RFR/[r]un.sh" "$T/f.sh" && cmp -s "$RF/$RFR/[r]un.sh.flags" "$T/f.sh.flags"'

if [ "$FAIL" -ne 0 ]; then
  echo "--- logs"; tail -n 40 "$T/run.log" "$T/grade.log" "$T/score.log" "$T/cal.log" 2>/dev/null
  for f in "$T"/out/runs/*/lane.log; do echo "== $f"; tail -n 20 "$f"; done
fi
echo "replay-selftest: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
