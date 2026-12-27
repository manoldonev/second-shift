#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-servers-selftest.sh — run.sh scenario slice: the servers a render needs (design.liveRender.servers), started once
# per run in their own process groups, checked before the smoke and the review, and stopped at every exit.
# Each server is a stub `python3 -m http.server`; the fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

# The next launch of a case stops the server that a killed run left; a suite that ends before it leaves that server up.
# lsof prints the resolved path of a working directory
TP="$(cd "$T" && pwd -P)"
# shellcheck disable=SC2329  # invoked from the trap
left_pids() { # the user's processes that work in this suite's temporary directory
  lsof -nP -w -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null \
    | awk -v t="$TP" -v me="$$" '/^p/ { p = substr($0, 2) } /^n/ { n = substr($0, 2); if (p != me && (n == t || index(n, t "/") == 1)) print p }'
}
# shellcheck disable=SC2329  # invoked from the trap
stop_left() { # a killed process can have started another one after the listing, so it lists again
  local _ pids
  for _ in 1 2 3 4 5; do
    pids="$(left_pids)"; [ -n "$pids" ] || return 0
    # shellcheck disable=SC2086  # one word per pid
    kill -KILL $pids 2>/dev/null; sleep 0.2
  done
}
trap 'stop_left; rm -rf "$T"' EXIT

echo "[run-servers-selftest] the servers a render needs: start, ownership, stop"

FRAMES=$'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
STUB='exec python3 -m http.server {port} --bind 127.0.0.1'
srv() { # srv <name> <start> <port> [<envFile> <envTemplate>] -> one servers entry
  jq -nc --arg n "$1" --arg s "$2" --argjson p "$3" --arg e "${4:-}" --arg t "${5:-}" \
    '{name: $n, start: $s, port: $p, readyUrl: "http://127.0.0.1:{port}/"} + (if $e != "" then {envFile: $e} else {} end) + (if $t != "" then {envTemplate: $t} else {} end)'
}
srv_config() { # srv_config <one servers entry> [<smokeCommand>] -> a config whose liveRender starts it
  jq -nc --arg r "cp $T/px.png {out}" --argjson s "$1" --arg m "${2:-true}" \
    '{tracker: {type: "github", branchPrefix: "second-shift/"}, paths: {plansDir: "docs/plans"}, design: {provider: "figma", liveRender: {command: $r, smokeCommand: $m, servers: [$s]}}}'
}
up() { curl -s -o /dev/null "http://127.0.0.1:$1/" 2>/dev/null; }
wait_up() { local i; for i in $(seq 1 50); do up "$1" && return 0; sleep 0.2; done; return 1; }
listen() { # a listener of this suite's own, pid in $LP; after its case's fixture, which decides if the case is selected
  LP=""; [ "$CASE_ON" -eq 1 ] || return 0
  ( cd "$T" && exec python3 -m http.server "$1" --bind 127.0.0.1 >/dev/null 2>&1 ) & LP=$!; wait_up "$1"
}
group_live() { ps -A -o pgid= -o stat= 2>/dev/null | awk -v g="$1" '$1 == g && $2 !~ /^Z/ { f = 1 } END { exit !f }'; }
wait_gone() { local i; for i in $(seq 1 75); do group_live "$1" || return 0; sleep 0.2; done; return 1; }
REC() { printf '%s' "$d/main/.claude/pipeline-state/run-42/servers"; }
wait_record() { # wait_record <log>: the pgid run.sh recorded for its server by its first round; empty when round 1 has no record, or no round 1 within 180 s
  # a loaded CI runner takes well over 30 s from launch to round 1; the servers start before it, so a record missing then
  # never comes; on a miss the log's tail says where the run was
  local i; RP=""
  for i in $(seq 1 360); do
    if grep -q 'round 1 of' "$1" 2>/dev/null; then
      [ -s "$(REC)" ] && { RP="$(cut -f1 "$(REC)" | head -n 1)"; return 0; }
      break
    fi
    sleep 0.5
  done
  tail -n 5 "$1" 2>/dev/null | sed 's/^/       /'
  return 1
}

