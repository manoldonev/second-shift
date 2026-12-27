#!/usr/bin/env bash
# scratch-cleanup.sh — finds and deletes stale folders in the scratchpads of Claude Code sessions.
#
# USAGE
#   scratch-cleanup.sh --help       the options for a person
#   scratch-cleanup.sh --hook       for the plugin's SessionStart hook only; it reports and never deletes
#
# A folder is stale when, inside the window, no file in it was modified and no folder in it changed.
# EXIT: 0 done, 1 a folder could not be deleted, 2 a usage error, a list that is not the approved one, or
# git, the scratch area or the present time cannot be used.
#
# doctor.sh sources this file for its functions, so nothing may run at the top level but the last line.
set -uo pipefail

DEFAULT_DAYS=7

claude_dir() { printf '%s\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; }
state_dir() { printf '%s\n' "$(claude_dir)/second-shift"; }

physical() { (cd -P -- "$1" 2>/dev/null && pwd -P); }

scratch_base() {
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*) return 1 ;;
    Darwin) printf '%s\n' "${CLAUDE_CODE_TMPDIR:-/private/tmp}" ;;
    *) printf '%s\n' "${CLAUDE_CODE_TMPDIR:-${TMPDIR:-/tmp}}" ;;
  esac
}

# The real path of this user's scratch area. Fails when there is none that can be used.
scratch_area() {
  local base area
  base="$(scratch_base)" || return 1
  area="${base%/}/claude-$(id -u)"
  [[ "$area" == /* && -d "$area" && ! -L "$area" && -O "$area" ]] || return 1
  physical "$area"
}

# The command for a person to paste, for $1 days. It names both folders, because a variable set in Claude
# Code's settings does not reach a terminal.
terminal_command() {
  printf 'CLAUDE_CODE_TMPDIR=%q CLAUDE_CONFIG_DIR=%q bash %q --days %s' "$(scratch_base)" "$(claude_dir)" \
    "$(physical "$(dirname "${BASH_SOURCE[0]}")")/scratch-cleanup.sh" "$1"
}

# Every folder directly inside a session's scratchpad, each ended by a NUL.
scratch_folders() { # $1 the area
  (cd -- "$1" 2>/dev/null && find "$PWD" -mindepth 4 -maxdepth 4 -type d -print0) \
    | while IFS= read -r -d '' folder; do
        if [[ "${folder%/*}" == */scratchpad ]]; then printf '%s\0' "$folder"; fi
      done
}

# fsmonitor would start a process of the repo, and a hidden untracked file must still count as work.
quiet_git() { git -c core.fsmonitor=false -c status.showUntrackedFiles=normal "$@"; }

# The paths of the linked worktrees of the repo at $1. The first entry of git's list is never a linked one.
linked_worktrees() {
  local list
  list="$(quiet_git --git-dir="$1" worktree list --porcelain 2>/dev/null)" || return 1
  sed -n 's/^worktree //p' <<<"$list" | tail -n +2
}

# Sets WHY when the registered worktree at $1, with its git folder $2, must stay.
check_worktree() {
  local status links
  if [[ -e "$2/locked" ]]; then WHY="the git worktree $1 is locked"; return; fi
  if ! status="$(quiet_git -C "$1" status --porcelain --ignore-submodules=none 2>/dev/null)" \
    || ! links="$(quiet_git -C "$1" ls-files --stage 2>/dev/null)"; then
    WHY="git cannot read the status of the git worktree $1"
  elif [[ -n "$status" ]]; then WHY="the git worktree $1 has uncommitted changes"
  # git refuses to remove a worktree of the next two kinds, also when it is clean.
  elif [[ -L "$1/.git" ]]; then WHY="the .git of the git worktree $1 is a link"
  elif [[ -d "$2/modules" ]] || grep -q '^160000 ' <<<"$links"; then WHY="the git worktree $1 has submodules"
  fi
}

