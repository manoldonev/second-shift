#!/usr/bin/env bash
# committed-config-selftest.sh — this repo's own .claude/second-shift.config.json is committed, and
# carries no tracker.bot, which the schema does not define. The marketplace list, plugins/ and this
# repo's lockfile name the same plugins.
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
if jq -e '(.properties | has("commands") and (has("run") | not)) and (.properties.paths.properties | has("plansDir") and (has("runtimeData") | not))' "$ROOT/schema/second-shift.config.schema.json" >/dev/null; then ok "the schema defines neither run nor paths.runtimeData"; else bad "the schema defines run or paths.runtimeData"; fi

MARKET="$ROOT/.claude-plugin/marketplace.json"
listed="$(jq -r '.plugins[].name' "$MARKET" | sort)"
shipped="$(for m in "$ROOT"/plugins/*/; do basename "$m"; done | sort)"
if [ -n "$listed" ] && [ "$listed" = "$shipped" ]; then ok "the marketplace lists exactly the directories under plugins/"; else bad "marketplace: $(tr '\n' ' ' <<<"$listed")· plugins/: $(tr '\n' ' ' <<<"$shipped")"; fi
if jq -e '.renames | has("audit-toolkit") and .["audit-toolkit"] == null' "$MARKET" >/dev/null 2>&1; then ok "renames retires audit-toolkit"; else bad "renames does not map audit-toolkit to null: a machine that has it shows a load error"; fi
if unlisted="$(jq -r --slurpfile m "$MARKET" '.plugins | keys - [$m[0].plugins[].name] | join(" ")' "$ROOT/.claude/second-shift.lock.json")" && [ -z "$unlisted" ]; then ok "the lockfile names only plugins of the marketplace"; else bad "the lockfile names plugins the marketplace does not list: $unlisted"; fi

# The config is not ignored (so an edit to it shows in git status); the per-engineer file still is.
if git -C "$ROOT" check-ignore -q --no-index "$REL"; then bad ".gitignore still ignores $REL"; else ok "$REL is not ignored"; fi
if git -C "$ROOT" check-ignore -q --no-index "$LOCAL_REL"; then ok "$LOCAL_REL stays ignored"; else bad ".gitignore no longer ignores $LOCAL_REL"; fi

if [ "$FAILS" -gt 0 ]; then echo "committed-config selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "committed-config selftest: all green"
