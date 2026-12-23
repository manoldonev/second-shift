#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-operator-selftest.sh — run.sh scenario slice: every write goes through the operator's own gh and
# git identity, whatever an old config still says, and only the operator's comments count.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-operator-selftest] the operator's gh and git identity, a leftover tracker.bot, whose comments count"

OLD_BOT='{"enabled":true,"envVar":"FAKE_WRAPPER","app":{"clientId":"Iv1-test","appName":"old-bot","privateKeyFilename":"old-bot.pem","installationId":7}}'
OLD_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\",\"bot\":$OLD_BOT},\"paths\":{\"plansDir\":\"docs/plans\"}}"
cat > "$T/bin/gh-wrapper" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "\$FAKE_GH/wrapper-calls"; FAKE_GH_AS=wrapper exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-wrapper"
allowed() { grep -A1 -x -- '--allowedTools' "$1" | tail -n 1; }
denied() { grep -A1 -x -- '--disallowedTools' "$1" | tail -n 1; }

# (o1) a working wrapper and an app name in both files, as an un-migrated consumer has them: the run never calls the
#      wrapper, and gh is found on PATH, as in a consumer's shell
FIXTURE_CONFIG="$OLD_CONFIG" fixture o1; printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
printf '{"tracker":{"branchPrefix":"mine/","bot":{"app":{"appName":"old-bot"}}}}\n' > "$d/main/.claude/second-shift.config.local.json"
if [ "$CASE_ON" -eq 1 ]; then
  git -C "$d/main" config user.name operator; git -C "$d/main" config user.email operator@x
  OUT="$( cd "$d/main" && PATH="$T/bin:$PATH" FAKE_WRAPPER="$T/bin/gh-wrapper" env -u RUN_GH -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL -u GIT_COMMITTER_NAME -u GIT_COMMITTER_EMAIL bash "$RUN" 42 2>&1 )"; RC=$?
  TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
fi
expect approved "(o1) a config that still carries the old block runs"
[ ! -f "$FAKE_GH/wrapper-calls" ] && ok "(o1) the wrapper is never called" || bad "(o1) wrapper calls: $(tr '\n' '|' < "$FAKE_GH/wrapper-calls")"
grep -qx in-progress "$FAKE_GH/labels" && ! grep -qx ready-for-dev "$FAKE_GH/labels" && grep -q 'stage: lean-claimed' "$FAKE_GH/issue-comments" \
  && ok "(o1) the labels are swapped and the claim marker is posted" || bad "(o1) labels: $(tr '\n' ' ' < "$FAKE_GH/labels")"
o_ids="$(git -C "$d/origin.git" log --format='%an <%ae> / %cn <%ce>' main..mine/42 2>/dev/null | sort -u)"
[ "$o_ids" = 'operator <operator@x> / operator <operator@x>' ] && ok "(o1) every commit on the branch, the record's included, is the operator's" || bad "(o1) commit identities: $o_ids"
[ "$(cut -d' ' -f1 "$FAKE_GH/statuses" 2>/dev/null | sort -u)" = operator ] && [ "$(cat "$FAKE_GH/minimized" 2>/dev/null)" = 'operator N1' ] \
  && ok "(o1) the commit statuses and the minimized verdict are the operator's writes" || bad "(o1) statuses: $(tr '\n' '|' < "$FAKE_GH/statuses" 2>/dev/null) minimized: $(tr '\n' '|' < "$FAKE_GH/minimized" 2>/dev/null)"
grep -q '^verdict: approve$' "$FAKE_GH/pr-comment-bodies" 2>/dev/null && ok "(o1) the scheduler posts the verdict through gh" || bad "(o1) no verdict among the PR comments"
! grep -qi 'tracker\.bot' <<<"$OUT" && ok "(o1) the run says nothing about the old block" || bad "(o1) $(grep -i 'tracker\.bot' <<<"$OUT" | head -n 2 | tr '\n' '|')"

grep -qF "\`gh pr comment <pr> --body-file <a file you wrote with Write>\`" "$FAKE_GH/prompt-3.txt" && ! grep -qiE 'wrapper|bot-commit' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-3.txt" \
  && ok "(o1) the round-2 build is told to reply with gh pr comment, and no build prompt names a wrapper" || bad "(o1) reply rule: $(grep -n 'pr comment\|wrapper\|bot-commit' "$FAKE_GH/prompt-1.txt" "$FAKE_GH/prompt-3.txt" | cut -c1-200 | tr '\n' '|')"
