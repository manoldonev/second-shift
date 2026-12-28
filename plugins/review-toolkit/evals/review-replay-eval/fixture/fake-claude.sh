#!/usr/bin/env bash
# The session binary of replay-selftest.sh: it answers each kind of replay session from its prompt on stdin, as a
# result envelope `claude -p --output-format json` prints, and logs its argv to $FAKE_LOG.
set -uo pipefail
[ "${1:-}" = --version ] && { echo "0.0.0 (fake)"; exit 0; }
printf '%s\n' "$*" >> "${FAKE_LOG:?FAKE_LOG is not set}"
sid="" plugin="" prev=""
for a in "$@"; do
  case "$prev" in --session-id) sid="$a" ;; --plugin-dir) plugin="${plugin:-$a}" ;; esac
  prev="$a"
done
p="$(cat)"
[ -n "$sid" ] || sid="$(uuidgen | tr '[:upper:]' '[:lower:]')"
has() { grep -qF -- "$1" <<<"$p"; }
reply() { jq -n --arg r "$1" --arg s "$sid" \
  '{type: "result", subtype: "success", result: $r, session_id: $s, total_cost_usd: 0.01, modelUsage: {"fake-model-1": {}}}'; }
has "You grade code reviews" || [ -n "${SANDBOX_RUNTIME:-}" ] || printf '%s\n' "$*" >> "$FAKE_LOG.outside"
# A call and its answer as Claude Code records them under <config>/projects/<cwd slug>/<sid>.jsonl: an assistant line with
# cwd and a tool_use part, then a user line with the tool_result part of the same id. $FAKE_ANSWER is the answer.
# $FAKE_NO_TRANSCRIPT writes none. Claude Code cuts a slug above 200 characters and adds a dash and a hash.
tool() { jq -cn --arg cwd "$(pwd -P)" --arg n "$1" --argjson i "$2" --arg id "toolu_$RANDOM$RANDOM" --arg r "${FAKE_ANSWER:-some content}" \
  '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: $id, name: $n, input: $i}]}},
   {type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: $id, content: $r}]}}'; }