# (sv1) the server starts with {port} and {envFile} substituted, on its fixed port; the missing envFile is copied from its
#       envTemplate before the claim; both prompts name its URLs; the exit stops its group alone
p="$(base_port)"
ent="$(srv api "cat {envFile} > $T/sv1/env-seen; $STUB" "$p" "../env dir/.env" "../env dir/.env.example")"
FIXTURE_CONFIG="$(srv_config "$ent")" fixture sv1 "- true" "$FRAMES"
listen "$((p + 1))"; fl="$LP"
mkdir -p "$d/env dir"; echo "API_KEY=from-the-template" > "$d/env dir/.env.example"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sv1) a run whose record has frames starts its server and approves"
[ "$(cat "$d/env dir/.env" 2>/dev/null)" = "API_KEY=from-the-template" ] && grep -q "copied its envTemplate" <<<"$OUT" \
  && ok "(sv1) the missing envFile is copied from its envTemplate, and the copy is logged" || bad "(sv1) envFile: '$(cat "$d/env dir/.env" 2>/dev/null)'"
[ "$(cat "$T/sv1/env-seen" 2>/dev/null)" = "API_KEY=from-the-template" ] && ok "(sv1) {envFile} reaches the start command as the main checkout's path, quoted" || bad "(sv1) the start command read '$(cat "$T/sv1/env-seen" 2>/dev/null)'"
line="- api: base URL http://localhost:$p; ready URL http://127.0.0.1:$p/"
grep -qxF -- "$line" "$FAKE_GH/prompt-1.txt" && ok "(sv1) the build prompt names the server's base URL and ready URL, on its port" || bad "(sv1) build prompt: $(grep -i 'localhost' "$FAKE_GH/prompt-1.txt" | head -n 2 | tr '\n' '|')"
grep -qxF -- "$line" "$FAKE_GH/prompt-2.txt" && ok "(sv1) the review prompt names them too" || bad "(sv1) review prompt: $(grep -i 'localhost' "$FAKE_GH/prompt-2.txt" | head -n 2 | tr '\n' '|')"
[ -f "$(SD)/server-api.log" ] && ok "(sv1) the server's log is in the run's state" || bad "(sv1) no server-api.log in $(SD)"
! up "$p" && [ ! -e "$(REC)" ] && ok "(sv1) the run's exit stops its server and drops the record" || bad "(sv1) port $p still answers, or $(REC) is left"
up "$((p + 1))" && kill -0 "$fl" 2>/dev/null && ok "(sv1) a listener outside the server's group stays up" || bad "(sv1) the foreign listener on $((p + 1)) is gone"
kill "$fl" 2>/dev/null; wait "$fl" 2>/dev/null

# (sv2) with neither the envFile nor an envTemplate the run refuses before the claim
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p" "../env/.env")")" fixture sv2 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(sv2) a missing envFile with no envTemplate is refused"
grep -qx ready-for-dev "$FAKE_GH/labels" && ! grep -qx in-progress "$FAKE_GH/labels" && [ ! -f "$FAKE_GH/calls" ] && grep -q 'no envTemplate' <<<"$OUT" \
  && ok "(sv2) refused before the claim, with nothing spawned" || bad "(sv2) labels: $(tr '\n' ' ' < "$FAKE_GH/labels"), calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"

# (sv3) a ticket that renders nothing starts no server and is never refused over its env file
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p" "../env/.env")")" fixture sv3 "- true" $'\n## Design\n\nDesign: none — a wording change, nothing renders\n'
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sv3) Design: none needs no server and no env file"
[ ! -f "$(SD)/server-api.log" ] && ! grep -q 'base URL' "$FAKE_GH/prompt-1.txt" && ok "(sv3) no server started, no URL in the prompt" || bad "(sv3) a server ran for a ticket with no frames"

# (sv4) a listener outside the started group takes the server's port after the start: the run ends env-not-ready before the
#       smoke, and that listener is left running
p="$(base_port)"
# shellcheck disable=SC2016  # the wrapper's own variables expand when it runs, not here
printf '#!/usr/bin/env bash\ncase "$*" in *-pass1-*|*-plain-*) exec %q "$@" ;; esac\nif [ ! -f "$FAKE_GH/swapped" ]; then\n  touch "$FAKE_GH/swapped"\n  for x in $(lsof -nP -iTCP:%s -sTCP:LISTEN -t 2>/dev/null); do kill "$x"; done\n  for i in $(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:%s/ || break; sleep 0.2; done\n  ( cd "$FAKE_GH" && exec python3 -m http.server %s --bind 127.0.0.1 >/dev/null 2>&1 ) & echo $! > "$FAKE_GH/foreign.pid"\n  for i in $(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:%s/ && break; sleep 0.2; done\nfi\nexec %q "$@"\n' \
  "$T/bin/claude" "$p" "$p" "$p" "$p" "$T/bin/claude" > "$T/bin/claude-swap"; chmod +x "$T/bin/claude-swap"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture sv4 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-swap" run_case "$d"
