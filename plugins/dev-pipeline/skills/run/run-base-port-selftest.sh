#!/usr/bin/env bash
# run-base-port-selftest.sh — base_port of run-selftest-lib.sh: it returns a port only when that port and the next one are
# free. Each check calls it over a range of one port, so the result does not depend on chance.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"
case_begin base-port

echo "[run-base-port-selftest] a base port is free, and so is the next one"

listen_on() { # listen_on <address> <port>: a listener of this suite's own, pid in $LP
  local url="http://127.0.0.1:$2/"; [ "$1" != ::1 ] || url="http://[::1]:$2/"
  ( cd "$T" && exec python3 -m http.server "$2" --bind "$1" >/dev/null 2>&1 ) & LP=$!
  for _ in $(seq 1 50); do curl -g -s -o /dev/null "$url" 2>/dev/null && return 0; sleep 0.2; done
  return 1
}

# A new pair for each case: a port whose listener has just stopped can still read as taken, which would hide a broken check
taken_case() { # taken_case <label> <address> <0 for the base, 1 for the next port>
  local p got rc
  p="$(base_port)"; got="$(base_port "$p" "$p")"
  if [ -z "$p" ] || [ "$got" != "$p" ]; then bad "($1) the free base '$p' came back as '$got'"; return; fi
  ok "($1) a base with nothing on it or on the next port is returned"
  if listen_on "$2" "$((p + $3))"; then
    got="$(base_port "$p" "$p" 2>"$T/err")"; rc=$?
    [ "$rc" -ne 0 ] && [ -z "$got" ] && grep -q "no free pair of ports from $p to $p" "$T/err" \
      && ok "($1) a listener on $2 at the base plus $3 is refused, with nothing on stdout" || bad "($1) rc=$rc, stdout '$got', stderr '$(cat "$T/err")'"
  else bad "($1) this suite's listener on $2 port $((p + $3)) never came up"; fi
  kill "$LP" 2>/dev/null; wait "$LP" 2>/dev/null
}

taken_case bp1 127.0.0.1 0
taken_case bp2 127.0.0.1 1
taken_case bp3 0.0.0.0 0
taken_case bp4 0.0.0.0 1
if python3 -c 'import socket; socket.socket(socket.AF_INET6).bind(("::1", 0))' 2>/dev/null; then taken_case bp5 ::1 0
else ok "(bp5) (skipped: this host has no IPv6 loopback)"; fi

p="$(base_port)"
[ -n "$p" ] && [ "$p" -ge 20000 ] && [ "$p" -le 31999 ] && ok "(bp6) the default range is 20000 to 31999" || bad "(bp6) the default base is '$p'"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
