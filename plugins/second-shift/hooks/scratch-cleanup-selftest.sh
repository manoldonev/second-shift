#!/usr/bin/env bash
# scratch-cleanup-selftest.sh — runs the real scratch-cleanup.sh, by hand and as registered in hooks.json,
# on a fixture area under mktemp. It never reads the real scratch area.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/scratch-cleanup.sh"
FAILS=0
ok()   { echo "  ✓ $1"; }
bad()  { echo "  ✗ $1"; FAILS=$((FAILS + 1)); }
is()   { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1"; printf '      want: %s\n      got:  %s\n' "$2" "$3"; fi; }
has()  { if grep -qF -- "$2" <<<"$3"; then ok "$1"; else bad "$1 (no '$2')"; awk '{ print "      " $0 }' <<<"$3"; fi; }
hasnt() { if grep -qF -- "$2" <<<"$3"; then bad "$1 (found '$2')"; else ok "$1"; fi; }
there() { if [[ -e "$2" ]]; then ok "$1"; else bad "$1 ($2 is gone)"; fi; }
wait_for() { local n; for ((n = 0; n < 150; n++)); do if "$@"; then return 0; fi; sleep 0.1; done; return 1; }

for v in $(compgen -e GIT_) $(compgen -e CLAUDE_) $(compgen -e SCRATCH_CLEANUP_); do unset "$v"; done
ROOT="$(mktemp -d)" && ROOT="$(cd -P "$ROOT" && pwd -P)" || exit 1
trap 'chmod -R u+w "$ROOT" 2>/dev/null; rm -rf "$ROOT"' EXIT
# shellcheck source=selftest-guard.sh
source "$HERE/selftest-guard.sh"; guard_install "$ROOT"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

# Each part of the suite gets a root of its own, because the parts run at the same time.
use_root() {
  T="$ROOT/$1"
  export HOME="$T/home" TMPDIR="$T/run" CLAUDE_CODE_TMPDIR="$T/tmp" CLAUDE_CONFIG_DIR="$T/claude"
  mkdir -p "$HOME" "$TMPDIR" "$T/target" "$T/slow-git"
  AREA="$T/tmp/claude-$(id -u)"
  ONE="$AREA/s/one/scratchpad"; TWO="$AREA/-proj/two/scratchpad"
  STATE="$T/claude/second-shift"; LOG="$STATE/scratch-cleanup.log"; PREVIEW="$STATE/scratch-cleanup.preview"
  echo keep > "$T/target/file"
  # This git waits for a file, so a scan or a deletion cannot end before the hook does.
  printf '#!/bin/sh\nwhile [ ! -e "%s" ]; do sleep 0.1; done\nexec "%s" "$@"\n' "$T/open" "$(command -v git)" > "$T/slow-git/git"
  chmod +x "$T/slow-git/git"
  GOES="$(printf '%s\n' "$TWO/clone" "$ONE/clean-wt" "$ONE/deep-keep" "$ONE/linked" "$ONE/notes dir" "$ONE/outer-wt" "$ONE/wt-copy" | LC_ALL=C sort)"
  STAYS="$(printf '%s\n' "$TWO/bare" "$TWO/far-clone" "$TWO/used-clone" "$ONE/dirty" "$ONE/kept" "$ONE/linked-wt" "$ONE/locked-wt" "$ONE/lost-link" "$ONE/lost-parts" "$ONE/lost-wt" "$ONE/moved-wt" "$ONE/taken-wt" | LC_ALL=C sort)"
}

# The end of the stale time. Every folder made before it is stale 7 days later, which is the script's "now".
# No tool can set the change time of a folder, so the fixtures wait for the clock.
stale_until_here() { sleep 1.1; MARK="$(date +%s)"; export SCRATCH_CLEANUP_TEST_NOW=$((MARK + 7 * 86400)); sleep 1.1; }

build_area() {
  mkdir -p "$ONE" "$TWO" "$AREA/s/one/other/folder"
  git init -q "$T/main"; echo inner > "$T/main/.gitignore"; git -C "$T/main" add -A; git -C "$T/main" commit -qm x

  mkdir "$ONE/notes dir" "$ONE/busy" "$ONE/kept"
  echo x > "$ONE/notes dir/a"; ln -s "$T/target" "$ONE/notes dir/link"
  echo x > "$ONE/busy/file"; : > "$ONE/kept/.keep"
  mkdir -p "$ONE/deep-keep/sub"; : > "$ONE/deep-keep/sub/.keep"
  echo x > "$ONE/loose.txt"; ln -s "$T/target" "$ONE/link"

  git clone -q "$T/main" "$TWO/clone"; echo edit > "$TWO/clone/.gitignore"
  git -C "$TWO/clone" commit -q --allow-empty -m own
  git -C "$TWO/clone" worktree add -q "$TWO/clone/inner"; rm -rf "$TWO/clone/inner"
  git clone -q "$T/main" "$TWO/far-clone"; git -C "$TWO/far-clone" worktree add -q "$T/far"; mv "$T/far" "$T/far-moved"
  git clone -q "$T/main" "$TWO/used-clone"; git -C "$TWO/used-clone" worktree add -q "$T/outside"
  git clone -q --bare "$T/main" "$TWO/bare"; git -C "$TWO/bare" worktree add -q -b out "$T/bare-outside"

  git -C "$T/main" worktree add -q "$ONE/clean-wt"
  git -C "$T/main" worktree add -q "$ONE/outer-wt"; git -C "$T/main" worktree add -q "$ONE/outer-wt/inner"
  git -C "$T/main" worktree add -q "$ONE/locked-wt"; git -C "$T/main" worktree lock "$ONE/locked-wt"
  git -C "$T/main" worktree add -q "$ONE/dirty/a/b/wt"; echo work > "$ONE/dirty/a/b/wt/new"
  cp -R "$ONE/dirty/a/b/wt" "$ONE/wt-copy"
  git clone -q "$T/main" "$T/repo"; git -C "$T/repo" worktree add -q "$ONE/lost-wt"; echo work > "$ONE/lost-wt/new"
  mkdir "$ONE/lost-link" "$ONE/linked" "$ONE/lost-parts"
  ln -s "$T/repo/.git" "$ONE/lost-link/.git"; ln -s "$T/main/.git" "$ONE/linked/.git"
  # The layout of git's contrib script git-new-workdir.
  mkdir "$ONE/lost-parts/.git"; cp "$T/repo/.git/HEAD" "$ONE/lost-parts/.git/"
  ln -s "$T/repo/.git/objects" "$T/repo/.git/refs" "$T/repo/.git/config" "$ONE/lost-parts/.git/"
  git -C "$T/main" worktree add -q "$ONE/linked-wt"
  rm "$ONE/linked-wt/.git"; ln -s "$T/main/.git/worktrees/linked-wt" "$ONE/linked-wt/.git"
  mv "$T/repo" "$T/repo-moved"
  git clone -q "$T/main" "$T/second"
  git -C "$T/second" worktree add -q "$ONE/wt"; echo work > "$ONE/wt/new"; mv "$ONE/wt" "$ONE/moved-wt"
  git -C "$T/second" worktree add -q "$T/taken"; echo work > "$T/taken/new"; mv "$T/taken" "$ONE/taken-wt"; mkdir "$T/taken"
  mkdir "$T/old"; echo x > "$T/old/f"; touch -t 202001010000 "$T/old/f"
  stale_until_here
  echo y > "$ONE/busy/file"
  cp -Rp "$T/old" "$ONE/fresh-copy"; rm -rf "$T/old"
}

snapshot() { find "$T/tmp" "$T/main" "$T/outside" "$T/bare-outside" "$T/target" | LC_ALL=C sort; }
listed()   { sed -n 's/^would delete  //p' <<<"$1" | sed 's/  (holds a git repo)$//' | LC_ALL=C sort; }
kept()     { sed -n 's/^stays         //p' <<<"$1" | sed 's/: .*//' | LC_ALL=C sort; }

# in_terminal <answer> [<command>]: runs the command, else the script, in a terminal. $BEFORE_ANSWER runs
# between question and answer.
in_terminal() {
  local answer="$1" cmd
  cmd="${2:-$(printf '%q ' bash "$SCRIPT")}"
  rm -f "$T/screen" "$T/ended"; : > "$T/screen"
  {
    wait_for grep -q 'y/N' "$T/screen"
    ${BEFORE_ANSWER:-:}
    printf '%s\n' "$answer"
    wait_for test -e "$T/ended"
  } | {
    if [[ "$(uname -s)" == Darwin ]]; then script -q /dev/null bash -c "$cmd"
    else script -qec "$cmd" /dev/null; fi > "$T/screen" 2>&1
    echo $? > "$T/ended"
  }
  RC="$(cat "$T/ended")"; OUT="$(tr -d '\r' < "$T/screen")"
}

# The command as hooks.json registers it.
HOOK_CMD="$(jq -r '.hooks.SessionStart[0].hooks[0].command' "$HERE/hooks.json")"
hook() { CLAUDE_PLUGIN_ROOT="$HERE/.." bash -c "$HOOK_CMD" <<<'{"hook_event_name":"SessionStart","source":"startup"}'; RC=$?; }
scanned() { [[ -s "$PREVIEW" ]]; }
use_late() { echo y > "$ONE/late/f"; }
age_preview() { touch -t 202001010000 "$PREVIEW"; }

part_by_hand() {
use_root by-hand; build_area
BEFORE="$(snapshot)"

# --- the list -------------------------------------------------------------------------------
DRY="$(bash "$SCRIPT" --dry-run)"; RC=$?
is "the dry run lists each stale folder of both layouts" "$GOES" "$(listed "$DRY")"
is "the dry run lists each stale folder that stays" "$STAYS" "$(kept "$DRY")"
is "the dry run exits 0" 0 "$RC"
has "the count is the last line" "7 scratch folder(s) without a change for 7 days would go, 12 stay" "$(tail -n 1 <<<"$DRY")"
has "a clone is marked" "$TWO/clone  (holds a git repo)" "$DRY"
has "a folder whose .git is a link is marked" "$ONE/linked  (holds a git repo)" "$DRY"
hasnt "a plain folder is not marked" "$ONE/notes dir  (" "$DRY"
has "a worktree with work gives its reason" "$ONE/dirty: the git worktree $ONE/dirty/a/b/wt has uncommitted changes" "$DRY"
has "a clone with a worktree outside gives its reason" "$TWO/used-clone: its repo has a git worktree in another place: $T/outside" "$DRY"
has "a worktree whose main repo was moved gives its reason" "$ONE/lost-wt: the git folder of $ONE/lost-wt cannot be reached: $T/repo/.git/worktrees/lost-wt" "$DRY"
has "a .git link that cannot be reached gives its reason" "$ONE/lost-link: the git folder of $ONE/lost-link cannot be reached: $T/repo/.git" "$DRY"
has "a .git folder with a link that cannot be reached gives its reason" "$ONE/lost-parts: the git folder of $ONE/lost-parts cannot be reached: $T/repo/.git/objects" "$DRY"
has "a clone whose worktree outside cannot be reached gives its reason" "$TWO/far-clone: its repo has a git worktree that cannot be reached: $T/far" "$DRY"
has "a moved worktree gives its reason" "$ONE/moved-wt: the git worktree $ONE/moved-wt is not at the place that its repo names: $ONE/wt" "$DRY"
has "also when another folder has its old place" "$ONE/taken-wt: the git worktree $ONE/taken-wt is not at the place that its repo names: $T/taken" "$DRY"
is "GIT_DIR of the caller changes nothing" "$DRY" "$(GIT_DIR="$T/main/.git" bash "$SCRIPT" --dry-run)"
has "another window gives another list" "0 scratch folder(s) without a change for 9 days" "$(bash "$SCRIPT" --dry-run --days 9)"
is "the dry run deletes nothing and writes no log" "$BEFORE no-log" "$(snapshot) $(test -e "$LOG" || echo no-log)"

# --- refusals ---------------------------------------------------------------------------------
for args in "--days 0" "--days x" "--days" "--nope" "--approved" "--approved 0" "--approved x" "--approved 7 --dry-run"; do
  # shellcheck disable=SC2086  # each word is an argument
  bash "$SCRIPT" $args >/dev/null 2>&1; is "'$args' exits 2" 2 "$?"
done
mkdir "$T/no-git"; printf '#!/bin/sh\nexit 1\n' > "$T/no-git/git"; chmod +x "$T/no-git/git"
PATH="$T/no-git:$PATH" bash "$SCRIPT" --dry-run >/dev/null 2>&1; is "a git that does not run exits 2" 2 "$?"
mkdir "$T/linked"; ln -s "$AREA" "$T/linked/${AREA##*/}"
CLAUDE_CODE_TMPDIR="$T/linked" bash "$SCRIPT" --dry-run >/dev/null 2>&1; is "an area that is a link exits 2" 2 "$?"

# --- the hook ----------------------------------------------------------------------
OUT="$(PATH="$T/slow-git:$PATH" hook)"
is "the first session says nothing" "" "$OUT"
if [[ -e "$PREVIEW" && ! -s "$PREVIEW" ]]; then ok "the hook returns before the scan ends"; else bad "the hook returns before the scan ends"; fi
: > "$T/open"; wait_for scanned
is "the scan stores the count of the dry run" 7 "$(cut -d' ' -f1 "$PREVIEW")"
is "a second session on that day says nothing" "" "$(hook)"

age_preview
is "a session that nobody watches says nothing" "" "$(CLAUDE_CODE_SESSION_ATTENDED=0 hook)"
is "the window at 0 says nothing" "" "$(CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS=0 hook)"
is "a window that is no whole number says nothing" "" "$(CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS=7.5 hook)"
is "these three start no scan" "$PREVIEW" "$(find "$PREVIEW" -mmin +1440)"

MSG="$(hook | jq -r .systemMessage)"; wait_for scanned
has "a day later the message gives the count" "7 scratch folder(s)" "$MSG"
hasnt "the message does not name the flag of a delegated deletion" --approved "$MSG"
COMMAND="${MSG##*terminal: }"
# A terminal does not have the variables that Claude Code's settings give to a session.
PLAIN=(env -i PATH="$PATH" HOME="$HOME" SCRATCH_CLEANUP_TEST_NOW="$SCRATCH_CLEANUP_TEST_NOW" bash -c)
is "its command gives this list, also without the session's variables" "$DRY" "$("${PLAIN[@]}" "$COMMAND --dry-run" 2>&1)"
is "the message comes once" "" "$(hook)"

age_preview
is "the count of another window is not shown" "" "$(CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS=9 hook)"
wait_for scanned; is "the option changes the window of the scan" "0 9" "$(cut -d' ' -f1,2 "$PREVIEW")"
age_preview
is "with no stale folder there is no message" "" "$(CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS=9 hook)"
wait_for scanned
is "the hook deletes nothing and writes no log" "$BEFORE no-log" "$(snapshot) $(test -e "$LOG" || echo no-log)"

# --- the deletion by hand ------------------------------------------------------------------------
OUT="$(bash "$SCRIPT" </dev/null)"; RC=$?
is "with no terminal it exits 0 and deletes nothing" "0 $BEFORE" "$RC $(snapshot)"
hasnt "nor does it name the flag of a delegated deletion" --approved "$OUT"
in_terminal n
is "a no exits 0, deletes nothing and writes no log" "0 $BEFORE no-log" "$RC $(snapshot) $(test -e "$LOG" || echo no-log)"

EXPECT="$(while IFS= read -r p; do awk -v p="$p" '$0 == p || index($0, p "/") == 1 { next } { print }' <<<"$BEFORE" > "$T/left"; BEFORE="$(cat "$T/left")"; done <<<"$GOES"; grep -v "^$T/main/.git" "$T/left")"
in_terminal yes "$(printf '%q ' "${PLAIN[@]}" "$COMMAND")"
is "a yes exits 0" 0 "$RC"
is "a yes removes the listed folders and nothing else" "$EXPECT" "$(snapshot | grep -v "^$T/main/.git")"
is "the log names each removed folder" "$GOES" "$(sed -n 's/^[^ ]* removed //p' "$LOG" | LC_ALL=C sort)"
has "the log gives the reason of a folder that stays" "kept $ONE/dirty: the git worktree $ONE/dirty/a/b/wt has uncommitted changes" "$(cat "$LOG")"
has "also of a worktree whose main repo was moved" "kept $ONE/lost-wt: the git folder of $ONE/lost-wt cannot be reached" "$(cat "$LOG")"
has "also of a .git link that cannot be reached" "kept $ONE/lost-link: the git folder of $ONE/lost-link cannot be reached" "$(cat "$LOG")"
has "also of a moved worktree" "kept $ONE/moved-wt: the git worktree $ONE/moved-wt is not at the place that its repo names" "$(cat "$LOG")"
WTS="$(git -C "$T/main" worktree list)"
hasnt "a removed worktree is not registered any more" "$ONE/clean-wt" "$WTS"
hasnt "nor is one inside another one" "$ONE/outer-wt" "$WTS"
hasnt "no registration is left without its folder" prunable "$WTS"
has "its branch stays" clean-wt "$(git -C "$T/main" branch)"
is "the deletion removes the stored count" gone "$(test -e "$PREVIEW" || echo gone)"
}

# --- a deletion that the operator delegates, with no terminal -----------------------------------------
part_delegated() {
use_root delegated; build_area; BEFORE="$(snapshot)"
bash "$SCRIPT" --approved 6 </dev/null >/dev/null 2>&1; RC=$?
is "another number exits 2, deletes nothing and writes no log" "2 $BEFORE no-log" "$RC $(snapshot) $(test -e "$LOG" || echo no-log)"
bash "$SCRIPT" --days 9 --approved 1 </dev/null >/dev/null 2>&1; is "an empty list exits 2" 2 "$?"
OUT="$(bash "$SCRIPT" --approved 7 </dev/null)"; RC=$?
is "the number of the list exits 0" 0 "$RC"
is "it prints the list" "$GOES" "$(listed "$OUT")"
is "it logs each removed folder" "$GOES" "$(sed -n 's/^[^ ]* removed //p' "$LOG" | LC_ALL=C sort)"
is "each of them is gone" "" "$(while IFS= read -r p; do if [[ -e "$p" ]]; then echo "$p"; fi; done <<<"$GOES")"
while IFS= read -r p; do there "stays: ${p#"$AREA"/}" "$p"; done <<<"$STAYS"
for p in "$ONE/busy/file" "$ONE/fresh-copy/f" "$ONE/loose.txt" "$ONE/link" "$T/target/file" "$AREA/s/one/other/folder" "$T/outside/.git"; do
  there "stays: ${p#"$T"/}" "$p"
done
}

# --- the edges of a deletion ---------------------------------------------------------------------------
part_edges() {
use_root edges
mkdir -p "$ONE/late" "$ONE/stuck/sub" "$TWO/src"; echo x > "$ONE/late/f"; echo x > "$ONE/stuck/sub/f"; chmod 555 "$ONE/stuck/sub"
git init -q "$TWO"
LINKED="$AREA/s/linked/scratchpad"; mkdir -p "$LINKED/src"; ln -s "$T/absent" "$LINKED/.git"
stale_until_here
DRY="$(bash "$SCRIPT" --dry-run)"
has "a folder of a scratchpad that is a checkout stays" "$TWO/src: its scratchpad is itself a git checkout" "$DRY"
has "also when its .git is a link that cannot be reached" "$LINKED/src: its scratchpad is itself a git checkout" "$DRY"
BEFORE_ANSWER=use_late in_terminal y
there "a folder used after the question stays" "$ONE/late/f"
if [[ "$(id -u)" -ne 0 ]]; then
  is "a folder that cannot be deleted exits 1" 1 "$RC"
  in_terminal y
  is "its reason is logged once" 1 "$(grep -c "kept $ONE/stuck: it could not be deleted" "$LOG")"
fi
rm -f "$LOG"; mkdir "$LOG"; chmod 755 "$ONE/stuck/sub"
stale_until_here
in_terminal y
is "with a log that cannot be written nothing is deleted" "1 x" "$RC $(cat "$ONE/stuck/sub/f")"
}

echo "scratch-cleanup selftest:"
for part in by_hand delegated edges; do
  (trap - EXIT; "part_$part"; echo "$FAILS" > "$ROOT/$part.fails") > "$ROOT/$part.log" 2>&1 &
done
wait
for part in by_hand delegated edges; do
  echo " $part"; cat "$ROOT/$part.log"
  FAILS=$((FAILS + $(cat "$ROOT/$part.fails" 2>/dev/null || echo 1)))
done
if [[ "$FAILS" -gt 0 ]]; then echo "scratch-cleanup selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "scratch-cleanup selftest: all green"
