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
# `Joined review:` line, nor a dropped line of `## Notes`; the machine line posts last with no path or line in its f rows and no @-mention backticks, and is
# left out, with a line saying so, above 60,000 bytes or inside an open code fence; [blind], [lane+blind], [blind: blocker] and [outsider <id>] are dropped and [Scope completeness] posts as [Completeness]; the
# report file is left as it was; @-mentions outside code are backticked; a sha that is a PR commit but not the head
# posts with a moved-on line, one outside the PR posts nothing; a failed create is reported once; the head posts without
# the capped commit list; --check runs the same refusals and the moved-on line and writes nothing.
# An existing pending review is added to, never submitted or deleted: the inline findings as new comments, a review-lead
# body below its unchanged text, and a manual review's report as comments alone; a finding whose comment is refused, or
# a moved PR, goes to the text or, for a manual report, to the output; a manual report that adds nothing says so, in
# --check and in the post; --check prints its comments; --skip leaves a finding out. With --crops each named picture is uploaded once, after the checks; a picture with no upload leaves its
# reason and never stops the post. A frame-compare report posts inline comments alone, on the PR's head: a new review's text
# is the attribution line, and no review is created without a comment. No write besides the uploads, the one create, or the comments and the text.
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
# A review object also carries node_id and body (same REST page). GraphQL: PullRequestReviewComment has path, a nullable
# line, originalLine and body, and the thread of AddPullRequestReviewThreadPayload is nullable
# (https://docs.github.com/en/graphql/reference/pulls). For `gh api graphql`, gh prints the response body on stdout and
# `gh: <the errors' messages>` on stderr and fails, and --paginate prints one JSON document per page
# (https://raw.githubusercontent.com/cli/cli/trunk/pkg/cmd/api/api.go). An upload answers a JSON object with `url`, and
# 404 without write access (https://raw.githubusercontent.com/cli/cli/trunk/internal/attachments/client.go).
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
S="$FAKE_GH"
printf '%s\n' "$*" >> "$S/calls"
case "$1 $2" in
  "api repos/o/r") echo '{"id":4242,"full_name":"o/r"}'; exit 0 ;;
  "api graphql")
    if [ "$3" = --paginate ]; then cat "$S/pending-comments.json"; exit; fi
    q="$(jq -r .query "$4")"
    case "$q" in
      *"{ addPullRequestReviewThread("*)
        at="$(jq -r '.variables.input | "\(.path):\(.line)"' "$4")"
        if grep -qxF "$at" "$S/refuse" 2>/dev/null; then echo '{"data":{"addPullRequestReviewThread":null},"errors":[{"message":"the line is not in the diff"}]}'; echo 'gh: the line is not in the diff' >&2; exit 1; fi
        if grep -qxF "$at" "$S/nothread" 2>/dev/null; then echo '{"data":{"addPullRequestReviewThread":{"thread":null}}}'; exit 0; fi
        jq -c .variables.input "$4" >> "$S/threads"
        echo '{"data":{"addPullRequestReviewThread":{"thread":{"id":"PRRT_1"}}}}' ;;
      *"{ updatePullRequestReview("*)
        if [ -f "$S/update-fail" ]; then echo '{"errors":[{"message":"Body is too long"}]}'; cat "$S/update-fail" >&2; exit 1; fi
        jq -c .variables.input "$4" >> "$S/updates"
        echo '{"data":{"updatePullRequestReview":{"pullRequestReview":{"id":"PRR_55"}}}}' ;;
      *) echo "fake gh: unhandled query $q" | tee -a "$S/unhandled" >&2; exit 1 ;;
    esac
    exit 0 ;;
  "api --method")
    case "$4" in "https://uploads.github.com/user-attachments/assets?"*)
      n="${4#*name=}"; n="${n%%&*}"; printf '%s %s\n' "$n" "$(cat "${8}")" >> "$S/uploads"
      if grep -qxF "$n" "$S/upload-fail" 2>/dev/null; then echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; exit 1; fi
      echo "{\"url\":\"https://github.com/user-attachments/assets/up-$n\"}"; exit 0 ;;
    esac ;;
