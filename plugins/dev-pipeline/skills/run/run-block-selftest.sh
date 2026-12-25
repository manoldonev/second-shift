#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-block-selftest.sh — run.sh scenario slice: the run block in the PR body. The build writes one pipeline fold after
# the template, with the record link, the baseline and an empty marker pair; run.sh fills the marker region in place,
# rewrites the fold's summary to the outcome, and wraps only its own block when no fold encloses it. The region opens
# with the '## Decisions made for you' table, derived from the record at FIRST and at the head.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-block-selftest] the run block in the PR body"

# the PR body is $FAKE_GH/live-body.md, served both to pr_conventions (pr view) and to the run block's read (api)
cat > "$T/bin/gh-live" <<EOF
#!/usr/bin/env bash
case "\$1 \$2" in
  "api repos/o/r/pulls/7") cat "\$FAKE_GH/live-body.md" ;;
  "pr view") case "\$*" in *body*) jq -n --rawfile b "\$FAKE_GH/live-body.md" --argjson d "\$([ -f "\$FAKE_GH/draft" ] && echo true || echo false)" '{body:\$b, title:"fix: a change", isDraft:\$d}' ;; *) exec "$T/bin/gh" "\$@" ;; esac ;;
  *) exec "$T/bin/gh" "\$@" ;;
esac
EOF
chmod +x "$T/bin/gh-live"
LINK='Decision record: [docs/plans/main-42-decisions.md](https://github.com/o/r/blob/second-shift/42/docs/plans/main-42-decisions.md)'
BASE='Record baseline: 0123456789abcdef0123456789abcdef01234567'
folded_body() { # folded_body <region lines>: the template, then the build's one fold holding the marker pair
  printf '%s\n' 'built-by: second-shift run x' '' '## Summary' '' 'The consumer template section.' '' 'Closes #42' '' \
    '<details><summary>second-shift</summary>' '' '## Review focus' '' 'The build suggests:' '- a file worth a look' '' \
    '<details><summary>a nested fold the build closed</summary>' '' 'inner' '' '</details>' '' "$LINK" "$BASE" '' \
    '<!-- pipeline-cost-block -->'
  [ -z "$1" ] || printf '%s\n' "$1"
  printf '%s\n' '<!-- /pipeline-cost-block -->' '' '</details>'
}
outside() { awk '$0 == "<!-- pipeline-cost-block -->" { s = 1 } !s && !/^<details><summary>second-shift/ { print } $0 == "<!-- /pipeline-cost-block -->" { s = 0 }' "$1"; }
SUMMARY_RE='second-shift: approved after 1 round[(]s[)] · verdict approve · CI none · [$][0-9.]+'

# (b1) the build's fold holds a filled region from an earlier run: the region is replaced where it stands
fixture b1; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; folded_body $'## second-shift run\n\nold block line' > "$FAKE_GH/live-body.md"
RUN_GH="$T/bin/gh-live" run_case "$d"; expect approved "(b1) a body with the build's fold"
B="$FAKE_GH/pr-body.md"
[ "$(grep -cx '<!-- pipeline-cost-block -->' "$B")" = 1 ] && [ "$(grep -cx '<!-- /pipeline-cost-block -->' "$B")" = 1 ] && ! grep -q 'old block line' "$B" \
  && grep -q '^Outcome: approved after 1 round' "$B" && grep -q '| approved |' "$B" \
  && ok "(b1) one marker region, its old content replaced by this run's report" || bad "(b1) body: $(tr '\n' '|' < "$B" | cut -c1-400)"
[ "$(grep -c '^<details' "$B")" = 2 ] && [ "$(grep -cx '</details>' "$B")" = 2 ] && ! grep -q 'Run details' "$B" \
  && ok "(b1) one pipeline fold: the build's nested fold stays, and the block adds no fold of its own" || bad "(b1) folds: $(grep -n 'details' "$B" | tr '\n' '|')"
