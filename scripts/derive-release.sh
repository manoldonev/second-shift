#!/usr/bin/env bash
# derive-release.sh — derive the release version, the release notes and the release PR body
# from conventional commits + changed paths since the last release tag.
#
# The single source of release derivation: the release-PR workflow
# (.github/workflows/release-pr.yml) and the publish workflow
# (.github/workflows/release-publish.yml) are thin shells around this script.
# Deterministic bash+git+jq only (model-free CI); bash-3.2-safe (no mapfile, no
# associative arrays). Covered by scripts/derive-release-selftest.sh.
#
# Modes:
#   derive-release.sh manifest        JSON manifest of the derivation to stdout
#   derive-release.sh apply           write the release version into every plugin.json and
#                                     marketplace.json + pinned-ref doc example, delete the
#                                     finished records in docs/plans/, then print the release
#                                     PR body (markdown) to stdout.
#                                     Prints "NOTHING_TO_RELEASE" and exits 0 when no plugin
#                                     changed since the last tag.
#   derive-release.sh release-notes   the GitHub Release body (What to do, Upgrade, What is new,
#                                     All changes)
#
# Derivation rules:
#   - Commit list: <last-tag>..HEAD, excluding subjects matching '^release: ' (the release
#     PR's own squash commits are never counted — explicit, not incidental to tag position).
#   - Changed plugins per commit: from paths under plugins/<name>/, never the commit scope. A
#     commit that touches no plugin counts for nothing.
#   - Level: a breaking commit ('!' type suffix or a 'BREAKING CHANGE:' body line) -> major,
#     feat -> minor, else patch. Release level = max across the commits, applied to the previous
#     marketplace version. Every plugin takes that version, changed or not.
#   - A plugin released at the tag with no manifest now is removed: its commits count. A plugin added
#     and removed since the tag counts as no change.
#   - scripts/changelog-lib.sh reads the 'Changelog:', 'Migration:' and 'BREAKING CHANGE:' text.
#   - What to do: a table row for each migration in the 'if you <case> -> <action>' form. A migration
#     in another form, and the footer of a commit without a migration, are bullets under the table.
#   - What is new: the first sentence of the first entry of a commit that is not 'none' as a whole,
#     so 'none of the exported helpers changed' still counts.
#
# shellcheck disable=SC2016  # jq programs and markdown backticks in single quotes
set -uo pipefail

# shellcheck source=scripts/changelog-lib.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/changelog-lib.sh" || exit 2

cd "$(git rev-parse --show-toplevel)" || { echo "not in a git repo" >&2; exit 2; }

MODE="${1:-manifest}"
shift $(( $# > 0 ? 1 : 0 ))

LAST_TAG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) LAST_TAG="${2:?--tag requires a value}"; shift 2 ;;
    *) echo "derive-release: unknown arg $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$LAST_TAG" ]]; then
  LAST_TAG="$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)"
fi
if [[ -z "$LAST_TAG" ]]; then
  echo "derive-release: no release tag found (first release must be cut manually)" >&2
  exit 2
fi

MARKETPLACE=".claude-plugin/marketplace.json"
PIN_EXAMPLE_DOC="docs/onboarding.md"
RECORDS_DIR="docs/plans"

PREV_VERSION="$(git show "$LAST_TAG:$MARKETPLACE" 2>/dev/null | jq -r '.metadata.version // empty')"
[[ -n "$PREV_VERSION" ]] || { echo "derive-release: cannot read metadata.version at $LAST_TAG" >&2; exit 2; }

SCRATCH="$(mktemp -d -t derive-release.XXXXXX)"
trap 'rm -rf "$SCRATCH"' EXIT

bump_ver() { # bump_ver <x.y.z> <level 1|2|3>
  local a b c
  IFS=. read -r a b c <<EOF
$1
EOF
  case "$2" in
    3) echo "$((a + 1)).0.0" ;;
    2) echo "$a.$((b + 1)).0" ;;
    *) echo "$a.$b.$((c + 1))" ;;
  esac
}

level_name() { case "$1" in 3) echo major ;; 2) echo minor ;; *) echo patch ;; esac; }

# ---------- commit scan ----------

plugin_known() { # plugin_known <name> -> 0 if it has a manifest now or had one at the tag
  local m="plugins/$1/.claude-plugin/plugin.json"
  [[ -f "$m" ]] || git cat-file -e "$LAST_TAG:$m" 2>/dev/null
}

