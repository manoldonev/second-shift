#!/usr/bin/env bash
# shellcheck disable=SC2154,SC2034  # the sourced lib sets $d, $OUT, $RC (fixture, run_case) and reads TERM_SLUG (expect)
# run-storage-state-selftest.sh — run.sh scenario slice: design.liveRender.storageState, the stored login the armed
# review's headless browser loads. Each run starts one stub `python3 -m http.server` so the browser is armed; the
# fakes, the fixture and run_case/expect live in run-selftest-lib.sh.
set -uo pipefail
# shellcheck source=run-selftest-lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-selftest-lib.sh"

echo "[run-storage-state-selftest] the review browser's stored login"

FRAMES=$'\n## Design frames\n\n| RS | route | state | frame | must-show |\n| --- | --- | --- | --- | --- |\n| RS-1 | a | default | 1:2 | ok |\n'
STUB='exec python3 -m http.server {port} --bind 127.0.0.1'
SECRET='ss-secret-cookie-value'
ss_config() { # ss_config <port> <storageState> -> an armed config with that storageState
  jq -nc --arg r "cp $T/px.png {out}" --arg s "$STUB" --argjson p "$1" --arg ss "$2" \
    '{tracker: {type: "github", branchPrefix: "second-shift/"}, paths: {plansDir: "docs/plans"},
      design: {provider: "figma", liveRender: {command: $r, smokeCommand: "true", storageState: $ss,
        servers: [{name: "web", start: $s, port: $p, readyUrl: "http://127.0.0.1:{port}/"}]}}}'
}
state_file() { mkdir -p "$(dirname "$1")"; printf '{"cookies":[{"name":"sid","value":"%s","domain":"localhost","path":"/"}],"origins":[]}\n' "$SECRET" > "$1"; }
base_port() { echo $(( 20000 + RANDOM % 30000 )); }
# each review spawn's --mcp-config is copied under its session name before the session runs; with SS_RESTORE set, the
# first review spawn then writes the state file there, so the next spawn finds it
# shellcheck disable=SC2016  # the wrapper's own variables expand when it runs, not here
printf '#!/usr/bin/env bash\nprev=""; for a in "$@"; do [ "$prev" = -n ] && nm="$a"; if [ "$prev" = --mcp-config ]; then cp "$a" "$FAKE_GH/mcp-$nm.json"; if [ -n "${SS_RESTORE:-}" ] && [ ! -e "$SS_RESTORE" ]; then mkdir -p "$(dirname "$SS_RESTORE")"; echo "{}" > "$SS_RESTORE"; fi; fi; prev="$a"; done\nexec %q "$@"\n' \
  "$T/bin/claude" > "$T/bin/claude-mcp"; chmod +x "$T/bin/claude-mcp"
TWO_REVIEWS=$'build-pr\nreview-needs-work\nbuild-push-only\nreview-approve\n'
ss_arg() { jq -r '.mcpServers["lane-browser"].args as $a | ($a | index("--storage-state")) as $i | if $i == null then "" else $a[$i + 1] end' "$1"; }
mcp_files() { find "$FAKE_GH" -maxdepth 1 -name 'mcp-42-review-*.json' | sort; }
prompts_clean() { # prompts_clean <path>: no session prompt holds the path or the file's contents
  local f
  for f in "$FAKE_GH"/prompt-*.txt "$FAKE_GH"/pass1-prompt-*.txt "$FAKE_GH"/plain-prompt-*.txt; do
    [ -f "$f" ] || continue
    grep -qF -- "$1" "$f" && return 1
    grep -qF -- "$SECRET" "$f" && return 1
  done
  return 0
}

