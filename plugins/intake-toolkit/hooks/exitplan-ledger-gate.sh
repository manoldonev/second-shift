#!/usr/bin/env bash
# exitplan-ledger-gate.sh — PreToolUse hook on ExitPlanMode.
#
# Blocks ExitPlanMode when the session's plan lacks a well-formed
# `## Decision Ledger` section (contract: interviewing-baseline skill;
# lint: plan-interview/tools/ledger-lint.sh).
#
# Blocking idiom: this hook blocks via `exit 2` (stderr shown to the model) —
# the plan-mode hook contract.
#
# Plan-content resolution order:
#   1. tool_input.plan in the hook payload (Claude Code injects the plan
#      markdown from the plan file before the hook runs)
#   2. tool_input.planFilePath, the injected path of that plan file
# With neither, the hook warns and allows.
#
# Escape hatch: PLAN_INTERVIEW_SKIP=1 allows without linting.
# Exit: 0 allow, 2 block (stderr shown to the model). Never exit 1.
set -uo pipefail

PAYLOAD="$(cat || true)"

if [[ "${PLAN_INTERVIEW_SKIP:-0}" == "1" ]]; then
  echo "ledger-gate: skipped via PLAN_INTERVIEW_SKIP=1" >&2
  exit 0
fi

# Both this hook and ledger-lint ship in this plugin — resolve the lint
# script-relative, not from the consumer repo.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINT="$SCRIPT_DIR/../skills/plan-interview/tools/ledger-lint.sh"
if [[ ! -x "$LINT" ]]; then
  echo "ledger-gate: ledger-lint.sh not found/executable at $LINT — allowing (fix the install)" >&2
  exit 0
fi

command -v jq >/dev/null 2>&1 || { echo "ledger-gate: jq unavailable — allowing" >&2; exit 0; }

allow_warn() { echo "ledger-gate: $1 — allowing without lint" >&2; exit 0; }

block() {
  echo "ledger-gate: BLOCKED — the plan has no valid Decision Ledger." >&2
  echo "$1" >&2
  echo "Fix: run the plan-interview skill (interviewing-baseline contract); trivial work adds the explicit empty form: 'No decisions to record. The code settles every choice.'" >&2
  echo "Escape hatch (deliberate override only): PLAN_INTERVIEW_SKIP=1." >&2
  exit 2
}

run_lint() {
  local target="$1"
  local out
  if out=$("$LINT" "$target" 2>&1); then
    echo "ledger-gate: OK ($2)" >&2
    exit 0
  else
    block "$out"
  fi
}

# --- 1. inline plan content ---------------------------------------------------
PLAN_INLINE=$(jq -r '.tool_input.plan // empty' <<<"$PAYLOAD" 2>/dev/null || true)
if [[ -n "$PLAN_INLINE" ]]; then
  TMP=$(mktemp "${TMPDIR:-/tmp}/ledger-gate.XXXXXX")
  trap 'rm -f "$TMP"' EXIT
  printf '%s\n' "$PLAN_INLINE" > "$TMP"
  run_lint "$TMP" "payload tool_input.plan"
fi

# --- 2. plan-file path in payload ----------------------------------------------
P=$(jq -r '.tool_input.planFilePath // empty' <<<"$PAYLOAD" 2>/dev/null || true)
if [[ -n "$P" && -f "$P" ]]; then
  run_lint "$P" "payload tool_input.planFilePath"
fi

allow_warn "the payload carries no plan and no readable plan file"
