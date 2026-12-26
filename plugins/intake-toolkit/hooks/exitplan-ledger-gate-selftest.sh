#!/usr/bin/env bash
#
# exitplan-ledger-gate-selftest.sh — behavioral coverage for the ExitPlanMode
# PreToolUse hook (hooks/exitplan-ledger-gate.sh).
#
# INVARIANT GUARDED: a plan without a well-formed Decision Ledger is BLOCKED
# (exit 2), and a plan with one is allowed (exit 0) — and the hook never exits 1.
#
# The dangerous direction is silent. Every resolution failure in this hook lands in
# warn-and-ALLOW, so a regression anywhere in the plan-content resolution
# turns the gate permanently vacuous: it approves every plan forever, with nothing
# red anywhere to notice. That is why the allow paths below are asserted as
# deliberately as the block paths — an all-allow hook would otherwise look healthy.
#
# WHY NO SCENARIO COVERS IT (CLAUDE.md scenario-first rule): this hook fires in
# the HARNESS, on the operator's ExitPlanMode tool call, before and outside any
# pipeline run — it has no run state and no ticket. There is no
# verdict path to compose it onto. Its callee ledger-lint.sh has its own suite
# (ledger-lint-selftest.sh); this file covers the resolution and exit contract
# around it, which that suite cannot reach.
#
# Fixture-driven, pure local, no network, no Claude CLI. The hook reads stdin unconditionally at its
# top and has no sourcing guard, so it is driven as a subprocess with a fixture
# payload rather than sourced for a predicate.
#
# bash-3.2-safe. Runs in CI via the '*-selftest.sh' discovery loop.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${EXITPLAN_LEDGER_GATE:-$SCRIPT_DIR/exitplan-ledger-gate.sh}"

PASS=0
FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ok: $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL: $1" >&2; }

[[ -f "$HOOK" ]] || { echo "exitplan-ledger-gate-selftest: FAIL — hook not found at $HOOK" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "exitplan-ledger-gate-selftest: FAIL — jq required" >&2; exit 1; }

WORK="$(mktemp -d -t exitplan-ledger-gate-selftest.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

VALID_LEDGER='# Plan

## Decision Ledger

| ID | Decision | Resolution | Provenance |
| --- | --- | --- | --- |
| D-1 | which index shape | partial unique index | codebase-derived |
'
# Header present, but the row carries a provenance value outside the closed enum —
# ledger-lint exits 1, so the hook must block.
INVALID_LEDGER='# Plan

## Decision Ledger

| ID | Decision | Resolution | Provenance |
| --- | --- | --- | --- |
| D-1 | which index shape | partial unique index | assumed |
'

# Run the hook with a payload on stdin. Extra args are env assignments.
RC=0; OUT=""
run_hook() { # run_hook <payload> [VAR=val ...]
  local payload="$1"; shift
  OUT="$(printf '%s' "$payload" | env -u SECOND_SHIFT_CONFIG -u PLAN_INTERVIEW_SKIP \
    "$@" bash "$HOOK" 2>&1)"
  RC=$?
}

# Every case funnels through here so the never-exit-1 contract is checked on all of
# them, not just in a dedicated case.
NEVER_ONE_VIOLATIONS=0
assert_rc() { # assert_rc <label> <want-rc> [needle]
  local label="$1" want="$2" needle="${3:-}"
  if [[ "$RC" == "1" ]]; then
    NEVER_ONE_VIOLATIONS=$((NEVER_ONE_VIOLATIONS + 1))
  fi
  if [[ "$RC" != "$want" ]]; then
    bad "$label — want rc=$want, got rc=$RC: $OUT"; return
  fi
  if [[ -n "$needle" && "$OUT" != *"$needle"* ]]; then
    bad "$label — rc ok but missing [$needle] in: $OUT"; return
  fi
  ok "$label"
}

payload_inline() { jq -n --arg p "$1" '{tool_input: {plan: $p}}'; }
payload_field()  { jq -n --arg f "$1" --arg v "$2" '{tool_input: {}} | .tool_input[$f] = $v'; }

# Tier 1 — inline plan content in tool_input.plan
run_hook "$(payload_inline "$VALID_LEDGER")"
assert_rc "(t1a) tier 1 inline valid ledger → allow" 0 "payload tool_input.plan"

run_hook "$(payload_inline "$INVALID_LEDGER")"
assert_rc "(t1b) tier 1 inline invalid ledger → BLOCK" 2 "BLOCKED"

run_hook "$(payload_inline '# Plan

Just prose, no ledger section at all.
')"
assert_rc "(t1c) tier 1 inline missing Decision Ledger → BLOCK" 2 "Decision Ledger"

# The explicit empty form is legal for trivial work — a hook that blocked it would
# make the escape valve unusable and push operators to PLAN_INTERVIEW_SKIP.
run_hook "$(payload_inline '# Plan

## Decision Ledger

No material decisions — all choices codebase-derived.
')"
assert_rc "(t1d) tier 1 explicit empty form → allow" 0 "OK"

# Tier 2 — the injected plan-file path, tool_input.planFilePath.
printf '%s' "$VALID_LEDGER"   > "$WORK/good-plan.md"
printf '%s' "$INVALID_LEDGER" > "$WORK/bad-plan.md"

run_hook "$(payload_field planFilePath "$WORK/good-plan.md")"
assert_rc "(t2a) tier 2 planFilePath valid → allow" 0 "payload tool_input.planFilePath"

