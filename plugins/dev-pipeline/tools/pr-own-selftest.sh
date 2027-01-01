#!/usr/bin/env bash
# pr-own-selftest.sh — behavioral selftest for tools/pr-own.sh.
#
# INVARIANTS GUARDED: a PR is `own` only when the account of gh wrote it and made every push to a branch of its name; a
# name in a commit and a deletion of the branch change nothing; whatever cannot be read is `other`.
# The run.sh wiring is a scenario case in skills/run/run-review-only-selftest.sh.
#
# Operator-safe: a fake gh, no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/pr-own.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/pr-own-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

# fake gh: $S/pr.json answers `gh pr view`, $S/activity.json the activity list. A file that is not there is a failed call,
# exit 1, as https://cli.github.com/manual/gh_help_exit-codes gives for any failed command
mkdir -p "$T/bin"
cat > "$T/bin/fake-gh" <<'EOF'
#!/usr/bin/env bash
S="$FAKE_GH"; echo "$*" >> "$S/calls"
case "$*" in
  "pr view 7 -R o/r --json "*) cat "$S/pr.json" 2>/dev/null ;;
  # the error is recorded from `gh api user` under an App installation token, which cannot read /user
  "api user"*) [ ! -f "$S/no-user" ] || { echo 'HTTP 403: Resource not accessible by integration' >&2; exit 1; }; echo tester ;;
  "api --method GET repos/o/r/activity "*"-f ref=refs/heads/feat/x "*) cat "$S/activity.json" 2>/dev/null ;;
  *) echo "fake gh: unhandled $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$T/bin/fake-gh"

# p <type> <login, or null> <after>: one entry of the list, with the fields and the nullable actor of "List repository
# activities", https://docs.github.com/en/rest/repos/repos#list-repository-activities
p() { jq -n --arg t "$1" --arg l "$2" --arg a "$3" '{id:1,node_id:"n",before:"b0",after:$a,ref:"refs/heads/feat/x",timestamp:"2027-01-01T00:00:00Z",activity_type:$t,actor:(if $l == "null" then null else {login:$l} end)}'; }
h2="$(printf '2%.0s' {1..40})"; h3="$(printf '3%.0s' {1..40})"
setup() { # setup <name> [<PR fields>]: the operator's PR at the head h2, which the operator pushed
  local none='{}'; S="$T/$1"; mkdir -p "$S"
  jq -n --argjson o "${2:-$none}" '{author:{login:"tester"},isCrossRepository:false,headRefName:"feat/x"} + $o' > "$S/pr.json"
  pushes "$(p push tester "$h2")" "$(p branch_creation tester h1)"
}
pushes() { printf '%s\n' "$@" | jq -s . > "$S/activity.json"; }
says() { # says <exit> <output pattern> <label> [<sha, or h2>]
  local out rc; out="$(FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" o/r 7 "${4:-$h2}" 2>/dev/null)"; rc=$?
  # shellcheck disable=SC2254  # the pattern is a glob
  case "$out" in $2) [ "$rc" -eq "$1" ] && { ok "$3"; return; } ;; esac
  bad "$3: rc=$rc '$out'"
}

echo "== pr-own.sh =="

setup own;                                                                   says 0 own "the operator alone pushed"
pushes "$(p force_push tester "$h2")" "$(p branch_deletion ann 0000)" "$(p push tester h1)"; says 0 own "another account's deletion of the branch is no push"
{ p push tester "$h2" | jq -s .; p push tester h1 | jq -s .; } > "$S/activity.json"; says 0 own "a list of two pages"
{ p push tester "$h2" | jq -s .; p push ann h1 | jq -s .; } > "$S/activity.json";    says 1 'other: *ann*' "another pusher on the second page"

setup pusher; pushes "$(p push tester "$h2")" "$(p push ann h1)" "$(p push bo h0)";  says 1 'other: *ann, bo*' "two other pushers, whose commits were replaced"
pushes "$(p push tester "$h2")" "$(p pr_merge ann h1)";                          says 1 'other: *ann*' "another account's merge into the branch"
pushes "$(p push 'dependabot[bot]' "$h2")";                                      says 1 'other: *dependabot\[bot\]*' "a bot under its own account"
pushes "$(p push tester "$h2")" "$(p push null h1)";                             says 1 'other: *pushed*' "a push with no account"

setup fork '{"isCrossRepository":true,"author":{"login":"ann"}}';            says 1 'other: *ann*' "a fork"
setup author '{"author":{"login":"ann"}}';                                   says 1 'other: *ann*' "another author"
setup unnamed '{"author":null}';                                             says 1 'other: *author*' "no readable author"
setup nouser; touch "$S/no-user";                                            says 1 'other: *logged in*' "no readable login"
setup nopr; rm "$S/pr.json";                                                 says 1 'other: PR #7 *' "no readable PR"
setup nolist; rm "$S/activity.json";                                         says 1 'other: *list*' "no readable list"
# an empty array is what the list gives for a branch that it knows nothing of
setup empty; echo '[]' > "$S/activity.json";                                 says 1 'other: *list*' "an empty list"
setup nohead;                                                                says 1 'other: *list*head*' "a list without the head" "$h3"
pushes "$(p push ann "$h3")" "$(p push tester "$h2")";                       says 1 'other: *ann*' "another account's push after that commit"

setup usage; n=0
for a in '' 'o/r' 'o/r 7' "o/r x $h2" "r 7 $h2" 'o/r 7 8' "o/r 7 $h2 8" "o/r/s 7 $h2"; do
  # shellcheck disable=SC2086  # each entry is an argument list
  FAKE_GH="$S" GH="$T/bin/fake-gh" bash "$TOOL" $a >/dev/null 2>&1; [ $? -eq 2 ] || { n=1; bad "usage: '$a'"; }
done
[ "$n" -eq 0 ] && [ ! -e "$S/calls" ] && ok "wrong arguments exit 2 with no call"

echo "pr-own-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
