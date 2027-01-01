#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-audit-selftest.sh — run.sh scenario slice: audit-round rows: placeholders, render and smoke
# commands, fail-closed diffs, unreadable arms.
# The fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-audit-selftest] audit-round rows"


# ---- rows, audit round 1 ----
# A9: the magnitude half of the positive-integer test (orch:540 `-ge 1`)
fixture au1; OUT="$( cd "$d/main" && bash "$RUN" 42 --max-rounds 00 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect usage-max-rounds "[A9] --max-rounds 00 is below 1"; [ "$RC" -eq 2 ] && ok "[A9] exit 2" || bad "[A9] exit $RC"

# E15: the earlier block is found under CRLF, as a body round-tripped through the GitHub API carries it (gate:6321-6324)
fixture au2; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-crlf" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "api repos/o/r/pulls/7" ]; then printf '{"body":"built-by: fake\\r\\n\\r\\n<!-- pipeline-cost-block -->\\r\\nold block line\\r\\n<!-- /pipeline-cost-block -->\\r\\n\\r\\nKEEP THIS LINE\\r\\n"}'; else exec "$T/bin/gh" "\$@"; fi
EOF
chmod +x "$T/bin/gh-crlf"; RUN_GH="$T/bin/gh-crlf" run_case "$d"; expect approved "[E15] run against a CRLF body"
grep -q 'KEEP THIS LINE' "$FAKE_GH/pr-body.md" && ! grep -q 'old block line' "$FAKE_GH/pr-body.md" && [ "$(grep -c '<!-- pipeline-cost-block -->' "$FAKE_GH/pr-body.md")" = 1 ] && ok "[E15] the CRLF block was replaced, not appended to" || bad "[E15] body: $(tr '\n' '|' < "$FAKE_GH/pr-body.md" | cut -c1-240)"

# G8 C22: "configured" is a config-time predicate — a when-scoped lane that did not run on this diff is still a configured check (gate:5193-5202)
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"docs","when":["docs/**"],"commands":["false"]}]}}}' fixture au3 ""
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[G8] configured-but-skipped is not unverified"

# K12: a timed-out review session gets the one re-spawn
fixture au5; printf 'build-pr\nbuild-sleep\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_REVIEW_TIMEOUT=2 run_case "$d"; expect approved "[K12] a timed-out review is re-spawned once"
[ "$(cat "$FAKE_GH/calls")" = 3 ] && ok "[K12] one re-spawn, no build" || bad "[K12] calls=$(cat "$FAKE_GH/calls")"
[ -f "$(SD)/checks-1.1.log" ] && [ ! -f "$(SD)/checks-1.1-retry1.log" ] && ok "[K12] the checks did not re-run for an unmoved head" || bad "[K12] checks re-ran: $(cd "$(SD)" && echo checks-*)"
grep -qF '| review-1.1 | ? | unpriced (no total_cost_usd) |' "$FAKE_GH/pr-body.md" && grep -q '[$][0-9.]* + unpriced' "$FAKE_GH/pr-body.md" && ok "[K12] the killed review is an unpriced row, never \$0.00" || bad "[K12] rows: $(grep -E '^[|] (build|review)' "$FAKE_GH/pr-body.md" | tr '\n' '|')"
# its denials were never read: "?", never a 0 a reader takes for a clean session; the re-spawn that did report counts
# shellcheck disable=SC2016  # the run block's literal dollar costs
grep -qxF '| review-1.1 | ? | unpriced (no total_cost_usd) | ? |' "$FAKE_GH/pr-body.md" && grep -qxF '| review-1.1-retry1 | 3 | $1.00 | 1 |' "$FAKE_GH/pr-body.md" && [ ! -e "$(SD)/denials-review-1.1.txt" ] \
  && ok "[K12] the killed review's denials are unread (?), not 0" || bad "[K12] denials cells: $(grep -E '^[|] review' "$FAKE_GH/pr-body.md" | tr '\n' '|')"
sleep 1; session_sleep_reap