o_miss=""; for n in 1 3; do case ",$(allowed "$FAKE_GH/args-$n.txt")," in *',Bash(gh pr comment*),'*) ;; *) o_miss="$o_miss [build $n: no gh pr comment]" ;; esac; done
for n in 1 2 3 4; do
  ! grep -qE 'gh-wrapper|bot-commit' "$FAKE_GH/args-$n.txt" || o_miss="$o_miss [session $n: a wrapper rule]"
  for f in edit-last delete-last; do case ",$(denied "$FAKE_GH/args-$n.txt")," in *",Bash(gh pr comment *--$f*),"*) ;; *) o_miss="$o_miss [session $n: --$f not denied]" ;; esac; done
done
[ -z "$o_miss" ] && ok "(o1) both builds are granted gh pr comment, no session has a wrapper rule, and every session is denied --edit-last and --delete-last" || bad "(o1) tool rules:$o_miss"

# (o2) the leftover block is passed over, never an excuse for another key
FIXTURE_CONFIG="$OLD_CONFIG" fixture o2; printf '{"tracker":{"bot":%s},"run":{"maxRounds":9}}\n' "$OLD_BOT" > "$d/main/.claude/second-shift.config.local.json"
run_case "$d"; expect env-config-local "(o2) another key in the per-engineer file is refused"
grep -q 'sets run\.maxRounds ' <<<"$OUT" && ! grep -q 'tracker\.bot' <<<"$OUT" && grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -f "$FAKE_GH/calls" ] \
  && ok "(o2) refused before the claim, naming that key and not the leftover block" || bad "(o2) $(grep 'terminal' <<<"$OUT" | head -n 1)"

# only the account gh is logged in as counts: a Bot's marker is no claim and a Bot's verdict does not bind
fixture v4; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
jq '. + [{body:"<!-- run_id: x -->\n<!-- stage: lean-claimed -->",user:{login:"some-app[bot]",type:"Bot"},created_at:"2020-01-01T00:00:00Z",updated_at:"2020-01-01T00:00:00Z"}]' "$FAKE_GH/comments.json" > "$FAKE_GH/c.tmp" && mv "$FAKE_GH/c.tmp" "$FAKE_GH/comments.json"
run_case "$d"; expect claimed-elsewhere "(v4) a Bot-authored marker is not the lane's claim"
fixture rauthb; printf 'build-pr\nreview-approve\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; FAKE_VERDICT_AUTHOR='some-app[bot]' FAKE_VERDICT_AUTHOR_TYPE=Bot run_case "$d"
expect review-unbound "[B10] a verdict posted by a Bot account"
says() { jq --arg u "$1" --arg b "$2" --arg t "$3" '. + [{body:$b,user:{login:$u,type:"User"},created_at:$t,updated_at:$t}]' "$FAKE_GH/comments.json" > "$FAKE_GH/c.tmp" && mv "$FAKE_GH/c.tmp" "$FAKE_GH/comments.json"; }
fixture ohand; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
says tester $'<!-- run_id: h1 -->\n<!-- stage: lean-claimed -->' 2020-01-01T00:00:00Z
says stranger 'second-shift run h1: build-handoff — BUILD handed to the calling session' 2020-01-02T00:00:00Z
run_case "$d"; expect approved "(ohand) a stranger's build-handoff comment does not hold the operator's claimed ticket"

# a login that cannot be read is a failed tracker read: refused before the claim, and never a discarded verdict
fixture onouser; echo 0 > "$FAKE_GH/no-user"; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect env-tracker-unreadable "(onouser) gh logged in as an App"
grep -qx ready-for-dev "$FAKE_GH/labels" && [ ! -s "$FAKE_GH/issue-comments" ] && [ ! -f "$FAKE_GH/calls" ] \
  && ok "(onouser) refused before the claim, with nothing written and no session spawned" || bad "(onouser) labels: $(tr '\n' ' ' < "$FAKE_GH/labels") claude calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"
fixture olate; echo 2 > "$FAKE_GH/no-user"; printf 'build-pr\nreview-approve\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
expect env-tracker-unreadable "(olate) a login that becomes unreadable after the review"
[ "$(cat "$FAKE_GH/calls" 2>/dev/null)" = 2 ] && ok "(olate) no second review is paid for" || bad "(olate) claude calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
