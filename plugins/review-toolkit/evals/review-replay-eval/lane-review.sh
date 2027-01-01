#!/usr/bin/env bash
# shellcheck disable=SC2034  # the globals set here are read by run.sh's functions, sourced from $FUNCS
# lane-review.sh — one review round of today's lane on a replay checkout: pass 1 and the plain review side by side,
# with the outsider session on a flagged PR, the review session on their drafts, then the join, its check and the post to
# the local gh. The sessions, prompts, join and check are run.sh's own functions, read out of run.sh by `replay.py
# run-functions`; the gates before a review are not run (the real lane passed them). Like run.sh, a round whose joined
# verdict misses is run again once, with the rejected draft's rules, and an outsider session that fails twice ends the run.
#
# Usage: lane-review.sh <functions.sh> <checkout> <work-dir> <issue> <pr> <base-branch> <record-rel> <plans-dir> <model>
# Env: REPLAY_CLAUDE_SHIM (the session binary), GH_LOCAL_DIR (the local gh's state), REPLAY_REVIEW_TIMEOUT (default 3600).
# Writes <work-dir>/state/*, run.sh's own files, and <work-dir>/lane.status: posted · or `miss: <why>`.
set -uo pipefail
FUNCS="$1"
# shellcheck source=/dev/null
. "$FUNCS" || exit 2
# after the source: it carries run.sh's top-level initializers, ISSUE="" and PR="" among them
WT="$2" WORK="$3" ISSUE="$4" PR="$5" BASE_NAME="$6" RECORD_REL="$7" PLANS_DIR="$8" REVIEW_MODEL="$9"
OWN_BASE="refs/remotes/origin/$BASE_NAME" OWN_PLANS="$PLANS_DIR"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
TOOLS="$REPO/plugins/dev-pipeline/tools"; SKILL_DIR="$REPO/plugins/dev-pipeline/skills/run"
say() { echo "[lane] $*" >&2; }
terminal() { echo "[lane] terminal: $1 — $2" >&2; echo "miss: $1 — $2" > "$WORK/lane.status"; exit 2; }
# shellcheck disable=SC2329  # called by a function of run.sh
over_ceiling() { return 1; } # a replay has no cost ceiling, and run.sh's own function reads one

STATE="$WORK/state"; SCRATCH="$WORK/scratch"; PLAIN_ROOT="$WORK/blind"; LOG_DIR="$STATE"
mkdir -p "$STATE" "$SCRATCH" "$PLAIN_ROOT" || exit 2
WT="$(cd "$WT" && pwd -P)"; SCRATCH="$(cd "$SCRATCH" && pwd -P)"; PLAIN_ROOT="$(cd "$PLAIN_ROOT" && pwd -P)"
MAIN_ROOT="$WT"; RECORD="$WT/$RECORD_REL"; BRANCH="$(git -C "$WT" branch --show-current)"
TRACKER=github; TRACKER_WRITES=false; GH=gh; RENDER_CMD=""; DESIGN_PROVIDER=""; SERVERS=""
CONFIG="$WT/.claude/second-shift.config.json"; CONFIG_JSON="$(cat "$CONFIG" 2>/dev/null)" || { CONFIG=""; CONFIG_JSON="{}"; }
CLAUDE="${REPLAY_CLAUDE_SHIM:?REPLAY_CLAUDE_SHIM is not set}"
REVIEW_TO="${REPLAY_REVIEW_TIMEOUT:-3600}"; REVIEW_BASH_MS="$(inner_ms "$REVIEW_TO" 120)"
PASS1_PROMPT_FILE="$SKILL_DIR/pass-1-review.md"; PLAIN_PROMPT_FILE="$SKILL_DIR/plain-review.md"
OUTSIDER_PROMPT_FILE="$SKILL_DIR/outsider-review.md"
RUN_ID="replay-$ISSUE"; RUN_NAME="second-shift run $RUN_ID"; REVIEWED_BY="reviewed-by: $RUN_NAME"
WATCH_UNSET=(); COST=0; UNPRICED=""; CHILD=""; BOUND_SHA=""; REJECTED=""; RECORD_SOURCE=committed
PLAIN_PID=""; PASS1_PID=""
LEFT_OUT=(); while IFS= read -r l; do LEFT_OUT+=("$l"); done < <(bash "$TOOLS/plain-review.sh" left-out "$WT" "$OWN_BASE" "${RECORD_REL##*/}")
trap 'reap; exit 143' INT TERM HUP
# shellcheck source=/dev/null
. "$FUNCS.flags" || exit 2

