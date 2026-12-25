#!/usr/bin/env bash
# shellcheck disable=SC2154  # the sourced lib sets $d, $OUT, $RC (fixture, run_case)
# run-stop-selftest.sh — run.sh scenario slice: a signal to a run, or a session's time limit, leaves no process of the
# session alive.
# The fixture and run_case/expect live in run-selftest-lib.sh; the session that is stopped is this suite's own.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-stop-selftest] a stopped run leaves no process of its session"

# The session whose name carries $STOP_ROLE hangs; every other one is the lib's fake
cat > "$T/bin/stop-claude" <<'EOF'
#!/usr/bin/env bash
name=""; prev=""; for a in "$@"; do [ "$prev" = -n ] && name="$a"; prev="$a"; done
case "$name" in *-"$STOP_ROLE"-*) exec bash "$(dirname "$0")/stop-session" "$FAKE_GH" ;; esac
exec "$(dirname "$0")/claude" "$@"
EOF
# Every process below ends its command line with the fixture's path: survivors() matches on it.
# As a real session does, it runs a command in a process group of its own, ends that command itself after TERM, and is not
# hurried by a second TERM. With a file stubborn it ignores TERM instead, and has no process beside it
cat > "$T/bin/stop-session" <<'EOF'
if [ -e "$1/stubborn" ]; then trap '' TERM; echo "$$" > "$1/stubborn"; : > "$1/loop-ready"; : > "$1/cmd-ready"; exec perl -e 'sleep 600' -- "$1"; fi
trap 'trap "" TERM; date +%s > "$1/stop-begun"; sleep 1; kill -TERM -- "-$cmd" 2>/dev/null; : > "$1/session-ended"; exit 143' TERM
bash -c 'bash "$1" "$2"; :' _ "$(dirname "$0")/stop-loop" "$1" &
perl -MPOSIX -e 'POSIX::setsid(); open(my $f, ">", "$ARGV[0]/cmd-ready"); close($f); sleep 600' -- "$1" & cmd=$!
wait
EOF
# two levels below the session: a new process starts as soon as the present one ends
cat > "$T/bin/stop-loop" <<'EOF'
for _ in $(seq 1 60); do : > "$1/loop-ready"; perl -e 'sleep 10' -- "$1"; done
EOF
# A check that cleans up on TERM. The clock of the run starts to step only when its trap is set
cat > "$T/bin/stop-check" <<'EOF'
trap 'trap "" TERM; sleep 1; : > "$1/check-ended"; exit 143' TERM
perl -e 'sleep 600' -- "$1" & : > "$1/clock-steps"
wait
EOF
chmod +x "$T/bin/stop-claude"
# First on the PATH of a run that gets two signals. /bin/bash is 3.2 on macOS, the bash in which a second signal can reach the
# ps of the wait for a session; the detach wrapper takes bash from PATH too
mkdir -p "$T/stop-bin"; ln -s /bin/bash "$T/stop-bin/bash"
# The ps that run.sh asks if the session is alive: its first call sends the signal that second_signal wrote, once. With a
# file ps-answers, only the calls whose numbers it holds work, counted from that first call
cat > "$T/stop-bin/ps" <<EOF
#!/bin/bash
f="\$FAKE_GH/second-signal"
if mv "\$f" "\$f-sent" 2>/dev/null; then read -r sig pgid < "\$f-sent"; kill "-\$sig" -- "-\$pgid" || rm -f "\$f-sent"; fi
if [ -f "\$f-sent" ] && [ -f "\$FAKE_GH/ps-answers" ]; then
  echo call >> "\$FAKE_GH/ps-calls"
  grep -qx "\$(grep -c . "\$FAKE_GH/ps-calls")" "\$FAKE_GH/ps-answers" || exit 1
fi
exec "$(command -v ps)" "\$@"
EOF
chmod +x "$T/stop-bin/ps"
# The BASH_ENV of a run whose clock steps 30 seconds forward at each wait, from the moment a file clock-steps exists
cat > "$T/bin/clock-env" <<'EOF'
sleep() { command sleep "$@"; [ ! -e "$FAKE_GH/clock-steps" ] || SECONDS=$((SECONDS + 30)); }
EOF

