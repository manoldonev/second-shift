#!/usr/bin/env bash
# check-emit-deadline.sh — an agent that raised its turn cap must also carry an emit
# deadline. Raising `maxTurns` alone is not a fix.
#
# An agent whose mandate is exhaustive ("enumerate every scope item", "propose mutants for
# every changed module") spends its whole turn budget exploring and dies at the cap having
# emitted nothing; the caller records the domain as unreviewed. Raising the cap does not
# help. Measured: at maxTurns 30, scope-completeness-reviewer died on BOTH attempts (31 and
# 33 tool calls, no result), while security-reviewer in the same fan-out — same model and
# effort, HALF the cap — completed, because its doc carries "By turn 10 (of your 15 maximum)
# you MUST be writing the report." The variable is the DEADLINE, not the budget.
#
# THE RULE (applies to agents above the panel default cap, plus any agent explicitly
# enrolled via DEADLINE_AT_DEFAULT below):
#
#   1. The body must carry a turn-numbered deadline: "turn <D> (of your <N> maximum)".
#   2. D < N — a deadline at or past the cap is not a deadline.
#   3. D <= ceil(2N/3) — the deadline must leave real room to write. This is what makes
#      a cap bump useless on its own: raise N and the ratio check drags D up with it, so
#      you cannot buy exploration without also buying a stricter write-by turn.
#   4. The N cited in the body must MATCH the frontmatter cap. This is the anti-drift
#      half: bump `maxTurns: 30` -> `45` and forget the doc, and the doc still says
#      "of your 30 maximum" — mismatch, red. A silent cap bump is not expressible.
#
# ESCAPE HATCH — a declared, reasoned waiver, never a silent one:
#
#   <!-- emit-deadline-exempt: <reason> -->
#
# The separator is ASCII `--`-free on purpose (it sits inside an HTML comment); the
# reason must be non-empty.
#
# Agents AT or BELOW the default cap are USUALLY not required to carry a deadline: they are
# meant to be held by the dispatch-time bounding nudge ("explore less") instead. This lint
# polices "write sooner" for the exhaustive ones that cannot take a bounding nudge without
# losing the coverage that is their deliverable, and for the default-cap agents enrolled in
# DEADLINE_AT_DEFAULT because no nudge reaches them or a nudge alone did not hold them.
# Enrollment lives here rather than as a marker in the agent doc, so removing one shows in
# this file's diff.

# Usage: check-emit-deadline.sh [agents-dir ...]   (default: every plugins/*/agents dir)
# Env:   DEADLINE_AT_DEFAULT   space-separated agent names (basename, no .md) to lint even
#                              at the default cap. Overridable so fixtures can exercise the
#                              mechanism without depending on who is really enrolled.
# Exit 0 = clean, 1 = violations.

set -uo pipefail

# The panel default cap. An agent at or below this is bounded at dispatch instead —
# UNLESS it is enrolled below.
DEFAULT_CAP=15

# Agents held to the deadline contract despite sitting at (or below) the default cap.
# Space-separated basenames, matched WHOLE — never as substrings: `plan-reviewer` is a
# substring of `figma-faithful-plan-reviewer` and `design-faithful-plan-reviewer`, and a
# substring match would silently conscript agents nobody enrolled.
#
# Add a name only on a DEMONSTRATED death — an agent observed hitting its cap without
# emitting — never prophylactically. Enrolling the whole default-cap panel is a different
# (and much larger) decision than fixing an agent known to die at its cap.
#
# A dispatch-time nudge and an agent-doc deadline are independent mitigations, and a
# demonstrated death earns both. Why each name is enrolled:
#   plan-reviewer             died at the cap without emitting; no dispatch-time nudge reaches it.
#   spec-reviewer             two dark attempts, both at the cap with zero output, while its
#                             dispatch (intake-review.mjs) already appended a nudge.
#   test-coverage-reviewer,   the only panel reviewers with a non-zero dark column in
#   maintainability-reviewer  in a measurement of 47 review rounds (10 of 41 and 1 of 47 dispatches),
#                             although code-review.mjs appends BOUNDED_EXPLORATION to both.
#   figma-faithful-reviewer   died on BOTH fan-out attempts at 18 tool calls against maxTurns 15 with
#                             empty text, then returned a grounded verdict in 20 when re-dispatched at
#                             the same cap and tier with a turn-numbered deadline. BOUNDED_EXPLORATION's
#                             "by your 8th tool call" is too early for an agent that must load the
#                             design-token reference first. It had zero dispatches in a measurement of
#                             47 review rounds, so its dimension is "not decided", not a measured zero.
# Not enrolled, for lack of a demonstrated death: design-faithful-reviewer, performance-reviewer and
# complexity-reviewer (each carries a body deadline anyway; the last two are dark in 0 of 35 and
# 0 of 38 dispatches in a measurement of 47 review rounds), a11y, db and pipeline. ESCALATED_EMIT in
# code-review.mjs covers them on a retry after an empty-text death.
DEADLINE_AT_DEFAULT="${DEADLINE_AT_DEFAULT:-plan-reviewer spec-reviewer test-coverage-reviewer maintainability-reviewer figma-faithful-reviewer}"

