#!/usr/bin/env bash
# shellcheck disable=SC2016  # expected lines hold literal backticks
# post-pending-review-selftest.sh — behavioral selftest for scripts/post-pending-review.sh.
#
# INVARIANTS GUARDED: one create-review call with no event, commit_id the report's line-2 sha; a report that fails
# verdict-check.sh, or a checker that cannot run, is refused with no gh call, in the post and in --check; each
# `## Findings` entry inside a hunk of base...sha is one right-side inline comment with its pillar tag and without its
# id, site and tier tag; the body leaves an inline note out, keeps one pointer line for an inline blocker, keeps a
# finding outside the diff in full, and counts the inline notes; the body opens with one attribution line, keeps every
# section, the KB block and the finding ids, and posts no head or visible join line, nor review-lead's own
# `Joined review:` line; the machine line posts last with no path or line in its f rows and no @-mention backticks, and is
# left out, with a line saying so, above 60,000 bytes or inside an open code fence; [blind], [lane+blind] and [blind: blocker] are dropped and [Scope completeness] posts as [Completeness]; the
# report file is left as it was; @-mentions outside code are backticked; a sha that is a PR commit but not the head
# posts with a moved-on line, one outside the PR posts nothing; an existing pending review blocks the post; a failed create is reported once, never through gh-bot.sh; no write besides the create; the head posts without
# the capped commit list; --check runs the same refusals and the moved-on line and writes nothing.
# The joined report comes from the real verdict-join.sh, and the checker is the real verdict-check.sh, each resolved the
# way review-lead resolves them.
#
# Operator-safe: a fake gh on PATH, a local git fixture, no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/post-pending-review.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/post-pending-review-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/bin"
# The fake answers with the raw shapes the GitHub REST API returns. "List reviews for a pull request" is an array of
# review objects carrying id, state (PENDING for an unsubmitted one, seen only by its author) and user.login; with no
# review it is []. A failed call: gh exits 1 and prints `gh: <message> (HTTP <code>)` on stderr, and "Create a review
# for a pull request" answers 422 Validation Failed. Sources:
# https://docs.github.com/en/rest/pulls/reviews#list-reviews-for-a-pull-request and
# https://docs.github.com/en/rest/pulls/reviews#create-a-review-for-a-pull-request; the same stderr shape is the one
# skills/run/run-verdict-selftest.sh replays for a failed write.
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
S="$FAKE_GH"
printf '%s\n' "$*" >> "$S/calls"
case "$1 $2" in
  "repo view") echo '{"nameWithOwner":"o/r"}' ;;
  "api user") echo '{"login":"tester","type":"User"}' ;;
  "pr view") jq -n --arg h "$(cat "$S/head")" --arg b "$(cat "$S/base")" '{headRefOid: $h, baseRefOid: $b}' ;;
  "api repos/o/r/pulls/7/commits") jq -R '{sha: .}' "$S/commits" | jq -s . ;;
  "api repos/o/r/pulls/7/reviews") cat "$S/reviews.json" 2>/dev/null || echo '[]' ;;
  "api --method")
    [ "$3 $4" = "POST repos/o/r/pulls/7/reviews" ] || { echo "fake gh: unhandled $*" >&2; exit 1; }
    in=""; while [ $# -gt 0 ]; do [ "$1" = --input ] && in="$2"; shift; done
    if [ -f "$S/create-fail" ]; then echo '{"message":"Validation Failed","status":"422"}'; cat "$S/create-fail" >&2; exit 1; fi
    cp "$in" "$S/payload.json"
    echo '{"id":99,"state":"PENDING","html_url":"https://github.com/o/r/pull/7#pullrequestreview-99"}' ;;
  *) echo "fake gh: unhandled $*" >&2; exit 1 ;;
esac
EOF
printf '%s\n' '#!/usr/bin/env bash' 'echo "$*" >> "$FAKE_GH/bot-calls"; exit 0' > "$T/bin/gh-bot.sh"
chmod +x "$T/bin/gh" "$T/bin/gh-bot.sh"