second_signal() { printf '%s %s\n' "$1" "$2" > "$FAKE_GH/second-signal"; } # second_signal <signal> <pgid>: just before the first one
second_sent() { [ -f "$FAKE_GH/second-signal-sent" ] && ok "($1) a second signal reached the run's group during the stop" || bad "($1) no second signal was sent"; }
survivors() { pgrep -f -- "$FAKE_GH\$" 2>/dev/null; }
session_up() { [ -f "$FAKE_GH/loop-ready" ] && [ -f "$FAKE_GH/cmd-ready" ]; }
wait_up() { # wait_up <role>: during pass 1, until the plain session beside it has returned too — while the run still starts that
  # one, a function's output goes to a file, and so would the trap's log lines
  local i; for ((i = 0; i < 240; i++)); do
    session_up && { [ "$1" != pass1 ] || [ -f "$FAKE_GH/plain-returned-1" ]; } && return 0; sleep 0.5
  done; return 1
}
waited() { [ -f "$FAKE_GH/session-ended" ] && ok "($1) the run waited for its session to end" || bad "($1) the run exited before its session ended"; }
kill_lines() { grep ' \[run\] stop: .*KILL' <<<"$1"; }
no_kill() { ! kill_lines "$2" >/dev/null && ok "($1) the log names no KILL" || bad "($1) the log names a KILL: $(kill_lines "$2")"; } # no_kill <case> <log text>
none_left() { # none_left <case> <what> <log text>
  [ "$CASE_ON" -eq 1 ] || return 0
  local begun took=unknown kl
  begun="$(cat "$FAKE_GH/stop-begun" 2>/dev/null)" && took="$(($(date +%s) - begun)) s"
  sleep 1
  if [ -n "$(survivors)" ]; then
    kl="$(kill_lines "$3")"
    bad "($1) $2: processes of the session survived: $(pgrep -fl -- "$FAKE_GH\$" | cut -c1-120 | tr '\n' '|') the stop took $took; ${kl:-no KILL line}"; pkill -KILL -f -- "$FAKE_GH\$"
  else ok "($1) $2: no process of the session survived"; fi
}
left_in_place() { # left_in_place <case> <log> <last line of the run>: the claim, the scratch archive and the log after a signal
  local scr toc last; scr="$(sed -n 's/^.* \[run\] scratch: \(.*\) (both sessions.*$/\1/p' "$2")"; toc="$(tar -tf "$(SD)/scratch.tar" 2>&1)"
  last="$(grep -v 'detached run exited rc=' "$2" | tail -n 1)"
  grep -qx in-progress "$FAKE_GH/labels" && ok "($1) the claim label is kept" || bad "($1) the claim label is gone"
  [ -n "$scr" ] && [ ! -e "$scr" ] && grep -qx './second-shift.config.json' <<<"$toc" && ok "($1) the scratch folder is archived and removed" \
    || bad "($1) scratch '${scr:-none}', archive: $(tr '\n' ' ' <<<"$toc")"
  [[ "$last" == *" [run] $3; claim left in place" ]] && ok "($1) the run's last line says that the claim is left in place" || bad "($1) the log's end: $(tail -n 6 "$2" | tr '\n' '|')"
}
killed_once() { # killed_once <case> <log text>: one KILL line, with the stubborn session's group, the 10 s counted and the seconds by the clock
  local kl g counted clock; kl="$(kill_lines "$2")"
  read -r g counted clock <<<"$(sed 's/^[^ ]* //; s/[^0-9]\{1,\}/ /g' <<<"$kl")"
  [ "$(grep -c . <<<"$kl")" -eq 1 ] && [ "$g" = "$(cat "$FAKE_GH/stubborn")" ] && [ "$counted" = 10 ] && [ "$clock" -ge 9 ] && [ "$clock" -lt 40 ] \
    && ok "($1) KILL came after 10 s, and one line names the group and both times" || bad "($1) session $(cat "$FAKE_GH/stubborn"), KILL lines: '$kl'"
}
signal_case() { # signal_case <case> <role> <signal> <rc> <word>: the signal goes to a foreground run while that session runs,
  # and again to the run's group during the stop
  [ "$CASE_ON" -eq 1 ] || return 0
  local rp rc i
  # a background job starts with INT ignored, and an ignored signal cannot be trapped. The run leads a process group of its
  # own, so the second signal does not reach this suite
  ( cd "$d/main" && PATH="$T/stop-bin:$PATH" STOP_ROLE="$2" RUN_CLAUDE="$T/bin/stop-claude" exec perl -e 'setpgrp(0, 0); $SIG{INT} = "DEFAULT"; exec @ARGV or die' -- bash "$RUN" 42 > "$d/run.log" 2>&1 ) & rp=$!
  wait_up "$2" || bad "($1) the $2 session never started: $(tail -n 3 "$d/run.log" | tr '\n' '|')"
  date +%s > "$FAKE_GH/stop-begun"; second_signal "$3" "$rp"; kill "-$3" "$rp"
  for ((i = 0; i < 400; i++)); do kill -0 "$rp" 2>/dev/null || break; sleep 0.1; done
  kill -KILL "$rp" 2>/dev/null && bad "($1) the run did not end within 40 s of $3"
  wait "$rp" 2>/dev/null; rc=$?
  second_sent "$1"
  if [ -e "$FAKE_GH/stubborn" ]; then killed_once "$1" "$(cat "$d/run.log")"; else waited "$1"; no_kill "$1" "$(cat "$d/run.log")"; fi
  [ "$rc" -eq "$4" ] && ok "($1) $3 during the $2 session exits $4" || bad "($1) $3 exit $rc, expected $4"
  none_left "$1" "$3 during the $2 session" "$(cat "$d/run.log")"
  left_in_place "$1" "$d/run.log" "$5"
}