# (poll-bound) a `sleep` first on the path logs each wait of the scheduler, and whether the build session's child was alive
fixture poll-bound; mkdir -p "$d/bin"
cat > "$d/bin/sleep" <<EOF
#!/usr/bin/env bash
s=gone; ! pgrep -f "sleep 60 -- \$FAKE_GH\\$" >/dev/null 2>&1 || s=alive
echo "\$1 \$s" >> '$d/waits'; exec /bin/sleep "\$@"
EOF
chmod +x "$d/bin/sleep"; : > "$d/waits"
# 25 waits of 0.2 s and two of 1 s make the bound of 7 s; a wait of 1 s after the child died is the grace period's
printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"; PATH="$d/bin:$PATH" RUN_BUILD_TIMEOUT=7 run_case "$d"
expect build-blocked "(poll-bound) a session past its bound"
[ "$(head -n 25 "$d/waits" | cut -d' ' -f1 | sort -u)" = 0.2 ] && [ "$(sed -n '26,27p' "$d/waits" | tr '\n' '|')" = '1 alive|1 alive|' ] && [ "$(grep -c ' alive$' <<<"$(sed '1,27d' "$d/waits")")" = 0 ] \
  && ok "(poll-bound) the session is alive through 7 s of waits, and stopped then" || bad "(poll-bound) waits: $(uniq -c "$d/waits" | tr '\n' '|')"
session_sleep_reap

# C13: the docs/plans default is where the record lands when no config says otherwise
fixture au6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; rm "$d/main/.claude/second-shift.config.json"
echo '{"tracker":{"branchPrefix":"second-shift/"}}' > "$d/main/.claude/second-shift.config.local.json"
OUT="$( cd "$d/main" && env -u SECOND_SHIFT_CONFIG bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
git -C "$d/origin.git" cat-file -e second-shift/42:docs/plans/main-42-decisions.md 2>/dev/null && ok "[C13] the record is committed under docs/plans by default" || bad "[C13] record not at docs/plans ($TERM_SLUG)"

# ---- rows, audit round 2 ----
# C24 C25 H8: placeholder values are shell-quoted into the command (gate:4005-4030 shquote/subst); a render that fails or writes nothing is red
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"printf %s {route} {state} > {out}\",\"smokeCommand\":\"test {mustShow} = 'a b' && test {route} = 'x&y z'\"}}}" fixture ar1 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | x&y z | filters expanded | 1:2 | a b |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[C24 C25] a route with '&' and a space, a state and a must-show with spaces, reach the commands as single arguments"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"case {state} in fails) false ;; blank) true ;; image) cp $T/px.png {out}; false ;; esac\",\"smokeCommand\":\"true\"}}}" fixture h8 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | fails | 1:2 | ok |\n| RS-2 | a | blank | 1:3 | ok |\n| RS-3 | a | image | 1:4 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[H8] three renders that fail"
while IFS='|' read -r row what; do
  grep -q "^RED: $row" "$(SD)/smoke-1.1.log" 2>/dev/null && ok "[H8] $what" || bad "[H8] $what: no '$row' in $(tr '\n' '|' < "$(SD)/smoke-1.1.log" 2>/dev/null | cut -c1-400)"
done <<'EOF'
RS-1 render failed|a render command that fails is red
RS-2 exited 0 but wrote no image|a render that exits 0 and writes no image is red
RS-3 render failed|an image written by a render that exited non-zero is still red
EOF

# H9: the duplicate detector compares against EVERY earlier state (gate:4991-4994), not only the previous one
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"printf %s {state} > {out}","smokeCommand":"true"}}}' fixture ar4 "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n| RS-2 | a | empty | 1:3 | ok |\n| RS-3 | a | default | 1:4 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[H9] states a,b,a: the third is identical to the first"
grep -q 'RS-1 and RS-3' "$(SD)/smoke-1.1.log" 2>/dev/null && ok "[H9] the log names both rows" || bad "[H9] log: $(tr '\n' '|' < "$(SD)/smoke-1.1.log" 2>/dev/null | cut -c1-200)"

