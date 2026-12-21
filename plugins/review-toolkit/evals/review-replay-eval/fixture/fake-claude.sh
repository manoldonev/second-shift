#!/usr/bin/env bash
# The session binary of replay-selftest.sh: it answers each kind of replay session from its prompt on stdin, as a
# result envelope `claude -p --output-format json` prints, and logs its argv to $FAKE_LOG.
set -uo pipefail
[ "${1:-}" = --version ] && { echo "0.0.0 (fake)"; exit 0; }
printf '%s\n' "$*" >> "${FAKE_LOG:?FAKE_LOG is not set}"
p="$(cat)"
sid="$(uuidgen | tr '[:upper:]' '[:lower:]')"
has() { grep -qF -- "$1" <<<"$p"; }
reply() { jq -n --arg r "$1" --arg s "$sid" \
  '{type: "result", subtype: "success", result: $r, session_id: $s, total_cost_usd: 0.01, modelUsage: {"fake-model-1": {}}}'; }
# A transcript line as Claude Code records one under <config>/projects/<cwd slug>/<sid>.jsonl: a top-level type and
# cwd, and tool_use parts with name and input under message.content. $FAKE_NO_TRANSCRIPT writes none.
tool() { jq -cn --arg cwd "$(pwd -P)" --arg n "$1" --argjson i "$2" \
  '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", name: $n, input: $i}]}}'; }
transcript() {
  [ -z "${FAKE_NO_TRANSCRIPT:-}" ] || return 0
  local d; d="${CLAUDE_CONFIG_DIR:?CLAUDE_CONFIG_DIR is not set}/projects/$(pwd -P | tr '/.' '--')"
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
[ -z "${FAKE_READ:-}" ] || reads+=("$(tool Read "$(jq -cn --arg f "$FAKE_READ" '{file_path: $f}')")")
transcript ${reads[@]+"${reads[@]}"}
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
elif has "A header arm under test." || has "/code-review "; then
  # $FAKE_ARM: none writes no verdict file, noverdict one with no verdict: line, removed one whose notes remove the
  # defect, hang a good one and then no end of the session
  to="$(grep -oE '/[^ `]*/scratch/verdict\.md' <<<"$p" | head -n 1)"
  case "${FAKE_ARM:-}" in
    none) ;;
    noverdict) printf '## Findings\n%s\n' "$defect" > "$to" ;;
    removed) printf 'verdict: approve\n## Findings\nNone.\n## Notes\n- dropped: src/cart.js:3 pass-1 B1 — the charge can go negative — no output\n- dropped: src/a.js:1 blind B2 — other — no output\n- decided: src/checkout.js:20 blind N1 — a flat amount — the ticket\n' > "$to" ;;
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