G="$T/repo"
git init -q "$G"; git -C "$G" config user.email selftest@example.invalid; git -C "$G" config user.name selftest
git -C "$G" config commit.gpgsign false
mkdir -p "$G/src"
lines() { seq 1 40 | awk -v p="$1" -v a="$2" -v b="$3" '{ print p $0 ((NR == a || NR == b) ? " changed" : "") }'; }
lines a 0 0 > "$G/src/a.ts"; lines b 0 0 > "$G/src/b.ts"
git -C "$G" add -A; git -C "$G" commit -qm base; BASE="$(git -C "$G" rev-parse HEAD)"
lines a 20 35 > "$G/src/a.ts"; git -C "$G" commit -qam head; H1="$(git -C "$G" rev-parse HEAD)"
lines a 20 36 > "$G/src/a.ts"; git -C "$G" commit -qam later; H2="$(git -C "$G" rev-parse HEAD)"

FENCE='```'
printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift review-lead (v9)' '' '## Summary' '' 'Not mergeable yet.' \
  'Ping @jdoe and @acme/platform-team; mail jdoe@example.com; `@not-a-mention` stays.' "${FENCE}text" '@fenced stays' "$FENCE" \
  'Fix every finding.' '' '## Findings' '' \
  '- [blocker] B1 [Security] src/a.ts:20 — Token leaks to @jdoe in the log. The logger prints the whole request.' \
  '  Scenario: a failed login → the token is in the log' '  Fix: redact it' \
  '- [note] N1 [Performance] src/b.ts:5 — slow' '  Fix: cache it' \
  '- [note] N2 [Maintainability] naming is unclear' '  Fix: rename it' \
  '- [note] N3 [Test Coverage] src/a.ts:17 — no test for the new branch' '  Fix: add a test' '' \
  '## Notes' '' 'Knowledge-base contributions:' '- kb/auth.md — the token is now scoped (change gap)' > "$T/lead.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:21 — the same leak' \
  '- [blocker] B2 src/a.ts:35 — off by one' '  Scenario: n = 0 → crash' '- [note] N1 src/d.ts:1 — style' > "$T/plain.md"
PT="$(bash "$HERE/plain-review-tools.sh")" || { echo "post-pending-review-selftest: no dev-pipeline verdict-join.sh to join with"; exit 1; }
bash "$PT/verdict-join.sh" "$T/lead.md" "$T/plain.md" --format report --lane-cost 1.2 --plain-cost 0.3 --lane-wall 100 --plain-wall 40 > "$T/joined.md"
grep -q '^lane vs blind: ' "$T/joined.md" && grep -q '^- \[blocker\] B2 \[blind\] src/a.ts:35' "$T/joined.md" && bash "$PT/verdict-check.sh" "$T/joined.md" >/dev/null \
  || { echo "post-pending-review-selftest: the join did not produce a checked report with a [blind] blocker"; exit 1; }
cp "$T/joined.md" "$T/joined.before"

# setup <name> <head> <base> <commit>... — one PR state
setup() { S="$T/$1"; mkdir -p "$S"; echo "$2" > "$S/head"; echo "$3" > "$S/base"; shift 3; printf '%s\n' "$@" > "$S/commits"; }
run() {
  local rc
  PATH="$T/bin:$PATH" FAKE_GH="$S" bash "$TOOL" --repo o/r --worktree "$G" 7 "$@" > "$S/out" 2> "$S/err"; rc=$?
  [ ! -f "$S/payload.json" ] || jq -r .body "$S/payload.json" > "$S/body.txt"
  return "$rc"
}
check() { PATH="$T/bin:$PATH" FAKE_GH="$S" bash "$TOOL" --check --repo o/r --worktree "$G" 7 "${1:-$T/joined.md}" > "$S/out" 2> "$S/err"; }
writes() { grep -cE -- '--method|-X ' "$S/calls" 2>/dev/null; }
creates() { grep -c '^api --method POST repos/o/r/pulls/7/reviews ' "$S/calls" 2>/dev/null; }
body() { cat "$S/body.txt"; }
mjson() { sed -n 's/^<!-- plain-vs-lane: \(.*\) -->$/\1/p'; }
# the report's machine line as the post must carry it: every key and row field but each row's path and line
sited() { grep '^<!-- plain-vs-lane: ' "$1" | mjson | jq -cS '.f |= map(del(.path, .line))'; }
section() { awk -v h="$1" '$0 == h { on = 1; next } /^## / { on = 0 } on' "$2"; }

