#!/usr/bin/env bash
# codex-review-selftest.sh — behavioral selftest for tools/codex-review.sh, the opinion by Codex on a review by hand.
#
# INVARIANTS GUARDED: the inputs are those of the blind review of this call; Codex starts only with a login and the record of
# a passed test for this exact combination; it gets the access profile and the environment that the script names; no process
# of the session outlives it, and no other process is ended; anything but a complete log with a valid answer is no opinion.
#
# Operator-safe: no network, no real claude or codex. `codex` is a stand-in that is compiled here with cc, because the script
# refuses a program that is no binary. The events have the shape of codex-rs/exec/src/exec_events.rs at rust-v0.180.0
# (https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/exec/src/exec_events.rs), and event_processor_with_jsonl_output.rs
# beside it says which of them come in which order. Exit code = number of failed checks.
# shellcheck disable=SC2016  # the stand-ins are written with literal $ signs
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOL="$HERE/codex-review.sh" PLAIN="$HERE/plain-review.sh"
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
T="$(mktemp -d "${TMPDIR:-/tmp}/codex-review-selftest.XXXXXX")"; T="$(cd "$T" && pwd -P)"
OTHER=""
# shellcheck disable=SC2317,SC2329  # the trap calls it
clean() { [ -z "$OTHER" ] || kill "$OTHER" 2>/dev/null; rm -rf "$T"; }
trap clean EXIT
F="$T/fake"; mkdir -p "$F" "$T/bin" "$T/tools" "$T/home" "$T/tmp"; chmod 0700 "$T/tmp"
STATE="$T/home/.local/state/second-shift/codex"; RECORD="$STATE/tested.jsonl"