# The path that the .git file or .git link in folder $1 names. Fails when it names none.
named_git_folder() {
  local target
  if [[ -f "$1/.git" ]]; then target="$(sed -n '1s/^gitdir: //p' "$1/.git")"
  else target="$(readlink "$1/.git")"; fi
  [[ -n "$target" ]] || return 1
  [[ "$target" == /* ]] || target="$1/$target"
  printf '%s\n' "$target"
}

# Sets WHY when checkout $1 is no registered path of its repo, but no other folder holds the worktree that its
# git folder $2 registers. It is then a moved worktree or the last copy of one, and can hold the only work.
check_unregistered() {
  local place="" other
  if [[ -f "$2/gitdir" ]]; then place="$(<"$2/gitdir")"; fi
  if [[ -n "$place" && "$place" != /* ]]; then place="$2/$place"; fi
  place="${place%/.git}"
  if [[ -n "$place" ]] && other="$(named_git_folder "$place" 2>/dev/null)" && [[ "$(physical "$other")" == "$2" ]]; then return; fi
  WHY="the git worktree $1 is not at the place that its repo names: $place"
}

# Reads the git checkouts in folder $1. Sets HAS_REPO, WORKTREES (the registered ones) and WHY (the reason
# to keep the folder).
inspect_repos() {
  local folder="$1" entry dir gitdir common paths path real target registered
  HAS_REPO=0; WORKTREES=(); WHY=""
  while IFS= read -r -d '' entry; do
    dir="${entry%/*}"
    if [[ "$entry" == */.git && ( -f "$entry" || -L "$entry" ) ]]; then
      target="$(named_git_folder "$dir")" || continue
      # Its repo can be moved or on a volume that is not mounted, so nobody can tell whether it holds work.
      if ! gitdir="$(physical "$target")"; then WHY="the git folder of $dir cannot be reached: $target"; return; fi
      HAS_REPO=1
      [[ -f "$gitdir/commondir" ]] || continue
      if [[ "$dir" == *$'\n'* ]]; then WHY="the path of a git worktree in it has a line break"; return; fi
      common="$(<"$gitdir/commondir")"
      [[ "$common" == /* ]] || common="$gitdir/$common"
      # Asked at the main repo, never at the checkout: a plain copy of a worktree has the same .git file.
      if ! common="$(physical "$common")" || ! paths="$(linked_worktrees "$common")"; then
        WHY="git cannot read the repo of $dir"; return
      fi
      registered=0
      while IFS= read -r path; do
        [[ -n "$path" && "$(physical "$path")" == "$dir" ]] || continue
        registered=1
        check_worktree "$dir" "$gitdir"
        [[ -z "$WHY" ]] || return
        WORKTREES+=("$dir"$'\n'"$common")
      done <<<"$paths"
      if [[ "$registered" -eq 0 ]]; then check_unregistered "$dir" "$gitdir"; fi
      [[ -z "$WHY" ]] || return
    else
      # A bare repo has no .git, so a HEAD beside objects/ and refs/ is read as a repo too.
      gitdir="$dir"
      if [[ "$entry" == */.git ]]; then gitdir="$entry"; fi
      # git's contrib script git-new-workdir makes a .git folder with links into the main repo.
      for path in "$gitdir/objects" "$gitdir/refs"; do
        if [[ -L "$path" && ! -d "$path" ]]; then WHY="the git folder of $dir cannot be reached: $(readlink "$path")"; return; fi
      done
      [[ -f "$gitdir/HEAD" && -d "$gitdir/objects" && -d "$gitdir/refs" ]] || continue
      HAS_REPO=1
      [[ -n "$(ls -A "$gitdir/worktrees" 2>/dev/null)" ]] || continue
      if ! paths="$(linked_worktrees "$gitdir")"; then WHY="git cannot read the worktrees of $gitdir"; return; fi
      while IFS= read -r path; do
        [[ -n "$path" && "$path/" != "$folder/"* ]] || continue
        if ! real="$(physical "$path")"; then WHY="its repo has a git worktree that cannot be reached: $path"; return; fi
        [[ "$real/" != "$folder/"* ]] || continue
        WHY="its repo has a git worktree in another place: $real"; return
      done <<<"$paths"
    fi
  done < <(find "$folder" -mindepth 1 \( -name node_modules -prune \) -o \( -name .git -print0 -prune \) -o \( -name HEAD -type f -print0 \) 2>/dev/null)
}

