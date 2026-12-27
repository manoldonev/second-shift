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
#   derive-release.sh release-notes   the GitHub Release body (What-breaks + upgrade recipe +
#                                     the entries of each changed plugin)
#
# Derivation rules:
#   - Commit list: <last-tag>..HEAD, excluding subjects matching '^release: ' (the release
#     PR's own squash commits are never counted — explicit, not incidental to tag position).
#   - Changed plugins per commit: from paths under plugins/<name>/, never the commit scope. A
#     commit that touches no plugin counts for nothing.
#   - Level: a breaking commit ('!' type suffix or a 'BREAKING CHANGE:' body line) -> major,
#     feat -> minor, else patch. Release level = max across the commits, applied to the previous
#     marketplace version. Every plugin takes that version, changed or not.
#   - A plugin released at the tag with no manifest now is removed: its commits count, and render
#     under a '`<name>` removed' heading. A plugin added and removed since the tag counts as no
#     change.
#   - What breaks: a commit's BREAKING CHANGE prose, plus each Changelog block whose
#     'Migration:' is real. A migration whose text to the end of its block is 'none'
#     (case-insensitive, one trailing period allowed) is a no-op and never renders there.
#   - Changelog: trailers are extracted GREP-ANYWHERE, never via git interpret-trailers: the
#     squash body is a COMMIT_MESSAGES concatenation, and git recognizes trailers only in the
#     final paragraph, so a mid-body 'Changelog:' line must still count. Every '^Changelog:'
#     line opens a block; indented lines continue it; blocks are collected in order.
#     'Changelog: none' counts as trailer-present but renders nothing. The no-op match is
#     normalized (case-insensitive, trailing period and whitespace stripped), because the
#     form people actually type is 'Changelog: none.'.
#     Only a block that is ENTIRELY the no-op word is dropped: 'none of the exported
#     helpers changed' is a real entry and still renders.
#
# shellcheck disable=SC2016  # single-quoted printf formats carry literal markdown backticks
set -uo pipefail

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
# Records: $SCRATCH/commits.tsv  sha<TAB>level<TAB>plugins(space-sep)<TAB>subject<TAB>pr
# pr is last because it can be empty, and read folds an empty field between two tabs.
# Trailer blocks (blank-line separated): $SCRATCH/trailer-<sha>
# Breaking prose: $SCRATCH/breaking-<sha>

extract_trailers() { # stdin: full body -> stdout: blocks separated by blank lines
  awk '
    /^Changelog:/ { if (inblk) print ""; inblk = 1; sub(/^Changelog:[ \t]*/, ""); if ($0 != "") print; next }
    inblk && /^[ \t]+[^ \t]/ { sub(/^[ \t]+/, ""); print; next }
    inblk { inblk = 0; print "" }
  '
}

extract_breaking() { # stdin: full body -> stdout: BREAKING CHANGE prose (to blank line)
  awk '
    /^BREAKING CHANGE:/ { inblk = 1; sub(/^BREAKING CHANGE:[ \t]*/, ""); if ($0 != "") print; next }
    inblk && /^[ \t]*$/ { inblk = 0; next }
    inblk { sub(/^[ \t]+/, ""); print }
  '
}

plugin_known() { # plugin_known <name> -> 0 if it has a manifest now or had one at the tag
  local m="plugins/$1/.claude-plugin/plugin.json"
  [[ -f "$m" ]] || git cat-file -e "$LAST_TAG:$m" 2>/dev/null
}

RELEASE_LEVEL=1
: > "$SCRATCH/commits.tsv"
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

  printf '%s\t%s\t%s\t%s\t%s\n' "$sha" "$level" "$plugins" "$subject" "$pr" >> "$SCRATCH/commits.tsv"
  printf '%s\n' "$body" | extract_trailers > "$SCRATCH/trailer-$sha"
  printf '%s\n' "$body" | extract_breaking > "$SCRATCH/breaking-$sha"