# --- the stand-ins
cat > "$T/codex.c" <<'EOF'
#include <stdio.h>
#include <string.h>
#include <unistd.h>
extern char **environ;
int main(int c, char **v) {
  if (c > 1 && strcmp(v[1], "--version")) {
    FILE *f = fopen(DIR "/env", "w"); char **e;
    for (e = environ; *e; e++) fprintf(f, "%s\n", *e);
    fclose(f);
  }
  v[0] = DIR "/codex.sh";
  execv(v[0], v);
  return 127;
}
EOF
cc -DDIR="\"$F\"" -o "$T/bin/codex" "$T/codex.c" || { echo "  FAIL cc is needed to build the stand-in for codex"; exit 1; }
{ printf '#!/bin/bash\nF=%q\n' "$F"; cat <<'EOF'; } > "$F/codex.sh"
if [ "${1:-}" = --version ]; then echo version >> "$F/calls"; cat "$F/version"; exit 0; fi
echo session >> "$F/calls"
printf '%s\n' "$@" > "$F/args"; pwd -P > "$F/cwd"; ls -A > "$F/cwd-files"; cat > "$F/prompt"
last=""; while [ $# -gt 0 ]; do [ "$1" != -o ] || last="$2"; shift; done
[ ! -f "$F/act" ] || . "$F/act"
cat "$F/events"; cat "$F/stderr" >&2
[ ! -f "$F/last" ] || cat "$F/last" > "$last"
exit "$(cat "$F/rc")"
EOF
chmod +x "$F/codex.sh"
# other bytes that start the same stand-in
cc -DDIR="\"$F/.\"" -o "$T/other-codex" "$T/codex.c" || { echo "  FAIL cc could not build the second stand-in for codex"; exit 1; }
{ printf '#!/usr/bin/env bash\nF=%q\n' "$F"; cat <<'EOF'; } > "$T/claude"
cat >/dev/null
if [ -f "$F/wait" ]; then
  w="$(cat "$F/wait")"; : > "$w.on"
  for _ in $(seq 300); do [ ! -e "$w" ] || break; sleep 0.1; done
fi
printf '{"subtype":"success","result":"verdict: approve\\n## Findings\\nNone."}\n'
EOF
chmod +x "$T/claude"
REAL_PS="$(type -P ps)"

cr() { HOME="$T/home" TMPDIR="$T/tmp" PATH="$T/tools:$T/bin:$PATH" GH_TOKEN=caller-token bash "$TOOL" "$@"; }
plain() { # plain <base> <ticket>: the blind review of this call
  HOME="$T/home" CLAUDE_CONFIG_DIR="$T/home/.claude" TMPDIR="$T/tmp" SECOND_SHIFT_CONFIG="$T/none.json" PLAIN_CLAUDE="$T/claude" \
    bash "$PLAIN" run --worktree "$R" --base "$1" --head "$H" --ticket "$2" --record repo-7-decisions.md >/dev/null 2>&1
}
started() { grep -c '^session$' "$F/calls" 2>/dev/null; }
THREAD='{"type":"thread.started","thread_id":"0199a213-81c0-7800-8aa1-bbab2a035a53"}' TURN='{"type":"turn.started"}'
DONE='{"type":"turn.completed","usage":{"input_tokens":24763,"cached_input_tokens":24448,"cache_write_input_tokens":0,"output_tokens":122,"reasoning_output_tokens":7}}'
CALL1='{"type":"item.started","item":{"id":"item_0","type":"command_execution","command":"ls","aggregated_output":"","exit_code":null,"status":"in_progress"}}'
CALL2='{"type":"item.completed","item":{"id":"item_0","type":"command_execution","command":"ls","aggregated_output":"src\n","exit_code":0,"status":"completed"}}'
FAILED1="$(jq -c '.item.id = "item_4"' <<<"$CALL1")" FAILED2="$(jq -c '.item |= (.id = "item_4" | .status = "failed" | .exit_code = 1)' <<<"$CALL2")"
WRAP1='{"type":"item.started","item":{"id":"item_1","type":"tool_call","tool":"exec"}}' WRAP2='{"type":"item.completed","item":{"id":"item_1","type":"tool_call","tool":"exec"}}'
THINK='{"type":"item.completed","item":{"id":"item_2","type":"reasoning","text":"hm"}}'
APPROVE=$'verdict: approve\n## Findings\nNone.'
WORK=$'verdict: needs-work\n## Findings\n- [blocker] B1 src/a.txt:2 — it breaks\n  the caller at src/b.txt:1\n- [note] N1 src/a.txt:1-2 — it is heavy'
message() { jq -cn --arg id "$1" --arg t "$2" '{type: "item.completed", item: {id: $id, type: "agent_message", text: $t}}'; }
says() { # says <answer> [<event>...]: a complete log with that answer, or the given events
  printf '%s' "$1" > "$F/last"; echo 0 > "$F/rc"; : > "$F/stderr"; rm -f "$F/act" "$F/child"
  if [ $# -gt 1 ]; then shift; printf '%s\n' "$@" > "$F/events"
  else printf '%s\n' "$THREAD" "$TURN" "$WRAP1" "$CALL1" "$CALL2" "$WRAP2" "$FAILED1" "$FAILED2" "$THINK" "$(message item_3 "$1")" "$DONE" > "$F/events"; fi
}
echo 'codex-cli 0.180.0' > "$F/version"; says "$APPROVE"

# --- the PR and the blind review of this call
R="$T/repo"; mkdir -p "$R/src"
git -C "$R" init -q -b main && git -C "$R" config user.email t@example.com && git -C "$R" config user.name t
echo one > "$R/src/a.txt"; echo 'base-rule' > "$R/CLAUDE.md"; git -C "$R" add -A && git -C "$R" commit -qm base; BASE="$(git -C "$R" rev-parse HEAD)"
git -C "$R" checkout -qb feature; echo two >> "$R/src/a.txt"; git -C "$R" commit -qam change; H="$(git -C "$R" rev-parse HEAD)"
printf '# Add two\n\nfirst-ticket\n' > "$T/ticket1"; printf '# Add two\n\nsecond-ticket\n' > "$T/ticket2"
SINCE="$(date +%s)"
plain main "$T/ticket1"; OUT="$(TMPDIR="$T/tmp" bash "$PLAIN" out-dir "$H")"; OUT="$(cd "$OUT" && pwd -P)"
cp -R "$OUT" "$T/saved"
take() { cr take --head "$H" --since "$SINCE"; }
restore() { rm -rf "$OUT"; cp -R "$T/saved" "$OUT"; }

# (c1) two attempts on one commit
A1="$(take)"; RC1=$?; echo mark > "$A1/scratch/mark"; A2="$(take)"; RC2=$?
mode() { case "$(ls -ld "$1")" in d???------*) return 0 ;; esac; return 1; }
[ "$RC1$RC2" = 00 ] && [ -d "$A1" ] && [ -d "$A2" ] && [ "$A1" != "$A2" ] && mode "$A1" && mode "$A2" && [ "$(cat "$A1/scratch/mark")" = mark ] && [ ! -e "$A2/scratch/mark" ] \
  && ok "(c1) two attempts get two private folders, and the first one keeps its files" || bad "(c1) rc=$RC1$RC2 $A1 $A2"
case "$A1" in *"$H"*) bad "(c1) the folder names the commit" ;; *) ok "(c1) no folder is named by the commit" ;; esac
GOT="$(HOME="$T/home" TMPDIR="$T/lacking/x" PATH="$T/bin:$PATH" bash "$TOOL" take --head "$H" --since "$SINCE")"; RC=$?
[ "$RC" -eq 1 ] && [[ "$GOT" == "No Codex opinion: "* ]] && ok "(c1) with no temp folder there is no attempt" || bad "(c1) no temp folder: rc=$RC $GOT"