echo "== post-pending-review.sh =="

setup head "$H1" "$BASE" "$H1"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && jq -e --arg s "$H1" '(has("event") | not) and .commit_id == $s' "$S/payload.json" >/dev/null \
  && ok "(p1) a report on the PR head makes one create-review call, with no event and the reviewed sha as commit_id" \
  || bad "(p1) rc=$rc creates=$(creates) err=$(cat "$S/err") payload=$(cat "$S/payload.json" 2>/dev/null)"
[ "$(body | sed -n 1p)" = 'Reviewed by second-shift review-lead (v9).' ] && ! grep -qE '^(verdict|reviewed|reason|reviewed-by): ' "$S/body.txt" \
  && [ "$(jq -r .commit_id "$S/payload.json")" = "$H1" ] \
  && ok "(p2) the body's first line names review-lead and its release, no head line is posted, and commit_id is line 2's sha" || bad "(p2) $(body | sed -n 1,3p)"
[ "$(body | grep -E '^##+ ')" = "$(grep -E '^##+ ' "$T/joined.md")" ] \
  && grep -qxF -- '- kb/auth.md — the token is now scoped (change gap)' "$S/body.txt" \
  && ! grep -qE '^(lane vs blind: |Joined review: )' "$S/body.txt" \
  && [ "$(body | tail -1 | mjson | jq -cS .)" = "$(sited "$T/joined.md")" ] && [ "$(body | tail -2 | head -1)" = '' ] \
  && [ "$(body | tail -3 | head -1)" = '- kb/auth.md — the token is now scoped (change gap)' ] \
  && [ "$(grep -c 'plain-vs-lane' "$S/body.txt")" = 1 ] \
  && [ "$(grep -oE '^- \[(blocker|note)\] [BN][0-9]+' "$S/body.txt" | awk '{ print $3 }' | tr '\n' ' ')" = 'B1 B2 N1 N2 N4 ' ] \
  && ok "(p3) the body keeps every section, the KB block and the finding ids, drops the lane vs blind line, and ends with the machine line after one blank line" \
  || bad "(p3) $(body)"
grep -qxF 'Ping `@jdoe` and `@acme/platform-team`; mail jdoe@example.com; `@not-a-mention` stays.' "$S/body.txt" \
  && grep -qxF '@fenced stays' "$S/body.txt" \
  && jq -e '.comments[] | select(.line == 20) | .body | startswith("[Security] Token leaks to `@jdoe` in the log.")' "$S/payload.json" >/dev/null \
  && ok "(p4) a bare @handle and @org/team are backticked in the body and an inline comment; an email and an @ in code are not" \
  || bad "(p4) $(body | sed -n 5,12p) comments=$(jq -c .comments "$S/payload.json")"
jq -e '[.comments[] | [.path, .line, .side]] == [["src/a.ts", 20, "RIGHT"], ["src/a.ts", 35, "RIGHT"], ["src/a.ts", 17, "RIGHT"]]' "$S/payload.json" >/dev/null \
  && jq -e '.comments[0].body == "[Security] Token leaks to `@jdoe` in the log. The logger prints the whole request.\nScenario: a failed login → the token is in the log\nFix: redact it"
    and .comments[1].body == "off by one\nScenario: n = 0 → crash" and .comments[2].body == "[Test Coverage] no test for the new branch\nFix: add a test"' "$S/payload.json" >/dev/null \
  && grep -qxF 'inline comments: 3; findings in the body only: 3' "$S/out" \
  && ok "(p5) each in-hunk finding is one right-side inline comment at its first site, with its pillar tag and without its id, site and tier tag" \
  || bad "(p5) comments=$(jq -c .comments "$S/payload.json") out=$(cat "$S/out")"
WANT="$(printf '%s\n' '' '- [blocker] B1 src/a.ts:20 — Token leaks to `@jdoe` in the log.' '- [blocker] B2 src/a.ts:35 — off by one' \
  '- [note] N1 [Performance] src/b.ts:5 — slow' '  Fix: cache it' '- [note] N2 [Maintainability] naming is unclear' '  Fix: rename it' \
  '' '- [note] N4 src/d.ts:1 — style' '' '1 note is an inline comment.' '')"