# Sets VERDICT for folder $1: gone, used, stays (with WHY) or stale (with HAS_REPO and WORKTREES).
judge() {
  local recent rc
  VERDICT=stays; WHY=""; HAS_REPO=0; WORKTREES=()
  # A link that took the folder's place is not the folder.
  if [[ ! -d "$1" || -L "$1" ]]; then VERDICT=gone; return; fi
  # A copy can carry an old modification time, but not an old change time of its folders. The change time of a
  # file is not read, because a hard link made elsewhere moves it.
  recent="$(find "$1" \( \( ! -type d -newer "$CUTOFF" \) -o \( -type d -cnewer "$CUTOFF" \) \) -print -quit 2>/dev/null)"; rc=$?
  if [[ -n "$recent" ]]; then VERDICT=used; return; fi
  if [[ ! -d "$1" ]]; then VERDICT=gone; return; fi
  if [[ "$rc" -ne 0 ]]; then WHY="a part of it cannot be read"; return; fi
  if [[ -e "$1/.keep" || -L "$1/.keep" ]]; then WHY="it has a .keep"; return; fi
  # The folder is then a part of a checkout that can be a registered worktree or still in use.
  if [[ -e "${1%/*}/.git" || -L "${1%/*}/.git" ]]; then WHY="its scratchpad is itself a git checkout"; return; fi
  inspect_repos "$1"
  [[ -n "$WHY" ]] || VERDICT=stale
}