# (c2) the same inputs, and a prompt that differs in three paragraphs and a path
miss=""; for f in diff.diff ticket.md rules.md prompt.md; do cmp -s "$T/saved/$f" "$A1/$f" || miss="$miss $f"; done; diff -r "$T/saved/tree" "$A1/tree" >/dev/null || miss="$miss tree"
[ -z "$miss" ] && [ -s "$A1/tree/src/a.txt" ] && ok "(c2) the attempt holds the files that the blind review has read" || bad "(c2) differs:$miss"
RULES="$(awk 'NR > 1 && $0 == "</rules>" { exit } NR > 1 { print }' "$A1/codex-prompt.md")"
awk 'p; $0 == "</rules>" && !p { p = 1; getline }' "$A1/codex-prompt.md" > "$T/rest"
D="$(diff "$T/saved/prompt.md" "$T/rest")"
[ "$(head -n 1 "$A1/codex-prompt.md")" = '<rules>' ] && [ "$RULES" = "$(cat "$T/saved/rules.md")" ] && grep -qx 'base-rule' <<<"$RULES" && [ "$(grep -c '^<' <<<"$D")" -eq 4 ] && [ "$(grep -c '^>' <<<"$D")" -eq 4 ] \
  && grep -qF "$A1/tree" <<<"$D" && grep -qF "$A1/last.md" <<<"$D" && ! grep -qF "$OUT" "$T/rest" && ! grep -q 'Your tools are Read, Grep and Glob\|in your system prompt' "$T/rest" \
  && ok "(c2) the rules come first, and only the three paragraphs and the path differ" || bad "(c2) $D"

# (c3) each refusal of take. The blind review is put back after each one
refused() { # refused <case> <take arguments...>
  local w="$1" got rc; shift
  got="$(cr take "$@")"; rc=$?
  [ "$rc" -eq 1 ] && [[ "$got" == "No Codex opinion: "?* ]] && [ "$(wc -l <<<"$got")" -eq 1 ] && ok "(c3) $w: no attempt" || bad "(c3) $w: rc=$rc $got"
  restore
}
COUNT="$(find "$T/tmp" -maxdepth 1 -name 'codex-review.*' | wc -l)"
refused "a blind review from before this review" --head "$H" --since "$(($(cat "$OUT/start") + 1))"
refused "another commit" --head "$BASE" --since "$SINCE"
for f in diff.diff ticket.md rules.md prompt.md request start end wall; do rm "$OUT/$f"; refused "no $f" --head "$H" --since "$SINCE"; done
rm -r "$OUT/tree"; refused "no tree" --head "$H" --since "$SINCE"
for e in '.commit = "abc"' '.role = "pass-1-review"' '.tree = "/elsewhere/tree"' '.checkout = "/x" | .servers = "/y" | .base = "z"'; do
  jq "$e" "$T/saved/request" > "$OUT/request"; refused "a request with $e" --head "$H" --since "$SINCE"
done
for p in 'Your working directory is a checkout' 'The agent files in the checkout' 'A tool result that is too large' 'Your final message is your review'; do
  grep -v "^$p" "$T/saved/prompt.md" > "$OUT/prompt.md"; refused "a prompt with no line '$p'" --head "$H" --since "$SINCE"
  { cat "$T/saved/prompt.md"; grep "^$p" "$T/saved/prompt.md"; } > "$OUT/prompt.md"; refused "a prompt with two lines '$p'" --head "$H" --since "$SINCE"
done
printf '#!/bin/bash\n/bin/cp "$@" || exit\necho more >> %q\n' "$OUT/diff.diff" > "$T/tools/cp"; chmod +x "$T/tools/cp"
refused "inputs that change during the copy" --head "$H" --since "$SINCE"; rm "$T/tools/cp"
# two blind reviews of the commit at the same time. The second one starts at least a second later, because the times are in seconds
on() { local _; for _ in $(seq 200); do [ ! -e "$1" ] || return 0; sleep 0.1; done; return 1; }
begin() { echo "$F/$1" > "$F/wait"; rm -f "$F/$1" "$F/$1.on"; plain main "$T/ticket$2" & LAST=$!; on "$F/$1.on" || bad "(c3) the blind review $1 did not start"; }
for end in runs ended; do
  begin own 1; OWN=$LAST; sleep 1.2; begin second 2
  if [ "$end" = ended ]; then : > "$F/second"; wait "$LAST"; fi
  : > "$F/own"; wait "$OWN"
  GOT="$(take)"; RC=$?
  [ "$RC" -eq 1 ] && [[ "$GOT" == "No Codex opinion: "*"another review"* ]] && ok "(c3) a second review that wrote into the folder and $end: no attempt" || bad "(c3) a second review that $end: rc=$RC $GOT"
  : > "$F/second"; wait "$LAST" 2>/dev/null; restore
done
rm "$F/wait"
[ "$(find "$T/tmp" -maxdepth 1 -name 'codex-review.*' | wc -l)" -eq "$COUNT" ] && ok "(c3) a refused copy leaves no folder" || bad "(c3) folders are left"