RELEASE_LEVEL=1
COMMITS="$SCRATCH/commits.jsonl"
: > "$COMMITS"
for sha in $(git log --reverse --format=%H "$LAST_TAG..HEAD"); do
  subject="$(git log -1 --format=%s "$sha")"
  case "$subject" in "release: "*) continue ;; esac

  plugins="$(git show --name-only --format= "$sha" | sed -n 's|^plugins/\([^/]*\)/.*|\1|p' | sort -u \
    | while IFS= read -r p; do plugin_known "$p" && printf '%s ' "$p"; done)"
  plugins="${plugins% }"
  [[ -n "$plugins" ]] || continue

  body="$(git log -1 --format=%b "$sha")"

  level=1
  grep -qE '^feat(\([^)]*\))?:' <<<"$subject" && level=2
  if grep -qE '^[a-z]+(\([^)]*\))?!:' <<<"$subject" || grep -qE '^BREAKING CHANGE:' <<<"$body"; then level=3; fi
  (( level > RELEASE_LEVEL )) && RELEASE_LEVEL=$level

  pr="$(printf '%s' "$subject" | grep -oE '\(#[0-9]+\)[[:space:]]*$' | grep -oE '[0-9]+' || true)"

  printf '%s\n' "$body" | read_changelog \
    | jq -c --arg sha "$sha" --arg subj "$subject" --arg pr "$pr" --arg plugs "$plugins" --arg lvl "$(level_name "$level")" \
      '{sha: $sha, subject: $subj, prNumber: (if $pr == "" then null else ($pr | tonumber) end),
        plugins: ($plugs | split(" ")), level: $lvl, changelog: .entries, migrations,
        breaking: (if .footer == "" then null else .footer end), noTrailer: (.trailer | not)}' >> "$COMMITS" \
    || { echo "derive-release: cannot read the message of $sha" >&2; exit 1; }
done

if [[ ! -s "$COMMITS" ]]; then
  if [[ "$MODE" == "apply" ]]; then echo "NOTHING_TO_RELEASE"; exit 0; fi
  if [[ "$MODE" == "manifest" ]]; then
    jq -n --arg tag "$LAST_TAG" --arg prev "$PREV_VERSION" \
      '{previousTag: $tag, previousVersion: $prev, releaseVersion: null, plugins: [], prs: []}'
    exit 0
  fi
fi

RELEASE_VERSION="$(bump_ver "$PREV_VERSION" "$RELEASE_LEVEL")"

# ---------- manifest mode ----------

if [[ "$MODE" == "manifest" ]]; then
  jq -s --arg tag "$LAST_TAG" --arg prev "$PREV_VERSION" --arg rel "$RELEASE_VERSION" \
    '{previousTag: $tag, previousVersion: $prev, releaseVersion: $rel,
      plugins: ([.[].plugins[]] | unique), prs: map(del(.migrations))}' "$COMMITS"
  exit
fi

# ---------- shared rendering (apply + release-notes) ----------