GOT="$(section '## Findings' "$S/body.txt")"
[ "$GOT" = "$WANT" ] && ! grep -q 'no test for the new branch\|Scenario: a failed login\|Scenario: n = 0' "$S/body.txt" \
  && ok "(p19) the body leaves the inline note out, keeps one pointer line per inline blocker, keeps each finding outside the diff in full, and counts the inline note" \
  || bad "(p19) findings in the body: $(tr '\n' '|' <<<"$GOT")"
lead2="$T/lead-two-notes.md"
sed 's/^- \[note\] N1 \[Performance\] src\/b.ts:5 — slow$/- [note] N1 [Performance] src\/a.ts:21 — slow/' "$T/lead.md" > "$lead2"
setup twonotes "$H1" "$BASE" "$H1"; run "$lead2"; rc=$?
[ "$rc" -eq 0 ] && [ "$(section '## Findings' "$S/body.txt" | grep -c .)" -eq 4 ] && grep -qxF '2 notes are inline comments.' "$S/body.txt" \
  && [ "$(section '## Findings' "$S/body.txt" | sed -n '$p')" = '' ] && grep -qxF 'inline comments: 3; findings in the body only: 1' "$S/out" \
  && ok "(p19) two inline notes are counted in the plural, and the unjoined report posts the same way" || bad "(p19) rc=$rc body=$(body | tr '\n' '|') err=$(cat "$S/err")"

setup refused "$H1" "$BASE" "$H1"
awk '{ print } $0 == "Fix every finding." { print ""; print "## Strengths"; print ""; print "- tidy" }' "$T/joined.md" > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 1 ] && [ ! -e "$S/calls" ] && grep -qF 'fails verdict-check.sh' "$S/err" && grep -qF 'unknown section: ## Strengths' "$S/err" \
  && ok "(p20) a report that fails verdict-check.sh posts nothing, makes no gh call, exits 1 and names the broken rule" || bad "(p20) rc=$rc calls=$(cat "$S/calls" 2>/dev/null) err=$(cat "$S/err")"
sed '1s/.*/verdict: approve/' "$T/joined.md" > "$S/approve.md"; check "$S/approve.md"; rc=$?
[ "$rc" -eq 1 ] && [ ! -e "$S/calls" ] && grep -qF 'approve with a blocker' "$S/err" \
  && ok "(p20) --check refuses an approve that carries findings before any gh call, so nothing is offered" || bad "(p20) rc=$rc err=$(cat "$S/err")"
OLD="$T/old-dp"; mkdir -p "$OLD/tools"; touch "$OLD/tools/plain-review.sh" "$OLD/tools/verdict-join.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "usage: verdict-check.sh <body-file> <record-at-head> <record-at-first>" >&2; exit 2' > "$OLD/tools/verdict-check.sh"
setup oldcheck "$H1" "$BASE" "$H1"; SECOND_SHIFT_DEV_PIPELINE_ROOT="$OLD" run "$T/joined.md"; rc=$?
[ "$rc" -eq 1 ] && [ ! -e "$S/calls" ] && grep -qF "format could not be checked (verdict-check.sh exit 2" "$S/err" \
  && ok "(p21) a checker with no one-argument mode cannot check the format: nothing posted, no gh call" || bad "(p21) rc=$rc err=$(cat "$S/err")"
rm "$OLD/tools/verdict-check.sh"; setup nocheck "$H1" "$BASE" "$H1"; SECOND_SHIFT_DEV_PIPELINE_ROOT="$OLD" run "$T/joined.md"; rc=$?
[ "$rc" -eq 1 ] && [ ! -e "$S/calls" ] && grep -qF 'has no verdict-check.sh' "$S/err" \
  && ok "(p21) a dev-pipeline with no checker: nothing posted, no gh call" || bad "(p21) rc=$rc err=$(cat "$S/err")"

setup moved "$H2" "$BASE" "$H1" "$H2"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(jq -r .commit_id "$S/payload.json")" = "$H1" ] \
  && grep -qxF "the PR has moved on: its head is now $H2, and this review sits on $H1" "$S/out" \
  && ok "(p6) a sha that is a PR commit but not the head posts, and says the PR has moved on" || bad "(p6) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup offpr "$H2" "$BASE" "$H2"; run "$T/joined.md"; rc=$?