esac
case "$1 $2" in
  "repo view") echo '{"nameWithOwner":"o/r"}' ;;
  "api user") echo '{"login":"tester","type":"User"}' ;;
  "pr view") jq -n --arg h "$(cat "$S/head")" --arg b "$(cat "$S/base")" '{headRefOid: $h, baseRefOid: $b}' ;;
  "api repos/o/r/pulls/7/commits") jq -R '{sha: .}' "$S/commits" | jq -s . ;;
  "api repos/o/r/pulls/7/reviews")
    if [ -f "$S/reviews-later.json" ] && [ "$(grep -c 'pulls/7/reviews --paginate' "$S/calls")" -gt 1 ]; then cat "$S/reviews-later.json"
    else cat "$S/reviews.json" 2>/dev/null || echo '[]'; fi ;;
  "api --method")
    [ "$3 $4" = "POST repos/o/r/pulls/7/reviews" ] || { echo "fake gh: unhandled $*" >&2; exit 1; }
    in=""; while [ $# -gt 0 ]; do [ "$1" = --input ] && in="$2"; shift; done
    if [ -f "$S/create-fail" ]; then echo '{"message":"Validation Failed","status":"422"}'; cat "$S/create-fail" >&2; exit 1; fi
    cp "$in" "$S/payload.json"
    echo '{"id":99,"state":"PENDING","html_url":"https://github.com/o/r/pull/7#pullrequestreview-99"}' ;;
  *) echo "fake gh: unhandled $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$T/bin/gh"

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
# run <report> [option]...
run() {
  local rc r="$1"; shift
  PATH="$T/bin:$PATH" FAKE_GH="$S" bash "$TOOL" "$@" --repo o/r --worktree "$G" 7 "$r" > "$S/out" 2> "$S/err"; rc=$?
  [ ! -f "$S/payload.json" ] || jq -r .body "$S/payload.json" > "$S/body.txt"
  return "$rc"
}
check() { run "${1:-$T/joined.md}" --check "${@:2}"; }
writes() { grep -cE -- '--method|-X |^api graphql --input' "$S/calls" 2>/dev/null; }
uploads() { awk '{ print $1 }' "$S/uploads" 2>/dev/null | tr '\n' ' '; }
# mine <body> — the caller's pending review 55 on the PR, beside a submitted one
mine() {
  jq -n --arg b "$1" '[{id: 54, node_id: "PRR_54", state: "COMMENTED", body: "", user: {login: "tester"}},
    {id: 55, node_id: "PRR_55", state: "PENDING", body: $b, user: {login: "tester"}, html_url: "https://github.com/o/r/pull/7#pullrequestreview-55"}]' > "$S/reviews.json"
}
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
  && jq -e '.comments[0].body == "[Security] Token leaks to `@jdoe` in the log. The logger prints the whole request.\nScenario: a failed login → the token is in the log\nFix: redact it\nblind B1: src/a.ts:21 — the same leak"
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

URL55='https://github.com/o/r/pull/7#pullrequestreview-55' PRN=7
OWN="$(printf 'My own text for @jdoe.\r\n\r\n  Second line. ')"
setup pending "$H1" "$BASE" "$H1"; mine "$OWN"
run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 0 ] && [ "$(writes)" = 4 ] \
  && [ "$(jq -cs 'map(del(.subjectType))' "$S/threads")" = "$(jq -c '[.comments[] | {pullRequestReviewId: "PRR_55", path, line, side, body}]' "$T/head/payload.json")" ] \
  && jq -e --arg own "$OWN" --slurpfile new "$T/head/payload.json" '.pullRequestReviewId == "PRR_55" and .body == $own + "\n\n---\n\n" + $new[0].body' "$S/updates" >/dev/null \
  && grep -qxF "added to your pending review 55 $URL55 on PR #7" "$S/out" && grep -qxF 'inline comments: 3; findings in the body only: 3' "$S/out" \
  && ok "(p8) a pending review of the caller's gets each in-hunk finding as a new comment and the rest of the report below its own unchanged text; no review is created" \
  || bad "(p8) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") threads=$(cat "$S/threads" 2>/dev/null) updates=$(cat "$S/updates" 2>/dev/null)"
setup pendingempty "$H1" "$BASE" "$H1"; mine ''; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(jq -r .body "$S/updates")" = "$(jq -r .body "$T/head/payload.json")" ] \
  && ok "(p8) a pending review with no text of its own gets the report with no separator line" || bad "(p8) rc=$rc err=$(cat "$S/err")"

# a manual review's report: the frame findings alone, with the ids they have in the verdict
BT='`'
C="$T/crops"; mkdir -p "$C"
F1='12:34-375-frame.png' P1='12:34-375-page.png' F2='I1:2;3:4-900-frame.png' P2='I1:2;3:4-900-page.png'
for f in "$F1" "$P1" "$F2" "$P2" unnamed.png; do printf 'bytes-of-%s' "$f" > "$C/$f"; done
enc() { jq -rn --arg n "$1" '$n | @uri'; }
link() { echo "https://github.com/user-attachments/assets/up-$(enc "$1")"; }
printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift review (v9)' '' '## Summary' '' 'Not mergeable yet.' 'Fix every finding.' '' \
  '## Findings' '' '- [blocker] B2 [Design fidelity] src/a.ts:20 — The gap is 12 px, not 16 px. Node 12:34 at 375 px.' \
  '  Scenario: the page at 375 px → the rows sit too close' "  ![12:34 375 px frame](./$F1) ![12:34 375 px page](./$P1)" \
  "  The file writes ${BT}![12:34](./$P1)${BT} in its readme." '  Fix: restore the gap' \
  '- [blocker] B4 [Design fidelity] src/b.ts:5 — The title uses the wrong token. Node 1:2 at 900 px.' \
  "  ![1:2 900 px frame](./$F2) ![1:2 900 px page](./$P2) ![12:34 375 px page](./$P1)" '  Fix: use the title token' > "$T/manual.md"