# H14: a smokeCommand that takes {textScale} runs every row at 1 and at 2; {textScale} goes in before {mustShow}
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"printf %s {state} > {out}\",\"smokeCommand\":\"cat > /dev/null; echo {route} {textScale} >> $T/h14a.calls && test {mustShow} = 'Size {''textScale}x'\"}}}" fixture h14a "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | Size {textScale}x |\n| RS-2 | b | empty | 1:3 | Size {textScale}x |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[H14] a smokeCommand with {textScale} and a must-show carrying the literal token"
[ "$(tr '\n' '|' < "$T/h14a.calls" 2>/dev/null)" = "a 1|a 2|b 1|b 2|" ] && ok "[H14] each row is smoked at text scale 1 and at 2, also when the scaled smoke reads stdin" || bad "[H14] calls: $(tr '\n' '|' < "$T/h14a.calls" 2>/dev/null)"
grep -q 'scaled smoke: not configured' <<<"$OUT" && bad "[H14] the not-configured note printed for a smokeCommand that takes {textScale}" || ok "[H14] no not-configured note when {textScale} is taken"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"test {textScale} = 1\"}}}" fixture h14b "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[H14] a smoke red only at text scale 2 ends the round red"
grep -qx "RED: RS-1 at text scale 2: smoke failed: test 2 = 1" "$(SD)/smoke-1.1.log" 2>/dev/null && grep -q "^ok: RS-1 at text scale 1 " "$(SD)/smoke-1.1.log" && ! grep -q 'at text scale 1: smoke failed' "$(SD)/smoke-1.1.log" \
  && ok "[H14] the red names the row, the scale and the substituted command; scale 1 stays ok" || bad "[H14] log: $(tr '\n' '|' < "$(SD)/smoke-1.1.log" 2>/dev/null | cut -c1-240)"
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"printf %s {state} > {out}\",\"smokeCommand\":\"echo {route} >> $T/h14c.calls && { test -f $T/h14c.green || { touch $T/h14c.green; false; }; }\"}}}" fixture h14c "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n| RS-2 | b | empty | 1:3 | ok |\n'
printf 'build-pr\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[H14] no {textScale}: a red-then-green attempt over two rows"
[ "$(tr '\n' '|' < "$T/h14c.calls" 2>/dev/null)" = "a|b|a|b|" ] && ok "[H14] without {textScale} each row is smoked once per attempt" || bad "[H14] calls: $(tr '\n' '|' < "$T/h14c.calls" 2>/dev/null)"
grep -qF "RED: RS-1 must-show 'ok' not satisfied: echo 'a' >> $T/h14c.calls" "$FAKE_GH/prompt-2.txt" && grep -q '^A red check cannot be rebutted.*a smoke command, write the command to a script' "$FAKE_GH/prompt-2.txt" \
  && ok "[H14] the next build gets the red smoke command and is sent to a scratch script for it" || bad "[H14] second prompt: $(grep -E 'RED: RS-1|cannot be rebutted' "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"
[ "$(grep -c 'scaled smoke: not configured (smokeCommand takes no {textScale})' <<<"$OUT")" -eq 1 ] && ok "[H14] the not-configured note is printed exactly once per run" || bad "[H14] note printed $(grep -c 'scaled smoke: not configured' <<<"$OUT") times"
[ "$(grep -c '^scaled smoke: not configured (smokeCommand takes no {textScale})$' "$FAKE_GH/pr-body.md" 2>/dev/null)" -eq 1 ] && ok "[H14] the run block carries the note once" || bad "[H14] run block: $(grep -c 'scaled smoke' "$FAKE_GH/pr-body.md" 2>/dev/null)"
! grep -q 'scaled smoke' "$(SD)"/smoke-*.log 2>/dev/null && ok "[H14] the note never enters a smoke log (the build's findings)" || bad "[H14] the note is in a smoke log"

# H14: a stdin-reading render or smoke command must not swallow the rows still to run
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cat > /dev/null; printf %s {state} > {out}\",\"smokeCommand\":\"cat > /dev/null; echo {route} >> $T/h14d.calls\"}}}" fixture h14d "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n| RS-2 | b | empty | 1:3 | ok |\n| RS-3 | c | error | 1:4 | ok |\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[H14] stdin-reading render and smoke commands over three rows"
[ "$(tr '\n' '|' < "$T/h14d.calls" 2>/dev/null)" = "a|b|c|" ] && ok "[H14] all three rows are smoked when the commands read stdin" || bad "[H14] calls: $(tr '\n' '|' < "$T/h14d.calls" 2>/dev/null)"