run_hook "$(payload_field planFilePath "$WORK/bad-plan.md")"
assert_rc "(t2b) tier 2 invalid ledger at path → BLOCK" 2 "BLOCKED"

NO_PLAN_WARNING="the payload carries no plan and no readable plan file"
run_hook "$(payload_field planFilePath "$WORK/does-not-exist.md")"
assert_rc "(t2c) no plan, and a planFilePath that does not exist → allow with the warning" 0 "$NO_PLAN_WARNING"

run_hook '{"tool_input": {}}'
assert_rc "(t2d) neither field → allow with the warning" 0 "$NO_PLAN_WARNING"

# The shape Claude Code hands a PreToolUse hook for ExitPlanMode: the common hook fields, and a
# tool_input carrying the injected plan and planFilePath (the key set of a recorded ExitPlanMode
# call; the field names are in the hooks reference). The inline plan is what gets linted.
real_input() { # real_input <plan markdown> <plan file>
  jq -n --arg p "$1" --arg f "$2" --arg t "$WORK/real-transcript.jsonl" --arg c "$WORK" '{
    session_id: "00000000-0000-4000-8000-000000000000", transcript_path: $t, cwd: $c,
    permission_mode: "plan", hook_event_name: "PreToolUse", tool_name: "ExitPlanMode",
    tool_input: {plan: $p, planFilePath: $f}, tool_use_id: "toolu_01AAAAAAAAAAAAAAAAAAAAAA"}'
}
run_hook "$(real_input "$INVALID_LEDGER" "$WORK/bad-plan.md")"
assert_rc "(t2r) a real ExitPlanMode input with an invalid ledger → BLOCK" 2 "BLOCKED"
run_hook "$(real_input "" "$WORK/bad-plan.md")"
assert_rc "(t2p) a real ExitPlanMode input with an empty plan → lints planFilePath, BLOCK" 2 "BLOCKED"

# Tier 1 wins over tier 2 when both are present.
run_hook "$(real_input "$VALID_LEDGER" "$WORK/bad-plan.md")"
assert_rc "(t2e) tier 1 precedence — inline wins over planFilePath" 0 "payload tool_input.plan"

# ---------------------------------------------------------------------------
# Escape hatch and fail-open branches.
#
# These three all ALLOW. They are the hook's designed degradations, and they are
# exactly how a vacuous gate would look in production — so each is pinned with the
# specific reason string, not just rc=0. A regression that routed real plans into
# one of these would otherwise be invisible.
# ---------------------------------------------------------------------------

# PLAN_INTERVIEW_SKIP=1 short-circuits before any resolution — even for a plan that
# would otherwise block.
run_hook "$(payload_inline "$INVALID_LEDGER")" PLAN_INTERVIEW_SKIP=1
assert_rc "(e1) PLAN_INTERVIEW_SKIP=1 → allow without linting" 0 "PLAN_INTERVIEW_SKIP"

# ledger-lint.sh missing/non-executable → allow with a "fix the install" warning.
# Reproduced by running a copy of the hook from a directory where its
# script-relative lint path does not resolve.
ORPHAN_DIR="$WORK/orphan-hooks"
mkdir -p "$ORPHAN_DIR"
cp "$HOOK" "$ORPHAN_DIR/exitplan-ledger-gate.sh"
OUT="$(printf '%s' "$(payload_inline "$INVALID_LEDGER")" \
  | env -u SECOND_SHIFT_CONFIG -u PLAN_INTERVIEW_SKIP \
    bash "$ORPHAN_DIR/exitplan-ledger-gate.sh" 2>&1)"; RC=$?
assert_rc "(e2) ledger-lint.sh unresolvable → allow, names the install problem" 0 "ledger-lint.sh not found"

# jq unavailable → allow. Built by putting ONLY the commands the hook needs before
# its jq probe on PATH — bash to run it, cat for the payload read, dirname for the
# script-relative lint resolution. Resolved via command -v so it is portable across
# BSD and GNU userlands (jq's own location differs by platform, so a hardcoded
# minimal PATH like /usr/bin:/bin would exclude jq on macOS but include it on Linux).
SHIM="$WORK/shim-bin"
mkdir -p "$SHIM"
for c in bash cat dirname; do
  src="$(command -v "$c")"
  [[ -n "$src" ]] && ln -sf "$src" "$SHIM/$c"
done
if command -v jq >/dev/null 2>&1 && PATH="$SHIM" command -v jq >/dev/null 2>&1; then
  bad "(e3) setup — jq is still reachable on the shim PATH; the case would be vacuous"
fi
OUT="$(printf '%s' "$(payload_inline "$INVALID_LEDGER")" \
  | env -u SECOND_SHIFT_CONFIG -u PLAN_INTERVIEW_SKIP \
    PATH="$SHIM" bash "$HOOK" 2>&1)"; RC=$?
assert_rc "(e3) jq unavailable → allow with the jq warning" 0 "jq unavailable"

# The exit contract, aggregated over every case above.
if [[ "$NEVER_ONE_VIOLATIONS" -eq 0 ]]; then
  ok "(x1) never exit 1 — every case above returned 0 or 2"
else
  bad "(x1) never exit 1 — $NEVER_ONE_VIOLATIONS case(s) exited 1"
fi

echo "[exitplan-ledger-gate-selftest] $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]] || exit 1
exit 0