setup manual "$H1" "$BASE" "$H1"; run "$T/manual.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(body | sed -n 1p)" = 'Reviewed by second-shift review (v9).' ] && ! grep -q '^reviewed-by: ' "$S/body.txt" \
  && jq -e '[.comments[] | [.path, .line]] == [["src/a.ts", 20]]' "$S/payload.json" >/dev/null \
  && ok "(p31) a manual review's report is accepted and posted, and its attribution line names that tool" || bad "(p31) rc=$rc err=$(cat "$S/err") body=$(body 2>/dev/null | sed -n 1,3p)"
refusedby=""
for by in 'second-shift run 20261106T182105Z-40385 (v9)' 'second-shift reviewer'; do
  setup "by-${#by}" "$H1" "$BASE" "$H1"; sed "3s/.*/reviewed-by: $by/" "$T/manual.md" > "$S/report.md"; run "$S/report.md"; rc=$?
  [ "$rc" -eq 2 ] && [ ! -e "$S/calls" ] || refusedby="$refusedby $by:rc=$rc"
done
[ -z "$refusedby" ] && ok "(p31) a report of another tool is refused before any gh call" || bad "(p31)$refusedby"

setup crops "$H1" "$BASE" "$H1"; run "$T/manual.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(sort "$S/uploads")" = "$(for f in "$F1" "$P1" "$F2" "$P2"; do echo "$(enc "$f") bytes-of-$f"; done | sort)" ] \
  && [ "$(grep -c 'assets?name=[^& ]*&content_type=image%2Fpng&repository_id=4242 ' "$S/calls")" = 4 ] \
  && [ "$(grep -nE '^api --method' "$S/calls" | tail -1 | grep -c 'pulls/7/reviews')" = 1 ] && grep -qxF 'pictures uploaded: 4; not uploaded: 0' "$S/out" \
  && ok "(p32) --crops uploads each picture that a finding names once, for the PR's repo, before the create, and no other file of the folder" \
  || bad "(p32) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") uploads=$(cat "$S/uploads" 2>/dev/null)"
jq -e --arg l "![12:34 375 px frame]($(link "$F1")) ![12:34 375 px page]($(link "$P1"))" '.comments[0].body | split("\n") | index($l) != null' "$S/payload.json" >/dev/null \
  && grep -qxF "  ![1:2 900 px frame]($(link "$F2")) ![1:2 900 px page]($(link "$P2")) ![12:34 375 px page]($(link "$P1"))" "$S/body.txt" \
  && jq -e --arg c "The file writes ${BT}![12:34](./$P1)${BT} in its readme." '.comments[0].body | split("\n") | index($c) != null' "$S/payload.json" >/dev/null \
  && ok "(p32) the link replaces the file name inline and in the body, and a reference in code stays as written" \
  || bad "(p32) comments=$(jq -c .comments "$S/payload.json") body=$(body | tr '\n' '|')"
setup cropscheck "$H1" "$BASE" "$H1"; check "$T/manual.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && ok "(p33) --check with --crops uploads nothing" || bad "(p33) rc=$rc calls=$(cat "$S/calls") err=$(cat "$S/err")"
setup nocrops "$H1" "$BASE" "$H1"; run "$T/manual.md"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$(uploads)" ] && ! grep -q '^pictures' "$S/out" \
  && jq -e '.comments[0].body | contains("(12:34 375 px frame: picture not uploaded) (12:34 375 px page: picture not uploaded)")' "$S/payload.json" >/dev/null \
  && ok "(p33) without --crops nothing is uploaded, and the place of each picture says so" || bad "(p33) rc=$rc comments=$(jq -c .comments "$S/payload.json")"
setup cropsoffpr "$H2" "$BASE" "$H2"; run "$T/manual.md" --crops "$C"; rc=$?
[ "$rc" -eq 1 ] && [ "$(writes)" = 0 ] && ok "(p33) a report that a check refuses uploads nothing" || bad "(p33) rc=$rc calls=$(cat "$S/calls")"

setup uploadfail "$H1" "$BASE" "$H1"; enc "$F1" > "$S/upload-fail"
mkdir -p "$S/crops"; cp "$C/$F1" "$C/$P1" "$C/$F2" "$S/crops"
run "$T/manual.md" --crops "$S/crops"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(uploads | tr ' ' '\n' | grep -c .)" = 3 ] && grep -qxF 'pictures uploaded: 2; not uploaded: 2' "$S/out" \
  && jq -e --arg l "(12:34 375 px frame: picture not uploaded, the upload failed: Not Found (HTTP 404)) ![12:34 375 px page]($(link "$P1"))" '.comments[0].body | split("\n") | index($l) != null' "$S/payload.json" >/dev/null \
  && grep -qF "![1:2 900 px frame]($(link "$F2")) (1:2 900 px page: picture not uploaded, the file is not in the crops folder)" "$S/body.txt" \
  && ok "(p34) a failed upload and an absent file leave their reason in the finding; every other file is still tried once, the review is posted, and the exit code is 0" \
  || bad "(p34) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") uploads=$(uploads) body=$(body | tr '\n' '|')"

setup manualpending "$H1" "$BASE" "$H1"; mine "$OWN"; run "$T/manual.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 0 ] && [ ! -e "$S/updates" ] && jq -se --arg l "$(link "$F1")" 'length == 1 and .[0].line == 20 and (.[0].body | contains($l))' "$S/threads" >/dev/null \
  && [ "$(uploads | tr ' ' '\n' | grep -c .)" = 2 ] && grep -qxF 'inline comments: 1; findings not added: 1' "$S/out" \
  && grep -qxF -- '- [blocker] B4 [Design fidelity] src/b.ts:5 — The title uses the wrong token. Node 1:2 at 900 px.' "$S/out" && grep -qxF '  Fix: use the title token' "$S/out" \
  && ok "(p35) a manual review's report adds comments alone to a pending review: its text is untouched, and a finding off the diff is printed in full with no upload" \
  || bad "(p35) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") uploads=$(uploads)"

setup refusedcomment "$H1" "$BASE" "$H1"; mine "$OWN"; echo 'src/a.ts:20' > "$S/refuse"; echo 'src/a.ts:35' > "$S/nothread"
run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(jq -c .line "$S/threads")" = 17 ] && jq -r .body "$S/updates" > "$S/new.txt" \
  && grep -qxF '  Scenario: a failed login → the token is in the log' "$S/new.txt" && grep -qxF '  Scenario: n = 0 → crash' "$S/new.txt" \
  && grep -qxF 'inline comments: 1; findings in the body only: 5' "$S/out" && grep -qxF 'the comment for B1 was not added: gh: the line is not in the diff' "$S/out" \
  && grep -qxF 'the comment for B2 was not added: GitHub returned no comment' "$S/out" \
  && ok "(p36) a comment that GitHub refuses, or answers with no thread, puts its finding in the added text in full" \
  || bad "(p36) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") text=$(tr '\n' '|' < "$S/new.txt")"
setup movedpending "$H2" "$BASE" "$H1" "$H2"; mine "$OWN"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 0 ] && [ ! -e "$S/threads" ] && jq -r .body "$S/updates" > "$S/new.txt" && grep -qxF '  Scenario: a failed login → the token is in the log' "$S/new.txt" \
  && grep -qxF "the PR has moved on: its head is now $H2, and the report reviewed $H1" "$S/out" \
  && ok "(p36) on a PR that has moved on no comment is added, and every finding goes into the added text in full" || bad "(p36) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup manualrefused "$H1" "$BASE" "$H1"; mine "$OWN"; echo 'src/a.ts:20' > "$S/refuse"; run "$T/manual.md"; rc=$?
[ "$rc" -eq 0 ] && [ ! -e "$S/updates" ] && grep -qxF '  Scenario: the page at 375 px → the rows sit too close' "$S/out" && grep -qxF 'inline comments: 0; findings not added: 2' "$S/out" \
  && grep -qxF "nothing was added to your pending review 55 $URL55 on PR #$PRN" "$S/out" && ! grep -q '^added to ' "$S/out" \
  && ok "(p36) a manual review's refused finding is printed in full, the pending text stays as it is, and the output says that nothing was added" || bad "(p36) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup manualmoved "$H2" "$BASE" "$H1" "$H2"; mine "$OWN"; run "$T/manual.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qxF "nothing was added to your pending review 55 $URL55 on PR #$PRN" "$S/out" && ! grep -q '^added to ' "$S/out" \
  && grep -qxF 'pictures uploaded: 0; not uploaded: 0' "$S/out" && grep -qxF '  Scenario: the page at 375 px → the rows sit too close' "$S/out" \
  && ok "(p40) a manual review's report on a PR that has moved on writes nothing to a pending review, says so, and prints every finding" \
  || bad "(p40) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") calls=$(cat "$S/calls")"
setup updatefail "$H1" "$BASE" "$H1"; mine "$OWN"; echo 'gh: Body is too long' > "$S/update-fail"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 1 ] && grep -qF 'gh: Body is too long. Comments added: B1, B2, N3' "$S/err" && [ "$(grep -c '^api graphql --input' "$S/calls")" = 4 ] \
  && ok "(p37) a text that cannot be added exits 1 once and names the comments that were added" || bad "(p37) rc=$rc err=$(cat "$S/err")"
setup submitted "$H1" "$BASE" "$H1"; mine "$OWN"; jq '.[1].state = "COMMENTED"' "$S/reviews.json" > "$S/reviews-later.json"; run "$T/joined.md"; rc=$?
[ "$rc" -eq 1 ] && [ ! -e "$S/updates" ] && grep -qF 'it is no longer pending' "$S/err" \
  && ok "(p37) a review that was submitted during the post keeps its text" || bad "(p37) rc=$rc err=$(cat "$S/err")"