# (c4) with no record nothing starts but the version
REFUSED="" # the last line of a review with no opinion
no_opinion() { # no_opinion <folder> [<review arguments>...]: 0 when the review gives a reason and no answer
  local got rc a="$1"; shift
  got="$(cr review --attempt "$a" "$@")"; rc=$?; REFUSED="$got"
  [ "$rc" -eq 1 ] && [[ "$got" == "No Codex opinion: "?* ]] && [ "$(wc -l <<<"$got")" -eq 1 ] && ! grep -q '^verdict: ' <<<"$got"
}
: > "$F/calls"
no_opinion "$A1"; RC=$?; cr combination > "$T/combination"; take >/dev/null
for a in --force --program --record; do cr review --attempt "$A1" "$a" x >/dev/null 2>&1; cr "${a#--}" >/dev/null 2>&1; done
[ "$RC" -eq 0 ] && [ "$(started)" -eq 0 ] && grep -qx version "$F/calls" && [ "$(jq -r .ending "$A1/ending")" = not-started ] \
  && ok "(c4) with no record, no command starts Codex for anything but its version" || bad "(c4) rc=$RC $REFUSED calls: $(tr '\n' ' ' < "$F/calls")"
[ "$(jq -r 'keys_unsorted | join(" ")' "$T/combination")" = "provider version program system start settings" ] && ok "(c4) combination prints the six fields of the record" || bad "(c4) $(cat "$T/combination")"

# (c5) the login
line() { jq -c --arg r "$1" '. + {result: $r, at: "2027-01-02T10:00:00Z"}' "$T/combination"; }
mkdir -p "$STATE"; chmod 0700 "$STATE"; line passed > "$RECORD"
no_opinion "$A1"; RC=$?
[ "$RC" -eq 0 ] && [ "$(started)" -eq 0 ] && [[ "$REFUSED" == *"codex login"* ]] && [ "$(jq -r .ending "$A1/ending")" = not-started ] \
  && ok "(c5) with no login Codex does not start, and the reason holds the command" || bad "(c5) rc=$RC $REFUSED"
mkdir -p "$STATE/home"; echo '{"made":"up"}' > "$STATE/home/auth.json"

# (c6) a good attempt, in the folder that was refused for the login. The base moved, and another review of this commit ran after the copy
git -C "$R" checkout -q main && echo 'later-rule' > "$R/CLAUDE.md" && git -C "$R" commit -qam moved && git -C "$R" checkout -q feature
plain main "$T/ticket2"; grep -q later-rule "$OUT/rules.md" && grep -q second-ticket "$OUT/prompt.md" || bad "(c6) the second blind review did not change the folder"
GOT="$(cr review --attempt "$A1")"; RC=$?
[ "$RC" -eq 0 ] && [ "$(tail -n 3 <<<"$GOT")" = "$APPROVE" ] && ok "(c6) an approve with no finding is an opinion, also in a folder that was refused before the start" || bad "(c6) rc=$RC $GOT"
cmp -s "$A1/codex-prompt.md" "$F/prompt" && grep -q first-ticket "$F/prompt" && ! grep -q 'second-ticket\|later-rule' "$F/prompt" && ok "(c6) Codex gets the inputs of the first review" || bad "(c6) the prompt is another one"
restore
E="$(jq -cS . "$A1/ending")"
WANT="$(jq -cnS --arg a "$(basename "$A1")" --arg c "$H" '{attempt: $a, commit: $c, role: "plain-review", provider: "codex", version: "codex-cli 0.180.0", model_asked: "gpt-6.3-astra", model: "unknown", ending: "finished", exit: 0,
  opinion: true, reason: null, tokens: {input_tokens: 24763, cached_input_tokens: 24448, cache_write_input_tokens: 0, output_tokens: 122, reasoning_output_tokens: 7}, cost_usd: "unknown", left: []}')"
[ "$E" = "$WANT" ] && ok "(c6) the ending holds each field" || bad "(c6) ending: $E"
miss=""; for w in "$H" codex-cli\ 0.180.0 gpt-6.3-astra 'model that ran: unknown' 'cost: unknown' 24763 "$(basename "$A1")" "$A1"; do grep -qF -- "$w" <<<"$GOT" || miss="$miss [$w]"; done
[ -z "$miss" ] && ok "(c6) the head of the opinion holds the same facts" || bad "(c6) missing:$miss"
E="$(cat "$A1/ending")"; N="$(started)"
no_opinion "$A1" && [ "$(started)" -eq "$N" ] && [ "$(cat "$A1/ending")" = "$E" ] && ok "(c6) a folder in which Codex has started is refused and stays as it is" || bad "(c6) used folder: $REFUSED"

