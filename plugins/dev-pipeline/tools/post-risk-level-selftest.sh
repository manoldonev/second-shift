#!/usr/bin/env bash
# post-risk-level-selftest.sh — behavioral selftest for tools/post-risk-level.sh.
#
# INVARIANTS GUARDED: the status holds the level that the review judged, on the given sha, in state success; the label
# holds the higher of that level and the PR's present risk label, so no call lowers one; each risk label the repo lacks is created; a
# usage error or an unreadable label list writes nothing; a refused write is exit 3 with gh's error.
#
# Operator-safe: a fake gh, no network. Exit code = number of failed checks.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/post-risk-level.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/post-risk-level-selftest.XXXXXX")"
trap 'rm -rf "$T"' EXIT

# fake gh: $S/pr-labels and $S/repo-labels hold one name a line, $S/writes logs each write. A line of $S/refuse is a
# '<verb> <path>' prefix that gets the REST API's 403 body, "Resource not accessible by integration"; a missing label is
# its 404 ("Get a label", docs.github.com/en/rest/issues/labels), which gh reports as "gh: Not Found (HTTP 404)"
cat > "$T/gh" <<'EOF'
#!/usr/bin/env bash
S="$FAKE_GH"
refused() { [ -f "$S/refuse" ] && while IFS= read -r r; do case "$1" in "$r"*) echo "gh: Resource not accessible by integration (HTTP 403)" >&2; exit 1 ;; esac; done < "$S/refuse"; }
[ "$1 $2" != "repo view" ] || { echo o/r; exit 0; }
[ "$1" = api ] || { echo "fake gh: unhandled $*" >&2; exit 1; }
if [ "$2" != -X ]; then
  refused "GET $2"
  case "$2" in
    repos/o/r/issues/7/labels*) jq -Rn '[inputs | {name: .}]' < "$S/pr-labels" ;;
    repos/o/r/labels/*) grep -qx "${2##*/}" "$S/repo-labels" || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; } ;;
    *) echo "fake gh: unhandled $*" >&2; exit 1 ;;
  esac
  exit 0
fi
refused "$3 $4"
echo "$3 $4 ${*:5}" >> "$S/writes"
case "$3 $4" in
  "POST repos/o/r/labels") echo "${6#name=}" >> "$S/repo-labels" ;;
  "POST repos/o/r/issues/7/labels") echo "${6#labels\[\]=}" >> "$S/pr-labels" ;;
  "DELETE repos/o/r/issues/7/labels/"*) grep -vx "${4##*/}" "$S/pr-labels" > "$S/l.tmp"; mv "$S/l.tmp" "$S/pr-labels" ;;
esac
EOF
chmod +x "$T/gh"

