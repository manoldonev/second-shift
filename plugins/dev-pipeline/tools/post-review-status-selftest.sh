#!/usr/bin/env bash
# post-review-status-selftest.sh — behavioral selftest for tools/post-review-status.sh.
#
# INVARIANTS GUARDED: a body that breaks the verdict grammar posts no status (above all, never `success`)
# and prints its failed rules; a body the checker cannot evaluate posts nothing; a passing approve posts
# success and a passing needs-work failure, on the named sha, under second-shift/review, linking the
# verdict; every write goes through $GH; a refused post is exit 3 with gh's error; an old verdict with a rows table
# posts nothing; --recheck reads the posted comment by id, re-posts what a passing one implies and posts error on a
# failing one, an old verdict with a rows table included.
#
# Operator-safe: a fake gh, no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/post-review-status.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/post-review-status-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

# fake gh: each status post appends "<as> <path> <fields>" to $FAKE_GH/posts; $FAKE_GH/fail refuses it with
# the message GitHub returns when an App lacks a permission ("Resource not accessible by integration", the
# REST API's 403 body — the same shape minimize-verdicts-selftest.sh doubles)
mkdir -p "$T/bin"
cat > "$T/bin/fake-gh" <<'EOF'
#!/usr/bin/env bash
S="$FAKE_GH"
case "$1 $2" in
  "repo view") echo o/r ;;
  # `gh api ... --jq .body` prints the comment's body string raw; a missing comment is the REST API's 404
  # ("Get an issue comment", docs.github.com/rest/issues/comments), which gh reports as "gh: Not Found (HTTP 404)"
  "api repos/o/r/issues/comments/"*) f="$S/comment-${2##*/}"; [ -f "$f" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }; cat "$f" ;;
  "api -X")    [ -f "$S/fail" ] && { echo "HTTP 403: Resource not accessible by integration" >&2; exit 1; }
               p="$4"; shift 4; echo "${FAKE_AS:-operator} $p $*" >> "$S/posts"; echo '{}' ;;
  *) echo "fake gh: unhandled $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$T/bin/fake-gh"