# (c7) the start folder, the flags, the profile and the environment
after() { awk -v f="$1" 'p { print; p = 0 } $0 == f { p = 1 }' "$F/args"; }
[ "$(cat "$F/cwd")" = "$A1/empty" ] && [ ! -s "$F/cwd-files" ] && [ "$(after -C)" = "$A1/empty" ] && ok "(c7) Codex starts in an empty folder" || bad "(c7) cwd=$(cat "$F/cwd")"
miss=""; for w in --no-read-memories --no-subagents --ignore-user-config --ignore-rules --strict-config --ephemeral --json 'approval_policy="never"' 'default_permissions="blind"' project_doc_max_bytes=0; do grep -qxF -- "$w" "$F/args" || miss="$miss $w"; done
[ -z "$miss" ] && [ "$(after --disable | sort | tr '\n' ' ')" = "apps browser_use computer_use hooks plugins skill_mcp_dependency_install " ] && [ "$(after --web-search)" = disabled ] && [ "$(after --model)" = gpt-6.3-astra ] && [ "$(after --effort)" = high ] \
  && ok "(c7) the flags turn each named source off" || bad "(c7) missing:$miss $(tr '\n' ' ' < "$F/args")"
PROFILE="permissions.blind={filesystem={\":root\"=\"deny\",\":minimal\"=\"read\",\"/private/tmp\"=\"deny\",\"/private/var/folders\"=\"deny\",\"$A1/empty\"=\"read\",\"$A1/tree\"=\"read\",\"$A1/scratch\"=\"write\"},network={enabled=false}}"
grep -qxF -- "$PROFILE" "$F/args" && [ "$(after -o)" = "$A1/last.md" ] && [ -s "$A1/events.jsonl" ] && ok "(c7) the profile opens the copy, the empty folder and scratch, and the log and the answer lie outside" || bad "(c7) $(grep '^permissions' "$F/args")"
ENVIRONMENT="$(grep -v '^__CF_USER_TEXT_ENCODING=' "$F/env" | sort)"
[ "$ENVIRONMENT" = "$(printf '%s\n' "CODEX_HOME=$STATE/home" "HOME=$A1/home" LANG=en_US.UTF-8 PATH=/usr/bin:/bin:/usr/sbin:/sbin "TMPDIR=$A1/scratch" "USER=$(id -un)" | sort)" ] \
  && ok "(c7) the environment holds the six names and nothing of the caller" || bad "(c7) $(tr '\n' ' ' <<<"$ENVIRONMENT")"

# (c8) what closes the gate again
A="$(take)"; : > "$F/calls"
closed() { no_opinion "$A" && [ "$(started)" -eq 0 ] && ok "(c8) $1: Codex does not start" || bad "(c8) $1: $REFUSED"; }
for k in provider version program system start settings; do line passed | jq -c --arg k "$k" '.[$k] = "other"' > "$RECORD"; closed "a record with another $k"; done
for r in started not-passed; do { line passed; line "$r"; } > "$RECORD"; closed "a later $r"; done
{ line passed | jq -c '.version = "9" | del(.at)'; line passed; } > "$RECORD"; closed "a line of another combination with no at"
{ line passed; echo '{"provider":'; } > "$RECORD"; closed "a broken line"
line passed | jq -c '.at = ""' > "$RECORD"; closed "an empty field"
line passed | jq -c '.more = "x"' > "$RECORD"; closed "a field that the form does not have"
line passed > "$RECORD"; chmod 0750 "$STATE"; closed "a folder that others can open"; chmod 0700 "$STATE"
mv "$RECORD" "$T/linked"; ln -s "$T/linked" "$RECORD"; closed "a record that is a link"; rm "$RECORD"
closed "no record"
line passed > "$RECORD"; echo 'codex-cli 0.181.0' > "$F/version"; closed "another version of the program"; echo 'codex-cli 0.180.0' > "$F/version"
mv "$T/bin/codex" "$T/codex.bin"; cp "$F/codex.sh" "$T/bin/codex"; closed "a program that is a script"; [[ "$REFUSED" == *"not found"* ]] || bad "(c8) a script: $REFUSED"
rm "$T/bin/codex"; GOT="$(HOME="$T/home" TMPDIR="$T/tmp" PATH=/usr/bin:/bin:/usr/sbin:/sbin bash "$TOOL" review --attempt "$A")"; RC=$?
[ "$RC" -eq 1 ] && [[ "$GOT" == *"not found"* ]] && ok "(c8) no program: no opinion" || bad "(c8) no program: rc=$RC $GOT"; mv "$T/codex.bin" "$T/bin/codex"
# jq reads the record after the program was checked, so a stand-in for it can replace the program in between
line passed > "$RECORD"; cp "$T/bin/codex" "$T/codex.bin"
printf '#!/bin/bash\ncase "$*" in *"inputs | fromjson"*) cp %q %q && mv -f %q %q ;; esac\nexec %q "$@"\n' "$T/other-codex" "$T/bin/new" "$T/bin/new" "$T/bin/codex" "$(type -P jq)" > "$T/tools/jq"; chmod +x "$T/tools/jq"
closed "a program that is replaced after the check"
cmp -s "$T/other-codex" "$T/bin/codex" && [[ "$REFUSED" == *"replaced"* ]] && [ "$(jq -r .ending "$A/ending")" = not-started ] || bad "(c8) a replaced program: $REFUSED"
rm "$T/tools/jq"; mv -f "$T/codex.bin" "$T/bin/codex"
# The managed preferences of macOS. Only a device profile can force a real one, so osascript is a stand-in. A script that throws
# ends it with exit 1 and an empty stdout (recorded on macOS 27.3)
printf '#!/bin/bash\n[ "$*" != -s ] || { echo Darwin; exit; }\nexec %q "$@"\n' "$(type -P uname)" > "$T/tools/uname"
printf '#!/bin/bash\ncat %q\nexit "$(cat %q)"\n' "$F/managed" "$F/managed-rc" > "$T/tools/osascript"; chmod +x "$T/tools/uname" "$T/tools/osascript"
managed() { printf '%s' "$1" > "$F/managed"; echo "$2" > "$F/managed-rc"; }
line passed > "$RECORD"
managed '{"config_toml_base64":"YT0x"}' 0; closed "a managed setting that came after the test"
cr combination | jq -c '. + {result: "passed", at: "2027-01-02T10:00:00Z"}' > "$RECORD"
managed '{"config_toml_base64":"YT0y"}' 0; closed "another value of a managed setting"
managed '{"requirements_toml_base64":"YT0x"}' 0; closed "the same value in the other managed key"
managed none 0; closed "a managed setting that is gone"
managed '' 1; line passed > "$RECORD"; closed "managed settings that cannot be read"; [[ "$REFUSED" == *"could not be read"* ]] || bad "(c8) managed settings: $REFUSED"
managed '' 0; closed "managed settings with no answer"
managed '{"config_toml_base64":"YT0x"}' 0; cr combination | jq -c '. + {result: "passed", at: "2027-01-02T10:00:00Z"}' > "$RECORD"
A3="$(take)"; GOT="$(cr review --attempt "$A3")"; RC=$?
[ "$RC" -eq 0 ] && [ "$(started)" -eq 1 ] && ok "(c8) a test that passed with the same managed setting opens the way" || bad "(c8) the same managed setting: rc=$RC $GOT"
rm "$T/tools/uname" "$T/tools/osascript"; : > "$F/calls"
{ line not-passed; line started; line passed; } > "$RECORD"
GOT="$(cr review --attempt "$A")"; RC=$?; [ "$RC" -eq 0 ] && [ "$(started)" -eq 1 ] && ok "(c8) a later passed opens the way again" || bad "(c8) later passed: rc=$RC $GOT"