[ "$rc" -ne 0 ] && [ "$(creates)" = 0 ] && grep -qF "the reviewed commit $H1 is not one of PR #7's commits" "$S/err" \
  && ok "(p7) a sha outside the PR's commits creates nothing, exits non-zero and says why" || bad "(p7) rc=$rc err=$(cat "$S/err")"

setup pending "$H1" "$BASE" "$H1"
printf '%s' '[{"id":54,"state":"COMMENTED","user":{"login":"tester"}},{"id":55,"state":"PENDING","user":{"login":"tester"},"html_url":"https://github.com/o/r/pull/7#pullrequestreview-55"}]' > "$S/reviews.json"
run "$T/joined.md"; rc=$?
[ "$rc" -ne 0 ] && ! grep -qE -- '--method|-X ' "$S/calls" && grep -qF 'pending review on PR #7: 55 ' "$S/err" \
  && ok "(p8) an existing pending review of the caller's: nothing created or deleted, a non-zero exit, and its id named" \
  || bad "(p8) rc=$rc calls=$(cat "$S/calls") err=$(cat "$S/err")"

setup fail "$H1" "$BASE" "$H1"; echo 'gh: Validation Failed (HTTP 422)' > "$S/create-fail"
GH="$T/bin/gh-bot.sh" run "$T/joined.md"; rc=$?
[ "$rc" -ne 0 ] && [ "$(creates)" = 1 ] && grep -qF 'gh: Validation Failed (HTTP 422)' "$S/err" && [ ! -e "$S/bot-calls" ] \
  && ok "(p9) a failed create prints gh's error, exits non-zero, is not retried and never goes through gh-bot.sh" \
  || bad "(p9) rc=$rc creates=$(creates) err=$(cat "$S/err") bot=$(cat "$S/bot-calls" 2>/dev/null)"

setup nojoin "$H1" "$BASE" "$H1"; run "$T/lead.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(body | sed -n 1p)" = 'Reviewed by second-shift review-lead (v9).' ] \
  && ! grep -q 'plain-vs-lane\|lane vs blind' "$S/body.txt" && [ "$(jq -r .commit_id "$S/payload.json")" = "$H1" ] \
  && ok "(p10) a report with no join lines is posted the same way, under the attribution line" || bad "(p10) rc=$rc err=$(cat "$S/err")"

setup reason "$H1" "$BASE" "$H1"
awk 'NR == 3 { print "reason: ticket-unreadable" } { print }' "$T/lead.md" > "$S/report.md"
bash "$PT/verdict-join.sh" "$S/report.md" '' --format report --why 'the blind review did not return' > "$S/joined.md"
run "$S/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(body | sed -n 1p)" = 'Reviewed by second-shift review-lead (v9).' ] \
  && ! grep -qE '^(verdict|reviewed|reason|reviewed-by): |^Joined review: |^lane vs blind: ' "$S/body.txt" \
  && [ "$(body | tail -1 | mjson | jq -cS .)" = "$(sited "$S/joined.md")" ] && grep -qF '"vd":{"lead":"needs-work","blind":null}' <<<"$(body | tail -1)" \
  && grep -qxF '## Notes' "$S/body.txt" && awk 'NR > 1 && $0 == "" && prev == "" { f = 1 } { prev = $0 } END { exit f }' "$S/body.txt" \
  && ok "(p22) a report with a reason line and no blind review posts no reason, Joined review or lane vs blind line, and ends with its machine line" \
  || bad "(p22) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|')"

