#!/usr/bin/env bash
# Verify that the model tier each .mjs dispatch table of review-toolkit declares matches the
# `model:` frontmatter of the agent it dispatches.
#
# Each agent's tier has its source of truth in its `<name>.md` frontmatter, but the Workflow
# scripts can't read files, so they RE-STATE the tier in a table and pass `model` explicitly. A
# frontmatter downgrade that misses the table keeps dispatching the more expensive model, silently.
#
# Usage: check-model-tiers.sh [plugins-dir]   (default: this repo's plugins/)
# Exit 0 = clean, 1 = drift, with one line per error on stderr.
#
# Agents are looked up in review-toolkit/agents, then in design-toolkit/agents. A table may name an
# agent bare (`security-reviewer`) or qualified (`review-toolkit:security-reviewer`); the bare name
# is compared.
#
# Direction: table -> frontmatter. An agent that no table names is not checked.
#
# Tables validated, all under review-toolkit/workflows/:
#   REVIEWER_MODEL in code-review.mjs, INTAKE_MODEL in intake-review.mjs, FANOUT_MODEL in
#   intake-fanout.mjs. They declare an abstract TIER, resolved through the alphabet parsed from
#   review-toolkit/model-tiering.md. Each file also inlines a DEFAULT_TIER_MAP copy (the sandbox
#   forbids imports), which is held against that same authority. An inline `model: '<tier>'`
#   literal on a dispatch line is a declaration of its own and is checked too.
#
# Error classes:
#   MISMATCH / DANGLING / NO-FRONTMATTER  the table and the agent file disagree.
#   MISSING-TIER-MAP / TIER-MAP-DRIFT     an inlined DEFAULT_TIER_MAP is absent or differs.
#   MISSING-TABLE / UNPARSEABLE-ALPHABET  the script could not read what it validates.
#   UNKNOWN-MODEL                         a token outside the parsed alphabet in a shipped table
#                                         entry or inline literal. A raw vendor token such as
#                                         `fable` belongs in a consumer's config; shipped code
#                                         names the tier (`cross`).

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGINS="${1:-$SCRIPT_DIR/../plugins}"
RT_AGENTS="$PLUGINS/review-toolkit/agents"
DT_AGENTS="$PLUGINS/design-toolkit/agents"
WF="$PLUGINS/review-toolkit/workflows"

errors=()

# --- The tier alphabet, parsed from its authority ----------------------------
# The tier -> dispatch-token map is declared exactly once, in the `## Tier alphabet` table of
# model-tiering.md.
#
# Bash 3.2 compatibility (on a stock-3.2 macOS `declare -A` fails OPEN): the map travels as
# TAB-separated text and is looked up with awk. No associative arrays anywhere in this script.
ALPHABET_DOC="$PLUGINS/review-toolkit/model-tiering.md"

# Section-anchored: only rows inside `## Tier alphabet` feed the map, so a future table
# elsewhere in the doc cannot silently extend the alphabet. The header row ('Tier') and
# the separator row (dashes) fail the lowercase-token patterns and drop out.
# dev-pipeline's config-lint.sh needs the same parse to judge a modelOverrides value. It ships to
# consumers and this script does not, so it cannot source one shared file.
parse_default_tier_map() { # parse_default_tier_map <doc-path>
    [ -f "$1" ] || return 0
# LOCKSTEP-BEGIN tier-alphabet-parse
    awk '
        /^##[[:space:]]+Tier alphabet[[:space:]]*$/ { inseg = 1; next }
        inseg && /^##[[:space:]]/                   { inseg = 0 }
        inseg && /^\|/ {
            n = split($0, c, "|")
            if (n < 4) next
            tier = c[2]; tok = c[3]
            gsub(/^[ \t]+|[ \t]+$/, "", tier)
            gsub(/^[ \t]+|[ \t]+$/, "", tok)
            if (tier ~ /^[a-z][a-z0-9_-]*$/ && tok ~ /^[a-z][a-z0-9_.-]*$/)
                printf "%s\t%s\n", tier, tok
        }
    ' "$1"
# LOCKSTEP-END tier-alphabet-parse
}

# `<tier>` -> dispatch token, or empty when the tier is not in the given map.
map_lookup() { # map_lookup <map-text> <key>
    printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$1 == k { print $2; exit }'
}

DEFAULT_TIER_MAP_TEXT="$(parse_default_tier_map "$ALPHABET_DOC")"
if [ -z "$DEFAULT_TIER_MAP_TEXT" ]; then
    errors+=("UNPARSEABLE-ALPHABET: no '## Tier alphabet' table with Tier and Dispatch-token columns in $ALPHABET_DOC. That table is the single authority for the tier -> model default map; without it every shipped table entry is unresolvable, so this fails loud rather than falling back to a hardcoded alphabet that would drift from the doc.")
fi

# Strip a leading `plugin:` qualifier, leaving the bare agent name.
bare() { printf '%s' "$1" | sed -E 's/^[^:]+://'; }

agent_file() {
    local dir
    for dir in "$RT_AGENTS" "$DT_AGENTS"; do
        [ -f "$dir/$1.md" ] && { printf '%s' "$dir/$1.md"; return; }
    done
}

frontmatter_model() {
    grep -m1 '^model:' "$1" | sed -E 's/^model:[[:space:]]*//; s/[[:space:]]+$//'
}

check_pair() { # check_pair <table agent> <table tier> <table name>
    local table_model="$2" table="$3"
    local agent file fm table_resolved
    agent=$(bare "$1")
    file=$(agent_file "$agent")

    table_resolved=$(map_lookup "$DEFAULT_TIER_MAP_TEXT" "$table_model")
    if [ -z "$table_resolved" ]; then
        # Unreachable from the enum-anchored loop (it only yields in-alphabet tiers) and
        # reported by the counter-scan when it is not. Belt and braces: never compare
        # against an empty string, which would equal every missing frontmatter.
        errors+=("UNRESOLVED-TIER: $table declares '$agent' => '$table_model', which the tier alphabet in $ALPHABET_DOC does not define")
        return
    fi
    if [ -z "$file" ]; then
        errors+=("DANGLING: $table declares '$agent' => '$table_model' but no agent file exists in $RT_AGENTS or $DT_AGENTS")
        return
    fi
    fm=$(frontmatter_model "$file")
    if [ -z "$fm" ]; then
        errors+=("NO-FRONTMATTER: $table declares '$agent' => '$table_model' but $file has no 'model:' field")
        return
    fi
    if [ "$fm" != "$table_resolved" ]; then
        errors+=("MISMATCH: '$agent' — frontmatter says '$fm' but $table says tier '$table_model', which resolves to '$table_resolved' (expected a tier resolving to '$fm')")
    fi
}

# --- The inlined DEFAULT_TIER_MAP copies -------------------------------------
# Keys are UNQUOTED in the .mjs on purpose: the entry scans below match `'key': 'value'`, so a
# quoted tier map would read as a dispatch table and every tier would be reported DANGLING.
check_inline_default_map() { # check_inline_default_map <file> <tbl>
    local file="$1" tbl="$2" block pair tier tok expect
    block=$(sed -n "/const DEFAULT_TIER_MAP = {/,/^}/p" "$file")
    if [ -z "$block" ]; then
        errors+=("MISSING-TIER-MAP: $tbl inlines no 'const DEFAULT_TIER_MAP = {' block, so its tier resolution cannot be held against $ALPHABET_DOC")
        return
    fi
    while IFS= read -r pair; do
        [ -z "$pair" ] && continue
        tier=$(printf '%s' "$pair" | sed -E "s/^[[:space:]]*([a-z][a-z0-9_-]*):[[:space:]]*'([^']+)'.*/\1/")
        tok=$(printf '%s' "$pair" | sed -E "s/^[[:space:]]*([a-z][a-z0-9_-]*):[[:space:]]*'([^']+)'.*/\2/")
        expect=$(map_lookup "$DEFAULT_TIER_MAP_TEXT" "$tier")
        if [ -z "$expect" ]; then
            errors+=("TIER-MAP-DRIFT: $tbl inlines tier '$tier', which the alphabet in $ALPHABET_DOC does not declare")
        elif [ "$expect" != "$tok" ]; then
            errors+=("TIER-MAP-DRIFT: $tbl inlines '$tier' => '$tok' but $ALPHABET_DOC declares '$tier' => '$expect'")
        fi
    done <<< "$(printf '%s\n' "$block" | grep -E "^[[:space:]]*[a-z][a-z0-9_-]*:[[:space:]]*'[^']+'")"

    # Reverse direction: a tier the authority declares but the engine omits would fall
    # through to the engine's own default at dispatch, silently, so absence is drift too.
    while IFS=$'\t' read -r tier _tok; do
        [ -z "$tier" ] && continue
        grep -qE "^[[:space:]]*$tier:[[:space:]]*'[^']+'" <<<"$block" && continue
        errors+=("TIER-MAP-DRIFT: $ALPHABET_DOC declares tier '$tier' but $tbl's DEFAULT_TIER_MAP omits it")
    done <<< "$DEFAULT_TIER_MAP_TEXT"
}

# --- UNKNOWN-MODEL: tokens outside the known tier set ------------------------
# The alphabet below is baked into the EXTRACTION regexes of the scans that follow, so an
# out-of-alphabet token is invisible to them. The two counter-scans re-read the same text with the
# model alternation UNRESTRICTED (`'[^']+'`) and only VALIDATE against this variable, so the
# extraction can stay strict without a blind spot.
KNOWN_TIERS_RE="$(printf '%s\n' "$DEFAULT_TIER_MAP_TEXT" | awk -F'\t' 'NF == 2 { printf "%s%s", sep, $1; sep = "|" }')"
# An empty alphabet already errored above; keep the regex non-empty so `^()$` cannot
# match every token and turn the counter-scans into silent no-ops on the way out.
[ -n "$KNOWN_TIERS_RE" ] || KNOWN_TIERS_RE='\0^NONE'

# MAP entries, whole-file — the same shape the enum-anchored grep uses, minus the
# enum. Deliberately unrestricted rather than region-extracted: it matches only
# genuine table entries in the MAP files today, and a future non-tier
# `'key': 'value'` string map tripping it fails LOUD, which is the safe direction.
scan_unknown_map_entries() {
    local file="$1" tbl="$2" pair m a
    while IFS= read -r pair; do
        [ -z "$pair" ] && continue
        m=$(printf '%s' "$pair" | sed -E "s/^'([^']+)': '([^']+)'$/\2/")
        grep -qE "^($KNOWN_TIERS_RE)\$" <<<"$m" && continue
        a=$(printf '%s' "$pair" | sed -E "s/^'([^']+)': '([^']+)'$/\1/")
        errors+=("UNKNOWN-MODEL: $tbl declares '$a' => '$m', which is not a known tier ($KNOWN_TIERS_RE). Shipped tables carry plugin defaults only; per-repo tiers (including 'fable') belong in config reviewers.modelOverrides.")
    done <<< "$(grep -oE "'[a-z0-9:-]+': '[^']+'" "$file")"
}

# Inline `model:` literals on agentType-bearing lines. The MAP grep above cannot see an inline
# literal at all (`model:` is an unquoted key). A `model:` that is an EXPRESSION (`modelFor(...)`)
# carries no literal and does not match.
scan_unknown_inline_literals() {
    local file="$1" tbl="$2" line m a
    while IFS= read -r line; do
        [ -z "$line" ] && continue
        grep -qE "model: '[^']+'" <<<"$line" || continue
        m=$(printf '%s' "$line" | sed -E "s/.*model: '([^']+)'.*/\1/")
        grep -qE "^($KNOWN_TIERS_RE)\$" <<<"$m" && continue
        a=$(printf '%s' "$line" | sed -E "s/.*agentType: '([^']+)'.*/\1/")
        errors+=("UNKNOWN-MODEL: $tbl dispatches '$a' with inline model '$m', which is not a known tier ($KNOWN_TIERS_RE). Shipped dispatches carry plugin defaults only; per-repo tiers (including 'fable') belong in config reviewers.modelOverrides.")
    done <<< "$(grep -E "agentType: '[a-z0-9:-]+'" "$file")"
}

# --- Map tables: 'agent': 'model' entries (agent may be plugin:-qualified). ---
for tbl in code-review.mjs intake-review.mjs intake-fanout.mjs; do
    file="$WF/$tbl"
    [ -f "$file" ] || { errors+=("MISSING-TABLE: $file not found"); continue; }
    check_inline_default_map "$file" "$tbl"
    scan_unknown_map_entries "$file" "$tbl"
    scan_unknown_inline_literals "$file" "$tbl"
    while IFS= read -r pair; do
        [ -z "$pair" ] && continue
        agent=$(printf '%s' "$pair" | sed -E "s/^'([^']+)': '([^']+)'$/\1/")
        model=$(printf '%s' "$pair" | sed -E "s/^'([^']+)': '([^']+)'$/\2/")
        check_pair "$agent" "$model" "$tbl"
    done <<< "$(grep -oE "'[a-z0-9:-]+': '($KNOWN_TIERS_RE)'" "$file")"

    inline_pairs=$(
        grep -E "agentType: '[a-z0-9:-]+'" "$file" | while IFS= read -r line; do
            grep -qE "model: '($KNOWN_TIERS_RE)'" <<<"$line" || continue
            a=$(printf '%s' "$line" | sed -E "s/.*agentType: '([^']+)'.*/\1/")
            m=$(printf '%s' "$line" | sed -E "s/.*model: '($KNOWN_TIERS_RE)'.*/\1/")
            printf '%s\t%s\n' "$a" "$m"
        done | sort -u
    )
    while IFS=$'\t' read -r agent model; do
        [ -z "$agent" ] && continue
        check_pair "$agent" "$model" "$tbl (inline)"
    done <<< "$inline_pairs"
done

if [ ${#errors[@]} -gt 0 ]; then
    printf '%s\n' "${errors[@]}" >&2
    exit 1
fi
exit 0