[ "$(outside "$B")" = "$(outside "$FAKE_GH/live-body.md")" ] && grep -qxF "$LINK" "$B" && grep -qxF "$BASE" "$B" \
  && ok "(b1) every line the build wrote outside the region, the link and the baseline included, is unchanged and in place" || bad "(b1) outside the region: $(diff <(outside "$FAKE_GH/live-body.md") <(outside "$B") | tr '\n' '|')"
grep -qxE "<details><summary>$SUMMARY_RE</summary>" "$B" && [ "$(grep -n '^<details><summary>second-shift' "$B" | cut -d: -f1)" = 9 ] \
  && ok "(b1) the fold's summary, at the build's line, is rewritten to the outcome" || bad "(b1) summary: $(grep -n '<summary>' "$B" | tr '\n' '|')"
pc="$(find "$(SD)" -maxdepth 1 -name 'pr-conventions-*.txt' 2>/dev/null | head -n 1)"
[ -n "$pc" ] && [ ! -s "$pc" ] && ok "(b1) pr_conventions finds the record link inside the fold: no convention unmet" || bad "(b1) pr conventions: ${pc:-no file} $(cat "$pc" 2>/dev/null)"

# (b2) the status post fails: the summary carries the flag, the full note sits inside
fixture b2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; folded_body '' > "$FAKE_GH/live-body.md"
# the REST API's 422 body as gh reports it, the shape run-verdict-selftest.sh's cs5 posts
echo 'gh: Validation Failed (HTTP 422)' > "$FAKE_GH/status-fail"
RUN_GH="$T/bin/gh-live" run_case "$d"; expect approved "(b2) a status post that fails"
B="$FAKE_GH/pr-body.md"
grep -qxE "<details><summary>$SUMMARY_RE · status NOT posted</summary>" "$B" && grep -q '^status: NOT posted (second-shift/review=success on ' "$B" \
  && ok "(b2) the summary ends with the status NOT posted flag, and the note is in the region" || bad "(b2) summary: $(grep '<summary>' "$B" | tr '\n' '|')"

# (b3) a body from before the change: the region stands expanded among the template's lines, with no fold around it
fixture b3; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
printf '%s\n' 'built-by: second-shift run x' '' '## Summary' '' 'The consumer template section.' '' "$LINK" "$BASE" '' 'Closes #42' '' \
  '<!-- pipeline-cost-block -->' '## second-shift run' '' 'Outcome: old.' '' '<details><summary>Run details</summary>' '' '| old | table |' '' '</details>' \
  '<!-- /pipeline-cost-block -->' '' '## Testing' '' 'A template section after the block.' > "$FAKE_GH/live-body.md"
RUN_GH="$T/bin/gh-live" run_case "$d"; expect approved "(b3) a body with no fold around the region"
B="$FAKE_GH/pr-body.md"
[ "$(outside "$B")" = "$(outside "$FAKE_GH/live-body.md")" ] \
  && ok "(b3) every line outside the region is unchanged and in place" || bad "(b3) outside the region: $(diff <(outside "$FAKE_GH/live-body.md") <(outside "$B") | tr '\n' '|')"
r="$(awk '$0 == "<!-- pipeline-cost-block -->" { s = 1 } s { print } $0 == "<!-- /pipeline-cost-block -->" { s = 0 }' "$B")"
[ "$(sed -n 2p <<<"$r")" != "${r%%$'\n'*}" ] && grep -qxE "<details><summary>$SUMMARY_RE</summary>" <<<"$(sed -n 2p <<<"$r")" \
  && [ "$(tail -n 2 <<<"$r" | head -n 1)" = '</details>' ] && [ "$(grep -c '^<details' <<<"$r")" = 1 ] && ! grep -q 'Run details\|Outcome: old' <<<"$r" \
  && ok "(b3) the region wraps only its own block in one fold under the outcome summary" || bad "(b3) region: $(tr '\n' '|' <<<"$r" | cut -c1-400)"