setup tags "$H1" "$BASE" "$H1"
sed 's/^- \[note\] N2 \[Maintainability\] /- [note] N2 [Scope completeness] /; s/^- \[note\] N3 \[Test Coverage\] /- [note] N3 [Scope completeness] /' "$T/joined.md" > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && grep -qxF -- '- [note] N2 [Completeness] naming is unclear' "$S/body.txt" && grep -qxF -- '- [note] N4 src/d.ts:1 — style' "$S/body.txt" \
  && ! grep -qF '[blind]' "$S/body.txt" && ! grep -qF '[lane+blind]' "$S/body.txt" && ! grep -qF '[Scope completeness]' "$S/body.txt" \
  && jq -e '[.comments[] | .body | split("\n")[0]] == ["[Security] Token leaks to `@jdoe` in the log. The logger prints the whole request.", "off by one", "[Completeness] no test for the new branch"]' "$S/payload.json" >/dev/null \
  && ok "(p23) [lane+blind] [Security], [blind] and [Scope completeness] post as [Security], no tag and [Completeness], in the body and inline" \
  || bad "(p23) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|') comments=$(jq -c .comments "$S/payload.json" 2>/dev/null)"
setup splittag "$H1" "$BASE" "$H1"
sed 's/^- \[note\] N3 \[Test Coverage\] src\/a.ts:17 /- [note] N3 [Test Coverage] src\/a.ts:36 /' "$T/lead.md" > "$S/lead.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:35 — off by one' '- [blocker] B2 src/b.ts:6 — slow path' > "$S/plain.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$S/plain.md" --format report > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && grep -qxF -- '- [note] N3 [Test Coverage] [blind: blocker] src/a.ts:36 — no test for the new branch' "$S/report.md" \
  && grep -qxF -- '- [note] N1 [Performance] [blind: blocker] src/b.ts:5 — slow' "$S/report.md" \
  && ! grep -qF '[blind: blocker]' "$S/body.txt" && grep -qxF -- '- [note] N1 [Performance] src/b.ts:5 — slow' "$S/body.txt" \
  && jq -e '[.comments[] | select(.line == 36) | .body] == ["[Test Coverage] no test for the new branch\nFix: add a test"]' "$S/payload.json" >/dev/null \
  && ok "(p30) a note the join tagged [blind: blocker] posts without the tag, in the body and inline, and keeps its dimension tag" \
  || bad "(p30) rc=$rc err=$(cat "$S/err") report=$(grep '^- \[' "$S/report.md" | tr '\n' '|') body=$(body | tr '\n' '|') comments=$(jq -c .comments "$S/payload.json" 2>/dev/null)"
setup flip "$H1" "$BASE" "$H1"
printf '%s\n' 'verdict: approve' "reviewed: $H1" 'reviewed-by: second-shift review-lead' '' '## Summary' '' 'Mergeable as it is.' 'Nothing to do.' '' \
  '## Findings' '' 'None.' > "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report > "$S/report.md"
cp "$S/report.md" "$S/report.before"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && grep -qxF 'Fix the [blind] findings in Findings.' "$S/report.md" \
  && [ "$(body | sed -n 1p)" = 'Reviewed by second-shift review-lead.' ] && grep -qxF 'Fix the findings in Findings.' "$S/body.txt" \
  && ! grep -qF '[blind]' "$S/body.txt" && ! grep -q '^## Notes' "$S/body.txt" && [ "$(body | tail -1)" != '' ] \
  && ok "(p24) a blind-flipped report posts its Summary action without the [blind] tag, and drops the Notes heading the join lines alone filled" \
  || bad "(p24) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|')"
cmp -s "$S/report.md" "$S/report.before" && [ "$(sed -n 3p "$S/report.md")" = 'reviewed-by: second-shift review-lead' ] \
  && grep -q '^lane vs blind: ' "$S/report.md" && grep -q '^<!-- plain-vs-lane: ' "$S/report.md" \
  && cmp -s "$T/joined.md" "$T/joined.before" \
  && ok "(p25) the report file keeps its head lines, the lane vs blind line and the machine line after a post" \
  || bad "(p25) the report changed: $(diff "$S/report.before" "$S/report.md" | head -5)"

setup preflight "$H1" "$BASE" "$H1"
{ sed '/^## Notes$/,$d' "$T/lead.md"; printf '%s\n' '## Notes' '' 'design fidelity: Installed source not present; library conformance not checked.' \
  'Joined review: the blind review did not run, plain-review-tools: the dev-pipeline plugin is not installed.'; } > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && ! grep -qF 'Joined review:' "$S/body.txt" && ! grep -qF 'plain-review-tools' "$S/body.txt" \
  && grep -qxF 'design fidelity: Installed source not present; library conformance not checked.' "$S/body.txt" \
  && grep -qF 'Joined review: the blind review did not run' "$S/report.md" \
  && ok "(p26) review-lead's own Joined review line for a blind review that did not run is left out of the post and kept in the report" \
  || bad "(p26) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|')"