FAIL=0
CHECKED=0
# Names from DEADLINE_AT_DEFAULT actually matched by a scanned file, so an enrollment that
# resolves to nothing can be reported rather than silently doing nothing.
ENROLLED_SEEN=""
FILES_SEEN=0

LIVE_SCAN=0
if [ "$#" -eq 0 ]; then
  LIVE_SCAN=1
  set -- "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"/plugins/*/agents
fi

for dir in "$@"; do
  [ -d "$dir" ] || continue
  for f in "$dir"/*.md; do
    [ -f "$f" ] || continue

    # Frontmatter cap only: the first `maxTurns:` between the opening and closing `---`.
    cap="$(awk '/^---[[:space:]]*$/{n++; next} n==1 && /^maxTurns:[[:space:]]*[0-9]+/{gsub(/[^0-9]/,""); print; exit}' "$f")"
    [ -n "$cap" ] || continue

    # Resolved BEFORE the jurisdiction gate: enrollment is keyed on the agent name, so the
    # name has to exist by the time we decide whether this agent is in scope at all.
    name="$(basename "$f")"
    agent="$(basename "$f" .md)"
    FILES_SEEN=$((FILES_SEEN + 1))

    # Whole-name membership, not a substring test.
    enrolled=0
    for e in $DEADLINE_AT_DEFAULT; do
      if [ "$agent" = "$e" ]; then
        enrolled=1
        ENROLLED_SEEN="$ENROLLED_SEEN $e"
        break
      fi
    done

    # Two ways into jurisdiction: above the default cap (the original rule, untouched), or
    # explicitly enrolled. Skip only when NEITHER holds — so this widens the gate and can
    # never narrow it.
    if [ "$cap" -le "$DEFAULT_CAP" ] && [ "$enrolled" -eq 0 ]; then
      continue
    fi

    CHECKED=$((CHECKED + 1))

    # Declared waiver — must carry a non-empty reason. The reason is extracted between the
    # colon and the comment close and then trimmed, rather than matched by a character
    # class: a class permissive enough to accept a real reason also accepts the `--` of
    # `-->`, which silently turns `<!-- emit-deadline-exempt: -->` into a blanket waiver.
    exempt_line="$(grep -oE '<!--[[:space:]]*emit-deadline-exempt:.*' "$f" | head -1)"
    if [ -n "$exempt_line" ]; then
      reason="$(echo "$exempt_line" \
        | sed -e 's/.*emit-deadline-exempt:[[:space:]]*//' -e 's/[[:space:]]*--*>.*$//' -e 's/[[:space:]]*$//')"
      if [ -n "$reason" ]; then
        echo "  SKIP: $name — declared emit-deadline-exempt ($reason)"
        continue
      fi
      echo "  FAIL: $name — emit-deadline-exempt carries no reason; a waiver must state why." >&2
      FAIL=$((FAIL + 1))
      continue
    fi

    # "turn **20** (of your 30 maximum)" — markdown emphasis around either number is
    # tolerated, since both live docs bold the turn number.
    line="$(grep -oiE 'turn[[:space:]]+\*{0,2}[0-9]+\*{0,2}[[:space:]]*\([[:space:]]*of[[:space:]]+your[[:space:]]+\*{0,2}[0-9]+\*{0,2}[[:space:]]+maximum' "$f" | head -1)"
    if [ -z "$line" ]; then
      # Branch on WHY this agent is in jurisdiction. Telling an operator that a cap-15
      # agent "is above the default 15" is self-contradictory and unactionable.
      if [ "$cap" -gt "$DEFAULT_CAP" ]; then
        echo "  FAIL: $name — maxTurns:$cap is above the default $DEFAULT_CAP but the body declares no emit deadline." >&2
      else
        echo "  FAIL: $name — maxTurns:$cap is at the default cap, but '$agent' is enrolled in the deadline contract (DEADLINE_AT_DEFAULT) and the body declares no emit deadline." >&2
        echo "        Enrolled because a dispatch-time nudge alone did not hold it, or none reaches it; the reason is recorded beside DEADLINE_AT_DEFAULT." >&2
      fi
      echo "        Add: 'By **turn <D>** (of your $cap maximum) you MUST be writing the final result.'" >&2
      echo "        Raising the cap is not a fix on its own — the deadline is what makes the agent emit." >&2
      FAIL=$((FAIL + 1))
      continue
    fi

    deadline="$(echo "$line" | grep -oE '[0-9]+' | head -1)"
    cited="$(echo "$line" | grep -oE '[0-9]+' | tail -1)"

    if [ "$cited" != "$cap" ]; then
      echo "  FAIL: $name — frontmatter says maxTurns:$cap but the deadline text cites '$cited maximum'." >&2
      echo "        The cap moved and the deadline did not. Update both together, or the raise is a silent no-op." >&2
      FAIL=$((FAIL + 1))
      continue
    fi

    if [ "$deadline" -ge "$cap" ]; then
      echo "  FAIL: $name — deadline turn $deadline is not below the cap $cap; that is not a deadline." >&2
      FAIL=$((FAIL + 1))
      continue
    fi

    # ceil(2*cap/3) without bc — integer arithmetic only (CI runs stock bash 3.2).
    max_deadline=$(( (2 * cap + 2) / 3 ))
    if [ "$deadline" -gt "$max_deadline" ]; then
      echo "  FAIL: $name — deadline turn $deadline leaves too little room to write against a $cap cap (max $max_deadline)." >&2
      echo "        The write-by turn must scale with the cap, so raising the cap cannot buy exploration for free." >&2
      FAIL=$((FAIL + 1))
      continue
    fi

    echo "  ok: $name — cap $cap, writes by turn $deadline"
  done
