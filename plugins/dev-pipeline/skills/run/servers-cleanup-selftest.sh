#!/usr/bin/env bash
# servers-cleanup-selftest.sh — run-servers-selftest.sh leaves no process behind. Each case runs that suite as a child with
# its own TMPDIR, so a process that works in that directory is the child's. The two cases run side by side.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
command -v lsof >/dev/null 2>&1 || { echo "FATAL: this suite needs lsof" >&2; exit 1; }
W="$(mktemp -d "${TMPDIR:-/tmp}/servers-cleanup-selftest.XXXXXX")"; W="$(cd "$W" && pwd -P)"
left() { # left <dir>: pid and working directory of each of the user's processes that works in it
  lsof -nP -w -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null \
    | awk -v t="$1/" '/^p/ { p = substr($0, 2) } /^n/ { n = substr($0, 2); if (index(n "/", t) == 1) print p, n }'
}
stop_left() {
  local _ pids
  for _ in 1 2 3 4 5; do
    pids="$(left "$W" | cut -d' ' -f1)"; [ -n "$pids" ] || return 0
    # shellcheck disable=SC2086  # one word per pid
    kill -KILL $pids 2>/dev/null; sleep 0.2
  done
}
trap 'stop_left; rm -rf "$W"' EXIT

mkdir -p "$W/bin" "$W/sv3" "$W/sv7"
# shellcheck disable=SC2016  # the wrapper's own variables expand when it runs, not here
printf '#!/usr/bin/env bash\ncase " $* " in *" http.server "*) echo "$*" >> "$HTTP_STARTS" ;; esac\nexec %q "$@"\n' "$(command -v python3)" > "$W/bin/python3"
chmod +x "$W/bin/python3"
suite() { # suite <case>: the server suite with one case selected, in the place of this shell
  export TMPDIR="$W/$1" HTTP_STARTS="$W/$1.starts" SELFTEST_CASES="$1" PATH="$W/bin:$PATH"
  exec "$BASH" "$HERE/run-servers-selftest.sh" > "$W/$1.log" 2>&1
}

echo "[servers-cleanup-selftest] the server suite leaves no process behind"
( suite sv3 ) & c3=$!
( suite sv7 ) & c7=$!

rec=""
for _ in $(seq 1 480); do
  rec="$(find "$W/sv7" -path '*/sv7/main/.claude/pipeline-state/run-42/servers' -size +0 2>/dev/null)"
  [ -z "$rec" ] || [ ! -s "$W/sv7.starts" ] || break
  kill -0 "$c7" 2>/dev/null || break
  sleep 0.5
done
if [ -n "$rec" ] && [ -s "$W/sv7.starts" ]; then
  kill -TERM "$c7"; wait "$c7" 2>/dev/null; rc=$?; l="$(left "$W/sv7")"
  [ "$rc" -eq 143 ] && [ -z "$l" ] && ok "a TERM while the server of sv7 runs leaves no process" || bad "after a TERM during sv7: rc=$rc, left: [$(tr '\n' '|' <<<"$l")]"
else bad "sv7 recorded no server: $(tail -n 5 "$W/sv7.log" | tr '\n' '|')"; fi

wait "$c3"; rc=$?; l="$(left "$W/sv3")"
[ "$rc" -eq 0 ] && grep -qx "$(printf 'case\tpassed\tsv3')" "$W/sv3.log" && ok "the server suite passes with only sv3 selected" || bad "sv3: rc=$rc $(tail -n 5 "$W/sv3.log" | tr '\n' '|')"
[ ! -s "$W/sv3.starts" ] && ok "with only sv3 selected it starts no server" || bad "with only sv3 selected it started: $(tr '\n' '|' < "$W/sv3.starts")"
[ -z "$l" ] && ok "with only sv3 selected it leaves no process" || bad "with only sv3 selected it left: [$(tr '\n' '|' <<<"$l")]"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