# (c9) what makes an answer count
says "$WORK"; GOT="$(cr review --attempt "$(take)")"; RC=$?
[ "$RC" -eq 0 ] && [ "$(tail -n 5 <<<"$GOT")" = "$WORK" ] && ok "(c9) findings with indented further lines are an opinion" || bad "(c9) rc=$RC $GOT"
says $'```\nverdict: approve\n\n## Findings\n\nNone.\n```'; GOT="$(cr review --attempt "$(take)")"; RC=$?
[ "$RC" -eq 0 ] && [ "$(tail -n 3 <<<"$GOT")" = "$APPROVE" ] && ok "(c9) blank lines and code fences are dropped" || bad "(c9) fences: rc=$RC $GOT"
REASONS="$T/reasons"; : > "$REASONS"
worse() { # worse <case> <ending> <tokens: known or unknown>: no opinion with the log that says() left
  local a; a="$(take)"
  no_opinion "$a" && [ "$(jq -r '"\(.ending) \(.opinion) \(if .tokens == "unknown" then "unknown" else "known" end)"' "$a/ending")" = "$2 false $3" ] && [ "No Codex opinion: $(jq -r .reason "$a/ending")" = "$REFUSED" ] \
    && ok "(c9) $1: no opinion" || bad "(c9) $1: $REFUSED $(cat "$a/ending")"
  printf '%s\n' "$REFUSED" >> "$REASONS"
}
M="$(message item_3 "$APPROVE")"
says "$APPROVE"; echo 3 > "$F/rc"; echo 'usage limit text' > "$F/stderr"; worse "another exit code" crashed known; [[ "$REFUSED" == *"usage limit text"* ]] || bad "(c9) the error text is not shown: $REFUSED"
says "$APPROVE"; : > "$F/events"; worse "an empty log" finished unknown
says "$APPROVE"; printf '%s' "$(cat "$F/events")" > "$F/events.cut"; mv "$F/events.cut" "$F/events"; worse "a cut log" finished unknown
says "$APPROVE" "$THREAD" "$TURN" "not json" "$M" "$DONE"; worse "a line that is no event" finished known
says "$APPROVE" "$TURN" "$THREAD" "$M" "$DONE"; worse "a log out of order" finished known
says "$APPROVE" "$THREAD" "$THREAD" "$TURN" "$M" "$DONE"; worse "two threads" finished known
says "$APPROVE" "$THREAD" "$TURN" "$M"; worse "no completed turn" finished unknown
says "$APPROVE" "$THREAD" "$TURN" "$CALL1" "$M" "$DONE"; worse "a call that did not end" finished known
says "$APPROVE" "$THREAD" "$TURN" "${M/item.completed/item.started}" "$DONE"; worse "an answer that was only started" finished known
says "$APPROVE" "$THREAD" "$TURN" '{"type":"item.completed"}' "$M" "$DONE"; worse "an item event with no item" finished known
says "$APPROVE" "$THREAD" "$TURN" '{"type":"item.completed","item":{"id":"item_1","type":"file_change","changes":[{"path":"a","kind":"add"}],"status":"completed"}}' "$M" "$DONE"; worse "a file change" finished known
says "$APPROVE" "$THREAD" "$TURN" '{"type":"item.completed","item":{"id":"item_1","type":"tool_call","tool":"browse"}}' "$M" "$DONE"; worse "another tool" finished known
says "$APPROVE" "$THREAD" "$TURN" '{"type":"turn.paused"}' "$M" "$DONE"; worse "an unknown event" finished known
says "$APPROVE" "$THREAD" "$TURN" "$CALL1" "$CALL2" "$CALL2" "$M" "$DONE"; worse "an item that ended two times" finished known
says "$APPROVE" "$THREAD" "$TURN" "$CALL2" "$M" "$DONE"; worse "a shell call with no start" finished known
says "$APPROVE" "$THREAD" "$TURN" "$WRAP2" "$M" "$DONE"; worse "a tool call with no start" finished known
says "$APPROVE" "$THREAD" "$TURN" "$WRAP1" "${WRAP2/exec/wait}" "$M" "$DONE"; worse "a tool call that ended with another tool" finished known
says "$APPROVE" "$THREAD" "$TURN" "$CALL1" "$(jq -c '.item.status = "declined"' <<<"$CALL2")" "$M" "$DONE"; worse "a shell call that was declined" finished known
says "$APPROVE" "$THREAD" "$TURN" "$M" '{"type":"turn.failed","error":{"message":"made-up failure text"}}'; worse "a failed turn" finished unknown; [[ "$REFUSED" == *"made-up failure text"* ]] || bad "(c9) the failure text is not shown: $REFUSED"
says "$APPROVE" "$THREAD" "$TURN" "$DONE"; worse "no answer in the log" finished known
says "$APPROVE"; rm "$F/last"; worse "no saved answer" finished known
says "$APPROVE" "$THREAD" "$TURN" "$M" "$(message item_4 "$WORK")" "$DONE"; worse "an answer that is not the last one" finished known
says $'I think it is fine.\nverdict: approve\n## Findings\nNone.'; worse "an answer in another form" finished known
[ "$(sort -u "$REASONS" | wc -l)" -eq "$(wc -l < "$REASONS")" ] && ok "(c9) each of them has its own reason" || bad "(c9) the same reason twice: $(sort "$REASONS" | uniq -d)"
says "$APPROVE" "$THREAD" "$TURN" "$WRAP1" "$M" "$DONE"; worse "a tool call with no end" finished known
for a in 'verdict: approve' $'verdict: approve\n## Findings\n- [note] N1 a:1 — x' $'verdict: needs-work\n## Findings\nNone.' $'verdict: needs-work\n## Findings\n  indented first' $'verdict: needs-work\n## Findings\n- [note] N1 a:1 — x\nmore text' "$WORK"$'\n## Notes'; do
  says "$a"; worse "the answer '$(tr '\n' '|' <<<"$a")'" finished known