setup skip "$H1" "$BASE" "$H1"; mine "$OWN"
sed "s|^  Fix: redact it$|  ![log frame](./$F1)|; s|^  Fix: add a test$|  ![test page](./$P1)|" "$T/lead.md" > "$S/report.md"
run "$S/report.md" --crops "$C" --skip B1,N3; rc=$?
jq -r .body "$S/updates" > "$S/new.txt" 2>/dev/null
[ "$rc" -eq 0 ] && [ ! -e "$S/threads" ] && [ -z "$(uploads)" ] && grep -qxF -- '- [blocker] B1 src/a.ts:20 — Token leaks to `@jdoe` in the log.' "$S/new.txt" \
  && ! grep -q 'no test for the new branch\|Scenario: a failed login' "$S/new.txt" && grep -qxF 'skipped, the pending review already states them: B1 N3' "$S/out" \
  && ok "(p38) a finding named in --skip gets no comment and no upload, and a skipped blocker keeps its pointer line in the added text" \
  || bad "(p38) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") uploads=$(uploads) text=$(tr '\n' '|' < "$S/new.txt")"
setup skipnone "$H1" "$BASE" "$H1"; run "$T/lead.md" --skip B1; rc=$?
[ "$rc" -eq 1 ] && [ "$(writes)" = 0 ] && grep -qF 'you have no pending review' "$S/err" \
  && ok "(p39) --skip with no pending review posts nothing, so no finding is lost" || bad "(p39) rc=$rc err=$(cat "$S/err")"
setup badflags "$H1" "$BASE" "$H1"; mine "$OWN"
run "$T/lead.md" --skip B1,B9; r1=$?; run "$T/lead.md" --crops "$T/absent"; r2=$?; run "$T/lead.md" --crops "$T/lead.md"; r3=$?
[ "$r1$r2$r3" = 222 ] && [ ! -e "$S/calls" ] && ok "(p39) an unknown --skip id and a --crops value that is no directory are usage errors before any gh call" \
  || bad "(p39) rc=$r1 $r2 $r3 calls=$(cat "$S/calls" 2>/dev/null)"

# a frame-compare report: H3 moves line 20 down by two lines and puts line 35 back to its base text
{ printf '%s\n' new1 new2; lines a 20 36; } > "$G/src/a.ts"; git -C "$G" commit -qam moved; H3="$(git -C "$G" rev-parse HEAD)"
printf '%s\n' 'verdict: needs-work' "reviewed: $H1" 'reviewed-by: second-shift frame-compare (v9)' '' '## Summary' '' 'Not mergeable yet.' 'Fix every finding.' '' \
  '## Findings' '' '- [blocker] B1 [Design fidelity] src/a.ts:20 — The gap is 12 px, not 16 px. 12:34 at 375 px.' "  ![12:34 375 px frame](./$F1)" "  Compared at ${BT}$H1${BT}." \
  '- [blocker] B2 [Design fidelity] src/a.ts:35 — The radius is 4 px, not 8 px. 12:34 at 375 px.' "  ![12:34 375 px page](./$P1)" \
  '- [blocker] B3 [Design fidelity] src/b.ts:5 — The title uses the wrong token. 1:2 at 900 px.' "  ![1:2 900 px frame](./$F2)" '  Fix: use the title token' '' \
  '## Notes' '' 'Frame comparison only.' > "$T/frame.md"
B1BODY="$(printf '%s\n' '[Design fidelity] The gap is 12 px, not 16 px. 12:34 at 375 px.' "![12:34 375 px frame]($(link "$F1"))" "Compared at ${BT}$H1${BT}.")"

setup frame "$H1" "$BASE" "$H1"; run "$T/frame.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 1 ] && [ "$(body)" = 'Reviewed by second-shift frame-compare (v9).' ] \
  && jq -e --arg h "$H1" --arg b "$B1BODY" '.commit_id == $h and ([.comments[] | [.path, .line]] == [["src/a.ts", 20], ["src/a.ts", 35]]) and .comments[0].body == $b' "$S/payload.json" >/dev/null \
  && ok "(p42) a frame-compare report creates a review whose text is the attribution line alone, with one inline comment for each finding on the diff" \
  || bad "(p42) rc=$rc err=$(cat "$S/err") payload=$(cat "$S/payload.json" 2>/dev/null)"
[ "$(sort "$S/uploads" 2>/dev/null | awk '{ print $1 }')" = "$(for f in "$F1" "$P1"; do enc "$f"; done | sort)" ] && grep -qxF 'inline comments: 2; findings not added: 1' "$S/out" \
  && grep -qxF -- '- [blocker] B3 [Design fidelity] src/b.ts:5 — The title uses the wrong token. 1:2 at 900 px.' "$S/out" && grep -qxF '  Fix: use the title token' "$S/out" \
  && ok "(p42) its finding off the diff is printed in full, and no picture is uploaded for it" || bad "(p42) out=$(cat "$S/out") uploads=$(uploads)"

setup framepending "$H1" "$BASE" "$H1"; mine "$OWN"; echo 'src/a.ts:35' > "$S/nothread"; run "$T/frame.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(creates)" = 0 ] && [ ! -e "$S/updates" ] && jq -se --arg b "$B1BODY" 'length == 1 and .[0].line == 20 and .[0].body == $b' "$S/threads" >/dev/null \
  && grep -qxF "added to your pending review 55 $URL55 on PR #$PRN" "$S/out" && grep -qxF 'the comment for B2 was not added: GitHub returned no comment' "$S/out" \
  && [ "$(awk '/^the findings that were not added:/ { on = 1 } on && /^- \[blocker\]/ { print $3 }' "$S/out" | tr '\n' ' ')" = 'B2 B3 ' ] && [ "$(uploads)" = "$(enc "$F1") $(enc "$P1") " ] \
  && ok "(p43) a frame-compare report adds comments alone to a pending review, leaves its text unchanged, and prints each finding that got no comment" \
  || bad "(p43) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") uploads=$(uploads)"

setup framemovedpending "$H3" "$BASE" "$H1" "$H2" "$H3"; mine "$OWN"; run "$T/frame.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ ! -e "$S/updates" ] && jq -se --arg b "$B1BODY" 'length == 1 and .[0].line == 22 and .[0].body == $b' "$S/threads" >/dev/null \
  && [ "$(uploads)" = "$(enc "$F1") " ] && grep -qxF 'inline comments: 1; findings not added: 2' "$S/out" \
  && grep -qxF "the PR has moved on: its head is now $H3, and the report reviewed $H1" "$S/out" \
  && ok "(p44) on a PR that has moved on, a frame finding on an unchanged line goes to that line's place on the head, and one on a changed line gets no comment and no upload" \
  || bad "(p44) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err") threads=$(cat "$S/threads" 2>/dev/null) uploads=$(uploads)"
setup framemoved "$H3" "$BASE" "$H1" "$H2" "$H3"; run "$T/frame.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && jq -e --arg h "$H3" '.commit_id == $h and [.comments[] | [.path, .line]] == [["src/a.ts", 22]]' "$S/payload.json" >/dev/null \
  && grep -qxF "the PR has moved on: its head is now $H3, and the report reviewed $H1" "$S/out" \
  && ok "(p44) a new review of a frame-compare report sits on the PR's head, with the line of that head" || bad "(p44) rc=$rc err=$(cat "$S/err") payload=$(cat "$S/payload.json" 2>/dev/null)"
GONE=2222222222222222222222222222222222222222
setup framenohead "$GONE" "$BASE" "$H1" "$GONE"; mine "$OWN"; run "$T/frame.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qxF "no inline comments: the PR's head $GONE could not be fetched" "$S/out" && grep -qxF 'inline comments: 0; findings not added: 3' "$S/out" \
  && ok "(p44) with a head that cannot be fetched, a frame-compare report writes nothing and says why" || bad "(p44) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"

sed '/^- \[blocker\] B1 /,/^- \[blocker\] B3 /{/^- \[blocker\] B3 /!d;}' "$T/frame.md" > "$T/frame-off.md"
setup framenone "$H1" "$BASE" "$H1"; run "$T/frame-off.md" --crops "$C"; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qxF "no pending review was created on PR #$PRN: no finding gets a comment" "$S/out" && grep -qxF '  Fix: use the title token' "$S/out" \
  && ok "(p45) a frame-compare report with no finding on the diff creates no review, uploads nothing, and prints its findings" || bad "(p45) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
setup framecheck "$H3" "$BASE" "$H1" "$H2" "$H3"; check "$T/frame.md" --crops "$C"; r1=$?; cp "$S/out" "$S/some.txt"
check "$T/frame-off.md" --crops "$C"; r2=$?
[ "$r1$r2" = 00 ] && [ "$(writes)" = 0 ] && grep -qxF "a post adds no comment for B2 B3: not on a line of the PR's current diff that reads as it did at $H1" "$S/some.txt" \
  && ! grep -q 'creates no review' "$S/some.txt" && grep -qxF 'a post creates no review, because no finding gets a comment' "$S/out" \
  && ok "(p46) --check of a frame-compare report names each finding that gets no comment, says when a post creates no review, and writes nothing" \
  || bad "(p46) rc=$r1 $r2 some=$(cat "$S/some.txt") none=$(cat "$S/out") err=$(cat "$S/err")"