# (b4) the scheduler derives '## Decisions made for you' from the record at FIRST and at the head. Since FIRST, the build
# edits one row, adds one and re-pads one whose cell holds an escaped pipe; one row is user-delegated at
# FIRST and unchanged. The knowledge source's indented row is not a row
fixture b4
L="$d/main/.claude/pipeline-state/42-ledger.md"; cp "$L" "$d/ledger-0.md"
with_rows() { NEW_ROWS="$(printf '%s\n' "$@")" awk '{ print } $0 == "| D-1 | a | b | user-answered | intent |" { print ENVIRON["NEW_ROWS"] }' "$d/ledger-0.md"; }
delegated='| D-2 | Retry cap | Three tries. | user-delegated | intent |'
with_rows "$delegated" '| D-3 | Cache key | The user id. | user-answered | intent |' \
  '| D-5 | Timeout | 30 s \| 60 s under load. | user-answered | intent |' > "$L"
commit_record
mkdir -p "$FAKE_GH/tree-1/docs/plans"
with_rows "$delegated" '| D-3 | Cache key | The tenant id \| the user id. Changed in build: the user id collides across tenants. | user-delegated | intent |' \
  '| D-5   | Timeout   | 30 s \|   60 s under load.    | user-answered   | intent |' \
  '| D-6 | Batch size | 50. Added in build: the API caps a page at 50. | user-delegated | intent |' > "$FAKE_GH/tree-1/docs/plans/main-42-decisions.md"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
run_case "$d"
expect approved "(b4) a build that adds, edits and re-pads record rows"
B="$FAKE_GH/pr-body.md"
region="$(awk '$0 == "<!-- pipeline-cost-block -->" { s = 1; next } $0 == "<!-- /pipeline-cost-block -->" { s = 0 } s' "$B")"
got="$(awk '/^## Decisions made for you$/ { s = 1 } /^## second-shift run$/ { s = 0 } s' <<<"$region")"
want="$(printf '%s\n' '## Decisions made for you' '' \
  'The record has 5 rows at the head. The requester answered 2. The agent decided 3 for you (user-delegated).' '' \
  '| Row | Decision | Provenance |' '| --- | --- | --- |' \
  '| D-2 | Retry cap. Three tries. | user-delegated |' \
  '| D-3 | Edited. Cache key. Was: The user id. Now: The tenant id \| the user id. Changed in build: the user id collides across tenants. | user-delegated |' \
  '| D-6 | Added. Batch size. 50. Added in build: the API caps a page at 50. | user-delegated |' '')"
[ "$(grep -c '^## Decisions made for you$' "$B")" = 1 ] && [ "$got" = "$want" ] \
  && ok "(b4) the run block holds the derived table: the count line, the row delegated at FIRST, the added and edited rows, and no re-padded row" \
  || bad "(b4) section: $(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") | tr '\n' '|')"

# (b5) the build deletes the record: the section says why it holds no table, and the rest of the run block is written
fixture b5; printf 'build-pr-rm-record\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect verdict-uncheckable "(b5) no record at the head"
B="$FAKE_GH/pr-body.md"
got="$(awk '/^## Decisions made for you$/ { s = 1 } /^## second-shift run$/ { s = 0 } s' "$B" 2>/dev/null)"
[[ "$got" =~ ^'## Decisions made for you'$'\n\n''Not derived — the record at '[0-9a-f]{40}':docs/plans/main-42-decisions.md cannot be read.'$'\n'?$ ]] && grep -q '| verdict-uncheckable |' "$B" \
  && ok "(b5) the section holds one 'Not derived' line naming the record it could not read, and the run report follows" || bad "(b5) section: $(tr '\n' '|' <<<"$got")"