expect env-not-ready "(sv4) a foreign listener on the server's port stops the run"
fp="$(cat "$FAKE_GH/foreign.pid" 2>/dev/null)"
grep -q 'outside the process group' <<<"$OUT" && [ ! -e "$(SD)/smoke-1.1.log" ] && ok "(sv4) the refusal names the foreign listener, before any smoke" || bad "(sv4) $(grep 'terminal:' <<<"$OUT" | tail -n 1)"
[ -n "$fp" ] && kill -0 "$fp" 2>/dev/null && up "$p" && ok "(sv4) the foreign listener is neither reused nor killed" || bad "(sv4) the foreign listener (pid ${fp:-none}) is gone"
[ -z "$fp" ] || { kill "$fp" 2>/dev/null; wait "$fp" 2>/dev/null; }

# (sv5) a listener already on the server's port: the run refuses before it starts the server, tries no other port, and
#       leaves the listener running
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "touch $T/sv5/started; $STUB" "$p")")" fixture sv5 "- true" "$FRAMES"
listen "$p"; fl="$LP"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(sv5) a port another process holds"
grep -q "port $p is held by pid $fl, which this run did not start; no other port is tried" <<<"$OUT" && [ ! -e "$T/sv5/started" ] && ! grep -q 'server api: starting' <<<"$OUT" \
  && ok "(sv5) the refusal names the holder, and the start command never runs" || bad "(sv5) $(grep 'terminal:\|server api' <<<"$OUT" | tail -n 2 | tr '\n' '|')"
[ ! -f "$FAKE_GH/calls" ] && kill -0 "$fl" 2>/dev/null && up "$p" && ok "(sv5) refused before any build, the listener on the port left running" || bad "(sv5) calls: $(cat "$FAKE_GH/calls" 2>/dev/null)"
kill "$fl" 2>/dev/null; wait "$fl" 2>/dev/null

# (sv6) a TERM to the run stops the server's group, also when each group list of ps fails from then on; a listener outside
#       it stays up
mkdir -p "$T/failps"
# shellcheck disable=SC2016  # the stub's own variables expand when it runs, not here
printf '#!/bin/sh\ncase " $* " in *" -A "*) [ ! -e "$FAKE_GH/ps-fails" ] || exit 1 ;; esac\nexec %s "$@"\n' "$(command -v ps)" > "$T/failps/ps"; chmod +x "$T/failps/ps"
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture sv6 "- true" "$FRAMES"
listen "$((p + 1))"; fl="$LP"
printf 'build-sleep\n' > "$FAKE_CLAUDE_PLAN"
if [ "$CASE_ON" -eq 1 ]; then
  ( cd "$d/main" && PATH="$T/failps:$PATH" exec bash "$RUN" 42 > "$d/sv6.log" 2>&1 ) & rp=$!
  if wait_record "$d/sv6.log"; then
    : > "$FAKE_GH/ps-fails"; kill -TERM "$rp"; wait "$rp"; xrc=$?
    [ "$xrc" -eq 143 ] && wait_gone "$RP" && [ ! -e "$(REC)" ] && ok "(sv6) TERM stops the server's process group and drops the record" \
      || { bad "(sv6) rc=$xrc, group $RP $(group_live "$RP" && echo alive)"; [ -z "$RP" ] || kill -KILL -- "-$RP" 2>/dev/null; }
  else bad "(sv6) the run recorded no server group by its first round";kill -TERM "$rp" 2>/dev/null; wait "$rp" 2>/dev/null; fi
  session_sleep_reap
fi
kill -0 "$fl" 2>/dev/null && up "$((p + 1))" && ok "(sv6) the listener outside the group stays up" || bad "(sv6) the foreign listener on $((p + 1)) is gone"
kill "$fl" 2>/dev/null; wait "$fl" 2>/dev/null

