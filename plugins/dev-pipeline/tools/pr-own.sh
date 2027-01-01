#!/usr/bin/env bash
# pr-own.sh — tells whether a PR is the operator's own: the account gh is logged in as wrote it, and no other account
# pushed to its branch. The account that pushed decides, never the author that a commit names. A doubt is no own PR.
#
# Usage:
#   [GH=<gh binary>] pr-own.sh <owner>/<repo> <pr> <sha>
#
# <sha> is the commit of the PR that the caller takes. The list must hold its push: GitHub can show the list later than git
# serves the commit, and such a list says nothing about it.
# Every push to a branch of that name counts, a replaced one and one from an earlier branch of the name included. The
# deletion of the branch does not.
#
# Exit: 0 `own` · 1 `other: <reason>`, which names the other accounts or what could not be read · 2 usage.
set -uo pipefail

GH="${GH:-gh}"
[ $# -eq 3 ] && [[ "$1" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] && [[ "$2" =~ ^[1-9][0-9]*$ ]] && [[ "$3" =~ ^[0-9a-f]{40,64}$ ]] \
  || { echo "usage: pr-own.sh <owner>/<repo> <pr> <sha>" >&2; exit 2; }
REPO="$1"; PR="$2"; SHA="$3"
other() { printf 'other: %s\n' "$1"; exit 1; }

info="$("$GH" pr view "$PR" -R "$REPO" --json author,isCrossRepository,headRefName 2>/dev/null)" \
  && jq -e '.headRefName and (.isCrossRepository | type) == "boolean"' >/dev/null 2>&1 <<<"$info" \
  || other "PR #$PR could not be read"
author="$(jq -r '.author.login // empty' <<<"$info")"
[ -n "$author" ] || other "the author of PR #$PR could not be read"
[ "$(jq -r .isCrossRepository <<<"$info")" = false ] || other "$author opened it from a fork"
me="$("$GH" api user --jq .login 2>/dev/null)" && [ -n "$me" ] || other "the account that gh is logged in as could not be read"
[ "$author" = "$me" ] || other "$author wrote it"

# --paginate can print one array per page
raw="$("$GH" api --method GET "repos/$REPO/activity" --paginate -f "ref=refs/heads/$(jq -r .headRefName <<<"$info")" -f per_page=100 2>/dev/null)" \
  && list="$(jq -s 'if all(type == "array") then add // [] else error("no list") end' <<<"$raw" 2>/dev/null)" \
  || other "the list of pushes to its branch could not be read"
pushers="$(jq -r --arg me "$me" '[.[] | select(.activity_type != "branch_deletion") | .actor.login // "an account that GitHub does not name"
  | select(. != $me)] | unique | join(", ")' <<<"$list")" || other "the list of pushes to its branch could not be read"
[ -z "$pushers" ] || other "$pushers pushed to its branch"
jq -e --arg h "$SHA" 'any(.[]; .after == $h)' >/dev/null 2>&1 <<<"$list" \
  || other "the list of pushes to its branch does not hold the head $SHA"
echo own