setup logins "$H1" "$BASE" "$H1"
printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift review-lead' '' '## Summary' '' 'Not mergeable yet.' 'Fix every finding.' '' \
  '## Findings' '' '- [blocker] B1 [Security] packages/@acme/ui/x.ts:3 — the token leaks' > "$S/lead.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 packages/@acme/ui/x.ts:3 — the same leak' > "$S/plain.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$S/plain.md" --format report --plain-cost 0.3 > "$S/report.md"
cp "$S/report.md" "$S/report.before"
mline="$(grep '^<!-- plain-vs-lane: ' "$S/report.md")"
run "$S/report.md"; rc=$?
posted="$(body | tail -1)"
[ "$rc" -eq 0 ] && grep -qF '"path":"packages/@acme/ui/x.ts","line":3' <<<"$mline" && [[ "$posted" == '<!-- plain-vs-lane: {'*'} -->' ]] \
  && ! grep -qE '"path"|"line"|@acme' <<<"$posted" && [ "$(mjson <<<"$posted" | jq -cS .)" = "$(sited "$S/report.md")" ] \
  && [ "$(mjson <<<"$posted" | jq -c '[.f[] | keys]')" = '[["category","class","distance","fate","id","pair","src"],["category","class","distance","fate","id","pair","src"]]' ] \
  && cmp -s "$S/report.md" "$S/report.before" \
  && [ "$(body | tail -2 | head -1)" = '' ] && ! grep -q '^## Notes' "$S/body.txt" && ! grep -qE '^(lane vs blind|Joined review): ' "$S/body.txt" \
  && ! grep -q 'left out' "$S/out" \
  && ok "(p27) the machine line posts last, after one blank line, its f rows without path and line and every other key and row field as the report has it; the report keeps the full line" \
  || bad "(p27) rc=$rc err=$(cat "$S/err") posted=$posted report=$mline"

setup oversize "$H1" "$BASE" "$H1"
{ printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift review-lead' '' '## Summary' '' 'Not mergeable yet.' 'Fix every finding.' '' \
    '## Findings' '' '- [blocker] B1 [Security] src/b.ts:3 — the token leaks'
  awk 'BEGIN { for (i = 0; i < 790; i++) { s = "  "; for (j = 0; j < 6; j++) s = s "padding "; print s "padding padding padding." } }'; } > "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report > "$S/report.md"
run "$S/report.md"; rc=$?
blen="$(LC_ALL=C wc -c < "$S/body.txt")"; mlen="$(grep '^<!-- plain-vs-lane: ' "$S/report.md" | LC_ALL=C wc -c)"
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$blen" -le 60000 ] && [ $((blen + 1 + mlen)) -gt 60000 ] && ! grep -q 'plain-vs-lane' "$S/body.txt" \
  && grep -qxF 'the hidden plain-vs-lane line was left out: the body with it would pass 60,000 bytes' "$S/out" \
  && grep -qF -- '- [blocker] B1 [Security] src/b.ts:3 — the token leaks' "$S/body.txt" \
  && ok "(p28) a body that would pass 60,000 bytes with the machine line posts every finding without it, and says the line was left out" \
  || bad "(p28) rc=$rc body=$blen line=$mlen out=$(cat "$S/out") err=$(cat "$S/err")"

setup openfence "$H1" "$BASE" "$H1"
printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift review-lead' '' '## Summary' '' 'Not mergeable yet.' 'Fix every finding.' '' \
  '## Findings' '' '- [blocker] B1 [Security] src/b.ts:3 — the token leaks' '  Fix: redact it, as in' "  ${FENCE}ts" '  redact(token)' > "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && ! grep -q 'plain-vs-lane' "$S/body.txt" \
  && grep -qxF 'the hidden plain-vs-lane line was left out: the body ends inside an open code fence' "$S/out" \
  && ok "(p29) a body that ends inside an open code fence posts without the machine line, and says the line was left out" \
  || bad "(p29) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") body=$(body | tr '\n' '|')"