done

CHANGED_PLUGINS="$(cut -f3 "$SCRATCH/commits.tsv" | tr ' ' '\n' | sort -u | grep -v '^$' || true)"

if [[ -z "$CHANGED_PLUGINS" ]]; then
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
  PRS_JSON="[]"
  while IFS=$'\t' read -r sha lvl plugs subj pr; do
    tr_json="$(jq -R -s 'split("\n\n") | map(select(. != "" and . != "\n")) | map(rtrimstr("\n"))' < "$SCRATCH/trailer-$sha")"
    br="$(cat "$SCRATCH/breaking-$sha")"
    no_trailer=true
    [[ -s "$SCRATCH/trailer-$sha" ]] && no_trailer=false
    PRS_JSON="$(jq -n --argjson acc "$PRS_JSON" --arg sha "$sha" --arg subj "$subj" --arg pr "$pr" \
      --arg plugs "$plugs" --arg lvl "$(level_name "$lvl")" --argjson tr "$tr_json" --arg br "$br" --argjson nt "$no_trailer" \
      '$acc + [{sha: $sha, subject: $subj, prNumber: (if $pr == "" then null else ($pr | tonumber) end),
                plugins: ($plugs | split(" ")), level: $lvl, changelog: $tr,
                breaking: (if $br == "" then null else $br end), noTrailer: $nt}]')"
  done < "$SCRATCH/commits.tsv"

  jq -n --arg tag "$LAST_TAG" --arg prev "$PREV_VERSION" --arg rel "$RELEASE_VERSION" \
    --arg plugins "$CHANGED_PLUGINS" --argjson prs "$PRS_JSON" \
    '{previousTag: $tag, previousVersion: $prev, releaseVersion: $rel, plugins: ($plugins | split("\n")), prs: $prs}'
  exit 0
fi

# ---------- shared rendering helpers (apply + release-notes) ----------

bare_subject() { # bare_subject <subject> <pr> -> the subject without its trailing (#pr)
  if [[ -n "$2" ]]; then
    sed -E "s/[[:space:]]*\(#$2\)[[:space:]]*\$//" <<<"$1"
  else
    printf '%s\n' "$1"
  fi
}

pr_suffix() { [[ -n "$1" ]] && printf ' (#%s)' "$1"; }

render_bullet() { # render_bullet <sha> <subject> <pr> -> markdown bullet with trailer prose
  local sha="$1" subj="$2" pr="$3"
  printf -- '- **%s**%s\n' "$(bare_subject "$subj" "$pr")" "$(pr_suffix "$pr")"
  if [[ -s "$SCRATCH/trailer-$sha" ]]; then
    # Render every non-"none" block as indented bullet body. The no-op test normalizes
    # case, trailing whitespace and a trailing period first: contributors write
    # "Changelog: none." far more often than the bare "none", and an exact comparison
    # silently rendered those as literal "  none." bullets in the release notes.
    # Whole-block only — "none of the public helpers changed" is a real entry.
    awk 'BEGIN { RS = "" }
      { t = $0; sub(/[[:space:]]+$/, "", t); sub(/\.$/, "", t); sub(/[[:space:]]+$/, "", t) }
      tolower(t) != "none" { n = split($0, lines, "\n"); for (i = 1; i <= n; i++) print "  " lines[i] }' \
      "$SCRATCH/trailer-$sha"
  fi
  if [[ -s "$SCRATCH/breaking-$sha" ]]; then
    printf '  **BREAKING:** %s\n' "$(tr '\n' ' ' < "$SCRATCH/breaking-$sha" | sed 's/ $//')"
  fi
}

# ---------- What-breaks assembly (release notes + PR body preview) ----------