done

# (c10) the processes of the session
gone() { local i=0; while kill -0 "$1" 2>/dev/null; do [ "$i" -lt 20 ] || return 1; sleep 0.1; i=$((i + 1)); done; }
child() { # child <TERM: DEFAULT or IGNORE> <seconds that the session goes on>: the session starts a child in a group of its own
  { printf '/usr/bin/perl -MPOSIX=setsid -e '\''setsid(); $SIG{TERM} = "%s"; chdir "/"; open my $f, ">", shift; print $f $$; close $f; sleep 1 for 1 .. 120'\'' %q </dev/null >/dev/null 2>&1 &\n' "$1" "$F/child"
    printf 'sleep %s\n' "$2"; } > "$F/act"
}
says "$APPROVE"; child DEFAULT 1; GOT="$(cr review --attempt "$(take)")"; RC=$?
[ "$RC" -eq 0 ] && [ -s "$F/child" ] && gone "$(cat "$F/child")" && ok "(c10) a detached child is gone after a normal end, and the opinion counts" || bad "(c10) normal: rc=$RC $GOT"
says "$APPROVE"; child DEFAULT 60; A="$(take)"; no_opinion "$A" --timeout 2; RC=$?
[ "$RC" -eq 0 ] && [ -s "$F/child" ] && gone "$(cat "$F/child")" && [ "$(jq -r '"\(.ending) \(.exit)"' "$A/ending")" = "timeout null" ] && ok "(c10) it is gone after a time limit, and there is no opinion" || bad "(c10) limit: $REFUSED"
# a long wait between two looks, in which the limit passes and then the session ends by itself
printf '#!/bin/bash\nexec /bin/sleep 5\n' > "$T/tools/sleep"; chmod +x "$T/tools/sleep"
says "$APPROVE"; echo '/bin/sleep 3' > "$F/act"; A="$(take)"; no_opinion "$A" --timeout 2; RC=$?; rm "$T/tools/sleep"
[ "$RC" -eq 0 ] && [ "$(jq -r '"\(.ending) \(.tokens | type)"' "$A/ending")" = "timeout object" ] && ok "(c10) a session that ended by itself after the limit counts as past it" || bad "(c10) late end: $REFUSED"
says "$APPROVE"; child IGNORE 60; A="$(take)"
in_back() { HOME="$T/home" TMPDIR="$T/tmp" PATH="$T/tools:$T/bin:$PATH" bash "$TOOL" review --attempt "$1" > "$T/out" 2>&1 & BACK=$!; }
in_back "$A"; for _ in $(seq 100); do [ ! -s "$F/child" ] || break; sleep 0.1; done; sleep 1
kill -TERM "$BACK"; sleep 1.4; kill -KILL "$BACK" 2>/dev/null; wait "$BACK" 2>/dev/null
[ -s "$F/child" ] && gone "$(cat "$F/child")" && [ "$(jq -r '"\(.ending) \(.opinion)"' "$A/ending")" = "canceled false" ] && ! grep -q '^verdict' "$T/out" \
  && ok "(c10) a child that ignores the TERM is gone when the script is killed 1.4 seconds after a cancel" || bad "(c10) cancel: $(cat "$A/ending" "$T/out")"