done

# A live scan that read no agent file at all is a vacuous green. Fail before the enrollment
# check below, which is gated on FILES_SEEN and would stay silent on exactly this run.
if [ "$LIVE_SCAN" -eq 1 ] && [ "$FILES_SEEN" -eq 0 ]; then
  echo "[emit-deadline] FAIL: resolved agent roots but read no agent file from them: $*" >&2
  echo "        A clean verdict over zero agents is not a clean verdict." >&2
  exit 1
fi

# An enrolled name that matched no agent file is a dead entry — a typo or a rename — and would
# otherwise be a silent no-op. Live scan only: with explicit dirs the caller scoped the scan,
# and every fixture passes a synthetic one-agent dir.
if [ "$LIVE_SCAN" -eq 1 ] && [ "$FILES_SEEN" -gt 0 ]; then
  for e in $DEADLINE_AT_DEFAULT; do
    case " $ENROLLED_SEEN " in
      *" $e "*) ;;
      *)
        echo "  FAIL: enrolled agent '$e' (DEADLINE_AT_DEFAULT) matched no agent file in the scanned roots." >&2
        echo "        A renamed or misspelled enrollment silently lints nothing — fix the name or drop the entry." >&2
        FAIL=$((FAIL + 1))
        ;;
    esac
  done
fi

if [ "$FAIL" -gt 0 ]; then
  echo "[emit-deadline] $FAIL violation(s) across $CHECKED linted agent(s)" >&2
  exit 1
fi

echo "[emit-deadline] clean — $CHECKED linted agent(s) carry a matching emit deadline"
exit 0
