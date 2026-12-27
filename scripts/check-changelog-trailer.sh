#!/usr/bin/env bash
# check-changelog-trailer.sh — PR-time guard: a plugins/** PR must carry changelog intent, and each
# 'Migration:' must fit the table on the release page.
#
# The GitHub release's notes are derived from 'Changelog:' commit trailers (grep-anywhere in the
# squashed body — this repo's squash prefill is COMMIT_MESSAGES, so branch commit bodies
# survive the merge by default). A PR that touches plugins/** must have at least one commit
# whose body carries a 'Changelog:' line — either prose for the release notes, or the
# explicit opt-out 'Changelog: none'. No trailer at all -> the change is missing under What is new,
# which is exactly the failure this gate makes loud. Every commit is read, because the squash keeps
# every message. scripts/changelog-lib.sh holds the form.
#
# ci.yml runs this on pull_request only, and skips it on the release branch
# (github.head_ref == 'release/next').
#
# Usage: check-changelog-trailer.sh <base-ref>   (e.g. origin/main)
# Exit 0 = trailer present and each migration has the form, or no plugins/** change; 1 = missing, or
# a migration is refused; 2 = usage error.
set -uo pipefail

# shellcheck source=scripts/changelog-lib.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/changelog-lib.sh" || exit 2

cd "$(git rev-parse --show-toplevel)" || { echo "not in a git repo" >&2; exit 2; }

BASE="${1:?usage: check-changelog-trailer.sh <base-ref>}"
MERGE_BASE="$(git merge-base "$BASE" HEAD 2>/dev/null)" || { echo "[changelog-trailer] cannot resolve merge-base of $BASE and HEAD" >&2; exit 2; }

if git diff --quiet "$MERGE_BASE"..HEAD -- 'plugins/' 2>/dev/null; then
  echo "[changelog-trailer] no plugins/** change — trailer not required."
  exit 0
fi

present=false
refused=""
for sha in $(git log --reverse --format=%H "$MERGE_BASE..HEAD"); do
  message="$(git log -1 --format=%B "$sha" | read_changelog)" \
    || { echo "[changelog-trailer] cannot read the message of $sha" >&2; exit 2; }
  [[ "$(jq .trailer <<<"$message")" == true ]] && present=true
  lines="$(jq -r '
    (.migrations[] | select(.kind == "other") | .text
      | "    Migration: \(.)\n      ^ " + (if . == "" then "no text" elif length > 200 then "\(length) characters, the limit is 200" else "another form" end)),
    (.outside[] | "    Migration: \(.)\n      ^ not in a Changelog: block. Indent it under the Changelog: line, with no blank line between.")' <<<"$message")"
  [[ -z "$lines" ]] || refused="$refused  $(git log -1 --format='%h %s' "$sha")"$'\n'"$lines"$'\n'
done

if [[ "$present" == true && -z "$refused" ]]; then
  echo "[changelog-trailer] OK — a 'Changelog:' trailer is present, and each migration has the form."
  exit 0
fi

if [[ "$present" == false ]]; then
  echo "[changelog-trailer] ✗ This PR touches plugins/** but no commit carries a 'Changelog:' trailer." >&2
fi
if [[ -n "$refused" ]]; then
  printf "[changelog-trailer] ✗ Each 'Migration:' is a row of a table on the release page. These do not fit:\n%s" "$refused" >&2
fi
cat >&2 <<'EOF'
[changelog-trailer]   A correct example, in a commit body:
Changelog: config-lint now refuses a plain string in lanes[].
  Migration: if you have `"npm ci"` in lanes[] -> write
  `{"name":"install","commands":["npm ci"]}`.
[changelog-trailer]   One 'Migration: if you <case> -> <action>' for each case, at most 200 characters.
[changelog-trailer]   'Migration: none' when nobody has to act. 'Changelog: none' when no user notices the change.
[changelog-trailer]   Last commit: git commit --amend. Older commit: git rebase -i --keep-base <base-ref>, and mark it 'reword'.
EOF
exit 1