# H14: a red at text scale 1 does not skip text scale 2
FIXTURE_CONFIG="{\"tracker\":{\"type\":\"github\",\"branchPrefix\":\"second-shift/\"},\"paths\":{\"plansDir\":\"docs/plans\"},\"design\":{\"provider\":\"figma\",\"liveRender\":{\"command\":\"cp $T/px.png {out}\",\"smokeCommand\":\"test {textScale} = 2\"}}}" fixture h14e "- true" $'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[H14] a smoke red only at text scale 1 ends the round red"
grep -qx "RED: RS-1 at text scale 1: smoke failed: test 1 = 2" "$(SD)/smoke-1.1.log" 2>/dev/null && grep -q "^ok: RS-1 at text scale 2 " "$(SD)/smoke-1.1.log" \
  && ok "[H14] after a scale-1 red, scale 2 still runs and is logged ok" || bad "[H14] log: $(tr '\n' '|' < "$(SD)/smoke-1.1.log" 2>/dev/null | cut -c1-240)"

# H14: the not-configured note needs armed rows; a 'Design: none' record carries none
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"design":{"provider":"figma","liveRender":{"command":"true","smokeCommand":"true"}}}' fixture h14g "- true" $'\n## Design\n\nDesign: none — a wording change, nothing renders\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[H14] Design: none with a smokeCommand that takes no {textScale}"
! grep -q 'scaled smoke: not configured' <<<"$OUT" && ! grep -q 'scaled smoke' "$FAKE_GH/pr-body.md" 2>/dev/null \
  && ok "[H14] no not-configured note when the record arms no rows" || bad "[H14] the note printed for a record that arms no rows"

# C20: the when-glob diff is fail-closed (gate:3970-3981) — a diff that cannot be read never skips every when-scoped lane
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"e2e","when":["src/**"],"commands":["false"]}]}}}' fixture ar5 ""
printf 'build-delete-test\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitnameonlydead"
cat > "$T/gitnameonlydead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" diff --name-only "*) case "\$*" in *..*) ;; *) exit 128 ;; esac ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitnameonlydead/git"; OUT="$( cd "$d/main" && PATH="$T/gitnameonlydead:$PATH" bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
[ "$RC" -eq 2 ] && [ "$TERM_SLUG" != approved ] && ok "[C20] an unreadable diff stops the run ($TERM_SLUG) instead of skipping the when-scoped lane" || bad "[C20] rc=$RC $TERM_SLUG"

# J5: the staleness overlap diffs are fail-closed too
fixture ar6; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[J5] first run"
( cd "$d/main" && git fetch -q origin && git reset -q --hard origin/main && echo moved >> work.txt && git add work.txt && git commit -qm "base moves" && git push -q origin main ) 2>/dev/null
printf 'build-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; : > "$FAKE_GH/calls"; printf 'in-progress\nopus\n' > "$FAKE_GH/labels"
OUT="$( cd "$d/main" && PATH="$T/gitnameonlydead:$PATH" bash "$RUN" 42 --resume 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect staleness-unreadable "[J5] a base move whose overlap cannot be computed is unreadable, never 'moved into nothing of ours'"

# I7: a comment listing that is not an array is an unreadable tracker, not review-unbound (orch:700)
fixture ar7; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-comments-object" <<EOF
#!/usr/bin/env bash
if [ "\$1" = api ] && [[ "\$2" == *issues/7/comments* ]]; then echo '{"message":"rate limited"}'; exit 0; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-comments-object"; RUN_GH="$T/bin/gh-comments-object" run_case "$d"; expect env-tracker-unreadable "[I7] a non-array comment listing"

# F16: the record read for the build prompt is checked
fixture ar8; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitshowdead"
cat > "$T/gitshowdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" show "*) exit 128 ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitshowdead/git"; OUT="$( cd "$d/main" && PATH="$T/gitshowdead:$PATH" bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
[ "$RC" -eq 2 ] && [ ! -f "$FAKE_GH/calls" ] && ok "[F16] a record that cannot be read at its first commit stops before any build ($TERM_SLUG)" || bad "[F16] rc=$RC $TERM_SLUG calls=$(cat "$FAKE_GH/calls" 2>/dev/null)"