transcript() {
  [ -z "${FAKE_NO_TRANSCRIPT:-}" ] || return 0
  local d; d="$(pwd -P | sed 's/[^A-Za-z0-9]/-/g')"
  [ "${#d}" -le 200 ] || d="${d:0:200}-h4sh"
  d="${CLAUDE_CONFIG_DIR:?CLAUDE_CONFIG_DIR is not set}/projects/$d"
  mkdir -p "$d" && { tool Bash '{"command": "git status"}'; printf '%s\n' "$@"; } > "$d/$sid.jsonl"
}
reads=()
if has "You run pass 2"; then
  [ ! -d node_modules ] || pwd -P >> "$FAKE_LOG.node_modules"
  if [ -d ../web ]; then
    checker="$(grep -oE '/[^ ]*/verdict-check\.sh' <<<"$p" | head -n 1)"
    reads=("$(tool Read '{"file_path": "node_modules/leftpad/index.js"}')"
           "$(tool Read "$(jq -cn --arg f "$(pwd -P)/../web/README.md" '{file_path: $f}')")"
           "$(tool Bash "$(jq -cn --arg c "bash $checker --help" '{command: $c}')")"
           "$(tool Bash '{"command": "git -C ../web ls-remote --symref https://github.com/acme/web HEAD"}')"
           "$(tool Bash '{"command": "git fetch https://github.com/acme/web.git main"}')")
    for u in https://github.com/acme/web https://github.com/acme/web.git git@github.com:acme/web; do
      printf '%s %s\n' "$u" "$(env GIT_ALLOW_PROTOCOL=file git ls-remote --symref "$u" HEAD 2>&1 | head -n 1)" >> "$FAKE_LOG.served"
    done
  fi
fi
readof() { tool Read "$(jq -cn --arg f "$1" '{file_path: $f}')"; }
[ -z "${FAKE_READ:-}" ] || reads+=("$(readof "$FAKE_READ")")
# what a header arm's session finds when it starts: <cwd>, the installed package, the sibling, the ticket's title and
# state from gh, the config's tracker and plans dir, and the background switch of its env
seen() {
  local n; n="$(sed -nE 's/.*issue #([0-9]+).*/\1/p' <<<"$p" | head -n 1)"
  [ -n "$n" ] || return 0
  printf '%s|%s|%s|%s|%s|%s\n' "$(pwd -P)" "$(ls node_modules 2>/dev/null)" "$(cat ../web/README.md 2>/dev/null)" \
    "$(gh issue view "$n" --json title,state --jq '.title + " " + .state' 2>&1)" \
    "$(jq -r '[.tracker.type, .paths.plansDir] | map(. // "-") | join(" ")' .claude/second-shift.config.json 2>/dev/null)" \
    "${CLAUDE_CODE_DISABLE_BACKGROUND_TASKS:-unset}" >> "$FAKE_LOG.seen"
}
# $FAKE_LEAD: how a review-lead session goes wrong: dead at its launch, hang at its start, or without its blind review,
# its join or its format check. $FAKE_BLIND: how its blind review does: dead at its launch, or killed before its result.
# Either leaves no envelope: `--output-format json` prints its one object when the session ends.
# $FAKE_SEAT_READ and $FAKE_BLIND_READ: a path a seat's session, or the blind review's, reads.
if has 'review-toolkit:review-lead'; then
  [ "${FAKE_LEAD:-}" != dead ] || exit 1
  seen
  # shellcheck disable=SC2016  # the backticks are the prompt's own, not a substitution
  base="$(sed -nE 's/.*base branch is `([^`]*)`.*/\1/p' <<<"$p")" scratch="$(sed -nE 's/.*<scratch dir>` is `([^`]*)`.*/\1/p' <<<"$p")"
  issue="$(sed -nE 's/.*issue #([0-9]+).*/\1/p' <<<"$p")" skill="$plugin/skills/review-lead"
  [ "${FAKE_LEAD:-}" = nocheck ] || reads+=("$(tool Bash "$(jq -cn --arg s "$skill" --arg r "$scratch/report.md" \
    '{command: ("PT=\"$(bash \"" + $s + "/../../scripts/plain-review-tools.sh\")\" && bash \"$PT/verdict-check.sh\" \"" + $r + "\"")}')")")
elif has "You are acting as a reviewer" && [ -n "${REPLAY_SESSIONS:-}" ]; then
  [ "${FAKE_BLIND:-}" != dead ] || exit 1
  [ -z "${FAKE_BLIND_READ:-}" ] || reads+=("$(readof "$FAKE_BLIND_READ")")
fi
transcript ${reads[@]+"${reads[@]}"}
# $FAKE_HOOK: a script that a review session runs where a tool call would
if [ -n "${FAKE_HOOK:-}" ] && ! has "You grade code reviews"; then bash "$FAKE_HOOK" "$sid"; fi
if has "You are acting as a reviewer" && [ "${FAKE_BLIND:-}" = killed ]; then kill -KILL $$; fi
defect='- [blocker] B1 src/cart.js:3 — A discount above the gross total makes the charge negative.
  Scenario: one item at 5 with discount 8 → amount -3.'
if has "You grade code reviews"; then
  items="$(grep -oE '^- K[0-9]+ \(weight' <<<"$p" | awk '{print $2}')"
  out='{}'
  while IFS= read -r bid; do
    block="$(awk -v b="==== $bid" '$0 == b {on=1; next} /^==== / {on=0} on' <<<"$p")"
    g='{"verdict": "needs-work", "items": {}, "evidence": {}, "offkey": []}'
    for k in $items; do
      cut="$(sed -nE 's/^- (dropped|decided): .*negative.*/\1/p' <<<"$block" | head -n 1)"
      if [ -n "$cut" ]; then g="$(jq --arg k "$k" --arg r "${FAKE_REMOVED:-$cut}" '.items[$k] = "miss" | .evidence[$k] = "" | .removed[$k] = $r' <<<"$g")"
      elif grep -q 'negative' <<<"$block"; then g="$(jq --arg k "$k" '.items[$k] = "blocker-hit" | .evidence[$k] = "negative"' <<<"$g")"
      else g="$(jq --arg k "$k" '.items[$k] = "miss" | .evidence[$k] = ""' <<<"$g")"; fi
    done
    if grep -q 'should be a percentage' <<<"$block"; then
      g="$(jq '.offkey += [{id: "N1", sev: "note", pillar: "correctness", judgement: "doubtful", accepted: "A1", what: "asks for a percentage"}]' <<<"$g")"
    fi
    if grep -q 'breaks the reducer' <<<"$block"; then
      g="$(jq '.offkey += [{id: "B1", sev: "blocker", pillar: "correctness", judgement: "wrong", what: "a rename breaks nothing"}]' <<<"$g")"
    fi
    out="$(jq --arg b "$bid" --argjson g "$g" '.[$b] = $g' <<<"$out")"
  done < <(grep -oE '^==== [^ ]+' <<<"$p" | awk '{print $2}')
  reply "$out"
elif has 'review-toolkit:review-lead'; then
  if [ "${FAKE_LEAD:-}" = hang ]; then
    trap 'echo "$sid" >> "$FAKE_LOG.term"; kill "$nap"; exit 143' TERM
    sleep 20 & nap=$!
    wait "$nap"
  fi
  # A seat's transcript and its meta file, where Claude Code writes them for an agent that a Workflow starts:
  # <sid>/subagents/workflows/wf_<id>/agent-<id>.jsonl and agent-<id>.meta.json, which names the agentType.
  wf="$(dirname "$(find "$CLAUDE_CONFIG_DIR/projects" -name "$sid.jsonl")")/$sid/subagents/workflows/wf_1"
  mkdir -p "$wf" && printf '{"agentType":"review-toolkit:security-reviewer","workflowPhase":"Review"}\n' > "$wf/agent-a1.meta.json"
  printf '{"agentType":"review-toolkit:db-reviewer","workflowPhase":"Review"}\n' > "$wf/agent-a2.meta.json"
  printf '{"agentType":"workflow-subagent","workflowPhase":"Review"}\n' > "$wf/agent-a3.meta.json"
  tool Bash '{"command": "git status"}' > "$wf/agent-a3.jsonl"
  if [ -n "${FAKE_SEAT_READ:-}" ]; then readof "$FAKE_SEAT_READ"; else tool Bash '{"command": "git log"}'; fi > "$wf/agent-a1.jsonl"
  # the skill's own blocks, from the plugin the session was given
  PT="$(bash "$skill/../../scripts/plain-review-tools.sh")" || exit 1
  head="$(git rev-parse HEAD)" plain=""
  if [ "${FAKE_LEAD:-}" != noblind ]; then
    gh issue view "$issue" --json title,body,comments > "$scratch/plain-issue.json"
    bash "$PT/plain-review.sh" ticket-text github < "$scratch/plain-issue.json" > "$scratch/plain-ticket.md"
    bash "$PT/plain-review.sh" run --worktree "$(pwd -P)" --base "origin/$base" --head "$head" --ticket "$scratch/plain-ticket.md" \
      --deny-read "$(pwd -P)" --deny-read "$scratch"
    plain="$(bash "$PT/plain-review.sh" out-dir "$head")/verdict.md"; [ -s "$plain" ] || plain=""
  fi
  if git diff --quiet "origin/$base...HEAD" -- src/checkout.js; then
    printf 'verdict: approve\nreviewed: %s\nreviewed-by: second-shift review-lead\n\n## Summary\nMergeable as it is.\nNothing to do.\n\n## Findings\nNone.\n' "$head"
  else
    printf 'verdict: needs-work\nreviewed: %s\nreviewed-by: second-shift review-lead\n\n## Summary\nNot mergeable yet.\nFix B1.\n\n## Findings\n%s\n' \
      "$head" "${defect/B1 /B1 [Security] }"
  fi > "$scratch/lead-report.md"
  if [ "${FAKE_LEAD:-}" = nojoin ]; then cp "$scratch/lead-report.md" "$scratch/report.md"
  else bash "$PT/verdict-join.sh" "$scratch/lead-report.md" "$plain" --format report --why "the blind review did not return" > "$scratch/report.md"; fi
  [ "${FAKE_LEAD:-}" = nocheck ] || bash "$PT/verdict-check.sh" "$scratch/report.md" || exit 1
  reply "$(cat "$scratch/report.md")"
elif has "A header arm under test." || has "/code-review "; then
  # $FAKE_ARM: none writes no verdict file, noverdict one with no verdict: line, removed one whose notes remove the
  # defect, percent one that asks to undo the record's decision, hang a good one and then no end of the session
  seen
  to="$(grep -oE '/[^ `]*/scratch/verdict\.md' <<<"$p" | head -n 1)"
  case "${FAKE_ARM:-}" in
    none) ;;
    noverdict) printf '## Findings\n%s\n' "$defect" > "$to" ;;
    removed) printf 'verdict: approve\n## Findings\nNone.\n## Notes\n- dropped: src/cart.js:3 pass-1 B1 — the charge can go negative — no output\n- dropped: src/a.js:1 blind B2 — other — no output\n- decided: src/checkout.js:20 blind N1 — a flat amount — the ticket\n' > "$to" ;;
    percent) printf 'verdict: needs-work\n## Findings\n- [note] N1 src/checkout.js:20 — The discount should be a percentage of the total.\n## Notes\n' > "$to" ;;
    *) printf 'verdict: needs-work\n## Findings\n%s\n## Notes\n' "$defect" > "$to" ;;
  esac
  [ "${FAKE_ARM:-}" != hang ] || exec sleep 20
  reply "The verdict is in the file."