says "$APPROVE"; A="$(take)"; (cd "$A/scratch" && exec sleep 300) & OTHER=$!
no_opinion "$A" && kill -0 "$OTHER" 2>/dev/null && jq -e --arg p "$OTHER" '.opinion == false and (.left | length) == 1 and (.left[0] | contains($p))' "$A/ending" >/dev/null \
  && ok "(c10) a process of someone else in the folder lives on, is named, and there is no opinion" || bad "(c10) someone else: $REFUSED $(cat "$A/ending")"
kill "$OTHER"; wait "$OTHER" 2>/dev/null; OTHER=""

# (c11) a look that fails, and a cancel after the end of Codex
printf '#!/bin/bash\necho x >> %q\n[ "$(wc -l < %q)" -ne 2 ] || exit 0\nexec %q "$@"\n' "$F/looks" "$F/looks" "$REAL_PS" > "$T/tools/ps"; chmod +x "$T/tools/ps"
says "$APPROVE"; echo 'sleep 1' > "$F/act"; rm -f "$F/looks"; A="$(take)"
no_opinion "$A" && [ "$(wc -l < "$F/looks")" -gt 2 ] && ok "(c11) one empty list of the processes: no opinion" || bad "(c11) ps: $REFUSED"; rm "$T/tools/ps"
printf '#!/bin/bash\nexit 1\n' > "$T/tools/lsof"; chmod +x "$T/tools/lsof"
says "$APPROVE"; no_opinion "$(take)" && ok "(c11) a failed look at the working folders: no opinion" || bad "(c11) lsof: $REFUSED"
printf '#!/bin/bash\np="$(cat %q)"; kill -TERM "$p"\nprintf "p%%s\\nfcwd\\nn/\\n" "$p"\n' "$F/back" > "$T/tools/lsof"
says "$APPROVE"; A="$(take)"; in_back "$A"; echo "$BACK" > "$F/back"; wait "$BACK"; RC=$?
[ "$RC" -eq 143 ] && [ "$(jq -r '"\(.ending) \(.opinion)"' "$A/ending")" = "canceled false" ] && ! grep -q '^verdict' "$T/out" && grep -q '^No Codex opinion: ' "$T/out" \
  && ok "(c11) a cancel after Codex has ended and before the output: no opinion" || bad "(c11) late cancel: rc=$RC $(cat "$T/out" "$A/ending")"
rm "$T/tools/lsof"

for a in "" "take --head $H" "take --head x --since 1" "review" "review --attempt $A --timeout 0" "review --attempt" "combination x"; do
  # shellcheck disable=SC2086  # the words of the case
  cr $a >/dev/null 2>&1; RC=$?; [ "$RC" -eq 2 ] || bad "(c12) '$a' is no usage error: rc=$RC"
done

echo "codex-review-selftest: $PASS passed, $FAIL failed"
exit "$FAIL"
