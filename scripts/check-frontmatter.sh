#!/usr/bin/env bash
# check-frontmatter.sh — every plugin skill and agent carries frontmatter Claude Code reads whole.
#
# WHY THIS EXISTS. An unquoted `description:` value that contains ` #` or `: ` is not the string it
# looks like: ` #` starts a YAML comment, and `: ` opens a mapping that a lenient parser cuts at. The
# skill listing then shows a description truncated mid-sentence, and description routing reads
# the stub. Eight descriptions shipped that way before this guard.
#
# WHAT COUNTS AS A VIOLATION.
#   (1) a plain (unquoted, non-block) `description:` value containing ` #` or `: `;
#   (2) a `name:` that differs from the skill's directory or the agent's file name;
#   (3) an agent `skills:` name that is no skill under plugins/, or one that sets `disable-model-invocation: true`.
#       Claude Code skips such a skill with no error, and the agent works without its rules. Only the
#       comma form (`skills: a, b`) is read; any other form is refused rather than passed unread.
#   (4) an agent `permissionMode:`, with any value. Claude Code ignores the field in an agent that a plugin ships.
# Scanned: plugins/*/skills/*/SKILL.md and plugins/*/agents/*.md — test fixtures sit deeper and
# are not scanned.
#
# ZERO FILES IS A FAILURE (rc 2): a scan of nothing is a moved root, not a clean tree.
#
# Usage: check-frontmatter.sh [root]   (root defaults to the repo root; the selftest passes a fixture tree)
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${1:-$(cd "$SCRIPT_DIR/.." && pwd)}"

frontmatter() { awk 'NR == 1 && /^---[ \t]*$/ { i = 1; next } i && /^---[ \t]*$/ { exit } i' "$1"; }
preload_problem() { # preload_problem <skill name> -> why Claude Code would not preload it; nothing when it would
  local s why="is no skill under plugins/"
  for s in "$ROOT"/plugins/*/skills/"$1"/SKILL.md; do
    [ -f "$s" ] || continue
    if grep -qE "^disable-model-invocation:[[:blank:]]*[\"']?true" <<<"$(frontmatter "$s")"; then why="sets disable-model-invocation: true"; else return 0; fi
  done
  printf '%s' "$why"
}

n=0; bad=0
for f in "$ROOT"/plugins/*/skills/*/SKILL.md "$ROOT"/plugins/*/agents/*.md; do
  [ -f "$f" ] || continue
  n=$((n+1)); rel="${f#"$ROOT"/}"
  case "$f" in */SKILL.md) want="$(basename "$(dirname "$f")")" ;; *) want="$(basename "$f" .md)" ;; esac
  fm="$(frontmatter "$f")"
  name="$(printf '%s\n' "$fm" | sed -n 's/^name:[[:blank:]]*//p' | head -n 1)"
  desc="$(printf '%s\n' "$fm" | sed -n 's/^description:[[:blank:]]*//p' | head -n 1)"
  [ "$name" = "$want" ] || { echo "$rel: name '$name' does not match '$want'"; bad=1; }
  case "$desc" in
    \"*|\'*|\|*|\>*) : ;;
    *" #"*|*": "*) echo "$rel: unquoted description contains ' #' or ': ' — YAML cuts it there; quote it"; bad=1 ;;
  esac
  case "$f" in */SKILL.md) continue ;; esac
  if grep -qE '^permissionMode[[:blank:]]*:' <<<"$fm"; then
    echo "$rel: permissionMode: Claude Code ignores this field in an agent that a plugin ships — remove the line"; bad=1
  fi
  grep -q '^skills:' <<<"$fm" || continue
  skills="$(printf '%s\n' "$fm" | sed -n 's/^skills:[[:blank:]]*//p' | head -n 1)"
  if ! [[ "$skills" =~ ^[A-Za-z0-9_-]+([[:blank:]]*,[[:blank:]]*[A-Za-z0-9_-]+)*[[:blank:]]*$ ]]; then
    echo "$rel: skills: '$skills' is not the comma form 'skills: a, b'"; bad=1; continue
  fi
  for s in ${skills//,/ }; do
    why="$(preload_problem "$s")"
    [ -z "$why" ] || { echo "$rel: skills: names '$s', which $why — Claude Code would skip it with no error"; bad=1; }
  done
done
[ "$n" -gt 0 ] || { echo "check-frontmatter: no skill or agent files under $ROOT/plugins — wrong root?"; exit 2; }
[ "$bad" -eq 0 ] && echo "check-frontmatter: $n files ok"
exit "$bad"
