#!/usr/bin/env bash
# committed-config-selftest.sh — this repo's own .claude/second-shift.config.json is committed, and
# carries no tracker.bot, which the schema does not define.
#
# The config is tracked so the policy the lane runs under (checks, test runners, tracker settings)
# shows in a diff.
#
# It reads the config as COMMITTED (`git show HEAD:`), never the working copy: an operator's copy on
# disk may differ, and only what is committed is published.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REL=".claude/second-shift.config.json"
LOCAL_REL=".claude/second-shift.config.local.json"
FAILS=0
ok()  { echo "  ✓ $1"; }
bad() { echo "  ✗ $1"; FAILS=$((FAILS+1)); }

if ! CFG="$(git -C "$ROOT" show "HEAD:$REL" 2>/dev/null)"; then
  bad "$REL is not committed at HEAD — commit it"
elif ! jq -e 'type == "object"' <<<"$CFG" >/dev/null 2>&1; then
  bad "$REL at HEAD is not a JSON object"
else
  ok "$REL is committed at HEAD"
  if jq -e '.tracker | has("bot") | not' <<<"$CFG" >/dev/null; then ok "$REL carries no tracker.bot"; else bad "$REL carries tracker.bot — delete the block"; fi
  LINT_DIR="$(mktemp -d)"
  printf '%s\n' "$CFG" > "$LINT_DIR/second-shift.config.json"
  if lint_out="$(bash "$ROOT/plugins/dev-pipeline/tools/config-lint.sh" "$LINT_DIR/second-shift.config.json" 2>&1)"; then
    ok "$REL passes config-lint"
  else
    bad "$REL fails config-lint: $(grep '✗' <<<"$lint_out" | tr '\n' ' ')"
  fi
  rm -rf "$LINT_DIR"
fi

if jq -e '.properties.tracker.properties | has("type") and (has("bot") | not)' "$ROOT/schema/second-shift.config.schema.json" >/dev/null; then ok "the schema defines no tracker.bot"; else bad "the schema defines tracker.bot"; fi

# The config is not ignored (so an edit to it shows in git status); the per-engineer file still is.
if git -C "$ROOT" check-ignore -q --no-index "$REL"; then bad ".gitignore still ignores $REL"; else ok "$REL is not ignored"; fi
if git -C "$ROOT" check-ignore -q --no-index "$LOCAL_REL"; then ok "$LOCAL_REL stays ignored"; else bad ".gitignore no longer ignores $LOCAL_REL"; fi

if [ "$FAILS" -gt 0 ]; then echo "committed-config selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "committed-config selftest: all green"
