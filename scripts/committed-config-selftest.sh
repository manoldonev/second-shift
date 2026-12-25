#!/usr/bin/env bash
# committed-config-selftest.sh — this repo's own .claude/second-shift.config.json is committed, and
# carries no tracker.bot, which the schema does not define. The marketplace list, plugins/ and this
# repo's lockfile name the same plugins, and so do the dependencies that the plugin manifests declare.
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

  # The run suites and the test runners: run.sh's own functions pick the runner and fill its command.
  RUN_DIR="plugins/dev-pipeline/skills/run"
  real_fn() { # real_fn <name> -> the text of that function in run.sh
    awk -v n="$1" 'index($0, n "() {") == 1 { p = 1; one = 1 } p { print; if (/^}/ || (one && /}$/)) exit; one = 0 }' "$ROOT/$RUN_DIR/run.sh"
  }
  for fn in commands_key test_runners runner_for test_support shquote subst_many; do eval "$(real_fn "$fn")"; done
  # shellcheck disable=SC2034  # the functions of run.sh read them
  CONFIG="$REL" CONFIG_JSON="$CFG" REPO_SLUG=second-shift FWC_TIMEOUT_DEFAULT=600
  other=""; n=0
  for f in "$ROOT/$RUN_DIR"/run*-selftest.sh; do
    n=$((n + 1)); [ "$(runner_for "$RUN_DIR/$(basename "$f")" | cut -f3)" = cases ] || other="$other $(basename "$f")"
  done
  if [ "$n" -gt 1 ] && [ -z "$other" ]; then ok "each of the $n run suites has the cases runner"; else bad "run suites without the cases runner ($n found):$other"; fi
  [ "$(runner_for scripts/x-selftest.sh | cut -f3)" = exit ] && ok "any other selftest is judged by its exit code" || bad "scripts/x-selftest.sh does not have the exit runner"
  SUITE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/committed-config.XXXXXX")" || exit 2
  {
    printf 'source %s\n' "$(shquote "$ROOT/$RUN_DIR/run-selftest-lib.sh")"
    printf '%s\n' 'case_begin picked; ok "picked ran"' 'case_begin unpicked; ok "unpicked ran"'
  } > "$SUITE_DIR/run-example-selftest.sh"
  cases_cmd="$(subst_many "$(runner_for "$RUN_DIR/run-example-selftest.sh" | cut -f4-)" '{file}' "$(shquote "$SUITE_DIR/run-example-selftest.sh")" '{cases}' "$(shquote picked)")"
  case_out="$( ( cd "$ROOT" && bash -c "$cases_cmd" ) 2>&1 | grep '^case')"
  if [ "$case_out" = $'case\tpassed\tpicked' ]; then ok "the cases runner runs the selected case and no other"; else bad "the cases runner: with 'picked' selected, the case lines are '$case_out'"; fi
  rm -rf "$SUITE_DIR"
  if test_support | grep -xF "$RUN_DIR/run-selftest-lib.sh" >/dev/null; then ok "testSupport names the library of the run suites"; else bad "testSupport does not name $RUN_DIR/run-selftest-lib.sh"; fi

  # The lint command in a tree whose three linters are stubs with a given exit code
  LINT_CMD="$(jq -r '.commands["second-shift"].lint' <<<"$CFG")"
  LINT_TREE="$(mktemp -d "${TMPDIR:-/tmp}/committed-config.XXXXXX")" || exit 2
  mkdir -p "$LINT_TREE/scripts" "$LINT_TREE/bin"
  lint_rc() { # lint_rc <shellcheck> <fail-open> <no-archeology> -> the exit code of the lint command
    printf '#!/bin/sh\nexit %s\n' "$1" > "$LINT_TREE/bin/shellcheck"; chmod +x "$LINT_TREE/bin/shellcheck"
    printf 'exit %s\n' "$2" > "$LINT_TREE/scripts/check-fail-open-shapes.sh"
    printf 'exit %s\n' "$3" > "$LINT_TREE/scripts/check-no-archeology.sh"
    ( cd "$LINT_TREE" && PATH="$LINT_TREE/bin:$PATH" bash -c "$LINT_CMD" ) >/dev/null 2>&1; echo $?
  }
  if [ "$(lint_rc 0 0 0)" -eq 0 ]; then ok "the lint command is green when all three linters are"; else bad "the lint command is red on three green linters"; fi
  if [ "$(lint_rc 1 0 0)" -ne 0 ]; then ok "a red shellcheck reds the lint command"; else bad "the lint command lost a red shellcheck"; fi
  if [ "$(lint_rc 0 1 0)" -ne 0 ]; then ok "a red fail-open lint reds the lint command"; else bad "the lint command is green on a red fail-open lint"; fi
  if [ "$(lint_rc 0 0 1)" -ne 0 ]; then ok "a red ticket-id lint reds the lint command"; else bad "the lint command is green on a red ticket-id lint"; fi
  rm -rf "$LINT_TREE"
fi

if jq -e '.properties.tracker.properties | has("type") and (has("bot") | not)' "$ROOT/schema/second-shift.config.schema.json" >/dev/null; then ok "the schema defines no tracker.bot"; else bad "the schema defines tracker.bot"; fi
if jq -e '(.properties | has("commands") and (has("run") | not)) and (.properties.paths.properties | has("plansDir") and (has("runtimeData") | not))' "$ROOT/schema/second-shift.config.schema.json" >/dev/null; then ok "the schema defines neither run nor paths.runtimeData"; else bad "the schema defines run or paths.runtimeData"; fi

MARKET="$ROOT/.claude-plugin/marketplace.json"
listed="$(jq -r '.plugins[].name' "$MARKET" | sort)"
shipped="$(for m in "$ROOT"/plugins/*/; do basename "$m"; done | sort)"
if [ -n "$listed" ] && [ "$listed" = "$shipped" ]; then ok "the marketplace lists exactly the directories under plugins/"; else bad "marketplace: $(tr '\n' ' ' <<<"$listed")· plugins/: $(tr '\n' ' ' <<<"$shipped")"; fi
if jq -e 'any(.plugins[]; .name == "audit-toolkit") and ((.renames // {}) | has("audit-toolkit") | not)' "$MARKET" >/dev/null 2>&1; then ok "audit-toolkit is listed, and renames does not name it"; else bad "audit-toolkit is not listed, or renames still turns it off"; fi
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

# The config is not ignored (so an edit to it shows in git status); the per-engineer file still is.
if git -C "$ROOT" check-ignore -q --no-index "$REL"; then bad ".gitignore still ignores $REL"; else ok "$REL is not ignored"; fi
if git -C "$ROOT" check-ignore -q --no-index "$LOCAL_REL"; then ok "$LOCAL_REL stays ignored"; else bad ".gitignore no longer ignores $LOCAL_REL"; fi

if [ "$FAILS" -gt 0 ]; then echo "committed-config selftest: $FAILS FAILURE(S)"; exit 1; fi
echo "committed-config selftest: all green"