setup nobase "$H1" 1111111111111111111111111111111111111111 "$H1"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && jq -e 'has("comments") | not' "$S/payload.json" >/dev/null \
  && grep -qxF "no inline comments: the PR's base commit 1111111111111111111111111111111111111111 could not be fetched" "$S/out" \
  && grep -qxF '  Scenario: a failed login → the token is in the log' "$S/body.txt" && grep -qF 'N3 [Test Coverage] src/a.ts:17' "$S/body.txt" \
  && ! grep -q 'inline comment\.$\|inline comments\.$' "$S/body.txt" \
  && ok "(p11) a base commit that cannot be fetched posts every finding in full in the body, with no inline comments, and says why" || bad "(p11) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"

setup capped "$H1" "$BASE" "$BASE"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(jq -r .commit_id "$S/payload.json")" = "$H1" ] && ! grep -q 'moved on' "$S/out" \
  && ok "(p14) the PR's head posts even when the PR's commit list, capped at 250, does not reach it" || bad "(p14) rc=$rc err=$(cat "$S/err")"

setup checkhead "$H1" "$BASE" "$H1"; check; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qxF "the report can be posted on PR #7 at $H1" "$S/out" && ! grep -q 'moved on' "$S/out" \
  && ok "(p15) --check on the PR head exits 0, says it can be posted and writes nothing" || bad "(p15) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup checkmoved "$H2" "$BASE" "$H1" "$H2"; check; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qxF "the PR has moved on: its head is now $H2, and the report reviewed $H1" "$S/out" \
  && ok "(p16) --check on a PR commit that is not the head says the PR has moved on, before any post" || bad "(p16) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup checkoffpr "$H2" "$BASE" "$H2"; check; rc=$?
[ "$rc" -eq 1 ] && [ "$(writes)" = 0 ] && grep -qF "the reviewed commit $H1 is not one of PR #7's commits" "$S/err" \
  && ok "(p17) --check on a sha outside the PR's commits exits 1 with the reason, so nothing is offered" || bad "(p17) rc=$rc err=$(cat "$S/err")"
setup checkpending "$H1" "$BASE" "$H1"
printf '%s' '[{"id":55,"state":"PENDING","user":{"login":"tester"},"html_url":"https://github.com/o/r/pull/7#pullrequestreview-55"}]' > "$S/reviews.json"
check; rc=$?
[ "$rc" -eq 1 ] && [ "$(writes)" = 0 ] && grep -qF 'pending review on PR #7: 55 ' "$S/err" \
  && ok "(p18) --check with a pending review of the caller's exits 1 and names it" || bad "(p18) rc=$rc err=$(cat "$S/err")"

setup badreport "$H1" "$BASE" "$H1"; sed 2d "$T/lead.md" > "$S/report.md"; run "$S/report.md"; rc=$?
[ "$rc" -eq 2 ] && [ ! -e "$S/calls" ] && ok "(p12) a report with no reviewed line on line 2 is refused before any gh call" || bad "(p12) rc=$rc"
setup oldreport "$H1" "$BASE" "$H1"; { echo 'reviewed-by: second-shift review-lead (v9)'; echo "reviewed: $H1"; sed 1,3d "$T/lead.md"; } > "$S/report.md"; run "$S/report.md"; rc=$?
[ "$rc" -eq 2 ] && [ ! -e "$S/calls" ] && grep -qF 'is not its verdict line' "$S/err" \
  && ok "(p12) a report in the old head-line order is refused before any gh call" || bad "(p12) rc=$rc err=$(cat "$S/err")"

allowed='^(repo view --json nameWithOwner|api user|pr view 7 --repo o/r --json headRefOid,baseRefOid|api repos/o/r/pulls/7/(commits|reviews) --paginate|api --method POST repos/o/r/pulls/7/reviews --input [^ ]+)$'
other="$(cat "$T"/*/calls | grep -vE "$allowed")"
[ -z "$other" ] && [ -s "$T/head/calls" ] && ! grep -q statuses "$T"/*/calls \
  && ok "(p13) across every case gh saw no statuses call and no write besides the one review create" || bad "(p13) other calls: $other"

echo "post-pending-review-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
