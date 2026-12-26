#!/usr/bin/env bash
# Selftest for check-model-tiers.sh. Every case but the last runs on a copy of the plugins folder
# scripts/fixtures/model-tiers; the last runs on this repo's own plugins. Bash 3.2 compatible.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
CHECK="$SCRIPT_DIR/check-model-tiers.sh"
FX="$SCRIPT_DIR/fixtures/model-tiers"

PASS=0
FAIL=0
ok()   { PASS=$((PASS+1)); echo "  OK   $1"; }
fail() { FAIL=$((FAIL+1)); echo "  FAIL $1"; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# passes <label> [plugins-dir]
passes() {
  if bash "$CHECK" ${2:+"$2"} 2>"$TMP/.stderr"; then ok "$1 -> exit 0"
  else fail "$1 expected exit 0 (stderr: $(cat "$TMP/.stderr"))"; fi
}
# fails <label> <plugins-dir> <pattern on stderr>
fails() {
  if bash "$CHECK" "$2" 2>"$TMP/.stderr"; then fail "$1 expected exit 1"
  elif grep -q "$3" "$TMP/.stderr"; then ok "$1 -> exit 1 + $3"
  else fail "$1: exit 1 but no '$3' (stderr: $(cat "$TMP/.stderr"))"; fi
}

SHIPPED_MAP="  reasoning: 'opus',
  code: 'sonnet',
  emit: 'haiku',"

# variant <name> <REVIEWER_MODEL entries> [tier map entries] [line after the table]
# Copies the clean fixture, rewrites its code-review.mjs and prints the plugins folder.
variant() {
  local dst="$TMP/$1"
  cp -R "$FX" "$dst"
  cat > "$dst/review-toolkit/workflows/code-review.mjs" <<MJS
const DEFAULT_TIER_MAP = {
${3:-$SHIPPED_MAP}
}

const REVIEWER_MODEL = {
$2
}
${4:-}
MJS
  printf '%s' "$dst"
}

echo "check-model-tiers selftest"

passes "clean tables match the frontmatter, in both agent folders" "$FX"

fails "a tier that differs from the frontmatter" \
  "$(variant drift "  'security-reviewer': 'code',")" "MISMATCH: 'security-reviewer'"

passes "a qualified table name is compared on its bare name" \
  "$(variant qualified "  'review-toolkit:security-reviewer': 'reasoning',")"

fails "a row with no agent file" \
  "$(variant ghost "  'review-toolkit:ghost-reviewer': 'code',")" "DANGLING: code-review.mjs declares 'ghost-reviewer'"

NODESIGN="$TMP/nodesign"; cp -R "$FX" "$NODESIGN"; rm -rf "$NODESIGN/design-toolkit"
fails "a design-toolkit row with no agent file" "$NODESIGN" \
  "DANGLING: code-review.mjs declares 'design-faithful-reviewer'"

NOMODEL="$TMP/nomodel"; cp -R "$FX" "$NOMODEL"
printf -- '---\nname: security-reviewer\n---\n' > "$NOMODEL/review-toolkit/agents/security-reviewer.md"
fails "an agent file with no model" "$NOMODEL" "NO-FRONTMATTER: code-review.mjs declares 'security-reviewer'"

NOTABLE="$TMP/notable"; cp -R "$FX" "$NOTABLE"; rm "$NOTABLE/review-toolkit/workflows/intake-fanout.mjs"
fails "a missing table" "$NOTABLE" "MISSING-TABLE: .*intake-fanout.mjs"

NODOC="$TMP/nodoc"; cp -R "$FX" "$NODOC"; rm "$NODOC/review-toolkit/model-tiering.md"
fails "no model-tiering.md" "$NODOC" "UNPARSEABLE-ALPHABET"

NOALPHA="$TMP/noalpha"; cp -R "$FX" "$NOALPHA"
printf '# fixture with no alphabet table\n\nProse only.\n' > "$NOALPHA/review-toolkit/model-tiering.md"
fails "a model-tiering.md with no alphabet table" "$NOALPHA" "UNPARSEABLE-ALPHABET"

# --- tokens outside the alphabet, which the strict extraction cannot see ---------
fails "a raw vendor token in a table entry" \
  "$(variant fable "  'security-reviewer': 'fable',")" "UNKNOWN-MODEL: code-review.mjs declares 'security-reviewer' => 'fable'"

inline() { printf "const emit = { agentType: 'review-toolkit:structured-emitter', model: '%s', label: 'x' }" "$1"; }
fails "an unknown inline literal" \
  "$(variant inline-unknown "  'security-reviewer': 'reasoning'," "" "$(inline gpt-4)")" \
  "UNKNOWN-MODEL: code-review.mjs dispatches 'review-toolkit:structured-emitter' with inline model 'gpt-4'"
fails "a known inline literal that differs from the frontmatter" \
  "$(variant inline-mismatch "  'security-reviewer': 'reasoning'," "" "$(inline reasoning)")" \
  "MISMATCH: 'structured-emitter'"

# --- the alphabet is PARSED: tier names the shipped alphabet does not have --------
CUSTOM_MAP="  deep: 'opus',
  fast: 'sonnet',
  sink: 'haiku',"
custom() { # custom <name> <tier of security-reviewer>
  local dst tbl
  dst=$(variant "$1" "  'security-reviewer': '$2'," "$CUSTOM_MAP")
  printf '## Tier alphabet\n\n| Tier | Dispatch token |\n| --- | --- |\n| deep | opus |\n| fast | sonnet |\n| sink | haiku |\n' \
    > "$dst/review-toolkit/model-tiering.md"
  for tbl in intake-review intake-fanout; do
    printf "const DEFAULT_TIER_MAP = {\n%s\n}\n\nconst T = {\n  'spec-reviewer': 'deep',\n}\n" "$CUSTOM_MAP" \
      > "$dst/review-toolkit/workflows/$tbl.mjs"
  done
  printf '%s' "$dst"
}
passes "a custom alphabet" "$(custom custom deep)"
# 'sonnet' is a dispatch token, not a tier, so a check with a constant list of models passes here.
fails "a token outside a custom alphabet" "$(custom custom-bad sonnet)" \
  "UNKNOWN-MODEL: code-review.mjs declares 'security-reviewer' => 'sonnet'"

# --- the inlined copies of the tier map ------------------------------------------
fails "an inlined tier with another value" \
  "$(variant map-value "  'security-reviewer': 'reasoning'," "  reasoning: 'opus',
  code: 'haiku',
  emit: 'haiku',")" "TIER-MAP-DRIFT: code-review.mjs inlines 'code' => 'haiku'"
fails "a tier that the inlined map omits" \
  "$(variant map-omits "  'security-reviewer': 'reasoning'," "  reasoning: 'opus',
  code: 'sonnet',")" "TIER-MAP-DRIFT: .* declares tier 'emit' but code-review.mjs's DEFAULT_TIER_MAP omits it"

# The cases above prove the check's logic; only this run holds the tables that ship.
passes "this repo's own plugins, with no argument"

echo
echo "[check-model-tiers-selftest] $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