# (b6) the lane ends a run on the body a handoff build left, or a lane build under the earlier prompt: the build wrote
# its own '## Decisions made for you' table above the empty markers. The body then holds one table, the derived one
fixture b6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
printf '%s\n' '## Decisions made for you' '' 'The record has 2 rows. The build added 1.' '' '| Row | Decision | Provenance |' '| --- | --- | --- |' \
  '| D-9 | A row the build listed. | user-delegated |' '' '## Checks' '' '| Check | Result |' '| --- | --- |' '| shellcheck | green |' \
  'Skipped: none.' '' > "$T/b6-section.md"
folded_body '' | L="$LINK" awk -v f="$T/b6-section.md" '$0 == ENVIRON["L"] { while ((getline s < f) > 0) print s } { print }' > "$FAKE_GH/live-body.md"
RUN_GH="$T/bin/gh-live" run_case "$d"; expect approved "(b6) a body that holds a build-written changed-row table"
B="$FAKE_GH/pr-body.md"
region="$(awk '$0 == "<!-- pipeline-cost-block -->" { s = 1; next } $0 == "<!-- /pipeline-cost-block -->" { s = 0 } s' "$B")"
kept="$(outside "$FAKE_GH/live-body.md" | awk '/^## Decisions made for you$/ { s = 1; next } /^## Checks$/ { s = 0 } !s')"
grep -q 'A row the build listed' "$FAKE_GH/live-body.md" && [ "$(grep -c '^## Decisions made for you$' "$B")" = 1 ] && grep -q '^## Decisions made for you$' <<<"$region" && ! grep -q 'A row the build listed' "$B" \
  && ok "(b6) the body holds one '## Decisions made for you', the derived one inside the run block" || bad "(b6) sections: $(grep -n 'Decisions made for you\|A row the build listed' "$B" | tr '\n' '|')"
[ "$(outside "$B")" = "$kept" ] \
  && ok "(b6) every other line the build wrote, its '## Checks' table included, is unchanged and in place" || bad "(b6) outside the region: $(diff <(printf '%s\n' "$kept") <(outside "$B") | tr '\n' '|')"

# (b7) round 1 binds needs-work at its head; round 2's build edits a row, adds a delegated row, deletes a row and pushes,
# and the run ends on the cost ceiling before any check reads that head. The table reads the branch's pushed head, not the
# last checked one
fixture b7
L="$d/main/.claude/pipeline-state/42-ledger.md"; cp "$L" "$d/ledger-0.md"
with_rows '| D-4 | Log level | Info. | user-answered | intent |' > "$L"
commit_record
mkdir -p "$FAKE_GH/tree-3/docs/plans"
awk '$0 == "| D-4 | Log level | Info. | user-answered | intent |" { next }
  $0 == "| D-1 | a | b | user-answered | intent |" { print "| D-1 | a | c. Changed in build: b broke. | user-delegated | intent |"
  print "| D-2 | Page size | 50. Added in build: the API caps a page at 50. | user-delegated | intent |"; next } { print }' \
  "$d/main/.claude/pipeline-state/42-ledger.md" > "$FAKE_GH/tree-3/docs/plans/main-42-decisions.md"
printf 'build-pr\nreview-needs-work\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; FAKE_COST=40 RUN_COST_CEILING=100 run_case "$d"
expect cost-spent "(b7) a round-2 build that pushes, then crosses the cost ceiling"
B="$FAKE_GH/pr-body.md"
got="$(awk '/^## Decisions made for you$/ { s = 1 } /^## second-shift run$/ { s = 0 } s' "$B" 2>/dev/null)"
grep -qF '| D-1 | Edited. a. Was: b. Now: c. Changed in build: b broke. | user-delegated |' <<<"$got" \
  && grep -qF '| D-2 | Added. Page size. 50. Added in build: the API caps a page at 50. | user-delegated |' <<<"$got" \
  && grep -qF '| D-4 | Deleted. Log level. Was: Info. | deleted (was user-answered) |' <<<"$got" \
  && ok "(b7) the table lists the rows the last pushed head changed or deleted, though no check read that head" || bad "(b7) section: $(tr '\n' '|' <<<"$got")"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
