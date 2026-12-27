#!/usr/bin/env bash
# selftest-guard.sh — keeps a suite that runs scratch-cleanup.sh inside its fixture, also when the script
# under test is broken. Sourced by scratch-cleanup-selftest.sh and doctor-selftest.sh; no part of the script.
#
# USAGE
#   source selftest-guard.sh; guard_install <fixture root>
#   guard_move_time <seconds>    `date +%s` prints the real time plus <seconds> from now on
#   guard_clean                  fails and names the paths when a deletion outside the fixture was refused
#
# It puts stand-in commands first in PATH. Put nothing before them: to replace git, write the path of the
# replacement to $GUARD_BIN/git.real.
#   id -u                 prints a name that no account has, so `claude-<id -u>` names no real scratch area.
#   date +%s              prints the content of $GUARD_BIN/now when that file exists.
#   rm, git worktree remove
#                         refuse a path whose real place is outside the fixture root, delete nothing and
#                         write the path to <fixture root>/guard-escapes.
# Every other call goes to the real command.

guard_install() {
  local root bin name real
  root="$(cd -P -- "$1" 2>/dev/null && pwd -P)" || { echo "[selftest-guard] no fixture root: $1" >&2; exit 1; }
  bin="$root/guard-bin"
  mkdir -p "$bin" || exit 1
  for name in date id rm git; do
    real="$(PATH="${PATH#"$bin":}" command -v "$name")" || { echo "[selftest-guard] no $name" >&2; exit 1; }
    printf '%s\n' "$real" > "$bin/$name.real"
  done
  printf '%s\n' "$root" > "$bin/root"

  cat > "$bin/guard-inside" <<'GUARD'
# guard_inside <path> [follow]: 0 when the real place of the path is the fixture root or inside it. A link is
# judged by its own place, but by its target with `follow` or a slash at the end.
guard_inside() {
  local bin root path="$1" dir place=""
  bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"; root="$(cat "$bin/root")"
  case "$path" in /*) ;; *) path="$PWD/$path" ;; esac
  if [ -d "$path" ] && { [ "${2:-}" = follow ] || [ "${path%/}" != "$path" ]; }; then
    place="$(cd -P -- "$path" 2>/dev/null && pwd -P)" || place=""
  else
    path="${path%/}"; dir="${path%/*}"
    dir="$(cd -P -- "${dir:-/}" 2>/dev/null && pwd -P)" && place="$dir/${path##*/}"
  fi
  case "$place" in "$root" | "$root"/*) return 0 ;; esac
  printf '%s\n' "$1" >> "$root/guard-escapes"
  echo "[selftest-guard] refused outside the fixture: $1" >&2
  return 1
}
GUARD

  cat > "$bin/date" <<'GUARD'
#!/bin/bash
bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
if [ "$#" -eq 1 ] && [ "$1" = +%s ] && [ -e "$bin/now" ]; then cat "$bin/now"; exit 0; fi
exec "$(cat "$bin/date.real")" "$@"
GUARD

  cat > "$bin/id" <<'GUARD'
#!/bin/bash
bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
if [ "$#" -eq 1 ] && [ "$1" = -u ]; then echo selftest-no-account; exit 0; fi
exec "$(cat "$bin/id.real")" "$@"
GUARD

  cat > "$bin/rm" <<'GUARD'
#!/bin/bash
bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
. "$bin/guard-inside"
opts=1
for arg in "$@"; do
  if [ "$opts" -eq 1 ]; then
    case "$arg" in --) opts=0; continue ;; -*) continue ;; esac
  fi
  guard_inside "$arg" || exit 1
done
exec "$(cat "$bin/rm.real")" "$@"
GUARD

  cat > "$bin/git" <<'GUARD'
#!/bin/bash
bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
. "$bin/guard-inside"
worktree=0; remove=0
for arg in "$@"; do
  if [ "$remove" -eq 1 ]; then
    case "$arg" in -*) ;; *) guard_inside "$arg" follow || exit 1 ;; esac
  fi
  case "$arg" in worktree) worktree=1 ;; remove) if [ "$worktree" -eq 1 ]; then remove=1; fi ;; esac
done
exec "$(cat "$bin/git.real")" "$@"
GUARD

  chmod +x "$bin/date" "$bin/id" "$bin/rm" "$bin/git"
  GUARD_BIN="$bin"
  export PATH="$bin:$PATH"
  for name in date id rm git; do
    [[ "$(command -v "$name")" == "$bin/$name" ]] || { echo "[selftest-guard] $name is not the stand-in" >&2; exit 1; }
  done
}

guard_move_time() { echo "$(($("$(cat "$GUARD_BIN/date.real")" +%s) + $1))" > "$GUARD_BIN/now"; }

guard_clean() {
  [[ -e "${GUARD_BIN%/*}/guard-escapes" ]] || return 0
  echo "[selftest-guard] a deletion outside the fixture was refused:" >&2
  cat "${GUARD_BIN%/*}/guard-escapes" >&2
  return 1
}