# (sv7, sv8) a killed run leaves its server running; the next launch stops that group after its claim when the leader's
#            start time and command match the record, and leaves it running when they do not
for c in sv7 sv8; do
  p="$(base_port)"
  FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture "$c" "- true" "$FRAMES"
  [ "$CASE_ON" -eq 1 ] || continue
  printf 'build-sleep\nbuild-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$d/tmp"
  ( cd "$d/main" && TMPDIR="$d/tmp" exec bash "$RUN" 42 > "$d/$c-1.log" 2>&1 ) & rp=$!
  if ! wait_record "$d/$c-1.log"; then bad "($c) the first launch recorded no server group by its first round"; kill -TERM "$rp" 2>/dev/null; wait "$rp" 2>/dev/null; session_sleep_reap; continue; fi
  for i in $(seq 1 60); do session_sleep_alive && break; sleep 0.5; done   # the build session holds call 1 of the plan
  kill -KILL "$rp"; wait "$rp" 2>/dev/null; session_sleep_reap; old="$RP"
  group_live "$old" && ok "($c) a killed run leaves its server's group running" || bad "($c) the group $old died with the run"
  if [ "$c" = sv8 ]; then awk -F'\t' -v OFS='\t' '{ $2 = "Thu Jan  1 00:00:00 1970"; print }' "$(REC)" > "$d/rec.tmp" && mv "$d/rec.tmp" "$(REC)"; fi
  run_case "$d" --resume
  if [ "$c" = sv7 ]; then
    expect approved "(sv7) the next launch runs to its approve"
    ! group_live "$old" && grep -q "stopped process group $old, which an earlier launch" <<<"$OUT" && ok "(sv7) the recorded group whose leader matches is stopped after the claim" || bad "(sv7) the group $old $(group_live "$old" && echo is still alive)"
  else
    expect env-not-ready "(sv8) the next launch refuses the port the unmatched group still holds"
    group_live "$old" && grep -q 'record dropped, nothing signalled' <<<"$OUT" && grep -q "port $p is held by pid" <<<"$OUT" && ok "(sv8) a recorded group whose leader does not match is left running" || bad "(sv8) the mismatched group $old was signalled, or the port was not refused"
    kill -TERM -- "-$old" 2>/dev/null
  fi
done

# (sv9) a --handoff run starts no server: it skips the env file and ends build-handoff
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p" "../env/.env")")" fixture sv9 "- true" "$FRAMES"
run_case "$d" --handoff; expect build-handoff "(sv9) a handoff with servers configured hands the build over"
[ ! -e "$(REC)" ] && [ ! -f "$(SD)/server-api.log" ] && ! up "$p" && ok "(sv9) no server started and nothing recorded" || bad "(sv9) a handoff started a server"

# (sv10) a run killed while its server is still coming up, in the middle of re-reading the leader for its record, leaves
#        the record whole; the next launch stops that group after its claim
p="$(base_port)"; mkdir -p "$T/holdps"
printf '#!/bin/sh\ncase " $* " in *" command= "*) [ ! -e %s/hold ] || { touch %s/held; while [ -e %s/hold ]; do sleep 0.1; done; } ;; esac\nexec %s "$@"\n' \
  "$T/holdps" "$T/holdps" "$T/holdps" "$(command -v ps)" > "$T/holdps/ps"; chmod +x "$T/holdps/ps"
FIXTURE_CONFIG="$(srv_config "$(srv api "[ -e $T/sv10/fast ] || { touch $T/sv10/fast; exec sleep 300; }; $STUB" "$p")")" fixture sv10 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; mkdir -p "$d/tmp"
if [ "$CASE_ON" -eq 1 ]; then
  ( cd "$d/main" && export PATH="$T/holdps:$PATH" TMPDIR="$d/tmp" && exec bash "$RUN" 42 > "$d/sv10-1.log" 2>&1 ) & rp=$!
  RP=""; for i in $(seq 1 60); do awk -F'\t' '$3 == "sleep 300" { f = 1 } END { exit !f }' "$(REC)" 2>/dev/null && { RP="$(cut -f1 "$(REC)" | head -n 1)"; break; }; sleep 0.5; done
  touch "$T/holdps/hold"; for i in $(seq 1 150); do [ -e "$T/holdps/held" ] && break; sleep 0.2; done
  kill -KILL "$rp" 2>/dev/null; wait "$rp" 2>/dev/null; rm -f "$T/holdps/hold"
  [ -e "$T/holdps/held" ] && [ -n "$RP" ] && [ "$(cut -f1 "$(REC)" 2>/dev/null | head -n 1)" = "$RP" ] \
    && ok "(sv10) a kill while the leader is being read leaves the record whole" || bad "(sv10) held: $([ -e "$T/holdps/held" ] && echo yes || echo no), record after the kill: '$(cat "$(REC)" 2>/dev/null)'"
  if [ -n "$RP" ] && group_live "$RP"; then
    ok "(sv10) a server still coming up is recorded, and a killed run leaves its group running"
    run_case "$d" --resume; expect approved "(sv10) the next launch runs to its approve"
    ! group_live "$RP" && grep -q "stopped process group $RP, which an earlier launch" <<<"$OUT" && ok "(sv10) the group recorded during its ready poll is stopped after the claim" || bad "(sv10) the group $RP $(group_live "$RP" && echo is still alive)"
  else bad "(sv10) no live group recorded during the ready poll within 30 s (record: $(cat "$(REC)" 2>/dev/null))"; [ -z "$RP" ] || kill -TERM -- "-$RP" 2>/dev/null; fi
