#!/usr/bin/env bash
# post-risk-level.sh — writes the risk level that a review judged to its PR: the `second-shift/risk` commit status on
# the reviewed sha, and one `risk:*` label. run.sh and the manual /dev-pipeline:review both call it.
#
# Usage:
#   [GH=<gh binary>] post-risk-level.sh [--repo <owner/name>] <pr> <sha> <critical|high|normal|low> <reason>
#
# The status holds the level of this review. The label holds the effective level: the higher of this level and the
# PR's present `risk:*` label. So no call lowers a label, also not one that a person set, and only a lower label is
# removed. The status is `success` for every level, because it informs and never blocks a merge.
#
# Writes go through $GH only (default: gh); a failure is reported, never retried as another identity.
#
# Exit: 0 written (stdout: `effective risk: <level>`) · 2 usage or an unknown level, nothing written · 3 the PR's
# labels could not be read, nothing written, or a write failed (stderr: gh's error).
set -uo pipefail

GH="${GH:-gh}"
REPO=""
[ "${1:-}" = --repo ] && { REPO="${2:-}"; shift 2; }
usage() { echo "usage: post-risk-level.sh [--repo <owner/name>] <pr> <sha> <critical|high|normal|low> <reason>" >&2; exit 2; }
[ $# -eq 4 ] || usage
PR="$1"; SHA="$2"; LEVEL="$3"; REASON="$4"
case "$PR" in ''|*[!0-9]*) usage ;; esac
case "$SHA" in ''|*[!0-9a-f]*) usage ;; esac
case "$LEVEL" in critical|high|normal|low) : ;; *) usage ;; esac
case "$REASON" in *$'\n'*) usage ;; *[![:space:]]*) : ;; *) usage ;; esac

one_line() { printf '%s' "$1" | tr '\n' ' ' | cut -c1-300; }
rank() { case "$1" in critical) echo 4 ;; high) echo 3 ;; normal) echo 2 ;; low) echo 1 ;; esac; }

if [ -z "$REPO" ]; then
  REPO="$("$GH" repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null)" || REPO=""
  [ -n "$REPO" ] || { echo "risk level NOT written: the repo slug could not be read" >&2; exit 3; }
fi
ERR="$(mktemp "${TMPDIR:-/tmp}/post-risk-level.XXXXXX")" || { echo "risk level NOT written: no temporary file" >&2; exit 3; }
trap 'rm -f "$ERR"' EXIT
# GitHub allows at most 100 labels on an issue or a PR, so one page holds them all
if ! have="$("$GH" api "repos/$REPO/issues/$PR/labels?per_page=100" 2>"$ERR")" \
  || ! have="$(jq -er '[.[].name | ascii_downcase | select(IN("risk:critical", "risk:high", "risk:normal", "risk:low")) | ltrimstr("risk:")] | join(" ")' <<<"$have" 2>"$ERR")"; then
  echo "risk level NOT written: the labels of PR #$PR could not be read — $(one_line "$(cat "$ERR")")" >&2; exit 3
fi

effective="$LEVEL"
for l in $have; do [ "$(rank "$l")" -le "$(rank "$effective")" ] || effective="$l"; done

rc=0
write() { # write <what failed> <gh api args>
  local what="$1" err; shift
  err="$("$GH" api -X "$@" 2>&1 >/dev/null)" && return 0
  echo "$what — $(one_line "$err")" >&2; rc=3; return 1
}
# cut by jq, which counts characters in every locale: GitHub refuses a description over 140
desc="$(jq -rn --arg d "$LEVEL — review: $REASON" '$d[0:140]')"
write "second-shift/risk NOT posted on $SHA" POST "repos/$REPO/statuses/$SHA" -f state=success -f context=second-shift/risk -f "description=$desc"

label="risk:$effective"
labeled=1
# all four, not only the one this PR gets: a person can add risk:high only when the repo has it
for l in critical high normal low; do
  "$GH" api "repos/$REPO/labels/risk:$l" >/dev/null 2>&1 && continue
  case "$l" in critical) color=5319e7 ;; high) color=b60205 ;; normal) color=fbca04 ;; low) color=0e8a16 ;; esac
  write "the label risk:$l could not be created" POST "repos/$REPO/labels" -f "name=risk:$l" -f "color=$color" -f "description=The highest risk level that a review or a person gave" \
    || [ "$l" != "$effective" ] || labeled=0
done
case " $have " in *" $effective "*) : ;; *)
  [ "$labeled" -eq 0 ] || write "the label $label could not be added to PR #$PR" POST "repos/$REPO/issues/$PR/labels" -f "labels[]=$label" || labeled=0 ;;
esac
# only once the higher label is there: a PR never loses its level to a failed write
if [ "$labeled" -eq 1 ]; then
  for l in $have; do
    [ "$l" = "$effective" ] || write "the label risk:$l could not be removed from PR #$PR" DELETE "repos/$REPO/issues/$PR/labels/risk:$l"
  done
fi
[ "$rc" -eq 0 ] || exit "$rc"
echo "effective risk: $effective"
