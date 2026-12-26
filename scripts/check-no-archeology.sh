#!/usr/bin/env bash
# check-no-archeology.sh — fails when a branch adds a line with an issue number (#N), an AC id (AC-n)
# or a decision id (D-n) to a script, a workflow file, a top-level doc, a plugin's markdown, a schema
# or a workflow template. Tests, evals, examples and fixtures are not read. An example id is red like
# any other: write a placeholder.
#
# Usage: check-no-archeology.sh [base-ref]     (default: origin/main)
# Exit 0 = no added line carries an id; 1 = one does; 2 = the base or the diff cannot be read.
set -uo pipefail

BASE="${1:-origin/main}"
TOP="$(git rev-parse --show-toplevel)" && cd "$TOP" || { echo "[no-archeology] not in a git repo" >&2; exit 2; }
MERGE_BASE="$(git merge-base "$BASE" HEAD)" || { echo "[no-archeology] cannot resolve the merge base of $BASE and HEAD" >&2; exit 2; }
DIFF="$(git -c core.quotePath=false diff -M -U0 --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ "$MERGE_BASE" --)" \
  || { echo "[no-archeology] cannot read the diff from $MERGE_BASE" >&2; exit 2; }

SCOPE='\.(sh|mjs|py)$|^\.github/workflows/[^/]+$|^docs/[^/]+\.md$|^plugins/.*\.md$|^schema/[^/]+\.json$|^plugins/(.*/)?templates/.*\.yml$'
SKIP='-selftest\.(sh|mjs)$|-selftest-lib\.sh$|(^|/)(tests|evals|examples|fixtures|[^/]*-fixtures)/'
# `{` and `$` before the hash are bash's ${#1} and $#, `&` is an HTML entity; a letter after the
# digits is a hex color.
HIT='(^|[^[:alnum:]&{$])#[0-9]+([^[:alnum:]]|$)|(^|[^[:alnum:]])AC-[0-9]+|(^|[^[:alnum:]-])D-[0-9]+'

# `left` counts the added lines still to come in a hunk, so an added line that starts with "++ " is
# not read as a file header.
HITS="$(SCOPE="$SCOPE" SKIP="$SKIP" HIT="$HIT" LC_ALL=C awk '
  !left && /^\+\+\+ / { file = substr($0, 7); sub(/\t$/, "", file); read = file ~ ENVIRON["SCOPE"] && file !~ ENVIRON["SKIP"] }
  /^@@ / { split($3, at, ","); line = substr(at[1], 2) + 0; left = ($3 ~ /,/) ? at[2] + 0 : 1; next }
  left && /^\+/ { text = substr($0, 2); if (read && text ~ ENVIRON["HIT"]) print file ":" line ": " text; line++; left-- }
' <<<"$DIFF")" || { echo "[no-archeology] cannot scan the diff" >&2; exit 2; }

[[ -z "$HITS" ]] && exit 0
printf '%s\n' "$HITS"
echo "[no-archeology] remove the id from each line above: the PR body is the one link to the ticket. In an example, write a placeholder such as AC-n or D-n."
exit 1