# B22: a closing comment that could not be posted is said aloud
fixture ar9; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-close-dies" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "issue comment" ] && [[ "\$*" == *"second-shift run"* ]]; then exit 1; fi; exec "$T/bin/gh" "\$@"
EOF
chmod +x "$T/bin/gh-close-dies"; RUN_GH="$T/bin/gh-close-dies" run_case "$d"; expect approved "[B22] approve with a dead closing comment"
grep -q 'could not post the closing comment' <<<"$OUT" && ok "[B22] the failed closing comment is reported" || bad "[B22] silent"

# E21 E20: the unreadable arms, and a diverged worktree
fixture ar10; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$T/gitstatusdead"
cat > "$T/gitstatusdead/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" status --porcelain "*) n=\$(cat "\$FAKE_GH/status-reads" 2>/dev/null || echo 0); n=\$((n+1)); echo \$n > "\$FAKE_GH/status-reads"; [ "\$n" -ge "\${FAKE_STATUS_DIES_AT:-1}" ] && { echo "fatal: index locked" >&2; exit 128; } ;; esac; exec "$(command -v git)" "\$@"
EOF
chmod +x "$T/gitstatusdead/git"; OUT="$( cd "$d/main" && PATH="$T/gitstatusdead:$PATH" FAKE_STATUS_DIES_AT=2 bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect build-inflight-unreadable "[E21] an unreadable status after the build"; [ "$RC" -eq 1 ] && ok "[E21] exit 1" || bad "[E21] exit $RC"
fixture ar11; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
OUT="$( cd "$d/main" && PATH="$T/gitstatusdead:$PATH" FAKE_STATUS_DIES_AT=3 bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect closeout-inflight-unreadable "[E20] an unreadable status at close-out"; [ "$RC" -eq 1 ] && [ -d "$d/wt/42" ] && ok "[E20] exit 1, worktree kept" || bad "[E20] rc=$RC"
fixture ar12; printf 'build-pr\nreview-needs-work-diverge\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-worktree-diverged "[E18] a worktree that cannot fast-forward to origin is refused, never reset"
[ "$RC" -eq 2 ] && [ "$(cat "$FAKE_GH/calls")" = 2 ] && ok "[E18] exit 2, no second build" || bad "[E18] rc=$RC calls=$(cat "$FAKE_GH/calls")"

# A20 A21 C16: the config-path override, the GH alias, and .format as a check
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"}}' fixture ar13
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mv "$d/main/.claude/second-shift.config.json" "$d/elsewhere.json"
OUT="$( cd "$d/main" && SECOND_SHIFT_CONFIG="$d/elsewhere.json" bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "[A20] SECOND_SHIFT_CONFIG points at a config outside the default path (no config at the default: the prefix would be unresolvable)"
fixture ar14; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
OUT="$( cd "$d/main" && GH="$T/bin/gh" env -u RUN_GH bash "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
expect approved "[A21] GH names the tracker CLI when RUN_GH is unset"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"true","format":"false"}}}' fixture ar15 ""
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[C16] .format runs as a check"

# ---- rows, audit round 3 (guards only) ----
# C18: a setup lane runs in its own cwd
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lanes":[{"name":"setup","cwd":"src","commands":["test -f a.ts"]}],"lint":"true"}}}' fixture as2 ""
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "[C18] the setup lane's command ran in src/ (a.ts exists only there)"

# the setup lanes run before the first build, so the build starts on an installed tree; a red one is told to the build
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lanes":[{"name":"install","commands":["touch deps-installed"]}],"lint":"true"}}}' fixture as2b ""
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "a green setup lane before the build"
grep -qx deps-installed "$FAKE_GH/tree-seen-1.txt" && ok "the first build starts with the setup lane's output in its worktree" || bad "the first build started before the setup lanes ran: $(tr '\n' ' ' < "$FAKE_GH/tree-seen-1.txt")"
! grep -q '## Setup lanes red' "$FAKE_GH/prompt-1.txt" && ok "a green setup adds nothing to the build prompt" || bad "a green setup was reported red to the build"
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lanes":[{"name":"install","commands":["echo NO-REGISTRY; false"]}],"lint":"true"}}}' fixture as2c ""
printf 'build-pr\nbuild-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"; expect checks-red-spent "a red setup lane before the build still spawns the build, and the checks still gate"
grep -q '## Setup lanes red before this build' "$FAKE_GH/prompt-1.txt" && grep -q 'NO-REGISTRY' "$FAKE_GH/prompt-1.txt" && ok "the first build is told the setup lanes failed, with the log" || bad "the first build prompt does not report the red setup"
! grep -q '## Setup lanes red' "$FAKE_GH/prompt-2.txt" && ok "only the first build gets the pre-build setup report" || bad "a later build was handed the stale pre-build setup report"

