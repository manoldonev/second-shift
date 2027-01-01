#!/usr/bin/env bash
# Verify the per-reviewer review-context extension surface: every file under a
# consumer repo's .claude/second-shift/review-context/ must be named after a
# reviewer in the EFFECTIVE registry, so a typo'd basename is loud instead of
# silently read by nobody (each reviewer self-loads exactly
# review-context/<its-own-name>.md; there is no dispatch-time slicing).
#
#     effective_registry = plugin_registry (review-lead SKILL.md, plugin root)
#                        − config reviewers.remove
#                        + config reviewers.add
#
# Usage: check-review-context.sh [--at <commit>] [<consumer root>]
#   --at checks the names that this commit has in the folder, and reads none of the folder on disk.
#
# Failure classes (distinct message, non-zero exit):
#   UNKNOWN-REVIEWER-FILE — basename matches no effective-registry reviewer
#   NOT-MARKDOWN          — a non-.md file under review-context/
#
# Root resolution (env overrides win, for hermetic selftests):
#   PLUGIN root    = $SECOND_SHIFT_PLUGIN_ROOT   or  $SCRIPT_DIR/..
#   CONSUMER root  = $1                           or  $SECOND_SHIFT_REPO_ROOT
#                                                 or  dirname of `git rev-parse
#                                                     --git-common-dir` from $PWD
#   config file    = $SECOND_SHIFT_CONFIG        or  <consumer>/.claude/second-shift.config.json
# Missing review-context/ dir = clean (extension surface unused). Missing
# config = empty deltas. Absent jq = registry deltas skipped with a warning
# (plugin panel still enforced).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ROOT="${SECOND_SHIFT_PLUGIN_ROOT:-$SCRIPT_DIR/..}"
SKILL="$PLUGIN_ROOT/skills/review-lead/SKILL.md"

AT="" AT_SET=0
if [ "${1:-}" = --at ]; then
    AT="${2:-}" AT_SET=1
    shift "$(( $# < 2 ? $# : 2 ))"
fi

if [ $# -ge 1 ] && [ -n "$1" ]; then
    CONSUMER_ROOT="$1"
elif [ -n "${SECOND_SHIFT_REPO_ROOT:-}" ]; then
    CONSUMER_ROOT="$SECOND_SHIFT_REPO_ROOT"
else
    CONSUMER_ROOT="$(dirname "$(git rev-parse --git-common-dir 2>/dev/null || echo .)")"
fi

RC_DIR="$CONSUMER_ROOT/.claude/second-shift/review-context"
if [ "$AT_SET" -eq 1 ]; then
    sha="$(git -C "$CONSUMER_ROOT" rev-parse -q --verify "$AT^{commit}" 2>/dev/null)" \
        || { echo "check-review-context: ERROR — the commit '$AT' cannot be read in $CONSUMER_ROOT" >&2; exit 1; }
    git -C "$CONSUMER_ROOT" cat-file -e "$sha:./.claude/second-shift/review-context" 2>/dev/null \
        || { echo "check-review-context: clean (no review-context/ dir at $sha)"; exit 0; }
else
    [ -d "$RC_DIR" ] || { echo "check-review-context: clean (no review-context/ dir)"; exit 0; }
fi

context_files() { # the regular files of the folder, NUL-ended
    local entry
    [ "$AT_SET" -eq 1 ] || { find "$RC_DIR" -maxdepth 1 -type f -print0; return; }
    while IFS= read -r -d '' entry; do
        case "$entry" in 100*) printf '%s\0' "${entry#*$'\t'}" ;; esac
    done < <(git -C "$CONSUMER_ROOT" ls-tree -z "$sha" -- .claude/second-shift/review-context/)
}

[ -f "$SKILL" ] || { echo "check-review-context: ERROR — review-lead SKILL.md not found at $SKILL" >&2; exit 1; }

CONFIG="${SECOND_SHIFT_CONFIG:-$CONSUMER_ROOT/.claude/second-shift.config.json}"
# jq-absence WARN kept here (the shared helper is silent about it) for behavior parity.
if [ -f "$CONFIG" ] && ! command -v jq >/dev/null 2>&1; then
    echo "check-review-context: WARN — jq unavailable; config reviewer deltas not applied" >&2
fi

# Effective registry (plugin panel ± config deltas).
# shellcheck source=_effective-registry.sh
. "$SCRIPT_DIR/_effective-registry.sh"
effective="$(compute_effective_registry "$SKILL" "$CONFIG")" \
    || { echo "check-review-context: ERROR — could not parse the plugin panel from $SKILL" >&2; exit 1; }

errors=()
while IFS= read -r -d '' f; do
    base="$(basename "$f")"
    case "$base" in
        *.md) name="${base%.md}"
              grep -qx "$name" <<< "$effective" \
                  || errors+=("UNKNOWN-REVIEWER-FILE: review-context/$base matches no reviewer in the effective registry (panel ± config deltas) — a typo'd name is read by nobody") ;;
        *)    errors+=("NOT-MARKDOWN: review-context/$base — only <reviewer-name>.md files belong here") ;;
    esac
done < <(context_files)

if [ ${#errors[@]} -gt 0 ]; then
    printf '%s\n' "${errors[@]}" >&2
    exit 1
fi
echo "check-review-context: clean"