SHA=0123456789abcdef0123456789abcdef01234567
verdict() { # verdict <verdict> <findings> <name>
  local s='Mergeable as it is.'; [ "$1" = approve ] || s='Not mergeable yet.'
  printf 'verdict: %s\nreviewed: %s\nreviewed-by: second-shift review (v1)\n\n## Summary\n\n%s\n\n## Findings\n\n%s\n' "$1" "$SHA" "$s" "$2" > "$T/$3.md"
}
run() { S="$T/$1"; mkdir -p "$S"; shift; FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" "$@" > "$S/out" 2> "$S/err"; }
posts() { cat "$S/posts" 2>/dev/null; }

echo "== post-review-status.sh =="

verdict approve '- [blocker] B1 must change before merge' approve-blocker
run p1 7 "$SHA" "$T/approve-blocker.md" https://x/pr/7#c1; rc=$?
[ "$rc" -eq 1 ] && [ -z "$(posts)" ] && grep -q '^- approve with a blocker' "$S/out" && grep -q 'NOT posted' "$S/out" \
  && ok "(p1) an approve with a [blocker]: no status at all, the failed rule printed, exit 1" || bad "(p1) rc=$rc posts='$(posts)' out=$(tr '\n' '|' < "$S/out")"

verdict approve 'No blockers.' approve-prose
run p2 7 "$SHA" "$T/approve-prose.md" https://x/pr/7#c1; rc=$?
[ "$rc" -eq 1 ] && [ -z "$(posts)" ] && grep -q 'Findings not in the grammar' "$S/out" && ok "(p2) an approve whose findings are not in the grammar posts nothing" || bad "(p2) rc=$rc posts='$(posts)'"

verdict approve 'None.' approve-ok
run p4 7 "$SHA" "$T/approve-ok.md" https://x/pr/7#c1; rc=$?
[ "$rc" -eq 0 ] && [ "$(posts)" = "operator repos/o/r/statuses/$SHA -f state=success -f context=second-shift/review -f target_url=https://x/pr/7#c1 -f description=approved at this head — see the verdict" ] \
  && ok "(p4) a passing approve posts success on the sha, under second-shift/review, linking the verdict" || bad "(p4) rc=$rc posts='$(posts)' err=$(cat "$S/err")"

verdict needs-work '- [blocker] B1 fix it' nw-ok
FAKE_AS=other run p5 --repo o/r 7 "$SHA" "$T/nw-ok.md" https://x/pr/7#c2; rc=$?
[ "$rc" -eq 0 ] && grep -q '^other repos/o/r/statuses/.* state=failure .*description=needs-work at this head' "$S/posts" \
  && ok "(p5) a passing needs-work posts failure, written as \$GH" || bad "(p5) rc=$rc posts='$(posts)'"

verdict needs-work 'None.' nw-nofinding
run p6 7 "$SHA" "$T/nw-nofinding.md" https://x/pr/7#c3; rc=$?
[ "$rc" -eq 1 ] && [ -z "$(posts)" ] && grep -q 'needs-work with no finding' "$S/out" && ok "(p6) a needs-work with nothing to fix posts nothing" || bad "(p6) rc=$rc posts='$(posts)'"

S="$T/p7"; mkdir -p "$S"; touch "$S/fail"
FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" 7 "$SHA" "$T/approve-ok.md" https://x/pr/7#c1 > "$S/out" 2> "$S/err"; rc=$?
[ "$rc" -eq 3 ] && grep -q 'NOT posted .*HTTP 403' "$S/err" && ok "(p7) a refused post: exit 3, gh's error named" || bad "(p7) rc=$rc err=$(cat "$S/err")"

run p8 7 "$SHA" "$T/approve-ok.md"; rc1=$?
run p8 x "$SHA" "$T/approve-ok.md" https://x; rc2=$?
[ "$rc1" -eq 2 ] && [ "$rc2" -eq 2 ] && [ -z "$(posts)" ] && ok "(p8) a missing or malformed argument is usage (exit 2)" || bad "(p8) rc=$rc1/$rc2"

# (p11) a verdict written before the review stopped grading rows, with its rows table folded, posts nothing
folded() { # folded <verdict> <score> <findings> <summary line 1>
  printf 'verdict: %s\nreviewed: %s\nreviewed-by: second-shift review (v1)\n\n## Summary\n\n%s\nNothing to do.\n\n## Decision record rows\n\n<details><summary>1 rows: 1 %s</summary>\n\n| Row | Score | Evidence |\n| --- | --- | --- |\n| D-1 | %s | x |\n</details>\n\n## Findings\n\n%s\n' "$1" "$SHA" "$4" "$2" "$2" "$3"
}
folded approve honored 'None.' 'Mergeable as it is.' > "$T/folded-ok.md"
run p11 7 "$SHA" "$T/folded-ok.md" https://x/pr/7#c1; rc=$?
[ "$rc" -eq 1 ] && [ -z "$(posts)" ] && grep -q '^- Decision record rows in the verdict' "$S/out" \
  && ok "(p11) an approve with a rows table posts nothing and names the rule" || bad "(p11) rc=$rc posts='$(posts)' out=$(cat "$S/out" "$S/err" | tr '\n' '|')"

# --recheck <comment-id>: the posted comment is read through $GH by id, then checked as a body file is
recheck() { S="$T/$1"; mkdir -p "$S"; cp "$2" "$S/comment-$3"; shift 3; FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" "$@" > "$S/out" 2> "$S/err"; }
recheck r1 "$T/approve-ok.md" 55 --recheck 55 7 "$SHA" https://x/pr/7#c55; rc=$?
[ "$rc" -eq 0 ] && [ "$(posts)" = "operator repos/o/r/statuses/$SHA -f state=success -f context=second-shift/review -f target_url=https://x/pr/7#c55 -f description=approved at this head — see the verdict" ] \
  && ok "(r1) --recheck of a passing approve comment re-posts success on the sha" || bad "(r1) rc=$rc posts='$(posts)' err=$(cat "$S/err")"
FAKE_AS=other recheck r1b "$T/nw-ok.md" 56 --repo o/r --recheck 56 7 "$SHA" https://x/pr/7#c56; rc=$?
[ "$rc" -eq 0 ] && grep -q "^other repos/o/r/statuses/$SHA .*state=failure .*description=needs-work at this head" "$S/posts" \
  && ok "(r1) --recheck of a passing needs-work comment re-posts failure, written as \$GH" || bad "(r1b) rc=$rc posts='$(posts)' err=$(cat "$S/err")"
# an old verdict posted with a rows table, re-checked after an edit that also dropped its Summary
awk '/^## Summary$/ { skip = 1 } /^## Decision record rows$/ { skip = 0 } !skip' "$T/folded-ok.md" > "$T/edited-bad.md"
recheck r2 "$T/edited-bad.md" 57 --recheck 57 7 "$SHA" https://x/pr/7#c57; rc=$?
[ "$rc" -eq 1 ] && [ "$(grep -c . "$S/posts")" = 1 ] && grep -q "^operator repos/o/r/statuses/$SHA -f state=error -f context=second-shift/review -f target_url=https://x/pr/7#c57 -f description=re-check failed: Decision record rows in the verdict" "$S/posts" \
  && grep -q '^- Decision record rows in the verdict' "$S/out" && grep -q '^- missing section: ## Summary' "$S/out" \
  && ok "(r2) --recheck of an old verdict with a rows table posts error on the sha naming the first rule, prints every rule, exit 1" || bad "(r2) rc=$rc posts='$(posts)' out=$(tr '\n' '|' < "$S/out")"
S="$T/r4"; mkdir -p "$S"; FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" --recheck 404 7 "$SHA" https://x/pr/7#c404 > "$S/out" 2> "$S/err"; rc=$?
[ "$rc" -eq 2 ] && [ -z "$(posts)" ] && grep -q 'comment 404 could not be read .*HTTP 404' "$S/err" \
  && ok "(r4) --recheck of a comment that cannot be read posts nothing, exit 2" || bad "(r4) rc=$rc posts='$(posts)' err=$(cat "$S/err")"
S="$T/r6"; mkdir -p "$S"; touch "$S/fail"; cp "$T/edited-bad.md" "$S/comment-60"
FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" --recheck 60 7 "$SHA" https://x/pr/7#c60 > "$S/out" 2> "$S/err"; rc=$?
[ "$rc" -eq 3 ] && grep -q 'NOT posted .*HTTP 403' "$S/err" && ok "(r6) --recheck whose error post is refused: exit 3, gh's error named" || bad "(r6) rc=$rc err=$(cat "$S/err")"
recheck r7 "$T/folded-ok.md" 61 --recheck x 7 "$SHA" https://x; rc1=$?
recheck r7 "$T/folded-ok.md" 61 --recheck 61 7 "$SHA"; rc2=$?
[ "$rc1" -eq 2 ] && [ "$rc2" -eq 2 ] && [ -z "$(posts)" ] && ok "(r7) --recheck with a malformed id or a missing argument is usage (exit 2)" || bad "(r7) rc=$rc1/$rc2"

echo "post-review-status-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