fixture st1; signal_case st1 build INT 130 interrupted

fixture st2; STOP_ROLE=build RUN_CLAUDE="$T/bin/stop-claude" RUN_BUILD_TIMEOUT=5 run_case "$d"
expect build-blocked "(st2) a build past its limit"
session_up && ok "(st2) the session was running at its limit" || bad "(st2) the session never started its processes"
none_left st2 "a build past its limit" "$OUT"

fixture st3; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; signal_case st3 review TERM 143 terminated

fixture st4; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; signal_case st4 pass1 TERM 143 terminated

fixture st5; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"
if [ "$CASE_ON" -eq 1 ]; then
  PATH="$T/stop-bin:$PATH" STOP_ROLE=pass1 RUN_CLAUDE="$T/bin/stop-claude" run_case "$d" --detach
  pid="$(sed -n 's/.*detached: pid \([0-9]*\) .*/\1/p' <<<"$OUT")"; log="$(sed -n 's/.*detached: pid [0-9]* · log \([^ ]*\) .*/\1/p' <<<"$OUT")"
  if [ -z "$pid" ] || [ -z "$log" ]; then bad "(st5) no pid or log: $OUT"
  else
    wait_up pass1 || bad "(st5) the pass 1 session never started: $(tail -n 3 "$log" | tr '\n' '|')"
    # the second signal hits the ps that asks if the session is alive: a killed ps must not read as a session that is gone
    second_signal HUP "$pid"; kill -HUP -- "-$pid"
    for _ in $(seq 1 400); do grep -q 'detached run exited rc=' "$log" && break; sleep 0.1; done
    second_sent st5; waited st5
    grep -q ' \[run\] detached run exited rc=129$' <<<"$(tail -n 1 "$log")" && ok "(st5) HUP to the group of a detached run exits 129" || bad "(st5) last lines: $(tail -n 3 "$log" | tr '\n' '|')"
    none_left st5 "HUP to the group of a detached run during pass 1" "$(cat "$log")"
    left_in_place st5 "$log" "hung up"
  fi
fi

fixture st6; printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; STOP_ROLE=pass1 RUN_CLAUDE="$T/bin/stop-claude" RUN_REVIEW_TIMEOUT=5 run_case "$d"
expect review-unbound "(st6) pass 1 past its limit, twice"
grep -q 'pass 1 ran past 5s' <<<"$OUT" && session_up && ok "(st6) pass 1 was running at its limit" || { [ "$CASE_ON" -eq 0 ] || bad "(st6) $(tail -n 3 <<<"$OUT" | tr '\n' '|')"; }
none_left st6 "pass 1 past its limit" "$OUT"

# a clock that steps at each wait
fixture st7; : > "$FAKE_GH/clock-steps"; BASH_ENV="$T/bin/clock-env" signal_case st7 build INT 130 interrupted

# a ps that fails between two calls that work, and from then on
fixture st8; printf '1\n3\n' > "$FAKE_GH/ps-answers"; signal_case st8 build INT 130 interrupted

# a ps that never works, and a session that ignores TERM
fixture st9; : > "$FAKE_GH/ps-answers"; : > "$FAKE_GH/stubborn"; signal_case st9 build INT 130 interrupted

# a check past its limit, with a clock that steps at each wait
FIXTURE_CONFIG="$(jq -nc --arg c "bash $T/bin/stop-check $T/st10/gh" '{tracker: {type: "github", branchPrefix: "second-shift/"}, paths: {plansDir: "docs/plans"}, commands: {main: {lint: $c}}}')" fixture st10 ""
printf 'build-pr\n' > "$FAKE_CLAUDE_PLAN"; PATH="$T/stop-bin:$PATH" BASH_ENV="$T/bin/clock-env" RUN_LANE_TIMEOUT=20 RUN_CHECKS_RED_MAX=1 run_case "$d"
expect checks-red-spent "(st10) a check past its limit"
[ -f "$FAKE_GH/check-ended" ] && ok "(st10) the check finished its cleanup" || bad "(st10) the check was killed before it finished its cleanup"
no_kill st10 "$OUT"
none_left st10 "a check past its limit" "$OUT"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