# (ss1) a relative storageState whose file exists in the main checkout: each armed review spawn's MCP config passes its
#       absolute path with --storage-state beside the other flags, and no prompt carries the path or the contents
FIXTURE_CONFIG="$(ss_config "$(base_port)" "e2e/.auth/admin.json")" fixture ss1 "- true" "$FRAMES"
state_file "$d/main/e2e/.auth/admin.json"
printf '%s' "$TWO_REVIEWS" > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"; expect approved "(ss1) an armed run with a stored login reviews twice and approves"
n=0; okf=1
for f in $(mcp_files); do
  n=$((n + 1)); got="$(ss_arg "$f")"
  case "$got" in /*) [ "$got" -ef "$d/main/e2e/.auth/admin.json" ] || okf=0 ;; *) okf=0 ;; esac
  jq -e '.mcpServers["lane-browser"].args | index("--headless") and index("--isolated") and index("--output-dir")' "$f" >/dev/null || okf=0
done
[ "$n" -eq 2 ] && [ "$okf" -eq 1 ] && ok "(ss1) both review MCP configs pass --storage-state with the main checkout's absolute path" \
  || bad "(ss1) configs: $n; $(cat "$FAKE_GH"/mcp-*.json 2>/dev/null | tr '\n' ' ')"
prompts_clean "e2e/.auth/admin.json" && ok "(ss1) no session prompt holds the path or the file's contents" || bad "(ss1) a prompt names the storage state"
! grep -q 'storageState:.* is missing' <<<"$OUT" && ok "(ss1) an existing file logs no missing line" || bad "(ss1) logged a missing line"

# (ss2) an absolute storageState outside the main checkout is used as is
abs="$T/ss2-auth/state.json"
FIXTURE_CONFIG="$(ss_config "$(base_port)" "$abs")" fixture ss2 "- true" "$FRAMES"
state_file "$abs"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"; expect approved "(ss2) an absolute storageState approves"
f="$(mcp_files | head -n 1)"
[ -n "$f" ] && [ "$(ss_arg "$f")" = "$abs" ] && ok "(ss2) the MCP config passes the absolute path as written" || bad "(ss2) got '$( [ -n "$f" ] && ss_arg "$f")'"
prompts_clean "$abs" && ok "(ss2) no session prompt holds the path or the file's contents" || bad "(ss2) a prompt names the storage state"

# (ss3) a missing file: no --storage-state, one line naming the path at each armed review spawn, and the run approves
FIXTURE_CONFIG="$(ss_config "$(base_port)" "e2e/.auth/admin.json")" fixture ss3 "- true" "$FRAMES"
printf '%s' "$TWO_REVIEWS" > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"; expect approved "(ss3) a missing storage-state file still reaches the verdict"
n=0; okf=1; for f in $(mcp_files); do n=$((n + 1)); [ -z "$(ss_arg "$f")" ] || okf=0; done
[ "$n" -eq 2 ] && [ "$okf" -eq 1 ] && ok "(ss3) neither review MCP config carries --storage-state" || bad "(ss3) configs: $n; $(cat "$FAKE_GH"/mcp-*.json 2>/dev/null | tr '\n' ' ')"
[ "$(grep -c 'design.liveRender.storageState: .*/e2e/.auth/admin.json is missing' <<<"$OUT")" -eq 2 ] \
  && ok "(ss3) the run log holds one line naming the path for each armed review spawn" || bad "(ss3) $(grep 'storageState' <<<"$OUT" | tr '\n' '|')"

# (ss4) a file restored after the first review spawn takes effect at the next one, and only the first logs the line
FIXTURE_CONFIG="$(ss_config "$(base_port)" "e2e/.auth/admin.json")" fixture ss4 "- true" "$FRAMES"
printf '%s' "$TWO_REVIEWS" > "$FAKE_CLAUDE_PLAN"; SS_RESTORE="$d/main/e2e/.auth/admin.json" RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"
expect approved "(ss4) a file restored mid-run approves"
first="$(mcp_files | head -n 1)"; second="$(mcp_files | sed -n 2p)"
[ -n "$second" ] && [ -z "$(ss_arg "$first")" ] && [ "$(ss_arg "$second")" -ef "$d/main/e2e/.auth/admin.json" ] \
  && [ "$(grep -c 'design.liveRender.storageState: .* is missing' <<<"$OUT")" -eq 1 ] \
  && ok "(ss4) the second review spawn passes the restored file, and one missing line is logged" || bad "(ss4) first '$(ss_arg "$first")', second '$( [ -n "$second" ] && ss_arg "$second")'"

# (ss5) an empty storageState is unset: no flag and no line
FIXTURE_CONFIG="$(ss_config "$(base_port)" "")" fixture ss5 "- true" "$FRAMES"
printf 'build-pr\nreview-approve\n' > "$FAKE_CLAUDE_PLAN"; RUN_CLAUDE="$T/bin/claude-mcp" run_case "$d"; expect approved "(ss5) an empty storageState approves"
f="$(mcp_files | head -n 1)"
[ -n "$f" ] && [ -z "$(ss_arg "$f")" ] && ! grep -q 'storageState' <<<"$OUT" && ok "(ss5) no --storage-state and no line" || bad "(ss5) $(grep 'storageState' <<<"$OUT" | tr '\n' '|')"

echo "[self-test] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
exit $?
