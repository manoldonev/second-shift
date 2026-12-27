#!/usr/bin/env bash
# committed-config-selftest.sh — this repo's own .claude/second-shift.config.json is committed. The
# marketplace list, plugins/ and this repo's lockfile name the same plugins, and so do the
# dependencies that the plugin manifests declare.
#
# The config is tracked so the policy the lane runs under (checks, tracker settings)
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
  LINT_DIR="$(mktemp -d)"
  printf '%s\n' "$CFG" > "$LINT_DIR/second-shift.config.json"
  if lint_out="$(bash "$ROOT/plugins/dev-pipeline/tools/config-lint.sh" "$LINT_DIR/second-shift.config.json" 2>&1)"; then
    ok "$REL passes config-lint"
  else
    bad "$REL fails config-lint: $(grep '✗' <<<"$lint_out" | tr '\n' ' ')"
  fi
  rm -rf "$LINT_DIR"

  # The lint command in a tree whose three linters are stubs with a given exit code
  LINT_CMD="$(jq -r '.commands["second-shift"].lint' <<<"$CFG")"
  LINT_TREE="$(mktemp -d "${TMPDIR:-/tmp}/committed-config.XXXXXX")" || exit 2
  mkdir -p "$LINT_TREE/scripts" "$LINT_TREE/bin"
  lint_rc() { # lint_rc <shellcheck> <no-archeology> <changelog-trailer> -> the exit code of the lint command
    printf '#!/bin/sh\nexit %s\n' "$1" > "$LINT_TREE/bin/shellcheck"; chmod +x "$LINT_TREE/bin/shellcheck"
    printf 'exit %s\n' "$2" > "$LINT_TREE/scripts/check-no-archeology.sh"
    # shellcheck disable=SC2016  # the stub expands it
    printf '[ "$1" = origin/main ] || exit 2\nexit %s\n' "$3" > "$LINT_TREE/scripts/check-changelog-trailer.sh"
    ( cd "$LINT_TREE" && PATH="$LINT_TREE/bin:$PATH" bash -c "$LINT_CMD" ) >/dev/null 2>&1; echo $?
  }
  if [ "$(lint_rc 0 0 0)" -eq 0 ]; then ok "the lint command is green when the three linters are"; else bad "the lint command is red on three green linters"; fi
  if [ "$(lint_rc 1 0 0)" -ne 0 ]; then ok "a red shellcheck reds the lint command"; else bad "the lint command lost a red shellcheck"; fi
  if [ "$(lint_rc 0 1 0)" -ne 0 ]; then ok "a red ticket-id lint reds the lint command"; else bad "the lint command is green on a red ticket-id lint"; fi
  if [ "$(lint_rc 0 0 1)" -ne 0 ]; then ok "a red changelog check reds the lint command"; else bad "the lint command is green on a red changelog check"; fi
  rm -rf "$LINT_TREE"
fi

MARKET="$ROOT/.claude-plugin/marketplace.json"
listed="$(jq -r '.plugins[].name' "$MARKET" | sort)"
shipped="$(for m in "$ROOT"/plugins/*/; do basename "$m"; done | sort)"
if [ -n "$listed" ] && [ "$listed" = "$shipped" ]; then ok "the marketplace lists exactly the directories under plugins/"; else bad "marketplace: $(tr '\n' ' ' <<<"$listed")· plugins/: $(tr '\n' ' ' <<<"$shipped")"; fi
SWEEP="$ROOT/plugins/audit-toolkit/skills/sweep/tools/sweep.mjs"
swept="$(sed -n "s/^const PLUGINS = \[\(.*\)\];\$/\1/p" "$SWEEP" | tr -d "' " | tr ',' '\n' | sort)"
if [ -n "$swept" ] && [ "$swept" = "$listed" ]; then ok "the sweep looks for the skills of every plugin of the marketplace"; else bad "PLUGINS in $SWEEP is not the marketplace's plugin list: $(tr '\n' ' ' <<<"$swept")"; fi
if unlisted="$(jq -r --slurpfile m "$MARKET" '.plugins | keys - [$m[0].plugins[].name] | join(" ")' "$ROOT/.claude/second-shift.lock.json")" && [ -z "$unlisted" ]; then ok "the lockfile names only plugins of the marketplace"; else bad "the lockfile names plugins the marketplace does not list: $unlisted"; fi

# Claude Code disables a plugin at load when a name it declares does not resolve.
DECLARED="$(jq -n '[inputs | {(.name): (.dependencies // [])}] | add' "$ROOT"/plugins/*/.claude-plugin/plugin.json)"
if bad_names="$(jq -r --slurpfile m "$MARKET" '[.[][]] - [$m[0].plugins[].name] | map(tojson) | join(" ")' <<<"$DECLARED")" && [ -z "$bad_names" ]; then ok "every declared dependency is the bare name of a plugin of the marketplace"; else bad "declared dependencies that are not the bare name of a marketplace plugin: $bad_names"; fi
brings_in() { # brings_in <plugin> -> the plugins that installing it also installs, sorted
  jq -r --arg p "$1" '. as $d
    | def walk_names: . as $seen | ($seen + [$seen[] | $d[.][]] | unique) | if . == $seen then . else walk_names end;
      [$p] | walk_names - [$p] | join(" ")' <<<"$DECLARED"
}
while IFS='|' read -r p want; do
  if got="$(brings_in "$p")" && [ "$got" = "$want" ]; then ok "installing $p also installs: ${want:-nothing}"; else bad "installing $p also installs '$got', expected '$want'"; fi
done <<'EOF'
dev-pipeline|intake-toolkit review-toolkit
intake-toolkit|review-toolkit
review-toolkit|
second-shift|
design-toolkit|
audit-toolkit|
EOF
if unlocked="$(jq -r --argjson d "$DECLARED" '(.plugins | keys) as $l | [$l[] | $d[.][]] | if . == [] then "(nothing is declared)" else . - $l | join(" ") end' "$ROOT/.claude/second-shift.lock.json")" && [ -z "$unlocked" ]; then ok "the lockfile lists every plugin that one of its plugins declares"; else bad "declared by a plugin of the lockfile, missing from it: $unlocked"; fi

SCHEMA_REL="schema/second-shift.config.schema.json"; COPY_REL="plugins/dev-pipeline/tools/second-shift.config.schema.json"
if cmp -s "$ROOT/$SCHEMA_REL" "$ROOT/$COPY_REL"; then ok "the public schema and the copy that config-lint reads are the same"; else bad "$COPY_REL differs from $SCHEMA_REL — copy the public one over it"; fi

# The config is not ignored (so an edit to it shows in git status); the per-engineer file still is.
if git -C "$ROOT" check-ignore -q --no-index "$REL"; then bad ".gitignore still ignores $REL"; else ok "$REL is not ignored"; fi
if git -C "$ROOT" check-ignore -q --no-index "$LOCAL_REL"; then ok "$LOCAL_REL stays ignored"; else bad ".gitignore no longer ignores $LOCAL_REL"; fi

if [ "$FAILS" -gt 0 ]; then echo "committed-config selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "committed-config selftest: all green"