setup fail "$H1" "$BASE" "$H1"; echo 'gh: Validation Failed (HTTP 422)' > "$S/create-fail"
run "$T/joined.md"; rc=$?
[ "$rc" -ne 0 ] && [ "$(creates)" = 1 ] && grep -qF 'gh: Validation Failed (HTTP 422)' "$S/err" \
  && ok "(p9) a failed create prints gh's error, exits non-zero and is not retried" \
  || bad "(p9) rc=$rc creates=$(creates) err=$(cat "$S/err")"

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
  && jq -e '[.comments[] | select(.line == 36) | .body] == ["[Test Coverage] no test for the new branch\nFix: add a test\nblind B1: src/a.ts:35 — off by one"]' "$S/payload.json" >/dev/null \
  && ok "(p30) a note the join tagged [blind: blocker] posts without the tag, in the body and inline, and keeps its dimension tag" \
  || bad "(p30) rc=$rc err=$(cat "$S/err") report=$(grep '^- \[' "$S/report.md" | tr '\n' '|') body=$(body | tr '\n' '|') comments=$(jq -c .comments "$S/payload.json" 2>/dev/null)"
setup outsider "$H1" "$BASE" "$H1"
sed 's/^- \[note\] N3 \[Test Coverage\] /- [blocker] B2 [outsider] [Security] /' "$T/lead.md" > "$S/lead.md"
printf '%s\n' 'verdict: needs-work' '## Findings' '- [blocker] B1 src/a.ts:21 — the token is open' '- [blocker] B2 src/b.ts:6 — any caller reads the list' > "$S/outsider.md"
sed -i.bak 's/^- \[blocker\] B1 /- [blocker] B1 [outsider B1] /' "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report --outsider "$S/outsider.md" > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && grep -qF -- '- [blocker] B1 [lane+blind] [outsider B1] [Security] ' "$S/report.md" && grep -qF -- '- [blocker] B2 [outsider] [Security] ' "$S/report.md" && grep -qF -- '- [blocker] B3 [outsider B2] ' "$S/report.md" \
  && ! grep -qF '[outsider' "$S/payload.json" && grep -qxF -- '- [blocker] B3 src/b.ts:6 — any caller reads the list' "$S/body.txt" \
  && jq -e '[.comments[] | .body | split("\n")[0]] | index("[Security] no test for the new branch") and index("[Security] Token leaks to `@jdoe` in the log. The logger prints the whole request.")' "$S/payload.json" >/dev/null \
  && ok "(p47) an outsider blocker posts without its tag, in the body and inline, and keeps its dimension tag" \
  || bad "(p47) rc=$rc err=$(cat "$S/err") report=$(grep '^- \[' "$S/report.md" | tr '\n' '|') body=$(body | tr '\n' '|') comments=$(jq -c .comments "$S/payload.json" 2>/dev/null)"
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

setup dropped "$H1" "$BASE" "$H1"
DECIDED='- decided: src/b.ts:7 — the old order stays — the ticket' LEAK='- old leak: src/b.ts:9 — anyone reads the ids — file it'
{ sed '/^## Notes$/,$d' "$T/lead.md"; printf '%s\n' '## Notes' '' '- dropped: src/a.ts:35 blind B2 — off by one — src/a.ts:35 `a35 changed`' '  the loop ends one line before' '' '  and it never starts at 0' \
  "$DECIDED" '  as the table says' '- dropped: src/d.ts:1 blind N1 — style — same defect as B1' "$LEAK"; } > "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report > "$S/report.md"
cp "$S/report.md" "$S/report.before"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && [ "$(grep -c '^- dropped: ' "$S/report.md")" = 2 ] \
  && [ "$(section '## Notes' "$S/body.txt" | grep . | grep -v '^<!-- plain-vs-lane: ')" = "$(printf '%s\n' "$DECIDED" '  as the table says' "$LEAK")" ] \
  && cmp -s "$S/report.md" "$S/report.before" \
  && ok "(p48) the dropped lines and the lines that continue them are left out of the post, the decided and old-leak lines stay, and the report file keeps all of them" \
  || bad "(p48) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|')"
setup droppedalone "$H1" "$BASE" "$H1"
{ sed '/^## Notes$/,$d' "$T/lead.md"; printf '%s\n' '## Notes' '' '- dropped: src/a.ts:35 blind B2 — off by one — src/a.ts:35 `a35 changed`' '  the loop ends one line before'; } > "$S/lead.md"
bash "$PT/verdict-join.sh" "$S/lead.md" "$T/plain.md" --format report > "$S/report.md"
run "$S/report.md"; rc=$?
[ "$rc" -eq 0 ] && grep -q '^- dropped: ' "$S/report.md" && ! grep -q '^## Notes\|dropped:\|the loop ends' "$S/body.txt" && [ "$(body | tail -1 | mjson | jq -cS .)" = "$(sited "$S/report.md")" ] \
  && ok "(p48) with nothing but dropped lines and the join's lines under it, the Notes heading goes too" || bad "(p48) rc=$rc err=$(cat "$S/err") body=$(body | tr '\n' '|')"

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
setup checkpending "$H1" "$BASE" "$H1"; mine "$OWN"
page() { jq -nc --argjson more "$1" --argjson c "$2" '{data: {node: {comments: {pageInfo: {hasNextPage: $more, endCursor: "c"}, nodes: $c}}}}'; }
{ page true '[{"path":"src/a.ts","line":20,"originalLine":20,"body":"The token leaks.\n\nFix: redact it"}]'
  page false '[{"path":"src/b.ts","line":null,"originalLine":5,"body":"slow"}]'; } > "$S/pending-comments.json"