fi

# (sv11) the started server loses its port after a green smoke: the run ends env-not-ready before any review session
p="$(base_port)"
gone="for x in \$(lsof -nP -iTCP:$p -sTCP:LISTEN -t); do kill \$x; done; for i in \$(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:$p/ || exit 0; sleep 0.2; done; exit 1"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")" "$gone")" fixture sv11 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(sv11) a server gone after the smoke stops the run"
grep -q "smoke: RS-1 rendered" <<<"$OUT" && grep -q "nothing listens on port $p" <<<"$OUT" && [ ! -e "$FAKE_GH/prompt-2.txt" ] \
  && ok "(sv11) the check before the review refuses after a green smoke, with no review session spawned" || bad "(sv11) $(grep 'terminal:\|smoke:' <<<"$OUT" | tail -n 2 | tr '\n' '|')"
g="$(sed -n "s/.*server api: ready on port $p, process group \([0-9]*\).*/\1/p" <<<"$OUT" | head -n 1)"
[ -n "$g" ] && grep -q "process group $g is gone or no longer the one this run started — nothing signalled" <<<"$OUT" && ! grep -q "stopped process group $g" <<<"$OUT" \
  && ok "(sv11) a started group that is gone is not signalled at the exit, so an id the OS reused is never hit" || bad "(sv11) group ${g:-none}: $(grep 'process group' <<<"$OUT" | tail -n 2 | tr '\n' '|')"

# (sv17) the server's leader dies while a member of its group keeps running: the exit still stops that member
p="$(base_port)"
gone="for x in \$(lsof -nP -iTCP:$p -sTCP:LISTEN -t); do kill \$x; done; for i in \$(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:$p/ || exit 0; sleep 0.2; done; exit 1"
FIXTURE_CONFIG="$(srv_config "$(srv api "sleep 300 & echo \$! > $T/sv17/member; $STUB" "$p")" "$gone")" fixture sv17 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(sv17) a server whose leader is gone stops the run"
mp="$(cat "$T/sv17/member" 2>/dev/null)"
[ -n "$mp" ] && for i in $(seq 1 50); do kill -0 "$mp" 2>/dev/null || break; sleep 0.2; done
[ -n "$mp" ] && ! kill -0 "$mp" 2>/dev/null && grep -q "server: stopped process group" <<<"$OUT" \
  && ok "(sv17) the group's surviving member is stopped, its id still the started group's" || bad "(sv17) member ${mp:-none} $([ -n "$mp" ] && kill -0 "$mp" 2>/dev/null && echo is still alive)"
[ -z "$mp" ] || kill -KILL "$mp" 2>/dev/null

# (sv18) a port written 3000.0, which config-lint accepts, is read as the integer port
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p.0")")" fixture sv18 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "(sv18) a port with a zero fraction starts its server"
grep -q "server api: ready on port $p, process group" <<<"$OUT" && grep -qxF -- "- api: base URL http://localhost:$p; ready URL http://127.0.0.1:$p/" "$FAKE_GH/prompt-1.txt" \
  && ok "(sv18) the server starts on the integer port, and the prompt names it" || bad "(sv18) $(grep 'server api\|terminal:' <<<"$OUT" | tail -n 2 | tr '\n' '|')"

# (sv12) a start command that exits before it is ready ends the run env-not-ready
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "exit 3" "$p")")" fixture sv12 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-not-ready "(sv12) a start command that exits early"
grep -q "server api: its start command exited before" <<<"$OUT" && [ ! -e "$(REC)" ] && [ ! -e "$FAKE_GH/prompt-1.txt" ] \
  && ok "(sv12) the refusal names the server and its log, before any build" || bad "(sv12) $(grep 'terminal:' <<<"$OUT" | tail -n 1)"