# GitHub drops an unknown tag such as <issue> outside a code span. In a table a pipe ends the cell,
# also inside a code span.
RENDER_JQ='
def text: gsub("(?<code>(?<ticks>`+)(?!`).*?(?<!`)\\k<ticks>(?!`))|<"; .code // "&lt;");
def cell: text | gsub("\\\\?\\|"; "\\|");
def capital: if test("^[a-z]+[,.;:!?]?( |$)") then (.[:1] | ascii_upcase) + .[1:] else . end;
def ref: if .prNumber then " (#\(.prNumber))" else "" end;
def acts: .migrations | map(select(.kind != "none" and .text != ""));

def what_to_do:
  (reduce (.[] | acts[] | select(.kind == "row") | "| \(.case | cell) | \(.action | capital | cell) |") as $row
    ([]; if any(.[]; . == $row) then . else . + [$row] end)) as $rows
  | [.[] | ref as $ref
      | (if acts == [] then .breaking // empty else acts[] | select(.kind == "other") | .text end)
      | "- \(capital | text)\($ref)"] as $notes
  | (if $rows == [] then empty else "| If you… | Do this |", "| --- | --- |", $rows[] end),
    (if $rows != [] and $notes != [] then "" else empty end),
    (if $notes == [] then empty else "Read these notes too:", "", $notes[] end),
    (if $rows == [] and $notes == [] then "Nothing to do." else empty end);

def what_is_new:
  [.[] | ref as $ref | first(.changelog[] | select(is_none | not))
    | (capture("^(?<sentence>.*?[.!?]) ").sentence // .) | "- \(capital | text)\($ref)"]
  | if . == [] then "Nothing that a user notices." else .[] end;

def all_changes:
  "<details>", "<summary>\(length) change\(if length == 1 then "" else "s" end)</summary>", "",
  (.[] | "- " + (.subject | sub("\\s*\\(#[0-9]+\\)\\s*$"; "") | sub("^[a-z]+(\\([^)]*\\))?!?:\\s*"; "") | capital | text)
    + (if .level == "major" then " **(breaking)**" else "" end) + ref),
  "", "</details>";
'
render() { # render <part>
  jq -rs "$CHANGELOG_JQ $RENDER_JQ $1" "$COMMITS" || { echo "derive-release: cannot render $1" >&2; exit 1; }
}

# ---------- release-notes mode ----------

if [[ "$MODE" == "release-notes" ]]; then
  printf '## What to do\n\n'
  render what_to_do
  cat <<EOF

## Upgrade

- **Your repo follows \`stable\`:** nothing to do. The plugins update in the background. In an open session, run \`/reload-plugins\`.
- **Your repo pins a release:** in one PR, set the \`ref\` in \`.claude/settings.json\` and \`.claude/second-shift.lock.json\` to \`v$RELEASE_VERSION\`. Then run \`claude plugin marketplace update second-shift\` and reinstall the plugins that your repo uses.

## What is new

EOF
  render what_is_new
  printf '\n## All changes\n\n'
  render all_changes
  exit 0
fi

# ---------- apply mode ----------

if [[ "$MODE" != "apply" ]]; then
  echo "derive-release: unknown mode '$MODE' (manifest|apply|release-notes)" >&2
  exit 2
fi

# 1. The release version, in every plugin and in the marketplace.
tmp="$SCRATCH/manifest.json"
for manifest in plugins/*/.claude-plugin/plugin.json; do
  [[ -f "$manifest" ]] || continue
  jq --arg v "$RELEASE_VERSION" '.version = $v' "$manifest" > "$tmp" && cat "$tmp" > "$manifest"
done
jq --arg v "$RELEASE_VERSION" '.metadata.version = $v' "$MARKETPLACE" > "$tmp" && cat "$tmp" > "$MARKETPLACE"

# 2. Pinned-ref doc example (the single pin site — docs/onboarding.md).
if [[ -f "$PIN_EXAMPLE_DOC" ]]; then
  sed -E "s|(\"ref\":[[:space:]]*\")v[0-9]+\.[0-9]+\.[0-9]+(\")|\1v$RELEASE_VERSION\2|" "$PIN_EXAMPLE_DOC" > "$SCRATCH/pin.doc" \
    && cat "$SCRATCH/pin.doc" > "$PIN_EXAMPLE_DOC"
fi

# 3. Finished records: main holds only those of merged tickets. docs/plans/README.md says how to find one again.
git ls-files -z -- ":(glob)$RECORDS_DIR/*-decisions.md" ":(glob)$RECORDS_DIR/*-plan.md" > "$SCRATCH/records" \
  || { echo "derive-release: cannot list the records in $RECORDS_DIR" >&2; exit 1; }
while IFS= read -r -d '' record; do
  rm -f -- "$record" || { echo "derive-release: cannot delete $record" >&2; exit 1; }
done < "$SCRATCH/records"

# 4. Release PR body to stdout.
printf '# release: v%s\n\n' "$RELEASE_VERSION"
printf 'Derived from `%s..HEAD` by `scripts/derive-release.sh` (re-derived on every push to main; this branch is bot-owned and force-pushed — land human edits after the last feature merge).\n\n' "$LAST_TAG"
printf 'Every plugin and the marketplace: %s → **%s** (%s).\n' "$PREV_VERSION" "$RELEASE_VERSION" "$(level_name "$RELEASE_LEVEL")"
printf '\n## What to do (preview)\n\n'
render what_to_do
NO_TRAILER_LINES="$SCRATCH/no-trailer.md"
render '.[] | select(.noTrailer and .breaking == null) | "- \(.subject)"' > "$NO_TRAILER_LINES"
if [[ -s "$NO_TRAILER_LINES" ]]; then
  printf '\n## Subject-only entries (no `Changelog:` trailer)\n\nThese merged without a trailer. If one needs migration prose, add it to the GitHub release after publishing:\n\n'
  cat "$NO_TRAILER_LINES"
fi
cat <<'EOF'

## Human checklist (resolve before merge)

- [ ] What to do preview read. Wrong text is corrected in the GitHub release after publishing. To print the full page, with What is new and All changes, run `bash scripts/derive-release.sh release-notes` on `main`.
- [ ] Plugin renames: if any, recorded in the marketplace.json `renames` map and disclosed in the Release notes.
- [ ] Major bump with a schema change: `docs/migrations/vN-to-vN+1.md` exists.
EOF