# a lane past its bound is red, and the bound reaches what the lane started
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"lint":"sleep 20 & echo $! > '"$T"'/lane-child.pid; sleep 20"}}}' fixture as2t ""
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_LANE_TIMEOUT=2 RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "a check that outlives the lane bound is red"
grep -q 'TIMED OUT after 2s' "$(SD)/checks-1.1.log" && ok "the checks log names the timeout" || bad "the checks log does not name the timeout: $(tail -n 3 "$(SD)/checks-1.1.log" | tr '\n' ' ')"
! kill -0 "$(cat "$T/lane-child.pid" 2>/dev/null || echo 0)" 2>/dev/null && ok "a process the timed-out lane started is stopped with it" || bad "a timed-out lane's background child survived"

# C20: an extraLanes entry with no `when` always runs
FIXTURE_CONFIG='{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"extraLanes":[{"name":"always","commands":["false"]}]}}}' fixture as3 ""
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=1 run_case "$d"; expect checks-red-spent "[C20] a lane with no when globs runs on every diff"

# E15: an earlier block with no terminator is replaced and the loss is said in the body
fixture as4; printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"
cat > "$T/bin/gh-noterm" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "api repos/o/r/pulls/7" ]; then printf '{"body":"built-by: fake\\n\\n<!-- pipeline-cost-block -->\\nold block line\\nno terminator here\\n"}'; else exec "$T/bin/gh" "\$@"; fi
EOF
chmod +x "$T/bin/gh-noterm"; RUN_GH="$T/bin/gh-noterm" run_case "$d"; expect approved "[E15] run against a block with no terminator"
grep -q 'had no terminator; text below it was not preserved' "$FAKE_GH/pr-body.md" && ! grep -q 'old block line' "$FAKE_GH/pr-body.md" && ok "[E15] the body says what was not preserved" || bad "[E15] body: $(tr '\n' '|' < "$FAKE_GH/pr-body.md" | cut -c1-200)"

# the configured test command prints a result line per test file, as tools/run-selftests.sh does. Each suite of the fixture
# logs its run and its setting
SO_FILES="t/a-selftest.sh t/c-selftest.sh"
# shellcheck disable=SC2016
SO_BODY='echo "$0 strict=${STRICT:-none}" >> "$FAKE_GH/ran"'
so_config() { # so_config <test command, JSON-escaped>
  printf '{"tracker":{"type":"github","branchPrefix":"second-shift/"},"paths":{"plansDir":"docs/plans"},"commands":{"main":{"test":"%s"}}}' "$1"
}

# (cs6) a result line decides no other check: every check of the record runs, and its own exit code counts
FIXTURE_FILES="$SO_FILES" FIXTURE_BODY="$SO_BODY" \
  FIXTURE_CONFIG="$(so_config "printf 'file\\\\tpassed\\\\tt/a-selftest.sh\\\\nfile\\\\tfailed\\\\tt/c-selftest.sh\\\\n'")" \
  fixture cs6 $'- bash t/a-selftest.sh\n- env STRICT=1 bash t/a-selftest.sh\n- bash t/c-selftest.sh'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"
[ "$RC" -eq 0 ] && [ "$(cat "$FAKE_GH/ran" 2>/dev/null)" = $'t/a-selftest.sh strict=none\nt/a-selftest.sh strict=1\nt/c-selftest.sh strict=none' ] \
  && ok "(cs6) each check of the record runs, whatever result line its file has" || bad "(cs6) rc=$RC ran: $(tr '\n' '|' < "$FAKE_GH/ran") $(tail -n 3 <<<"$OUT")"

