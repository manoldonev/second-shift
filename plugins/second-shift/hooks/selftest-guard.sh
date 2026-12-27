#!/usr/bin/env bash
# selftest-guard.sh — keeps a suite that runs scratch-cleanup.sh inside its fixture, also when the script
# under test is broken. Sourced by scratch-cleanup-selftest.sh and doctor-selftest.sh; no part of the script.
#
# USAGE
#   source selftest-guard.sh; guard_install <fixture root>
#
# It puts stand-in commands first in PATH:
#   id -u                 prints a name that no account has, so `claude-<id -u>` names no real scratch area.
#   rm, git worktree remove
#                         refuse a path whose real place is outside the fixture root, delete nothing and
#                         write the path to <fixture root>/guard-escapes.
# Every other call goes to the real command.

guard_install() {
  local root bin name real
  root="$(cd -P -- "$1" 2>/dev/null && pwd -P)" || { echo "[selftest-guard] no fixture root: $1" >&2; exit 1; }
  bin="$root/guard-bin"
  mkdir -p "$bin" || exit 1
  for name in id rm git; do
    real="$(PATH="${PATH#"$bin":}" command -v "$name")" || { echo "[selftest-guard] no $name" >&2; exit 1; }
    printf '%s\n' "$real" > "$bin/$name.real"
  done
  printf '%s\n' "$root" > "$bin/root"

  cat > "$bin/guard-inside" <<'GUARD'
# guard_inside <path>: 0 when the real place of the path is the fixture root or inside it.
guard_inside() {
  local bin root path="$1" dir base
  bin="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"; root="$(cat "$bin/root")"
  case "$path" in /*) ;; *) path="$PWD/$path" ;; esac
  path="${path%/}"; dir="${path%/*}"; base="${path##*/}"
  dir="$(cd -P -- "${dir:-/}" 2>/dev/null && pwd -P)" || dir=""
  case "$dir/$base" in "$root" | "$root"/*) return 0 ;; esac
  printf '%s\n' "$1" >> "$root/guard-escapes"
  echo "[selftest-guard] refused outside the fixture: $1" >&2
  return 1
}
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
worktree=0; remove=0; last=""
for arg in "$@"; do
  case "$arg" in worktree) worktree=1 ;; remove) [ "$worktree" -eq 1 ] && remove=1 ;; esac
  last="$arg"
done
if [ "$remove" -eq 1 ]; then guard_inside "$last" || exit 1; fi
exec "$(cat "$bin/git.real")" "$@"
GUARD

  chmod +x "$bin/id" "$bin/rm" "$bin/git"
  export PATH="$bin:$PATH"
  for name in id rm git; do
    [[ "$(command -v "$name")" == "$bin/$name" ]] || { echo "[selftest-guard] $name is not the stand-in" >&2; exit 1; }
  done
}