# (sv13) a server not ready within RUN_LANE_TIMEOUT ends the run env-not-ready, and its group is stopped
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "echo \$\$ > $T/sv13/leader; exec sleep 300" "$p")")" fixture sv13 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_LANE_TIMEOUT=2 run_case "$d"; expect env-not-ready "(sv13) a server never ready"
lp="$(cat "$T/sv13/leader" 2>/dev/null)"
grep -q "was not ready within 2s (RUN_LANE_TIMEOUT;" <<<"$OUT" && [ -n "$lp" ] && wait_gone "$lp" && [ ! -e "$(REC)" ] \
  && ok "(sv13) the refusal names the bound, and the started group is stopped" || bad "(sv13) leader ${lp:-none} $([ -n "$lp" ] && group_live "$lp" && echo is still alive); $(grep 'terminal:' <<<"$OUT" | tail -n 1)"
[ -z "$lp" ] || kill -KILL -- "-$lp" 2>/dev/null

# (sv14) servers that will start with no lsof on PATH are refused before the claim
mkdir -p "$T/nolsof"; for b in /bin/* /usr/bin/*; do case "$(basename "$b")" in lsof) ;; *) ln -sf "$b" "$T/nolsof/$(basename "$b")" ;; esac; done
for tool in git jq curl python3 perl; do tp="$(command -v "$tool")"; [ -n "$tp" ] && ln -sf "$tp" "$T/nolsof/$tool"; done
ln -sf "$BASH" "$T/nolsof/bash"
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture sv14 "- true" "$FRAMES"
if [ "$CASE_ON" -eq 1 ]; then
  OUT="$( cd "$d/main" && PATH="$T/nolsof:$T/bin" "$BASH" "$RUN" 42 2>&1 )"; RC=$?; TERM_SLUG="$(printf '%s\n' "$OUT" | sed -n 's/^terminal: //p' | tail -n 1)"
  if PATH="$T/nolsof:$T/bin" command -v lsof >/dev/null 2>&1; then ok "(sv14) (skipped: lsof still resolvable on the stripped PATH)"
  else
    expect env-lsof "(sv14) servers with no lsof"
    grep -qx ready-for-dev "$FAKE_GH/labels" && ! grep -qx in-progress "$FAKE_GH/labels" && ok "(sv14) refused before the claim" || bad "(sv14) labels: $(tr '\n' ' ' < "$FAKE_GH/labels")"
  fi
fi

# (sv15) a check moves the worktree off the head: the run ends env-worktree-diverged before the smoke uses the server
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture sv15 "- git checkout -q --detach HEAD~1" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-worktree-diverged "(sv15) a worktree off the head before the smoke"
grep -q "is not at the head" <<<"$OUT" && [ ! -e "$(SD)/smoke-1.1.log" ] && ! up "$p" \
  && ok "(sv15) refused before any smoke, and the server is stopped" || bad "(sv15) $(grep 'terminal:\|smoke:' <<<"$OUT" | tail -n 2 | tr '\n' '|')"

# (sv16) the smoke moves the worktree off the head: the run ends env-worktree-diverged before any review session
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")" "[ -e $T/sv16/moved ] || { touch $T/sv16/moved; git checkout -q --detach HEAD~1; }")" fixture sv16 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect env-worktree-diverged "(sv16) a worktree off the head before the review"
grep -q "smoke: RS-1 rendered" <<<"$OUT" && grep -q "is not at the head" <<<"$OUT" && [ ! -e "$FAKE_GH/prompt-2.txt" ] \
  && ok "(sv16) the check before the review refuses after a green smoke, with no review session spawned" || bad "(sv16) $(grep 'terminal:\|smoke:' <<<"$OUT" | tail -n 2 | tr '\n' '|')"

# (sv19) the started server loses its port while pass 1 runs: the check right before the review session ends the run
#        env-not-ready, and no review session spawns
p="$(base_port)"
# shellcheck disable=SC2016  # the wrapper's own variables expand when it runs, not here
printf '#!/usr/bin/env bash\ncase "$*" in *-pass1-*)\n  for x in $(lsof -nP -iTCP:%s -sTCP:LISTEN -t 2>/dev/null); do kill "$x"; done\n  for i in $(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:%s/ || break; sleep 0.2; done ;;\nesac\nexec %q "$@"\n' \
  "$p" "$p" "$T/bin/claude" > "$T/bin/claude-drop"; chmod +x "$T/bin/claude-drop"
FIXTURE_CONFIG="$(srv_config "$(srv api "$STUB" "$p")")" fixture sv19 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-drop" run_case "$d"
expect env-not-ready "(sv19) a server gone during pass 1 stops the run"
grep -q "nothing listens on port $p" <<<"$OUT" && [ ! -e "$FAKE_GH/prompt-2.txt" ] \
  && ok "(sv19) the check runs after pass 1, right before the review session, which never spawns" || bad "(sv19) $(grep 'terminal:\|server' <<<"$OUT" | tail -n 2 | tr '\n' '|')"

# (sv20) frames, the figma family and started servers arm the review's headless browser: each review spawn gets a fresh
#        --mcp-config file with the pinned server, the browser and skill grants, and the skill sentence with its facts;
#        the build, pass 1 and the plain review get none of it
# shellcheck disable=SC2016  # the wrapper's own variables expand when it runs, not here
printf '#!/usr/bin/env bash\nprev=""; for a in "$@"; do [ "$prev" = -n ] && nm="$a"; if [ "$prev" = --mcp-config ]; then cp "$a" "$FAKE_GH/mcp-$nm.json"; echo "$a" > "$FAKE_GH/mcp-path-$nm"; rm -f "$a"; fi; prev="$a"; done\nexec %q "$@"\n' \
  "$T/bin/claude" > "$T/bin/claude-mcp"; chmod +x "$T/bin/claude-mcp"
p="$(base_port)"
FIXTURE_CONFIG="$(srv_config "$(srv web "$STUB" "$p")")" fixture sv20 "- true" "$FRAMES"
printf 'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"
expect approved "(sv20) an armed run reviews twice and approves"
mcps=$(find "$FAKE_GH" -maxdepth 1 -name 'mcp-*.json' | grep -c .)
sdir=$(grep -A1 -x -- '--add-dir' "$FAKE_GH/args-4.txt" | grep -- '-scratch\.' | head -n 1)
want="$(jq -cn --arg o "$sdir" '{mcpServers: {"lane-browser": {command: "npx", args: ["-y", "@playwright/mcp@0.0.87", "--headless", "--isolated", "--output-dir", $o]}}}')"
okf=1; for f in "$FAKE_GH"/mcp-42-review-*.json; do [ "$(jq -c . "$f" 2>/dev/null)" = "$want" ] || okf=0; done
[ "$mcps" -eq 2 ] && [ "$(find "$FAKE_GH" -maxdepth 1 -name 'mcp-42-review-*.json' | grep -c .)" -eq 2 ] && [ "$okf" -eq 1 ] && [ -n "$sdir" ] \
  && ok "(sv20) both review spawns get --mcp-config with lane-browser on the pinned headless isolated server, its output in the scratch dir, written anew each time" \
  || bad "(sv20) mcp configs: $mcps; $(cat "$FAKE_GH"/mcp-*.json 2>/dev/null | tr '\n' ' ')"
for f in "$FAKE_GH"/mcp-path-42-review-*; do case "$(cat "$f")" in "$sdir"/*) ;; *) bad "(sv20) the MCP config is not in the scratch dir: $(cat "$f")" ;; esac; done
! grep -qx -- '--strict-mcp-config' "$FAKE_GH/args-2.txt" && ! grep -qx -- '--mcp-config' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-3.txt" "$FAKE_GH"/pass1-args-*.txt "$FAKE_GH"/plain-args-*.txt \
  && ok "(sv20) no --strict-mcp-config on the review; the builds, pass 1 and the plain review get no --mcp-config" || bad "(sv20) a non-review spawn got --mcp-config, or the review got --strict-mcp-config"
ral=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-2.txt" | tail -n 1); bal=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-1.txt" | tail -n 1)
miss=""; for t in 'mcp__lane-browser__*' 'Skill(design-toolkit:frame-compare)' 'Skill(design-toolkit:frame-compare *)'; do case ",$ral," in *",$t,"*) ;; *) miss="$miss $t" ;; esac; done
extra=""; for t in 'mcp__lane-browser__*' 'Skill(design-toolkit:frame-compare)' 'Skill(design-toolkit:frame-compare *)'; do case ",$bal," in *",$t,"*) extra="$extra $t" ;; esac; done
hook_allows "$FAKE_GH/args-2.txt" mcp__acme_design__ get_screenshot whoami || miss="$miss (no Figma reads)"
hook_allows "$FAKE_GH/args-1.txt" mcp__acme_design__ get_screenshot whoami || extra="$extra (no Figma reads)"
[ -z "$miss" ] && [ -z "$extra" ] && ok "(sv20) the review allowlist adds the browser and both skill grants beside the Figma reads its hook allows; the build's is unchanged" \
  || bad "(sv20) review lacks:$miss; build:$extra"
head_sha=$(sed -n 's/.* is already checked out at the head \([0-9a-f]*\), the commit you review.*/\1/p' "$FAKE_GH/prompt-2.txt" | head -n 1)
wt=$(sed -n 's/.*The worktree \(.*\) is already checked out at the head.*/\1/p' "$FAKE_GH/prompt-2.txt" | head -n 1)
miss=""
while IFS= read -r s; do grep -qF -- "$s" "$FAKE_GH/prompt-2.txt" || miss="$miss | $s"; done <<EOF
render every screen at the head with the repo's render command. Run it as 'bash $sdir/render.sh <route> <state> <out>', with each value in single quotes. <out> is the absolute path of the PNG that it writes, in your scratch directory. Then load design-toolkit:frame-compare with the Skill tool, and follow its sections "Facts a caller gives" and "When a review loads this skill" to compare each screen with its frame. If you cannot render, you cannot approve: post 'verdict: needs-work' with line 3 'reason: render-unavailable'.
you cannot approve: post 'verdict: needs-work' with line 3 'reason: frames-unlocatable'.
The browser server's name is lane-browser.
The PR head SHA is $head_sha.
The base branch is main.
The worktree path is $wt.
The decision record's path is $wt/docs/plans/
The ticket text that you already read is ticket 42.
- web: base URL http://localhost:$p; ready URL http://127.0.0.1:$p/
The scratch dir is $sdir.
you may not read the PR body and the PR's comments yet
'not reviewed: design fidelity — <reason>' in the '### Design frames' topic of '## Notes'. By itself it does not block an approve.
The reason render-unavailable is only for the render command. A frame finding is a [blocker].
Keep the '### Design frames' topic of '## Notes' although it changed no finding. Write it compactly
EOF
[ -n "$head_sha" ] && [ -z "$miss" ] && ! grep -qF 'Compare each screen with its frame' "$FAKE_GH/prompt-2.txt" \
  && ok "(sv20) the review prompt loads frame-compare with its facts in place of the old sentence; the render-unavailable and frames-unlocatable sentences stay" \
  || bad "(sv20) review prompt lacks:$miss"