# Prepares a selection over the last $1 days. Sets AREA and CUTOFF, a file whose date is the cutoff.
prepare() {
  local name now at stamp
  git --version >/dev/null 2>&1 || { echo "[scratch-cleanup] git does not run, so nothing is checked" >&2; return 2; }
  # The suites replace `id` and `date` through PATH, so this file calls both by their plain names.
  AREA="$(scratch_area)" || { echo "[scratch-cleanup] no scratch folder of Claude Code that can be used was found" >&2; return 2; }
  for name in $(git rev-parse --local-env-vars 2>/dev/null); do unset "$name"; done
  export GIT_OPTIONAL_LOCKS=0
  now="$(date +%s)"
  [[ "$now" =~ ^[0-9]+$ ]] || { echo "[scratch-cleanup] the present time cannot be read" >&2; return 2; }
  at=$((10#$now - 10#$1 * 86400))
  if [[ "$at" -lt 0 ]]; then at=0; fi
  CUTOFF="$(mktemp "${TMPDIR:-/tmp}/scratch-cleanup.XXXXXX")" || return 2
  trap 'rm -f "$CUTOFF"' EXIT
  stamp="$(TZ=UTC date -r "$at" +%Y%m%d%H%M.%S 2>/dev/null || TZ=UTC date -d "@$at" +%Y%m%d%H%M.%S)" \
    && TZ=UTC touch -t "$stamp" "$CUTOFF" \
    || { echo "[scratch-cleanup] the start of the window cannot be computed" >&2; return 2; }
}

# One line for a path, whatever its name holds.
shown() { printf '%s' "${1//[[:cntrl:]]/?}"; }

# Prints the list for $1 days. Sets STALE, and KEPT and KEPT_WHY.
select_folders() {
  local folder i
  STALE=(); KEPT=(); KEPT_WHY=()
  while IFS= read -r -d '' folder; do
    judge "$folder"
    case "$VERDICT" in
      stale)
        STALE+=("$folder")
        if [[ "$HAS_REPO" -eq 1 ]]; then echo "would delete  $(shown "$folder")  (holds a git repo)"
        else echo "would delete  $(shown "$folder")"; fi ;;
      stays) KEPT+=("$folder"); KEPT_WHY+=("$WHY") ;;
    esac
  done < <(scratch_folders "$AREA")
  for ((i = 0; i < ${#KEPT[@]}; i++)); do echo "stays         $(shown "${KEPT[i]}"): $(shown "${KEPT_WHY[i]}")"; done
  echo "${#STALE[@]} scratch folder(s) without a change for $1 days would go, ${#KEPT[@]} stay"
}

log_line() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" >> "$LOG"; }

# Logs why folder $1 stays, unless its last line in the log says the same.
log_kept() {
  local path line last
  path="$(shown "$1")"; line="kept $path: $(shown "$2")"
  last="$(GONE="removed $path" KEPT_AS="kept $path: " awk '
    { sub(/^[^ ]* /, "") }
    $0 == ENVIRON["GONE"] || index($0, ENVIRON["KEPT_AS"]) == 1 { last = $0 }
    END { print last }' "$LOG")"
  [[ "$last" == "$line" ]] || log_line "$line"
}

# Checks folder $1 again and deletes it. Returns 1 when it could not be deleted.
delete_folder() {
  local pair out
  judge "$1"
  case "$VERDICT" in
    gone | used) return 0 ;;
    stays) log_kept "$1" "$WHY"; return 0 ;;
  esac
  # The longest path first: a worktree inside another one goes before the outer one would take it along.
  while [[ ${#WORKTREES[@]} -gt 0 ]]; do
    local i at=0 rest=()
    for ((i = 1; i < ${#WORKTREES[@]}; i++)); do
      pair="${WORKTREES[i]%%$'\n'*}"; out="${WORKTREES[at]%%$'\n'*}"
      if [[ ${#pair} -gt ${#out} ]]; then at=$i; fi
    done
    pair="${WORKTREES[at]}"
    if ! out="$(quiet_git --git-dir="${pair#*$'\n'}" worktree remove -- "${pair%%$'\n'*}" 2>&1)"; then
      [[ -d "$1" ]] || return 0
      log_kept "$1" "git did not remove the worktree ${pair%%$'\n'*}: ${out%%$'\n'*}"; return 1
    fi
    for ((i = 0; i < ${#WORKTREES[@]}; i++)); do
      if [[ $i -ne $at ]]; then rest+=("${WORKTREES[i]}"); fi
    done
    WORKTREES=(${rest[@]+"${rest[@]}"})
  done
  out="$(rm -rf -- "$1" 2>&1)"
  if [[ -e "$1" ]]; then log_kept "$1" "it could not be deleted: ${out%%$'\n'*}"; return 1; fi
  log_line "removed $(shown "$1")"
}

# Deletes the selected folders and logs those that stay. Returns 1 when one could not be deleted.
delete_selected() {
  local folder i rc=0
  LOG="$(state_dir)/scratch-cleanup.log"
  { mkdir -p "${LOG%/*}" && : >> "$LOG"; } 2>/dev/null \
    || { echo "[scratch-cleanup] $LOG cannot be written, so nothing is deleted" >&2; return 1; }
  for ((i = 0; i < ${#KEPT[@]}; i++)); do log_kept "${KEPT[i]}" "${KEPT_WHY[i]}"; done
  for folder in ${STALE[@]+"${STALE[@]}"}; do
    delete_folder "$folder" || { rc=1; echo "could not delete $(shown "$folder"), see $LOG" >&2; }
  done
  return "$rc"
}

json_text() { local text="${1//\\/\\\\}"; printf '%s' "${text//\"/\\\"}"; }

run_hook() {
  local days="${CLAUDE_PLUGIN_OPTION_SCRATCH_CLEANUP_DAYS:-$DEFAULT_DAYS}" preview found="" window="" day="" command
  [[ "$days" =~ ^[0-9]{1,9}$ && $((10#$days)) -gt 0 ]] || return 0
  days=$((10#$days))
  [[ "${CLAUDE_CODE_SESSION_ATTENDED:-}" != 0 ]] || return 0
  preview="$(state_dir)/scratch-cleanup.preview"
  [[ -z "$(find "$preview" -mmin -1440 2>/dev/null)" ]] || return 0
  if [[ -f "$preview" ]]; then read -r found window day < "$preview"; fi
  # Emptied before the scan: the new date keeps a second session silent, and a scan that dies leaves no old count.
  { mkdir -p "${preview%/*}" && : > "$preview"; } 2>/dev/null || return 0
  (
    trap '' HUP
    prepare "$days" && select_folders "$days" \
      && echo "${#STALE[@]} $days $(date +%Y-%m-%d)" > "$preview.$$" && mv -f "$preview.$$" "$preview"
  ) </dev/null >/dev/null 2>&1 &
  [[ "$found" =~ ^[1-9][0-9]*$ && "$window" == "$days" ]] || return 0
  command="$(terminal_command "$days")"
  printf '{"systemMessage":"%s"}\n' "$(json_text "second-shift: $found scratch folder(s) of Claude Code sessions had no change for $days days (counted on $day). The option scratch_cleanup_days in /config sets the days, and 0 turns this message off. To see the list and then choose, run in a terminal: $command")"
}

run_by_hand() { # $1 days, $2 1 for a dry run, $3 the approved number of folders, 0 for none
  local answer="" rc=0
  prepare "$1" || return 2
  select_folders "$1"
  if [[ "$3" -gt 0 ]]; then
    if [[ ${#STALE[@]} -ne "$3" ]]; then
      echo "[scratch-cleanup] this list is not the approved one: $3 folder(s) were approved, ${#STALE[@]} would go. Nothing was deleted." >&2
      return 2
    fi
  else
    if [[ "$2" -eq 1 || ${#STALE[@]} -eq 0 ]]; then return 0; fi
    if [[ ! -t 0 ]]; then echo "Nothing was deleted. To delete these folders, run this command in a terminal."; return 0; fi
    echo "A git clone goes with its uncommitted work. To keep a folder, put a file named .keep in it."
    printf 'Delete the listed folders? [y/N] '
    read -r answer || true
    if [[ "$answer" != y && "$answer" != yes ]]; then echo "Nothing was deleted."; return 0; fi
  fi
  delete_selected || rc=1
  rm -f "$(state_dir)/scratch-cleanup.preview"
  if [[ "$rc" -eq 0 ]]; then echo "Done. The log is $LOG"; fi
  return "$rc"
}

usage() {
  cat <<'EOF'
usage: scratch-cleanup.sh [--dry-run] [--days <n>] [--approved <n>]
Lists the folders in Claude Code's session scratchpads that had no change, asks, and deletes them after y or yes.
  --dry-run       print the list and delete nothing
  --days <n>      the days without a change, a whole number of 1 or more; the default is 7
  --approved <n>  for a session: delete without the question, only when exactly n folders would go.
                  Show the operator the list first. Pass this only when the operator then says to delete
                  those folders, with n the number of folders in the list that they saw.
EOF
}

main() {
  local days="$DEFAULT_DAYS" dry=0 approved=0
  if [[ "${1:-}" == --hook ]]; then run_hook; exit 0; fi
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run) dry=1; shift ;;
      --days)
        [[ "${2:-}" =~ ^[0-9]{1,9}$ && $((10#$2)) -gt 0 ]] || { echo "[scratch-cleanup] --days needs a whole number of 1 or more" >&2; exit 2; }
        days=$((10#$2)); shift 2 ;;
      --approved)
        [[ "${2:-}" =~ ^[0-9]{1,9}$ && $((10#$2)) -gt 0 ]] || { echo "[scratch-cleanup] the approved number must be a whole number of 1 or more" >&2; exit 2; }
        approved=$((10#$2)); shift 2 ;;
      -h | --help) usage; exit 0 ;;
      *) echo "[scratch-cleanup] unknown argument: $1 (try --help)" >&2; exit 2 ;;
    esac
  done
  if [[ "$dry" -eq 1 && "$approved" -gt 0 ]]; then echo "[scratch-cleanup] a dry run takes no approved number" >&2; exit 2; fi
  run_by_hand "$days" "$dry" "$approved"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi
