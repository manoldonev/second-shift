#!/usr/bin/env bash
# ledger-lint.sh — structural lint for the Decision Ledger of a plan and, with --receipt, for an
# intake receipt. The contract is the interviewing-baseline skill. Read-only, no network.
#
# Usage: ledger-lint.sh [--receipt] <plan-path>
#        ledger-lint.sh --receipt-version     prints the highest receipt version this lint knows
#
# SECOND_SHIFT_CONFIG     the config that is read for design.provider (default: the
#                         .claude/second-shift.config.json of the receipt's main checkout)
# LEDGER_LINT_REPO_ROOT   set when the receipt is the committed record of a pushed head: the tree its
#                         cited paths resolve against. The `Delegation limits` rules are then off.
#
# Exit: 0 clean, 1 violations (each named on stderr), 2 usage/IO error.
set -euo pipefail

# The receipt version table: each mandated receipt section and the version it is mandated from
# (the Decision Ledger is mandated of every plan, receipt or not, and Design frames by the config,
# so neither is here). interviewing-baseline ("Receipt versions") carries the same table, held
# equal by check-lockstep-pairs.sh. A new mandated section, or a rule that refuses what an earlier
# lint accepted, is a new row at a version that no release knows yet.
RECEIPT_SECTIONS="$(grep -v 'LOCKSTEP-' <<'TABLE'
# LOCKSTEP-BEGIN receipt-versions
| Section | Mandated from |
| --- | --- |
| Open Regions | v1 |
| Surface Inventory | v1 |
| Checks | v1 |
| Fan-out | v1 |
| Intake steps | v2 |
| Knowledge source | v3 |
| Test intent | v4 |
| Options weighed | v6 |
| Exemption rows | v7 |
| Delegation limits | v8 |
# LOCKSTEP-END receipt-versions
TABLE
)"
RECEIPT_VERSION_MAX="$(sed -n 's/^|.*| v\([0-9][0-9]*\) |$/\1/p' <<< "$RECEIPT_SECTIONS" | sort -n | tail -n 1)"

RECEIPT=0
PLAN=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --receipt) RECEIPT=1; shift ;;
    --receipt-version) echo "$RECEIPT_VERSION_MAX"; exit 0 ;;
    -h|--help) awk 'NR > 1 && /^set -euo pipefail/ {exit} NR > 1' "$0"; exit 0 ;;
    -*) echo "ledger-lint: unknown option: $1" >&2; exit 2 ;;
    *)
      [[ -z "$PLAN" ]] || { echo "ledger-lint: unexpected argument: $1" >&2; exit 2; }
      PLAN="$1"; shift ;;
  esac
done

[[ -n "$PLAN" ]] || { echo "ledger-lint: usage: ledger-lint.sh [--receipt] <plan-path>" >&2; exit 2; }
[[ -f "$PLAN" ]] || { echo "ledger-lint: plan file not found: $PLAN" >&2; exit 2; }

VIOLATIONS=0
violate() { echo "ledger-lint: VIOLATION: $1" >&2; VIOLATIONS=$((VIOLATIONS + 1)); }

# Mechanical canonical of the interviewing-baseline provenance enum.
# SINGLE-SITED, and deliberately: this file holds the only MACHINE copy of the enum. The
# prose mirrors in interviewing-baseline are a markdown table, which neither relation can
# compare against a shell assignment. Guarded behaviorally by ledger-lint-selftest.sh.
PROVENANCE_ENUM='user-answered|user-delegated|codebase-derived|deferred|ticket-sourced'
EMPTY_FORM='No decisions to record. The code settles every choice.'
EMPTY_FORM_OLD='No material decisions — all choices codebase-derived.'   # older records carry it; still accepted

# Receipt-mode vocabulary. Single-sited on purpose: nothing else copies these, so
# they need no lockstep row.
KIND_ENUM='intent|fact|open'
INTENT_PROVENANCE='user-answered|user-delegated|ticket-sourced'
FACT_PROVENANCE='codebase-derived|ticket-sourced'
DISPOSITION_ENUM='pause-and-ask|reversible-default-and-flag'
OPEN_EMPTY_FORM='No open regions. Every decision in scope is settled.'
OPEN_EMPTY_FORM_OLD='No open regions — every decision in scope is ratified.'   # older records carry it; still accepted
SURFACE_DISPOSITION_ENUM='decided|contract|out-of-scope'
CONTRACT_LABELS='Inputs Outputs Errors'
SURFACE_EMPTY_FORM='No user-visible surface — this change renders nothing a user reads.'
CHECKS_EMPTY_FORM='No ticket-specific checks. The configured checks cover this change.'
CHECKS_EMPTY_FORM_OLD='No ticket-specific checks — the configured lanes cover this change.'   # older records carry it; still accepted
FANOUT_OPERATOR_SKIP='^[[:space:]]*Fan-out:[[:space:]]*skipped[[:space:]]*(—|–|-|:)?[[:space:]]*by the operator([^[:alnum:]_]|$)'
INTAKE_STEP_KEYS='Requirements|Split|Explore|Fan-out|Dup-scan|Post-merge scan|Sizing'
KS_NONE='Knowledge source: none declared'
KS_PROVIDER_NAME='[^[:space:]:]+:[^[:space:]:]+'   # the namespaced agent type, <plugin>:<agent>

# The receipt's version, from its `Receipt:` line (receipt check 0 below); v1 until read.
RECEIPT_V=1
mandated() { # mandated <section title as in RECEIPT_SECTIONS> — 0 when this receipt's version mandates it
  local since
  since="$(awk -F'|' -v s="$1" '{t = $2; gsub(/^ +| +$/, "", t)} t == s {v = $3; gsub(/[ v]/, "", v); print v; exit}' <<< "$RECEIPT_SECTIONS")"
  [[ -n "$since" ]] || { echo "ledger-lint: internal: the receipt version table has no row for '$1'" >&2; exit 2; }
  (( RECEIPT_V >= since ))
}

# The scheduler's section reader, its awk byte for byte (run.sh `section_of`): exact title at
# any depth, case-folded, ANY heading closes, the FIRST such section decides. The lint must
# read the section the scheduler reads, or a receipt that lints clean can still refuse there.
section_of() { # section_of <title-regex> <path>
  awk -v h="$1" 'on && /^#+[[:space:]]/ {on=0; done=1} !done && tolower($0) ~ ("^#+[[:space:]]+" h "[[:space:]]*$") {on=1; next} on' "$2"
}
has_section() { # has_section <title-regex> <path>
  grep -qiE "^#+[[:space:]]+$1[[:space:]]*\$" "$2"
}

# `design.provider` from the config the scheduler reads. Prints the provider or nothing; exits
# 2 when a present config cannot be read, because "no provider" and "a config this could not
# read" are different facts, and the second would silently waive the frames section.
design_provider() { # design_provider <receipt-path>
  local cfg="${SECOND_SHIFT_CONFIG:-}" common
  if [[ -z "$cfg" ]]; then
    common="$(git -C "$(dirname "$1")" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 0
    cfg="$(dirname "$common")/.claude/second-shift.config.json"
  fi
  [[ -f "$cfg" ]] || return 0
  command -v jq >/dev/null 2>&1 || { echo "ledger-lint: jq is required to read $cfg" >&2; exit 2; }
  jq -e . "$cfg" >/dev/null 2>&1 || { echo "ledger-lint: config $cfg is present but not JSON" >&2; exit 2; }
  jq -r '.design.provider // empty' "$cfg"
}

# The section detector, ONE copy.
has_ledger_section() { # has_ledger_section <path>
  grep -qiE '^(#{1,6}[[:space:]]+|\*\*)[[:space:]]*decision ledger' "$1"
}

# quoting-safe whitespace trim — xargs aborts on quotes/apostrophes/backslashes in cells
trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# A receipt's `codebase-derived` row names its evidence in the Resolution cell, anywhere in
# it (the decided value usually comes first), in one of two forms:
#   run: `<command>` → <decisive output>     executed at intake; `->` is the arrow too, and the
#                                            command may sit in a double-backtick span
#   cited (convention|adr): <path:line>      the fact cannot be executed
#   cited (kb): <kb-page>                    adopted from the knowledge source's answer, the page
#                                            copied from its Sources: list (the form is checked,
#                                            never that the page exists)
# `run:` and `cited` are case-insensitive. A `|` in the command or output is escaped as `\|`,
# which the row loop has already masked, so it never splits a cell here. A row recording an
# agent's choice rather than a fact is not `codebase-derived` at all, so the reason enum has no
# catch-all.
CITED_REASON_ENUM='convention|adr|kb'
CITED_FORMS="'cited (convention|adr): <path:line>' or 'cited (kb): <kb-page>'"
EVIDENCE_EDGE='(^|[^A-Za-z0-9_-])'
RUN_TOKEN="${EVIDENCE_EDGE}[Rr][Uu][Nn]:[[:space:]]*"
CITED_TOKEN="${EVIDENCE_EDGE}[Cc][Ii][Tt][Ee][Dd][[:space:]]*"
# A code span holding at least one non-blank character: double-backtick first, so a command
# carrying its own backticks reads as one span.
# shellcheck disable=SC2016  # markdown backticks
CODE_SPAN='(``([^`]|`[^`])*[^`[:space:]]([^`]|`[^`])*``|`[^`]*[^`[:space:]][^`]*`)'
RUN_FORM="${RUN_TOKEN}${CODE_SPAN}[[:space:]]*(→|->)[[:space:]]*[^[:space:]]"
CITED_FORM="${CITED_TOKEN}\\((${CITED_REASON_ENUM})\\):[[:space:]]*[^[:space:]]"
CITED_ANY="${CITED_TOKEN}(\\(([^)]*)\\))?[[:space:]]*:"

check_evidence() { # check_evidence <row-id> <resolution-cell, pipes masked>
  local id="$1" cell="$2" shown reason
  [[ "$cell" =~ $RUN_FORM || "$cell" =~ $CITED_FORM ]] && return 0
  # Violation text shows the cell as the author wrote it, never the internal placeholder.
  shown="${cell//__LEDGER_LINT_PIPE__/\\|}"
  if [[ "$cell" =~ $CITED_ANY ]]; then
    reason="${BASH_REMATCH[3]:-}"
    reason="$(trim "${reason//__LEDGER_LINT_PIPE__/\\|}")"
    if [[ -z "$reason" ]]; then
      violate "$id row: 'cited' names no reason — the form is $CITED_FORMS: $shown"
    elif ! [[ "$reason" =~ ^(${CITED_REASON_ENUM})$ ]]; then
      violate "$id row: cited reason '$reason' not in {${CITED_REASON_ENUM//|/ | }} — a row that records a choice rather than a fact is not codebase-derived: ask it, and record it user-answered or user-delegated: $shown"
    elif [[ "$reason" == kb ]]; then
      violate "$id row: 'cited (kb):' names no source after the colon (the page, copied from the answer's Sources: list): $shown"
    else
      violate "$id row: 'cited ($reason):' names no source after the colon (a path:line): $shown"
    fi
  elif [[ "$cell" =~ $RUN_TOKEN ]]; then
    if [[ "$cell" =~ ${RUN_TOKEN}${CODE_SPAN} ]]; then
      violate "$id row: 'run:' needs the decisive output after an arrow — 'run: \`<command>\` → <output>' (or '->'): $shown"
    else
      violate "$id row: 'run:' needs a non-empty command in a code span — 'run: \`<command>\` → <output>': $shown"
    fi
  else
    violate "$id row: a codebase-derived receipt row states its evidence in the Resolution cell — 'run: \`<command>\` → <decisive output>' for a fact checked at intake, or $CITED_FORMS for one that cannot be run: $shown"
  fi
}

row_index() { # row_index <D-id> — prints its index in ROW_IDS, or returns 1
  local i
  for i in ${ROW_IDS[@]+"${!ROW_IDS[@]}"}; do
    [[ "${ROW_IDS[$i]}" == "$1" ]] && { printf '%s' "$i"; return 0; }
  done
  return 1
}

OPTIONS_PROVENANCE='user-answered|user-delegated'
ledger_bullets() { # the `- D-n:` lines of the Decision Ledger section
  awk '{sub(/\r$/, "")} on && /^#+[[:space:]]/ {exit} tolower($0) ~ /^(#+[[:space:]]+|\*\*)[[:space:]]*decision ledger/ {on = 1; next} on && /^- D-[0-9]+:/' "$PLAN"
}
lettered_options() { # lettered_options <text> — how many distinct (a), (b) markers it has
  { grep -oE '\([a-z]\)' <<< "$1" || true; } | sort -u | wc -l | tr -d ' '
}
check_options_weighed() {
  local bullets i id prov line body n
  bullets="$(ledger_bullets)"
  for i in ${ROW_IDS[@]+"${!ROW_IDS[@]}"}; do
    id="${ROW_IDS[$i]}"; prov="${ROW_PROVENANCES[$i]}"
    [[ "${ROW_KINDS[$i]}" == intent && "$prov" =~ ^(${OPTIONS_PROVENANCE})$ ]] || continue
    line="$(grep -m 1 -E "^- ${id}:" <<< "$bullets" || true)"
    if [[ -z "$line" ]]; then
      violate "$id row: an intent row with provenance '$prov' owes a '- $id:' bullet in the Decision Ledger section's 'Options weighed:' list — the options weighed, '(a) …; (b) …', or '- $id: fact question — <answer>'"
      continue
    fi
    body="${line#*:}"
    [[ "$body" =~ ^[[:space:]]*fact[[:space:]]+question[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]] && continue
    n="$(lettered_options "$body")"
    (( n >= 2 )) && continue
    (( n == 1 )) && grep -qi 'only viable option' <<< "$body" && continue
    violate "$id row: its '- $id:' bullet names $n lettered option(s) — a decision bullet names at least two, '(a)' and '(b)'; a single confirmed option says 'only viable option'; a fact answer is '- $id: fact question — <answer>': $line"
  done
}

PLAIN_OPTION='No new mechanism'
PLAIN_NONE_FOUND="${PLAIN_OPTION}: none found (—|–|-) search[[:space:]]+[^[:space:]]"
COMMENT_LINK='https://[^[:space:])>]*[#?&][^[:space:])>]*[Cc][Oo][Mm][Mm][Ee][Nn][Tt]'
OPERATOR_DECIDES="ask the operator and record the row user-answered, or park it as a deferred row under a pause-and-ask region"
plain_option_ok() { # plain_option_ok <bullet> — 0 when it has one of the two forms a delegation may take
  local labeled chosen
  [[ "$1" != *"$PLAIN_OPTION: in the question text"* ]] || return 1
  labeled="$({ grep -oE "\([a-z]\)[[:space:]]+$PLAIN_OPTION" <<< "$1" || true; } | cut -c1-3 | sort -u)"
  if [[ -z "$labeled" ]]; then
    [[ "$1" =~ $PLAIN_NONE_FOUND ]]
    return
  fi
  chosen="$({ grep -oiE 'chose[[:space:]]+\([a-z]\)' <<< "$1" || true; } | { grep -oE '\(.\)' || true; } | sort -u)"
  [[ "$labeled" == '('?')' && "$chosen" == "$labeled" ]]
}
check_delegation_limits() {
  local bullets i id prov kind res line n
  bullets="$(ledger_bullets)"
  for i in ${ROW_IDS[@]+"${!ROW_IDS[@]}"}; do
    id="${ROW_IDS[$i]}"; prov="${ROW_PROVENANCES[$i]}"; kind="${ROW_KINDS[$i]}"; res="${ROW_RESOLUTIONS[$i]}"
    if [[ "$prov" == user-delegated && "$kind" == intent && "$res" == *'Departs from '* ]]; then
      violate "$id row: a delegated row departs from the ticket — a delegation does not cover that: keep the ticket's text, or $OPERATOR_DECIDES"
    fi
    if [[ "$prov" == ticket-sourced && "$kind" == intent && "$res" == *https://* && ! "$res" =~ $COMMENT_LINK ]]; then
      violate "$id row: an intent row that is 'ticket-sourced' links no ticket comment — the link has the word 'comment' after a '#', a '?' or a '&' ('#issuecomment-<n>', '?focusedCommentId=<n>'): link the comment where the operator decided, or $OPERATOR_DECIDES"
    fi
    while IFS= read -r line; do
      [[ -n "$line" ]] || continue
      if [[ "$prov" == user-delegated && "$line" == *"$PLAIN_OPTION"* ]] && ! plain_option_ok "$line"; then
        violate "$id row: a delegated bullet with the words '$PLAIN_OPTION' passes in two forms only — '(x) $PLAIN_OPTION' with each 'chose (x)' on that letter, or no such letter and '$PLAIN_OPTION: none found — search <cmd>'. A delegation does not cover turning down the plain option: choose it, or $OPERATOR_DECIDES: $line"
      fi
      if [[ "$kind" == fact ]]; then
        n="$(lettered_options "${line#*:}")"
        (( n < 2 )) || violate "$id row: a fact row has a bullet with $n lettered options — a choice is not a fact: $OPERATOR_DECIDES, or drop the bullet when the row records no choice: $line"
      fi
    done < <(grep -E "^- ${id}:" <<< "$bullets" || true)
  done
}

check_exemption_row() { # check_exemption_row <AC id> <exempt|holds|unchecked> <the line's text after the id>
  local cited d idx
  cited="$({ grep -oE "${EVIDENCE_EDGE}D-[0-9]+" <<< "$3" || true; } | { grep -oE 'D-[0-9]+' || true; } | tr '\n' ' ')"
  for d in $cited; do
    idx="$(row_index "$d")" || continue
    [[ "${ROW_KINDS[$idx]}" == intent ]] && return 0
  done
  violate "Test intent marks $1 $2, but the line cites ${cited:+only ${cited% }, which is }no declared row of Kind 'intent' — name the row that records the operator's decision, '$1: $2 — <reason> (D-n)'; with no such decision, ask the operator and record the answer, or state the behavior the test must prove"
}

# ---- Check 1: section header -------------------------------------------------
if ! has_ledger_section "$PLAN"; then
  violate "missing mandated section: Decision Ledger (run plan-interview; trivial work uses the explicit empty form)"
  echo "ledger-lint: FAIL — $VIOLATIONS violation(s)" >&2
  exit 1
fi

# ---- Check 2/3: rows or explicit empty form ----------------------------------
ROW_COUNT=0
declare -a ROW_IDS=()
declare -a ROW_RESOLUTIONS=()
declare -a ROW_KINDS=()
declare -a ROW_PROVENANCES=()
declare -a OPEN_CITATIONS=()

# An N-column row splits into N+1 cells: the leading empty before the first pipe,
# then one per column. A row with trailing whitespace after the closing pipe adds
# one more, blank. Receipt mode adds the Kind cell, so the expected arity shifts
# by one; the parse is otherwise identical, so the count lives in a variable
# rather than in two copies of the loop.
#
# EXACT, never a range. A [min,max] pair wide enough to tolerate the optional
# trailing blank in one mode overlaps the next mode's canonical arity — measured:
# `[5,6]` accepts a canonical FIVE-column row, so a receipt would have linted
# clean in default mode with its Kind cell simply unread, and the two modes would
# have quietly collapsed into one permissive parser.
EXPECTED_CELLS=5
COLUMN_SHAPE='4 columns: ID | Decision | Resolution | Provenance'
if (( RECEIPT == 1 )); then
  EXPECTED_CELLS=6
  COLUMN_SHAPE='5 columns: ID | Decision | Resolution | Provenance | Kind'
fi

# Drop ONE trailing blank cell, and only when dropping it lands on the expected
# arity. Unconditional stripping would turn a row with a genuinely empty last
# column into a "malformed row" report instead of the specific violation that
# empty cell earns.
normalize_arity() { # normalize_arity <n-cells> <last-cell> <expected>
  if (( $1 == $3 + 1 )) && [[ -z "$(trim "$2")" ]]; then
    echo "$3"
  else
    echo "$1"
  fi
}

while IFS= read -r line; do
  masked="${line//\\|/__LEDGER_LINT_PIPE__}"
  IFS='|' read -r -a cells <<< "$masked"
  ncells="$(normalize_arity "${#cells[@]}" "${cells[$(( ${#cells[@]} - 1 ))]}" "$EXPECTED_CELLS")"
  if (( ncells != EXPECTED_CELLS )); then
    violate "malformed ledger row (expected $COLUMN_SHAPE; a '|' inside a cell is escaped as '\\|'): $line"
    continue
  fi
  id="$(trim "${cells[1]}")"
  decision="$(trim "${cells[2]}")"
  resolution="$(trim "${cells[3]}")"
  provenance="$(trim "${cells[4]}")"
  ROW_IDS+=("$id")
  ROW_RESOLUTIONS+=("$resolution")
  ROW_PROVENANCES+=("$provenance")
  row_kind=""
  if (( RECEIPT == 1 )); then row_kind="$(trim "${cells[5]}")"; fi
  ROW_KINDS+=("$row_kind")
  ROW_COUNT=$((ROW_COUNT + 1))
  [[ -n "$decision" ]] || violate "$id row has an empty Decision cell"
  [[ -n "$resolution" ]] || violate "$id row has an empty Resolution cell"
  if ! [[ "$provenance" =~ ^(${PROVENANCE_ENUM})$ ]]; then
    violate "$id row: provenance '$provenance' not in {${PROVENANCE_ENUM//|/ | }} ('assumed' is not legal — ask, ground, or defer)"
  fi
  # Check 4: a ticket-sourced row must cite the comment it adopted. Without the
  # citation the value is indistinguishable from an assumption, which is the
  # failure mode the closed enum exists to prevent. Tracker-neutral on purpose.
  if [[ "$provenance" == "ticket-sourced" && "$resolution" != *"https://"* ]]; then
    violate "$id row: 'ticket-sourced' provenance requires the Resolution cell to cite the source comment by URL (https://...)"
  fi
  # Receipt check: a codebase-derived row states its evidence — the command it ran,
  # or why the fact is only cited.
  if (( RECEIPT == 1 )) && [[ "$provenance" == "codebase-derived" ]]; then
    check_evidence "$id" "$resolution"
  fi

  # ---- Receipt check A: the provenance bar ---------------------------------
  # The whole point of the Kind axis. An `intent` row asserts a human resolved
  # it, so only the human-attributed provenance values may back that claim;
  # everything else is a derived fact or a parked decision wearing an intent
  # label, which is the comprehension debt this bar exists to count.
  if (( RECEIPT == 1 )); then
    kind="$(trim "${cells[5]}")"
    case "$kind" in
      intent)
        if ! [[ "$provenance" =~ ^(${INTENT_PROVENANCE})$ ]]; then
          violate "$id row: kind 'intent' requires provenance from {${INTENT_PROVENANCE//|/ | }}, got '$provenance' — an intent-resolving row backed by a derived or parked provenance names no human decision. Ask the human, or reclassify the row (kind 'fact' for a derived fact, kind 'open' mapped to a declared open region)."
        fi
        ;;
      fact)
        if ! [[ "$provenance" =~ ^(${FACT_PROVENANCE})$ ]]; then
          violate "$id row: kind 'fact' requires provenance from {${FACT_PROVENANCE//|/ | }}, got '$provenance'"
        fi
        ;;
      open)
        if [[ "$provenance" != "deferred" ]]; then
          violate "$id row: kind 'open' requires provenance 'deferred', got '$provenance'"
        fi
        # A parked decision that names no region is indistinguishable from a
        # silent assumption — the exact failure the closed enum exists to stop.
        region="$(printf '%s' "$resolution" | grep -oE 'OR-[0-9]+' | head -n1 || true)"
        if [[ -z "$region" ]]; then
          violate "$id row: kind 'open' must cite the declared open region it falls under (an OR-n id) in its Resolution cell"
        else
          OPEN_CITATIONS+=("$id $region")
        fi
        ;;
      *)
        violate "$id row: kind '$kind' not in {${KIND_ENUM//|/ | }}"
        ;;
    esac
  fi
done < <(grep -E '^\|[[:space:]]*D-[0-9]+[[:space:]]*\|' "$PLAN" || true)

if (( ROW_COUNT == 0 )); then
  grep -qF -e "$EMPTY_FORM" -e "$EMPTY_FORM_OLD" "$PLAN" || \
    violate "Decision Ledger has no rows and no explicit empty form ('$EMPTY_FORM')"
fi

# ---- Check 4: duplicate ids ---------------------------------------------------
if (( ${#ROW_IDS[@]} > 0 )); then
  dupes=$(printf '%s\n' "${ROW_IDS[@]}" | sort | uniq -d)
  [[ -z "$dupes" ]] || violate "duplicate ledger rows for: $(echo "$dupes" | tr '\n' ' ')"
fi

# ---- Receipt check B: open regions are receipt content ------------------------
# A receipt that declares nothing open is making a claim ("I know everything that
# matters"), and the point of the section is to make that claim explicit rather
# than implicit. The lint requires the section and the shape; whether ZERO open
# regions is honest for the scope at hand is a reviewer judgment, not a script's
# — the Receipt stage's implementability probe catches over-claimed completeness.
OPEN_ROW_COUNT=0
SURFACE_ROW_COUNT=0
CHECK_COUNT=0
FRAME_ROW_COUNT=0
FANOUT_ROW_COUNT=0
STEP_COUNT=0
if (( RECEIPT == 1 )); then
  # ---- Receipt check 0: the version line, and one title per section ----------------
  # Read first: the version decides which sections the checks below mandate. Lines at the start
  # of a line only, so a receipt quoted in the indented Fan-out snapshot is not read as this one's.
  RECEIPT_LINES="$(awk '/^##+[[:space:]]/ {sec = 1} tolower($0) ~ /^receipt:/ {sub(/\r$/, ""); print (sec ? "in" : "top") "\t" $0}' "$PLAN")"
  if [[ -n "$RECEIPT_LINES" ]]; then
    n_receipt="$(grep -c . <<< "$RECEIPT_LINES")"
    (( n_receipt == 1 )) || violate "the receipt carries $n_receipt 'Receipt:' lines — it names its version once, before its first '##' heading"
    while IFS=$'\t' read -r where line; do
      [[ "$where" == top ]] || violate "'Receipt:' line inside a '##' section — it goes once, before the first '##' heading: $line"
    done <<< "$RECEIPT_LINES"
    first="$(head -n 1 <<< "$RECEIPT_LINES" | cut -f2-)"
    if [[ "$first" =~ ^Receipt:[[:space:]]*v([0-9]+)[[:space:]]*$ ]] && (( 10#${BASH_REMATCH[1]} >= 1 )); then
      RECEIPT_V=$(( 10#${BASH_REMATCH[1]} ))
      if (( RECEIPT_V > RECEIPT_VERSION_MAX )); then
        violate "the receipt is v$RECEIPT_V, newer than this lint knows (v$RECEIPT_VERSION_MAX) — it was written by a newer intake-toolkit than the one linting it; update intake-toolkit"
        RECEIPT_V=$RECEIPT_VERSION_MAX
      fi
    else
      violate "malformed version line (the form is 'Receipt: v<N>', N from 1): $first"
    fi
  fi
  while IFS= read -r title; do
    [[ -n "$title" ]] && violate "section title '$title' is used twice — every reader takes the first copy, so the second is never read: merge them, or rename one"
  done < <(awk '/^#+[[:space:]]/ {t = $0; sub(/\r$/, "", t); sub(/^#+[[:space:]]+/, "", t); sub(/[[:space:]]+$/, "", t); if (seen[tolower(t)]++ == 1) print t}' "$PLAN")

  declare -a OPEN_IDS=()
  declare -a OPEN_DISPS=()
  if ! grep -qiE '^(#{1,6}[[:space:]]+|\*\*)[[:space:]]*open regions' "$PLAN" && mandated 'Open Regions'; then
    violate "missing mandated receipt section: Open Regions (declare the regions you deliberately left open with a disposition, or state the explicit empty form '$OPEN_EMPTY_FORM')"
  fi

  while IFS= read -r line; do
    masked="${line//\\|/__LEDGER_LINT_PIPE__}"
    IFS='|' read -r -a cells <<< "$masked"
    # 3-column row: leading-empty, id, region, disposition — same arity discipline
    # as the ledger loop above.
    ncells="$(normalize_arity "${#cells[@]}" "${cells[$(( ${#cells[@]} - 1 ))]}" 4)"
    if (( ncells != 4 )); then
      violate "malformed open-region row (expected 3 columns: ID | Region | Disposition): $line"
      continue
    fi
    or_id="$(trim "${cells[1]}")"
    or_region="$(trim "${cells[2]}")"
    or_disp="$(trim "${cells[3]}")"
    OPEN_IDS+=("$or_id")
    OPEN_DISPS+=("$or_disp")
    OPEN_ROW_COUNT=$((OPEN_ROW_COUNT + 1))
    [[ -n "$or_region" ]] || violate "$or_id row has an empty Region cell"
    if ! [[ "$or_disp" =~ ^(${DISPOSITION_ENUM})$ ]]; then
      violate "$or_id row: disposition '$or_disp' not in {${DISPOSITION_ENUM//|/ | }} — an open region with no disposition is an unowned gap, not a declared one"
    fi
  done < <(grep -E '^\|[[:space:]]*OR-[0-9]+[[:space:]]*\|' "$PLAN" || true)

  if (( OPEN_ROW_COUNT == 0 )); then
    grep -qF -e "$OPEN_EMPTY_FORM" -e "$OPEN_EMPTY_FORM_OLD" "$PLAN" || \
      violate "Open Regions has no rows and no explicit empty form ('$OPEN_EMPTY_FORM')"
  fi

  if (( ${#OPEN_IDS[@]} > 0 )); then
    or_dupes=$(printf '%s\n' "${OPEN_IDS[@]}" | sort | uniq -d)
    [[ -z "$or_dupes" ]] || violate "duplicate open-region rows for: $(echo "$or_dupes" | tr '\n' ' ')"
  fi

  # ---- Receipt check C: every parked row maps to a DECLARED region ------------
  # Citing OR-7 when the section declares OR-1 and OR-2 is worse than citing
  # nothing: it reads as a mapped, owned gap in every downstream artifact.
  if (( ${#OPEN_CITATIONS[@]} > 0 )); then
    for citation in "${OPEN_CITATIONS[@]}"; do
      cited_row="${citation%% *}"
      cited_region="${citation##* }"
      found=0
      if (( ${#OPEN_IDS[@]} > 0 )); then
        for or_id in "${OPEN_IDS[@]}"; do
          if [[ "$or_id" == "$cited_region" ]]; then
            found=1
            break
          fi
        done
      fi
      if (( found == 0 )); then
        violate "$cited_row row cites open region '$cited_region', which the Open Regions section does not declare"
      fi
    done
  fi

  # ---- Receipt check D: the surface inventory ---------------------------------
  # The ledger's exit criterion is "the register is empty", where the register is
  # whatever the interview chose to admit — so an interview that never asked about
  # the empty state exits satisfied. The inventory is the independent axis: the
  # surfaces and states the work implies, each one accounted for. `decided` cites
  # the ledger row that decides it; `out-of-scope` says why not. A script cannot
  # judge whether the enumeration was complete, but it can refuse an inventory
  # that leaves a listed surface unaccounted for.
  declare -a SURFACE_IDS=()
  declare -a SURFACE_CITATIONS=()
  declare -a CONTRACT_CITATIONS=()
  declare -a DECIDED_CITATIONS=()
  if ! grep -qiE '^(#{1,6}[[:space:]]+|\*\*)[[:space:]]*surface inventory' "$PLAN" && mandated 'Surface Inventory'; then
    violate "missing mandated receipt section: Surface Inventory (enumerate the surfaces and states this work implies — each one 'decided (D-n)', 'contract (D-n)' for an interface that other code calls or parses, or 'out-of-scope — <reason>' — or state the explicit empty form '$SURFACE_EMPTY_FORM')"
  fi

  while IFS= read -r line; do
    masked="${line//\\|/__LEDGER_LINT_PIPE__}"
    IFS='|' read -r -a cells <<< "$masked"
    # 3-column row: leading-empty, id, surface, disposition — same arity
    # discipline as the two loops above.
    ncells="$(normalize_arity "${#cells[@]}" "${cells[$(( ${#cells[@]} - 1 ))]}" 4)"
    if (( ncells != 4 )); then
      violate "malformed surface row (expected 3 columns: ID | Surface | Disposition): $line"
      continue
    fi
    s_id="$(trim "${cells[1]}")"
    s_surface="$(trim "${cells[2]}")"
    s_disp="$(trim "${cells[3]}")"
    SURFACE_IDS+=("$s_id")
    SURFACE_ROW_COUNT=$((SURFACE_ROW_COUNT + 1))
    [[ -n "$s_surface" ]] || violate "$s_id row has an empty Surface cell"

    # The disposition token is a PREFIX of the cell, because both values carry a
    # payload after it. Anchored on a non-word boundary so `decided (D-3)` and
    # `decided(D-3)` both read as `decided` while `decidedly` does not.
    s_token=""
    if [[ "$s_disp" =~ ^(${SURFACE_DISPOSITION_ENUM})([^A-Za-z0-9-]|$) ]]; then
      s_token="${BASH_REMATCH[1]}"
    fi
    case "$s_token" in
      decided|contract)
        # An uncited `decided` is the inventory's version of a silent assumption:
        # it claims a decision exists without naming one, so nothing downstream
        # can check that it does.
        d_ref="$(printf '%s' "$s_disp" | grep -oE 'D-[0-9]+' | head -n1 || true)"
        if [[ -z "$d_ref" ]]; then
          violate "$s_id row: disposition '$s_token' must cite the ledger row that decides it (a D-n id)"
        else
          SURFACE_CITATIONS+=("$s_id $d_ref")
          if [[ "$s_token" == decided ]]; then
            DECIDED_CITATIONS+=("$s_id $d_ref")
          else
            CONTRACT_CITATIONS+=("$s_id $d_ref")
          fi
        fi
        ;;
      out-of-scope)
        # Scoping a surface out is a legitimate answer; scoping it out silently is
        # the batch-blessing move in miniature, so the reason is the whole content
        # of the row.
        if ! [[ "${s_disp#*out-of-scope}" =~ [A-Za-z0-9] ]]; then
          violate "$s_id row: disposition 'out-of-scope' must carry the reason it is out of scope"
        fi
        ;;
      *)
        violate "$s_id row: disposition '$s_disp' not in {${SURFACE_DISPOSITION_ENUM//|/ | }} — a listed surface that is not decided, not a contract and not explicitly scoped out is the gap this section exists to make countable"
        ;;
    esac
  done < <(grep -E '^\|[[:space:]]*S-[0-9]+[[:space:]]*\|' "$PLAN" || true)

  if (( SURFACE_ROW_COUNT == 0 )); then
    grep -qF "$SURFACE_EMPTY_FORM" "$PLAN" || \
      violate "Surface Inventory has no rows and no explicit empty form ('$SURFACE_EMPTY_FORM')"
  fi

  if (( ${#SURFACE_IDS[@]} > 0 )); then
    s_dupes=$(printf '%s\n' "${SURFACE_IDS[@]}" | sort | uniq -d)
    [[ -z "$s_dupes" ]] || violate "duplicate surface rows for: $(echo "$s_dupes" | tr '\n' ' ')"
  fi

  # A `decided` row citing a D-n the ledger never declares is the dangling-citation
  # failure again — it reads as a covered surface everywhere downstream.
  if (( ${#SURFACE_CITATIONS[@]} > 0 )); then
    for citation in "${SURFACE_CITATIONS[@]}"; do
      cited_row="${citation%% *}"
      cited_decision="${citation##* }"
      found=0
      if (( ${#ROW_IDS[@]} > 0 )); then
        for d_id in "${ROW_IDS[@]}"; do
          if [[ "$d_id" == "$cited_decision" ]]; then
            found=1
            break
          fi
        done
      fi
      if (( found == 0 )); then
        violate "$cited_row row cites decision '$cited_decision', which the Decision Ledger does not declare"
      fi
    done
  fi

  # A row parked under a reversible-default-and-flag region carries the default the build applies,
  # so it decides the surface; a pause-and-ask row waits for an answer nobody has given.
  if (( ${#DECIDED_CITATIONS[@]} > 0 && ${#OPEN_CITATIONS[@]} > 0 )); then
    for citation in "${DECIDED_CITATIONS[@]}"; do
      cited_row="${citation%% *}"
      cited_decision="${citation##* }"
      for open_citation in "${OPEN_CITATIONS[@]}"; do
        [[ "${open_citation%% *}" == "$cited_decision" ]] || continue
        cited_region="${open_citation##* }"
        for i in "${!OPEN_IDS[@]}"; do
          if [[ "${OPEN_IDS[$i]}" == "$cited_region" && "${OPEN_DISPS[$i]}" == pause-and-ask ]]; then
            violate "$cited_row row: decided surface cites $cited_decision, an open row under pause-and-ask region $cited_region — nothing decides the surface until that question is answered, so ask it and cite the row that records the answer, or scope the surface out"
            break
          fi
        done
        break
      done
    done
  fi

  # A `contract` surface is one that code outside the change calls or parses. Only D-n rows bind
  # the build, so the cited row carries the shape: a parked row decides none, and a convention
  # pointer the repo does not hold is one the build cannot read. `cited (kb)` names a page, not
  # a repo path, so it is not resolved.
  CT_ROOT=""
  CT_ROOT_READ=0
  if (( ${#CONTRACT_CITATIONS[@]} > 0 )); then
    for citation in "${CONTRACT_CITATIONS[@]}"; do
      cited_row="${citation%% *}"
      cited_decision="${citation##* }"
      idx=-1
      for i in "${!ROW_IDS[@]}"; do
        if [[ "${ROW_IDS[$i]}" == "$cited_decision" ]]; then idx=$i; break; fi
      done
      (( idx >= 0 )) || continue
      if [[ "${ROW_KINDS[$idx]}" == open ]]; then
        violate "$cited_row row: contract surface cites $cited_decision, an open row — a caller-facing shape is decided at intake, so decide it and cite the row that does"
        continue
      fi
      ct_res="${ROW_RESOLUTIONS[$idx]}"
      for label in $CONTRACT_LABELS; do
        [[ "$ct_res" =~ (^|[^A-Za-z0-9_])${label}:[[:space:]]*[^[:space:]] ]] || \
          violate "$cited_row row: contract surface cites $cited_decision, whose Resolution has no '$label:' sentence — state the shape as 'Inputs: …', 'Outputs: …' and 'Errors: …', each of them 'none — <reason>' when there is none"
      done
      while IFS= read -r ref; do
        [[ -n "$ref" ]] || continue
        path="$(trim "${ref#*):}")"
        path="${path//\`/}"
        while [[ "$path" =~ [.,\;\)]$ ]]; do path="${path%?}"; done
        [[ "$path" =~ ^(.*):[0-9]+(-[0-9]+)?$ ]] && path="${BASH_REMATCH[1]}"
        if [[ "$path" == /* || "/$path/" == *"/../"* ]]; then
          violate "$cited_row row: contract surface cites $cited_decision, whose evidence names a path outside this repo: $path — cite a file in this repo, relative to its root, or spell the shape out"
          continue
        fi
        if (( CT_ROOT_READ == 0 )); then
          CT_ROOT_READ=1
          # a copy of a record linted outside its checkout names the tree its paths resolve against
          if [[ -n "${LEDGER_LINT_REPO_ROOT:-}" ]]; then
            CT_ROOT="$LEDGER_LINT_REPO_ROOT"
          elif common="$(git -C "$(dirname "$PLAN")" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
            CT_ROOT="$(dirname "$common")"
          fi
        fi
        if [[ -z "$CT_ROOT" ]]; then
          violate "$cited_row row: contract surface cites $cited_decision, whose evidence names $path, and the receipt is not in a git checkout — the path is checked against the repo the receipt sits in"
        elif [[ ! -e "$CT_ROOT/$path" ]]; then
          violate "$cited_row row: contract surface cites $cited_decision, whose evidence names a path this repo does not have: $path — fix the pointer, or spell the shape out"
        fi
      done < <(grep -oiE "${EVIDENCE_EDGE}cited[[:space:]]*\\((convention|adr)\\):[[:space:]]*[^[:space:]]+" <<< "$ct_res" || true)
    done
  fi

  # ---- Receipt check E: the checks the scheduler runs ---------------------------
  # An absent section is a silent claim that nothing beyond the configured lanes verifies
  # this change, so it is mandatory, with an empty form, like the two sections above.
  if ! has_section 'checks' "$PLAN"; then
    mandated 'Checks' && violate "missing mandated receipt section: Checks (list the ticket-specific commands the scheduler runs against the pushed head, one per line as '- cmd', or state the explicit empty form '$CHECKS_EMPTY_FORM')"
  else
    CHECKS_SEC="$(section_of 'checks' "$PLAN")"
    while IFS= read -r line; do
      # Classify every line the scheduler runs — its predicate is '^- *', so '---' and '-cmd'
      # are commands to it — plus the indented and '*'/'+' bullets it silently drops.
      [[ "$line" =~ ^- || "$line" =~ ^[[:space:]]*[-*+]([[:space:]]|$) ]] || continue
      # shellcheck disable=SC2016  # markdown backticks
      cmd="$(printf '%s\n' "$line" | sed -n 's/^- *`\{0,1\}\([^`]*\)`\{0,1\} *$/\1/p')"
      if [[ "$line" =~ ^-[[:space:]] && -n "$(trim "$cmd")" ]]; then
        CHECK_COUNT=$((CHECK_COUNT + 1))
      else
        violate "Checks line is not one command the scheduler can read (the form is '- cmd' or '- \`cmd\`', at the start of the line, no inner backticks): $line"
      fi
    done <<< "$CHECKS_SEC"
    if (( CHECK_COUNT == 0 )) && ! grep -qF -e "$CHECKS_EMPTY_FORM" -e "$CHECKS_EMPTY_FORM_OLD" <<< "$CHECKS_SEC"; then
      violate "Checks has no command and no explicit empty form ('$CHECKS_EMPTY_FORM')"
    fi
  fi

  # ---- Receipt check F: the design frames the route smoke reads ---------------
  # The row shape is checked wherever rows appear — the smoke reads them on any repo — but
  # the section is required only where `design.provider` is set: the scheduler refuses there
  # (env-design-undeclared) on a receipt that neither arms nor disarms the ticket.
  PROVIDER="$(design_provider "$PLAN")" || exit 2
  DESIGN_SEC="$(section_of 'design( frames)?' "$PLAN")"
  DISARMED=0
  if grep -qiE '^[[:space:]]*Design:[[:space:]]*none([[:space:]]|$)' <<< "$DESIGN_SEC"; then
    # Stricter than the scheduler, which takes any non-space after 'none' (so a bare dash):
    # the reason must carry a word. A receipt that passes here still passes there.
    if grep -qiE '^[[:space:]]*Design:[[:space:]]*none[[:space:]]+.*[[:alnum:]]' <<< "$DESIGN_SEC"; then
      DISARMED=1
    else
      violate "Design frames disarms this ticket but states no reason — the form is 'Design: none — <reason>'"
    fi
  fi
  while IFS= read -r line; do
    # The scheduler splits frames rows on every '|', escaped or not, so an escaped pipe would
    # reach the route smoke as different cells than the lint read.
    if [[ "$line" == *'\|'* ]]; then
      violate "design frames row carries an escaped pipe '\\|', which the scheduler splits as a cell boundary — drop the pipe from the cell: $line"
      continue
    fi
    IFS='|' read -r -a cells <<< "$line"
    # 5-column row: leading-empty, RS, route, state, frame, must-show.
    ncells="$(normalize_arity "${#cells[@]}" "${cells[$(( ${#cells[@]} - 1 ))]}" 6)"
    if (( ncells != 6 )); then
      violate "malformed design frames row (expected 5 columns: RS | route | state | frame | must-show): $line"
      continue
    fi
    rs_id="$(trim "${cells[1]}")"
    FRAME_ROW_COUNT=$((FRAME_ROW_COUNT + 1))
    [[ -n "$(trim "${cells[2]}")" ]] || violate "$rs_id row has an empty route cell"
    [[ -n "$(trim "${cells[3]}")" ]] || violate "$rs_id row has an empty state cell"
    [[ -n "$(trim "${cells[4]}")" ]] || violate "$rs_id row has an empty frame cell"
    [[ -n "$(trim "${cells[5]}")" ]] || violate "$rs_id row has an empty must-show cell — the record's only per-row assertion; name a data-test id or a copy string of something that the ticket builds, never of an element that only the frame has"
  done < <(grep -E '^\|[[:space:]]*RS-[0-9]+[[:space:]]*\|' <<< "$DESIGN_SEC" || true)
  if [[ -n "$PROVIDER" ]] && (( FRAME_ROW_COUNT == 0 && DISARMED == 0 )); then
    violate "config sets design.provider '$PROVIDER', so the receipt needs a Design frames section carrying at least one '| RS-n | route | state | frame | must-show |' row, or the disarm 'Design: none — <reason>'"
  fi

  # ---- Receipt check G: the fan-out section ------------------------------------
  # A receipt that ran no fan-out says so, because an absent section reads exactly like a fan-out
  # nobody ran and nobody recorded. Only the operator skips it: a skip in any other name is a
  # stage deciding on its own that the evidence was not worth gathering.
  if ! has_section 'fan-out' "$PLAN"; then
    mandated 'Fan-out' && violate "missing mandated receipt section: Fan-out (the tagged evidence pool, or one explicit form: 'Fan-out: skipped — by the operator <where / why>' or 'Fan-out: failed — <what>')"
  else
    FANOUT_SEC="$(section_of 'fan-out' "$PLAN")"
    if grep -qiE "$FANOUT_OPERATOR_SKIP" <<< "$FANOUT_SEC" \
      || grep -qiE '^[[:space:]]*Fan-out:[[:space:]]*failed[[:space:]]+.*[[:alnum:]]' <<< "$FANOUT_SEC"; then
      : # the operator's skip, or a reasoned failure, is the whole section
    elif grep -qiE '^[[:space:]]*Fan-out:[[:space:]]*skipped' <<< "$FANOUT_SEC"; then
      violate "Fan-out skip does not name the operator — only the operator skips the fan-out; the form is 'Fan-out: skipped — by the operator <where / why>': $(grep -iE '^[[:space:]]*Fan-out:[[:space:]]*skipped' <<< "$FANOUT_SEC" | head -n 1)"
    else
      # The snapshot is a register too, so a pasted-as-is copy would be read as live ledger,
      # region and surface rows by every table scan above. Indenting it four spaces keeps it
      # verbatim (markdown renders it as a code block) and out of those scans. Without a heading
      # titled Snapshot it can sit under any other title or none; with one, other tables are legal.
      if awk 'tolower($0) ~ /^#+[[:space:]]+snapshot[[:space:]]*$/ {on=1; next} on && /^#+[[:space:]]/ {on=0} on && /^\|/ {bad=1} END {exit !bad}' "$PLAN"; then
        violate "Fan-out's Snapshot carries unindented table rows — indent the snapshot four spaces (a code block), or its rows are read as this receipt's own ledger"
      elif awk '/^#+[[:space:]]/ {match($0, /^#+/)
                  if (on && RLENGTH <= depth) exit
                  if (on) {sub_seen = 1; if (tolower($0) ~ /^#+[[:space:]]+snapshot[[:space:]]*$/) titled = 1}
                  else if (tolower($0) ~ /^#+[[:space:]]+fan-out[[:space:]]*$/) {on = 1; depth = RLENGTH}
                  next}
                on && (sub_seen ? /^\|/ : /^\|[[:space:]]*(D|OR|S)-[0-9]+[[:space:]]*\|/) {bad = 1}
                END {exit !(bad && !titled)}' "$PLAN"; then
        violate "Fan-out carries unindented table rows outside its evidence table and has no '### Snapshot' heading — indent the snapshot four spaces (a code block) under that heading, or its rows are read as this receipt's own ledger"
      fi
      FANOUT_ROW_COUNT="$(grep -cE '^\|[[:space:]]*F-[0-9]+[[:space:]]*\|' <<< "$FANOUT_SEC" || true)"
      if (( FANOUT_ROW_COUNT == 0 )) && ! grep -qF 'Pool: empty' <<< "$FANOUT_SEC"; then
        violate "Fan-out has no 'F-n' row and no line that says why — 'Pool: empty — no lens made a claim.', 'Fan-out: skipped — by the operator <where / why>' or 'Fan-out: failed — <what>'"
      fi
    fi
  fi

  # ---- Receipt check H: the intake steps -----------------------------------------
  # What each intake step did, so a reader of the record never has to guess which parts of intake
  # ran. Checked wherever the section is present; mandated from v2.
  if ! has_section 'intake steps' "$PLAN"; then
    if mandated 'Intake steps'; then
      violate "missing mandated receipt section: Intake steps (a v$RECEIPT_V receipt records each intake step's outcome, one 'Key: outcome' line per step: ${INTAKE_STEP_KEYS//|/, })"
    fi
  else
    STEPS_SEC="$(section_of 'intake steps' "$PLAN")"
    IFS='|' read -r -a keys <<< "$INTAKE_STEP_KEYS"
    for key in "${keys[@]}"; do
      outcome="$(sed -n "s/^$key:[[:space:]]*//p" <<< "$STEPS_SEC" | grep -vxE '(-|—|–)?[[:space:]]*' || true)"
      if [[ -n "$outcome" ]]; then
        STEP_COUNT=$((STEP_COUNT + 1))
      else
        violate "Intake steps has no '$key:' line with an outcome — the form is '$key: <what the step did, or why it did not run>', at the start of the line, before any sub-heading"
      fi
    done
    step_skip="$(grep -iE '^Fan-out:[[:space:]]*skipped([^[:alnum:]_]|$)' <<< "$STEPS_SEC" | grep -viE "$FANOUT_OPERATOR_SKIP" || true)"
    [[ -z "$step_skip" ]] || violate "Fan-out skip does not name the operator — only the operator skips the fan-out; the Intake steps form is 'Fan-out: skipped — by the operator <where / why>': $step_skip"
  fi

  # ---- Receipt check I: the knowledge source --------------------------------------
  # What the consumer-declared knowledge provider answered, or why nothing did. The answer is
  # opaque: it is embedded whole, indented four spaces, so the headings, table rows and
  # `Receipt:` lines it may carry stay out of every column-0 scan (section_of, the ledger and
  # region loops, the version line, verdict-check). Shape-checked wherever present; mandated from v3.
  KS_FORM="absent"
  if ! has_section 'knowledge source' "$PLAN"; then
    if mandated 'Knowledge source'; then
      violate "missing mandated receipt section: Knowledge source (a v$RECEIPT_V receipt carries exactly one form: 'Provider: <plugin>:<agent>' followed by the answer indented four spaces, '$KS_NONE', or 'Knowledge source: failed — <the first line of the error>')"
    fi
  else
    n_provider=0; n_none=0; n_failed=0; n_answer=0; answer_before=0
    while IFS= read -r line; do
      line="${line%$'\r'}"
      [[ "$line" =~ ^[[:space:]]*$ ]] && continue
      if [[ "$line" == '    '* ]]; then
        n_answer=$((n_answer + 1))
        (( n_provider > 0 )) || answer_before=1
      elif [[ "$line" =~ ^Provider:[[:space:]]*(.*)$ ]]; then
        n_provider=$((n_provider + 1))
        name="$(trim "${BASH_REMATCH[1]}")"
        [[ "$name" =~ ^${KS_PROVIDER_NAME}$ ]] || \
          violate "Knowledge source 'Provider:' names no namespaced agent type — the form is 'Provider: <plugin>:<agent>': $line"
      elif [[ "$line" =~ ^Knowledge\ source: ]]; then
        if [[ "$line" =~ ^${KS_NONE}[[:space:]]*$ ]]; then
          n_none=$((n_none + 1))
        elif [[ "$line" =~ ^Knowledge\ source:[[:space:]]*failed[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]]; then
          n_failed=$((n_failed + 1))
        else
          violate "Knowledge source line is neither '$KS_NONE' nor 'Knowledge source: failed — <what failed>': $line"
        fi
      else
        violate "Knowledge source line is not indented four spaces — only the 'Provider:' line and the 'Knowledge source:' forms sit at the start of a line; the answer is indented four spaces so its own headings and rows are never read as this receipt's: $line"
      fi
    done <<< "$(section_of 'knowledge source' "$PLAN")"
    n_forms=$(( (n_provider > 0 ? 1 : 0) + n_none + n_failed ))
    if (( n_provider > 1 )); then
      violate "Knowledge source carries $n_provider 'Provider:' lines — one provider answers, named once"
    fi
    if (( n_forms == 0 && n_answer == 0 )); then
      violate "Knowledge source is empty — it carries exactly one form: the 'Provider:' line and the answer, '$KS_NONE', or 'Knowledge source: failed — <what failed>'"
    elif (( n_forms > 1 || (n_none + n_failed > 0 && n_answer > 0) )); then
      violate "Knowledge source carries more than one form — exactly one of: the 'Provider:' line and the answer, '$KS_NONE', or 'Knowledge source: failed — <what failed>'"
    elif (( n_provider == 0 )); then
      (( n_none + n_failed > 0 )) || violate "Knowledge source carries an answer with no 'Provider: <plugin>:<agent>' line naming who answered"
    else
      (( n_answer > 0 )) || violate "Knowledge source names a provider but carries no answer — embed the whole answer under the 'Provider:' line, indented four spaces"
      (( answer_before == 0 )) || violate "Knowledge source carries answer text before its 'Provider:' line — the line naming who answered comes first"
    fi
    if (( n_provider > 0 )); then KS_FORM="provider"
    elif (( n_none > 0 )); then KS_FORM="none declared"
    elif (( n_failed > 0 )); then KS_FORM="failed"
    else KS_FORM="malformed"; fi
  fi

  # ---- Receipt check J: the test intent ------------------------------------------
  # Per acceptance criterion, the behavior its test must prove, or an exemption with a reason. The
  # `ACs:` line is the id set: the lint is offline and never reads the ticket, so an id dropped while
  # transcribing it is invisible here (the record's accepted residual). Ids compare as exact strings,
  # never inferred from contiguity. Shape-checked wherever present; mandated from v4.
  TI_FORM="absent"
  if ! has_section 'test intent' "$PLAN"; then
    if mandated 'Test intent'; then
      violate "missing mandated receipt section: Test intent (a v$RECEIPT_V receipt opens it with 'ACs: AC-1 AC-2 …', the ticket's AC ids, or 'ACs: none — <reason>', then one line per id: 'AC-n: <the observable behavior its test must prove>' or 'AC-n: exempt — <reason>')"
    fi
  else
    n_acs=0; acs_none=0; acs_ids=" "; line_ids=" "; n_exempt=0; n_holds=0; n_unchecked=0
    cite_rows=0
    mandated 'Exemption rows' && cite_rows=1
    while IFS= read -r line; do
      line="${line%$'\r'}"
      [[ "$line" =~ ^[[:space:]]*$ ]] && continue
      if [[ "$line" =~ ^ACs:(.*)$ ]]; then
        n_acs=$((n_acs + 1))
        (( n_acs == 1 )) || continue
        body="$(trim "${BASH_REMATCH[1]}")"
        if [[ "$body" =~ ^none([^[:alnum:]_]|$) ]]; then
          if [[ "$body" =~ ^none[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]]; then acs_none=1
          else violate "Test intent 'ACs: none' states no reason — the form is 'ACs: none — <why the ticket has no AC block>': $line"; fi
        elif [[ -z "$body" ]]; then
          violate "Test intent 'ACs:' line lists no id — list the ticket's AC ids as labeled, or 'ACs: none — <reason>'"
        else
          read -r -a toks <<< "$body"
          for tok in "${toks[@]}"; do
            if [[ ! "$tok" =~ ^AC-[0-9]+$ ]]; then
              violate "Test intent 'ACs:' token '$tok' is not an AC id — the line lists 'AC-<n>' ids only, space-separated (a PM-n item is never one): $line"
            elif [[ "$acs_ids" == *" $tok "* ]]; then
              violate "Test intent 'ACs:' lists $tok twice"
            else
              acs_ids="$acs_ids$tok "
            fi
          done
        fi
      elif [[ "$line" =~ ^(AC-[0-9]+):(.*)$ ]]; then
        id="${BASH_REMATCH[1]}"; rest="$(trim "${BASH_REMATCH[2]}")"
        (( n_acs > 0 )) || violate "Test intent line for $id comes before the 'ACs:' line — the section opens with it"
        if [[ "$line_ids" == *" $id "* ]]; then
          violate "Test intent has more than one line for $id — one line per id"
          continue
        fi
        line_ids="$line_ids$id "
        reason="$rest"
        (( cite_rows == 0 )) || reason="$(sed -E 's/D-[0-9]+//g' <<< "$rest")"
        if [[ -z "$rest" ]]; then
          violate "Test intent line for $id states no behavior — say what its test must prove, or 'exempt — <reason>'"
        elif [[ "$rest" =~ ^[Ee]xempt([^[:alnum:]_]|$) ]]; then
          n_exempt=$((n_exempt + 1))
          [[ "$reason" =~ ^[Ee]xempt[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]] || \
            violate "Test intent exempts $id with no reason — the form is '$id: exempt — <why no test can prove it>'"
          (( cite_rows == 0 )) || check_exemption_row "$id" exempt "$rest"
        elif [[ "$rest" =~ ^[Hh]olds([^[:alnum:]_]|$) ]]; then
          n_holds=$((n_holds + 1))
          [[ "$reason" =~ ^[Hh]olds[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]] || \
            violate "Test intent marks $id holds with no behavior — the form is '$id: holds — <the existing behavior its test keeps>'"
          (( cite_rows == 0 )) || check_exemption_row "$id" holds "$rest"
        elif [[ "$rest" =~ ^[Uu]nchecked([^[:alnum:]_]|$) ]]; then
          n_unchecked=$((n_unchecked + 1))
          [[ "$reason" =~ ^[Uu]nchecked[[:space:]]*(—|–|-|:)[[:space:]]*.*[[:alnum:]] ]] || \
            violate "Test intent marks $id unchecked with no reason — the form is '$id: unchecked — <the tier, and why the scheduler cannot run it>'"
          (( cite_rows == 0 )) || check_exemption_row "$id" unchecked "$rest"
        fi
      else
        violate "Test intent line is neither the 'ACs:' line nor an 'AC-n: …' line at the start of the line: $line"
      fi
    done <<< "$(section_of 'test intent' "$PLAN")"
    if (( n_acs == 0 )); then
      violate "Test intent has no 'ACs:' line — open the section with the ticket's AC ids ('ACs: AC-1 AC-2 …') or 'ACs: none — <reason>'"
    elif (( n_acs > 1 )); then
      violate "Test intent carries $n_acs 'ACs:' lines — the id set is named once"
    fi
    for id in $acs_ids; do
      [[ "$line_ids" == *" $id "* ]] || \
        violate "Test intent has no line for $id — state the behavior its test must prove ('$id: <behavior>'), or exempt it with a reason ('$id: exempt — <reason>')"
    done
    for id in $line_ids; do
      [[ "$acs_ids" == *" $id "* ]] || \
        violate "Test intent has a line for $id, which the 'ACs:' line does not list — an id the ticket does not define, or one missing from 'ACs:'"
    done
    if (( acs_none == 1 )); then TI_FORM="none — no AC block"
    elif (( n_acs > 0 )); then TI_FORM="$(wc -w <<< "$acs_ids" | tr -d ' ') AC(s), $n_exempt exempt"
      (( n_holds + n_unchecked == 0 )) || TI_FORM="$TI_FORM, $n_holds holds, $n_unchecked unchecked"
    else TI_FORM="malformed"; fi
  fi

  if mandated 'Options weighed'; then check_options_weighed; fi
  # No unattended build can ask the operator, so a pushed head's record is not held to these.
  if [[ -z "${LEDGER_LINT_REPO_ROOT:-}" ]] && mandated 'Delegation limits'; then check_delegation_limits; fi
fi

echo "ledger-lint: ${ROW_COUNT} ledger row(s)"
if (( RECEIPT == 1 )); then
  echo "ledger-lint: ${OPEN_ROW_COUNT} open region(s)"
  echo "ledger-lint: ${SURFACE_ROW_COUNT} surface(s)"
  echo "ledger-lint: ${CHECK_COUNT} check(s)"
  echo "ledger-lint: ${FRAME_ROW_COUNT} design frame(s)"
  echo "ledger-lint: ${FANOUT_ROW_COUNT} fan-out item(s)"
  echo "ledger-lint: ${STEP_COUNT} intake step(s)"
  echo "ledger-lint: knowledge source: ${KS_FORM}"
  echo "ledger-lint: test intent: ${TI_FORM}"
  echo "ledger-lint: receipt v${RECEIPT_V}"
fi
if (( VIOLATIONS > 0 )); then
  echo "ledger-lint: FAIL — $VIOLATIONS violation(s)" >&2
  exit 1
fi
echo "ledger-lint: OK"
exit 0