# not record_first_commit: it reads past the shallow boundary, and a replay checkout is shallow
FIRST="$(git -C "$WT" log --format=%H --diff-filter=A -- "$RECORD_REL" | tail -n 1)" && [ -n "$FIRST" ] || terminal env-worktree "no commit adds $RECORD_REL"
HEAD_SHA="$(git -C "$WT" rev-parse HEAD)" || exit 2
CHANGED="$(git -C "$WT" -c core.quotePath=false diff --name-only "$FIRST" HEAD)" || exit 2
# last in the prompt, because run.sh's own rules above them ask for all three
kit_lines() {
  printf '\n%s\n' "## This review is a replay"
  echo "The lines of this section replace every rule above that they contradict."
  cat "$HERE/reach.md"
  echo "There is no render command, no Figma and no design-fidelity reviewer here. Render no screen, open no design frame and dispatch no reviewer. Review the code."
  echo "A missing render, frame or design review is no finding and never the reason for a needs-work. Never write the line 'reason: render-unavailable', 'reason: frames-unlocatable' or 'reason: seat-unavailable'."
}
A=1
for RA in 1 2; do
  review_input "$RA" || terminal env-worktree "cannot diff $FIRST..HEAD in $WT"
  LANE_DRAFT="$SCRATCH/verdict-draft-$RA.md"; PLAIN_OK=0; PLAIN_WHY=""; miss=""; rrc=0; blind=""
  outsider=0
  start="$(now)"; later_review "$RA"; blind_status plain "$RA" not-started
  if ! blind_inputs "$RA"; then miss="pass 1 did not start: $BLIND_WHY"
  elif ! blind_start pass1 "$RA" "$PASS1_PROMPT_FILE"; then miss="pass 1 did not start: $BLIND_WHY"
  else
    PASS1_PID="$BLIND_PID"
    blind_start plain "$RA" "$PLAIN_PROMPT_FILE" && PLAIN_PID="$BLIND_PID" || PLAIN_WHY="$BLIND_WHY"
    if outsider_due "$RA"; then outsider=1; blind_start outsider "$RA" "$OUTSIDER_PROMPT_FILE" && OUTSIDER_PID="$BLIND_PID" || OUTSIDER_WHY="$BLIND_WHY"; fi
    blind_collect pass1 "$RA" "$PASS1_PID" || miss="$BLIND_WHY"; PASS1_PID=""
  fi
  if [ -n "$PLAIN_PID" ]; then
    if blind_collect plain "$RA" "$PLAIN_PID"; then PLAIN_OK=1; blind="$STATE/plain-verdict-$RA.md"; else PLAIN_WHY="$BLIND_WHY"; fi
    PLAIN_PID=""
  fi
  [ "$outsider" -eq 0 ] || outsider_draft "$RA" "$OUTSIDER_PID" || terminal outsider-unbound "$OUTSIDER_WHY. This happened twice"
  if [ -z "$miss" ]; then
    review_prompt "$PR" "$STATE/review-input-$RA.md" "$STATE/pass1-verdict-$RA.md" "$blind" "$REJECTED" > "$STATE/review-$RA.prompt"
    [ -z "$SHARED_MISS" ] || terminal env-shared-text "$SHARED_MISS"
    kit_lines >> "$STATE/review-$RA.prompt"
    date +%s > "$STATE/review-$RA.start"
    spawn review "$REVIEW_MODEL" "$RA" "$(review_allowlist)" 300 "$STATE/review-$RA.prompt"; rrc=$?
    date +%s > "$STATE/review-$RA.end"
  fi
  if [ -z "$miss" ]; then
    rsub="$(jq -r '.subtype // "unreadable"' "$STATE/review-$RA.json" 2>/dev/null)"
    if [ "$rrc" -eq 124 ]; then miss="the review session exceeded ${REVIEW_TO}s"
    elif [ "$rsub" != success ]; then miss="the review session ended $rsub (rc=$rrc)"
    elif joined_post "$RA" "$start"; then echo "posted $RA" > "$WORK/lane.status"; exit 0
    else miss="$JOINED_MISS"; fi
  fi
  say "round $RA: $miss"
done
echo "miss: $miss" > "$WORK/lane.status"
exit 1