SHA=0123456789abcdef0123456789abcdef01234567
start() { S="$T/$1"; mkdir -p "$S"; : > "$S/writes"; printf 'risk:critical\nrisk:high\nrisk:normal\nrisk:low\n' > "$S/repo-labels"; shift; : > "$S/pr-labels"; [ $# -eq 0 ] || printf '%s\n' "$@" > "$S/pr-labels"; }
run() { FAKE_GH="$S" GH="$T/gh" bash "$TOOL" "$@" > "$S/out" 2> "$S/err"; RC=$?; }
labels() { sort "$S/pr-labels" | tr '\n' ' '; }
status() { grep '/statuses/' "$S/writes"; }
wrote() { grep -c . "$S/writes"; }
state() { echo "rc=$RC out=$(cat "$S/out") err=$(tr '\n' '|' < "$S/err") labels=$(labels) writes=$(tr '\n' '|' < "$S/writes")"; }

echo "== post-risk-level.sh =="

start r1 ci:skip; run 7 "$SHA" normal 'it changes a query'
[ "$RC" -eq 0 ] && [ "$(status)" = "POST repos/o/r/statuses/$SHA -f state=success -f context=second-shift/risk -f description=normal — review: it changes a query" ] \
  && [ "$(labels)" = "ci:skip risk:normal " ] && [ "$(cat "$S/out")" = "effective risk: normal" ] \
  && ok "(r1) the status carries the level, the setter and the reason on the sha, and the PR gets the label" || bad "(r1) $(state)"

start r2 risk:high; run --repo o/r 7 "$SHA" low 'only docs'
[ "$RC" -eq 0 ] && [ "$(labels)" = "risk:high " ] && grep -q 'description=low — review: only docs$' "$S/writes" && [ "$(wrote)" -eq 1 ] \
  && [ "$(cat "$S/out")" = "effective risk: high" ] \
  && ok "(r2) a high label stays, high is the effective level, and the status carries the judged low" || bad "(r2) $(state)"

start r3 Risk:High; run 7 "$SHA" normal x
[ "$RC" -eq 0 ] && [ "$(labels)" = "Risk:High " ] && ok "(r3) a label a person wrote in another case counts too" || bad "(r3) $(state)"

start r4 risk:low risk:normal; run 7 "$SHA" high 'it edits a hook'
[ "$RC" -eq 0 ] && [ "$(labels)" = "risk:high " ] && ok "(r4) a higher level replaces each lower label" || bad "(r4) $(state)"

start r4b risk:high; run 7 "$SHA" critical 'any caller gets a token'; after="$(labels)"; run 7 "$SHA" high 'it edits a hook'
[ "$RC" -eq 0 ] && [ "$after" = "risk:critical " ] && [ "$(labels)" = "risk:critical " ] && [ "$(cat "$S/out")" = "effective risk: critical" ] \
  && grep -q 'description=critical — review: any caller gets a token$' "$S/writes" \
  && ok "(r4b) critical replaces high, and a later high leaves the critical label in place" || bad "(r4b) after=$after $(state)"

repo_labels() { sort "$S/repo-labels" | tr '\n' ' '; }
start r5; : > "$S/repo-labels"; run 7 "$SHA" low x
[ "$RC" -eq 0 ] && [ "$(repo_labels)" = "risk:critical risk:high risk:low risk:normal " ] && [ "$(labels)" = "risk:low " ] && ok "(r5) a repo with no risk label gets all four, and the PR gets its own" || bad "(r5) $(state)"

start r5b risk:normal; echo risk:normal > "$S/repo-labels"; run 7 "$SHA" normal x
[ "$RC" -eq 0 ] && [ "$(repo_labels)" = "risk:critical risk:high risk:low risk:normal " ] && [ "$(labels)" = "risk:normal " ] && [ "$(grep -c '^POST repos/o/r/labels ' "$S/writes")" -eq 3 ] \
  && ok "(r5b) only the labels the repo lacks are created, also when the PR has its label" || bad "(r5b) $(state)"

start r6; run 7 "$SHA" high "$(printf 'é%.0s' $(seq 200))"
d="$(status)"; d="${d#*description=}"
[ "$RC" -eq 0 ] && [ "$(jq -rn --arg d "$d" '$d | length')" -eq 140 ] && ok "(r6) the description is cut to 140 characters" || bad "(r6) $(state)"

start r7
bad_args=0
while IFS='|' read -r pr sha level reason; do run "$pr" "$sha" "$level" "$reason"; [ "$RC" -eq 2 ] || bad_args=$((bad_args+1)); done <<EOF
7|$SHA|severe|x
7|$SHA|High|x
7|$SHA|high|
x|$SHA|high|x
7|HEAD|high|x
EOF
run 7 "$SHA" high $'two\nlines'; [ "$RC" -eq 2 ] || bad_args=$((bad_args+1))
run 7 "$SHA" high; [ "$RC" -eq 2 ] || bad_args=$((bad_args+1))
[ "$bad_args" -eq 0 ] && [ "$(wrote)" -eq 0 ] && ok "(r7) an unknown level or a malformed argument is exit 2, nothing written" || bad "(r7) $bad_args not refused; $(state)"

start r8 risk:low; echo 'GET repos/o/r/issues/7/labels' > "$S/refuse"; run 7 "$SHA" high x
[ "$RC" -eq 3 ] && [ "$(wrote)" -eq 0 ] && grep -q 'HTTP 403' "$S/err" && ok "(r8) unreadable labels: exit 3 with gh's error, nothing written" || bad "(r8) $(state)"

start r9 risk:low; echo 'POST repos/o/r/statuses/' > "$S/refuse"; run 7 "$SHA" high x
[ "$RC" -eq 3 ] && grep -q 'second-shift/risk NOT posted .*HTTP 403' "$S/err" && [ "$(labels)" = "risk:high " ] && [ ! -s "$S/out" ] \
  && ok "(r9) a refused status: exit 3 with gh's error, and the label is still raised" || bad "(r9) $(state)"

start r10 risk:low; echo 'POST repos/o/r/issues/7/labels' > "$S/refuse"; run 7 "$SHA" high x
[ "$RC" -eq 3 ] && grep -q 'risk:high could not be added .*HTTP 403' "$S/err" && [ "$(labels)" = "risk:low " ] \
  && ok "(r10) a refused label: exit 3 with gh's error, and the lower label is not removed" || bad "(r10) $(state)"

start r11; echo risk:low > "$S/repo-labels"; echo 'POST repos/o/r/labels' > "$S/refuse"; run 7 "$SHA" low x
[ "$RC" -eq 3 ] && grep -q 'risk:high could not be created .*HTTP 403' "$S/err" && [ "$(labels)" = "risk:low " ] \
  && ok "(r11) a refused creation of another label: exit 3 with gh's error, and the PR still gets its label" || bad "(r11) $(state)"

echo "post-risk-level-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