together_told() { # together_told <test line>: which files to run, all in one command, and the repo's own limit
  grep -q 'test file that you changed.*test file that covers the behavior you changed' <<<"$1" \
    && grep -q 'takes several files.*in one command.*separate commands run one after another' <<<"$1" \
    && grep -q "repo's own test script runs its files one at a time, run yours one at a time too, still in one command" <<<"$1" \
    && ! grep -q 'on its own' <<<"$1"
}

# (cs8) what an unattended build is told about a command of the repo and about its test files. The test command is red, so a second build starts
FIXTURE_CONFIG="$(so_config "printf 'file\\\\tpassed\\\\tt/a-selftest.sh\\\\nfile\\\\tfailed\\\\tt/b-selftest.sh\\\\n'; false")" fixture cs8
printf 'build-pr\nbuild-push-only\n' > "$FAKE_CLAUDE_PLAN"; RUN_CHECKS_RED_MAX=2 run_case "$d"
P="$FAKE_GH/prompt-1.txt"
grep '^When your work needs a command of the repo' "$P" | grep -qF "cd '$d/wt/42' || exit 1" \
  && ok "(cs8) the build is told to run a command of the repo from a script that enters the worktree" || bad "(cs8) prompt: $(grep -E 'command of the repo' "$P" | tr '\n' '|')"
grep -q '^A denied command is not a reason .*needs a command of the repo.*script in the scratch directory.*single test file' "$P" \
  && grep -q '^Run each test file that you changed.*When such a call is refused, write it to a script in the scratch directory' "$P" \
  && ok "(cs8) both rules on a refused command send a needed command and a refused test run to a scratch script" || bad "(cs8) prompt: $(grep -E '^(A denied command|Run each test file)' "$P" | tr '\n' '|')"
TL="$(grep '^Run each test file that you changed' "$P")"
together_told "$TL" && grep -q 'takes one file per call.*one script in the scratch directory.*at most four files at the same time.*one log per file.*error exit when a file fails' <<<"$TL" \
  && ok "(cs8) the build runs its test files in one command, or from one script of at most four at a time" || bad "(cs8) test line: $TL"
grep -qF 'Do not run the configured test command (commands.main.test,' "$P" \
  && ok "(cs8) the configured test command is left to the scheduler" || bad "(cs8) the prompt does not leave commands.main.test to the scheduler"
grep -q '^A red check cannot be rebutted.*Reproduce a red test file on its own.*with its script, bash /.*/check-<n>\.sh' "$FAKE_GH/prompt-2.txt" \
  && grep -qx $'file\tfailed\tt/b-selftest.sh' "$FAKE_GH/prompt-2.txt" && ! grep -q $'^file\tpassed' "$FAKE_GH/prompt-2.txt" \
  && ok "(cs8) after a red the build reproduces the one file, or runs the check's script, and its findings leave out the passed lines" || bad "(cs8) second prompt: $(grep -E 'cannot be rebutted|^file' "$FAKE_GH/prompt-2.txt" | tr '\n' '|')"

# (cs9) a handoff has no scratch directory, and no scheduler check runs between it and the PR
FIXTURE_CONFIG="$(so_config true)" fixture cs9
run_case "$d" --handoff; expect build-handoff "(cs9) a handoff with a configured test command"
P="$(find "$(SD)" -name 'build-*.prompt' | head -n 1)"
grep -q '^A denied command is not a reason ' "$P" && grep -q '^Run each test file that you changed' "$P" \
  && ! grep -qE 'scratch directory|needs a command of the repo|Do not run the configured test command' "$P" \
  && ok "(cs9) a handoff prompt names no scratch directory and keeps the configured test command" || bad "(cs9) prompt $P: $(grep -E 'scratch directory|needs a command of the repo|configured test command' "$P" | tr '\n' '|')"
TL="$(grep '^Run each test file that you changed' "$P")"
together_told "$TL" && ! grep -qE 'one file per call|call is refused' <<<"$TL" \
  && ok "(cs9) a handoff runs its test files in one command and is told of no script" || bad "(cs9) test line: $TL"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