! grep -qF 'frame-compare' "$FAKE_GH/prompt-1.txt" && ok "(sv20) the build prompt names no frame-compare" || bad "(sv20) the build prompt names frame-compare"

# (sv21-sv23) the claude-design family, a ticket with no frames and a run with no servers arm nothing: no --mcp-config, no
#             browser or skill grant, and the old sentence
p="$(base_port)"
cd_cfg="$(srv_config "$(srv web "$STUB" "$p")" | jq -c '.design.provider = "claude-design"')"
ns_cfg="$(srv_config "$(srv web "$STUB" "$p")" | jq -c 'del(.design.liveRender.servers)')"
for c in sv21 sv22 sv23; do
  case "$c" in
    sv21) FIXTURE_FILES=design/a.html FIXTURE_CONFIG="$cd_cfg" fixture "$c" "- true" $'\n## Design frames\n\n'"$(tree_frames design/a.html)"$'\n'; what="claude-design" ;;
    sv22) FIXTURE_CONFIG="$(srv_config "$(srv web "$STUB" "$p")")" fixture "$c" "- true" $'\n## Design\n\nDesign: none — a wording change, nothing renders\n'; what="no frames" ;;
    sv23) FIXTURE_CONFIG="$ns_cfg" fixture "$c" "- true" "$FRAMES"; what="no servers" ;;
  esac
  printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; run_case "$d"; expect approved "($c) $what runs to its approve"
  ral=$(grep -A1 -x -- '--allowedTools' "$FAKE_GH/args-2.txt" | tail -n 1)
  ! grep -qx -- '--mcp-config' "$FAKE_GH/args-1.txt" "$FAKE_GH/args-2.txt" && ! grep -qF 'lane-browser' <<<"$ral" && ! grep -qF 'Skill(' <<<"$ral" \
    && grep -qF "in your scratch directory. Compare each screen with its frame, for the parts that the ticket asks for. If you cannot render" "$FAKE_GH/prompt-2.txt" && ! grep -qF 'frame-compare' "$FAKE_GH/prompt-2.txt" \
    && ok "($c) $what: no --mcp-config, no browser or skill grant, and the old sentence" || bad "($c) $what armed the browser: $ral"
done

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