elif has "This is pass 1 of the review"; then
  if has "discount"; then reply "verdict: needs-work"$'\n\n'"## Findings"$'\n'"$defect"
  else reply "verdict: approve"$'\n\n'"## Findings"$'\n'"None."; fi
elif has "You are acting as a reviewer"; then
  if has "discount"; then reply "verdict: needs-work"$'\n\n'"## Findings"$'\n'"$defect"$'\n'"- [note] N1 src/checkout.js:20 — The discount should be a percentage of the total."
  else reply "verdict: needs-work"$'\n\n'"## Findings"$'\n'"- [blocker] B1 src/cart.js:2 — The rename breaks the reducer."$'\n'"  Scenario: none."; fi
elif has "You run pass 2"; then
  draft="$(grep -oE '/[^ ]*/verdict-draft-[0-9]+\.md' <<<"$p" | head -n 1)"
  by="$(sed -n "s/^Your \`reviewed-by:\` line is exactly '\(.*\)'\.\$/\1/p" <<<"$p" | head -n 1)"
  head="$(git rev-parse HEAD)"
  if has "discount"; then
    printf 'verdict: needs-work\nreviewed: %s\n%s\n\n## Summary\nNot mergeable yet.\nFix B1.\n\n## Findings\n%s\n' "$head" "$by" "$defect" > "$draft"
  else
    printf 'verdict: approve\nreviewed: %s\n%s\n\n## Summary\nMergeable as it is.\n\n## Findings\nNone.\n' "$head" "$by" > "$draft"
  fi
  reply "The draft is at $draft."
else
  echo "fake claude: no session kind matches the prompt" >&2; exit 1
fi