WHAT_BREAKS="$SCRATCH/what-breaks.md"
{
  found=0
  while IFS=$'\t' read -r sha _lvl _plugs subj pr; do
    ref="$(pr_suffix "$pr")"
    shown="$(bare_subject "$subj" "$pr")"
    migrations="$SCRATCH/migrations-$sha"
    awk 'BEGIN { RS = "" }
      {
        i = index($0, "Migration:"); if (i == 0) next
        t = tolower(substr($0, i + 10)); gsub(/^[[:space:]]+|[[:space:]]+$/, "", t); sub(/\.$/, "", t)
        if (t == "none") next
        n = split($0, lines, "\n"); for (j = 1; j <= n; j++) print "  " lines[j]
      }' "$SCRATCH/trailer-$sha" > "$migrations"
    if [[ -s "$SCRATCH/breaking-$sha" ]]; then
      printf -- '- **%s**%s — %s\n' "$shown" "$ref" "$(tr '\n' ' ' < "$SCRATCH/breaking-$sha" | sed 's/ $//')"
      found=1
    elif [[ -s "$migrations" ]]; then
      printf -- '- **%s**%s:\n' "$shown" "$ref"
      found=1
    fi
    cat "$migrations"
  done < "$SCRATCH/commits.tsv"
  [[ "$found" -eq 0 ]] && echo "Nothing breaks."
} > "$WHAT_BREAKS"

# ---------- release-notes mode ----------

if [[ "$MODE" == "release-notes" ]]; then
  printf '## What breaks / what to do\n\n'
  cat "$WHAT_BREAKS"
  printf '\n'
  cat <<EOF
## Upgrade recipe

**A repo that follows \`stable\` with auto-update** needs no upgrade PR. The plugins update in the background, and \`/reload-plugins\` applies them to a running session.

**A repo pinned to a release** takes one PR: bump the settings \`ref\` AND \`.claude/second-shift.lock.json\` together to \`v$RELEASE_VERSION\`, then:

\`\`\`bash
claude plugin marketplace update second-shift
# reinstall the plugins your repo uses, then re-run your validation gates
\`\`\`

\`/second-shift:onboard\` resolves \`releases/latest\` — this Release is the publish step.
EOF
  printf '\n## Changes\n'
  for name in $CHANGED_PLUGINS; do
    removed=""
    [[ -f "plugins/$name/.claude-plugin/plugin.json" ]] || removed=" removed"
    printf '\n### `%s`%s\n\n' "$name" "$removed"
    while IFS=$'\t' read -r sha _lvl plugs subj pr; do
      case " $plugs " in *" $name "*) render_bullet "$sha" "$subj" "$pr" ;; esac
    done < "$SCRATCH/commits.tsv"
  done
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
printf '\n## What breaks / what to do (preview)\n\n'
cat "$WHAT_BREAKS"
NO_TRAILER_LINES="$SCRATCH/no-trailer.md"
: > "$NO_TRAILER_LINES"
while IFS=$'\t' read -r sha _lvl _plugs subj pr; do
  if [[ ! -s "$SCRATCH/trailer-$sha" && ! -s "$SCRATCH/breaking-$sha" ]]; then
    printf -- '- %s%s\n' "$(bare_subject "$subj" "$pr")" "$(pr_suffix "$pr")" >> "$NO_TRAILER_LINES"
  fi
done < "$SCRATCH/commits.tsv"
if [[ -s "$NO_TRAILER_LINES" ]]; then
  printf '\n## Subject-only entries (no `Changelog:` trailer)\n\nThese merged without a trailer. If one needs migration prose, add it to the GitHub release after publishing:\n\n'
  cat "$NO_TRAILER_LINES"
fi
cat <<'EOF'

## Human checklist (resolve before merge)

- [ ] What-breaks preview read. Wrong text is corrected in the GitHub release after publishing. To print the full notes, with the entries of each plugin, run `bash scripts/derive-release.sh release-notes` on `main`.
- [ ] Plugin renames: if any, recorded in the marketplace.json `renames` map and disclosed in the Release notes.
- [ ] Major bump with a schema change: `docs/migrations/vN-to-vN+1.md` exists.
EOF