check; rc=$?
[ "$rc" -eq 0 ] && [ "$(writes)" = 0 ] && grep -qF ' -f id=PRR_55 ' "$S/calls" && grep -qxF "you already have a pending review on PR #7, and a post adds to it: 55 $URL55" "$S/out" \
  && [ "$(grep '^pending comment: ' "$S/out")" = "$(printf '%s\n' 'pending comment: src/a.ts:20 — The token leaks. Fix: redact it' 'pending comment: src/b.ts:5 — slow')" ] \
  && ok "(p18) --check with a pending review of the caller's names it, prints each of its comments with path, line and text, and writes nothing" \
  || bad "(p18) rc=$rc out=$(cat "$S/out") err=$(cat "$S/err")"
adds="you already have a pending review on PR #$PRN, and a post adds to it: 55 $URL55"
none="you already have a pending review on PR #$PRN, and a post adds nothing to it: 55 $URL55"
check "$T/manual.md" --crops "$C"; r1=$?; cp "$S/out" "$S/some.txt"
check "$T/manual.md" --crops "$C" --skip B2; r2=$?; cp "$S/out" "$S/offdiff.txt"
setup checkmanualmoved "$H2" "$BASE" "$H1" "$H2"; mine "$OWN"; page false '[]' > "$S/pending-comments.json"
check "$T/manual.md" --crops "$C"; r3=$?
P="$T/checkpending"
[ "$r1$r2$r3" = 000 ] && [ "$(cat "$P/calls" "$S/calls" | grep -cE -- '--method|^api graphql --input')" = 0 ] \
  && grep -qxF "$adds" "$P/some.txt" && grep -qxF 'a post adds no comment for B4: not on a changed line' "$P/some.txt" \
  && grep -qxF "$none" "$P/offdiff.txt" && grep -qxF 'a post adds no comment for B4: not on a changed line' "$P/offdiff.txt" \
  && grep -qxF "$none" "$S/out" && grep -q '^a post adds no comment for B2 B4: the PR has moved on' "$S/out" \
  && ok "(p41) --check of a manual review's report names each finding that gets no comment in the pending review, and says when a post adds nothing" \
  || bad "(p41) rc=$r1 $r2 $r3 some=$(cat "$P/some.txt") offdiff=$(cat "$P/offdiff.txt") moved=$(cat "$S/out") err=$(cat "$S/err")"
setup checkbadcomments "$H1" "$BASE" "$H1"; mine "$OWN"
echo '{"data":{"node":null}}' > "$S/pending-comments.json"; check; rc=$?
[ "$rc" -eq 1 ] && grep -qF 'the comments of your pending review 55' "$S/err" \
  && ok "(p18) --check exits 1 when the pending comments cannot be read" || bad "(p18) rc=$rc out=$(cat "$S/out")"

setup badreport "$H1" "$BASE" "$H1"; sed 2d "$T/lead.md" > "$S/report.md"; run "$S/report.md"; rc=$?
[ "$rc" -eq 2 ] && [ ! -e "$S/calls" ] && ok "(p12) a report with no reviewed line on line 2 is refused before any gh call" || bad "(p12) rc=$rc"
setup oldreport "$H1" "$BASE" "$H1"; { echo 'reviewed-by: second-shift review-lead (v9)'; echo "reviewed: $H1"; sed 1,3d "$T/lead.md"; } > "$S/report.md"; run "$S/report.md"; rc=$?
[ "$rc" -eq 2 ] && [ ! -e "$S/calls" ] && grep -qF 'is not its verdict line' "$S/err" \
  && ok "(p12) a report in the old head-line order is refused before any gh call" || bad "(p12) rc=$rc err=$(cat "$S/err")"

allowed='^(repo view --json nameWithOwner|api user|pr view 7 --repo o/r --json headRefOid,baseRefOid|api repos/o/r/pulls/7/(commits|reviews) --paginate|api --method POST repos/o/r/pulls/7/reviews --input [^ ]+|api repos/o/r|api --method POST https://uploads\.github\.com/user-attachments/assets\?[^ ]+ -H Content-Type: application/octet-stream --input .+|api graphql --paginate -f id=PRR_55 -f query=query\(.*|api graphql --input [^ ]+)$'
other="$(cat "$T"/*/calls | grep -vE "$allowed"; cat "$T"/*/unhandled 2>/dev/null)"
[ -z "$other" ] && [ -s "$T/head/calls" ] && ! grep -q statuses "$T"/*/calls \
  && ok "(p13) across every case gh saw no statuses call and no write besides an upload, the review create, a new comment and the pending review's text" || bad "(p13) other calls: $other"

echo "post-pending-review-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
